import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../state/auction_state.dart';
import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart' show AuthColors, AuthOutlineButton;
import '../widgets/brand_ui.dart';
import '../widgets/countdown_text.dart';
import '../widgets/item_card.dart';
import '../widgets/lot_card.dart' show BrandAvatar;
import 'item_detail_screen.dart';
import '../theme/app_theme.dart';

/// First screen after a bid goes through: "You're in First Place!". It
/// follows the auction live, so if someone outbids you while it is open the
/// headline changes (and the outbid alert page opens on top).
class BidConfirmedScreen extends StatefulWidget {
  const BidConfirmedScreen({
    super.key,
    required this.itemId,
    required this.amount,
    required this.placedAt,
  });

  final String itemId;

  /// The bid that was just accepted.
  final int amount;
  final DateTime placedAt;

  @override
  State<BidConfirmedScreen> createState() => _BidConfirmedScreenState();
}

class _BidConfirmedScreenState extends State<BidConfirmedScreen> {
  late final Stream<Item?> _item;

  @override
  void initState() {
    super.initState();
    _item = context.read<AuctionState>().watchItem(widget.itemId);
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  String get _logged {
    final t = widget.placedAt.toLocal();
    final ms = t.millisecond.toString().padLeft(3, '0');
    return '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}.$ms ${t.timeZoneName}';
  }

  void _openAuction() => Navigator.of(context).pushReplacement(
        MaterialPageRoute(
            builder: (_) => ItemDetailScreen(itemId: widget.itemId)),
      );

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthState>().uid;
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: BrandAppBar(
        title: 'Bidly · Bid Confirmation',
        trailing: const BrandAvatar(),
      ),
      body: StreamBuilder<Item?>(
        stream: _item,
        builder: (context, snap) {
          final item = snap.data;
          if (item == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final leading = uid != null && item.highestBidderId == uid;
          return Column(
            children: [
              Expanded(child: _body(item, leading)),
              _bottomBar(),
            ],
          );
        },
      ),
    );
  }

  Widget _body(Item item, bool leading) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        Center(child: _badge(leading)),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: leading ? AuthColors.navy : const Color(0xFFE5384F),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(leading ? Icons.workspace_premium_outlined : Icons.trending_up,
                    size: 16, color: Colors.white),
                const SizedBox(width: 6),
                Text(
                    leading ? 'HIGHEST BIDDER • WINNING' : 'OUTBID • SOMEONE BID HIGHER',
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                        color: Colors.white)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(leading ? "You're in First Place!" : "You've been outbid",
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: AppText.hero,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.8,
                color: AuthColors.ink)),
        const SizedBox(height: 8),
        Text(
          leading
              ? 'Your bid was placed. You are the highest bidder for now.'
              : 'Another bidder just topped your bid. You can counter below.',
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 17, height: 1.45, color: AuthColors.body),
        ),
        const SizedBox(height: 18),
        _itemCard(item),
        const SizedBox(height: 10),
        _standing(item),
        const SizedBox(height: 10),
        _tiles(item),
        const SizedBox(height: 10),
        _receipt(item),
      ],
    );
  }

  Widget _badge(bool leading) => Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 86,
            height: 86,
            decoration: BoxDecoration(
              color: AuthColors.ink,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                    color: Color(0x331B2A55),
                    blurRadius: 16,
                    offset: Offset(0, 6)),
              ],
            ),
            child: const Icon(Icons.gavel, size: 38, color: Colors.white),
          ),
          Positioned(
            right: -4,
            bottom: 2,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: leading ? const Color(0xFF2E9E6B) : const Color(0xFFE5384F),
                shape: BoxShape.circle,
                border: Border.all(color: AuthColors.page, width: 3),
              ),
              child: Icon(leading ? Icons.check : Icons.priority_high,
                  size: 17, color: Colors.white),
            ),
          ),
        ],
      );

  Widget _itemCard(Item item) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            height: 84,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: NetImage(item.imageUrl)),
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: Text('Lot #${item.lotCode}',
                      style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          shadows: [Shadow(blurRadius: 4, color: Colors.black)])),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: AppText.itemTitle,
                        height: 1.15,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 4),
                Text('${item.category ?? 'Marketplace'} • ${item.sellerName}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, height: 1.3, color: AuthColors.body)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _standing(Item item) {
    final parts = ItemCard.formatRwf(widget.amount).split(' ');
    final reserve = item.reservePrice;
    final (text, color, icon) = reserve == null
        ? ('No Reserve', AuthColors.body, Icons.lock_open_outlined)
        : (item.reserveMet
            ? ('Reserve Price Met', const Color(0xFF2E7D5B), Icons.verified_outlined)
            : ('Reserve Not Met', const Color(0xFFB7791F), Icons.info_outline));
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      color: const Color(0xFFEAEFFB),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.circle, size: 9, color: Color(0xFF2E9E6B)),
              SizedBox(width: 8),
              Text('YOUR ACTIVE STANDING BID',
                  style: TextStyle(
                      fontSize: 14.5,
                      letterSpacing: 0.3,
                      color: AuthColors.body)),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(TextSpan(children: [
              TextSpan(
                  text: parts.first,
                  style: const TextStyle(
                      fontSize: 62,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -2,
                      color: AuthColors.ink)),
              const TextSpan(
                  text: ' RWF',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.ink)),
            ])),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              SoftChip(text,
                  icon: icon,
                  color: color,
                  background: Colors.white,
                  bold: false,
                  fontSize: 14),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tiles(Item item) {
    Widget tile(Widget child, {Color? bg}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            color: bg ?? const Color(0xFFF1F4FB),
            child: child,
          ),
        );
    const label = TextStyle(fontSize: 14, color: AuthColors.body);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tile(Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Next Minimum', style: label),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(ItemCard.formatRwf(item.minimumBid),
                    style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.ink)),
              ),
            ],
          )),
          const SizedBox(width: 2),
          tile(Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Live Room', style: label),
              const SizedBox(height: 4),
              Text('${item.bidCount}',
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.ink)),
              Text(item.bidCount == 1 ? 'Bid placed' : 'Bids placed',
                  style: const TextStyle(
                      fontSize: 15, color: AuthColors.ink)),
            ],
          )),
          const SizedBox(width: 2),
          tile(
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.access_time, size: 16, color: Colors.white),
                    SizedBox(width: 4),
                    Text('Time Left',
                        style: TextStyle(fontSize: 14, color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: CountdownText(
                    endTime: item.endTime,
                    style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w600,
                        color: Colors.white),
                  ),
                ),
              ],
            ),
            bg: AuthColors.navy,
          ),
        ],
      ),
    );
  }

  Widget _receipt(Item item) {
    return Container(
      padding: const EdgeInsets.all(14),
      color: const Color(0xFFEFF2F8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
                color: AuthColors.chip, shape: BoxShape.circle),
            child: const Icon(Icons.verified_user_outlined,
                size: 20, color: AuthColors.navy),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Bid Receipt',
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: AuthColors.ink)),
                    ),
                    Text('#${item.lotCode}',
                        style: const TextStyle(
                            fontSize: 14, color: AuthColors.muted)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${ItemCard.formatRwf(widget.amount)} bid recorded. Nothing is charged unless you win when the auction ends.',
                  style: const TextStyle(
                      fontSize: 17, height: 1.35, color: AuthColors.body),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.access_time,
                        size: 15, color: AuthColors.muted),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text('Logged: $_logged',
                          style: const TextStyle(
                              fontSize: 14, color: AuthColors.body)),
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

  Widget _bottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: AuthColors.page,
        border: Border(top: BorderSide(color: AuthColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: _openAuction,
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  color: AuthColors.navy,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x401B3A8C),
                        blurRadius: 14,
                        offset: Offset(0, 5)),
                  ],
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.gavel, size: 20, color: Colors.white),
                    SizedBox(width: 10),
                    Text('View Auction & Live Bids',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                            color: Colors.white)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            AuthOutlineButton(
              label: 'Keep Browsing Catalog Lots',
              icon: Icons.explore_outlined,
              tinted: true,
              onPressed: () =>
                  Navigator.of(context).popUntil((r) => r.isFirst),
            ),
          ],
        ),
      ),
    );
  }
}
