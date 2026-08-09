import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/logger/app_logger.dart';
import '../../../core/constants/app_constants.dart';
import '../repositories/backup_repository.dart';
import '../../library/repository/library_repository.dart';
import '../../library/models/scan_model.dart';

enum ThumbnailTaskType { upload, download }

class _ThumbnailTask {
  final ThumbnailTaskType type;
  final String scanId;
  final String? gdBackupId; // Required for download
  final String localThumbPath;

  _ThumbnailTask({
    required this.type,
    required this.scanId,
    this.gdBackupId,
    required this.localThumbPath,
  });
}

/// Service to manage background downloading and uploading of thumbnails.
/// It queues tasks to limit concurrency (1 task at a time serially).
/// Downloads have higher priority than uploads.
class ThumbnailSyncService {
  ThumbnailSyncService._();
  static final ThumbnailSyncService instance = ThumbnailSyncService._();

  final BackupRepository _backupRepo = BackupRepository();
  final LibraryRepository _libraryRepo = LibraryRepository(Supabase.instance.client);
  
  static const int _maxConcurrentTasks = 5;
  int _activeTasks = 0;

  final Queue<_ThumbnailTask> _downloadQueue = Queue<_ThumbnailTask>();
  final Queue<_ThumbnailTask> _uploadQueue = Queue<_ThumbnailTask>();
  
  final Map<String, Completer<File?>> _activeDownloadCompleters = {};
  final Map<String, int> _interestCounts = {}; // Only applies to downloads

  /// Initializes the service and pushes any pending uploads into the queue.
  /// Pending uploads are scans with `thumbnail_gd_backup_id == null` and a local thumbnail file.
  Future<void> initialize(List<ScanModel> scans, String scansDirPath) async {
    logger.logBlue('ThumbnailSyncService: Checking for pending uploads...');
    try {
      for (final scan in scans) {
        if (scan.thumbnailGdBackupId == null) {
          final thumbPath = '$scansDirPath/${scan.id}/${AppConstants.thumbnailSubDir}/thumb.jpg';
          if (await File(thumbPath).exists()) {
            queueUpload(scan.id, thumbPath);
          }
        }
      }
    } catch (e) {
      logger.logRed('ThumbnailSyncService: Error initializing pending uploads: $e');
    }
  }

  /// Requests a thumbnail download. Returns a future that completes with the
  /// downloaded File, or null if it fails or gets cancelled.
  Future<File?> getThumbnail({
    required String scanId,
    required String gdBackupId,
    required String cachedThumbPath,
  }) {
    // Increase interest count
    _interestCounts[scanId] = (_interestCounts[scanId] ?? 0) + 1;
    logger.logBlue('ThumbnailSyncService: getThumbnail requested for $scanId. Interest count: ${_interestCounts[scanId]}');

    // If already downloading or queued, return the existing completer's future
    if (_activeDownloadCompleters.containsKey(scanId)) {
      logger.logBlue('ThumbnailSyncService: $scanId is already in progress/queued. Returning existing future.');
      return _activeDownloadCompleters[scanId]!.future;
    }

    // Create a new task
    final completer = Completer<File?>();
    _activeDownloadCompleters[scanId] = completer;

    final task = _ThumbnailTask(
      type: ThumbnailTaskType.download,
      scanId: scanId,
      gdBackupId: gdBackupId,
      localThumbPath: cachedThumbPath,
    );

    logger.logBlue('ThumbnailSyncService: Adding $scanId to download queue.');
    _downloadQueue.add(task);
    _processQueue();

    return completer.future;
  }

  /// Queues a thumbnail for background upload.
  void queueUpload(String scanId, String localThumbPath) {
    // Check if already queued
    if (_uploadQueue.any((task) => task.scanId == scanId)) {
      logger.logBlue('ThumbnailSyncService: Upload for $scanId already in queue.');
      return;
    }

    final task = _ThumbnailTask(
      type: ThumbnailTaskType.upload,
      scanId: scanId,
      localThumbPath: localThumbPath,
    );

    logger.logBlue('ThumbnailSyncService: Adding $scanId to upload queue.');
    _uploadQueue.add(task);
    _processQueue();
  }

  /// Removes interest for a scan ID. If the interest count reaches 0,
  /// the download will be skipped if it hasn't started yet.
  void removeInterest(String scanId) {
    if (_interestCounts.containsKey(scanId)) {
      _interestCounts[scanId] = _interestCounts[scanId]! - 1;
      logger.logYellow('ThumbnailSyncService: Removed interest for $scanId. New count: ${_interestCounts[scanId]}');
      if (_interestCounts[scanId]! <= 0) {
        _interestCounts.remove(scanId);
        logger.logYellow('ThumbnailSyncService: Interest for $scanId reached 0. Will skip if not yet started.');
      }
    }
  }

  void _processQueue() async {
    if (_activeTasks >= _maxConcurrentTasks) {
      return;
    }

    // Priority: Downloads first, then Uploads
    _ThumbnailTask task;
    if (_downloadQueue.isNotEmpty) {
      task = _downloadQueue.removeFirst();
    } else if (_uploadQueue.isNotEmpty) {
      task = _uploadQueue.removeFirst();
    } else {
      return; // Both queues empty
    }

    _activeTasks++;

    try {
      if (task.type == ThumbnailTaskType.download) {
        await _handleDownload(task);
      } else {
        await _handleUpload(task);
      }
    } catch (e) {
      logger.logRed('ThumbnailSyncService: Error processing task for ${task.scanId}: $e');
    } finally {
      _activeTasks--;
      logger.logBlue('ThumbnailSyncService: Finished task for ${task.scanId}. Active tasks: $_activeTasks');
      _processQueue(); // Start next task
    }
  }

  Future<void> _handleDownload(_ThumbnailTask task) async {
    // Check if interest has dropped to 0 before starting
    if (!(_interestCounts.containsKey(task.scanId) && _interestCounts[task.scanId]! > 0)) {
      logger.logYellow('ThumbnailSyncService: Skipping download for ${task.scanId} as interest reached 0');
      _completeDownload(task.scanId, null);
      return;
    }

    logger.logBlue('ThumbnailSyncService: Starting download for ${task.scanId}.');
    try {
      await _backupRepo.downloadThumbnail(task.gdBackupId!, task.localThumbPath);
      final cachedThumb = File(task.localThumbPath);
      if (await cachedThumb.exists()) {
        logger.logGreen('ThumbnailSyncService: Successfully downloaded ${task.scanId}');
        _completeDownload(task.scanId, cachedThumb);
      } else {
        logger.logRed('ThumbnailSyncService: Download finished for ${task.scanId} but file does not exist');
        _completeDownload(task.scanId, null);
      }
    } catch (e) {
      logger.logRed('ThumbnailSyncService: Error downloading ${task.scanId}: $e');
      _completeDownload(task.scanId, null);
    }
  }

  Future<void> _handleUpload(_ThumbnailTask task) async {
    logger.logBlue('ThumbnailSyncService: Starting upload for ${task.scanId}.');
    try {
      final newGdBackupId = await _backupRepo.uploadThumbnail(task.scanId, task.localThumbPath);
      if (newGdBackupId != null) {
        logger.logGreen('ThumbnailSyncService: Successfully uploaded ${task.scanId}, updating DB with ID: $newGdBackupId');
        await _libraryRepo.updateScanThumbnailBackupId(task.scanId, newGdBackupId);
      } else {
        logger.logRed('ThumbnailSyncService: Upload finished for ${task.scanId} but no ID returned');
      }
    } catch (e) {
      logger.logRed('ThumbnailSyncService: Error uploading ${task.scanId}: $e');
    }
  }

  void _completeDownload(String scanId, File? file) {
    if (!(_activeDownloadCompleters[scanId]?.isCompleted ?? true)) {
      _activeDownloadCompleters[scanId]?.complete(file);
    }
    _activeDownloadCompleters.remove(scanId);
  }
}
