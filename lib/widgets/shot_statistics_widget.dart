import 'package:flutter/material.dart';
import '../models/shot_statistics.dart';
import '../services/shot_statistics_service.dart';
import 'package:fl_chart/fl_chart.dart';

class ShotStatisticsWidget extends StatefulWidget {
  final String selectedPeriod;
  final String selectedFruit;
  final String selectedYear;
  final String selectedMonth;
  final String selectedDay;

  const ShotStatisticsWidget({
    Key? key,
    required this.selectedPeriod,
    required this.selectedFruit,
    required this.selectedYear,
    required this.selectedMonth,
    required this.selectedDay,
  }) : super(key: key);

  @override
  State<ShotStatisticsWidget> createState() => _ShotStatisticsWidgetState();
}

class _ShotStatisticsWidgetState extends State<ShotStatisticsWidget> {
  bool _isLoading = true;
  String? _error;
  ShotStatistics? _statistics;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  @override
  void didUpdateWidget(ShotStatisticsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedPeriod != widget.selectedPeriod ||
        oldWidget.selectedYear != widget.selectedYear ||
        oldWidget.selectedMonth != widget.selectedMonth ||
        oldWidget.selectedDay != widget.selectedDay ||
        oldWidget.selectedFruit != widget.selectedFruit) {
      _fetchData();
    }
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final data = await ShotStatisticsService.getShotStatistics(
        period: widget.selectedPeriod,
        year: widget.selectedYear,
        month: widget.selectedMonth,
        day: widget.selectedDay,
        fruitFilter: widget.selectedFruit,
      );

      setState(() {
        _statistics = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Widget _buildRipenessSection(String title, int count, List<TypeCount> details) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Total: $count scans',
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
            ...details.map((detail) => Padding(
              padding: const EdgeInsets.only(left: 16, top: 4),
              child: Text(
                '${detail.typeLabel}: ${detail.count} scans',
                style: const TextStyle(fontSize: 14),
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildPieChart() {
    if (_statistics == null) return const SizedBox.shrink();

    final total = _statistics!.totalScans;
    if (total == 0) return const Text('No data available');

    return SizedBox(
      height: 200,
      child: PieChart(
        PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 40,
          sections: [
            PieChartSectionData(
              color: Colors.green,
              value: _statistics!.harvestCount.toDouble(),
              title: 'Harvest\n${(_statistics!.harvestCount / total * 100).toStringAsFixed(1)}%',
              radius: 80,
              titleStyle: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            PieChartSectionData(
              color: Colors.orange,
              value: _statistics!.postHarvestCount.toDouble(),
              title: 'Post-Harvest\n${(_statistics!.postHarvestCount / total * 100).toStringAsFixed(1)}%',
              radius: 80,
              titleStyle: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            PieChartSectionData(
              color: Colors.blue,
              value: _statistics!.readyToEatCount.toDouble(),
              title: 'Ready to Eat\n${(_statistics!.readyToEatCount / total * 100).toStringAsFixed(1)}%',
              radius: 80,
              titleStyle: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVarietyStats() {
    if (_statistics == null || _statistics!.varietyStats.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Variety Statistics',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            ...groupVarietyStats(_statistics!.varietyStats).entries.map((entry) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...entry.value.map((stat) => Padding(
                    padding: const EdgeInsets.only(left: 16, top: 4),
                    child: Text(
                      '${stat.variety} (${stat.ripenessLabel}): ${stat.scanCount} scans',
                      style: const TextStyle(fontSize: 14),
                    ),
                  )),
                  const SizedBox(height: 16),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Map<String, List<VarietyRipenessStats>> groupVarietyStats(
      List<VarietyRipenessStats> stats) {
    final Map<String, List<VarietyRipenessStats>> grouped = {};
    for (var stat in stats) {
      if (!grouped.containsKey(stat.fruit)) {
        grouped[stat.fruit] = [];
      }
      grouped[stat.fruit]!.add(stat);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(child: Text(_error!));
    }

    if (_statistics == null) {
      return const Center(child: Text('No data available'));
    }

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Shot Statistics Overview',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            _buildPieChart(),
            const SizedBox(height: 24),
            _buildRipenessSection(
              'Harvest Stage',
              _statistics!.harvestCount,
              _statistics!.harvestDetails,
            ),
            const SizedBox(height: 16),
            _buildRipenessSection(
              'Post-Harvest Stage',
              _statistics!.postHarvestCount,
              _statistics!.postHarvestDetails,
            ),
            const SizedBox(height: 16),
            _buildRipenessSection(
              'Ready to Eat Stage',
              _statistics!.readyToEatCount,
              _statistics!.readyToEatDetails,
            ),
            const SizedBox(height: 24),
            _buildVarietyStats(),
          ],
        ),
      ),
    );
  }
}