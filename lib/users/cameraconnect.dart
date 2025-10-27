import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../mysql_auth_service.dart';
import 'fruits/banana.dart';
import 'fruits/papaya.dart';

class CameraConnect extends StatefulWidget {
  final List<dynamic> initialFarms;
  final List<dynamic> initialBatches;
  final List<dynamic> initialTrees;
  final Function(String, String, String, String, String) onSelection;
  final String? selectedFruitType;

  const CameraConnect({
    super.key,
    required this.initialFarms,
    required this.initialBatches,
    required this.initialTrees,
    required this.onSelection,
    this.selectedFruitType,
  });

  @override
  CameraConnectState createState() => CameraConnectState();
}

class CameraConnectState extends State<CameraConnect> {
  late List<dynamic> farms;
  late List<dynamic> batches;
  late List<dynamic> trees;
  String? infoMessage;
  String? selectedFruit;
  String? selectedFarmId;
  String? selectedBatchId;
  String? selectedTreeId;
  final String apiUrl = 'https://harvesttogo.is-great.org/back';

  @override
  void initState() {
    super.initState();
    farms = widget.initialFarms;
    batches = widget.initialBatches;
    trees = widget.initialTrees;
    selectedFruit = widget.selectedFruitType;
  }

  // Helper method for input decoration
  InputDecoration _getInputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF347928)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF347928)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final dialogWidth = screenSize.width * (screenSize.width > 600 ? 0.5 : 0.9);
    const textStyle = TextStyle(color: Color(0xFF347928));

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: Color(0xFF347928), width: 2),
      ),
      child: SingleChildScrollView(
        child: Container(
          width: dialogWidth,
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              const Text(
                'Enter Fruit Directory',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF347928),
                  decoration: TextDecoration.underline,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              // Fruit Selection Dropdown
              DropdownButtonFormField<String>(
                value: selectedFruit,
                decoration: InputDecoration(
                  labelText: 'Select Fruit',
                  labelStyle: const TextStyle(color: Color(0xFF347928)),
                  enabledBorder: OutlineInputBorder(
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
                style: const TextStyle(color: Color(0xFF347928)),
                dropdownColor: Colors.white,
                items: const [
                  DropdownMenuItem(
                    value: 'Banana',
                    child: Text(
                      'Banana',
                      style: TextStyle(color: Color(0xFF347928)),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'Papaya',
                    child: Text(
                      'Papaya',
                      style: TextStyle(color: Color(0xFF347928)),
                    ),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    selectedFruit = value;
                    selectedFarmId = null;
                    selectedBatchId = null;
                    selectedTreeId = null;
                    infoMessage = null;
                  });
                },
              ),
              const SizedBox(height: 16),

              // Farm Selection Dropdown
              if (selectedFruit != null) ...[
                DropdownButtonFormField<String>(
                  value: selectedFarmId,
                  decoration: _getInputDecoration('Select Farm'),
                  style: textStyle,
                  dropdownColor: Colors.white,
                  items:
                      farms.map((farm) {
                        return DropdownMenuItem(
                          value: farm['farm_id'].toString(),
                          child: Text(
                            farm['farm_name'].toString(),
                            style: const TextStyle(color: Color(0xFF347928)),
                          ),
                        );
                      }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        selectedFarmId = value;
                        selectedBatchId = null;
                        selectedTreeId = null;
                        infoMessage = null;
                      });
                      fetchBatchesForFarm(value, selectedFruit!);
                    }
                  },
                ),
                const SizedBox(height: 16),

                // Batch Selection Dropdown
                if (selectedFarmId != null) ...[
                  DropdownButtonFormField<String>(
                    value: selectedBatchId,
                    decoration: _getInputDecoration('Select Batch'),
                    style: textStyle,
                    dropdownColor: Colors.white,
                    items:
                        batches.map((batch) {
                          return DropdownMenuItem(
                            value: batch['batch_id'].toString(),
                            child: Text(batch['name'].toString()),
                          );
                        }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          selectedBatchId = value;
                          selectedTreeId = null;
                          infoMessage = null;
                        });
                        fetchTreesForBatch(value);
                      }
                    },
                  ),
                  const SizedBox(height: 16),

                  // Tree Selection Dropdown
                  if (selectedBatchId != null) ...[
                    DropdownButtonFormField<String>(
                      value: selectedTreeId,
                      decoration: _getInputDecoration('Select Tree'),
                      style: textStyle,
                      dropdownColor: Colors.white,
                      items:
                          trees.map((tree) {
                            return DropdownMenuItem(
                              value: tree['tree_id'].toString(),
                              child: Text(
                                tree['tree_name'].toString(),
                                style: const TextStyle(
                                  color: Color(0xFF347928),
                                ),
                              ),
                            );
                          }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            selectedTreeId = value;
                            infoMessage = null;
                          });
                        }
                      },
                    ),
                  ],
                ],
              ],

              // Info Message
              if (infoMessage != null) ...[
                const SizedBox(height: 16),
                Text(infoMessage!, style: const TextStyle(color: Colors.red)),
              ],

              const SizedBox(height: 24),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF347928),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFFFCCD2A),
                        width: 2,
                      ),
                    ),
                    child: ElevatedButton(
                      onPressed:
                          selectedFruit != null &&
                                  selectedFarmId != null &&
                                  selectedBatchId != null &&
                                  selectedTreeId != null
                              ? () async {
                                // Get tree name before navigation
                                final treeName =
                                    trees
                                        .firstWhere(
                                          (t) =>
                                              t['tree_id'].toString() ==
                                              selectedTreeId,
                                        )['tree_name']
                                        .toString();

                                // Close dialog first
                                Navigator.of(context).pop();

                                // Add a small delay to ensure dialog is closed
                                await Future.delayed(
                                  const Duration(milliseconds: 100),
                                );

                                // Navigate to the appropriate page based on fruit type
                                if (!context.mounted) return;

                                if (selectedFruit!.toLowerCase() == 'banana') {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) => BananaPage(
                                            treeId: selectedTreeId!,
                                            batchId: selectedBatchId!,
                                            treeName: treeName,
                                            farmId: selectedFarmId!,
                                          ),
                                    ),
                                  );
                                } else if (selectedFruit!.toLowerCase() ==
                                    'papaya') {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) => PapayaPage(
                                            treeId: selectedTreeId!,
                                            batchId: selectedBatchId!,
                                            treeName: treeName,
                                            farmId: selectedFarmId!,
                                          ),
                                    ),
                                  );
                                }
                              }
                              : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF347928),
                        foregroundColor: const Color(0xFFFCCD2A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 12,
                        ),
                      ),
                      child: const Text(
                        'Select',
                        style: TextStyle(
                          fontSize: 16,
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
      ),
    );
  }

  // Start of data fetching methods
  Future<void> fetchBatchesForFarm(String farmId, String fruit) async {
    try {
      final userId = MySQLAuthService.userData?['user_id']?.toString();
      if (userId == null) {
        debugPrint('User ID is null - user may not be logged in');
        return;
      }
      final response = await http.get(
        Uri.parse('$apiUrl/get/get_batch.php?farm_id=$farmId&user_id=$userId'),
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        debugPrint('Batch response: $data');

        if (data['success']) {
          if (data['batches'] != null && data['batches'].isNotEmpty) {
            final newBatches = List<Map<String, dynamic>>.from(
              data['batches'].where((batch) => batch['is_harvested'] != 1),
            );
            if (newBatches.isEmpty) {
              debugPrint('No unharvested batches found');
            }
            setState(() => batches = newBatches);
            debugPrint('Fetched ${batches.length} unharvested batches');
          } else {
            debugPrint('No batches data in response');
            setState(() => batches = []);
          }
        } else {
          debugPrint('API returned error: ${data['error'] ?? 'Unknown error'}');
          setState(() => batches = []);
        }
      } else {
        debugPrint('Failed to fetch batches: ${response.statusCode}');
        setState(() => batches = []);
      }
    } catch (e) {
      debugPrint('Error fetching batches: $e');
      setState(() => batches = []);
    } finally {
      if (batches.isEmpty) {
        final farmName =
            farms.firstWhere(
              (farm) => farm['farm_id'].toString() == farmId,
              orElse: () => {'farm_name': 'selected farm'},
            )['farm_name'];
        setState(() {
          infoMessage =
              'No active batches were found in $farmName for ${fruit.toLowerCase()}. Please add a batch first to continue.';
        });
      } else {
        setState(() {
          infoMessage = null;
        });
      }
    }
  }

  Future<void> fetchTreesForBatch(String batchId) async {
    try {
      final userId = MySQLAuthService.userData?['user_id']?.toString();
      if (userId == null) {
        debugPrint('User ID is null - user may not be logged in');
        return;
      }
      debugPrint('Fetching trees for Batch ID: $batchId');

      final response = await http.get(
        Uri.parse('$apiUrl/get/get_tree.php?batch_id=$batchId&user_id=$userId'),
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        debugPrint('Tree response: $data');

        if (data['success']) {
          if (data['data'] != null && data['data'].isNotEmpty) {
            final treeList = List<Map<String, dynamic>>.from(data['data']);
            if (treeList.isEmpty) {
              debugPrint('No trees found in response data');
            }
            setState(() => trees = treeList);
            debugPrint('Fetched ${trees.length} trees');
          } else {
            debugPrint('No tree data in response');
            setState(() => trees = []);
          }
        } else {
          debugPrint('API returned error: ${data['error'] ?? 'Unknown error'}');
          setState(() => trees = []);
        }
      } else {
        debugPrint('Failed to fetch trees: ${response.statusCode}');
        setState(() => trees = []);
      }
    } catch (e) {
      debugPrint('Error fetching trees: $e');
      setState(() {
        trees = [];
      });
    } finally {
      if (trees.isEmpty && mounted) {
        final batchName =
            batches.firstWhere(
              (batch) => batch['batch_id'].toString() == batchId,
              orElse: () => {'name': 'selected batch'},
            )['name'];
        setState(() {
          infoMessage =
              'No trees were found in batch "$batchName". Please add trees to this batch to continue.';
        });
      } else if (mounted) {
        setState(() {
          infoMessage = null;
        });
      }
    }
  }

  // Method to force a complete state refresh
  void refreshState() {
    if (mounted) {
      setState(() {
        // Force update UI
      });
    }
  }

  // Helper method to ensure a list is returned
  List<dynamic> ensureList(dynamic data) {
    if (data == null) {
      return [];
    } else if (data is List) {
      return data;
    } else if (data is Map) {
      return [data];
    } else {
      debugPrint('Unknown data type: ${data.runtimeType}');
      return [];
    }
  }

  Future<void> insertData(
    String fruit,
    String farmId,
    String batchId,
    String treeId,
  ) async {
    await http.post(
      Uri.parse('$apiUrl/insert.php'),
      body: {
        'fruit': fruit,
        'farm_id': farmId,
        'batch_id': batchId,
        'tree_id': treeId,
      },
    );
  }
}
