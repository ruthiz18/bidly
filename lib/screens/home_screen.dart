import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auction_state.dart';
import '../state/my_bids_state.dart';
import '../widgets/auth_widgets.dart' show AuthColors;
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/loading_view.dart';
import '../widgets/lot_card.dart';
import 'item_detail_screen.dart';
import 'outbid_alert_host.dart' show openOutbidAlert;
import 'search_screen.dart';
import '../theme/app_theme.dart';

/// Live auctions. Four states: loading, error, empty, data.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.onOpenProfile});

  /// Lets the avatar jump to the Profile tab.
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AuctionState>();
    // Auctions where someone has topped the user (ending soonest first).
    final outbid = context.watch<MyBidsState>().outbid;

    return Scaffold(
      backgroundColor: AuthColors.page,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                _TopBar(onAvatar: onOpenProfile),
                Expanded(child: _content(context, state)),
              ],
            ),
            // Only when the user has actually been outbid; tapping it opens
            // the outbid alert for the auction closing soonest.
            if (outbid.isNotEmpty)
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: _AlertBanner(
                  outbidCount: outbid.length,
                  onTap: () => openOutbidAlert(context, outbid.first),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, AuctionState state) {
    final header = <Widget>[
      _Hero(count: state.countAll),
      const SizedBox(height: 14),
      _SearchRow(state: state),
      const SizedBox(height: 14),
      _FilterChips(state: state),
      const SizedBox(height: 16),
    ];

    Widget? message;
    if (state.loading) {
      message = const SizedBox(height: 240, child: LoadingView());
    } else if (state.error != null) {
      message = SizedBox(
        height: 280,
        child: ErrorView(message: state.error!, onRetry: state.start),
      );
    } else if (!state.hasAny) {
      message = const SizedBox(
        height: 240,
        child: EmptyView(
          icon: Icons.gavel,
          message: 'No live auctions yet.\nTap + Sell to list the first item.',
        ),
      );
    } else if (state.filtered.isEmpty) {
      message = SizedBox(
        height: 240,
        child: EmptyView(
          icon: Icons.search_off,
          message: state.hasActiveFilters
              ? 'No auctions match your search or filters.'
              : 'Nothing is ending soon.',
        ),
      );
    }

    final items = message == null ? state.filtered : const [];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
      children: [
        ...header,
        ?message,
        for (final item in items) ...[
          LotCard(
            item: item,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ItemDetailScreen(itemId: item.id),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({this.onAvatar});

  final VoidCallback? onAvatar;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: AuthColors.page,
        border: Border(bottom: BorderSide(color: AuthColors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AuthColors.border),
              color: Colors.white,
            ),
            padding: const EdgeInsets.all(2),
            child: ClipOval(
              child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            'Bidly',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: AuthColors.navy,
            ),
          ),
          const SizedBox(width: 4),
          Container(
            width: 5,
            height: 5,
            margin: const EdgeInsets.only(top: 4),
            decoration: const BoxDecoration(
              color: Color(0xFF4FA3F7),
              shape: BoxShape.circle,
            ),
          ),
          const Spacer(),
          BrandAvatar(size: 34, onTap: onAvatar),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AuthColors.chip,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AuthColors.border),
            ),
            child: const Text(
              'TRENDING LIVE AUCTIONS',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
                color: AuthColors.navy,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Curated Collectibles\n& Electronics',
                    style: TextStyle(
                      fontSize: AppText.hero,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: AuthColors.navy,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AuthColors.chip,
                  shape: BoxShape.circle,
                  border: Border.all(color: AuthColors.border),
                ),
                child: const Icon(Icons.bolt, color: AuthColors.navy),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$count ${count == 1 ? 'Lot' : 'Lots'} Live  ·  Bid in real-time',
            style: const TextStyle(fontSize: 13, color: AuthColors.body),
          ),
        ],
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.state});

  final AuctionState state;

  @override
  Widget build(BuildContext context) {
    void open() =>
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const SearchScreen()));
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: open,
            child: Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AuthColors.field,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AuthColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, color: AuthColors.navy, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      state.query.isEmpty
                          ? 'Search treasures, books, gadgets...'
                          : state.query,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: state.query.isEmpty
                            ? AuthColors.muted
                            : AuthColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: open,
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: AuthColors.field,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AuthColors.border),
            ),
            child: const Icon(Icons.tune, color: AuthColors.navy, size: 22),
          ),
        ),
      ],
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.state});

  final AuctionState state;

  @override
  Widget build(BuildContext context) {
    final chips = [
      (AuctionFilter.all, 'All (${state.countAll})', Icons.explore_outlined),
      (
        AuctionFilter.endingSoon,
        'Ending Soon (${state.countEndingSoon})',
        Icons.timer_outlined,
      ),
      (
        AuctionFilter.buyNow,
        'Buy Now (${state.countBuyNow})',
        Icons.bolt_outlined,
      ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (f, label, icon) in chips) ...[
            GestureDetector(
              onTap: () => state.setFilter(f),
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: state.filter == f ? AuthColors.navy : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: state.filter == f
                        ? AuthColors.navy
                        : AuthColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: state.filter == f
                          ? Colors.white
                          : AuthColors.muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: state.filter == f
                            ? Colors.white
                            : AuthColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.outbidCount, required this.onTap});

  final int outbidCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AuthColors.navy,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [
            BoxShadow(
              color: Color(0x401B3A8C),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(
              Icons.notifications_active_outlined,
              size: 17,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'You were outbid on $outbidCount '
                  '${outbidCount == 1 ? 'lot' : 'lots'} · Tap to counter',
                  style: const TextStyle(fontSize: 11.5, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
