import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/bid.dart';
import '../models/item.dart';
import '../repositories/market_repository.dart';
import '../state/auction_state.dart';
import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart' show AuthCard, AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/countdown_text.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/item_card.dart';
import '../widgets/loading_view.dart';
import '../widgets/lot_card.dart' show BrandAvatar;
import '../widgets/with_text_controller.dart';
import 'auction_ended_panel.dart';
import 'bid_section.dart';
import '../theme/app_theme.dart';

/// Auction details: photo, seller, description, live bid state, live
/// activity, and the sticky bid bar.
class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({super.key, required this.itemId, this.counterAmount});

  final String itemId;

  /// When set (a counter-bid from the outbid alert), the bid bar opens the
  /// confirmation sheet for this amount as soon as the auction loads.
  final int? counterAmount;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late final Stream<Item?> _stream;
  Timer? _timer;
  Item? _last;
  bool _wasEnded = false;

  @override
  void initState() {
    super.initState();
    _stream = context.read<AuctionState>().watchItem(widget.itemId);
    // Nothing writes when an auction expires: notice the clock passing
    // endTime and swap to the "Auction Ended" page.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final ended = _last?.isClosed ?? false;
      if (ended != _wasEnded && mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Item?>(
      stream: _stream,
      builder: (context, snap) {
        final item = snap.data;
        _last = item;
        final ended = item != null && item.isClosed;
        _wasEnded = ended;

        Widget body;
        if (snap.hasError) {
          body = const ErrorView(
            message:
                'Could not load this auction. Please go back and try again.',
          );
        } else if (snap.connectionState == ConnectionState.waiting) {
          body = const LoadingView();
        } else if (item == null) {
          body = const EmptyView(
            icon: Icons.search_off,
            message: 'This auction no longer exists.',
          );
        } else if (ended) {
          body = AuctionEndedPanel(item: item);
        } else {
          body = Column(
            children: [
              Expanded(child: _Body(item: item)),
              BidSection(item: item, counterAmount: widget.counterAmount),
            ],
          );
        }

        return Scaffold(
          backgroundColor: AuthColors.page,
          appBar: ended
              ? BrandAppBar(title: 'Auction Ended', trailing: const BrandAvatar())
              : const BrandAppBar(
                  title: 'Auction Details',
                  badge: LogoBadge(size: 36),
                  trailing: LogoBadge(size: 34),
                ),
          body: body,
        );
      },
    );
  }
}

class _Body extends StatefulWidget {
  const _Body({required this.item});

  final Item item;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  Timer? _timer;
  late bool _wasClosed = widget.item.isClosed;
  late Stream<List<Bid>> _bids;

  @override
  void initState() {
    super.initState();
    _bids = context.read<AuctionState>().watchBidHistory(widget.item.id);
    // Nothing writes when an auction expires; we just notice the clock
    // passing endTime and redraw. Stops once closed.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final closed = widget.item.isClosed;
      if (closed != _wasClosed && mounted) {
        setState(() => _wasClosed = closed);
      }
      if (closed) _timer?.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Stream<Set<String>>? _watchStream;
  Stream<Set<String>> _watchIds(String uid) => _watchStream ??=
      context.read<MarketRepository>().watchWatchlistIds(uid);

  void _say(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _toggleWatch(String uid, String itemId, bool saved) async {
    final repo = context.read<MarketRepository>();
    try {
      if (saved) {
        await repo.removeFromWatchlist(uid, itemId);
      } else {
        await repo.addToWatchlist(uid, itemId);
        if (mounted) _say('Added to your watchlist.');
      }
    } catch (_) {
      if (mounted) _say('Could not update your watchlist.');
    }
  }

  Future<void> _share(Item item) async {
    final text =
        '${item.title} on Bidly - lot ${item.lotCode}, now ${ItemCard.formatRwf(item.highestBid)}.';
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _say('Copied to clipboard.');
  }

  Future<void> _report(String uid, Item item) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => WithTextController(
        builder: (ctx, controller) => AlertDialog(
          title: const Text('Report this listing'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(
                hintText: 'Fake, prohibited item, misleading photos…'),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
                onPressed: () {
                  final t = controller.text.trim();
                  if (t.isEmpty) return;
                  Navigator.pop(ctx, t);
                },
                child: const Text('Report')),
          ],
        ),
      ),
    );
    if (reason == null || !mounted) return;
    try {
      await context.read<MarketRepository>().report(
            reporterId: uid,
            itemId: item.id,
            sellerId: item.sellerId,
            reason: reason,
          );
      if (mounted) _say('Thanks. Our team will review this listing.');
    } catch (_) {
      if (mounted) _say('Could not send your report. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    _wasClosed = item.isClosed;
    final uid = context.watch<AuthState>().uid;

    return StreamBuilder<List<Bid>>(
      stream: _bids,
      builder: (context, snap) {
        final bids = snap.data ?? const <Bid>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          children: [
            Row(
              children: [
                if (item.category != null)
                  Flexible(
                    child: SoftChip(item.category!.toUpperCase(),
                        fontSize: 12.5, bold: false),
                  ),
                const Spacer(),
                if (uid != null)
                  StreamBuilder<Set<String>>(
                    stream: _watchIds(uid),
                    builder: (context, ws) {
                      final saved = ws.data?.contains(item.id) ?? false;
                      return _RoundIcon(
                        saved ? Icons.favorite : Icons.favorite_border,
                        onTap: () => _toggleWatch(uid, item.id, saved),
                      );
                    },
                  ),
                const SizedBox(width: 8),
                _RoundIcon(Icons.share_outlined, onTap: () => _share(item)),
                if (uid != null && uid != item.sellerId) ...[
                  const SizedBox(width: 8),
                  _RoundIcon(Icons.flag_outlined,
                      onTap: () => _report(uid, item)),
                ],
              ],
            ),
            const SizedBox(height: 12),
            _PhotoCard(item: item),
            const SizedBox(height: 16),
            Text(
              item.title,
              style: const TextStyle(
                fontSize: AppText.hero,
                height: 1.15,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.8,
                color: AuthColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            _SellerCard(item: item),
            const SizedBox(height: 16),
            _DescriptionCard(item: item),
            const SizedBox(height: 18),
            _HighestBidCard(
              item: item,
              latest: bids.isEmpty ? null : bids.first,
              iLead: uid != null && item.highestBidderId == uid,
            ),
            const SizedBox(height: 22),
            _LiveActivity(item: item, bids: bids),
          ],
        );
      },
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon(this.icon, {required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AuthColors.border),
          ),
          child: Icon(icon, size: 21, color: AuthColors.ink),
        ),
      );
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final closed = item.isClosed;
    final label = closed
        ? (item.isSold ? 'SOLD' : 'UNSOLD')
        : 'LIVE AUCTION';
    Widget placeholder(IconData i) => Container(
          color: AuthColors.field,
          alignment: Alignment.center,
          child: Icon(i, size: 52, color: AuthColors.muted),
        );
    return AuthCard(
      radius: 30,
      padding: const EdgeInsets.all(10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              item.imageUrl == null
                  ? placeholder(Icons.image_outlined)
                  : Image.network(
                      item.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          placeholder(Icons.broken_image_outlined),
                    ),
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xE61B2A55),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle,
                          size: 8,
                          color: closed ? Colors.white54 : Colors.white),
                      const SizedBox(width: 7),
                      Text(label,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: Colors.white)),
                    ],
                  ),
                ),
              ),
              if (item.condition != null)
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text('Condition: ${item.condition}',
                        style: const TextStyle(
                            fontSize: 13, color: AuthColors.ink)),
                  ),
                ),
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: AuthColors.chip,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AuthColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_outlined,
                          size: 16, color: AuthColors.navy),
                      const SizedBox(width: 5),
                      CountdownText(
                        endTime: item.endTime,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AuthColors.navy),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: AuthColors.chip, shape: BoxShape.circle),
            child: Text(initialsOf(item.sellerName),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: AuthColors.navy)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(item.sellerName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                              color: AuthColors.ink)),
                    ),
                  ],
                ),
                const Text('Seller',
                    style: TextStyle(fontSize: 14, color: AuthColors.body)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DescriptionCard extends StatelessWidget {
  const _DescriptionCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AuthColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Seller's Description",
              style: TextStyle(
                  fontSize: AppText.section,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.ink)),
          const SizedBox(height: 12),
          Text(item.description,
              style: const TextStyle(
                  fontSize: 16, height: 1.6, color: AuthColors.body)),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AuthColors.border),
          const SizedBox(height: 12),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Icons.local_shipping_outlined,
                    size: 18, color: AuthColors.ink),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text.rich(TextSpan(
                  style: TextStyle(
                      fontSize: 14, height: 1.45, color: AuthColors.body),
                  children: [
                    TextSpan(
                        text: 'Delivery:\n',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AuthColors.ink)),
                    TextSpan(
                        text:
                            'Agreed with the seller through the order page after you win.'),
                  ],
                )),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HighestBidCard extends StatelessWidget {
  const _HighestBidCard({
    required this.item,
    required this.latest,
    required this.iLead,
  });

  final Item item;
  final Bid? latest;
  final bool iLead;

  @override
  Widget build(BuildContext context) {
    final closed = item.isClosed;
    return AuthCard(
      radius: 30,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.bidCount == 0
                          ? 'STARTING BID'
                          : 'CURRENT HIGHEST BID',
                      style: const TextStyle(
                          fontSize: 14,
                          letterSpacing: 0.3,
                          color: AuthColors.body),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        ItemCard.formatRwf(item.highestBid),
                        style: const TextStyle(
                            fontSize: 38,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1,
                            color: AuthColors.navy),
                      ),
                    ),
                  ],
                ),
              ),
              if (item.highestBidderName != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SoftChip(item.highestBidderName!,
                        dotColor: AuthColors.ink,
                        color: AuthColors.ink,
                        fontSize: 13),
                    const SizedBox(height: 10),
                    if (latest != null)
                      Text(agoText(latest!.createdAt),
                          style: const TextStyle(
                              fontSize: 13.5, color: AuthColors.body)),
                  ],
                ),
            ],
          ),
          if (iLead && !closed) ...[
            const SizedBox(height: 8),
            const SoftChip('Leading', fontSize: 13),
          ],
          if (!closed) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AuthColors.field,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AuthColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.info_outline,
                        size: 18, color: AuthColors.muted),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(TextSpan(
                      style: const TextStyle(
                          fontSize: 15, height: 1.4, color: AuthColors.body),
                      children: [
                        const TextSpan(text: 'Next Min Bid: '),
                        TextSpan(
                            text: ItemCard.formatRwf(item.minimumBid),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AuthColors.ink)),
                        TextSpan(
                            text:
                                ' (higher than ${ItemCard.formatRwf(item.highestBid)})'),
                      ],
                    )),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LiveActivity extends StatelessWidget {
  const _LiveActivity({required this.item, required this.bids});

  final Item item;
  final List<Bid> bids;

  @override
  Widget build(BuildContext context) {
    final shown = bids.take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('LIVE ACTIVITY',
                  style: TextStyle(
                      fontSize: 14,
                      letterSpacing: 0.4,
                      color: AuthColors.body)),
            ),
            if (!item.isClosed) ...[
              const Icon(Icons.circle, size: 8, color: AuthColors.ink),
              const SizedBox(width: 6),
              const Text('Streaming',
                  style: TextStyle(fontSize: 13.5, color: AuthColors.ink)),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (shown.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AuthColors.border),
            ),
            child: const Text('No bids yet. Be the first to bid.',
                style: TextStyle(fontSize: 15, color: AuthColors.body)),
          ),
        for (var i = 0; i < shown.length; i++) ...[
          _ActivityRow(bid: shown[i], leading: i == 0),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.bid, required this.leading});

  final Bid bid;
  final bool leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AuthColors.field,
              shape: BoxShape.circle,
              border: Border.all(color: AuthColors.border),
            ),
            child: Text(initialsOf(bid.bidderName),
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AuthColors.body)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink),
                    children: [
                      TextSpan(text: bid.bidderName),
                    ],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(leading ? 'Leading bid' : 'Prior bid',
                    style: const TextStyle(
                        fontSize: 13.5, color: AuthColors.body)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(ItemCard.formatRwf(bid.amount),
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: leading ? FontWeight.w700 : FontWeight.w400,
                      color: AuthColors.ink)),
              Text(agoText(bid.createdAt),
                  style: const TextStyle(
                      fontSize: 13, color: AuthColors.body)),
            ],
          ),
        ],
      ),
    );
  }
}
