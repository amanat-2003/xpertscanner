import 'dart:collection';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../../core/logger/app_logger.dart';
import 'drive_sync_helper.dart';

enum SyncAction { upload, download }

class SyncTask {
  final String scanId;
  final SyncAction action;
  final Map<String, dynamic> payload;

  SyncTask({
    required this.scanId,
    required this.action,
    required this.payload,
  });
}

class SyncQueueManager {
  final ServiceInstance service;
  final FlutterLocalNotificationsPlugin notificationsPlugin;
  final ListQueue<SyncTask> _queue = ListQueue<SyncTask>();
  
  bool _isProcessing = false;
  int _totalTasksInCurrentBatch = 0;
  int _completedTasksInCurrentBatch = 0;

  static const int _notificationId = 888;
  static const String _channelId = 'sync_channel';

  int _lastNotificationProgress = -1;
  DateTime _lastNotificationTime = DateTime.fromMillisecondsSinceEpoch(0);

  SyncQueueManager({
    required this.service,
    required this.notificationsPlugin,
  });

  void addTask(SyncTask task) {
    // Deduplication
    if (_queue.any((t) => t.scanId == task.scanId) || 
        (_isProcessing && _queue.isNotEmpty && _queue.first.scanId == task.scanId)) {
      logger.logYellow('SyncQueueManager: Task for ${task.scanId} is already queued/processing. Ignoring.');
      service.invoke('duplicate_task_rejected', {'scanId': task.scanId});
      return;
    }

    _queue.addLast(task);
    if (!_isProcessing) {
      _totalTasksInCurrentBatch = 1;
      _completedTasksInCurrentBatch = 0;
    } else {
      _totalTasksInCurrentBatch++;
    }

    _broadcastQueueState();

    if (!_isProcessing) {
      _processNextTask();
    } else {
      _updateNotification();
    }
  }

  void _broadcastQueueState() {
    final queuedIds = _queue.map((t) => t.scanId).toList();
    final actions = _queue.map((t) => t.action.name).toList();
    service.invoke('queue_updated', {
      'queuedIds': queuedIds,
      'actions': actions,
    });
  }

  Future<void> _processNextTask() async {
    if (_queue.isEmpty) {
      _isProcessing = false;
      _showCompletionNotification();
      logger.logBlue('SyncQueueManager: Queue empty. Stopping service.');
      service.stopSelf();
      return;
    }

    _isProcessing = true;
    final task = _queue.first; // Peek
    
    _updateNotification(progress: 0);
    logger.logBlue('SyncQueueManager: Processing ${task.action.name} for ${task.scanId}');

    try {
      if (task.action == SyncAction.upload) {
        await _handleUpload(task);
      } else {
        await _handleDownload(task);
      }
    } catch (e) {
      logger.logRed('SyncQueueManager: Error processing ${task.scanId}: $e');
    }

    // Task finished (success or fail)
    _queue.removeFirst();
    _completedTasksInCurrentBatch++;
    _broadcastQueueState();
    
    // Process next
    _processNextTask();
  }

  Future<void> _handleUpload(SyncTask task) async {
    final token = task.payload['token'] as String;
    final filePath = task.payload['filePath'] as String;
    final fileName = task.payload['fileName'] as String;
    final appDataFolder = task.payload['appDataFolder'] as bool? ?? false;

    final authClient = TokenAuthClient(token);
    final helper = DriveSyncHelper(authClient);

    try {
      final existingFileId = await helper.checkIfFileExists(fileName, appDataFolder: appDataFolder);
      final fileId = await helper.uploadOrUpdateFile(
        filePath: filePath,
        fileName: fileName,
        existingFileId: existingFileId,
        appDataFolder: appDataFolder,
        onProgress: (progress) {
          service.invoke('upload_progress', {
            'scanId': task.scanId,
            'progress': progress,
          });
          _updateNotification(progress: (progress * 100).toInt());
        },
      );
      
      service.invoke('upload_complete', {
        'scanId': task.scanId,
        'success': true,
        'fileId': fileId,
      });
    } catch (e) {
      service.invoke('upload_complete', {
        'scanId': task.scanId,
        'success': false,
        'error': e.toString(),
      });
    }
  }

  Future<void> _handleDownload(SyncTask task) async {
    final token = task.payload['token'] as String;
    final fileId = task.payload['fileId'] as String;
    final savePath = task.payload['savePath'] as String;

    final authClient = TokenAuthClient(token);
    final helper = DriveSyncHelper(authClient);

    try {
      await helper.downloadFile(
        fileId: fileId,
        savePath: savePath,
        onProgress: (progress) {
          service.invoke('download_progress', {
            'scanId': task.scanId,
            'progress': progress,
          });
          _updateNotification(progress: (progress * 100).toInt());
        },
      );
      
      service.invoke('download_complete', {
        'scanId': task.scanId,
        'success': true,
      });
    } catch (e) {
      service.invoke('download_complete', {
        'scanId': task.scanId,
        'success': false,
        'error': e.toString(),
      });
    }
  }

  void _updateNotification({int progress = 0}) {
    if (_queue.isEmpty) return;

    final now = DateTime.now();
    final progressDiff = (progress - _lastNotificationProgress).abs();
    final timeDiff = now.difference(_lastNotificationTime).inMilliseconds;

    if (progress != 0 && progress != 100 && progressDiff < 10 && timeDiff < 500) {
      return;
    }
    _lastNotificationProgress = progress;
    _lastNotificationTime = now;

    final currentTaskIndex = _completedTasksInCurrentBatch + 1;
    final task = _queue.first;
    final actionText = task.action == SyncAction.upload ? 'Uploading' : 'Downloading';
    
    notificationsPlugin.show(
      id: _notificationId,
      title: 'Syncing $currentTaskIndex of $_totalTasksInCurrentBatch',
      body: '$actionText... $progress%',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Sync Service',
          icon: '@drawable/ic_notification',
          ongoing: true,
          onlyAlertOnce: true,
          showProgress: true,
          maxProgress: 100,
          progress: progress,
        ),
      ),
    );
  }

  void _showCompletionNotification() {
    notificationsPlugin.show(
      id: _notificationId,
      title: 'Sync Complete',
      body: 'Successfully synced $_completedTasksInCurrentBatch items.',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Sync Service',
          icon: '@drawable/ic_notification',
          ongoing: false,
          showProgress: false,
        ),
      ),
    );
  }
}
