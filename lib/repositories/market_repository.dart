import 'package:cloud_firestore/cloud_firestore.dart';

/// Small per-user things: watchlist, reports and auto-bids.
class MarketRepository {
  MarketRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  // ---- watchlist: users/{uid}/watchlist/{itemId} ----

  CollectionReference<Map<String, dynamic>> _watch(String uid) =>
      _db.collection('users').doc(uid).collection('watchlist');

  /// Ids of the items [uid] is watching.
  Stream<Set<String>> watchWatchlistIds(String uid) => _watch(
    uid,
  ).snapshots().map((s) => s.docs.map((d) => d.id).toSet());

  Future<void> addToWatchlist(String uid, String itemId) =>
      _watch(uid).doc(itemId).set({'addedAt': FieldValue.serverTimestamp()});

  Future<void> removeFromWatchlist(String uid, String itemId) =>
      _watch(uid).doc(itemId).delete();

  // ---- reports: reports/{id}, write-only from the app ----

  Future<void> report({
    required String reporterId,
    required String itemId,
    required String sellerId,
    required String reason,
  }) => _db.collection('reports').add({
    'reporterId': reporterId,
    'itemId': itemId,
    'sellerId': sellerId,
    'reason': reason.trim(),
    'createdAt': FieldValue.serverTimestamp(),
  });

  // ---- auto-bids: autoBids/{itemId}_{uid}; a Cloud Function acts on them ----

  DocumentReference<Map<String, dynamic>> _auto(String itemId, String uid) =>
      _db.collection('autoBids').doc('${itemId}_$uid');

  /// The user's current max for this item, or null.
  Stream<int?> watchAutoBid(String itemId, String uid) => _auto(
    itemId,
    uid,
  ).snapshots().map((d) => (d.data()?['maxAmount'] as num?)?.toInt());

  Future<void> setAutoBid({
    required String itemId,
    required String uid,
    required String name,
    required int maxAmount,
  }) => _auto(itemId, uid).set({
    'itemId': itemId,
    'bidderId': uid,
    'bidderName': name,
    'maxAmount': maxAmount,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> clearAutoBid(String itemId, String uid) =>
      _auto(itemId, uid).delete();
}
