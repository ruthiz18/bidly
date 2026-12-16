import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../services/cloudinary_service.dart';
import '../state/auth_state.dart';
import '../state/my_bids_state.dart';
import '../widgets/auth_widgets.dart' show AuthCard, AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/item_card.dart';
import '../widgets/user_avatar.dart';
import '../widgets/with_text_controller.dart';
import 'notifications_screen.dart';
import 'wallet_screen.dart';
import 'watchlist_screen.dart';
import '../theme/app_theme.dart';

/// Profile and preferences. Every number is computed, never stored: active
/// bids and wins come from My Bids, "spent" is the sum of won auctions.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _levels = [
    (0, 'Level 1 Member', 'Member Tier'),
    (100000, 'Level 2 Active Bidder', 'Bidder Tier'),
    (1000000, 'Level 3 VIP Collector', 'VIP Tier'),
    (5000000, 'Level 4 Elite Patron', 'Elite Tier'),
  ];

  static String _short(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(2)}M';
    if (n >= 1000) return '${(n / 1000).round()}K';
    return '$n';
  }

  bool _uploading = false;
  double _progress = 0;

  Widget _initials(String name) => Center(
        child: Text(initialsOf(name),
            style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w600,
                color: Colors.white)),
      );

  void _say(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  /// Bottom sheet: gallery, camera, or remove the current picture.
  Future<void> _choosePhoto(bool hasPhoto) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remove photo'),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    final auth = context.read<AuthState>();
    if (choice == 'remove') {
      setState(() => _uploading = true);
      final ok = await auth.setPhoto(null);
      if (!mounted) return;
      setState(() => _uploading = false);
      if (!ok) _say('Could not remove your photo. Try again.');
      return;
    }

    final XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 800, // a profile picture does not need more
        imageQuality: 85,
      );
    } catch (_) {
      _say('Could not open the photo picker.');
      return;
    }
    if (file == null || !mounted) return;

    setState(() {
      _uploading = true;
      _progress = 0;
    });
    try {
      final url = await CloudinaryService().upload(
        file,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      final ok = await auth.setPhoto(url);
      if (!ok) _say('Uploaded, but your profile could not be saved. Try again.');
    } on UploadException catch (e) {
      _say(e.message);
    } catch (_) {
      _say('The photo could not be uploaded. Try again.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _editProfile() async {
    final auth = context.read<AuthState>();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => WithTextController(
        text: auth.user?.name ?? '',
        builder: (ctx, controller) => AlertDialog(
          title: const Text('Edit profile'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Display name'),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
                onPressed: () {
                  final t = controller.text.trim();
                  if (t.length < 2) return;
                  Navigator.pop(ctx, t);
                },
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (name == null || !mounted || name == auth.user?.name) return;
    final err = await auth.updateName(name);
    if (mounted) _say(err ?? 'Profile updated.');
  }

  Future<void> _signOutEverywhere() async {
    final auth = context.read<AuthState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out everywhere?'),
        content: const Text(
            'Every phone and browser signed in to your account will be signed out, including this one.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sign out all')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await auth.signOutEverywhere();
    if (err != null && mounted) _say(err);
  }

  Future<void> _deleteAccount() async {
    final auth = context.read<AuthState>();
    final password = await showDialog<String>(
      context: context,
      builder: (_) => WithTextController(
        builder: (ctx, controller) => AlertDialog(
          title: const Text('Delete your account?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'This permanently removes your profile. Your past bids and listings stay visible to the people involved. Enter your password to confirm.'),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, controller.text),
                child: const Text('Delete')),
          ],
        ),
      ),
    );
    if (password == null || password.isEmpty || !mounted) return;
    final err = await auth.deleteAccount(password);
    if (err != null && mounted) _say(err);
  }

  Widget _verifyBanner(AuthState auth) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6DD),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0DCA0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Verify your email',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AuthColors.ink)),
          const SizedBox(height: 4),
          const Text(
              'We sent a link to your inbox. Open it, then tap "I verified".',
              style: TextStyle(fontSize: 14, color: AuthColors.body)),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton(
                onPressed: () async {
                  final ok = await auth.resendVerification();
                  if (mounted) {
                    _say(ok ? 'Verification email sent.' : 'Could not send it.');
                  }
                },
                child: const Text('Resend'),
              ),
              TextButton(
                onPressed: () async {
                  final ok = await auth.refreshVerified();
                  if (mounted && !ok) _say('Not verified yet.');
                },
                child: const Text('I verified'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _logOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will need to sign in again to bid or sell.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sign out')),
        ],
      ),
    );
    if (ok == true && mounted) await context.read<AuthState>().logOut();
  }

  void _info(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final bids = context.watch<MyBidsState>();
    final user = auth.user;
    if (auth.uid == null) {
      // Signed out while this page was opened on top of another one: go back
      // to the first screen so the welcome page shows.
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) navigator.popUntil((route) => route.isFirst);
        });
      }
      return const SizedBox.shrink();
    }

    final name = (user?.name.isNotEmpty ?? false) ? user!.name : 'Bidly member';
    final ready = !bids.loading && bids.error == null;
    final List<MyBidEntry> won = ready ? bids.won : const [];
    final spent = won.fold<int>(0, (s, e) => s + e.item.highestBid);

    var level = 0;
    for (var i = 0; i < _levels.length; i++) {
      if (spent >= _levels[i].$1) level = i;
    }
    final top = level == _levels.length - 1;
    final next = top ? null : _levels[level + 1];
    final progress = top
        ? 1.0
        : ((spent - _levels[level].$1) / (next!.$1 - _levels[level].$1))
            .clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: AuthColors.page,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TopBar(
              onBell: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const NotificationsScreen())),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  if (!auth.emailVerified) _verifyBanner(auth),
                  _card(name, user?.role == 'seller', user?.createdAt,
                      user?.photoUrl),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _Stat(
                            Icons.gavel,
                            ready ? '${bids.active.length}' : '…',
                            'Active Bids'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Stat(Icons.emoji_events_outlined,
                            ready ? '${won.length}' : '…', 'Items Won'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Stat(Icons.payments_outlined,
                            ready ? _short(spent) : '…', 'Spent (RWF)'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _levelCard(
                    title: _levels[level].$2,
                    progress: progress,
                    text: top
                        ? 'Top tier reached: ${ItemCard.formatRwf(spent)} spent'
                        : '${_short(spent)} of ${_short(next!.$1)} RWF spent to ${next.$3}',
                  ),
                  const SizedBox(height: 22),
                  const _Heading('Your Activity'),
                  const SizedBox(height: 8),
                  AuthCard(
                    radius: 32,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    child: Column(
                      children: [
                        _LinkRow(
                          icon: Icons.favorite_border,
                          title: 'Watchlist',
                          sub: 'Auctions you saved to follow',
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const WatchlistScreen())),
                        ),
                        const Divider(height: 1, color: AuthColors.border),
                        _LinkRow(
                          icon: Icons.account_balance_wallet_outlined,
                          title: 'Orders & Wallet',
                          sub: 'Purchases, sales, earnings and receipts',
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const WalletScreen())),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const _Heading('Auction Preferences'),
                  const SizedBox(height: 8),
                  AuthCard(
                    radius: 32,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    child: Column(
                      children: [
                        _PrefRow(
                          icon: Icons.notifications_active_outlined,
                          title: 'Outbid Alerts',
                          sub: 'Pop up while the app is open',
                          value: bids.alertsEnabled,
                          onChanged: bids.setAlertsEnabled,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const _Heading('Guidance & Transparency'),
                  const SizedBox(height: 8),
                  AuthCard(
                    radius: 32,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    child: Column(
                      children: [
                        _LinkRow(
                          icon: Icons.balance,
                          title: 'Auction Rules & Fairness Guide',
                          sub:
                              'How bidding and deadlines work',
                          onTap: () => _info('Auction Rules & Fairness',
                              'Every bid must beat the current highest bid by at least ${ItemCard.formatRwf(1000)}. Bids cannot be withdrawn once placed. The server clock decides when an auction ends, and a bid that lands after the deadline is refused. Sellers cannot bid on their own items.'),
                        ),
                        const Divider(height: 1, color: AuthColors.border),
                        _LinkRow(
                          icon: Icons.verified_user_outlined,
                          title: 'Bidly Trust & Safety',
                          sub:
                              'Payments, reports and staying safe',
                          onTap: () => _info('Bidly Trust & Safety',
                              'This is a class project: payments are a demo and no money is charged or held. Use the flag on a listing to report it. Sellers confirm their description is accurate when they publish.'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  GestureDetector(
                    onTap: _logOut,
                    child: Container(
                      height: 56,
                      decoration: BoxDecoration(
                        color: AuthColors.field,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AuthColors.border),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.logout, size: 20, color: AuthColors.ink),
                          SizedBox(width: 10),
                          Text('Sign Out of Bidly',
                              style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w500,
                                  color: AuthColors.ink)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton(
                      onPressed: _signOutEverywhere,
                      child: const Text('Sign out of all devices',
                          style: TextStyle(color: AuthColors.muted)),
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: _deleteAccount,
                      child: const Text('Delete my account',
                          style: TextStyle(color: AuthColors.muted)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Center(
                    child: Text('Bidly Marketplace',
                        style: TextStyle(
                            fontSize: 13, color: AuthColors.muted)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(String name, bool seller, DateTime? since, String? photoUrl) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: AuthColors.border),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFEDF1FC)],
        ),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F1B3A8C), blurRadius: 16, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: _uploading ? null : () => _choosePhoto(photoUrl != null),
            child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 118,
                height: 118,
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AuthColors.navy,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x331B3A8C),
                        blurRadius: 16,
                        offset: Offset(0, 6)),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  alignment: Alignment.center,
                  children: [
                    if (photoUrl != null)
                      Image.network(photoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _initials(name))
                    else
                      _initials(name),
                    if (_uploading)
                      Container(
                        color: Colors.black45,
                        alignment: Alignment.center,
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Colors.white,
                            value: _progress <= 0 || _progress >= 1
                                ? null
                                : _progress,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 2,
                bottom: 4,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AuthColors.border),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x261B3A8C),
                          blurRadius: 6,
                          offset: Offset(0, 2)),
                    ],
                  ),
                  child: const Icon(Icons.photo_camera_outlined,
                      size: 18, color: AuthColors.navy),
                ),
              ),
            ],
          ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(name,
                  style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.5,
                      color: AuthColors.ink)),
              if (context.read<AuthState>().emailVerified)
                const SoftChip('Email Verified', fontSize: 12.5, bold: false),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${seller ? 'Seller' : 'Bidder'} • Member since ${since?.year ?? DateTime.now().year}',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 16, height: 1.4, color: AuthColors.body),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _editProfile,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: AuthColors.chip,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AuthColors.border),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.edit_outlined,
                            size: 18, color: AuthColors.navy),
                        SizedBox(width: 8),
                        Text('Edit Profile',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AuthColors.navy)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const WalletScreen())),
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: AuthColors.navy,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x401B3A8C),
                            blurRadius: 12,
                            offset: Offset(0, 5)),
                      ],
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.account_balance_wallet_outlined,
                            size: 18, color: Colors.white),
                        SizedBox(width: 8),
                        Text('Bidly Wallet',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _levelCard(
      {required String title, required double progress, required String text}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AuthColors.chip,
        border: Border.all(color: AuthColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
            child: const Icon(Icons.workspace_premium_outlined,
                size: 28, color: AuthColors.ink),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: AuthColors.ink)),
                    ),
                    Text('${(progress * 100).round()}%',
                        style: const TextStyle(
                            fontSize: 13, color: AuthColors.body)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFDCE3F5),
                    color: AuthColors.navy,
                  ),
                ),
                const SizedBox(height: 6),
                Text(text,
                    style: const TextStyle(
                        fontSize: 12.5, color: AuthColors.body)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBell});

  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: AuthColors.page,
        border: Border(bottom: BorderSide(color: AuthColors.border)),
      ),
      child: Row(
        children: [
          if (Navigator.of(context).canPop())
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40),
              icon: const Icon(Icons.arrow_back,
                  color: AuthColors.ink, size: 26),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          const LogoBadge(size: 40),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Profile',
                style: TextStyle(
                    fontSize: AppText.pageTitle,
                    fontWeight: FontWeight.w500,
                    color: AuthColors.ink)),
          ),
          GestureDetector(
            onTap: onBell,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.notifications_none,
                  size: 26, color: AuthColors.ink),
            ),
          ),
          const SizedBox(width: 6),
          const UserAvatar(
              size: 40, color: AuthColors.ink, opensProfile: false),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Text(text,
            style: const TextStyle(
                fontSize: AppText.section,
                fontWeight: FontWeight.w500,
                color: AuthColors.ink)),
      );
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.value, this.label);

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AuthColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
                color: Color(0xFFE2E7F7), shape: BoxShape.circle),
            child: Icon(icon, size: 19, color: AuthColors.body),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w500,
                    color: AuthColors.ink)),
          ),
          Text(label,
              style:
                  const TextStyle(fontSize: 13, color: AuthColors.body)),
        ],
      ),
    );
  }
}

class _PrefRow extends StatelessWidget {
  const _PrefRow({
    required this.icon,
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
                color: Color(0xFFE9ECF3), shape: BoxShape.circle),
            child: Icon(icon, size: 21, color: AuthColors.body),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: AppText.itemTitle,
                        fontWeight: FontWeight.w500,
                        color: AuthColors.ink)),
                Text(sub,
                    style: const TextStyle(
                        fontSize: 15, height: 1.35, color: AuthColors.body)),
              ],
            ),
          ),
          Switch(
            value: value,
            activeTrackColor: AuthColors.navy,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.sub,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                  color: Color(0xFFE9ECF3), shape: BoxShape.circle),
              child: Icon(icon, size: 21, color: AuthColors.body),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: AppText.itemTitle,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                          color: AuthColors.ink)),
                  const SizedBox(height: 2),
                  Text(sub,
                      style: const TextStyle(
                          fontSize: 15, height: 1.35, color: AuthColors.body)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AuthColors.ink),
          ],
        ),
      ),
    );
  }
}
