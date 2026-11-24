import 'dart:io' as dart_io;
import 'dart:async' as dart_async;
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/logger/app_logger.dart';
import '../services/drive_sync_helper.dart';

/// Thrown when the user signs in but does not grant Google Drive access.
class DriveScopeDeniedException implements Exception {
  @override
  String toString() => 'Drive access is needed to back up your scans.';
}

class BackupRepository {
  static GoogleSignIn? _googleSignInInstance;
  static Future<GoogleSignInAccount?>? _signInSilentlyFuture;

  static String get _driveScope => AppConfig.gdBackupScope == GDriveScope.appData
      ? 'https://www.googleapis.com/auth/drive.appdata'
      : 'https://www.googleapis.com/auth/drive.file';

  static GoogleSignIn get _googleSignIn {
    _googleSignInInstance ??= GoogleSignIn(
      serverClientId: AppConfig.googleWebClientId,
      scopes: [_driveScope],
    );
    return _googleSignInInstance!;
  }

  BackupRepository();

  /// Signs in and makes sure the Drive scope was actually granted. Google lets
  /// users untick the Drive checkbox (or reuse a login that never asked for it),
  /// so a successful sign-in alone does not mean uploads will work.
  /// Returns null if the user cancels or declines Drive access.
  Future<GoogleSignInAccount?> signIn() async {
    final account = await _googleSignIn.signIn();
    if (account == null) return null;

    // Request the Drive scope. This may show a permission dialog if the scope
    // wasn't previously granted (e.g., user unticked it at sign-in).
    final hasScope = await _googleSignIn.requestScopes([_driveScope]);
    if (!hasScope) {
      await _googleSignIn.signOut();
      throw DriveScopeDeniedException();
    }
    return account;
  }

  /// Restores a previous session without any UI. Must never prompt: it runs on
  /// startup and in the background, so a missing Drive scope is reported as
  /// "disconnected" and the user re-grants it via Connect.
  Future<GoogleSignInAccount?> signInSilently() {
    if (_signInSilentlyFuture != null) {
      return _signInSilentlyFuture!;
    }
    _signInSilentlyFuture = _restoreSession().whenComplete(() {
      _signInSilentlyFuture = null;
    });
    return _signInSilentlyFuture!;
  }

  Future<GoogleSignInAccount?> _restoreSession() async {
    final account = await _googleSignIn.signInSilently();
    if (account == null) return null;
    // Try to get authentication to verify the scope is available.
    // If it throws or returns null, the scope wasn't granted (e.g., user
    // unticked it at sign-in or revoked it in account settings).
    try {
      await account.authentication;
      return account;
    } catch (e) {
      // Scope not available; return null so the user sees "disconnected"
      // in the UI and can re-grant via the Connect button.
      return null;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
  }
  
  /// Helper to get the current account directly if needed
  GoogleSignInAccount? get currentAccount => _googleSignIn.currentUser;

  static dart_async.Future<void>? _serviceStartFuture;

  /// Ensures the background service is running. This MUST be called while the app
  /// is still in the foreground (e.g. immediately on button tap) to avoid Android 12+
  /// Background Service Launch restrictions.
  Future<void> ensureServiceStarted() async {
    final service = FlutterBackgroundService();
    
    if (_serviceStartFuture != null) {
      // Someone else is already starting it concurrently, wait for them.
      await _serviceStartFuture;
      return;
    }

    // First, check if it's already running natively
    if (await service.isRunning()) {
      return;
    }

    final completer = dart_async.Completer<void>();
    _serviceStartFuture = completer.future;
    
    logger.logYellow('BackupRepository: Background service not running, starting it now...');
    
    // Listen for the ready event BEFORE starting
    final readySub = service.on('isolate_ready').listen((event) {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });

    await service.startService();
    
    // Wait up to 10 seconds for the isolate to become ready
    try {
      await completer.future.timeout(const Duration(seconds: 10));
    } catch (e) {
      logger.logYellow('BackupRepository: Service start timed out waiting for isolate_ready.');
    } finally {
      readySub.cancel();
      _serviceStartFuture = null;
    }
  }

  /// Triggers a background upload of the given file.
  Future<void> uploadScanInBackground(String scanId, String filePath, String fileName) async {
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
    
    logger.logBlue('BackupRepository: Invoking enqueue_task (upload) on service');
    service.invoke('enqueue_task', {
      'type': 'upload',
      'scanId': scanId,
      'filePath': filePath,
      'fileName': fileName,
      'token': token,
      'appDataFolder': AppConfig.gdBackupScope == GDriveScope.appData,
    });
  }

  /// Triggers a background download of the given file.
  Future<void> downloadScanInBackground(String scanId, String gdBackupId, String savePath, String fileName) async {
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
    
    logger.logBlue('BackupRepository: Invoking enqueue_task (download) on service');
    service.invoke('enqueue_task', {
      'type': 'download',
      'scanId': scanId,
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
    final helper = DriveSyncHelper(authClient);
    
    await helper.deleteFileIfPresent(
      fileName,
      appDataFolder: AppConfig.gdBackupScope == GDriveScope.appData,
    );
  }

  /// Uploads a thumbnail to the 'thumbnails' subfolder on Google Drive.
  Future<String?> uploadThumbnail(String scanId, String localThumbPath) async {
    logger.logBlue('BackupRepository: Initiating thumbnail upload for $scanId');
    final account = currentAccount ?? await signInSilently();
    if (account == null) {
      logger.logYellow('BackupRepository: User not signed in, skipping thumbnail upload.');
      return null;
    }
    
    final auth = await account.authentication;
    final token = auth.accessToken;
    
    if (token == null) {
      logger.logRed('BackupRepository: Failed to get Google Drive access token');
      return null;
    }

    final authClient = TokenAuthClient(token);
    final helper = DriveSyncHelper(authClient);
    
    try {
      final String parentFolderId;
      if (AppConfig.gdBackupScope == GDriveScope.appData) {
        parentFolderId = 'appDataFolder';
      } else {
        parentFolderId = await helper.getOrCreatePackageFolder();
      }
      
      final thumbnailsFolderId = await helper.getOrCreateThumbnailsFolder(parentFolderId);
      final fileName = '$scanId.jpg';
      
      // Check if it exists
      String query = "name = '$fileName' and '$thumbnailsFolderId' in parents and trashed = false";
      final fileList = await helper.driveApi.files.list(
        q: query,
        spaces: AppConfig.gdBackupScope == GDriveScope.appData ? 'appDataFolder' : 'drive',
        $fields: 'files(id, name)',
      );
      
      String? existingId;
      if (fileList.files != null && fileList.files!.isNotEmpty) {
        existingId = fileList.files!.first.id;
      }
      
      // We need to pass the file directly to uploadOrUpdateFile, but drive_sync_helper currently uses appDataFolder or getOrCreatePackageFolder for parents.
      // Wait, let's create a custom upload in helper or just do it here. 
      // It's cleaner to do it here since drive_sync_helper's uploadOrUpdateFile is highly tailored to zip files.
      
      final file = dart_io.File(localThumbPath);
      final totalBytes = await file.length();
      final media = drive.Media(file.openRead(), totalBytes);
      final driveFile = drive.File()..name = fileName;
      
      if (existingId != null) {
        final updatedFile = await helper.driveApi.files.update(
          driveFile,
          existingId,
          uploadMedia: media,
        );
        logger.logGreen('BackupRepository: Thumbnail upload completed successfully');
        return updatedFile.id!;
      } else {
        driveFile.parents = [thumbnailsFolderId];
        final createdFile = await helper.driveApi.files.create(
          driveFile,
          uploadMedia: media,
        );
        logger.logGreen('BackupRepository: Thumbnail upload completed successfully');
        return createdFile.id!;
      }
    } catch (e) {
      logger.logRed('BackupRepository: Failed to upload thumbnail: $e');
      return null;
    }
  }

  /// Downloads a thumbnail from Google Drive in the foreground.
  Future<void> downloadThumbnail(String fileId, String savePath) async {
    logger.logBlue('BackupRepository: Initiating thumbnail download for $fileId');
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

    final authClient = TokenAuthClient(token);
    final helper = DriveSyncHelper(authClient);
    
    await helper.downloadFile(
      fileId: fileId,
      savePath: savePath,
      onProgress: (progress) {},
    );
  }
}
