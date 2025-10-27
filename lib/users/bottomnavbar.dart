import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../services/notification_service.dart';
import '../mysql_auth_service.dart';
import 'cameraconnect.dart';
import 'fruits/banana.dart';
import 'fruits/papaya.dart';

class BottomNavBar extends StatefulWidget {
  final int selectedIndex;
  final Function(int) onItemTapped;
  final void Function(String, String, String, String, String)?
  onCameraSelection;

  const BottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onItemTapped,
    this.onCameraSelection,
  });

  @override
  BottomNavBarState createState() => BottomNavBarState();
}

class BottomNavBarState extends State<BottomNavBar> {
  List<dynamic> farms = [];
  List<dynamic> batches = [];
  List<dynamic> trees = [];
  final String apiUrl = 'https://harvesttogo.is-great.org/back';
  final _notificationService = NotificationService();

  @override
  void initState() {
    super.initState();
    fetchData();
    _notificationService.init();
  }

  @override
  void dispose() {
    // ✅ DON'T dispose NotificationService - it's a singleton used app-wide!
    // _notificationService.dispose(); // REMOVED
    super.dispose();
  }

  Future<void> fetchData() async {
    final userId = MySQLAuthService.userData?['user_id']?.toString();
    if (userId == null) {
      debugPrint('User ID is null - user may not be logged in');
      return;
    }

    try {
      final farmsResponse = await http.get(
        Uri.parse('$apiUrl/get/get_farm.php?user_id=$userId'),
        headers: {'Accept': 'application/json'},
      );
      final farmsData = json.decode(farmsResponse.body);
      setState(() {
        farms = farmsData;
      });

      final batchesResponse = await http.get(
        Uri.parse('$apiUrl/get/get_batch.php?user_id=$userId'),
        headers: {'Accept': 'application/json'},
      );
      final batchesData = json.decode(batchesResponse.body);
      setState(() {
        batches = batchesData;
      });

      final treesResponse = await http.get(
        Uri.parse('$apiUrl/get/get_tree.php?user_id=$userId'),
        headers: {'Accept': 'application/json'},
      );
      final treesData = json.decode(treesResponse.body);
      setState(() {
        trees = treesData;
      });
    } catch (e) {
      debugPrint('Error fetching data: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: kBottomNavigationBarHeight + 30,
      child: Stack(
        children: [
          // Bottom Navigation Bar
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: PhysicalModel(
              color: Colors.transparent,
              elevation: 8,
              child: BottomAppBar(
                notchMargin: 8,
                elevation: 0,
                shape: const CircularNotchedRectangle(),
                color: const Color(0xFF347928),
                child: SizedBox(
                  height: kBottomNavigationBarHeight,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.home,
                          color:
                              widget.selectedIndex == 0
                                  ? const Color(0xFFFCCD2A)
                                  : const Color(0xFFFFFBE6),
                        ),
                        onPressed: () => widget.onItemTapped(0),
                        splashColor: Colors.transparent,
                        highlightColor: Colors.transparent,
                        hoverColor: Colors.transparent,
                        focusColor: Colors.transparent,
                      ),
                      IconButton(
                        icon: Stack(
                          children: [
                            Text(
                              '₱',
                              style: TextStyle(
                                fontSize: 24,
                                color:
                                    widget.selectedIndex == 1
                                        ? const Color(0xFFFCCD2A)
                                        : const Color(0xFFFFFBE6),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (_notificationService.unreadCount > 0)
                              Positioned(
                                right: -8,
                                top: -8,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.red,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 16,
                                    minHeight: 16,
                                  ),
                                  child: Text(
                                    _notificationService.unreadCount > 99
                                        ? '99+'
                                        : _notificationService.unreadCount
                                            .toString(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        onPressed: () => widget.onItemTapped(1),
                        splashColor: Colors.transparent,
                        highlightColor: Colors.transparent,
                        hoverColor: Colors.transparent,
                        focusColor: Colors.transparent,
                      ),
                      const SizedBox(width: 90),
                      IconButton(
                        icon: Icon(
                          Icons.grass,
                          color:
                              widget.selectedIndex == 2
                                  ? const Color(0xFFFCCD2A)
                                  : const Color(0xFFFFFBE6),
                        ),
                        onPressed: () => widget.onItemTapped(2),
                        splashColor: Colors.transparent,
                        highlightColor: Colors.transparent,
                        hoverColor: Colors.transparent,
                        focusColor: Colors.transparent,
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.person,
                          color:
                              widget.selectedIndex == 3
                                  ? const Color(0xFFFCCD2A)
                                  : const Color(0xFFFFFBE6),
                        ),
                        onPressed: () => widget.onItemTapped(3),
                        splashColor: Colors.transparent,
                        highlightColor: Colors.transparent,
                        hoverColor: Colors.transparent,
                        focusColor: Colors.transparent,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Camera Button
          Positioned(
            bottom: 30,
            left: 0,
            right: 0,
            child: Center(
              child: FloatingActionButton(
                heroTag: 'bottomnav_scan',
                backgroundColor: const Color(0xFFFCCD2A),
                elevation: 0,
                shape: const CircleBorder(),
                onPressed: () async {
                  final userId =
                      MySQLAuthService.userData?['user_id']?.toString();
                  if (userId == null) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please log in first')),
                      );
                    }
                    return;
                  }

                  try {
                    // Fetch farms for the current user
                    final response = await http.get(
                      Uri.parse(
                        'https://harvesttogo.is-great.org/back/get/get_farm.php?user_id=$userId',
                      ),
                    );

                    if (!context.mounted) return;

                    if (response.statusCode == 200) {
                      final farmsData = json.decode(response.body) as List;

                      // Show the camera connect dialog with initial farms data
                      showDialog(
                        context: context,
                        builder:
                            (BuildContext context) => CameraConnect(
                              initialFarms: farmsData,
                              initialBatches: const [],
                              initialTrees: const [],
                              onSelection: (
                                String fruitType,
                                String treeId,
                                String batchId,
                                String treeName,
                                String farmId,
                              ) async {
                                debugPrint('Selected fruit: $fruitType');
                                debugPrint('Tree ID: $treeId');
                                debugPrint('Batch ID: $batchId');
                                debugPrint('Tree Name: $treeName');
                                debugPrint('Farm ID: $farmId');

                                Navigator.pop(context); // Close the dialog

                                switch (fruitType.toLowerCase()) {
                                  case 'banana':
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (context) => BananaPage(
                                              treeId: treeId,
                                              batchId: batchId,
                                              treeName: treeName,
                                              farmId: farmId,
                                            ),
                                      ),
                                    );
                                    break;
                                  case 'papaya':
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (context) => PapayaPage(
                                              treeId: treeId,
                                              batchId: batchId,
                                              treeName: treeName,
                                              farmId: farmId,
                                            ),
                                      ),
                                    );
                                    break;
                                  default:
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Unsupported fruit type: $fruitType',
                                        ),
                                      ),
                                    );
                                }
                              },
                            ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to fetch farms')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  child: Image.asset(
                    'assets/scanner_icon.png',
                    width: 32,
                    height: 32,
                    color: Colors.black87,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
