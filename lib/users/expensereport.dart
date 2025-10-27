import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'dart:async';

class ExpenseReportPage extends StatefulWidget {
  final List<Map<String, dynamic>> expenses;

  const ExpenseReportPage({super.key, required this.expenses});

  @override
  State<ExpenseReportPage> createState() => _ExpenseReportPageState();
}

class _ExpenseReportPageState extends State<ExpenseReportPage> with TickerProviderStateMixin {

  // Build top 10 months by ROI/net table
  Widget buildTop10MonthRankingTable(int year) {
    // Gather all months with their totals
    Map<int, List<Map<String, dynamic>>> monthEntries = {};
    for (final entry in widget.expenses) {
      final date = DateTime.tryParse(entry['date'] ?? '');
      if (date == null || date.year != year) continue;
      monthEntries.putIfAbsent(date.month, () => []);
      monthEntries[date.month]!.add(entry);
    }
    List<Map<String, dynamic>> monthStats = [];
    for (int m = 1; m <= 12; m++) {
      final entries = monthEntries[m];
      if (entries == null || entries.isEmpty) continue;
      double totalIncome = 0;
      double totalExpense = 0;
      for (final e in entries) {
        final price = e['price'] is num ? (e['price'] as num).toDouble() : double.tryParse(e['price'].toString()) ?? 0.0;
        final isIncome = e['is_income'] == true || e['exp_cat']?.toString().toLowerCase().contains('income') == true;
        if (isIncome) {
          totalIncome += price;
        } else {
          totalExpense += price;
        }
      }
      final net = totalIncome - totalExpense;
      final roi = totalExpense == 0 ? 0 : ((totalIncome - totalExpense) / totalExpense * 100);
      monthStats.add({
        'month': m,
        'income': totalIncome,
        'expense': totalExpense,
        'net': net,
        'roi': roi,
      });
    }
    // Sort by ROI, then by net if tie, descending
    monthStats.sort((a, b) {
      final roiCmp = b['roi'].compareTo(a['roi']);
      if (roiCmp != 0) return roiCmp;
      return b['net'].compareTo(a['net']);
    });
    final top10 = monthStats.take(10).toList();
    if (top10.isEmpty) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        double screenWidth = constraints.maxWidth;
        double fontSize = screenWidth < 400 ? 10 : (screenWidth < 700 ? 12 : 14);
        double headerFontSize = fontSize + 2;
        double cellPadding = screenWidth < 400 ? 4 : 8;
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 5,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Top 10 Months by ROI/Net',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: headerFontSize, color: const Color(0xFF347928)),
              ),
              const SizedBox(height: 12),
              Table(
                columnWidths: const {
                  0: FlexColumnWidth(1),
                  1: FlexColumnWidth(2),
                  2: FlexColumnWidth(2),
                  3: FlexColumnWidth(2),
                  4: FlexColumnWidth(2),
                  5: FlexColumnWidth(2),
                },
                border: TableBorder.all(color: Colors.grey.shade300, width: 1, borderRadius: BorderRadius.circular(8)),
                children: [
                  TableRow(
                    decoration: const BoxDecoration(color: Color(0xFF347928)),
                    children: [
                      Padding(
                        padding: EdgeInsets.all(cellPadding),
                        child: Text('Rank', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: fontSize)),
                      ),
                      Padding(
                        padding: EdgeInsets.all(cellPadding),
                        child: Text('Month', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: fontSize)),
                      ),
                      Padding(
                        padding: EdgeInsets.all(cellPadding),
                        child: Text('Income', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: fontSize)),
                      ),
                      Padding(
                        padding: EdgeInsets.all(cellPadding),
                        child: Text('Expense', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: fontSize)),
                      ),
                      Padding(
                        padding: EdgeInsets.all(cellPadding),
                        child: Text('Net', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: fontSize)),
                      ),
                      Padding(
                        padding: EdgeInsets.all(cellPadding),
                        child: Text('ROI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: fontSize)),
                      ),
                    ],
                  ),
                  ...top10.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final stat = entry.value;
                    final monthName = DateFormat('MMMM').format(DateTime(year, stat['month']));
                    return TableRow(
                      decoration: BoxDecoration(color: idx % 2 == 0 ? Colors.white : Colors.grey.shade100),
                      children: [
                        Padding(
                          padding: EdgeInsets.all(cellPadding),
                          child: Text('${idx + 1}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: fontSize)),
                        ),
                        Padding(
                          padding: EdgeInsets.all(cellPadding),
                          child: Text(monthName, style: TextStyle(fontSize: fontSize)),
                        ),
                        Padding(
                          padding: EdgeInsets.all(cellPadding),
                          child: Text('₱${stat['income'].toStringAsFixed(0)}', style: TextStyle(color: Colors.green, fontSize: fontSize)),
                        ),
                        Padding(
                          padding: EdgeInsets.all(cellPadding),
                          child: Text('₱${stat['expense'].toStringAsFixed(0)}', style: TextStyle(color: Colors.red, fontSize: fontSize)),
                        ),
                        Padding(
                          padding: EdgeInsets.all(cellPadding),
                          child: Text('₱${stat['net'].toStringAsFixed(0)}', style: TextStyle(color: (stat['net'] ?? 0) >= 0 ? Colors.green : Colors.red, fontSize: fontSize)),
                        ),
                        Padding(
                          padding: EdgeInsets.all(cellPadding),
                          child: Text('${stat['roi'].toStringAsFixed(1)}%', style: TextStyle(color: (stat['roi'] ?? 0) >= 0 ? Colors.green : Colors.red, fontSize: fontSize)),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
  int? selectedMonth;
  int? selectedYear;
  late TabController _tabController;
  late TabController _rankingTabController; // For Expense/Income rankings tabs
  int touchedIndex = -1; // For pie chart interactions
  Timer? _refreshTimer;
  bool _isDisposed = false;
  List<Map<String, dynamic>> _expenses = [];
  
  // New fields for batch handling
  Map<String, List<Map<String, dynamic>>> batchExpenses = {};
  Map<String, Map<String, dynamic>> batchInfo = {};
  
  // Calculate ROI for a batch
  double calculateBatchROI(String batchName) {
    final expenses = batchExpenses[batchName] ?? [];
    double totalExpenses = 0;
    double totalIncome = 0;
    
    for (final expense in expenses) {
      final price = (expense['price'] as num).toDouble();
      if (expense['exp_cat'].toString().toLowerCase().contains('income')) {
        totalIncome += price;
      } else {
        totalExpenses += price;
      }
    }
    
    if (totalExpenses == 0) return 0;
    return ((totalIncome - totalExpenses) / totalExpenses * 100);
  }

  // Calculate overall statistics
  Map<String, dynamic> getOverallStatistics() {
    double totalExpenses = 0;
    double totalIncome = 0;
    double totalHarvestKilos = 0;
    double totalHarvestIncome = 0;
    Map<String, double> categoryTotals = {};
    String? highestROIBatch;
    String? lowestROIBatch;
    String? highestYieldBatch;
    double highestROI = double.negativeInfinity;
    double lowestROI = double.infinity;
    double highestYield = 0;


    batchExpenses.forEach((batchName, expenses) {
      double batchExpenses = 0;
      double batchIncome = 0;
      double batchHarvestKilos = 0;
      
      for (final expense in expenses) {
        final price = (expense['price'] as num).toDouble();
        final category = expense['exp_cat'].toString();
        
        if (category.toLowerCase().contains('income')) {
          batchIncome += price;
          if (category.toLowerCase().contains('harvest')) {
            // Extract kilos from harvest income description
            final regExp = RegExp(r'Weight: (\d+\.?\d*) kg');
            final match = regExp.firstMatch(category);
            if (match != null) {
              final kilos = double.tryParse(match.group(1) ?? '0') ?? 0;
              batchHarvestKilos += kilos;
              totalHarvestIncome += price;
            }
          }
        } else {
          batchExpenses += price;
          categoryTotals[category] = (categoryTotals[category] ?? 0) + price;
        }
      }
      
      // Update totals
      totalExpenses += batchExpenses;
      totalIncome += batchIncome;
      totalHarvestKilos += batchHarvestKilos;
      
      // Check for highest/lowest ROI
      final roi = calculateBatchROI(batchName);
      if (roi > highestROI) {
        highestROI = roi;
        highestROIBatch = batchName;
      }
      if (roi < lowestROI) {
        lowestROI = roi;
        lowestROIBatch = batchName;
      }
      
      // Check for highest yield
      if (batchHarvestKilos > highestYield) {
        highestYield = batchHarvestKilos;
        highestYieldBatch = batchName;
      }
    });

    // Calculate percentages for expense categories
    final categoryPercentages = <String, double>{};
    if (totalExpenses > 0) {
      categoryTotals.forEach((category, amount) {
        categoryPercentages[category] = (amount / totalExpenses) * 100;
      });
    }

    return {
      'totalExpenses': totalExpenses,
      'totalIncome': totalIncome,
      'netProfit': totalIncome - totalExpenses,
      'averageROI': batchExpenses.isEmpty ? 0 : (totalIncome - totalExpenses) / totalExpenses * 100,
      'highestROIBatch': highestROIBatch,
      'highestROIValue': highestROI,
      'lowestROIBatch': lowestROIBatch,
      'lowestROIValue': lowestROI,
      'totalHarvestKilos': totalHarvestKilos,
      'totalHarvestIncome': totalHarvestIncome,
      'averagePricePerKilo': totalHarvestKilos > 0 ? totalHarvestIncome / totalHarvestKilos : 0,
      'highestYieldBatch': highestYieldBatch,
      'highestYield': highestYield,
      'categoryPercentages': categoryPercentages,
    };
  }
  
  // Group expenses by batch and filter by selected date
  void _groupExpensesByBatch() {
    batchExpenses.clear();
    batchInfo.clear();
    
    // First, group ALL expenses by batch to find creation dates
    Map<String, List<Map<String, dynamic>>> allBatches = {};
    for (final expense in _expenses) {
      final batchName = expense['batch_name']?.toString() ?? 'Other';
      allBatches.putIfAbsent(batchName, () => []);
      allBatches[batchName]!.add(expense);
    }
    
    // Now filter batches by their creation date (earliest expense date)
    for (final entry in allBatches.entries) {
      final batchName = entry.key;
      final expenses = entry.value;
      
      // Sort expenses by date to find the earliest (creation date)
      expenses.sort((a, b) {
        final dateA = DateTime.tryParse(a['date']?.toString() ?? '');
        final dateB = DateTime.tryParse(b['date']?.toString() ?? '');
        if (dateA == null || dateB == null) return 0;
        return dateA.compareTo(dateB);
      });
      
      // Get the creation date (first expense date)
      final creationDate = DateTime.tryParse(expenses.first['date']?.toString() ?? '');
      if (creationDate == null) continue;
      
      // Check if this batch was created in the selected month/year
      bool shouldInclude = false;
      if (selectedMonth != null && selectedYear != null) {
        shouldInclude = creationDate.month == selectedMonth && creationDate.year == selectedYear;
      } else if (selectedYear != null) {
        shouldInclude = creationDate.year == selectedYear;
      } else {
        shouldInclude = true;
      }
      
      // Only include batches created in the selected period
      if (shouldInclude) {
        batchExpenses[batchName] = expenses;
        batchInfo[batchName] = {
          'name': batchName,
          'created_date': expenses.first['date'],
          'has_trees': true,
        };
      }
    }
  }

  List<int> get availableYears {
    final years =
        widget.expenses
            .map((e) => DateTime.tryParse(e['date'] ?? '')?.year)
            .whereType<int>()
            .toSet()
            .toList();
    years.sort();
    return years;
  }

  // Get expenses filtered by both month and year
  List<Map<String, dynamic>> get filteredByMonthYear {
    // Use the auto-updating expenses list
    final expenses = _expenses.isEmpty ? widget.expenses : _expenses;
    
    if (selectedMonth == null || selectedYear == null) return expenses;
    
    return expenses.where((e) {
      if (e['date'] == null) return false;
      
      try {
        final date = DateTime.parse(e['date'].toString());
        return date.month == selectedMonth && date.year == selectedYear;
      } catch (e) {
        return false;
      }
    }).toList();
  }

  // Get expenses filtered by year only
  List<Map<String, dynamic>> get filteredByYear {
    // Use the auto-updating expenses list
    final expenses = _expenses.isEmpty ? widget.expenses : _expenses;
    
    if (selectedYear == null) return expenses;
    
    return expenses.where((e) {
      if (e['date'] == null) return false;
      
      try {
        final date = DateTime.parse(e['date'].toString());
        return date.year == selectedYear;
      } catch (e) {
        return false;
      }
    }).toList();
  }

  // Calculate total with proper numeric handling
  double getTotal(List<Map<String, dynamic>> expenses) {
    double total = 0.0;
    for (var item in expenses) {
      var price = 0.0;
      var priceValue = item['price'];
      
      if (priceValue is num) {
        price = priceValue.toDouble();
      } else if (priceValue != null) {
        price = double.tryParse(priceValue.toString()) ?? 0.0;
      }
      
      total += price;
    }
    return total;
  }

  // Calculate total expenses (excluding all types of income)
  double getTotalExpenses(List<Map<String, dynamic>> expenses) {
    return expenses.where((e) => 
      !e['exp_cat'].toString().toLowerCase().contains('income') && 
      e['is_income'] != true
    ).fold(0.0, (sum, item) {
      var price = 0.0;
      var priceValue = item['price'];
      
      if (priceValue is num) {
        price = priceValue.toDouble();
      } else if (priceValue != null) {
        price = double.tryParse(priceValue.toString()) ?? 0.0;
      }
      
      return sum + price;
    });
  }

  // Calculate expense category totals (excluding harvest income)
  Map<String, double> getExpenseCategoryTotals(List<Map<String, dynamic>> expenses) {
    final Map<String, double> totals = {};
    
    for (var e in expenses.where((e) => 
      !e['exp_cat'].toString().toLowerCase().contains('harvest income')
    )) {
      final cat = (e['exp_cat'] ?? 'Other').toString();
      var price = 0.0;
      var priceValue = e['price'];
      
      if (priceValue is num) {
        price = priceValue.toDouble();
      } else if (priceValue != null) {
        price = double.tryParse(priceValue.toString()) ?? 0.0;
      }
      
      totals[cat] = (totals[cat] ?? 0.0) + price;
    }
    return totals;
  }

  List<MapEntry<String, double>> getTopCategories(
    Map<String, double> cats,
    int count,
  ) {
    final sorted =
        cats.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(count).toList();
  }

  // Get income data grouped by time period
  List<Map<String, dynamic>> getIncomeData(List<Map<String, dynamic>> expenses, String groupBy) {
    Map<String, double> income = {};
    String Function(DateTime) keyFormatter;
    
    // Set up date formatter based on grouping
    switch (groupBy.toLowerCase()) {
      case 'daily':
        keyFormatter = (date) => DateFormat('MMM dd, yyyy').format(date);
        break;
      case 'weekly':
        keyFormatter = (date) {
          // Get the start of the week (Monday)
          final startOfWeek = date.subtract(Duration(days: date.weekday - 1));
          final endOfWeek = startOfWeek.add(const Duration(days: 6));
          final startFormat = DateFormat('MMM dd');
          final endFormat = DateFormat('MMM dd, yyyy');
          
          if (startOfWeek.month == endOfWeek.month) {
            // Same month: "Sep 15-21, 2025"
            return '${startFormat.format(startOfWeek).split(' ')[1]}-${endFormat.format(endOfWeek)}';
          } else {
            // Different months: "Sep 29-Oct 05, 2025"
            return '${startFormat.format(startOfWeek)}-${endFormat.format(endOfWeek)}';
          }
        };
        break;
      case 'monthly':
      default:
        keyFormatter = (date) => DateFormat('MMMM yyyy').format(date);
        break;
    }
    
    // Group income by time period
    for (var expense in expenses) {
      // Include both Harvest Income and regular income
      if (!expense['exp_cat'].toString().toLowerCase().contains('income')) continue;
      
      try {
        final date = DateTime.parse(expense['date'].toString());
        final key = keyFormatter(date);
        final price = expense['price'] is num 
          ? (expense['price'] as num).toDouble()
          : double.tryParse(expense['price'].toString()) ?? 0.0;
        
        income[key] = (income[key] ?? 0.0) + price;
      } catch (_) {
        continue;
      }
    }
    
    // Convert to list for table and sort by date
    return income.entries
      .map((e) => {
        'period': e.key,
        'income': e.value,
      })
      .toList()
      ..sort((a, b) {
        DateTime? aDate, bDate;
        
        // Try parsing with different formats
        final formats = [
          'MMM dd, yyyy',
          'MMM dd - MMM dd, yyyy',
          'MMMM yyyy'
        ];
        
        for (final format in formats) {
          try {
            aDate = DateFormat(format).parse(a['period'].toString());
            break;
          } catch (_) {}
        }
        
        for (final format in formats) {
          try {
            bDate = DateFormat(format).parse(b['period'].toString());
            break;
          } catch (_) {}
        }
        
        // If dates couldn't be parsed, use string comparison as fallback
        if (aDate == null || bDate == null) {
          return b['period'].toString().compareTo(a['period'].toString());
        }
        
        return bDate.compareTo(aDate); // Sort in descending order
      });
  }

  // Build daily expense and income data for the calendar view
  List<Map<String, dynamic>> getDailyExpenseData(List<Map<String, dynamic>> expenses, int year, int month) {
    // Create a map for all days in the month
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final Map<String, Map<String, dynamic>> dailyData = {};
    
    // Initialize all days with 0.0 (explicit double values) and hasTransaction flag
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(year, month, day);
      final key = DateFormat('MMM dd, yyyy').format(date);
      dailyData[key] = {
        'expense': 0.0,
        'total_income': 0.0, // Combined income
        'hasTransaction': false,
      };
    }
    
    // Add actual expenses and incomes
    for (var expense in expenses) {
      try {
        final date = DateTime.parse(expense['date'].toString());
        if (date.year == year && date.month == month) {
          final key = DateFormat('MMM dd, yyyy').format(date);
          final price = expense['price'] is num 
            ? (expense['price'] as num).toDouble()
            : double.tryParse(expense['price'].toString()) ?? 0.0;
          
          final expCategory = expense['exp_cat'].toString().toLowerCase();
          // Check if it's income using is_income flag or contains 'income'
          final isIncome = expense['is_income'] == true || expCategory.contains('income');
          
          if (isIncome) {
            // Both regular income and harvest income go to total_income
            dailyData[key]!['total_income'] = (dailyData[key]!['total_income'] ?? 0.0) + price;
            dailyData[key]!['hasTransaction'] = true;
          } else {
            // Everything else is an expense
            dailyData[key]!['expense'] = (dailyData[key]!['expense'] ?? 0.0) + price;
            dailyData[key]!['hasTransaction'] = true;
          }
        }
      } catch (_) {
        continue;
      }
    }
    
    // Convert to list and sort by date, ensuring all values are proper doubles
    return dailyData.entries
      .map((e) {
        // Safely convert values to doubles
        double convertToDouble(dynamic value) {
          if (value == null) return 0.0;
          if (value is num) return value.toDouble();
          return double.tryParse(value.toString()) ?? 0.0;
        }

        return {
          'period': e.key,
          'expense': convertToDouble(e.value['expense']),
          'income': convertToDouble(e.value['total_income']),
          'hasTransaction': e.value['hasTransaction'] ?? false,
        };
      })
      .toList()
      ..sort((a, b) {
        final aDate = DateFormat('MMM dd, yyyy').parse(a['period'].toString());
        final bDate = DateFormat('MMM dd, yyyy').parse(b['period'].toString());
        return aDate.compareTo(bDate);
      });
  }

  // Build legend item for the chart
  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 2,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  // Build expense chart
  Widget buildExpenseChart(List<Map<String, dynamic>> expenses, String title) {
    if (expenses.isEmpty) return const SizedBox.shrink();

    String periodLabel;
    List<Map<String, dynamic>> chartData;
    String valueKey = 'expense';

    if (title == 'Monthly' && selectedMonth != null && selectedYear != null) {
      periodLabel = 'Daily Transactions for ${DateFormat('MMMM yyyy').format(DateTime(selectedYear!, selectedMonth!))}';
      chartData = getDailyExpenseData(expenses, selectedYear!, selectedMonth!);
      valueKey = 'expense'; // Show daily expense line
    } else {
      // Yearly Transaction Trend: aggregate by year, showing last 5 years
      periodLabel = 'Yearly Transaction Trend (Last 5 Years)';
      // Aggregate income (including harvest income) and expenses per year
      final currentYear = DateTime.now().year;
      final startYear = currentYear - 4; // Last 5 years (including current year)
      
      // Create entries for all 5 years, even if no transactions
      Map<int, Map<String, double>> yearlyTotals = {};
      for (int year = startYear; year <= currentYear; year++) {
        yearlyTotals[year] = {'income': 0.0, 'expense': 0.0};
      }
      
      // Fill in actual transaction data
      for (var e in expenses) {
        final date = DateTime.tryParse(e['date']?.toString() ?? '');
        if (date == null || date.year < startYear || date.year > currentYear) continue;
        final year = date.year;
        final isIncome = e['is_income'] == true || e['exp_cat']?.toString().toLowerCase().contains('income') == true;
        final price = e['price'] is num ? (e['price'] as num).toDouble() : double.tryParse(e['price'].toString()) ?? 0.0;
        if (isIncome) {
          yearlyTotals[year]!['income'] = (yearlyTotals[year]!['income'] ?? 0.0) + price;
        } else {
          yearlyTotals[year]!['expense'] = (yearlyTotals[year]!['expense'] ?? 0.0) + price;
        }
      }
      
      // Convert to chart data - include all years
      chartData = yearlyTotals.entries.map((e) => {
        'period': e.key.toString(),
        'income': e.value['income'] ?? 0.0,
        'expense': e.value['expense'] ?? 0.0,
      }).toList();
      chartData.sort((a, b) => int.parse((a['period'] ?? '').toString()).compareTo(int.parse((b['period'] ?? '').toString())));
      valueKey = 'income';
    }

    // For monthly view, also show the calendar chart
    if (title == 'Monthly' && selectedMonth != null && selectedYear != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          buildTransactionCalendar(chartData),
          const SizedBox(height: 24),
          _buildChart(
            title: periodLabel,
            data: chartData,
            color: const Color(0xFF347928),
            showTable: true,
            periodKey: 'period',
            valueKey: valueKey,
          ),
        ],
      );
    }

    // For yearly and all-time views, show regular chart WITHOUT table
    return _buildChart(
      title: periodLabel,
      data: chartData,
      color: Colors.redAccent,
      showTable: false,
      periodKey: 'period',
      valueKey: valueKey,
    );
  }

  // Build daily transaction calendar (responsive, clickable, no overflow)
  Widget buildTransactionCalendar(List<Map<String, dynamic>> chartData) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double screenWidth = MediaQuery.of(context).size.width;
        final bool isTablet = screenWidth > 600;
        final double padding = isTablet ? 12 : 8;
        final double gridSpacing = isTablet ? 4 : 2;
        final double availableWidth = constraints.maxWidth - padding * 2;
        final double cellWidth = (availableWidth - gridSpacing * 6) / 7;
        final int rowCount = (chartData.length / 7).ceil();
        final double minCellHeight = isTablet ? 40 : 24;
        final double maxCellHeight = isTablet ? 80 : 48;
        final double cellHeight = cellWidth.clamp(minCellHeight, maxCellHeight);
        final double calendarHeight = (cellHeight * rowCount + gridSpacing * (rowCount - 1)).clamp(0, screenWidth * 1.2);

        return Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF347928),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 5,
                spreadRadius: 1,
              )
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with green underline
              Container(
                padding: const EdgeInsets.only(bottom: 8),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: Color(0xFF347928),
                      width: 2,
                    ),
                  ),
                ),
                child: const Text(
                  'Daily Transaction Calendar',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF347928),
                    fontFamily: 'Roboto',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              // Days of week header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: const [
                    Text('Sun', style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF347928), fontFamily: 'Roboto', fontSize: 12)),
                    Text('Mon', style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF347928), fontFamily: 'Roboto', fontSize: 12)),
                    Text('Tue', style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF347928), fontFamily: 'Roboto', fontSize: 12)),
                    Text('Wed', style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF347928), fontFamily: 'Roboto', fontSize: 12)),
                    Text('Thu', style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF347928), fontFamily: 'Roboto', fontSize: 12)),
                    Text('Fri', style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF347928), fontFamily: 'Roboto', fontSize: 12)),
                    Text('Sat', style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF347928), fontFamily: 'Roboto', fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: calendarHeight,
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    childAspectRatio: 1,
                    mainAxisSpacing: gridSpacing,
                    crossAxisSpacing: gridSpacing,
                  ),
                  itemCount: chartData.length,
                  itemBuilder: (context, index) {
                    final dayData = chartData[index];
                    double convertToDouble(dynamic value) {
                      if (value == null) return 0.0;
                      if (value is num) return value.toDouble();
                      return double.tryParse(value.toString()) ?? 0.0;
                    }
                    final expense = convertToDouble(dayData['expense']);
                    final income = convertToDouble(dayData['income']);
                    final date = DateFormat('MMM dd, yyyy').parse(dayData['period'].toString());
                    final hasTransaction = dayData['hasTransaction'] == true;

                    return Card(
                      elevation: hasTransaction ? 2 : 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color: hasTransaction ? const Color(0xFF347928) : Colors.transparent,
                          width: 1,
                        ),
                      ),
                      child: InkWell(
                        onTap: hasTransaction
                            ? () {
                                // Get all transactions for this date (filter out ₱0 values)
                                final dateStr = DateFormat('yyyy-MM-dd').format(date);
                                final transactionsForDate = widget.expenses.where((exp) {
                                  final expDate = DateTime.tryParse(exp['date'] ?? '');
                                  if (expDate == null) return false;
                                  final price = exp['price'] is num ? (exp['price'] as num).toDouble() : double.tryParse(exp['price'].toString()) ?? 0.0;
                                  return DateFormat('yyyy-MM-dd').format(expDate) == dateStr && price > 0;
                                }).toList();
                                
                                // Separate incomes and expenses
                                final incomes = transactionsForDate.where((e) => 
                                  e['is_income'] == true || (e['exp_cat']?.toString().toLowerCase().contains('income') ?? false)
                                ).toList();
                                
                                final expenses = transactionsForDate.where((e) => 
                                  !(e['is_income'] == true || (e['exp_cat']?.toString().toLowerCase().contains('income') ?? false))
                                ).toList();
                                
                                final totalIncome = incomes.fold<double>(0.0, (sum, item) => 
                                  sum + (item['price'] is num ? item['price'] : double.tryParse(item['price'].toString()) ?? 0.0)
                                );
                                
                                final totalExpenses = expenses.fold<double>(0.0, (sum, item) => 
                                  sum + (item['price'] is num ? item['price'] : double.tryParse(item['price'].toString()) ?? 0.0)
                                );
                                
                                final netTotal = totalIncome - totalExpenses;
                                
                                showDialog(
                                  context: context,
                                  builder: (context) => Dialog(
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    child: Container(
                                      constraints: BoxConstraints(
                                        maxHeight: MediaQuery.of(context).size.height * 0.7,
                                        maxWidth: 500,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // Header with close button
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              borderRadius: BorderRadius.only(
                                                topLeft: Radius.circular(12),
                                                topRight: Radius.circular(12),
                                              ),
                                            ),
                                            child: Column(
                                              children: [
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    const SizedBox(width: 40),
                                                    Expanded(
                                                      child: Text(
                                                        DateFormat('MMMM d, yyyy').format(date),
                                                        style: const TextStyle(
                                                          fontSize: 18,
                                                          fontWeight: FontWeight.bold,
                                                          color: Color(0xFF347928),
                                                          fontFamily: 'Roboto',
                                                        ),
                                                        textAlign: TextAlign.center,
                                                      ),
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(Icons.close, color: Color(0xFF347928)),
                                                      onPressed: () => Navigator.pop(context),
                                                      padding: EdgeInsets.zero,
                                                      constraints: const BoxConstraints(),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                Container(
                                                  height: 2,
                                                  color: const Color(0xFF347928),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Divider(height: 1, thickness: 1),
                                          // Transaction List
                                          Flexible(
                                            child: SingleChildScrollView(
                                              padding: const EdgeInsets.all(20),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  // Income Section
                                                  if (incomes.isNotEmpty) ...[
                                                    Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        const Text(
                                                          'Income',
                                                          style: TextStyle(
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: 16,
                                                            color: Color(0xFF347928),
                                                            fontFamily: 'Roboto',
                                                          ),
                                                        ),
                                                        const SizedBox(height: 4),
                                                        Container(
                                                          height: 2,
                                                          width: 60,
                                                          color: const Color(0xFF347928),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 12),
                                                    ...incomes.map((income) => Padding(
                                                      padding: const EdgeInsets.only(bottom: 6),
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Row(
                                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                            children: [
                                                              Expanded(
                                                                child: Text(
                                                                  income['exp_cat'] ?? 'Income',
                                                                  style: const TextStyle(fontSize: 14),
                                                                ),
                                                              ),
                                                              Text(
                                                                '₱${(income['price'] is num ? income['price'] : double.tryParse(income['price'].toString()) ?? 0.0).toStringAsFixed(2)}',
                                                                style: const TextStyle(
                                                                  fontSize: 14,
                                                                  color: Color(0xFF347928),
                                                                  fontWeight: FontWeight.w500,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          if (income['batch_name'] != null && income['batch_name'].toString().isNotEmpty)
                                                            Padding(
                                                              padding: const EdgeInsets.only(left: 8, top: 2),
                                                              child: Text(
                                                                'Batch: ${income['batch_name']}',
                                                                style: TextStyle(
                                                                  fontSize: 12,
                                                                  color: Colors.grey[600],
                                                                  fontStyle: FontStyle.italic,
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    )),
                                                    const SizedBox(height: 20),
                                                  ],
                                                  // Expenses Section
                                                  if (expenses.isNotEmpty) ...[
                                                    Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        const Text(
                                                          'Expenses',
                                                          style: TextStyle(
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: 16,
                                                            color: Colors.red,
                                                            fontFamily: 'Roboto',
                                                          ),
                                                        ),
                                                        const SizedBox(height: 4),
                                                        Container(
                                                          height: 2,
                                                          width: 80,
                                                          color: Colors.red,
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 12),
                                                    ...expenses.map((expense) => Padding(
                                                      padding: const EdgeInsets.only(bottom: 6),
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Row(
                                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                            children: [
                                                              Expanded(
                                                                child: Text(
                                                                  expense['exp_cat'] ?? 'Expense',
                                                                  style: const TextStyle(fontSize: 14),
                                                                ),
                                                              ),
                                                              Text(
                                                                '₱${(expense['price'] is num ? expense['price'] : double.tryParse(expense['price'].toString()) ?? 0.0).toStringAsFixed(2)}',
                                                                style: const TextStyle(
                                                                  fontSize: 14,
                                                                  color: Colors.red,
                                                                  fontWeight: FontWeight.w500,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          if (expense['batch_name'] != null && expense['batch_name'].toString().isNotEmpty)
                                                            Padding(
                                                              padding: const EdgeInsets.only(left: 8, top: 2),
                                                              child: Text(
                                                                'Batch: ${expense['batch_name']}',
                                                                style: TextStyle(
                                                                  fontSize: 12,
                                                                  color: Colors.grey[600],
                                                                  fontStyle: FontStyle.italic,
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    )),
                                                  ],
                                                  const SizedBox(height: 20),
                                                  Container(
                                                    height: 3,
                                                    color: Colors.black,
                                                  ),
                                                  const SizedBox(height: 16),
                                                  // Totals
                                                  Row(
                                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                    children: [
                                                      const Text(
                                                        'Total Expenses:',
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 15,
                                                        ),
                                                      ),
                                                      Text(
                                                        '₱${totalExpenses.toStringAsFixed(2)}',
                                                        style: const TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 15,
                                                          color: Colors.red,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Row(
                                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                    children: [
                                                      const Text(
                                                        'Net Total:',
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 16,
                                                          color: Color(0xFF347928),
                                                        ),
                                                      ),
                                                      Text(
                                                        '₱${netTotal.toStringAsFixed(2)}',
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 16,
                                                          color: netTotal >= 0 ? const Color(0xFF347928) : Colors.red,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                date.day.toString(),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: hasTransaction ? FontWeight.bold : FontWeight.normal,
                                  color: hasTransaction ? Colors.black87 : Colors.black54,
                                  fontFamily: 'Roboto',
                                ),
                              ),
                              if (hasTransaction) ...[
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (income > 0)
                                      Container(
                                        width: 5,
                                        height: 5,
                                        margin: const EdgeInsets.symmetric(horizontal: 1),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF347928),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    if (expense > 0)
                                      Container(
                                        width: 5,
                                        height: 5,
                                        margin: const EdgeInsets.symmetric(horizontal: 1),
                                        decoration: const BoxDecoration(
                                          color: Colors.red,
                                          shape: BoxShape.circle,
                                        ),
                                      )
                                  ],
                                )
                              ]
                            ]
                          )
                        )
                      )
                    );
                  },
                )
              )
            ]
          ),
        );
      }
    );
  }

  // Generic chart builder
  Widget _buildChart({
    required String title,
    required List<Map<String, dynamic>> data,
    required Color color,
    required bool showTable,
    required String periodKey,
    required String valueKey,
  }) {
    // Helper function to safely convert values to double
    double safeToDouble(dynamic value) {
      if (value == null) return 0.0;
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0.0;
      return 0.0;
    }

    // Prepare two lines: income (green), expense (red)
    final incomeSpots = data.asMap().entries.map((e) {
      return FlSpot(
        e.key.toDouble(),
        safeToDouble(e.value['income']),
      );
    }).toList();
    final expenseSpots = data.asMap().entries.map((e) {
      return FlSpot(
        e.key.toDouble(),
        safeToDouble(e.value['expense']),
      );
    }).toList();

    // Find the highest value among all spots
    double maxIncome = incomeSpots.isNotEmpty ? incomeSpots.map((s) => s.y).reduce((a, b) => a > b ? a : b) : 0;
    double maxExpense = expenseSpots.isNotEmpty ? expenseSpots.map((s) => s.y).reduce((a, b) => a > b ? a : b) : 0;
    double maxY = [maxIncome, maxExpense].reduce((a, b) => a > b ? a : b);
    // Round up to the next thousand
    if (maxY < 1000) {
      maxY = 1000;
    } else {
      maxY = ((maxY / 1000).ceil() * 1000).toDouble();
    }
    // Set grid interval to 1000 or 1/5th of maxY, whichever is greater
    double gridInterval = (maxY / 5).ceilToDouble();
    if (gridInterval < 1000) gridInterval = 1000;

    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildLegendItem('Income (incl. Harvest)', const Color(0xFF347928)),
              const SizedBox(width: 16),
              _buildLegendItem('Expense', Colors.red),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchSpotThreshold: 10,
                  getTouchedSpotIndicator: (LineChartBarData barData, List<int> spotIndexes) {
                    return spotIndexes.map((index) {
                      return TouchedSpotIndicatorData(
                        FlLine(color: barData.color ?? Colors.black),
                        FlDotData(
                          show: true,
                          getDotPainter: (spot, percent, barData, index) =>
                              FlDotCirclePainter(
                                radius: 6,
                                color: Colors.white,
                                strokeWidth: 2,
                                strokeColor: barData.color ?? Colors.black,
                              ),
                        ),
                      );
                    }).toList();
                  },
                  touchTooltipData: LineTouchTooltipData(
                    tooltipBgColor: Colors.white,
                    tooltipRoundedRadius: 8,
                    tooltipBorder: const BorderSide(color: Color(0xFF347928), width: 2),
                    tooltipPadding: const EdgeInsets.all(8),
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (List<LineBarSpot> touchedSpots) {
                      return touchedSpots.map((spot) {
                        final value = spot.y;
                        final index = spot.x.toInt();
                        if (index >= 0 && index < data.length) {
                          String label = '';
                          if (spot.barIndex == 0) {
                            label = 'Income: ';
                          } else if (spot.barIndex == 1) {
                            label = 'Expense: ';
                          }
                          return LineTooltipItem(
                            '$label₱${NumberFormat('#,##0.00').format(value)}',
                            TextStyle(
                              color: spot.bar.color ?? Colors.black,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              background: Paint()
                                ..color = Colors.white,
                            ),
                            children: [
                              TextSpan(
                                text: '\n${data[index][periodKey]}',
                                style: const TextStyle(
                                  color: Color(0xFF347928),
                                  fontWeight: FontWeight.normal,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          );
                        }
                        return null;
                      }).toList();
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  horizontalInterval: gridInterval,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: Colors.grey.withOpacity(0.2),
                      strokeWidth: 1,
                    );
                  },
                  getDrawingVerticalLine: (value) {
                    return FlLine(
                      color: Colors.grey.withOpacity(0.2),
                      strokeWidth: 1,
                    );
                  },
                ),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        if (value < 0 || value >= data.length) return const Text('');
                        
                        // For daily view, check if there's a transaction
                        final period = data[value.toInt()][periodKey].toString();
                        
                        // If it's a year (4 digits), show the year directly
                        if (period.length == 4 && int.tryParse(period) != null) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              period,
                              style: const TextStyle(
                                fontSize: 9,
                                color: Color(0xFF347928),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          );
                        }
                        
                        // If it's a month abbreviation (Jan, Feb, etc), show it
                        if (period.length == 3 && !period.contains(' ')) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              period,
                              style: const TextStyle(
                                fontSize: 9,
                                color: Color(0xFF347928),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          );
                        }
                        
                        // For daily transactions, check if there's activity
                        final income = safeToDouble(data[value.toInt()]['income']);
                        final expense = safeToDouble(data[value.toInt()]['expense']);
                        final hasTransaction = income > 0 || expense > 0;
                        
                        // Only show day number if there's a transaction
                        if (!hasTransaction) return const Text('');
                        
                        // Extract day number from date
                        String dayNum = '';
                        
                        // Try to parse the date and get day number
                        try {
                          if (period.contains('Oct') || period.contains('Sep') || period.contains('Nov') || period.contains('Jan') || period.contains('Feb') || period.contains('Mar') || period.contains('Apr') || period.contains('May') || period.contains('Jun') || period.contains('Jul') || period.contains('Aug') || period.contains('Dec')) {
                            // Format: "Oct 01, 2025" or "Oct 01"
                            final parts = period.split(' ');
                            if (parts.length >= 2) {
                              dayNum = parts[1].replaceAll(',', '').trim();
                            }
                          } else {
                            dayNum = (value.toInt() + 1).toString();
                          }
                        } catch (e) {
                          dayNum = (value.toInt() + 1).toString();
                        }
                        
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            dayNum,
                            style: const TextStyle(
                              fontSize: 9,
                              color: Color(0xFF347928),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      },
                      reservedSize: 25,
                      interval: 1,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        if (value % gridInterval == 0) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Text(
                              '₱${NumberFormat('#,##0').format(value)}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF347928),
                              ),
                              textAlign: TextAlign.end,
                            ),
                          );
                        }
                        return const Text('');
                      },
                      interval: gridInterval,
                      reservedSize: 75,
                    ),
                  ),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border.all(color: Colors.grey.withOpacity(0.3))
                ),
                minY: 0,
                maxY: maxY,
                lineBarsData: [
                  LineChartBarData(
                    spots: incomeSpots,
                    isCurved: true,
                    color: const Color(0xFF347928),
                    barWidth: 3,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, barData) {
                        // Only show dot if this day has income > 0
                        final index = spot.x.toInt();
                        if (index >= 0 && index < data.length) {
                          final income = safeToDouble(data[index]['income']);
                          return income > 0;
                        }
                        return false;
                      },
                      getDotPainter: (spot, percent, bar, index) {
                        return FlDotCirclePainter(
                          radius: 6,
                          color: Colors.white,
                          strokeWidth: 2,
                          strokeColor: const Color(0xFF347928),
                        );
                      }
                    ),
                    belowBarData: BarAreaData(show: false),
                    show: true,
                  ),
                  LineChartBarData(
                    spots: expenseSpots,
                    isCurved: true,
                    color: Colors.red,
                    barWidth: 3,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, barData) {
                        // Only show dot if this day has expenses > 0
                        final index = spot.x.toInt();
                        if (index >= 0 && index < data.length) {
                          final expense = safeToDouble(data[index]['expense']);
                          return expense > 0;
                        }
                        return false;
                      },
                      getDotPainter: (spot, percent, bar, index) {
                        return FlDotCirclePainter(
                          radius: 6,
                          color: Colors.white,
                          strokeWidth: 2,
                          strokeColor: Colors.red,
                        );
                      }
                    ),
                    belowBarData: BarAreaData(show: false),
                    show: true,
                  ),
                ],
              ),
            ),
          ),
          if (showTable) ...[
            const SizedBox(height: 20),
            // Calculate and display monthly totals
            Builder(
              builder: (context) {
                double totalIncome = 0.0;
                double totalExpense = 0.0;
                for (var item in data) {
                  totalIncome += safeToDouble(item['income']);
                  totalExpense += safeToDouble(item['expense']);
                }
                final netProfit = totalIncome - totalExpense;
                
                return Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF347928),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'Monthly Summary',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          fontFamily: 'Roboto',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Column(
                            children: [
                              const Text('Total Income', style: TextStyle(color: Colors.white70, fontSize: 12)),
                              Text(
                                '₱${NumberFormat('#,##0.00').format(totalIncome)}',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ],
                          ),
                          Column(
                            children: [
                              const Text('Total Expenses', style: TextStyle(color: Colors.white70, fontSize: 12)),
                              Text(
                                '₱${NumberFormat('#,##0.00').format(totalExpense)}',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ],
                          ),
                          Column(
                            children: [
                              const Text('Net Profit', style: TextStyle(color: Colors.white70, fontSize: 12)),
                              Text(
                                '₱${NumberFormat('#,##0.00').format(netProfit)}',
                                style: TextStyle(
                                  color: netProfit >= 0 ? const Color(0xFFFCCD2A) : Colors.red[300],
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            // Table Header for Date/Income/Expenses
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF347928).withOpacity(0.2),
                border: Border.all(color: const Color(0xFF347928), width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  Expanded(
                    flex: 3,
                    child: Text(
                      'Date',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF347928),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Income',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF347928),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'Expenses',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF347928),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Filter to show only days with transactions
            ...data.where((item) {
              final income = safeToDouble(item['income']);
              final expense = safeToDouble(item['expense']);
              return income > 0 || expense > 0;
            }).map((item) => Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFF347928)),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    spreadRadius: 0,
                  ),
                ],
              ),
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      item[periodKey].toString(),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '₱${NumberFormat('#,##0.00').format(item['income'] ?? 0)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF347928)),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '₱${NumberFormat('#,##0.00').format(item['expense'] ?? 0)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                    ),
                  ),
                ],
              ),
            )),
          ],
        ],
      ),
    );
  }

  void _startAutoRefresh() {
    _expenses = List.from(widget.expenses);
    
    // Set up periodic refresh
    _refreshTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (mounted && !_isDisposed) {
        setState(() {
          // Update expenses if they've changed
          if (!listEquals(_expenses, widget.expenses)) {
            _expenses = List.from(widget.expenses);
            _groupExpensesByBatch(); // Re-group batches when expenses change
          }
        });
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _rankingTabController = TabController(length: 2, vsync: this); // Expense and Income tabs
    _expenses = widget.expenses;
    _groupExpensesByBatch(); // Group expenses by batch
    
    // ✅ Initialize defaults to current date
    final now = DateTime.now();
    selectedMonth = now.month;
    selectedYear = now.year;
    
    // Set defaults to latest month/year if available
    if (widget.expenses.isNotEmpty) {
      final dates =
          widget.expenses
              .map((e) => DateTime.tryParse(e['date'] ?? ''))
              .whereType<DateTime>()
              .toList();
      if (dates.isNotEmpty) {
        dates.sort((a, b) => b.compareTo(a));
        selectedMonth = dates.first.month;
        selectedYear = dates.first.year;
      }
    }
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _isDisposed = true;
    _tabController.dispose();
    _rankingTabController.dispose();
    super.dispose();
  }



  // Build overall statistics section
  Widget buildOverallStatistics() {
    final stats = getOverallStatistics();
    final numberFormat = NumberFormat("#,##0.00", "en_US");
    final percentFormat = NumberFormat("0.0", "en_US");

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Overall Statistics',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF347928),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF347928)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                // Financial Summary
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEDF7ED),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(11)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Total Income',
                                style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                            Text('₱${numberFormat.format(stats['totalIncome'])}',
                                style: const TextStyle(fontSize: 16)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Total Expenses',
                                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                            Text('₱${numberFormat.format(stats['totalExpenses'])}',
                                style: const TextStyle(fontSize: 16)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Net Profit',
                                style: TextStyle(
                                  color: stats['netProfit'] >= 0 ? Colors.green : Colors.red,
                                  fontWeight: FontWeight.bold
                                )),
                            Text('₱${numberFormat.format(stats['netProfit'])}',
                                style: const TextStyle(fontSize: 16)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // ROI Statistics
                Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('ROI Performance',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF347928),
                          )),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Highest ROI: ${percentFormat.format(stats['highestROIValue'])}%',
                                    style: const TextStyle(color: Colors.green)),
                                if (stats['highestROIBatch'] != null)
                                  Text('Batch: ${stats['highestROIBatch']}',
                                      style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Lowest ROI: ${percentFormat.format(stats['lowestROIValue'])}%',
                                    style: const TextStyle(color: Colors.red)),
                                if (stats['lowestROIBatch'] != null)
                                  Text('Batch: ${stats['lowestROIBatch']}',
                                      style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Harvest Statistics
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFF347928))),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Harvest Summary',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF347928),
                          )),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Total Harvest: ${numberFormat.format(stats['totalHarvestKilos'])} kg'),
                                Text('Avg. Price: ₱${numberFormat.format(stats['averagePricePerKilo'])}/kg'),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Total Income: ₱${numberFormat.format(stats['totalHarvestIncome'])}'),
                                if (stats['highestYieldBatch'] != null)
                                  Text('Best Yield: ${stats['highestYieldBatch']} (${numberFormat.format(stats['highestYield'])} kg)',
                                      style: const TextStyle(fontSize: 12)),
                              ],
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
        ],
      ),
    );
  }

  // Build the pie chart with interactive features
  Widget buildPieChart(Map<String, double> categories, double total) {
    if (categories.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: Text(
            "No data for selected period.",
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 5,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Expense Breakdown',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Color(0xFF347928),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 250,
            child: Stack(
              children: [
                PieChart(
                  PieChartData(
                    sections: List.generate(categories.entries.length, (i) {
                      final entry = categories.entries.elementAt(i);
                      final isTouched = i == touchedIndex;
                      final double fontSize = isTouched ? 18 : 14;
                      final double radius = isTouched ? 70 : 60;
                      final double percentage = (entry.value / total) * 100;
                      
                      return PieChartSectionData(
                        color: Colors.primaries[i % Colors.primaries.length],
                        value: entry.value,
                        title: isTouched ? '${percentage.toStringAsFixed(1)}%' : '',
                        radius: radius,
                        titleStyle: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        badgeWidget: Text(
                          entry.key.length <= 3 ? entry.key : entry.key.substring(0, 3),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: isTouched ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        badgePositionPercentageOffset: 0.9,
                      );
                    }),
                    sectionsSpace: 2,
                    centerSpaceRadius: 40,
                    pieTouchData: PieTouchData(
                      touchCallback: (FlTouchEvent event, pieTouchResponse) {
                        setState(() {
                          if (!event.isInterestedForInteractions ||
                              pieTouchResponse == null ||
                              pieTouchResponse.touchedSection == null) {
                            touchedIndex = -1;
                            return;
                          }
                          touchedIndex = pieTouchResponse.touchedSection!.touchedSectionIndex;
                        });
                      },
                    ),
                  ),
                ),
                // Center text showing total
                Positioned.fill(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Total',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF347928),
                          ),
                        ),
                        Text(
                          '₱${total.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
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
          const SizedBox(height: 16),
          // Legend for categories
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: categories.entries.map((entry) {
              final i = categories.entries.toList().indexOf(entry);
              final percentage = (entry.value / total) * 100;
              
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                margin: EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.primaries[i % Colors.primaries.length].withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.primaries[i % Colors.primaries.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      entry.key,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${percentage.toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
  
  // Build summary card for top categories
  Widget buildTopCategoriesSummary(List<MapEntry<String, double>> topCategories, double total) {
    if (topCategories.isEmpty) {
      return const SizedBox.shrink();
    }
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 5,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Top Spending Categories',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Color(0xFF347928),
            ),
          ),
          const SizedBox(height: 16),
          ...topCategories.map((e) {
            // Calculate percentage safely
            final percentage = total > 0 ? (e.value / total) * 100 : 0.0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          e.key,
                          style: TextStyle(fontWeight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '₱${e.value.toStringAsFixed(2)}',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Progress bar for visual percentage
                  if (total > 0) // Only show progress bar if there are expenses
                    LinearProgressIndicator(
                      value: percentage / 100,
                      backgroundColor: Colors.grey.shade200,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF347928),
                      ),
                    ),
                  const SizedBox(height: 2),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${percentage.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
  
  // Build expense list table
  Widget buildExpenseList(List<Map<String, dynamic>> expenses) {
    final screenWidth = WidgetsBinding.instance.window.physicalSize.width / WidgetsBinding.instance.window.devicePixelRatio;
    final double fontSize = screenWidth < 400 ? 10 : (screenWidth < 700 ? 12 : 14);

    // Separate expenses and income, filter out items with 0 amount
    final expenseList = expenses.where((e) {
      final isIncome = e['is_income'] == true || 
                      (e['exp_cat']?.toString().toLowerCase() ?? '').contains('income');
      final price = e['price'] is num ? (e['price'] as num).toDouble() : 
                   double.tryParse(e['price'].toString()) ?? 0.0;
      return !isIncome && price > 0; // Only expenses with amount > 0
    }).toList();
    
    final incomeList = expenses.where((e) {
      final isIncome = e['is_income'] == true || 
                      (e['exp_cat']?.toString().toLowerCase() ?? '').contains('income');
      final price = e['price'] is num ? (e['price'] as num).toDouble() : 
                   double.tryParse(e['price'].toString()) ?? 0.0;
      return isIncome && price > 0; // Only income with amount > 0
    }).toList();

    // Sort by amount in descending order
    expenseList.sort((a, b) {
      final priceA = a['price'] is num ? (a['price'] as num).toDouble() : 
                    double.tryParse(a['price'].toString()) ?? 0.0;
      final priceB = b['price'] is num ? (b['price'] as num).toDouble() : 
                    double.tryParse(b['price'].toString()) ?? 0.0;
      return priceB.compareTo(priceA);
    });
    
    incomeList.sort((a, b) {
      final priceA = a['price'] is num ? (a['price'] as num).toDouble() : 
                    double.tryParse(a['price'].toString()) ?? 0.0;
      final priceB = b['price'] is num ? (b['price'] as num).toDouble() : 
                    double.tryParse(b['price'].toString()) ?? 0.0;
      return priceB.compareTo(priceA);
    });

    // Calculate totals for percentages
    final expenseTotal = expenseList.fold<double>(0.0, (sum, exp) {
      final price = exp['price'] is num ? (exp['price'] as num).toDouble() : 
                   double.tryParse(exp['price'].toString()) ?? 0.0;
      return sum + price;
    });
    
    final incomeTotal = incomeList.fold<double>(0.0, (sum, exp) {
      final price = exp['price'] is num ? (exp['price'] as num).toDouble() : 
                   double.tryParse(exp['price'].toString()) ?? 0.0;
      return sum + price;
    });
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text(
            'Rankings',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: fontSize + 2,
              color: const Color(0xFF347928),
            ),
          ),
          const SizedBox(height: 12),
          // Tabs for Expense and Income with custom styling
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF347928), width: 1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: TabBar(
              controller: _rankingTabController,
              indicator: BoxDecoration(
                color: const Color(0xFF347928),
                border: Border.all(color: const Color(0xFFFCCD2A), width: 2),
                borderRadius: BorderRadius.circular(6),
              ),
              labelColor: const Color(0xFFFCCD2A),
              unselectedLabelColor: const Color(0xFF347928),
              dividerColor: Colors.transparent,
              tabs: [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.money_off, size: 18),
                      const SizedBox(width: 4),
                      Text('Expenses (${expenseList.length})'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.attach_money, size: 18),
                      const SizedBox(width: 4),
                      Text('Income (${incomeList.length})'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // TabBarView with tables
          SizedBox(
            height: 400,
            child: TabBarView(
              controller: _rankingTabController,
              children: [
                // Expenses Tab
                _buildRankingTable(expenseList, expenseTotal, 'Expenses', fontSize),
                // Income Tab
                _buildRankingTable(incomeList, incomeTotal, 'Income', fontSize),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  // Helper function to build ranking table for each tab
  Widget _buildRankingTable(List<Map<String, dynamic>> items, double total, String type, double fontSize) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Text(
            "No $type found for the selected period.",
            style: TextStyle(color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    
    return SingleChildScrollView(
      child: Table(
            columnWidths: const {
              0: FlexColumnWidth(1),
              1: FlexColumnWidth(2.5),
              2: FlexColumnWidth(3),
              3: FlexColumnWidth(2.5),
              4: FlexColumnWidth(1.5),
            },
            border: TableBorder.all(
              color: Colors.grey.shade300,
              width: 1,
              borderRadius: BorderRadius.circular(8),
            ),
            children: [
              // Header row
              TableRow(
                decoration: BoxDecoration(
                  color: const Color(0xFF347928),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(8),
                    topRight: Radius.circular(8),
                  ),
                ),
                children: const [
                  Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      'Rank',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      'Date',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      'Category',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      'Amount',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      '%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
              // Data rows
              ...items.asMap().entries.map((entry) {
                final exp = entry.value;
                final rank = entry.key + 1;
                final date = DateTime.tryParse(exp['date'] ?? '');
                final price = exp['price'] is num ? (exp['price'] as num).toDouble() : 
                            double.tryParse(exp['price'].toString()) ?? 0.0;
                final percentage = total > 0 ? (price / total * 100).toStringAsFixed(1) : '0.0';
                
                return TableRow(
                  decoration: BoxDecoration(
                    color: rank <= 3 ? Colors.green.withOpacity(0.1) : null,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Text('$rank', style: TextStyle(fontSize: fontSize)),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Text(date != null ? DateFormat('MMM d, yyyy').format(date) : '', style: TextStyle(fontSize: fontSize)),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Text(exp['exp_cat']?.toString() ?? '', style: TextStyle(fontSize: fontSize)),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Text('₱${price.toStringAsFixed(2)}', style: TextStyle(fontSize: fontSize)),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Text('$percentage%', style: TextStyle(fontSize: fontSize)),
                    ),
                  ],
                );
              }),
            ],
          ),
    );
  }
  
  // Main summary builder
  Widget buildSummary({
    required String title,
    required List<Map<String, dynamic>> expenses,
    required double total,
    required Map<String, double> cats,
  }) {
    // Build period title
    String periodTitle;
    if (title == 'Monthly' && selectedMonth != null && selectedYear != null) {
      periodTitle = '${DateFormat('MMMM').format(DateTime(2025, selectedMonth!))} $selectedYear';
    } else if (title == 'Yearly' && selectedYear != null) {
      periodTitle = 'Year $selectedYear';
    } else {
      periodTitle = 'All Time';
    }

    // Remove expense rankings table in yearly summary
    final showExpenseList = title != 'Yearly';

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Period Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              periodTitle,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF347928),
              ),
            ),
          ),
          // Expense Chart
          buildExpenseChart(expenses, title),
          if (showExpenseList) ...[
            const SizedBox(height: 16),
            buildExpenseList(expenses),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    int? tempMonth = selectedMonth;
    int? tempYear = selectedYear;
    
    void applyFilters() {
      setState(() {
        selectedMonth = tempMonth;
        selectedYear = tempYear;
        _groupExpensesByBatch(); // Update batch data with new filters
      });
    }
    
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Container(
                padding: const EdgeInsets.all(24),
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Filter Expenses',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                            color: Color(0xFF347928),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 2,
                          width: 120,
                          color: const Color(0xFF347928),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (_tabController.index == 0) ...[
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFF347928), width: 1),
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.white,
                        ),
                        child: DropdownButtonFormField<int>(
                          value: tempMonth,
                          decoration: const InputDecoration(
                            labelText: 'Month',
                            labelStyle: TextStyle(color: Color(0xFF347928)),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          items: List.generate(
                            12,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text(
                                DateFormat.MMMM().format(DateTime(0, i + 1)),
                              ),
                            ),
                          ),
                          onChanged: (val) => setModalState(() => tempMonth = val),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFF347928), width: 1),
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.white,
                      ),
                      child: DropdownButtonFormField<int>(
                        value: tempYear,
                        decoration: const InputDecoration(
                          labelText: 'Year',
                          labelStyle: TextStyle(color: Color(0xFF347928)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: availableYears
                            .map(
                              (y) => DropdownMenuItem(
                                value: y,
                                child: Text('$y'),
                              ),
                            )
                            .toList(),
                        onChanged: (val) => setModalState(() => tempYear = val),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              applyFilters();
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF347928),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: const BorderSide(color: Color(0xFFFCCD2A), width: 2),
                              ),
                            ),
                            child: const Text(
                              'Apply',
                              style: TextStyle(
                                color: Color(0xFFFCCD2A),
                                fontWeight: FontWeight.bold,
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
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final monthlyCats = getExpenseCategoryTotals(filteredByMonthYear);
    final monthlyTotal = getTotalExpenses(filteredByMonthYear);
    final yearlyCats = getExpenseCategoryTotals(filteredByYear);
    final yearlyTotal = getTotalExpenses(filteredByYear);
    
    // Calculate responsive header height based on screen
    final screenHeight = MediaQuery.of(context).size.height;
    final headerHeight = screenHeight < 600 ? 100.0 : (screenHeight < 700 ? 105.0 : 110.0);

    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(headerHeight),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFF347928),
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(10),
              bottomRight: Radius.circular(10),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: screenHeight < 600 ? 8.0 : 12.0,
                    horizontal: 16.0,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Color(0xFFFCCD2A)),
                        onPressed: () => Navigator.pop(context),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Expense Report',
                          style: TextStyle(
                            fontSize: screenHeight < 600 ? 16 : 18,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFCCD2A),
                            fontFamily: 'Roboto',
                            shadows: const [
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
                    ],
                  ),
                ),
              ),
              TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(
                    child: Text(
                      'Monthly',
                      style: TextStyle(fontFamily: 'Roboto'),
                    ),
                  ),
                  Tab(
                    child: Text(
                      'Yearly',
                      style: TextStyle(fontFamily: 'Roboto'),
                    ),
                  ),
                ],
                labelColor: Colors.white,
                unselectedLabelColor: Color(0xFFFCCD2A),
                indicator: BoxDecoration(
                  color: Color(0xFF24531A),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
                ),
              ),
            ],
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Monthly Summary
                  SingleChildScrollView(
                    child: Column(
                      children: [
                        // Batch Overview Section
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFF347928), width: 1),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Batch Overview for ${DateFormat('MMMM yyyy').format(DateTime(selectedYear ?? DateTime.now().year, selectedMonth ?? DateTime.now().month))}',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF347928),
                                        border: Border.all(color: const Color(0xFFFCCD2A), width: 2),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: IconButton(
                                        icon: const Icon(Icons.filter_alt, size: 22, color: Color(0xFFFCCD2A)),
                                        tooltip: 'Filter Month/Year',
                                        padding: const EdgeInsets.all(8),
                                        constraints: const BoxConstraints(),
                                        onPressed: () => _showFilterSheet(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              // Responsive Batch Overview Grid
                              buildBatchOverview(context),
                            ],
                          ),
                        ),
                        // Original Monthly Summary
                        buildSummary(
                          title: 'Monthly',
                          expenses: filteredByMonthYear,
                          total: monthlyTotal,
                          cats: monthlyCats,
                        ),
                      ],
                    ),
                  ),
                  // Yearly Summary
                  SingleChildScrollView(
                    child: Column(
                      children: [
                        // Batch Overview Section (repeated for yearly tab)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFF347928), width: 1),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Batch Overview for $selectedYear',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF347928),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF347928),
                                        border: Border.all(color: const Color(0xFFFCCD2A), width: 2),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: IconButton(
                                        icon: const Icon(Icons.filter_alt, size: 22, color: Color(0xFFFCCD2A)),
                                        tooltip: 'Filter Year',
                                        padding: const EdgeInsets.all(8),
                                        constraints: const BoxConstraints(),
                                        onPressed: () => _showFilterSheet(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              // Responsive Batch Overview Grid (yearly)
                              if (selectedYear != null)
                                buildYearlyBatchOverview(context, selectedYear!),
                            ],
                          ),
                        ),
                        // Original Yearly Summary
                        buildSummary(
                          title: 'Yearly',
                          expenses: filteredByYear,
                          total: yearlyTotal,
                          cats: yearlyCats,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Responsive Batch Overview Grid
  Widget buildBatchOverview(BuildContext context) {
    final batches = batchExpenses.keys.toList();
    if (batches.isEmpty) {
      return const SizedBox.shrink();
    }
    final screenWidth = MediaQuery.of(context).size.width;
    int crossAxisCount = 2;
    double aspectRatio = 1.8;
    
    if (screenWidth > 900) {
      crossAxisCount = 4;
      aspectRatio = 1.7;
    } else if (screenWidth > 700) {
      crossAxisCount = 3;
      aspectRatio = 1.6;
    } else if (screenWidth > 500) {
      crossAxisCount = 2;
      aspectRatio = 1.65;
    } else if (screenWidth > 380) {
      crossAxisCount = 2;
      aspectRatio = 1.5;
    } else {
      crossAxisCount = 2;
      aspectRatio = 1.4;
    }
    
    final double boxPadding = screenWidth < 400 ? 5 : 8;
    final double boxFont = screenWidth < 380 ? 9 : (screenWidth < 500 ? 10 : 11);
    final double boxTitleFont = screenWidth < 380 ? 11 : (screenWidth < 500 ? 12 : 13);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: aspectRatio,
        ),
        itemCount: batches.length,
        itemBuilder: (context, idx) {
          final batch = batches[idx];
          final stats = batchExpenses[batch] ?? [];
          final totalExp = stats.where((e) => !(e['is_income'] == true || e['exp_cat'].toString().toLowerCase().contains('income'))).fold<double>(0.0, (sum, e) => sum + (e['price'] is num ? (e['price'] as num).toDouble() : double.tryParse(e['price'].toString()) ?? 0.0));
          final totalInc = stats.where((e) => e['is_income'] == true || e['exp_cat'].toString().toLowerCase().contains('income')).fold<double>(0.0, (sum, e) => sum + (e['price'] is num ? (e['price'] as num).toDouble() : double.tryParse(e['price'].toString()) ?? 0.0));
          final net = totalInc - totalExp;
          final roi = totalExp == 0 ? 0 : ((totalInc - totalExp) / totalExp * 100);
          return Container(
            padding: EdgeInsets.all(boxPadding),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF347928), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 2,
                  spreadRadius: 0.5,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(batch, style: TextStyle(fontWeight: FontWeight.bold, fontSize: boxTitleFont, color: const Color(0xFF347928), fontFamily: 'Roboto'), maxLines: 1, overflow: TextOverflow.ellipsis),
                SizedBox(height: screenWidth < 400 ? 2 : 3),
                Text('Income: ₱${totalInc.toStringAsFixed(0)}', style: TextStyle(fontSize: boxFont, color: Colors.green, fontFamily: 'Roboto', height: 1.2)),
                Text('Expense: ₱${totalExp.toStringAsFixed(0)}', style: TextStyle(fontSize: boxFont, color: Colors.red, fontFamily: 'Roboto', height: 1.2)),
                Text('ROI: ${roi.toStringAsFixed(1)}%', style: TextStyle(fontSize: boxFont, color: roi >= 0 ? Colors.green : Colors.red, fontFamily: 'Roboto', fontWeight: FontWeight.bold, height: 1.2)),
                SizedBox(height: screenWidth < 400 ? 3 : 4),
                Container(
                  height: 1.5,
                  width: double.infinity,
                  color: const Color(0xFF347928),
                ),
                SizedBox(height: screenWidth < 400 ? 3 : 4),
                Text('Net: ₱${net.toStringAsFixed(0)}', style: TextStyle(fontSize: boxFont + 2, color: net >= 0 ? Colors.green : Colors.red, fontFamily: 'Roboto', fontWeight: FontWeight.bold, height: 1.2)),
              ],
            ),
          );
        },
      ),
    );
  }

  // Yearly batch overview grouped by month
  Widget buildYearlyBatchOverview(BuildContext context, int year) {
    // Map: month (1-12) -> List of all entries for that month
    Map<int, List<Map<String, dynamic>>> monthEntries = {};
    for (final entry in widget.expenses) {
      final date = DateTime.tryParse(entry['date'] ?? '');
      if (date == null || date.year != year) continue;
      monthEntries.putIfAbsent(date.month, () => []);
      monthEntries[date.month]!.add(entry);
    }
  // final screenWidth = MediaQuery.of(context).size.width;
  // Removed unused variables: boxPadding, boxFont, boxTitleFont, boxHeight

    // Prepare monthly data for chart
    List<Map<String, dynamic>> monthlyData = [];
    for (int m = 1; m <= 12; m++) {
      final entries = monthEntries[m] ?? [];
      double totalIncome = 0;
      double totalExpense = 0;
      for (final e in entries) {
        final price = e['price'] is num ? (e['price'] as num).toDouble() : double.tryParse(e['price'].toString()) ?? 0.0;
        final isIncome = e['is_income'] == true || e['exp_cat']?.toString().toLowerCase().contains('income') == true;
        if (isIncome) {
          totalIncome += price;
        } else {
          totalExpense += price;
        }
      }
      // Include all months, even with 0 values, for complete year view
      monthlyData.add({
        'month': m,
        'period': DateFormat('MMM').format(DateTime(year, m)),
        'income': totalIncome,
        'expense': totalExpense,
      });
    }
    // Show only the top 10 table (already built above) and the chart
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildTop10MonthRankingTable(year),
        const SizedBox(height: 16),
        // Chart for monthly income/expense
        _buildChart(
          title: 'Monthly Income & Expenses',
          data: monthlyData,
          color: const Color(0xFF347928),
          showTable: false,
          periodKey: 'period',
          valueKey: 'income', // Not used, both lines shown
        ),
      ],
    );
  }
}
