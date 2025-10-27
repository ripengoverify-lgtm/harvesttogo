import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../header_section.dart';
import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import '../mysql_auth_service.dart';
import 'expensereport.dart';
import 'expense_details.dart';

// Income Categories
const List<String> incomeCategories = [
  'Pagtatanim o Crop Production',
  'Livestock at Poultry',
  'Agroforestry at Plantation Crops',
  'Mga Naprosesong Produkto o Value-Added Products',
  'Agri-Tourism at Farm Services',
  'Suporta o Subsidy mula sa Gobyerno',
];

// Expense Categories
const List<String> expenseCategories = [
  'Lupa, Farm Facilities',
  'Seeds, Planting Materials',
  'Pataba, Fertilizers, Soil Enhancers',
  'Pesticides',
  'Herbicides for Animal Medicine',
  'Labor Costs',
  'Makinarya o Farm Equipment',
  'Transportasyon',
  'Tubig, Kuryente, at iba pang Utilities',
  'Buwis, Bayarin, at Insurance',
  'Iba pang Gastusin',
];
DateTime? _parseDate(Object? raw) {
  if (raw == null) return null;
  final s = raw.toString().trim();
  if (s.isEmpty) return null;

  try {
    return DateTime.parse(s);
  } catch (_) {}

  final formats = [
    'yyyy-MM-dd',
    'yyyy-MM-dd HH:mm:ss',
    "yyyy-MM-ddTHH:mm:ss",
    "yyyy-MM-ddTHH:mm:ssZ",
  ];
  for (final fmt in formats) {
    try {
      return DateFormat(fmt).parse(s);
    } catch (_) {}
  }

  if (s.length >= 10) {
    final short = s.substring(0, 10);
    try {
      return DateTime.parse(short);
    } catch (_) {}
  }

  return null;
}

class ExpensePage extends StatefulWidget {
  const ExpensePage({super.key});

  @override
  State<ExpensePage> createState() => _ExpensePageState();
}

class _ExpensePageState extends State<ExpensePage> {
  // Only Banana and Papaya allowed
  final List<String> fruitCategories = ['Banana', 'Papaya'];
  Timer? _refreshTimer;
  bool _isDisposed = false;

  // Category selection mode flags
  bool _useIncomeDropdown = true;
  bool _useExpenseDropdown = true;

  // --- Fix: Add missing fields and controllers ---
  final TextEditingController _searchController = TextEditingController();

  int? selectedMonth;
  int? selectedYear;
  List<int> get availableMonths => List.generate(12, (i) => i + 1);
  List<int> get availableYears {
    // Example: get years from allExpenses
    final years =
        allExpenses
            .map((e) => _parseDate(e['date'] ?? '')?.year)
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
      final searchTerm = _searchController.text.toLowerCase();
      list =
          list.where((e) {
            final batchName = (e['batch_name'] ?? '').toString().toLowerCase();
            final expCat = (e['exp_cat'] ?? '').toString().toLowerCase();
            final incomeFrom =
                (e['income_from'] ?? '').toString().toLowerCase();

            // Search in batch name, expense category (which includes income names), or income source
            return batchName.contains(searchTerm) ||
                expCat.contains(searchTerm) ||
                incomeFrom.contains(searchTerm);
          }).toList();
    }
    if (selectedMonth != null) {
      list =
          list.where((e) {
            final date = _parseDate(e['date'] ?? '');
            return date != null && date.month == selectedMonth;
          }).toList();
    }
    if (selectedYear != null) {
      list =
          list.where((e) {
            final date = _parseDate(e['date'] ?? '');
            return date != null && date.year == selectedYear;
          }).toList();
    }
    return list;
  }

  List<Map<String, dynamic>> get filteredByMonthYear {
    if (selectedMonth == null || selectedYear == null) return allExpenses;
    return allExpenses.where((e) {
      final date = _parseDate(e['date'] ?? '');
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
      // Fetch expenses
      final expenseQueryParams = {
        'user_id': userId.toString(),
        if (batchNameFilter != null) 'batch_name': batchNameFilter,
      };

      final expenseUri = Uri.parse(
        'https://harvesttogo.is-great.org/back/get/get_expenses.php',
      ).replace(queryParameters: expenseQueryParams);

      debugPrint('Fetching expenses from: $expenseUri');
      final expenseResponse = await http.get(expenseUri);
      debugPrint('Fetching expenses response: ${expenseResponse.body}');

      // Fetch incomes
      final incomeUri = Uri.parse(
        'https://harvesttogo.is-great.org/back/get/get_incomes.php',
      ).replace(queryParameters: {'user_id': userId.toString()});

      debugPrint('Fetching incomes from: $incomeUri');
      final incomeResponse = await http.get(incomeUri);
      debugPrint('Fetching incomes response: ${incomeResponse.body}');

      List<Map<String, dynamic>> allTransactions = [];

      // Parse expenses
      if (expenseResponse.statusCode == 200) {
        final res = jsonDecode(expenseResponse.body);
        if (res['status'] == 'success' && res['data'] is List) {
          final expenses = List<Map<String, dynamic>>.from(res['data']);
          for (var expense in expenses) {
            expense['is_income'] = false; // Mark as expense
          }
          allTransactions.addAll(expenses);
        }
      }

      // Parse incomes
      if (incomeResponse.statusCode == 200) {
        final res = jsonDecode(incomeResponse.body);
        debugPrint('Income response: $res');
        if (res['success'] == true && res['incomes'] is List) {
          final incomes = List<Map<String, dynamic>>.from(res['incomes']);
          for (var income in incomes) {
            // Parse amount properly (could be string or number)
            var amount = income['amount'];
            if (amount is String) {
              amount = double.tryParse(amount) ?? 0.0;
            } else if (amount is num) {
              amount = amount.toDouble();
            } else {
              amount = 0.0;
            }

            // Transform income structure to match expense structure
            allTransactions.add({
              'expense_id': income['income_id'],
              'user_id': income['user_id'],
              'exp_cat': income['income_from'] ?? 'Income',
              'price': amount,
              'date': income['income_date'],
              'batch_name': income['batch_name'],
              'is_income': true,
            });
          }
        }
      }

      if (allTransactions.isNotEmpty) {
        // Create batch info from all transactions
        Map<String, Map<String, dynamic>> batchMap = {};

        // Track earliest transaction date per batch
        final Map<String, DateTime> earliestExpenseDate = {};
        for (var transaction in allTransactions) {
          final batchName = transaction['batch_name']?.toString();
          if (batchName == null || batchName.isEmpty) continue;

          // Try to parse the transaction date
          final DateTime? parsed = _parseDate(transaction['date'] ?? '');

          // Initialize batchMap entry if missing
          if (!batchMap.containsKey(batchName)) {
            batchMap[batchName] = {
              'name': batchName,
              'batch_name': batchName,
              'fruit_cat': transaction['fruit_cat'],
              'date': transaction['date'], // keep raw string from server
              'month': parsed != null ? DateFormat('MMMM').format(parsed) : '',
              'year': parsed != null ? parsed.year.toString() : '',
              'day': parsed != null ? parsed.day.toString() : '',
            };
          }

          // Update earliest transaction date for the batch
          if (parsed != null) {
            final existing = earliestExpenseDate[batchName];
            if (existing == null || parsed.isBefore(existing)) {
              earliestExpenseDate[batchName] = parsed;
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
                debugPrint('Got batch response: ${batchRes.toString()}');
                Map<String, dynamic>? batchData;

                // Try to get batch data from different possible response structures
                if (batchRes['data'] != null && batchRes['data'] is Map) {
                  batchData = batchRes['data'];
                  debugPrint('Using data field: $batchData');
                } else if (batchRes['batches'] != null &&
                    batchRes['batches'] is List &&
                    batchRes['batches'].isNotEmpty) {
                  batchData = batchRes['batches'][0];
                  debugPrint('Using batches[0] field: $batchData');
                }

                if (batchData != null) {
                  debugPrint('=== BATCH DATA DEBUG ===');
                  debugPrint('Raw batch data from server: $batchData');

                  String batchName = '';
                  if (batchData['name'] != null &&
                      batchData['name'].toString().isNotEmpty) {
                    batchName = batchData['name'].toString();
                  } else if (batchData['batch_name'] != null &&
                      batchData['batch_name'].toString().isNotEmpty) {
                    batchName = batchData['batch_name'].toString();
                  }

                  // Get the batch ID from the response
                  final batchId = batchData['id']?.toString();
                  debugPrint(
                    'Extracted batch ID: $batchId for batch: $batchName',
                  );

                  batchMap[batchName] = {
                    ...batchMap[batchName] ?? {},
                    'id': batchId, // Store the actual batch ID
                  };

                  // Prefer explicit date fields from the server: 'date' or 'created_at'.
                  // If missing, fall back to year/month/day. Do not default to DateTime.now() because
                  // that hides the true creation date.
                  String? rawDate = batchData['date']?.toString();
                  if ((rawDate == null || rawDate.isEmpty) &&
                      batchData['created_at'] != null) {
                    rawDate = batchData['created_at'].toString();
                  }

                  DateTime? parsed;
                  if (rawDate != null && rawDate.isNotEmpty) {
                    parsed = _parseDate(rawDate);
                  }
                  // If server didn't provide a reliable date, prefer the earliest expense date we observed
                  final earliest = earliestExpenseDate[batchName];
                  if (parsed == null && earliest != null) {
                    parsed = earliest;
                    rawDate = DateFormat('yyyy-MM-dd').format(earliest);
                  }

                  DateTime date;
                  if (parsed != null) {
                    date = parsed.toUtc().add(const Duration(hours: 8));
                  } else if (batchData['year'] != null ||
                      batchData['month'] != null ||
                      batchData['day'] != null) {
                    date = DateTime(
                      int.parse(
                        batchData['year']?.toString() ??
                            DateTime.now().year.toString(),
                      ),
                      getMonthNumber(batchData['month']?.toString() ?? '1'),
                      int.tryParse(batchData['day']?.toString() ?? '1') ?? 1,
                    ).toUtc().add(const Duration(hours: 8));
                  } else {
                    // If we have no reliable date, retain the rawDate string for display and avoid using now.
                    date =
                        DateTime.tryParse(rawDate ?? '') ?? DateTime.utc(1970);
                  }

                  batchMap[batchName] = {
                    'name': batchName,
                    'batch_name': batchName,
                    'fruit_cat':
                        batchData['fruit'] != null
                            ? fruitIntToName(batchData['fruit'])
                            : '',
                    // Use the server-provided rawDate when available to preserve original value; otherwise format parsed date.
                    'date':
                        rawDate ??
                        (date.year == 1970
                            ? ''
                            : DateFormat('yyyy-MM-dd').format(date)),
                    'month':
                        parsed != null
                            ? DateFormat('MMMM').format(date)
                            : (batchData['month']?.toString() ?? ''),
                    'year':
                        parsed != null
                            ? date.year.toString()
                            : (batchData['year']?.toString() ?? ''),
                    'day':
                        parsed != null
                            ? date.day.toString()
                            : (batchData['day']?.toString() ?? ''),
                  };
                }
              }
            }
          } catch (_) {
            debugPrint('Error fetching batch info for batch $batchName');
          }
        }
        setState(() {
          allExpenses = allTransactions;
          batchInfoMap = batchMap;
        });
        debugPrint('Updated transactions: ${allTransactions.length}');
        debugPrint('Updated batch info: ${batchMap.keys.join(', ')}');
      }
    } catch (e) {
      debugPrint('Error fetching transactions: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _startAutoRefresh();
  }

  void _startAutoRefresh() {
    // Initial fetch
    fetchExpenses();

    // Set up periodic refresh every 2 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (mounted && !_isDisposed) {
        fetchExpenses();
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _isDisposed = true;
    super.dispose();
  }

  Widget _buildCategoryInput({
    required bool isIncome,
    required TextEditingController controller,
    required StateSetter setState,
    required bool useDropdown,
    required Function(bool) onToggleMode,
    String? selectedCategory,
    required Function(String?) onCategoryChanged,
  }) {
    final categories = isIncome ? incomeCategories : expenseCategories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isIncome ? 'Income From' : 'Expense Category',
              style: TextStyle(color: Color(0xFF347928), fontSize: 14),
            ),
            IconButton(
              icon: Icon(
                useDropdown ? Icons.list : Icons.edit,
                color: Color(0xFF347928),
              ),
              onPressed: () => onToggleMode(!useDropdown),
              tooltip:
                  useDropdown
                      ? 'Switch to manual entry'
                      : 'Switch to category list',
            ),
          ],
        ),
        if (useDropdown)
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: Color(0xFF347928), width: 1.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: selectedCategory,
                hint: Text('Select a category'),
                items:
                    categories.map((String category) {
                      return DropdownMenuItem<String>(
                        value: category,
                        child: Text(category),
                      );
                    }).toList(),
                onChanged: onCategoryChanged,
              ),
            ),
          )
        else
          TextFormField(
            controller: controller,
            decoration: InputDecoration(
              hintText:
                  isIncome ? 'Enter income source' : 'Enter expense category',
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF347928), width: 1.5),
                borderRadius: BorderRadius.circular(8),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF347928), width: 1.5),
                borderRadius: BorderRadius.circular(8),
              ),
              errorBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Colors.red, width: 1.5),
                borderRadius: BorderRadius.circular(8),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Colors.red, width: 1.5),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            validator: (val) => val == null || val.isEmpty ? 'Required' : null,
          ),
      ],
    );
  }

  Future<void> _addBatchAndExpense() async {
    final formKey = GlobalKey<FormState>();
    final TextEditingController recordNameController = TextEditingController();
    final TextEditingController recordAmountController =
        TextEditingController();
    final TextEditingController recordDescriptionController =
        TextEditingController();
    final TextEditingController batchNameController = TextEditingController();
    // Use Philippine timezone (UTC+8)
    DateTime selectedDate = DateTime.now().toUtc().add(
      const Duration(hours: 8),
    );
    String? selectedFruit =
        fruitCategories.isNotEmpty ? fruitCategories.first : null;
    int selectedTab = 1; // 0 = Income, 1 = Expense (default to Expense)

    // Category selection mode
    bool useIncomeDropdown = true;
    bool useExpenseDropdown = true;
    String? selectedIncomeCategory;
    String? selectedExpenseCategory;

    await showDialog(
      context: context,
      builder: (context) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;

        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              child: Container(
                width: screenWidth * 0.9,
                constraints: BoxConstraints(
                  maxWidth: 500,
                  maxHeight: screenHeight * 0.8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(15),
                          topRight: Radius.circular(15),
                        ),
                      ),
                      child: Column(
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
                          Container(height: 2, color: const Color(0xFF347928)),
                        ],
                      ),
                    ),
                    // Content - Fixed height container
                    Flexible(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Form(
                            key: formKey,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextFormField(
                                  controller: batchNameController,
                                  decoration: InputDecoration(
                                    labelText: 'Batch Name',
                                    labelStyle: const TextStyle(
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
                                              ? 'Required'
                                              : null,
                                ),
                                const SizedBox(height: 16),
                                DropdownButtonFormField<String>(
                                  decoration: InputDecoration(
                                    labelText: 'Fruit Category',
                                    labelStyle: const TextStyle(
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
                                  value: selectedFruit,
                                  items:
                                      fruitCategories
                                          .map(
                                            (fruit) => DropdownMenuItem(
                                              value: fruit,
                                              child: Text(fruit),
                                            ),
                                          )
                                          .toList(),
                                  onChanged:
                                      (val) =>
                                          setState(() => selectedFruit = val),
                                  validator:
                                      (val) =>
                                          val == null || val.isEmpty
                                              ? 'Required'
                                              : null,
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
                                            colorScheme:
                                                const ColorScheme.light(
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
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: Color(0xFF347928),
                                            width: 1.5,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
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
                                // Tabs for Income/Expense selection
                                Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap:
                                            () =>
                                                setState(() => selectedTab = 0),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                selectedTab == 0
                                                    ? const Color(0xFF347928)
                                                    : Colors.white,
                                            border: Border.all(
                                              color:
                                                  selectedTab == 0
                                                      ? const Color(0xFFFCCD2A)
                                                      : const Color(0xFF347928),
                                              width: 2,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            'Income',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color:
                                                  selectedTab == 0
                                                      ? const Color(0xFFFCCD2A)
                                                      : const Color(0xFF347928),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap:
                                            () =>
                                                setState(() => selectedTab = 1),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                selectedTab == 1
                                                    ? const Color(0xFF347928)
                                                    : Colors.white,
                                            border: Border.all(
                                              color:
                                                  selectedTab == 1
                                                      ? const Color(0xFFFCCD2A)
                                                      : const Color(0xFF347928),
                                              width: 2,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            'Expense',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color:
                                                  selectedTab == 1
                                                      ? const Color(0xFFFCCD2A)
                                                      : const Color(0xFF347928),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                _buildCategoryInput(
                                  isIncome: selectedTab == 0,
                                  controller: recordNameController,
                                  setState: setState,
                                  useDropdown:
                                      selectedTab == 0
                                          ? useIncomeDropdown
                                          : useExpenseDropdown,
                                  onToggleMode: (bool useDropdown) {
                                    setState(() {
                                      if (selectedTab == 0) {
                                        useIncomeDropdown = useDropdown;
                                        if (useDropdown)
                                          recordNameController.text =
                                              selectedIncomeCategory ?? '';
                                      } else {
                                        useExpenseDropdown = useDropdown;
                                        if (useDropdown)
                                          recordNameController.text =
                                              selectedExpenseCategory ?? '';
                                      }
                                    });
                                  },
                                  selectedCategory:
                                      selectedTab == 0
                                          ? selectedIncomeCategory
                                          : selectedExpenseCategory,
                                  onCategoryChanged: (String? category) {
                                    setState(() {
                                      if (selectedTab == 0) {
                                        selectedIncomeCategory = category;
                                        recordNameController.text =
                                            category ?? '';
                                      } else {
                                        selectedExpenseCategory = category;
                                        recordNameController.text =
                                            category ?? '';
                                      }
                                    });
                                  },
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: recordAmountController,
                                  decoration: InputDecoration(
                                    labelText: 'Amount',
                                    labelStyle: const TextStyle(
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
                                    if (val == null || val.isEmpty)
                                      return 'Required';
                                    if (double.tryParse(val) == null)
                                      return 'Invalid amount';
                                    if (double.parse(val) <= 0)
                                      return 'Amount must be greater than 0';
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: recordDescriptionController,
                                  decoration: InputDecoration(
                                    labelText: 'Description (Optional)',
                                    hintText:
                                        selectedTab == 0
                                            ? 'e.g., Sold bananas to market'
                                            : 'e.g., Bought fertilizer',
                                    labelStyle: const TextStyle(
                                      color: Color(0xFF347928),
                                    ),
                                    counterText:
                                        '${recordDescriptionController.text.length}/50',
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
                                  maxLength: 50,
                                  maxLines: 2,
                                  minLines: 1,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  onChanged: (value) {
                                    setState(() {}); // Update counter
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Actions
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(15),
                          bottomRight: Radius.circular(15),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: const Color(0xFF347928),
                                width: 1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(color: Color(0xFF347928)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF347928),
                              border: Border.all(
                                color: const Color(0xFFFCCD2A),
                                width: 1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF347928),
                                foregroundColor: const Color(0xFFFCCD2A),
                                elevation: 0,
                              ),
                              onPressed: () async {
                                if (formKey.currentState!.validate()) {
                                  final userIdRaw =
                                      MySQLAuthService.userData?['user_id'];
                                  final userId =
                                      (userIdRaw is int)
                                          ? userIdRaw
                                          : int.tryParse(
                                            userIdRaw?.toString() ?? '',
                                          );
                                  if (userId == null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('User not logged in'),
                                      ),
                                    );
                                    return;
                                  }
                                  // Validate required fields
                                  if (selectedFruit?.isEmpty ?? true) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Please select a fruit category',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  final batchName =
                                      batchNameController.text.trim();
                                  if (batchName.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Please enter a batch name',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  final recordName =
                                      recordNameController.text.trim();
                                  if (recordName.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Please enter ${selectedTab == 0 ? "income description" : "expense name"}',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  if (selectedFruit == null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Please select a fruit category',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  // Create batch with proper name
                                  final enteredBatchName =
                                      batchNameController.text.trim();
                                  // Use Philippine timezone (UTC+8)
                                  final currentDate = DateTime.now()
                                      .toUtc()
                                      .add(const Duration(hours: 8));

                                  // Format date components
                                  final monthName = DateFormat(
                                    'MMMM',
                                  ).format(currentDate);
                                  final year = currentDate.year;

                                  debugPrint(
                                    'Debug values before creating batch data:',
                                  );
                                  debugPrint(
                                    'enteredBatchName: $enteredBatchName',
                                  );
                                  debugPrint('selectedFruit: $selectedFruit');
                                  debugPrint('monthName: $monthName');
                                  debugPrint('year: $year');
                                  debugPrint('userId: $userId');
                                  debugPrint('currentDate: $currentDate');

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
                                    'date': DateFormat('yyyy-MM-dd').format(
                                      currentDate,
                                    ), // Add explicit date field
                                  };

                                  try {
                                    // Check if batch already exists
                                    final checkBatchResponse = await http.get(
                                      Uri.parse(
                                        'https://harvesttogo.is-great.org/back/get/get_batch.php?batch_name=$enteredBatchName',
                                      ),
                                      headers: {
                                        'Content-Type': 'application/json',
                                      },
                                    );

                                    final checkBatchResult = jsonDecode(
                                      checkBatchResponse.body,
                                    );
                                    bool batchExists =
                                        checkBatchResult['status'] ==
                                            'success' &&
                                        ((checkBatchResult['data'] != null &&
                                                checkBatchResult['data']
                                                    is Map) ||
                                            (checkBatchResult['batches'] !=
                                                    null &&
                                                checkBatchResult['batches']
                                                    is List &&
                                                checkBatchResult['batches']
                                                    .isNotEmpty));

                                    if (!batchExists) {
                                      // Debug: Print the data being sent
                                      debugPrint(
                                        'Sending batch data: ${jsonEncode(batchData)}',
                                      );

                                      // Create new batch only if it doesn't exist
                                      final batchResponse = await http.post(
                                        Uri.parse(
                                          'https://harvesttogo.is-great.org/back/add/add_batch.php',
                                        ),
                                        headers: {
                                          'Content-Type': 'application/json',
                                        },
                                        body: jsonEncode(batchData),
                                      );

                                      // Debug: Print the response
                                      debugPrint(
                                        'Response from server: ${batchResponse.body}',
                                      );

                                      final batchResult = jsonDecode(
                                        batchResponse.body,
                                      );
                                      if (!batchResult['success']) {
                                        throw Exception(
                                          batchResult['error'] ??
                                              'Failed to create batch',
                                        );
                                      }

                                      // Show success toast for new batch creation
                                      if (mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Batch "$enteredBatchName" created successfully!',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontFamily: 'Roboto',
                                              ),
                                            ),
                                            backgroundColor: const Color(
                                              0xFF347928,
                                            ),
                                            duration: const Duration(
                                              seconds: 2,
                                            ),
                                          ),
                                        );
                                      }
                                    }

                                    // Parse and validate record amount
                                    final recordAmount =
                                        double.tryParse(
                                          recordAmountController.text.trim(),
                                        ) ??
                                        0.00;
                                    if (recordAmount <= 0) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Warning: The ${selectedTab == 0 ? "income" : "expense"} amount is zero or negative.',
                                          ),
                                          duration: const Duration(seconds: 5),
                                          backgroundColor: Colors.orange,
                                        ),
                                      );
                                    }

                                    // Create either income or expense based on selected tab
                                    if (selectedTab == 0) {
                                      // Income
                                      final recordDescription =
                                          recordDescriptionController.text
                                              .trim();
                                      final incomeData = {
                                        'user_id': userId,
                                        'income_from': recordName,
                                        'amount': recordAmount,
                                        'income_date': DateFormat(
                                          'yyyy-MM-dd',
                                        ).format(
                                          selectedDate.toUtc().add(
                                            const Duration(hours: 8),
                                          ),
                                        ),
                                        'batch_name': enteredBatchName,
                                        if (recordDescription.isNotEmpty)
                                          'description': recordDescription,
                                      };

                                      debugPrint(
                                        'Sending income data: ${jsonEncode(incomeData)}',
                                      );

                                      final incomeResponse = await http.post(
                                        Uri.parse(
                                          'https://harvesttogo.is-great.org/back/add/add_income.php',
                                        ),
                                        headers: {
                                          'Content-Type': 'application/json',
                                        },
                                        body: jsonEncode(incomeData),
                                      );

                                      debugPrint(
                                        'Income response from server: ${incomeResponse.body}',
                                      );

                                      final incomeResult = jsonDecode(
                                        incomeResponse.body,
                                      );

                                      if (incomeResult['success'] == true) {
                                        if (!mounted) return;

                                        // Close the dialog first
                                        Navigator.pop(context);

                                        // Refresh the data to update the UI
                                        await fetchExpenses();

                                        // Check if still mounted before showing snackbar
                                        if (!mounted) return;

                                        // Show the appropriate success message
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Income added to ${batchExists ? "existing" : "new"} batch "$enteredBatchName" successfully!',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontFamily: 'Roboto',
                                              ),
                                            ),
                                            backgroundColor: const Color(
                                              0xFF347928,
                                            ),
                                            duration: const Duration(
                                              seconds: 2,
                                            ),
                                          ),
                                        );
                                      } else {
                                        if (!mounted) return;
                                        throw Exception(
                                          incomeResult['message'] ??
                                              'Failed to add income',
                                        );
                                      }
                                    } else {
                                      // Expense
                                      final recordDescription =
                                          recordDescriptionController.text
                                              .trim();
                                      final expenseData = {
                                        'user_id': userId,
                                        'exp_cat': recordName,
                                        'fruit_cat': selectedFruit,
                                        'price': recordAmount,
                                        'date': DateFormat('yyyy-MM-dd').format(
                                          selectedDate.toUtc().add(
                                            const Duration(hours: 8),
                                          ),
                                        ),
                                        'batch_name': enteredBatchName,
                                        if (recordDescription.isNotEmpty)
                                          'description': recordDescription,
                                      };

                                      debugPrint(
                                        'Sending expense data: ${jsonEncode(expenseData)}',
                                      );

                                      final expenseResponse = await http.post(
                                        Uri.parse(
                                          'https://harvesttogo.is-great.org/back/expenses.php',
                                        ),
                                        headers: {
                                          'Content-Type': 'application/json',
                                        },
                                        body: jsonEncode(expenseData),
                                      );

                                      debugPrint(
                                        'Expense response from server: ${expenseResponse.body}',
                                      );

                                      final expenseResult = jsonDecode(
                                        expenseResponse.body,
                                      );

                                      if (expenseResult['status'] ==
                                          'success') {
                                        if (!mounted) return;

                                        // Close the dialog first
                                        Navigator.pop(context);

                                        // Refresh the data to update the UI
                                        await fetchExpenses();

                                        // Check if still mounted before showing snackbar
                                        if (!mounted) return;

                                        // Show the appropriate success message
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Expense added to ${batchExists ? "existing" : "new"} batch "$enteredBatchName" successfully!',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontFamily: 'Roboto',
                                              ),
                                            ),
                                            backgroundColor: const Color(
                                              0xFF347928,
                                            ),
                                            duration: const Duration(
                                              seconds: 2,
                                            ),
                                          ),
                                        );
                                      } else {
                                        if (!mounted) return;
                                        throw Exception(
                                          expenseResult['message'] ??
                                              'Failed to add expense',
                                        );
                                      }
                                    }
                                  } catch (e) {
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Error: ${e.toString()}'),
                                      ),
                                    );
                                  }
                                }
                              },
                              child: const Text('Save'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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

    // Add harvest details if this is a harvest income
    String? notes;
    if (expCat.toLowerCase().contains('harvest') ||
        expCat.toLowerCase().contains('income')) {
      final totalWeight = expense['total_weight']?.toString() ?? '';
      final pricePerKilo = expense['price_per_kilo']?.toString() ?? '';

      if (totalWeight.isNotEmpty && pricePerKilo.isNotEmpty) {
        notes =
            'Total Weight: $totalWeight kg\nAverage Price per Kilo: ₱$pricePerKilo';
      }
    }

    final expenseData = {
      'user_id': userId,
      'exp_cat': expCat,
      'price': price,
      'date': date,
      'fruit_cat': fruitCat,
      'batch_id': batchId,
      'notes': notes, // Add notes field for harvest details
    };
    final response = await http.post(
      Uri.parse('https://harvesttogo.is-great.org/back/expenses.php'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(expenseData),
    );
    debugPrint('Response: ${response.body}');

    // Parse response and show success toast
    try {
      final result = json.decode(response.body);
      if (result['status'] == 'success') {
        await fetchExpenses();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Expense added successfully'),
              backgroundColor: Color(0xFF347928),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 3),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to add expense: ${result['message'] ?? 'Unknown error'}',
              ),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error parsing response: $e');
    }
  }

  // Group expenses by batch_id and date
  Map<String, List<Map<String, dynamic>>> _groupExpensesByBatch([
    List<Map<String, dynamic>>? expensesList,
  ]) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    final list = expensesList ?? allExpenses;
    for (var expense in list) {
      final batchName = expense['batch_name']?.toString() ?? '';
      if (!grouped.containsKey(batchName)) {
        grouped[batchName] = [];
      }
      grouped[batchName]!.add(expense);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    // Sort expenses by date when displaying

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

            // Current Month and Year
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${DateFormat('MMMM').format(DateTime.now())} ${DateTime.now().year}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF347928),
                    ),
                  ),
                  Container(
                    width: 40,
                    height: 3,
                    color: const Color(0xFF347928),
                  ),
                ],
              ),
            ),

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
                      onChanged: (value) {
                        setState(() {
                          // This will trigger a rebuild with the filtered results
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search batch, income, or expense',
                        prefixIcon: const Icon(
                          Icons.search,
                          color: Color(0xFF347928),
                        ),
                        border: OutlineInputBorder(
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
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF347928),
                          ),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        hintStyle: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF347928),
                      border: Border.all(
                        color: const Color(0xFFFCCD2A),
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.filter_alt,
                        color: Color(0xFFFCCD2A),
                      ),
                      tooltip: 'Filter by Month/Year',
                      onPressed: () async {
                        await showDialog(
                          context: context,
                          builder: (ctx) {
                            int? tempMonth = selectedMonth;
                            int? tempYear = selectedYear;
                            return AlertDialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              title: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Filter by Month & Year',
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
                              content: Row(
                                children: [
                                  // Month Dropdown
                                  Expanded(
                                    child: DropdownButtonFormField<int>(
                                      initialValue: tempMonth,
                                      decoration: InputDecoration(
                                        labelText: 'Month',
                                        labelStyle: const TextStyle(
                                          color: Color(0xFF347928),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: Color(0xFF347928),
                                            width: 1.3,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: Color(0xFF347928),
                                            width: 1.3,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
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
                                      decoration: InputDecoration(
                                        labelText: 'Year',
                                        labelStyle: const TextStyle(
                                          color: Color(0xFF347928),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: Color(0xFF347928),
                                            width: 1.3,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: Color(0xFF347928),
                                            width: 1.3,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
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
                                Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: const Color(0xFFFCCD2A),
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: TextButton(
                                    onPressed: () => Navigator.of(ctx).pop(),
                                    child: const Text(
                                      'Cancel',
                                      style: TextStyle(
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF347928),
                                    border: Border.all(
                                      color: const Color(0xFFFCCD2A),
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: ElevatedButton(
                                    onPressed: () {
                                      setState(() {
                                        selectedMonth = tempMonth;
                                        selectedYear = tempYear;
                                      });
                                      Navigator.of(ctx).pop();
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF347928),
                                      foregroundColor: const Color(0xFFFCCD2A),
                                    ),
                                    child: const Text('Apply'),
                                  ),
                                ),
                                if (selectedMonth != null ||
                                    selectedYear != null)
                                  Container(
                                    margin: const EdgeInsets.only(left: 8),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: const Color(0xFFFCCD2A),
                                        width: 1,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: TextButton(
                                      onPressed: () {
                                        setState(() {
                                          selectedMonth = null;
                                          selectedYear = null;
                                        });
                                        Navigator.of(ctx).pop();
                                      },
                                      child: const Text(
                                        'Clear',
                                        style: TextStyle(
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        );
                      },
                    ),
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
                                                    final batchId =
                                                        parts.isNotEmpty
                                                            ? parts[0]
                                                            : '';
                                                    final date =
                                                        parts.length > 1
                                                            ? parts[1]
                                                            : '';
                                                    String batchTitle =
                                                        'Batch: $batchId';
                                                    String subtitleDate =
                                                        'Date: $date';
                                                    try {
                                                      final dateTime =
                                                          _parseDate(date) ??
                                                          DateTime.now();
                                                      final formattedDate =
                                                          DateFormat(
                                                            'MMMM d, yyyy',
                                                          ).format(dateTime);
                                                      batchTitle =
                                                          'Batch: $batchId';
                                                      subtitleDate =
                                                          'Date: $formattedDate';
                                                    } catch (_) {
                                                      // Keep default values if date parsing fails or date is empty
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
                                      // selectedBatchKey is the batch name (grouped by batch_name)
                                      final batchName = selectedBatchKey;
                                      String date =
                                          batchInfoMap[batchName]?['date']
                                              ?.toString() ??
                                          '';
                                      final batchExpenses =
                                          grouped[selectedBatchKey] ??
                                          grouped[batchName] ??
                                          [];
                                      if (!context.mounted) return;

                                      // Create text controller for name confirmation
                                      final nameController =
                                          TextEditingController();
                                      final formKey = GlobalKey<FormState>();

                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        barrierDismissible:
                                            false, // Prevent dismissing by tapping outside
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
                                              content: Form(
                                                key: formKey,
                                                child: SingleChildScrollView(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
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
                                                      const SizedBox(
                                                        height: 16,
                                                      ),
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
                                                            width: 1.5,
                                                          ),
                                                        ),
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            const Text(
                                                              'Batch Details:',
                                                              style: TextStyle(
                                                                color: Color(
                                                                  0xFF347928,
                                                                ),
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                fontFamily:
                                                                    'Roboto',
                                                                fontSize: 15,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              height: 6,
                                                            ),
                                                            Text(
                                                              'Batch Name: $batchName',
                                                              style: const TextStyle(
                                                                color: Color(
                                                                  0xFF347928,
                                                                ),
                                                                fontFamily:
                                                                    'Roboto',
                                                                fontSize: 14,
                                                              ),
                                                            ),
                                                            if (date
                                                                .isNotEmpty) ...[
                                                              const SizedBox(
                                                                height: 4,
                                                              ),
                                                              Text(
                                                                'Date: $date',
                                                                style: const TextStyle(
                                                                  color: Color(
                                                                    0xFF347928,
                                                                  ),
                                                                  fontFamily:
                                                                      'Roboto',
                                                                  fontSize: 14,
                                                                ),
                                                              ),
                                                            ],
                                                            const SizedBox(
                                                              height: 4,
                                                            ),
                                                            Text(
                                                              'Total Expenses: ${batchExpenses.length}',
                                                              style: const TextStyle(
                                                                color: Color(
                                                                  0xFF347928,
                                                                ),
                                                                fontFamily:
                                                                    'Roboto',
                                                                fontSize: 14,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(
                                                        height: 20,
                                                      ),
                                                      const Text(
                                                        'To confirm deletion, please type the batch name below:',
                                                        style: TextStyle(
                                                          color: Colors.red,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 14,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 8),
                                                      TextFormField(
                                                        controller:
                                                            nameController,
                                                        decoration: InputDecoration(
                                                          labelText:
                                                              'Type "$batchName" to confirm',
                                                          border:
                                                              OutlineInputBorder(),
                                                          focusedBorder:
                                                              OutlineInputBorder(
                                                                borderSide:
                                                                    BorderSide(
                                                                      color: Color(
                                                                        0xFF347928,
                                                                      ),
                                                                      width: 2,
                                                                    ),
                                                              ),
                                                        ),
                                                        validator: (value) {
                                                          if (value == null ||
                                                              value.trim() !=
                                                                  batchName) {
                                                            return 'Batch name does not match';
                                                          }
                                                          return null;
                                                        },
                                                      ),
                                                    ],
                                                  ),
                                                ),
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
                                                  onPressed: () {
                                                    if (formKey.currentState
                                                            ?.validate() ??
                                                        false) {
                                                      Navigator.of(
                                                        ctx,
                                                      ).pop(true);
                                                    }
                                                  },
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

                                      debugPrint(
                                        '🗑️ DELETE BATCH DIALOG RESULT: $confirm',
                                      );

                                      if (confirm == true) {
                                        debugPrint(
                                          '✅ User confirmed deletion - proceeding with batch delete',
                                        );
                                        try {
                                          // Get batch_id from batchInfoMap
                                          var batchId =
                                              batchInfoMap[batchName]?['id'];
                                          if (batchId is int) {
                                            batchId = batchId.toString();
                                          } else if (batchId != null) {
                                            batchId = batchId.toString();
                                          }

                                          if (batchId != null &&
                                              batchId.isNotEmpty) {
                                            // Delete the entire batch (which cascades to trees, notes, etc.)
                                            final batchResponse = await http.post(
                                              Uri.parse(
                                                'https://harvesttogo.is-great.org/back/delete/delete_batch.php',
                                              ),
                                              body: {'batch_id': batchId},
                                            );

                                            final batchResult = jsonDecode(
                                              batchResponse.body,
                                            );
                                            if (batchResult['success'] !=
                                                true) {
                                              throw Exception(
                                                batchResult['error'] ??
                                                    'Failed to delete batch',
                                              );
                                            }
                                          }

                                          // Delete all expenses in the batch
                                          for (final exp in batchExpenses) {
                                            final rawId = exp['expense_id'];
                                            final expId =
                                                rawId is int
                                                    ? rawId
                                                    : int.tryParse(
                                                      rawId?.toString() ?? '',
                                                    );
                                            if (expId != null) {
                                              await deleteExpense(expId);
                                            }
                                          }

                                          // Delete all incomes in the batch
                                          if (batchName.isNotEmpty) {
                                            // Fetch incomes for this batch
                                            final userId =
                                                MySQLAuthService
                                                    .userData?['user_id'];
                                            final incomesUri = Uri.parse(
                                              'https://harvesttogo.is-great.org/back/get/get_incomes.php',
                                            ).replace(
                                              queryParameters: {
                                                'user_id': userId.toString(),
                                                'batch_name': batchName,
                                              },
                                            );

                                            final incomesResp = await http.get(
                                              incomesUri,
                                            );
                                            if (incomesResp.statusCode == 200) {
                                              final incomesJson = jsonDecode(
                                                incomesResp.body,
                                              );
                                              if (incomesJson['success'] ==
                                                      true &&
                                                  incomesJson['incomes']
                                                      is List) {
                                                final incomes =
                                                    incomesJson['incomes']
                                                        as List;

                                                // Delete each income
                                                for (final income in incomes) {
                                                  final incomeId =
                                                      income['income_id'];
                                                  await http.post(
                                                    Uri.parse(
                                                      'https://harvesttogo.is-great.org/back/delete/delete_income.php',
                                                    ),
                                                    headers: {
                                                      'Content-Type':
                                                          'application/json',
                                                    },
                                                    body: jsonEncode({
                                                      'income_id': incomeId,
                                                    }),
                                                  );
                                                }
                                              }
                                            }
                                          }

                                          if (context.mounted) {
                                            await fetchExpenses();
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Batch deleted successfully!',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontFamily: 'Roboto',
                                                  ),
                                                ),
                                                backgroundColor: Color(
                                                  0xFF347928,
                                                ),
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                          }
                                        } catch (e) {
                                          debugPrint(
                                            'Error deleting batch: $e',
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Error deleting batch: $e',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontFamily: 'Roboto',
                                                  ),
                                                ),
                                                backgroundColor: Colors.red,
                                                duration: const Duration(
                                                  seconds: 3,
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      } else {
                                        debugPrint(
                                          '❌ User cancelled deletion or dialog dismissed - confirm value: $confirm',
                                        );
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
                  filteredExpenses.isEmpty
                      ? const Center(child: Text("No matching expenses found."))
                      : ListView(
                        padding: const EdgeInsets.all(16),
                        children:
                            (() {
                              // Remove duplicate entries by expense_id
                              final unique = <dynamic, Map<String, dynamic>>{};
                              for (var exp in filteredExpenses) {
                                final key =
                                    exp['expense_id'] ??
                                    '${exp['exp_cat']}_${exp['price']}_${exp['date']}';
                                unique[key] = exp;
                              }
                              final dedupedList = unique.values.toList();
                              // Group by batch
                              final grouped = _groupExpensesByBatch(
                                dedupedList..sort(
                                  (a, b) => (b['date'] ?? '').compareTo(
                                    a['date'] ?? '',
                                  ),
                                ),
                              );
                              return grouped.entries.map((entry) {
                                final batchKey = entry.key;
                                final parts = batchKey.split('|');
                                final batchName = parts[0];
                                // Prefer batchInfoMap date if available
                                String date = '';
                                if (batchInfoMap.containsKey(batchName) &&
                                    (batchInfoMap[batchName]?['date']
                                            ?.toString()
                                            .isNotEmpty ??
                                        false)) {
                                  date =
                                      batchInfoMap[batchName]?['date']
                                          ?.toString() ??
                                      '';
                                } else {
                                  date = parts.length > 1 ? parts[1] : '';
                                }
                                // Fallback: use earliest expense date in this group if parsing fails
                                DateTime? dateTime = _parseDate(date);
                                if (dateTime == null &&
                                    entry.value.isNotEmpty) {
                                  // Find earliest expense date in the group
                                  for (final exp in entry.value) {
                                    final d = _parseDate(
                                      exp['date']?.toString() ?? '',
                                    );
                                    if (d != null &&
                                        (dateTime == null ||
                                            d.isBefore(dateTime)))
                                      dateTime = d;
                                  }
                                }
                                // Final fallback: epoch date to avoid showing 'now'
                                dateTime ??= DateTime.utc(1970);
                                final formattedDate = DateFormat(
                                  'MMMM d, yyyy',
                                ).format(
                                  dateTime.toUtc().add(
                                    const Duration(hours: 8),
                                  ),
                                );
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 16),
                                  elevation: 2,
                                  child: ListTile(
                                    title: Text(
                                      'Batch: $batchName',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    subtitle: Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_today,
                                          size: 14,
                                          color: Color(0xFF347928),
                                        ),
                                        const SizedBox(width: 6),
                                        Text('Date: $formattedDate'),
                                      ],
                                    ),
                                    trailing: const Icon(
                                      Icons.arrow_forward_ios,
                                      size: 16,
                                    ),
                                    onTap: () async {
                                      // Get the batch information
                                      debugPrint('=== EXPENSES.DART DEBUG ===');
                                      debugPrint(
                                        'BatchInfo for $batchName: ${batchInfoMap[batchName]}',
                                      );
                                      debugPrint('BatchKey: $batchKey');
                                      var batchId =
                                          batchInfoMap[batchName]?['id'];
                                      debugPrint(
                                        'Raw batch_id from server: $batchId',
                                      );
                                      // If batchId is missing, try fetching it from server (get_batch.php)
                                      if (batchId == null ||
                                          batchId.toString().trim().isEmpty) {
                                        try {
                                          final userId =
                                              MySQLAuthService
                                                  .userData?['user_id'];
                                          final uri = Uri.parse(
                                            'https://harvesttogo.is-great.org/back/get/get_batch.php',
                                          ).replace(
                                            queryParameters: {
                                              'batch_name': batchName,
                                              'user_id':
                                                  userId?.toString() ?? '',
                                            },
                                          );
                                          debugPrint(
                                            'Fetching batch before navigation: $uri',
                                          );
                                          final resp = await http.get(uri);
                                          debugPrint(
                                            'get_batch navigation response: ${resp.statusCode} ${resp.body}',
                                          );
                                          if (resp.statusCode == 200) {
                                            final jr = jsonDecode(resp.body);
                                            Map<String, dynamic>? data;
                                            if (jr is Map &&
                                                jr['data'] != null &&
                                                jr['data'] is Map) {
                                              data = Map<String, dynamic>.from(
                                                jr['data'],
                                              );
                                            } else if (jr is Map &&
                                                jr['batches'] != null &&
                                                jr['batches'] is List &&
                                                jr['batches'].isNotEmpty) {
                                              // 🔍 FIX: Find the matching batch by name instead of taking first element
                                              final batches =
                                                  jr['batches'] as List;
                                              debugPrint(
                                                '🔍 Searching for batch "$batchName" in ${batches.length} batches',
                                              );
                                              try {
                                                data = Map<
                                                  String,
                                                  dynamic
                                                >.from(
                                                  batches.firstWhere(
                                                    (b) =>
                                                        (b['name'] ??
                                                            b['batch_name']) ==
                                                        batchName,
                                                    orElse: () => batches[0],
                                                  ),
                                                );
                                                debugPrint(
                                                  '✅ Found matching batch: batch_id=${data['batch_id']}, name=${data['name']}',
                                                );
                                              } catch (e) {
                                                debugPrint(
                                                  '⚠️ Error finding batch: $e - using first batch',
                                                );
                                                data =
                                                    Map<String, dynamic>.from(
                                                      batches[0],
                                                    );
                                              }
                                            }
                                            if (data != null) {
                                              batchId =
                                                  data['batch_id'] ??
                                                  data['id'] ??
                                                  data['ID'] ??
                                                  data['batchId'];
                                            }
                                          }
                                        } catch (e) {
                                          debugPrint(
                                            'Error fetching batch id before navigation: $e',
                                          );
                                        }
                                      }

                                      // Create batch object with actual batch ID
                                      Map<String, dynamic> batch = {
                                        'batch_id': batchId,
                                        'name': batchName,
                                        'created_at': date,
                                        'fruit_name':
                                            batchInfoMap[batchName]?['fruit_cat'],
                                        'tree_count':
                                            batchInfoMap[batchName]?['tree_count'],
                                        'farm_name':
                                            batchInfoMap[batchName]?['farm_name'],
                                      };
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (context) => BatchExpenseDetails(
                                                batch: batch,
                                              ),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              }).toList();
                            })(),
                      ),
            ),
            // Monthly Expenses (excluding harvest income)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 4.0,
              ),
              child: Text(
                "Monthly Expense: ₱${filteredByMonthYear.where((item) => !item['exp_cat'].toString().toLowerCase().contains('harvest income')).fold(0.0, (sum, item) => sum + (item['price'] is num ? item['price'] : double.tryParse(item['price'].toString()) ?? 0.0)).toStringAsFixed(2)}",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Color.fromARGB(255, 255, 104, 93),
                ),
              ),
            ),
            // Monthly Earned (ALL income types)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 4.0,
              ),
              child: Text(
                "Monthly Earned: ₱${filteredByMonthYear.where((item) => item['is_income'] == true || (item['exp_cat']?.toString().toLowerCase().contains('income') ?? false)).fold(0.0, (sum, item) => sum + (item['price'] is num ? item['price'] : double.tryParse(item['price'].toString()) ?? 0.0)).toStringAsFixed(2)}",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Color(0xFF347928),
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

  static const List<String> expenseCategories = [
    'Abono (Fertilizer)',
    'Gamot (Pesticides)',
    'Sahod (Labor)',
    'Kuryente (Electricity)',
    'Tubig (Water)',
    'Pamasahe (Transportation)',
    'Pagkain (Food)',
    'Kubol (Shelter)',
    'Tools & Equipment',
    'Upa sa Lupa (Land Rent)',
    'Iba pa (Others)',
  ];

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

Widget _buildCategoryInput({
  required TextEditingController controller,
  required String label,
  required List<String> categories,
  bool showToggle = true,
}) {
  return StatefulBuilder(
    builder: (context, setState) {
      bool useDropdown = true;

      return Column(
        children: [
          Row(
            children: [
              Expanded(
                child:
                    useDropdown
                        ? DropdownButtonFormField<String>(
                          value:
                              categories.contains(controller.text)
                                  ? controller.text
                                  : null,
                          decoration: InputDecoration(
                            labelText: label,
                            filled: true,
                            fillColor: Colors.white,
                            border: const OutlineInputBorder(),
                          ),
                          items:
                              categories.map((category) {
                                return DropdownMenuItem(
                                  value: category,
                                  child: Text(category),
                                );
                              }).toList(),
                          onChanged: (value) {
                            if (value != null) {
                              controller.text = value;
                            }
                          },
                          validator:
                              (val) =>
                                  val == null || val.isEmpty
                                      ? 'Required'
                                      : null,
                        )
                        : TextFormField(
                          controller: controller,
                          decoration: InputDecoration(
                            labelText: label,
                            filled: true,
                            fillColor: Colors.white,
                            border: const OutlineInputBorder(),
                          ),
                          validator:
                              (val) =>
                                  val == null || val.isEmpty
                                      ? 'Required'
                                      : null,
                        ),
              ),
              if (showToggle) ...[
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    useDropdown ? Icons.list : Icons.edit,
                    color: const Color(0xFF99A7B5),
                  ),
                  onPressed: () {
                    setState(() {
                      useDropdown = !useDropdown;
                    });
                  },
                ),
              ],
            ],
          ),
        ],
      );
    },
  );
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
    final TextEditingController descriptionController = TextEditingController(
      text: initialExpense?['description'] ?? '',
    );
    DateTime selectedDate =
        initialExpense != null && initialExpense['date'] != null
            ? (_parseDate(initialExpense['date'].toString()) ?? DateTime.now())
            : (_parseDate(widget.date) ?? DateTime.now());
    DateTime? harvestDate =
        initialExpense != null && initialExpense['exptd_harvest'] != null
            ? _parseDate(initialExpense['exptd_harvest'].toString())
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
                  _buildCategoryInput(
                    controller: expCatController,
                    label: 'Expense Category',
                    categories: expenseCategories,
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
                  TextFormField(
                    controller: descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Description (Optional)',
                      hintText: 'e.g., Bought fertilizer',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                    ),
                    maxLength: 50,
                    maxLines: 2,
                    minLines: 1,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate:
                            harvestDate ??
                            DateTime.now().toUtc().add(
                              const Duration(hours: 8),
                            ),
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
                        final price = double.parse(priceController.text);
                        if (price <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Warning: The expense amount is zero or negative. This tree may need updating later.',
                              ),
                              duration: Duration(seconds: 5),
                              backgroundColor: Colors.orange,
                            ),
                          );
                        }

                        final userId = MySQLAuthService.userData?['user_id'];
                        final description = descriptionController.text.trim();
                        final expense = {
                          'user_id': userId,
                          'exp_cat': expCatController.text,
                          'fruit_cat': selectedFruit,
                          'price': price,
                          'date': DateFormat('yyyy-MM-dd').format(selectedDate),
                          'batch_name': widget.batchName,
                          'exptd_harvest':
                              harvestDate != null
                                  ? DateFormat(
                                    'yyyy-MM-dd',
                                  ).format(harvestDate!)
                                  : null,
                          if (description.isNotEmpty)
                            'description': description,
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
          // Parse date and adjust to Philippine time
          final dt = (_parseDate(dateStr) ?? DateTime.now()).toUtc().add(
            const Duration(hours: 8),
          );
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
                                      final nameController =
                                          TextEditingController();
                                      final formKey = GlobalKey<FormState>();
                                      final expenseName =
                                          expense['exp_cat']?.toString() ?? '';

                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder:
                                            (ctx) => AlertDialog(
                                              title: const Text(
                                                'Confirm Delete',
                                              ),
                                              content: Form(
                                                key: formKey,
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Are you sure you want to delete "$expenseName"?',
                                                    ),
                                                    const SizedBox(height: 16),
                                                    const Text(
                                                      'To confirm, please type the expense name below:',
                                                      style: TextStyle(
                                                        color: Colors.red,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 8),
                                                    TextFormField(
                                                      controller:
                                                          nameController,
                                                      decoration: InputDecoration(
                                                        labelText:
                                                            'Type "$expenseName" to confirm',
                                                        border:
                                                            OutlineInputBorder(),
                                                      ),
                                                      validator: (value) {
                                                        if (value == null ||
                                                            value.trim() !=
                                                                expenseName) {
                                                          return 'Expense name does not match';
                                                        }
                                                        return null;
                                                      },
                                                    ),
                                                  ],
                                                ),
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
                                                  onPressed: () {
                                                    if (formKey.currentState
                                                            ?.validate() ??
                                                        false) {
                                                      Navigator.of(
                                                        ctx,
                                                      ).pop(true);
                                                    }
                                                  },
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
    case 'papaya':
      return 2;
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
