import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';
import '../widgets/period_filter.dart';
import '../models/harvest_sales_data.dart';

// API Service
class HarvestSalesApi {
  static const String baseUrl = 'https://harvesttogo.is-great.org/back';

  static Future<List<HarvestSalesData>> getHarvestSalesStats({
    String? period,
    int? year,
    int? month,
    int? week,
    String? fruit,
    String? barangay,
  }) async {
    try {
      String url = '$baseUrl/get/get_harvest_sales.php?';

      // Add period parameters - only add year for yearly, year+month for monthly, all for weekly
      if (year != null) url += '&year=$year';
      if (period == 'monthly' && month != null) url += '&month=$month';
      if (period == 'weekly' && month != null && week != null) {
        url += '&month=$month&week=$week';
      }
      if (fruit != null && fruit != 'all') url += '&fruit_type=$fruit';
      if (barangay != null && barangay != 'all' && barangay != 'All')
        url += '&barangay=$barangay';

      // Make the request
      final response = await http.get(
        Uri.parse(url),
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch data: ${response.statusCode}');
      }

      final jsonData = json.decode(response.body);
      if (!jsonData['success']) {
        throw Exception('API Error: ${jsonData['message']}');
      }

      return (jsonData['data'] as List).map((item) {
        return HarvestSalesData(
          barangay: item['barangay'] ?? '',
          totalHarvest: double.parse(item['total_harvest']?.toString() ?? '0'),
          soldWeight: double.parse(item['sold_weight']?.toString() ?? '0'),
          remainingWeight: double.parse(
            item['unpurchased_weight']?.toString() ?? '0',
          ),
          soldPercentage: double.parse(
            item['sold_percentage']?.toString() ?? '0',
          ),
          batchCount: 0, // This field is not used in the table display
          fruitTypes: item['fruit_types']?.toString() ?? 'Unknown',
        );
      }).toList();
    } catch (e) {
      print('Error fetching harvest sales stats: $e');
      return [];
    }
  }
}

// SectionHeader: reusable header for each section
class SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const SectionHeader({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Green edge extending to near right corner
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: Container(
            width: 32,
            decoration: const BoxDecoration(
              color: Color(0xFF347928),
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(10),
                bottomRight: Radius.circular(10),
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
          decoration: BoxDecoration(
            border: const Border(
              left: BorderSide(color: Color(0xFF347928), width: 4),
              top: BorderSide(color: Color(0xFF347928), width: 1.5),
              bottom: BorderSide(color: Color(0xFF347928), width: 1.5),
            ),
            color: Colors.white,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(10),
              topRight: Radius.circular(10),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: Color(0xFF347928), size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF347928),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Sold vs Unpurchased Section Widget
class BarangaySoldVsUnpurchased extends StatefulWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;
  final String? barangay;

  const BarangaySoldVsUnpurchased({
    super.key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
    this.barangay,
  });

  @override
  State<BarangaySoldVsUnpurchased> createState() =>
      _BarangaySoldVsUnpurchasedState();
}

class _BarangaySoldVsUnpurchasedState extends State<BarangaySoldVsUnpurchased> {
  bool _isLoading = false; // Set to false since we load data in background
  String? _error;
  List<HarvestSalesData> _salesData = [];
  String _selectedMetric = 'sold'; // 'sold', 'unpurchased', 'percentage'

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  @override
  void didUpdateWidget(BarangaySoldVsUnpurchased oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedPeriod != widget.selectedPeriod ||
        oldWidget.selectedYear != widget.selectedYear ||
        oldWidget.selectedMonth != widget.selectedMonth ||
        oldWidget.selectedWeek != widget.selectedWeek ||
        oldWidget.selectedFruit != widget.selectedFruit ||
        oldWidget.barangay != widget.barangay) {
      _fetchData();
    }
  }

  Future<void> _fetchData() async {
    // Don't set loading state to avoid full page refresh
    // setState(() {
    //   _isLoading = true;
    //   _error = null;
    //   _salesData = []; // Clear existing data
    // });

    try {
      // Fetch harvest sales data from batch_tb (harvest data)
      final response = await http.get(
        Uri.parse(
          'https://harvesttogo.is-great.org/back/get/get_harvest_sales.php',
        ).replace(
          queryParameters: {
            'year': widget.selectedYear,
            if (widget.selectedMonth.isNotEmpty) 'month': widget.selectedMonth,
            if (widget.selectedWeek.isNotEmpty) 'week': widget.selectedWeek,
            if (widget.selectedFruit != 'all') 'fruit_id': widget.selectedFruit,
            if (widget.barangay != null && widget.barangay != 'All')
              'barangay': widget.barangay,
          },
        ),
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch batch data');
      }

      final responseData = json.decode(response.body);

      if (!responseData['success']) {
        throw Exception(
          responseData['message'] ?? 'Failed to fetch harvest sales data',
        );
      }

      // Process the data from get_harvest_sales.php
      final List<dynamic> salesList = responseData['data'] ?? [];

      // Convert to HarvestSalesData objects
      // Note: Backend already filters by barangay, no need to filter again here
      setState(() {
        _salesData =
            salesList
                .map(
                  (item) => HarvestSalesData(
                    barangay: item['barangay'] as String,
                    totalHarvest:
                        double.tryParse(
                          item['total_harvest']?.toString() ?? '0',
                        ) ??
                        0.0,
                    soldWeight:
                        double.tryParse(
                          item['sold_weight']?.toString() ?? '0',
                        ) ??
                        0.0,
                    remainingWeight:
                        double.tryParse(
                          item['unpurchased_weight']?.toString() ?? '0',
                        ) ??
                        0.0,
                    soldPercentage:
                        double.tryParse(
                          item['sold_percentage']?.toString() ?? '0',
                        ) ??
                        0.0,
                    batchCount:
                        int.tryParse(item['batch_count']?.toString() ?? '0') ??
                        0,
                  ),
                )
                .where((stat) => stat.totalHarvest > 0)
                .toList();
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to fetch data: $e';
      });
      print('Error fetching sales data: $e');
    }
  }

  String _getMetricLabel() {
    switch (_selectedMetric) {
      case 'sold':
        return 'Sold Weight (kg)';
      case 'unpurchased':
        return 'Remaining Weight (kg)';
      case 'percentage':
        return 'Sold Percentage (%)';
      default:
        return '';
    }
  }

  String _formatValue(double value, bool isPercentage) {
    return '${value.toStringAsFixed(2)}${isPercentage ? '%' : ' kg'}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(child: Text(_error!));
    }

    // Sort data by the selected metric in descending order
    final sortedData = List.from(_salesData);
    sortedData.sort((a, b) {
      final aValue =
          _selectedMetric == 'sold'
              ? (a as dynamic).soldWeight as double
              : _selectedMetric == 'unpurchased'
              ? (a as dynamic).remainingWeight as double
              : (a as dynamic).soldPercentage as double;
      final bValue =
          _selectedMetric == 'sold'
              ? (b as dynamic).soldWeight as double
              : _selectedMetric == 'unpurchased'
              ? (b as dynamic).remainingWeight as double
              : (b as dynamic).soldPercentage as double;
      return bValue.compareTo(aValue); // Descending order
    });

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Sold'),
              selected: _selectedMetric == 'sold',
              onSelected: (selected) {
                if (selected) setState(() => _selectedMetric = 'sold');
              },
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Unpurchased'),
              selected: _selectedMetric == 'unpurchased',
              onSelected: (selected) {
                if (selected) setState(() => _selectedMetric = 'unpurchased');
              },
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Sold %'),
              selected: _selectedMetric == 'percentage',
              onSelected: (selected) {
                if (selected) setState(() => _selectedMetric = 'percentage');
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Metric selector
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Sold'),
              selected: _selectedMetric == 'sold',
              onSelected: (bool selected) {
                if (selected) setState(() => _selectedMetric = 'sold');
              },
              selectedColor: Colors.green[100],
              labelStyle: TextStyle(
                color:
                    _selectedMetric == 'sold'
                        ? Colors.green[900]
                        : Colors.black87,
              ),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Unpurchased'),
              selected: _selectedMetric == 'unpurchased',
              onSelected: (bool selected) {
                if (selected) setState(() => _selectedMetric = 'unpurchased');
              },
              selectedColor: Colors.orange[100],
              labelStyle: TextStyle(
                color:
                    _selectedMetric == 'unpurchased'
                        ? Colors.orange[900]
                        : Colors.black87,
              ),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Percentage'),
              selected: _selectedMetric == 'percentage',
              onSelected: (bool selected) {
                if (selected) setState(() => _selectedMetric = 'percentage');
              },
              selectedColor: Colors.blue[100],
              labelStyle: TextStyle(
                color:
                    _selectedMetric == 'percentage'
                        ? Colors.blue[900]
                        : Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Data Table
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: MaterialStateProperty.all(Colors.green[50]),
              dataRowHeight: 56,
              columns: [
                const DataColumn(
                  label: Text(
                    'Rank',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  numeric: true,
                ),
                const DataColumn(
                  label: Text(
                    'Barangay',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    _getMetricLabel(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  numeric: true,
                ),
                const DataColumn(
                  label: Text(
                    'Total Harvest (kg)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  numeric: true,
                ),
                const DataColumn(
                  label: Text(
                    'Batches',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  numeric: true,
                ),
              ],
              rows:
                  sortedData.asMap().entries.map((entry) {
                    final index = entry.key;
                    final data = entry.value;
                    final metricValue =
                        _selectedMetric == 'sold'
                            ? data.soldWeight
                            : _selectedMetric == 'unpurchased'
                            ? data.remainingWeight
                            : data.soldPercentage;

                    return DataRow(
                      color: MaterialStateProperty.resolveWith((states) {
                        if (index % 2 == 0) return Colors.grey[50];
                        return null;
                      }),
                      cells: [
                        DataCell(
                          Text(
                            '#${index + 1}',
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                        DataCell(Text(data.barangay)),
                        DataCell(
                          Text(
                            _formatValue(
                              metricValue,
                              _selectedMetric == 'percentage',
                            ),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color:
                                  _selectedMetric == 'sold'
                                      ? Colors.green[700]
                                      : _selectedMetric == 'unpurchased'
                                      ? Colors.orange[700]
                                      : Colors.blue[700],
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            data.totalHarvest.toStringAsFixed(2),
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                        DataCell(
                          Text(
                            data.batchCount.toString(),
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}

// Main Harvest Rankings Section
class HarvestRankingsSection extends StatelessWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;

  const HarvestRankingsSection({
    super.key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
  });
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          width: MediaQuery.of(context).size.width,
          color: Colors.grey[100],
          child: _HarvestRankingsSectionStateful(
            initialPeriod: selectedPeriod,
            initialFruit: selectedFruit,
            initialYear: selectedYear,
            initialMonth: selectedMonth,
            initialWeek: selectedWeek,
          ),
        );
      },
    );
  }
}
// ...existing code...

class _HarvestRankingsSectionStateful extends StatefulWidget {
  final String initialPeriod;
  final String initialFruit;
  final String initialYear;
  final String initialMonth;
  final String initialWeek;

  const _HarvestRankingsSectionStateful({
    required this.initialPeriod,
    required this.initialFruit,
    required this.initialYear,
    required this.initialMonth,
    required this.initialWeek,
  });

  @override
  State<_HarvestRankingsSectionStateful> createState() =>
      _HarvestRankingsSectionStatefulState();
}

class _HarvestRankingsSectionStatefulState
    extends State<_HarvestRankingsSectionStateful> {
  // Independent filter state for each section
  String barangayHarvestPeriod = 'monthly';
  String barangayHarvestFruit = 'all';
  String barangayHarvestYear = '';
  String barangayHarvestMonth = '';
  String barangayHarvestWeek = '';
  String barangayHarvestBarangay = 'All';

  String barangaySalesPeriod = 'monthly';
  String barangaySalesFruit = 'all';
  String barangaySalesYear = '';
  String barangaySalesMonth = '';
  String barangaySalesWeek = '';
  String barangaySalesBarangay = 'All';

  String farmerHarvestPeriod = 'monthly';
  String farmerHarvestFruit = 'all';
  String farmerHarvestYear = '';
  String farmerHarvestMonth = '';
  String farmerHarvestWeek = '';
  String farmerHarvestBarangay = 'All';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final currentYear = now.year.toString();
    final currentMonth = now.month.toString().padLeft(2, '0');
    final currentWeek = '1';

    barangayHarvestPeriod =
        widget.initialPeriod.isNotEmpty ? widget.initialPeriod : 'monthly';
    barangayHarvestFruit =
        widget.initialFruit.isNotEmpty ? widget.initialFruit : 'all';
    barangayHarvestYear =
        widget.initialYear.isNotEmpty ? widget.initialYear : currentYear;
    barangayHarvestMonth =
        widget.initialMonth.isNotEmpty ? widget.initialMonth : currentMonth;
    barangayHarvestWeek =
        widget.initialWeek.isNotEmpty ? widget.initialWeek : currentWeek;

    barangaySalesPeriod =
        widget.initialPeriod.isNotEmpty ? widget.initialPeriod : 'monthly';
    barangaySalesFruit =
        widget.initialFruit.isNotEmpty ? widget.initialFruit : 'all';
    barangaySalesYear =
        widget.initialYear.isNotEmpty ? widget.initialYear : currentYear;
    barangaySalesMonth =
        widget.initialMonth.isNotEmpty ? widget.initialMonth : currentMonth;
    barangaySalesWeek =
        widget.initialWeek.isNotEmpty ? widget.initialWeek : currentWeek;

    farmerHarvestPeriod =
        widget.initialPeriod.isNotEmpty ? widget.initialPeriod : 'monthly';
    farmerHarvestFruit =
        widget.initialFruit.isNotEmpty ? widget.initialFruit : 'all';
    farmerHarvestYear =
        widget.initialYear.isNotEmpty ? widget.initialYear : currentYear;
    farmerHarvestMonth =
        widget.initialMonth.isNotEmpty ? widget.initialMonth : currentMonth;
    farmerHarvestWeek =
        widget.initialWeek.isNotEmpty ? widget.initialWeek : currentWeek;
  }

  void _onBarangayHarvestFilterChanged(
    String period,
    String year,
    String month,
    String week,
    String source,
    String fruitType,
    String barangay,
  ) {
    setState(() {
      barangayHarvestPeriod = period;
      barangayHarvestYear = year;
      barangayHarvestMonth = month;
      barangayHarvestWeek = week;
      barangayHarvestFruit = fruitType;
      barangayHarvestBarangay = barangay;
    });
  }

  void _onBarangaySalesFilterChanged(
    String period,
    String year,
    String month,
    String week,
    String source,
    String fruitType,
    String barangay,
  ) {
    setState(() {
      barangaySalesPeriod = period;
      barangaySalesYear = year;
      barangaySalesMonth = month;
      barangaySalesWeek = week;
      barangaySalesFruit = fruitType;
      barangaySalesBarangay = barangay;
    });
  }

  void _onFarmerHarvestFilterChanged(
    String period,
    String year,
    String month,
    String week,
    String source,
    String fruitType,
    String barangay,
  ) {
    setState(() {
      farmerHarvestPeriod = period;
      farmerHarvestYear = year;
      farmerHarvestMonth = month;
      farmerHarvestWeek = week;
      farmerHarvestFruit = fruitType;
      farmerHarvestBarangay = barangay;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Barangay Harvest Rankings
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Color(0xFF347928), width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SectionHeader(
                    title: 'Barangay Harvest Rankings',
                    icon: Icons.bar_chart,
                  ),
                  PeriodFilter(
                    onFilterChanged: _onBarangayHarvestFilterChanged,
                    initialPeriod: barangayHarvestPeriod,
                    initialFruitType: barangayHarvestFruit,
                    initialYear: barangayHarvestYear,
                    initialMonth: barangayHarvestMonth,
                    initialWeek: barangayHarvestWeek,
                    source: 'harvest',
                  ),
                  BarangayHarvestLineChart(
                    selectedPeriod: barangayHarvestPeriod,
                    selectedFruit: barangayHarvestFruit,
                    selectedYear: barangayHarvestYear,
                    selectedMonth: barangayHarvestMonth,
                    selectedWeek: barangayHarvestWeek,
                    selectedBarangay: barangayHarvestBarangay,
                  ),
                  BarangayHarvestRankings(
                    selectedPeriod: barangayHarvestPeriod,
                    selectedFruit: barangayHarvestFruit,
                    selectedYear: barangayHarvestYear,
                    selectedMonth: barangayHarvestMonth,
                    selectedWeek: barangayHarvestWeek,
                    selectedBarangay: barangayHarvestBarangay,
                  ),
                ],
              ),
            ),
          ),
          // Barangay Sales and Non-Purchases
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Color(0xFF347928), width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SectionHeader(
                    title: 'Barangay Sales and Non-Purchases',
                    icon: Icons.stacked_line_chart,
                  ),
                  PeriodFilter(
                    onFilterChanged: _onBarangaySalesFilterChanged,
                    initialPeriod: barangaySalesPeriod,
                    initialYear: barangaySalesYear,
                    initialMonth: barangaySalesMonth,
                    initialWeek: barangaySalesWeek,
                    source: 'sales',
                  ),
                  BarangaySalesLineChart(
                    selectedPeriod: barangaySalesPeriod,
                    selectedFruit: barangaySalesFruit,
                    selectedYear: barangaySalesYear,
                    selectedMonth: barangaySalesMonth,
                    selectedWeek: barangaySalesWeek,
                  ),
                  BarangaySoldUnpurchasedTable(
                    selectedPeriod: barangaySalesPeriod,
                    selectedFruit: barangaySalesFruit,
                    selectedYear: barangaySalesYear,
                    selectedMonth: barangaySalesMonth,
                    selectedWeek: barangaySalesWeek,
                    selectedBarangay:
                        barangaySalesBarangay == 'All'
                            ? null
                            : barangaySalesBarangay,
                  ),
                ],
              ),
            ),
          ),
          // Farmer Harvest Rankings
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Color(0xFF347928), width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SectionHeader(
                    title: 'Farmer Harvest Rankings',
                    icon: Icons.agriculture,
                  ),
                  PeriodFilter(
                    onFilterChanged: _onFarmerHarvestFilterChanged,
                    initialPeriod: farmerHarvestPeriod,
                    initialYear: farmerHarvestYear,
                    initialMonth: farmerHarvestMonth,
                    initialWeek: farmerHarvestWeek,
                    source: 'farmer',
                  ),
                  FarmerHarvestLineChart(
                    selectedPeriod: farmerHarvestPeriod,
                    selectedFruit: farmerHarvestFruit,
                    selectedYear: farmerHarvestYear,
                    selectedMonth: farmerHarvestMonth,
                    selectedWeek: farmerHarvestWeek,
                    selectedBarangay: farmerHarvestBarangay,
                  ),
                  FarmerHarvestRankings(
                    selectedPeriod: farmerHarvestPeriod,
                    selectedFruit: farmerHarvestFruit,
                    selectedYear: farmerHarvestYear,
                    selectedMonth: farmerHarvestMonth,
                    selectedWeek: farmerHarvestWeek,
                    selectedBarangay: farmerHarvestBarangay,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Removed duplicate and misplaced widget code after build method
}

class BarangayHarvestRankings extends StatefulWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;
  final String selectedBarangay;

  const BarangayHarvestRankings({
    super.key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
    required this.selectedBarangay,
  });

  @override
  State<BarangayHarvestRankings> createState() =>
      _BarangayHarvestRankingsState();
}

class BarangayRankingData {
  final String barangay;
  final double totalHarvest;
  final String fruitType;
  final int rank;
  final int activeFarmers;

  BarangayRankingData({
    required this.barangay,
    required this.totalHarvest,
    required this.fruitType,
    required this.rank,
    this.activeFarmers = 0,
  });

  factory BarangayRankingData.fromJson(Map<String, dynamic> json, int rank) {
    return BarangayRankingData(
      barangay: json['barangay'] ?? '',
      totalHarvest:
          double.tryParse(json['total_weight']?.toString() ?? '0') ?? 0.0,
      fruitType: json['fruit_name'] ?? 'All',
      rank: rank,
      activeFarmers: 0,
    );
  }
}

class _BarangayHarvestRankingsState extends State<BarangayHarvestRankings> {
  List<BarangayRankingData> rankings = [];
  final TextEditingController searchController = TextEditingController();
  bool isLoading = false;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    fetchRankings();
  }

  @override
  void didUpdateWidget(BarangayHarvestRankings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedPeriod != widget.selectedPeriod ||
        oldWidget.selectedFruit != widget.selectedFruit ||
        oldWidget.selectedYear != widget.selectedYear ||
        oldWidget.selectedMonth != widget.selectedMonth ||
        oldWidget.selectedWeek != widget.selectedWeek ||
        oldWidget.selectedBarangay != widget.selectedBarangay) {
      fetchRankings();
    }
  }

  Future<void> fetchRankings() async {
    // Don't set loading state to avoid full page refresh
    // setState(() {
    //   isLoading = true;
    // });
    try {
      // Map period to query params
      String year = widget.selectedYear;
      String month = widget.selectedMonth;
      String week = widget.selectedWeek;
      String period = widget.selectedPeriod;
      String url =
          'https://harvesttogo.is-great.org/back/get/get_userharvest_enhanced.php?action=barangay';
      if (period == 'yearly') {
        url += '&year=$year';
      } else if (period == 'monthly') {
        url += '&year=$year&month=$month';
      } else if (period == 'weekly') {
        url += '&year=$year&month=$month&week=$week';
      }
      // DON'T filter by fruit at SQL level - we'll filter on frontend to handle mixed fruits
      final response = await http.get(Uri.parse(url));
      // print('BarangayHarvestRankings response: ${response.body}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // print('BarangayHarvestRankings parsed data: ${data.toString()}');
        if (data['success'] == true && data['data'] is List) {
          // Combine entries for same barangay and track fruit types + farmer count
          Map<String, BarangayRankingData> combined = {};
          Map<String, Set<String>> barangayFruits =
              {}; // Track unique fruits per barangay
          Map<String, Set<int>> barangayFarmers =
              {}; // Track unique farmers per barangay

          for (var item in data['data']) {
            String barangay = item['barangay']?.toString() ?? '';
            double totalHarvest =
                double.tryParse(item['total_weight']?.toString() ?? '0') ?? 0.0;
            String fruitType = item['fruit_name']?.toString() ?? 'Unknown';
            int userId = int.tryParse(item['user_id']?.toString() ?? '0') ?? 0;
            if (barangay.isEmpty) continue;

            // Track unique fruit types for this barangay
            if (!barangayFruits.containsKey(barangay)) {
              barangayFruits[barangay] = <String>{};
            }
            barangayFruits[barangay]!.add(fruitType);

            // Track unique farmers for this barangay
            if (!barangayFarmers.containsKey(barangay)) {
              barangayFarmers[barangay] = <int>{};
            }
            if (userId > 0) {
              barangayFarmers[barangay]!.add(userId);
            }

            // Create comma-separated fruit list
            List<String> displayFruits =
                barangayFruits[barangay]!.toList()..sort();
            String fruitDisplay = displayFruits.join(', ');

            if (combined.containsKey(barangay)) {
              combined[barangay] = BarangayRankingData(
                barangay: barangay,
                totalHarvest: combined[barangay]!.totalHarvest + totalHarvest,
                fruitType: fruitDisplay,
                rank: 0,
                activeFarmers: barangayFarmers[barangay]!.length,
              );
            } else {
              combined[barangay] = BarangayRankingData(
                barangay: barangay,
                totalHarvest: totalHarvest,
                fruitType: fruitDisplay,
                rank: 0,
                activeFarmers: barangayFarmers[barangay]!.length,
              );
            }
          }
          // Filter by barangay if selected
          List<BarangayRankingData> filteredList = combined.values.toList();
          if (widget.selectedBarangay != 'All' &&
              widget.selectedBarangay.isNotEmpty) {
            filteredList =
                filteredList
                    .where((item) => item.barangay == widget.selectedBarangay)
                    .toList();
          }

          // Filter by fruit type if selected (check if fruit appears in the fruitType string)
          if (widget.selectedFruit != 'all' &&
              widget.selectedFruit.isNotEmpty) {
            String searchFruit =
                widget.selectedFruit.toLowerCase() == 'banana'
                    ? 'Banana'
                    : 'Papaya';
            filteredList =
                filteredList
                    .where((item) => item.fruitType.contains(searchFruit))
                    .toList();
          }

          // Sort and assign ranks
          filteredList.sort((a, b) => b.totalHarvest.compareTo(a.totalHarvest));
          for (int i = 0; i < filteredList.length; i++) {
            filteredList[i] = BarangayRankingData(
              barangay: filteredList[i].barangay,
              totalHarvest: filteredList[i].totalHarvest,
              fruitType: filteredList[i].fruitType,
              rank: i + 1,
              activeFarmers: filteredList[i].activeFarmers,
            );
          }
          if (mounted) {
            setState(() {
              rankings = filteredList;
            });
          }
        }
      }
    } catch (e) {
      // print('Error fetching barangay rankings: $e');
    } finally {
      // Don't update loading state to avoid full page refresh
      // if (mounted) {
      //   setState(() {
      //     isLoading = false;
      //   });
      // }
    }
  }

  Future<List<Map<String, dynamic>>> _fetchActiveFarmersWithHarvest(
    String barangay,
  ) async {
    try {
      // Fetch farmers with their harvest amounts for the selected period
      String url =
          'https://harvesttogo.is-great.org/back/get/get_userharvest_enhanced.php?action=farmer';
      if (widget.selectedPeriod == 'yearly') {
        url += '&year=${widget.selectedYear}';
      } else if (widget.selectedPeriod == 'monthly') {
        url += '&year=${widget.selectedYear}&month=${widget.selectedMonth}';
      } else if (widget.selectedPeriod == 'weekly') {
        url +=
            '&year=${widget.selectedYear}&month=${widget.selectedMonth}&week=${widget.selectedWeek}';
      }

      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] is List) {
          // Filter for this barangay and combine harvests by farmer
          Map<String, double> farmerHarvests = {};
          for (var item in data['data']) {
            if (item['barangay']?.toString() == barangay) {
              String farmerName = item['user_name']?.toString() ?? '';
              double harvest =
                  double.tryParse(item['total_weight']?.toString() ?? '0') ??
                  0.0;
              if (farmerName.isNotEmpty) {
                farmerHarvests[farmerName] =
                    (farmerHarvests[farmerName] ?? 0) + harvest;
              }
            }
          }

          // Convert to list and sort by harvest amount (descending)
          List<Map<String, dynamic>> farmers =
              farmerHarvests.entries
                  .map((e) => {'name': e.key, 'harvest': e.value})
                  .toList();
          farmers.sort(
            (a, b) =>
                (b['harvest'] as double).compareTo(a['harvest'] as double),
          );

          return farmers;
        }
      }
    } catch (e) {
      debugPrint('Error fetching active farmers: $e');
    }
    return [];
  }

  void _showActiveFarmersModal(String barangay) async {
    final farmers = await _fetchActiveFarmersWithHarvest(barangay);
    if (!context.mounted) return;

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            title: Row(
              children: [
                const Icon(Icons.people, color: Color(0xFF347928)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Active Farmers in $barangay',
                    style: const TextStyle(
                      color: Color(0xFF347928),
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 300,
              child:
                  farmers.isEmpty
                      ? const Center(
                        child: Text(
                          'No active farmers found.',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      )
                      : Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF347928),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: const [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'Farmer Name',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Text(
                                    'Harvest (kg)',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                    textAlign: TextAlign.right,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: ListView.builder(
                              shrinkWrap: true,
                              itemCount: farmers.length,
                              itemBuilder: (context, index) {
                                final farmer = farmers[index];
                                return Card(
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: ListTile(
                                    dense: true,
                                    leading: CircleAvatar(
                                      backgroundColor: const Color(0xFF347928),
                                      child: Text(
                                        '${index + 1}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      farmer['name'],
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    trailing: Text(
                                      '${farmer['harvest'].toStringAsFixed(2)} kg',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const Divider(),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total Farmers:',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  '${farmers.length}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF347928),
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
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFF347928),
                  foregroundColor: const Color(0xFFFFEB3B),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: const BorderSide(color: Color(0xFFFFEB3B), width: 2),
                  ),
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredRankings =
        rankings
            .where(
              (ranking) => ranking.barangay.toLowerCase().contains(
                searchQuery.toLowerCase(),
              ),
            )
            .toList();
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;
    final headingFontSize = isSmallScreen ? 10.0 : 13.0;
    final dataFontSize = isSmallScreen ? 9.0 : 12.0;
    final columnSpacing = isSmallScreen ? 8.0 : 16.0;
    return DataTable(
      headingRowColor: MaterialStateProperty.all(const Color(0xFF347928)),
      dataRowColor: MaterialStateProperty.all(Colors.white),
      headingTextStyle: TextStyle(
        color: Color(0xFFFFEB3B),
        fontWeight: FontWeight.bold,
        fontSize: headingFontSize,
      ),
      dataTextStyle: TextStyle(color: Colors.black, fontSize: dataFontSize),
      columnSpacing: columnSpacing,
      columns: const [
        DataColumn(label: Text('Rank')),
        DataColumn(label: Text('Barangay')),
        DataColumn(label: Text('Total Harvest')),
        DataColumn(label: Text('Fruit')),
        DataColumn(label: Text('Active')),
      ],
      rows:
          filteredRankings.map((data) {
            return DataRow(
              cells: [
                DataCell(
                  Text(
                    '#${data.rank}',
                    style: TextStyle(fontSize: dataFontSize),
                  ),
                ),
                DataCell(
                  Text(data.barangay, style: TextStyle(fontSize: dataFontSize)),
                ),
                DataCell(
                  Text(
                    '${data.totalHarvest.toStringAsFixed(2)} kg',
                    style: TextStyle(fontSize: dataFontSize),
                  ),
                ),
                DataCell(
                  Text(
                    data.fruitType,
                    style: TextStyle(fontSize: dataFontSize),
                  ),
                ),
                DataCell(
                  GestureDetector(
                    onTap: () => _showActiveFarmersModal(data.barangay),
                    child: Text(
                      '${data.activeFarmers}',
                      style: TextStyle(
                        color: const Color(0xFF347928),
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.bold,
                        fontSize: dataFontSize,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }).toList(),
    );
  }
}

class FarmerHarvestRankings extends StatefulWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;
  final String selectedBarangay;

  const FarmerHarvestRankings({
    super.key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
    required this.selectedBarangay,
  });

  @override
  State<FarmerHarvestRankings> createState() => _FarmerHarvestRankingsState();
}

class FarmerRankingData {
  final String farmerName;
  final String barangay;
  final double totalHarvest;
  final List<String> fruitTypes; // Changed from String to List<String>
  final int rank;

  FarmerRankingData({
    required this.farmerName,
    required this.barangay,
    required this.totalHarvest,
    required this.fruitTypes,
    required this.rank,
  });

  factory FarmerRankingData.fromJson(Map<String, dynamic> json, int rank) {
    return FarmerRankingData(
      farmerName: json['user_name'] ?? '',
      barangay: json['barangay'] ?? '',
      totalHarvest:
          double.tryParse(json['total_weight']?.toString() ?? '0') ?? 0.0,
      fruitTypes: [json['fruit_name'] ?? 'Unknown'],
      rank: rank,
    );
  }
}

class _FarmerHarvestRankingsState extends State<FarmerHarvestRankings> {
  List<FarmerRankingData> rankings = [];
  final TextEditingController searchController = TextEditingController();
  bool isLoading = false;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    fetchRankings();
  }

  @override
  void didUpdateWidget(FarmerHarvestRankings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedPeriod != widget.selectedPeriod ||
        oldWidget.selectedFruit != widget.selectedFruit ||
        oldWidget.selectedYear != widget.selectedYear ||
        oldWidget.selectedMonth != widget.selectedMonth ||
        oldWidget.selectedWeek != widget.selectedWeek ||
        oldWidget.selectedBarangay != widget.selectedBarangay) {
      fetchRankings();
    }
  }

  Future<void> fetchRankings() async {
    // Don't set loading state to avoid full page refresh
    // setState(() {
    //   isLoading = true;
    // });

    try {
      String year = widget.selectedYear;
      String month = widget.selectedMonth;
      String week = widget.selectedWeek;
      String period = widget.selectedPeriod;
      String url =
          'https://harvesttogo.is-great.org/back/get/get_userharvest_enhanced.php?action=farmer';
      if (period == 'yearly') {
        url += '&year=$year';
      } else if (period == 'monthly') {
        url += '&year=$year&month=$month';
      } else if (period == 'weekly') {
        url += '&year=$year&month=$month&week=$week';
      }
      // DON'T filter by fruit at SQL level - we'll filter on frontend
      final response = await http.get(Uri.parse(url));
      // print('FarmerHarvestRankings response: ${response.body}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // print('FarmerHarvestRankings parsed data: ${data.toString()}');
        if (data['success'] == true && data['data'] is List) {
          // Combine entries for same farmer and collect all fruit types
          Map<String, FarmerRankingData> combined = {};
          for (var item in data['data']) {
            String farmerName = item['user_name'] ?? '';
            String barangay = item['barangay'] ?? '';
            String fruitType = item['fruit_name'] ?? 'Unknown';
            double totalHarvest =
                double.tryParse(item['total_weight']?.toString() ?? '0') ?? 0.0;
            String key = '$farmerName|$barangay';
            if (combined.containsKey(key)) {
              // Farmer exists, add harvest and collect fruit type if not already present
              List<String> existingFruits = List.from(
                combined[key]!.fruitTypes,
              );
              if (!existingFruits.contains(fruitType)) {
                existingFruits.add(fruitType);
              }
              combined[key] = FarmerRankingData(
                farmerName: farmerName,
                barangay: barangay,
                totalHarvest: combined[key]!.totalHarvest + totalHarvest,
                fruitTypes: existingFruits,
                rank: 0,
              );
            } else {
              // New farmer entry
              combined[key] = FarmerRankingData(
                farmerName: farmerName,
                barangay: barangay,
                totalHarvest: totalHarvest,
                fruitTypes: [fruitType],
                rank: 0,
              );
            }
          }
          // Filter by barangay if selected
          List<FarmerRankingData> filteredList = combined.values.toList();
          if (widget.selectedBarangay != 'All' &&
              widget.selectedBarangay.isNotEmpty) {
            filteredList =
                filteredList
                    .where((item) => item.barangay == widget.selectedBarangay)
                    .toList();
          }

          // Filter by fruit type if selected (check if fruit appears in fruitTypes list)
          if (widget.selectedFruit != 'all' &&
              widget.selectedFruit.isNotEmpty) {
            String searchFruit =
                widget.selectedFruit.toLowerCase() == 'banana'
                    ? 'Banana'
                    : 'Papaya';
            filteredList =
                filteredList
                    .where((item) => item.fruitTypes.contains(searchFruit))
                    .toList();
          }

          // Sort and assign ranks
          filteredList.sort((a, b) => b.totalHarvest.compareTo(a.totalHarvest));
          for (int i = 0; i < filteredList.length; i++) {
            filteredList[i] = FarmerRankingData(
              farmerName: filteredList[i].farmerName,
              barangay: filteredList[i].barangay,
              totalHarvest: filteredList[i].totalHarvest,
              fruitTypes: filteredList[i].fruitTypes,
              rank: i + 1,
            );
          }
          if (mounted) {
            setState(() {
              rankings = filteredList;
            });
          }
        }
      }
    } catch (e) {
      // print('Error fetching farmer rankings: $e');
    } finally {
      // Don't update loading state to avoid full page refresh
      // if (mounted) {
      //   setState(() {
      //     isLoading = false;
      //   });
      // }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredRankings =
        rankings
            .where(
              (ranking) =>
                  ranking.farmerName.toLowerCase().contains(
                    searchQuery.toLowerCase(),
                  ) ||
                  ranking.barangay.toLowerCase().contains(
                    searchQuery.toLowerCase(),
                  ),
            )
            .toList();
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;
    final headingFontSize = isSmallScreen ? 10.0 : 13.0;
    final dataFontSize = isSmallScreen ? 9.0 : 12.0;
    final columnSpacing = isSmallScreen ? 8.0 : 16.0;
    return DataTable(
      headingRowColor: MaterialStateProperty.all(const Color(0xFF347928)),
      dataRowColor: MaterialStateProperty.all(Colors.white),
      headingTextStyle: TextStyle(
        color: Color(0xFFFFEB3B),
        fontWeight: FontWeight.bold,
        fontSize: headingFontSize,
      ),
      dataTextStyle: TextStyle(color: Colors.black, fontSize: dataFontSize),
      columnSpacing: columnSpacing,
      columns: const [
        DataColumn(label: Text('Rank')),
        DataColumn(label: Text('Farmer')),
        DataColumn(label: Text('Barangay')),
        DataColumn(label: Text('Harvest')),
        DataColumn(label: Text('Fruit')),
      ],
      rows:
          filteredRankings.map((data) {
            return DataRow(
              cells: [
                DataCell(
                  Text(
                    '#${data.rank}',
                    style: TextStyle(fontSize: dataFontSize),
                  ),
                ),
                DataCell(
                  Text(
                    data.farmerName,
                    style: TextStyle(fontSize: dataFontSize),
                  ),
                ),
                DataCell(
                  Text(data.barangay, style: TextStyle(fontSize: dataFontSize)),
                ),
                DataCell(
                  Text(
                    data.totalHarvest.toStringAsFixed(2),
                    style: TextStyle(fontSize: dataFontSize),
                  ),
                ),
                DataCell(
                  Text(
                    data.fruitTypes.join(', '),
                    style: TextStyle(fontSize: dataFontSize),
                  ),
                ),
              ],
            );
          }).toList(),
    );
  }
}

// Line chart for Barangay Harvest Rankings
class BarangayHarvestLineChart extends StatelessWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;
  final String selectedBarangay;
  const BarangayHarvestLineChart({
    super.key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
    required this.selectedBarangay,
  });

  Future<List<BarangayRankingData>> fetchChartData() async {
    String url =
        'https://harvesttogo.is-great.org/back/get/get_userharvest_enhanced.php?action=barangay';
    if (selectedPeriod == 'yearly') {
      url += '&year=$selectedYear';
    } else if (selectedPeriod == 'monthly') {
      url += '&year=$selectedYear&month=$selectedMonth';
    } else if (selectedPeriod == 'weekly') {
      url += '&year=$selectedYear&month=$selectedMonth&week=$selectedWeek';
    }
    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['success'] == true && data['data'] is List) {
        // Aggregate by barangay first
        Map<String, Map<String, dynamic>> aggregated = {};
        for (var item in data['data']) {
          String barangay = item['barangay'] ?? '';
          String fruitName = item['fruit_name'] ?? 'Unknown';
          double weight =
              double.tryParse(item['total_weight']?.toString() ?? '0') ?? 0.0;

          if (!aggregated.containsKey(barangay)) {
            aggregated[barangay] = {'total': 0.0, 'fruits': <String>{}};
          }
          aggregated[barangay]!['total'] =
              (aggregated[barangay]!['total'] as double) + weight;
          (aggregated[barangay]!['fruits'] as Set<String>).add(fruitName);
        }

        // Convert to list and apply filters
        var results =
            aggregated.entries.map((e) {
              String fruitsStr = (e.value['fruits'] as Set<String>)
                  .toList()
                  .join(', ');
              return {
                'barangay': e.key,
                'total_weight': e.value['total'],
                'fruit_name': fruitsStr,
              };
            }).toList();

        // Filter by barangay
        if (selectedBarangay != 'All' && selectedBarangay.isNotEmpty) {
          results =
              results
                  .where((item) => item['barangay'] == selectedBarangay)
                  .toList();
        }

        // Filter by fruit
        if (selectedFruit != 'all' && selectedFruit.isNotEmpty) {
          String searchFruit =
              selectedFruit.toLowerCase() == 'banana' ? 'Banana' : 'Papaya';
          results =
              results
                  .where(
                    (item) =>
                        (item['fruit_name'] as String).contains(searchFruit),
                  )
                  .toList();
        }

        return results
            .asMap()
            .entries
            .map(
              (entry) => BarangayRankingData.fromJson(
                entry.value as Map<String, dynamic>,
                entry.key + 1,
              ),
            )
            .toList();
      }
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;

    return FutureBuilder<List<BarangayRankingData>>(
      key: ValueKey(
        'barangay_harvest_${selectedPeriod}_${selectedYear}_${selectedMonth}_${selectedWeek}_${selectedFruit}_${selectedBarangay}',
      ),
      future: fetchChartData(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('No chart data available', textAlign: TextAlign.center),
          );
        }

        // Filter out zero values - only show barangays with harvest data
        final allData = snapshot.data!;
        final data = allData.where((item) => item.totalHarvest > 0).toList();

        if (data.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No harvest data recorded yet',
              textAlign: TextAlign.center,
            ),
          );
        }

        // Calculate max from THIS chart's data only (Barangay Harvest)
        final maxValue = data
            .map((e) => e.totalHarvest)
            .reduce((a, b) => a > b ? a : b);

        final chartHeight = isSmallScreen ? 250.0 : 280.0;

        // Calculate nice Y-axis interval (divide max by 5 for ~5 grid lines)
        double yInterval = maxValue > 0 ? (maxValue / 5).ceilToDouble() : 1;
        if (yInterval < 1) yInterval = 1;
        final maxY = (maxValue * 1.2).ceilToDouble();

        return SizedBox(
          height: chartHeight,
          child: Padding(
            padding: const EdgeInsets.only(
              left: 8,
              right: 16,
              top: 8,
              bottom: 16,
            ),
            child: LineChart(
              LineChartData(
                maxY: maxY,
                minY: 0,
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    tooltipBgColor: Colors.white,
                    tooltipBorder: const BorderSide(
                      color: Color(0xFF347928),
                      width: 2,
                    ),
                    tooltipRoundedRadius: 8,
                    tooltipPadding: const EdgeInsets.all(8),
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        return LineTooltipItem(
                          '${data[spot.x.toInt()].barangay}\n${spot.y.toStringAsFixed(1)} kg',
                          const TextStyle(
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yInterval,
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 55,
                      interval: yInterval,
                      getTitlesWidget: (value, meta) {
                        if (value == 0)
                          return Text(
                            '0 kg',
                            style: TextStyle(
                              fontSize: isSmallScreen ? 10 : 11,
                              fontWeight: FontWeight.w500,
                            ),
                          );
                        return Text(
                          '${value.toStringAsFixed(0)} kg',
                          style: TextStyle(fontSize: isSmallScreen ? 10 : 11),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 70,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= data.length)
                          return const SizedBox.shrink();

                        // Show every label if 5 or fewer items, otherwise show every other
                        if (data.length > 5 && idx % 2 != 0) {
                          return const SizedBox.shrink();
                        }

                        return Transform.rotate(
                          angle: -0.5, // Slight rotation for readability
                          child: Container(
                            width: isSmallScreen ? 70 : 90,
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              data[idx].barangay,
                              style: TextStyle(
                                fontSize: isSmallScreen ? 9 : 10,
                              ),
                              textAlign: TextAlign.left,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                borderData: FlBorderData(show: true),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (int i = 0; i < data.length; i++)
                        FlSpot(i.toDouble(), data[i].totalHarvest),
                    ],
                    isCurved: true,
                    color: const Color(0xFF347928),
                    barWidth: 3,
                    dotData: FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0xFF347928).withOpacity(0.1),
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
}

// Line chart for Barangay Sales and Non-Purchases
class BarangaySalesLineChart extends StatelessWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;
  const BarangaySalesLineChart({
    super.key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
  });

  Future<List<Map<String, dynamic>>> fetchChartData() async {
    try {
      // Use get_harvest_sales.php to get actual sold vs unpurchased data
      String url = 'https://harvesttogo.is-great.org/back/get/get_harvest_sales.php?';
      url += 'year=$selectedYear';

      // Only add month/week based on selected period
      if (selectedPeriod == 'monthly' && selectedMonth.isNotEmpty) {
        url += '&month=$selectedMonth';
      } else if (selectedPeriod == 'weekly' &&
          selectedMonth.isNotEmpty &&
          selectedWeek.isNotEmpty) {
        url += '&month=$selectedMonth&week=$selectedWeek';
      }

      if (selectedFruit != 'all') url += '&fruit_id=$selectedFruit';

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['data'] is List) {
          return List<Map<String, dynamic>>.from(data['data']);
        }
      }
    } catch (e) {
      debugPrint('BarangaySalesLineChart Error: $e');
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;

    return FutureBuilder<List<Map<String, dynamic>>>(
      key: ValueKey(
        'barangay_sales_${selectedPeriod}_${selectedYear}_${selectedMonth}_${selectedWeek}_${selectedFruit}',
      ),
      future: fetchChartData(),
      builder: (context, snapshot) {
        // Show loading state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 50),
            child: Center(
              child: CircularProgressIndicator(color: Color(0xFF347928)),
            ),
          );
        }

        // Show error state
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            child: Text(
              'Error: ${snapshot.error}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
          );
        }

        // Show no data state
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No chart data available from server',
              textAlign: TextAlign.center,
            ),
          );
        }

        // Filter out barangays with no sales data
        final allData = snapshot.data!;

        final data =
            allData
                .where(
                  (item) =>
                      ((item['sold_weight'] as num?)?.toDouble() ?? 0.0) > 0 ||
                      ((item['total_harvest'] as num?)?.toDouble() ?? 0.0) > 0,
                )
                .toList();

        if (data.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No sales data recorded for this period',
              textAlign: TextAlign.center,
            ),
          );
        }

        // Calculate max from THIS chart's data only (Barangay Sales - sold_weight)
        final maxSold = data
            .map((e) => (e['sold_weight'] as num?)?.toDouble() ?? 0.0)
            .reduce((a, b) => a > b ? a : b);
        final maxHarvest = data
            .map((e) => (e['total_harvest'] as num?)?.toDouble() ?? 0.0)
            .reduce((a, b) => a > b ? a : b);
        final maxValue = maxSold > maxHarvest ? maxSold : maxHarvest;

        // Ensure we have a valid max value
        final double chartMaxValue = maxValue > 0 ? maxValue : 100.0;
        final chartHeight = isSmallScreen ? 250.0 : 280.0;

        // Calculate nice Y-axis interval (divide by 5 for ~5 grid lines)
        double yInterval =
            chartMaxValue > 0 ? (chartMaxValue / 5).ceilToDouble() : 20;
        if (yInterval < 1) yInterval = 1;

        // Add 20% padding at top so highest point doesn't touch top edge
        final maxY = (chartMaxValue * 1.2).ceilToDouble();

        return SizedBox(
          height: chartHeight,
          child: Padding(
            padding: const EdgeInsets.only(
              left: 8,
              right: 16,
              top: 8,
              bottom: 16,
            ),
            child: LineChart(
              LineChartData(
                maxY: maxY,
                minY: 0,
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    tooltipBgColor: Colors.white,
                    tooltipBorder: const BorderSide(
                      color: Color(0xFF347928),
                      width: 2,
                    ),
                    tooltipRoundedRadius: 8,
                    tooltipPadding: const EdgeInsets.all(8),
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final barangay = data[spot.x.toInt()]['barangay'] ?? '';
                        return LineTooltipItem(
                          '$barangay\nSold: ${spot.y.toStringAsFixed(1)} kg',
                          const TextStyle(
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yInterval,
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 55,
                      interval: yInterval,
                      getTitlesWidget: (value, meta) {
                        if (value == 0)
                          return Text(
                            '0 kg',
                            style: TextStyle(
                              fontSize: isSmallScreen ? 10 : 11,
                              fontWeight: FontWeight.w500,
                            ),
                          );
                        return Text(
                          '${value.toStringAsFixed(0)} kg',
                          style: TextStyle(fontSize: isSmallScreen ? 10 : 11),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 70,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= data.length)
                          return const SizedBox.shrink();

                        // Show every label if 5 or fewer items, otherwise show every other
                        if (data.length > 5 && idx % 2 != 0) {
                          return const SizedBox.shrink();
                        }

                        return Transform.rotate(
                          angle: -0.5, // Slight rotation for readability
                          child: Container(
                            width: isSmallScreen ? 70 : 90,
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              data[idx]['barangay'] ?? '',
                              style: TextStyle(
                                fontSize: isSmallScreen ? 9 : 10,
                              ),
                              textAlign: TextAlign.left,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                borderData: FlBorderData(show: true),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (int i = 0; i < data.length; i++)
                        FlSpot(
                          i.toDouble(),
                          (data[i]['sold_weight'] as num?)?.toDouble() ?? 0.0,
                        ),
                    ],
                    isCurved: true,
                    color: const Color(0xFF347928),
                    barWidth: 3,
                    dotData: FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0xFF347928).withOpacity(0.1),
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
}

// Line chart for Farmer Harvest Rankings
class FarmerHarvestLineChart extends StatelessWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;
  final String selectedBarangay;
  const FarmerHarvestLineChart({
    super.key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
    required this.selectedBarangay,
  });

  Future<List<FarmerRankingData>> fetchChartData() async {
    String url =
        'https://harvesttogo.is-great.org/back/get/get_userharvest_enhanced.php?action=farmer';
    if (selectedPeriod == 'yearly') {
      url += '&year=$selectedYear';
    } else if (selectedPeriod == 'monthly') {
      url += '&year=$selectedYear&month=$selectedMonth';
    } else if (selectedPeriod == 'weekly') {
      url += '&year=$selectedYear&month=$selectedMonth&week=$selectedWeek';
    }
    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['success'] == true && data['data'] is List) {
        // Aggregate by farmer first
        Map<String, Map<String, dynamic>> aggregated = {};
        for (var item in data['data']) {
          String farmerName = item['user_name'] ?? '';
          String barangay = item['barangay'] ?? '';
          String fruitName = item['fruit_name'] ?? 'Unknown';
          double weight =
              double.tryParse(item['total_weight']?.toString() ?? '0') ?? 0.0;
          String key = '$farmerName|$barangay';

          if (!aggregated.containsKey(key)) {
            aggregated[key] = {
              'total': 0.0,
              'fruits': <String>{},
              'name': farmerName,
              'barangay': barangay,
            };
          }
          aggregated[key]!['total'] =
              (aggregated[key]!['total'] as double) + weight;
          (aggregated[key]!['fruits'] as Set<String>).add(fruitName);
        }

        // Convert to list and apply filters
        var results =
            aggregated.values.map((e) {
              String fruitsStr = (e['fruits'] as Set<String>).toList().join(
                ', ',
              );
              return {
                'user_name': e['name'],
                'barangay': e['barangay'],
                'total_weight': e['total'],
                'fruit_name': fruitsStr,
              };
            }).toList();

        // Filter by barangay
        if (selectedBarangay != 'All' && selectedBarangay.isNotEmpty) {
          results =
              results
                  .where((item) => item['barangay'] == selectedBarangay)
                  .toList();
        }

        // Filter by fruit
        if (selectedFruit != 'all' && selectedFruit.isNotEmpty) {
          String searchFruit =
              selectedFruit.toLowerCase() == 'banana' ? 'Banana' : 'Papaya';
          results =
              results
                  .where(
                    (item) =>
                        (item['fruit_name'] as String).contains(searchFruit),
                  )
                  .toList();
        }

        // Sort and limit to top 10
        results.sort(
          (a, b) => (b['total_weight'] as double).compareTo(
            a['total_weight'] as double,
          ),
        );
        results = results.take(10).toList();

        return results
            .asMap()
            .entries
            .map(
              (entry) => FarmerRankingData.fromJson(
                entry.value as Map<String, dynamic>,
                entry.key + 1,
              ),
            )
            .toList();
      }
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;

    return FutureBuilder<List<FarmerRankingData>>(
      key: ValueKey(
        'farmer_harvest_${selectedPeriod}_${selectedYear}_${selectedMonth}_${selectedWeek}_${selectedFruit}_${selectedBarangay}',
      ),
      future: fetchChartData(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('No chart data available', textAlign: TextAlign.center),
          );
        }

        // Filter out farmers with no harvest data
        final allData = snapshot.data!;
        final data = allData.where((item) => item.totalHarvest > 0).toList();

        if (data.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No farmer harvest data recorded yet',
              textAlign: TextAlign.center,
            ),
          );
        }

        // Calculate max from THIS chart's data only (Farmer Harvest)
        final maxValue = data
            .map((e) => e.totalHarvest)
            .reduce((a, b) => a > b ? a : b);

        final chartHeight = isSmallScreen ? 250.0 : 280.0;

        // Calculate nice Y-axis interval (divide max by 5 for ~5 grid lines)
        double yInterval = maxValue > 0 ? (maxValue / 5).ceilToDouble() : 1;
        if (yInterval < 1) yInterval = 1;
        final maxY = (maxValue * 1.2).ceilToDouble();

        return SizedBox(
          height: chartHeight,
          child: Padding(
            padding: const EdgeInsets.only(
              left: 8,
              right: 16,
              top: 8,
              bottom: 16,
            ),
            child: LineChart(
              LineChartData(
                maxY: maxY,
                minY: 0,
                lineTouchData: LineTouchData(enabled: true),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yInterval,
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 55,
                      interval: yInterval,
                      getTitlesWidget: (value, meta) {
                        if (value == 0)
                          return Text(
                            '0 kg',
                            style: TextStyle(
                              fontSize: isSmallScreen ? 10 : 11,
                              fontWeight: FontWeight.w500,
                            ),
                          );
                        return Text(
                          '${value.toStringAsFixed(0)} kg',
                          style: TextStyle(fontSize: isSmallScreen ? 10 : 11),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 70,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= data.length)
                          return const SizedBox.shrink();

                        // Show every label if 5 or fewer items, otherwise show every other
                        if (data.length > 5 && idx % 2 != 0) {
                          return const SizedBox.shrink();
                        }

                        return Transform.rotate(
                          angle: -0.5, // Slight rotation for readability
                          child: Container(
                            width: isSmallScreen ? 70 : 90,
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              data[idx].farmerName,
                              style: TextStyle(
                                fontSize: isSmallScreen ? 9 : 10,
                              ),
                              textAlign: TextAlign.left,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                borderData: FlBorderData(show: true),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (int i = 0; i < data.length; i++)
                        FlSpot(i.toDouble(), data[i].totalHarvest),
                    ],
                    isCurved: true,
                    color: const Color(0xFF347928),
                    barWidth: 3,
                    dotData: FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0xFF347928).withOpacity(0.1),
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
}

// Table for Barangay Sales and Non-Purchases, connected to backend
class BarangaySoldUnpurchasedTable extends StatelessWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;
  final String? selectedBarangay;
  const BarangaySoldUnpurchasedTable({
    super.key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
    this.selectedBarangay,
  });

  Future<List<HarvestSalesData>> fetchTableData() async {
    try {
      final int? yearInt = int.tryParse(selectedYear);
      final int? monthInt = int.tryParse(selectedMonth);
      final int? weekInt =
          selectedPeriod == 'weekly' ? int.tryParse(selectedWeek) : null;

      final data = await HarvestSalesApi.getHarvestSalesStats(
        period: selectedPeriod,
        year: yearInt,
        month: monthInt,
        week: weekInt,
        fruit: selectedFruit == 'all' ? null : selectedFruit,
        barangay: selectedBarangay,
      );

      return data;
    } catch (e) {
      print('Error fetching table data: $e');
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;
    final headingFontSize = isSmallScreen ? 10.0 : 13.0;
    final dataFontSize = isSmallScreen ? 9.0 : 12.0;
    final columnSpacing = isSmallScreen ? 8.0 : 16.0;
    return FutureBuilder<List<HarvestSalesData>>(
      future: fetchTableData(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF347928)),
          );
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final tableData = snapshot.data ?? [];
        return tableData.isEmpty
            ? const Center(child: Text('No data available'))
            : DataTable(
              headingRowColor: MaterialStateProperty.all(
                const Color(0xFF347928),
              ),
              dataRowColor: MaterialStateProperty.all(Colors.white),
              headingTextStyle: TextStyle(
                color: Color(0xFFFFEB3B),
                fontWeight: FontWeight.bold,
                fontSize: headingFontSize,
              ),
              dataTextStyle: TextStyle(
                color: Colors.black,
                fontSize: dataFontSize,
              ),
              columnSpacing: columnSpacing,
              columns: const [
                DataColumn(label: Text('Barangay')),
                DataColumn(label: Text('Fruit Types')),
                DataColumn(label: Text('Total Harvest')),
                DataColumn(label: Text('Sold (kg)')),
                DataColumn(label: Text('Unpurchased (kg)')),
                DataColumn(label: Text('Sold %')),
              ],
              rows:
                  tableData.map((data) {
                    final soldPercent = data.soldPercentage;
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            data.barangay,
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                        DataCell(
                          Text(
                            data.fruitTypes,
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                        DataCell(
                          Text(
                            data.totalHarvest.toStringAsFixed(2),
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                        DataCell(
                          Text(
                            data.soldWeight.toStringAsFixed(2),
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                        DataCell(
                          Text(
                            data.remainingWeight.toStringAsFixed(2),
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${soldPercent.toStringAsFixed(1)}%',
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
            );
      },
    );
  }
}
