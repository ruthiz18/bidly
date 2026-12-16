import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../state/auction_state.dart';
import '../state/auth_state.dart';
import '../state/my_bids_state.dart';
import '../utils/time_format.dart';
import '../widgets/auth_widgets.dart' show AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/countdown_text.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/item_card.dart';
import '../widgets/loading_view.dart';
import '../widgets/lot_card.dart' show BrandAvatar;
import 'item_detail_screen.dart';
import 'sale_detail_screen.dart';
import '../theme/app_theme.dart';

enum _Kind { outbid, won, ending, listing }

class _Note {
  const _Note(this.kind, this.item, {this.myTopBid});

  final _Kind kind;
  final Item item;
  final int? myTopBid;

  /// Stable per kind + item, so "read" survives list changes.
  String get id => '${kind.name}:${item.id}';
}

/// Activity stream, built from the user's bids and listings (no server
/// push): outbid alerts, wins, auctions about to close and listing activity.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Stream<List<Item>>? _mine;
  String? _uid;
  int _filter = 0; // 0 all, 1 outbid, 2 won, 3 listings
  final Set<String> _read = {};

  List<_Note> _notes(MyBidsState bids, List<Item> mine) {
    final out = <_Note>[
      for (final e in bids.outbid)
        _Note(_Kind.outbid, e.item, myTopBid: e.myTopBid),
      for (final e in bids.active)
        if (e.status == MyBidStatus.winning &&
            e.item.timeLeft < const Duration(hours: 1))
          _Note(_Kind.ending, e.item),
      for (final e in bids.won) _Note(_Kind.won, e.item),
      for (final i in mine)
        if (!i.isClosed && i.bidCount > 0) _Note(_Kind.listing, i),
    ];
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthState>().uid;
    final bids = context.watch<MyBidsState>();
    if (uid != null && (_mine == null || _uid != uid)) {
      _uid = uid;
      _mine = context.read<AuctionState>().watchMine(uid);
    }

    Widget body;
    if (bids.error != null) {
      body = ErrorView(message: bids.error!, onRetry: bids.retry);
    } else if (bids.loading) {
      body = const LoadingView();
    } else {
      body = StreamBuilder<List<Item>>(
        stream: _mine,
        builder: (context, snap) {
          final notes = _notes(bids, snap.data ?? const []);
          final shown = notes.where((n) {
            switch (_filter) {
              case 1:
                return n.kind == _Kind.outbid;
              case 2:
                return n.kind == _Kind.won;
              case 3:
                return n.kind == _Kind.listing;
              default:
                return true;
            }
          }).toList();
          int count(bool Function(_Note) t) => notes.where(t).length;
          final unread = notes.where((n) => !_read.contains(n.id)).length;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChip('All', notes.length, _filter == 0,
                          () => setState(() => _filter = 0)),
                      _FilterChip(
                          'Outbid',
                          count((n) => n.kind == _Kind.outbid),
                          _filter == 1,
                          () => setState(() => _filter = 1),
                          hot: true),
                      _FilterChip(
                          'Auctions Won',
                          count((n) => n.kind == _Kind.won),
                          _filter == 2,
                          () => setState(() => _filter = 2)),
                      _FilterChip(
                          'My Listings',
                          count((n) => n.kind == _Kind.listing),
                          _filter == 3,
                          () => setState(() => _filter = 3)),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                child: Row(
                  children: [
                    const Icon(Icons.circle, size: 8, color: AuthColors.navy),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('ACTIVITY STREAM',
                          style: TextStyle(
                              fontSize: 14,
                              letterSpacing: 0.3,
                              color: AuthColors.navy)),
                    ),
                    GestureDetector(
                      onTap: unread == 0
                          ? null
                          : () => setState(
                              () => _read.addAll(notes.map((n) => n.id))),
                      child: Row(
                        children: [
                          Icon(Icons.done_all,
                              size: 17,
                              color: unread == 0
                                  ? AuthColors.muted
                                  : AuthColors.navy),
                          const SizedBox(width: 4),
                          Text('Mark all read',
                              style: TextStyle(
                                  fontSize: 13.5,
                                  color: unread == 0
                                      ? AuthColors.muted
                                      : AuthColors.navy)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? const EmptyView(
                        icon: Icons.notifications_none,
                        message:
                            "You're all caught up.\nOutbid alerts, wins and listing activity show here.",
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        children: [
                          for (final n in shown) ...[
                            _NoteCard(
                              note: n,
                              unread: !_read.contains(n.id),
                              onOpen: () {
                                setState(() => _read.add(n.id));
                                Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => n.kind == _Kind.listing
                                      ? SaleDetailScreen(itemId: n.item.id)
                                      : ItemDetailScreen(itemId: n.item.id),
                                ));
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                        ],
                      ),
              ),
            ],
          );
        },
      );
    }

    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: BrandAppBar(
        title: 'Notifications',
        badge: const LogoBadge(size: 38),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.notifications_none,
                size: 26, color: AuthColors.ink),
            const SizedBox(width: 12),
            const BrandAvatar(size: 40),
          ],
        ),
      ),
      body: body,
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip(this.label, this.count, this.on, this.onTap,
      {this.hot = false});

  final String label;
  final int count;
  final bool on;
  final VoidCallback onTap;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: on ? AuthColors.navy : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? AuthColors.navy : AuthColors.border),
          ),
          child: Row(
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: on ? Colors.white : AuthColors.ink)),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: on
                      ? Colors.white.withValues(alpha: 0.2)
                      : (hot
                          ? const Color(0xFFFFE9EC)
                          : const Color(0xFFE9EEFC)),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('$count',
                    style: TextStyle(
                        fontSize: 13,
                        color: on
                            ? Colors.white
                            : (hot
                                ? const Color(0xFFE5384F)
                                : AuthColors.navy))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.unread,
    required this.onOpen,
  });

  final _Note note;
  final bool unread;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final item = note.item;
    final red = const Color(0xFFE5384F);

    final (chipText, chipIcon, chipColor, chipBg, badgeIcon, badgeBg) =
        switch (note.kind) {
      _Kind.outbid => (
          'Outbid Alert',
          Icons.circle,
          red,
          const Color(0xFFFFE9EC),
          Icons.gavel,
          const Color(0xFFFFE9EC)
        ),
      _Kind.won => (
          'Auction Won',
          Icons.gavel,
          AuthColors.navy,
          AuthColors.chip,
          Icons.emoji_events_outlined,
          AuthColors.chip
        ),
      _Kind.ending => (
          'Ending Soon',
          Icons.hourglass_bottom,
          AuthColors.body,
          const Color(0xFFE9ECF3),
          Icons.access_time,
          AuthColors.ink
        ),
      _Kind.listing => (
          'Your Listing Active',
          Icons.trending_up,
          AuthColors.body,
          const Color(0xFFE9ECF3),
          Icons.storefront_outlined,
          AuthColors.ink
        ),
    };

    final title = switch (note.kind) {
      _Kind.outbid => 'Outbid on ${item.title}!',
      _Kind.won => 'You won ${item.title}!',
      _Kind.ending => item.title,
      _Kind.listing =>
        '${item.title} reached ${ItemCard.formatRwf(item.highestBid)}!',
    };

    const base = TextStyle(fontSize: 16, height: 1.4, color: AuthColors.body);
    const strong = TextStyle(
        fontSize: 16,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: AuthColors.ink);
    final strongRed = strong.copyWith(color: red);

    final Widget message = switch (note.kind) {
      _Kind.outbid => Text.rich(TextSpan(style: base, children: [
          TextSpan(
              text: item.highestBidderName ?? 'Another bidder',
              style: const TextStyle(
                  fontWeight: FontWeight.w600, color: AuthColors.ink)),
          const TextSpan(text: ' placed a bid of '),
          TextSpan(text: ItemCard.formatRwf(item.highestBid), style: strongRed),
          const TextSpan(text: '. Counter before it closes.'),
        ])),
      _Kind.won => Text.rich(TextSpan(style: base, children: [
          const TextSpan(text: 'Winning bid: '),
          TextSpan(text: ItemCard.formatRwf(item.highestBid), style: strong),
          const TextSpan(text: '. Tap to arrange pickup or delivery.'),
        ])),
      _Kind.ending => Text.rich(TextSpan(style: base, children: [
          const TextSpan(text: 'Current highest bid is '),
          TextSpan(
              text: ItemCard.formatRwf(item.highestBid),
              style: strong.copyWith(color: AuthColors.navy)),
          const TextSpan(text: ' (You are winning!).'),
        ])),
      _Kind.listing => Text.rich(TextSpan(style: base, children: [
          TextSpan(text: '${item.bidCount} bids so far. Auction ends in '),
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: CountdownText(endTime: item.endTime, style: strong),
          ),
          const TextSpan(text: '.'),
        ])),
    };

    final when = switch (note.kind) {
      _Kind.won => agoText(item.closedEarlyAt ?? item.endTime),
      _Kind.listing => '${item.bidCount} bids',
      _ => 'live',
    };

    return GestureDetector(
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AuthColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 80,
                  height: 80,
                  child: Stack(
                    clipBehavior: Clip.none,
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: NetImage(item.imageUrl)),
                      Positioned(
                        left: -6,
                        top: -6,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: badgeBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(badgeIcon,
                              size: 14,
                              color: badgeBg == AuthColors.ink
                                  ? Colors.white
                                  : (note.kind == _Kind.outbid
                                      ? red
                                      : AuthColors.navy)),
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
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: SoftChip(chipText,
                                  icon: chipIcon,
                                  color: chipColor,
                                  background: chipBg,
                                  fontSize: 12.5,
                                  bold: false),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(when,
                              style: const TextStyle(
                                  fontSize: 13, color: AuthColors.body)),
                          const SizedBox(width: 6),
                          Icon(Icons.circle,
                              size: 9,
                              color: unread
                                  ? AuthColors.ink
                                  : const Color(0xFFD5D9E4)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(title,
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
            const SizedBox(height: 8),
            message,
            const SizedBox(height: 12),
            _footer(context),
          ],
        ),
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final item = note.item;
    Widget box(Widget child) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF2F8),
            border: Border.all(color: AuthColors.border),
          ),
          child: child,
        );

    switch (note.kind) {
      case _Kind.outbid:
        return box(Row(
          children: [
            const Icon(Icons.timer_outlined,
                size: 18, color: Color(0xFFE5384F)),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Closes ${formatDateTime(item.endTime)}',
                  style: const TextStyle(
                      fontSize: 13.5, color: AuthColors.ink)),
            ),
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ItemDetailScreen(itemId: item.id))),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AuthColors.navy,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                    'Counter Bid (${ItemCard.formatRwf(item.minimumBid)}) →',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.white)),
              ),
            ),
          ],
        ));
      case _Kind.won:
        return box(Row(
          children: [
            const Icon(Icons.local_shipping_outlined,
                size: 18, color: AuthColors.ink),
            const SizedBox(width: 8),
            Expanded(
              child: Text(item.fulfillment ?? 'Delivery arranged with seller',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13.5, color: AuthColors.ink)),
            ),
            const SizedBox(width: 8),
            const Text('View Lot',
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AuthColors.navy)),
          ],
        ));
      case _Kind.ending:
        return box(Row(
          children: [
            const Icon(Icons.timer_outlined,
                size: 18, color: AuthColors.ink),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                children: [
                  CountdownText(
                      endTime: item.endTime,
                      style: const TextStyle(
                          fontSize: 13.5, color: AuthColors.ink)),
                  const Text(' left',
                      style:
                          TextStyle(fontSize: 13.5, color: AuthColors.ink)),
                ],
              ),
            ),
            Text('${item.bidCount} bids',
                style: const TextStyle(
                    fontSize: 13.5, color: AuthColors.body)),
          ],
        ));
      case _Kind.listing:
        return box(Row(
          children: [
            const Icon(Icons.verified_outlined,
                size: 18, color: AuthColors.ink),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  item.reservePrice == null
                      ? 'Listing live'
                      : (item.reserveMet
                          ? 'Reserve Price Met'
                          : 'Reserve Not Met'),
                  style: const TextStyle(
                      fontSize: 13.5, color: AuthColors.ink)),
            ),
            const Text('View Bids ›',
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AuthColors.navy)),
          ],
        ));
    }
  }
}
