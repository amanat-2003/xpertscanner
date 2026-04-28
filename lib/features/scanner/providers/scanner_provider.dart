import 'package:flutter/foundation.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/error/global_error_handler.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../data/scanner_repository.dart';

/// Drives the scan FAB. Handles camera permission, runs the platform scanner,
/// and returns the staged image paths to the caller (Shell screen).
class ScannerProvider extends ChangeNotifier {
  ScannerProvider({
    required ScannerRepository repository,
    required PermissionService permissions,
  })  : _repository = repository,
        _permissions = permissions;

  final ScannerRepository _repository;
  final PermissionService _permissions;
  bool _busy = false;

  bool get busy => _busy;

  Future<List<String>?> startScan() async {
    if (_busy) return null;
    _setBusy(true);
    try {
      final perm = await _permissions.ensureCamera();
      switch (perm) {
        case PermissionResult.granted:
          break;
        case PermissionResult.denied:
          AppSnackbar.showError(AppStrings.cameraPermissionDenied);
          return null;
        case PermissionResult.permanentlyDenied:
          AppSnackbar.showError(AppStrings.permissionPermanentlyDenied);
          await _permissions.openSettings();
          return null;
      }
      return await _repository.scan();
    } catch (e, st) {
      GlobalErrorHandler.report(e, st);
      return null;
    } finally {
      _setBusy(false);
    }
  }

  void _setBusy(bool value) {
    if (_busy == value) return;
    _busy = value;
    notifyListeners();
  }
}
