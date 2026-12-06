import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../repositories/bid_repository.dart';
import '../state/my_bids_state.dart';
import 'bid_error_screen.dart';
import 'item_detail_screen.dart';

/// Opens the outbid alert page for [entry] and, if the user chooses to
/// counter, the auction with that amount ready to confirm. Used both by the
/// automatic alert below and by the Home banner.
Future<void> openOutbidAlert(BuildContext context, MyBidEntry entry) async {
  final navigator = Navigator.of(context);
  // The alert page pops with the amount the user wants to counter with,
  // or null if they dismissed it.
  final counter = await navigator.push<int>(
    MaterialPageRoute(
      builder: (_) => BidErrorScreen(
        itemId: entry.item.id,
        rejection: BidRejectedException(
          BidRejection.tooLow,
          currentHighest: entry.item.highestBid,
        ),
        attemptedAmount: entry.myTopBid,
        alreadyPlaced: true,
      ),
    ),
  );
  if (counter != null && navigator.mounted) {
    await navigator.push(
      MaterialPageRoute(
        builder: (_) => ItemDetailScreen(
          itemId: entry.item.id,
          counterAmount: counter,
        ),
      ),
    );
  }
}

/// Opens the "Someone just bid higher!" alert page whenever the user is
/// outbid on a live auction, on top of whatever screen is open. Sits above
/// the app's screens and listens to [MyBidsState]. It is the only place the
/// alert page opens from besides losing a bidding race.
class OutbidAlertHost extends StatefulWidget {
  const OutbidAlertHost({super.key, required this.child});

  final Widget child;

  @override
  State<OutbidAlertHost> createState() => _OutbidAlertHostState();
}

class _OutbidAlertHostState extends State<OutbidAlertHost> {
  late final MyBidsState _state;
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    _state = context.read<MyBidsState>()..addListener(_check);
  }

  @override
  void dispose() {
    _state.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_showing || _state.pendingAlert == null) return;
    // Never open a page from inside a notify; wait for the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  Future<void> _show() async {
    final entry = _state.pendingAlert;
    if (!mounted || _showing || entry == null) return;
    _showing = true;
    await openOutbidAlert(context, entry);
    _state.dismissAlert();
    _showing = false;
    _check(); // another alert may have queued up meanwhile
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
