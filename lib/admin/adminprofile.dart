import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../header_section.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
// Import for ImageFilter
import 'package:shared_preferences/shared_preferences.dart';
import '../mysql_auth_service.dart';
import '../login_page.dart';
import '../services/user_service.dart';
import '../users/widgets/edit_field.dart';
import '../users/widgets/barangay_dropdown.dart';

// Admin model class to parse JSON data
class AdminStats {
  final String firstName;
  final String lastName;
  final String email;
  final String barangay;
  final String city;
  final String createdAt;
  final int distributions;
  final int reportsCommitted;
  final int postedTips;

  AdminStats({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.barangay,
    required this.city,
    required this.createdAt,
    required this.distributions,
    required this.reportsCommitted,
    required this.postedTips,
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) {
    return AdminStats(
      firstName: json['firstname'] ?? '',
      lastName: json['lastname'] ?? '',
      email: json['email'] ?? '',
      barangay: json['barangay'] ?? '',
      city: json['city'] ?? '',
      createdAt: json['created'] ?? '',
      distributions: json['distributions'] ?? 0,
      reportsCommitted: json['reports_committed'] ?? 0,
      postedTips: json['posted_tips'] ?? 0,
    );
  }
}

class AdminProfilePage extends StatefulWidget {
  final int userRole;
  final Map<String, dynamic> userData;

  const AdminProfilePage({
    super.key,
    required this.userRole,
    required this.userData,
  });

  @override
  AdminProfilePageState createState() => AdminProfilePageState();
}

class AdminProfilePageState extends State<AdminProfilePage> {
  // Statistics filter variables (same as userprofile)
  String filterType = 'All'; // 'All', 'Monthly', or 'Yearly'
  int selectedMonth = DateTime.now().month;
  int selectedYear = DateTime.now().year;
  final List<String> months = [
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
  late Future<AdminStats> adminStatsFuture;
  AdminStats? cachedStats; // Cache current stats for silent reload
  bool isLoadingStats = false;
  Map<String, dynamic>? userData;
  bool isEditing = false;
  final _formKey = GlobalKey<FormState>();

  // Add controllers for editing
  late TextEditingController firstnameController;
  late TextEditingController lastnameController;
  late TextEditingController emailController;
  // removed birthdayController per request
  late TextEditingController mobileController;
  late TextEditingController passwordController;
  late TextEditingController confirmPasswordController;

  // Add these variables
  String selectedCity = '';
  List<String> availableBarangays = [];
  Map<String, int> barangayIdMap = {}; // Map barangay name to ID

  // Email verification variables
  String? _originalEmail;
  bool _emailVerified = false;

  // Add to your existing controllers
  late TextEditingController barangayController;
  late TextEditingController cityController;
  late TextEditingController provinceController;

  @override
  void initState() {
    super.initState();
    // Initialize controllers
    firstnameController = TextEditingController();
    lastnameController = TextEditingController();
    emailController = TextEditingController();
    // birthday removed
    mobileController = TextEditingController();
    passwordController = TextEditingController();
    confirmPasswordController = TextEditingController();

    // Initialize the new controllers
    barangayController = TextEditingController();
    cityController = TextEditingController();
    provinceController = TextEditingController(
      text: 'Cavite',
    ); // Default province

    // Initialize with basic user data
    userData = {
      'user_id': widget.userData['id'],
      'firstname': widget.userData['firstname'],
      'lastname': widget.userData['lastname'],
      'email': widget.userData['email'],
      'status': widget.userData['status'],
      'role': widget.userData['role'],
      'birthday': '',
      'mobile_number': '',
    };

    // Set initial values and fetch complete data
    _setEditControllers();
    _fetchUserData();
    _fetchBarangays();
    adminStatsFuture = fetchAdminStats();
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
            availableBarangays = [];
            barangayIdMap = {};

            for (var item in data['data']) {
              String barangayName = item['barangay_name'] as String;
              int barangayId = item['id'] as int;
              availableBarangays.add(barangayName);
              barangayIdMap[barangayName] = barangayId;
            }

            availableBarangays.sort();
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh data when dependencies change (e.g., when returning to this page)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          adminStatsFuture = fetchAdminStats();
        });
        _fetchUserData();
      }
    });
  }

  @override
  void dispose() {
    // Dispose controllers
    firstnameController.dispose();
    lastnameController.dispose();
    emailController.dispose();
    // birthday removed
    mobileController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();

    // Add disposal of new controllers
    barangayController.dispose();
    cityController.dispose();
    provinceController.dispose();
    super.dispose();
  }

  void _setEditControllers() {
    firstnameController.text = userData?['firstname'] ?? '';
    lastnameController.text = userData?['lastname'] ?? '';
    emailController.text = userData?['email'] ?? '';
    _originalEmail = userData?['email'] ?? ''; // Store original email
    _emailVerified = false; // Reset email verification
    // birthday removed
    mobileController.text = userData?['mobile_number'] ?? '';
    cityController.text = userData?['city'] ?? 'Silang';
    barangayController.text = userData?['barangay'] ?? '';

    // Initialize city
    selectedCity =
        cityController.text.isNotEmpty ? cityController.text : 'Silang';
    // Barangays will be fetched from API
  }

  // Silent reload - only updates stats without rebuilding entire screen
  Future<void> _reloadStatsOnly() async {
    if (!mounted || isLoadingStats) return;

    setState(() {
      isLoadingStats = true;
    });

    // Apply filter parameters
    String? monthParam;
    String? yearParam;
    if (filterType == 'Monthly') {
      monthParam = selectedMonth.toString();
      yearParam = selectedYear.toString();
    } else if (filterType == 'Yearly') {
      yearParam = selectedYear.toString();
    }

    try {
      // Fetch new stats silently
      final newStats = await fetchAdminStats(
        month: monthParam,
        year: yearParam,
      );
      if (mounted) {
        setState(() {
          cachedStats = newStats;
          isLoadingStats = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoadingStats = false;
        });
      }
    }
  }

  // New method to fetch admin stats for the modern UI with filter support
  Future<AdminStats> fetchAdminStats({String? month, String? year}) async {
    try {
      final userId = widget.userData['id'];
      if (userId == null) throw Exception('User ID not found');

      // Fetch basic user data
      final userResponse = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/get/get_users.php?user_id=$userId',
        ),
        headers: {'Content-Type': 'application/json'},
      );

      if (userResponse.statusCode != 200) {
        throw Exception('Server error: ${userResponse.statusCode}');
      }

      final userData = json.decode(userResponse.body);
      if (userData['success'] != true || userData['user'] == null) {
        throw Exception(userData['message'] ?? 'Failed to load user data');
      }

      // Prepare admin data object
      Map<String, dynamic> adminStatsData = {
        'firstname': userData['user']['firstname'],
        'lastname': userData['user']['lastname'],
        'email': userData['user']['email'],
        'barangay': userData['user']['barangay'] ?? '',
        'city': userData['user']['city'] ?? '',
        'created': userData['user']['created'] ?? '',
        'distributions': 0,
        'reports_committed': 0,
        'posted_tips': 0,
      };

      // Helper function to check if date matches filter
      bool matchesDateFilter(String? dateStr) {
        if (dateStr == null || dateStr.isEmpty) return false;
        if (month == null && year == null) return true; // No filter = all dates

        try {
          DateTime date = DateTime.parse(dateStr);
          if (year != null && date.year.toString() != year) return false;
          if (month != null && date.month.toString() != month) return false;
          return true;
        } catch (e) {
          return false;
        }
      }

      // 1. Fetch ALL reports and count those matching the date filter
      try {
        final reportsResponse = await http.get(
          Uri.parse('https://harvesttogo.is-great.org/back/report/fetch_reports.php'),
        );

        if (reportsResponse.statusCode == 200) {
          final reportsData = json.decode(reportsResponse.body);

          if (reportsData.containsKey('reports') &&
              reportsData['reports'] is List) {
            List<dynamic> allReports = reportsData['reports'];

            // Count ALL reports that match the date filter
            int reportsCount = 0;

            for (var report in allReports) {
              String? createdAt = report['created_at']?.toString();

              if (matchesDateFilter(createdAt)) {
                reportsCount++;
              }
            }

            adminStatsData['reports_committed'] = reportsCount;
          } else {
            adminStatsData['reports_committed'] = 0;
          }
        } else {
          adminStatsData['reports_committed'] = 0;
        }
      } catch (e) {
        debugPrint('❌ Error fetching reports: $e');
        adminStatsData['reports_committed'] = 0;
      }

      // 2. Fetch posted tips count for this specific admin (filter by date)
      try {
        final tipsResponse = await http.get(
          Uri.parse('https://harvesttogo.is-great.org/back/get/get_tips.php'),
        );

        if (tipsResponse.statusCode == 200) {
          final tipsData = json.decode(tipsResponse.body);

          if (tipsData.containsKey('tips') && tipsData['tips'] is List) {
            List<dynamic> allTips = tipsData['tips'];

            // Count tips posted by this specific admin that match date filter
            int tipsByAdmin = 0;

            for (var tip in allTips) {
              if (tip.containsKey('posted_by') &&
                  tip['posted_by'].toString() == userId.toString()) {
                String? createdAt = tip['created_at']?.toString();
                if (matchesDateFilter(createdAt)) {
                  tipsByAdmin++;
                }
              }
            }

            adminStatsData['posted_tips'] = tipsByAdmin;
          }
        }
      } catch (e) {
        debugPrint('Error fetching tips: $e');
      }

      // 3. Fetch distributions count (filter by date AND given_by name through JOIN)
      debugPrint('🔴🔴🔴 STARTING DISTRIBUTION FETCH 🔴🔴🔴');
      try {
        // Build admin full name
        String adminFullName =
            '${adminStatsData['firstname']} ${adminStatsData['lastname']}'
                .trim();

        debugPrint('📄 Admin full name: "$adminFullName"');

        // Build URL with filters - PHP will JOIN with given_by table to match name
        String distUrl =
            'https://harvesttogo.is-great.org/back/get/get_distributions_by_admin.php?admin_name=${Uri.encodeComponent(adminFullName)}';
        if (month != null) distUrl += '&month=$month';
        if (year != null) distUrl += '&year=$year';

        debugPrint('🔍 Fetching distributions for: "$adminFullName"');
        debugPrint('🔗 Full URL: $distUrl');
        debugPrint('📅 Filters: month=$month, year=$year');

        debugPrint('🚀 Making HTTP request...');
        final distResponse = await http.get(Uri.parse(distUrl));

        debugPrint(
          '📦 Distribution API Status Code: ${distResponse.statusCode}',
        );
        debugPrint('📦 Distribution Raw Response Body: ${distResponse.body}');

        if (distResponse.statusCode == 200) {
          try {
            final distData = json.decode(distResponse.body);
            debugPrint('📦 Parsed Distribution Response: $distData');
            debugPrint('📦 Response Type: ${distData.runtimeType}');
            debugPrint(
              '📦 Has success key: ${distData.containsKey('success')}',
            );
            debugPrint('📦 Success value: ${distData['success']}');
            debugPrint(
              '📦 Has distributions key: ${distData.containsKey('distributions')}',
            );

            if (distData['success'] == true &&
                distData.containsKey('distributions')) {
              List<dynamic> allDists = distData['distributions'];
              int distsCount = allDists.length;

              debugPrint('✅✅✅ SUCCESS! Found $distsCount distributions');
              debugPrint('📊 Table used: ${distData['table_used']}');
              debugPrint(
                '📊 Columns available: ${distData['columns_available']}',
              );
              debugPrint(
                '📊 Date column used: ${distData['date_column_used']}',
              );
              debugPrint(
                '📊 Searched for name: ${distData['searched_for_name']}',
              );
              debugPrint(
                '📊 All given_by in DB: ${distData['all_given_by_values_in_db']}',
              );

              if (allDists.isNotEmpty) {
                debugPrint('📋 First distribution: ${allDists[0]}');
                if (allDists.length > 1) {
                  debugPrint('📋 Second distribution: ${allDists[1]}');
                }
              }

              adminStatsData['distributions'] = distsCount;
              debugPrint(
                '👉 SET adminStatsData["distributions"] = $distsCount',
              );
            } else {
              debugPrint(
                '❌❌❌ API returned success=false or no distributions key',
              );
              debugPrint('❌ Error from API: ${distData['error']}');
              debugPrint('❌ All response keys: ${distData.keys.toList()}');
              adminStatsData['distributions'] = 0;
            }
          } catch (jsonError) {
            debugPrint('❌❌❌ JSON Parse Error: $jsonError');
            debugPrint('❌ Raw body was: ${distResponse.body}');
            adminStatsData['distributions'] = 0;
          }
        } else {
          debugPrint('❌❌❌ HTTP Error: ${distResponse.statusCode}');
          debugPrint('❌ Response body: ${distResponse.body}');
          adminStatsData['distributions'] = 0;
        }
      } catch (e, stackTrace) {
        debugPrint('❌❌❌ EXCEPTION in distribution fetch: $e');
        debugPrint('❌ Stack trace: $stackTrace');
        adminStatsData['distributions'] = 0;
      }

      debugPrint(
        '🏁 FINAL adminStatsData["distributions"] = ${adminStatsData['distributions']}',
      );
      debugPrint('🔴🔴🔴 END DISTRIBUTION FETCH 🔴🔴🔴');

      debugPrint('🎯 Creating AdminStats from: $adminStatsData');
      final stats = AdminStats.fromJson(adminStatsData);
      debugPrint('🎯 AdminStats.distributions = ${stats.distributions}');
      return stats;
    } catch (e) {
      debugPrint('Error fetching admin stats: $e');
      rethrow;
    }
  }

  Future<void> _fetchUserData() async {
    try {
      debugPrint('Fetching data for user ID: ${widget.userData['id']}');
      final response = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/get/get_users.php?user_id=${widget.userData['id']}',
        ),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body)['user'];
        debugPrint('Fetched user data: $data'); // Debug print

        setState(() {
          userData = {
            'user_id': data['id'],
            'firstname': data['firstname'] ?? '',
            'lastname': data['lastname'] ?? '',
            'email': data['email'] ?? '',
            'status': data['status'] ?? 0,
            'role': data['role'] ?? 0,
            'birthday': data['birthday'] ?? '',
            'mobile_number': data['mobile_number'] ?? '',
            'barangay': data['barangay'] ?? '',
            'city': data['city'] ?? '',
            'province': data['province'] ?? 'Cavite',
          };

          // Set the controllers with the fetched data
          firstnameController.text = userData!['firstname'];
          lastnameController.text = userData!['lastname'];
          emailController.text = userData!['email'];
          // birthday removed from UI/profile edits
          mobileController.text = userData!['mobile_number'];
          barangayController.text = userData!['barangay'];
          cityController.text = userData!['city'];
          provinceController.text = userData!['province'];

          // Set the selected city
          if (userData!['city'].isNotEmpty) {
            selectedCity = userData!['city'];
          }

          // Refresh admin stats to reflect any updated user data
          adminStatsFuture = fetchAdminStats();
        });
      }
    } catch (e) {
      debugPrint('Error fetching user data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error fetching user data. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Method to check if email already exists in database
  Future<bool> _checkEmailExists(String email) async {
    try {
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/check_email_exists.php'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'email': email}),
      );

      debugPrint('Check email exists response: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['exists'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('Error checking email existence: $e');
      return false;
    }
  }

  // Show email change confirmation dialog
  Future<bool> _showEmailChangeConfirmation(
    String oldEmail,
    String newEmail,
  ) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Confirm Email Change',
                    style: TextStyle(
                      color: Color(0xFF347928),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(height: 2, color: const Color(0xFF347928)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Are you sure you want to change the email from:',
                    style: TextStyle(fontSize: 14, color: Colors.black87),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.email_outlined,
                          color: Colors.grey,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            oldEmail,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'To:',
                    style: TextStyle(fontSize: 14, color: Colors.black87),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F8E8),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFF347928).withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.email,
                          color: Color(0xFF347928),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            newEmail,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF347928),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange[200]!),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.orange,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'A verification code will be sent to the new email address.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF347928),
                    foregroundColor: const Color(0xFFFCCD2A),
                    side: const BorderSide(color: Color(0xFFFCCD2A), width: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Yes, Continue',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  // Method to send verification code via existing PHPMailer system
  // Returns a Map with 'success' bool and 'message' string
  Future<Map<String, dynamic>> _sendEmailVerificationCode(
    String newEmail,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/send_verification.php'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'email': newEmail,
          'is_email_change':
              true, // Indicate this is an email change, not registration
        }),
      );

      debugPrint('Send verification response: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return {
            'success': true,
            'message': data['message'] ?? 'Verification code sent',
          };
        } else {
          // Return the error message from server
          return {
            'success': false,
            'message': data['message'] ?? 'Failed to send verification code',
          };
        }
      }
      return {'success': false, 'message': 'Server error. Please try again.'};
    } catch (e) {
      debugPrint('Error sending verification code: $e');
      return {
        'success': false,
        'message': 'Network error. Please check your connection.',
      };
    }
  }

  // Show email verification dialog and verify with backend
  Future<bool> _showEmailVerificationDialog(String newEmail) async {
    final codeController = TextEditingController();
    String? errorMessage;
    bool isVerifying = false;

    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return StatefulBuilder(
              builder: (context, setState) {
                return AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Verify Email',
                        style: TextStyle(
                          color: Color(0xFF347928),
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(height: 2, color: const Color(0xFF347928)),
                    ],
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'A verification code has been sent to:\n$newEmail',
                        style: const TextStyle(fontSize: 14),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Please enter the 6-digit code:',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: codeController,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        enabled: !isVerifying,
                        decoration: InputDecoration(
                          labelText: 'Verification Code',
                          errorText: errorMessage,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                          ),
                          prefixIcon: const Icon(
                            Icons.pin,
                            color: Color(0xFF347928),
                          ),
                        ),
                      ),
                      if (isVerifying) ...[
                        const SizedBox(height: 16),
                        const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF347928),
                          ),
                        ),
                      ],
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed:
                          isVerifying
                              ? null
                              : () => Navigator.of(context).pop(false),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                    ElevatedButton(
                      onPressed:
                          isVerifying
                              ? null
                              : () async {
                                final code = codeController.text.trim();
                                if (code.isEmpty || code.length != 6) {
                                  setState(() {
                                    errorMessage =
                                        'Please enter a 6-digit code';
                                  });
                                  return;
                                }

                                setState(() {
                                  isVerifying = true;
                                  errorMessage = null;
                                });

                                try {
                                  // Verify code with backend
                                  final response = await http.post(
                                    Uri.parse(
                                      'https://harvesttogo.is-great.org/back/verify_email_code.php',
                                    ),
                                    headers: {
                                      'Content-Type': 'application/json',
                                    },
                                    body: json.encode({
                                      'email': newEmail,
                                      'code': code,
                                      'is_email_change':
                                          true, // Indicate this is an email change verification
                                    }),
                                  );

                                  debugPrint(
                                    'Verify code response: ${response.body}',
                                  );

                                  if (response.statusCode == 200) {
                                    final data = json.decode(response.body);
                                    if (data['status'] == 'success' ||
                                        data['verified'] == true) {
                                      Navigator.of(context).pop(true);
                                      return;
                                    } else {
                                      setState(() {
                                        errorMessage =
                                            data['message'] ??
                                            'Invalid verification code';
                                        isVerifying = false;
                                        codeController.clear();
                                      });
                                    }
                                  } else {
                                    setState(() {
                                      errorMessage =
                                          'Verification failed. Please try again.';
                                      isVerifying = false;
                                    });
                                  }
                                } catch (e) {
                                  debugPrint('Error verifying code: $e');
                                  setState(() {
                                    errorMessage =
                                        'Network error. Please try again.';
                                    isVerifying = false;
                                  });
                                }
                              },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF347928),
                        foregroundColor: const Color(0xFFFCCD2A),
                        side: const BorderSide(
                          color: Color(0xFFFCCD2A),
                          width: 2,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Verify',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ) ??
        false;
  }

  // Update the _updateProfile method first to handle partial updates
  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    // Check if email has changed
    final newEmail = emailController.text.trim();
    final emailChanged = newEmail != _originalEmail;

    // If email changed, verify it first
    if (emailChanged && !_emailVerified) {
      // 1. Check if new email already exists in database
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Checking email availability...'),
            duration: Duration(seconds: 1),
          ),
        );
      }

      final emailExists = await _checkEmailExists(newEmail);

      if (emailExists) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'This email is already registered. Please use a different email.',
              ),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      // 2. Show confirmation dialog
      final confirmed = await _showEmailChangeConfirmation(
        _originalEmail!,
        newEmail,
      );

      if (!confirmed) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Email change cancelled.'),
              backgroundColor: Colors.grey,
            ),
          );
        }
        return;
      }

      // 3. Send verification code
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sending verification code...'),
            duration: Duration(seconds: 2),
          ),
        );
      }

      final result = await _sendEmailVerificationCode(newEmail);

      if (result['success'] != true) {
        // Reset email verification flag on failure
        _emailVerified = false;

        if (mounted) {
          String errorMsg =
              result['message'] ?? 'Failed to send verification code';

          // Check if it's a cooldown/rate limit error
          bool isCooldown =
              errorMsg.toLowerCase().contains('wait') ||
              errorMsg.toLowerCase().contains('minute') ||
              errorMsg.toLowerCase().contains('attempt');

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMsg),
              backgroundColor: isCooldown ? Colors.orange : Colors.red,
              duration: Duration(seconds: isCooldown ? 4 : 3),
            ),
          );
        }
        return;
      }

      // 4. Show verification dialog
      final codeVerified = await _showEmailVerificationDialog(newEmail);

      if (!codeVerified) {
        // Reset flag so they need to verify again next time
        _emailVerified = false;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Email verification cancelled. Changes not saved.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Mark email as verified (temporarily for this save attempt)
      _emailVerified = true;
    }

    // Ask for confirmation first
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Confirm Changes',
                  style: TextStyle(
                    color: Color(0xFF347928),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Container(height: 2, color: const Color(0xFF347928)),
              ],
            ),
            content: const Text(
              'Are you sure you want to save the changes to your profile?',
              style: TextStyle(fontSize: 16),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF347928),
                  foregroundColor: const Color(0xFFFCCD2A),
                  side: const BorderSide(color: Color(0xFFFCCD2A), width: 2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Confirm',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
    );

    if (confirm != true) {
      // Reset email verification flag if user cancels
      _emailVerified = false;
      return;
    }

    // Verify password using the same dialog used in user management
    final isVerified = await _showPasswordVerificationDialog();
    if (!isVerified) {
      // Reset email verification flag if password verification fails
      _emailVerified = false;
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Password verification failed')));
      return;
    }

    try {
      // Get barangay ID from the selected barangay name with robust lookup
      String selectedBarangay = barangayController.text.trim();
      int? barangayId = barangayIdMap[selectedBarangay];

      // If not found, try case-insensitive match
      if (barangayId == null) {
        for (var entry in barangayIdMap.entries) {
          if (entry.key.toLowerCase() == selectedBarangay.toLowerCase()) {
            barangayId = entry.value;
            break;
          }
        }
      }

      // If still not found, try to fetch from API
      if (barangayId == null) {
        debugPrint(
          'Barangay "$selectedBarangay" not found in map. Attempting API lookup...',
        );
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
              for (var item in data['data']) {
                if (item['barangay_name'].toString().toLowerCase() ==
                    selectedBarangay.toLowerCase()) {
                  barangayId = item['id'] as int;
                  debugPrint('Found barangay ID from API: $barangayId');
                  break;
                }
              }
            }
          }
        } catch (e) {
          debugPrint('Error fetching barangay ID: $e');
        }
      }

      if (barangayId == null) {
        // Reset email verification flag on error
        _emailVerified = false;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Barangay "$selectedBarangay" not found. Please select from the list.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      debugPrint(
        'Using barangay ID: $barangayId for barangay: $selectedBarangay',
      );

      // Prepare update data
      final Map<String, dynamic> updateData = {
        'user_id': userData!['user_id'].toString(),
        'firstname': firstnameController.text.trim(),
        'lastname': lastnameController.text.trim(),
        'email': emailController.text.trim(),
        'mobile_number': mobileController.text.trim(),
        'city': cityController.text.trim(),
        'barangay_id': barangayId.toString(),
        'province': 'Cavite',
      };

      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/edit/edit_user.php'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(updateData),
      );

      if (response.statusCode == 200) {
        final result = json.decode(response.body);
        if (result['status'] == 'success') {
          // Clear password fields immediately
          passwordController.clear();
          confirmPasswordController.clear();

          // Reset email verification flag and update original email
          _emailVerified = false;
          _originalEmail = emailController.text.trim();

          // Fully refresh profile data and stats
          await _fetchUserData();
          await _fetchBarangays();

          setState(() {
            adminStatsFuture = fetchAdminStats();
            isEditing = false;
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  result['message'] ?? 'Profile updated successfully',
                ),
                backgroundColor: const Color(0xFF347928),
                duration: const Duration(seconds: 2),
              ),
            );
          }
          return;
        } else {
          throw Exception(result['message'] ?? 'Failed to update profile');
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      // Reset email verification flag on error
      _emailVerified = false;
      debugPrint('Error updating profile: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update profile: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Verify admin password by calling server with form-urlencoded email+password
  Future<bool> _verifyAdminPassword(String password) async {
    try {
      final email =
          MySQLAuthService.userData != null
              ? MySQLAuthService.userData!['email'].toString()
              : (widget.userData['email'] ?? userData?['email'] ?? '')
                  .toString();

      if (email.isEmpty) {
        debugPrint('Error: No admin email available for verification');
        return false;
      }

      debugPrint(
        'adminprofile: sending Cookie header=${MySQLAuthService.sessionCookie}',
      );
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/verify_admin.php'),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          if (MySQLAuthService.sessionCookie != null)
            'Cookie': MySQLAuthService.sessionCookie!,
        },
        body: {'email': email, 'password': password},
      );

      debugPrint('adminprofile: verify response status=${response.statusCode}');
      debugPrint('adminprofile: verify response body=${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if ((data['status'] != null && data['status'] == 'success') ||
            (data['authenticated'] != null && data['authenticated'] == true)) {
          return true;
        }
        debugPrint(
          'Verification failed: ${data['message'] ?? data['debug'] ?? data}',
        );
      }
      return false;
    } catch (e) {
      debugPrint('Verification error: $e');
      return false;
    }
  }

  // Show dialog for password verification (same UX as user management)
  Future<bool> _showPasswordVerificationDialog() async {
    final passwordController = TextEditingController();
    String? errorMessage;

    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            // Get current admin info from MySQLAuthService
            final currentAdminEmail =
                MySQLAuthService.userData?['email']?.toString() ??
                widget.userData['email']?.toString() ??
                userData?['email']?.toString() ??
                'Unknown';
            final currentAdminName =
                MySQLAuthService.userData != null
                    ? '${MySQLAuthService.userData!['firstname'] ?? ''} ${MySQLAuthService.userData!['lastname'] ?? ''}'
                        .trim()
                    : '${widget.userData['firstname'] ?? ''} ${widget.userData['lastname'] ?? ''}'
                        .trim();

            return StatefulBuilder(
              builder: (context, setState) {
                return AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Verify Password',
                        style: TextStyle(
                          color: Color(0xFF347928),
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(height: 2, color: const Color(0xFF347928)),
                    ],
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Show current admin info
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F8E8),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF347928).withOpacity(0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Logged in as:',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              currentAdminName.isNotEmpty
                                  ? currentAdminName
                                  : currentAdminEmail,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF347928),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (currentAdminName.isNotEmpty)
                              Text(
                                currentAdminEmail,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[700],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Please enter your admin password to continue',
                        style: TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: passwordController,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          errorText: errorMessage,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                          ),
                          prefixIcon: const Icon(
                            Icons.lock,
                            color: Color(0xFF347928),
                          ),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        if (passwordController.text.isEmpty) {
                          setState(
                            () => errorMessage = 'Please enter your password',
                          );
                          return;
                        }

                        bool ok = await _verifyAdminPassword(
                          passwordController.text,
                        );
                        if (ok && context.mounted) {
                          Navigator.of(context).pop(true);
                        } else {
                          setState(() {
                            errorMessage = 'Invalid password';
                            passwordController.clear();
                          });
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF347928),
                        foregroundColor: const Color(0xFFFCCD2A),
                        side: const BorderSide(
                          color: Color(0xFFFCCD2A),
                          width: 2,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Verify',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ) ??
        false;
  }

  // Show terms and conditions modal
  void _showTermsAndConditions() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Terms & Conditions',
                  style: TextStyle(
                    color: Color(0xFF347928),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Container(height: 2, color: const Color(0xFF347928)),
              ],
            ),
            content: SingleChildScrollView(
              child: Text(
                '''By proceeding, you voluntarily agree and consent to the following:
1. I authorize this application to collect, store, and process my personal data, including but not limited to my name, email, birthday, contact number, and any data I upload such as fruit images and expense records.
2. I understand that my data will be used solely for legitimate purposes such as system usage, account verification, feature improvement, analytics, and personalized user experience.
3. I am aware that the system may utilize my device's camera and gallery to support image analysis features and that results generated are based on artificial intelligence and may not always be fully accurate.
4. I acknowledge that my data will be securely stored and handled with confidentiality, and will not be shared with third parties without my express consent, unless required by law.
5. I understand that I have the right to access, correct, or request deletion of my data, and to withdraw consent by contacting the system administrator.
6. I am fully aware of my rights under the Data Privacy Act of 2012 and consent freely, without duress or coercion.''',
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF347928),
                  foregroundColor: const Color(0xFFFCCD2A),
                  side: const BorderSide(color: Color(0xFFFCCD2A), width: 2),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
    );
  }

  // Show about Harvest to Go modal
  void _showAboutHarvestToGo() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'About Harvest to Go',
                  style: TextStyle(
                    color: Color(0xFF347928),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Container(height: 2, color: const Color(0xFF347928)),
              ],
            ),
            content: SingleChildScrollView(
              child: Text(
                '''Harvest to Go is a mobile application designed to help farmers manage their harvests efficiently. It provides features for tracking fruit ripeness, quality assessment, expense tracking, and farm management.

The app uses TensorFlow's advanced machine learning algorithms to analyze images of fruits and provide accurate assessments of their ripeness and quality.

Version: Beta 1.0.0
Released: September 2025
Developed by: I-Bugs''',
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF347928),
                  foregroundColor: const Color(0xFFFCCD2A),
                  side: const BorderSide(color: Color(0xFFFCCD2A), width: 2),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
    );
  }

  // Show admin profile detail page
  void _showAdminProfileDetail() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final screenSize = MediaQuery.of(context).size;
        final isTablet = screenSize.width > 600;
        final dialogWidth =
            isTablet ? screenSize.width * 0.6 : screenSize.width * 0.9;
        final maxHeight = screenSize.height * 0.8;

        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            width: dialogWidth,
            constraints: BoxConstraints(
              maxHeight: maxHeight,
              maxWidth: dialogWidth,
            ),
            padding: EdgeInsets.all(isTablet ? 24 : 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: Color(0xFF347928),
                          width: 2.0,
                        ),
                      ),
                    ),
                    padding: EdgeInsets.only(bottom: 8),
                    margin: EdgeInsets.only(bottom: 16),
                    child: Text(
                      'Admin Details',
                      style: TextStyle(
                        fontSize: isTablet ? 24 : 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF347928),
                      ),
                    ),
                  ),
                  SizedBox(height: isTablet ? 20 : 16),
                  if (userData != null) ...[
                    _buildProfileItem(
                      icon: Icons.person,
                      label: 'Name',
                      value:
                          '${userData!['firstname']} ${userData!['lastname']}',
                    ),
                    _buildProfileItem(
                      icon: Icons.email,
                      label: 'Email',
                      value: userData!['email'].toString(),
                    ),
                    Container(
                      margin: EdgeInsets.symmetric(vertical: 8),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 2,
                              child: _buildProfileItem(
                                icon: Icons.security,
                                label: 'Role',
                                value:
                                    userData!['role'] == 1 ? 'Admin' : 'User',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 3,
                              child: _buildProfileItem(
                                icon: Icons.phone,
                                label: 'Mobile Number',
                                value:
                                    userData!['mobile_number']?.isNotEmpty ==
                                            true
                                        ? userData!['mobile_number']
                                        : 'Not set',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _buildProfileItem(
                      icon: Icons.location_on,
                      label: 'Address',
                      value:
                          '${userData!['barangay']?.isNotEmpty == true ? userData!['barangay'] : 'Not set'}, ${userData!['city']?.isNotEmpty == true ? userData!['city'] : 'Not set'}, Cavite',
                    ),
                    SizedBox(height: isTablet ? 24 : 20),
                    // Buttons at bottom
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: Icon(Icons.close, size: isTablet ? 20 : 18),
                            label: Text(
                              'Close',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: isTablet ? 16 : 14,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: BorderSide(color: Colors.red, width: 2),
                              backgroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(
                                vertical: isTablet ? 14 : 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: Icon(
                              Icons.edit,
                              size: isTablet ? 20 : 18,
                              color: Color(0xFFFCCD2A),
                            ),
                            label: Text(
                              'Edit Profile',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: isTablet ? 16 : 14,
                                color: Color(0xFFFCCD2A),
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color(0xFF347928),
                              foregroundColor: Color(0xFFFCCD2A),
                              side: BorderSide(
                                color: Color(0xFFFCCD2A),
                                width: 2,
                              ),
                              padding: EdgeInsets.symmetric(
                                vertical: isTablet ? 14 : 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(context);
                              setState(() {
                                isEditing = true;
                                _setEditControllers();
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _signOut() async {
    // Show confirmation dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Confirm Logout'),
            content: Text('Are you sure you want to log out?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text('Logout'),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        // Call UserService logout which handles the API call and local storage
        await UserService.logout();

        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => LoginPage()),
          );
        }
      } catch (e) {
        debugPrint('Error during logout: $e');
        // Fallback: clear preferences manually and navigate to login
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => LoginPage()),
          );
        }
      }
    }
  }

  // New modern admin UI with FutureBuilder
  Widget _buildModernAdminUI() {
    // Use cached stats if available for silent reload
    if (cachedStats != null) {
      final admin = cachedStats!;
      return _buildAdminContent(admin);
    }

    // First load - use FutureBuilder
    return FutureBuilder<AdminStats>(
      future: adminStatsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF347928)),
          );
        } else if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 60),
                const SizedBox(height: 16),
                Text(
                  'Error: ${snapshot.error}',
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      adminStatsFuture = fetchAdminStats();
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF347928),
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        } else if (snapshot.hasData) {
          // Cache the data on first load
          cachedStats = snapshot.data!;
          final admin = snapshot.data!;
          return _buildAdminContent(admin);
        } else {
          return const Center(child: Text('No admin data found'));
        }
      },
    );
  }

  // Extracted admin content for silent reload
  Widget _buildAdminContent(AdminStats admin) {
    return RefreshIndicator(
      onRefresh: () async {
        await _reloadStatsOnly();
      },
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 90.0, 16.0, 16.0),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile Section
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          // Profile picture
                          const CircleAvatar(
                            radius: 50,
                            backgroundColor: Color(0xFFFCCD2A),
                            child: Icon(
                              Icons.admin_panel_settings,
                              size: 60,
                              color: Color(0xFF347928),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Admin name
                          Text(
                            '${admin.firstName} ${admin.lastName}',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF347928),
                            ),
                          ),

                          const SizedBox(height: 8),

                          // Email
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.email,
                                color: Color(0xFF347928),
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                admin.email,
                                style: const TextStyle(
                                  color: Colors.black87,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          // Location
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.location_on,
                                color: Color(0xFF347928),
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                admin.barangay.isNotEmpty &&
                                        admin.city.isNotEmpty
                                    ? '${admin.barangay}, ${admin.city}'
                                    : 'Location not set',
                                style: const TextStyle(
                                  color: Colors.black87,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Statistics Card
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Admin Statistics',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF347928),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Filter Section (same as userprofile)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF347928).withOpacity(0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF347928).withOpacity(0.2),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Text(
                                      'Filter By:',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 2,
                                      child: DropdownButtonFormField<String>(
                                        value: filterType,
                                        decoration: InputDecoration(
                                          labelText: 'Type',
                                          labelStyle: const TextStyle(
                                            color: Color(0xFF347928),
                                            fontSize: 11,
                                          ),
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFF347928),
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFF347928),
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFF347928),
                                              width: 2,
                                            ),
                                          ),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 10,
                                              ),
                                          isDense: true,
                                        ),
                                        items:
                                            ['All', 'Monthly', 'Yearly'].map((
                                              String value,
                                            ) {
                                              return DropdownMenuItem<String>(
                                                value: value,
                                                child: Text(
                                                  value,
                                                  style: const TextStyle(
                                                    color: Color(0xFF347928),
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                        onChanged: (String? newValue) {
                                          setState(() {
                                            filterType = newValue!;
                                          });
                                          _reloadStatsOnly();
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (filterType == 'Monthly')
                                      Expanded(
                                        flex: 2,
                                        child: DropdownButtonFormField<int>(
                                          value: selectedMonth,
                                          decoration: InputDecoration(
                                            labelText: 'Month',
                                            labelStyle: const TextStyle(
                                              color: Color(0xFF347928),
                                              fontSize: 11,
                                            ),
                                            filled: true,
                                            fillColor: Colors.white,
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              borderSide: const BorderSide(
                                                color: Color(0xFF347928),
                                              ),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              borderSide: const BorderSide(
                                                color: Color(0xFF347928),
                                              ),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              borderSide: const BorderSide(
                                                color: Color(0xFF347928),
                                                width: 2,
                                              ),
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 10,
                                                ),
                                            isDense: true,
                                          ),
                                          items: List.generate(12, (index) {
                                            return DropdownMenuItem<int>(
                                              value: index + 1,
                                              child: Text(
                                                months[index],
                                                style: const TextStyle(
                                                  color: Color(0xFF347928),
                                                  fontSize: 13,
                                                ),
                                              ),
                                            );
                                          }),
                                          onChanged: (int? newValue) {
                                            setState(() {
                                              selectedMonth = newValue!;
                                            });
                                            _reloadStatsOnly();
                                          },
                                        ),
                                      ),
                                    if (filterType == 'Monthly')
                                      const SizedBox(width: 8),
                                    if (filterType != 'All')
                                      Expanded(
                                        flex: 2,
                                        child: DropdownButtonFormField<int>(
                                          value: selectedYear,
                                          decoration: InputDecoration(
                                            labelText: 'Year',
                                            labelStyle: const TextStyle(
                                              color: Color(0xFF347928),
                                              fontSize: 11,
                                            ),
                                            filled: true,
                                            fillColor: Colors.white,
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              borderSide: const BorderSide(
                                                color: Color(0xFF347928),
                                              ),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              borderSide: const BorderSide(
                                                color: Color(0xFF347928),
                                              ),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              borderSide: const BorderSide(
                                                color: Color(0xFF347928),
                                                width: 2,
                                              ),
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 10,
                                                ),
                                            isDense: true,
                                          ),
                                          items: List.generate(10, (index) {
                                            int year =
                                                DateTime.now().year - index;
                                            return DropdownMenuItem<int>(
                                              value: year,
                                              child: Text(
                                                year.toString(),
                                                style: const TextStyle(
                                                  color: Color(0xFF347928),
                                                  fontSize: 13,
                                                ),
                                              ),
                                            );
                                          }),
                                          onChanged: (int? newValue) {
                                            setState(() {
                                              selectedYear = newValue!;
                                            });
                                            _reloadStatsOnly();
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Admin Since
                          _buildAdminStatItem(
                            Icons.schedule,
                            'Admin Since',
                            _formatDate(admin.createdAt),
                          ),

                          const SizedBox(height: 16),

                          // Statistics in a row (3 items)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              Expanded(
                                child: _buildStatItem(
                                  Icons.pan_tool,
                                  'Distributed',
                                  admin.distributions,
                                ),
                              ),
                              Expanded(
                                child: _buildStatItem(
                                  Icons.report,
                                  'Reports\nCommitted',
                                  admin.reportsCommitted,
                                ),
                              ),
                              Expanded(
                                child: _buildStatItem(
                                  Icons.tips_and_updates,
                                  'Posted\nTips',
                                  admin.postedTips,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Settings Section
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16.0,
                              vertical: 8.0,
                            ),
                            child: Text(
                              'Settings',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF347928),
                              ),
                            ),
                          ),

                          // Settings ListView
                          ListView(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              _buildSettingsItem(
                                Icons.person_outline,
                                'View Profile',
                                'See your profile details',
                                () {
                                  // Show profile details dialog instead of going to edit mode
                                  _showAdminProfileDetail();
                                },
                              ),
                              const Divider(height: 1),
                              _buildSettingsItem(
                                Icons.description_outlined,
                                'Terms and Conditions',
                                'Read our terms of service',
                                () {
                                  // Show terms and conditions modal
                                  _showTermsAndConditions();
                                },
                              ),
                              const Divider(height: 1),
                              _buildSettingsItem(
                                Icons.info_outline,
                                'About Harvest to Go',
                                'App information and version',
                                () {
                                  // Show about Harvest to Go modal
                                  _showAboutHarvestToGo();
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Logout Button
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade50,
                        foregroundColor: Colors.red.shade700,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _signOut,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.logout),
                          SizedBox(width: 8),
                          Text(
                            'Logout',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ), // Close Column
              // Loading overlay for silent reload
              if (isLoadingStats)
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withOpacity(0.1),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF347928),
                      ),
                    ),
                  ),
                ),
            ], // Close Stack children
          ), // Close Stack
        ), // Close Padding
      ), // Close SingleChildScrollView
    ); // Close RefreshIndicator
  }

  // Edit form for existing functionality
  Widget _buildEditForm() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16.0, 80.0, 16.0, 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header with underline
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Edit Profile',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF347928),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 200,
                  height: 3,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF347928),
                        Color(0xFF347928).withOpacity(0.3),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // First Row: First Name and Last Name
                  Row(
                    children: [
                      Expanded(
                        child: EditField(
                          controller: firstnameController,
                          label: 'First Name',
                          icon: Icons.person_outline,
                          fieldHeader: 'First Name',
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: EditField(
                          controller: lastnameController,
                          label: 'Last Name',
                          icon: Icons.person_outline,
                          fieldHeader: 'Last Name',
                        ),
                      ),
                    ],
                  ),
                  // Second Row: Email and Mobile Number
                  Row(
                    children: [
                      Expanded(
                        child: EditField(
                          controller: emailController,
                          label: 'Email',
                          icon: Icons.email_outlined,
                          fieldHeader: 'Email',
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Email is required';
                            }
                            if (!value.endsWith('@gmail.com')) {
                              return 'Email must end with @gmail.com';
                            }
                            if (!RegExp(
                              r'^[^@]+@gmail\.com$',
                            ).hasMatch(value)) {
                              return 'Please enter a valid Gmail address';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: EditField(
                          controller: mobileController,
                          label: 'Mobile Number',
                          icon: Icons.phone_outlined,
                          fieldHeader: 'Mobile Number',
                        ),
                      ),
                    ],
                  ),
                  // Third Row: Barangay, City, Municipality, and Province (all in one row)
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: BarangayDropdown(
                          items: availableBarangays,
                          value: barangayController.text,
                          onChanged: (String? newValue) {
                            setState(() {
                              barangayController.text = newValue ?? '';
                            });
                          },
                          label: 'Barangay',
                          icon: Icons.location_on_outlined,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 1,
                        child: EditField(
                          controller: TextEditingController(text: 'Silang'),
                          label: 'City',
                          icon: Icons.location_city_outlined,
                          fieldHeader: 'City',
                          readOnly: true,
                          enabled: false,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 1,
                        child: EditField(
                          controller: provinceController,
                          label: 'Province',
                          icon: Icons.map_outlined,
                          fieldHeader: 'Province',
                          readOnly: true,
                          enabled: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Fourth Row: Password Fields
                  EditField(
                    controller: passwordController,
                    label: 'New Password (optional)',
                    icon: Icons.lock_outline,
                    fieldHeader: 'New Password',
                    isPassword: true,
                    isRequired: false,
                    validator: (value) {
                      if (value != null &&
                          value.isNotEmpty &&
                          value.length < 6) {
                        return 'Password must be at least 6 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  EditField(
                    controller: confirmPasswordController,
                    label: 'Confirm Password',
                    icon: Icons.lock_outline,
                    fieldHeader: 'Confirm Password',
                    isPassword: true,
                    isRequired: false,
                    validator: (value) {
                      if (passwordController.text.isNotEmpty &&
                          value != passwordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  // Buttons at bottom
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.cancel, size: 20),
                          label: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red, width: 2),
                            backgroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              isEditing = false;
                              // Clear password fields when cancelling
                              passwordController.clear();
                              confirmPasswordController.clear();
                              // Reset email verification flag and restore original email
                              _emailVerified = false;
                              if (_originalEmail != null) {
                                emailController.text = _originalEmail!;
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(
                            Icons.save,
                            size: 20,
                            color: Color(0xFFFCCD2A),
                          ),
                          label: const Text(
                            'Save Changes',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFFFCCD2A),
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF347928),
                            foregroundColor: const Color(0xFFFCCD2A),
                            side: const BorderSide(
                              color: Color(0xFFFCCD2A),
                              width: 2,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _updateProfile(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper method to format date
  String _formatDate(String? date) {
    if (date == null || date.isEmpty) return 'Not available';
    try {
      DateTime parsedDate = DateTime.parse(date);
      return DateFormat('MMMM d, yyyy').format(parsedDate);
    } catch (e) {
      return 'Invalid date';
    }
  }

  // Helper widgets for the new UI
  Widget _buildStatItem(IconData icon, String label, int value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F8E8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: const Color(0xFF347928), size: 24),
        ),
        const SizedBox(height: 6),
        Text(
          value.toString(),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Color(0xFF347928),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.black54),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildAdminStatItem(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F8E8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF347928), size: 24),
          const SizedBox(width: 12),
          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF347928),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsItem(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(icon, color: const Color(0xFF347928)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(subtitle),
      trailing: const Icon(
        Icons.arrow_forward_ios,
        size: 16,
        color: Colors.grey,
      ),
      onTap: onTap,
    );
  }

  Widget _buildProfileItem({
    required IconData icon,
    required String label,
    required String value,
    double topMargin = 0,
  }) {
    final screenSize = MediaQuery.of(context).size;
    final isTablet = screenSize.width > 600;
    final fontSize = isTablet ? 16.0 : 14.0;
    final iconSize = isTablet ? 24.0 : 20.0;
    // Calculate padding based on screen width
    final padding = (screenSize.width * 0.015).clamp(8.0, 12.0);
    final verticalSpacing = (screenSize.width * 0.01).clamp(4.0, 8.0);

    return Container(
      margin: EdgeInsets.only(bottom: verticalSpacing, top: topMargin),
      padding: EdgeInsets.symmetric(
        horizontal: padding,
        vertical: verticalSpacing,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFF347928).withOpacity(0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF347928), size: iconSize),
          SizedBox(width: isTablet ? 16 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF347928),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(fontSize: fontSize, color: Colors.black87),
                  softWrap: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.userRole != 1) {
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: const Color(0xFFFFFBE6),
          body: Center(child: Text('Access Denied: Admin privileges required')),
        ),
      );
    }

    // Admin content here
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFBE6),
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(0), // Set the height of the AppBar
          child: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: const Color(0xFF347928),
            centerTitle: true,
            elevation: 0,
          ),
        ),
        body: Stack(
          children: [
            isEditing ? _buildEditForm() : _buildModernAdminUI(),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Stack(
                children: [
                  HeaderSection(title: "Admin Profile"),
                  // Remove the edit and logout buttons from header
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
