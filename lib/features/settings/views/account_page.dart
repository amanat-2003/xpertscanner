import 'package:lucide_icons/lucide_icons.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/error/error_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bouncy_tap_button.dart';
import '../../../core/widgets/delete_confirmation_dialog.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/providers/auth_provider.dart';

/// Account settings: edit display name, see email, delete account.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final TextEditingController _nameController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _nameController = TextEditingController(text: auth.user?.username ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) {
      SnackbarUtils.showError(context, 'Name cannot be empty.');
      return;
    }

    setState(() => _saving = true);
    try {
      await context.read<AuthProvider>().updateUsername(newName);
      if (mounted) SnackbarUtils.showSuccess(context, 'Name updated.');
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await DeleteConfirmationDialog.show(
      context,
      title: 'Delete account?',
      message:
          'This will permanently delete your account, all your scans, and folders. This cannot be undone.',
      confirmLabel: 'Delete account',
    );
    if (!confirmed || !mounted) return;

    final authProvider = context.read<AuthProvider>();
    setState(() => _saving = true);
    try {
      // Wipe local files first so a logged-out user does not retain data.
      try {
        final fsDir = await FileUtils.fileSystemDir;
        if (await Directory(fsDir.path).exists()) {
          await Directory(fsDir.path).delete(recursive: true);
        }
      } catch (_) {
        // Best-effort — proceed with server-side deletion regardless.
      }

      await authProvider.deleteAccount();
      // Auth-guard redirect routes back to /onboarding automatically.
    } catch (e) {
      if (mounted) {
        ErrorHandler.handle(context, e);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account'),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Consumer<AuthProvider>(
          builder: (_, auth, _) {
            final user = auth.user;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: Column(
                    children: [
                      const UserAvatar(radius: 40),
                      const SizedBox(height: 12),
                      Text(
                        user?.email ?? '—',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (isDark
                                      ? AppColors.darkSurfaceVar
                                      : AppColors.surfaceVariant)
                                  .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Signed in via ${user?.authProvider ?? '—'}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.darkTextHint
                                : AppColors.textHint,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                Text(
                  'Display name',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _nameController,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    hintText: 'Enter your name',
                    prefixIcon: Icon(LucideIcons.user),
                  ),
                ),
                const SizedBox(height: 12),
                BouncyTapButton(
                  variant: ButtonVariant.primary,
                  onPressed: _saving ? null : _saveName,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(LucideIcons.check, size: 18),
                      const SizedBox(width: 8),
                      Text(_saving ? 'Saving…' : 'Save name'),
                    ],
                  ),
                ),

                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 16),

                Text(
                  'Danger zone',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Deleting your account permanently removes your scans, folders, and profile.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                BouncyTapButton(
                  variant: ButtonVariant.danger,
                  onPressed: _saving ? null : _deleteAccount,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(LucideIcons.trash2, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        _saving ? 'Deleting your account…' : 'Delete account',
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
