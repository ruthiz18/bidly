import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/fees.dart';

/// Where a sale is in its after-auction life.
enum OrderStatus { awaitingPayment, paid, dispatched, completed, cancelled }

extension OrderStatusX on OrderStatus {
  String get wire {
    switch (this) {
      case OrderStatus.awaitingPayment:
        return 'awaiting_payment';
      case OrderStatus.paid:
        return 'paid';
      case OrderStatus.dispatched:
        return 'dispatched';
      case OrderStatus.completed:
        return 'completed';
      case OrderStatus.cancelled:
        return 'cancelled';
    }
  }

  static OrderStatus parse(String? s) {
    switch (s) {
      case 'paid':
        return OrderStatus.paid;
      case 'dispatched':
        return OrderStatus.dispatched;
      case 'completed':
        return OrderStatus.completed;
      case 'cancelled':
        return OrderStatus.cancelled;
      default:
        return OrderStatus.awaitingPayment;
    }
  }

  String get label {
    switch (this) {
      case OrderStatus.awaitingPayment:
        return 'Awaiting payment';
      case OrderStatus.paid:
        return 'Paid · awaiting dispatch';
      case OrderStatus.dispatched:
        return 'Dispatched';
      case OrderStatus.completed:
        return 'Completed';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }
}

/// One sale, stored at orders/{itemId} (one order per item, so the item id
/// is the order id). Created by either party once the auction is sold.
class AppOrder {
  const AppOrder({
    required this.itemId,
    required this.itemTitle,
    required this.sellerId,
    required this.sellerName,
    required this.buyerId,
    required this.buyerName,
    required this.amount,
    required this.status,
    this.imageUrl,
    this.createdAt,
    this.paidAt,
    this.dispatchedAt,
    this.completedAt,
    this.paymentMethod,
    this.deliveryDetails,
    this.trackingNote,
    this.rating,
    this.review,
    this.disputed = false,
    this.disputeReason,
  });

  /// Winner has this long to pay before the seller may cancel the order.
  static const paymentWindow = Duration(hours: 48);

  final String itemId;
  final String itemTitle;
  final String? imageUrl;
  final String sellerId;
  final String sellerName;
  final String buyerId;
  final String buyerName;
  final int amount;
  final OrderStatus status;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final DateTime? dispatchedAt;
  final DateTime? completedAt;
  final String? paymentMethod;

  /// Where and how the buyer wants the item, given when paying.
  final String? deliveryDetails;
  final String? trackingNote;
  final int? rating;
  final String? review;
  final bool disputed;
  final String? disputeReason;

  Fees get fees => Fees(amount);

  DateTime? get payBy => createdAt?.add(paymentWindow);

  /// True once the payment window has passed with nothing paid.
  bool get paymentOverdue =>
      status == OrderStatus.awaitingPayment &&
      payBy != null &&
      DateTime.now().isAfter(payBy!);

  bool isBuyer(String? uid) => uid != null && uid == buyerId;
  bool isSeller(String? uid) => uid != null && uid == sellerId;

  /// What the seller gets once the sale completes (before it is released it
  /// is "pending").
  int get sellerNet => fees.net;

  factory AppOrder.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    DateTime? t(String k) => (d[k] as Timestamp?)?.toDate();
    return AppOrder(
      itemId: doc.id,
      itemTitle: d['itemTitle'] as String? ?? '',
      imageUrl: (d['imageUrl'] as String?)?.isEmpty ?? true
          ? null
          : d['imageUrl'] as String,
      sellerId: d['sellerId'] as String? ?? '',
      sellerName: d['sellerName'] as String? ?? 'Seller',
      buyerId: d['buyerId'] as String? ?? '',
      buyerName: d['buyerName'] as String? ?? 'Buyer',
      amount: (d['amount'] as num?)?.toInt() ?? 0,
      status: OrderStatusX.parse(d['status'] as String?),
      createdAt: t('createdAt'),
      paidAt: t('paidAt'),
      dispatchedAt: t('dispatchedAt'),
      completedAt: t('completedAt'),
      paymentMethod: d['paymentMethod'] as String?,
      deliveryDetails: d['deliveryDetails'] as String?,
      trackingNote: d['trackingNote'] as String?,
      rating: (d['rating'] as num?)?.toInt(),
      review: d['review'] as String?,
      disputed: d['disputed'] as bool? ?? false,
      disputeReason: d['disputeReason'] as String?,
    );
  }
}

/// One chat message between buyer and seller, at orders/{id}/messages/{id}.
class OrderMessage {
  const OrderMessage({
    required this.id,
    required this.senderId,
    required this.text,
    this.createdAt,
  });

  final String id;
  final String senderId;
  final String text;
  final DateTime? createdAt;

  factory OrderMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return OrderMessage(
      id: doc.id,
      senderId: d['senderId'] as String? ?? '',
      text: d['text'] as String? ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
