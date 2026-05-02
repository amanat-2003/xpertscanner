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
import '../widgets/developer_section.dart';
import '../widgets/settings_tile.dart';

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
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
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
                icon: Icons.person_outline_rounded,
                title: auth.user?.username ?? 'Your account',
                subtitle: auth.user?.email,
                onTap: () => context.push(RoutePaths.account),
              ),
            ),
            SettingsTile(
              icon: Icons.workspace_premium_outlined,
              title: 'Subscription',
              subtitle: 'Coming soon',
              onTap: () => SnackbarUtils.showInfo(
                context,
                'Subscriptions are coming soon.',
              ),
            ),

            const SettingsSectionHeader(title: 'Appearance'),
            Consumer<ThemeProvider>(
              builder: (_, theme, _) => SettingsTile(
                icon: theme.themeMode == ThemeMode.dark
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
                title: 'Theme',
                subtitle: theme.themeMode == ThemeMode.dark
                    ? 'Dark mode'
                    : 'Light mode',
                trailing: Switch.adaptive(
                  value: theme.themeMode == ThemeMode.dark,
                  onChanged: (_) => theme.toggle(),
                ),
                onTap: theme.toggle,
              ),
            ),

            const SettingsSectionHeader(title: 'About'),
            SettingsTile(
              icon: Icons.help_outline_rounded,
              title: 'Help & FAQ',
              onTap: () => _showHelpDialog(context),
            ),
            SettingsTile(
              icon: Icons.star_outline_rounded,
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
              icon: Icons.share_outlined,
              title: 'Share this app',
              onTap: ShareAppUtils.shareThisApp,
            ),

            const SettingsSectionHeader(title: 'Session'),
            SettingsTile(
              icon: Icons.logout_rounded,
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
