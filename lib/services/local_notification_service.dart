import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../mysql_auth_service.dart';
import 'notification_service.dart';

class LocalNotificationService {
  static final LocalNotificationService _instance = LocalNotificationService._internal();
  factory LocalNotificationService() => _instance;
  LocalNotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    
    try {
      // Android initialization settings
      const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      
      // Initialize based on platform
      late final InitializationSettings initSettings;
      
      if (Platform.isAndroid) {
        initSettings = const InitializationSettings(android: androidSettings);
      } else {
        // Default empty settings for iOS and other platforms
        initSettings = const InitializationSettings();
      }
      
      await _notificationsPlugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          debugPrint('Notification tapped: ${response.payload}');
        },
      );
      
      // Request Android 13+ notification permissions
      await _requestPermissions();
      
      // Create notification channel for Android
      await _createNotificationChannel();
      
      _initialized = true;
      debugPrint('LocalNotificationService initialized successfully');
    } catch (e) {
      debugPrint('Error initializing LocalNotificationService: $e');
    }
  }
  
  Future<void> _requestPermissions() async {
    try {
      if (Platform.isAndroid) {
        final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
            _notificationsPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        
        if (androidImplementation != null) {
          await androidImplementation.requestNotificationsPermission();
          debugPrint('Android notification permissions requested');
        }
      } else if (Platform.isIOS) {
        // For iOS, we'll use the initialization settings to handle permissions
        debugPrint('iOS notification permissions handled through initialization settings');
      }
    } catch (e) {
      debugPrint('Error requesting notification permissions: $e');
    }
  }
  
  Future<void> _createNotificationChannel() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'report_status_channel',
      'Report Status Updates',
      description: 'Notifications for report status changes from Department of Agriculture',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );
    
    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }
  
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_initialized) {
      await init();
    }
    
    try {
      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'report_status_channel',
        'Report Status Updates',
        channelDescription: 'Notifications for report status changes from Department of Agriculture',
        importance: Importance.high,
        priority: Priority.high,
        showWhen: true,
        enableVibration: true,
        playSound: true,
        icon: '@mipmap/ic_launcher',
        styleInformation: BigTextStyleInformation(''),
      );
      
      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      
      const NotificationDetails details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );
      
      await _notificationsPlugin.show(
        id,
        title,
        body,
        details,
        payload: payload,
      );
      
      debugPrint('System notification shown: $title - $body');
    } catch (e) {
      debugPrint('Error showing notification: $e');
    }
  }

  Future<void> showReportStatusNotification(Map<String, dynamic> notification) async {
    try {
      final int notifId = notification['id'] ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final String title = notification['title'] ?? 'Report Status Update';
      final String message = notification['message'] ?? 'Your report status has been updated';
      final String status = notification['status'] ?? '';
      
      String body = message;
      if (status.isNotEmpty) {
        body = 'Status: $status\n$message';
      }
      
      await showNotification(
        id: notifId,
        title: '🌾 $title',
        body: body,
        payload: notification['report_id']?.toString(),
      );
      
      debugPrint('Report status notification sent: $title');
    } catch (e) {
      debugPrint('Error processing notification: $e');
    }
  }

  Future<void> checkForReportStatusUpdates() async {
    final userId = MySQLAuthService.userData?['user_id'];
    if (userId == null) return;

    try {
      final notificationService = NotificationService();
      await notificationService.fetchNotifications();
      debugPrint('Checked for report status updates');
    } catch (e) {
      debugPrint('Error checking for report updates: $e');
    }
  }
}