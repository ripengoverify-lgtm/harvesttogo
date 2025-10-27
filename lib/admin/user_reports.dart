import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'report_details.dart';

class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  String formatDateLong(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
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
      return '$month ${dt.day}, ${dt.year}';
    } catch (_) {
      return dateStr;
    }
  }

  List<dynamic> allReports = [];
  List<dynamic> filteredReports = [];
  String searchTerm = '';
  String tab = 'quarantine'; // 'quarantine' or 'system'
  String timeFilter = 'This Week';
  Map<String, String?> filters = {
    'barangay': null,
    'type': null,
    'user': null,
    'dateFrom': null,
    'dateTo': null,
    'status': null,
  };
  bool loading = false;
  List<String> availableBarangays = [];

  // Get reports for current tab only
  List<dynamic> get tabReports {
    return allReports.where((r) {
      if (tab == 'quarantine') {
        return (r['type']?.toLowerCase().contains('tree') == true ||
            r['type']?.toLowerCase().contains('farm') == true ||
            r['type']?.toLowerCase().contains('quarantine') == true);
      } else {
        return (r['type']?.toLowerCase().contains('system') == true ||
            r['type']?.toLowerCase().contains('bug') == true ||
            r['type']?.toLowerCase().contains('camera') == true);
      }
    }).toList();
  }

  // Counts based on current tab (quarantine or system)
  int get total => tabReports.length;
  int get pending =>
      tabReports
          .where((r) => (r['status'] ?? 'pending').toLowerCase() == 'pending')
          .length;
  int get ongoing =>
      tabReports
          .where((r) => (r['status'] ?? '').toLowerCase() == 'ongoing')
          .length;
  int get resolved =>
      tabReports
          .where((r) => (r['status'] ?? '').toLowerCase() == 'resolved')
          .length;
  int get cancelled =>
      tabReports
          .where((r) => (r['status'] ?? '').toLowerCase() == 'cancelled')
          .length;

  Map<String, String> getDateRangeForFilter(String filter) {
    final now = DateTime.now();

    if (filter == 'This Week') {
      // Find the most recent Monday (start of week)
      var startOfWeek = now.subtract(Duration(days: now.weekday - 1));
      // Normalize to start of day (midnight)
      startOfWeek = DateTime(
        startOfWeek.year,
        startOfWeek.month,
        startOfWeek.day,
      );

      // End of week is Sunday (startOfWeek + 6 days)
      final endOfWeek = startOfWeek.add(const Duration(days: 6));

      return {
        'date_from': startOfWeek.toIso8601String().split('T').first,
        'date_to': endOfWeek.toIso8601String().split('T').first,
      };
    } else if (filter == 'This Month') {
      // Start of current month (1st day)
      final startOfMonth = DateTime(now.year, now.month, 1);

      // End of current month (last day)
      // Using month + 1 and day 0 gives us the last day of the current month
      final endOfMonth = DateTime(now.year, now.month + 1, 0);

      return {
        'date_from': startOfMonth.toIso8601String().split('T').first,
        'date_to': endOfMonth.toIso8601String().split('T').first,
      };
    } else if (filter == 'This Year') {
      // Start of current year (January 1st)
      final startOfYear = DateTime(now.year, 1, 1);

      // End of current year (December 31st)
      final endOfYear = DateTime(now.year, 12, 31);

      return {
        'date_from': startOfYear.toIso8601String().split('T').first,
        'date_to': endOfYear.toIso8601String().split('T').first,
      };
    }
    return {};
  }

  @override
  void initState() {
    super.initState();
    fetchReports();
    _fetchBarangays();
  }

  Future<void> _fetchBarangays() async {
    try {
      final response = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/get/get_barangays.php?city=Silang',
        ),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] != null) {
          setState(() {
            availableBarangays =
                (data['data'] as List)
                    .map((item) => item['barangay_name'] as String)
                    .toList()
                  ..sort();
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching barangays: $e');
      setState(() {
        availableBarangays = [];
      });
    }
  }

  Future<void> fetchReports() async {
    setState(() {
      loading = true;
      allReports = []; // Clear current reports while loading
      filteredReports = [];
    });

    try {
      final range = getDateRangeForFilter(timeFilter);
      debugPrint(
        'Fetching reports for date range: ${range['date_from']} to ${range['date_to']}',
      );

      final params = <String, String>{};
      if (range['date_from'] != null) params['date_from'] = range['date_from']!;
      if (range['date_to'] != null) params['date_to'] = range['date_to']!;

      var uri = Uri.http(
        'harvesttogo.is-great.org',
        '/back/report/fetch_reports.php',
        params,
      );
      debugPrint('Fetching reports from: $uri');

      final res = await http.get(uri);
      debugPrint('Response status: ${res.statusCode}');
      debugPrint('Response body: ${res.body}');

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true) {
          setState(() {
            allReports = data['reports'];
            applyFilters();
          });
        } else {
          debugPrint('API returned error: ${data['message']}');
          setState(() => allReports = []);
        }
      } else {
        debugPrint('HTTP error ${res.statusCode}');
        setState(() => allReports = []);
      }
    } catch (e) {
      debugPrint('Error fetching reports: $e');
      setState(() => allReports = []);
    } finally {
      setState(() => loading = false);
    }
  }

  void applyFilters() {
    // Get the current date range from timeFilter
    final dateRange = getDateRangeForFilter(timeFilter);
    final DateTime? rangeStart =
        dateRange['date_from'] != null
            ? DateTime.parse(dateRange['date_from']!)
            : null;
    final DateTime? rangeEnd =
        dateRange['date_to'] != null
            ? DateTime.parse(dateRange['date_to']!).add(Duration(days: 1))
            : null;

    List<dynamic> reports =
        allReports.where((r) {
          // Apply date range filter first
          if (rangeStart != null && rangeEnd != null) {
            final reportDate = DateTime.tryParse(r['created_at'] ?? '');
            if (reportDate == null ||
                reportDate.isBefore(rangeStart) ||
                reportDate.isAfter(rangeEnd)) {
              return false;
            }
          }

          // Tab filter
          if (tab == 'quarantine') {
            if (!(r['type']?.toLowerCase().contains('tree') == true ||
                r['type']?.toLowerCase().contains('farm') == true ||
                r['type']?.toLowerCase().contains('quarantine') == true)) {
              return false;
            }
          } else {
            if (!(r['type']?.toLowerCase().contains('system') == true ||
                r['type']?.toLowerCase().contains('bug') == true ||
                r['type']?.toLowerCase().contains('camera') == true)) {
              return false;
            }
          }
          // Search
          if (searchTerm.isNotEmpty &&
              !(r['report_id'].toString().contains(searchTerm) ||
                  (r['reported_by'] ?? '').toLowerCase().contains(searchTerm) ||
                  (r['type'] ?? '').toLowerCase().contains(searchTerm) ||
                  (r['barangay'] ?? '').toLowerCase().contains(searchTerm) ||
                  (r['description'] ?? '').toLowerCase().contains(
                    searchTerm,
                  ))) {
            return false;
          }
          // Filters - barangay filter now matches partial addresses (case-insensitive)
          if (filters['barangay'] != null && filters['barangay']!.isNotEmpty) {
            final selectedBarangay = filters['barangay']!.toLowerCase();
            final reportBarangay =
                (r['barangay'] ?? '').toString().toLowerCase();
            if (!reportBarangay.contains(selectedBarangay)) return false;
          }
          if (filters['type'] != null &&
              filters['type']!.isNotEmpty &&
              r['type'] != filters['type'])
            return false;
          if (filters['user'] != null &&
              filters['user']!.isNotEmpty &&
              r['reported_by'] != filters['user'])
            return false;
          if (filters['status'] != null &&
              filters['status']!.isNotEmpty &&
              (r['status'] ?? 'pending').toLowerCase() != filters['status'])
            return false;
          if (filters['dateFrom'] != null && filters['dateFrom']!.isNotEmpty) {
            final from = DateTime.tryParse(filters['dateFrom']!);
            final created = DateTime.tryParse(r['created_at'] ?? '');
            if (from != null && created != null && created.isBefore(from))
              return false;
          }
          if (filters['dateTo'] != null && filters['dateTo']!.isNotEmpty) {
            final to = DateTime.tryParse(filters['dateTo']!);
            final created = DateTime.tryParse(r['created_at'] ?? '');
            if (to != null &&
                created != null &&
                created.isAfter(to.add(Duration(days: 1))))
              return false;
          }
          return true;
        }).toList();
    setState(() => filteredReports = reports);
  }

  void showFilterDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        String? barangay = filters['barangay'];
        String? type = filters['type'];
        String? user = filters['user'];
        String? status = filters['status'];
        String? dateFrom = filters['dateFrom'];
        String? dateTo = filters['dateTo'];
        // Use barangays fetched from API
        final barangays = availableBarangays;
        final types =
            allReports
                .map((r) => r['type'])
                .where((t) => t != null)
                .toSet()
                .toList();
        final users =
            allReports
                .map((r) => r['reported_by'])
                .where((u) => u != null)
                .toSet()
                .toList();
        int? tempMonth;
        int? tempYear;
        return AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Report Filters',
                style: TextStyle(
                  color: Color(0xFF347928),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 4),
              Container(height: 2, color: Color(0xFF347928)),
            ],
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.9,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Row 1: Barangay and Type
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonFormField<String>(
                            initialValue: barangay ?? '',
                            items:
                                [
                                  DropdownMenuItem(
                                    value: '',
                                    child: Text(
                                      'All Barangays',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ] +
                                barangays
                                    .map(
                                      (b) => DropdownMenuItem<String>(
                                        value: b,
                                        child: Text(
                                          b,
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (v) => barangay = v,
                            menuMaxHeight: 250,
                            isDense: true,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'Barangay',
                              border: InputBorder.none,
                              labelStyle: TextStyle(
                                color: Color(0xFF347928),
                                fontSize: 12,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonFormField<String>(
                            initialValue: type ?? '',
                            items:
                                [
                                  DropdownMenuItem(
                                    value: '',
                                    child: Text(
                                      'All Types',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ] +
                                types
                                    .map(
                                      (t) => DropdownMenuItem<String>(
                                        value: t as String,
                                        child: Text(
                                          t,
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (v) => type = v,
                            menuMaxHeight: 250,
                            isDense: true,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'Type',
                              border: InputBorder.none,
                              labelStyle: TextStyle(
                                color: Color(0xFF347928),
                                fontSize: 12,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  // Row 2: Reported By and Status
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonFormField<String>(
                            initialValue: user ?? '',
                            items:
                                [
                                  DropdownMenuItem(
                                    value: '',
                                    child: Text(
                                      'All Users',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ] +
                                users
                                    .map(
                                      (u) => DropdownMenuItem<String>(
                                        value: u as String,
                                        child: Text(
                                          u,
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (v) => user = v,
                            menuMaxHeight: 250,
                            isDense: true,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'Reported By',
                              border: InputBorder.none,
                              labelStyle: TextStyle(
                                color: Color(0xFF347928),
                                fontSize: 12,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonFormField<String>(
                            initialValue: status ?? '',
                            items: [
                              DropdownMenuItem(
                                value: '',
                                child: Text(
                                  'All Status',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'pending',
                                child: Text(
                                  'Pending',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'ongoing',
                                child: Text(
                                  'Ongoing',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'resolved',
                                child: Text(
                                  'Resolved',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'cancelled',
                                child: Text(
                                  'Cancelled',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                            onChanged: (v) => status = v,
                            isDense: true,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'Status',
                              border: InputBorder.none,
                              labelStyle: TextStyle(
                                color: Color(0xFF347928),
                                fontSize: 12,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  // Row 3: Month and Year
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonFormField<int>(
                            value: tempMonth,
                            items: [
                              DropdownMenuItem(
                                value: null,
                                child: Text(
                                  'All Months',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                              for (int i = 1; i <= 12; i++)
                                DropdownMenuItem(
                                  value: i,
                                  child: Text(
                                    [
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
                                    ][i],
                                    style: TextStyle(fontSize: 13),
                                  ),
                                ),
                            ],
                            onChanged: (val) => tempMonth = val,
                            decoration: InputDecoration(
                              labelText: 'Month',
                              border: InputBorder.none,
                              labelStyle: TextStyle(
                                color: Color(0xFF347928),
                                fontSize: 12,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonFormField<int>(
                            value: tempYear,
                            items: [
                              DropdownMenuItem(
                                value: null,
                                child: Text(
                                  'Years',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                              for (int y = DateTime.now().year; y >= 2020; y--)
                                DropdownMenuItem(
                                  value: y,
                                  child: Text(
                                    y.toString(),
                                    style: TextStyle(fontSize: 13),
                                  ),
                                ),
                            ],
                            onChanged: (val) => tempYear = val,
                            decoration: InputDecoration(
                              labelText: 'Year',
                              border: InputBorder.none,
                              labelStyle: TextStyle(
                                color: Color(0xFF347928),
                                fontSize: 12,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() {
                  filters = {
                    'barangay': null,
                    'type': null,
                    'user': null,
                    'dateFrom': null,
                    'dateTo': null,
                    'status': null,
                  };
                });
                applyFilters();
                Navigator.pop(context);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.grey[700]),
              child: Text('Clear All'),
            ),
            Container(
              decoration: BoxDecoration(
                color: Color(0xFF347928),
                border: Border.all(color: Color(0xFFFCCD2A), width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextButton(
                onPressed: () {
                  setState(() {
                    filters['barangay'] = (barangay != '') ? barangay : null;
                    filters['type'] = (type != '') ? type : null;
                    filters['user'] = (user != '') ? user : null;
                    filters['status'] = (status != '') ? status : null;
                  });
                  applyFilters();
                  Navigator.pop(context);
                },
                style: TextButton.styleFrom(
                  foregroundColor: Color(0xFFFCCD2A),
                  backgroundColor: Color(0xFF347928),
                  textStyle: TextStyle(fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: Text(
                  'Apply',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFCCD2A),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFFCCD2A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Monitor Reports',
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
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isLargeScreen = constraints.maxWidth > 800;
          return SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(isLargeScreen ? 32 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header section (card)
                  Container(
                    padding: EdgeInsets.all(isLargeScreen ? 24 : 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(color: Colors.black12, blurRadius: 4),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Stats Row (responsive, 2 lines if needed)
                        Column(
                          children: [
                            // Center the stats row
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment
                                      .center, // <-- Center horizontally
                              children: [
                                _statCard(
                                  'Total',
                                  total,
                                  Colors.black87,
                                  isLargeScreen ? 140 : 110,
                                ),
                                SizedBox(width: 8),
                                _statCard(
                                  'Pending',
                                  pending,
                                  Colors.orange,
                                  isLargeScreen ? 140 : 110,
                                ),
                                SizedBox(width: 8),
                                _statCard(
                                  'Ongoing',
                                  ongoing,
                                  Colors.blue,
                                  isLargeScreen ? 140 : 110,
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment
                                      .center, // <-- Center horizontally
                              children: [
                                // Remove the spacer so both cards are centered
                                _statCard(
                                  'Resolved',
                                  resolved,
                                  Colors.green,
                                  isLargeScreen ? 140 : 110,
                                ),
                                SizedBox(width: 8),
                                _statCard(
                                  'Cancelled',
                                  cancelled,
                                  Colors.red,
                                  isLargeScreen ? 140 : 110,
                                ),
                              ],
                            ),
                          ],
                        ),
                        SizedBox(height: 12),
                        // Search and filter row
                        Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.grey[100],
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: Colors.grey[300]!,
                                      ),
                                    ),
                                    child: TextField(
                                      decoration: InputDecoration(
                                        hintText:
                                            'Search report, barangay, or type...',
                                        prefixIcon: Icon(
                                          Icons.search,
                                          color: Color(0xFF347928),
                                        ),
                                        border: InputBorder.none,
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                      ),
                                      onChanged: (val) {
                                        setState(
                                          () => searchTerm = val.toLowerCase(),
                                        );
                                        applyFilters();
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(width: 12),
                                Container(
                                  decoration: BoxDecoration(
                                    color: Color(0xFF347928),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: IconButton(
                                    icon: Icon(
                                      Icons.filter_alt,
                                      color: Colors.white,
                                    ),
                                    onPressed: showFilterDialog,
                                    tooltip: 'Advanced Filters',
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                border: Border.all(color: Color(0xFF347928)),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: timeFilter,
                                  isExpanded: true,
                                  icon: Icon(
                                    Icons.arrow_drop_down,
                                    color: Color(0xFF347928),
                                  ),
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  items:
                                      [
                                        'This Week',
                                        'This Month',
                                        'This Year',
                                      ].map((String value) {
                                        return DropdownMenuItem<String>(
                                          value: value,
                                          child: Text(
                                            value,
                                            style: TextStyle(
                                              color: Color(0xFF347928),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                  onChanged: (String? newValue) {
                                    if (newValue != null) {
                                      setState(() {
                                        timeFilter = newValue;
                                      });
                                      fetchReports();
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        // Active filters display
                        if (filters.values.any(
                          (v) => v != null && v.isNotEmpty,
                        )) ...[
                          SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                if (filters['dateFrom'] != null)
                                  Container(
                                    margin: EdgeInsets.only(right: 8),
                                    child: Chip(
                                      label: Text(
                                        'From: ${filters['dateFrom']}',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      backgroundColor: Color(
                                        0xFF347928,
                                      ).withValues(alpha: 0.1),
                                      deleteIcon: Icon(Icons.close, size: 14),
                                      onDeleted: () {
                                        setState(
                                          () => filters['dateFrom'] = null,
                                        );
                                        applyFilters();
                                      },
                                    ),
                                  ),
                                if (filters['dateTo'] != null)
                                  Container(
                                    margin: EdgeInsets.only(right: 8),
                                    child: Chip(
                                      label: Text(
                                        'To: ${filters['dateTo']}',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      backgroundColor: Color(
                                        0xFF347928,
                                      ).withValues(alpha: 0.1),
                                      deleteIcon: Icon(Icons.close, size: 14),
                                      onDeleted: () {
                                        setState(
                                          () => filters['dateTo'] = null,
                                        );
                                        applyFilters();
                                      },
                                    ),
                                  ),
                                if (filters['user'] != null)
                                  Container(
                                    margin: EdgeInsets.only(right: 8),
                                    child: Chip(
                                      label: Text(
                                        'User: ${filters['user']}',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      backgroundColor: Color(
                                        0xFF347928,
                                      ).withValues(alpha: 0.1),
                                      deleteIcon: Icon(Icons.close, size: 14),
                                      onDeleted: () {
                                        setState(() => filters['user'] = null);
                                        applyFilters();
                                      },
                                    ),
                                  ),
                                if (filters['barangay'] != null)
                                  Container(
                                    margin: EdgeInsets.only(right: 8),
                                    child: Chip(
                                      label: Text(
                                        'Barangay: ${filters['barangay']}',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      backgroundColor: Color(
                                        0xFF347928,
                                      ).withValues(alpha: 0.1),
                                      deleteIcon: Icon(Icons.close, size: 14),
                                      onDeleted: () {
                                        setState(
                                          () => filters['barangay'] = null,
                                        );
                                        applyFilters();
                                      },
                                    ),
                                  ),
                                if (filters['type'] != null)
                                  Container(
                                    margin: EdgeInsets.only(right: 8),
                                    child: Chip(
                                      label: Text(
                                        'Type: ${filters['type']}',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      backgroundColor: Color(
                                        0xFF347928,
                                      ).withValues(alpha: 0.1),
                                      deleteIcon: Icon(Icons.close, size: 14),
                                      onDeleted: () {
                                        setState(() => filters['type'] = null);
                                        applyFilters();
                                      },
                                    ),
                                  ),
                                if (filters['status'] != null)
                                  Container(
                                    margin: EdgeInsets.only(right: 8),
                                    child: Chip(
                                      label: Text(
                                        'Status: ${filters['status']}',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      backgroundColor: Color(
                                        0xFF347928,
                                      ).withValues(alpha: 0.1),
                                      deleteIcon: Icon(Icons.close, size: 14),
                                      onDeleted: () {
                                        setState(
                                          () => filters['status'] = null,
                                        );
                                        applyFilters();
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: isLargeScreen ? 24 : 12),
                  // Tab bar
                  Row(
                    children: [
                      _tabButton('Quarantine Reports', 'quarantine'),
                      SizedBox(width: 8),
                      _tabButton('System Reports', 'system'),
                    ],
                  ),
                  SizedBox(height: isLargeScreen ? 24 : 12),
                  // Table/List section (card)
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(color: Colors.black12, blurRadius: 4),
                      ],
                    ),
                    child:
                        loading
                            ? Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFF347928),
                              ),
                            )
                            : filteredReports.isEmpty
                            ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.inbox,
                                    size: 64,
                                    color: Colors.grey[300],
                                  ),
                                  SizedBox(height: 16),
                                  Text(
                                    'No reports found.',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            )
                            : _buildResponsiveTable(context, isLargeScreen),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _statCard(String label, int value, Color color, double width) {
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          setState(() {
            // Set the filter based on which stat card is tapped
            if (label.toLowerCase() == 'total') {
              filters['status'] = null;
            } else {
              filters['status'] = label.toLowerCase();
            }
          });
          applyFilters();
        },
        child: Card(
          elevation: 2,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$value',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: color,
                  ),
                ),
                SizedBox(height: 2),
                Text(label, style: TextStyle(fontSize: 12, color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabButton(String label, String value) {
    final isActive = tab == value;
    return Expanded(
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isActive ? Color(0xFF347928) : Colors.white,
          foregroundColor: isActive ? Colors.white : Color(0xFF347928),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () {
          setState(() => tab = value);
          applyFilters();
        },
        child: Text(label),
      ),
    );
  }

  Widget _buildResponsiveTable(BuildContext context, bool isLargeScreen) {
    // Always use the mobile card list for consistency across devices
    return ListView.builder(
      shrinkWrap: true,
      physics: NeverScrollableScrollPhysics(),
      itemCount: filteredReports.length,
      itemBuilder: (context, i) {
        final r = filteredReports[i];
        Color borderColor;
        switch ((r['status'] ?? 'pending').toLowerCase()) {
          case 'pending':
            borderColor = Colors.orange;
            break;
          case 'ongoing':
            borderColor = Colors.blue;
            break;
          case 'resolved':
            borderColor = Colors.green;
            break;
          case 'cancelled':
            borderColor = Colors.red;
            break;
          default:
            borderColor = Colors.grey;
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ReportDetailsPage(report: r),
                ),
              );
            },
            child: Container(
              margin: EdgeInsets.symmetric(vertical: 1, horizontal: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border(left: BorderSide(color: borderColor, width: 6)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 3,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: ListTile(
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                title: Text(
                  '#${r['report_id']} - ${r['type'] ?? ''}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF347928),
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.person, size: 16, color: Colors.grey[600]),
                        SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            r['reported_by'] ?? 'Anonymous',
                            style: TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          Icons.location_on,
                          size: 16,
                          color: Colors.grey[600],
                        ),
                        SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            r['barangay'] ?? '',
                            style: TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 15,
                          color: Colors.grey[600],
                        ),
                        SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            formatDateLong(r['created_at']),
                            style: TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        SizedBox(width: 8),
                        _statusBadge(r['status']),
                      ],
                    ),
                    SizedBox(height: 4),
                    if (r['media'] != null && r['media'].isNotEmpty)
                      Row(
                        children: [
                          Text(
                            r['media'][0]['media_type'] == 'image'
                                ? '📷 Image'
                                : '🎥 Video',
                            style: TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                  ],
                ),
                trailing: Icon(
                  Icons.arrow_forward_ios,
                  size: 18,
                  color: Color(0xFF347928),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _statusBadge(String? status) {
    final s = (status ?? 'pending').toLowerCase();
    Color color;
    switch (s) {
      case 'pending':
        color = Colors.orange;
        break;
      case 'ongoing':
        color = Colors.blue;
        break;
      case 'resolved':
        color = Colors.green;
        break;
      case 'cancelled':
        color = Colors.red;
        break;
      default:
        color = Colors.grey;
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        s[0].toUpperCase() + s.substring(1),
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}
