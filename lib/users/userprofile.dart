import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../header_section.dart';
import '../mysql_auth_service.dart';
import '../login_page.dart';
import '../services/user_service.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'report.dart';
import 'tutorial.dart';
import 'user_reports.dart';
import 'widgets/barangay_dropdown.dart';
import 'widgets/edit_field.dart';

// User model class to parse JSON data
class UserStats {
  final String firstName;
  final String lastName;
  final String email;
  final String barangay;
  final String city;
  final int expenses;
  final int batch;
  final int farms;
  final int reports;

  UserStats({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.barangay,
    required this.city,
    required this.expenses,
    required this.batch,
    required this.farms,
    required this.reports,
  });

  factory UserStats.fromJson(Map<String, dynamic> json) {
    return UserStats(
      firstName: json['firstname'] ?? '',
      lastName: json['lastname'] ?? '',
      email: json['email'] ?? '',
      barangay: json['barangay'] ?? '',
      city: json['city'] ?? '',
      expenses: json['expenses'] ?? 0,
      batch: json['batch'] ?? 0,
      farms: json['farms'] ?? 0,
      reports: json['reports'] ?? 0,
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  ProfilePageState createState() => ProfilePageState();
}

class ProfilePageState extends State<ProfilePage> {
  UserStats? userStats;
  Map<String, dynamic>? userData;
  bool isEditing = false;
  bool isLoading = true;
  String? errorMsg;
  final _formKey = GlobalKey<FormState>();
  List<String> validationErrors = [];

  // Controllers for editing
  late TextEditingController firstnameController;
  late TextEditingController lastnameController;
  late TextEditingController emailController;
  late TextEditingController mobileController;
  late TextEditingController passwordController;
  late TextEditingController confirmPasswordController;

  // Add after your controller declarations
  String selectedCity = '';
  List<String> availableBarangays = [];
  Map<String, int> barangayIdMap = {}; // Map barangay name to ID
  late TextEditingController barangayController;
  late TextEditingController cityController;
  late TextEditingController provinceController;

  // Data for city and barangay dropdowns

  // Statistics filter variables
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

  @override
  void initState() {
    super.initState();
    firstnameController = TextEditingController();
    lastnameController = TextEditingController();
    emailController = TextEditingController();
    mobileController = TextEditingController();
    passwordController = TextEditingController();
    confirmPasswordController = TextEditingController();
    barangayController = TextEditingController();
    cityController = TextEditingController(text: 'Silang');
    provinceController = TextEditingController(text: 'Cavite');
    _loadProfileAndStats();
    _fetchBarangays();
  }

  Future<void> _loadProfileAndStats() async {
    setState(() {
      isLoading = true;
      errorMsg = null;
    });
    try {
      final userId = MySQLAuthService.userData?["user_id"];
      if (userId == null) throw Exception('User ID not found');

      // Apply filter parameters
      String? monthParam;
      String? yearParam;
      if (filterType == 'Monthly') {
        monthParam = selectedMonth.toString();
        yearParam = selectedYear.toString();
      } else if (filterType == 'Yearly') {
        yearParam = selectedYear.toString();
      }
      // If filterType is 'All', don't pass any date parameters

      final results = await Future.wait([
        fetchUserData(),
        fetchUserStats(month: monthParam, year: yearParam),
      ]);
      // fetchUserData sets userData internally
      final stats = results[1] as UserStats;
      setState(() {
        userStats = stats;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        errorMsg = e.toString();
        isLoading = false;
      });
    }
  }

  // Reload only statistics without reloading the entire profile
  Future<void> _reloadStatsOnly() async {
    try {
      final userId = MySQLAuthService.userData?["user_id"];
      if (userId == null) return;

      // Apply filter parameters
      String? monthParam;
      String? yearParam;
      if (filterType == 'Monthly') {
        monthParam = selectedMonth.toString();
        yearParam = selectedYear.toString();
      } else if (filterType == 'Yearly') {
        yearParam = selectedYear.toString();
      }
      // If filterType is 'All', don't pass any date parameters

      final stats = await fetchUserStats(month: monthParam, year: yearParam);
      setState(() {
        userStats = stats;
      });
    } catch (e) {
      debugPrint('Error reloading stats: $e');
    }
  }

  @override
  void dispose() {
    firstnameController.dispose();
    lastnameController.dispose();
    emailController.dispose();
    mobileController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    barangayController.dispose();
    cityController.dispose();
    provinceController.dispose();
    super.dispose();
  }

  void _setEditControllers() {
    firstnameController.text = userData?['firstname'] ?? '';
    lastnameController.text = userData?['lastname'] ?? '';
    emailController.text = userData?['email'] ?? '';
    mobileController.text = userData?['mobile_number'] ?? '';

    // Set city first
    String userCity = userData?['city'] ?? 'Silang';
    cityController.text = userCity;
    selectedCity = userCity;

    // Available barangays are already fetched from API
    // No need to populate from hardcoded map

    // Set province
    provinceController.text = 'Cavite';

    // Set barangay - always set it, the dropdown widget will handle it
    String userBarangay = userData?['barangay'] ?? '';
    debugPrint('User Barangay from userData: $userBarangay'); // Debug print

    // Always set the user's barangay - the BarangayDropdown widget will handle
    // adding it to the list if it's not there yet
    barangayController.text = userBarangay;

    debugPrint(
      'Setting barangay controller to: ${barangayController.text}',
    ); // Debug print
  }

  // Fetch barangays from API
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
        debugPrint(
          'Barangays API response: ${json.encode(data)}',
        ); // Debug print

        if (data['success'] == true && data['data'] != null) {
          setState(() {
            // Store both names and IDs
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
          debugPrint(
            'Fetched ${availableBarangays.length} barangays',
          ); // Debug print
          debugPrint(
            'Barangay ID Map sample: ${barangayIdMap.entries.take(5).map((e) => '${e.key}:${e.value}').join(', ')}',
          ); // Debug print

          // Refresh controllers if userData exists to ensure barangay is properly set
          if (userData != null && userData!['barangay'] != null) {
            setState(() {
              _setEditControllers();
            });
          }
        } else {
          throw Exception(data['message'] ?? 'Failed to load barangays');
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching barangays: $e');
      // Set empty list on error
      setState(() {
        availableBarangays = [];
      });
    }
  }

  // New method to fetch user stats for the modern UI
  Future<UserStats> fetchUserStats({String? month, String? year}) async {
    try {
      final userId = MySQLAuthService.userData?["user_id"];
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

      // Prepare user data object
      Map<String, dynamic> userStatsData = {
        'firstname': userData['user']['firstname'],
        'lastname': userData['user']['lastname'],
        'email': userData['user']['email'],
        'barangay': userData['user']['barangay'] ?? '',
        'city': userData['user']['city'] ?? '',
        'expenses': 0,
        'batch': 0,
        'farms': 0,
        'reports': 0,
      };

      // 1. Fetch ALL farms count (no date filtering for farms count)
      try {
        String farmsUrl =
            'https://harvesttogo.is-great.org/back/get/get_farm.php?user_id=$userId';
        final farmsResponse = await http.get(Uri.parse(farmsUrl));

        if (farmsResponse.statusCode == 200) {
          final farmsData = json.decode(farmsResponse.body);
          userStatsData['farms'] = farmsData is List ? farmsData.length : 0;
        }
      } catch (e) {
        debugPrint('Error fetching farms: $e');
      }

      // 2. Fetch batches filtered by THEIR OWN creation date
      try {
        String batchUrl =
            'https://harvesttogo.is-great.org/back/get/get_batch.php?user_id=$userId';

        // Add date filter parameters to filter batches by their creation date
        if (month != null && year != null) {
          batchUrl += '&month=$month&year=$year';
        } else if (year != null) {
          batchUrl += '&year=$year';
        }

        final batchResponse = await http.get(Uri.parse(batchUrl));

        if (batchResponse.statusCode == 200) {
          final batchData = json.decode(batchResponse.body);
          if (batchData is Map && batchData['batches'] is List) {
            userStatsData['batch'] = batchData['batches'].length;
          } else {
            userStatsData['batch'] = 0;
          }
        }
      } catch (e) {
        debugPrint('Error fetching batches: $e');
        userStatsData['batch'] = 0;
      }

      // 3. Fetch expenses count from get_expenses.php
      try {
        String expensesUrl =
            'https://harvesttogo.is-great.org/back/get/get_expenses.php?user_id=$userId';
        if (month != null && year != null) {
          expensesUrl += '&month=$month&year=$year';
        } else if (year != null) {
          expensesUrl += '&year=$year';
        }
        final expensesResponse = await http.get(Uri.parse(expensesUrl));

        if (expensesResponse.statusCode == 200) {
          final expensesData = json.decode(expensesResponse.body);
          if (expensesData is Map &&
              expensesData['status'] == 'success' &&
              expensesData['data'] is List) {
            userStatsData['expenses'] = expensesData['data'].length;
          } else if (expensesData is List) {
            userStatsData['expenses'] = expensesData.length;
          } else {
            userStatsData['expenses'] = 0;
          }
        }
      } catch (e) {
        debugPrint('Error fetching expenses: $e');
        userStatsData['expenses'] = 0;
      }

      // 4. Fetch reports count from fetch_reports.php
      try {
        String reportsUrl =
            'https://harvesttogo.is-great.org/back/report/fetch_reports.php';
        if (month != null && year != null) {
          reportsUrl += '?month=$month&year=$year';
        } else if (year != null) {
          reportsUrl += '?year=$year';
        }
        final reportsResponse = await http.get(Uri.parse(reportsUrl));

        if (reportsResponse.statusCode == 200) {
          final reportsData = json.decode(reportsResponse.body);

          // Filter reports by current user if possible
          if (reportsData.containsKey('reports') &&
              reportsData['reports'] is List) {
            List<dynamic> allReports = reportsData['reports'];

            // Count reports submitted by the current user based on user ID
            // This depends on how your PHP API returns the data
            int userReports = 0;

            for (var report in allReports) {
              // Adjust this condition based on your API response structure
              // For example, if there's a field like 'user_id' or 'reported_by_id'
              if (report.containsKey('reported_by') &&
                  report['reported_by'].toString().contains(
                    userData['user']['firstname'],
                  )) {
                userReports++;
              }
            }

            userStatsData['reports'] = userReports;
          }
        }
      } catch (e) {
        debugPrint('Error fetching reports: $e');
      }

      return UserStats.fromJson(userStatsData);
    } catch (e) {
      debugPrint('Error fetching user stats: $e');
      rethrow;
    }
  }

  Future<void> fetchUserData() async {
    try {
      final userId = MySQLAuthService.userData?["user_id"];
      if (userId == null) throw Exception('User ID not found');

      debugPrint('Fetching user data for ID: $userId'); // Debug print

      final response = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/get/get_users.php?user_id=$userId',
        ),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        debugPrint('Received user data: ${json.encode(data)}'); // Debug print
        if (data['success'] == true && data['user'] != null) {
          setState(() {
            userData = {
              'user_id': data['user']['id'],
              'firstname': data['user']['firstname'],
              'lastname': data['user']['lastname'],
              'email': data['user']['email'],
              'mobile_number': data['user']['mobile_number'] ?? '',
              'birthday': data['user']['birthday'] ?? '',
              'barangay': data['user']['barangay'] ?? '',
              'city': data['user']['city'] ?? '',
              'province': 'Cavite',
              'role': data['user']['role'],
              'verification': data['user']['verification'],
              'created': data['user']['created'],
              'last_login': data['user']['last_login'],
              'status': data['user']['status'],
            };
          });
          _setEditControllers(); // Update controllers with new data
        } else {
          throw Exception(data['message'] ?? 'Failed to load user data');
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching user data: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load user data: $e')));
      }
    }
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
                  backgroundColor: const Color(0xFF347928), // Green background
                  foregroundColor: const Color(0xFFFCCD2A), // Yellow text
                  side: const BorderSide(
                    color: Color(0xFFFCCD2A),
                    width: 2,
                  ), // Yellow border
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
                '''Harvest to Go is a mobile application designed to help farmers manage their harvests efficiently. It provides features for tracking fruit ripeness, quality assessment, and farm management.

The app uses advanced machine learning algorithms to analyze images of fruits and provide accurate assessments of their ripeness and quality.

Version: Beta 1.0.0
Released: October 2025
Developed by: PALAYAVR''',
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF347928), // Green background
                  foregroundColor: const Color(0xFFFCCD2A), // Yellow text
                  side: const BorderSide(
                    color: Color(0xFFFCCD2A),
                    width: 2,
                  ), // Yellow border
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

  // Show user profile detail page
  void _showUserProfileDetail() {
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
                  Text(
                    'Profile Details',
                    style: TextStyle(
                      fontSize: isTablet ? 24 : 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF347928),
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
                      value: userData!['email'] ?? 'Not set',
                    ),
                    _buildProfileItem(
                      icon: Icons.phone,
                      label: 'Mobile Number',
                      value: userData!['mobile_number'] ?? 'Not set',
                    ),
                    _buildProfileItem(
                      icon: Icons.location_on,
                      label: 'Address',
                      value:
                          '${userData!['barangay'] ?? ''}, ${userData!['city'] ?? ''}, Cavite',
                    ),
                  ],
                  SizedBox(height: isTablet ? 20 : 16),
                  // Close and Edit buttons at bottom
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                        ),
                        child: const Text(
                          'Close',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          setState(() {
                            isEditing = true;
                            _setEditControllers();
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF347928),
                          foregroundColor: const Color(0xFFFCCD2A),
                          side: const BorderSide(
                            color: Color(0xFFFCCD2A),
                            width: 2,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Edit',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _updateProfile() async {
    // Clear previous errors
    setState(() {
      validationErrors.clear();
    });

    // Validate and collect errors
    if (!_formKey.currentState!.validate()) {
      // Collect all validation errors
      List<String> errors = [];

      // Check first name
      if (firstnameController.text.isEmpty) {
        errors.add('First name is required');
      } else if (firstnameController.text
              .replaceAll(RegExp(r'[^a-zA-Z]'), '')
              .length >
          15) {
        errors.add('First name cannot exceed 15 characters');
      } else if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(firstnameController.text)) {
        errors.add('First name can only contain letters');
      }

      // Check last name
      if (lastnameController.text.isEmpty) {
        errors.add('Last name is required');
      } else if (lastnameController.text
              .replaceAll(RegExp(r'[^a-zA-Z]'), '')
              .length >
          15) {
        errors.add('Last name cannot exceed 15 characters');
      } else if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(lastnameController.text)) {
        errors.add('Last name can only contain letters');
      }

      // Check mobile number
      String mobile = mobileController.text.replaceAll(RegExp(r'\D'), '');
      if (mobile.isEmpty) {
        errors.add('Mobile number is required');
      } else if (mobile.length != 11) {
        errors.add('Mobile number must be exactly 11 digits');
      } else if (!mobile.startsWith('09')) {
        errors.add('Mobile number must start with 09');
      }

      // Check barangay
      if (barangayController.text.isEmpty) {
        errors.add('Please select a barangay');
      }

      // Check passwords
      if (passwordController.text.isNotEmpty) {
        if (passwordController.text.length < 6) {
          errors.add('Password must be at least 6 characters');
        }
        if (confirmPasswordController.text != passwordController.text) {
          errors.add('Passwords do not match');
        }
      }

      setState(() {
        validationErrors = errors;
      });
      return;
    }

    // Show confirmation dialog
    final confirm =
        await showDialog<bool>(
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
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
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
                      'Confirm',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
        ) ??
        false;

    if (!confirm) return; // Return if not confirmed

    // Verify password before proceeding
    final isPasswordVerified = await _showPasswordVerificationDialog();
    if (!isPasswordVerified) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Incorrect password. Changes not saved.'),
          ),
        );
      }
      return;
    }

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('https://harvesttogo.is-great.org/back/edit/update_profile.php'),
      );

      // Get barangay ID from the selected barangay name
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
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Barangay "$selectedBarangay" not found. Please select from the list.',
              ),
            ),
          );
        }
        return;
      }

      debugPrint(
        'Using barangay ID: $barangayId for barangay: $selectedBarangay',
      );

      // Add form fields
      request.fields.addAll({
        'user_id': userData!['user_id'].toString(),
        'firstname': firstnameController.text,
        'lastname': lastnameController.text,
        'email': emailController.text,
        'mobile_number': mobileController.text,
        'barangay_id': barangayId.toString(),
        'city': cityController.text,
        'province': 'Cavite',
      });

      // Add password only if it's changed
      if (passwordController.text.isNotEmpty) {
        request.fields['password'] = passwordController.text;
      }

      final response = await http.Response.fromStream(await request.send());

      if (response.statusCode == 200) {
        final result = json.decode(response.body);
        if (result['status'] == 'success') {
          // Clear password fields immediately
          passwordController.clear();
          confirmPasswordController.clear();

          // Fully refresh profile data, stats, and barangays
          await _loadProfileAndStats();
          await _fetchBarangays();

          // Update controllers with fresh data
          if (userData != null) {
            _setEditControllers();
          }

          setState(() {
            isEditing = false;
            validationErrors.clear();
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
        } else {
          throw Exception(result['message']);
        }
      } else {
        throw Exception('Failed to update profile: ${response.statusCode}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error updating profile: $e')));
      }
    }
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
        // Still navigate to login even if logout API fails
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => LoginPage()),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFBE6),
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(0),
          child: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: const Color(0xFF347928),
            centerTitle: true,
            elevation: 0,
          ),
        ),
        body: RefreshIndicator(
          color: const Color(0xFF347928),
          onRefresh: () async {
            // Refresh all profile data
            await _loadProfileAndStats();
            await _fetchBarangays();
            if (userData != null) {
              setState(() {
                _setEditControllers();
              });
            }
          },
          child: Stack(
            children: [
              if (isLoading)
                const Center(
                  child: CircularProgressIndicator(color: Color(0xFF347928)),
                ),
              if (!isLoading && errorMsg != null)
                SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height - 200,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 60,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Error: $errorMsg',
                            style: const TextStyle(color: Colors.red),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _loadProfileAndStats,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF347928),
                            ),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (!isLoading && errorMsg == null)
                isEditing ? _buildEditForm() : _buildModernProfileUI(),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Stack(
                  children: [
                    HeaderSection(title: "Profile"),
                    Positioned(right: 0, top: 2, child: Row(children: [])),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // New modern profile UI with FutureBuilder
  Widget _buildModernProfileUI() {
    if (userStats == null || userData == null) {
      return const Center(child: Text('No user data found'));
    }
    final user = userStats!;
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16.0, 130.0, 16.0, 16.0),
        child: Column(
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
                    const CircleAvatar(
                      radius: 50,
                      backgroundColor: Color(0xFFFCCD2A),
                      child: Icon(
                        Icons.person,
                        size: 60,
                        color: Color(0xFF347928),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${user.firstName} ${user.lastName}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF347928),
                      ),
                    ),
                    const SizedBox(height: 8),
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
                          user.email,
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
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
                          user.barangay.isNotEmpty && user.city.isNotEmpty
                              ? '${user.barangay}, ${user.city}'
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
            // Statistics Card with Filter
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
                      'Your Statistics',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF347928),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Filter Section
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
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: const BorderSide(
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: const BorderSide(
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: const BorderSide(
                                        color: Color(0xFF347928),
                                        width: 2,
                                      ),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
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
                                    // Auto-reload only stats when filter type changes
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
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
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
                                      // Auto-reload only stats when month changes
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
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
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
                                      int year = DateTime.now().year - index;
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
                                      // Auto-reload only stats when year changes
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatItem(Icons.agriculture, 'Farms', user.farms),
                        _buildStatItem(Icons.inventory_2, 'Batch', user.batch),
                        _buildStatItem(
                          Icons.attach_money,
                          'Expenses',
                          user.expenses,
                        ),
                        _buildStatItem(
                          Icons.description,
                          'Reports',
                          user.reports,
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
                    ListView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _buildSettingsItem(
                          Icons.person_outline,
                          'View Profile',
                          'See your profile details',
                          () {
                            _showUserProfileDetail();
                          },
                        ),
                        const Divider(height: 1),
                        _buildSettingsItem(
                          Icons.report_problem,
                          'Submit Report',
                          'Report issues or provide feedback',
                          () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const ReportPage(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1),
                        _buildSettingsItem(
                          Icons.checklist,
                          'Active Reports',
                          'View your active reports',
                          () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (context) => UserReportsPage(
                                      firstName: userStats?.firstName,
                                    ),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1),
                        _buildSettingsItem(
                          Icons.school,
                          'Tutorial',
                          'View app tutorials and guides',
                          () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const TutorialPage(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1),
                        _buildSettingsItem(
                          Icons.description_outlined,
                          'Terms and Conditions',
                          'Read our terms of service',
                          () {
                            _showTermsAndConditions();
                          },
                        ),
                        const Divider(height: 1),
                        _buildSettingsItem(
                          Icons.info_outline,
                          'About Harvest to Go',
                          'App information and version',
                          () {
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
                    color: Colors.black.withAlpha(25),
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
        ),
      ),
    );
  }

  // Edit form for existing functionality
  Widget _buildEditForm() {
    // Barangays are already fetched from API in initState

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
                  width: 200, // Made underline longer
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

            // Form Fields
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // First Row: First Name and Last Name
                  Row(
                    children: [
                      Expanded(
                        child: _buildEditField(
                          controller: firstnameController,
                          label: 'First Name',
                          icon: Icons.person_outline,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'First name is required';
                            }
                            if (value.length > 15) {
                              return 'First name cannot exceed 15 characters';
                            }
                            if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value)) {
                              return 'First name can only contain letters';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildEditField(
                          controller: lastnameController,
                          label: 'Last Name',
                          icon: Icons.person_outline,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Last name is required';
                            }
                            if (value.length > 15) {
                              return 'Last name cannot exceed 15 characters';
                            }
                            if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value)) {
                              return 'Last name can only contain letters';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Second Row: Email and Mobile Number
                  Row(
                    children: [
                      Expanded(
                        child: _buildEditField(
                          controller: emailController,
                          label: 'Email',
                          icon: Icons.email_outlined,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Email is required';
                            }
                            if (!value.contains('@')) {
                              return 'Invalid email format';
                            }
                            return null;
                          },
                          readOnly: true,
                          enabled: false,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildEditField(
                          controller: mobileController,
                          label: 'Mobile Number',
                          icon: Icons.phone_outlined,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Mobile number is required';
                            }
                            if (value.length != 11) {
                              return 'Mobile number must be 11 digits';
                            }
                            if (!value.startsWith('09')) {
                              return 'Mobile number must start with 09';
                            }
                            if (!RegExp(r'^[0-9]+$').hasMatch(value)) {
                              return 'Mobile number can only contain digits';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Third Row: Barangay
                  BarangayDropdown(
                    value: barangayController.text,
                    items: availableBarangays,
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        setState(() {
                          barangayController.text = newValue;
                        });
                      }
                    },
                    label: 'Barangay',
                    icon: Icons.location_on_outlined,
                    validator:
                        (value) =>
                            value == null || value.isEmpty
                                ? 'Please select a barangay'
                                : null,
                  ),
                  const SizedBox(height: 16),

                  // Fourth Row: Municipality and Province
                  Row(
                    children: [
                      // Municipality Field (Read-only)
                      Expanded(
                        child: EditField(
                          controller: TextEditingController(text: 'Silang'),
                          label: 'Municipality',
                          fieldHeader: 'Municipality',
                          icon: Icons.location_city,
                          readOnly: true,
                          enabled: false,
                        ),
                      ),
                      const SizedBox(width: 16),

                      // Province Field
                      Expanded(
                        child: _buildEditField(
                          controller: provinceController,
                          label: 'Province',
                          icon: Icons.map_outlined,
                          readOnly: true,
                          enabled: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Fourth Row: Password Fields
                  _buildEditField(
                    controller: passwordController,
                    label: 'New Password',
                    icon: Icons.lock_outline,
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

                  _buildEditField(
                    controller: confirmPasswordController,
                    label: 'Confirm Password',
                    icon: Icons.lock_outline,
                    isPassword: true,
                    isRequired: false,
                    validator: (value) {
                      if (passwordController.text.isNotEmpty) {
                        if (value != passwordController.text) {
                          return 'Passwords do not match';
                        }
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Consolidated error display
                  if (validationErrors.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.red.shade300,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                color: Colors.red,
                                size: 20,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Please fix the following errors:',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...validationErrors.map(
                            (error) => Padding(
                              padding: const EdgeInsets.only(
                                left: 28,
                                bottom: 4,
                              ),
                              child: Text(
                                '• $error',
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Save and Cancel Buttons at the bottom
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.cancel, size: 20),
                          label: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            backgroundColor: Colors.white,
                          ),
                          onPressed: () {
                            setState(() {
                              isEditing = false;
                              // Clear password fields when cancelling
                              passwordController.clear();
                              confirmPasswordController.clear();
                              // Clear validation errors
                              validationErrors.clear();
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 3,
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

  Widget _buildProfileItem({
    required IconData icon,
    required String label,
    required String value,
    double topMargin = 0,
  }) {
    final screenSize = MediaQuery.of(context).size;
    final isTablet = screenSize.width > 600;
    final fontSize = isTablet ? 16.0 : 15.0;
    final iconSize = isTablet ? 26.0 : 24.0;
    final padding = isTablet ? 14.0 : 10.0;

    return Container(
      margin: EdgeInsets.only(bottom: isTablet ? 12 : 10, top: topMargin),
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFF347928).withOpacity(0.15),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.3),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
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

  // Password verification dialog
  Future<bool> _showPasswordVerificationDialog() async {
    final passwordController = TextEditingController();
    String? errorMessage;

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
                    children: [
                      const Text(
                        'Please enter your password to confirm changes',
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
                        // Verify password using MySQLAuthService
                        try {
                          final email = MySQLAuthService.userData?['email'];
                          if (email == null) {
                            throw Exception('User email not found');
                          }

                          final response = await http.post(
                            Uri.parse(
                              'https://harvesttogo.is-great.org/back/verify_user.php',
                            ),
                            headers: {
                              'Content-Type':
                                  'application/x-www-form-urlencoded',
                            },
                            body: {
                              'user_id':
                                  MySQLAuthService.userData?['user_id']
                                      .toString(),
                              'password': passwordController.text,
                            },
                          );

                          debugPrint('Response status: ${response.statusCode}');
                          debugPrint('Response body: ${response.body}');

                          if (response.statusCode == 200) {
                            final data = json.decode(response.body);
                            if (data['status'] == 'success') {
                              Navigator.of(context).pop(true);
                              return;
                            }
                          }
                          // If we get here, verification failed
                          setState(() {
                            errorMessage = 'Incorrect password';
                          });
                        } catch (e) {
                          setState(() {
                            errorMessage = 'Verification failed: $e';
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

  Widget _buildEditField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isPassword = false,
    bool readOnly = false,
    bool isRequired = true,
    VoidCallback? onTap,
    String? Function(String?)? validator,
    bool enabled = true,
  }) {
    return EditField(
      controller: controller,
      label: label,
      icon: icon,
      fieldHeader: label,
      isPassword: isPassword,
      readOnly: readOnly,
      isRequired: isRequired,
      onTap: onTap,
      validator: validator,
      enabled: enabled,
    );
  }

  // Helper widgets for the new UI
  Widget _buildStatItem(IconData icon, String label, int value) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F8E8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: const Color(0xFF347928), size: 28),
        ),
        const SizedBox(height: 8),
        Text(
          value.toString(),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF347928),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 14, color: Colors.black54),
        ),
      ],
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
}
