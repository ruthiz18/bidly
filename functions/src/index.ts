// Bidly Cloud Functions.
//
// The app works without these deployed; they add what a client cannot do on
// its own: push notifications and auto-bidding (proxy bids).
//
// Deploy:  firebase deploy --only functions   (needs the Blaze plan)

import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import {
  onDocumentCreated,
  onDocumentUpdated,
  onDocumentWritten,
} from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { defineBoolean } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { getAuth } from "firebase-admin/auth";

initializeApp();
const db = getFirestore();

/**
 * "Sign out everywhere": revokes every refresh token for the caller, so other
 * devices are signed out the next time they refresh (within about an hour).
 */
export const signOutEverywhere = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  await getAuth().revokeRefreshTokens(uid);
  // Stop pushes to old devices too; this device re-registers on next launch.
  await db.collection("users").doc(uid).update({ fcmTokens: FieldValue.delete() });
  return { ok: true };
});

const BID_INCREMENT = 1000; // keep in sync with Item.bidIncrement in the app

const rwf = (n: number) =>
  "RWF " + Math.round(n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ",");

/** Sends a push to every device a user registered. Never throws. */
async function push(
  uid: string | null | undefined,
  title: string,
  body: string,
  data: Record<string, string> = {}
) {
  if (!uid) return;
  try {
    const snap = await db.collection("users").doc(uid).get();
    const tokens: string[] = (snap.get("fcmTokens") as string[]) ?? [];
    if (tokens.length === 0) return;
    const res = await getMessaging().sendEachForMulticast({
      tokens,
      notification: { title, body },
      data,
    });
    // Drop tokens that are no longer valid.
    const dead = tokens.filter((_, i) => {
      const code = res.responses[i].error?.code;
      return (
        code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token"
      );
    });
    if (dead.length > 0) {
      await snap.ref.update({ fcmTokens: FieldValue.arrayRemove(...dead) });
    }
  } catch (e) {
    console.error("push failed", uid, e);
  }
}

/**
 * Item changed: tell the previous leader they were outbid, and run
 * auto-bids against the new highest bid.
 */
export const onItemUpdated = onDocumentUpdated("items/{itemId}", async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!before || !after) return;
  const itemId = event.params.itemId;

  const bidMoved =
    after.highestBid !== before.highestBid &&
    after.highestBidderId !== before.highestBidderId;

  if (bidMoved && before.highestBidderId) {
    await push(
      before.highestBidderId,
      "You've been outbid",
      `${after.highestBidderName ?? "Someone"} bid ${rwf(after.highestBid)} on ${after.title}.`,
      { type: "outbid", itemId }
    );
  }

  // Buy Now, or the seller accepting the high bid (endTime set to "now"):
  // settle immediately instead of waiting for the scheduler.
  const endedEarly =
    after.status === "open" &&
    (after.boughtNow === true ||
      (after.endTime as Timestamp).toMillis() <= Date.now());
  if (endedEarly) {
    await settleItem(itemId);
  }

  if (bidMoved && after.boughtNow !== true) {
    await runAutoBids(itemId);
  }
});

/**
 * A maximum was saved or changed: bid right away if someone else is leading,
 * instead of waiting for the next bid.
 */
export const onAutoBidSaved = onDocumentWritten("autoBids/{id}", async (event) => {
  const auto = event.data?.after.data();
  if (!auto) return; // turned off
  const item = (await db.collection("items").doc(auto.itemId).get()).data();
  // Only answer an existing bid; setting a maximum never opens the bidding.
  if (!item || !item.highestBidderId || item.status !== "open") return;
  await runAutoBids(auto.itemId);
});

/** Proxy bidding: outbid the current leader for anyone whose max allows it. */
async function runAutoBids(itemId: string) {
  const itemRef = db.collection("items").doc(itemId);
  const autos = await db
    .collection("autoBids")
    .where("itemId", "==", itemId)
    .get();
  if (autos.empty) return;

  for (let round = 0; round < 20; round++) {
    let placed = false;
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(itemRef);
      const item = snap.data();
      if (!item) return;
      const closed =
        item.boughtNow === true ||
        (item.endTime as Timestamp).toMillis() <= Date.now();
      if (closed) return;

      const next = (item.highestBid as number) + BID_INCREMENT;
      // Highest max first; the current leader never bids against themselves.
      const eligible = autos.docs
        .map((d) => d.data())
        .filter(
          (a) =>
            a.bidderId !== item.highestBidderId &&
            a.bidderId !== item.sellerId &&
            (a.maxAmount as number) >= next
        )
        .sort((a, b) => b.maxAmount - a.maxAmount);
      if (eligible.length === 0) return;

      const winner = eligible[0];
      // Only go as high as needed to beat the runner-up's max.
      const runnerUp = eligible[1]?.maxAmount ?? 0;
      const amount = Math.min(
        winner.maxAmount,
        Math.max(next, runnerUp + BID_INCREMENT)
      );

      tx.set(itemRef.collection("bids").doc(), {
        bidderId: winner.bidderId,
        bidderName: winner.bidderName,
        amount,
        createdAt: FieldValue.serverTimestamp(),
        auto: true,
      });
      tx.update(itemRef, {
        highestBid: amount,
        highestBidderId: winner.bidderId,
        highestBidderName: winner.bidderName,
        bidCount: (item.bidCount as number) + 1,
      });
      placed = true;
    });
    if (!placed) break;
  }
}

/**
 * Settles one finished auction. This is the single place that decides an
 * auction's outcome: it writes status ("sold" | "unsold"), winnerId and
 * finalPrice on the item, creates the order for a sale, then sends the
 * notifications. Safe to call twice: the transaction claims the item, so only
 * the first call does anything.
 */
async function settleItem(itemId: string) {
  const ref = db.collection("items").doc(itemId);
  const orderRef = db.collection("orders").doc(itemId);

  const settled = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const item = snap.data();
    if (!item) return null;
    if (item.status === "sold" || item.status === "unsold") return null;

    const closed =
      item.boughtNow === true ||
      (item.endTime as Timestamp).toMillis() <= Date.now();
    if (!closed) return null;

    const reserve = item.reservePrice as number | null | undefined;
    const sold =
      !!item.highestBidderId &&
      (item.boughtNow === true || reserve == null || item.highestBid >= reserve);

    const existingOrder = sold ? await tx.get(orderRef) : null;

    tx.update(ref, {
      status: sold ? "sold" : "unsold",
      winnerId: sold ? item.highestBidderId : null,
      finalPrice: sold ? item.highestBid : null,
      settledAt: FieldValue.serverTimestamp(),
    });

    if (sold && existingOrder && !existingOrder.exists) {
      tx.set(orderRef, {
        itemTitle: item.title,
        imageUrl: item.imageUrl ?? "",
        sellerId: item.sellerId,
        sellerName: item.sellerName,
        buyerId: item.highestBidderId,
        buyerName: item.highestBidderName ?? "Buyer",
        amount: item.highestBid,
        status: "awaiting_payment",
        createdAt: FieldValue.serverTimestamp(),
        disputed: false,
      });
    }
    return { item, sold };
  });
  if (!settled) return;

  const { item, sold } = settled;
  if (sold) {
    await push(
      item.highestBidderId,
      "You won! 🎉",
      `${item.title} is yours for ${rwf(item.highestBid)}. Open Bidly to pay.`,
      { type: "won", itemId }
    );
    await push(
      item.sellerId,
      "Your item sold",
      `${item.title} sold for ${rwf(item.highestBid)}.`,
      { type: "sold", itemId }
    );
  } else {
    await push(
      item.sellerId,
      "Auction ended",
      `${item.title} ended without a sale. You can relist it.`,
      { type: "unsold", itemId }
    );
  }
}

/**
 * Auctions end by the clock, so a scheduler settles the ones whose time has
 * passed. Needs the composite index status + endTime (firestore.indexes.json).
 */
export const settleAuctions = onSchedule("every 1 minutes", async () => {
  const due = await db
    .collection("items")
    .where("status", "==", "open")
    .where("endTime", "<=", Timestamp.now())
    .limit(200)
    .get();
  for (const doc of due.docs) {
    try {
      await settleItem(doc.id);
    } catch (e) {
      console.error("settle failed", doc.id, e);
    }
  }
});

const PAYMENTS_DEMO = defineBoolean("PAYMENTS_DEMO", { default: false });
const PAYMENT_METHODS = ["mobile_money", "card", "bank"];

/**
 * The buyer picked a payment method and pressed pay. This is the ONLY way an
 * order can become "paid": firestore.rules forbids clients from doing it.
 *
 * No payment provider is connected, so by default this answers "unavailable"
 * and changes nothing. With PAYMENTS_DEMO=true (functions/.env) it marks the
 * order paid without charging anyone, for testing the rest of the flow.
 * When a provider is added, replace the demo branch: create the charge here
 * and mark the order paid from the provider's webhook.
 */
export const payOrder = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  const itemId = String(request.data?.itemId ?? "");
  const method = String(request.data?.method ?? "");
  if (!itemId) throw new HttpsError("invalid-argument", "Missing order.");
  if (!PAYMENT_METHODS.includes(method)) {
    throw new HttpsError("invalid-argument", "Pick a payment method.");
  }

  const ref = db.collection("orders").doc(itemId);
  const snap = await ref.get();
  const order = snap.data();
  if (!order) throw new HttpsError("not-found", "Order not found.");
  if (order.buyerId !== uid) {
    throw new HttpsError("permission-denied", "Only the buyer can pay.");
  }
  if (order.status !== "awaiting_payment") {
    throw new HttpsError("failed-precondition", "This order is not awaiting payment.");
  }

  if (!PAYMENTS_DEMO.value()) {
    return { status: "unavailable" };
  }
  await ref.update({
    status: "paid",
    paidAt: FieldValue.serverTimestamp(),
    paymentMethod: method,
  });
  return { status: "paid" };
});

/** Order progress → tell the other side. */
export const onOrderUpdated = onDocumentUpdated("orders/{orderId}", async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!before || !after) return;
  const orderId = event.params.orderId;
  const data = { type: "order", itemId: orderId };

  if (before.status !== after.status) {
    switch (after.status) {
      case "paid":
        await push(after.sellerId, "Payment received",
          `${after.itemTitle} is paid. Dispatch it to the buyer.`, data);
        break;
      case "dispatched":
        await push(after.buyerId, "Your item is on its way",
          `${after.itemTitle} was dispatched. Confirm when it arrives.`, data);
        break;
      case "completed":
        await push(after.sellerId, "Sale completed",
          `The buyer confirmed ${after.itemTitle}. Your payout is ready.`, data);
        break;
      case "cancelled":
        await push(after.buyerId, "Order cancelled",
          `${after.itemTitle} was cancelled because it wasn't paid in time.`, data);
        break;
    }
  }
  if (!before.disputed && after.disputed) {
    await push(after.sellerId, "Order flagged",
      `A problem was reported on ${after.itemTitle}.`, data);
    await push(after.buyerId, "Order flagged",
      `A problem was reported on ${after.itemTitle}.`, data);
  }
});

/** New chat message → tell the other person. */
export const onOrderMessage = onDocumentCreated(
  "orders/{orderId}/messages/{messageId}",
  async (event) => {
    const msg = event.data?.data();
    if (!msg) return;
    const order = (await db.collection("orders").doc(event.params.orderId).get()).data();
    if (!order) return;
    const to = msg.senderId === order.buyerId ? order.sellerId : order.buyerId;
    await push(to, `New message · ${order.itemTitle}`, String(msg.text).slice(0, 120), {
      type: "order",
      itemId: event.params.orderId,
    });
  }
);
