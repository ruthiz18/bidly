import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../repositories/bid_repository.dart';
import '../state/auction_state.dart';
import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart' show AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/item_card.dart';
import 'bid_confirm_sheet.dart';
import 'bid_confirmed_screen.dart';
import 'bid_error_screen.dart';

/// Sticky bid bar: offer stepper, Place Bid and Instant Buyout. Confirmation
/// goes through [ConfirmBidSheet]; rejections go to [BidErrorScreen].
class BidSection extends StatefulWidget {
  const BidSection({super.key, required this.item, this.counterAmount});

  final Item item;

  /// A counter-bid to confirm right away (from the outbid alert).
  final int? counterAmount;

  @override
  State<BidSection> createState() => _BidSectionState();
}

class _BidSectionState extends State<BidSection> {
  late int _offer = widget.item.minimumBid;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final counter = widget.counterAmount;
    if (counter != null) {
      _offer = counter < widget.item.minimumBid
          ? widget.item.minimumBid
          : counter;
      // Open the confirmation sheet once the screen is on show.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onPlaceBid();
      });
    }
  }

  @override
  void didUpdateWidget(BidSection old) {
    super.didUpdateWidget(old);
    // Someone else bid: never leave the offer below the new minimum.
    if (_offer < widget.item.minimumBid) _offer = widget.item.minimumBid;
  }

  void _step(int delta) {
    final next = _offer + delta;
    if (next < widget.item.minimumBid) return;
    setState(() => _offer = next);
  }

  Future<void> _editOffer() async {
    final v = await askAmount(context,
        minimum: widget.item.minimumBid, initial: _offer);
    if (v != null && mounted) setState(() => _offer = v);
  }

  Future<void> _onPlaceBid() async {
    final item = widget.item;
    if (_offer < item.minimumBid) _offer = item.minimumBid;
    final amount = _offer;
    final confirmed =
        await ConfirmBidSheet.show(context, item: item, amount: amount);
    if (confirmed != true || !mounted) return;
    await _submit(amount);
  }

  Future<void> _onBuyNow() async {
    final item = widget.item;
    final price = item.buyNowPrice;
    if (price == null) return;
    final confirmed = await ConfirmBidSheet.show(context,
        item: item, amount: price, buyNow: true);
    if (confirmed != true || !mounted) return;
    await _submit(price, buyNow: true);
  }

  Future<void> _submit(int amount, {bool buyNow = false}) async {
    final auth = context.read<AuthState>();
    final state = context.read<AuctionState>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final uid = auth.uid;
    if (uid == null) return;

    setState(() => _busy = true);
    try {
      final name = auth.user?.name ?? 'Bidder';
      if (buyNow) {
        await state.buyNow(
          itemId: widget.item.id,
          buyerId: uid,
          buyerName: name,
        );
      } else {
        await state.placeBid(
          itemId: widget.item.id,
          bidderId: uid,
          bidderName: name,
          amount: amount,
        );
      }
      if (!mounted) return;
      if (buyNow) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('You bought it for ${ItemCard.formatRwf(amount)}!'),
          ),
        );
      } else {
        // First screen after a bid: "You're in First Place!".
        navigator.push(
          MaterialPageRoute(
            builder: (_) => BidConfirmedScreen(
              itemId: widget.item.id,
              amount: amount,
              placedAt: DateTime.now(),
            ),
          ),
        );
      }
    } on BidRejectedException catch (e) {
      if (!mounted) return;
      // The alert page is for one thing only: someone outbid you.
      if (e.reason != BidRejection.tooLow) {
        messenger.showSnackBar(SnackBar(content: Text(_refusal(e.reason))));
        return;
      }
      final retry = await navigator.push<int>(
        MaterialPageRoute(
          builder: (_) => BidErrorScreen(
            itemId: widget.item.id,
            rejection: e,
            attemptedAmount: amount,
          ),
        ),
      );
      if (!mounted) return;
      if (retry != null) {
        // Counter-bid: use the chosen amount, then go through confirmation.
        setState(() {
          _busy = false;
          _offer = retry < widget.item.minimumBid
              ? widget.item.minimumBid
              : retry;
        });
        await _onPlaceBid();
      }
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not place your bid. Check your connection.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _refusal(BidRejection r) => switch (r) {
        BidRejection.closed =>
          'This auction has ended. Nothing was charged.',
        BidRejection.ownItem => 'Sellers cannot bid on their own listings.',
        BidRejection.notFound => 'This listing was removed.',
        BidRejection.buyNowUnavailable =>
          'Buy Now is no longer available for this item.',
        BidRejection.failed =>
          'Could not place your bid. Check your connection and try again.',
        BidRejection.tooLow => 'Someone bid higher.',
      };

  Widget _shell({required Widget child}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.all(color: AuthColors.border),
        boxShadow: const [
          BoxShadow(
              color: Color(0x1A1B3A8C), blurRadius: 24, offset: Offset(0, -6)),
        ],
      ),
      child: SafeArea(top: false, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final uid = context.watch<AuthState>().uid;

    // Closed is computed from endTime/boughtNow, no job needed.
    if (item.isClosed) {
      return _shell(
        child: const _BarButton(
          primary: true,
          title: 'Bidding closed',
          onTap: null,
        ),
      );
    }

    if (uid == item.sellerId) {
      return _shell(
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Text(
            'This is your listing. Sellers cannot bid.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: AuthColors.body),
          ),
        ),
      );
    }

    final canBuyNow = item.hasBuyNow && item.highestBid < item.buyNowPrice!;
    final canDecrease = _offer - Item.bidIncrement >= item.minimumBid;

    return _shell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AuthColors.field,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AuthColors.border),
            ),
            child: Row(
              children: [
                _StepButton(
                  icon: Icons.remove,
                  onTap: _busy || !canDecrease
                      ? null
                      : () => _step(-Item.bidIncrement),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _busy ? null : _editOffer,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(TextSpan(children: [
                          const TextSpan(
                              text: 'Your Offer:  ',
                              style: TextStyle(
                                  fontSize: 14, color: AuthColors.body)),
                          TextSpan(
                              text: ItemCard.formatRwf(_offer),
                              style: const TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w700,
                                  color: AuthColors.ink)),
                        ])),
                      ),
                    ),
                  ),
                ),
                _StepButton(
                  icon: Icons.add,
                  onTap: _busy ? null : () => _step(Item.bidIncrement),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _BarButton(
                  primary: true,
                  icon: Icons.gavel,
                  title: 'Place Bid',
                  subtitle: ItemCard.formatRwf(_offer),
                  loading: _busy,
                  onTap: _busy ? null : _onPlaceBid,
                ),
              ),
              if (canBuyNow) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _BarButton(
                    primary: false,
                    icon: Icons.bolt,
                    title: 'Instant Buyout',
                    subtitle: ItemCard.formatRwf(item.buyNowPrice!),
                    onTap: _busy ? null : _onBuyNow,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AuthColors.border),
          ),
          child: Icon(icon,
              size: 22,
              color: onTap == null ? AuthColors.border : AuthColors.navy),
        ),
      );
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.primary,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.loading = false,
  });

  final bool primary;
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : AuthColors.navy;
    final disabled = onTap == null && !loading;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: disabled && icon != null ? 0.6 : 1,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: primary
                ? (disabled ? AuthColors.muted : AuthColors.navy)
                : AuthColors.field,
            borderRadius: BorderRadius.circular(999),
            border: primary ? null : Border.all(color: AuthColors.border),
            boxShadow: primary && !disabled
                ? const [
                    BoxShadow(
                        color: Color(0x401B3A8C),
                        blurRadius: 12,
                        offset: Offset(0, 5)),
                  ]
                : null,
          ),
          child: loading
              ? Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: fg),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: fg),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(title,
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: fg)),
                          ),
                          if (subtitle != null)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(subtitle!,
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: fg)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
