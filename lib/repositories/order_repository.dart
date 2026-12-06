import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/item.dart';
import '../models/order.dart';

/// Every Firestore call about orders (the after-auction flow) lives here.
/// All status changes are checked again by firestore.rules.
class OrderRepository {
  OrderRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _ref(String itemId) =>
      _db.collection('orders').doc(itemId);

  Stream<AppOrder?> watch(String itemId) => _ref(
    itemId,
  ).snapshots().map((d) => d.exists ? AppOrder.fromDoc(d) : null);

  Stream<List<AppOrder>> watchAsBuyer(String uid) => _db
      .collection('orders')
      .where('buyerId', isEqualTo: uid)
      .snapshots()
      .map(_sorted);

  Stream<List<AppOrder>> watchAsSeller(String uid) => _db
      .collection('orders')
      .where('sellerId', isEqualTo: uid)
      .snapshots()
      .map(_sorted);

  List<AppOrder> _sorted(QuerySnapshot<Map<String, dynamic>> s) {
    final list = s.docs.map(AppOrder.fromDoc).toList();
    list.sort(
      (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
        a.createdAt ?? DateTime.now(),
      ),
    );
    return list;
  }

  /// Creates the order for a sold [item] if it does not exist yet. Either the
  /// seller or the winner may do it; the rules check the item really sold.
  Future<void> ensure(Item item) async {
    final ref = _ref(item.id);
    final existing = await ref.get();
    if (existing.exists) return;
    await ref.set({
      'itemTitle': item.title,
      'imageUrl': item.imageUrl ?? '',
      'sellerId': item.sellerId,
      'sellerName': item.sellerName,
      'buyerId': item.highestBidderId,
      'buyerName': item.highestBidderName ?? 'Buyer',
      'amount': item.highestBid,
      'status': OrderStatus.awaitingPayment.wire,
      'createdAt': FieldValue.serverTimestamp(),
      'disputed': false,
    });
  }

  /// DEMO payment for the class project: no money moves. The buyer marks
  /// their own order paid and says where the item should go; the rules allow
  /// only the buyer to do this, once.
  Future<void> payDemo(
    String itemId, {
    required String method,
    required String deliveryDetails,
  }) => _ref(itemId).update({
    'status': OrderStatus.paid.wire,
    'paidAt': FieldValue.serverTimestamp(),
    'paymentMethod': method,
    'deliveryDetails': deliveryDetails.trim(),
  });

  Future<void> markDispatched(String itemId, String note) =>
      _ref(itemId).update({
        'status': OrderStatus.dispatched.wire,
        'dispatchedAt': FieldValue.serverTimestamp(),
        'trackingNote': note,
      });

  Future<void> confirmReceipt(
    String itemId, {
    required int rating,
    String? review,
  }) => _ref(itemId).update({
    'status': OrderStatus.completed.wire,
    'completedAt': FieldValue.serverTimestamp(),
    'rating': rating,
    if (review != null && review.trim().isNotEmpty) 'review': review.trim(),
  });

  Future<void> openDispute(String itemId, String reason) => _ref(
    itemId,
  ).update({'disputed': true, 'disputeReason': reason});

  /// Seller gives up on a buyer who never paid (after the payment window).
  Future<void> cancelUnpaid(String itemId) => _ref(itemId).update({
    'status': OrderStatus.cancelled.wire,
    'cancelledAt': FieldValue.serverTimestamp(),
  });

  Stream<List<OrderMessage>> watchMessages(String itemId) => _ref(itemId)
      .collection('messages')
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map(OrderMessage.fromDoc).toList());

  Future<void> sendMessage(String itemId, String senderId, String text) =>
      _ref(itemId).collection('messages').add({
        'senderId': senderId,
        'text': text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
}
