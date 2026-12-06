import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart' show AuthButton, AuthCard, AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/item_card.dart';
import '../widgets/loading_view.dart';
import 'order_screen.dart';
import 'payment_screen.dart';

/// Bidly Wallet: what you earned (as a seller), what is still in escrow and
/// every order you are part of. Computed from orders; nothing is stored.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late final Stream<List<AppOrder>> _sales;
  late final Stream<List<AppOrder>> _purchases;

  @override
  void initState() {
    super.initState();
    final uid = context.read<AuthState>().uid ?? '';
    final repo = context.read<OrderRepository>();
    _sales = repo.watchAsSeller(uid);
    _purchases = repo.watchAsBuyer(uid);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AuthColors.page,
        appBar: const BrandAppBar(title: 'Bidly Wallet', centered: true),
        body: Column(
          children: [
            _summary(),
            const TabBar(
              labelColor: AuthColors.navy,
              unselectedLabelColor: AuthColors.muted,
              indicatorColor: AuthColors.navy,
              tabs: [Tab(text: 'Sales'), Tab(text: 'Purchases')],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _list(_sales, 'No sales yet.\nSold items appear here.'),
                  _list(_purchases,
                      'No purchases yet.\nAuctions you win appear here.'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary() {
    return StreamBuilder<List<AppOrder>>(
      stream: _sales,
      builder: (context, snap) {
        final orders = snap.data ?? const <AppOrder>[];
        int sum(bool Function(AppOrder) f) => orders
            .where(f)
            .fold(0, (s, o) => s + o.sellerNet);
        final available = sum((o) => o.status == OrderStatus.completed);
        final escrow = sum((o) =>
            o.status == OrderStatus.paid || o.status == OrderStatus.dispatched);
        final waiting = orders
            .where((o) => o.status == OrderStatus.awaitingPayment)
            .fold(0, (s, o) => s + o.amount);
        final rated = orders.where((o) => o.rating != null).toList();
        final avg = rated.isEmpty
            ? null
            : rated.fold<int>(0, (s, o) => s + o.rating!) / rated.length;

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: AuthCard(
            radius: 28,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Available to withdraw',
                    style: TextStyle(color: AuthColors.body)),
                Text(ItemCard.formatRwf(available),
                    style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.ink)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _mini('Paid, in progress', ItemCard.formatRwf(escrow))),
                    const SizedBox(width: 10),
                    Expanded(
                        child:
                            _mini('Awaiting payment', ItemCard.formatRwf(waiting))),
                  ],
                ),
                if (avg != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded,
                          size: 20, color: Color(0xFFE0A100)),
                      const SizedBox(width: 4),
                      Text(
                          '${avg.toStringAsFixed(1)} seller rating (${rated.length})',
                          style: const TextStyle(color: AuthColors.body)),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                AuthButton(
                  label: 'Withdraw',
                  icon: Icons.account_balance_wallet_outlined,
                  iconFirst: true,
                  height: 50,
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => WithdrawScreen(available: available))),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _mini(String label, String value) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AuthColors.chip,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(fontSize: 12.5, color: AuthColors.body)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.ink)),
            ),
          ],
        ),
      );

  Widget _list(Stream<List<AppOrder>> stream, String empty) {
    return StreamBuilder<List<AppOrder>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const ErrorView(message: 'Could not load your orders.');
        }
        if (!snap.hasData) return const LoadingView();
        final list = snap.data!;
        if (list.isEmpty) {
          return EmptyView(icon: Icons.receipt_long_outlined, message: empty);
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final o = list[i];
            return GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => OrderScreen(itemId: o.itemId))),
              child: AuthCard(
                radius: 22,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                          width: 54, height: 54, child: NetImage(o.imageUrl)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.itemTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AuthColors.ink)),
                          Text(o.status.label,
                              style: const TextStyle(
                                  fontSize: 13.5, color: AuthColors.body)),
                        ],
                      ),
                    ),
                    Text(ItemCard.formatRwf(o.amount),
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AuthColors.ink)),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
