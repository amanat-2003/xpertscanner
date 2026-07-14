import 'dart:async';
import 'dart:collection';
import 'dart:io';

import '../../../core/logger/app_logger.dart';
import '../repositories/backup_repository.dart';

class _DownloadTask {
  final String scanId;
  final String gdBackupId;
  final String cachedThumbPath;

  _DownloadTask({
    required this.scanId,
    required this.gdBackupId,
    required this.cachedThumbPath,
  });
}

/// Service to manage background downloading of thumbnails.
/// It queues download requests to limit concurrency and supports cancellation
/// if a widget loses interest (e.g., scrolled off screen) before the download starts.
class ThumbnailDownloadService {
  ThumbnailDownloadService._();
  static final ThumbnailDownloadService instance = ThumbnailDownloadService._();

  final BackupRepository _backupRepo = BackupRepository();
  static const int _maxConcurrentDownloads = 3;
  int _activeDownloads = 0;

  final Queue<_DownloadTask> _queue = Queue<_DownloadTask>();
  final Map<String, Completer<File?>> _activeCompleters = {};
  final Map<String, int> _interestCounts = {};

  /// Requests a thumbnail download. Returns a future that completes with the
  /// downloaded File, or null if it fails or gets cancelled.
  Future<File?> getThumbnail({
    required String scanId,
    required String gdBackupId,
    required String cachedThumbPath,
  }) {
    // Increase interest count
    _interestCounts[scanId] = (_interestCounts[scanId] ?? 0) + 1;
    logger.logBlue('ThumbnailDownloadService: getThumbnail requested for $scanId. Interest count: ${_interestCounts[scanId]}');

    // If already downloading or queued, return the existing completer's future
    if (_activeCompleters.containsKey(scanId)) {
      logger.logBlue('ThumbnailDownloadService: $scanId is already in progress/queued. Returning existing future.');
      return _activeCompleters[scanId]!.future;
    }

    // Create a new task
    final completer = Completer<File?>();
    _activeCompleters[scanId] = completer;

    final task = _DownloadTask(
      scanId: scanId,
      gdBackupId: gdBackupId,
      cachedThumbPath: cachedThumbPath,
    );

    logger.logBlue('ThumbnailDownloadService: Adding $scanId to download queue. Queue length: ${_queue.length + 1}');
    _queue.add(task);
    _processQueue();

    return completer.future;
  }

  /// Removes interest for a scan ID. If the interest count reaches 0,
  /// the download will be skipped if it hasn't started yet.
  void removeInterest(String scanId) {
    if (_interestCounts.containsKey(scanId)) {
      _interestCounts[scanId] = _interestCounts[scanId]! - 1;
      logger.logYellow('ThumbnailDownloadService: Removed interest for $scanId. New count: ${_interestCounts[scanId]}');
      if (_interestCounts[scanId]! <= 0) {
        _interestCounts.remove(scanId);
        logger.logYellow('ThumbnailDownloadService: Interest for $scanId reached 0. Will skip if not yet started.');
        // Note: We don't remove from the queue directly for performance reasons.
        // _processQueue() will check _interestCounts and skip it.
      }
    }
  }

  void _processQueue() async {
    if (_activeDownloads >= _maxConcurrentDownloads || _queue.isEmpty) {
      return;
    }

    _activeDownloads++;
    final task = _queue.removeFirst();

    // Check if interest has dropped to 0 before starting
    if (!(_interestCounts.containsKey(task.scanId) && _interestCounts[task.scanId]! > 0)) {
      logger.logYellow('ThumbnailDownloadService: Skipping download for ${task.scanId} as interest reached 0');
      // Cancelled before it started
      _activeCompleters[task.scanId]?.complete(null);
      _activeCompleters.remove(task.scanId);
      _activeDownloads--;
      _processQueue();
      return;
    }

    logger.logBlue('ThumbnailDownloadService: Starting download for ${task.scanId}. Active downloads: $_activeDownloads');
    try {
      await _backupRepo.downloadThumbnail(task.gdBackupId, task.cachedThumbPath);
      final cachedThumb = File(task.cachedThumbPath);
      if (cachedThumb.existsSync()) {
        logger.logGreen('ThumbnailDownloadService: Successfully downloaded ${task.scanId}');
        _activeCompleters[task.scanId]?.complete(cachedThumb);
      } else {
        logger.logRed('ThumbnailDownloadService: Download finished for ${task.scanId} but file does not exist');
        _activeCompleters[task.scanId]?.complete(null);
      }
    } catch (e) {
      logger.logRed('ThumbnailDownloadService: Error downloading ${task.scanId}: $e');
      _activeCompleters[task.scanId]?.complete(null);
    } finally {
      // We only complete it if it wasn't already completed (though we did above).
      // This is just defensive programming.
      if (!(_activeCompleters[task.scanId]?.isCompleted ?? true)) {
        _activeCompleters[task.scanId]?.complete(null);
      }
      _activeCompleters.remove(task.scanId);
      _activeDownloads--;
      logger.logBlue('ThumbnailDownloadService: Finished task for ${task.scanId}. Active downloads: $_activeDownloads');
      _processQueue(); // Start next task
    }
  }
}
