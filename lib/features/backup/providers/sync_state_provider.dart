import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/logger/app_logger.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../library/models/scan_model.dart';
import '../../library/providers/library_provider.dart';
import '../../library/providers/search_provider.dart';
import '../../library/repository/library_repository.dart';
import '../../finder/providers/finder_provider.dart';
import '../services/zip_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/thumbnail_generator.dart';
import '../services/thumbnail_sync_service.dart';

enum SyncStatus {
  uploadQueued,
  downloadQueued,
  uploading,
  downloading,
}

class ScanSyncState {
  final SyncStatus status;
  final double? progress;

  const ScanSyncState({required this.status, this.progress});

  ScanSyncState copyWith({SyncStatus? status, double? progress}) {
    return ScanSyncState(
      status: status ?? this.status,
      progress: progress ?? this.progress,
    );
  }
}

class SyncStateProvider extends ChangeNotifier {
  final Map<String, ScanSyncState> _states = {};
  final List<StreamSubscription> _subscriptions = [];
  LibraryProvider? _libraryProvider;
  SearchProvider? _searchProvider;
  FinderProvider? _finderProvider;

  SyncStateProvider() {
    _initListeners();
  }

  void updateProviders(LibraryProvider libraryProvider, SearchProvider searchProvider, FinderProvider finderProvider) {
    _libraryProvider = libraryProvider;
    _searchProvider = searchProvider;
    _finderProvider = finderProvider;
  }

  ScanSyncState? getState(String scanId) {
    return _states[scanId];
  }

  void _initListeners() {
    final service = FlutterBackgroundService();

    // Queue Updated
    _subscriptions.add(service.on('queue_updated').listen((event) {
      if (event == null) return;
      final queuedIds = List<String>.from(event['queuedIds'] ?? []);
      final actions = List<String>.from(event['actions'] ?? []);

      // First, find IDs that are currently queued in our map but no longer in the event,
      // and remove them if they aren't actively uploading/downloading
      final currentQueuedIds = _states.entries
          .where((e) =>
              e.value.status == SyncStatus.uploadQueued ||
              e.value.status == SyncStatus.downloadQueued)
          .map((e) => e.key)
          .toSet();

      for (var id in currentQueuedIds) {
        if (!queuedIds.contains(id)) {
          _states.remove(id);
        }
      }

      // Then add or update the ones in the queue
      for (var i = 0; i < queuedIds.length; i++) {
        final id = queuedIds[i];
        final action = actions[i];
        
        // Don't overwrite if it's already uploading/downloading
        if (_states[id]?.status == SyncStatus.uploading ||
            _states[id]?.status == SyncStatus.downloading) {
          continue;
        }

        if (action == 'upload') {
          _states[id] = const ScanSyncState(status: SyncStatus.uploadQueued);
        } else if (action == 'download') {
          _states[id] = const ScanSyncState(status: SyncStatus.downloadQueued);
        }
      }
      notifyListeners();
    }));

    // Duplicate Rejected
    _subscriptions.add(service.on('duplicate_task_rejected').listen((event) {
      logger.logYellow('SyncStateProvider: Duplicate task rejected. Ignoring silently.');
    }));

    // Upload Progress
    _subscriptions.add(service.on('upload_progress').listen((event) {
      if (event == null) return;
      final scanId = event['scanId'] as String?;
      if (scanId != null) {
        _states[scanId] = ScanSyncState(
          status: SyncStatus.uploading,
          progress: (event['progress'] as num).toDouble(),
        );
        notifyListeners();
      }
    }));

    // Download Progress
    _subscriptions.add(service.on('download_progress').listen((event) {
      if (event == null) return;
      final scanId = event['scanId'] as String?;
      if (scanId != null) {
        _states[scanId] = ScanSyncState(
          status: SyncStatus.downloading,
          progress: (event['progress'] as num).toDouble(),
        );
        notifyListeners();
      }
    }));

    // Upload Complete
    _subscriptions.add(service.on('upload_complete').listen((event) async {
      if (event == null) return;
      final scanId = event['scanId'] as String?;
      if (scanId == null) return;

      final success = event['success'] as bool? ?? false;
      final error = event['error'] as String?;

      if (!success && error != null) {
        SnackbarUtils.showError(null, 'Upload failed: $error');
      }

      try {
        final scanDir = await FileUtils.scanDirPath(scanId);
        final zipPath = '$scanDir.zip';
        await ZipService.deleteSyncedScanZipLocally(zipPath);
      } catch (e) {
        logger.logRed('SyncStateProvider: Failed to delete zip: $e');
      }

      if (success) {
        final fileId = event['fileId'] as String?;
        if (fileId != null) {
          try {
            final now = DateTime.now().toUtc();
            await LibraryRepository(Supabase.instance.client)
                .updateBackupMetadata(scanId, fileId, now);

            ScanModel? existingScan;
            if (_libraryProvider != null) {
              final index = _libraryProvider!.scans.indexWhere((s) => s.id == scanId);
              if (index != -1) {
                existingScan = _libraryProvider!.scans[index];
              }
            }
            if (existingScan == null && _searchProvider != null) {
              final index = _searchProvider!.searchResults.indexWhere((s) => s.id == scanId);
              if (index != -1) {
                existingScan = _searchProvider!.searchResults[index];
              }
            }

            if (existingScan != null) {
              final newScan = existingScan.copyWith(
                scanGdBackupId: fileId,
                lastBackedUpAt: now,
              );
              if (_libraryProvider != null) {
                _libraryProvider!.syncScanInMemory(newScan);
              }
              if (_searchProvider != null) {
                _searchProvider!.updateScanInMemory(newScan);
              }
              if (_finderProvider != null) {
                _finderProvider!.updateScanInMemory(newScan);
              }
            }
          } catch (e) {
            logger.logRed('SyncStateProvider: Failed to update backup metadata: $e');
          }
        }
      }

      _states.remove(scanId);
      notifyListeners();
    }));

    // Download Complete
    _subscriptions.add(service.on('download_complete').listen((event) async {
      if (event == null) return;
      final scanId = event['scanId'] as String?;
      if (scanId == null) return;

      final success = event['success'] as bool? ?? false;
      final error = event['error'] as String?;

      if (!success && error != null) {
        SnackbarUtils.showError(null, 'Download failed: $error');
      }

      if (success) {
        try {
          final scanDir = await FileUtils.scanDirPath(scanId);
          final zipPath = '$scanDir.zip';
          await ZipService.extractScanImagesZip(zipPath, scanDir);
          await ZipService.deleteSyncedScanZipLocally(zipPath);

          final now = DateTime.now().toUtc();
          await LibraryRepository(Supabase.instance.client)
              .markDownloadCompleted(scanId, now);

          ScanModel? existingScan;
          if (_libraryProvider != null) {
            final index = _libraryProvider!.scans.indexWhere((s) => s.id == scanId);
            if (index != -1) {
              existingScan = _libraryProvider!.scans[index];
            }
          }
          if (existingScan == null && _searchProvider != null) {
            final index = _searchProvider!.searchResults.indexWhere((s) => s.id == scanId);
            if (index != -1) {
              existingScan = _searchProvider!.searchResults[index];
            }
          }

          if (_libraryProvider != null) {
            _libraryProvider!.setScanLocal(scanId, true);
          }

          if (existingScan != null) {
            if (existingScan.thumbnailGdBackupId == null && existingScan.pageNamesInOrder.isNotEmpty) {
              await ThumbnailGenerator.generate(
                sourceImagePath: '$scanDir/${existingScan.pageNamesInOrder.first}',
                outputDir: scanDir,
              );
              final thumbPath = '$scanDir/${AppConstants.thumbnailSubDir}/thumb.jpg';
              if (await File(thumbPath).exists()) {
                ThumbnailSyncService.instance.queueUpload(scanId, thumbPath);
              }
            }

            final newScan = existingScan.copyWith(
              lastBackedUpAt: now,
            );
            
            if (_libraryProvider != null) {
              _libraryProvider!.syncScanInMemory(newScan);
            }
            if (_searchProvider != null) {
              _searchProvider!.updateScanInMemory(newScan);
            }
            if (_finderProvider != null) {
              _finderProvider!.updateScanInMemory(newScan);
            }
          }
        } catch (e) {
          logger.logRed('SyncStateProvider: Failed during download complete side effects: $e');
        }
      }

      _states.remove(scanId);
      notifyListeners();
    }));
  }

  @override
  void dispose() {
    for (var sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }
}
