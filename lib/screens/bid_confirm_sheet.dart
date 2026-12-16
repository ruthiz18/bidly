import 'package:flutter/material.dart';

import '../models/item.dart';
import '../widgets/auth_widgets.dart' show AuthButton, AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/item_card.dart';
import '../theme/app_theme.dart';

/// Bottom sheet shown before a bid (or Buy Now) is sent. Pops `true` when
/// the user confirms, `false` when they cancel or want to edit the amount.
class ConfirmBidSheet extends StatefulWidget {
  const ConfirmBidSheet({
    super.key,
    required this.item,
    required this.amount,
    this.buyNow = false,
  });

  final Item item;
  final int amount;
  final bool buyNow;

  /// Opens the sheet over the current screen.
  static Future<bool?> show(
    BuildContext context, {
    required Item item,
    required int amount,
    bool buyNow = false,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x8C1B2A55),
      builder: (_) => ConfirmBidSheet(item: item, amount: amount, buyNow: buyNow),
    );
  }

  @override
  State<ConfirmBidSheet> createState() => _ConfirmBidSheetState();
}

class _ConfirmBidSheetState extends State<ConfirmBidSheet> {
  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final amount = widget.amount;
    final diff = amount - item.highestBid;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Container(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.92),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: AuthColors.border),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AuthColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const SizedBox(width: 6),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                          color: AuthColors.chip, shape: BoxShape.circle),
                      child: const Icon(Icons.gavel,
                          size: 18, color: AuthColors.navy),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.buyNow ? 'Confirm Buy Now' : 'Confirm Your Bid',
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w500,
                            color: AuthColors.ink),
                      ),
                    ),
                    CloseCircle(
                        onTap: () => Navigator.of(context).pop(false),
                        size: 46),
                  ],
                ),
                const SizedBox(height: 14),
                _summary(item),
                const SizedBox(height: 10),
                _offered(diff, amount),
                const SizedBox(height: 12),
                _payLater(),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.groups_outlined,
                        size: 18, color: AuthColors.muted),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${item.bidCount} ${item.bidCount == 1 ? 'bid' : 'bids'} placed on this item',
                        style: const TextStyle(
                            fontSize: 13.5, color: AuthColors.body),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AuthButton(
                  label: widget.buyNow
                      ? 'Confirm Buy Now ${ItemCard.formatRwf(amount)}'
                      : 'Confirm & Place ${ItemCard.formatRwf(amount)} Bid',
                  icon: Icons.check,
                  iconFirst: true,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Cancel / Edit Amount',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
                  style: TextButton.styleFrom(foregroundColor: AuthColors.navy),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summary(Item item) {
    return Container(
      padding: const EdgeInsets.all(12),
      color: const Color(0xFFF1F4FB),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              width: 62,
              height: 62,
              child: item.imageUrl == null
                  ? Container(
                      color: AuthColors.field,
                      child: const Icon(Icons.image_outlined,
                          color: AuthColors.muted))
                  : Image.network(item.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          Container(color: AuthColors.field)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Bidly Marketplace',
                    style: TextStyle(fontSize: 13, color: AuthColors.body)),
                const SizedBox(height: 4),
                Text(item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: AppText.itemTitle,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    style: const TextStyle(
                        fontSize: 13.5, color: AuthColors.body),
                    children: [
                      const TextSpan(text: 'High bid: '),
                      TextSpan(
                          text: ItemCard.formatRwf(item.highestBid),
                          style: const TextStyle(
                              fontSize: 15.5, color: AuthColors.ink)),
                      if (item.highestBidderName != null)
                        TextSpan(text: '  ·  ${item.highestBidderName}'),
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

  Widget _offered(int diff, int amount) {
    final parts = ItemCard.formatRwf(amount).split(' ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.buyNow ? 'YOU PAY' : 'YOUR OFFERED BID',
              style: const TextStyle(
                  fontSize: 14, letterSpacing: 0.4, color: AuthColors.body)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(TextSpan(
                    children: [
                      TextSpan(
                          text: parts.first,
                          style: const TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1,
                              color: AuthColors.ink)),
                      const TextSpan(
                          text: ' RWF',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: AuthColors.ink)),
                    ],
                  )),
                ),
              ),
              if (diff > 0)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AuthColors.navy),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.arrow_upward,
                          size: 15, color: AuthColors.navy),
                      const SizedBox(width: 4),
                      Text('+${ItemCard.formatRwf(diff)}',
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.navy)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: AuthColors.border),
        ],
      ),
    );
  }

  Widget _payLater() {
    return Container(
      padding: const EdgeInsets.all(14),
      color: const Color(0xFFF1F4FB),
      child: const Text(
        'Nothing is charged now. If you win, you pay from the order page '
        '(demo payment).',
        style: TextStyle(fontSize: 15, height: 1.4, color: AuthColors.body),
      ),
    );
  }
}
