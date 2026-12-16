import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import 'user_avatar.dart';
import '../theme/app_theme.dart';

/// Colours and building blocks shared by the Welcome, Sign Up and Log In
/// screens, matching the onboarding designs.
class AuthColors {
  AuthColors._();

  static const navy = Color(0xFF1B3A8C); // buttons, avatar, links
  static const ink = Color(0xFF0F1B3D); // headings
  static const body = Color(0xFF4A5470); // paragraph text
  static const muted = Color(0xFF5B6685); // hints, icons
  static const page = Color(0xFFF7F9FE); // page background
  static const pageDeep = Color(0xFFE8EDFA); // gradient end
  static const field = Color(0xFFEFF3FC); // input fill
  static const border = Color(0xFFD9E0F3); // card / input outline
  static const chip = Color(0xFFE6ECFB); // chip / banner fill
}

const _softShadow = [
  BoxShadow(color: Color(0x141B3A8C), blurRadius: 24, offset: Offset(0, 8)),
];

/// White rounded container with a hairline border and soft shadow.
class AuthCard extends StatelessWidget {
  const AuthCard({
    super.key,
    required this.child,
    this.radius = 36,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AuthColors.border),
        boxShadow: _softShadow,
      ),
      child: child,
    );
  }
}

/// Top bar: optional back arrow, title, and the round avatar button.
class AuthAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AuthAppBar({super.key, required this.title});

  final String title;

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
                    icon: const Icon(
                      Icons.arrow_back,
                      color: AuthColors.ink,
                      size: 26,
                    ),
                    onPressed: () => Navigator.of(context).maybePop(),
                  )
                else
                  const SizedBox(width: 12),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: AppText.pageTitle,
                    fontWeight: FontWeight.w500,
                    color: AuthColors.ink,
                  ),
                ),
                const Spacer(),
                // Signed out (log in, sign up) there is no profile to open.
                if (context.select<AuthState, bool>((a) => a.isSignedIn))
                  const UserAvatar()
                else
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AuthColors.navy,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.person_outline,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Field label, with an optional red required star.
class AuthLabel extends StatelessWidget {
  const AuthLabel(this.text, {super.key, this.required = false});

  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text.rich(
        TextSpan(
          text: text,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: AuthColors.ink,
          ),
          children: [
            if (required)
              const TextSpan(
                text: '  *',
                style: TextStyle(
                  color: Color(0xFFD32F2F),
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pill input decoration with a light border, as in the designs.
InputDecoration authInput({String? hint, IconData? icon, Widget? suffix}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(999),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: AuthColors.muted, fontSize: 16),
    filled: true,
    fillColor: AuthColors.field,
    prefixIcon: icon == null ? null : Icon(icon, color: AuthColors.muted),
    suffixIcon: suffix,
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
    border: border(AuthColors.border),
    enabledBorder: border(AuthColors.border),
    focusedBorder: border(AuthColors.navy, 1.5),
    errorBorder: border(const Color(0xFFD32F2F)),
    focusedErrorBorder: border(const Color(0xFFD32F2F), 1.5),
  );
}

/// Full-width navy pill with label, arrow and soft shadow.
class AuthButton extends StatelessWidget {
  const AuthButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.arrow_forward,
    this.loading = false,
    this.height = 56,
    this.bold = false,
    this.iconFirst = false,
  });

  /// Put the icon before the label instead of after it.
  final bool iconFirst;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final double height;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: Color(0x401B3A8C),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AuthColors.navy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AuthColors.navy.withValues(alpha: 0.6),
          minimumSize: Size.fromHeight(height),
          elevation: 0,
          shape: const StadiumBorder(),
        ),
        child: loading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null && iconFirst) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  if (icon != null && !iconFirst) ...[
                    const SizedBox(width: 8),
                    Icon(icon, size: 20),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Light pill button (white or tinted fill, navy text, hairline border).
class AuthOutlineButton extends StatelessWidget {
  const AuthOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.tinted = false,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: tinted ? AuthColors.field : Colors.white,
        foregroundColor: AuthColors.navy,
        minimumSize: const Size.fromHeight(56),
        shape: const StadiumBorder(),
        side: const BorderSide(color: AuthColors.border),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 6)],
          Text(label),
        ],
      ),
    );
  }
}

/// Logo inside a white circle with soft shadow.
class AuthLogo extends StatelessWidget {
  const AuthLogo({super.key, required this.size, this.badge = false});

  final double size;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final inner = size * 0.74;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x261B3A8C),
                  blurRadius: 28,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(inner * 0.28),
              child: Image.asset(
                'assets/images/logo.png',
                width: inner,
                height: inner,
                fit: BoxFit.cover,
              ),
            ),
          ),
          if (badge)
            Positioned(
              right: size * 0.02,
              bottom: size * 0.04,
              child: Container(
                width: size * 0.27,
                height: size * 0.27,
                decoration: BoxDecoration(
                  color: AuthColors.navy,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: Icon(
                  Icons.gavel,
                  color: Colors.white,
                  size: size * 0.14,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
