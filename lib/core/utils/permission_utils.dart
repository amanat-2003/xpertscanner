import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:permission_handler/permission_handler.dart';

/// Centralized permission request helpers with permanent-denial handling.
class PermissionUtils {
  PermissionUtils._();

  /// Request camera permission. Returns true if granted.
  /// Shows a dialog directing user to Settings if permanently denied.
  static Future<bool> requestCamera(BuildContext context) async {
    return _requestPermission(
      context,
      Permission.camera,
      'Camera',
      'Camera access is needed to scan documents.',
    );
  }

  /// Request photo library add-only permission (for saving to gallery).
  static Future<bool> requestPhotos(BuildContext context) async {
    // On Android 13+ use Permission.photos; below that use storage.
    // On iOS, addOnly is sufficient for saving.
    if (Platform.isIOS) {
      return _requestPermission(
        context,
        Permission.photosAddOnly,
        'Photo Library',
        'Photo library access is needed to save images.',
      );
    }
    // Android: Permission.photos maps to READ_MEDIA_IMAGES, which we don't
    // declare (and saving doesn't need). gal saves via MediaStore and only
    // needs legacy storage access on API <=29, so let gal handle it.
    if (await Gal.hasAccess()) return true;
    return Gal.requestAccess();
  }

  /// Request notification permission. Returns true if granted.
  static Future<bool> requestNotifications(BuildContext context) async {
    return _requestPermission(
      context,
      Permission.notification,
      'Notifications',
      'Notifications are needed to show background backup progress.',
    );
  }

  static Future<bool> _requestPermission(
    BuildContext context,
    Permission permission,
    String name,
    String rationale,
  ) async {
    var status = await permission.status;

    if (status.isGranted || status.isLimited) return true;

    // If permanently denied, direct user to app settings.
    if (status.isPermanentlyDenied) {
      if (!context.mounted) return false;
      await _showSettingsDialog(context, name, rationale);
      return false;
    }

    // Request the permission.
    status = await permission.request();
    if (status.isGranted || status.isLimited) return true;

    // After request, if permanently denied, show settings dialog.
    if (status.isPermanentlyDenied) {
      if (!context.mounted) return false;
      await _showSettingsDialog(context, name, rationale);
    }

    return false;
  }

  /// Dialog that offers to open app settings.
  static Future<void> _showSettingsDialog(
    BuildContext context,
    String permissionName,
    String rationale,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$permissionName Permission Required'),
        content: Text('$rationale\n\nPlease enable it in Settings.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
}
