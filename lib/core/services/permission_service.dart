import 'package:permission_handler/permission_handler.dart';

/// Encapsulates camera + photos permission flows. Returns a tri-state result
/// so callers can distinguish "denied this time" from "permanently denied".
enum PermissionResult { granted, denied, permanentlyDenied }

class PermissionService {
  PermissionService._();
  static final PermissionService instance = PermissionService._();

  Future<PermissionResult> ensureCamera() => _ensure(Permission.camera);

  /// Photos / gallery write permission. The package handles the
  /// Android 13+ vs older photo perm split internally.
  Future<PermissionResult> ensurePhotosAddOnly() async {
    final added = await _ensure(Permission.photosAddOnly);
    if (added != PermissionResult.denied) return added;
    // Older Androids fall back to write_external_storage.
    return _ensure(Permission.storage);
  }

  Future<PermissionResult> _ensure(Permission permission) async {
    final status = await permission.status;
    if (status.isGranted || status.isLimited) return PermissionResult.granted;
    if (status.isPermanentlyDenied) return PermissionResult.permanentlyDenied;

    final result = await permission.request();
    if (result.isGranted || result.isLimited) return PermissionResult.granted;
    if (result.isPermanentlyDenied) return PermissionResult.permanentlyDenied;
    return PermissionResult.denied;
  }

  Future<bool> openSettings() => openAppSettings();
}
