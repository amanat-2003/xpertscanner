import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/auth/providers/auth_provider.dart';
import 'bouncy_tap.dart';

/// Smart avatar widget. Behaviour:
///   - google / apple sign-in → renders [CachedNetworkImage] from
///     `users.avatar_url` (if available)
///   - email sign-in or missing url → renders initials in a colored circle
///
/// Tap forwards to [onTap]; falls back to no-op when null.
class UserAvatar extends StatelessWidget {
  final double radius;
  final VoidCallback? onTap;

  const UserAvatar({super.key, this.radius = 18, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        final user = auth.user;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accent = isDark ? AppColors.accentBlue : AppColors.primary;

        Widget avatar;
        if (user == null) {
          avatar = _initialsAvatar(
            initials: '?',
            background: accent,
            radius: radius,
          );
        } else if (_shouldUseRemote(user) && user.avatarUrl != null) {
          avatar = ClipOval(
            child: CachedNetworkImage(
              imageUrl: user.avatarUrl!,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              placeholder: (_, __) => _initialsAvatar(
                initials: _initialsFor(user),
                background: accent,
                radius: radius,
              ),
              errorWidget: (_, __, ___) => _initialsAvatar(
                initials: _initialsFor(user),
                background: accent,
                radius: radius,
              ),
            ),
          );
        } else {
          avatar = _initialsAvatar(
            initials: _initialsFor(user),
            background: accent,
            radius: radius,
          );
        }

        return BouncyTap(
          onTap: onTap,
          child: avatar,
        );
      },
    );
  }

  bool _shouldUseRemote(UserModel u) {
    final p = u.authProvider.toLowerCase();
    return p == 'google' || p == 'apple';
  }

  String _initialsFor(UserModel u) {
    final source =
        (u.username?.trim().isNotEmpty ?? false) ? u.username!.trim() : u.email;
    if (source.isEmpty) return '?';
    return source.characters.first.toUpperCase();
  }

  Widget _initialsAvatar({
    required String initials,
    required Color background,
    required double radius,
  }) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
