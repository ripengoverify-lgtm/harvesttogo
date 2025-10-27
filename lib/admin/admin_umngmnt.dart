// ignore_for_file: library_private_types_in_public_api

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../header_section.dart'; // Import for ImageFilter
import 'dart:developer'; // Add this import at the top
import '../mysql_auth_service.dart';
import 'user_details_dialog.dart';

class UserManagementPage extends StatefulWidget {
  const UserManagementPage({super.key});

  @override
  _UserManagementPageState createState() => _UserManagementPageState();
}

class _UserManagementPageState extends State<UserManagementPage> {
  // Filter state for modal
  String _selectedAccessLevel = 'All Access Levels';
  String _selectedAccountStatus = 'All Status';
  // Store all users for filtering
  List<Map<String, dynamic>> _allUsers = [];

  void _showFilterModal() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        final width = MediaQuery.of(context).size.width;
        final isSmallScreen = width < 500;
        final dialogWidth =
            isSmallScreen
                ? width * 0.98
                : width < 900
                ? 400.0
                : 420.0;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: dialogWidth,
              minWidth: isSmallScreen ? width * 0.95 : 320,
            ),
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isSmallScreen ? 16 : 32,
                  vertical: isSmallScreen ? 18 : 28,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 16,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Filter Users',
                            style: TextStyle(
                              color: Color(0xFF347928),
                              fontSize: isSmallScreen ? 18 : 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 8),
                          Container(height: 2, color: Color(0xFF347928)),
                        ],
                      ),
                      SizedBox(height: isSmallScreen ? 18 : 24),
                      Text(
                        'Access Levels',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF347928),
                        ),
                      ),
                      SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _selectedAccessLevel,
                        decoration: InputDecoration(
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        items:
                            ['All Access Levels', 'Admin', 'User']
                                .map(
                                  (level) => DropdownMenuItem(
                                    value: level,
                                    child: Text(level),
                                  ),
                                )
                                .toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedAccessLevel = val!;
                          });
                        },
                      ),
                      SizedBox(height: isSmallScreen ? 14 : 20),
                      Text(
                        'Account Status',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF347928),
                        ),
                      ),
                      SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _selectedAccountStatus,
                        decoration: InputDecoration(
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        items:
                            ['All Status', 'Verified', 'Pending']
                                .map(
                                  (status) => DropdownMenuItem(
                                    value: status,
                                    child: Text(status),
                                  ),
                                )
                                .toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedAccountStatus = val!;
                          });
                        },
                      ),
                      SizedBox(height: isSmallScreen ? 18 : 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: Text('Cancel'),
                          ),
                          SizedBox(width: 12),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color(0xFF347928),
                              foregroundColor: Color(0xFFFCCD2A),
                              side: BorderSide(
                                color: Color(0xFFFCCD2A),
                                width: 2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(context);
                              _filterUsers();
                            },
                            child: Text(
                              'Apply',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Map<String, dynamic>> users = [];
  String _searchQuery = '';
  String? _selectedBarangay;
  List<String> availableBarangays = [];
  Map<String, int> barangayIdMap = {}; // Map barangay name to ID

  void _filterUsers() {
    setState(() {
      users =
          _allUsers.where((user) {
            final matchesSearch =
                _searchQuery.isEmpty ||
                user['firstname'].toString().toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                ) ||
                user['lastname'].toString().toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                ) ||
                user['email'].toString().toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                );

            final matchesBarangay =
                _selectedBarangay == null ||
                user['barangay'].toString().toLowerCase() ==
                    _selectedBarangay?.toLowerCase();

            final matchesAccess =
                _selectedAccessLevel == 'All Access Levels' ||
                (_selectedAccessLevel == 'Admin' && user['role'] == '1') ||
                (_selectedAccessLevel == 'User' && user['role'] != '1');

            final matchesStatus =
                _selectedAccountStatus == 'All Status' ||
                (_selectedAccountStatus == 'Verified' &&
                    user['status'] == 'verified') ||
                (_selectedAccountStatus == 'Pending' &&
                    user['status'] == 'pending');

            return matchesSearch &&
                matchesBarangay &&
                matchesAccess &&
                matchesStatus;
          }).toList();

      // Sort filtered users: Admin first (role == 1), then by created_at desc
      users.sort((a, b) {
        int roleA = int.tryParse(a['role']?.toString() ?? '0') ?? 0;
        int roleB = int.tryParse(b['role']?.toString() ?? '0') ?? 0;
        if (roleA == roleB) {
          // Same role, sort by created_at descending
          return (b['created_at'] ?? '').compareTo(a['created_at'] ?? '');
        }
        // Admin (role=1) comes before users (role=0)
        return roleB.compareTo(roleA);
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _fetchUsers();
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
          final barangayList = data['data'] as List;
          setState(() {
            availableBarangays =
                barangayList
                    .map((item) => item['barangay_name'] as String)
                    .toList()
                  ..sort();

            // Create map of barangay name to ID
            barangayIdMap = {
              for (var item in barangayList)
                item['barangay_name'] as String: item['id'] as int,
            };
          });
          log('Barangay ID Map: $barangayIdMap');
        }
      }
    } catch (e) {
      debugPrint('Error fetching barangays: $e');
      setState(() {
        availableBarangays = [];
        barangayIdMap = {};
      });
    }
  }

  // Preserved for future use
  // ignore: unused_element
  void _showEditDialog(Map<String, dynamic> user) {
    // Add these controllers
    TextEditingController cityController = TextEditingController(
      text: user['city'],
    );
    TextEditingController barangayController = TextEditingController(
      text: user['barangay'],
    );
    String selectedCity = user['city'] ?? '';

    TextEditingController firstnameController = TextEditingController(
      text: user['firstname'],
    );
    TextEditingController lastnameController = TextEditingController(
      text: user['lastname'],
    );
    TextEditingController emailController = TextEditingController(
      text: user['email'],
    );
    TextEditingController mobileController = TextEditingController(
      text: user['mobile_number'],
    );

    // Add status variable
    String selectedStatus =
        user['status']?.toString().toLowerCase() == 'verified'
            ? 'Verified'
            : 'Pending';

    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text("Edit User"),
              content: SizedBox(
                width: MediaQuery.of(context).size.width * 0.9,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // ...existing code for form fields...
                        TextFormField(
                          controller: firstnameController,
                          decoration: InputDecoration(labelText: "First Name"),
                          maxLength: 15,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a first name';
                            } else if (!RegExp(
                              r'^[a-zA-Z\s]+$',
                            ).hasMatch(value)) {
                              return 'Only letters are allowed';
                            }
                            return null;
                          },
                        ),
                        TextFormField(
                          controller: lastnameController,
                          decoration: InputDecoration(labelText: "Last Name"),
                          maxLength: 15,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a last name';
                            } else if (!RegExp(
                              r'^[a-zA-Z\s]+$',
                            ).hasMatch(value)) {
                              return 'Only letters are allowed';
                            }
                            return null;
                          },
                        ),
                        TextFormField(
                          controller: emailController,
                          decoration: InputDecoration(labelText: "Email"),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter an email';
                            } else if (!RegExp(
                              r'^[^@]+@[^@]+\.[^@]+',
                            ).hasMatch(value)) {
                              return 'Please enter a valid email';
                            }
                            return null;
                          },
                        ),

                        TextFormField(
                          controller: mobileController,
                          decoration: InputDecoration(
                            labelText: "Mobile Number",
                          ),
                          maxLength: 11,
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a mobile number';
                            } else if (!RegExp(r'^\d{11}$').hasMatch(value)) {
                              return 'Mobile number must be 11 digits';
                            }
                            return null;
                          },
                        ),
                        // Update city dropdown
                        Container(
                          padding: EdgeInsets.only(bottom: 16.0),
                          child: DropdownButtonFormField<String>(
                            isExpanded: true, // Add this line
                            value:
                                selectedCity.isNotEmpty ? selectedCity : null,
                            decoration: InputDecoration(
                              labelText: 'City/Municipality',
                              prefixIcon: Icon(
                                Icons.location_city,
                                color: const Color(0xFF347928),
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ), // Add padding
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: 'Silang',
                                child: Text('Silang'),
                              ),
                            ],
                            onChanged: (newValue) {
                              setStateDialog(() {
                                // Use setStateDialog instead of setState
                                selectedCity = newValue!;
                                cityController.text = newValue;
                                barangayController.text = '';
                                // Barangays are already fetched from API
                              });
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please select a city/municipality';
                              }
                              return null;
                            },
                          ),
                        ),

                        // Add Status Dropdown
                        Container(
                          padding: EdgeInsets.only(bottom: 16.0),
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: selectedStatus,
                            decoration: InputDecoration(
                              labelText: 'Account Status',
                              prefixIcon: Icon(
                                Icons.verified_user,
                                color: const Color(0xFF347928),
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              DropdownMenuItem<String>(
                                value: 'Verified',
                                child: Text('Verified'),
                              ),
                              DropdownMenuItem<String>(
                                value: 'Pending',
                                child: Text('Pending'),
                              ),
                            ],
                            onChanged: (newValue) {
                              setStateDialog(() {
                                selectedStatus = newValue!;
                              });
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please select a status';
                              }
                              return null;
                            },
                          ),
                        ),
                        SizedBox(height: 16),

                        // Update barangay dropdown
                        Container(
                          padding: EdgeInsets.only(bottom: 16.0),
                          child: DropdownButtonFormField<String>(
                            isExpanded: true, // Add this line
                            value:
                                barangayController.text.isNotEmpty
                                    ? barangayController.text
                                    : null,
                            decoration: InputDecoration(
                              labelText: 'Barangay',
                              prefixIcon: Icon(
                                Icons.location_on,
                                color: const Color(0xFF347928),
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ), // Add padding
                              border: OutlineInputBorder(),
                            ),
                            items:
                                availableBarangays.map((String barangay) {
                                  return DropdownMenuItem<String>(
                                    value: barangay,
                                    child: Text(barangay),
                                  );
                                }).toList(),
                            onChanged:
                                selectedCity.isEmpty
                                    ? null
                                    : (newValue) {
                                      setStateDialog(() {
                                        // Use setStateDialog instead of setState
                                        barangayController.text = newValue!;
                                      });
                                    },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please select a barangay';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final context = this.context;
                    if (formKey.currentState!.validate()) {
                      // Check if email has changed
                      final oldEmail = user['email']?.toString() ?? '';
                      final newEmail = emailController.text.trim();
                      final emailChanged = oldEmail != newEmail;

                      // If email changed, verify it first
                      if (emailChanged) {
                        // Check if new email already exists
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Checking email availability...'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        }

                        final emailExists = await _checkEmailExists(newEmail);

                        if (emailExists) {
                          if (context.mounted) {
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

                        // Show email change confirmation
                        final userName =
                            '${firstnameController.text} ${lastnameController.text}';
                        final confirmed = await _showEmailChangeConfirmation(
                          oldEmail,
                          newEmail,
                          userName,
                        );

                        if (!confirmed) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Email change cancelled.'),
                                backgroundColor: Colors.grey,
                              ),
                            );
                          }
                          return;
                        }
                      }

                      // Proceed with password verification
                      bool isVerified = await _showPasswordVerificationDialog();
                      if (isVerified && context.mounted) {
                        // Get barangay_id from barangayIdMap
                        String selectedBarangay =
                            barangayController.text.trim();
                        int? barangayId = barangayIdMap[selectedBarangay];

                        if (barangayId == null) {
                          log('Barangay "$selectedBarangay" not found in map');
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Invalid barangay selected'),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }

                        await _editUser({
                          'user_id': user['user_id'],
                          'firstname': firstnameController.text,
                          'lastname': lastnameController.text,
                          'email': emailController.text,
                          'mobile_number': mobileController.text,
                          'barangay_id': barangayId,
                          'status': selectedStatus.toLowerCase(),
                        });
                        if (context.mounted) Navigator.of(context).pop();
                      }
                    }
                  },
                  child: Text("Save"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _fetchUsers() async {
    try {
      final response = await http.get(
        Uri.parse('https://harvesttogo.is-great.org/back/fetch_all.php'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        log('Fetched data: $data');

        if (data is Map && data.containsKey('status')) {
          if (data['status'] == 'success') {
            final usersList = data['users'] as List;
            final mappedUsers =
                usersList.map((user) {
                  final statusValue = user['status'] ?? 'pending';
                  log(
                    '📥 User ${user['user_id']}: status from API = "$statusValue"',
                  );
                  return {
                    'user_id':
                        user['user_id']?.toString() ??
                        user['id']?.toString() ??
                        '',
                    'firstname': user['firstname'] ?? '',
                    'lastname': user['lastname'] ?? '',
                    'email': user['email'] ?? '',
                    'mobile_number': user['mobile_number'] ?? '',
                    'barangay_id': user['barangay_id']?.toString() ?? '',
                    'barangay': user['barangay'] ?? 'N/A',
                    'city': user['city'] ?? 'N/A',
                    'province': user['province'] ?? 'Cavite',
                    'role': user['role']?.toString() ?? '0',
                    'status': statusValue, // Keep as string
                    'created_at': user['created_at'] ?? user['created'] ?? '',
                    'last_login': user['last_login'] ?? '',
                  };
                }).toList();
            setState(() {
              _allUsers = List<Map<String, dynamic>>.from(mappedUsers);
              // Sort users: Admin first (role == 1), then by created_at desc
              _allUsers.sort((a, b) {
                int roleA = int.tryParse(a['role']?.toString() ?? '0') ?? 0;
                int roleB = int.tryParse(b['role']?.toString() ?? '0') ?? 0;
                if (roleA == roleB) {
                  // Same role, sort by created_at descending
                  return (b['created_at'] ?? '').compareTo(
                    a['created_at'] ?? '',
                  );
                }
                // Admin (role=1) comes before users (role=0)
                return roleB.compareTo(roleA);
              });
              users = List<Map<String, dynamic>>.from(_allUsers);
            });
            log('Mapped ${users.length} users (Admin first)');
          }
        }
      }
    } catch (e) {
      log('Error fetching users: $e');
      setState(() => users = []);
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

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['exists'] == true;
      }
      return false;
    } catch (e) {
      log('Error checking email existence: $e');
      return false;
    }
  }

  // Show email change confirmation dialog
  Future<bool> _showEmailChangeConfirmation(
    String oldEmail,
    String newEmail,
    String userName,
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
                  Text(
                    'Are you sure you want to change the email of $userName from:',
                    style: const TextStyle(fontSize: 14, color: Colors.black87),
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

  Future<void> _editUser(Map<String, dynamic> user) async {
    try {
      log('Editing user: $user');

      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/edit/edit_user.php'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(user),
      );

      log('Edit response: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          // Refresh admin session data if the edited user is the current admin
          final editedUserId = user['user_id']?.toString();
          final currentAdminId =
              MySQLAuthService.userData?['user_id']?.toString();

          if (editedUserId == currentAdminId) {
            log('Edited user is current admin - refreshing admin session data');
            await _refreshAdminData();
          }

          // Refresh the user list
          await _fetchUsers();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('User updated successfully'),
                backgroundColor: Color(0xFF347928),
              ),
            );
          }
        } else {
          throw Exception(data['message'] ?? 'Failed to update user');
        }
      }
    } catch (e) {
      log('Error updating user: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating user: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteUser(int? userId) async {
    if (userId == null || userId == 0) {
      log('Error: userId is null or invalid');
      return;
    }

    log("Deleting user with ID: $userId");

    try {
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/delete/delete_user.php'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {'user_id': userId.toString()},
      );

      log("Response: ${response.body}");

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          log('User deleted successfully');

          // Refresh the user list immediately
          await _fetchUsers();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('User deleted successfully'),
                backgroundColor: Color(0xFF347928),
              ),
            );
          }
        } else {
          log('Failed to delete user: ${data['message']}');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to delete user: ${data['message']}'),
              ),
            );
          }
        }
      } else {
        log('Server error: ${response.statusCode}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Server error: ${response.statusCode}')),
          );
        }
      }
    } catch (error) {
      log('Error deleting user: $error');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error deleting user: $error')));
      }
    }
  }

  // Preserved for future use
  // ignore: unused_element
  void _showDeleteConfirmation(Map<String, dynamic> user) {
    // Only show delete dialog if not admin
    if (user['role']?.toString() == '1') return;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text(
            'Confirm Deletion',
            style: TextStyle(color: Colors.red),
          ),
          content: Text(
            'Are you sure you want to delete ${user['firstname']} ${user['lastname']}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.red,
                side: BorderSide(color: Colors.red, width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () async {
                final context = this.context;
                Navigator.of(context).pop();
                bool isVerified = await _showPasswordVerificationDialog();
                if (isVerified && context.mounted) {
                  await _deleteUser(int.tryParse(user['user_id']) ?? 0);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('User deleted successfully')),
                    );
                  }
                }
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showUserDetails(Map<String, dynamic> user) async {
    final result = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return UserDetailsDialog(
          user: user,
          showDelete: user['role']?.toString() != '1', // Pass flag to dialog
        );
      },
    );

    // Handle the result returned from UserDetailsDialog
    if (result != null) {
      if (result is Map<String, dynamic>) {
        if (result.containsKey('deleted') && result['deleted'] == true) {
          // User was deleted
          final userId = int.tryParse(result['user_id']?.toString() ?? '0');
          if (userId != null && userId > 0) {
            // No need to call _deleteUser since it was already done in the dialog
            _fetchUsers(); // Refresh the list
          }
        } else {
          // User was updated (already saved in the dialog)
          _fetchUsers(); // Just refresh the list to show updated data
        }
      }
    }
  }

  // Add this function to _UserManagementPageState class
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
      debugPrint(
        '📤 Cookie: ${MySQLAuthService.sessionCookie?.substring(0, 50) ?? "none"}...',
      );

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
      } else {
        debugPrint('❌ Server error: ${response.statusCode}');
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
        final data = json.decode(response.body);
        if (data['success'] == true && data['user'] != null) {
          MySQLAuthService.userData = data['user'];
          log('✅ Admin data refreshed: ${data['user']['email']}');
        }
      }
    } catch (e) {
      log('Error refreshing admin data: $e');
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

                                  if (!context.mounted) return;

                                  if (isVerified) {
                                    Navigator.of(context).pop(true);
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
                              : () => Navigator.of(context).pop(false),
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

                                if (!context.mounted) return;

                                if (isVerified) {
                                  Navigator.of(context).pop(true);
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
        body: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HeaderSection(title: "User Management"),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isSmallScreen = constraints.maxWidth < 600;
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          // Search bar - longer than barangay dropdown
                          Flexible(
                            flex: isSmallScreen ? 3 : 4,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border.all(
                                  color: const Color(
                                    0xFF347928,
                                  ).withOpacity(0.5),
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: TextField(
                                onChanged: (value) {
                                  setState(() {
                                    _searchQuery = value;
                                    _filterUsers();
                                  });
                                },
                                decoration: InputDecoration(
                                  hintText: 'Search users...',
                                  prefixIcon: Icon(
                                    Icons.search,
                                    color: Color(0xFF347928).withOpacity(0.7),
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          // All Barangays dropdown - less width than search bar
                          Flexible(
                            flex: isSmallScreen ? 2 : 1,
                            child: DropdownButtonFormField<String>(
                              value: _selectedBarangay,
                              hint: const Text('Barangay'),
                              isExpanded: true,
                              menuMaxHeight:
                                  250, // Show ~5 items at a time (50px each)
                              decoration: InputDecoration(
                                enabledBorder: OutlineInputBorder(
                                  borderSide: BorderSide(
                                    color: Color(0xFF347928).withOpacity(0.5),
                                    width: 1.5,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderSide: BorderSide(
                                    color: Color(0xFF347928).withOpacity(0.7),
                                    width: 2,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                fillColor: Colors.white,
                                filled: true,
                              ),
                              dropdownColor: Colors.white,
                              icon: const Icon(
                                Icons.keyboard_arrow_down,
                                color: Color(0xFF347928),
                              ),
                              items: [
                                const DropdownMenuItem<String>(
                                  value: null,
                                  child: Text('All Barangays'),
                                ),
                                ...availableBarangays.map(
                                  (barangay) => DropdownMenuItem<String>(
                                    value: barangay,
                                    child: Text(barangay),
                                  ),
                                ),
                              ],
                              onChanged: (String? newValue) {
                                setState(() {
                                  _selectedBarangay = newValue;
                                  _filterUsers();
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Filter icon
                          Container(
                            height: 48,
                            width: 48,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(
                                color: const Color(0xFF347928).withOpacity(0.5),
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: IconButton(
                              icon: Icon(
                                Icons.filter_alt,
                                color: Color(0xFF347928),
                                size: 28,
                              ),
                              tooltip: 'Filter',
                              onPressed: _showFilterModal,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child:
                        users.isEmpty
                            ? Center(
                              child: Text(
                                'No users found.',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            )
                            : Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.grey.withOpacity(0.1),
                                    spreadRadius: 0,
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.vertical,
                                  child: Container(
                                    color:
                                        Colors.white, // Table background color
                                    child: DataTable(
                                      columnSpacing: 16.0,
                                      horizontalMargin: 16.0,
                                      dataRowMinHeight: 60,
                                      dataRowMaxHeight: 70,
                                      headingRowHeight: 50,
                                      headingRowColor:
                                          MaterialStateProperty.all(
                                            const Color(0xFF347928),
                                          ),
                                      headingTextStyle: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                      columns: const [
                                        DataColumn(
                                          label: Expanded(
                                            child: Text(
                                              'Name',
                                              style: TextStyle(fontSize: 14),
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'Role',
                                            style: TextStyle(fontSize: 14),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'Status',
                                            style: TextStyle(fontSize: 14),
                                          ),
                                        ),
                                      ],
                                      rows:
                                          users.map((user) {
                                            return DataRow(
                                              color: MaterialStateProperty.all<
                                                Color
                                              >(Colors.white),
                                              cells: [
                                                DataCell(
                                                  InkWell(
                                                    onTap:
                                                        () => _showUserDetails(
                                                          user,
                                                        ),
                                                    child: Container(
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                            vertical: 8,
                                                          ),
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          Text(
                                                            '${user['firstname']} ${user['lastname']}',
                                                            style: TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              fontSize: 14,
                                                              color:
                                                                  Colors
                                                                      .black87,
                                                            ),
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            maxLines: 1,
                                                          ),
                                                          SizedBox(height: 4),
                                                          Row(
                                                            children: [
                                                              Icon(
                                                                Icons
                                                                    .location_on,
                                                                size: 14,
                                                                color:
                                                                    Colors.grey,
                                                              ),
                                                              SizedBox(
                                                                width: 2,
                                                              ),
                                                              Expanded(
                                                                child: Text(
                                                                  '${user['barangay']}, ${user['city']}',
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        12,
                                                                    color:
                                                                        Colors
                                                                            .grey,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w400,
                                                                  ),
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  maxLines: 1,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  InkWell(
                                                    onTap:
                                                        () => _showUserDetails(
                                                          user,
                                                        ),
                                                    child: Container(
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                            vertical: 8,
                                                          ),
                                                      child: Text(
                                                        user['role'] == '1'
                                                            ? 'Admin'
                                                            : 'User',
                                                        style: TextStyle(
                                                          color:
                                                              user['role'] ==
                                                                      '1'
                                                                  ? Colors.red
                                                                  : Colors.blue,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          fontSize: 13,
                                                        ),
                                                        textAlign:
                                                            TextAlign.left,
                                                        overflow:
                                                            TextOverflow
                                                                .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  InkWell(
                                                    onTap:
                                                        () => _showUserDetails(
                                                          user,
                                                        ),
                                                    child: Container(
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                            vertical: 8,
                                                          ),
                                                      child: Text(
                                                        user['status'] ==
                                                                'verified'
                                                            ? 'Verified'
                                                            : 'Pending',
                                                        style: TextStyle(
                                                          color:
                                                              user['status'] ==
                                                                      'verified'
                                                                  ? Colors.green
                                                                  : Colors
                                                                      .orange,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          fontSize: 13,
                                                        ),
                                                        textAlign:
                                                            TextAlign.left,
                                                        overflow:
                                                            TextOverflow
                                                                .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          }).toList(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
