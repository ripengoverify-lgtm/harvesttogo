import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class UserDistriPage extends StatefulWidget {
  final String userId;
  final String userName;
  final Map<String, dynamic>? distributionRecord; // Add this parameter

  const UserDistriPage({
    super.key,
    required this.userId,
    required this.userName,
    this.distributionRecord, // Add this parameter
  });

  @override
  State<UserDistriPage> createState() => _UserDistriPageState();
}

class _UserDistriPageState extends State<UserDistriPage> {
  // Helper to format date as 'September 19, 2025' (no time)
  String formatDateOnly(String? dateStr) {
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
      return '$month $day, $year';
    } catch (e) {
      return dateStr;
    }
  }

  Map<String, dynamic>? userInfo;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    fetchUserDetails();
  }

  Future<void> fetchUserDetails() async {
    try {
      var uri = Uri.https('harvesttogo.is-great.org', '/back/get/get_user_details.php', {
        'user_id': widget.userId,
      });
      var res = await http.get(uri);
      var data = jsonDecode(res.body);
      if (data['success'] == true) {
        setState(() => userInfo = data['user']);
      }
    } catch (e) {
      debugPrint('Error fetching user details: $e');
    }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFFFBE6),
      appBar: AppBar(
        title: Text(
          '${widget.userName} - Distribution Details',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFFFCCD2A),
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFFCCD2A)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(10),
            bottomRight: Radius.circular(10),
          ),
        ),
      ),
      body:
          loading
              ? Center(
                child: CircularProgressIndicator(color: Color(0xFF347928)),
              )
              : SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // User Information Card
                    Card(
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: Color(0xFF347928),
                                  child: Icon(
                                    Icons.person,
                                    size: 35,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.userName,
                                        style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                      if (userInfo != null) ...[
                                        Text(
                                          'ID: ${userInfo!['id']}',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (userInfo != null) ...[
                              SizedBox(height: 20),
                              Divider(),
                              SizedBox(height: 16),
                              // User Details Grid
                              Column(
                                children: [
                                  _buildInfoRow(
                                    'Full Name',
                                    '${userInfo!['firstname'] ?? ''} ${userInfo!['lastname'] ?? ''}',
                                  ),
                                  _buildInfoRow(
                                    'Barangay',
                                    userInfo!['barangay'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Phone',
                                    userInfo!['phone'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Email',
                                    userInfo!['email'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Registration Date',
                                    userInfo!['created_at'] != null
                                        ? DateTime.tryParse(
                                                  userInfo!['created_at'],
                                                ) !=
                                                null
                                            ? DateTime.parse(
                                              userInfo!['created_at'],
                                            ).toLocal().toString().split(' ')[0]
                                            : userInfo!['created_at']
                                        : 'N/A',
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 20),

                    // Distribution Record Details
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Distribution Record Details',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF347928),
                              ),
                            ),
                            SizedBox(height: 16),

                            if (widget.distributionRecord != null) ...[
                              // Display the specific distribution record
                              Container(
                                padding: EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Color(
                                    0xFF347928,
                                  ).withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Color(
                                      0xFF347928,
                                    ).withValues(alpha: 0.2),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Support Type and Quantity Header
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            widget.distributionRecord!['support_type'] ??
                                                'N/A',
                                            style: TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF347928),
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Color(0xFF347928),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Text(
                                            'Qty: ${widget.distributionRecord!['quantity']}',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 20),

                                    // Distribution Details
                                    _buildDistriInfoRow(
                                      'Record ID',
                                      widget.distributionRecord!['distribution_id']
                                              ?.toString() ??
                                          'N/A',
                                    ),
                                    _buildDistriInfoRow(
                                      'Barangay',
                                      widget.distributionRecord!['barangay'] ??
                                          'N/A',
                                    ),
                                    _buildDistriInfoRow(
                                      'Date Given',
                                      widget.distributionRecord!['date_given'] !=
                                              null
                                          ? formatDateOnly(
                                            widget
                                                .distributionRecord!['date_given'],
                                          )
                                          : 'N/A',
                                    ),
                                    _buildDistriInfoRow(
                                      'Given By',
                                      widget.distributionRecord!['given_by'] ??
                                          'N/A',
                                    ),

                                    if (widget.distributionRecord!['remarks'] !=
                                            null &&
                                        widget.distributionRecord!['remarks']
                                            .toString()
                                            .isNotEmpty) ...[
                                      SizedBox(height: 8),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Remarks:',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF347928),
                                              fontSize: 14,
                                            ),
                                          ),
                                          SizedBox(height: 4),
                                          Container(
                                            width: double.infinity,
                                            padding: EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: Colors.grey[50],
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: Colors.grey[200]!,
                                              ),
                                            ),
                                            child: Text(
                                              widget
                                                  .distributionRecord!['remarks'],
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: Colors.grey[700],
                                                fontStyle: FontStyle.italic,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ] else ...[
                              // Fallback if no distribution record is provided
                              Container(
                                width: double.infinity,
                                padding: EdgeInsets.all(40),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      size: 64,
                                      color: Colors.grey[300],
                                    ),
                                    SizedBox(height: 16),
                                    Text(
                                      'No distribution record details available.',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Colors.grey[600],
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF347928),
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 14, color: Colors.grey[700]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDistriInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF347928),
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 14, color: Colors.grey[700]),
            ),
          ),
        ],
      ),
    );
  }
}
