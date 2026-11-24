import 'package:flutter/foundation.dart';
import '../../../core/logger/app_logger.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../models/backup_status.dart';
import '../repositories/backup_repository.dart';

class BackupProvider extends ChangeNotifier {
  final BackupRepository _repository;

  BackupStatus _status = BackupStatus.initial;
  String? _connectedEmail;
  String? _errorMessage;

  BackupProvider(this._repository) {
    _checkConnection();
  }

  BackupStatus get status => _status;
  String? get connectedEmail => _connectedEmail;
  String? get errorMessage => _errorMessage;

  Future<void> _checkConnection() async {
    try {
      _setStatus(BackupStatus.checking);
      final account = await _repository.signInSilently();
      if (account != null) {
        _connectedEmail = account.email;
        _setStatus(BackupStatus.connected);
      } else {
        _setStatus(BackupStatus.disconnected);
      }
    } catch (e) {
      // Silently fail to disconnected state on app startup if silent sign in fails
      _setStatus(BackupStatus.disconnected);
    }
  }

  Future<void> connect() async {
    try {
      _setStatus(BackupStatus.connecting);
      _errorMessage = null;
      
      final account = await _repository.signIn();
      
      if (account != null) {
        _connectedEmail = account.email;
        _setStatus(BackupStatus.connected);
      } else {
        _errorMessage = 'Sign in cancelled';
        _setStatus(BackupStatus.error);
        throw _errorMessage!;
      }
    } catch (e) {
      _errorMessage = e.toString();
      _setStatus(BackupStatus.error);
      // Declined Drive access gets its own message instead of a generic failure.
      SnackbarUtils.showError(
        null,
        e is DriveScopeDeniedException
            ? _errorMessage!
            : 'Connection failed: $_errorMessage',
      );
      throw _errorMessage!;
    }
  }

  Future<void> disconnect() async {
    try {
      await _repository.signOut();
      _connectedEmail = null;
      _errorMessage = null;
      _setStatus(BackupStatus.disconnected);
    } catch (e) {
      _errorMessage = 'Failed to sign out: $e';
      _setStatus(BackupStatus.error);
      SnackbarUtils.showError(null, _errorMessage!);
      throw _errorMessage!;
    }
  }

  Future<void> switchAccount() async {
    await disconnect();
    await connect();
  }

  /// Attempts to delete a scan from Drive in the foreground.
  /// Fails silently to ensure it doesn't block local deletion.
  Future<void> deleteScanFromDrive(String scanId) async {
    try {
      final fileName = '$scanId.zip';
      await _repository.deleteScanFromDrive(fileName);
    } catch (e) {
      logger.logRed('BackupProvider: Failed to delete scan $scanId from Drive: $e');
    }
  }

  void _setStatus(BackupStatus newStatus) {
    _status = newStatus;
    notifyListeners();
  }
}
