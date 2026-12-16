import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../state/auction_state.dart';
import '../utils/fees.dart';
import '../widgets/auth_widgets.dart' show AuthCard, AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/item_card.dart';
import '../widgets/loading_view.dart';
import '../widgets/lot_card.dart' show BrandAvatar;
import 'order_screen.dart';
import 'payment_screen.dart' show WithdrawScreen;
import '../theme/app_theme.dart';

/// Payout breakdown for one sold item: the hammer price, the fees taken and
/// what the seller keeps. The numbers are worked out from the final bid;
/// no money moves yet (withdrawals are a placeholder page).
class PayoutScreen extends StatefulWidget {
  const PayoutScreen({super.key, required this.itemId});

  final String itemId;

  @override
  State<PayoutScreen> createState() => _PayoutScreenState();
}

class _PayoutScreenState extends State<PayoutScreen> {
  late final Stream<Item?> _item;
  late final Stream<AppOrder?> _order;

  @override
  void initState() {
    super.initState();
    _item = context.read<AuctionState>().watchItem(widget.itemId);
    _order = context.read<OrderRepository>().watch(widget.itemId);
  }

  void _openOrder() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OrderScreen(itemId: widget.itemId)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: BrandAppBar(
        title: 'Payout Breakdown · Bidly',
        centered: true,
        trailing: const BrandAvatar(),
      ),
      body: StreamBuilder<Item?>(
        stream: _item,
        builder: (context, snap) {
          if (snap.hasError) {
            return const ErrorView(
                message: 'Could not load this payout. Please go back.');
          }
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          final item = snap.data;
          if (item == null || !item.isSold) {
            return const EmptyView(
              icon: Icons.savings_outlined,
              message: 'No payout yet.\nIt appears here once this item sells.',
            );
          }
          return StreamBuilder<AppOrder?>(
            stream: _order,
            builder: (context, order) =>
                _content(item, order.data?.status ?? OrderStatus.awaitingPayment),
          );
        },
      ),
    );
  }

  String _rwf(int n) => ItemCard.formatRwf(n);

  static String _stage(OrderStatus s) => switch (s) {
    OrderStatus.awaitingPayment => 'Awaiting payment',
    OrderStatus.paid => 'Paid, not yet dispatched',
    OrderStatus.dispatched => 'Dispatched, awaiting receipt',
    OrderStatus.completed => 'Completed',
    OrderStatus.cancelled => 'Cancelled, no payout',
  };

  Widget _content(Item item, OrderStatus status) {
    final fees = Fees(item.highestBid);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        _hero(item, fees, status),
        const SizedBox(height: 18),
        _itemCard(item),
        const SizedBox(height: 18),
        _ledger(item, fees, status),
        const SizedBox(height: 18),
        _statusCard(status),
        const SizedBox(height: 20),
        _primary('Withdraw to Bank', Icons.account_balance_wallet_outlined,
            () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => WithdrawScreen(
                    available:
                        status == OrderStatus.completed ? fees.net : 0)))),
        const SizedBox(height: 10),
        _light('Dispatch & Order Progress', Icons.local_shipping_outlined,
            _openOrder),
        const SizedBox(height: 10),
        _light('Seller Receipt', Icons.shield_outlined, _openOrder),
        const SizedBox(height: 18),
        _light('Return to Auction Dashboard', Icons.dashboard_outlined,
            () => Navigator.of(context).popUntil((r) => r.isFirst),
            muted: true),
      ],
    );
  }

  Widget _hero(Item item, Fees fees, OrderStatus status) {
    Widget line(String a, String b) => Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            children: [
              Text(a,
                  style: const TextStyle(
                      fontSize: 13.5, color: Color(0xAAFFFFFF))),
              const Spacer(),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(b,
                      style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w500,
                          color: Colors.white)),
                ),
              ),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF131C30), Color(0xFF2B3A57)],
        ),
        boxShadow: const [
          BoxShadow(
              color: Color(0x331B2A55), blurRadius: 20, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0x1AFFFFFF),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.verified_user, size: 15, color: Color(0xCCFFFFFF)),
                SizedBox(width: 6),
                Flexible(
                  child: Text('DEMO PAYMENTS: NO REAL MONEY',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 0.2,
                          color: Color(0xCCFFFFFF))),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text('Lot #${item.lotCode}',
              style: const TextStyle(
                  fontSize: 12.5, color: Color(0x99FFFFFF))),
          const SizedBox(height: 10),
          const Text('Net Seller Payout',
              style: TextStyle(fontSize: 13.5, color: Colors.white)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(_rwf(fees.net),
                style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -1,
                    color: Colors.white)),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x1AFFFFFF),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(_stage(status),
                style: const TextStyle(fontSize: 13, color: Colors.white)),
          ),
          const SizedBox(height: 6),
          line('Hammer Price', _rwf(item.highestBid)),
          line('Total Fees', _rwf(fees.total)),
        ],
      ),
    );
  }

  Widget _itemCard(Item item) {
    return AuthCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipOval(
            child: SizedBox(
                width: 64, height: 64, child: NetImage(item.imageUrl)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    SoftChip('#${item.lotCode}',
                        fontSize: 12,
                        bold: false,
                        color: AuthColors.body,
                        background: const Color(0xFFE9ECF3)),
                    SoftChip('${item.bidCount} Bids',
                        fontSize: 12,
                        bold: false,
                        color: AuthColors.body,
                        background: const Color(0xFFE9ECF3)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(item.title,
                    style: const TextStyle(
                        fontSize: AppText.itemTitle,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.account_circle_outlined,
                        size: 16, color: AuthColors.muted),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text('Buyer: ${item.highestBidderName ?? 'a bidder'}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14.5, color: AuthColors.body)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('Winning Bid',
                      style: const TextStyle(
                          fontSize: 12.5, color: AuthColors.body)),
                ),
                Text(_rwf(item.highestBid),
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ledger(Item item, Fees fees, OrderStatus status) {
    Widget line(IconData icon, String title, String sub, String amount) =>
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F4FB),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AuthColors.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 16,
                            height: 1.2,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                    Text(sub,
                        style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.25,
                            color: AuthColors.body)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(amount,
                  style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: AuthColors.ink)),
            ],
          ),
        );

    return AuthCard(
      radius: 14,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                    color: AuthColors.chip, shape: BoxShape.circle),
                child: const Icon(Icons.receipt_long_outlined,
                    size: 19, color: AuthColors.navy),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Financial Ledger',
                        style: TextStyle(
                            fontSize: AppText.section,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink)),
                    Text('Itemized transaction & fee breakdown',
                        style: TextStyle(
                            fontSize: 13, color: AuthColors.body)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          line(Icons.gavel, 'Gross Final Hammer Price',
              'Auction final selling price', '+${_rwf(item.highestBid)}'),
          line(Icons.storefront_outlined, 'Bidly Platform Fee (5%)',
              'Standard seller platform commission', '-${_rwf(fees.finalValueFee)}'),
          line(Icons.shield_outlined, 'Payment Processing',
              'Gateway fee (2.9% + 400 RWF)',
              '-${_rwf(fees.processingFee)}'),
          line(Icons.account_balance_outlined, 'Bidly Service Fee',
              'Flat listing & marketplace fee',
              '-${_rwf(Fees.platformFee)}'),
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            decoration: BoxDecoration(
              color: AuthColors.chip,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: AuthColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Net Payout',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.navy)),
                      Text(_stage(status),
                          style: const TextStyle(
                              fontSize: 12.5, color: AuthColors.body)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(_rwf(fees.net),
                    style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.navy)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusCard(OrderStatus status) {
    return AuthCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Text(
        '${_stage(status)}. Payments in this app are a demo, so no money is '
        'held or sent.',
        style: const TextStyle(
            fontSize: 15, height: 1.4, color: AuthColors.body),
      ),
    );
  }

  Widget _primary(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: AuthColors.navy,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [
            BoxShadow(
                color: Color(0x401B3A8C), blurRadius: 14, offset: Offset(0, 5)),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: Colors.white),
            const SizedBox(width: 10),
            Text(label,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _light(String label, IconData icon, VoidCallback onTap,
      {bool muted = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: muted ? const Color(0xFFE9ECF3) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: muted ? null : Border.all(color: AuthColors.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: AuthColors.ink),
            const SizedBox(width: 10),
            Flexible(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 16, color: AuthColors.ink)),
            ),
          ],
        ),
      ),
    );
  }
}
