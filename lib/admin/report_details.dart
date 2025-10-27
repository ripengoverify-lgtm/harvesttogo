import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:video_player/video_player.dart';

class ReportDetailsPage extends StatefulWidget {
  final Map<String, dynamic> report;
  final bool isAdmin;
  const ReportDetailsPage({
    required this.report,
    this.isAdmin = true,
    super.key,
  });

  @override
  State<ReportDetailsPage> createState() => _ReportDetailsPageState();
}

class _ReportDetailsPageState extends State<ReportDetailsPage> {
  late Map<String, dynamic> report;
  bool updating = false;

  @override
  void initState() {
    super.initState();
    if (widget.report.length == 1 && widget.report['report_id'] != null) {
      fetchReportById(widget.report['report_id']);
    } else {
      report = Map<String, dynamic>.from(widget.report);
    }
  }

  String formatDateTime(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '-';
    try {
      DateTime dt = DateTime.parse(dateStr).toLocal();
      final months = [
        '',
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December',
      ];
      String month = months[dt.month];
      String day = dt.day.toString();
      String year = dt.year.toString();
      int hour = dt.hour;
      String ampm = hour >= 12 ? 'PM' : 'AM';
      int hour12 = hour % 12 == 0 ? 12 : hour % 12;
      String minute = dt.minute.toString().padLeft(2, '0');
      return '$month $day, $year at $hour12:$minute $ampm';
    } catch (e) {
      debugPrint('Error formatting date: $e');
      return dateStr;
    }
  }

  Future<void> fetchReportById(dynamic reportId) async {
    try {
      final url = Uri.https(
        'harvesttogo.is-great.org',
        '/back/report/fetch_singlereport.php',
        {'report_id': reportId.toString()},
      );

      final res = await http.get(url);
      debugPrint('Response status: ${res.statusCode}');
      debugPrint('Response body: ${res.body}');

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true && data['report'] != null) {
          setState(() {
            report = Map<String, dynamic>.from(data['report']);
          });
        } else {
          throw Exception(data['message'] ?? 'Failed to fetch report details');
        }
      } else {
        throw Exception('Server error: ${res.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching report: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading report: $e')));
      }
    }
  }

  Future<void> updateStatus(
    String newStatus, {
    String? cancellationReason,
  }) async {
    if (updating) return;

    setState(() => updating = true);
    try {
      final url = Uri.https('harvesttogo.is-great.org', '/back/report/report_statuses.php');
      final body = <String, dynamic>{
        'report_id': report['report_id'].toString(),
        'new_status': newStatus.toLowerCase(),
      };

      if (cancellationReason != null && newStatus == 'cancelled') {
        body['cancellation_reason'] = cancellationReason;
      }

      final res = await http.post(
        url,
        body: jsonEncode(body),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      debugPrint('Response status: ${res.statusCode}');
      debugPrint('Response body: ${res.body}');

      if (res.statusCode == 200) {
        // The server returns an empty response on success
        setState(() {
          report['status'] = newStatus;
          if (cancellationReason != null) {
            report['cancellation_reason'] = cancellationReason;
          }
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Status updated successfully'),
              backgroundColor: Color(0xFF347928),
            ),
          );
        }

        await fetchReportById(report['report_id']);
      } else {
        throw Exception('Server error: ${res.statusCode}');
      }
    } catch (e) {
      debugPrint('Error updating status: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => updating = false);
      }
    }
  }

  void showCancelDialog() async {
    String? selectedReason;
    String customReason = '';
    final reasonTexts = {
      'duplicate': 'Duplicate report',
      'spam': 'Spam or misleading',
      'invalid': 'Invalid or incorrect information',
      'resolved_elsewhere': 'Issue resolved elsewhere',
      'other': 'Other reason (specify below)',
    };

    await showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Cancel Report'),
            content: StatefulBuilder(
              builder:
                  (context, setState) => Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Select reason for cancellation:'),
                      const SizedBox(height: 16),
                      ...reasonTexts.entries.map(
                        (entry) => RadioListTile<String>(
                          title: Text(entry.value),
                          value: entry.key,
                          groupValue: selectedReason,
                          onChanged:
                              (value) => setState(() => selectedReason = value),
                        ),
                      ),
                      if (selectedReason == 'other') ...[
                        const SizedBox(height: 8),
                        TextField(
                          decoration: const InputDecoration(
                            labelText: 'Enter reason',
                            border: OutlineInputBorder(),
                          ),
                          maxLines: 2,
                          onChanged: (value) => customReason = value,
                        ),
                      ],
                    ],
                  ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  if (selectedReason != null) {
                    final reason =
                        selectedReason == 'other' && customReason.isNotEmpty
                            ? customReason
                            : reasonTexts[selectedReason];
                    Navigator.pop(context, reason);
                  }
                },
                child: const Text('Submit'),
              ),
            ],
          ),
    ).then((reason) {
      if (reason != null && reason.isNotEmpty) {
        updateStatus('cancelled', cancellationReason: reason);
      }
    });
  }

  Widget _buildInfoRow(String label, String value) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFF347928), width: 1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF347928),
              fontWeight: FontWeight.w600,
              fontFamily: 'RobotoCondensed',
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontFamily: 'RobotoCondensed',
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String label, String value, {Color? valueColor}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFF347928), width: 1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF347928),
                fontWeight: FontWeight.w600,
                fontFamily: 'RobotoCondensed',
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontFamily: 'RobotoCondensed',
                color: valueColor ?? Colors.black87,
                fontWeight:
                    valueColor != null ? FontWeight.bold : FontWeight.normal,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required String label,
    VoidCallback? onPressed,
    required IconData icon,
    required Color backgroundColor,
  }) {
    return SizedBox(
      height: 45,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                fontFamily: 'RobotoCondensed',
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = report['media'] as List<dynamic>? ?? [];
    final status = (report['status'] ?? 'pending').toLowerCase();

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFFCCD2A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Report Details',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFFFCCD2A),
            fontFamily: 'RobotoCondensed',
            shadows: [
              Shadow(
                offset: Offset(0, 2),
                blurRadius: 3,
                color: Colors.black54,
              ),
            ],
          ),
        ),
        backgroundColor: const Color(0xFF347928),
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(10),
            bottomRight: Radius.circular(10),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Main info container
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF347928), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Reported By (left) and Status (right)
                  Row(
                    children: [
                      _buildInfoCard(
                        'Reported By',
                        report['reported_by'] ?? 'N/A',
                      ),
                      const SizedBox(width: 8),
                      _buildInfoCard(
                        'Status',
                        (status ?? 'pending').toUpperCase(),
                        valueColor:
                            status == 'pending'
                                ? Colors.orange
                                : status == 'ongoing'
                                ? Colors.blue
                                : status == 'resolved'
                                ? Colors.green
                                : status == 'cancelled'
                                ? Colors.red
                                : Colors.black87,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Row 2: Type (left) and Location (right)
                  Row(
                    children: [
                      _buildInfoCard('Type', report['type'] ?? 'N/A'),
                      const SizedBox(width: 8),
                      _buildInfoCard('Location', report['barangay'] ?? 'N/A'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildInfoRow(
                    'Date Reported',
                    formatDateTime(report['created_at']),
                  ),
                  if (report['link_url'] != null &&
                      report['link_url'].toString().isNotEmpty)
                    _buildInfoRow('Link', report['link_url']),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFF347928),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Description',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF347928),
                            fontFamily: 'RobotoCondensed',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          report['description'] ?? 'No description provided',
                          style: const TextStyle(
                            fontSize: 16,
                            fontFamily: 'RobotoCondensed',
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (status == 'cancelled' &&
                      report['cancellation_reason'] != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.red.shade300,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Cancellation Reason',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.red,
                              fontFamily: 'RobotoCondensed',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            report['cancellation_reason'],
                            style: TextStyle(
                              fontSize: 16,
                              fontFamily: 'RobotoCondensed',
                              color: Colors.red.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Media section - Responsive grid
            if (media.isNotEmpty) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF347928), width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Attachments',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF347928),
                        fontFamily: 'RobotoCondensed',
                      ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        // Calculate responsive columns based on available width
                        int crossAxisCount = constraints.maxWidth > 600 ? 3 : 2;

                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 1,
                              ),
                          itemCount: media.length,
                          itemBuilder: (context, index) {
                            final item = media[index];
                            final url =
                                'https://harvesttogo.is-great.org/back/${item['media_url']}';
                            final isVideo = item['media_type'] == 'video';

                            return InkWell(
                              onTap: () {
                                // Show full-screen media viewer
                                showDialog(
                                  context: context,
                                  builder:
                                      (context) =>
                                          isVideo
                                              ? _VideoPlayerDialog(url: url)
                                              : Dialog(
                                                backgroundColor: Colors.black,
                                                insetPadding: EdgeInsets.zero,
                                                child: Stack(
                                                  children: [
                                                    Center(
                                                      child: InteractiveViewer(
                                                        panEnabled: true,
                                                        boundaryMargin:
                                                            EdgeInsets.all(20),
                                                        minScale: 0.5,
                                                        maxScale: 4.0,
                                                        child: Image.network(
                                                          url,
                                                          fit: BoxFit.contain,
                                                          errorBuilder:
                                                              (
                                                                context,
                                                                error,
                                                                stackTrace,
                                                              ) => Center(
                                                                child: Column(
                                                                  mainAxisAlignment:
                                                                      MainAxisAlignment
                                                                          .center,
                                                                  children: [
                                                                    Icon(
                                                                      Icons
                                                                          .error,
                                                                      color:
                                                                          Colors
                                                                              .red,
                                                                      size: 64,
                                                                    ),
                                                                    SizedBox(
                                                                      height:
                                                                          16,
                                                                    ),
                                                                    Text(
                                                                      'Failed to load image',
                                                                      style: TextStyle(
                                                                        color:
                                                                            Colors.white,
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                          loadingBuilder: (
                                                            context,
                                                            child,
                                                            loadingProgress,
                                                          ) {
                                                            if (loadingProgress ==
                                                                null)
                                                              return child;
                                                            return Center(
                                                              child: CircularProgressIndicator(
                                                                value:
                                                                    loadingProgress.expectedTotalBytes !=
                                                                            null
                                                                        ? loadingProgress.cumulativeBytesLoaded /
                                                                            loadingProgress.expectedTotalBytes!
                                                                        : null,
                                                                color:
                                                                    Colors
                                                                        .white,
                                                              ),
                                                            );
                                                          },
                                                        ),
                                                      ),
                                                    ),
                                                    Positioned(
                                                      top: 16,
                                                      right: 16,
                                                      child: IconButton(
                                                        icon: Icon(
                                                          Icons.close,
                                                          color: Colors.white,
                                                          size: 32,
                                                        ),
                                                        onPressed:
                                                            () => Navigator.pop(
                                                              context,
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                );
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  border: Border.all(
                                    color: const Color(0xFF347928),
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child:
                                      isVideo
                                          ? _VideoThumbnail(url: url)
                                          : Image.network(
                                            url,
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    Container(
                                                      color: Colors.grey[300],
                                                      child: Column(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          Icon(
                                                            Icons.error,
                                                            color: Colors.red,
                                                            size: 32,
                                                          ),
                                                          SizedBox(height: 4),
                                                          Text(
                                                            'Error',
                                                            style: TextStyle(
                                                              fontSize: 10,
                                                              color: Colors.red,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                            loadingBuilder: (
                                              context,
                                              child,
                                              loadingProgress,
                                            ) {
                                              if (loadingProgress == null)
                                                return child;
                                              return Center(
                                                child: CircularProgressIndicator(
                                                  value:
                                                      loadingProgress
                                                                  .expectedTotalBytes !=
                                                              null
                                                          ? loadingProgress
                                                                  .cumulativeBytesLoaded /
                                                              loadingProgress
                                                                  .expectedTotalBytes!
                                                          : null,
                                                  strokeWidth: 2,
                                                  color: Color(0xFF347928),
                                                ),
                                              );
                                            },
                                          ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],

            // Action buttons section
            if (widget.isAdmin &&
                status != 'resolved' &&
                status != 'cancelled') ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF347928), width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    if (status == 'pending') ...[
                      SizedBox(
                        width: double.infinity,
                        child: _actionButton(
                          label: updating ? 'Updating...' : 'Mark as Ongoing',
                          onPressed:
                              updating ? null : () => updateStatus('ongoing'),
                          icon: Icons.play_arrow_rounded,
                          backgroundColor: Colors.blue,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (status != 'resolved') ...[
                      SizedBox(
                        width: double.infinity,
                        child: _actionButton(
                          label: updating ? 'Updating...' : 'Mark as Resolved',
                          onPressed:
                              updating ? null : () => updateStatus('resolved'),
                          icon: Icons.check_circle,
                          backgroundColor: const Color(0xFF347928),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: _actionButton(
                        label: updating ? 'Updating...' : 'Cancel Report',
                        onPressed: updating ? null : showCancelDialog,
                        icon: Icons.cancel_outlined,
                        backgroundColor: Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// Video Thumbnail Widget - Shows first frame of video
class _VideoThumbnail extends StatefulWidget {
  final String url;
  const _VideoThumbnail({required this.url});

  @override
  State<_VideoThumbnail> createState() => _VideoThumbnailState();
}

class _VideoThumbnailState extends State<_VideoThumbnail> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initializeThumbnail();
  }

  Future<void> _initializeThumbnail() async {
    try {
      _controller = VideoPlayerController.network(widget.url);
      await _controller!.initialize();

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      debugPrint('Error loading video thumbnail: $e');
      if (mounted) {
        setState(() {
          _hasError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: Colors.grey[800],
            child: Icon(Icons.error, size: 40, color: Colors.red),
          ),
          Center(
            child: Icon(
              Icons.play_circle_outline,
              size: 64,
              color: Colors.white70,
            ),
          ),
        ],
      );
    }

    if (!_isInitialized || _controller == null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: Colors.black87,
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
          ),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        VideoPlayer(_controller!),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black.withOpacity(0.3)],
            ),
          ),
        ),
        Center(
          child: Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.play_arrow, size: 48, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

// Video Player Dialog Widget
class _VideoPlayerDialog extends StatefulWidget {
  final String url;
  const _VideoPlayerDialog({required this.url});

  @override
  State<_VideoPlayerDialog> createState() => _VideoPlayerDialogState();
}

class _VideoPlayerDialogState extends State<_VideoPlayerDialog> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      debugPrint('Initializing video from URL: ${widget.url}');
      _controller = VideoPlayerController.network(widget.url);

      await _controller.initialize();

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
        _controller.play();
        debugPrint('Video initialized successfully');
      }
    } catch (e) {
      debugPrint('Error initializing video: $e');
      if (mounted) {
        setState(() {
          _hasError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    if (_isInitialized) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        children: [
          Center(
            child:
                _hasError
                    ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error, color: Colors.red, size: 64),
                        SizedBox(height: 16),
                        Text(
                          'Failed to load video',
                          style: TextStyle(color: Colors.white, fontSize: 18),
                        ),
                        SizedBox(height: 8),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            widget.url,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                    : !_isInitialized
                    ? CircularProgressIndicator(color: Colors.white)
                    : Container(
                      width: MediaQuery.of(context).size.width,
                      height: MediaQuery.of(context).size.height,
                      color: Colors.black,
                      child: AspectRatio(
                        aspectRatio: _controller.value.aspectRatio,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            VideoPlayer(_controller),
                            // Play/Pause button overlay
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  if (_controller.value.isPlaying) {
                                    _controller.pause();
                                  } else {
                                    _controller.play();
                                  }
                                });
                              },
                              child: Container(
                                color: Colors.transparent,
                                child: Center(
                                  child: AnimatedOpacity(
                                    opacity:
                                        _controller.value.isPlaying ? 0.0 : 1.0,
                                    duration: Duration(milliseconds: 300),
                                    child: Icon(
                                      _controller.value.isPlaying
                                          ? Icons.pause_circle_outline
                                          : Icons.play_circle_outline,
                                      size: 80,
                                      color: Colors.white.withOpacity(0.8),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            // Video progress bar at bottom
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: VideoProgressIndicator(
                                _controller,
                                allowScrubbing: true,
                                colors: VideoProgressColors(
                                  playedColor: Color(0xFF347928),
                                  bufferedColor: Colors.white30,
                                  backgroundColor: Colors.white10,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: IconButton(
              icon: Icon(Icons.close, color: Colors.white, size: 32),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}
