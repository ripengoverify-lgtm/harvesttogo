import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../mysql_auth_service.dart';
import '../header_section_no_logo.dart';
import 'fixed_video_player.dart';

class UserReportsPage extends StatelessWidget {
  final String? firstName;
  final int? autoOpenReportId;
  final String? initialStatus;

  const UserReportsPage({
    this.firstName,
    this.autoOpenReportId,
    this.initialStatus,
    super.key,
  });

  // Determine initial tab index based on status
  int _getInitialTabIndex() {
    if (initialStatus == null) return 0;

    switch (initialStatus!.toLowerCase()) {
      case 'pending':
        return 0;
      case 'ongoing':
      case 'in_progress':
        return 1;
      case 'complete':
      case 'completed':
      case 'resolved':
      case 'cancelled':
        return 2;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: _getInitialTabIndex(),
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFBE6),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(0),
          child: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: const Color(0xFF347928),
            centerTitle: true,
            elevation: 0,
          ),
        ),
        body: Column(
          children: [
            // Use HeaderSectionNoLogo for header, matching report.dart
            Stack(
              children: [
                HeaderSectionNoLogo(title: "My Reports"),
                Positioned(
                  left: 0,
                  top: 2,
                  child: IconButton(
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Color(0xFFFCCD2A),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
            Container(
              color: const Color(0xFFFFFBE6),
              child: const TabBar(
                labelColor: Color(0xFF347928),
                unselectedLabelColor: Colors.grey,
                indicatorColor: Color(0xFF347928),
                tabs: [
                  Tab(text: 'Pending'),
                  Tab(text: 'Ongoing'),
                  Tab(text: 'Complete'),
                ],
              ),
            ),
            Expanded(
              child: Container(
                color: const Color(0xFFFFFBE6),
                child: TabBarView(
                  children: [
                    _ReportsList(
                      status: 'pending',
                      firstName: firstName,
                      autoOpenReportId: autoOpenReportId,
                    ),
                    _ReportsList(
                      status: 'ongoing',
                      firstName: firstName,
                      autoOpenReportId: autoOpenReportId,
                    ),
                    _ReportsList(
                      status: 'complete',
                      firstName: firstName,
                      autoOpenReportId: autoOpenReportId,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportsList extends StatefulWidget {
  final String status;
  final String? firstName;
  final int? autoOpenReportId;

  const _ReportsList({
    required this.status,
    this.firstName,
    this.autoOpenReportId,
  });

  @override
  _ReportsListState createState() => _ReportsListState();
}

// Fullscreen image viewer widget
class _FullscreenImageViewer extends StatelessWidget {
  final String imageUrl;

  const _FullscreenImageViewer({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Image.network(
            imageUrl,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Center(
                child: CircularProgressIndicator(
                  value:
                      loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                              loadingProgress.expectedTotalBytes!
                          : null,
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.broken_image, color: Colors.white, size: 64),
                  const SizedBox(height: 16),
                  Text(
                    'Failed to load image',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// Using FullscreenVideoPlayer from fixed_video_player.dart instead

class _ReportsListState extends State<_ReportsList> {
  late Future<List<Map<String, dynamic>>> _reportsFuture;
  bool _hasAutoOpened = false;

  @override
  void initState() {
    super.initState();
    _reportsFuture = _fetchUserReports();
  }

  // Format date to show full month name, date, year, and AM/PM time without seconds
  String _formatDateTime(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 'N/A';
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      const months = [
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
      final month = months[dt.month];
      final day = dt.day;
      final year = dt.year;
      final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final minute = dt.minute.toString().padLeft(2, '0');
      final amPm = dt.hour >= 12 ? 'PM' : 'AM';
      return '$month $day, $year $hour:$minute $amPm';
    } catch (e) {
      return dateStr;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchUserReports() async {
    try {
      final userId = MySQLAuthService.userData?["user_id"]?.toString();
      if (userId == null) return const [];

      final response = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/report/fetch_reports.php?user_id=$userId',
        ),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['reports'] is List) {
          final reports = List<Map<String, dynamic>>.from(data['reports']);

          // Filter reports by status only since user filtering is done by backend
          final userReports =
              reports.where((report) {
                final reportStatus =
                    (report['status'] ?? 'pending').toString().toLowerCase();
                bool matchesStatus;

                switch (widget.status.toLowerCase()) {
                  case 'pending':
                    matchesStatus =
                        reportStatus.isEmpty || reportStatus == 'pending';
                    break;
                  case 'ongoing':
                    matchesStatus =
                        reportStatus == 'ongoing' ||
                        reportStatus == 'in_progress';
                    break;
                  case 'complete':
                    matchesStatus =
                        reportStatus == 'complete' ||
                        reportStatus == 'completed' ||
                        reportStatus == 'resolved' ||
                        reportStatus == 'cancelled';
                    break;
                  default:
                    matchesStatus = false;
                }
                return matchesStatus;
              }).toList();

          // Auto-open report if autoOpenReportId is provided
          if (widget.autoOpenReportId != null && !_hasAutoOpened) {
            _hasAutoOpened = true;
            // Find the report by ID
            final reportToOpen = reports.firstWhere(
              (report) => report['id'] == widget.autoOpenReportId,
              orElse: () => {},
            );

            if (reportToOpen.isNotEmpty) {
              // Delay to ensure widget is built
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _showReportDetails(reportToOpen);
              });
            }
          }

          return userReports;
        }
      }
      return [];
    } catch (e) {
      debugPrint('Error fetching reports: $e');
      return [];
    }
  }

  Future<void> _showReportDetails(Map<String, dynamic> report) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.8,
          decoration: const BoxDecoration(
            color: Color(0xFF347928), // green background
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFF347928),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    const Text(
                      'Report Details',
                      style: TextStyle(
                        color: Color(0xFFFCCD2A),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Roboto',
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close, color: Color(0xFFFCCD2A)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              // Content
              Expanded(
                child: Container(
                  color: const Color(0xFFFFFBE6),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDetailItem('Type', report['type'] ?? 'N/A'),
                        _buildDetailItem(
                          'Description',
                          report['description'] ?? 'N/A',
                        ),
                        _buildDetailItem(
                          'Location',
                          report['barangay'] ?? 'N/A',
                        ),
                        _buildDetailItem(
                          'Status',
                          report['status']?.toUpperCase() ?? 'PENDING',
                        ),
                        _buildDetailItem(
                          'Submitted',
                          _formatDateTime(report['created_at']),
                        ),
                        if (report['cancellation_reason'] != null)
                          _buildDetailItem(
                            'Cancellation Reason',
                            report['cancellation_reason'],
                          ),
                        const SizedBox(height: 16),
                        if ((report['media'] as List?)?.isNotEmpty ??
                            false) ...[
                          const Text(
                            'Attachments',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF347928),
                            ),
                          ),
                          const SizedBox(height: 8),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                ),
                            itemCount:
                                (report['media'] as List?)
                                    ?.where(
                                      (media) =>
                                          (media['media_type'] == 'image' ||
                                              media['media_type'] == 'video') &&
                                          media['media_url'] != null,
                                    )
                                    .length ??
                                0,
                            itemBuilder: (context, index) {
                              final validMedia =
                                  (report['media'] as List)
                                      .where(
                                        (media) =>
                                            (media['media_type'] == 'image' ||
                                                media['media_type'] ==
                                                    'video') &&
                                            media['media_url'] != null,
                                      )
                                      .toList();

                              final media = validMedia[index];
                              final String baseUrl =
                                  'https://harvesttogo.is-great.org/back/';
                              final String mediaUrl =
                                  media['media_url'].toString();
                              final String fullUrl =
                                  mediaUrl.startsWith('http')
                                      ? mediaUrl
                                      : baseUrl + mediaUrl;
                              final bool isVideo =
                                  media['media_type'] == 'video';

                              return GestureDetector(
                                onTap: () => _showMediaFullscreen(media),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                      width: 1,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child:
                                        isVideo
                                            ? VideoThumbnail(videoUrl: fullUrl)
                                            : Image.network(
                                              fullUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (
                                                context,
                                                error,
                                                stackTrace,
                                              ) {
                                                debugPrint(
                                                  'Error loading image: $error',
                                                );
                                                return Container(
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey[200],
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: const Center(
                                                    child: Icon(
                                                      Icons
                                                          .broken_image_outlined,
                                                      color: Colors.grey,
                                                    ),
                                                  ),
                                                );
                                              },
                                              loadingBuilder: (
                                                context,
                                                child,
                                                loadingProgress,
                                              ) {
                                                if (loadingProgress == null)
                                                  return child;
                                                return Container(
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey[200],
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Center(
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
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Show fullscreen media viewer for images and videos
  void _showMediaFullscreen(Map<String, dynamic> media) {
    final String baseUrl = 'https://harvesttogo.is-great.org/back/';
    final String mediaUrl = media['media_url'].toString();
    final String fullUrl =
        mediaUrl.startsWith('http') ? mediaUrl : baseUrl + mediaUrl;

    debugPrint('Opening media: ${media['media_type']} at URL: $fullUrl');

    if (media['media_type'] == 'video') {
      // Show video player with loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Loading video...'),
          duration: Duration(seconds: 1),
        ),
      );

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => FullscreenVideoPlayer(videoUrl: fullUrl),
        ),
      );
    } else {
      // Show image viewer
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => _FullscreenImageViewer(imageUrl: fullUrl),
        ),
      );
    }
  }

  Widget _buildDetailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFF347928), width: 1.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: Color(0xFFEDF7ED),
                borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF347928),
                ),
              ),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: Text(
                value,
                style: const TextStyle(fontSize: 16, color: Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _reportsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Center(child: Text('No reports found'));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) {
            final report = snapshot.data![index];
            final status = report['status'] ?? 'pending';
            Color statusColor;
            String displayStatus = status.toUpperCase();
            switch (status.toLowerCase()) {
              case 'ongoing':
              case 'in_progress':
                statusColor = Colors.blue;
                displayStatus = 'ONGOING';
                break;
              case 'complete':
              case 'completed':
              case 'resolved':
                statusColor = Colors.green;
                displayStatus = 'RESOLVED';
                break;
              case 'cancelled':
                statusColor = Colors.red;
                displayStatus = 'CANCELLED';
                break;
              case 'pending':
                statusColor = Colors.orange;
                displayStatus = 'PENDING';
                break;
              default:
                statusColor = Colors.grey;
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade200, width: 1),
              ),
              child: InkWell(
                onTap: () => _showReportDetails(report),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  report['type'] ?? 'Unknown Issue',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF347928),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  report['description'] ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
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
                                  displayStatus,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _formatDateTime(report['created_at']),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if ((report['media'] as List?)?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.image,
                              size: 16,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${(report['media'] as List).length} attachment(s)',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (var media in (report['media'] as List))
                                if ((media['media_type'] == 'image' ||
                                        media['media_type'] == 'video') &&
                                    media['media_url'] != null)
                                  GestureDetector(
                                    onTap: () {
                                      _showMediaFullscreen(media);
                                    },
                                    child: Container(
                                      width: 80,
                                      height: 80,
                                      margin: const EdgeInsets.only(right: 8),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.grey.shade300,
                                          width: 1,
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child:
                                            media['media_type'] == 'video'
                                                ? Stack(
                                                  fit: StackFit.expand,
                                                  children: [
                                                    Container(
                                                      color: Colors.black,
                                                    ),
                                                    const Center(
                                                      child: Icon(
                                                        Icons.play_circle_fill,
                                                        color: Colors.white,
                                                        size: 30,
                                                      ),
                                                    ),
                                                  ],
                                                )
                                                : Image.network(
                                                  'https://harvesttogo.is-great.org/back/${media['media_url'].toString()}',
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (
                                                    context,
                                                    error,
                                                    stackTrace,
                                                  ) {
                                                    return Container(
                                                      color:
                                                          Colors.grey.shade100,
                                                      child: const Center(
                                                        child: Icon(
                                                          Icons
                                                              .broken_image_outlined,
                                                          color: Colors.grey,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
