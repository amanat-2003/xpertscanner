import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/scan_actions/delete_confirmation_dialog.dart';
import '../../../core/widgets/scan_actions/rename_dialog.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/providers/auth_provider.dart';

/// Settings page reached by tapping the user avatar in either tab.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const _appStoreId = 'com.anamiapps.xpertscanner';
  static const _supportEmail = 'support@anamiapps.com';
  static const _devLinkedIn = 'https://www.linkedin.com/in/amanat-coder/';
  static const _devGitHub = 'https://github.com/amanat-2003';

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      SnackbarUtils.showError(context, 'Could not open link.');
    }
  }

  Future<void> _editName(BuildContext context, AuthProvider auth) async {
    final newName = await RenameDialog.show(context, auth.user?.username ?? '');
    if (newName == null || newName.isEmpty) return;
    final ok = await auth.updateUsername(newName);
    if (!context.mounted) return;
    if (ok) {
      SnackbarUtils.showSuccess(context, 'Name updated.');
    } else {
      SnackbarUtils.showError(
        context,
        auth.errorMessage ?? 'Could not update name.',
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context, AuthProvider auth) async {
    final ok = await DeleteConfirmationDialog.show(
      context,
      title: 'Delete account?',
      message:
          'This permanently deletes your profile, scans, and folders. '
          'This cannot be undone.',
    );
    if (!ok) return;
    final done = await auth.deleteAccount();
    if (!context.mounted) return;
    if (done) {
      SnackbarUtils.showSuccess(context, 'Account deleted.');
      // GoRouter redirect will route to /onboarding via auth listener.
    } else {
      SnackbarUtils.showError(
        context,
        auth.errorMessage ?? 'Could not delete account.',
      );
    }
  }

  Future<void> _signOut(BuildContext context, AuthProvider auth) async {
    HapticFeedback.mediumImpact();
    await auth.signOut();
  }

  void _shareApp() {
    Share.share(
      'Check out XpertScanner — fast, beautiful document scanning.\n'
      'https://play.google.com/store/apps/details?id=$_appStoreId',
      subject: 'XpertScanner',
    );
  }

  Future<void> _rate(BuildContext context) async {
    // Try market:// first (Android), then web fallback.
    final market = Uri.parse('market://details?id=$_appStoreId');
    if (await canLaunchUrl(market)) {
      await launchUrl(market);
      return;
    }
    if (!context.mounted) return;
    await _openUrl(
      context,
      'https://play.google.com/store/apps/details?id=$_appStoreId',
    );
  }

  Future<void> _contactSupport(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: _supportEmail,
      query: 'subject=XpertScanner Support',
    );
    final ok = await launchUrl(uri);
    if (!ok && context.mounted) {
      SnackbarUtils.showError(context, 'Could not open mail app.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Consumer2<AuthProvider, ThemeProvider>(
          builder: (context, auth, theme, _) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _ProfileHeader(
                  auth: auth,
                  onEditName: () => _editName(context, auth),
                ),
                const SizedBox(height: 24),

                _SectionHeader(title: 'Account'),
                _SettingsCard(
                  children: [
                    _SettingTile(
                      icon: Icons.badge_outlined,
                      title: 'Edit name',
                      subtitle: auth.user?.username ?? 'Add your name',
                      onTap: () => _editName(context, auth),
                    ),
                    _SettingTile(
                      icon: Icons.email_outlined,
                      title: 'Email',
                      subtitle: auth.user?.email ?? '—',
                      enabled: false,
                    ),
                    _SettingTile(
                      icon: Icons.delete_forever_outlined,
                      title: 'Delete account',
                      titleColor: AppColors.error,
                      iconColor: AppColors.error,
                      onTap: () => _confirmDelete(context, auth),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                _SectionHeader(title: 'Appearance'),
                _SettingsCard(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      secondary: Icon(
                        theme.isDark
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                        color: AppColors.textSecondary,
                      ),
                      title: Text(
                        'Dark mode',
                        style: context.textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        theme.isDark ? 'On' : 'Off',
                        style: context.textTheme.bodySmall,
                      ),
                      value: theme.isDark,
                      onChanged: (_) {
                        HapticFeedback.selectionClick();
                        theme.toggle();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                _SectionHeader(title: 'Subscriptions'),
                _SettingsCard(
                  children: [
                    _SettingTile(
                      icon: Icons.workspace_premium_outlined,
                      title: 'XpertScanner Pro',
                      subtitle: 'Coming soon',
                      enabled: false,
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                _SectionHeader(title: 'Support'),
                _SettingsCard(
                  children: [
                    _SettingTile(
                      icon: Icons.help_outline_rounded,
                      title: 'Help & feedback',
                      onTap: () => _contactSupport(context),
                    ),
                    _SettingTile(
                      icon: Icons.star_outline_rounded,
                      title: 'Rate this app',
                      onTap: () => _rate(context),
                    ),
                    _SettingTile(
                      icon: Icons.share_outlined,
                      title: 'Share app',
                      onTap: _shareApp,
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                _SettingsCard(
                  children: [
                    _SettingTile(
                      icon: Icons.logout_rounded,
                      title: 'Sign out',
                      titleColor: AppColors.error,
                      iconColor: AppColors.error,
                      onTap: () => _signOut(context, auth),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                _DeveloperCard(
                  onLinkedIn: () => _openUrl(context, _devLinkedIn),
                  onGitHub: () => _openUrl(context, _devGitHub),
                ),
                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final AuthProvider auth;
  final VoidCallback onEditName;
  const _ProfileHeader({required this.auth, required this.onEditName});

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          UserAvatar(user: auth.user, size: 64),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  auth.user?.username?.isNotEmpty == true
                      ? auth.user!.username!
                      : 'Set your name',
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  auth.user?.email ?? '',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          BouncyTap(
            onTap: onEditName,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.edit_outlined, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
      child: Text(
        title.toUpperCase(),
        style: context.textTheme.labelSmall?.copyWith(
          color: AppColors.textHint,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: BorderRadius.circular(20),
      padding: EdgeInsets.zero,
      child: Column(
        children: List.generate(children.length, (i) {
          return Column(
            children: [
              children[i],
              if (i < children.length - 1)
                Divider(
                  height: 1,
                  thickness: 0.5,
                  indent: 56,
                  color: AppColors.divider,
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? titleColor;
  final bool enabled;

  const _SettingTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.iconColor,
    this.titleColor,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      enabled: enabled,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Icon(icon, color: iconColor ?? AppColors.textSecondary),
      title: Text(
        title,
        style: context.textTheme.titleSmall?.copyWith(color: titleColor),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: context.textTheme.bodySmall?.copyWith(
                color: AppColors.textHint,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      trailing: onTap != null
          ? Icon(Icons.chevron_right_rounded, color: AppColors.textHint)
          : null,
      onTap: enabled ? onTap : null,
    );
  }
}

class _DeveloperCard extends StatelessWidget {
  final VoidCallback onLinkedIn;
  final VoidCallback onGitHub;
  const _DeveloperCard({required this.onLinkedIn, required this.onGitHub});

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primary,
                child: Text(
                  'AS',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Built by Amanat Singh',
                      style: context.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Independent developer',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: AppColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _DevLinkButton(
                  icon: Icons.work_outline_rounded,
                  label: 'LinkedIn',
                  onTap: onLinkedIn,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DevLinkButton(
                  icon: Icons.code_rounded,
                  label: 'GitHub',
                  onTap: onGitHub,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DevLinkButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _DevLinkButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(
              label,
              style: context.textTheme.labelLarge?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
