import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

// Models for harvest sales data
class HarvestSalesData {
  final String barangay;
  final double totalHarvest;
  final double soldWeight;
  final double remainingWeight;
  final double soldPercentage;
  final int batchCount;
  final String fruitTypes;

  HarvestSalesData({
    required this.barangay,
    required this.totalHarvest,
    required this.soldWeight,
    required this.remainingWeight,
    required this.soldPercentage,
    required this.batchCount,
    this.fruitTypes = 'Unknown',
  });
}

class BarangaySalesTable extends StatefulWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;
  final String? barangay;

  const BarangaySalesTable({
    Key? key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
    this.barangay,
  }) : super(key: key);

  @override
  State<BarangaySalesTable> createState() => _BarangaySalesTableState();
}

class _BarangaySalesTableState extends State<BarangaySalesTable> {
  bool _isLoading = true;
  String? _error;
  List<HarvestSalesData> _salesData = [];
  String _selectedMetric = 'sold'; // 'sold', 'unpurchased', 'percentage'

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  @override
  void didUpdateWidget(BarangaySalesTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedYear != widget.selectedYear ||
        oldWidget.selectedMonth != widget.selectedMonth ||
        oldWidget.selectedWeek != widget.selectedWeek ||
        oldWidget.selectedFruit != widget.selectedFruit ||
        oldWidget.selectedPeriod != widget.selectedPeriod ||
        oldWidget.barangay != widget.barangay) {
      _fetchData();
    }
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final queryParams = {
        'year': widget.selectedYear,
        'fruit': widget.selectedFruit != 'all' ? widget.selectedFruit : '',
      };

      if (widget.selectedMonth.isNotEmpty) {
        queryParams['month'] = widget.selectedMonth;
      }
      if (widget.selectedWeek.isNotEmpty) {
        queryParams['week'] = widget.selectedWeek;
      }
      if (widget.barangay != null && widget.barangay != 'all') {
        queryParams['barangay'] = widget.barangay!;
      }

      // Fetch batches
      final batchResponse = await http.get(
        Uri.parse('https://harvesttogo.is-great.org/back/get/get_batch.php')
            .replace(queryParameters: queryParams),
      );

      // Fetch incomes
      final incomeResponse = await http.get(
        Uri.parse('https://harvesttogo.is-great.org/back/get/get_incomes.php')
            .replace(queryParameters: queryParams),
      );

      if (batchResponse.statusCode != 200 || incomeResponse.statusCode != 200) {
        throw Exception('Failed to fetch data');
      }

      final batchData = json.decode(batchResponse.body);
      final incomeData = json.decode(incomeResponse.body);

      // Process data
      final Map<String, Map<String, dynamic>> barangayStats = {};

      // Process batches
      for (var batch in batchData['batches']) {
        if (batch['is_harvested'] != 1) continue;

        final barangay = batch['barangay'] ?? 'Unknown';
        
        final stats = barangayStats.putIfAbsent(barangay, () => {
          'total_harvest': 0.0,
          'sold_weight': 0.0,
          'remaining_weight': 0.0,
          'batch_count': 0,
        });

        final totalWeight = double.tryParse(batch['total_weight'].toString()) ?? 0.0;
        stats['total_harvest'] = (stats['total_harvest'] ?? 0.0) + totalWeight;
        stats['batch_count'] = (stats['batch_count'] ?? 0) + 1;
      }

      // Process incomes
      for (var income in incomeData['data']) {
        if (income['batch_name'] != null) {
          final barangay = income['barangay'] ?? 'Unknown';
          if (barangayStats.containsKey(barangay)) {
            final amount = double.tryParse(income['amount'].toString()) ?? 0.0;
            barangayStats[barangay]!['sold_weight'] = 
                (barangayStats[barangay]!['sold_weight'] ?? 0.0) + amount;
          }
        }
      }

      // Calculate remaining weight and percentage
      final data = barangayStats.entries.map((entry) {
        final stats = entry.value;
        final totalHarvest = stats['total_harvest'] as double;
        final soldWeight = stats['sold_weight'] as double;
        final remainingWeight = totalHarvest - soldWeight;
        final soldPercentage = totalHarvest > 0 ? (soldWeight / totalHarvest * 100) : 0.0;

        return HarvestSalesData(
          barangay: entry.key,
          totalHarvest: totalHarvest,
          soldWeight: soldWeight,
          remainingWeight: remainingWeight,
          soldPercentage: soldPercentage,
          batchCount: stats['batch_count'] as int,
        );
      }).toList();

      setState(() {
        _salesData = data;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to fetch data: $e';
        _isLoading = false;
      });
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(child: Text(_error!));
    }

    return Column(
      children: [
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
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Unpurchased'),
              selected: _selectedMetric == 'unpurchased',
              onSelected: (bool selected) {
                if (selected) setState(() => _selectedMetric = 'unpurchased');
              },
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('Percentage'),
              selected: _selectedMetric == 'percentage',
              onSelected: (bool selected) {
                if (selected) setState(() => _selectedMetric = 'percentage');
              },
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Data Table
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: [
              const DataColumn(label: Text('Barangay')),
              DataColumn(label: Text(_getMetricLabel())),
              const DataColumn(label: Text('Total Harvest (kg)')),
              const DataColumn(label: Text('Batches')),
            ],
            rows: _salesData.map((data) {
              final metricValue = _selectedMetric == 'sold'
                  ? data.soldWeight
                  : _selectedMetric == 'unpurchased'
                      ? data.remainingWeight
                      : data.soldPercentage;

              return DataRow(cells: [
                DataCell(Text(data.barangay)),
                DataCell(Text(metricValue.toStringAsFixed(2))),
                DataCell(Text(data.totalHarvest.toStringAsFixed(2))),
                DataCell(Text(data.batchCount.toString())),
              ]);
            }).toList(),
          ),
        ),
      ],
    );
  }
}