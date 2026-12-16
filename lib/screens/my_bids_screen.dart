import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../state/my_bids_state.dart';
import '../utils/time_format.dart';
import '../widgets/auth_widgets.dart' show AuthCard, AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/countdown_text.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/item_card.dart';
import '../widgets/loading_view.dart';
import '../widgets/user_avatar.dart';
import 'item_detail_screen.dart';
import 'notifications_screen.dart';
import '../theme/app_theme.dart';

/// The bidder's history: Active / Won / Outbid-Lost, with a live summary.
class MyBidsScreen extends StatefulWidget {
  const MyBidsScreen({super.key});

  @override
  State<MyBidsScreen> createState() => _MyBidsScreenState();
}

class _MyBidsScreenState extends State<MyBidsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MyBidsState>();
    final ready = !state.loading && state.error == null;
    final active = ready ? state.active : const <MyBidEntry>[];
    final won = ready ? state.won : const <MyBidEntry>[];
    final other = ready ? state.outbidOrLost : const <MyBidEntry>[];
    String n(List l) => ready ? '${l.length}' : '…';

    Widget body;
    if (state.error != null) {
      body = ErrorView(message: state.error!, onRetry: state.retry);
    } else if (state.loading) {
      body = const LoadingView();
    } else {
      final entries = [active, won, other][_tab];
      final empty = [
        'No active bids.\nFind something on Home and place a bid.',
        "You haven't won any auctions yet.",
        'Nothing outbid or lost. Keep it up!',
      ][_tab];
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          if (_tab == 0 && active.isNotEmpty) ...[
            _Summary(
              total: active.length,
              leading: active
                  .where((e) => e.status == MyBidStatus.winning)
                  .length,
            ),
            const SizedBox(height: 14),
          ],
          if (entries.isEmpty)
            SizedBox(height: 260, child: EmptyView(icon: Icons.gavel, message: empty))
          else
            for (final e in entries) ...[
              MyBidCard(entry: e),
              const SizedBox(height: 14),
            ],
          const SizedBox(height: 4),
          _AlertsCard(state: state),
        ],
      );
    }

    return Scaffold(
      backgroundColor: AuthColors.page,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Header(outbidCount: state.outbid.length),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _Segments(
                index: _tab,
                labels: [
                  'Active (${n(active)})',
                  'Won (${n(won)})',
                  'Outbid / Lost (${n(other)})',
                ],
                onChanged: (i) => setState(() => _tab = i),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.outbidCount});

  final int outbidCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: AuthColors.page,
        border: Border(bottom: BorderSide(color: AuthColors.border)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset('assets/images/logo.png',
                width: 46, height: 46, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('My Bids',
                    style: TextStyle(
                        fontSize: AppText.pageTitle,
                        height: 1.1,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                Text('Bidly Auctions',
                    style: TextStyle(fontSize: 14, color: AuthColors.body)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Badge(
                isLabelVisible: outbidCount > 0,
                label: Text('$outbidCount'),
                child: const Icon(Icons.notifications_none,
                    size: 28, color: AuthColors.ink),
              ),
            ),
          ),
          const SizedBox(width: 6),
          const UserAvatar(size: 50, color: AuthColors.ink),
        ],
      ),
    );
  }
}

class _Segments extends StatelessWidget {
  const _Segments({
    required this.index,
    required this.labels,
    required this.onChanged,
  });

  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AuthColors.chip,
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
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index ? AuthColors.navy : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: i == index ? Colors.white : AuthColors.navy,
                        ),
                      ),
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

class _Summary extends StatelessWidget {
  const _Summary({required this.total, required this.leading});

  final int total;
  final int leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF2F8),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
                color: AuthColors.chip, shape: BoxShape.circle),
            child: const Icon(Icons.auto_graph, color: AuthColors.navy),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.circle, size: 9, color: AuthColors.ink),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '$total Active ${total == 1 ? 'Bid' : 'Bids'}',
                        style: const TextStyle(
                            fontSize: AppText.section,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Currently leading $leading ${leading == 1 ? 'item' : 'items'}',
                  style: const TextStyle(fontSize: 17, color: AuthColors.body),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFE2E6EF),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.access_time, size: 17, color: AuthColors.muted),
                SizedBox(width: 5),
                Text('Live',
                    style: TextStyle(fontSize: 15, color: AuthColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertsCard extends StatelessWidget {
  const _AlertsCard({required this.state});

  final MyBidsState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF2F8),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active_outlined,
              size: 28, color: AuthColors.navy),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bidly Outbid Alerts',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                Text(
                  'Instant outbid alerts enabled for all active lots',
                  style: TextStyle(
                      fontSize: 15, height: 1.3, color: AuthColors.body),
                ),
              ],
            ),
          ),
          Switch(
            value: state.alertsEnabled,
            activeTrackColor: const Color(0xFF2D3748),
            onChanged: state.setAlertsEnabled,
          ),
        ],
      ),
    );
  }
}

/// Card for one bid entry: look changes with where the bidder stands.
class MyBidCard extends StatelessWidget {
  const MyBidCard({super.key, required this.entry});

  final MyBidEntry entry;

  void _open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute(
            builder: (_) => ItemDetailScreen(itemId: entry.item.id)),
      );

  @override
  Widget build(BuildContext context) {
    final item = entry.item;
    final status = entry.status;
    final outbid = status == MyBidStatus.outbid;

    final (chipText, chipIcon, chipColor, chipBg) = switch (status) {
      MyBidStatus.winning => (
          'WINNING (HIGH BID)',
          Icons.verified,
          AuthColors.navy,
          AuthColors.chip
        ),
      MyBidStatus.outbid => (
          'OUTBID',
          Icons.arrow_upward,
          const Color(0xFFE5384F),
          const Color(0xFFFFE9EC)
        ),
      MyBidStatus.won => (
          'WON',
          Icons.emoji_events_outlined,
          const Color(0xFF2E7D5B),
          const Color(0xFFE5F4EC)
        ),
      MyBidStatus.lost => (
          'ENDED',
          Icons.lock_clock_outlined,
          AuthColors.muted,
          const Color(0xFFE9ECF3)
        ),
    };

    return GestureDetector(
      onTap: () => _open(context),
      child: AuthCard(
        radius: 30,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                      width: 78, height: 78, child: NetImage(item.imageUrl)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: SoftChip(chipText,
                                  icon: chipIcon,
                                  color: chipColor,
                                  background: chipBg,
                                  fontSize: 12.5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (outbid && !item.isClosed)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CountdownText(
                                  endTime: item.endTime,
                                  style: const TextStyle(
                                      fontSize: 14, color: AuthColors.body),
                                ),
                                const Text(' left',
                                    style: TextStyle(
                                        fontSize: 14,
                                        color: AuthColors.body)),
                              ],
                            )
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: AppText.itemTitle,
                              height: 1.2,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.ink)),
                      const SizedBox(height: 3),
                      Text(
                        'Lot #${item.lotCode.substring(3)} • ${item.category ?? 'Marketplace'}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5, color: AuthColors.body),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _panel(item),
            const SizedBox(height: 14),
            if (outbid && !item.isClosed)
              Row(
                children: [
                  GestureDetector(
                    onTap: () => _open(context),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Text('View Lot',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.ink)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _open(context),
                      child: Container(
                        height: 54,
                        decoration: BoxDecoration(
                          color: AuthColors.navy,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add_circle_outline,
                                size: 22, color: Colors.white),
                            const SizedBox(width: 8),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Raise Bid to ${ItemCard.formatRwf(item.minimumBid)}',
                                  style: const TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  const Icon(Icons.groups_outlined,
                      size: 20, color: AuthColors.muted),
                  const SizedBox(width: 8),
                  Text('${item.bidCount} total bids',
                      style: const TextStyle(
                          fontSize: 15, color: AuthColors.body)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => _open(context),
                    child: const Row(
                      children: [
                        Text('View Lot',
                            style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w500,
                                color: AuthColors.navy)),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_forward,
                            size: 19, color: AuthColors.navy),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _panel(Item item) {
    const label = TextStyle(fontSize: 14.5, color: AuthColors.body);
    const big = TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.5,
        color: AuthColors.ink);
    final box = BoxDecoration(
      color: const Color(0xFFF1F4FB),
      border: Border.all(color: AuthColors.border.withValues(alpha: 0.6)),
    );

    if (entry.status == MyBidStatus.outbid) {
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: box,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Current High Bid', style: label),
                const Spacer(),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(ItemCard.formatRwf(item.highestBid),
                        style: big),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.trending_up,
                    size: 20, color: Color(0xFFE08A1E)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(TextSpan(
                    style: const TextStyle(
                        fontSize: 17, color: AuthColors.body),
                    children: [
                      const TextSpan(text: 'You were outbid by '),
                      TextSpan(
                          text: item.highestBidderName ?? 'another bidder',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AuthColors.ink)),
                    ],
                  )),
                ),
              ],
            ),
          ],
        ),
      );
    }

    Widget cell(String title, Widget value, {IconData? icon}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: AuthColors.ink),
                    const SizedBox(width: 4),
                  ],
                  Flexible(child: Text(title, style: label)),
                ]),
                const SizedBox(height: 2),
                value,
              ],
            ),
          ),
        );

    final closed = entry.status == MyBidStatus.won ||
        entry.status == MyBidStatus.lost;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: box,
      child: IntrinsicHeight(
        child: Row(
          children: [
            cell(
              closed && entry.status == MyBidStatus.won
                  ? 'Winning Bid'
                  : 'Your Bid',
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                    ItemCard.formatRwf(entry.status == MyBidStatus.won
                        ? item.highestBid
                        : entry.myTopBid),
                    style: big),
              ),
            ),
            const VerticalDivider(width: 1, color: AuthColors.border),
            cell(
              closed ? 'Ended' : 'Time Left',
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: closed
                    ? Text(formatDateTime(item.closedEarlyAt ?? item.endTime),
                        style: big)
                    : Row(children: [
                        CountdownText(endTime: item.endTime, style: big),
                        const Text(' left', style: big),
                      ]),
              ),
              icon: closed ? null : Icons.timer_outlined,
            ),
          ],
        ),
      ),
    );
  }
}
