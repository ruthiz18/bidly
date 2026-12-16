import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/bid.dart';
import '../models/item.dart';
import '../state/auction_state.dart';
import '../widgets/auth_widgets.dart' show AuthCard, AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/countdown_text.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/item_card.dart';
import '../widgets/loading_view.dart';
import '../widgets/lot_card.dart' show BrandAvatar;
import 'edit_listing_screen.dart';
import 'order_screen.dart';
import 'payout_screen.dart';
import '../theme/app_theme.dart';

/// A seller's view of one listing: status, momentum, the live bid ledger
/// and the seller controls.
class SaleDetailScreen extends StatefulWidget {
  const SaleDetailScreen({super.key, required this.itemId});

  final String itemId;

  @override
  State<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends State<SaleDetailScreen> {
  late final Stream<Item?> _item;
  late final Stream<List<Bid>> _bids;

  @override
  void initState() {
    super.initState();
    final state = context.read<AuctionState>();
    _item = state.watchItem(widget.itemId);
    _bids = state.watchBidHistory(widget.itemId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: BrandAppBar(
        title: 'Manage Listing & Bids · Bidly',
        centered: true,
        trailing: const BrandAvatar(),
      ),
      body: StreamBuilder<Item?>(
        stream: _item,
        builder: (context, snap) {
          if (snap.hasError) {
            return const ErrorView(
              message: 'Could not load this sale. Please go back and try again.',
            );
          }
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          final item = snap.data;
          if (item == null) {
            return const EmptyView(
              icon: Icons.search_off,
              message: 'This listing no longer exists.',
            );
          }
          return _Body(item: item, bids: _bids);
        },
      ),
    );
  }
}

void _say(BuildContext context, String msg) => ScaffoldMessenger.of(context)
    .showSnackBar(SnackBar(content: Text(msg)));

Future<bool> _confirm(BuildContext context, String title, String body,
    String action) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
      ],
    ),
  );
  return ok == true;
}

Future<void> _acceptHighBid(BuildContext context, Item item) async {
  final state = context.read<AuctionState>();
  final ok = await _confirm(
      context,
      'Accept this bid now?',
      'The auction ends immediately and ${item.highestBidderName ?? 'the top bidder'} wins at ${ItemCard.formatRwf(item.highestBid)}. This cannot be undone.',
      'Accept bid');
  if (!ok) return;
  try {
    await state.acceptHighBid(item.id);
    if (context.mounted) _say(context, 'Bid accepted. The auction has ended.');
  } catch (_) {
    if (context.mounted) _say(context, 'Could not accept the bid. Try again.');
  }
}

/// Only possible with no bids: bids are binding on the seller side too.
Future<void> _endNoBids(BuildContext context, Item item) async {
  final state = context.read<AuctionState>();
  final nav = Navigator.of(context);
  final ok = await _confirm(context, 'End this auction?',
      'No one has bid, so the listing will be removed.', 'End auction');
  if (!ok) return;
  try {
    await state.deleteItem(item.id);
    nav.pop();
  } catch (_) {
    if (context.mounted) _say(context, 'Could not end the auction. Try again.');
  }
}

Future<void> _restart(BuildContext context, Item item) async {
  final state = context.read<AuctionState>();
  try {
    await state.restartListing(item.id, const Duration(days: 7));
    if (context.mounted) _say(context, 'Restarted for 7 days.');
  } catch (_) {
    if (context.mounted) _say(context, 'Could not restart. Try again.');
  }
}

Future<void> _relist(BuildContext context, Item item) async {
  final state = context.read<AuctionState>();
  try {
    await state.relist(item, const Duration(days: 7));
    if (context.mounted) {
      _say(context, 'Relisted for 7 days. Find it under My Sales.');
    }
  } catch (_) {
    if (context.mounted) _say(context, 'Could not relist. Try again.');
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.item, required this.bids});

  final Item item;
  final Stream<List<Bid>> bids;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Bid>>(
      stream: bids,
      builder: (context, snap) {
        final list = snap.data ?? const <Bid>[];
        final bidders = list.map((b) => b.bidderId).toSet().length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _statusRow(),
            const SizedBox(height: 12),
            _itemCard(),
            const SizedBox(height: 18),
            const Row(
              children: [
                Expanded(
                  child: Text('Listing Momentum',
                      style: TextStyle(
                          fontSize: AppText.section,
                          fontWeight: FontWeight.w500,
                          color: AuthColors.ink)),
                ),
                Text('Live numbers',
                    style: TextStyle(fontSize: 13, color: AuthColors.body)),
              ],
            ),
            const SizedBox(height: 10),
            _momentum(bidders),
            const SizedBox(height: 16),
            _stream(context, snap, list),
            const SizedBox(height: 16),
            _controls(context, list),
          ],
        );
      },
    );
  }

  Widget _statusRow() {
    final closed = item.isClosed;
    final label = closed
        ? (item.isSold ? 'Sold' : 'Unsold')
        : 'Live Peer Auction';
    return Row(
      children: [
        Icon(Icons.circle,
            size: 9, color: closed ? AuthColors.muted : AuthColors.navy),
        const SizedBox(width: 8),
        Expanded(
          child: Text('$label • #${item.lotCode}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14.5, color: AuthColors.navy)),
        ),
        if (!closed)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFE9ECF3),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.access_time,
                    size: 16, color: AuthColors.ink),
                const SizedBox(width: 6),
                CountdownText(
                  endTime: item.endTime,
                  style: const TextStyle(
                      fontSize: 14, color: AuthColors.ink),
                ),
                const Text(' left',
                    style: TextStyle(fontSize: 14, color: AuthColors.ink)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _itemCard() {
    return AuthCard(
      radius: 22,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipOval(child: NetImage(item.imageUrl)),
                    Positioned(
                      bottom: 6,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xCC1B2A55),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text('#${item.lotCode}',
                              style: const TextStyle(
                                  fontSize: 10.5, color: Colors.white)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.category != null)
                      SoftChip(item.category!, fontSize: 12.5, bold: false),
                    const SizedBox(height: 6),
                    Text(item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: AppText.itemTitle,
                            height: 1.15,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(ItemCard.formatRwf(item.highestBid),
                                style: const TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w500,
                                    color: AuthColors.ink)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE9ECF3),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.gavel,
                                  size: 13, color: AuthColors.ink),
                              const SizedBox(width: 4),
                              Text('${item.bidCount} bids',
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AuthColors.body)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF2F8),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                      color: AuthColors.chip, shape: BoxShape.circle),
                  child: const Icon(Icons.local_shipping_outlined,
                      size: 20, color: AuthColors.navy),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('FULFILLMENT METHOD',
                          style: TextStyle(
                              fontSize: 12,
                              letterSpacing: 0.3,
                              color: AuthColors.body)),
                      Text(
                        item.fulfillment ?? 'Standard tracked shipping',
                        style: const TextStyle(
                            fontSize: 15.5,
                            height: 1.3,
                            color: AuthColors.ink),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _momentum(int bidders) {
    final reserve = item.reservePrice;
    Widget tile(IconData icon, String value, String label, {String? sub}) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AuthColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                      color: AuthColors.chip, shape: BoxShape.circle),
                  child: Icon(icon, size: 16, color: AuthColors.navy),
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value,
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w500,
                          color: AuthColors.ink)),
                ),
                Text(label,
                    style: const TextStyle(
                        fontSize: 13, color: AuthColors.body)),
                if (sub != null)
                  Text(sub,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AuthColors.muted)),
              ],
            ),
          ),
        );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        tile(Icons.gavel, '${item.bidCount}', 'Bids'),
        const SizedBox(width: 10),
        tile(Icons.groups_outlined, '$bidders', 'Bidders'),
        const SizedBox(width: 10),
        tile(
          Icons.lock_outline,
          reserve == null ? 'None' : (item.reserveMet ? 'Met' : 'Not met'),
          'Reserve',
          sub: reserve == null ? null : ItemCard.formatRwf(reserve),
        ),
      ],
      ),
    );
  }

  Widget _stream(
      BuildContext context, AsyncSnapshot<List<Bid>> snap, List<Bid> list) {
    Widget body;
    if (snap.hasError) {
      body = const ErrorView(message: 'Could not load the bid history.');
    } else if (!snap.hasData) {
      body = const Padding(
          padding: EdgeInsets.symmetric(vertical: 24), child: LoadingView());
    } else if (list.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('No bids yet. They appear here the moment they land.',
            style: TextStyle(fontSize: 15, color: AuthColors.body)),
      );
    } else {
      final shown = list.take(8).toList();
      body = Column(
        children: [
          for (var i = 0; i < shown.length; i++)
            _BidRow(
              bid: shown[i],
              top: i == 0,
              opening: i == shown.length - 1 && shown.length == list.length,
            ),
        ],
      );
    }

    return AuthCard(
      radius: 14,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Live Bid Stream',
                        style: TextStyle(
                            fontSize: AppText.section,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                    Text('Updates as bids arrive',
                        style: TextStyle(
                            fontSize: 13.5, color: AuthColors.body)),
                  ],
                ),
              ),
              if (list.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AuthColors.navy,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('High: ${ItemCard.formatRwf(item.highestBid)}',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Colors.white)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          body,
        ],
      ),
    );
  }

  Widget _controls(BuildContext context, List<Bid> list) {
    final closed = item.isClosed;
    Widget row(IconData icon, String label, VoidCallback onTap,
            {IconData? trailing}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0FD),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AuthColors.border),
              ),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: AuthColors.navy),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, color: AuthColors.navy)),
                  ),
                  if (trailing != null)
                    Icon(trailing, size: 18, color: AuthColors.navy),
                ],
              ),
            ),
          ),
        );

    return AuthCard(
      radius: 14,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Seller Controls',
                        style: TextStyle(
                            fontSize: AppText.section,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                    Text('Listing tools & bidder management',
                        style: TextStyle(
                            fontSize: 13.5, color: AuthColors.body)),
                  ],
                ),
              ),
              Icon(Icons.tune, size: 22, color: AuthColors.navy),
            ],
          ),
          const SizedBox(height: 14),
          if (closed && item.isSold) ...[
            row(Icons.local_shipping_outlined, 'Order, Dispatch & Chat',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => OrderScreen(itemId: item.id))),
                trailing: Icons.arrow_forward),
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PayoutScreen(itemId: item.id))),
              child: Container(
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AuthColors.navy,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('View Payout Breakdown',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.white)),
              ),
            ),
          ] else if (!closed) ...[
            if (item.bidCount > 0)
              GestureDetector(
                onTap: () => _acceptHighBid(context, item),
                child: Container(
                  height: 54,
                  margin: const EdgeInsets.only(bottom: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AuthColors.navy,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        const Icon(Icons.verified_outlined,
                            size: 20, color: Colors.white),
                        const SizedBox(width: 8),
                        Text(
                            'Accept High Bid (${ItemCard.formatRwf(item.highestBid)})',
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
            row(
              Icons.edit_note,
              'Edit Description & Photos',
              () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => EditListingScreen(itemId: item.id))),
              trailing: Icons.edit_outlined,
            ),
            if (item.bidCount == 0) ...[
              row(Icons.refresh, 'Restart for 7 days',
                  () => _restart(context, item),
                  trailing: Icons.refresh),
              row(Icons.cancel_outlined, 'End Auction (no bids)',
                  () => _endNoBids(context, item),
                  trailing: Icons.close),
            ] else
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Text(
                    'Bids are binding, so a live auction with bids can only end at its deadline or by accepting the high bid.',
                    style: TextStyle(
                        fontSize: 13.5, height: 1.4, color: AuthColors.body)),
              ),
          ] else ...[
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text('This auction ended without a sale.',
                  style: TextStyle(fontSize: 15, color: AuthColors.body)),
            ),
            row(Icons.refresh, 'Relist for 7 days',
                () => _relist(context, item),
                trailing: Icons.refresh),
          ],
        ],
      ),
    );
  }
}

class _BidRow extends StatelessWidget {
  const _BidRow({required this.bid, required this.top, required this.opening});

  final Bid bid;
  final bool top;
  final bool opening;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: top ? AuthColors.ink : const Color(0xFFE9ECF3),
            shape: BoxShape.circle,
          ),
          child: Text(initialsOf(bid.bidderName),
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: top ? Colors.white : AuthColors.body)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text('@${bid.bidderName}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight:
                                top ? FontWeight.w600 : FontWeight.w500,
                            color: AuthColors.ink)),
                  ),
                  if (top) ...[
                    const SizedBox(width: 6),
                    _tag('High Bid', dark: true),
                  ] else if (opening) ...[
                    const SizedBox(width: 6),
                    _tag('Opening'),
                  ],
                ],
              ),
              Text(agoText(bid.createdAt),
                  style: const TextStyle(
                      fontSize: 12.5, color: AuthColors.body)),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Text(ItemCard.formatRwf(bid.amount),
            style: TextStyle(
                fontSize: 15.5,
                fontWeight: top ? FontWeight.w600 : FontWeight.w400,
                color: AuthColors.ink)),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: top
          ? Container(
              padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
              decoration: BoxDecoration(
                color: AuthColors.chip,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AuthColors.border),
              ),
              child: row,
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 12, 6), child: row),
    );
  }

  Widget _tag(String t, {bool dark = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: dark ? AuthColors.ink : const Color(0xFFE9ECF3),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(t,
            style: TextStyle(
                fontSize: 11.5, color: dark ? Colors.white : AuthColors.body)),
      );
}
