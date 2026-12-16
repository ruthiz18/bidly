import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../state/auction_state.dart';
import '../state/auth_state.dart';
import '../utils/time_format.dart';
import '../widgets/auth_widgets.dart' show AuthCard, AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/countdown_text.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/item_card.dart';
import '../widgets/loading_view.dart';
import '../widgets/user_avatar.dart';
import 'earnings_screen.dart';
import 'list_item_screen.dart';
import 'payout_screen.dart';
import 'sale_detail_screen.dart';
import '../theme/app_theme.dart';

/// The seller's dashboard: overview numbers, then listings split into
/// Active / Sold / Unsold by the computed getters on [Item].
class MySalesScreen extends StatefulWidget {
  const MySalesScreen({super.key});

  @override
  State<MySalesScreen> createState() => _MySalesScreenState();
}

class _MySalesScreenState extends State<MySalesScreen> {
  Stream<List<Item>>? _stream;
  String? _uid;
  Timer? _clock;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // Auctions end by the clock; redraw so Active moves to Sold/Unsold.
    _clock = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _retry() => setState(() => _stream = null);

  void _openEarnings() => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const EarningsScreen()));

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthState>().uid;
    if (uid == null) return const SizedBox.shrink();
    if (_stream == null || _uid != uid) {
      _uid = uid;
      _stream = context.read<AuctionState>().watchMine(uid);
    }

    return Scaffold(
      backgroundColor: AuthColors.page,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: const BoxDecoration(
                color: AuthColors.page,
                border: Border(bottom: BorderSide(color: AuthColors.border)),
              ),
              child: Row(
                children: [
                  const LogoBadge(size: 38),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('My Sales · Bidly',
                        style: TextStyle(
                            fontSize: AppText.pageTitle,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                  ),
                  IconButton(
                    tooltip: 'Earnings',
                    icon: const Icon(Icons.tune, color: AuthColors.ink),
                    onPressed: _openEarnings,
                  ),
                  const SizedBox(width: 4),
                  const UserAvatar(size: 40, color: AuthColors.ink),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<List<Item>>(
                stream: _stream,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return ErrorView(
                      message: 'Could not load your sales. Please try again.',
                      onRetry: _retry,
                    );
                  }
                  if (!snap.hasData) return const LoadingView();
                  return _content(snap.data!);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(List<Item> items) {
    final live = items.where((i) => !i.isClosed).toList()
      ..sort((a, b) => a.endTime.compareTo(b.endTime));
    final sold = items.where((i) => i.isSold).toList()
      ..sort((a, b) => b.endTime.compareTo(a.endTime));
    final unsold = items.where((i) => i.isUnsold).toList()
      ..sort((a, b) => b.endTime.compareTo(a.endTime));

    final volume = sold.fold<int>(0, (s, i) => s + i.highestBid);
    final liveBids = live.fold<int>(0, (s, i) => s + i.bidCount);
    final ended = sold.length + unsold.length;
    final rate = ended == 0 ? 0 : (sold.length * 100 / ended).round();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _Overview(
          volume: volume,
          rate: rate,
          hasEnded: ended > 0,
          onTap: _openEarnings,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                icon: Icons.payments_outlined,
                value: _short(volume),
                label: 'Sales (RWF)',
                sub: 'All-Time',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                icon: Icons.gavel,
                value: '${live.length}',
                label: 'Active Listings',
                sub: '$liveBids Live Bids',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                icon: Icons.check_circle_outline,
                value: '${sold.length}',
                label: 'Items Sold',
                sub: ended == 0 ? 'No sales yet' : '$rate% sold',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _ListNew(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ListItemScreen()),
          ),
        ),
        const SizedBox(height: 14),
        _Segments(
          index: _tab,
          labels: const ['Active', 'Sold', 'Unsold'],
          counts: [live.length, sold.length, unsold.length],
          onChanged: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 18),
        if (_tab == 0) ..._activeTab(live, sold),
        if (_tab == 1) ..._soldTab(sold),
        if (_tab == 2) ..._unsoldTab(unsold),
      ],
    );
  }

  List<Widget> _activeTab(List<Item> live, List<Item> sold) {
    return [
      _SectionTitle('Active Listings', trailing: 'Bidly Marketplace'),
      const SizedBox(height: 12),
      if (live.isEmpty)
        const SizedBox(
          height: 200,
          child: EmptyView(
            icon: Icons.sell_outlined,
            message: 'Nothing live right now.\nTap List New Item to start.',
          ),
        ),
      for (final i in live) ...[
        _ActiveCard(item: i),
        const SizedBox(height: 14),
      ],
      if (sold.isNotEmpty) ...[
        const SizedBox(height: 8),
        _SectionTitle(
          'Awaiting Dispatch',
          icon: Icons.local_shipping_outlined,
          trailing: 'View All ${sold.length}',
          onTrailing: () => setState(() => _tab = 1),
        ),
        const SizedBox(height: 12),
        for (final i in sold.take(2)) ...[
          _SoldCard(item: i),
          const SizedBox(height: 14),
        ],
      ],
    ];
  }

  List<Widget> _soldTab(List<Item> sold) => [
        _SectionTitle('Sold Items',
            icon: Icons.local_shipping_outlined, trailing: '${sold.length}'),
        const SizedBox(height: 12),
        if (sold.isEmpty)
          const SizedBox(
              height: 200,
              child: EmptyView(
                  icon: Icons.sell_outlined, message: 'No sales yet.')),
        for (final i in sold) ...[
          _SoldCard(item: i),
          const SizedBox(height: 14),
        ],
      ];

  List<Widget> _unsoldTab(List<Item> unsold) => [
        _SectionTitle('Unsold Items', trailing: '${unsold.length}'),
        const SizedBox(height: 12),
        if (unsold.isEmpty)
          const SizedBox(
              height: 200,
              child: EmptyView(
                  icon: Icons.sell_outlined, message: 'No unsold items.')),
        for (final i in unsold) ...[
          _UnsoldCard(item: i),
          const SizedBox(height: 14),
        ],
      ];

  static String _short(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(2)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(0)}k';
    return '$n';
  }
}

// ---------------------------------------------------------------------------

class _Overview extends StatelessWidget {
  const _Overview({
    required this.volume,
    required this.rate,
    required this.hasEnded,
    required this.onTap,
  });

  final int volume;
  final int rate;
  final bool hasEnded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AuthCard(
        radius: 32,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.verified_user_outlined,
                    size: 18, color: AuthColors.navy),
                SizedBox(width: 6),
                Text('SELLER OVERVIEW',
                    style: TextStyle(
                        fontSize: 14,
                        letterSpacing: 0.3,
                        color: AuthColors.navy)),
              ],
            ),
            const SizedBox(height: 10),
            const Text('Total Sales Volume',
                style: TextStyle(fontSize: 13.5, color: AuthColors.body)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(ItemCard.formatRwf(volume),
                        style: const TextStyle(
                            fontSize: 31,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.5,
                            color: AuthColors.ink)),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 4, left: 8),
                  child: Text('Includes sales\nnot yet paid',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.25,
                          color: AuthColors.body)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: hasEnded ? rate / 100 : 0,
                minHeight: 5,
                backgroundColor: const Color(0xFFE2E6F2),
                color: AuthColors.navy,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                      hasEnded ? '$rate% Sell-through' : 'No finished auctions yet',
                      style: const TextStyle(
                          fontSize: 13, color: AuthColors.body)),
                ),
                const Text('Tap for earnings',
                    style: TextStyle(fontSize: 13, color: AuthColors.body)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.sub,
  });

  final IconData icon;
  final String value;
  final String label;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w500,
                    color: AuthColors.ink)),
          ),
          const SizedBox(height: 4),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: AuthColors.body)),
          Text(sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AuthColors.muted)),
        ],
      ),
    );
  }
}

class _ListNew extends StatelessWidget {
  const _ListNew({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
        decoration: BoxDecoration(
          color: AuthColors.navy,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [
            BoxShadow(
                color: Color(0x401B3A8C), blurRadius: 14, offset: Offset(0, 6)),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                  color: Color(0x33FFFFFF), shape: BoxShape.circle),
              child: const Icon(Icons.add, color: Colors.white),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('List New Item',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w500,
                          color: Colors.white)),
                  Text('Create auction lot or Buy-Now listing',
                      style: TextStyle(fontSize: 13, color: Color(0xCCFFFFFF))),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _Segments extends StatelessWidget {
  const _Segments({
    required this.index,
    required this.labels,
    required this.counts,
    required this.onChanged,
  });

  final int index;
  final List<String> labels;
  final List<int> counts;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF2F8),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Container(
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(labels[i],
                            style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                                color: i == index
                                    ? AuthColors.navy
                                    : AuthColors.ink)),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: i == index
                                ? AuthColors.navy
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text('${counts[i]}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: i == index
                                      ? Colors.white
                                      : AuthColors.body)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.icon, this.trailing, this.onTrailing});

  final String title;
  final IconData? icon;
  final String? trailing;
  final VoidCallback? onTrailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 22, color: AuthColors.ink),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(title,
              style: const TextStyle(
                  fontSize: AppText.section,
                  fontWeight: FontWeight.w500,
                  color: AuthColors.ink)),
        ),
        if (trailing != null)
          GestureDetector(
            onTap: onTrailing,
            child: Text(trailing!,
                style: const TextStyle(fontSize: 13.5, color: AuthColors.body)),
          ),
      ],
    );
  }
}

/// Photo with the lot number over its corner.
class _LotThumb extends StatelessWidget {
  const _LotThumb(this.item);

  final Item item;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        width: 100,
        height: 100,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetImage(item.imageUrl),
            Positioned(
              left: 6,
              top: 6,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xCC1B2A55),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('#${item.lotCode.substring(3)}',
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _share(BuildContext context, Item item) async {
  await Clipboard.setData(ClipboardData(
    text:
        'Check out "${item.title}" live on Bidly (Lot #${item.lotCode}) — current bid ${ItemCard.formatRwf(item.highestBid)}.',
  ));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Copied. Paste it anywhere to share.')),
  );
}

void _manage(BuildContext context, Item item) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SaleDetailScreen(itemId: item.id)),
    );

class _ActiveCard extends StatelessWidget {
  const _ActiveCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final reserve = item.reservePrice == null
        ? 'Active'
        : (item.reserveMet ? 'Reserve Met' : 'Reserve Not Met');
    return AuthCard(
      radius: 32,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LotThumb(item),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(item.category ?? 'Marketplace',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13, color: AuthColors.muted)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: AuthColors.chip,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.timer_outlined,
                                  size: 13, color: AuthColors.navy),
                              const SizedBox(width: 4),
                              CountdownText(
                                endTime: item.endTime,
                                style: const TextStyle(
                                    fontSize: 12.5, color: AuthColors.navy),
                              ),
                              const Text(' left',
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      color: AuthColors.navy)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: AppText.itemTitle,
                            height: 1.2,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Current Bid',
                        style:
                            TextStyle(fontSize: 13, color: AuthColors.body)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(ItemCard.formatRwf(item.highestBid),
                          style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.ink)),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${item.bidCount} ${item.bidCount == 1 ? 'bid' : 'bids'}',
                      style: const TextStyle(
                          fontSize: 13, color: AuthColors.body)),
                  Text(reserve,
                      style: const TextStyle(
                          fontSize: 13, color: AuthColors.body)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _manage(context, item),
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: AuthColors.navy,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.tune, size: 18, color: Colors.white),
                        SizedBox(width: 8),
                        Text('Manage Listing',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () => _share(context, item),
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: const BoxDecoration(
                      color: AuthColors.chip, shape: BoxShape.circle),
                  child: const Icon(Icons.share_outlined,
                      size: 20, color: AuthColors.navy),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SoldCard extends StatelessWidget {
  const _SoldCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    return AuthCard(
      radius: 32,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LotThumb(item),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(item.category ?? 'Marketplace',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13, color: AuthColors.muted)),
                        ),
                        const SizedBox(width: 10),
                        const Icon(Icons.circle,
                            size: 8, color: AuthColors.navy),
                        const SizedBox(width: 4),
                        const Text('Sold',
                            style: TextStyle(
                                fontSize: 13, color: AuthColors.navy)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: AppText.itemTitle,
                            height: 1.2,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(ItemCard.formatRwf(item.highestBid),
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w500,
                                    color: AuthColors.ink)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 3),
                          child: Text('final bid',
                              style: TextStyle(
                                  fontSize: 12.5, color: AuthColors.body)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PayoutScreen(itemId: item.id))),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FC),
                border: Border.all(color: AuthColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.inventory_2_outlined,
                      size: 20, color: AuthColors.ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: const TextStyle(
                            fontSize: 14.5, color: AuthColors.body),
                        children: [
                          const TextSpan(text: 'Buyer: '),
                          TextSpan(
                              text: item.highestBidderName ?? 'a bidder',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AuthColors.ink)),
                          TextSpan(
                              text:
                                  '  •  ${formatDateTime(item.closedEarlyAt ?? item.endTime)}'),
                        ],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('View Payout',
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: AuthColors.navy)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnsoldCard extends StatelessWidget {
  const _UnsoldCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _manage(context, item),
      child: AuthCard(
        radius: 32,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _LotThumb(item),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.category ?? 'Marketplace',
                      style: const TextStyle(
                          fontSize: 13, color: AuthColors.muted)),
                  const SizedBox(height: 4),
                  Text(item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: AppText.itemTitle,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                          color: AuthColors.ink)),
                  const SizedBox(height: 6),
                  Text(
                    item.bidCount == 0
                        ? 'No bids'
                        : 'Reserve not met • ${ItemCard.formatRwf(item.highestBid)}',
                    style:
                        const TextStyle(fontSize: 14, color: AuthColors.body),
                  ),
                  const SizedBox(height: 4),
                  const SoftChip('Unsold',
                      color: AuthColors.muted,
                      background: Color(0xFFE9ECF3),
                      fontSize: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
