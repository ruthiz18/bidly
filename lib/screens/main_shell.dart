import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/my_bids_state.dart';
import '../widgets/auth_widgets.dart' show AuthColors;
import 'home_screen.dart';
import 'list_item_screen.dart';
import 'my_bids_screen.dart';
import 'my_sales_screen.dart';
import 'outbid_alert_host.dart';
import 'profile_screen.dart';

/// Signed-in shell: bottom navigation between Home, My Bids, My Sales and
/// Profile, a raised Sell button in the middle, and the outbid alert
/// listener sitting above all of them.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final outbidCount = context.select<MyBidsState, int>(
      (s) => s.outbid.length,
    );
    return OutbidAlertHost(
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            HomeScreen(onOpenProfile: () => setState(() => _index = 3)),
            const MyBidsScreen(),
            const MySalesScreen(),
            const ProfileScreen(),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AuthColors.border)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 68,
              child: Row(
                children: [
                  _item(0, Icons.home_outlined, Icons.home, 'Home'),
                  _item(
                    1,
                    Icons.gavel_outlined,
                    Icons.gavel,
                    'My Bids',
                    badge: outbidCount,
                  ),
                  _sell(context),
                  _item(
                    2,
                    Icons.storefront_outlined,
                    Icons.storefront,
                    'My Sales',
                  ),
                  _item(3, Icons.person_outline, Icons.person, 'Profile'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(
    int i,
    IconData icon,
    IconData active,
    String label, {
    int badge = 0,
  }) {
    final on = _index == i;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _index = i),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: on ? AuthColors.chip : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Badge(
                  isLabelVisible: badge > 0,
                  label: Text('$badge'),
                  child: Icon(
                    on ? active : icon,
                    size: 22,
                    color: on ? AuthColors.navy : AuthColors.muted,
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                      color: on ? AuthColors.navy : AuthColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sell(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ListItemScreen())),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AuthColors.navy,
                shape: BoxShape.circle,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x401B3A8C),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(Icons.add, color: Colors.white),
            ),
            const SizedBox(height: 3),
            const Text(
              'Sell',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: AuthColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
