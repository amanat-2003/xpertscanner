import 'dart:io';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/logger/app_logger.dart';
import '../../../core/utils/retry_utils.dart';

class DriveSyncHelper {
  final http.Client _authClient;
  late final drive.DriveApi _driveApi;
  drive.DriveApi get driveApi => _driveApi;

  DriveSyncHelper(this._authClient) {
    _driveApi = drive.DriveApi(_authClient);
  }

  /// Gets or creates the folder named after the package name in the root of the user's Drive.
  Future<String> getOrCreatePackageFolder() async {
    final folderName = AppConfig.backupFolderName;
    
    final fileList = await RetryUtils.withRetry(() => _driveApi.files.list(
      q: "mimeType = 'application/vnd.google-apps.folder' and name = '$folderName' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name)',
    ));
    
    if (fileList.files != null && fileList.files!.isNotEmpty) {
      return fileList.files!.first.id!;
    }
    
    logger.logBlue('DriveSyncHelper: Creating folder $folderName');
    final newFolder = drive.File()
      ..name = folderName
      ..mimeType = 'application/vnd.google-apps.folder';
      
    final createdFolder = await RetryUtils.withRetry(() => _driveApi.files.create(newFolder));
    return createdFolder.id!;
  }

  /// Gets or creates the 'thumbnails' subfolder inside the package folder.
  Future<String> getOrCreateThumbnailsFolder(String parentFolderId) async {
    final name = AppConstants.gdThumbnailsFolder;
    final fileList = await RetryUtils.withRetry(() => _driveApi.files.list(
      q: "mimeType = 'application/vnd.google-apps.folder' and name = '$name' and '$parentFolderId' in parents and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name)',
    ));
    
    if (fileList.files != null && fileList.files!.isNotEmpty) {
      return fileList.files!.first.id!;
    }
    
    logger.logBlue('DriveSyncHelper: Creating folder $name inside $parentFolderId');
    final newFolder = drive.File()
      ..name = name
      ..parents = [parentFolderId]
      ..mimeType = 'application/vnd.google-apps.folder';
      
    final createdFolder = await RetryUtils.withRetry(() => _driveApi.files.create(newFolder));
    return createdFolder.id!;
  }

  /// Checks if a file exists and returns its ID, or null if it doesn't exist.
  /// If [appDataFolder] is true, it queries the appDataFolder space.
  Future<String?> checkIfFileExists(String fileName, {bool appDataFolder = false}) async {
    try {
      final space = appDataFolder ? 'appDataFolder' : 'drive';
      String query = "name = '$fileName' and trashed = false";
      
      if (!appDataFolder) {
        final folderId = await getOrCreatePackageFolder();
        query += " and '$folderId' in parents";
      }

      final fileList = await RetryUtils.withRetry(() => _driveApi.files.list(
        q: query,
        spaces: space,
        $fields: 'files(id, name)',
      ));
      if (fileList.files != null && fileList.files!.isNotEmpty) {
        logger.logBlue('DriveSyncHelper: File found, returning ID: ${fileList.files!.first.id}');
        return fileList.files!.first.id;
      }
      logger.logBlue('DriveSyncHelper: File not found.');
      return null;
    } catch (e) {
      logger.logRed('DriveSyncHelper: Error checking file existence: $e');
      return null;
    }
  }

  /// Uploads or updates the file, reporting progress via [onProgress]
  Future<String> uploadOrUpdateFile({
    required String filePath,
    required String fileName,
    String? existingFileId,
    bool appDataFolder = false,
    required void Function(double progress) onProgress,
  }) async {
    try {
      final file = File(filePath);
      final totalBytes = await file.length();
      logger.logBlue('DriveSyncHelper: Zip file size on disk is $totalBytes bytes');
      
      // Create a stream that intercepts bytes read to calculate progress
      int bytesSent = 0;
      double lastReportedProgress = 0.0;
      final stream = file.openRead().map((chunk) {
        bytesSent += chunk.length;
        if (totalBytes > 0) {
          final progress = bytesSent / totalBytes;
          if (progress - lastReportedProgress >= 0.05 || progress >= 1.0) {
            lastReportedProgress = progress;
            onProgress(progress);
          }
        }
        return chunk;
      });

      logger.logBlue('DriveSyncHelper: Initiating media upload...');
      final media = drive.Media(stream, totalBytes);
      final driveFile = drive.File()..name = fileName;
      
      if (existingFileId == null) {
        if (appDataFolder) {
          driveFile.parents = ['appDataFolder'];
        } else {
          final folderId = await getOrCreatePackageFolder();
          driveFile.parents = [folderId];
        }
      }

      if (existingFileId != null) {
        logger.logBlue('DriveSyncHelper: Updating existing file in Drive');
        final updatedFile = await _driveApi.files.update(
          driveFile,
          existingFileId,
          uploadMedia: media,
        );
        logger.logGreen('DriveSyncHelper: Upload completed successfully');
        return updatedFile.id!;
      } else {
        logger.logBlue('DriveSyncHelper: Creating new file in Drive');
        final createdFile = await _driveApi.files.create(
          driveFile,
          uploadMedia: media,
        );
        logger.logGreen('DriveSyncHelper: Upload completed successfully');
        return createdFile.id!;
      }
    } catch (e) {
      logger.logRed('DriveSyncHelper: Upload failed: $e');
      rethrow;
    }
  }

  /// Checks if a file exists and if so, deletes it from Google Drive.
  Future<void> deleteFileIfPresent(String fileName, {bool appDataFolder = false}) async {
    try {
      final existingFileId = await checkIfFileExists(fileName, appDataFolder: appDataFolder);
      if (existingFileId != null) {
        logger.logBlue('DriveSyncHelper: Deleting file $fileName with ID $existingFileId');
        await RetryUtils.withRetry(() => _driveApi.files.delete(existingFileId));
        logger.logGreen('DriveSyncHelper: Successfully deleted $fileName from Drive');
      } else {
        logger.logBlue('DriveSyncHelper: File $fileName not found in Drive, skipping deletion');
      }
    } catch (e) {
      logger.logRed('DriveSyncHelper: Failed to delete file $fileName: $e');
      rethrow;
    }
  }

  /// Downloads a file from Google Drive and reports progress via [onProgress]
  Future<void> downloadFile({
    required String fileId,
    required String savePath,
    required void Function(double progress) onProgress,
  }) async {
    try {
      logger.logBlue('DriveSyncHelper: Fetching metadata to get file size for $fileId');
      final fileMeta = await _driveApi.files.get(
        fileId,
        $fields: 'size',
      ) as drive.File;
      
      final totalBytes = int.tryParse(fileMeta.size ?? '0') ?? 0;
      logger.logBlue('DriveSyncHelper: File size is $totalBytes bytes');

      logger.logBlue('DriveSyncHelper: Initiating media download for $fileId');
      final drive.Media fileMedia = await _driveApi.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;

      int bytesReceived = 0;
      double lastReportedProgress = 0.0;
      final saveFile = File(savePath);
      final sink = saveFile.openWrite();

      await for (final chunk in fileMedia.stream) {
        sink.add(chunk);
        bytesReceived += chunk.length;
        if (totalBytes > 0) {
          final progress = bytesReceived / totalBytes;
          if (progress - lastReportedProgress >= 0.05 || progress >= 1.0) {
            lastReportedProgress = progress;
            onProgress(progress);
          }
        }
      }

      await sink.flush();
      await sink.close();
      logger.logGreen('DriveSyncHelper: Download completed successfully to $savePath');
    } catch (e) {
      logger.logRed('DriveSyncHelper: Download failed: $e');
      rethrow;
    }
  }
}

class TokenAuthClient extends http.BaseClient {
  final String token;
  final http.Client _client = http.Client();

  TokenAuthClient(this.token);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $token';
    return _client.send(request);
  }
}
