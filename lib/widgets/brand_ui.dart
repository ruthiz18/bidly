import 'package:flutter/material.dart';

import 'auth_widgets.dart' show AuthColors;
import '../theme/app_theme.dart';

/// Small helpers shared by the auction detail, bid and alert screens.

/// "12s ago", "3m ago", "2h ago", "4d ago".
String agoText(DateTime? t) {
  if (t == null) return 'just now';
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 5) return 'just now';
  if (d.inSeconds < 60) return '${d.inSeconds}s ago';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}

String initialsOf(String name) {
  final parts =
      name.replaceAll('@', '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  final list = parts.toList();
  final first = list.first[0];
  final second = list.length > 1 ? list.last[0] : '';
  return (first + second).toUpperCase();
}

/// Network photo that fills its box, with a quiet placeholder when there is
/// no URL or it fails to load.
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.iconSize = 28});

  final String? url;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    Widget placeholder(IconData i) => Container(
          color: AuthColors.field,
          alignment: Alignment.center,
          child: Icon(i, size: iconSize, color: AuthColors.muted),
        );
    if (url == null || url!.isEmpty) return placeholder(Icons.image_outlined);
    return Image.network(
      url!,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => placeholder(Icons.broken_image_outlined),
    );
  }
}

/// Top bar with back arrow, an optional round leading badge, the title and
/// a trailing widget.
class BrandAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BrandAppBar({
    super.key,
    required this.title,
    this.badge,
    this.trailing,
    this.onBack,
    this.centered = false,
  });

  /// Centre the title between the back arrow and the trailing widget.
  final bool centered;

  final String title;

  /// Widget shown between the back arrow and the title (e.g. the logo).
  final Widget? badge;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Container(
      decoration: const BoxDecoration(
        color: AuthColors.page,
        border: Border(bottom: BorderSide(color: AuthColors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                if (canPop)
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 40),
                    icon: const Icon(Icons.arrow_back,
                        color: AuthColors.ink, size: 26),
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                const SizedBox(width: 8),
                if (badge != null) ...[badge!, const SizedBox(width: 10)],
                Expanded(
                  child: Text(
                    title,
                    textAlign: centered ? TextAlign.center : TextAlign.start,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: AppText.pageTitle,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The round Bidly logo used in the detail top bar.
class LogoBadge extends StatelessWidget {
  const LogoBadge({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: AuthColors.border),
        ),
        child: ClipOval(
          child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
        ),
      );
}

/// Round navy badge with one letter (the "B" in the bid confirmation bar).
class LetterBadge extends StatelessWidget {
  const LetterBadge(this.letter, {super.key, this.size = 36});

  final String letter;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
            color: AuthColors.ink, shape: BoxShape.circle),
        child: Text(letter,
            style: const TextStyle(
                color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
      );
}

/// Small rounded label: optional icon/dot, light fill, hairline border.
class SoftChip extends StatelessWidget {
  const SoftChip(
    this.text, {
    super.key,
    this.icon,
    this.dotColor,
    this.color = AuthColors.navy,
    this.background = AuthColors.chip,
    this.fontSize = 12,
    this.bold = true,
  });

  final String text;
  final IconData? icon;
  final Color? dotColor;
  final Color color;
  final Color background;
  final double fontSize;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Icon(Icons.circle, size: 7, color: dotColor),
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    color: color)),
          ),
        ],
      ),
    );
  }
}

/// Round close button (grey circle with an X).
class CloseCircle extends StatelessWidget {
  const CloseCircle({super.key, required this.onTap, this.size = 44});

  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
              color: Color(0xFFE9ECF3), shape: BoxShape.circle),
          child: Icon(Icons.close, size: size * 0.45, color: AuthColors.ink),
        ),
      );
}

/// Dialog asking for a whole-number RWF amount. Returns null if cancelled.
Future<int?> askAmount(BuildContext context,
    {required int minimum, int? initial}) {
  final c = TextEditingController(text: (initial ?? minimum).toString());
  String? err;
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Custom bid'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            suffixText: 'RWF',
            errorText: err,
            helperText: 'At least $minimum',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final v = int.tryParse(c.text.trim());
              if (v == null || v < minimum) {
                setState(() => err = 'Enter at least $minimum');
                return;
              }
              Navigator.pop(ctx, v);
            },
            child: const Text('Use amount'),
          ),
        ],
      ),
    ),
  );
}
