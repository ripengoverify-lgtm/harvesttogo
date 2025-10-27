import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'report_details.dart';
import 'user_distri.dart';
import '../mysql_auth_service.dart';

// Custom TextInputFormatter for names (letters and spaces only)
class NameInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // If values haven't changed, return newValue as-is (initialization case)
    if (oldValue.text == newValue.text) {
      return newValue;
    }

    // Only allow letters and spaces
    final filteredText = newValue.text.replaceAll(RegExp(r'[^a-zA-Z\s]'), '');
    return TextEditingValue(
      text: filteredText,
      selection: TextSelection.collapsed(offset: filteredText.length),
    );
  }
}

// Custom TextInputFormatter for phone (09 prefix, digits only, spaces allowed but not counted)
class PhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // If values haven't changed, return newValue as-is (initialization case)
    if (oldValue.text == newValue.text) {
      return newValue;
    }

    // Remove all non-digit characters
    String digitsOnly = newValue.text.replaceAll(RegExp(r'[^\d]'), '');

    // Only modify if user is actively typing (newValue differs from oldValue)
    // and the number doesn't already start with 09
    if (digitsOnly.isNotEmpty && !digitsOnly.startsWith('09')) {
      // Only auto-add 09 if this is new input (length increased)
      if (newValue.text.length > oldValue.text.length) {
        if (digitsOnly.startsWith('9')) {
          digitsOnly = '0' + digitsOnly;
        } else if (!digitsOnly.startsWith('0')) {
          digitsOnly = '09' + digitsOnly;
        }
      }
    }

    // Limit to 11 digits
    if (digitsOnly.length > 11) {
      digitsOnly = digitsOnly.substring(0, 11);
    }

    return TextEditingValue(
      text: digitsOnly,
      selection: TextSelection.collapsed(offset: digitsOnly.length),
    );
  }
}

// Define the FetchUserData class directly here since we can't access the original
class FetchUserData {
  Future<List<Map<String, dynamic>>> fetchUserReports(int userId) async {
    try {
      debugPrint('Fetching reports for user ID: $userId');
      final response = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/report/fetch_reports.php?user_id=$userId',
        ),
      );

      debugPrint('Reports API Response Status: ${response.statusCode}');
      debugPrint('Reports API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final reportsList = List<Map<String, dynamic>>.from(
          data['reports'] ?? [],
        );
        debugPrint('Fetched ${reportsList.length} reports for user $userId');
        return reportsList;
      }
      debugPrint('Failed to fetch reports: Status ${response.statusCode}');
      return [];
    } catch (e) {
      debugPrint('Error fetching user reports: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchDistributions() async {
    try {
      final response = await http.get(
        Uri.parse('https://harvesttogo.is-great.org/back/get/get_distributions.php'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return List<Map<String, dynamic>>.from(data['distributions'] ?? []);
      }
      return [];
    } catch (e) {
      debugPrint('Error fetching distributions: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchAllReports() async {
    try {
      final response = await http.get(
        Uri.parse('https://harvesttogo.is-great.org/back/report/fetch_reports.php'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return List<Map<String, dynamic>>.from(data['reports'] ?? []);
      }
      return [];
    } catch (e) {
      debugPrint('Error fetching all reports: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchUserDistributions(int userId) async {
    try {
      debugPrint('Fetching distributions for user ID: $userId');
      final response = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/get/get_distributions.php?user_id=$userId',
        ),
      );

      debugPrint('Distributions API Response Status: ${response.statusCode}');
      debugPrint('Distributions API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final distList = List<Map<String, dynamic>>.from(
          data['distributions'] ?? [],
        );
        debugPrint('Fetched ${distList.length} distributions for user $userId');
        return distList;
      }
      debugPrint(
        'Failed to fetch distributions: Status ${response.statusCode}',
      );
      return [];
    } catch (e) {
      debugPrint('Error fetching user distributions: $e');
      return [];
    }
  }
}

class UserDetailsDialog extends StatefulWidget {
  final Map<String, dynamic> user;
  final bool showDelete;

  const UserDetailsDialog({
    Key? key,
    required this.user,
    this.showDelete = true,
  }) : super(key: key);

  @override
  State<UserDetailsDialog> createState() => _UserDetailsDialogState();
}

class _UserDetailsDialogState extends State<UserDetailsDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> reports = [];
  List<Map<String, dynamic>> distributions = [];
  bool isLoading = false;
  bool isEditing = false;
  bool isUpdating = false;
  bool isDeleting = false;

  // Barangays fetched from API
  List<String> barangays = [];
  Map<String, int> barangayIdMap = {}; // Map barangay name to ID

  // Form controllers - initialize with empty controllers to avoid null issues
  TextEditingController firstnameController = TextEditingController();
  TextEditingController lastnameController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController phoneController = TextEditingController();
  TextEditingController barangayController = TextEditingController();
  String selectedRole = 'User';
  String selectedStatus = 'Pending';
  String created = 'N/A';
  String lastLogin = 'N/A';

  // Debounce timer for real-time saving
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadUserDetails();
    _fetchUserReports();
    _fetchUserDistributions();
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
            barangays = [];
            barangayIdMap = {};

            for (var item in data['data']) {
              String barangayName = item['barangay_name'] as String;
              int barangayId = item['id'] as int;
              barangays.add(barangayName);
              barangayIdMap[barangayName] = barangayId;
            }

            barangays.sort();
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching barangays: $e');
      setState(() {
        barangays = [];
      });
    }
  }

  void _loadUserDetails() {
    try {
      firstnameController.text =
          widget.user['firstname'] ?? widget.user['first_name'] ?? '';
      lastnameController.text =
          widget.user['lastname'] ?? widget.user['last_name'] ?? '';
      emailController.text = widget.user['email'] ?? '';
      phoneController.text =
          widget.user['mobile_number']?.toString() ??
          widget.user['phone']?.toString() ??
          '';
      barangayController.text = widget.user['barangay'] ?? '';

      final role = widget.user['role']?.toString() ?? '2';
      selectedRole = role == '1' ? 'Admin' : 'User';

      // Get status from user data - handle both old numeric and new enum values
      final status = widget.user['status']?.toString() ?? 'pending';

      debugPrint(
        '📥 Loading user details - Raw status from widget.user: "$status"',
      );
      debugPrint('📥 Full user data: ${widget.user}');

      // Map database values to display values
      if (status.toLowerCase() == 'verified' || status == '1') {
        selectedStatus = 'Verified';
      } else {
        selectedStatus = 'Pending'; // Default to Pending for any other value
      }

      debugPrint('📥 Mapped status - Display: $selectedStatus');

      // Format dates
      created = _formatDateTime(
        widget.user['created_at'] ?? widget.user['date_registered'] ?? '',
      );
      lastLogin = _formatDateTime(widget.user['last_login'] ?? '');
    } catch (e) {
      debugPrint('Error loading user details: $e');
    }
  }

  // Helper to check if controllers are initialized properly
  bool _controllersInitialized() {
    return true; // Controllers are always initialized, just return true
  }

  String _formatDateTime(dynamic dateTime) {
    if (dateTime == null || dateTime.toString().isEmpty) return 'N/A';
    try {
      if (dateTime is String) {
        final parsedDate = DateTime.parse(dateTime);

        // Check if time is meaningful (not midnight 00:00:00)
        final hasTime =
            parsedDate.hour != 0 ||
            parsedDate.minute != 0 ||
            parsedDate.second != 0;

        final formattedDate =
            _getMonthName(parsedDate.month) +
            ' ${parsedDate.day}, ${parsedDate.year}';

        if (hasTime) {
          return '$formattedDate ${_formatTime(parsedDate)}';
        } else {
          // Only show date if time is 00:00:00 (likely date-only field)
          return formattedDate;
        }
      }
      return 'N/A';
    } catch (e) {
      return dateTime.toString();
    }
  }

  String _formatTime(DateTime dateTime) {
    final hour =
        dateTime.hour > 12
            ? dateTime.hour - 12
            : dateTime.hour == 0
            ? 12
            : dateTime.hour;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final amPm = dateTime.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $amPm';
  }

  String _getMonthName(int month) {
    const months = [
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
    return months[month - 1];
  }

  String _formatDateOnly(dynamic dateTime) {
    if (dateTime == null || dateTime.toString().isEmpty) return 'N/A';
    try {
      if (dateTime is String) {
        final parsedDate = DateTime.parse(dateTime);
        return '${_getMonthName(parsedDate.month)} ${parsedDate.day}, ${parsedDate.year}';
      }
      return 'N/A';
    } catch (e) {
      return dateTime.toString();
    }
  }

  String _formatDistributionDate(Map<String, dynamic> distribution) {
    // Try multiple possible date field names
    final dateValue =
        distribution['date_received'] ??
        distribution['date_given'] ??
        distribution['date'] ??
        distribution['created_at'] ??
        distribution['distribution_date'];

    if (dateValue == null) {
      debugPrint('Distribution date fields: ${distribution.keys.toList()}');
      return 'N/A';
    }

    // Use date-only format for distributions (no time needed)
    return _formatDateOnly(dateValue);
  }

  Future<void> _fetchUserReports() async {
    if (mounted) setState(() => isLoading = true);

    try {
      final userId =
          int.tryParse(
            widget.user['user_id']?.toString() ??
                widget.user['id']?.toString() ??
                '0',
          ) ??
          0;
      final fetchedReports = await FetchUserData().fetchUserReports(userId);

      if (mounted)
        setState(() {
          reports = fetchedReports;
          isLoading = false;
        });
    } catch (e) {
      debugPrint('Error loading reports: $e');
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _fetchUserDistributions() async {
    if (mounted) setState(() => isLoading = true);

    try {
      final userId =
          int.tryParse(
            widget.user['user_id']?.toString() ??
                widget.user['id']?.toString() ??
                '0',
          ) ??
          0;
      final fetchedDistributions = await FetchUserData().fetchUserDistributions(
        userId,
      );

      // Debug: Log the first distribution to see available fields
      if (fetchedDistributions.isNotEmpty) {
        debugPrint(
          'Sample distribution fields: ${fetchedDistributions.first.keys.toList()}',
        );
        debugPrint('Sample distribution data: ${fetchedDistributions.first}');
      }

      if (mounted)
        setState(() {
          distributions = fetchedDistributions;
          isLoading = false;
        });
    } catch (e) {
      debugPrint('Error loading distributions: $e');
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _confirmDeleteUser() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: const Text('Confirm Deletion'),
          content: const Text(
            'Are you sure you want to delete this user? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            if (widget.showDelete)
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _deleteUser();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.red,
                  side: BorderSide(color: Colors.red, width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Delete',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _deleteUser() async {
    if (mounted) setState(() => isDeleting = true);

    try {
      final userId =
          widget.user['user_id']?.toString() ??
          widget.user['id']?.toString() ??
          '';
      debugPrint('Deleting user ID: $userId');

      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/delete/delete_user.php'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {'user_id': userId},
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        if (result['status'] == 'success') {
          // Show success toast
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.white),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        result['message'] ?? 'User deleted successfully',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                backgroundColor: Color(0xFF347928), // Green
                duration: Duration(seconds: 3),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          // Close dialog and return success
          Navigator.pop(context, {'deleted': true, 'user_id': userId});
        } else {
          if (mounted) {
            setState(() => isDeleting = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.white),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Failed to delete user: ${result['message']}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                backgroundColor: Colors.red,
                duration: Duration(seconds: 4),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      } else {
        if (mounted) {
          setState(() => isDeleting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.white),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Server error: HTTP ${response.statusCode}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 4),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error deleting user: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error_outline, color: Colors.white),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Network error: $e',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
          ),
        );
        setState(() => isDeleting = false);
      }
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _tabController.dispose();
    firstnameController.dispose();
    lastnameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    barangayController.dispose();
    super.dispose();
  }

  Widget _buildUserDetails() {
    if (!_controllersInitialized()) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFFCCD2A)),
      );
    }

    try {
      final isSmallScreen = MediaQuery.of(context).size.width < 600;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          isSmallScreen ? 16.0 : 24.0,
          isSmallScreen ? 16.0 : 24.0,
          isSmallScreen ? 16.0 : 24.0,
          0.0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Basic info section
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: const Color(0xFF347928).withOpacity(0.5),
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Basic Information',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: Color(0xFF347928),
                    ),
                  ),
                  const SizedBox(height: 25),
                  // First Name and Last Name in one row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildInfoItem(
                          'First Name',
                          widget.user['firstname'] ??
                              widget.user['first_name'] ??
                              'N/A',
                          isEditable: true,
                          controller: firstnameController,
                          inputFormatters: [
                            NameInputFormatter(),
                            LengthLimitingTextInputFormatter(15),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildInfoItem(
                          'Last Name',
                          widget.user['lastname'] ??
                              widget.user['last_name'] ??
                              'N/A',
                          isEditable: true,
                          controller: lastnameController,
                          inputFormatters: [
                            NameInputFormatter(),
                            LengthLimitingTextInputFormatter(15),
                          ],
                        ),
                      ),
                    ],
                  ),
                  _buildInfoItem(
                    'Email',
                    widget.user['email'] ?? 'N/A',
                    isEditable: true,
                    controller: emailController,
                  ),
                  // Phone and Barangay in one row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildInfoItem(
                          'Phone',
                          widget.user['mobile_number']?.toString() ??
                              widget.user['phone']?.toString() ??
                              'N/A',
                          isEditable: true,
                          controller: phoneController,
                          inputFormatters: [
                            PhoneInputFormatter(),
                            LengthLimitingTextInputFormatter(11),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Barangay',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: Color(0xFF347928),
                                ),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                value:
                                    barangays.contains(barangayController.text)
                                        ? barangayController.text
                                        : null,
                                isExpanded: true, // Prevent overflow
                                menuMaxHeight: 250, // Limit dropdown height
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: Colors.white,
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(
                                      color: Color(0xFF347928).withOpacity(0.4),
                                      width: 1.5,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: const BorderSide(
                                      color: Color(0xFF347928),
                                      width: 2,
                                    ),
                                  ),
                                  disabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(
                                      color: Color(0xFF347928).withOpacity(0.2),
                                      width: 1.5,
                                    ),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                ),
                                items:
                                    barangays.map((String barangay) {
                                      return DropdownMenuItem<String>(
                                        value: barangay,
                                        child: Text(barangay),
                                      );
                                    }).toList(),
                                onChanged:
                                    isEditing
                                        ? (String? newValue) {
                                          if (newValue != null) {
                                            setState(() {
                                              barangayController.text =
                                                  newValue;
                                            });
                                          }
                                        }
                                        : null,
                                style: TextStyle(
                                  color:
                                      isEditing
                                          ? Colors.black87
                                          : Colors.grey[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Role and Status in a row
            Row(
              children: [
                // Role dropdown
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFF347928).withOpacity(0.5),
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Role',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFF347928),
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: selectedRole,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.grey[200],
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Colors.grey.withOpacity(0.3),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Colors.grey,
                                width: 2,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'Admin',
                              child: Text('Admin'),
                            ),
                            DropdownMenuItem(
                              value: 'User',
                              child: Text('User'),
                            ),
                          ],
                          onChanged:
                              null, // Make role read-only - cannot be edited
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                // Status dropdown
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFF347928).withOpacity(0.5),
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Status',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFF347928),
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: selectedStatus,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.grey[200],
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Colors.grey.withOpacity(0.3),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Colors.grey,
                                width: 2,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'Verified',
                              child: Text('Verified'),
                            ),
                            DropdownMenuItem(
                              value: 'Pending',
                              child: Text('Pending'),
                            ),
                          ],
                          onChanged:
                              isEditing
                                  ? (String? newValue) {
                                    if (newValue != null) {
                                      setState(() {
                                        selectedStatus = newValue;
                                      });
                                    }
                                  }
                                  : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Account Information - Created At and Last Login in one row
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: const Color(0xFF347928).withOpacity(0.5),
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Account Information',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: Color(0xFF347928),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Created At',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: Color(0xFF347928),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              created,
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.grey[800],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Last Login',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: Color(0xFF347928),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              lastLogin,
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.grey[800],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Action buttons - Close, Delete, Edit
            LayoutBuilder(
              builder: (context, constraints) {
                final isSmallScreen = constraints.maxWidth < 400;
                return Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: isSmallScreen ? 4 : 8,
                    runSpacing: 8,
                    children: [
                      // Close Button (Only show when NOT editing)
                      if (!isEditing)
                        TextButton.icon(
                          onPressed: () {
                            // Reset controllers to original values before closing
                            _loadUserDetails();
                            Navigator.pop(context);
                          },
                          icon: const Icon(
                            Icons.close,
                            color: Color(0xFF347928),
                            size: 18,
                          ),
                          label: Text(
                            'Close',
                            style: TextStyle(
                              color: Color(0xFF347928),
                              fontWeight: FontWeight.bold,
                              fontSize: isSmallScreen ? 13 : 15,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              horizontal: isSmallScreen ? 12 : 16,
                              vertical: 12,
                            ),
                          ),
                        ),
                      // Delete Button (Red background, white text)
                      if (!isEditing)
                        ElevatedButton(
                          onPressed: _confirmDeleteUser,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.red,
                            side: BorderSide(color: Colors.red, width: 2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: isSmallScreen ? 16 : 20,
                              vertical: 12,
                            ),
                            elevation: 2,
                          ),
                          child: Text(
                            'Delete',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: isSmallScreen ? 13 : 15,
                            ),
                          ),
                        ),
                      // Edit / Save Button (Green background, yellow border and text)
                      if (!isEditing)
                        ElevatedButton(
                          onPressed: () {
                            debugPrint('🔧 Entering Edit Mode');
                            debugPrint(
                              'First Name: "${firstnameController.text}"',
                            );
                            debugPrint(
                              'Last Name: "${lastnameController.text}"',
                            );
                            debugPrint('Phone: "${phoneController.text}"');
                            debugPrint('Email: "${emailController.text}"');

                            // Preserve current values before switching to edit mode
                            final firstName = firstnameController.text;
                            final lastName = lastnameController.text;
                            final phone = phoneController.text;
                            final email = emailController.text;
                            final barangay = barangayController.text;

                            setState(() {
                              isEditing = true;
                            });

                            // Use post-frame callback to ensure values are set after widget rebuild
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              firstnameController.text = firstName;
                              lastnameController.text = lastName;
                              phoneController.text = phone;
                              emailController.text = email;
                              barangayController.text = barangay;

                              debugPrint(
                                '✅ After entering edit mode (post-frame):',
                              );
                              debugPrint(
                                'First Name: "${firstnameController.text}"',
                              );
                              debugPrint(
                                'Last Name: "${lastnameController.text}"',
                              );
                              debugPrint('Phone: "${phoneController.text}"');

                              // Force rebuild to display the restored values
                              if (mounted) {
                                setState(() {});
                              }
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF347928),
                            side: const BorderSide(
                              color: Color(0xFFFCCD2A),
                              width: 2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: isSmallScreen ? 16 : 20,
                              vertical: 12,
                            ),
                            elevation: 2,
                          ),
                          child: Text(
                            'Edit',
                            style: TextStyle(
                              color: Color(0xFFFCCD2A),
                              fontWeight: FontWeight.bold,
                              fontSize: isSmallScreen ? 13 : 15,
                            ),
                          ),
                        ),
                      // Cancel and Save buttons when editing
                      if (isEditing) ...[
                        TextButton(
                          onPressed: () {
                            setState(() {
                              isEditing = false;
                              // Reset all controllers to original values
                              _loadUserDetails();
                            });
                          },
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              color: Colors.grey,
                              fontWeight: FontWeight.bold,
                              fontSize: isSmallScreen ? 13 : 15,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              horizontal: isSmallScreen ? 12 : 16,
                              vertical: 12,
                            ),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: isUpdating ? null : _updateUser,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF347928),
                            side: const BorderSide(
                              color: Color(0xFFFCCD2A),
                              width: 2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: isSmallScreen ? 16 : 20,
                              vertical: 12,
                            ),
                            elevation: 2,
                          ),
                          child:
                              isUpdating
                                  ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      color: Color(0xFFFCCD2A),
                                      strokeWidth: 2.0,
                                    ),
                                  )
                                  : Text(
                                    'Save',
                                    style: TextStyle(
                                      color: Color(0xFFFCCD2A),
                                      fontWeight: FontWeight.bold,
                                      fontSize: isSmallScreen ? 13 : 15,
                                    ),
                                  ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 5), // Add 5px spacing below buttons
          ],
        ),
      );
    } catch (e) {
      debugPrint('Error in _buildUserDetails: $e');
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            const Text(
              'Error loading user details',
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text('$e', style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      );
    }
  }

  Widget _buildReportsTab() {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF347928)),
      );
    }

    try {
      final userId =
          widget.user['user_id']?.toString() ??
          widget.user['id']?.toString() ??
          '';
      final userReports =
          reports.where((report) {
            try {
              final reportUserId = report['user_id']?.toString() ?? '';
              return reportUserId == userId;
            } catch (e) {
              debugPrint('Error processing report: $e');
              return false;
            }
          }).toList();

      if (userReports.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.description_outlined,
                size: 64,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              const Text(
                'No reports found for this user',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ],
          ),
        );
      }

      return ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: userReports.length,
        itemBuilder: (context, index) {
          try {
            final report = userReports[index];
            final status = report['status'] ?? 'pending';
            final statusColor = _getStatusColor(status);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF347928), width: 1.5),
                borderRadius: BorderRadius.circular(12),
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (context) =>
                              ReportDetailsPage(report: report, isAdmin: true),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report['description'] ?? 'No description',
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 16,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: statusColor.withOpacity(0.5),
                              ),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            _formatDateTime(
                              report['created_at'] ??
                                  report['date'] ??
                                  report['date_12hr'] ??
                                  '',
                            ),
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          } catch (e) {
            debugPrint('Error building report item at index $index: $e');
            return const SizedBox.shrink(); // Skip this item if there's an error
          }
        },
      );
    } catch (e) {
      debugPrint('Error in _buildReportsTab: $e');
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            const Text('Error loading reports', style: TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            Text('$e', style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      );
    }
  }

  Widget _buildDistributionsTab() {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF347928)),
      );
    }

    try {
      final userId =
          widget.user['user_id']?.toString() ??
          widget.user['id']?.toString() ??
          '';
      final userDistributions =
          distributions.where((dist) {
            try {
              final distUserId = dist['user_id']?.toString() ?? '';
              return distUserId == userId;
            } catch (e) {
              debugPrint('Error processing distribution: $e');
              return false;
            }
          }).toList();

      if (userDistributions.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 64,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              const Text(
                'No distributions found for this user',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ],
          ),
        );
      }

      return ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: userDistributions.length,
        itemBuilder: (context, index) {
          try {
            final distribution = userDistributions[index];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF347928), width: 1.5),
                borderRadius: BorderRadius.circular(12),
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (context) => UserDistriPage(
                            userId: userId,
                            userName:
                                '${widget.user['firstname'] ?? widget.user['first_name']} ${widget.user['lastname'] ?? widget.user['last_name']}',
                            distributionRecord: distribution,
                          ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              distribution['support_type'] ?? 'Unknown Item',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF347928).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF347928).withOpacity(0.5),
                              ),
                            ),
                            child: Text(
                              'Qty: ${distribution['quantity'] ?? '0'}',
                              style: const TextStyle(
                                color: Color(0xFF347928),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Given on: ${_formatDistributionDate(distribution)}',
                        style: TextStyle(color: Colors.grey[700], fontSize: 14),
                      ),
                      if (distribution['remarks'] != null &&
                          distribution['remarks'].toString().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Remarks: ${distribution['remarks']}',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 13,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          } catch (e) {
            debugPrint('Error building distribution item at index $index: $e');
            return const SizedBox.shrink(); // Skip this item if there's an error
          }
        },
      );
    } catch (e) {
      debugPrint('Error in _buildDistributionsTab: $e');
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            const Text(
              'Error loading distributions',
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text('$e', style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      );
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'ongoing':
        return Colors.blue;
      case 'resolved':
        return const Color(0xFF347928);
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _buildInfoItem(
    String label,
    String value, {
    bool isEditable = false,
    TextEditingController? controller,
    List<TextInputFormatter>? inputFormatters,
  }) {
    // Debug logging
    if (isEditing &&
        (label == 'First Name' || label == 'Last Name' || label == 'Phone')) {
      debugPrint(
        '📝 Building $label field - Controller text: "${controller?.text}"',
      );
    }

    // Determine if we need character counter (for First Name, Last Name, and Phone)
    final showNameCounter =
        (label == 'First Name' || label == 'Last Name') && isEditing;
    final showPhoneCounter = label == 'Phone' && isEditing;
    final currentLength = controller?.text.length ?? 0;

    // Phone validation
    String? phoneError;
    if (label == 'Phone' &&
        isEditing &&
        controller != null &&
        controller.text.isNotEmpty) {
      final digitsOnly = controller.text.replaceAll(RegExp(r'[^\d]'), '');
      if (!digitsOnly.startsWith('09')) {
        phoneError = 'Must start with 09';
      } else if (digitsOnly.length != 11) {
        phoneError = 'Must be exactly 11 digits';
      }
    }

    // Build suffix widget for counter inside text field (inline with text, not overlapping)
    Widget? suffixWidget;
    if (showNameCounter) {
      suffixWidget = Container(
        padding: const EdgeInsets.only(left: 8, right: 4),
        child: Text(
          '$currentLength/15',
          style: TextStyle(
            color: currentLength >= 15 ? Colors.red : Colors.grey[600],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    } else if (showPhoneCounter) {
      final digitCount =
          controller?.text.replaceAll(RegExp(r'[^\d]'), '').length ?? 0;
      suffixWidget = Container(
        padding: const EdgeInsets.only(left: 8, right: 4),
        child: Text(
          '$digitCount/11',
          style: TextStyle(
            color:
                digitCount != 11 && digitCount > 0
                    ? Colors.orange
                    : Colors.grey[600],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: Color(0xFF347928),
            ),
          ),
          const SizedBox(height: 8),
          Builder(
            builder: (context) {
              if (isEditing &&
                  controller != null &&
                  (label == 'First Name' ||
                      label == 'Last Name' ||
                      label == 'Phone')) {
                debugPrint(
                  '🔨 TextField $label: enabled=$isEditing, text="${controller.text}", hasFormatters=${inputFormatters != null}',
                );
              }
              return TextField(
                controller: controller,
                enabled: isEditable && isEditing,
                // Always apply formatters
                inputFormatters: inputFormatters,
                keyboardType:
                    label == 'Email'
                        ? TextInputType.emailAddress
                        : (label == 'Phone'
                            ? TextInputType.phone
                            : TextInputType.text),
                onChanged: (value) {
                  // Trigger rebuild to update character counter
                  if (showNameCounter || showPhoneCounter) {
                    setState(() {});
                  }
                },
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Color(0xFF347928).withOpacity(0.4),
                      width: 1.5,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: Color(0xFF347928),
                      width: 2,
                    ),
                  ),
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Color(0xFF347928).withOpacity(0.2),
                      width: 1.5,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  // Counter inline with text (not overlapping)
                  suffix: suffixWidget,
                  // Hide default counter text
                  counterText: '',
                  // Error messages
                  errorText:
                      label == 'Email' &&
                              isEditing &&
                              controller != null &&
                              controller.text.isNotEmpty &&
                              !_isValidGmail(controller.text)
                          ? 'Must be @gmail.com'
                          : phoneError,
                ),
                style: TextStyle(
                  color:
                      isEditable && isEditing
                          ? Colors.black87
                          : Colors.grey[700],
                  fontSize: 14,
                  fontWeight: FontWeight.normal,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  bool _isValidGmail(String email) {
    // Check if email ends with @gmail.com
    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@gmail\.com$');
    return emailRegex.hasMatch(email);
  }

  void _saveFieldChange(String field, String value) {
    // Cancel previous timer
    _debounceTimer?.cancel();

    // Create new timer - wait 1 second after user stops typing
    _debounceTimer = Timer(const Duration(seconds: 1), () {
      _updateUserRealtime();
    });
  }

  Future<void> _updateUserRealtime() async {
    try {
      final userId = widget.user['user_id'] ?? widget.user['id'];

      // Validate email if it's being changed
      if (emailController.text.isNotEmpty &&
          !_isValidGmail(emailController.text.trim())) {
        return; // Don't save if email is invalid
      }

      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/edit/edit_user.php'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'user_id': userId.toString(),
          'firstname': firstnameController.text.trim(),
          'lastname': lastnameController.text.trim(),
          'email': emailController.text.trim(),
          'mobile_number': phoneController.text.trim(),
          'barangay_id':
              (barangayIdMap[barangayController.text.trim()] ?? 0).toString(),
          'city': 'Silang',
          'province': 'Cavite',
          'status': selectedStatus.toLowerCase(),
        }),
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        if (result['status'] == 'success') {
          // Update widget.user with new values
          widget.user['firstname'] = firstnameController.text.trim();
          widget.user['lastname'] = lastnameController.text.trim();
          widget.user['email'] = emailController.text.trim();
          widget.user['mobile_number'] = phoneController.text.trim();
          widget.user['barangay'] = barangayController.text.trim();
          widget.user['status'] = selectedStatus.toLowerCase();

          // Refresh admin session data if this user is the current admin
          final editedUserId = userId?.toString();
          final currentAdminId =
              MySQLAuthService.userData?['user_id']?.toString();

          if (editedUserId == currentAdminId) {
            debugPrint('Real-time update: Refreshing admin session data');
            await _refreshAdminData();
          }

          if (mounted) {
            setState(() {}); // Refresh UI
          }
        }
      }
    } catch (e) {
      debugPrint('Error in real-time update: $e');
    }
  }

  Widget _buildReadOnlyInfoItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 16, color: Colors.grey[800])),
          const Divider(height: 24),
        ],
      ),
    );
  }

  Future<void> _updateUser() async {
    // Validate email format
    if (!_isValidGmail(emailController.text.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email must be a valid @gmail.com address'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // First verify admin password
    bool isVerified = await _showPasswordVerificationDialog();
    if (!isVerified) {
      debugPrint('❌ Password verification failed or cancelled');
      return;
    }

    if (mounted) setState(() => isUpdating = true);

    try {
      final userId = widget.user['user_id'] ?? widget.user['id'];

      final requestData = {
        'user_id': userId.toString(),
        'firstname': firstnameController.text.trim(),
        'lastname': lastnameController.text.trim(),
        'email': emailController.text.trim(),
        'mobile_number': phoneController.text.trim(),
        'barangay_id':
            (barangayIdMap[barangayController.text.trim()] ?? 0).toString(),
        'city': 'Silang',
        'province': 'Cavite',
        'status': selectedStatus.toLowerCase(),
      };

      debugPrint(
        '📤 Sending update request with status: ${selectedStatus.toLowerCase()}',
      );
      debugPrint('📤 Full request: $requestData');

      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/edit/edit_user.php'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestData),
      );

      debugPrint('📡 Response status: ${response.statusCode}');
      debugPrint('📡 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        if (result['status'] == 'success') {
          if (mounted) {
            // Update the widget.user object with new values
            widget.user['firstname'] = firstnameController.text.trim();
            widget.user['lastname'] = lastnameController.text.trim();
            widget.user['email'] = emailController.text.trim();
            widget.user['mobile_number'] = phoneController.text.trim();
            widget.user['barangay'] = barangayController.text.trim();
            widget.user['status'] = selectedStatus.toLowerCase();

            setState(() {
              isUpdating = false;
              isEditing = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('User updated successfully')),
            );
            // Return updated user data to parent
            Navigator.of(context).pop(widget.user);
          }
        } else {
          if (mounted) {
            setState(() => isUpdating = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to update user: ${result['message']}'),
              ),
            );
          }
        }
      } else {
        if (mounted) {
          setState(() => isUpdating = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to update user: HTTP Error ${response.statusCode}',
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error updating user: $e');
      if (mounted) {
        setState(() => isUpdating = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update user: $e')));
      }
    }
  }

  // Add password verification dialog
  Future<bool> _verifyAdminPassword(String password) async {
    try {
      final email =
          MySQLAuthService.userData != null
              ? MySQLAuthService.userData!['email'].toString()
              : '';

      if (email.isEmpty) {
        debugPrint('❌ Error: No admin email available for verification');
        return false;
      }

      debugPrint('🔐 Verifying admin: $email');

      // Send password verification request with form-urlencoded (matching working adminprofile.dart)
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/verify_admin.php'),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          if (MySQLAuthService.sessionCookie != null)
            'Cookie': MySQLAuthService.sessionCookie!,
        },
        body: {'email': email, 'password': password},
      );

      debugPrint('📡 Verify response status: ${response.statusCode}');
      debugPrint('📄 Verify response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        // Check if authenticated (support both response formats)
        if ((data['status'] != null && data['status'] == 'success') ||
            (data['authenticated'] != null && data['authenticated'] == true)) {
          debugPrint('✅ Admin password verified successfully');
          return true;
        } else {
          debugPrint(
            '❌ Verification failed: ${data['message'] ?? data['debug'] ?? "Invalid password"}',
          );
        }
      }

      return false;
    } catch (e) {
      debugPrint('❌ Verification error: $e');
      return false;
    }
  }

  // Refresh admin data from database to get latest email
  Future<void> _refreshAdminData() async {
    if (MySQLAuthService.userData == null) return;

    try {
      final userId = MySQLAuthService.userData!['user_id'];
      final response = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/get/get_users.php?user_id=$userId',
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['user'] != null) {
          MySQLAuthService.userData = data['user'];
          debugPrint('✅ Admin data refreshed: ${data['user']['email']}');
        }
      }
    } catch (e) {
      debugPrint('Error refreshing admin data: $e');
    }
  }

  Future<bool> _showPasswordVerificationDialog() async {
    final passwordController = TextEditingController();
    String? errorMessage;
    bool isVerifying = false;

    // Refresh admin data to get latest email from database
    await _refreshAdminData();

    // Get admin info from refreshed session data
    final adminName =
        MySQLAuthService.userData != null
            ? '${MySQLAuthService.userData!['firstname'] ?? ''} ${MySQLAuthService.userData!['lastname'] ?? ''}'
                .trim()
            : 'Admin';
    final adminEmail = MySQLAuthService.userData?['email'] ?? '';

    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext dialogContext) {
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
                      Text(
                        'Admin Verification Required',
                        style: TextStyle(
                          color: Color(0xFF347928),
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 8),
                      Container(height: 2, color: Color(0xFF347928)),
                    ],
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Show admin info
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Color(0xFF347928).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Color(0xFF347928).withOpacity(0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.person,
                                  size: 16,
                                  color: Color(0xFF347928),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    adminName,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (adminEmail.isNotEmpty) ...[
                              SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.email,
                                    size: 16,
                                    color: Color(0xFF347928).withOpacity(0.7),
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      adminEmail,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Please enter your password to confirm this action:',
                        style: TextStyle(fontSize: 14),
                      ),
                      SizedBox(height: 16),
                      TextField(
                        controller: passwordController,
                        obscureText: true,
                        autofocus: true,
                        enabled: !isVerifying,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          hintText: 'Enter your admin password',
                          errorText: errorMessage,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                          ),
                          prefixIcon: Icon(
                            Icons.lock,
                            color: Color(0xFF347928),
                          ),
                          suffixIcon:
                              isVerifying
                                  ? Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                  )
                                  : null,
                        ),
                        onSubmitted:
                            isVerifying
                                ? null
                                : (_) async {
                                  if (passwordController.text.isEmpty) {
                                    setState(() {
                                      errorMessage =
                                          'Please enter your password';
                                    });
                                    return;
                                  }

                                  setState(() {
                                    isVerifying = true;
                                    errorMessage = null;
                                  });

                                  bool isVerified = await _verifyAdminPassword(
                                    passwordController.text,
                                  );

                                  if (!dialogContext.mounted) return;

                                  if (isVerified) {
                                    Navigator.of(dialogContext).pop(true);
                                  } else {
                                    setState(() {
                                      isVerifying = false;
                                      errorMessage =
                                          'Invalid password. Please try again.';
                                      passwordController.clear();
                                    });
                                  }
                                },
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed:
                          isVerifying
                              ? null
                              : () => Navigator.of(dialogContext).pop(false),
                      child: Text(
                        'Cancel',
                        style: TextStyle(color: Colors.grey, fontSize: 16),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF347928),
                        foregroundColor: Color(0xFFFCCD2A),
                        side: BorderSide(color: Color(0xFFFCCD2A), width: 2),
                        padding: EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed:
                          isVerifying
                              ? null
                              : () async {
                                if (passwordController.text.isEmpty) {
                                  setState(() {
                                    errorMessage = 'Please enter your password';
                                  });
                                  return;
                                }

                                setState(() {
                                  isVerifying = true;
                                  errorMessage = null;
                                });

                                bool isVerified = await _verifyAdminPassword(
                                  passwordController.text,
                                );

                                if (!dialogContext.mounted) return;

                                if (isVerified) {
                                  Navigator.of(dialogContext).pop(true);
                                } else {
                                  setState(() {
                                    isVerifying = false;
                                    errorMessage =
                                        'Invalid password. Please try again.';
                                    passwordController.clear();
                                  });
                                }
                              },
                      child:
                          isVerifying
                              ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFFFCCD2A),
                                ),
                              )
                              : Text(
                                'Verify & Continue',
                                style: TextStyle(fontSize: 16),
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

  @override
  Widget build(BuildContext context) {
    try {
      final screenWidth = MediaQuery.of(context).size.width;
      final screenHeight = MediaQuery.of(context).size.height;
      final isSmallScreen = screenWidth < 600;

      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
        ),
        backgroundColor: Colors.white,
        insetPadding: EdgeInsets.symmetric(
          horizontal: isSmallScreen ? 16 : 40,
          vertical: isSmallScreen ? 24 : 40,
        ),
        child: Container(
          width: isSmallScreen ? screenWidth * 0.90 : screenWidth * 0.75,
          height: isSmallScreen ? screenHeight * 0.75 : screenHeight * 0.70,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.0),
          ),
          child: Column(
            children: [
              // Header with user name and close button
              Container(
                padding: const EdgeInsets.all(20.0),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${widget.user['firstname'] ?? widget.user['first_name']} ${widget.user['lastname'] ?? widget.user['last_name']}',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF347928),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 2,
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
              ),

              // Tabs - Smart responsive (selected tab shows full text, others abbreviated)
              Container(
                color: Colors.white,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final availableWidth = constraints.maxWidth;
                    // Aggressive spacing reduction
                    final padding =
                        availableWidth < 500
                            ? 2.0
                            : (availableWidth < 700 ? 4.0 : 8.0);
                    // Bigger font size for readability
                    final fontSize = availableWidth < 600 ? 15.0 : 16.0;

                    // Get current selected tab index
                    final selectedIndex = _tabController.index;

                    // Smart text based on selected tab and available width
                    String getTabText(
                      int index,
                      String fullText,
                      String shortText,
                    ) {
                      if (index == selectedIndex) {
                        // Selected tab always shows full text
                        return fullText;
                      } else {
                        // Other tabs show abbreviated text if width is limited
                        return availableWidth < 600 ? shortText : fullText;
                      }
                    }

                    return TabBar(
                      controller: _tabController,
                      labelColor: const Color(0xFF347928),
                      unselectedLabelColor: Colors.grey,
                      indicatorColor: const Color(0xFF347928),
                      indicatorWeight: 3,
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: fontSize,
                      ),
                      unselectedLabelStyle: TextStyle(fontSize: fontSize),
                      // Very minimal padding
                      labelPadding: EdgeInsets.symmetric(horizontal: padding),
                      isScrollable: false,
                      // Listen to tab changes to rebuild with new text
                      onTap: (index) {
                        setState(() {});
                      },
                      tabs: [
                        Tab(text: getTabText(0, 'Profile', 'Prof.')),
                        Tab(text: getTabText(1, 'Reports', 'Rep.')),
                        Tab(text: getTabText(2, 'Distributions', 'Dist.')),
                      ],
                    );
                  },
                ),
              ),

              // Tab content
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(20),
                      bottomRight: Radius.circular(20),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(20),
                      bottomRight: Radius.circular(20),
                    ),
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildUserDetails(),
                        _buildReportsTab(),
                        _buildDistributionsTab(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error building UserDetailsDialog: $e');
      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15.0),
        ),
        child: Container(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 48),
              const SizedBox(height: 16),
              const Text(
                'Error loading user details',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 8),
              Text('Error: $e', style: TextStyle(color: Colors.grey[600])),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF347928),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  'Close',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }
}
