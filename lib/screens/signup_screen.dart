import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart';
import '../theme/app_theme.dart';

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _role = 'buyer';
  bool _hide = true;
  bool _agreed = false;
  bool _showAgreeError = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _showAgreeError = !_agreed);
    if (!valid || !_agreed) return;

    final auth = context.read<AuthState>();
    final ok = await auth.signUp(
      name: _name.text,
      email: _email.text,
      password: _password.text,
      role: _role,
    );
    if (!mounted) return;
    if (ok) {
      // Signed in now: pop back to the root so the auth gate shows Home.
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(auth.error ?? 'Sign up failed')));
    }
  }

  Widget _eye() => IconButton(
    icon: Icon(
      _hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      color: AuthColors.muted,
    ),
    onPressed: () => setState(() => _hide = !_hide),
  );

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<AuthState>().busy;
    const linkStyle = TextStyle(
      fontSize: 16,
      height: 1.5,
      color: AuthColors.ink,
      fontWeight: FontWeight.w500,
      decoration: TextDecoration.underline,
      decorationColor: AuthColors.navy,
    );
    const plain = TextStyle(fontSize: 16, height: 1.5, color: AuthColors.ink);

    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: const AuthAppBar(title: 'Sign Up'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AuthColors.chip,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AuthColors.border),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.gavel, size: 18, color: AuthColors.navy),
                      SizedBox(width: 8),
                      Text(
                        'CREATE YOUR ACCOUNT',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                          color: AuthColors.navy,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Join Bidly',
                  style: TextStyle(
                    fontSize: AppText.hero,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1,
                    color: AuthColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Bid, win, and sell unique items with other members of the community.',
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.6,
                    color: AuthColors.body,
                  ),
                ),
                const SizedBox(height: 28),
                AuthCard(
                  radius: 40,
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AuthLabel('Full Name', required: true),
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: authInput(
                          hint: 'Alex Morgan',
                          icon: Icons.person_outline,
                        ),
                        validator: (v) {
                          final s = v?.trim() ?? '';
                          if (s.isEmpty) return 'Enter your name.';
                          if (s.length < 2) return 'Name is too short.';
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      const AuthLabel('Email Address', required: true),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: authInput(
                          hint: 'alex.morgan@email.com',
                          icon: Icons.mail_outline,
                        ),
                        validator: (v) {
                          final s = v?.trim() ?? '';
                          if (s.isEmpty) return 'Enter your email.';
                          if (!_emailRe.hasMatch(s)) {
                            return 'Enter a valid email.';
                          }
                          return null;
                        },
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(6, 8, 0, 0),
                        child: Text(
                          'Enter your primary email address for auction alerts',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AuthColors.body,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const AuthLabel('Primary Role', required: true),
                      DropdownButtonFormField<String>(
                        initialValue: _role,
                        icon: const Icon(
                          Icons.unfold_more,
                          color: AuthColors.muted,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        style: const TextStyle(
                          fontSize: 16,
                          color: AuthColors.ink,
                        ),
                        decoration: authInput(icon: Icons.badge_outlined),
                        items: const [
                          DropdownMenuItem(
                            value: 'buyer',
                            child: Text('Buyer / Bidder'),
                          ),
                          DropdownMenuItem(
                            value: 'seller',
                            child: Text('Seller'),
                          ),
                        ],
                        onChanged: (v) => setState(() => _role = v ?? 'buyer'),
                      ),
                      const SizedBox(height: 18),
                      const AuthLabel('Password', required: true),
                      TextFormField(
                        controller: _password,
                        obscureText: _hide,
                        decoration: authInput(
                          hint: 'Create a password',
                          icon: Icons.lock_outline,
                          suffix: _eye(),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Create a password.';
                          }
                          if (v.length < 6) return 'Use at least 6 characters.';
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      const AuthLabel('Confirm Password', required: true),
                      TextFormField(
                        controller: _confirm,
                        obscureText: _hide,
                        decoration: authInput(
                          hint: 'Re-enter password',
                          icon: Icons.lock_reset,
                          suffix: _eye(),
                        ),
                        validator: (v) => v != _password.text
                            ? 'Passwords do not match.'
                            : null,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: Checkbox(
                              value: _agreed,
                              activeColor: AuthColors.navy,
                              side: const BorderSide(
                                color: AuthColors.muted,
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                              onChanged: (v) => setState(() {
                                _agreed = v ?? false;
                                _showAgreeError = false;
                              }),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text.rich(
                              TextSpan(
                                style: plain,
                                children: [
                                  TextSpan(text: 'I agree to the Bidly '),
                                  TextSpan(
                                    text: 'Terms of Service',
                                    style: linkStyle,
                                  ),
                                  TextSpan(text: ', '),
                                  TextSpan(
                                    text: 'Privacy Policy',
                                    style: linkStyle,
                                  ),
                                  TextSpan(text: ', and the '),
                                  TextSpan(
                                    text: 'Marketplace Bidding Rules',
                                    style: linkStyle,
                                  ),
                                  TextSpan(text: '.'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_showAgreeError)
                        Padding(
                          padding: const EdgeInsets.only(left: 40, top: 6),
                          child: Text(
                            'You must agree to continue.',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      AuthButton(
                        label: 'Create Account',
                        loading: busy,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Already have an account?',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 17, color: AuthColors.body),
                      ),
                      const SizedBox(height: 12),
                      AuthOutlineButton(
                        label: 'Log In',
                        icon: Icons.login,
                        tinted: true,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AuthColors.chip,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AuthColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        color: const Color(0xFFD3DDF7),
                        child: const Icon(
                          Icons.verified_outlined,
                          color: AuthColors.muted,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Curated Live Auctions',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AuthColors.ink,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Rare Collectibles, Vintage Goods & Art',
                              style: TextStyle(
                                fontSize: 14.5,
                                color: AuthColors.body,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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
