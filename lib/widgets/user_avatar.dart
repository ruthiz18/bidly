import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/profile_screen.dart';
import '../state/auth_state.dart';
import 'auth_widgets.dart' show AuthColors;

/// The signed-in person's round avatar: their profile picture when they
/// have one, otherwise a person icon on [color]. Tapping it opens the
/// profile page unless [onTap] says otherwise.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    this.size = 36,
    this.color = AuthColors.navy,
    this.onTap,
    this.opensProfile = true,
  });

  final double size;
  final Color color;
  final VoidCallback? onTap;

  /// False on the profile page itself.
  final bool opensProfile;

  @override
  Widget build(BuildContext context) {
    final url = context.select<AuthState, String?>((a) => a.user?.photoUrl);
    void openProfile() => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
    return GestureDetector(
      onTap: onTap ?? (opensProfile ? openProfile : null),
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: url == null
            ? Icon(Icons.person_outline, color: Colors.white, size: size * 0.5)
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(Icons.person_outline,
                    color: Colors.white, size: size * 0.5),
              ),
      ),
    );
  }
}
