import 'package:flutter/material.dart';
import '../models/harvest_sales_data.dart';
import '../services/harvest_sales_api.dart';

class BarangaySoldVsUnpurchased extends StatefulWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;
  final String? barangay;

  const BarangaySoldVsUnpurchased({
    Key? key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedWeek,
    this.barangay,
  }) : super(key: key);

  @override
  State<BarangaySoldVsUnpurchased> createState() => _BarangaySoldVsUnpurchasedState();
}

class _BarangaySoldVsUnpurchasedState extends State<BarangaySoldVsUnpurchased> {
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
    setState(() {
      _isLoading = true;
      _error = null;
      _salesData = []; // Clear existing data
    });

    try {
      final data = await HarvestSalesApi.getHarvestSalesStats(
        period: widget.selectedPeriod,
        year: widget.selectedYear,
        month: widget.selectedMonth,
        week: widget.selectedWeek,
        fruit: widget.selectedFruit,
        barangay: widget.barangay,
      );

      setState(() {
        _salesData = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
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
    final sortedData = List<HarvestSalesData>.from(_salesData);
    sortedData.sort((a, b) {
      final aValue = _selectedMetric == 'sold'
          ? a.soldWeight
          : _selectedMetric == 'unpurchased'
              ? a.remainingWeight
              : a.soldPercentage;
      final bValue = _selectedMetric == 'sold'
          ? b.soldWeight
          : _selectedMetric == 'unpurchased'
              ? b.remainingWeight
              : b.soldPercentage;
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
                  label: Text('Rank', style: TextStyle(fontWeight: FontWeight.bold)),
                  numeric: true,
                ),
                const DataColumn(
                  label: Text('Barangay', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                DataColumn(
                  label: Text(_getMetricLabel(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  numeric: true,
                ),
                const DataColumn(
                  label: Text('Total Harvest (kg)', style: TextStyle(fontWeight: FontWeight.bold)),
                  numeric: true,
                ),
                const DataColumn(
                  label: Text('Batches', style: TextStyle(fontWeight: FontWeight.bold)),
                  numeric: true,
                ),
              ],
              rows: sortedData.asMap().entries.map((entry) {
                final index = entry.key;
                final data = entry.value;
                final metricValue = _selectedMetric == 'sold'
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
                    DataCell(Text('#${index + 1}',
                        style: const TextStyle(fontWeight: FontWeight.w500))),
                    DataCell(Text(data.barangay)),
                    DataCell(Text(
                      _formatValue(metricValue, _selectedMetric == 'percentage'),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _selectedMetric == 'sold'
                            ? Colors.green[700]
                            : _selectedMetric == 'unpurchased'
                                ? Colors.orange[700]
                                : Colors.blue[700],
                      ),
                    )),
                    DataCell(Text(
                      data.totalHarvest.toStringAsFixed(2),
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    )),
                    DataCell(Text(
                      data.batchCount.toString(),
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    )),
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