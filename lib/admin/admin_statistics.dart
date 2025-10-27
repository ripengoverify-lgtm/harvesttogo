import 'package:flutter/material.dart';
import '../header_section.dart';
import 'harvest_rankings.dart';
import 'statistics.dart';

class AdminStatisticsPage extends StatefulWidget {
  final int initialTab;

  const AdminStatisticsPage({
    super.key,
    this.initialTab = 0,
  });

  @override
  AdminStatisticsPageState createState() => AdminStatisticsPageState();
}

class AdminStatisticsPageState extends State<AdminStatisticsPage> with SingleTickerProviderStateMixin {
  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
    _tabController!.addListener(() {
      setState(() {});
    });
  }

  void _loadComparisonData() {
    // TODO: Implement your data loading logic here if needed.
  }

  @override
  void didUpdateWidget(covariant AdminStatisticsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab && _tabController != null) {
      _tabController!.animateTo(widget.initialTab);
    }
    _loadComparisonData();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Widget _buildTabs() {
    const selectedBgColor = Color(0xFF347928); // Green
    const selectedTextColor = Color(0xFFFCCD2A); // Yellow
    const unselectedBgColor = Colors.white;
    const unselectedTextColor = Color(0xFF347928); // Green
    
    return Container(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _tabController?.animateTo(0),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                decoration: BoxDecoration(
          color: _tabController?.index == 0 
            ? selectedBgColor
            : unselectedBgColor,
                  border: Border.all(
                    color: _tabController?.index == 0 
                        ? selectedTextColor
                        : selectedBgColor,
                    width: 2,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(8),
                    bottomLeft: Radius.circular(8),
                  ),
                ),
                child: Center(
                  child: Text(
                    'Harvest Rankings',
                    style: TextStyle(
                      color: _tabController?.index == 0 
                          ? selectedTextColor
                          : unselectedTextColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => _tabController?.animateTo(1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                decoration: BoxDecoration(
                  color: _tabController?.index == 1
                      ? selectedBgColor
                      : unselectedBgColor,
                  border: Border.all(
                    color: _tabController?.index == 1 
                        ? selectedTextColor
                        : selectedBgColor,
                    width: 2,
                  ),
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(8),
                    bottomRight: Radius.circular(8),
                  ),
                ),
                child: Center(
                  child: Text(
                    'Statistics',
                    style: TextStyle(
                      color: _tabController?.index == 1 
                          ? selectedTextColor
                          : unselectedTextColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(0),
        child: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: const Color(0xFF347928),
          centerTitle: true,
          elevation: 0,
        ),
      ),
      body: Column(
        children: [
          const HeaderSection(title: 'Statistics'),
          _buildTabs(),
          Expanded(
            child: Container(
              color: Colors.transparent,
              child: TabBarView(
                controller: _tabController!,
                children: [
                  // Harvest Rankings Tab
                  HarvestRankingsSection(
                    selectedPeriod: 'monthly',
                    selectedFruit: 'all',  // Adding back the required parameter
                    selectedYear: DateTime.now().year.toString(),
                    selectedMonth: DateTime.now().month.toString(),
                    selectedWeek: '1',
                  ),
                  // Statistics Tab
                  StatisticsContent(
                    selectedPeriod: 'monthly',
                    selectedYear: DateTime.now().year.toString(),
                    selectedMonth: DateTime.now().month.toString(),
                    selectedWeek: '1',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
