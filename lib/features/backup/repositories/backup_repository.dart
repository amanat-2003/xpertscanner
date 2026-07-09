import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/logger/app_logger.dart';
import '../services/drive_upload_helper.dart';

class BackupRepository {
  late final GoogleSignIn _googleSignIn;

  BackupRepository() {
    final scope = AppConfig.gdBackupScope == GDriveScope.appData
        ? 'https://www.googleapis.com/auth/drive.appdata'
        : 'https://www.googleapis.com/auth/drive.file';

    _googleSignIn = GoogleSignIn(
      serverClientId: AppConfig.googleWebClientId,
      scopes: [scope],
    );
  }

  Future<GoogleSignInAccount?> signIn() async {
    return await _googleSignIn.signIn();
  }

  Future<GoogleSignInAccount?> signInSilently() async {
    return await _googleSignIn.signInSilently();
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
  }
  
  /// Helper to get the current account directly if needed
  GoogleSignInAccount? get currentAccount => _googleSignIn.currentUser;

  /// Ensures the background service is running. This MUST be called while the app
  /// is still in the foreground (e.g. immediately on button tap) to avoid Android 12+
  /// Background Service Launch restrictions.
  Future<void> ensureServiceStarted() async {
    final service = FlutterBackgroundService();
    if (!await service.isRunning()) {
      logger.logYellow('BackupRepository: Background service not running, starting it now...');
      await service.startService();
      // Give the isolate a moment to spin up and register its event listeners
      await Future.delayed(const Duration(milliseconds: 500));
    }
  }

  /// Triggers a background upload of the given file.
  Future<void> uploadScanInBackground(String filePath, String fileName) async {
    logger.logBlue('BackupRepository: Initiating background upload for $fileName');
    final account = currentAccount ?? await signInSilently();
    if (account == null) {
      logger.logRed('BackupRepository: User not signed in to Google Drive');
      throw Exception('User not signed in to Google Drive');
    }
    
    final auth = await account.authentication;
    final token = auth.accessToken;
    
    if (token == null) {
      logger.logRed('BackupRepository: Failed to get Google Drive access token');
      throw Exception('Failed to get Google Drive access token');
    }

    final service = FlutterBackgroundService();
    
    logger.logBlue('BackupRepository: Invoking start_upload on service');
    service.invoke('start_upload', {
      'filePath': filePath,
      'fileName': fileName,
      'token': token,
      'appDataFolder': AppConfig.gdBackupScope == GDriveScope.appData,
    });
  }

  /// Triggers a background download of the given file.
  Future<void> downloadScanInBackground(String gdBackupId, String savePath, String fileName) async {
    logger.logBlue('BackupRepository: Initiating background download for $fileName');
    final account = currentAccount ?? await signInSilently();
    if (account == null) {
      logger.logRed('BackupRepository: User not signed in to Google Drive');
      throw Exception('User not signed in to Google Drive');
    }
    
    final auth = await account.authentication;
    final token = auth.accessToken;
    
    if (token == null) {
      logger.logRed('BackupRepository: Failed to get Google Drive access token');
      throw Exception('Failed to get Google Drive access token');
    }

    final service = FlutterBackgroundService();
    
    logger.logBlue('BackupRepository: Invoking start_download on service');
    service.invoke('start_download', {
      'fileId': gdBackupId,
      'savePath': savePath,
      'fileName': fileName,
      'token': token,
    });
  }

  /// Deletes a scan from Google Drive in the foreground.
  Future<void> deleteScanFromDrive(String fileName) async {
    logger.logBlue('BackupRepository: Initiating drive deletion for $fileName');
    final account = currentAccount ?? await signInSilently();
    if (account == null) {
      logger.logYellow('BackupRepository: User not signed in to Google Drive, skipping deletion.');
      return;
    }
    
    final auth = await account.authentication;
    final token = auth.accessToken;
    
    if (token == null) {
      logger.logRed('BackupRepository: Failed to get Google Drive access token');
      throw Exception('Failed to get Google Drive access token');
    }

    final authClient = TokenAuthClient(token);
    final helper = DriveUploadHelper(authClient);
    
    await helper.deleteFileIfPresent(
      fileName,
      appDataFolder: AppConfig.gdBackupScope == GDriveScope.appData,
    );
  }
}
