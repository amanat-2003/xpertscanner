import 'dart:io';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import '../../../core/config/app_config.dart';
import '../../../core/logger/app_logger.dart';

class DriveUploadHelper {
  final http.Client _authClient;
  late final drive.DriveApi _driveApi;

  DriveUploadHelper(this._authClient) {
    _driveApi = drive.DriveApi(_authClient);
  }

  /// Gets or creates the folder named after the package name in the root of the user's Drive.
  Future<String> getOrCreatePackageFolder() async {
    final folderName = AppConfig.backupFolderName;
    
    final fileList = await _driveApi.files.list(
      q: "mimeType = 'application/vnd.google-apps.folder' and name = '$folderName' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name)',
    );
    
    if (fileList.files != null && fileList.files!.isNotEmpty) {
      return fileList.files!.first.id!;
    }
    
    logger.logBlue('DriveUploadHelper: Creating folder $folderName');
    final newFolder = drive.File()
      ..name = folderName
      ..mimeType = 'application/vnd.google-apps.folder';
      
    final createdFolder = await _driveApi.files.create(newFolder);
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

      final fileList = await _driveApi.files.list(
        q: query,
        spaces: space,
        $fields: 'files(id, name)',
      );
      if (fileList.files != null && fileList.files!.isNotEmpty) {
        logger.logBlue('DriveUploadHelper: File found, returning ID: ${fileList.files!.first.id}');
        return fileList.files!.first.id;
      }
      logger.logBlue('DriveUploadHelper: File not found.');
      return null;
    } catch (e) {
      logger.logRed('DriveUploadHelper: Error checking file existence: $e');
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
      logger.logBlue('DriveUploadHelper: Zip file size on disk is $totalBytes bytes');
      
      // Create a stream that intercepts bytes read to calculate progress
      int bytesSent = 0;
      final stream = file.openRead().map((chunk) {
        bytesSent += chunk.length;
        if (totalBytes > 0) {
          onProgress(bytesSent / totalBytes);
        }
        return chunk;
      });

      logger.logBlue('DriveUploadHelper: Initiating media upload...');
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
        logger.logBlue('DriveUploadHelper: Updating existing file in Drive');
        final updatedFile = await _driveApi.files.update(
          driveFile,
          existingFileId,
          uploadMedia: media,
        );
        logger.logGreen('DriveUploadHelper: Upload completed successfully');
        return updatedFile.id!;
      } else {
        logger.logBlue('DriveUploadHelper: Creating new file in Drive');
        final createdFile = await _driveApi.files.create(
          driveFile,
          uploadMedia: media,
        );
        logger.logGreen('DriveUploadHelper: Upload completed successfully');
        return createdFile.id!;
      }
    } catch (e) {
      logger.logRed('DriveUploadHelper: Upload failed: $e');
      rethrow;
    }
  }

  /// Checks if a file exists and if so, deletes it from Google Drive.
  Future<void> deleteFileIfPresent(String fileName, {bool appDataFolder = false}) async {
    try {
      final existingFileId = await checkIfFileExists(fileName, appDataFolder: appDataFolder);
      if (existingFileId != null) {
        logger.logBlue('DriveUploadHelper: Deleting file $fileName with ID $existingFileId');
        await _driveApi.files.delete(existingFileId);
        logger.logGreen('DriveUploadHelper: Successfully deleted $fileName from Drive');
      } else {
        logger.logBlue('DriveUploadHelper: File $fileName not found in Drive, skipping deletion');
      }
    } catch (e) {
      logger.logRed('DriveUploadHelper: Failed to delete file $fileName: $e');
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
      logger.logBlue('DriveUploadHelper: Fetching metadata to get file size for $fileId');
      final fileMeta = await _driveApi.files.get(
        fileId,
        $fields: 'size',
      ) as drive.File;
      
      final totalBytes = int.tryParse(fileMeta.size ?? '0') ?? 0;
      logger.logBlue('DriveUploadHelper: File size is $totalBytes bytes');

      logger.logBlue('DriveUploadHelper: Initiating media download for $fileId');
      final drive.Media fileMedia = await _driveApi.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;

      int bytesReceived = 0;
      final saveFile = File(savePath);
      final sink = saveFile.openWrite();

      await for (final chunk in fileMedia.stream) {
        sink.add(chunk);
        bytesReceived += chunk.length;
        if (totalBytes > 0) {
          onProgress(bytesReceived / totalBytes);
        }
      }

      await sink.flush();
      await sink.close();
      logger.logGreen('DriveUploadHelper: Download completed successfully to $savePath');
    } catch (e) {
      logger.logRed('DriveUploadHelper: Download failed: $e');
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
