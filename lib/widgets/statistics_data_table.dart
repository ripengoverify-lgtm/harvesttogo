import 'package:flutter/material.dart';

class StatisticsDataTable extends StatelessWidget {
  final String selectedMetric;
  final Map<String, Map<String, dynamic>> salesData;

  const StatisticsDataTable({
    Key? key,
    required this.salesData,
    this.selectedMetric = 'sold',
  }) : super(key: key);

  String _getMetricLabel() {
    switch (selectedMetric) {
      case 'sold':
        return 'Sold Weight';
      case 'unpurchased':
        return 'Remaining Weight';
      case 'percentage':
        return 'Sold Percentage';
      default:
        return 'Total Weight';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDataTableSection(
          context,
          'Sales Statistics',
          _buildSalesDataTable(context),
        ),
      ],
    );
  }

  Widget _buildDataTableSection(
    BuildContext context,
    String title,
    Widget dataTable,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: dataTable,
        ),
      ],
    );
  }

  Widget _buildSalesDataTable(BuildContext context) {
    return DataTable(
      columns: [
        const DataColumn(
          label: Text('Barangay'),
          tooltip: 'Barangay name',
        ),
        DataColumn(
          label: Text(_getMetricLabel()),
          tooltip: 'Weight in kilograms',
          numeric: true,
        ),
        const DataColumn(
          label: Text('Total Harvest'),
          tooltip: 'Total harvested weight in kilograms',
          numeric: true,
        ),
        const DataColumn(
          label: Text('Batches'),
          tooltip: 'Number of batches',
          numeric: true,
        ),
      ],
      rows: salesData.entries.map((entry) {
        final data = entry.value;
        final metricValue = selectedMetric == 'sold'
            ? data['sold_weight']
            : selectedMetric == 'unpurchased'
                ? data['remaining_weight']
                : data['sold_percentage'];

        return DataRow(
          cells: [
            DataCell(Text(entry.key)),
            DataCell(Text((metricValue as num).toStringAsFixed(1))),
            DataCell(Text((data['total_harvest'] as num).toStringAsFixed(1))),
            DataCell(Text(data['batch_count'].toString())),
          ],
        );
      }).toList(),
    );
  }
}