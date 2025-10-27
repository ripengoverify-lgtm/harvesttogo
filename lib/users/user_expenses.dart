import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../header_section.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../mysql_auth_service.dart';
import 'expensereport.dart'; // <-- Add this import at the top

class ExpensePage extends StatefulWidget {
  const ExpensePage({super.key});

  @override
  State<ExpensePage> createState() => _ExpensePageState();
}

class _ExpensePageState extends State<ExpensePage> {
  // Only Banana and Papaya allowed
  final List<String> fruitCategories = ['Banana', '', 'Papaya'];

  // --- Fix: Add missing fields and controllers ---
  final TextEditingController _searchController = TextEditingController();
  int? selectedMonth;
  int? selectedYear;
  List<int> get availableMonths => List.generate(12, (i) => i + 1);
  List<int> get availableYears {
    // Example: get years from allExpenses
    final years =
        allExpenses
            .map((e) => DateTime.tryParse(e['date'] ?? '')?.year)
            .whereType<int>()
            .toSet()
            .toList();
    years.sort();
    return years;
  }

  List<Map<String, dynamic>> allExpenses = [];
  List<Map<String, dynamic>> get filteredExpenses {
    // Example filter: by search, month, year
    var list = allExpenses;
    if (_searchController.text.isNotEmpty) {
      list =
          list
              .where(
                (e) => (e['exp_cat'] ?? '').toString().toLowerCase().contains(
                  _searchController.text.toLowerCase(),
                ),
              )
              .toList();
    }
    if (selectedMonth != null) {
      list =
          list.where((e) {
            final date = DateTime.tryParse(e['date'] ?? '');
            return date != null && date.month == selectedMonth;
          }).toList();
    }
    if (selectedYear != null) {
      list =
          list.where((e) {
            final date = DateTime.tryParse(e['date'] ?? '');
            return date != null && date.year == selectedYear;
          }).toList();
    }
    return list;
  }

  List<Map<String, dynamic>> get filteredByMonthYear {
    if (selectedMonth == null || selectedYear == null) return allExpenses;
    return allExpenses.where((e) {
      final date = DateTime.tryParse(e['date'] ?? '');
      return date != null &&
          date.month == selectedMonth &&
          date.year == selectedYear;
    }).toList();
  }

  // --- Fix: Add missing methods ---
  Future<void> deleteExpense(int expenseId) async {
    final userId = MySQLAuthService.userData?['user_id'];
    if (userId == null) return;
    try {
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/delete/delete_expenses.php'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'expense_id': expenseId, 'user_id': userId}),
      );
      final res = jsonDecode(response.body);
      if (res['status'] == 'success') {
        await fetchExpenses();
      } else {
        // Optionally show error
      }
    } catch (e) {
      // Optionally handle error
    }
  }

  void editExpense(Map<String, dynamic> expense) async {
    try {
      final uri = Uri.parse('https://harvesttogo.is-great.org/back/edit/edit_expenses.php');
      final response = await http.post(
        uri,
        body: json.encode(expense),
        headers: {'Content-Type': 'application/json'},
      );

      final res = json.decode(response.body);
      if (res['status'] == 'success') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Expense updated successfully')),
          );
        }
        await fetchExpenses();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error updating expense: $e')));
      }
    }
  }

  Future<void> fetchExpenses([String? batchNameFilter]) async {
    final userId = MySQLAuthService.userData?['user_id'];
    if (userId == null) return;

    try {
      final queryParams = {
        'user_id': userId.toString(),
        if (batchNameFilter != null) 'batch_name': batchNameFilter,
      };

      final uri = Uri.parse(
        'https://harvesttogo.is-great.org/back/get/get_expenses.php',
      ).replace(queryParameters: queryParams);

      debugPrint('Fetching expenses from: $uri');
      final response = await http.get(uri);
      debugPrint('Fetching expenses response: ${response.body}');

      if (response.statusCode == 200) {
        final res = jsonDecode(response.body);
        if (res['status'] == 'success' && res['data'] is List) {
          final expenses = List<Map<String, dynamic>>.from(res['data']);

          // Create batch info from expenses
          Map<String, Map<String, dynamic>> batchMap = {};

          for (var expense in expenses) {
            final batchName = expense['batch_name']?.toString();
            if (batchName != null && batchName.isNotEmpty) {
              // If we haven't stored this batch's info yet
              if (!batchMap.containsKey(batchName)) {
                final date =
                    DateTime.tryParse(expense['date'] ?? '') ?? DateTime.now();
                batchMap[batchName] = {
                  'name': batchName,
                  'batch_name': batchName,
                  'fruit_cat': expense['fruit_cat'],
                  'date': expense['date'],
                  'month': DateFormat('MMMM').format(date),
                  'year': date.year.toString(),
                  'day': date.day.toString(),
                };
              }
            }
          }
          for (final batchName in batchMap.keys) {
            try {
              final batchResp = await http.get(
                Uri.parse(
                  'https://harvesttogo.is-great.org/back/get/get_batch.php?batch_name=$batchName',
                ),
              );
              if (batchResp.statusCode == 200) {
                final batchRes = jsonDecode(batchResp.body);
                if (batchRes['status'] == 'success') {
                  Map<String, dynamic>? batchData;

                  // Try to get batch data from different possible response structures
                  if (batchRes['data'] != null && batchRes['data'] is Map) {
                    batchData = batchRes['data'];
                  } else if (batchRes['batches'] != null &&
                      batchRes['batches'] is List &&
                      batchRes['batches'].isNotEmpty) {
                    batchData = batchRes['batches'][0];
                  }

                  if (batchData != null) {
                    String batchName = '';
                    if (batchData['name'] != null &&
                        batchData['name'].toString().isNotEmpty) {
                      batchName = batchData['name'].toString();
                    } else if (batchData['batch_name'] != null &&
                        batchData['batch_name'].toString().isNotEmpty) {
                      batchName = batchData['batch_name'].toString();
                    }

                    final date = DateTime(
                      int.parse(
                        batchData['year']?.toString() ??
                            DateTime.now().year.toString(),
                      ),
                      getMonthNumber(batchData['month']?.toString() ?? '1'),
                      int.tryParse(batchData['day']?.toString() ?? '1') ?? 1,
                    );

                    batchMap[batchName] = {
                      'name': batchName,
                      'batch_name': batchName,
                      'fruit_cat':
                          batchData['fruit'] != null
                              ? fruitIntToName(batchData['fruit'])
                              : '',
                      'date': DateFormat('yyyy-MM-dd').format(date),
                      'month': DateFormat('MMMM').format(date),
                      'year': date.year.toString(),
                      'day': date.day.toString(),
                    };
                  }
                }
              }
            } catch (_) {
              debugPrint('Error fetching batch info for batch $batchName');
            }
          }
          setState(() {
            allExpenses = expenses;
            batchInfoMap = batchMap;
          });
          debugPrint('Updated expenses: ${expenses.length}');
          debugPrint('Updated batch info: ${batchMap.keys.join(', ')}');
        } else {
          debugPrint(
            'Invalid response format: ${res['status']} / ${res['data'].runtimeType}',
          );
        }
      } else {
        debugPrint('Error status code: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching expenses: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    fetchExpenses();
  }

  Future<void> _addBatchAndExpense() async {
    final formKey = GlobalKey<FormState>();
    final TextEditingController expenseNameController = TextEditingController();
    final TextEditingController expenseAmountController =
        TextEditingController();
    final TextEditingController batchNameController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    String? selectedFruit =
        fruitCategories.isNotEmpty ? fruitCategories.first : null;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Add Batch',
                    style: TextStyle(
                      color: Color(0xFF347928),
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Roboto',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(height: 2, color: Color(0xFF347928)),
                ],
              ),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: batchNameController,
                        decoration: InputDecoration(
                          labelText: 'Batch Name',
                          labelStyle: const TextStyle(color: Color(0xFF347928)),
                          enabledBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedErrorBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        validator:
                            (val) =>
                                val == null || val.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        decoration: InputDecoration(
                          labelText: 'Fruit Category',
                          labelStyle: const TextStyle(color: Color(0xFF347928)),
                          enabledBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        initialValue: selectedFruit,
                        items:
                            fruitCategories
                                .map(
                                  (fruit) => DropdownMenuItem(
                                    value: fruit,
                                    child: Text(fruit),
                                  ),
                                )
                                .toList(),
                        onChanged: (val) => setState(() => selectedFruit = val),
                        validator:
                            (val) =>
                                val == null || val.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                            builder: (context, child) {
                              return Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: const ColorScheme.light(
                                    primary: Color(0xFF347928),
                                    onPrimary: Color(0xFFFCCD2A),
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null)
                            setState(() => selectedDate = picked);
                        },
                        child: AbsorbPointer(
                          child: TextFormField(
                            decoration: InputDecoration(
                              labelText: 'Date',
                              labelStyle: const TextStyle(
                                color: Color(0xFF347928),
                              ),
                              suffixIcon: const Icon(
                                Icons.calendar_today,
                                color: Color(0xFF347928),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderSide: const BorderSide(
                                  color: Color(0xFF347928),
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide: const BorderSide(
                                  color: Color(0xFF347928),
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            controller: TextEditingController(
                              text: DateFormat(
                                'yyyy-MM-dd',
                              ).format(selectedDate),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Add Expense Information',
                            style: TextStyle(
                              color: Color(0xFF347928),
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Roboto',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(height: 2, color: Color(0xFF347928)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: expenseNameController,
                        decoration: InputDecoration(
                          labelText: 'Expense Name',
                          labelStyle: const TextStyle(color: Color(0xFF347928)),
                          enabledBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedErrorBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        validator:
                            (val) =>
                                val == null || val.isEmpty
                                    ? 'Expense name is required'
                                    : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: expenseAmountController,
                        decoration: InputDecoration(
                          labelText: 'Amount',
                          labelStyle: const TextStyle(color: Color(0xFF347928)),
                          enabledBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedErrorBorder: OutlineInputBorder(
                            borderSide: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          prefixText: '₱ ',
                          prefixStyle: const TextStyle(
                            color: Color(0xFF347928),
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (val) {
                          if (val == null || val.isEmpty) return 'Required';
                          return double.tryParse(val) == null
                              ? 'Invalid number'
                              : null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF347928),
                    foregroundColor: const Color(0xFFFCCD2A),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Roboto',
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(
                        color: Color(0xFFFCCD2A),
                        width: 1.5,
                      ),
                    ),
                  ),
                  onPressed: () async {
                    if (formKey.currentState!.validate()) {
                      final userIdRaw = MySQLAuthService.userData?['user_id'];
                      final userId =
                          (userIdRaw is int)
                              ? userIdRaw
                              : int.tryParse(userIdRaw?.toString() ?? '');
                      if (userId == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('User not logged in')),
                        );
                        return;
                      }
                      // Validate required fields
                      if (selectedFruit?.isEmpty ?? true) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please select a fruit category'),
                          ),
                        );
                        return;
                      }

                      final batchName = batchNameController.text.trim();
                      if (batchName.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter a batch name'),
                          ),
                        );
                        return;
                      }

                      final treeName = expenseNameController.text.trim();
                      if (treeName.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter a tree name'),
                          ),
                        );
                        return;
                      }

                      if (selectedFruit == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please select a fruit category'),
                          ),
                        );
                        return;
                      }

                      // Create batch with proper name
                      final enteredBatchName = batchNameController.text.trim();
                      final currentDate = DateTime.now();

                      // Format date components
                      final monthName = DateFormat('MMMM').format(currentDate);
                      final year = currentDate.year;

                      debugPrint('Debug values before creating batch data:');
                      debugPrint('enteredBatchName: $enteredBatchName');
                      debugPrint('selectedFruit: $selectedFruit');
                      debugPrint('monthName: $monthName');
                      debugPrint('year: $year');
                      debugPrint('userId: $userId');

                      // Create batch data
                      final batchData = {
                        'name': enteredBatchName,
                        'fruit':
                            selectedFruit != null
                                ? fruitNameToInt(selectedFruit!)
                                : null,
                        'month': monthName,
                        'year': year.toString(),
                        'user_id': userId,
                        'day': currentDate.day.toString(),
                      };
                      try {
                        // Debug: Print the data being sent
                        debugPrint(
                          'Sending batch data: ${jsonEncode(batchData)}',
                        );

                        // First create the batch and get its ID
                        final batchResponse = await http.post(
                          Uri.parse(
                            'https://harvesttogo.is-great.org/back/add/add_batch.php',
                          ),
                          headers: {'Content-Type': 'application/json'},
                          body: jsonEncode(batchData),
                        );

                        // Debug: Print the response
                        debugPrint(
                          'Response from server: ${batchResponse.body}',
                        );

                        final batchResult = jsonDecode(batchResponse.body);
                        if (!batchResult['success']) {
                          throw Exception(
                            batchResult['error'] ?? 'Failed to create batch',
                          );
                        }

                        // Create expense for the tree
                        final expenseData = {
                          'user_id': userId,
                          'exp_cat': expenseNameController.text.trim(),
                          'fruit_cat': selectedFruit,
                          'price':
                              double.tryParse(
                                expenseAmountController.text.trim(),
                              ) ??
                              0.00,
                          'date': DateFormat('yyyy-MM-dd').format(currentDate),
                          'batch_name': enteredBatchName,
                        };

                        debugPrint(
                          'Sending expense data: ${jsonEncode(expenseData)}',
                        );

                        final expenseResponse = await http.post(
                          Uri.parse('https://harvesttogo.is-great.org/back/expenses.php'),
                          headers: {'Content-Type': 'application/json'},
                          body: jsonEncode(expenseData),
                        );

                        debugPrint(
                          'Expense response from server: ${expenseResponse.body}',
                        );

                        final expenseResult = jsonDecode(expenseResponse.body);

                        if (expenseResult['status'] == 'success') {
                          // Create a formatted date string
                          final formattedDate = DateFormat(
                            'MMMM d, yyyy',
                          ).format(currentDate);
                          final formattedBatchName =
                              '$enteredBatchName ($formattedDate)';

                          batchInfoMap[enteredBatchName] = {
                            'name': formattedBatchName,
                            'batch_name': formattedBatchName,
                            'fruit_cat': selectedFruit,
                            'date': DateFormat(
                              'yyyy-MM-dd',
                            ).format(currentDate),
                            'month': monthName,
                            'year': year.toString(),
                            'day': currentDate.day.toString(),
                          };

                          if (!mounted) return;

                          // Close the dialog first
                          Navigator.pop(context);

                          // Refresh the data to update the UI
                          await fetchExpenses();

                          // Check if still mounted before showing snackbar
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Batch and expense added successfully',
                              ),
                            ),
                          );
                        } else {
                          if (!mounted) return;
                          throw Exception(
                            expenseResult['message'] ?? 'Failed to add tree',
                          );
                        }
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: ${e.toString()}')),
                        );
                      }
                    }
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Remove orphaned widget code and duplicate modals below

  // This method is referenced, keep it (was flagged as unused)

  Future<void> addExpense(Map<String, dynamic> expense) async {
    // Prepare expense data to match PHP backend requirements
    final userIdRaw = expense['user_id'];
    final userId =
        (userIdRaw is int)
            ? userIdRaw
            : int.tryParse(userIdRaw?.toString() ?? '');
    if (userId == null) {
      debugPrint('Error: Invalid user_id');
      return;
    }

    final expCat = expense['exp_cat']?.toString() ?? '';
    if (expCat.isEmpty) {
      debugPrint('Error: exp_cat is required');
      return;
    }

    final priceRaw = expense['price'];
    final price =
        (priceRaw is double)
            ? priceRaw
            : double.tryParse(priceRaw?.toString() ?? '') ?? 0.0;
    if (price <= 0) {
      debugPrint('Error: Invalid price');
      return;
    }

    final date = expense['date']?.toString() ?? '';
    if (date.isEmpty) {
      debugPrint('Error: date is required');
      return;
    }

    String? fruitCat = expense['fruit_cat'];
    String? batchId = expense['batch_id'];
    if (fruitCat == null || fruitCat.toString().trim().isEmpty) fruitCat = null;
    if (batchId == null || batchId.toString().trim().isEmpty) batchId = null;

    final expenseData = {
      'user_id': userId,
      'exp_cat': expCat,
      'price': price,
      'date': date,
      'fruit_cat': fruitCat,
      'batch_id': batchId,
    };
    final response = await http.post(
      Uri.parse('https://harvesttogo.is-great.org/back/expenses.php'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(expenseData),
    );
    debugPrint('Response: ${response.body}');
  }

  // Group expenses by batch_id and date
  Map<String, List<Map<String, dynamic>>> _groupExpensesByBatch([
    List<Map<String, dynamic>>? expensesList,
  ]) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    final list = expensesList ?? allExpenses;
    for (var expense in list) {
      final batchName = expense['batch_name']?.toString() ?? '';
      final batchKey = '$batchName|${expense['date']}';
      if (!grouped.containsKey(batchKey)) {
        grouped[batchKey] = [];
      }
      grouped[batchKey]!.add(expense);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFBE6),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(0), // Match profile
          child: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: const Color(0xFF347928),
            centerTitle: true,
            elevation: 0,
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HeaderSection(title: "Expenses"), // Match profile
            const SizedBox(height: 20),

            // --- Search bar with filter icon ---
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search Batch & Category',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    icon: const Icon(
                      Icons.filter_alt,
                      color: Color(0xFF347928),
                    ),
                    tooltip: 'Filter by Month/Year',
                    onPressed: () async {
                      await showDialog(
                        context: context,
                        builder: (ctx) {
                          int? tempMonth = selectedMonth;
                          int? tempYear = selectedYear;
                          return AlertDialog(
                            title: const Text('Filter by Month & Year'),
                            content: Row(
                              children: [
                                // Month Dropdown
                                Expanded(
                                  child: DropdownButtonFormField<int>(
                                    initialValue: tempMonth,
                                    decoration: const InputDecoration(
                                      labelText: 'Month',
                                    ),
                                    items:
                                        availableMonths
                                            .map(
                                              (m) => DropdownMenuItem(
                                                value: m,
                                                child: Text(
                                                  DateFormat.MMMM().format(
                                                    DateTime(0, m),
                                                  ),
                                                ),
                                              ),
                                            )
                                            .toList(),
                                    onChanged: (val) => tempMonth = val,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                // Year Dropdown
                                Expanded(
                                  child: DropdownButtonFormField<int>(
                                    initialValue: tempYear,
                                    decoration: const InputDecoration(
                                      labelText: 'Year',
                                    ),
                                    items:
                                        availableYears
                                            .map(
                                              (y) => DropdownMenuItem(
                                                value: y,
                                                child: Text(y.toString()),
                                              ),
                                            )
                                            .toList(),
                                    onChanged: (val) => tempYear = val,
                                  ),
                                ),
                              ],
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    selectedMonth = tempMonth;
                                    selectedYear = tempYear;
                                  });
                                  Navigator.of(ctx).pop();
                                },
                                child: const Text('Apply'),
                              ),
                              if (selectedMonth != null || selectedYear != null)
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      selectedMonth = null;
                                      selectedYear = null;
                                    });
                                    Navigator.of(ctx).pop();
                                  },
                                  child: const Text('Clear'),
                                ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // --- 3 Buttons Row: Add, Delete Batch, View Report ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  double fontSize =
                      constraints.maxWidth < 350
                          ? 11
                          : constraints.maxWidth < 420
                          ? 12
                          : 13;
                  return Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _addBatchAndExpense,
                          icon: const Icon(Icons.add, size: 18),
                          label: LayoutBuilder(
                            builder: (context, btnConstraints) {
                              return FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  "Add Batch",
                                  style: TextStyle(fontSize: fontSize),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                ),
                              );
                            },
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF347928),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 0,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: TextStyle(fontSize: fontSize),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed:
                              filteredExpenses.isEmpty
                                  ? null
                                  : () async {
                                    final context = this.context;
                                    // Show a dialog to select which batch to delete
                                    final grouped = _groupExpensesByBatch(
                                      List<Map<String, dynamic>>.from(
                                        filteredExpenses,
                                      ),
                                    );
                                    final selectedBatchKey = await showDialog<
                                      String
                                    >(
                                      context: context,
                                      builder: (ctx) {
                                        return AlertDialog(
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                          ),
                                          title: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Delete Batch',
                                                style: TextStyle(
                                                  color: Color(0xFF347928),
                                                  fontSize: 24,
                                                  fontWeight: FontWeight.bold,
                                                  fontFamily: 'Roboto',
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Container(
                                                height: 2,
                                                color: Color(0xFF347928),
                                              ),
                                            ],
                                          ),
                                          content: SizedBox(
                                            width: double.maxFinite,
                                            child: ListView(
                                              shrinkWrap: true,
                                              children:
                                                  grouped.entries.map((entry) {
                                                    final batchKey = entry.key;
                                                    final parts = batchKey
                                                        .split('|');
                                                    final batchId = parts[0];
                                                    final date = parts[1];
                                                    String batchTitle =
                                                        'Batch: $batchId';
                                                    String subtitleDate =
                                                        'Date: $date';
                                                    try {
                                                      final dateTime =
                                                          DateTime.parse(date);
                                                      final formattedDate =
                                                          DateFormat(
                                                            'MMMM d, yyyy',
                                                          ).format(dateTime);
                                                      batchTitle =
                                                          'Batch: $batchId';
                                                      subtitleDate =
                                                          'Date: $formattedDate';
                                                    } catch (_) {
                                                      // Keep default values if date parsing fails
                                                    }
                                                    return Container(
                                                      margin:
                                                          const EdgeInsets.symmetric(
                                                            vertical: 4,
                                                            horizontal: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: Colors.grey
                                                                .withOpacity(
                                                                  0.2,
                                                                ),
                                                            spreadRadius: 1,
                                                            blurRadius: 3,
                                                            offset:
                                                                const Offset(
                                                                  0,
                                                                  2,
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                      child: ListTile(
                                                        contentPadding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 16,
                                                              vertical: 8,
                                                            ),
                                                        title: Text(
                                                          batchTitle,
                                                          style:
                                                              const TextStyle(
                                                                color: Color(
                                                                  0xFF347928,
                                                                ),
                                                                fontFamily:
                                                                    'Roboto',
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                              ),
                                                        ),
                                                        subtitle: Text(
                                                          subtitleDate,
                                                          style:
                                                              const TextStyle(
                                                                color: Color(
                                                                  0xFF347928,
                                                                ),
                                                                fontFamily:
                                                                    'Roboto',
                                                              ),
                                                        ),
                                                        trailing: Column(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          children: const [
                                                            SizedBox(height: 4),
                                                            Text(
                                                              'delete',
                                                              style: TextStyle(
                                                                color:
                                                                    Colors.red,
                                                                fontSize: 12,
                                                                fontFamily:
                                                                    'Roboto',
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        onTap: () {
                                                          Navigator.of(
                                                            ctx,
                                                          ).pop(batchKey);
                                                        },
                                                      ),
                                                    );
                                                  }).toList(),
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed:
                                                  () => Navigator.of(ctx).pop(),
                                              child: const Text('Cancel'),
                                            ),
                                          ],
                                        );
                                      },
                                    );
                                    if (selectedBatchKey != null) {
                                      final parts = selectedBatchKey.split('|');
                                      final batchId = parts[0];
                                      final date = parts[1];
                                      final batchExpenses =
                                          grouped[selectedBatchKey] ?? [];
                                      if (!context.mounted) return;
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder:
                                            (ctx) => AlertDialog(
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                              ),
                                              insetPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 32,
                                                    vertical: 32,
                                                  ),
                                              titlePadding:
                                                  const EdgeInsets.fromLTRB(
                                                    28,
                                                    24,
                                                    28,
                                                    0,
                                                  ),
                                              contentPadding:
                                                  const EdgeInsets.fromLTRB(
                                                    28,
                                                    18,
                                                    28,
                                                    8,
                                                  ),
                                              actionsPadding:
                                                  const EdgeInsets.fromLTRB(
                                                    18,
                                                    12,
                                                    18,
                                                    18,
                                                  ),
                                              title: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: const [
                                                  SizedBox(height: 8),
                                                  Text(
                                                    'Confirm Delete Batch',
                                                    style: TextStyle(
                                                      color: Color(0xFF347928),
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 22,
                                                      fontFamily: 'Roboto',
                                                    ),
                                                  ),
                                                  SizedBox(height: 6),
                                                  Divider(
                                                    color: Color(0xFF347928),
                                                    thickness: 1.5,
                                                    height: 1,
                                                  ),
                                                  SizedBox(height: 8),
                                                ],
                                              ),
                                              content: SingleChildScrollView(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Are you sure you want to delete all expenses in this batch?',
                                                      style: const TextStyle(
                                                        color: Color(
                                                          0xFF347928,
                                                        ),
                                                        fontFamily: 'Roboto',
                                                        fontSize: 16,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 16),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.all(
                                                            12,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                        border: Border.all(
                                                          color: const Color(
                                                            0xFF347928,
                                                          ),
                                                          width: 1,
                                                        ),
                                                      ),
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            'Batch: $batchId',
                                                            style:
                                                                const TextStyle(
                                                                  fontFamily:
                                                                      'Roboto',
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w500,
                                                                  color: Color(
                                                                    0xFF347928,
                                                                  ),
                                                                ),
                                                          ),
                                                          Text(
                                                            'Date: $date',
                                                            style:
                                                                const TextStyle(
                                                                  fontFamily:
                                                                      'Roboto',
                                                                  color: Color(
                                                                    0xFF347928,
                                                                  ),
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(height: 16),
                                                    const Text(
                                                      'Expenses:',
                                                      style: TextStyle(
                                                        fontFamily: 'Roboto',
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color: Color(
                                                          0xFF347928,
                                                        ),
                                                        fontSize: 16,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.all(
                                                            12,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: Colors.grey
                                                                .withOpacity(
                                                                  0.2,
                                                                ),
                                                            spreadRadius: 1,
                                                            blurRadius: 3,
                                                            offset:
                                                                const Offset(
                                                                  0,
                                                                  2,
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          ...batchExpenses.map(
                                                            (exp) => Padding(
                                                              padding:
                                                                  const EdgeInsets.symmetric(
                                                                    vertical:
                                                                        4.0,
                                                                  ),
                                                              child: Text(
                                                                '- ${exp['exp_cat']} | ₱${exp['price']}'
                                                                '${exp['fruit_cat'] != null && exp['fruit_cat'].toString().isNotEmpty ? " | Fruit: ${exp['fruit_cat']}" : ""}',
                                                                style: const TextStyle(
                                                                  fontSize: 14,
                                                                  fontFamily:
                                                                      'Roboto',
                                                                  color: Color(
                                                                    0xFF347928,
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  style: TextButton.styleFrom(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 16,
                                                          vertical: 12,
                                                        ),
                                                  ),
                                                  onPressed:
                                                      () => Navigator.of(
                                                        ctx,
                                                      ).pop(false),
                                                  child: const Text(
                                                    'Cancel',
                                                    style: TextStyle(
                                                      color: Color(0xFF347928),
                                                      fontFamily: 'Roboto',
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                    border: Border.all(
                                                      color: const Color(
                                                        0xFFFCCD2A,
                                                      ),
                                                      width: 1,
                                                    ),
                                                  ),
                                                  child: TextButton(
                                                    style: TextButton.styleFrom(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 16,
                                                            vertical: 12,
                                                          ),
                                                    ),
                                                    onPressed:
                                                        () => Navigator.of(
                                                          ctx,
                                                        ).pop(true),
                                                    child: const Text(
                                                      'Delete',
                                                      style: TextStyle(
                                                        color: Colors.red,
                                                        fontFamily: 'Roboto',
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                      );
                                      if (confirm == true) {
                                        // Delete all expenses in the selected batch
                                        for (final exp in batchExpenses) {
                                          await deleteExpense(
                                            exp['expense_id'],
                                          );
                                        }
                                        if (context.mounted)
                                          await fetchExpenses();
                                      }
                                    }
                                  },
                          icon: const Icon(Icons.delete, size: 18),
                          label: LayoutBuilder(
                            builder: (context, btnConstraints) {
                              return FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  "Delete Batch",
                                  style: TextStyle(fontSize: fontSize),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                ),
                              );
                            },
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red[700],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 0,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: TextStyle(fontSize: fontSize),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (ctx) => ExpenseReportPage(
                                      expenses: filteredExpenses,
                                    ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.pie_chart, size: 18),
                          label: LayoutBuilder(
                            builder: (context, btnConstraints) {
                              return FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  "View Report",
                                  style: TextStyle(fontSize: fontSize),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                ),
                              );
                            },
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange[700],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 0,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: TextStyle(fontSize: fontSize),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // ...rest of your widget tree (expense list, etc.)...
            Expanded(
              child:
                  filteredByMonthYear.isEmpty
                      ? const Center(child: Text("No expenses yet."))
                      : ListView(
                        padding: const EdgeInsets.all(16),
                        children:
                            _groupExpensesByBatch(
                              List<Map<String, dynamic>>.from(
                                filteredByMonthYear,
                              )..sort(
                                (a, b) => (b['date'] ?? '').compareTo(
                                  a['date'] ?? '',
                                ),
                              ),
                            ).entries.map((entry) {
                              final batchKey = entry.key;
                              final parts = batchKey.split('|');
                              final batchName = parts[0];
                              final date = parts.length > 1 ? parts[1] : '';
                              final expenses = entry.value;
                              DateTime dateTime;
                              try {
                                dateTime = DateTime.parse(date);
                              } catch (_) {
                                dateTime = DateTime.now();
                              }
                              final formattedDate = DateFormat(
                                'MMMM d, yyyy',
                              ).format(dateTime);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 16),
                                elevation: 2,
                                child: ListTile(
                                  title: Text(
                                    'Batch: $batchName - Date $formattedDate',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text('Date: $formattedDate'),
                                  trailing: const Icon(
                                    Icons.arrow_forward_ios,
                                    size: 16,
                                  ),
                                  onTap: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (context) => BatchExpensesPage(
                                              batchName: batchName,
                                              date:
                                                  batchInfoMap[batchName]?['date']
                                                      ?.toString() ??
                                                  date,
                                              expenses: expenses,
                                              fruitCategories: fruitCategories,
                                              onAddExpense: (expense) async {
                                                await addExpense(expense);
                                                await fetchExpenses();
                                              },
                                              onEditExpense: (expense) async {
                                                editExpense(expense);
                                                await fetchExpenses();
                                              },
                                              onDeleteExpense: (
                                                expenseId,
                                              ) async {
                                                await deleteExpense(expenseId);
                                                await fetchExpenses();
                                              },
                                            ),
                                      ),
                                    );
                                    fetchExpenses();
                                  },
                                ),
                              );
                            }).toList(),
                      ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: Text(
                "Total: ₱${filteredByMonthYear.fold(0.0, (sum, item) => sum + (item['price'] is num ? item['price'] : double.tryParse(item['price'].toString()) ?? 0.0)).toStringAsFixed(2)}",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BatchExpensesPage extends StatefulWidget {
  final String batchName;
  final String date;
  final List<Map<String, dynamic>> expenses;
  final List<String> fruitCategories;
  final Future<void> Function(Map<String, dynamic>) onAddExpense;
  final Future<void> Function(Map<String, dynamic>) onEditExpense;
  final Future<void> Function(int) onDeleteExpense;

  const BatchExpensesPage({
    required this.batchName,
    required this.date,
    required this.expenses,
    required this.fruitCategories,
    required this.onAddExpense,
    required this.onEditExpense,
    required this.onDeleteExpense,
    super.key,
  });

  @override
  State<BatchExpensesPage> createState() => _BatchExpensesPageState();
}

class _BatchExpensesPageState extends State<BatchExpensesPage> {
  late List<Map<String, dynamic>> batchExpenses;

  @override
  void initState() {
    super.initState();
    batchExpenses = List<Map<String, dynamic>>.from(widget.expenses);
  }

  // Track selected expenses by their index
  Set<int> selectedIndexes = {};
  bool selectionMode = false; // <-- Add this

  double get selectedTotal {
    return selectedIndexes.fold<double>(0.0, (sum, idx) {
      final price = widget.expenses[idx]['price'];
      return sum +
          (price is num ? price : double.tryParse(price.toString()) ?? 0.0);
    });
  }

  double get batchTotal {
    return widget.expenses.fold<double>(0.0, (sum, expense) {
      final price = expense['price'];
      return sum +
          (price is num ? price : double.tryParse(price.toString()) ?? 0.0);
    });
  }

  void _toggleSelect(int idx) {
    setState(() {
      if (selectedIndexes.contains(idx)) {
        selectedIndexes.remove(idx);
      } else {
        selectedIndexes.add(idx);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      selectedIndexes.clear();
      selectionMode = false; // <-- Exit selection mode
    });
  }

  void _openAddExpenseModal({Map<String, dynamic>? initialExpense}) {
    final formKey = GlobalKey<FormState>();
    final TextEditingController expCatController = TextEditingController(
      text: initialExpense?['exp_cat'] ?? '',
    );
    final TextEditingController priceController = TextEditingController(
      text: initialExpense?['price']?.toString() ?? '',
    );
    final TextEditingController batchNameController = TextEditingController(
      text: widget.batchName,
    );
    DateTime selectedDate =
        initialExpense != null && initialExpense['date'] != null
            ? DateTime.tryParse(initialExpense['date'].toString()) ??
                DateTime.now()
            : DateTime.tryParse(widget.date) ?? DateTime.now();
    DateTime? harvestDate =
        initialExpense != null && initialExpense['exptd_harvest'] != null
            ? DateTime.tryParse(initialExpense['exptd_harvest'].toString())
            : null;
    String? selectedFruit = initialExpense?['fruit_cat'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFFBE6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            top: 16,
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    initialExpense == null ? "Add Expense" : "Edit Expense",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: expCatController,
                    decoration: const InputDecoration(
                      labelText: 'Expense Category',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                    ),
                    validator:
                        (val) => val == null || val.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: priceController,
                    decoration: const InputDecoration(
                      labelText: 'Price (₱)',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (val) {
                      if (val == null || val.isEmpty) return 'Required';
                      return double.tryParse(val) == null
                          ? 'Invalid number'
                          : null;
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: 'Fruit Category (Optional)',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                    ),
                    initialValue: selectedFruit,
                    items:
                        widget.fruitCategories.map((fruit) {
                          return DropdownMenuItem(
                            value: fruit,
                            child: Text(fruit),
                          );
                        }).toList(),
                    onChanged: (val) => selectedFruit = val,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: batchNameController,
                    decoration: const InputDecoration(
                      labelText: 'Batch ID',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                    ),
                    enabled: false,
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        selectedDate = picked;
                        (context as Element).markNeedsBuild();
                      }
                    },
                    child: AbsorbPointer(
                      child: TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Date',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                          suffixIcon: Icon(Icons.calendar_today),
                        ),
                        controller: TextEditingController(
                          text: DateFormat('yyyy-MM-dd').format(selectedDate),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: harvestDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        harvestDate = picked;
                        (context as Element).markNeedsBuild();
                      }
                    },
                    child: AbsorbPointer(
                      child: TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Expected Harvest Date (Optional)',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                          suffixIcon: Icon(Icons.calendar_today),
                        ),
                        controller: TextEditingController(
                          text:
                              harvestDate != null
                                  ? DateFormat(
                                    'yyyy-MM-dd',
                                  ).format(harvestDate!)
                                  : '',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () async {
                      final context = this.context;
                      if (formKey.currentState!.validate()) {
                        final userId = MySQLAuthService.userData?['user_id'];
                        final expense = {
                          'user_id': userId,
                          'exp_cat': expCatController.text,
                          'fruit_cat': selectedFruit,
                          'price': double.parse(priceController.text),
                          'date': DateFormat('yyyy-MM-dd').format(selectedDate),
                          'batch_name': widget.batchName,
                          'exptd_harvest':
                              harvestDate != null
                                  ? DateFormat(
                                    'yyyy-MM-dd',
                                  ).format(harvestDate!)
                                  : null,
                        };
                        if (initialExpense == null) {
                          await widget.onAddExpense(expense);
                        } else {
                          expense['expense_id'] = initialExpense['expense_id'];
                          await widget.onEditExpense(expense);
                        }
                        if (context.mounted) await refreshBatchExpenses();
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    icon: Icon(initialExpense == null ? Icons.add : Icons.save),
                    label: Text(
                      initialExpense == null ? "Save Expense" : "Save Changes",
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF347928),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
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
    final batch = batchInfoMap[widget.batchName];
    String batchTitle;
    if (batch != null) {
      final name = batch['name'] ?? batch['batch_name'] ?? '';
      if (name.isNotEmpty) {
        batchTitle = name; // The name already includes date formatting
      } else {
        final dateStr = batch['date'] ?? '';
        try {
          final dt = DateTime.parse(dateStr);
          batchTitle =
              'Batch ($widget.batchId) - ${DateFormat('MMMM d, yyyy').format(dt)}';
        } catch (_) {
          batchTitle = 'Batch ($widget.batchId)';
        }
      }
    } else {
      batchTitle = 'Batch ($widget.batchId)';
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: AppBar(
        title: Text(
          batchTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF347928),
        actions: [
          if (selectionMode && selectedIndexes.isNotEmpty)
            IconButton(
              icon: Icon(Icons.clear),
              tooltip: 'Clear Selection',
              onPressed: _clearSelection,
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Expense List Name (Batch Name)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'Expense List:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
                color: Color(0xFF347928),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: [
                Text(
                  'Date: ${widget.date}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _openAddExpenseModal,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Expense'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF347928),
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0, top: 4),
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    selectionMode = !selectionMode;
                    if (!selectionMode) selectedIndexes.clear();
                  });
                },
                icon: Icon(
                  selectionMode ? Icons.close : Icons.check_box,
                  color: Colors.blueGrey,
                ),
                label: Text(
                  selectionMode ? 'Exit Select Expense' : 'Select Expense',
                  style: const TextStyle(color: Colors.blueGrey),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Batch Total: ₱${batchTotal.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                if (selectionMode && selectedIndexes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(
                      'Selected Total: ₱${selectedTotal.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                        fontSize: 15,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child:
                widget.expenses.isEmpty
                    ? const Center(child: Text('No expenses for this batch.'))
                    : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: widget.expenses.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final expense = widget.expenses[index];
                        final isSelected = selectedIndexes.contains(index);
                        return GestureDetector(
                          onTap:
                              selectionMode ? () => _toggleSelect(index) : null,
                          child: Card(
                            color:
                                selectionMode && isSelected
                                    ? Colors.lightBlue.withValues(alpha: 0.15)
                                    : Colors.white,
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: ListTile(
                              leading:
                                  selectionMode
                                      ? Checkbox(
                                        value: isSelected,
                                        onChanged: (_) => _toggleSelect(index),
                                      )
                                      : null,
                              title: Text(
                                expense['exp_cat'] ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (expense['fruit_cat'] != null &&
                                      expense['fruit_cat']
                                          .toString()
                                          .isNotEmpty)
                                    Text('Fruit: ${expense['fruit_cat']}'),
                                  Text('Price: ₱${expense['price']}'),
                                  if (expense['exptd_harvest'] != null &&
                                      expense['exptd_harvest']
                                          .toString()
                                          .isNotEmpty)
                                    Text(
                                      'Harvest: ${expense['exptd_harvest']}',
                                    ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit,
                                      color: Colors.blue,
                                    ),
                                    onPressed:
                                        () => _openAddExpenseModal(
                                          initialExpense: expense,
                                        ),
                                    tooltip: 'Edit',
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete,
                                      color: Colors.red,
                                    ),
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder:
                                            (ctx) => AlertDialog(
                                              title: const Text(
                                                'Confirm Delete',
                                              ),
                                              content: const Text(
                                                'Are you sure you want to delete this expense?',
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed:
                                                      () => Navigator.of(
                                                        ctx,
                                                      ).pop(false),
                                                  child: const Text('Cancel'),
                                                ),
                                                TextButton(
                                                  onPressed:
                                                      () => Navigator.of(
                                                        ctx,
                                                      ).pop(true),
                                                  child: const Text(
                                                    'Delete',
                                                    style: TextStyle(
                                                      color: Colors.red,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                      );
                                      if (confirm == true) {
                                        await widget.onDeleteExpense(
                                          expense['expense_id'],
                                        );
                                        await refreshBatchExpenses();
                                      }
                                    },
                                    tooltip: 'Delete',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }

  Future<void> refreshBatchExpenses() async {
    final userId = MySQLAuthService.userData?['user_id'];
    if (userId == null) return;

    try {
      final queryParams = {
        'user_id': userId.toString(),
        'batch_name': widget.batchName,
      };

      final uri = Uri.parse(
        'https://harvesttogo.is-great.org/back/get/get_expenses.php',
      ).replace(queryParameters: queryParams);

      debugPrint('Refreshing batch expenses from: $uri');
      final response = await http.get(uri);
      debugPrint('Batch expenses response: ${response.body}');

      if (response.statusCode == 200) {
        final res = jsonDecode(response.body);
        if (res['status'] == 'success' && res['data'] is List) {
          setState(() {
            batchExpenses = List<Map<String, dynamic>>.from(res['data']);
          });
          debugPrint('Updated batch expenses: ${batchExpenses.length}');
        }
      }
    } catch (e) {
      debugPrint('Error refreshing batch expenses: $e');
    }
  }
}

// --- Helper Functions ---

String fruitIntToName(dynamic fruitInt) {
  switch (int.tryParse(fruitInt.toString()) ?? 0) {
    case 1:
      return 'Banana';
    case 2:
      return '';
    case 3:
      return 'Papaya';
    default:
      return '';
  }
}

int getMonthNumber(String monthName) {
  final months = [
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

  // First try to parse as number
  final monthNum = int.tryParse(monthName);
  if (monthNum != null && monthNum >= 1 && monthNum <= 12) {
    return monthNum;
  }

  // Then try to find by name
  final index = months.indexOf(monthName);
  if (index >= 0) {
    return index + 1;
  }

  return 1; // Default to January if not found
}

String generateBatchName(String name, String fruit, DateTime date) {
  return name; // Just return the original name
}

// Global batch info storage
Map<String, Map<String, dynamic>> batchInfoMap = {};

// Helper to get batch name from batchId
// Helper function to convert fruit name to integer
int fruitNameToInt(String fruitName) {
  switch (fruitName.toLowerCase()) {
    case 'banana':
      return 1;
    case '':
      return 2;
    case 'papaya':
      return 3;
    default:
      return 0;
  }
}

String getBatchName(String batchId) {
  try {
    // First try to get from our batch info map
    if (batchInfoMap.containsKey(batchId)) {
      final batch = batchInfoMap[batchId];
      if (batch != null) {
        final name = batch['name'];
        if (name != null && name.toString().trim().isNotEmpty) {
          return name.toString();
        }
      }
    }
    // If not found in map or name is null/empty, just return the ID
    return batchId;
  } catch (e) {
    debugPrint('Error getting batch name: $e');
    return batchId;
  }
}
