import '../utils/fees.dart';

/// Everything the seller enters across the three listing steps, before it
/// becomes an [Item].
class ListingDraft {
  const ListingDraft({
    required this.title,
    required this.category,
    required this.condition,
    required this.story,
    required this.photoUrls,
    required this.startingPrice,
    required this.durationDays,
    required this.fulfillment,
    this.reservePrice,
    this.buyNowPrice,
  });

  static const categories = [
    'Tech & Gadgets',
    'Fashion',
    'Handmade & Art',
    'Books & Media',
    'Services',
  ];

  static const conditions = [
    'Brand New',
    'Like New / Gently Used',
    'Fair / Refurbished',
  ];

  /// Allowed durations in days and their labels.
  static const durations = {
    1: '1 Day',
    3: '3 Days',
    5: '5 Days (Standard)',
    7: '7 Days',
    14: '14 Days',
  };

  static const fulfillments = [
    'Insured Shipping (Standard tracked, 3–5 days)',
    'Local Pickup / Verified Meetup',
    'Express Courier (1–2 days)',
  ];

  final String title;
  final String category;
  final String condition;
  final String story;

  /// Primary photo first.
  final List<String> photoUrls;
  final int startingPrice;
  final int? reservePrice;
  final int? buyNowPrice;
  final int durationDays;
  final String fulfillment;

  String? get primaryPhoto => photoUrls.isEmpty ? null : photoUrls.first;

  /// The auction end, counted from [from] (publish time).
  DateTime endsAt([DateTime? from]) =>
      (from ?? DateTime.now()).add(Duration(days: durationDays));

  // ---- seller fee preview (display only; nothing is charged yet) ----

  /// What the fees are worked out on: the reserve, else the starting bid.
  int get feeBase => reservePrice ?? startingPrice;
  static const int platformFee = Fees.platformFee;
  int get netPayout => Fees(feeBase).net;
}
