import 'package:flutter/material.dart';
import '../widgets/notification_popup.dart';
import '../services/notification_service.dart';
import '../users/notification.dart';

class NotificationOverlayManager extends StatefulWidget {
  final Widget child;

  const NotificationOverlayManager({
    super.key,
    required this.child,
  });

  @override
  State<NotificationOverlayManager> createState() => _NotificationOverlayManagerState();
}

class _NotificationOverlayManagerState extends State<NotificationOverlayManager> {
  OverlayEntry? _currentOverlay;
  final _notificationService = NotificationService();

  @override
  void initState() {
    super.initState();
    _notificationService.notificationStream.listen(_showNotificationPopup);
  }

  void _showNotificationPopup(Map<String, dynamic> notification) {
    _currentOverlay?.remove();
    
    // Determine if it's a report status notification
    final isReportStatus = notification['type'] == 'report_status';
    final reportStatus = notification['status'];
    
    final overlay = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 10,
        left: 16,
        right: 16,
        child: NotificationPopup(
          title: notification['title'],
          message: notification['message'],
          isReportStatus: isReportStatus,
          statusColor: _getStatusColor(reportStatus),
          onTap: () {
            _currentOverlay?.remove();
            _currentOverlay = null;
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationPage()),
            );
          },
          onDismiss: () {
            _currentOverlay?.remove();
            _currentOverlay = null;
          },
        ),
      ),
    );

    _currentOverlay = overlay;
    Overlay.of(context).insert(overlay);
  }

  Color? _getStatusColor(String? status) {
    if (status == null) return null;
    
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'reviewing':
        return Colors.blue;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'in progress':
        return Colors.purple;
      case 'completed':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
