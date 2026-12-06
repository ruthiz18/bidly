import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/listing_draft.dart';
import '../state/auction_state.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/loading_view.dart';
import '../widgets/lot_card.dart';
import 'item_detail_screen.dart';

const _ink = Color(0xFF2D3748);
const _soft = Color(0xFFE9ECF3);

String _commas(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// Search and filters. All the filtering is the `filtered` getter in
/// [AuctionState], applied to the list already held in memory.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _ranges = [
    (null, 30000, 'Under 30,000'),
    (30000, 60000, '30,000-60,000'),
    (60000, 120000, '60,000-120,000'),
    (120000, null, '120,000+'),
  ];

  late final TextEditingController _query;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: context.read<AuctionState>().query);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _reset(AuctionState s) {
    s.clearFilters();
    _query.clear();
    setState(() {});
  }

  String _selectedLabel(AuctionState s) {
    final lo = s.minPrice, hi = s.maxPrice;
    if (lo == null && hi == null) return 'Any price';
    if (lo == null) return 'Under ${_commas(hi!)}';
    if (hi == null) return '${_commas(lo)}+';
    return '${_commas(lo)}-${_commas(hi)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AuctionState>();
    final results = state.filtered;

    Widget list;
    if (state.loading) {
      list = const SizedBox(height: 200, child: LoadingView());
    } else if (state.error != null) {
      list = SizedBox(
        height: 240,
        child: ErrorView(message: state.error!, onRetry: state.start),
      );
    } else if (!state.hasAny) {
      list = const SizedBox(
        height: 200,
        child: EmptyView(
          icon: Icons.gavel,
          message: 'No live auctions to search yet.',
        ),
      );
    } else if (results.isEmpty) {
      list = const SizedBox(
        height: 200,
        child: EmptyView(
          icon: Icons.search_off,
          message: 'No auctions match your search.\nTry removing a filter.',
        ),
      );
    } else {
      list = Column(
        children: [
          for (final item in results) ...[
            LotRow(
              item: item,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ItemDetailScreen(itemId: item.id),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: const AuthAppBar(title: 'Bidly Search'),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              children: [
                _searchField(state),
                const SizedBox(height: 14),
                _chips(state),
                const SizedBox(height: 16),
                _panel(state),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Text(
                      'Live Auctions',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AuthColors.chip,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AuthColors.border),
                      ),
                      child: Text(
                        '${results.length} lots',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AuthColors.ink,
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _reset(state),
                      child: const Row(
                        children: [
                          Text(
                            'Reset all',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AuthColors.muted,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.refresh,
                            size: 14,
                            color: AuthColors.muted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                list,
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            color: AuthColors.page,
            child: SafeArea(
              top: false,
              child: GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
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
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.tune, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        'Apply Filters (${results.length} Results)',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchField(AuctionState state) {
    return TextField(
      controller: _query,
      textInputAction: TextInputAction.search,
      onChanged: (v) {
        state.setQuery(v);
        setState(() {});
      },
      style: const TextStyle(fontSize: 15, color: AuthColors.ink),
      decoration:
          authInput(
            hint: 'Search treasures, books, gadgets',
            icon: Icons.search,
            suffix: _query.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, color: AuthColors.ink),
                    onPressed: () {
                      _query.clear();
                      state.setQuery('');
                      setState(() {});
                    },
                  ),
          ).copyWith(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 14,
            ),
          ),
    );
  }

  Widget _chips(AuctionState state) {
    final chips = [
      (AuctionFilter.all, 'All Lots', state.countAll),
      (AuctionFilter.endingSoon, 'Ending Soon', state.countEndingSoon),
      (AuctionFilter.buyNow, 'Buy Now', state.countBuyNow),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (f, label, n) in chips) ...[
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
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: state.filter == f
                            ? Colors.white
                            : AuthColors.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: state.filter == f
                            ? Colors.white.withValues(alpha: 0.2)
                            : _soft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$n',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: state.filter == f
                              ? Colors.white
                              : AuthColors.ink,
                        ),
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

  Widget _heading(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Icon(icon, size: 16, color: AuthColors.navy),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AuthColors.ink,
          ),
        ),
      ],
    ),
  );

  Widget _pill(
    String label, {
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
    bool big = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: big ? 46 : 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? _ink : _soft,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected && !big) ...[
              const Icon(Icons.check, size: 14, color: Colors.white),
              const SizedBox(width: 4),
            ] else if (icon != null) ...[
              Icon(icon, size: 14, color: AuthColors.body),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: big ? 13.5 : 12.5,
                    color: selected ? Colors.white : AuthColors.body,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _options(
    List<String> values,
    String? selected,
    ValueChanged<String> onToggle,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final v in values)
        _pill(v, selected: selected == v, onTap: () => onToggle(v)),
    ],
  );

  Widget _check(String label, bool value, ValueChanged<bool> onChanged) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: value ? _ink : Colors.white,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: value ? _ink : AuthColors.muted),
            ),
            child: value
                ? const Icon(Icons.check, size: 13, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: AuthColors.ink),
          ),
        ],
      ),
    );
  }

  Widget _panel(AuctionState state) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AuthColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(Icons.payments_outlined, 'Price Range (RWF)'),
          Padding(
            padding: const EdgeInsets.only(left: 22, bottom: 10),
            child: Text(
              'Selected: ${_selectedLabel(state)}',
              style: const TextStyle(fontSize: 12, color: AuthColors.muted),
            ),
          ),
          for (var r = 0; r < _ranges.length; r += 2) ...[
            Row(
              children: [
                for (var c = 0; c < 2; c++) ...[
                  if (c == 1) const SizedBox(width: 10),
                  Expanded(
                    child: Builder(
                      builder: (_) {
                        final (lo, hi, label) = _ranges[r + c];
                        final on = state.minPrice == lo && state.maxPrice == hi;
                        return _pill(
                          label,
                          big: true,
                          selected: on,
                          onTap: () => on
                              ? state.setPriceRange(null, null)
                              : state.setPriceRange(lo, hi),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
          _heading(Icons.category_outlined, 'Category'),
          _options(ListingDraft.categories, state.category, state.toggleCategory),
          const SizedBox(height: 18),
          _heading(Icons.task_alt, 'Condition'),
          _options(ListingDraft.conditions, state.condition, state.toggleCondition),
          const SizedBox(height: 18),
          _heading(Icons.local_shipping_outlined, 'Shipping & Delivery'),
          _options(
            ListingDraft.fulfillments,
            state.fulfillment,
            state.toggleFulfillment,
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 10,
            children: [
              _check(
                'Active Bids Only',
                state.activeBidsOnly,
                state.setActiveBidsOnly,
              ),
              _check('Has “Buy Now”', state.buyNowOnly, state.setBuyNowOnly),
            ],
          ),
        ],
      ),
    );
  }
}
