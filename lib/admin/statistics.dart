import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:math' as math;
import '../widgets/period_filter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'harvest_rankings.dart' show SectionHeader;
import 'package:data_table_2/data_table_2.dart';

class StatisticsContent extends StatefulWidget {
  final String selectedPeriod;
  final String selectedYear;
  final String selectedMonth;
  final String selectedWeek;

  const StatisticsContent({
    super.key,
    this.selectedPeriod = 'monthly',
    this.selectedYear = '',
    this.selectedMonth = '',
    this.selectedWeek = '',
  });

  @override
  State<StatisticsContent> createState() => _StatisticsContentState();
}

class _StatisticsContentState extends State<StatisticsContent>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false; // Set to false since we load data in background

  // Statistics data
  Map<String, dynamic> _statistics = {
    'total': 0,
    'pending': 0,
    'ongoing': 0,
    'resolved': 0,
    'cancelled': 0,
    'by_type': [],
  };

  Map<String, dynamic> _shotStatistics = {'data': {}};

  Map<String, dynamic> _distributionStatistics = {};

  // Local state for filters
  late String _selectedPeriod;
  late String _selectedYear;
  late String _selectedMonth;
  late String _selectedWeek;
  String? _selectedBarangay; // For monitor statistics
  String _selectedFruitType = 'all';
  String? _selectedShotBarangay; // For shot statistics
  String? _selectedReportBarangay; // For report statistics

  @override
  void initState() {
    super.initState();
    // Initialize local state
    _selectedPeriod = widget.selectedPeriod;
    _selectedYear = DateTime.now().year.toString();
    _selectedMonth = (DateTime.now().month).toString().padLeft(2, '0');
    _selectedWeek = '1'; // Default to first week

    // Initialize tab controller
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_handleTabChange);

    print(
      'Initializing with period: $_selectedPeriod, year: $_selectedYear, month: $_selectedMonth',
    );

    // Initial data fetch
    _fetchShotStatistics();
    _fetchReportStatistics();
    _fetchDistributionStatistics();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _handleTabChange() {
    if (mounted) {
      _fetchReportStatistics();
    }
  }

  dynamic _handleFilterChanged(
    String period,
    String year,
    String month,
    String week,
    String source,
    String fruitType,
    String barangay,
  ) {
    if (!mounted) return;

    // Don't call setState here - let individual sections handle their own state
    // This prevents the entire page from rebuilding when one filter changes

    // Only fetch the statistics for the section that was changed
    switch (source) {
      case 'shot':
        // Update local variables without triggering rebuild
        _selectedPeriod = period;
        _selectedYear = year;
        _selectedMonth = month;
        _selectedWeek = week;
        _selectedFruitType = fruitType;
        _selectedShotBarangay = barangay;
        _fetchShotStatistics();
        break;
      case 'report':
        _selectedPeriod = period;
        _selectedYear = year;
        _selectedMonth = month;
        _selectedWeek = week;
        _selectedReportBarangay = barangay;
        _fetchReportStatistics();
        break;
      case 'monitor':
        _selectedPeriod = period;
        _selectedYear = year;
        _selectedMonth = month;
        _selectedWeek = week;
        _selectedBarangay = barangay;
        _fetchDistributionStatistics();
        break;
    }
  }

  Future<void> _fetchShotStatistics() async {
    if (!mounted) return;

    // Don't set loading state to avoid full page refresh
    // setState(() {
    //   _isLoading = true;
    // });

    try {
      // Fetch shot statistics with fruit and barangay filters
      Map<String, String> shotParams = {'period': _selectedPeriod};

      // Add year if specified
      if (_selectedYear.isNotEmpty) {
        shotParams['year'] = _selectedYear;
      }

      // Only add month if NOT yearly period (to get all months in the year)
      if (_selectedPeriod != 'yearly' && _selectedMonth.isNotEmpty) {
        shotParams['month'] = _selectedMonth;
      }

      // Add fruit filter parameter
      shotParams['fruit_filter'] = _selectedFruitType;

      // Add barangay filter if selected and not 'All'
      if (_selectedShotBarangay != null &&
          _selectedShotBarangay != 'All' &&
          _selectedShotBarangay!.isNotEmpty) {
        shotParams['barangay'] = _selectedShotBarangay!;
      } else {
        shotParams['barangay'] = 'all';
      }

      final shotUri = Uri.http(
        'https://harvesttogo.is-great.org/back',
        '/back/get/get_shot_statistics.php',
        shotParams,
      );

      print('Fetching shot statistics from: $shotUri');
      final shotResponse = await http.get(shotUri);
      if (shotResponse.statusCode == 200) {
        print('Shot statistics response: ${shotResponse.body}');
        final shotData = json.decode(shotResponse.body);
        if (shotData['success']) {
          setState(() {
            _shotStatistics = {'data': shotData['data']};
            print('Updated _shotStatistics: $_shotStatistics');
          });
        } else {
          print('Shot statistics request failed: ${shotData['message']}');
        }
      }
    } catch (e) {
      print('Error fetching shot statistics: $e');
    } finally {
      // Don't update loading state to avoid full page refresh
      // if (mounted) {
      //   setState(() {
      //     _isLoading = false;
      //   });
      // }
    }
  }

  Future<void> _fetchReportStatistics() async {
    if (!mounted) return;

    // Don't set loading state to avoid full page refresh
    // setState(() {
    //   _isLoading = true;
    // });

    try {
      // Format date parameters based on selected period
      String? from;
      String? to;
      String interval;

      switch (_selectedPeriod) {
        case 'yearly':
          // For yearly, get from Jan 1 to Dec 31 of selected year
          if (_selectedYear.isNotEmpty) {
            from = '$_selectedYear-01-01';
            to = '$_selectedYear-12-31';
          }
          interval = 'month'; // Show monthly breakdown for yearly view
          break;
        case 'monthly':
          // For monthly, get from day 1 to last day of selected month
          if (_selectedYear.isNotEmpty && _selectedMonth.isNotEmpty) {
            final year = int.parse(_selectedYear);
            final month = int.parse(_selectedMonth);
            final firstDay = DateTime(year, month, 1);
            final lastDay = DateTime(year, month + 1, 0); // Last day of month
            from =
                '${firstDay.year}-${firstDay.month.toString().padLeft(2, '0')}-${firstDay.day.toString().padLeft(2, '0')}';
            to =
                '${lastDay.year}-${lastDay.month.toString().padLeft(2, '0')}-${lastDay.day.toString().padLeft(2, '0')}';
          }
          interval = 'day'; // Show daily breakdown for monthly view
          break;
        case 'weekly':
          // Convert week number to date range
          if (_selectedYear.isNotEmpty && _selectedWeek.isNotEmpty) {
            final year = int.parse(_selectedYear);
            final weekNum = int.parse(_selectedWeek);
            final date = DateTime(
              year,
              1,
              1,
            ).add(Duration(days: (weekNum - 1) * 7));
            final weekStart = date.subtract(
              Duration(days: date.weekday - 1),
            ); // Monday
            final weekEnd = weekStart.add(const Duration(days: 6)); // Sunday
            from =
                '${weekStart.year}-${weekStart.month.toString().padLeft(2, '0')}-${weekStart.day.toString().padLeft(2, '0')}';
            to =
                '${weekEnd.year}-${weekEnd.month.toString().padLeft(2, '0')}-${weekEnd.day.toString().padLeft(2, '0')}';
          }
          interval = 'day'; // Show daily breakdown for weekly view
          break;
        default:
          interval = 'day';
      }

      // Build query parameters for report statistics
      final reportQueryParams = {
        if (from != null && from.isNotEmpty) 'from': from,
        if (to != null && to.isNotEmpty) 'to': to,
        'interval': interval,
        'tab': _tabController.index.toString(), // 0=All, 1=Quarantine, 2=System
      };

      // Add barangay filter if selected
      if (_selectedReportBarangay != null &&
          _selectedReportBarangay != 'All' &&
          _selectedReportBarangay!.isNotEmpty) {
        reportQueryParams['barangay'] = _selectedReportBarangay!;
      }

      // Fetch report statistics
      final reportUri = Uri.http(
        'https://harvesttogo.is-great.org/back',
        '/back/report/statistics.php',
        reportQueryParams,
      );
      print('Fetching report statistics from: $reportUri');
      final reportResponse = await http.get(reportUri);

      if (reportResponse.statusCode == 200) {
        print('Report statistics response: ${reportResponse.body}');
        final reportData = json.decode(reportResponse.body);
        setState(() {
          _statistics = {
            'total': reportData['total'] ?? 0,
            'pending': reportData['pending'] ?? 0,
            'ongoing': reportData['ongoing'] ?? 0,
            'resolved': reportData['resolved'] ?? 0,
            'cancelled': reportData['cancelled'] ?? 0,
            'by_type': reportData['by_type'] ?? [],
            'trend': reportData['trend'] ?? [],
          };
          print('Updated _statistics: $_statistics');
        });
      }
    } catch (e) {
      print('Error fetching report statistics: $e');
    } finally {
      // Don't update loading state to avoid full page refresh
      // if (mounted) {
      //   setState(() {
      //     _isLoading = false;
      //   });
      // }
    }
  }

  Future<void> _fetchDistributionStatistics() async {
    if (!mounted) return;

    print('Starting _fetchDistributionStatistics()');

    // Don't set loading state to avoid full page refresh
    // setState(() {
    //   _isLoading = true;
    // });

    try {
      print(
        'Current filter state - Period: $_selectedPeriod, Year: $_selectedYear, Month: $_selectedMonth, Barangay: $_selectedBarangay',
      );

      // Fetch distribution statistics with filter parameters
      Map<String, String> distributionParams = {
        'summary': '1',
        'period': _selectedPeriod,
        'year': _selectedYear,
      };

      // Only add month if NOT yearly period
      if (_selectedPeriod != 'yearly' && _selectedMonth.isNotEmpty) {
        distributionParams['month'] = _selectedMonth;
      }

      // Add barangay filter if selected
      if (_selectedBarangay != null &&
          _selectedBarangay != 'All' &&
          _selectedBarangay!.isNotEmpty) {
        distributionParams['barangay'] = _selectedBarangay!;
      }

      final distributionUri = Uri.http(
        'https://harvesttogo.is-great.org/back',
        '/back/get/get_distributions.php',
        distributionParams,
      );

      print('Fetching distribution statistics from: $distributionUri');
      final distributionResponse = await http.get(distributionUri);
      if (distributionResponse.statusCode == 200) {
        print('Distribution statistics response: ${distributionResponse.body}');
        final distributionData = json.decode(distributionResponse.body);
        if (distributionData['success']) {
          // Fetch support types distribution with same filters
          final supportTypesUri = Uri.http(
            'https://harvesttogo.is-great.org/back',
            '/back/fetch_distributions.php',
            distributionParams,
          );
          print('Fetching support types from: $supportTypesUri');
          final supportTypesResponse = await http.get(supportTypesUri);

          // Fetch rankings data with same filters
          final rankingsUri = Uri.http(
            'https://harvesttogo.is-great.org/back',
            '/back/get/get_rankings.php',
            distributionParams,
          );
          print('Fetching rankings from: $rankingsUri');
          final rankingsResponse = await http.get(rankingsUri);

          if (supportTypesResponse.statusCode == 200 &&
              rankingsResponse.statusCode == 200) {
            print('Support types response: ${supportTypesResponse.body}');
            print('Rankings response: ${rankingsResponse.body}');
            final supportData = json.decode(supportTypesResponse.body);
            final rankingsData = json.decode(rankingsResponse.body);

            setState(() {
              _distributionStatistics = {
                'summary': distributionData['summary'],
                'support_types': supportData['support_types'] ?? [],
                'weekly_total': distributionData['weekly_total'] ?? 0,
                'monthly_total': distributionData['monthly_total'] ?? 0,
                'yearly_total': distributionData['yearly_total'] ?? 0,
                'barangay_support': rankingsData['top_barangays'] ?? [],
                'active_distributors':
                    rankingsData['active_distributors'] ?? [],
              };
              print(
                'Updated _distributionStatistics: $_distributionStatistics',
              );
            });
          }
        }
      }
    } catch (e) {
      print('Error fetching statistics: $e');
    } finally {
      // Don't update loading state to avoid full page refresh
      // if (mounted) {
      //   setState(() {
      //     _isLoading = false;
      //   });
      // }
    }
  }

  Widget _buildCasesByTypePieChart() {
    final total = _statistics['total'] ?? 0;
    final List<dynamic> byType = _statistics['by_type'] as List<dynamic>? ?? [];

    if (total == 0) return const Center(child: Text('No data available'));

    // Create a list of colors for different types
    final colors = [
      const Color(0xFF347928), // Use our consistent green
      Colors.blue,
      Colors.orange,
      Colors.purple,
      Colors.red,
      Colors.teal,
      Colors.amber,
      Colors.indigo,
    ];

    return PieChart(
      PieChartData(
        sections:
            byType.asMap().entries.map((entry) {
              final type = entry.value;
              final value = type['count'] as int;
              final percentage = (value / total) * 100;
              return PieChartSectionData(
                color: colors[entry.key % colors.length],
                value: value.toDouble(),
                title: '${percentage.toStringAsFixed(1)}%',
                radius: 100,
                titleStyle: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              );
            }).toList(),
        centerSpaceRadius: 0,
        sectionsSpace: 2,
      ),
    );
  }

  Widget _buildCasesByStatusColumnChart() {
    final pendingCases = _statistics['pending'] as int;
    final ongoingCases = _statistics['ongoing'] as int;
    final resolvedCases = _statistics['resolved'] as int;
    final cancelledCases = _statistics['cancelled'] as int;

    final maxValue =
        [
          pendingCases,
          ongoingCases,
          resolvedCases,
          cancelledCases,
        ].reduce(math.max).toDouble() *
        1.2;

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxValue,
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                switch (value.toInt()) {
                  case 0:
                    return const Text(
                      'Pending',
                      style: TextStyle(fontSize: 10),
                    );
                  case 1:
                    return const Text(
                      'Ongoing',
                      style: TextStyle(fontSize: 10),
                    );
                  case 2:
                    return const Text(
                      'Resolved',
                      style: TextStyle(fontSize: 10),
                    );
                  case 3:
                    return const Text(
                      'Cancelled',
                      style: TextStyle(fontSize: 10),
                    );
                  default:
                    return const Text('');
                }
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 40),
          ),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barGroups: [
          BarChartGroupData(
            x: 0,
            barRods: [
              BarChartRodData(
                toY: pendingCases.toDouble(),
                color: const Color(0xFFFFEB3B), // Use our consistent yellow
                width: 20,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
          BarChartGroupData(
            x: 1,
            barRods: [
              BarChartRodData(
                toY: ongoingCases.toDouble(),
                color: Colors.cyan,
                width: 20,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
          BarChartGroupData(
            x: 2,
            barRods: [
              BarChartRodData(
                toY: resolvedCases.toDouble(),
                color: const Color(0xFF347928), // Use our consistent green
                width: 20,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
          BarChartGroupData(
            x: 3,
            barRods: [
              BarChartRodData(
                toY: cancelledCases.toDouble(),
                color: Colors.red,
                width: 20,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCasesByTypeTable() {
    final total = _statistics['total'] as int;
    final typeData = _statistics['by_type'] as List<dynamic>? ?? [];

    if (total == 0) return const Center(child: Text('No data available'));

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final isSmallScreen = screenWidth < 600;
        final headingFontSize = isSmallScreen ? 11.0 : 14.0;
        final dataFontSize = isSmallScreen ? 10.0 : 13.0;
        final columnSpacing = isSmallScreen ? 12.0 : 24.0;

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                offset: Offset(0, 2),
                blurRadius: 4,
              ),
            ],
          ),
          child: DataTable(
            headingRowColor: MaterialStateProperty.all(const Color(0xFF347928)),
            dividerThickness: 2,
            dataRowMinHeight: isSmallScreen ? 40 : 48,
            columnSpacing: columnSpacing,
            horizontalMargin: isSmallScreen ? 12 : 24,
            headingTextStyle: TextStyle(
              color: Color(0xFFFFEB3B),
              fontWeight: FontWeight.bold,
              fontSize: headingFontSize,
            ),
            dataTextStyle: TextStyle(fontSize: dataFontSize),
            columns: [
              DataColumn(
                label: Expanded(
                  child: Text(
                    'Report Type',
                    style: TextStyle(
                      color: Color(0xFFFFEB3B),
                      fontWeight: FontWeight.bold,
                      fontSize: headingFontSize,
                    ),
                  ),
                ),
              ),
              DataColumn(
                label: Text(
                  'Count',
                  style: TextStyle(
                    color: Colors.yellow,
                    fontWeight: FontWeight.bold,
                    fontSize: headingFontSize,
                  ),
                ),
              ),
              DataColumn(
                label: Text(
                  'Percentage',
                  style: TextStyle(
                    color: Colors.yellow,
                    fontWeight: FontWeight.bold,
                    fontSize: headingFontSize,
                  ),
                ),
              ),
            ],
            rows: [
              ...typeData.map((type) {
                final count = type['count'] as int;
                final percentage = (count / total) * 100;
                return DataRow(
                  cells: [
                    DataCell(
                      Text(
                        type['type'].toString().toUpperCase(),
                        style: TextStyle(fontSize: dataFontSize),
                      ),
                    ),
                    DataCell(
                      Text(
                        count.toString(),
                        style: TextStyle(fontSize: dataFontSize),
                      ),
                    ),
                    DataCell(
                      Text(
                        '${percentage.toStringAsFixed(1)}%',
                        style: TextStyle(fontSize: dataFontSize),
                      ),
                    ),
                  ],
                );
              }).toList(),
              DataRow(
                cells: [
                  DataCell(
                    Text(
                      'Total',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: dataFontSize,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      total.toString(),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: dataFontSize,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      '100%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: dataFontSize,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCasesByStatusTable() {
    final total = _statistics['total'] as int;
    final pendingCases = _statistics['pending'] as int;
    final ongoingCases = _statistics['ongoing'] as int;
    final resolvedCases = _statistics['resolved'] as int;
    final cancelledCases = _statistics['cancelled'] as int;

    if (total == 0) return const Center(child: Text('No data available'));

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final isSmallScreen = screenWidth < 600;
        final headingFontSize = isSmallScreen ? 11.0 : 14.0;
        final dataFontSize = isSmallScreen ? 10.0 : 13.0;
        final columnSpacing = isSmallScreen ? 12.0 : 24.0;

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                offset: Offset(0, 2),
                blurRadius: 4,
              ),
            ],
          ),
          child: DataTable(
            headingRowColor: MaterialStateProperty.all(const Color(0xFF347928)),
            dividerThickness: 2,
            dataRowMinHeight: isSmallScreen ? 40 : 48,
            columnSpacing: columnSpacing,
            horizontalMargin: isSmallScreen ? 12 : 24,
            headingTextStyle: TextStyle(
              color: Color(0xFFFFEB3B),
              fontWeight: FontWeight.bold,
              fontSize: headingFontSize,
            ),
            dataTextStyle: TextStyle(fontSize: dataFontSize),
            columns: [
              DataColumn(
                label: Expanded(
                  child: Text(
                    'Status',
                    style: TextStyle(
                      color: Color(0xFFFFEB3B),
                      fontWeight: FontWeight.bold,
                      fontSize: headingFontSize,
                    ),
                  ),
                ),
              ),
              DataColumn(
                label: Text(
                  'Count',
                  style: TextStyle(
                    color: Colors.yellow,
                    fontWeight: FontWeight.bold,
                    fontSize: headingFontSize,
                  ),
                ),
              ),
              DataColumn(
                label: Text(
                  'Percentage',
                  style: TextStyle(
                    color: Colors.yellow,
                    fontWeight: FontWeight.bold,
                    fontSize: headingFontSize,
                  ),
                ),
              ),
            ],
            rows: [
              DataRow(
                cells: [
                  DataCell(
                    Text('Pending', style: TextStyle(fontSize: dataFontSize)),
                  ),
                  DataCell(
                    Text(
                      pendingCases.toString(),
                      style: TextStyle(fontSize: dataFontSize),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${((pendingCases / total) * 100).toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: dataFontSize),
                    ),
                  ),
                ],
              ),
              DataRow(
                cells: [
                  DataCell(
                    Text('Ongoing', style: TextStyle(fontSize: dataFontSize)),
                  ),
                  DataCell(
                    Text(
                      ongoingCases.toString(),
                      style: TextStyle(fontSize: dataFontSize),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${((ongoingCases / total) * 100).toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: dataFontSize),
                    ),
                  ),
                ],
              ),
              DataRow(
                cells: [
                  DataCell(
                    Text('Resolved', style: TextStyle(fontSize: dataFontSize)),
                  ),
                  DataCell(
                    Text(
                      resolvedCases.toString(),
                      style: TextStyle(fontSize: dataFontSize),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${((resolvedCases / total) * 100).toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: dataFontSize),
                    ),
                  ),
                ],
              ),
              DataRow(
                cells: [
                  DataCell(
                    Text('Cancelled', style: TextStyle(fontSize: dataFontSize)),
                  ),
                  DataCell(
                    Text(
                      cancelledCases.toString(),
                      style: TextStyle(fontSize: dataFontSize),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${((cancelledCases / total) * 100).toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: dataFontSize),
                    ),
                  ),
                ],
              ),
              DataRow(
                cells: [
                  DataCell(
                    Text(
                      'Total',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: dataFontSize,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      total.toString(),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: dataFontSize,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      '100%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: dataFontSize,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // SHOT STATISTICS
          Container(
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Color(0xFF347928), width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(
                  title: 'Shot Statistics',
                  icon: Icons.camera_alt,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 8.0,
                  ),
                  child: PeriodFilter(
                    source: 'shot',
                    initialPeriod: widget.selectedPeriod,
                    initialYear: widget.selectedYear,
                    initialMonth: widget.selectedMonth,
                    initialWeek: widget.selectedWeek,
                    onFilterChanged: _handleFilterChanged,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: _buildShotStatisticsContent(inner: true),
                ),
              ],
            ),
          ),
          // REPORT STATISTICS
          Container(
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Color(0xFF347928), width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(
                  title: 'Report Statistics',
                  icon: Icons.assignment,
                ),
                // Tabs
                Material(
                  color: Colors.transparent,
                  child: TabBar(
                    controller: _tabController,
                    labelColor: Theme.of(context).primaryColor,
                    unselectedLabelColor: Colors.grey,
                    tabs: const [
                      Tab(text: 'All Reports'),
                      Tab(text: 'Quarantine Reports'),
                      Tab(text: 'System Reports'),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    children: [
                      // Show period filter
                      PeriodFilter(
                        source: 'report',
                        initialPeriod: _selectedPeriod,
                        initialYear: _selectedYear,
                        initialMonth: _selectedMonth,
                        initialWeek: _selectedWeek,
                        onFilterChanged: _handleFilterChanged,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: _buildReportStatisticsContent(inner: true),
                ),
              ],
            ),
          ),
          // MONITOR STATISTICS
          Container(
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Color(0xFF347928), width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(
                  title: 'Distribution Statistics',
                  icon: Icons.monitor_heart,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 8.0,
                  ),
                  child: PeriodFilter(
                    source: 'monitor',
                    initialPeriod: widget.selectedPeriod,
                    initialYear: widget.selectedYear,
                    initialMonth: widget.selectedMonth,
                    initialWeek: widget.selectedWeek,
                    onFilterChanged: _handleFilterChanged,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: _buildDistributionStatisticsContent(inner: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        title,
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildShotStatisticsContent({bool inner = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!inner) _buildSectionHeader('Shot Statistics'),
        if (!inner) const SizedBox(height: 24),
        if (_isLoading)
          const Center(child: CircularProgressIndicator())
        else
          Column(
            children: [
              _buildRipenessChart(),
              const SizedBox(height: 16),
              _buildRipenessTable(),
              const SizedBox(height: 16),
              _buildVarietyRipenessTable(),
              const SizedBox(height: 16),
              // Fruit type table removed as it is no longer needed
            ],
          ),
      ],
    );
  }

  Widget _buildRipenessChart() {
    // Try both _shotStatistics['data'] and _shotStatistics for keys
    // Use PHP response fields under 'data' key
    final stats = _shotStatistics['data'] ?? {};
    final harvest =
        int.tryParse(stats['harvest_count']?.toString() ?? '0') ?? 0;
    final postHarvest =
        int.tryParse(stats['post_harvest_count']?.toString() ?? '0') ?? 0;
    final readyToEat =
        int.tryParse(stats['ready_to_eat_count']?.toString() ?? '0') ?? 0;
    final ripenessStages = ['Harvest', 'Post Harvest', 'Ready to Eat'];
    final counts = [harvest, postHarvest, readyToEat];
    // final total = counts.reduce((a, b) => a + b); // Removed unused variable
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;
    final dataFontSize = isSmallScreen ? 9.0 : 12.0;

    if (counts.every((c) => c == 0)) {}

    return Container(
      height: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child:
          counts.every((c) => c == 0)
              ? const Center(child: Text('No data available'))
              : BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY:
                      (counts.reduce((a, b) => a > b ? a : b) * 1.2).toDouble(),
                  barTouchData: BarTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        getTitlesWidget:
                            (value, meta) => Text(
                              '${value.toStringAsFixed(0)}',
                              style: TextStyle(fontSize: dataFontSize),
                            ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= ripenessStages.length)
                            return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              ripenessStages[idx],
                              style: TextStyle(fontSize: dataFontSize),
                              overflow: TextOverflow.ellipsis,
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
                  gridData: FlGridData(show: true),
                  borderData: FlBorderData(show: true),
                  barGroups: [
                    for (int i = 0; i < counts.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: counts[i].toDouble(),
                            color:
                                i == 0
                                    ? Colors.green
                                    : i == 1
                                    ? Colors.orange
                                    : Colors.red,
                            width: 32,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
    );
  }

  Widget _buildRipenessTable() {
    // Use PHP response fields under 'data' key
    final stats = _shotStatistics['data'] ?? {};
    // Dynamically detect categories and counts
    final categories = <String, int>{};
    if (stats.containsKey('harvest_count'))
      categories['Harvest'] = (stats['harvest_count'] ?? 0).toInt();
    if (stats.containsKey('post_harvest_count'))
      categories['Post Harvest'] = (stats['post_harvest_count'] ?? 0).toInt();
    if (stats.containsKey('ready_to_eat_count'))
      categories['Ready to Eat'] = (stats['ready_to_eat_count'] ?? 0).toInt();
    final totalShots = categories.values.fold(0, (a, b) => a + b);
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;
    final headingFontSize = isSmallScreen ? 10.0 : 13.0;
    final dataFontSize = isSmallScreen ? 9.0 : 12.0;
    final columnSpacing = isSmallScreen ? 8.0 : 16.0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          double tableWidth = math.max(constraints.maxWidth, 320);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: DataTable(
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
                  DataColumn(label: Text('Category')),
                  DataColumn(label: Text('Number of Shots')),
                  DataColumn(label: Text('Percentage')),
                ],
                rows: [
                  for (final entry in categories.entries)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            entry.key,
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${entry.value}',
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                        DataCell(
                          Text(
                            totalShots > 0
                                ? '${(entry.value / totalShots * 100).toStringAsFixed(1)}%'
                                : '0%',
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVarietyRipenessTable() {
    final List<dynamic> stats =
        (_shotStatistics['data']?['varietyRipenessStats'] ?? [])
            as List<dynamic>;
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;
    final headingFontSize = isSmallScreen ? 10.0 : 13.0;
    final dataFontSize = isSmallScreen ? 9.0 : 12.0;
    final columnSpacing = isSmallScreen ? 8.0 : 16.0;

    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Most Scanned Varieties & Harvest Types',
            style: TextStyle(
              fontSize: isSmallScreen ? 14.0 : 18.0,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                double tableWidth = math.max(constraints.maxWidth, 480);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth,
                    child: DataTable(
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
                        DataColumn(label: Text('Fruit')),
                        DataColumn(label: Text('Variety')),
                        DataColumn(label: Text('Harvest')),
                        DataColumn(label: Text('Scan Count')),
                      ],
                      rows:
                          stats.map<DataRow>((item) {
                            return DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    item['fruit']?.toString() ?? '',
                                    style: TextStyle(fontSize: dataFontSize),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    item['variety']?.toString() ?? '',
                                    style: TextStyle(fontSize: dataFontSize),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    item['ripeness_label']?.toString() ?? '',
                                    style: TextStyle(fontSize: dataFontSize),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    item['scan_count']?.toString() ?? '0',
                                    style: TextStyle(fontSize: dataFontSize),
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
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

  Widget _buildStatusBox({
    required String title,
    required int value,
    required Color color,
    required IconData icon,
    required double screenWidth,
  }) {
    final isSmallScreen = screenWidth < 600;
    return Container(
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: isSmallScreen ? 20 : 24),
          const SizedBox(height: 8),
          Text(
            value.toString(),
            style: TextStyle(
              color: color,
              fontSize: isSmallScreen ? 20 : 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontSize: isSmallScreen ? 11 : 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportStatisticsContent({bool inner = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!inner)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_buildSectionHeader('Report Statistics')],
          ),
        if (!inner) const SizedBox(height: 24),
        if (_isLoading)
          const Center(child: CircularProgressIndicator())
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Summary boxes - Responsive layout
              LayoutBuilder(
                builder: (context, constraints) {
                  final screenWidth = constraints.maxWidth;
                  final isSmallScreen = screenWidth < 600;
                  final crossAxisCount =
                      isSmallScreen
                          ? 2
                          : 5; // 2 columns on mobile, 5 on desktop

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SizedBox(
                          width:
                              isSmallScreen
                                  ? (screenWidth - 24) / 2
                                  : (screenWidth - 48) / 5,
                          child: _buildStatusBox(
                            title: 'Total Cases',
                            value: _statistics['total'] as int? ?? 0,
                            color: const Color(0xFF347928),
                            icon: Icons.cases_outlined,
                            screenWidth: screenWidth,
                          ),
                        ),
                        SizedBox(
                          width:
                              isSmallScreen
                                  ? (screenWidth - 24) / 2
                                  : (screenWidth - 48) / 5,
                          child: _buildStatusBox(
                            title: 'Pending',
                            value: _statistics['pending'] as int? ?? 0,
                            color: Colors.orange,
                            icon: Icons.pending_actions,
                            screenWidth: screenWidth,
                          ),
                        ),
                        SizedBox(
                          width:
                              isSmallScreen
                                  ? (screenWidth - 24) / 2
                                  : (screenWidth - 48) / 5,
                          child: _buildStatusBox(
                            title: 'Ongoing',
                            value: _statistics['ongoing'] as int? ?? 0,
                            color: Colors.blue,
                            icon: Icons.trending_up,
                            screenWidth: screenWidth,
                          ),
                        ),
                        SizedBox(
                          width:
                              isSmallScreen
                                  ? (screenWidth - 24) / 2
                                  : (screenWidth - 48) / 5,
                          child: _buildStatusBox(
                            title: 'Resolved',
                            value: _statistics['resolved'] as int? ?? 0,
                            color: Colors.green,
                            icon: Icons.check_circle_outline,
                            screenWidth: screenWidth,
                          ),
                        ),
                        SizedBox(
                          width:
                              isSmallScreen
                                  ? (screenWidth - 24) / 2
                                  : (screenWidth - 48) / 5,
                          child: _buildStatusBox(
                            title: 'Cancelled',
                            value: _statistics['cancelled'] as int? ?? 0,
                            color: Colors.red,
                            icon: Icons.cancel_outlined,
                            screenWidth: screenWidth,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              // Case Type Section
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cases by Type',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(height: 300, child: _buildCasesByTypePieChart()),
                    const SizedBox(height: 24),
                    _buildCasesByTypeTable(),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Case Status Section
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cases by Status',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 300,
                      child: _buildCasesByStatusColumnChart(),
                    ),
                    const SizedBox(height: 24),
                    _buildCasesByStatusTable(),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildDistributionStatisticsContent({bool inner = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!inner) _buildSectionHeader('Distribution Statistics'),
        if (!inner) const SizedBox(height: 24),
        if (_isLoading)
          const Center(child: CircularProgressIndicator())
        else
          Column(
            children: [
              _buildDistributionSummaryCards(),
              const SizedBox(height: 24),
              _buildRankings(),
              const SizedBox(height: 24),
              _buildSupportTypePieChart(),
              const SizedBox(height: 16),
              _buildSupportTypeTable(),
            ],
          ),
      ],
    );
  }

  Widget _buildDistributionSummaryCards() {
    final weeklyTotal =
        int.tryParse(
          _distributionStatistics['weekly_total']?.toString() ?? '0',
        ) ??
        0;
    final monthlyTotal =
        int.tryParse(
          _distributionStatistics['monthly_total']?.toString() ?? '0',
        ) ??
        0;
    final yearlyTotal =
        int.tryParse(
          _distributionStatistics['yearly_total']?.toString() ?? '0',
        ) ??
        0;

    return Row(
      children: [
        Expanded(
          child: _buildSummaryCard(
            'This Week',
            weeklyTotal.toString(),
            Colors.blue[100] ?? Colors.blue,
            Colors.blue,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildSummaryCard(
            'This Month',
            monthlyTotal.toString(),
            Colors.green[100] ?? Colors.green,
            Colors.green,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildSummaryCard(
            'This Year',
            yearlyTotal.toString(),
            Colors.orange[100] ?? Colors.orange,
            Colors.orange,
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(
    String title,
    String value,
    Color backgroundColor,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: textColor,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBarangays() {
    final data = _distributionStatistics['top_barangays'] ?? [];
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;
    final headingFontSize = isSmallScreen ? 10.0 : 13.0;
    final dataFontSize = isSmallScreen ? 9.0 : 12.0;
    final columnSpacing = isSmallScreen ? 8.0 : 16.0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          double tableWidth = math.max(constraints.maxWidth, 320);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Top Barangays',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableWidth,
                  child: DataTable(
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
                      DataColumn(label: Text('Total Distributions')),
                      DataColumn(label: Text('Farmers Count')),
                    ],
                    rows: [
                      for (var barangay in data)
                        DataRow(
                          cells: [
                            DataCell(
                              Text(
                                barangay['name'] ?? '',
                                style: TextStyle(fontSize: dataFontSize),
                              ),
                            ),
                            DataCell(
                              Text(
                                '${barangay['total_distributions'] ?? 0}',
                                style: TextStyle(fontSize: dataFontSize),
                              ),
                            ),
                            DataCell(
                              Text(
                                '${barangay['farmers_count'] ?? 0}',
                                style: TextStyle(fontSize: dataFontSize),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRankings() {
    final topBarangays = _distributionStatistics['barangay_support'] ?? [];
    final activeDistributors =
        _distributionStatistics['active_distributors'] ?? [];
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Container(
            margin: EdgeInsets.only(right: isSmallScreen ? 0 : 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  spreadRadius: 0,
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFF347928),
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                  child: const Text(
                    'Top Barangays',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFFEB3B),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 300,
                  child: DataTable2(
                    headingRowColor: MaterialStateProperty.all(
                      const Color(0xFF347928),
                    ),
                    headingTextStyle: const TextStyle(color: Color(0xFFFFEB3B)),
                    columnSpacing: 12,
                    horizontalMargin: 12,
                    columns: [
                      DataColumn2(
                        label: const Text('Rank'),
                        size: ColumnSize.S,
                      ),
                      DataColumn2(
                        label: const Text('Barangay'),
                        size: ColumnSize.L,
                      ),
                      DataColumn2(
                        label: const Text('Farmers'),
                        size: ColumnSize.S,
                        numeric: true,
                      ),
                      DataColumn2(
                        label: const Text('Distributions'),
                        size: ColumnSize.M,
                        numeric: true,
                      ),
                    ],
                    rows: List.generate(
                      math.min(topBarangays.length, 5),
                      (index) => DataRow2(
                        cells: [
                          DataCell(Text('${index + 1}')),
                          DataCell(Text(topBarangays[index]['name'] ?? '')),
                          DataCell(
                            Text(
                              '${topBarangays[index]['farmers_count'] ?? 0}',
                            ),
                          ),
                          DataCell(
                            Text(
                              '${topBarangays[index]['total_distributions'] ?? 0}',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!isSmallScreen) const SizedBox(width: 16),
        Expanded(
          child: Container(
            margin: EdgeInsets.only(left: isSmallScreen ? 0 : 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  spreadRadius: 0,
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFF347928),
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                  child: const Text(
                    'Most Active Distributors',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFFEB3B),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 300,
                  child: DataTable2(
                    headingRowColor: MaterialStateProperty.all(
                      const Color(0xFF347928),
                    ),
                    headingTextStyle: const TextStyle(color: Color(0xFFFFEB3B)),
                    columnSpacing: 12,
                    horizontalMargin: 12,
                    columns: [
                      DataColumn2(
                        label: const Text('Rank'),
                        size: ColumnSize.S,
                      ),
                      DataColumn2(
                        label: const Text('Name'),
                        size: ColumnSize.L,
                      ),
                      DataColumn2(
                        label: const Text('Distributions'),
                        size: ColumnSize.M,
                        numeric: true,
                      ),
                    ],
                    rows: List.generate(
                      math.min(activeDistributors.length, 5),
                      (index) => DataRow2(
                        cells: [
                          DataCell(Text('${index + 1}')),
                          DataCell(
                            Text(activeDistributors[index]['name'] ?? ''),
                          ),
                          DataCell(
                            Text(
                              '${activeDistributors[index]['distributions'] ?? 0}',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSupportTypePieChart() {
    final data = List<Map<String, dynamic>>.from(
      _distributionStatistics['support_types'] ?? [],
    );

    final total = data.fold<double>(0, (double sum, Map<String, dynamic> type) {
      final count = type['count'];
      return sum + (count is num ? count.toDouble() : 0);
    });

    return Container(
      height: 300,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            spreadRadius: 0,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Support Type Distribution',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF347928),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child:
                total == 0
                    ? const Center(child: Text('No data available'))
                    : Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: PieChart(
                            PieChartData(
                              sections:
                                  data.asMap().entries.map((entry) {
                                    final type = entry.value;
                                    final value =
                                        (type['count'] ?? 0).toDouble();
                                    final percentage = (value / total * 100);
                                    return PieChartSectionData(
                                      color: _getSupportTypeColor(entry.key),
                                      value: value,
                                      title:
                                          '${percentage.toStringAsFixed(1)}%',
                                      radius: 100,
                                      titleStyle: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    );
                                  }).toList(),
                              centerSpaceRadius: 0,
                              sectionsSpace: 2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children:
                                data.asMap().entries.map((entry) {
                                  final type = entry.value;
                                  final value = (type['count'] ?? 0).toDouble();
                                  final percentage = (value / total * 100);
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            color: _getSupportTypeColor(
                                              entry.key,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '${type['type'] ?? ''} (${percentage.toStringAsFixed(1)}%)',
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                          ),
                        ),
                      ],
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildSupportTypeTable() {
    final data = _distributionStatistics['support_types'] ?? [];
    final total = data.fold<int>(
      0,
      (int sum, dynamic type) => sum + (type['count'] as int? ?? 0),
    );
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;
    final headingFontSize = isSmallScreen ? 10.0 : 13.0;
    final dataFontSize = isSmallScreen ? 9.0 : 12.0;
    final columnSpacing = isSmallScreen ? 8.0 : 16.0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          double tableWidth = math.max(constraints.maxWidth, 320);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: DataTable(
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
                  DataColumn(label: Text('Support Type')),
                  DataColumn(label: Text('Quantity')),
                  DataColumn(label: Text('Percentage')),
                ],
                rows: [
                  for (var type in data)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            type['type'] ?? '',
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${type['count'] ?? 0}',
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${total > 0 ? ((type['count'] ?? 0) / total * 100).toStringAsFixed(1) : 0}%',
                            style: TextStyle(fontSize: dataFontSize),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Color _getSupportTypeColor(int index) {
    final colors = [
      Colors.blue[400] ?? Colors.blue,
      const Color(0xFF347928), // Use our consistent green
      Colors.orange[400] ?? Colors.orange,
      Colors.purple[400] ?? Colors.purple,
      Colors.red[400] ?? Colors.red,
      Colors.teal[400] ?? Colors.teal,
    ];
    return colors[index % colors.length];
  }
}
