import 'package:flutter/material.dart';
import '../header_section_no_logo.dart';
import '../services/notification_service.dart';
import 'user_reports.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key});

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  final _notificationService = NotificationService();
  List<dynamic> notifications = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _notificationService.addListener(_onNotificationsChanged);
    _loadNotifications();
  }

  @override
  void dispose() {
    _notificationService.removeListener(_onNotificationsChanged);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadNotifications(); // Always refresh when page is shown
  }

  void _onNotificationsChanged() {
    setState(() {
      notifications = _notificationService.notifications;
      isLoading = false;
    });
  }

  Future<void> _loadNotifications() async {
    await _notificationService.fetchNotifications();
  }

  // Extract report ID from message like "Your report #52 status was changed..."
  int? _extractReportIdFromMessage(String? message) {
    if (message == null) return null;
    
    final regex = RegExp(r'report #(\d+)');
    final match = regex.firstMatch(message);
    if (match != null && match.groupCount >= 1) {
      return int.tryParse(match.group(1)!);
    }
    return null;
  }

  Future<void> _showNotificationDetails(Map<String, dynamic> notification) async {
    // Mark as read immediately
    if (notification['is_read'] == 0) {
      await _notificationService.markAsRead(notification['id']);
    }

    // Debug: Print notification data to verify report_id
    debugPrint('📌 Notification tapped: ${notification}');
    debugPrint('📌 Report ID from backend: ${notification['report_id']}');
    debugPrint('📌 Type: ${notification['type']}');
    debugPrint('📌 Message: ${notification['message']}');

    // Try to get report_id from backend, or extract from message as fallback
    int? reportId;
    
    // Handle report_id which can be int, String, or null
    if (notification['report_id'] != null) {
      if (notification['report_id'] is int) {
        reportId = notification['report_id'];
      } else if (notification['report_id'] is String) {
        reportId = int.tryParse(notification['report_id']);
      }
    }
    
    // If still null, try to extract from message
    if (reportId == null) {
      reportId = _extractReportIdFromMessage(notification['message']);
      debugPrint('📌 Report ID extracted from message: $reportId');
    } else {
      debugPrint('📌 Report ID parsed successfully: $reportId');
    }

    // Check if this is a report status notification (either by type or by having report_id)
    final isReportNotification = (notification['type'] == 'report_status' || 
                                   notification['message']?.toString().contains('report #') == true) && 
                                   reportId != null;

    if (isReportNotification) {
      // Extract status to determine which tab to show
      String? reportStatus = notification['latest_status']?.toString().toLowerCase();
      debugPrint('✅ Navigating to UserReportsPage with report_id: $reportId, status: $reportStatus');
      
      // Navigate to UserReportsPage and pass the report_id and status to auto-open details
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => UserReportsPage(
            firstName: null,
            autoOpenReportId: reportId,
            initialStatus: reportStatus,
          ),
        ),
      );
    } else {
      // Show generic notification details
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(notification['title'] ?? 'Notification'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(notification['message'] ?? ''),
              const SizedBox(height: 8),
              Text(
                'Received: ${notification['created_at'] ?? 'Unknown time'}',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              child: const Text('Close'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      );
    }
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'ongoing':
        return Colors.blue;
      case 'resolved':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Stack(
            children: [
              const HeaderSectionNoLogo(title: "Notifications"),
              Positioned(
                left: 0,
                top: 2,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Color(0xFFFCCD2A)),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
          // Notification list
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : notifications.isEmpty
                    ? const Center(
                        child: Text(
                          'No notifications',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadNotifications,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: notifications.length,
                          itemBuilder: (context, index) {
                            final notification = notifications[index];
                            final isRead = notification['is_read'] == 1;
                            final status = notification['latest_status'];
                            final statusColor = _getStatusColor(status);

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              elevation: isRead ? 1 : 3,
                              color: isRead ? Colors.grey[50] : Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: isRead ? Colors.grey.shade200 : const Color(0xFF347928).withOpacity(0.3),
                                  width: isRead ? 1 : 2,
                                ),
                              ),
                              child: InkWell(
                                onTap: () => _showNotificationDetails(notification),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Notification icon
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF347928).withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Icon(
                                          notification['type'] == 'report_status'
                                              ? Icons.report_problem
                                              : Icons.notifications,
                                          color: const Color(0xFF347928),
                                          size: 24,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      // Notification content
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    notification['title'] ?? 'Notification',
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                                                      color: Colors.black87,
                                                    ),
                                                  ),
                                                ),
                                                if (status != null) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: statusColor.withOpacity(0.1),
                                                      borderRadius: BorderRadius.circular(8),
                                                      border: Border.all(
                                                        color: statusColor.withOpacity(0.3),
                                                        width: 1,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      status.toUpperCase(),
                                                      style: TextStyle(
                                                        color: statusColor,
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 10,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              notification['message'] ?? '',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: isRead ? Colors.grey[600] : Colors.black87,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.access_time,
                                                  size: 14,
                                                  color: Colors.grey[600],
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  notification['created_at'] ?? '',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.grey[600],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      // Unread indicator
                                      if (!isRead)
                                        Container(
                                          width: 8,
                                          height: 8,
                                          margin: const EdgeInsets.only(left: 8, top: 4),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF347928),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
        ),
      ),
    );
  }
}
