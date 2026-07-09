import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../../core/logger/app_logger.dart';
import 'drive_upload_helper.dart';


Future<void> initializeBackgroundService() async {
  final service = FlutterBackgroundService();

  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'upload_channel',
    'Upload Service',
    description: 'This channel is used for background upload notifications.',
    importance: Importance.low, // low importance to prevent sound/vibration on progress
  );

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  await flutterLocalNotificationsPlugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: false,
      isForegroundMode: true,
      notificationChannelId: 'upload_channel',
      initialNotificationTitle: 'Upload Service',
      initialNotificationContent: 'Initializing',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  logger.logBlue('BackgroundUploadService: Isolate started and listening');

  service.on('start_upload').listen((event) async {
    if (event == null) return;
    
    final String filePath = event['filePath'];
    final String fileName = event['fileName'];
    
    logger.logBlue('BackgroundUploadService: Received start_upload for $fileName');
    final String token = event['token'];
    final bool appDataFolder = event['appDataFolder'] ?? false;
    
    try {
      // 1. Show starting notification
      flutterLocalNotificationsPlugin.show(
        id: 888,
        title: 'Uploading Scan',
        body: 'Preparing upload...',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'upload_channel',
            'Upload Service',
            icon: '@mipmap/ic_launcher',
            ongoing: true,
            onlyAlertOnce: true,
            showProgress: true,
            maxProgress: 100,
            progress: 0,
          ),
        ),
      );

      // 2. Setup Google Drive Helper
      final authClient = TokenAuthClient(token);
      final helper = DriveUploadHelper(authClient);

      // 3. Check if file exists
      logger.logBlue('BackgroundUploadService: Checking if file exists in Drive');
      final existingFileId = await helper.checkIfFileExists(fileName, appDataFolder: appDataFolder);
      if (existingFileId != null) {
        logger.logBlue('BackgroundUploadService: File exists with ID: $existingFileId, updating...');
      } else {
        logger.logBlue('BackgroundUploadService: File does not exist, creating new...');
      }

      // 4. Upload with progress
      final fileId = await helper.uploadOrUpdateFile(
        filePath: filePath,
        fileName: fileName,
        existingFileId: existingFileId,
        appDataFolder: appDataFolder,
        onProgress: (progress) {
          final percentage = (progress * 100).toInt();
          
          // Stream progress back to UI
          service.invoke('upload_progress', {
            'fileName': fileName, 
            'progress': progress
          });
          
          // Update notification
          flutterLocalNotificationsPlugin.show(
            id: 888,
            title: 'Uploading Scan',
            body: '$percentage% complete',
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                'upload_channel',
                'Upload Service',
                icon: '@mipmap/ic_launcher',
                ongoing: true,
                onlyAlertOnce: true,
                showProgress: true,
                maxProgress: 100,
                progress: percentage,
              ),
            ),
          );
        },
      );

      // 5. Success
      logger.logGreen('BackgroundUploadService: Upload complete for $fileName');
      service.invoke('upload_complete', {
        'fileName': fileName, 
        'success': true,
        'fileId': fileId,
      });
      flutterLocalNotificationsPlugin.show(
        id: 888,
        title: 'Upload Complete',
        body: '$fileName backed up successfully.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'upload_channel',
            'Upload Service',
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );

    } catch (e) {
      // Failure
      logger.logRed('BackgroundUploadService: Upload failed for $fileName: $e');
      service.invoke('upload_complete', {'fileName': fileName, 'success': false, 'error': e.toString()});
      flutterLocalNotificationsPlugin.show(
        id: 888,
        title: 'Upload Failed',
        body: 'Failed to back up $fileName.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'upload_channel',
            'Upload Service',
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
    } finally {
      // Stop the foreground service once done
      service.stopSelf();
    }
  });

  service.on('start_download').listen((event) async {
    if (event == null) return;
    
    final String fileId = event['fileId'];
    final String savePath = event['savePath'];
    final String fileName = event['fileName'];
    
    logger.logBlue('BackgroundUploadService: Received start_download for $fileName');
    final String token = event['token'];
    
    try {
      flutterLocalNotificationsPlugin.show(
        id: 889,
        title: 'Downloading Scan',
        body: 'Preparing download...',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'upload_channel',
            'Upload Service',
            icon: '@mipmap/ic_launcher',
            ongoing: true,
            onlyAlertOnce: true,
            showProgress: true,
            maxProgress: 100,
            progress: 0,
          ),
        ),
      );

      final authClient = TokenAuthClient(token);
      final helper = DriveUploadHelper(authClient);

      await helper.downloadFile(
        fileId: fileId,
        savePath: savePath,
        onProgress: (progress) {
          final percentage = (progress * 100).toInt();
          
          service.invoke('download_progress', {
            'fileName': fileName, 
            'progress': progress
          });
          
          flutterLocalNotificationsPlugin.show(
            id: 889,
            title: 'Downloading Scan',
            body: '$percentage% complete',
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                'upload_channel',
                'Upload Service',
                icon: '@mipmap/ic_launcher',
                ongoing: true,
                onlyAlertOnce: true,
                showProgress: true,
                maxProgress: 100,
                progress: percentage,
              ),
            ),
          );
        },
      );

      logger.logGreen('BackgroundUploadService: Download complete for $fileName');
      service.invoke('download_complete', {'fileName': fileName, 'success': true});
      flutterLocalNotificationsPlugin.show(
        id: 889,
        title: 'Download Complete',
        body: '$fileName downloaded successfully.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'upload_channel',
            'Upload Service',
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );

    } catch (e) {
      logger.logRed('BackgroundUploadService: Download failed for $fileName: $e');
      service.invoke('download_complete', {'fileName': fileName, 'success': false, 'error': e.toString()});
      flutterLocalNotificationsPlugin.show(
        id: 889,
        title: 'Download Failed',
        body: 'Failed to download $fileName.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'upload_channel',
            'Upload Service',
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
    } finally {
      service.stopSelf();
    }
  });
}
