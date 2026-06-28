import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../settings/widgets/settings_tile.dart';
import '../models/backup_status.dart';
import '../providers/backup_provider.dart';

class BackupTile extends StatelessWidget {
  const BackupTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<BackupProvider>(
      builder: (context, provider, child) {
        String title = 'Cloud Backup';
        String subtitle = 'Connect now to backup your scans';
        IconData icon = LucideIcons.cloud;
        Color? iconColor;
        
        switch (provider.status) {
          case BackupStatus.initial:
          case BackupStatus.disconnected:
            break;
          case BackupStatus.checking:
            subtitle = 'Checking connection...';
            break;
          case BackupStatus.connecting:
            subtitle = 'Connecting...';
            break;
          case BackupStatus.connected:
            subtitle = provider.connectedEmail ?? 'Connected';
            icon = LucideIcons.cloud;
            iconColor = AppColors.primary;
            break;
          case BackupStatus.error:
            subtitle = provider.errorMessage ?? 'Connection failed';
            icon = LucideIcons.cloudOff;
            iconColor = AppColors.error;
            break;
        }

        return SettingsTile(
          icon: icon,
          title: title,
          subtitle: subtitle,
          iconColor: iconColor,
          subtitleColor: provider.status == BackupStatus.error ? AppColors.error : null,
          trailing: (provider.status == BackupStatus.connecting || provider.status == BackupStatus.checking) 
              ? const SizedBox(
                  width: 16, 
                  height: 16, 
                  child: CircularProgressIndicator(strokeWidth: 2)
                )
              : null,
          onTap: (provider.status == BackupStatus.initial ||
                  provider.status == BackupStatus.checking ||
                  provider.status == BackupStatus.connecting)
              ? null
              : () => _handleTap(context, provider),
        );
      },
    );
  }

  Future<void> _handleTap(BuildContext context, BackupProvider provider) async {
    if (provider.status == BackupStatus.connected) {
      _showManageConnectionDialog(context, provider);
    } else {
      try {
        await provider.connect();
      } catch (e) {
        if (context.mounted) {
          SnackbarUtils.showError(context, e.toString());
        }
      }
    }
  }

  void _showManageConnectionDialog(BuildContext context, BackupProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Google Drive Backup'),
        content: Text('Connected as:\n${provider.connectedEmail}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              try {
                await provider.switchAccount();
              } catch (e) {
                if (context.mounted) {
                  SnackbarUtils.showError(context, e.toString());
                }
              }
            },
            child: const Text('Switch Account'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _confirmDisconnect(context, provider);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
  }

  void _confirmDisconnect(BuildContext context, BackupProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Disconnect Backup?'),
        content: const Text('Are you sure you want to disconnect? Your existing cloud backups will remain on Google Drive, but new scans will not be backed up until you connect again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              try {
                await provider.disconnect();
              } catch (e) {
                if (context.mounted) {
                  SnackbarUtils.showError(context, e.toString());
                }
              }
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
  }
}
