import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../repositories/market_repository.dart';
import '../state/auction_state.dart';
import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart' show AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/item_card.dart';
import '../widgets/loading_view.dart';
import 'item_detail_screen.dart';

/// Auctions the user saved with the heart button.
class WatchlistScreen extends StatefulWidget {
  const WatchlistScreen({super.key});

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  late final Stream<Set<String>> _ids;

  @override
  void initState() {
    super.initState();
    final uid = context.read<AuthState>().uid ?? '';
    _ids = context.read<MarketRepository>().watchWatchlistIds(uid);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.read<AuctionState>();
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: const BrandAppBar(title: 'Watchlist · Bidly', centered: true),
      body: StreamBuilder<Set<String>>(
        stream: _ids,
        builder: (context, snap) {
          if (snap.hasError) {
            return const ErrorView(message: 'Could not load your watchlist.');
          }
          if (!snap.hasData) return const LoadingView();
          final ids = snap.data!.toList();
          if (ids.isEmpty) {
            return const EmptyView(
              icon: Icons.favorite_border,
              message: 'Nothing saved yet.\nTap the heart on an auction.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            itemCount: ids.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => StreamBuilder<Item?>(
              stream: state.watchItem(ids[i]),
              builder: (context, s) {
                final item = s.data;
                if (item == null) return const SizedBox.shrink();
                return ItemCard(
                  title: item.title,
                  currentBid: item.highestBid,
                  endTime: item.endTime,
                  imageUrl: item.imageUrl,
                  bidCount: item.bidCount,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ItemDetailScreen(itemId: item.id))),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
