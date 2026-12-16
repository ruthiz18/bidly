import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../state/auction_state.dart';
import '../state/auth_state.dart';
import '../utils/fees.dart';
import '../widgets/auth_widgets.dart'
    show AuthButton, AuthCard, AuthColors, AuthOutlineButton;
import '../widgets/brand_ui.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/item_card.dart';
import '../widgets/loading_view.dart';
import '../widgets/with_text_controller.dart';
import 'order_chat_screen.dart';
import 'payment_screen.dart';
import '../theme/app_theme.dart';

/// One sale after the auction: pay, dispatch, confirm receipt, chat, report a
/// problem, see the receipt. The buttons shown depend on who is looking.
class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, required this.itemId});

  final String itemId;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  late final Stream<AppOrder?> _order;
  late final Stream<Item?> _item;
  bool _creating = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _order = context.read<OrderRepository>().watch(widget.itemId);
    _item = context.read<AuctionState>().watchItem(widget.itemId);
  }

  void _say(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  /// Runs [action] with a busy flag and a friendly error.
  Future<void> _run(Future<void> Function() action, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (done != null && mounted) _say(done);
    } catch (_) {
      if (mounted) _say('That did not work. Check your connection and retry.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: const BrandAppBar(title: 'Order · Bidly', centered: true),
      body: StreamBuilder<AppOrder?>(
        stream: _order,
        builder: (context, snap) {
          if (snap.hasError) {
            return const ErrorView(
                message: 'Could not load this order. Please go back.');
          }
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          final order = snap.data;
          if (order == null) return _noOrderYet();
          return _content(order);
        },
      ),
    );
  }

  /// No order document yet: create it if the item really sold.
  Widget _noOrderYet() {
    return StreamBuilder<Item?>(
      stream: _item,
      builder: (context, snap) {
        final item = snap.data;
        if (snap.connectionState == ConnectionState.waiting) {
          return const LoadingView();
        }
        if (item == null || !item.isSold) {
          return const EmptyView(
            icon: Icons.receipt_long_outlined,
            message: 'No order yet.\nIt appears here once this item sells.',
          );
        }
        if (!_creating) {
          _creating = true;
          context.read<OrderRepository>().ensure(item).catchError((_) {
            if (mounted) {
              setState(() => _creating = false);
              _say('Could not open the order. Try again.');
            }
          });
        }
        return const LoadingView();
      },
    );
  }

  Widget _content(AppOrder o) {
    final uid = context.watch<AuthState>().uid;
    final buyer = o.isBuyer(uid);
    final seller = o.isSeller(uid);
    final other = buyer ? o.sellerName : o.buyerName;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        _summary(o, buyer),
        const SizedBox(height: 16),
        _steps(o),
        if (o.disputed) ...[
          const SizedBox(height: 14),
          _banner(Icons.flag_outlined, 'A problem was reported on this order.',
              o.disputeReason),
        ],
        if (o.deliveryDetails != null) ...[
          const SizedBox(height: 14),
          _banner(Icons.place_outlined, 'Deliver to', o.deliveryDetails),
        ],
        if (o.trackingNote != null && o.trackingNote!.isNotEmpty) ...[
          const SizedBox(height: 14),
          _banner(Icons.local_shipping_outlined, 'Dispatch details',
              o.trackingNote),
        ],
        if (o.status == OrderStatus.completed && o.rating != null) ...[
          const SizedBox(height: 14),
          _banner(Icons.star_rounded, 'Rated ${o.rating}/5',
              o.review?.isNotEmpty == true ? '“${o.review}”' : null),
        ],
        const SizedBox(height: 20),
        ..._actions(o, buyer, seller, other),
      ],
    );
  }

  List<Widget> _actions(AppOrder o, bool buyer, bool seller, String other) {
    final gap = const SizedBox(height: 10);
    final out = <Widget>[];

    switch (o.status) {
      case OrderStatus.awaitingPayment:
        if (buyer) {
          out.add(AuthButton(
            label: 'Pay ${ItemCard.formatRwf(o.amount)}',
            icon: Icons.lock_outline,
            iconFirst: true,
            loading: _busy,
            onPressed: () async {
              final paid = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => PaymentScreen(order: o)));
              if (paid == true && mounted) _say('Demo payment recorded. No money was charged.');
            },
          ));
          out.add(gap);
        } else if (seller) {
          final by = o.payBy;
          out.add(_banner(
              Icons.hourglass_top,
              'Waiting for ${o.buyerName} to pay',
              by == null
                  ? null
                  : 'They have until ${_fmt(by)}. After that you can cancel and relist.'));
          if (o.paymentOverdue) {
            out.add(gap);
            out.add(AuthOutlineButton(
              label: 'Cancel order & relist',
              icon: Icons.refresh,
              onPressed: () => _cancelAndRelist(o),
            ));
          }
          out.add(gap);
        }
      case OrderStatus.paid:
        if (seller) {
          out.add(AuthButton(
            label: 'Mark as dispatched',
            icon: Icons.local_shipping_outlined,
            iconFirst: true,
            loading: _busy,
            onPressed: () => _dispatch(o),
          ));
          out.add(gap);
        } else if (buyer) {
          out.add(_banner(Icons.check_circle_outline, 'Payment received',
              '${o.sellerName} will dispatch your item soon.'));
          out.add(gap);
        }
      case OrderStatus.dispatched:
        if (buyer) {
          out.add(AuthButton(
            label: 'I received it',
            icon: Icons.verified_outlined,
            iconFirst: true,
            loading: _busy,
            onPressed: () => _confirm(o),
          ));
          out.add(gap);
        } else if (seller) {
          out.add(_banner(Icons.local_shipping_outlined, 'On its way',
              'Your payout is released when the buyer confirms receipt.'));
          out.add(gap);
        }
      case OrderStatus.completed:
        out.add(_banner(
            Icons.celebration_outlined,
            'Sale completed',
            seller
                ? 'Net payout ${ItemCard.formatRwf(o.sellerNet)} is ready.'
                : 'Thanks for buying on Bidly.'));
        out.add(gap);
      case OrderStatus.cancelled:
        out.add(_banner(Icons.cancel_outlined, 'Order cancelled',
            'It was not paid within ${AppOrder.paymentWindow.inHours} hours.'));
        out.add(gap);
    }

    if (o.status != OrderStatus.cancelled) {
      out.add(AuthOutlineButton(
        label: 'Message $other',
        icon: Icons.chat_bubble_outline,
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) =>
                OrderChatScreen(itemId: o.itemId, otherName: other))),
      ));
      out.add(gap);
    }
    out.add(AuthOutlineButton(
      label: 'View receipt',
      icon: Icons.receipt_long_outlined,
      onPressed: () => _receipt(o, seller),
    ));
    if (!o.disputed &&
        o.status != OrderStatus.completed &&
        o.status != OrderStatus.cancelled) {
      out.add(gap);
      out.add(AuthOutlineButton(
        label: 'Report a problem',
        icon: Icons.flag_outlined,
        onPressed: () => _dispute(o),
      ));
    }
    return out;
  }

  // ---- actions ----

  Future<String?> _askText(String title, String hint,
      {bool required = true, String confirm = 'Save'}) async {
    final res = await showDialog<String>(
      context: context,
      builder: (_) => WithTextController(
        builder: (ctx, c) => AlertDialog(
          title: Text(title),
          content: TextField(
            controller: c,
            autofocus: true,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(hintText: hint),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
                onPressed: () {
                  final t = c.text.trim();
                  if (required && t.isEmpty) return;
                  Navigator.pop(ctx, t);
                },
                child: Text(confirm)),
          ],
        ),
      ),
    );
    return res;
  }

  Future<void> _dispatch(AppOrder o) async {
    final note = await _askText(
        'Dispatch details', 'Courier, tracking number or pickup time',
        confirm: 'Mark dispatched');
    if (note == null || !mounted) return;
    await _run(
      () => context.read<OrderRepository>().markDispatched(o.itemId, note),
      done: 'Marked as dispatched.',
    );
  }

  Future<void> _confirm(AppOrder o) async {
    var rating = 5;
    var text = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Confirm you received it'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Rate the seller. This releases their payout.'),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      onPressed: () => setLocal(() => rating = i),
                      icon: Icon(
                          i <= rating ? Icons.star_rounded : Icons.star_border,
                          color: const Color(0xFFE0A100),
                          size: 30),
                    ),
                ],
              ),
              TextField(
                onChanged: (v) => text = v,
                maxLength: 300,
                decoration:
                    const InputDecoration(hintText: 'Add a comment (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirm')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () => context
          .read<OrderRepository>()
          .confirmReceipt(o.itemId, rating: rating, review: text),
      done: 'Thanks! The sale is complete.',
    );
  }

  Future<void> _dispute(AppOrder o) async {
    final reason = await _askText(
        'Report a problem', 'What went wrong?',
        confirm: 'Send report');
    if (reason == null || !mounted) return;
    await _run(
      () => context.read<OrderRepository>().openDispute(o.itemId, reason),
      done: 'Reported. Both sides have been notified.',
    );
  }

  Future<void> _cancelAndRelist(AppOrder o) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: const Text(
            'The buyer did not pay in time. Your item will be listed again for 7 days.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep waiting')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancel & relist')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final auction = context.read<AuctionState>();
    final orders = context.read<OrderRepository>();
    await _run(() async {
      final item = await _item.first;
      await orders.cancelUnpaid(o.itemId);
      if (item != null) await auction.relist(item, const Duration(days: 7));
    }, done: 'Order cancelled and item relisted.');
  }

  void _receipt(AppOrder o, bool seller) {
    final f = Fees(o.amount);
    String r(int n) => ItemCard.formatRwf(n);
    final lines = <(String, String)>[
      ('Item', o.itemTitle),
      ('Lot', Item.lotCodeFor(o.itemId)),
      ('Buyer', o.buyerName),
      ('Seller', o.sellerName),
      ('Winning bid', r(o.amount)),
      if (seller) ...[
        ('Platform fee (5%)', '-${r(f.finalValueFee)}'),
        ('Processing fee', '-${r(f.processingFee)}'),
        ('Service fee', '-${r(Fees.platformFee)}'),
        ('Net payout', r(f.net)),
      ],
      ('Status', o.status.label),
      if (o.createdAt != null) ('Order date', _fmt(o.createdAt!)),
    ];
    final text = lines.map((l) => '${l.$1}: ${l.$2}').join('\n');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(seller ? 'Seller receipt' : 'Purchase receipt',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.ink)),
              const SizedBox(height: 12),
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.$1,
                          style: const TextStyle(color: AuthColors.body)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(l.$2,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                color: AuthColors.ink)),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              AuthOutlineButton(
                label: 'Copy receipt',
                icon: Icons.copy,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) _say('Receipt copied.');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- pieces ----

  static String _fmt(DateTime d) {
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final h = d.hour.toString().padLeft(2, '0');
    final mi = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${m[d.month - 1]} ${d.year}, $h:$mi';
  }

  Widget _banner(IconData icon, String title, String? sub) {
    return Container(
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
                if (sub != null && sub.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(sub,
                      style: const TextStyle(
                          fontSize: 14.5, height: 1.35, color: AuthColors.body)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(AppOrder o, bool buyer) {
    return AuthCard(
      radius: 28,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
                width: 76, height: 76, child: NetImage(o.imageUrl)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.itemTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: AppText.itemTitle,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 2),
                Text(
                    buyer
                        ? 'Seller: ${o.sellerName}'
                        : 'Buyer: ${o.buyerName}',
                    style: const TextStyle(color: AuthColors.body)),
                const SizedBox(height: 4),
                Text(ItemCard.formatRwf(o.amount),
                    style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _steps(AppOrder o) {
    const labels = ['Ordered', 'Paid', 'Dispatched', 'Completed'];
    final reached = switch (o.status) {
      OrderStatus.awaitingPayment => 0,
      OrderStatus.paid => 1,
      OrderStatus.dispatched => 2,
      OrderStatus.completed => 3,
      OrderStatus.cancelled => 0,
    };
    return AuthCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: o.status == OrderStatus.cancelled
                        ? const Color(0xFFE9ECF3)
                        : i <= reached
                            ? AuthColors.navy
                            : const Color(0xFFE9ECF3),
                    child: Icon(Icons.check,
                        size: 16,
                        color: o.status != OrderStatus.cancelled && i <= reached
                            ? Colors.white
                            : AuthColors.muted),
                  ),
                  const SizedBox(height: 6),
                  Text(labels[i],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12.5,
                          color: i <= reached
                              ? AuthColors.ink
                              : AuthColors.muted)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
