import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../widgets/auth_widgets.dart'
    show AuthButton, AuthCard, AuthColors, AuthOutlineButton;
import '../widgets/brand_ui.dart';
import '../widgets/item_card.dart';
import '../theme/app_theme.dart';

/// The payment methods Bidly will offer. [id] is what the server receives.
class _Method {
  const _Method(this.id, this.icon, this.title, this.sub);
  final String id;
  final IconData icon;
  final String title;
  final String sub;
}

const _methods = [
  _Method('mobile_money', Icons.phone_android, 'Mobile Money',
      'MTN MoMo · Airtel Money'),
  _Method('card', Icons.credit_card, 'Card', 'Visa · Mastercard'),
  _Method('bank', Icons.account_balance, 'Bank transfer',
      'Direct from your bank'),
];

/// Demo checkout: pick a method, say where the item should go, and the order
/// is marked paid. No money is charged (class project, no payment provider).
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.order});

  final AppOrder order;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String? _method;
  bool _busy = false;
  final _delivery = TextEditingController();

  @override
  void dispose() {
    _delivery.dispose();
    super.dispose();
  }

  void _say(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  _Method? get _picked =>
      _method == null ? null : _methods.firstWhere((m) => m.id == _method);

  Future<void> _continue() async {
    final method = _method;
    if (_busy) return;
    if (method == null) return _say('Choose a payment method.');
    final delivery = _delivery.text.trim();
    if (delivery.isEmpty) return _say('Add your delivery or pickup details.');
    setState(() => _busy = true);
    try {
      await context.read<OrderRepository>().payDemo(
        widget.order.itemId,
        method: method,
        deliveryDetails: delivery,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _say('Could not record the payment. Check your connection and retry.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: const BrandAppBar(title: 'Payment · Bidly', centered: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          AuthCard(
            radius: 28,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.itemTitle,
                    style: const TextStyle(
                        fontSize: AppText.itemTitle,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 4),
                Text('Sold by ${o.sellerName}',
                    style: const TextStyle(color: AuthColors.body)),
                const Divider(height: 28, color: AuthColors.border),
                Row(
                  children: [
                    const Text('Total due',
                        style: TextStyle(fontSize: 16, color: AuthColors.body)),
                    const Spacer(),
                    Text(ItemCard.formatRwf(o.amount),
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: AuthColors.ink)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text('Choose a payment method',
              style: TextStyle(
                  fontSize: AppText.section,
                  fontWeight: FontWeight.w500,
                  color: AuthColors.ink)),
          const SizedBox(height: 10),
          for (final m in _methods)
            _MethodTile(
              method: m,
              selected: _method == m.id,
              onTap: _busy
                  ? null
                  : () => setState(() => _method = m.id),
            ),
          const SizedBox(height: 6),
          TextField(
            controller: _delivery,
            maxLength: 300,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Delivery or pickup details',
              hintText: 'Name, phone number, address or meeting place',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 6),
          _notice(
            Icons.info_outline,
            'Demo payment',
            'This is a class project. No money is charged or held.',
          ),
          const SizedBox(height: 20),
          AuthButton(
            label: _picked == null
                ? 'Select a method to continue'
                : 'Pay with ${_picked!.title} (demo)',
            icon: Icons.arrow_forward,
            loading: _busy,
            onPressed: _continue,
          ),
          const SizedBox(height: 10),
          AuthOutlineButton(
            label: 'Back to order',
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }

  Widget _notice(IconData icon, String title, String body) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AuthColors.chip,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AuthColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: AuthColors.navy),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: AuthColors.ink)),
                  const SizedBox(height: 3),
                  Text(body,
                      style: const TextStyle(
                          fontSize: 14.5, height: 1.4, color: AuthColors.body)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.method,
    required this.selected,
    required this.onTap,
  });

  final _Method method;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AuthColors.chip : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? AuthColors.navy : AuthColors.border,
              width: selected ? 2 : 1),
        ),
        child: Row(
          children: [
            Icon(method.icon, color: AuthColors.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(method.title,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: AuthColors.ink)),
                  Text(method.sub,
                      style: const TextStyle(
                          fontSize: 13, color: AuthColors.body)),
                ],
              ),
            ),
            Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? AuthColors.navy : AuthColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Generic page for money-out features (withdrawals) until payouts exist.
class WithdrawScreen extends StatelessWidget {
  const WithdrawScreen({super.key, required this.available});

  /// What the seller could withdraw (RWF), already net of fees.
  final int available;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: const BrandAppBar(title: 'Withdraw · Bidly', centered: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          AuthCard(
            radius: 28,
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Text('Available to withdraw',
                    style: TextStyle(color: AuthColors.body)),
                const SizedBox(height: 6),
                Text(ItemCard.formatRwf(available),
                    style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.ink)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'This is a class project with demo payments, so there is no money to withdraw.',
            style: TextStyle(fontSize: 14.5, height: 1.4, color: AuthColors.body),
          ),
          const SizedBox(height: 20),
          AuthOutlineButton(
            label: 'Back',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
