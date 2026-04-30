import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../features/auth/models/user_model.dart';
import '../theme/app_colors.dart';
import 'bouncy_tap.dart';

/// Circular user avatar.
///
/// * Google sign-in users → cached network image of `user.avatarUrl`.
/// * Apple / email users → gradient circle with initials.
///   (Apple Sign-In does NOT expose avatar URLs — confirmed via the
///   `sign_in_with_apple` API surface; only e-mail and full-name on
///   first sign-in.)
class UserAvatar extends StatelessWidget {
  final UserModel? user;
  final double size;
  final VoidCallback? onTap;

  const UserAvatar({super.key, required this.user, this.size = 36, this.onTap});

  String _initials() {
    final source = user?.username?.trim().isNotEmpty == true
        ? user!.username!.trim()
        : (user?.email ?? '?');
    final parts = source.split(RegExp(r'[\s@.]+'));
    final letters = parts
        .where((p) => p.isNotEmpty)
        .map((p) => p[0].toUpperCase())
        .toList();
    if (letters.isEmpty) return '?';
    if (letters.length == 1) return letters.first;
    return '${letters.first}${letters[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final url = user?.avatarUrl;
    final hasUrl = url != null && url.isNotEmpty;

    final Widget content = hasUrl
        ? ClipOval(
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              width: size,
              height: size,
              placeholder: (_, __) => _fallback(isDark),
              errorWidget: (_, __, ___) => _fallback(isDark),
            ),
          )
        : _fallback(isDark);

    return BouncyTap(
      onTap: onTap,
      child: SizedBox(width: size, height: size, child: content),
    );
  }

  Widget _fallback(bool isDark) {
    final accent = isDark ? AppColors.accentBlue : AppColors.primary;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent, accent.withValues(alpha: 0.6)],
        ),
      ),
      child: Text(
        _initials(),
        style: TextStyle(
          fontSize: size * 0.40,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
