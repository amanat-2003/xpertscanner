import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../../core/logger/app_logger.dart';
import 'sync_queue_manager.dart';


Future<void> initializeBackgroundService() async {
  final service = FlutterBackgroundService();

  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'sync_channel',
    'Sync Service',
    description: 'This channel is used for background sync notifications.',
    importance: Importance.low, // low importance to prevent sound/vibration on progress
  );

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  await flutterLocalNotificationsPlugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@drawable/ic_notification'),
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
      notificationChannelId: 'sync_channel',
      initialNotificationTitle: 'Sync Service',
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

  logger.logBlue('BackgroundSyncService: Isolate started and listening');

  final queueManager = SyncQueueManager(
    service: service,
    notificationsPlugin: flutterLocalNotificationsPlugin,
  );

  service.on('enqueue_task').listen((event) {
    if (event == null) return;
    
    final type = event['type'] as String;
    final scanId = event['scanId'] as String;
    
    final action = type == 'upload' ? SyncAction.upload : SyncAction.download;
    
    queueManager.addTask(SyncTask(
      scanId: scanId,
      action: action,
      payload: event,
    ));
  });

  // Signal to the main isolate that we are ready to receive tasks
  service.invoke('isolate_ready');
}
