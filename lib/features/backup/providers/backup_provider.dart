import 'package:flutter/foundation.dart';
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
      throw _errorMessage!;
    }
  }

  Future<void> switchAccount() async {
    await disconnect();
    await connect();
  }

  void _setStatus(BackupStatus newStatus) {
    _status = newStatus;
    notifyListeners();
  }
}
