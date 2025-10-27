import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class PeriodFilter extends StatefulWidget {
  final Function(
    String period,
    String year,
    String month,
    String week,
    String source,
    String fruitType,
    String barangay,
  )
  onFilterChanged;
  final String initialPeriod;
  final String initialYear;
  final String initialMonth;
  final String initialWeek;
  final String source;
  final String initialFruitType;

  const PeriodFilter({
    Key? key,
    required this.onFilterChanged,
    required this.source,
    this.initialPeriod = 'monthly',
    this.initialYear = '',
    this.initialMonth = '',
    this.initialWeek = '',
    this.initialFruitType = 'all',
  }) : super(key: key);

  @override
  State<PeriodFilter> createState() => _PeriodFilterState();
}

class _PeriodFilterState extends State<PeriodFilter> {
  Widget _buildSearchableBarangayDropdown() {
    return DropdownButtonFormField<String>(
      value: _selectedBarangay,
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
        ),
      ),
      isExpanded: true,
      menuMaxHeight: 200, // Show approximately 5 items
      items:
          _barangays.map((String barangay) {
            return DropdownMenuItem<String>(
              value: barangay,
              child: Text(barangay),
            );
          }).toList(),
      onChanged: (String? value) {
        if (value != null) {
          setState(() {
            _selectedBarangay = value;
          });
          _notifyFilterChanged();
        }
      },
    );
  }

  List<String> _barangays = [];
  String? _selectedBarangay;
  final TextEditingController _barangayController = TextEditingController();
  late String _selectedPeriod;
  late String _selectedYear;
  late String _selectedMonth;
  late String _selectedFruitType;

  final List<String> _periods = ['monthly', 'yearly'];
  final List<String> _fruitTypes = ['all', 'banana', 'papaya'];
  final List<String> _years = List.generate(
    10,
    (index) => (DateTime.now().year - 5 + index).toString(),
  );
  final List<Map<String, String>> _months = List.generate(
    12,
    (index) => {
      'number': (index + 1).toString().padLeft(2, '0'),
      'name': DateFormat('MMMM').format(DateTime(2025, index + 1)),
    },
  );

  @override
  void initState() {
    super.initState();
    _selectedPeriod = widget.initialPeriod;
    _selectedFruitType = widget.initialFruitType;

    // Initialize year
    final currentYear = DateTime.now().year.toString();
    _selectedYear =
        widget.initialYear.isEmpty ? currentYear : widget.initialYear;
    if (!_years.contains(_selectedYear)) {
      _years.add(_selectedYear);
      _years.sort((a, b) => b.compareTo(a));
    }

    // Initialize month
    _selectedMonth =
        widget.initialMonth.isEmpty
            ? DateTime.now().month.toString().padLeft(2, '0')
            : widget.initialMonth;

    _fetchBarangays();
  }

  @override
  void dispose() {
    _barangayController.dispose();
    super.dispose();
  }

  void _fetchBarangays() async {
    try {
      final response = await http.get(
        Uri.parse('https://harvesttogo.is-great.org/back/get/get_barangays.php'),
      );
      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        if (jsonData['success'] == true &&
            jsonData['data'] != null &&
            jsonData['data'].isNotEmpty) {
          final barangayList = List<String>.from(
            jsonData['data'].map((b) => b['barangay_name'] as String),
          );
          setState(() {
            _barangays = ['All', ...barangayList]; // Add 'All' option
            // Set initial selected barangay if not set
            if (_selectedBarangay == null && _barangays.isNotEmpty) {
              _selectedBarangay = 'All';
            }
          });
          return;
        }
      }
    } catch (e) {
      debugPrint('Error fetching barangays: $e');
    }
    // Only fallback if fetch fails or no barangays returned
    setState(() {
      _barangays = ['All'];
      if (_selectedBarangay == null) {
        _selectedBarangay = 'All';
      }
    });
  }

  void _notifyFilterChanged() {
    // Always pass month as a number string (no leading zero)
    String monthNumber = _selectedMonth;
    if (monthNumber.length > 1 && monthNumber.startsWith('0')) {
      monthNumber = int.parse(monthNumber).toString();
    }
    widget.onFilterChanged(
      _selectedPeriod,
      _selectedYear,
      monthNumber,
      '', // Week removed
      widget.source,
      _selectedFruitType,
      _selectedBarangay ?? 'All',
    );
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Color(0xFF347928), width: 1.5),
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
          Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Text(
              'Period Filter',
              style: TextStyle(
                fontSize: screenWidth < 400 ? 16 : 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF347928),
              ),
            ),
          ),
          // Responsive filter row that expands to container width
          Row(
            children: [
              Expanded(
                flex: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Time Period',
                      style: TextStyle(
                        fontSize: screenWidth < 600 ? 11 : 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _selectedPeriod,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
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
                            width: 2,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFF347928),
                            width: 2,
                          ),
                        ),
                      ),
                      menuMaxHeight: 200,
                      items:
                          _periods.map((String period) {
                            return DropdownMenuItem<String>(
                              value: period,
                              child: Text(
                                period[0].toUpperCase() + period.substring(1),
                              ),
                            );
                          }).toList(),
                      onChanged: (String? value) {
                        if (value != null) {
                          setState(() {
                            _selectedPeriod = value;
                          });
                          _notifyFilterChanged();
                        }
                      },
                    ),
                  ],
                ),
              ),
              // Show Barangay dropdown for shot, harvest, sales, and report (not for monitor)
              if (widget.source != 'monitor') ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Barangay',
                        style: TextStyle(
                          fontSize: screenWidth < 600 ? 11 : 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildSearchableBarangayDropdown(),
                    ],
                  ),
                ),
              ],
              // Show Barangay dropdown for monitor only
              if (widget.source == 'monitor') ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Barangay',
                        style: TextStyle(
                          fontSize: screenWidth < 600 ? 11 : 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildSearchableBarangayDropdown(),
                    ],
                  ),
                ),
              ],
              // Show Fruit Type dropdown for shot, harvest and sales (not for monitor or report)
              if (widget.source != 'monitor' && widget.source != 'report') ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Fruit Type',
                        style: TextStyle(
                          fontSize: screenWidth < 600 ? 11 : 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _selectedFruitType,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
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
                              width: 2,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: Color(0xFF347928),
                              width: 2,
                            ),
                          ),
                        ),
                        menuMaxHeight: 200,
                        items:
                            _fruitTypes.map((String type) {
                              return DropdownMenuItem<String>(
                                value: type,
                                child: Text(
                                  type[0].toUpperCase() + type.substring(1),
                                ),
                              );
                            }).toList(),
                        onChanged: (String? value) {
                          if (value != null) {
                            setState(() {
                              _selectedFruitType = value;
                            });
                            _notifyFilterChanged();
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          if (_selectedPeriod == 'yearly')
            _buildYearSelectorRow(screenWidth)
          else if (_selectedPeriod == 'monthly')
            _buildMonthlySelectorsRow(screenWidth),
        ],
      ),
    );
  }

  Widget _buildYearSelectorRow(double screenWidth) {
    return Row(
      children: [Flexible(fit: FlexFit.loose, child: _buildYearDropdown())],
    );
  }

  Widget _buildMonthlySelectorsRow(double screenWidth) {
    return Row(
      children: [
        Flexible(fit: FlexFit.loose, child: _buildYearDropdown()),
        const SizedBox(width: 16),
        Flexible(fit: FlexFit.loose, child: _buildMonthDropdown()),
      ],
    );
  }

  Widget _buildYearDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Year',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _selectedYear,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
            ),
          ),
          items:
              _years.map((String year) {
                return DropdownMenuItem<String>(value: year, child: Text(year));
              }).toList(),
          onChanged: (String? value) {
            if (value != null) {
              setState(() {
                _selectedYear = value;
              });
              _notifyFilterChanged();
            }
          },
        ),
      ],
    );
  }

  Widget _buildMonthDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Month',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _selectedMonth,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
            ),
          ),
          items:
              _months.map((month) {
                return DropdownMenuItem<String>(
                  value: month['number'],
                  child: Text(month['name']!),
                );
              }).toList(),
          onChanged: (String? value) {
            if (value != null) {
              setState(() {
                _selectedMonth = value;
              });
              _notifyFilterChanged();
            }
          },
        ),
      ],
    );
  }
}
