/// Seller fees worked out on one sale amount (RWF). Used for display and
/// receipts; when real payments are connected, compute them on the server too.
class Fees {
  const Fees(this.amount);

  static const double finalValueRate = 0.05;
  static const double processingRate = 0.029;
  static const int processingFlat = 400;
  static const int platformFee = 1500;

  final int amount;

  int get finalValueFee => (amount * finalValueRate).round();
  int get processingFee => (amount * processingRate).round() + processingFlat;
  int get total => finalValueFee + processingFee + platformFee;

  /// What the seller keeps (never below zero).
  int get net {
    final n = amount - total;
    return n < 0 ? 0 : n;
  }
}
