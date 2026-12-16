import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../repositories/bid_repository.dart';
import '../repositories/market_repository.dart';
import '../state/auction_state.dart';
import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart' show AuthButton, AuthCard, AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/countdown_text.dart';
import '../widgets/item_card.dart';
import '../widgets/lot_card.dart' show BrandAvatar;
import '../theme/app_theme.dart';

/// The bid was refused (usually because someone else won the race). Shows
/// the live highest bid and lets the user counter. Pops with the amount the
/// user wants to bid, or `null` to go back to the auction.
class BidErrorScreen extends StatefulWidget {
  const BidErrorScreen({
    super.key,
    required this.itemId,
    required this.rejection,
    required this.attemptedAmount,
    this.alreadyPlaced = false,
  });

  final String itemId;
  final BidRejectedException rejection;
  final int attemptedAmount;

  /// True when the user's bid WAS accepted and someone has since topped it
  /// (the live outbid alert), false when the bid lost the race and was
  /// refused. Only changes the wording.
  final bool alreadyPlaced;

  @override
  State<BidErrorScreen> createState() => _BidErrorScreenState();
}

class _BidErrorScreenState extends State<BidErrorScreen> {
  late final Stream<Item?> _stream;

  /// How much above the next minimum the user wants to counter (0, 2k, 5k...).
  int _extra = 0;
  int? _custom;

  BidRejection get _reason => widget.rejection.reason;

  @override
  void initState() {
    super.initState();
    _stream = context.read<AuctionState>().watchItem(widget.itemId);
  }

  bool get _canRetry =>
      _reason == BidRejection.tooLow ||
      _reason == BidRejection.buyNowUnavailable ||
      _reason == BidRejection.failed;

  String get _title {
    switch (_reason) {
      case BidRejection.closed:
        return 'This auction has ended';
      case BidRejection.ownItem:
        return "You can't bid on your own item";
      case BidRejection.notFound:
        return 'Auction not found';
      case BidRejection.buyNowUnavailable:
        return 'Buy Now is no longer available';
      case BidRejection.tooLow:
      case BidRejection.failed:
        return 'Someone just bid higher!';
    }
  }

  String _chipText() {
    switch (_reason) {
      case BidRejection.tooLow:
        return 'Split-second clash';
      case BidRejection.failed:
        return 'Connection problem';
      case BidRejection.closed:
        return 'Auction closed';
      case BidRejection.buyNowUnavailable:
        return 'Buy Now closed';
      case BidRejection.ownItem:
      case BidRejection.notFound:
        return 'Not allowed';
    }
  }

  String _message(Item? item) {
    final amt = ItemCard.formatRwf(widget.attemptedAmount);
    switch (_reason) {
      case BidRejection.tooLow:
        final who = item?.highestBidderName ?? 'Another bidder';
        final high = item?.highestBid ?? widget.rejection.currentHighest;
        final highText = high == null ? 'a higher bid' : 'a bid of ${ItemCard.formatRwf(high)}';
        if (widget.alreadyPlaced) {
          return '$who placed $highText. Your bid of $amt is no longer the highest. '
              'Counter before the auction closes.';
        }
        return '$who placed $highText just before yours. '
            'Your bid of $amt was not placed and nothing was charged.';
      case BidRejection.closed:
        return 'This auction closed (the time ran out or the item was bought) before your request of $amt went through. Nothing was charged.';
      case BidRejection.ownItem:
        return 'Sellers cannot bid on their own listings.';
      case BidRejection.notFound:
        return 'This listing was removed, so your bid was not placed.';
      case BidRejection.buyNowUnavailable:
        return 'The highest bid has reached the Buy Now price, so the item can only be won by bidding now.';
      case BidRejection.failed:
        return 'We could not place your bid of $amt. Please check your connection and try again.';
    }
  }

  int _target(Item item) => _custom ?? (item.minimumBid + _extra);

  Future<void> _customBid(Item item) async {
    final v = await askAmount(context,
        minimum: item.minimumBid, initial: _target(item));
    if (v != null && mounted) {
      setState(() {
        _custom = v;
        _extra = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: BrandAppBar(
        title: 'Bid Confirmation',
        badge: const LetterBadge('B'),
        trailing: const BrandAvatar(size: 36),
        onBack: () => Navigator.of(context).pop(null),
      ),
      body: StreamBuilder<Item?>(
        stream: _stream,
        builder: (context, snap) {
          final item = snap.data;
          final open = item != null && !item.isClosed;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
            children: [
              _clashCard(item, open),
              if (open && _canRetry) ...[
                const SizedBox(height: 16),
                _outbidNotice(item),
                const SizedBox(height: 16),
                _autoCounter(item),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _clashCard(Item? item, bool open) {
    return AuthCard(
      radius: 40,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                margin: const EdgeInsets.only(top: 10),
                decoration: const BoxDecoration(
                    color: AuthColors.chip, shape: BoxShape.circle),
                child: Icon(
                    _reason == BidRejection.tooLow
                        ? Icons.bolt
                        : Icons.gavel_rounded,
                    color: AuthColors.navy),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SoftChip(_chipText(),
                        icon: Icons.history_toggle_off,
                        color: AuthColors.body,
                        bold: false,
                        fontSize: 13),
                    const SizedBox(height: 6),
                    Text(_title,
                        style: const TextStyle(
                            fontSize: AppText.hero,
                            height: 1.2,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                  ],
                ),
              ),
              CloseCircle(onTap: () => Navigator.of(context).pop(null)),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F4FB),
              border: Border.all(color: AuthColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_message(item),
                    style: const TextStyle(
                        fontSize: 16, height: 1.45, color: AuthColors.ink)),
                if (_reason == BidRejection.tooLow) ...[
                  const SizedBox(height: 12),
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.verified_user_outlined,
                            size: 18, color: AuthColors.muted),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'The earliest highest bid leads. The server clock decides.',
                          style: TextStyle(
                              fontSize: 16,
                              height: 1.4,
                              color: AuthColors.body),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (open && item != null && _canRetry) ...[
            const SizedBox(height: 16),
            _minimumBox(item),
            const SizedBox(height: 12),
            _quickAdds(item),
            const SizedBox(height: 12),
            AuthButton(
              label:
                  'Bidly Instant Counter • ${ItemCard.formatRwf(_target(item))}',
              icon: Icons.bolt,
              iconFirst: true,
              onPressed: () => Navigator.of(context).pop(_target(item)),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.timer_outlined,
                    size: 17, color: AuthColors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Row(
                    children: [
                      Text('${item.bidCount} bids, ',
                          style: const TextStyle(
                              fontSize: 13.5, color: AuthColors.body)),
                      CountdownText(
                        endTime: item.endTime,
                        style: const TextStyle(
                            fontSize: 13.5, color: AuthColors.body),
                      ),
                      const Text(' left',
                          style: TextStyle(
                              fontSize: 13.5, color: AuthColors.body)),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => _customBid(item),
                  child: const Row(
                    children: [
                      Text('+ Custom bid',
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.navy)),
                      SizedBox(width: 4),
                      Icon(Icons.tune, size: 16, color: AuthColors.navy),
                    ],
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 18),
            AuthButton(
              label: 'Back to auction',
              icon: Icons.arrow_back,
              iconFirst: true,
              onPressed: () => Navigator.of(context).pop(null),
            ),
          ],
        ],
      ),
    );
  }

  Widget _minimumBox(Item item) {
    final parts = ItemCard.formatRwf(item.minimumBid).split(' ');
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 8, color: AuthColors.navy),
          const SizedBox(width: 10),
          const Text('NEXT MINIMUM\nBID',
              style: TextStyle(
                  fontSize: 15,
                  height: 1.2,
                  letterSpacing: 0.3,
                  color: AuthColors.body)),
          const Spacer(),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(TextSpan(children: [
                TextSpan(
                    text: parts.first,
                    style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -1,
                        color: AuthColors.ink)),
                const TextSpan(
                    text: ' RWF',
                    style: TextStyle(fontSize: 15, color: AuthColors.ink)),
              ])),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickAdds(Item item) {
    const adds = [2000, 5000, 10000];
    return Row(
      children: [
        for (var i = 0; i < adds.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _custom = null;
                _extra = _extra == adds[i] ? 0 : adds[i];
              }),
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _custom == null && _extra == adds[i]
                      ? AuthColors.navy
                      : const Color(0xFFE9ECF3),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AuthColors.border),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '+${ItemCard.formatRwf(adds[i])}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: _custom == null && _extra == adds[i]
                            ? Colors.white
                            : AuthColors.ink),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _outbidNotice(Item item) {
    return AuthCard(
      radius: 32,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
                color: Color(0xFFE9ECF3), shape: BoxShape.circle),
            child: const Icon(Icons.trending_up, color: AuthColors.body),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    const SoftChip('OUTBID NOTICE',
                        dotColor: Color(0xFFE5384F),
                        color: Color(0xFFE5384F),
                        background: Color(0xFFFFF1F3),
                        fontSize: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE9ECF3),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer_outlined,
                              size: 14, color: AuthColors.ink),
                          const SizedBox(width: 4),
                          CountdownText(
                            endTime: item.endTime,
                            style: const TextStyle(
                                fontSize: 13, color: AuthColors.ink),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Outbid on ${item.title}',
                    style: const TextStyle(
                        fontSize: AppText.itemTitle,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 8),
                Text(
                  'Outbid by ${item.highestBidderName ?? 'another bidder'} · High bid: ${ItemCard.formatRwf(item.highestBid)}',
                  style: const TextStyle(
                      fontSize: 15.5, height: 1.4, color: AuthColors.body),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: GestureDetector(
                        onTap: () =>
                            Navigator.of(context).pop(item.minimumBid),
                        child: Container(
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AuthColors.navy,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Bidly Instant Retaliate',
                                style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(null),
                        child: Container(
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE9ECF3),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text('Dismiss',
                              style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                  color: AuthColors.ink)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _setAuto(Item item, int? current) async {
    final auth = context.read<AuthState>();
    final market = context.read<MarketRepository>();
    final uid = auth.uid;
    if (uid == null) return;
    final v = await askAmount(context,
        minimum: item.minimumBid, initial: current ?? item.highestBid + 30000);
    if (v == null || !mounted) return;
    try {
      await market.setAutoBid(
        itemId: item.id,
        uid: uid,
        name: auth.user?.name ?? 'Bidder',
        maxAmount: v,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Auto-bid set up to ${ItemCard.formatRwf(v)}.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not save your auto-bid.')));
      }
    }
  }

  Future<void> _clearAuto(Item item) async {
    final uid = context.read<AuthState>().uid;
    if (uid == null) return;
    try {
      await context.read<MarketRepository>().clearAutoBid(item.id, uid);
    } catch (_) {}
  }

  Widget _autoCounter(Item item) {
    final uid = context.read<AuthState>().uid;
    return StreamBuilder<int?>(
      stream: uid == null
          ? const Stream<int?>.empty()
          : context.read<MarketRepository>().watchAutoBid(item.id, uid),
      builder: (context, snap) => _autoCounterCard(item, snap.data),
    );
  }

  Widget _autoCounterCard(Item item, int? current) {
    return AuthCard(
      radius: 32,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                    color: Color(0xFFE9ECF3), shape: BoxShape.circle),
                child: const Icon(Icons.notifications_active_outlined,
                    color: AuthColors.body),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Auto-counter protection',
                        style: TextStyle(
                            fontSize: AppText.section,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                    Text(
                      current == null
                          ? 'Set a limit and Bidly bids for you, one step at a time'
                          : 'Active: bidding for you up to ${ItemCard.formatRwf(current)}',
                      style: const TextStyle(
                          fontSize: 15.5, color: AuthColors.body),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (current != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => _clearAuto(item),
                child: const Text('Turn off',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 14.5,
                        decoration: TextDecoration.underline,
                        color: AuthColors.body)),
              ),
            ),
          GestureDetector(
            onTap: () => _setAuto(item, current),
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AuthColors.field,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AuthColors.border),
              ),
              child: Text(current == null ? 'Enable' : 'Change limit',
                  style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: AuthColors.navy)),
            ),
          ),
        ],
      ),
    );
  }
}
