import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/listing_draft.dart';
import '../widgets/auth_widgets.dart'
    show AuthButton, AuthColors, authInput;
import '../widgets/brand_ui.dart';
import '../widgets/lot_card.dart' show BrandAvatar;
import '../widgets/photo_grid.dart';
import 'listing_preview_screen.dart';
import '../theme/app_theme.dart';

/// Listing step 1 of 3: item details and pricing.
class ListItemScreen extends StatefulWidget {
  const ListItemScreen({super.key});

  @override
  State<ListItemScreen> createState() => _ListItemScreenState();
}

class _ListItemScreenState extends State<ListItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _photos = GlobalKey<PhotoGridState>();
  final _title = TextEditingController();
  final _story = TextEditingController();
  final _start = TextEditingController();
  final _reserve = TextEditingController();
  final _buyNow = TextEditingController();

  String? _category;
  String? _condition;
  List<String> _photoUrls = const [];
  bool _uploading = false;
  bool _buyNowOn = false;
  int _days = 5;
  String _fulfillment = ListingDraft.fulfillments.first;
  bool _tried = false;

  @override
  void dispose() {
    _title.dispose();
    _story.dispose();
    _start.dispose();
    _reserve.dispose();
    _buyNow.dispose();
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  void _quickAdd(int amount) {
    final cur = _int(_start) ?? 0;
    setState(() => _start.text = '${cur + amount}');
  }

  void _continue() {
    setState(() => _tried = true);
    final ok = _formKey.currentState!.validate();
    if (!ok || _category == null || _condition == null) return;

    final draft = ListingDraft(
      title: _title.text.trim(),
      category: _category!,
      condition: _condition!,
      story: _story.text.trim(),
      photoUrls: _photoUrls,
      startingPrice: _int(_start)!,
      reservePrice: _int(_reserve),
      buyNowPrice: _buyNowOn ? _int(_buyNow) : null,
      durationDays: _days,
      fulfillment: _fulfillment,
    );
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ListingPreviewScreen(draft: draft)),
    );
  }

  // ---- small builders ----

  Widget _section({required IconData icon, required String title, Widget? trailing, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AuthColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: AuthColors.navy),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.navy)),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _label(String s, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(s,
                  style: const TextStyle(
                      fontSize: 13.5, color: AuthColors.body)),
            ),
            ?trailing,
          ],
        ),
      );

  Widget _choice(String label, bool on, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: on ? AuthColors.navy : const Color(0xFFE9EEFC),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 14,
                  color: on ? Colors.white : AuthColors.navy)),
        ),
      );

  OutlineInputBorder _rectBorder([Color? color]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: color == null
            ? BorderSide.none
            : BorderSide(color: color, width: 1.5),
      );

  Widget _error(String text) => Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Text(text,
            style: TextStyle(
                color: Theme.of(context).colorScheme.error, fontSize: 12)),
      );

  InputDecoration _money(String hint) => authInput(hint: hint).copyWith(
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 18, right: 14),
          child: Center(
            widthFactor: 1,
            child: Text('RWF',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AuthColors.navy)),
          ),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      );

  String? _positive(String? v, {bool required = true}) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return required ? 'Required.' : null;
    final n = int.tryParse(s);
    if (n == null || n <= 0) return 'Enter a whole number above 0.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final photoCount = _photos.currentState?.count ?? 0;
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: BrandAppBar(
        title: 'List Item on Bidly',
        centered: true,
        trailing: const BrandAvatar(),
      ),
      body: Column(
        children: [
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                children: [
                  _header(),
                  const SizedBox(height: 16),
                  _section(
                    icon: Icons.format_list_bulleted,
                    title: 'What are you offering?',
                    children: [
                      _label('Item Title'),
                      TextFormField(
                        controller: _title,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: authInput(
                                hint: 'e.g. Vintage Leica M3 Rangefinder')
                            .copyWith(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 18, vertical: 16)),
                        validator: (v) {
                          final s = v?.trim() ?? '';
                          if (s.isEmpty) return 'Enter a title.';
                          if (s.length < 3) return 'Title is too short.';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      _label('Select Category'),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final c in ListingDraft.categories)
                          _choice(c, _category == c,
                              () => setState(() => _category = c)),
                      ]),
                      if (_tried && _category == null)
                        _error('Choose a category.'),
                      const SizedBox(height: 16),
                      _label('Item Condition'),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final c in ListingDraft.conditions)
                          _choice(c, _condition == c,
                              () => setState(() => _condition = c)),
                      ]),
                      if (_tried && _condition == null)
                        _error('Choose the condition.'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _section(
                    icon: Icons.add_a_photo_outlined,
                    title: 'Photos',
                    trailing: Text('$photoCount of 4 slots used',
                        style: const TextStyle(
                            fontSize: 12.5, color: AuthColors.body)),
                    children: [
                      PhotoGrid(
                        key: _photos,
                        onChanged: (urls) => setState(() => _photoUrls = urls),
                        onBusyChanged: (b) => setState(() => _uploading = b),
                      ),
                      const SizedBox(height: 12),
                      const Row(
                        children: [
                          Icon(Icons.verified_outlined,
                              size: 17, color: AuthColors.muted),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Clear front-facing photos help your item attract more bids.',
                              style: TextStyle(
                                  fontSize: 12.5, color: AuthColors.body),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _section(
                    icon: Icons.description_outlined,
                    title: 'Item Story & Provenance',
                    children: [
                      TextFormField(
                        controller: _story,
                        maxLines: 5,
                        maxLength: 500,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                            fontSize: 15, height: 1.45, color: AuthColors.ink),
                        decoration: InputDecoration(
                          hintText:
                              'Condition, history, what is included, serial numbers...',
                          counterText: '${_story.text.length} / 500 chars',
                          filled: true,
                          fillColor: const Color(0xFFF1F3F8),
                          border: _rectBorder(),
                          enabledBorder: _rectBorder(),
                          focusedBorder: _rectBorder(AuthColors.navy),
                          errorBorder:
                              _rectBorder(Theme.of(context).colorScheme.error),
                          focusedErrorBorder:
                              _rectBorder(Theme.of(context).colorScheme.error),
                        ),
                        validator: (v) => (v?.trim().isEmpty ?? true)
                            ? 'Describe your item.'
                            : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _pricing(),
                ],
              ),
            ),
          ),
          _bottomBar(),
        ],
      ),
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('BIDLY MARKETPLACE',
                  style: TextStyle(
                      fontSize: 13,
                      letterSpacing: 0.3,
                      color: AuthColors.navy)),
            ),
            const Text('Step 1 of 3: Details',
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AuthColors.ink)),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Expanded(
              child: Text('Item Details & Pricing',
                  style: TextStyle(
                      fontSize: AppText.section,
                      fontWeight: FontWeight.w500,
                      color: AuthColors.ink)),
            ),
            const SoftChip('33% Completed',
                fontSize: 12, bold: false, color: AuthColors.navy),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: const LinearProgressIndicator(
            value: 0.33,
            minHeight: 5,
            backgroundColor: Color(0xFFE2E6F2),
            color: AuthColors.navy,
          ),
        ),
      ],
    );
  }

  Widget _pricing() {
    return _section(
      icon: Icons.gavel,
      title: 'Auction Pricing & Mechanics',
      children: [
        _label('Starting Bid (RWF)',
            trailing: const Text('Min recommended: 20,000 RWF',
                style: TextStyle(fontSize: 12.5, color: AuthColors.navy))),
        TextFormField(
          controller: _start,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
              fontSize: 24, fontWeight: FontWeight.w500, color: AuthColors.ink),
          decoration: _money('50,000'),
          validator: _positive,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Quick\nadjust:',
                style: TextStyle(
                    fontSize: 11.5, height: 1.2, color: AuthColors.muted)),
            for (final a in const [5000, 10000, 20000])
              GestureDetector(
                onTap: () => _quickAdd(a),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDE5FB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('+${_commas(a)} RWF',
                      style: const TextStyle(
                          fontSize: 13.5, color: AuthColors.navy)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _label('Reserve Price (Optional, RWF)',
            trailing: const Text('Hidden minimum threshold',
                style: TextStyle(fontSize: 12, color: AuthColors.muted))),
        TextFormField(
          controller: _reserve,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
              fontSize: 24, fontWeight: FontWeight.w500, color: AuthColors.ink),
          decoration: _money('90,000'),
          validator: (v) {
            final base = _positive(v, required: false);
            if (base != null) return base;
            final s = v?.trim() ?? '';
            if (s.isEmpty) return null;
            final start = _int(_start);
            if (start != null && int.parse(s) < start) {
              return 'Reserve must be at least the starting bid.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFEAEFFD),
            border: Border.all(color: AuthColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Instant Buy It Now Price (Optional)',
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AuthColors.ink)),
                  ),
                  Switch(
                    value: _buyNowOn,
                    activeTrackColor: AuthColors.navy,
                    onChanged: (v) => setState(() => _buyNowOn = v),
                  ),
                ],
              ),
              const Text(
                'Allows instant buyout, skipping competitive bidding',
                style: TextStyle(fontSize: 12.5, color: AuthColors.body),
              ),
              if (_buyNowOn) ...[
                const SizedBox(height: 12),
                const Text('Instant Buyout Amount (RWF)',
                    style: TextStyle(fontSize: 12.5, color: AuthColors.body)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _buyNow,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w500,
                      color: AuthColors.ink),
                  decoration: _money('120,000').copyWith(
                      fillColor: Colors.white),
                  validator: (v) {
                    if (!_buyNowOn) return null;
                    final base = _positive(v);
                    if (base != null) return base;
                    final start = _int(_start);
                    if (start != null && int.parse(v!.trim()) <= start) {
                      return 'Must be higher than the starting bid.';
                    }
                    return null;
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _label('Listing Duration',
            trailing: const Icon(Icons.access_time,
                size: 17, color: AuthColors.navy)),
        DropdownButtonFormField<int>(
          initialValue: _days,
          icon: const Icon(Icons.keyboard_arrow_down, color: AuthColors.ink),
          borderRadius: BorderRadius.circular(18),
          decoration: authInput().copyWith(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
          items: [
            for (final e in ListingDraft.durations.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => setState(() => _days = v ?? 5),
        ),
        const SizedBox(height: 16),
        _label('Fulfillment Method',
            trailing: const Icon(Icons.local_shipping_outlined,
                size: 18, color: AuthColors.navy)),
        DropdownButtonFormField<String>(
          initialValue: _fulfillment,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down, color: AuthColors.ink),
          borderRadius: BorderRadius.circular(18),
          decoration: authInput().copyWith(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
          items: [
            for (final f in ListingDraft.fulfillments)
              DropdownMenuItem(
                  value: f, child: Text(f, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) =>
              setState(() => _fulfillment = v ?? ListingDraft.fulfillments.first),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          color: const Color(0xFFE9EEFC),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.verified_user_outlined,
                  size: 17, color: AuthColors.navy),
              SizedBox(width: 8),
              Expanded(
                child: Text.rich(TextSpan(
                  style: TextStyle(
                      fontSize: 12.5, height: 1.35, color: AuthColors.body),
                  children: [
                    TextSpan(
                        text: 'Seller fees\n',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AuthColors.ink)),
                    TextSpan(
                        text:
                            'Shown on the next step. Payments are a demo, so nothing is charged.'),
                  ],
                )),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AuthColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                    color: Color(0xFFDDE5FB), shape: BoxShape.circle),
                child: const Icon(Icons.close, color: AuthColors.navy),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AuthButton(
                label: _uploading
                    ? 'Uploading photos…'
                    : 'Continue to Preview & Terms',
                onPressed: _uploading ? null : _continue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _commas(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
