import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart'
    show AuthButton, AuthCard, AuthColors, AuthOutlineButton;
import '../widgets/brand_ui.dart';
import '../widgets/confetti_burst.dart';
import '../widgets/item_card.dart';
import 'order_screen.dart';
import '../theme/app_theme.dart';

/// Body of the "Auction Ended" page. Same data, different view per person:
/// trophy, confetti and escrow details for the winner; a plain closed
/// summary for everyone else.
class AuctionEndedPanel extends StatelessWidget {
  const AuctionEndedPanel({super.key, required this.item});

  final Item item;

  void _openOrder(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => OrderScreen(itemId: item.id)));

  Future<void> _share(BuildContext context) async {
    final text =
        '${item.title} on Bidly - lot ${item.lotCode}, final bid ${ItemCard.formatRwf(item.highestBid)}.';
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Copied to clipboard.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthState>().uid;
    final won = item.isWonBy(uid);
    final isSeller = uid == item.sellerId;
    final price = ItemCard.formatRwf(item.highestBid);
    final early = item.boughtNow ? ' (bought with Buy Now)' : '';

    final String chip;
    final String blurb;
    if (won) {
      chip = 'AUCTION CONCLUDED • Won by You!';
      blurb = 'Pay within 48 hours to secure your item';
    } else if (item.isSold) {
      chip = 'AUCTION CONCLUDED • Sold';
      blurb = isSeller
          ? 'Sold to ${item.highestBidderName ?? 'the highest bidder'} for $price$early.'
          : 'Sold to ${item.highestBidderName ?? 'another bidder'} for $price$early.';
    } else {
      chip = 'AUCTION CONCLUDED • No sale';
      blurb = item.bidCount == 0
          ? (isSeller ? 'No one bid on your item.' : 'This item received no bids.')
          : 'The reserve price was not met, so the item was not sold.';
    }

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _hero(chip, blurb, won),
            const SizedBox(height: 18),
            _listingCard(context, won, price),
            if (won) ...[
              const SizedBox(height: 18),
              _escrow(price),
            ],
            const SizedBox(height: 14),
            _network(context),
            const SizedBox(height: 22),
            if (won) ...[
              AuthButton(
                label: 'Pay & Track Order',
                icon: Icons.receipt_long_outlined,
                iconFirst: true,
                onPressed: () => _openOrder(context),
              ),
              const SizedBox(height: 12),
            ] else if (isSeller && item.isSold) ...[
              AuthButton(
                label: 'Manage Order',
                icon: Icons.local_shipping_outlined,
                iconFirst: true,
                onPressed: () => _openOrder(context),
              ),
              const SizedBox(height: 12),
            ],
            AuthOutlineButton(
              label: 'Explore Live Auctions',
              icon: Icons.explore_outlined,
              onPressed: () =>
                  Navigator.of(context).popUntil((r) => r.isFirst),
            ),
          ],
        ),
        if (won) const Positioned.fill(child: ConfettiBurst(height: 260)),
      ],
    );
  }

  Widget _hero(String chip, String blurb, bool won) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: AuthColors.border),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE3EAFB), Color(0xFFF3F6FE)],
        ),
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: AuthColors.chip,
                  shape: BoxShape.circle,
                  border: Border.all(color: AuthColors.border),
                ),
                child: Icon(
                    won ? Icons.emoji_events : Icons.lock_clock_outlined,
                    size: 34,
                    color: AuthColors.navy),
              ),
              if (won)
                Positioned(
                  right: -6,
                  top: -4,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                        color: AuthColors.navy, shape: BoxShape.circle),
                    child: const Icon(Icons.auto_awesome,
                        size: 14, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SoftChip(chip,
              dotColor: AuthColors.navy, fontSize: 12.5, bold: false),
          const SizedBox(height: 10),
          const Text('Auction Concluded!',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: AppText.hero,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.8,
                  color: AuthColors.ink)),
          const SizedBox(height: 6),
          Text(blurb,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 16, height: 1.4, color: AuthColors.body)),
        ],
      ),
    );
  }

  Widget _listingCard(BuildContext context, bool won, String price) {
    final sold = item.isSold;
    return AuthCard(
      radius: 34,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: AspectRatio(
              aspectRatio: 1.75,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetImage(item.imageUrl, iconSize: 44),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xE61B2A55),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.circle,
                              size: 8, color: Color(0xFFE5384F)),
                          const SizedBox(width: 6),
                          Text(sold ? 'SOLD / CLOSED' : 'CLOSED',
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  letterSpacing: 0.4,
                                  color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text('Listing #${item.lotCode}',
                          style: const TextStyle(
                              fontSize: 13, color: AuthColors.ink)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('MARKETPLACE LISTING',
                        style: TextStyle(
                            fontSize: 12.5,
                            letterSpacing: 0.3,
                            color: AuthColors.body)),
                    const SizedBox(height: 2),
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
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(sold ? 'Winning Bid' : 'Final Bid',
                      style: const TextStyle(
                          fontSize: 13, color: AuthColors.body)),
                  Text(price,
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w500,
                          color: AuthColors.ink)),
                ],
              ),
            ],
          ),
          if (sold && item.highestBidderName != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AuthColors.chip,
                border: Border.all(color: AuthColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.stars, size: 20, color: AuthColors.ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(TextSpan(
                      style: const TextStyle(
                          fontSize: 16, height: 1.3, color: AuthColors.navy),
                      children: [
                        const TextSpan(
                            text: 'Won by ',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        TextSpan(
                            text: item.highestBidderName!,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600)),
                      ],
                    )),
                  ),
                  const Icon(Icons.check_circle_outline,
                      size: 20, color: AuthColors.muted),
                ],
              ),
            ),
          ],
          if (sold) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AuthColors.chip,
                border: Border.all(color: AuthColors.border),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.local_shipping_outlined,
                        size: 19, color: AuthColors.navy),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Order Fulfillment & Tracking',
                            style: TextStyle(
                                fontSize: AppText.section,
                                fontWeight: FontWeight.w500,
                                color: AuthColors.ink)),
                        SizedBox(height: 4),
                        Text(
                          'Give your delivery details when you pay, then message the seller and track the order here.',
                          style: TextStyle(
                              fontSize: 15,
                              height: 1.4,
                              color: AuthColors.body),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _escrow(String price) {
    return AuthCard(
      radius: 32,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          const Icon(Icons.verified_user_outlined,
              size: 28, color: AuthColors.ink),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('PAYMENT (DEMO)',
                    style: TextStyle(
                        fontSize: 12.5,
                        letterSpacing: 0.3,
                        color: AuthColors.body)),
                const SizedBox(height: 2),
                Text('To pay: $price',
                    style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 2),
                const Text(
                  'Pay within 48 hours • No money is charged in this demo',
                  style: TextStyle(
                      fontSize: 15, height: 1.35, color: AuthColors.body),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _network(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
                color: AuthColors.ink, shape: BoxShape.circle),
            child: const Icon(Icons.verified_outlined,
                size: 20, color: Colors.white),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bidly Auction Network',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                Text('Share this result',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: AuthColors.body)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _share(context),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFE9ECF3),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.share_outlined, size: 16, color: AuthColors.ink),
                  SizedBox(width: 6),
                  Text('Share',
                      style: TextStyle(fontSize: 14, color: AuthColors.ink)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
