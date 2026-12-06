import 'package:cloud_firestore/cloud_firestore.dart';

/// An auction listing, stored at items/{itemId}.
///
/// Open/closed is worked out from the clock; the final outcome (sold or
/// unsold) is written by the server's settleAuctions function.
class Item {
  const Item({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.title,
    required this.description,
    required this.startingPrice,
    required this.highestBid,
    required this.endTime,
    this.imageUrl,
    this.highestBidderId,
    this.highestBidderName,
    this.bidCount = 0,
    this.buyNowPrice,
    this.boughtNow = false,
    this.createdAt,
    this.closedEarlyAt,
    this.category,
    this.condition,
    this.fulfillment,
    this.reservePrice,
    this.imageUrls = const [],
    this.status,
  });

  /// Smallest step a new bid must add to the current highest bid (RWF).
  static const int bidIncrement = 1000;

  final String id;
  final String sellerId;
  final String sellerName;
  final String title;
  final String description;
  final String? imageUrl;
  final int startingPrice;
  final int highestBid;
  final String? highestBidderId;
  final String? highestBidderName;
  final int bidCount;
  final int? buyNowPrice;
  final bool boughtNow;
  final DateTime endTime;
  final DateTime? createdAt;

  /// Set by the server when Buy Now ended the auction early.
  final DateTime? closedEarlyAt;

  // Optional listing details (older listings don't have them).
  final String? category;
  final String? condition;
  final String? fulfillment;

  /// Hidden minimum: if the auction ends below it, the item is not sold.
  final int? reservePrice;

  /// Every photo, primary first. [imageUrl] is always the first one.
  final List<String> imageUrls;

  /// Outcome written by the server when the auction is settled: 'sold' or
  /// 'unsold'. Null while open, and on older listings the server never
  /// settled (then the clock decides, below).
  final String? status;

  // ---- computed, never stored ----

  /// Short lot code shown in the UI, e.g. "BD-A1B2C".
  String get lotCode => lotCodeFor(id);

  static String lotCodeFor(String id) =>
      'BD-${(id.length > 5 ? id.substring(0, 5) : id).toUpperCase()}';

  /// Closed by the clock or by a buy-now. (The server enforces the real
  /// deadline with request.time; this is only for drawing the UI.)
  bool get isClosed =>
      boughtNow ||
      status == 'sold' ||
      status == 'unsold' ||
      !endTime.isAfter(DateTime.now());

  /// A Buy Now always sells; otherwise the reserve (if any) must be reached.
  bool get reserveMet =>
      boughtNow || reservePrice == null || highestBid >= reservePrice!;
  bool get isSold {
    // The server's verdict wins once it exists; until then (the minute
    // between the deadline and settlement) work it out from the data.
    if (status == 'sold') return true;
    if (status == 'unsold') return false;
    return isClosed && highestBidderId != null && reserveMet;
  }

  bool get isUnsold => isClosed && !isSold;

  /// True when [uid] holds the winning bid of a closed auction.
  bool isWonBy(String? uid) => isSold && uid != null && highestBidderId == uid;
  bool get hasBuyNow => buyNowPrice != null && !isClosed;

  Duration get timeLeft {
    final d = endTime.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  /// Lowest amount the next bid may be. Rules require strictly more than
  /// highestBid, so this holds even for the first bid.
  int get minimumBid => highestBid + bidIncrement;

  factory Item.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    int n(String k) => (d[k] as num?)?.toInt() ?? 0;
    return Item(
      id: doc.id,
      sellerId: d['sellerId'] as String? ?? '',
      sellerName: d['sellerName'] as String? ?? 'Seller',
      title: d['title'] as String? ?? '',
      description: d['description'] as String? ?? '',
      imageUrl: (d['imageUrl'] as String?)?.isEmpty ?? true
          ? null
          : d['imageUrl'] as String,
      startingPrice: n('startingPrice'),
      highestBid: n('highestBid'),
      highestBidderId: d['highestBidderId'] as String?,
      highestBidderName: d['highestBidderName'] as String?,
      bidCount: n('bidCount'),
      buyNowPrice: (d['buyNowPrice'] as num?)?.toInt(),
      boughtNow: d['boughtNow'] as bool? ?? false,
      // A pending serverTimestamp is null for a moment on local writes.
      endTime: (d['endTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      closedEarlyAt: (d['closedEarlyAt'] as Timestamp?)?.toDate(),
      category: d['category'] as String?,
      condition: d['condition'] as String?,
      fulfillment: d['fulfillment'] as String?,
      reservePrice: (d['reservePrice'] as num?)?.toInt(),
      imageUrls: [
        for (final u in (d['imageUrls'] as List?) ?? const [])
          if (u is String && u.isNotEmpty) u,
      ],
      status: d['status'] as String?,
    );
  }

  /// A fresh, bid-free copy of this listing ending at [newEnd], for relisting
  /// an item that did not sell.
  Item relisted(DateTime newEnd) => Item(
    id: '',
    sellerId: sellerId,
    sellerName: sellerName,
    title: title,
    description: description,
    startingPrice: startingPrice,
    highestBid: startingPrice,
    endTime: newEnd,
    imageUrl: imageUrl,
    buyNowPrice: buyNowPrice,
    category: category,
    condition: condition,
    fulfillment: fulfillment,
    reservePrice: reservePrice,
    imageUrls: imageUrls,
  );

  /// Map for creating a listing. Shaped to pass the Firestore rules:
  /// highestBid == startingPrice, no bidder, bidCount 0, boughtNow false.
  /// endTime is a Timestamp; createdAt is stamped by the server.
  Map<String, dynamic> toCreateMap() => {
    'sellerId': sellerId,
    'sellerName': sellerName,
    'title': title,
    'description': description,
    'imageUrl': imageUrl ?? '',
    'startingPrice': startingPrice,
    'highestBid': startingPrice,
    'highestBidderId': null,
    'highestBidderName': null,
    'bidCount': 0,
    'buyNowPrice': buyNowPrice,
    'boughtNow': false,
    'closedEarlyAt': null,
    'endTime': Timestamp.fromDate(endTime),
    'createdAt': FieldValue.serverTimestamp(),
    'category': category,
    'condition': condition,
    'fulfillment': fulfillment,
    'reservePrice': reservePrice,
    'imageUrls': imageUrls,
    'status': 'open', // settled by the server when the auction ends
  };
}
