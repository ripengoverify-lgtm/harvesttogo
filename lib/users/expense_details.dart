import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../mysql_auth_service.dart';

// Local robust date parser to accept multiple formats (date-only and datetime)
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

class BatchExpenseDetails extends StatefulWidget {
  final Map<String, dynamic> batch;

  const BatchExpenseDetails({super.key, required this.batch});

  @override
  State<BatchExpenseDetails> createState() => _BatchExpenseDetailsState();
}

class _BatchExpenseDetailsState extends State<BatchExpenseDetails>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> expenses = [];
  Timer? _refreshTimer;
  bool _isDisposed = false;
  bool isLoading = false;
  bool _isDeleteMode = false;
  final Set<int> _selectedForDelete = {};
  late TabController _tabController;
  Map<String, dynamic>? _currentBatchData; // Store updated batch data

  // Color constants
  static const _greenBg = Color.fromRGBO(52, 121, 40, 0.1);
  static const _redBg = Color.fromRGBO(244, 67, 54, 0.1);
  static const _yellowBg = Color.fromRGBO(252, 205, 42, 0.2);

  // Category lists (copied to mirror expenses.dart behavior)
  static const List<String> _incomeCategories = [
    'Pagtatanim o Crop Production',
    'Livestock at Poultry',
    'Agroforestry at Plantation Crops',
    'Mga Naprosesong Produkto o Value-Added Products',
    'Agri-Tourism at Farm Services',
    'Suporta o Subsidy mula sa Gobyerno',
  ];

  static const List<String> _expenseCategories = [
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

  Widget _buildCategoryInput({
    required bool isIncome,
    required TextEditingController controller,
    required StateSetter setState,
    required bool useDropdown,
    required Function(bool) onToggleMode,
    String? selectedCategory,
    required Function(String?) onCategoryChanged,
    required String labelWhenManual,
  }) {
    final categories = isIncome ? _incomeCategories : _expenseCategories;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isIncome ? 'Income Description' : 'Expense Name',
              style: const TextStyle(color: Color(0xFF347928), fontSize: 14),
            ),
            IconButton(
              icon: Icon(
                useDropdown ? Icons.list : Icons.edit,
                color: const Color(0xFF347928),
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF347928), width: 1.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: selectedCategory,
                hint: const Text('Select a category'),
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
              labelText: labelWhenManual,
              hintText:
                  isIncome
                      ? 'e.g., Sold fertilizer, Partial fruit sale'
                      : 'e.g., Fertilizer, Labor',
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
            validator: (val) => val == null || val.isEmpty ? 'Required' : null,
          ),
      ],
    );
  }

  // Combined handler for Add Record with tabs
  Future<void> _handleAddRecord() async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    final descriptionController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    int selectedTab = 0; // 0 = Income, 1 = Expense
    bool useIncomeDropdown = true;
    bool useExpenseDropdown = true;
    String? selectedIncomeCategory;
    String? selectedExpenseCategory;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;

        return StatefulBuilder(
          builder:
              (context, setDialogState) => Dialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Container(
                  width: screenWidth * 0.9, // 90% of screen width
                  constraints: BoxConstraints(
                    maxWidth: 500, // Max width for larger screens
                    maxHeight: screenHeight * 0.7, // 70% of screen height
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header with green text and underline
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(12),
                            topRight: Radius.circular(12),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Add Record',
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
                              color: const Color(0xFF347928),
                            ),
                          ],
                        ),
                      ),
                      // Tabs for Income/Expense selection
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        color: Colors.white,
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap:
                                    () => setDialogState(() => selectedTab = 0),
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
                                    borderRadius: BorderRadius.circular(8),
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
                                    () => setDialogState(() => selectedTab = 1),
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
                                    borderRadius: BorderRadius.circular(8),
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
                      ),
                      // Form Content - Fixed Height Container
                      Flexible(
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Form(
                              key: formKey,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildCategoryInput(
                                    isIncome: selectedTab == 0,
                                    controller: nameController,
                                    setState: setDialogState,
                                    useDropdown:
                                        selectedTab == 0
                                            ? useIncomeDropdown
                                            : useExpenseDropdown,
                                    onToggleMode: (bool useDropdown) {
                                      setDialogState(() {
                                        if (selectedTab == 0) {
                                          useIncomeDropdown = useDropdown;
                                          if (useDropdown)
                                            nameController.text =
                                                selectedIncomeCategory ?? '';
                                        } else {
                                          useExpenseDropdown = useDropdown;
                                          if (useDropdown)
                                            nameController.text =
                                                selectedExpenseCategory ?? '';
                                        }
                                      });
                                    },
                                    selectedCategory:
                                        selectedTab == 0
                                            ? selectedIncomeCategory
                                            : selectedExpenseCategory,
                                    onCategoryChanged: (String? category) {
                                      setDialogState(() {
                                        if (selectedTab == 0) {
                                          selectedIncomeCategory = category;
                                          nameController.text = category ?? '';
                                        } else {
                                          selectedExpenseCategory = category;
                                          nameController.text = category ?? '';
                                        }
                                      });
                                    },
                                    labelWhenManual:
                                        selectedTab == 0
                                            ? 'Income Description'
                                            : 'Expense Name',
                                  ),
                                  const SizedBox(height: 16),
                                  TextFormField(
                                    controller: amountController,
                                    keyboardType: TextInputType.number,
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
                                    ),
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
                                    controller: descriptionController,
                                    maxLines: 3,
                                    decoration: InputDecoration(
                                      labelText: 'Description (Optional)',
                                      hintText: 'Add notes or details',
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
                                  ),
                                  const SizedBox(height: 16),
                                  GestureDetector(
                                    onTap: () async {
                                      final picked = await showDatePicker(
                                        context: context,
                                        initialDate: selectedDate,
                                        firstDate: DateTime(2020),
                                        lastDate: DateTime(2100),
                                      );
                                      if (picked != null) {
                                        setDialogState(
                                          () => selectedDate = picked,
                                        );
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                        horizontal: 16,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: Color(0xFF347928),
                                          width: 1.5,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Date: ${DateFormat('MMMM d, yyyy').format(selectedDate)}',
                                            style: const TextStyle(
                                              fontSize: 14,
                                            ),
                                          ),
                                          const Icon(
                                            Icons.calendar_today,
                                            color: Color(0xFF347928),
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                    ),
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
                            bottomLeft: Radius.circular(12),
                            bottomRight: Radius.circular(12),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Color(0xFF347928),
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
                                onPressed: () {
                                  if (formKey.currentState?.validate() ??
                                      false) {
                                    Navigator.pop(context, {
                                      'type':
                                          selectedTab == 0
                                              ? 'income'
                                              : 'expense',
                                      'name': nameController.text.trim(),
                                      'amount': amountController.text.trim(),
                                      'date': DateFormat(
                                        'yyyy-MM-dd',
                                      ).format(selectedDate),
                                      'description':
                                          descriptionController.text.trim(),
                                    });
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
              ),
        );
      },
    );

    if (result != null) {
      if (result['type'] == 'income') {
        await _saveIncome(result);
      } else {
        await _saveExpense(result);
      }
    }

    nameController.dispose();
    amountController.dispose();
    descriptionController.dispose();
  }

  Future<void> _saveExpense(Map<String, dynamic> data) async {
    final batchData = _currentBatchData ?? widget.batch;
    final payload = {
      'user_id': MySQLAuthService.userData?['user_id'].toString(),
      'batch_name':
          batchData['name']?.toString() ?? batchData['batch_name']?.toString(),
      'exp_cat': data['name'],
      'price': data['amount'],
      'date': data['date'],
      if (data['description'] != null &&
          data['description'].toString().isNotEmpty)
        'description': data['description'],
    };

    try {
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/expenses.php'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      final responseData = jsonDecode(response.body);
      if (responseData['status'] == 'success') {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Expense added successfully')),
        );
        await fetchExpenses();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error: ${responseData['message'] ?? 'Unknown error'}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _saveIncome(Map<String, dynamic> data) async {
    final batchData = _currentBatchData ?? widget.batch;
    try {
      final payload = {
        'user_id': MySQLAuthService.userData?['user_id'].toString(),
        'batch_name':
            batchData['name']?.toString() ??
            batchData['batch_name']?.toString(),
        'amount': data['amount'],
        'income_from': data['name'],
        'income_date': data['date'],
      };

      if (data['description'] != null &&
          data['description'].toString().isNotEmpty) {
        payload['description'] = data['description'];
      }

      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/add/add_income.php'),
        body: payload,
      );

      final responseData = jsonDecode(response.body);
      if (responseData['success'] == true) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Income added successfully')),
        );
        await fetchExpenses();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error: ${responseData['message'] ?? 'Unknown error'}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _handleAddExpense() async {
    final formKey = GlobalKey<FormState>();
    final expenseNameController = TextEditingController();
    final expenseAmountController = TextEditingController();
    DateTime selectedDate = DateTime.now();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setState) => AlertDialog(
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Add Expense',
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
                            controller: expenseNameController,
                            decoration: InputDecoration(
                              labelText: 'Expense Name',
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
                            validator:
                                (val) =>
                                    val == null || val.isEmpty
                                        ? 'Required'
                                        : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: expenseAmountController,
                            keyboardType: TextInputType.number,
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
                            ),
                            validator: (val) {
                              if (val == null || val.isEmpty) return 'Required';
                              if (double.tryParse(val) == null)
                                return 'Invalid amount';
                              if (double.parse(val) <= 0)
                                return 'Amount must be greater than 0';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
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
                                        onPrimary: Colors.white,
                                      ),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (picked != null) {
                                setState(() => selectedDate = picked);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: const Color(0xFF347928),
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today,
                                    color: Color(0xFF347928),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Date: ${DateFormat('MMMM d, y').format(selectedDate)}',
                                    style: const TextStyle(
                                      color: Color(0xFF347928),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(color: Color(0xFF347928)),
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
                          if (formKey.currentState?.validate() ?? false) {
                            Navigator.pop(context, {
                              'user_id': MySQLAuthService.userData?['user_id'],
                              'exp_cat': expenseNameController.text.trim(),
                              'price': double.parse(
                                expenseAmountController.text.trim(),
                              ),
                              'date': DateFormat(
                                'yyyy-MM-dd',
                              ).format(selectedDate),
                              'batch_name': widget.batch['name'],
                              'batch_id': widget.batch['batch_id'],
                            });
                          }
                        },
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
                        child: const Text('Add'),
                      ),
                    ),
                  ],
                ),
          ),
    );

    if (result != null) {
      try {
        final response = await http.post(
          Uri.parse('https://harvesttogo.is-great.org/back/expenses.php'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(result),
        );

        final responseData = jsonDecode(response.body);
        if (responseData['status'] == 'success') {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Expense added successfully')),
          );
          await fetchExpenses();
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error: ${responseData['message'] ?? 'Unknown error'}',
              ),
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _handleAddIncome() async {
    final formKey = GlobalKey<FormState>();
    final incomeFromController = TextEditingController();
    final incomeAmountController = TextEditingController();
    DateTime selectedDate = DateTime.now();

    await showDialog<Map<String, dynamic>>(
      // Dialog result handled internally
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setState) => AlertDialog(
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Add Income',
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
                            controller: incomeFromController,
                            decoration: InputDecoration(
                              labelText: 'Income Description',
                              hintText:
                                  'e.g., Sold fertilizer, Partial fruit sale',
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
                            validator:
                                (val) =>
                                    val == null || val.isEmpty
                                        ? 'Required'
                                        : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: incomeAmountController,
                            keyboardType: TextInputType.number,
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
                            ),
                            validator: (val) {
                              if (val == null || val.isEmpty) return 'Required';
                              if (double.tryParse(val) == null)
                                return 'Invalid amount';
                              if (double.parse(val) <= 0)
                                return 'Amount must be greater than 0';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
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
                                        onPrimary: Colors.white,
                                      ),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (picked != null)
                                setState(() => selectedDate = picked);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: const Color(0xFF347928),
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today,
                                    color: Color(0xFF347928),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Date: ${DateFormat('MMMM d, y').format(selectedDate)}',
                                    style: const TextStyle(
                                      color: Color(0xFF347928),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(color: Color(0xFF347928)),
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
                        onPressed: () async {
                          if (formKey.currentState?.validate() ?? false) {
                            await http.post(
                              Uri.parse(
                                'https://harvesttogo.is-great.org/back/insert/add_income.php',
                              ),
                              body: {
                                'user_id':
                                    MySQLAuthService.userData?['user_id']
                                        .toString(),
                                'batch_id': widget.batch['batch_id'].toString(),
                                'amount': incomeAmountController.text.trim(),
                                'income_from': incomeFromController.text.trim(),
                                'income_date': DateFormat(
                                  'yyyy-MM-dd',
                                ).format(selectedDate),
                              },
                            );
                            Navigator.of(context).pop();

                            // This section intentionally left empty as we'll handle the API call later

                            try {
                              // Ensure batch_id is valid (some batches may lack numeric id)
                              var batchId = widget.batch['batch_id'];
                              final batchName =
                                  widget.batch['name']?.toString() ?? '';
                              final userId =
                                  MySQLAuthService.userData?['user_id'];
                              if (userId == null ||
                                  (userId is String && userId.isEmpty)) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('User not logged in'),
                                  ),
                                );
                                return;
                              }

                              // Try to fetch batch info by name if batchId missing or empty
                              if (batchId == null ||
                                  batchId.toString().trim().isEmpty) {
                                try {
                                  final uri = Uri.parse(
                                    'https://harvesttogo.is-great.org/back/get/get_batch.php?batch_name=${Uri.encodeComponent(batchName)}&user_id=$userId',
                                  );
                                  final r = await http.get(uri);
                                  debugPrint(
                                    'get_batch response: ${r.statusCode} ${r.body}',
                                  );
                                  if (r.statusCode == 200) {
                                    final jr = jsonDecode(r.body);
                                    Map<String, dynamic>? data;
                                    if (jr is Map && jr['data'] != null) {
                                      if (jr['data'] is Map)
                                        data = Map<String, dynamic>.from(
                                          jr['data'],
                                        );
                                    }
                                    if (data == null &&
                                        jr is Map &&
                                        jr['batches'] != null &&
                                        jr['batches'] is List &&
                                        jr['batches'].isNotEmpty) {
                                      data = Map<String, dynamic>.from(
                                        jr['batches'][0],
                                      );
                                    }
                                    // Fallback: if response itself is a single batch object
                                    if (data == null &&
                                        jr is Map &&
                                        (jr['id'] != null ||
                                            jr['batch_id'] != null)) {
                                      data = jr.map(
                                        (k, v) => MapEntry(k.toString(), v),
                                      );
                                    }

                                    if (data != null) {
                                      // Try many possible id keys
                                      final possibleIdKeys = [
                                        'id',
                                        'batch_id',
                                        'batchId',
                                        'ID',
                                        'batchID',
                                      ];
                                      for (final k in possibleIdKeys) {
                                        if (data.containsKey(k) &&
                                            data[k] != null &&
                                            data[k]
                                                .toString()
                                                .trim()
                                                .isNotEmpty) {
                                          batchId = data[k];
                                          break;
                                        }
                                      }
                                      // last resort: find any numeric-like value
                                      if (batchId == null) {
                                        for (final entry in data.entries) {
                                          final val = entry.value;
                                          if (val != null &&
                                              int.tryParse(val.toString()) !=
                                                  null) {
                                            batchId = val;
                                            break;
                                          }
                                        }
                                      }
                                    }
                                  }
                                } catch (e) {
                                  debugPrint(
                                    'Error fetching batch by name: $e',
                                  );
                                }
                              }

                              // If still missing, attempt to create batch then re-fetch
                              if (batchId == null ||
                                  batchId.toString().isEmpty) {
                                try {
                                  final now = DateTime.now().toUtc().add(
                                    const Duration(hours: 8),
                                  );
                                  final batchData = {
                                    'name': batchName,
                                    'fruit':
                                        widget.batch['fruit_name'] != null
                                            ? (widget.batch['fruit_name']
                                                        .toString()
                                                        .toLowerCase() ==
                                                    'banana'
                                                ? 1
                                                : (widget.batch['fruit_name']
                                                            .toString()
                                                            .toLowerCase() ==
                                                        'papaya'
                                                    ? 2
                                                    : 0))
                                            : null,
                                    'month': DateFormat('MMMM').format(now),
                                    'year': now.year.toString(),
                                    'user_id': userId,
                                    'day': now.day.toString(),
                                    'date': DateFormat(
                                      'yyyy-MM-dd',
                                    ).format(now),
                                  };
                                  await http.post(
                                    Uri.parse(
                                      'https://harvesttogo.is-great.org/back/add/add_batch.php',
                                    ),
                                    headers: {
                                      'Content-Type': 'application/json',
                                    },
                                    body: jsonEncode(batchData),
                                  );

                                  // Re-fetch to obtain batch id
                                  final r2 = await http.get(
                                    Uri.parse(
                                      'https://harvesttogo.is-great.org/back/get/get_batch.php?batch_name=${Uri.encodeComponent(batchName)}&user_id=$userId',
                                    ),
                                  );
                                  debugPrint(
                                    'Re-fetch batch response: ${r2.statusCode} ${r2.body}',
                                  );
                                  if (r2.statusCode == 200) {
                                    final jr2 = jsonDecode(r2.body);
                                    Map<String, dynamic>? data;
                                    if (jr2 is Map &&
                                        jr2['data'] != null &&
                                        jr2['data'] is Map)
                                      data = Map<String, dynamic>.from(
                                        jr2['data'],
                                      );
                                    if (data == null &&
                                        jr2 is Map &&
                                        jr2['batches'] != null &&
                                        jr2['batches'] is List &&
                                        jr2['batches'].isNotEmpty)
                                      data = Map<String, dynamic>.from(
                                        jr2['batches'][0],
                                      );
                                    if (data != null) {
                                      final possibleIdKeys = [
                                        'id',
                                        'batch_id',
                                        'batchId',
                                        'ID',
                                        'batchID',
                                      ];
                                      for (final k in possibleIdKeys) {
                                        if (data.containsKey(k) &&
                                            data[k] != null &&
                                            data[k]
                                                .toString()
                                                .trim()
                                                .isNotEmpty) {
                                          batchId = data[k];
                                          break;
                                        }
                                      }
                                    }
                                  }
                                } catch (_) {}
                              }

                              if (batchName.isEmpty) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Unable to determine batch name',
                                    ),
                                  ),
                                );
                                return;
                              }

                              // Prepare income data
                              final income = {
                                'user_id': userId,
                                'batch_id': batchId?.toString() ?? '',
                                'batch_name':
                                    widget.batch['name']?.toString() ?? '',
                                'amount': double.parse(
                                  incomeAmountController.text.trim(),
                                ),
                                'income_from': incomeFromController.text.trim(),
                                'income_date': DateFormat(
                                  'yyyy-MM-dd',
                                ).format(selectedDate),
                              };

                              final response = await http.post(
                                Uri.parse(
                                  'https://harvesttogo.is-great.org/back/add/add_income.php',
                                ),
                                headers: {'Content-Type': 'application/json'},
                                body: jsonEncode(income),
                              );

                              if (response.statusCode != 200) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Server error: ${response.statusCode}',
                                    ),
                                  ),
                                );
                                return;
                              }

                              try {
                                final res = jsonDecode(response.body);
                                if (res['success'] == true ||
                                    res['status'] == 'success') {
                                  if (!mounted) return;
                                  Navigator.of(context).pop();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Income added successfully',
                                      ),
                                    ),
                                  );
                                  await fetchExpenses();
                                } else {
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Error: ${res['message'] ?? res['error'] ?? 'Unknown error'}',
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                debugPrint('Response body: ${response.body}');
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Error parsing response: $e'),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e')),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF347928),
                        ),
                        child: const Text('Add'),
                      ),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _editIncome(Map<String, dynamic> income) async {
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    // Get income_from from either field (income_from or exp_cat)
    final incomeFromText =
        income['income_from']?.toString() ??
        income['exp_cat']?.toString().replaceFirst('Income - ', '') ??
        '';
    final isHarvestSale = incomeFromText.toLowerCase().contains('harvest sale');
    final incomeFromController = TextEditingController(text: incomeFromText);
    bool useIncomeDropdown = true;
    String? selectedIncomeCategory;
    final incomeAmountController = TextEditingController(
      text: income['amount']?.toString(),
    );
    final descriptionController = TextEditingController(
      text: income['description'] ?? '',
    );
    DateTime selectedDate =
        DateTime.tryParse(income['income_date'] ?? '') ?? DateTime.now();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setState) => AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Edit Income',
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Only show income source field for NON-Harvest Sale entries
                        if (!isHarvestSale) ...[
                          StatefulBuilder(
                            builder: (context, setLocalState) {
                              return _buildCategoryInput(
                                isIncome: true,
                                controller: incomeFromController,
                                setState: setLocalState,
                                useDropdown: useIncomeDropdown,
                                onToggleMode: (bool useDropdown) {
                                  setLocalState(() {
                                    useIncomeDropdown = useDropdown;
                                    if (useDropdown)
                                      incomeFromController.text =
                                          selectedIncomeCategory ?? '';
                                  });
                                },
                                selectedCategory: selectedIncomeCategory,
                                onCategoryChanged: (String? category) {
                                  setLocalState(() {
                                    selectedIncomeCategory = category;
                                    incomeFromController.text = category ?? '';
                                  });
                                },
                                labelWhenManual: 'Income Source',
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                        ],
                        TextFormField(
                          controller: incomeAmountController,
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
                            prefixText: '₱ ',
                            prefixStyle: const TextStyle(
                              color: Color(0xFF347928),
                            ),
                          ),
                          keyboardType: TextInputType.number,
                          validator: (value) {
                            if (value == null || value.isEmpty)
                              return 'Required';
                            if (double.tryParse(value) == null)
                              return 'Invalid amount';
                            if (double.parse(value) <= 0)
                              return 'Amount must be positive';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: descriptionController,
                          decoration: InputDecoration(
                            labelText: 'Description (Optional)',
                            hintText: 'e.g., Sold bananas to market',
                            labelStyle: const TextStyle(
                              color: Color(0xFF347928),
                            ),
                            counterText:
                                '${descriptionController.text.length}/50',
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
                          textCapitalization: TextCapitalization.sentences,
                          onChanged: (value) {
                            setState(() {});
                          },
                        ),
                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: selectedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                              builder: (context, child) {
                                return Theme(
                                  data: Theme.of(context).copyWith(
                                    colorScheme: const ColorScheme.light(
                                      primary: Color(0xFF347928),
                                      onPrimary: Colors.white,
                                    ),
                                  ),
                                  child: child!,
                                );
                              },
                            );
                            if (date != null) {
                              setState(() => selectedDate = date);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: const Color(0xFF347928),
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today,
                                  color: Color(0xFF347928),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Date: ${DateFormat('MMMM d, y').format(selectedDate)}',
                                  style: const TextStyle(
                                    color: Color(0xFF347928),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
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
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(color: Color(0xFF347928)),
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
                        onPressed: () async {
                          if (formKey.currentState?.validate() ?? false) {
                            final description =
                                descriptionController.text.trim();
                            final updatedIncome = {
                              'income_id': income['income_id'],
                              'user_id': MySQLAuthService.userData?['user_id'],
                              'amount': double.parse(
                                incomeAmountController.text.trim(),
                              ),
                              'income_from':
                                  isHarvestSale
                                      ? incomeFromText
                                      : incomeFromController.text.trim(),
                              'batch_name': widget.batch['name'],
                              'income_date': DateFormat(
                                'yyyy-MM-dd',
                              ).format(selectedDate),
                              if (description.isNotEmpty)
                                'description': description,
                            };
                            Navigator.pop(context, updatedIncome);
                          }
                        },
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
                          ),
                        ),
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
          ),
    );

    if (result != null) {
      try {
        final response = await http.post(
          Uri.parse('https://harvesttogo.is-great.org/back/edit/edit_income.php'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(result),
        );

        final responseData = jsonDecode(response.body);
        if (responseData['success'] == true) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Income updated successfully')),
          );
          await fetchExpenses();
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error: ${responseData['message'] ?? 'Unknown error'}',
              ),
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _editExpense(Map<String, dynamic> expense) async {
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    final expenseNameController = TextEditingController(
      text: expense['exp_cat'],
    );
    bool useExpenseDropdown = true;
    String? selectedExpenseCategory;
    final expenseAmountController = TextEditingController(
      text: expense['price']?.toString() ?? expense['exp_amount']?.toString(),
    );
    final descriptionController = TextEditingController(
      text: expense['description'] ?? '',
    );
    DateTime selectedDate =
        DateTime.tryParse(expense['date'] ?? '') ?? DateTime.now();

    final BuildContext currentContext = context;
    await showDialog(
      context: currentContext,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Edit Expense',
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatefulBuilder(
                    builder: (context, setLocalState) {
                      return _buildCategoryInput(
                        isIncome: false,
                        controller: expenseNameController,
                        setState: setLocalState,
                        useDropdown: useExpenseDropdown,
                        onToggleMode: (bool useDropdown) {
                          setLocalState(() {
                            useExpenseDropdown = useDropdown;
                            if (useDropdown)
                              expenseNameController.text =
                                  selectedExpenseCategory ?? '';
                          });
                        },
                        selectedCategory: selectedExpenseCategory,
                        onCategoryChanged: (String? category) {
                          setLocalState(() {
                            selectedExpenseCategory = category;
                            expenseNameController.text = category ?? '';
                          });
                        },
                        labelWhenManual: 'Expense Name',
                      );
                    },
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
                    ),
                    keyboardType: TextInputType.number,
                    validator: (val) {
                      if (val == null || val.isEmpty) return 'Required';
                      if (double.tryParse(val) == null) return 'Invalid number';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: descriptionController,
                    decoration: InputDecoration(
                      labelText: 'Description (Optional)',
                      hintText: 'e.g., Bought fertilizer',
                      labelStyle: const TextStyle(color: Color(0xFF347928)),
                      counterText: '${descriptionController.text.length}/50',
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
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (value) {
                      // Trigger rebuild to update counter
                      (context as Element).markNeedsBuild();
                    },
                  ),
                  const SizedBox(height: 16),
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
                                onPrimary: Colors.white,
                              ),
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (picked != null) {
                        selectedDate = picked;
                        (context as Element).markNeedsBuild();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: const Color(0xFF347928),
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today,
                            color: Color(0xFF347928),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Date: ${DateFormat('MMMM d, y').format(selectedDate)}',
                            style: const TextStyle(color: Color(0xFF347928)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFFCCD2A), width: 1),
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
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF347928),
                  border: Border.all(color: const Color(0xFFFCCD2A), width: 1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ElevatedButton(
                  onPressed: () async {
                    if (formKey.currentState?.validate() ?? false) {
                      try {
                        final description = descriptionController.text.trim();
                        final updatedExpense = {
                          ...expense,
                          'exp_cat': expenseNameController.text,
                          'price': double.parse(expenseAmountController.text),
                          'exp_amount': double.parse(
                            expenseAmountController.text,
                          ),
                          'date':
                              selectedDate.toLocal().toString().split(' ')[0],
                          'description':
                              description.isNotEmpty ? description : null,
                        };

                        final response = await http.post(
                          Uri.parse(
                            'https://harvesttogo.is-great.org/back/edit/edit_expenses.php',
                          ),
                          headers: {'Content-Type': 'application/json'},
                          body: jsonEncode(updatedExpense),
                        );

                        final result = jsonDecode(response.body);

                        // Store the result status and message before async gap
                        final bool isSuccess = result['status'] == 'success';
                        final String errorMessage =
                            result['message'] ?? 'Unknown error';

                        if (!mounted) return;

                        if (isSuccess) {
                          Navigator.of(context).pop();
                          await fetchExpenses();
                        } else {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error: $errorMessage')),
                          );
                        }
                      } catch (e) {
                        final error = e.toString();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error updating expense: $error'),
                          ),
                        );
                      }
                    }
                  },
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
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
    );
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {}); // Refresh when tab changes
      }
    });

    // 🔍 DEBUG: Log initial batch data
    if (kDebugMode) {
      print('═══════════════════════════════════════════');
      print('🆕 OPENING BATCH EXPENSE DETAILS PAGE');
      print('   Initial widget.batch data:');
      print('   - batch_id: ${widget.batch['batch_id']}');
      print(
        '   - batch_name: ${widget.batch['name'] ?? widget.batch['batch_name']}',
      );
      print('   - farm_id: ${widget.batch['farm_id']}');
      print('   - farm_name: ${widget.batch['farm_name']}');
      print('═══════════════════════════════════════════');
    }

    // ✅ Fetch fresh batch data immediately to get correct farm name
    _refreshBatchData();
    _startAutoRefresh();
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w500,
              color: Color(0xFF347928),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF347928),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    String title,
    double amount,
    Color bgColor,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              color: textColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '₱${amount.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildROICard() {
    final roi = getROI();
    final netProfit = getTotalEarned() - getTotalExpenses();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _yellowBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Net Profit & ROI',
                style: TextStyle(
                  fontSize: 18,
                  color: Color(0xFF347928),
                  fontWeight: FontWeight.bold,
                ),
              ),
              Icon(
                roi >= 0 ? Icons.trending_up : Icons.trending_down,
                size: 32,
                color: roi >= 0 ? const Color(0xFF347928) : Colors.red,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Net Profit',
                    style: TextStyle(fontSize: 14, color: Color(0xFF347928)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '₱${netProfit.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: roi >= 0 ? const Color(0xFF347928) : Colors.red,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Return on Investment',
                    style: TextStyle(fontSize: 14, color: Color(0xFF347928)),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: roi >= 0 ? _greenBg : _redBg,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${roi.toStringAsFixed(2)}%',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: roi >= 0 ? const Color(0xFF347928) : Colors.red,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long,
            size: 64,
            color: const Color(0xFF347928).withAlpha(128),
          ),
          const SizedBox(height: 16),
          Text(
            'No expenses yet',
            style: TextStyle(
              fontSize: 18,
              color: const Color(0xFF347928).withAlpha(179),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tap + to add an expense',
            style: TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Future<void> _showDeleteConfirmation(
    Map<String, dynamic> expense,
    int index,
  ) async {
    final nameController = TextEditingController();
    final isIncome = expense['is_income'] == true;
    final expenseName = expense['exp_cat']?.toString() ?? '';
    final itemType = isIncome ? 'income' : 'expense';

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delete ${isIncome ? 'Income' : 'Expense'}',
                  style: const TextStyle(
                    color: Color(0xFF347928),
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Roboto',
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
                  'Are you sure you want to delete this $itemType?',
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF347928),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        expenseName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '₱${expense['price']?.toString() ?? '0'}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'To confirm, type the name exactly:',
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF347928),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    hintText: 'Type the name here',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFF347928)),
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
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF347928)),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () {
                  if (nameController.text.trim() == expenseName.trim()) {
                    Navigator.pop(context, true);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Name does not match. Deletion cancelled.',
                        ),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                child: const Text('Delete'),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      try {
        final endpoint =
            isIncome
                ? 'https://harvesttogo.is-great.org/back/delete/delete_income.php'
                : 'https://harvesttogo.is-great.org/back/delete/delete_expenses.php';

        final response = await http.post(
          Uri.parse(endpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            isIncome ? 'income_id' : 'expense_id':
                expense[isIncome ? 'income_id' : 'expense_id'],
            'user_id': MySQLAuthService.userData?['user_id'],
          }),
        );

        final result = jsonDecode(response.body);
        if ((result['status'] == 'success' || result['success'] == true)) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${isIncome ? 'Income' : 'Expense'} deleted successfully',
              ),
              backgroundColor: const Color(0xFF347928),
            ),
          );
          await fetchExpenses();
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${result['message'] ?? 'Unknown error'}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildExpenseCard(Map<String, dynamic> expense, int index) {
    debugPrint('🎴 _buildExpenseCard called:');
    debugPrint('  - exp_cat: ${expense['exp_cat']}');
    debugPrint('  - is_income: ${expense['is_income']}');
    debugPrint('  - description: "${expense['description']}"');
    debugPrint('  - description type: ${expense['description'].runtimeType}');
    debugPrint(
      '  - description?.toString().isNotEmpty: ${expense['description']?.toString().isNotEmpty}',
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFF347928), width: 0.5),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                expense['exp_cat']?.toString() ?? '',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF347928),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color:
                    (expense['is_income'] == true ||
                            (expense['exp_cat'] != null &&
                                expense['exp_cat']
                                    .toString()
                                    .toLowerCase()
                                    .contains('income')))
                        ? _greenBg
                        : _redBg,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '₱${(expense['price']?.toString() ?? '0')}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color:
                      (expense['is_income'] == true ||
                              expense['exp_cat']!
                                  .toString()
                                  .toLowerCase()
                                  .contains('income'))
                          ? const Color(0xFF347928)
                          : Colors.red,
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            if (expense['description']?.toString().isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black87,
                      fontFamily: 'Roboto',
                    ),
                    children: [
                      const TextSpan(
                        text: 'Description: ',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF555555),
                        ),
                      ),
                      TextSpan(
                        text: expense['description'],
                        style: const TextStyle(color: Color(0xFF666666)),
                      ),
                    ],
                  ),
                ),
              ),
            Text(
              DateFormat(
                'MMMM d, y',
              ).format(_parseDate(expense['date'] ?? '') ?? DateTime.now()),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        onTap: () {
          if (_isDeleteMode) {
            // Show confirmation dialog with name verification
            _showDeleteConfirmation(expense, index);
          } else {
            // Normal edit mode
            if (expense['is_income'] == true) {
              _editIncome(expense);
            } else {
              _editExpense(expense);
            }
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _isDisposed = true;
    _tabController.dispose();
    super.dispose();
  }

  void _startAutoRefresh() {
    // Initial fetch
    _refreshBatchData();
    fetchExpenses();

    // Set up periodic refresh
    _refreshTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (mounted && !_isDisposed) {
        _refreshBatchData();
        fetchExpenses();
      } else {
        timer.cancel();
      }
    });
  }

  // Refresh batch data to get updated total_weight and remaining_weight
  Future<void> _refreshBatchData() async {
    if (!mounted) return;

    final userId = MySQLAuthService.userData?['user_id'];
    if (userId == null) return;

    try {
      final batchId = widget.batch['batch_id']?.toString() ?? '';
      if (batchId.isEmpty) return;

      // Fetch updated batch data - Use batch_id in query to get ONLY this specific batch
      final uri = Uri.parse(
        'https://harvesttogo.is-great.org/back/get/get_batch.php',
      ).replace(
        queryParameters: {
          'user_id': userId.toString(),
          'batch_id': batchId, // ✅ Add batch_id to fetch only this batch
        },
      );

      if (kDebugMode) {
        print('🔍 FETCHING BATCH DATA:');
        print('   URL: $uri');
        print('   Original batch data: ${widget.batch}');
      }

      final response = await http.get(uri);
      if (!mounted) return;

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);

        if (kDebugMode) {
          print('📦 BACKEND RESPONSE:');
          print('   Success: ${json['success']}');
          print('   Batches count: ${(json['batches'] as List?)?.length ?? 0}');
          print('   Full response: $json');
        }

        if (json['success'] == true && json['batches'] is List) {
          final batches = List<Map<String, dynamic>>.from(json['batches']);

          if (batches.isNotEmpty) {
            // Should only have one batch since we filtered by batch_id
            final updatedBatch = batches.first;

            if (kDebugMode) {
              print('✅ UPDATED BATCH DATA:');
              print('   batch_id: ${updatedBatch['batch_id']}');
              print('   batch_name: ${updatedBatch['batch_name']}');
              print('   farm_id: ${updatedBatch['farm_id']}');
              print('   farm_name: ${updatedBatch['farm_name']}');
              print('   is_harvested: ${updatedBatch['is_harvested']}');
            }

            setState(() {
              _currentBatchData = updatedBatch;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('❌ Error refreshing batch data: $e');
    }
  }

  Future<void> fetchExpenses() async {
    if (!mounted) return;

    final userId = MySQLAuthService.userData?['user_id'];
    if (userId == null) return;

    try {
      final currentBatchId = widget.batch['batch_id']?.toString() ?? '';
      if (currentBatchId.isEmpty) {
        debugPrint('No batch_id available');
        return;
      }

      // First fetch expenses
      final expensesUri = Uri.parse(
        'https://harvesttogo.is-great.org/back/get/get_expenses.php',
      ).replace(
        queryParameters: {
          'user_id': userId.toString(),
          'batch_id': currentBatchId,
          'batch_name': widget.batch['name']?.toString() ?? '',
        },
      );

      final expensesResp = await http.get(expensesUri);
      if (!mounted) return;

      final expensesJson = jsonDecode(expensesResp.body);
      if (expensesJson['status'] != 'success') {
        debugPrint(
          'Failed to fetch expenses: ${expensesJson['error'] ?? 'Unknown error'}',
        );
        return;
      }

      final newExpenses = List<Map<String, dynamic>>.from(
        expensesJson['data'] ?? [],
      );
      debugPrint('Found ${newExpenses.length} expenses');

      // Now fetch incomes for this specific batch name
      try {
        final currentBatchName = widget.batch['name']?.toString() ?? '';
        if (currentBatchName.isEmpty) {
          debugPrint('No batch name available for income fetch');
          return;
        }

        final incomesUri = Uri.parse(
          'https://harvesttogo.is-great.org/back/get/get_incomes.php',
        ).replace(
          queryParameters: {
            'user_id': userId.toString(),
            'batch_name': currentBatchName,
          },
        );

        debugPrint('Fetching incomes for batch name: "$currentBatchName"');

        if (kDebugMode) {
          print('DEBUG: Income fetch params:');
          print('  - user_id: $userId');
          print('  - batch_name: $currentBatchName');
          print('  - URL: ${incomesUri.toString()}');
        }

        final incomesResp = await http.get(incomesUri);

        if (kDebugMode) {
          print('DEBUG: Income response status: ${incomesResp.statusCode}');
          print('DEBUG: Income response body: ${incomesResp.body}');
        }

        if (incomesResp.statusCode == 200) {
          final incomesJson = jsonDecode(incomesResp.body);

          if (incomesJson['success'] == true &&
              incomesJson['incomes'] is List) {
            final List rawIncomes = incomesJson['incomes'];
            debugPrint(
              'Processing ${rawIncomes.length} incomes for batch "$currentBatchName"',
            );

            for (final inc in rawIncomes) {
              if (inc == null) continue;
              final Map<String, dynamic> incMap = Map<String, dynamic>.from(
                inc,
              );

              debugPrint('🔍 Processing income entry:');
              debugPrint('  - income_id: ${incMap['income_id']}');
              debugPrint('  - income_from: ${incMap['income_from']}');
              debugPrint('  - amount: ${incMap['amount']}');
              debugPrint('  - description RAW: "${incMap['description']}"');
              debugPrint(
                '  - description type: ${incMap['description'].runtimeType}',
              );

              // Create income entry with source as exp_cat for display in title
              final incomeDate = incMap['income_date']?.toString().trim() ?? '';
              final displayDate =
                  incomeDate.isNotEmpty
                      ? incomeDate
                      : incMap['created_at']?.toString().split(' ')[0] ?? '';

              final incomeEntry = <String, dynamic>{
                'expense_id': incMap['income_id'],
                'income_id': incMap['income_id'],
                'batch_name': currentBatchName,
                'user_id': incMap['user_id'],
                'exp_cat': 'Income - ${incMap['income_from']}',
                'income_from':
                    incMap['income_from'], // Keep original income_from for editing
                'income_date':
                    incMap['income_date'], // Keep original date for editing
                'amount':
                    incMap['amount'], // Use 'amount' for consistency with expenses
                'price': incMap['amount'], // Keep 'price' for card display
                'date': displayDate,
                'description':
                    incMap['description'] ?? '', // Add description field
                'is_income': true,
              };

              debugPrint('✅ Created incomeEntry:');
              debugPrint('  - exp_cat: ${incomeEntry['exp_cat']}');
              debugPrint('  - price: ${incomeEntry['price']}');
              debugPrint(
                '  - description FINAL: "${incomeEntry['description']}"',
              );
              debugPrint(
                '  - description isEmpty: ${incomeEntry['description']?.toString().isEmpty}',
              );
              debugPrint(
                '  - description isNotEmpty: ${incomeEntry['description']?.toString().isNotEmpty}',
              );

              debugPrint(
                'Adding income for batch "$currentBatchName": ${incomeEntry['exp_cat']} (₱${incomeEntry['price']}) - Description: "${incomeEntry['description']}"',
              );
              newExpenses.add(incomeEntry);
            }
          }
        }
      } catch (e) {
        debugPrint('Error fetching incomes: $e');
      }

      // Sort all entries by date
      newExpenses.sort((a, b) {
        final da =
            _parseDate(a['date'] ?? a['created_at'] ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final db =
            _parseDate(b['date'] ?? b['created_at'] ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return db.compareTo(da); // Most recent first
      });

      debugPrint(
        '📊 FINAL COUNTS: ${newExpenses.length} total entries (expenses + incomes)',
      );
      debugPrint('📊 CURRENT UI: ${expenses.length} entries');
      debugPrint('📊 Lists equal? ${listEquals(expenses, newExpenses)}');

      // Always update UI to ensure incomes are displayed
      if (mounted) {
        setState(() {
          expenses = newExpenses;
        });
        debugPrint('✅ UI Updated with ${expenses.length} entries');
      }
    } catch (e) {
      debugPrint('Error fetching expenses: $e');
    }
  }

  Future<void> addExpense() async {
    final formKey = GlobalKey<FormState>();
    final expenseNameController = TextEditingController();
    final expenseAmountController = TextEditingController();
    final descriptionController = TextEditingController();
    DateTime selectedDate = DateTime.now();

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
                    'Add Expense',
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
                        ),
                        validator:
                            (val) =>
                                val == null || val.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: expenseAmountController,
                        keyboardType: TextInputType.number,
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
                        ),
                        validator: (val) {
                          if (val == null || val.isEmpty) return 'Required';
                          if (double.tryParse(val) == null)
                            return 'Invalid number';
                          if (double.parse(val) <= 0)
                            return 'Amount must be greater than 0';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      StatefulBuilder(
                        builder: (context, setStateDescription) {
                          return TextFormField(
                            controller: descriptionController,
                            decoration: InputDecoration(
                              labelText: 'Description (Optional)',
                              hintText: 'e.g., Bought fertilizer',
                              labelStyle: const TextStyle(
                                color: Color(0xFF347928),
                              ),
                              counterText:
                                  '${descriptionController.text.length}/50',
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
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (value) {
                              setStateDescription(() {});
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 16),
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
                                    onPrimary: Colors.white,
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            setState(() => selectedDate = picked);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: const Color(0xFF347928),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_today,
                                color: Color(0xFF347928),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Date: ${selectedDate.toLocal().toString().split(' ')[0]}',
                                style: const TextStyle(
                                  color: Color(0xFF347928),
                                ),
                              ),
                            ],
                          ),
                        ),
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
                    style: TextStyle(color: Color(0xFF347928)),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (formKey.currentState?.validate() ?? false) {
                      try {
                        final description = descriptionController.text.trim();
                        final expense = {
                          'user_id': MySQLAuthService.userData?['user_id'],
                          'batch_id': widget.batch['batch_id'].toString(),
                          'exp_cat': expenseNameController.text,
                          'price': double.parse(expenseAmountController.text),
                          'date':
                              selectedDate.toLocal().toString().split(' ')[0],
                          'fruit_cat': widget.batch['fruit_name'],
                          if (description.isNotEmpty)
                            'description': description,
                        };

                        final response = await http.post(
                          Uri.parse(
                            'https://harvesttogo.is-great.org/back/add/add_expenses.php',
                          ),
                          headers: {'Content-Type': 'application/json'},
                          body: jsonEncode(expense),
                        );

                        final result = jsonDecode(response.body);
                        final bool isSuccess = result['status'] == 'success';

                        if (!mounted) return;

                        if (isSuccess) {
                          Navigator.of(context).pop();
                          await fetchExpenses();
                        }
                      } catch (e) {
                        final error = e.toString();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error adding expense: $error'),
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF347928),
                  ),
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteSelectedExpenses() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Delete Selected Expenses',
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
            content: Text(
              'Are you sure you want to delete ${_selectedForDelete.length} selected expenses?',
              style: const TextStyle(fontSize: 16, color: Color(0xFF347928)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF347928)),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      try {
        for (final index in _selectedForDelete) {
          final expense = expenses[index];
          final response = await http.post(
            Uri.parse('https://harvesttogo.is-great.org/back/delete/delete_expenses.php'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'expense_id': expense['expense_id'],
              'user_id': MySQLAuthService.userData?['user_id'],
            }),
          );

          final result = jsonDecode(response.body);
          if (result['status'] != 'success') {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Error deleting expense: ${result['message'] ?? 'Unknown error'}',
                ),
              ),
            );
            return;
          }
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Selected expenses deleted successfully'),
          ),
        );
        setState(() {
          _isDeleteMode = false;
          _selectedForDelete.clear();
        });
        await fetchExpenses();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  // Calculate total earned (including both regular income and harvest income)
  double getTotalEarned() {
    return expenses
        .where(
          (e) =>
              e['exp_cat'].toString().toLowerCase().contains('income') ||
              e['is_income'] == true,
        )
        .fold(
          0.0,
          (sum, e) => sum + (double.tryParse(e['price'].toString()) ?? 0.0),
        );
  }

  // Calculate total expenses (excluding all types of income)
  double getTotalExpenses() {
    return expenses
        .where(
          (e) =>
              !e['exp_cat'].toString().toLowerCase().contains('income') &&
              e['is_income'] != true,
        )
        .fold(
          0.0,
          (sum, e) => sum + (double.tryParse(e['price'].toString()) ?? 0.0),
        );
  }

  // Calculate ROI
  double getROI() {
    final totalEarned = getTotalEarned();
    final totalExpenses = getTotalExpenses();
    if (totalExpenses == 0) return 0;
    return ((totalEarned - totalExpenses) / totalExpenses) * 100;
  }

  // Show dialog to add income from harvest sale
  Future<void> _showAddIncomeSale(double remainingWeight) async {
    final formKey = GlobalKey<FormState>();
    final kiloController = TextEditingController();
    final pricePerKiloController = TextEditingController();
    DateTime selectedDate = DateTime.now();

    await showDialog<void>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, setState) {
              // Add listeners to trigger UI updates when text changes
              kiloController.addListener(() => setState(() {}));
              pricePerKiloController.addListener(() => setState(() {}));

              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Add Income from Sale',
                      style: TextStyle(
                        color: Color(0xFF347928),
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Roboto',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(height: 2, color: const Color(0xFF347928)),
                    const SizedBox(height: 12),
                    Text(
                      'Remaining weight: ${remainingWeight.toStringAsFixed(2)} kg',
                      style: const TextStyle(
                        color: Color(0xFF347928),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                content: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextFormField(
                          controller: kiloController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Kilos Sold',
                            hintText: 'Enter kilos sold',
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
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) return 'Required';
                            final kilos = double.tryParse(val);
                            if (kilos == null) return 'Invalid number';
                            if (kilos <= 0) return 'Must be greater than 0';
                            if (kilos > remainingWeight)
                              return 'Exceeds remaining weight';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: pricePerKiloController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Price per Kilo (₱)',
                            hintText: 'Enter price per kilo',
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
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) return 'Required';
                            final price = double.tryParse(val);
                            if (price == null) return 'Invalid amount';
                            if (price <= 0) return 'Must be greater than 0';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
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
                                      onPrimary: Colors.white,
                                    ),
                                  ),
                                  child: child!,
                                );
                              },
                            );
                            if (picked != null)
                              setState(() => selectedDate = picked);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: const Color(0xFF347928),
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today,
                                  color: Color(0xFF347928),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Date: ${DateFormat('MMMM d, y').format(selectedDate)}',
                                  style: const TextStyle(
                                    color: Color(0xFF347928),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (kiloController.text.isNotEmpty &&
                            pricePerKiloController.text.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF347928).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF347928),
                                width: 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  'Total Income',
                                  style: TextStyle(
                                    color: Color(0xFF347928),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  '₱${((double.tryParse(kiloController.text) ?? 0) * (double.tryParse(pricePerKiloController.text) ?? 0)).toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Color(0xFF347928),
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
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
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Color(0xFF347928)),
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
                    child: TextButton(
                      onPressed: () async {
                        if (formKey.currentState?.validate() ?? false) {
                          final kilosSold = double.parse(
                            kiloController.text.trim(),
                          );
                          final pricePerKilo = double.parse(
                            pricePerKiloController.text.trim(),
                          );
                          final totalIncome = kilosSold * pricePerKilo;
                          final batchId = widget.batch['batch_id'];
                          final userId = MySQLAuthService.userData?['user_id'];

                          // Add income record
                          final incomeData = {
                            'user_id': userId?.toString() ?? '',
                            'batch_id': batchId?.toString() ?? '',
                            'batch_name':
                                widget.batch['name']?.toString() ?? '',
                            'amount': totalIncome,
                            'income_from':
                                'Harvest Sale: ${kilosSold.toStringAsFixed(2)} kg @ ₱${pricePerKilo.toStringAsFixed(2)}/kg',
                            'income_date': DateFormat(
                              'yyyy-MM-dd',
                            ).format(selectedDate),
                          };

                          final response = await http.post(
                            Uri.parse(
                              'https://harvesttogo.is-great.org/back/add/add_income.php',
                            ),
                            headers: {'Content-Type': 'application/json'},
                            body: jsonEncode(incomeData),
                          );

                          if (response.statusCode == 200) {
                            // Update remaining weight
                            final newRemainingWeight =
                                remainingWeight - kilosSold;
                            await http.post(
                              Uri.parse(
                                'https://harvesttogo.is-great.org/back/edit/edit_batch.php',
                              ),
                              headers: {'Content-Type': 'application/json'},
                              body: jsonEncode({
                                'batch_id': batchId,
                                'remaining_weight': newRemainingWeight,
                              }),
                            );

                            if (!mounted) return;
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Income added: ₱${totalIncome.toStringAsFixed(2)}\nRemaining: ${newRemainingWeight.toStringAsFixed(2)} kg',
                                ),
                                backgroundColor: const Color(0xFF347928),
                              ),
                            );
                            fetchExpenses(); // Refresh the list
                          }
                        }
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFCCD2A),
                      ),
                      child: const Text('Save'),
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Filter expenses into income and non-income lists
    final incomeList =
        expenses
            .where(
              (e) =>
                  e['is_income'] == true ||
                  (e['exp_cat']?.toString().toLowerCase() ?? '').contains(
                    'income',
                  ),
            )
            .toList();

    final expensesList =
        expenses
            .where(
              (e) =>
                  e['is_income'] != true &&
                  !(e['exp_cat']?.toString().toLowerCase() ?? '').contains(
                    'income',
                  ),
            )
            .toList();

    // Debug filtering results
    debugPrint('🔍 BUILD METHOD:');
    debugPrint('   Total expenses list: ${expenses.length}');
    debugPrint('   Filtered incomeList: ${incomeList.length}');
    debugPrint('   Filtered expensesList: ${expensesList.length}');
    debugPrint('   Current tab: ${_tabController.index} (0=Income, 1=Expense)');
    if (expenses.isNotEmpty) {
      debugPrint('   Sample entry: ${expenses.first}');
    }
    debugPrint(
      '   ➡️ Calling _buildExpenseList with: ${_tabController.index == 0 ? "incomeList" : "expensesList"}',
    );
    debugPrint(
      '   ➡️ List size being passed: ${(_tabController.index == 0 ? incomeList : expensesList).length}',
    );

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFF347928),
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(10),
              bottomRight: Radius.circular(10),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 12.0,
                horizontal: 8.0,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Color(0xFFFCCD2A),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Text(
                      widget.batch['name'] ?? '',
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
                      textAlign: TextAlign.left,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!_isDeleteMode)
                    TextButton.icon(
                      icon: const Icon(Icons.delete, color: Color(0xFFFCCD2A)),
                      label: const Text(
                        'Delete',
                        style: TextStyle(color: Color(0xFFFCCD2A)),
                      ),
                      onPressed: () => setState(() => _isDeleteMode = true),
                    )
                  else ...[
                    if (_selectedForDelete.isNotEmpty)
                      TextButton.icon(
                        icon: const Icon(
                          Icons.delete_forever,
                          color: Colors.red,
                        ),
                        label: Text(
                          'Delete (${_selectedForDelete.length})',
                          style: const TextStyle(color: Colors.red),
                        ),
                        onPressed: _deleteSelectedExpenses,
                      ),
                    TextButton.icon(
                      icon: const Icon(Icons.cancel, color: Color(0xFFFCCD2A)),
                      label: const Text(
                        'Cancel',
                        style: TextStyle(color: Color(0xFFFCCD2A)),
                      ),
                      onPressed:
                          () => setState(() {
                            _isDeleteMode = false;
                            _selectedForDelete.clear();
                          }),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      body:
          isLoading
              ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF347928)),
              )
              : _buildExpenseList(
                _tabController.index == 0 ? incomeList : expensesList,
              ),
      floatingActionButton: InkWell(
        onTap: _handleAddRecord,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: MediaQuery.of(context).size.width * 0.4, // 40% of screen width
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF347928),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFCCD2A), width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_circle, color: Color(0xFFFCCD2A), size: 20),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Add Record',
                  style: TextStyle(
                    color: Color(0xFFFCCD2A),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Roboto',
                  ),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpenseList(List<dynamic> filteredExpenses) {
    debugPrint('🎯 _buildExpenseList CALLED:');
    debugPrint('   filteredExpenses.length: ${filteredExpenses.length}');
    debugPrint('   filteredExpenses.isEmpty: ${filteredExpenses.isEmpty}');
    if (filteredExpenses.isNotEmpty) {
      debugPrint('   First item: ${filteredExpenses.first}');
    }

    // FORCE: If empty, show at least the base cards
    final batchData = _currentBatchData ?? widget.batch;
    final isHarvested = (batchData['is_harvested']?.toString() ?? '0') == '1';
    final harvestCardCount = (_tabController.index == 0 && isHarvested) ? 1 : 0;
    final baseCount = 4;
    final totalItemCount =
        filteredExpenses.isEmpty
            ? baseCount + harvestCardCount
            : filteredExpenses.length + baseCount + harvestCardCount;

    debugPrint('🔢 FORCE itemCount: $totalItemCount');

    return RefreshIndicator(
      color: const Color(0xFF347928),
      onRefresh: () async {
        await fetchExpenses();
        return Future.value();
      },
      child: ListView.builder(
        itemCount: () {
          final batchData = _currentBatchData ?? widget.batch;
          final isHarvested =
              (batchData['is_harvested']?.toString() ?? '0') == '1';

          // Base count: 0=BatchInfo, 1=Financial, 2=MonthYear, 3=TabBar
          final baseCount = 4;
          // Add harvest card ONLY if on Income tab AND batch is harvested
          final harvestCardCount =
              (_tabController.index == 0 && isHarvested) ? 1 : 0;

          final totalCount =
              filteredExpenses.isEmpty
                  ? baseCount + harvestCardCount
                  : filteredExpenses.length + baseCount + harvestCardCount;

          debugPrint('📊 ITEMCOUNT CALCULATION:');
          debugPrint('   filteredExpenses.length: ${filteredExpenses.length}');
          debugPrint(
            '   filteredExpenses.isEmpty: ${filteredExpenses.isEmpty}',
          );
          debugPrint('   baseCount: $baseCount');
          debugPrint('   harvestCardCount: $harvestCardCount');
          debugPrint('   totalCount: $totalCount');

          return totalCount;
        }(),
        itemBuilder: (context, index) {
          if (index == 0) {
            // Batch Info (without harvest weight - moved to income tab)
            final batchData = _currentBatchData ?? widget.batch;
            return Card(
              margin: const EdgeInsets.all(8),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Batch Information',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: const Color(0xFF347928),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Divider(color: Color(0xFF347928)),
                    _buildInfoRow('Created Date', () {
                      // First try to get the earliest expense/income date for exact day
                      if (expenses.isNotEmpty) {
                        DateTime? earliestDate;
                        for (final exp in expenses) {
                          final dateStr =
                              exp['date']?.toString() ??
                              exp['created_at']?.toString() ??
                              '';
                          if (dateStr.isNotEmpty) {
                            final parsed = _parseDate(dateStr);
                            if (parsed != null) {
                              if (earliestDate == null ||
                                  parsed.isBefore(earliestDate)) {
                                earliestDate = parsed;
                              }
                            }
                          }
                        }
                        if (earliestDate != null) {
                          return DateFormat(
                            'MMMM d, y',
                          ).format(earliestDate); // e.g., "October 5, 2025"
                        }
                      }

                      // Fallback: Use month and year from batch data
                      final monthStr = batchData['month']?.toString();
                      final yearInt = int.tryParse(
                        batchData['year']?.toString() ?? '',
                      );

                      if (monthStr == null ||
                          monthStr.isEmpty ||
                          yearInt == null) {
                        return 'N/A';
                      }

                      // Parse month name to month number
                      final monthNames = [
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

                      int monthNum = monthNames.indexOf(monthStr) + 1;
                      if (monthNum == 0) {
                        monthNum = int.tryParse(monthStr) ?? 0;
                      }

                      if (monthNum < 1 || monthNum > 12) {
                        return 'N/A';
                      }

                      final date = DateTime(yearInt, monthNum, 1);
                      return DateFormat(
                        'MMMM y',
                      ).format(date); // Fallback: "October 2025"
                    }()),
                    () {
                      final farmNameRaw = batchData['farm_name'];
                      // Only hide if actually null or empty - show all other values including "Bakanteng Lote"
                      if (farmNameRaw == null ||
                          farmNameRaw.toString().trim().isEmpty) {
                        return const SizedBox.shrink();
                      }
                      final farmNameStr = farmNameRaw.toString().trim();
                      return _buildInfoRow('Farm', farmNameStr);
                    }(),
                  ],
                ),
              ),
            );
          } else if (index == 1) {
            // Financial Summary - Calculate based on ALL expenses (centralized, not filtered by tab)
            final allEarned = expenses
                .where(
                  (e) => (e['exp_cat']?.toString().toLowerCase() ?? '')
                      .contains('income'),
                )
                .fold<double>(
                  0,
                  (sum, e) =>
                      sum +
                      (double.tryParse(e['price']?.toString() ?? '0') ?? 0),
                );

            final allExpensesTotal = expenses
                .where(
                  (e) =>
                      !(e['exp_cat']?.toString().toLowerCase() ?? '').contains(
                        'income',
                      ),
                )
                .fold<double>(
                  0,
                  (sum, e) =>
                      sum +
                      (double.tryParse(e['price']?.toString() ?? '0') ?? 0),
                );

            return Card(
              margin: const EdgeInsets.all(8),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildSummaryCard(
                            'Total Earned',
                            allEarned,
                            _greenBg,
                            const Color(0xFF347928),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildSummaryCard(
                            'Total Expenses',
                            allExpensesTotal,
                            _redBg,
                            Colors.red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildROICard(),
                  ],
                ),
              ),
            );
          } else if (index == 2) {
            // Month and Year Header
            return Container(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${DateFormat('MMMM').format(DateTime.now())} ${DateTime.now().year}',
                    style: const TextStyle(
                      fontSize: 18,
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
            );
          } else if (index == 3) {
            // Tab Bar Section
            return Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF347928), width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: TabBar(
                  controller: _tabController,
                  labelColor: Colors.white,
                  unselectedLabelColor: const Color(0xFF347928),
                  indicator: BoxDecoration(
                    color: const Color(0xFF347928),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicatorPadding: const EdgeInsets.all(4),
                  dividerColor: Colors.transparent,
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Roboto',
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Roboto',
                  ),
                  tabs: const [
                    Tab(
                      height: 48,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.attach_money, size: 20),
                          SizedBox(width: 6),
                          Text('Earned Income'),
                        ],
                      ),
                    ),
                    Tab(
                      height: 48,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.shopping_cart, size: 20),
                          SizedBox(width: 6),
                          Text('Expenses'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          } else if (index == 4) {
            // Harvest Weight Card - INCOME TAB ONLY AND ONLY IF HARVESTED
            final batchData = _currentBatchData ?? widget.batch;
            final isHarvested =
                (batchData['is_harvested']?.toString() ?? '0') == '1';

            // Skip this index entirely if not on income tab or not harvested
            if (_tabController.index != 0 || !isHarvested) {
              // Not showing harvest card, so this is actually an income/expense card
              final baseCount = 4;
              final harvestCardCount = 0; // No harvest card
              final expenseIndex = index - baseCount - harvestCardCount;

              debugPrint(
                '📍 Building item at index $index (harvest card skipped)',
              );
              debugPrint(
                '   baseCount: $baseCount, harvestCardCount: $harvestCardCount',
              );
              debugPrint(
                '   expenseIndex: $expenseIndex, filteredExpenses.length: ${filteredExpenses.length}',
              );

              if (filteredExpenses.isEmpty) {
                debugPrint('   ➡️ Returning empty state');
                return _buildEmptyState();
              } else if (expenseIndex >= 0 &&
                  expenseIndex < filteredExpenses.length) {
                debugPrint(
                  '   ➡️ Returning expense card for index $expenseIndex',
                );
                return _buildExpenseCard(
                  filteredExpenses[expenseIndex],
                  expenseIndex,
                );
              } else {
                return const SizedBox.shrink();
              }
            }

            final totalWeight =
                double.tryParse(batchData['total_weight']?.toString() ?? '0') ??
                0;

            // Get remaining_weight, check if it's been initialized
            final remainingWeightRaw = batchData['remaining_weight'];
            double remainingWeight;

            if (remainingWeightRaw == null) {
              // Not set at all - use totalWeight
              remainingWeight = totalWeight;
            } else {
              final parsed = double.tryParse(remainingWeightRaw.toString());
              if (parsed == null) {
                // Can't parse - use totalWeight
                remainingWeight = totalWeight;
              } else {
                // Successfully parsed - use the value
                remainingWeight = parsed;
              }
            }

            if (totalWeight == 0) {
              return const SizedBox.shrink(); // Hide if no harvest weight entered
            }

            return Card(
              margin: const EdgeInsets.all(8),
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: InkWell(
                onTap: () => _showAddIncomeSale(remainingWeight),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF347928),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFFCCD2A),
                      width: 2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.scale,
                            color: Color(0xFFFCCD2A),
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Harvest Weight',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          if (remainingWeight > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFCCD2A),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Tap to Record Sale',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF347928),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Weight',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${totalWeight.toStringAsFixed(2)} kg',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            width: 2,
                            height: 40,
                            color: const Color(0xFFFCCD2A).withOpacity(0.5),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Remaining',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${remainingWeight.toStringAsFixed(2)} kg',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFFCCD2A),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          } else {
            // Adjust index calculation based on current tab and harvest card visibility
            final batchData = _currentBatchData ?? widget.batch;
            final isHarvested =
                (batchData['is_harvested']?.toString() ?? '0') == '1';
            final harvestCardCount =
                (_tabController.index == 0 && isHarvested) ? 1 : 0;

            // Base cards: 0=BatchInfo, 1=Financial, 2=MonthYear, 3=TabBar
            final baseCount = 4;
            final expenseIndex = index - baseCount - harvestCardCount;

            debugPrint('📍 Building item at index $index');
            debugPrint(
              '   baseCount: $baseCount, harvestCardCount: $harvestCardCount',
            );
            debugPrint(
              '   expenseIndex: $expenseIndex, filteredExpenses.length: ${filteredExpenses.length}',
            );
            debugPrint(
              '   filteredExpenses.isEmpty: ${filteredExpenses.isEmpty}',
            );

            if (filteredExpenses.isEmpty) {
              debugPrint('   ➡️ Returning empty state');
              return _buildEmptyState();
            } else {
              debugPrint(
                '   ➡️ Returning expense card for index $expenseIndex',
              );
              return _buildExpenseCard(
                filteredExpenses[expenseIndex],
                expenseIndex,
              );
            }
          }
        },
      ),
    );
  }
}
