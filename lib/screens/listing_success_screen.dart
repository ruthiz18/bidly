import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/item.dart';
import '../models/listing_draft.dart';
import '../widgets/auth_widgets.dart'
    show AuthButton, AuthColors, AuthOutlineButton;
import '../widgets/brand_ui.dart';
import '../widgets/confetti_burst.dart';
import '../widgets/item_card.dart';
import '../widgets/lot_card.dart' show BrandAvatar;
import 'sale_detail_screen.dart';
import '../theme/app_theme.dart';

/// Listing step 3 of 3: shown after a listing is published.
class ListingSuccessScreen extends StatelessWidget {
  const ListingSuccessScreen({
    super.key,
    required this.itemId,
    required this.draft,
    required this.endTime,
  });

  final String itemId;
  final ListingDraft draft;
  final DateTime endTime;

  String get _lot => Item.lotCodeFor(itemId);

  static String _two(int n) => n.toString().padLeft(2, '0');

  String _remaining() {
    final d = endTime.difference(DateTime.now());
    final h = d.inHours;
    return '$h h : ${_two(d.inMinutes % 60)}m';
  }

  String _endsText() {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final h = endTime.hour % 12 == 0 ? 12 : endTime.hour % 12;
    return 'Ends ${days[endTime.weekday - 1]} $h ${endTime.hour >= 12 ? 'PM' : 'AM'}';
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(
      text:
          'Check out "${draft.title}" live on Bidly (Lot #$_lot) — starting at ${ItemCard.formatRwf(draft.startingPrice)}.',
    ));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied. Paste it anywhere to share.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: BrandAppBar(
        title: 'Listing Live · Bidly',
        centered: true,
        trailing: const BrandAvatar(),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: ConfettiBurst(height: 300)),
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 28),
            children: [
              Center(
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: AuthColors.ink,
                    shape: BoxShape.circle,
                    border: Border.all(color: AuthColors.border, width: 6),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x331B3A8C),
                          blurRadius: 24,
                          offset: Offset(0, 8)),
                    ],
                  ),
                  child: const Icon(Icons.check_circle_outline,
                      size: 54, color: Colors.white),
                ),
              ),
              const SizedBox(height: 16),
              const Center(
                child: SoftChip('Bidly Live Marketplace',
                    icon: Icons.auto_awesome,
                    color: AuthColors.body,
                    bold: false,
                    fontSize: 13,
                    background: Color(0xFFE9ECF3)),
              ),
              const SizedBox(height: 14),
              const Text('Your Lot is Live on Bidly!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: AppText.hero,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.8,
                      color: AuthColors.ink)),
              const SizedBox(height: 10),
              Text(
                'Lot #$_lot: ${draft.title} is now live and accepting bids on Bidly.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16, height: 1.45, color: AuthColors.body),
              ),
              const SizedBox(height: 26),
              _statusCard(),
              const SizedBox(height: 22),
              _boost(context),
              const SizedBox(height: 18),
              _next(),
              const SizedBox(height: 22),
              AuthButton(
                label: 'View in Live Feed',
                onPressed: () =>
                    Navigator.of(context).popUntil((r) => r.isFirst),
              ),
              const SizedBox(height: 10),
              AuthOutlineButton(
                label: 'Go to My Sales Dashboard',
                icon: Icons.dashboard_outlined,
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => SaleDetailScreen(itemId: itemId),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AuthColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(8, 4, 0, 10),
            child: Row(
              children: [
                Icon(Icons.circle, size: 9, color: AuthColors.ink),
                SizedBox(width: 10),
                Text('Status: Live in Marketplace',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            color: const Color(0xFFF1F4FB),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                      width: 62,
                      height: 62,
                      child: NetImage(draft.primaryPhoto)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Lot #$_lot • ${draft.category}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, color: AuthColors.body)),
                      Text(draft.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: AppText.itemTitle,
                              height: 1.2,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.ink)),
                      const Text('Peer-to-peer listing',
                          style: TextStyle(
                              fontSize: 12, color: AuthColors.body)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  color: const Color(0xFFF1F4FB),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Current High Bid',
                          style: TextStyle(
                              fontSize: 13, color: AuthColors.body)),
                      const SizedBox(height: 4),
                      Text(_commasOf(draft.startingPrice),
                          style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.ink)),
                      const Text('RWF (Starting)',
                          style: TextStyle(
                              fontSize: 12, color: AuthColors.body)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  color: const Color(0xFFF1F4FB),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Time Remaining',
                          style: TextStyle(
                              fontSize: 13, color: AuthColors.body)),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(_remaining(),
                            style: const TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w500,
                                color: AuthColors.ink)),
                      ),
                      Text(_endsText(),
                          style: const TextStyle(
                              fontSize: 12, color: AuthColors.body)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _commasOf(int n) => ItemCard.formatRwf(n).replaceAll(' RWF', '');

  Widget _boost(BuildContext context) {
    Widget btn(IconData icon, String label) => GestureDetector(
          onTap: () => _copy(context),
          child: Container(
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFE9ECF3),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: AuthColors.ink),
                const SizedBox(width: 8),
                Text(label,
                    style: const TextStyle(
                        fontSize: 16, color: AuthColors.ink)),
              ],
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AuthColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AuthColors.chip,
                child: Icon(Icons.campaign_outlined,
                    size: 20, color: AuthColors.navy),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Boost Your Bids',
                        style: TextStyle(
                            fontSize: AppText.section,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                    Text(
                      'Shared listings tend to attract more bids in the first hour.',
                      style: TextStyle(
                          fontSize: 15, height: 1.35, color: AuthColors.body),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          btn(Icons.link, 'Copy Lot Link'),
          const SizedBox(height: 8),
          btn(Icons.forum_outlined, 'Share to Discord / Chat'),
        ],
      ),
    );
  }

  Widget _next() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: const Color(0xFFEFF2F8),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.info, size: 20, color: AuthColors.muted),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('What happens next?',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                SizedBox(height: 4),
                Text(
                  'You will see new bids on your listing as they are placed, and the auction ends automatically at the closing time or immediately via Buy Now. After the sale, follow the order from My Sales.',
                  style: TextStyle(
                      fontSize: 15, height: 1.4, color: AuthColors.body),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
