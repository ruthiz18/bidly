import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/foundation.dart';

import '../models/bid.dart';
import '../models/item.dart';
import '../repositories/bid_repository.dart';
import '../repositories/item_repository.dart';

enum AuctionFilter { all, endingSoon, buyNow }

enum AuctionSort { endingSoon, priceLow, priceHigh, mostBids }

/// The brain for auctions: holds the live list and the filters.
/// Screens talk to this, never to Firestore.
class AuctionState extends ChangeNotifier {
  AuctionState(this._repo, this._bids);

  final ItemRepository _repo;
  final BidRepository _bids;
  StreamSubscription<List<Item>>? _sub;

  String? _uid;
  List<Item> _items = const [];
  bool _loading = true;
  String? _error;
  String _query = '';
  AuctionFilter _filter = AuctionFilter.all;

  bool get loading => _loading;
  String? get error => _error;
  bool get hasAny => _items.isNotEmpty;
  String get query => _query;
  AuctionFilter get filter => _filter;

  AuctionSort _sort = AuctionSort.endingSoon;
  int? _minPrice;
  int? _maxPrice;

  AuctionSort get sort => _sort;
  int? get minPrice => _minPrice;
  int? get maxPrice => _maxPrice;

  bool _activeBidsOnly = false;
  bool _buyNowOnly = false;

  String? _category;
  String? _condition;
  String? _fulfillment;

  String? get category => _category;
  String? get condition => _condition;
  String? get fulfillment => _fulfillment;

  /// Choosing the selected value again (or null) removes that filter.
  void toggleCategory(String v) {
    _category = _category == v ? null : v;
    notifyListeners();
  }

  void toggleCondition(String v) {
    _condition = _condition == v ? null : v;
    notifyListeners();
  }

  void toggleFulfillment(String v) {
    _fulfillment = _fulfillment == v ? null : v;
    notifyListeners();
  }

  bool get activeBidsOnly => _activeBidsOnly;
  bool get buyNowOnly => _buyNowOnly;

  void setActiveBidsOnly(bool v) {
    _activeBidsOnly = v;
    notifyListeners();
  }

  void setBuyNowOnly(bool v) {
    _buyNowOnly = v;
    notifyListeners();
  }

  // Chip counts: open auctions only, ignoring every other filter.
  List<Item> get _open => _items.where((i) => !i.isClosed).toList();
  int get countAll => _open.length;
  int get countEndingSoon =>
      _open.where((i) => i.timeLeft < const Duration(hours: 1)).length;
  int get countBuyNow => _open.where((i) => i.hasBuyNow).length;

  /// True when anything narrows the list (shows a "Clear" button).
  bool get hasActiveFilters =>
      _query.trim().isNotEmpty ||
      _filter != AuctionFilter.all ||
      _minPrice != null ||
      _maxPrice != null ||
      _activeBidsOnly ||
      _buyNowOnly ||
      _category != null ||
      _condition != null ||
      _fulfillment != null ||
      _sort != AuctionSort.endingSoon;

  /// Live items after search, chips, price range and sort. Works on the list
  /// we already hold, so it costs no extra reads.
  List<Item> get filtered {
    final q = _query.trim().toLowerCase();
    final out = _items.where((i) {
      if (i.isClosed) return false;
      if (q.isNotEmpty &&
          !i.title.toLowerCase().contains(q) &&
          !i.description.toLowerCase().contains(q)) {
        return false;
      }
      if (_minPrice != null && i.highestBid < _minPrice!) return false;
      if (_maxPrice != null && i.highestBid > _maxPrice!) return false;
      if (_activeBidsOnly && i.bidCount == 0) return false;
      if (_buyNowOnly && !i.hasBuyNow) return false;
      if (_category != null && i.category != _category) return false;
      if (_condition != null && i.condition != _condition) return false;
      if (_fulfillment != null && i.fulfillment != _fulfillment) return false;
      switch (_filter) {
        case AuctionFilter.all:
          return true;
        case AuctionFilter.endingSoon:
          return i.timeLeft < const Duration(hours: 1);
        case AuctionFilter.buyNow:
          return i.hasBuyNow;
      }
    }).toList();
    switch (_sort) {
      case AuctionSort.endingSoon:
        out.sort((a, b) => a.endTime.compareTo(b.endTime));
      case AuctionSort.priceLow:
        out.sort((a, b) => a.highestBid.compareTo(b.highestBid));
      case AuctionSort.priceHigh:
        out.sort((a, b) => b.highestBid.compareTo(a.highestBid));
      case AuctionSort.mostBids:
        out.sort((a, b) => b.bidCount.compareTo(a.bidCount));
    }
    return out;
  }

  void setSort(AuctionSort s) {
    _sort = s;
    notifyListeners();
  }

  void setPriceRange(int? min, int? max) {
    _minPrice = min;
    _maxPrice = max;
    notifyListeners();
  }

  void clearFilters() {
    _query = '';
    _filter = AuctionFilter.all;
    _sort = AuctionSort.endingSoon;
    _minPrice = null;
    _maxPrice = null;
    _activeBidsOnly = false;
    _buyNowOnly = false;
    _category = null;
    _condition = null;
    _fulfillment = null;
    notifyListeners();
  }

  /// Follows the signed-in user. The database refuses the list while signed
  /// out and that ends the stream, so every new sign-in subscribes again.
  /// Called by the provider during a build, so it notifies later.
  void setUser(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _sub?.cancel();
    _sub = null;
    _items = const [];
    _loading = true;
    _error = null;
    if (uid != null) {
      scheduleMicrotask(() {
        if (_uid != uid) return;
        clearFilters(); // the last person's search should not carry over
        start();
      });
    }
  }

  /// (Re)subscribe to the live stream. Also used by "Try again".
  void start() {
    _sub?.cancel();
    _loading = true;
    _error = null;
    notifyListeners();
    _sub = _repo.watchLive().listen(
      (items) {
        _items = items;
        _loading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        _loading = false;
        _error =
            'Could not load auctions. Check your connection and try again.';
        notifyListeners();
      },
    );
  }

  void setQuery(String q) {
    _query = q;
    notifyListeners();
  }

  void setFilter(AuctionFilter f) {
    _filter = f;
    notifyListeners();
  }

  Stream<Item?> watchItem(String id) => _repo.watchById(id);

  Stream<List<Item>> watchMine(String sellerId) =>
      _repo.watchBySeller(sellerId);

  Future<String> createItem(Item item) => _repo.create(item);

  Future<void> updateItem(String id, Map<String, dynamic> fields) =>
      _repo.update(id, fields);

  Future<void> acceptHighBid(String id) => _repo.acceptHighBid(id);

  Future<void> deleteItem(String id) => _repo.delete(id);

  /// Restarts a bid-free live listing with a new end time.
  Future<void> restartListing(String id, Duration length) => _repo.update(id, {
    'endTime': Timestamp.fromDate(DateTime.now().add(length)),
  });

  /// Creates a bid-free copy of [item] that runs for [length].
  Future<String> relist(Item item, Duration length) =>
      _repo.create(item.relisted(DateTime.now().add(length)));

  Stream<List<Bid>> watchBidHistory(String itemId) =>
      _bids.watchBidsNewestFirst(itemId);

  /// Throws [BidRejectedException] if the server refuses the bid.
  Future<void> placeBid({
    required String itemId,
    required String bidderId,
    required String bidderName,
    required int amount,
  }) => _bids.placeBid(
    itemId: itemId,
    bidderId: bidderId,
    bidderName: bidderName,
    amount: amount,
  );

  /// Buy Now. Throws [BidRejectedException] if it can no longer be bought.
  Future<void> buyNow({
    required String itemId,
    required String buyerId,
    required String buyerName,
  }) => _bids.buyNow(itemId: itemId, buyerId: buyerId, buyerName: buyerName);

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
