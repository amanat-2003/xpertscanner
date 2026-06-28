import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/route_paths.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/share_app_utils.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/providers/auth_provider.dart';
import '../../backup/widgets/backup_tile.dart';
import '../../premium/providers/premium_provider.dart';
import '../widgets/developer_section.dart';
import '../widgets/settings_tile.dart';
import '../widgets/theme_mode_selector.dart';

/// Main Settings hub. Sections: Account, Appearance, About, Developer.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _buildHeader(context, isDark),

            const SettingsSectionHeader(title: 'Account'),
            Consumer<AuthProvider>(
              builder: (_, auth, _) => SettingsTile(
                icon: LucideIcons.user,
                title: auth.user?.username ?? 'Your account',
                subtitle: auth.user?.email,
                onTap: () => context.push(RoutePaths.account),
              ),
            ),
            Consumer<PremiumProvider>(
              builder: (_, premium, _) {
                if (premium.isPro) {
                  return SettingsTile(
                    icon: LucideIcons.gem,
                    title: 'Subscription',
                    subtitle: 'Pro — Active',
                    iconColor: AppColors.premiumBadge,
                    trailing: _ProActiveBadge(),
                    onTap: () => _showManageSubscriptionDialog(context),
                  );
                }
                if (!premium.paywallEnabled) return const SizedBox.shrink();
                return SettingsTile(
                  icon: LucideIcons.gem,
                  title: 'Subscription',
                  subtitle: 'Upgrade to Pro',
                  onTap: () => context.push(RoutePaths.paywall),
                );
              },
            ),

            const SettingsSectionHeader(title: 'Cloud Backup'),
            const BackupTile(),

            const SettingsSectionHeader(title: 'Appearance'),
            Consumer<ThemeProvider>(
              builder: (_, theme, _) => _ThemeAppearanceTile(
                themeMode: theme.themeMode,
                onChanged: theme.setMode,
              ),
            ),

            const SettingsSectionHeader(title: 'About'),
            SettingsTile(
              icon: LucideIcons.helpCircle,
              title: 'Help & FAQ',
              onTap: () => _showHelpDialog(context),
            ),
            SettingsTile(
              icon: LucideIcons.star,
              title: 'Rate this app',
              subtitle: 'Open in Play Store',
              onTap: () async {
                final ok = await ShareAppUtils.openStoreListing();
                if (!ok && context.mounted) {
                  SnackbarUtils.showError(
                    context,
                    'Could not open the store listing.',
                  );
                }
              },
            ),
            SettingsTile(
              icon: LucideIcons.share2,
              title: 'Share this app',
              onTap: ShareAppUtils.shareThisApp,
            ),

            const SettingsSectionHeader(title: 'Session'),
            SettingsTile(
              icon: LucideIcons.logOut,
              title: 'Sign out',
              iconColor: AppColors.error,
              titleColor: AppColors.error,
              onTap: () => _signOut(context),
            ),

            const DeveloperSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Consumer<AuthProvider>(
        builder: (_, auth, _) {
          final user = auth.user;
          return Row(
            children: [
              const UserAvatar(radius: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.username ?? 'Welcome back',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (user != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showManageSubscriptionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Manage Subscription'),
        content: const Text(
          'To cancel or change your plan, go to your Google Play subscriptions.',
        ),
        actions: [ 
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              const url =
                  'https://play.google.com/store/account/subscriptions';
              await ShareAppUtils.openExternalUrl(url);
            },
            child: const Text('Open Google Play'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Help & FAQ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Need help with XpertScanner?\n\nReport issues or send feedback to:'),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => ShareAppUtils.openExternalUrl(
                'mailto:amanatsinghnain@gmail.com',
              ),
              child: const Text(
                'amanatsinghnain@gmail.com',
                style: TextStyle(
                  color: AppColors.primary,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You\'ll need to sign in again to access your scans.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await context.read<AuthProvider>().signOut();
      // The auth-guard redirect in AppRouter will route to /onboarding.
    } catch (e) {
      if (context.mounted) ErrorHandler.handle(context, e);
    }
  }
}

/// Small "PRO" chip shown as trailing on the active subscription tile.
class _ProActiveBadge extends StatelessWidget {
  const _ProActiveBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'PRO',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: AppColors.success,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _ThemeAppearanceTile extends StatelessWidget {
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onChanged;

  const _ThemeAppearanceTile({
    required this.themeMode,
    required this.onChanged,
  });

  IconData get _icon => switch (themeMode) {
        ThemeMode.system => Icons.brightness_auto_rounded,
        ThemeMode.light => Icons.wb_sunny_rounded,
        ThemeMode.dark => Icons.nightlight_round,
      };

  String get _label => switch (themeMode) {
        ThemeMode.system => 'System default',
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentBlue : AppColors.primary;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.darkDivider : AppColors.divider,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(_icon, size: 20, color: accent),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Theme',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _label,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          ThemeModeSelector(selected: themeMode, onChanged: onChanged),
        ],
      ),
    );
  }
}
