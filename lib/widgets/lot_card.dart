import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../repositories/market_repository.dart';
import '../state/auth_state.dart';
import 'auth_widgets.dart' show AuthColors;
import 'countdown_text.dart';
import 'item_card.dart' show ItemCard;
import 'user_avatar.dart';
import '../theme/app_theme.dart';

String formatRwf(int amount) => ItemCard.formatRwf(amount);

/// Round avatar used in the top bars (no profile photos yet, so an icon).
class BrandAvatar extends StatelessWidget {
  const BrandAvatar({super.key, this.size = 36, this.onTap});

  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return UserAvatar(size: size, onTap: onTap);
  }
}

/// Countdown pill drawn over a lot photo. Turns red in the last 5 minutes.
class TimerPill extends StatelessWidget {
  const TimerPill({super.key, required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final urgent = item.timeLeft < const Duration(minutes: 5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: urgent ? const Color(0xFFE5384F) : const Color(0xCC1B2A55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            urgent ? Icons.warning_amber_rounded : Icons.timer_outlined,
            size: 13,
            color: Colors.white,
          ),
          const SizedBox(width: 4),
          CountdownText(
            endTime: item.endTime,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.url);

  final String? url;

  @override
  Widget build(BuildContext context) {
    Widget placeholder(IconData i) => Container(
      color: AuthColors.field,
      alignment: Alignment.center,
      child: Icon(i, size: 36, color: AuthColors.muted),
    );
    if (url == null) return placeholder(Icons.image_outlined);
    return Image.network(
      url!,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => placeholder(Icons.broken_image_outlined),
    );
  }
}

/// Watchlist heart: shows and changes the same list as the auction page.
class _Heart extends StatefulWidget {
  const _Heart({super.key, required this.itemId, this.size = 34, this.plain = false});

  final String itemId;
  final double size;
  final bool plain;

  @override
  State<_Heart> createState() => _HeartState();
}

class _HeartState extends State<_Heart> {
  String? _uid;
  Stream<Set<String>>? _ids;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uid = context.read<AuthState>().uid;
    if (uid != null && uid != _uid) {
      _uid = uid;
      _ids = context.read<MarketRepository>().watchWatchlistIds(uid);
    }
  }

  Future<void> _toggle(bool saved) async {
    final uid = _uid;
    if (uid == null) return;
    final repo = context.read<MarketRepository>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      saved
          ? await repo.removeFromWatchlist(uid, widget.itemId)
          : await repo.addToWatchlist(uid, widget.itemId);
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Could not update your watchlist.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Set<String>>(
      stream: _ids,
      builder: (context, snap) {
        final saved = snap.data?.contains(widget.itemId) ?? false;
        final icon = Icon(
          saved ? Icons.favorite : Icons.favorite_border,
          size: widget.size * 0.5,
          color: saved ? const Color(0xFFE5384F) : AuthColors.ink,
        );
        return GestureDetector(
          onTap: () => _toggle(saved),
          child: widget.plain
              ? icon
              : Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: icon,
                ),
        );
      },
    );
  }
}

/// Large Home card: photo with badges, title, bidder line, current bid
/// panel and a "View & Bid" button.
class LotCard extends StatelessWidget {
  const LotCard({super.key, required this.item, required this.onTap});

  final Item item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final live = item.timeLeft < const Duration(hours: 1);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AuthColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F1B3A8C),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 1.85, // scales with the card on any screen width
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _Photo(item.imageUrl),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Row(
                        children: [
                          if (live) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE5384F),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 7,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'LIVE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          TimerPill(item: item),
                          if (item.bidCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xCC1B2A55),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${item.bidCount} bids',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: _Heart(key: ValueKey(item.id), itemId: item.id),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppText.itemTitle,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (item.hasBuyNow) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AuthColors.chip,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AuthColors.border),
                      ),
                      child: Text(
                        'Buy Now: ${formatRwf(item.buyNowPrice!)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AuthColors.navy,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Icon(
                        item.highestBidderName != null
                            ? Icons.person_outline
                            : Icons.verified_outlined,
                        size: 16,
                        color: AuthColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.highestBidderName != null
                              ? 'Highest bid by ${item.highestBidderName}'
                              : 'Seller: ${item.sellerName}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AuthColors.body,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              decoration: BoxDecoration(
                color: AuthColors.field,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AuthColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Current Bid',
                          style: TextStyle(
                            fontSize: 13,
                            color: AuthColors.body,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatRwf(item.highestBid),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AuthColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AuthColors.navy,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x401B3A8C),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.gavel, size: 16, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          'View & Bid',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact horizontal card used in the search results.
class LotRow extends StatelessWidget {
  const LotRow({super.key, required this.item, required this.onTap});

  final Item item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AuthColors.border),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                // ~27% of the screen: 84dp on small phones, up to 130dp.
                width: (MediaQuery.sizeOf(context).width * 0.27)
                    .clamp(84.0, 130.0),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Positioned, so the photo's "fill all the height" size
                    // is left out when IntrinsicHeight measures the row.
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: _Photo(item.imageUrl),
                      ),
                    ),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: TimerPill(item: item),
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
                          child: Text(
                            '@${item.sellerName}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AuthColors.muted,
                            ),
                          ),
                        ),
                        _Heart(
                          key: ValueKey(item.id),
                          itemId: item.id,
                          size: 28,
                          plain: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AuthColors.body,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Current Bid',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AuthColors.body,
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  formatRwf(item.highestBid),
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    color: AuthColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AuthColors.chip,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${item.bidCount} ${item.bidCount == 1 ? 'Bid' : 'Bids'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AuthColors.muted,
                            ),
                          ),
                        ),
                      ],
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
