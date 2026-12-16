import 'package:flutter/material.dart';

import '../widgets/auth_widgets.dart';
import 'login_screen.dart';
import 'signup_screen.dart';
import '../theme/app_theme.dart';

const _navy = Color(0xFF1E3A8A);
const _ink = Color(0xFF0F1B2F);

/// First thing a signed-out user sees.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [AuthColors.pageDeep, AuthColors.page],
          ),
        ),
        child: SafeArea(
          // Buttons sit at the bottom on tall screens; short ones scroll.
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Spacer(),
                        const Center(child: _Logo()),
                        const SizedBox(height: 28),
                        const _Wordmark(),
                        const SizedBox(height: 10),
                        const Text(
                          'LIVE AUCTIONS & CURATED BIDDING',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.6,
                            color: Color(0xFF4A62A3),
                          ),
                        ),
                        const SizedBox(height: 28),
                        const Text(
                          'Bid, Win & Collect with Confidence',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: AppText.hero,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            height: 1.25,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Discover real-time auctions across Rwanda. '
                          'Transparent bidding, order tracking, and fast '
                          'delivery in RWF.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.6,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 32),
                        const _Highlights(),
                        const Spacer(),
                        const SizedBox(height: 32),
                        FilledButton(
                          onPressed: () =>
                              _open(context, const SignUpScreen()),
                          style: FilledButton.styleFrom(
                            backgroundColor: _navy,
                            minimumSize: const Size.fromHeight(50),
                            elevation: 4,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('Get Started'),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward, size: 18),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => _open(context, const LoginScreen()),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _ink,
                            minimumSize: const Size.fromHeight(52),
                            side: const BorderSide(color: AuthColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Log In'),
                        ),
                        const SizedBox(height: 20),
                        const Text.rich(
                          TextSpan(
                            text: 'By continuing, you agree to Bidly ',
                            children: [
                              TextSpan(
                                text: 'Terms of Service',
                                style: TextStyle(
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// App icon on a white rounded tile with a soft blue glow.
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 111,
      height: 111,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AuthColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x331E3A8A),
            blurRadius: 40,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Image.asset('assets/images/logo.png', width: 96, height: 96),
    );
  }
}

/// "Bidly" followed by a small navy dot.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text(
          'Bidly',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: _ink,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.only(top: 6),
          decoration: const BoxDecoration(
            color: _navy,
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }
}

/// The pill listing the three selling points.
class _Highlights extends StatelessWidget {
  const _Highlights();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AuthColors.border),
      ),
      child: const Wrap(
        alignment: WrapAlignment.center,
        spacing: 14,
        runSpacing: 8,
        children: [
          _Highlight(Icons.gpp_good, 'Order Tracking'),
          _Highlight(Icons.bolt, 'Live Real-Time Bids'),
          _Highlight(Icons.local_shipping, 'Fast Local Dispatch'),
        ],
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: _navy),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFF334155),
          ),
        ),
      ],
    );
  }
}
