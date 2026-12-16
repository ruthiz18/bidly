import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../models/listing_draft.dart';
import '../state/auction_state.dart';
import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart' show AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/item_card.dart';
import '../widgets/lot_card.dart' show BrandAvatar;
import 'listing_success_screen.dart';
import '../theme/app_theme.dart';

/// Listing step 2 of 3: shows the listing as buyers will see it, with the
/// terms, and publishes it.
class ListingPreviewScreen extends StatefulWidget {
  const ListingPreviewScreen({super.key, required this.draft});

  final ListingDraft draft;

  @override
  State<ListingPreviewScreen> createState() => _ListingPreviewScreenState();
}

class _ListingPreviewScreenState extends State<ListingPreviewScreen> {
  bool _agreed = false;
  bool _showAgreeError = false;
  bool _saving = false;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  ListingDraft get d => widget.draft;

  Future<void> _publish() async {
    if (!_agreed) {
      setState(() => _showAgreeError = true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Tick the Seller Declaration box to publish.')));
      // The box is near the end of the page: bring it into view.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      });
      return;
    }
    final auth = context.read<AuthState>();
    final auction = context.read<AuctionState>();
    final uid = auth.uid;
    if (uid == null) return;

    setState(() => _saving = true);
    try {
      final end = d.endsAt();
      final id = await auction.createItem(
        Item(
          id: '',
          sellerId: uid,
          sellerName: auth.user?.name ?? 'Seller',
          title: d.title,
          description: d.story,
          imageUrl: d.primaryPhoto,
          imageUrls: d.photoUrls,
          startingPrice: d.startingPrice,
          highestBid: d.startingPrice,
          buyNowPrice: d.buyNowPrice,
          reservePrice: d.reservePrice,
          category: d.category,
          condition: d.condition,
          fulfillment: d.fulfillment,
          endTime: end,
        ),
      );
      if (!mounted) return;
      // Replace the whole flow so Back never returns to a filled form.
      final nav = Navigator.of(context);
      nav.pop(); // preview
      nav.pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              ListingSuccessScreen(itemId: id, draft: d, endTime: end),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not publish your item. Please try again.'),
        ),
      );
    }
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  String _endsText(DateTime t) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return 'Ends ${days[t.weekday - 1]} $h:${_two(t.minute)} ${t.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    final end = d.endsAt();
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: BrandAppBar(
        title: 'Listing Preview · Bidly',
        centered: true,
        trailing: const BrandAvatar(),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                _infoCard(),
                const SizedBox(height: 18),
                const Row(
                  children: [
                    Icon(Icons.circle, size: 8, color: AuthColors.chip),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text('PUBLIC CATALOG MOCKUP',
                          style: TextStyle(
                              fontSize: 13,
                              letterSpacing: 0.3,
                              color: AuthColors.body)),
                    ),
                    SoftChip('Live Simulator',
                        fontSize: 12,
                        bold: false,
                        color: AuthColors.muted,
                        background: Color(0xFFE9ECF3)),
                  ],
                ),
                const SizedBox(height: 10),
                _mockCard(),
                const SizedBox(height: 20),
                const Text('Listing Specifications',
                    style: TextStyle(
                        fontSize: AppText.section,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 10),
                _specs(end),
                const SizedBox(height: 16),
                _guarantee(),
              ],
            ),
          ),
          _bottomBar(),
        ],
      ),
    );
  }

  Widget _infoCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AuthColors.chip,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
                color: Color(0xFF7A869F), shape: BoxShape.circle),
            child: const Icon(Icons.visibility_outlined, color: Colors.white),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Listing Preview',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                SizedBox(height: 2),
                Text(
                  'Verify all listing terms before publishing to the marketplace. This is how prospective buyers will view your lot.',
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

  Widget _mockCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AuthColors.border),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F1B3A8C), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(
              aspectRatio: 1.3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetImage(d.primaryPhoto, iconSize: 44),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: _overlayChip(Icons.label_outline, 'LOT #NEW'),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: _overlayChip(Icons.timer_outlined,
                        'Ends in ${d.durationDays} ${d.durationDays == 1 ? 'day' : 'days'}'),
                  ),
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
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.photo_camera_outlined,
                              size: 14, color: AuthColors.ink),
                          const SizedBox(width: 6),
                          Text(d.category,
                              style: const TextStyle(
                                  fontSize: 13, color: AuthColors.ink)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.title,
                    style: const TextStyle(
                        fontSize: AppText.itemTitle,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 6),
                Text(d.story,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, height: 1.4, color: AuthColors.body)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              color: AuthColors.field,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: AuthColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Starting Bid',
                          style: TextStyle(
                              fontSize: 13, color: AuthColors.body)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(ItemCard.formatRwf(d.startingPrice),
                            style: const TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w500,
                                color: AuthColors.ink)),
                      ),
                    ],
                  ),
                ),
                if (d.buyNowPrice != null)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Buy Now Option',
                            style: TextStyle(
                                fontSize: 13, color: AuthColors.body)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(ItemCard.formatRwf(d.buyNowPrice!),
                              style: const TextStyle(
                                  fontSize: 19, color: AuthColors.body)),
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

  Widget _overlayChip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xCC1B2A55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 5),
            Text(text,
                style: const TextStyle(fontSize: 12.5, color: Colors.white)),
          ],
        ),
      );

  Widget _row(IconData icon, String label, Widget value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 21, color: AuthColors.ink),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 15.5, color: AuthColors.body)),
            ),
            Expanded(
              flex: 4,
              child: Align(alignment: Alignment.centerRight, child: value),
            ),
          ],
        ),
      );

  Widget _specs(DateTime end) {
    const valueStyle =
        TextStyle(fontSize: 15.5, color: AuthColors.ink);
    String rwf(int n) => ItemCard.formatRwf(n);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AuthColors.border),
      ),
      child: Column(
        children: [
          _row(Icons.payments_outlined, 'Starting Price',
              Text(rwf(d.startingPrice), style: valueStyle)),
          if (d.reservePrice != null)
            _row(Icons.lock_outline, 'Reserve Price',
                Text('${rwf(d.reservePrice!)} (Confidential)',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                        fontSize: 15.5, color: AuthColors.navy))),
          if (d.buyNowPrice != null)
            _row(Icons.shopping_bag_outlined, 'Instant Buy Now',
                Text(rwf(d.buyNowPrice!), style: valueStyle)),
          _row(
            Icons.event_available_outlined,
            'Auction Duration',
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${d.durationDays} ${d.durationDays == 1 ? 'Day' : 'Days'}',
                    style: valueStyle),
                Text(_endsText(end),
                    style: const TextStyle(
                        fontSize: 12.5, color: AuthColors.body)),
              ],
            ),
          ),
          _row(
            Icons.local_shipping_outlined,
            'Fulfillment & Shipping',
            Text(d.fulfillment,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 14, color: AuthColors.ink)),
          ),
          const SizedBox(height: 4),
          _fees(),
        ],
      ),
    );
  }

  Widget _fees() {
    const label = TextStyle(fontSize: 14, color: AuthColors.body);
    const val = TextStyle(fontSize: 14.5, color: AuthColors.ink);
    Widget line(String a, String b, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(
                child: Text(a,
                    style: bold
                        ? const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AuthColors.ink)
                        : label),
              ),
              Text(b,
                  style: bold
                      ? const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AuthColors.ink)
                      : val),
            ],
          ),
        );
    String rwf(int n) => ItemCard.formatRwf(n);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AuthColors.chip,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AuthColors.border),
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Expanded(
                child: Text('BIDLY SELLER FEE\nSTRUCTURE',
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        letterSpacing: 0.3,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
              ),
              Icon(Icons.verified_user_outlined,
                  size: 15, color: AuthColors.muted),
              SizedBox(width: 4),
              Text('Demo only\nnot charged',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 11.5, height: 1.2, color: AuthColors.body)),
            ],
          ),
          const SizedBox(height: 8),
          line('Final Value Marketplace Fee', '5.0%'),
          line('Secure Payment Processing', '2.9% + 400 RWF'),
          line('Estimated Platform Fee', rwf(ListingDraft.platformFee)),
          const Divider(height: 14, color: AuthColors.border),
          line(
            d.reservePrice != null
                ? 'Est. Net Payout (at Reserve)'
                : 'Est. Net Payout (at Starting Bid)',
            '~${rwf(d.netPayout < 0 ? 0 : d.netPayout)}',
            bold: true,
          ),
        ],
      ),
    );
  }

  Widget _guarantee() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
            color: _showAgreeError
                ? Theme.of(context).colorScheme.error
                : AuthColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: Checkbox(
              value: _agreed,
              activeColor: AuthColors.navy,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4)),
              onChanged: (v) => setState(() {
                _agreed = v ?? false;
                _showAgreeError = false;
              }),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Seller Declaration',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 4),
                const Text(
                  'By publishing, you confirm that you have this item and that your description is accurate.',
                  style: TextStyle(
                      fontSize: 15, height: 1.4, color: AuthColors.body),
                ),
                if (_showAgreeError)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Please accept to publish.',
                        style: TextStyle(
                            fontSize: 12.5,
                            color: Theme.of(context).colorScheme.error)),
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
        color: Colors.white,
        border: Border(top: BorderSide(color: AuthColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            GestureDetector(
              onTap: _saving ? null : () => Navigator.of(context).maybePop(),
              child: Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: const Color(0xFFE9ECF3),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18, color: AuthColors.ink),
                    SizedBox(width: 6),
                    Text('Edit',
                        style: TextStyle(
                            fontSize: 16, color: AuthColors.ink)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: _saving ? null : _publish,
                child: Container(
                  height: 56,
                  alignment: Alignment.center,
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
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Colors.white))
                      : const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              Text('Publish Live Auction on Bidly',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white)),
                              SizedBox(width: 8),
                              Icon(Icons.rocket_launch_outlined,
                                  size: 18, color: Colors.white),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
