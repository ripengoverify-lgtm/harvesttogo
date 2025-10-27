import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../mysql_auth_service.dart';
import 'user_distri.dart'; // Add this import at the top

class DistriTrackingPage extends StatefulWidget {
  const DistriTrackingPage({super.key});

  @override
  State<DistriTrackingPage> createState() => _DistriTrackingPageState();
}

class _DistriTrackingPageState extends State<DistriTrackingPage> {
  // For month/year filter
  int? tempMonth;
  int? tempYear;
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

  List<dynamic> distributions = [];
  List<dynamic> farmers = [];
  List<dynamic> items = [];
  String searchTerm = '';
  String? dateFrom;
  String? dateTo;
  String? selectedUserId;
  String? selectedBarangay;
  String? selectedItem;
  bool loading = false;
  String timeFilter = 'This Week'; // Default filter state
  int? selectedMonth; // For display in filter chip
  int? selectedYear; // For display in filter chip

  // Modal form controllers
  int? selectedFarmerId;
  int? selectedBarangayId; // Store barangay ID instead of name
  bool isBarangayEditable = false; // Track if barangay field should be editable
  String barangay = '';
  final farmerNameCtrl = TextEditingController();
  final barangayCtrl = TextEditingController();
  final supportTypeCtrl = TextEditingController();
  final quantityCtrl = TextEditingController();
  final remarksCtrl = TextEditingController();
  final dateGivenCtrl = TextEditingController();
  final givenByCtrl = TextEditingController();

  // Barangay data from API
  List<String> availableBarangays = [];
  Map<String, int> barangayNameToId = {}; // Map barangay name to ID
  final Map<String, List<String>> barangayData = {'Silang': []};

  // Get current user info
  String get currentUserName {
    final userData = MySQLAuthService.userData;
    if (userData != null) {
      return "${userData['firstname'] ?? ''} ${userData['lastname'] ?? ''}"
          .trim();
    }
    return 'Admin';
  }

  int get currentUserId {
    final userData = MySQLAuthService.userData;
    if (userData != null && userData['id'] != null) {
      return int.tryParse(userData['id'].toString()) ?? 1;
    }
    return 1;
  }

  // Helper to get date range for filter
  Map<String, String> getDateRangeForFilter(String filter) {
    final now = DateTime.now();
    if (filter == 'This Week') {
      final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
      final endOfWeek = startOfWeek.add(const Duration(days: 6));
      return {
        'date_from': startOfWeek.toIso8601String().split('T').first,
        'date_to': endOfWeek.toIso8601String().split('T').first,
      };
    } else if (filter == 'This Month') {
      final startOfMonth = DateTime(now.year, now.month, 1);
      final endOfMonth = DateTime(now.year, now.month + 1, 0);
      return {
        'date_from': startOfMonth.toIso8601String().split('T').first,
        'date_to': endOfMonth.toIso8601String().split('T').first,
      };
    } else if (filter == 'This Year') {
      final startOfYear = DateTime(now.year, 1, 1);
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
    _fetchBarangays();
    fetchFarmers();
    fetchItems();
    // Default: show this week
    final range = getDateRangeForFilter(timeFilter);
    fetchDistributions(from: range['date_from'], to: range['date_to']);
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

            // Store barangay ID mapping
            barangayNameToId = {};
            for (var item in data['data']) {
              barangayNameToId[item['barangay_name']] = item['id'];
            }

            barangayData['Silang'] = availableBarangays;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching barangays: $e');
      setState(() {
        availableBarangays = [];
        barangayNameToId = {};
        barangayData['Silang'] = [];
      });
    }
  }

  @override
  void dispose() {
    farmerNameCtrl.dispose();
    supportTypeCtrl.dispose();
    quantityCtrl.dispose();
    remarksCtrl.dispose();
    dateGivenCtrl.dispose();
    givenByCtrl.dispose();
    super.dispose();
  }

  Future<void> fetchDistributions({
    String? from,
    String? to,
    String? userId,
    String? barangayFilter,
    String? itemFilter,
  }) async {
    setState(() => loading = true);
    try {
      var params = <String, String>{};
      if (from != null && from.isNotEmpty) params['date_from'] = from;
      if (to != null && to.isNotEmpty) params['date_to'] = to;
      if (userId != null && userId.isNotEmpty) params['user_id'] = userId;
      if (barangayFilter != null && barangayFilter.isNotEmpty)
        params['barangay'] = barangayFilter;
      if (itemFilter != null && itemFilter.isNotEmpty)
        params['item'] = itemFilter;
      // Use new PHP endpoint structure
      var uri = Uri.https(
        'harvesttogo.is-great.org',
        '/back/get/get_distributions.php',
        params,
      );
      var res = await http.get(uri);
      var data = jsonDecode(res.body);
      if (data['success'] == true) {
        List<dynamic> distributionsList = data['distributions'];
        // Sort by distribution_id descending (latest/highest ID first)
        distributionsList.sort((a, b) {
          int idA = int.tryParse(a['distribution_id']?.toString() ?? '0') ?? 0;
          int idB = int.tryParse(b['distribution_id']?.toString() ?? '0') ?? 0;
          return idB.compareTo(idA); // Descending order
        });
        setState(() => distributions = distributionsList);
      }
    } catch (e) {
      setState(() => distributions = []);
    }
    setState(() => loading = false);
  }

  Future<void> fetchFarmers() async {
    try {
      // Use new endpoint that includes both database users and custom farmers
      var uri = Uri.https('harvesttogo.is-great.org', '/back/get/get_all_farmers.php');
      var res = await http.get(uri);
      var data = jsonDecode(res.body);
      if (data['status'] == 'success') {
        setState(() => farmers = data['users']);
      }
    } catch (e) {
      print('Error fetching farmers: $e');
      setState(() => farmers = []);
    }
  }

  Future<void> fetchItems() async {
    try {
      var uri = Uri.https('harvesttogo.is-great.org', '/back/get/get_items.php');
      var res = await http.get(uri);
      var data = jsonDecode(res.body);
      if (data['success'] == true) {
        setState(() => items = data['items']);
      }
    } catch (e) {
      setState(() => items = []);
    }
  }

  Future<void> addDistribution(Map<String, dynamic> formData) async {
    try {
      print('=== SENDING DISTRIBUTION DATA ===');
      print('Farmer ID: ${formData['farmer_id']}');
      print('Custom Farmer Name: ${formData['custom_farmer_name']}');
      print('Custom Barangay ID: ${formData['custom_barangay_id']}');
      print('Support Type: ${formData['support_type']}');
      print('=================================');

      var uri = Uri.https('harvesttogo.is-great.org', '/back/add/add_distribution.php');
      var res = await http.post(
        uri,
        body: jsonEncode(formData),
        headers: {'Content-Type': 'application/json'},
      );

      print('=== SERVER RESPONSE ===');
      print(res.body);
      print('=======================');

      var result = jsonDecode(res.body);

      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Distribution saved! Barangay: ${result['barangay_saved'] ?? 'N/A'}',
            ),
            backgroundColor: Color(0xFF347928),
            duration: Duration(seconds: 3),
          ),
        );
        // Preserve current filters when refreshing after adding
        final range = getDateRangeForFilter(timeFilter);
        fetchDistributions(
          from: dateFrom ?? range['date_from'],
          to: dateTo ?? range['date_to'],
          userId: selectedUserId,
          barangayFilter: selectedBarangay,
          itemFilter: selectedItem,
        );
        fetchItems(); // Refresh items list
        fetchFarmers(); // Refresh farmers list to include new custom farmer
      } else {
        throw Exception(result['message'] ?? 'Failed to save distribution');
      }
    } catch (e) {
      print('ERROR: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving distribution: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void showAddDistributionModal() {
    selectedFarmerId = null;
    selectedBarangayId = null;
    isBarangayEditable = false; // Start with non-editable barangay
    barangay = '';
    farmerNameCtrl.clear();
    barangayCtrl.clear();
    supportTypeCtrl.clear();
    quantityCtrl.clear();
    remarksCtrl.clear();
    dateGivenCtrl.clear();
    givenByCtrl.clear();

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, setModalState) => Dialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 600),
                    child: Container(
                      width: MediaQuery.of(context).size.width * 0.95,
                      padding: EdgeInsets.all(20),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Add Distribution Record',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => Navigator.pop(context),
                                      icon: Icon(
                                        Icons.close,
                                        color: Color(0xFF347928),
                                        size: 18,
                                      ),
                                      label: Text(
                                        'Close',
                                        style: TextStyle(
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8),
                                Container(
                                  height: 3,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: Color(0xFF347928),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 16),

                            // Farmer Autocomplete (searchable & typable)
                            Autocomplete<Map<String, dynamic>>(
                              optionsBuilder: (
                                TextEditingValue textEditingValue,
                              ) {
                                final farmersList =
                                    farmers.cast<Map<String, dynamic>>();
                                if (textEditingValue.text.isEmpty) {
                                  return farmersList;
                                }
                                return farmersList.where((farmer) {
                                  final name =
                                      '${farmer['firstname']} ${farmer['lastname']}'
                                          .toLowerCase();
                                  return name.contains(
                                    textEditingValue.text.toLowerCase(),
                                  );
                                });
                              },
                              displayStringForOption: (
                                Map<String, dynamic> farmer,
                              ) {
                                return '${farmer['firstname']} ${farmer['lastname']}';
                              },
                              onSelected: (Map<String, dynamic> farmer) {
                                // Handle both database users (has user_id) and custom farmers (user_id is null)
                                selectedFarmerId =
                                    farmer['user_id'] != null
                                        ? int.tryParse(
                                          farmer['user_id'].toString(),
                                        )
                                        : null;
                                setModalState(() {
                                  barangay = farmer['barangay'] ?? '';
                                  barangayCtrl.text = barangay;
                                  // Store barangay_id from farmer data
                                  selectedBarangayId =
                                      farmer['barangay_id'] != null
                                          ? int.tryParse(
                                            farmer['barangay_id'].toString(),
                                          )
                                          : null;
                                  farmerNameCtrl.text =
                                      '${farmer['firstname']} ${farmer['lastname']}';
                                  // Farmer selected from dropdown - barangay is NOT editable
                                  isBarangayEditable = false;
                                });
                              },
                              fieldViewBuilder: (
                                context,
                                controller,
                                focusNode,
                                onEditingComplete,
                              ) {
                                // Sync with farmerNameCtrl when manually typing
                                if (farmerNameCtrl.text.isEmpty &&
                                    controller.text.isNotEmpty) {
                                  farmerNameCtrl.text = controller.text;
                                }
                                return TextFormField(
                                  controller: controller,
                                  focusNode: focusNode,
                                  onEditingComplete: onEditingComplete,
                                  onChanged: (value) {
                                    farmerNameCtrl.text = value;
                                    // Check if typed name matches any existing farmer
                                    final matchedFarmer = farmers
                                        .cast<Map<String, dynamic>?>()
                                        .firstWhere(
                                          (f) =>
                                              '${f!['firstname']} ${f['lastname']}'
                                                  .toLowerCase() ==
                                              value.toLowerCase(),
                                          orElse: () => null,
                                        );
                                    if (matchedFarmer != null) {
                                      // Matched existing farmer - barangay NOT editable
                                      selectedFarmerId =
                                          matchedFarmer['user_id'] != null
                                              ? int.tryParse(
                                                matchedFarmer['user_id']
                                                    .toString(),
                                              )
                                              : null;
                                      setModalState(() {
                                        barangay =
                                            matchedFarmer['barangay'] ?? '';
                                        barangayCtrl.text = barangay;
                                        selectedBarangayId =
                                            matchedFarmer['barangay_id'] != null
                                                ? int.tryParse(
                                                  matchedFarmer['barangay_id']
                                                      .toString(),
                                                )
                                                : null;
                                        isBarangayEditable =
                                            false; // Existing farmer - barangay locked
                                      });
                                    } else {
                                      // Custom name - barangay IS editable
                                      selectedFarmerId = null;
                                      setModalState(() {
                                        isBarangayEditable =
                                            true; // New custom farmer - barangay can be selected
                                      });
                                    }
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Farmer Name *',
                                    hintText: 'Type or select farmer name',
                                    helperText:
                                        'Type a new name to create custom entry',
                                    helperStyle: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey[600],
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    labelStyle: TextStyle(
                                      color: Color(0xFF347928),
                                    ),
                                    suffixIcon: Icon(
                                      Icons.search,
                                      color: Color(0xFF347928),
                                    ),
                                  ),
                                );
                              },
                              optionsViewBuilder: (
                                context,
                                onSelected,
                                options,
                              ) {
                                return Align(
                                  alignment: Alignment.topLeft,
                                  child: Material(
                                    elevation: 4,
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      constraints: BoxConstraints(
                                        maxHeight: 200,
                                        maxWidth: 400,
                                      ),
                                      child: ListView.builder(
                                        padding: EdgeInsets.zero,
                                        itemCount: options.length,
                                        itemBuilder: (context, index) {
                                          final farmer = options.elementAt(
                                            index,
                                          );
                                          final farmerName =
                                              '${farmer['firstname']} ${farmer['lastname']}';
                                          final farmerBarangay =
                                              farmer['barangay'] ??
                                              'No barangay';
                                          return ListTile(
                                            dense: true,
                                            title: Text(
                                              farmerName,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            subtitle: Text(
                                              farmerBarangay,
                                              style: TextStyle(fontSize: 12),
                                            ),
                                            leading: CircleAvatar(
                                              backgroundColor: Color(
                                                0xFF347928,
                                              ),
                                              radius: 16,
                                              child: Text(
                                                farmerName[0].toUpperCase(),
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),
                                            onTap: () => onSelected(farmer),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            SizedBox(height: 12),

                            // Barangay (editable only for NEW custom entries, locked for existing farmers)
                            isBarangayEditable
                                ? DropdownButtonFormField<String>(
                                  value:
                                      barangayCtrl.text.isEmpty
                                          ? null
                                          : barangayCtrl.text,
                                  decoration: InputDecoration(
                                    labelText: 'Barangay *',
                                    hintText: 'Select barangay',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    labelStyle: TextStyle(
                                      color: Color(0xFF347928),
                                    ),
                                    helperText:
                                        'Required for custom farmer entry',
                                    helperStyle: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                  menuMaxHeight:
                                      250, // Limits to ~5 items visible
                                  items:
                                      availableBarangays.map((String brgy) {
                                        return DropdownMenuItem<String>(
                                          value: brgy,
                                          child: Text(brgy),
                                        );
                                      }).toList(),
                                  onChanged: (String? value) {
                                    setModalState(() {
                                      barangay = value ?? '';
                                      barangayCtrl.text = barangay;
                                      // Store barangay ID from the name-to-ID mapping
                                      selectedBarangayId =
                                          value != null
                                              ? barangayNameToId[value]
                                              : null;
                                    });
                                  },
                                )
                                : TextFormField(
                                  readOnly: true,
                                  controller: barangayCtrl,
                                  decoration: InputDecoration(
                                    labelText: 'Barangay',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    labelStyle: TextStyle(
                                      color: Color(0xFF347928),
                                    ),
                                    filled: true,
                                    fillColor: Colors.grey[100],
                                    helperText:
                                        'Auto-filled from selected farmer',
                                    helperStyle: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ),
                            SizedBox(height: 12),

                            // Support Type - Searchable Autocomplete
                            Autocomplete<String>(
                              optionsBuilder: (
                                TextEditingValue textEditingValue,
                              ) {
                                if (textEditingValue.text.isEmpty) {
                                  return items.map(
                                    (item) => item['name'].toString(),
                                  );
                                }
                                return items
                                    .map((item) => item['name'].toString())
                                    .where((String option) {
                                      return option.toLowerCase().contains(
                                        textEditingValue.text.toLowerCase(),
                                      );
                                    });
                              },
                              onSelected: (String selection) {
                                supportTypeCtrl.text = selection;
                              },
                              fieldViewBuilder: (
                                context,
                                controller,
                                focusNode,
                                onEditingComplete,
                              ) {
                                // Sync with supportTypeCtrl
                                if (supportTypeCtrl.text.isEmpty &&
                                    controller.text.isNotEmpty) {
                                  supportTypeCtrl.text = controller.text;
                                }
                                return TextFormField(
                                  controller: controller,
                                  focusNode: focusNode,
                                  onEditingComplete: onEditingComplete,
                                  textCapitalization: TextCapitalization.words,
                                  onChanged: (value) {
                                    supportTypeCtrl.text = value;
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Support Type *',
                                    hintText: 'Type or select support type',
                                    helperText:
                                        'Select from existing or type new',
                                    helperStyle: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey[600],
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    labelStyle: TextStyle(
                                      color: Color(0xFF347928),
                                    ),
                                    suffixIcon: Icon(
                                      Icons.arrow_drop_down,
                                      color: Color(0xFF347928),
                                    ),
                                  ),
                                );
                              },
                              optionsViewBuilder: (
                                context,
                                onSelected,
                                options,
                              ) {
                                return Align(
                                  alignment: Alignment.topLeft,
                                  child: Material(
                                    elevation: 4,
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      constraints: BoxConstraints(
                                        maxHeight: 250,
                                        maxWidth: 400,
                                      ),
                                      child: ListView.builder(
                                        padding: EdgeInsets.zero,
                                        itemCount: options.length,
                                        itemBuilder: (context, index) {
                                          final option = options.elementAt(
                                            index,
                                          );
                                          return ListTile(
                                            dense: true,
                                            title: Text(
                                              option,
                                              style: TextStyle(fontSize: 14),
                                            ),
                                            leading: Icon(
                                              Icons.inventory_2,
                                              size: 18,
                                              color: Color(0xFF347928),
                                            ),
                                            onTap: () => onSelected(option),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            SizedBox(height: 12),

                            // Quantity
                            TextFormField(
                              controller: quantityCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Quantity *',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                labelStyle: TextStyle(color: Color(0xFF347928)),
                              ),
                            ),
                            SizedBox(height: 12),

                            // Remarks
                            TextFormField(
                              controller: remarksCtrl,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: 'Remarks',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                labelStyle: TextStyle(color: Color(0xFF347928)),
                              ),
                            ),
                            SizedBox(height: 12),

                            // Date Given
                            TextFormField(
                              controller: dateGivenCtrl,
                              readOnly: true,
                              decoration: InputDecoration(
                                labelText: 'Date Given *',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                labelStyle: TextStyle(color: Color(0xFF347928)),
                                suffixIcon: Icon(
                                  Icons.calendar_today,
                                  color: Color(0xFF347928),
                                ),
                              ),
                              onTap: () async {
                                FocusScope.of(
                                  context,
                                ).requestFocus(FocusNode());
                                var picked = await showDatePicker(
                                  context: context,
                                  initialDate: DateTime.now(),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  // Format as "October 19, 2025"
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
                                  final month = months[picked.month];
                                  final day = picked.day;
                                  final year = picked.year;
                                  dateGivenCtrl.text = '$month $day, $year';
                                }
                              },
                            ),
                            SizedBox(height: 12),

                            // Given By (empty by default, optional)
                            TextFormField(
                              controller: givenByCtrl,
                              decoration: InputDecoration(
                                labelText: 'Given By (Optional)',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                labelStyle: TextStyle(color: Color(0xFF347928)),
                                hintText: 'Leave empty to use current user',
                                hintStyle: TextStyle(
                                  color: Colors.grey[500],
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            SizedBox(height: 20),

                            // Action Buttons
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: Text(
                                    'Cancel',
                                    style: TextStyle(color: Colors.grey[600]),
                                  ),
                                ),
                                SizedBox(width: 12),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Color(
                                      0xFF347928,
                                    ), // Green background
                                    foregroundColor: Color(
                                      0xFFFFEB3B,
                                    ), // Yellow text
                                    side: BorderSide(
                                      color: Color(0xFFFFEB3B),
                                      width: 2,
                                    ), // Yellow border
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 12,
                                    ),
                                  ),
                                  onPressed: () async {
                                    // Validate required fields
                                    if (farmerNameCtrl.text.isEmpty ||
                                        supportTypeCtrl.text.isEmpty ||
                                        quantityCtrl.text.isEmpty ||
                                        dateGivenCtrl.text.isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Please fill all required fields',
                                          ),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                      return;
                                    }

                                    // Validate custom farmer name has at least 2 words (first + last name)
                                    // Only validate if it's a NEW custom entry (not in farmers list)
                                    final existingFarmer = farmers
                                        .cast<Map<String, dynamic>?>()
                                        .firstWhere(
                                          (f) =>
                                              '${f!['firstname']} ${f['lastname']}'
                                                  .toLowerCase() ==
                                              farmerNameCtrl.text
                                                  .trim()
                                                  .toLowerCase(),
                                          orElse: () => null,
                                        );

                                    if (selectedFarmerId == null &&
                                        existingFarmer == null) {
                                      // This is a brand new custom farmer - validate name format
                                      final nameParts = farmerNameCtrl.text
                                          .trim()
                                          .split(' ');
                                      if (nameParts.length < 2 ||
                                          nameParts.any(
                                            (part) => part.isEmpty,
                                          )) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Please enter full name (First and Last name)',
                                            ),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                        return;
                                      }
                                    }

                                    // Validate barangay is selected when using NEW custom farmer entry
                                    // (Existing custom farmers from dropdown already have barangay)
                                    if (selectedFarmerId == null &&
                                        existingFarmer == null &&
                                        barangayCtrl.text.isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Please select a barangay for custom farmer entry',
                                          ),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                      return;
                                    }

                                    var formData = {
                                      'farmer_id':
                                          selectedFarmerId, // null if custom name
                                      'custom_farmer_name':
                                          selectedFarmerId == null
                                              ? farmerNameCtrl.text.trim()
                                              : null,
                                      // Send barangay ID if it exists and we don't have a farmer_id
                                      'custom_barangay_id':
                                          (selectedFarmerId == null &&
                                                  selectedBarangayId != null)
                                              ? selectedBarangayId
                                              : null,
                                      'support_type': supportTypeCtrl.text,
                                      'quantity':
                                          double.tryParse(quantityCtrl.text) ??
                                          0,
                                      'remarks': remarksCtrl.text,
                                      'date_given': dateGivenCtrl.text,
                                      'given_by':
                                          givenByCtrl.text.trim().isEmpty
                                              ? currentUserName
                                              : givenByCtrl.text.trim(),
                                      'current_user_id': currentUserId,
                                    };

                                    Navigator.pop(context);
                                    await addDistribution(formData);
                                  },
                                  child: Text('Save'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ),
    );
  }

  List<dynamic> get filteredDistributions {
    if (searchTerm.isEmpty) return distributions;
    return distributions.where((dist) {
      final farmer = dist['farmer_name']?.toString().toLowerCase() ?? '';
      final brgy = dist['barangay']?.toString().toLowerCase() ?? '';
      final support = dist['support_type']?.toString().toLowerCase() ?? '';
      return farmer.contains(searchTerm) ||
          brgy.contains(searchTerm) ||
          support.contains(searchTerm);
    }).toList();
  }

  void showFilterDialog() {
    String? tempUserId = selectedUserId;
    String? tempBarangay = selectedBarangay;
    String? tempItem = selectedItem;
    String? tempDateFrom = dateFrom;
    String? tempDateTo = dateTo;

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, setFilterState) => AlertDialog(
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Filter Records',
                        style: TextStyle(
                          color: Color(0xFF347928),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Container(
                        height: 3,
                        width: 60,
                        decoration: BoxDecoration(
                          color: Color(0xFF347928),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                  content: SingleChildScrollView(
                    child: Container(
                      width: MediaQuery.of(context).size.width * 0.85,
                      constraints: BoxConstraints(maxWidth: 400),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // User Filter
                          DropdownButtonFormField<String>(
                            value: tempUserId,
                            isExpanded: true,
                            items: [
                              DropdownMenuItem(
                                value: null,
                                child: Text('All Users'),
                              ),
                              ...farmers.map(
                                (f) => DropdownMenuItem(
                                  value: f['id'].toString(),
                                  child: Text(
                                    '${f['firstname']} ${f['lastname']}',
                                  ),
                                ),
                              ),
                            ],
                            onChanged:
                                (val) => setFilterState(() => tempUserId = val),
                            decoration: InputDecoration(
                              labelText: 'Filter by User',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              labelStyle: TextStyle(color: Color(0xFF347928)),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: Color(0xFF347928),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 16),

                          // Barangay Filter
                          DropdownButtonFormField<String>(
                            value: tempBarangay,
                            isExpanded: true,
                            items: [
                              DropdownMenuItem(
                                value: null,
                                child: Text('All Barangays'),
                              ),
                              ...barangayData['Silang']!.map(
                                (brgy) => DropdownMenuItem(
                                  value: brgy,
                                  child: Text(brgy),
                                ),
                              ),
                            ],
                            onChanged:
                                (val) =>
                                    setFilterState(() => tempBarangay = val),
                            decoration: InputDecoration(
                              labelText: 'Filter by Barangay',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              labelStyle: TextStyle(color: Color(0xFF347928)),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: Color(0xFF347928),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 16),

                          // Item Filter
                          DropdownButtonFormField<String>(
                            value: tempItem,
                            isExpanded: true,
                            items: [
                              DropdownMenuItem(
                                value: null,
                                child: Text('All Items'),
                              ),
                              ...items.map(
                                (item) => DropdownMenuItem(
                                  value: item['name'].toString(),
                                  child: Text(item['name'].toString()),
                                ),
                              ),
                            ],
                            onChanged:
                                (val) => setFilterState(() => tempItem = val),
                            decoration: InputDecoration(
                              labelText: 'Filter by Item',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              labelStyle: TextStyle(color: Color(0xFF347928)),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: Color(0xFF347928),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 16),

                          // Date Filter
                          Text(
                            'Filter by Date:',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: Color(0xFF347928),
                            ),
                          ),
                          SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  value: tempMonth,
                                  isExpanded: true,
                                  items: [
                                    DropdownMenuItem(
                                      value: null,
                                      child: Text('All Months'),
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
                                        ),
                                      ),
                                  ],
                                  onChanged:
                                      (val) =>
                                          setFilterState(() => tempMonth = val),
                                  decoration: InputDecoration(
                                    labelText: 'Month',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    labelStyle: TextStyle(
                                      color: Color(0xFF347928),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  value: tempYear,
                                  isExpanded: true,
                                  items: [
                                    DropdownMenuItem(
                                      value: null,
                                      child: Text('All Years'),
                                    ),
                                    for (
                                      int y = DateTime.now().year;
                                      y >= 2020;
                                      y--
                                    )
                                      DropdownMenuItem(
                                        value: y,
                                        child: Text(y.toString()),
                                      ),
                                  ],
                                  onChanged:
                                      (val) =>
                                          setFilterState(() => tempYear = val),
                                  decoration: InputDecoration(
                                    labelText: 'Year',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    labelStyle: TextStyle(
                                      color: Color(0xFF347928),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: Color(0xFF347928),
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
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        'Close',
                        style: TextStyle(color: Color(0xFF347928)),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          dateFrom = null;
                          dateTo = null;
                          selectedUserId = null;
                          selectedBarangay = null;
                          selectedItem = null;
                          selectedMonth = null;
                          selectedYear = null;
                        });
                        fetchDistributions(
                          from: dateFrom,
                          to: dateTo,
                          userId: selectedUserId,
                          barangayFilter: selectedBarangay,
                          itemFilter: selectedItem,
                        );
                        Navigator.pop(context);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: BorderSide(color: Colors.red),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Clear All',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF347928),
                        foregroundColor: Color(0xFFFCCD2A),
                        side: BorderSide(color: Color(0xFFFCCD2A), width: 2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          selectedUserId = tempUserId;
                          selectedBarangay = tempBarangay;
                          selectedItem = tempItem;
                          // Set date filters from month/year
                          if (tempMonth != null || tempYear != null) {
                            selectedMonth = tempMonth;
                            selectedYear = tempYear;
                            final year = tempYear ?? DateTime.now().year;
                            final month = tempMonth ?? 1;
                            final lastDay =
                                tempMonth != null
                                    ? DateTime(year, month + 1, 0).day
                                    : 31;
                            dateFrom =
                                tempMonth != null
                                    ? '$year-${month.toString().padLeft(2, '0')}-01'
                                    : '$year-01-01';
                            dateTo =
                                tempMonth != null
                                    ? '$year-${month.toString().padLeft(2, '0')}-$lastDay'
                                    : '$year-12-31';
                          } else {
                            selectedMonth = null;
                            selectedYear = null;
                            dateFrom = null;
                            dateTo = null;
                          }
                        });
                        fetchDistributions(
                          from: dateFrom,
                          to: dateTo,
                          userId: selectedUserId,
                          barangayFilter: selectedBarangay,
                          itemFilter: selectedItem,
                        );
                        Navigator.pop(context);
                      },
                      child: Text(
                        'Apply Filters',
                        style: TextStyle(
                          color: Color(0xFFFCCD2A),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
          ),
    );
  }

  // Responsive table widget
  Widget buildResponsiveTable(
    BuildContext context,
    List<Map<String, dynamic>> filteredDistributions,
  ) {
    // Always use the mobile-style card list for all screen sizes for consistent behavior
    return ListView.builder(
      itemCount: filteredDistributions.length,
      itemBuilder: (context, index) {
        final dist = filteredDistributions[index];
        return GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder:
                    (context) => UserDistriPage(
                      userId: dist['user_id'].toString(),
                      userName: dist['farmer_name'] ?? 'Unknown User',
                      distributionRecord: dist,
                    ),
              ),
            );
          },
          child: Card(
            margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dist['farmer_name'] ?? '-',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Color(0xFF347928),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 14,
                        color: Colors.grey[600],
                      ),
                      SizedBox(width: 4),
                      Text(
                        dist['barangay'] ?? '-',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      SizedBox(width: 16),
                      Icon(
                        Icons.inventory_2,
                        size: 14,
                        color: Colors.grey[600],
                      ),
                      SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          dist['support_type'] ?? '-',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 14,
                        color: Colors.grey[600],
                      ),
                      SizedBox(width: 4),
                      Text(
                        dist['date_given'] != null
                            ? formatDateOnly(dist['date_given'])
                            : '-',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      SizedBox(width: 16),
                      Icon(Icons.person, size: 14, color: Colors.grey[600]),
                      SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          dist['given_by'] ?? '-',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (dist['remarks'] != null &&
                      dist['remarks'].toString().isNotEmpty) ...[
                    SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.note, size: 14, color: Colors.grey[600]),
                        SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            dist['remarks'],
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[700],
                              fontStyle: FontStyle.italic,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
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

  @override
  Widget build(BuildContext context) {
    // Range is computed but not used yet - will be used in future updates
    final _ = getDateRangeForFilter(timeFilter);
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: AppBar(
        title: const Text(
          'Distribution Monitor',
          style: TextStyle(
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
      body: Container(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header section
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Distribution Records',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF347928),
                    ),
                  ),
                  SizedBox(height: 12),
                  // Search and filter row
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Color(0xFF347928).withOpacity(0.3),
                              width: 1.5,
                            ),
                          ),
                          child: TextField(
                            decoration: InputDecoration(
                              hintText:
                                  'Search farmer, barangay, or support type...',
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
                            onChanged:
                                (val) => setState(
                                  () => searchTerm = val.toLowerCase(),
                                ),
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
                          icon: Icon(Icons.filter_alt, color: Colors.white),
                          onPressed: showFilterDialog,
                          tooltip: 'Advanced Filters',
                        ),
                      ),
                    ],
                  ),
                  // Time filter dropdown
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        'Show:',
                        style: TextStyle(
                          color: Color(0xFF347928),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 8),
                      Container(
                        width: 150,
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Color(0xFF347928),
                            width: 1,
                          ),
                          color: Colors.white,
                        ),
                        child: DropdownButton<String>(
                          value: timeFilter,
                          isExpanded: true,
                          underline: SizedBox(),
                          items: [
                            DropdownMenuItem(
                              value: 'This Week',
                              child: Text('This Week'),
                            ),
                            DropdownMenuItem(
                              value: 'This Month',
                              child: Text('This Month'),
                            ),
                            DropdownMenuItem(
                              value: 'This Year',
                              child: Text('This Year'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => timeFilter = val);
                              final newRange = getDateRangeForFilter(val);
                              fetchDistributions(
                                from: newRange['date_from'],
                                to: newRange['date_to'],
                                userId: selectedUserId,
                                barangayFilter: selectedBarangay,
                                itemFilter: selectedItem,
                              );
                            }
                          },
                          style: TextStyle(
                            color: Color(0xFF347928),
                            fontSize: 14,
                          ),
                          dropdownColor: Colors.white,
                          icon: Icon(
                            Icons.arrow_drop_down,
                            color: Color(0xFF347928),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Active filters display
                  if (selectedMonth != null ||
                      selectedYear != null ||
                      selectedUserId != null ||
                      selectedBarangay != null ||
                      selectedItem != null) ...[
                    SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (selectedMonth != null || selectedYear != null)
                            Container(
                              margin: EdgeInsets.only(right: 8),
                              child: Chip(
                                label: Text(
                                  'Filter for: ${selectedMonth != null ? ['', 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][selectedMonth!] : 'All Months'} ${selectedYear ?? 'All Years'}',
                                  style: TextStyle(fontSize: 11),
                                ),
                                backgroundColor: Color(
                                  0xFF347928,
                                ).withAlpha(26),
                                deleteIcon: Icon(Icons.close, size: 14),
                                onDeleted: () {
                                  setState(() {
                                    selectedMonth = null;
                                    selectedYear = null;
                                    dateFrom = null;
                                    dateTo = null;
                                  });
                                  fetchDistributions(
                                    from: dateFrom,
                                    to: dateTo,
                                    userId: selectedUserId,
                                    barangayFilter: selectedBarangay,
                                    itemFilter: selectedItem,
                                  );
                                },
                              ),
                            ),
                          if (selectedUserId != null)
                            Container(
                              margin: EdgeInsets.only(right: 8),
                              child: Chip(
                                label: Text(
                                  'User: ${farmers.firstWhere((f) => f['id'].toString() == selectedUserId, orElse: () => {'firstname': 'Unknown', 'lastname': ''})['firstname']} ${farmers.firstWhere((f) => f['id'].toString() == selectedUserId, orElse: () => {'firstname': '', 'lastname': ''})['lastname']}'
                                      .trim(),
                                  style: TextStyle(fontSize: 11),
                                ),
                                backgroundColor: Color(
                                  0xFF347928,
                                ).withAlpha(26),
                                deleteIcon: Icon(Icons.close, size: 14),
                                onDeleted: () {
                                  setState(() => selectedUserId = null);
                                  fetchDistributions(
                                    from: dateFrom,
                                    to: dateTo,
                                    userId: selectedUserId,
                                    barangayFilter: selectedBarangay,
                                    itemFilter: selectedItem,
                                  );
                                },
                              ),
                            ),
                          if (selectedBarangay != null)
                            Container(
                              margin: EdgeInsets.only(right: 8),
                              child: Chip(
                                label: Text(
                                  'Barangay: $selectedBarangay',
                                  style: TextStyle(fontSize: 11),
                                ),
                                backgroundColor: Color(
                                  0xFF347928,
                                ).withAlpha(26),
                                deleteIcon: Icon(Icons.close, size: 14),
                                onDeleted: () {
                                  setState(() => selectedBarangay = null);
                                  fetchDistributions(
                                    from: dateFrom,
                                    to: dateTo,
                                    userId: selectedUserId,
                                    barangayFilter: selectedBarangay,
                                    itemFilter: selectedItem,
                                  );
                                },
                              ),
                            ),
                          if (selectedItem != null)
                            Container(
                              margin: EdgeInsets.only(right: 8),
                              child: Chip(
                                label: Text(
                                  'Item: $selectedItem',
                                  style: TextStyle(fontSize: 11),
                                ),
                                backgroundColor: Color(
                                  0xFF347928,
                                ).withAlpha(26),
                                deleteIcon: Icon(Icons.close, size: 14),
                                onDeleted: () {
                                  setState(() => selectedItem = null);
                                  fetchDistributions(
                                    from: dateFrom,
                                    to: dateTo,
                                    userId: selectedUserId,
                                    barangayFilter: selectedBarangay,
                                    itemFilter: selectedItem,
                                  );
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
            SizedBox(height: 16),
            // Table section
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
                ),
                child:
                    loading
                        ? Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF347928),
                          ),
                        )
                        : filteredDistributions.isEmpty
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
                                'No distribution records found.',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        )
                        : buildResponsiveTable(
                          context,
                          filteredDistributions.cast<Map<String, dynamic>>(),
                        ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: showAddDistributionModal,
        backgroundColor: Color(0xFF347928),
        tooltip: 'Add Distribution',
        child: Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
