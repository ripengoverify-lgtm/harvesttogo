import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import '../mysql_auth_service.dart';
import 'local_notification_service.dart';

class NotificationService extends ChangeNotifier {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  List<dynamic> notifications = [];
  int unreadCount = 0;
  Timer? _pollingTimer;
  StreamController<Map<String, dynamic>> _streamController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get notificationStream =>
      _streamController.stream;

  void init() {
    _startPolling();
  }

  // Singleton cleanup - prevents actual disposal to keep service alive
  @override
  // ignore: must_call_super
  void dispose() {
    // ⚠️ Singleton should NOT be fully disposed during normal app flow
    // Only clean up resources, but don't call super.dispose() to keep ChangeNotifier alive
    debugPrint(
      '⚠️ NotificationService.dispose() called - cleaning up resources only',
    );
    _pollingTimer?.cancel();
    // DO NOT close stream controller - it breaks the singleton
    // DO NOT call super.dispose() - it permanently breaks ChangeNotifier
    // DO NOT set _isDisposed = true - we want the service to keep working
  }

  void _startPolling() {
    // ✅ Cancel existing timer to prevent multiple timers
    _pollingTimer?.cancel();

    // Poll every 30 seconds
    _pollingTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      fetchNotifications();
    });
    // Initial fetch
    fetchNotifications();
  }

  Future<void> fetchNotifications() async {
    final userId = MySQLAuthService.userData?['user_id'];
    if (userId == null) return;

    try {
      final response = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/report/notifs.php?user_id=$userId',
        ),
      );
      final data = json.decode(response.body);

      if (data['success'] == true) {
        final List<dynamic> previousNotifications = List.from(notifications);
        notifications = data['notifications'];
        _updateUnreadCount();

        // Process new notifications
        if (notifications.isNotEmpty) {
          // Check for newly added notifications
          for (var notification in notifications) {
            // Find if this notification existed before
            final existedBefore = previousNotifications.any(
              (n) => n['id'] == notification['id'],
            );

            // If it's new and unread
            if (!existedBefore && notification['is_read'] == 0) {
              final notifData = {
                'title': notification['title'] ?? 'New Notification',
                'message': notification['message'] ?? '',
                'id': notification['id'],
                'type': notification['type'] ?? 'general',
                'report_id': notification['report_id'],
                'status': notification['status'],
              };

              // Send to in-app overlay system
              _streamController.add(notifData);

              // For report status changes, also show system notification
              if (notification['type'] == 'report_status') {
                try {
                  final localNotificationService = LocalNotificationService();
                  localNotificationService.showReportStatusNotification(
                    notifData,
                  );
                } catch (e) {
                  debugPrint('Error showing system notification: $e');
                }
              }
            }
          }
        }

        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error fetching notifications: $e');
    }
  }

  void _updateUnreadCount() {
    unreadCount = notifications.where((n) => n['is_read'] == 0).length;
    notifyListeners();
  }

  Future<void> markAsRead(int notificationId) async {
    final userId = MySQLAuthService.userData?['user_id'];
    if (userId == null) return;

    try {
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/report/mark_read.php'),
        body: {
          'notification_id': notificationId.toString(),
          'user_id': userId.toString(),
        },
      );

      final data = json.decode(response.body);
      if (data['success'] == true) {
        // Update local notification state
        final index = notifications.indexWhere(
          (n) => n['id'] == notificationId,
        );
        if (index != -1) {
          notifications[index]['is_read'] = 1;
          _updateUnreadCount();
        }
      }
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }
}
