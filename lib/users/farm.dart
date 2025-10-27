import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../mysql_auth_service.dart';
import 'batches.dart';
import 'trees.dart';
import '../header_section_no_logo.dart'; // <-- Import HeaderSection

class FarmPage extends StatefulWidget {
  final String fruitName;
  const FarmPage({super.key, required this.fruitName});

  @override
  State<FarmPage> createState() => _FarmPageState();
}

class _FarmPageState extends State<FarmPage> {
  List<dynamic> farms = [];
  Map<String, List<dynamic>> farmBatches = {}; // farm_id -> batches
  Set<String> expandedFarms = {}; // Track expanded farm cards
  Set<String> farmsReadyToDelete = {}; // Add this to your _FarmPageState
  final String apiUrl = 'https://harvesttogo.is-great.org/back';

  @override
  void initState() {
    super.initState();
    _loadFarms();
    farmBatches.clear(); // <-- Add this line to clear cached batches
    expandedFarms.clear(); // <-- Optionally collapse all farms
  }

  Future<void> _loadFarms() async {
    try {
      final userId = MySQLAuthService.userData!['user_id'];
      debugPrint(
        'Loading farms for user: $userId, Fruit: ${widget.fruitName}',
      ); // Debug print

      String url = '$apiUrl/get/get_farm.php?user_id=$userId';

      // If a specific fruit is selected, add it to the query
      if (widget.fruitName.isNotEmpty) {
        int fruitId = 0;
        if (widget.fruitName == 'Banana') {
          fruitId = 1;
        } else if (widget.fruitName == 'Papaya') {
          fruitId = 3;
        }

        if (fruitId > 0) {
          url += '&fruit=$fruitId';
        }
      }

      debugPrint('API URL: $url'); // Debug print

      final response = await http.get(Uri.parse(url));

      debugPrint('Response status: ${response.statusCode}'); // Debug print
      debugPrint('Response body: ${response.body}'); // Debug print

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          farms = data;
        });
      } else {
        setState(() {
          farms = [];
        });
      }
    } catch (e) {
      debugPrint('Error loading farms: $e');
      setState(() {
        farms = [];
      });
    }
  }

  // Helper function to convert fruit name to int for API calls
  int fruitNameToInt(String fruitName) {
    switch (fruitName.toLowerCase()) {
      case 'banana':
        return 1;
      case 'papaya':
        return 3;
      default:
        return 1; // Default to banana
    }
  }

  Future<void> _loadBatchesForFarm(String farmId) async {
    // If no fruit is selected, use default
    final fruitName = widget.fruitName.isEmpty ? 'banana' : widget.fruitName;
    final fruitInt = fruitNameToInt(fruitName);
    final userId = MySQLAuthService.userData!['user_id'];

    debugPrint(
      'Loading batches for Farm: $farmId, Fruit: $fruitName (ID: $fruitInt)',
    );

    final response = await http.get(
      Uri.parse(
        '$apiUrl/get/get_batch.php?fruit=$fruitInt&farm_id=$farmId&user_id=$userId',
      ),
    );
    debugPrint(
      'API response for farm $farmId: ${response.body}',
    ); // <-- Add this
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      setState(() {
        farmBatches[farmId] = decoded['batches'] ?? [];
      });
    } else {
      setState(() {
        farmBatches[farmId] = [];
      });
    }
  }

  Future<void> _addFarm() async {
    final controller = TextEditingController();
    final farmName = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 32,
              vertical: 32,
            ),
            titlePadding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
            contentPadding: const EdgeInsets.fromLTRB(28, 18, 28, 8),
            actionsPadding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SizedBox(height: 8),
                Text(
                  'New Farm',
                  style: TextStyle(
                    color: Color(0xFF347928),
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                  ),
                ),
                SizedBox(height: 6),
                Divider(color: Color(0xFF347928), thickness: 1.5, height: 1),
                SizedBox(height: 8),
              ],
            ),
            content: TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: 'Enter farm name',
                filled: true,
                fillColor: Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(
                    color: Color(0xFF347928),
                    width: 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(
                    color: Color(0xFF347928),
                    width: 1,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
              ),
              style: const TextStyle(fontSize: 17),
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Color(0xFF347928),
                  side: const BorderSide(color: Color(0xFF347928), width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel', style: TextStyle(fontSize: 16)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Color(0xFF347928),
                  foregroundColor: Color(0xFFFFEB3B),
                  side: const BorderSide(color: Color(0xFFFFEB3B), width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('Create', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
    );

    if (farmName != null && farmName.isNotEmpty) {
      final userId = MySQLAuthService.userData!['user_id'];
      final response = await http.post(
        Uri.parse('$apiUrl/add/add_farm.php'),
        body: {'farm_name': farmName, 'user_id': userId.toString()},
      );
      final result = json.decode(response.body);
      if (result['success']) {
        _loadFarms();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Farm added successfully'),
              backgroundColor: Color(0xFF347928),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 3),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to add farm: ${result['error']}')),
          );
        }
      }
    }
  }

  Future<void> _renameFarm(
    String farmId,
    String currentName, {
    String? newNameParam,
  }) async {
    String? newName = newNameParam;

    // Only show dialog if newNameParam is not provided
    if (newName == null) {
      final controller = TextEditingController(text: currentName);
      newName = await showDialog<String>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Rename Farm'),
              content: TextField(
                controller: controller,
                decoration: const InputDecoration(
                  hintText: 'Enter new farm name',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed:
                      () => Navigator.pop(context, controller.text.trim()),
                  child: const Text('Rename'),
                ),
              ],
            ),
      );
    }

    if (newName != null && newName.isNotEmpty && newName != currentName) {
      final response = await http.post(
        Uri.parse('$apiUrl/edit/edit_farm.php'), // <-- changed here
        body: {'farm_id': farmId, 'farm_name': newName}, // use 'farm_name' key
      );
      final result = json.decode(response.body);
      if (result['success']) {
        _loadFarms();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Farm edited successfully')),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to rename farm: ${result['error']}'),
            ),
          );
        }
      }
    }
  }

  void _showHelpModal() {
    showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 32,
              vertical: 32,
            ),
            titlePadding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
            contentPadding: const EdgeInsets.fromLTRB(28, 18, 28, 8),
            actionsPadding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SizedBox(height: 8),
                Text(
                  'About this page',
                  style: TextStyle(
                    color: Color(0xFF347928),
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                  ),
                ),
                SizedBox(height: 6),
                Divider(color: Color(0xFF347928), thickness: 1.5, height: 1),
                SizedBox(height: 8),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'This page lets you view, add, edit, and delete farms for all fruits. Each farm can contain multiple batches; tap a farm to view its batches. Use the + button to add a new farm. Long-press to rename or swipe to delete when expanded.',
                    style: TextStyle(
                      color: Color(0xFF347928),
                      fontFamily: 'Roboto',
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF347928),
                  side: const BorderSide(color: Color(0xFF347928), width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFFFEB3B),
                    width: 1.5,
                  ),
                  color: const Color(0xFF347928),
                ),
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Got it',
                    style: TextStyle(
                      color: Color(0xFFFFEB3B),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
    );
  }

  Future<void> _deleteFarm(String farmId) async {
    final response = await http.post(
      Uri.parse('$apiUrl/delete/delete_farm.php'),
      body: {'farm_id': farmId},
    );
    final result = json.decode(response.body);
    if (result['success']) {
      _loadFarms();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Farm deleted successfully')),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Problem: ${result['error']}')));
      }
    }
  }

  void _onBatchTap(Map<String, dynamic> batch) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => TreesPage(
              batchId: batch['batch_id'].toString(),
              batchName: batch['name'],
              farmId: batch['farm_id'].toString(), // <-- Pass farmId from batch
              fruitId:
                  batch['fruit'] is int
                      ? batch['fruit']
                      : int.tryParse(batch['fruit'].toString()) ??
                          0, // <-- Pass fruitId from batch
            ),
      ),
    );
  }

  void _onFarmTap(String farmId, String farmName) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => BatchListPage(
              fruitName: widget.fruitName,
              farmId: farmId, // <-- must be set here!
            ),
      ),
    );
    // Refresh farms and batches after returning
    _loadFarms();
    farmBatches.clear();
    expandedFarms.clear();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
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
        body: Stack(
          children: [
            SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      HeaderSectionNoLogo(
                        title:
                            widget.fruitName.isNotEmpty
                                ? "${widget.fruitName} Farms"
                                : "My Farms",
                      ),
                      Positioned(
                        left: 0,
                        top: 2,
                        child: IconButton(
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Color(0xFFFCCD2A),
                          ),
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                        ),
                      ),
                      // Help icon at top-right
                      Positioned(
                        right: 8,
                        top: 8,
                        child: GestureDetector(
                          onTap: () => _showHelpModal(),
                          child: Container(
                            width: 35,
                            height: 35,
                            decoration: BoxDecoration(
                              color: const Color(0xFF347928), // green fill
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFFCCD2A),
                                width: 2.5,
                              ), // yellow edge
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.12),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                '?',
                                style: TextStyle(
                                  color: Color(0xFFFCCD2A),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Description moved to help modal. Keep a small spacer here.
                  const SizedBox(height: 8),
                  farms.isEmpty
                      ? const Padding(
                        padding: EdgeInsets.only(top: 32.0),
                        child: Center(
                          child: Text('No farms yet. Tap + to add one.'),
                        ),
                      )
                      : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 0),
                        child: ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: farms.length,
                          itemBuilder: (context, index) {
                            final farm = farms[index];
                            final farmId = farm['farm_id'].toString();
                            final farmName = farm['farm_name'];
                            final batches = farmBatches[farmId];
                            final isExpanded = expandedFarms.contains(farmId);
                            return Dismissible(
                              key: Key(farmId),
                              direction:
                                  isExpanded
                                      ? DismissDirection.endToStart
                                      : DismissDirection.none,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                color: Colors.red,
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Icon(Icons.delete, color: Colors.white),
                                    SizedBox(width: 8),
                                    Text(
                                      'Delete',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              confirmDismiss: (direction) async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder:
                                      (context) => AlertDialog(
                                        title: const Text('Delete Farm'),
                                        content: Text(
                                          'Are you sure you want to delete "$farmName"?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed:
                                                () => Navigator.of(
                                                  context,
                                                ).pop(false),
                                            child: const Text('Cancel'),
                                          ),
                                          TextButton(
                                            onPressed:
                                                () => Navigator.of(
                                                  context,
                                                ).pop(true),
                                            child: const Text(
                                              'Delete',
                                              style: TextStyle(
                                                color: Colors.red,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                );
                                return confirm == true;
                              },
                              onDismissed: (direction) {
                                setState(() {
                                  farms.removeWhere(
                                    (f) => f['farm_id'].toString() == farmId,
                                  );
                                  expandedFarms.remove(farmId);
                                  farmBatches.remove(farmId);
                                  farmsReadyToDelete.remove(farmId);
                                });
                                _deleteFarm(farmId);
                              },
                              child: Card(
                                elevation: 6,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  children: [
                                    ListTile(
                                      title: Text(
                                        farmName,
                                        style: const TextStyle(
                                          color: Color(0xFF347928),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 18,
                                        ),
                                      ),
                                      trailing: SizedBox(
                                        width: 56,
                                        height: 48,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                          onTap: () {
                                            setState(() {
                                              if (isExpanded) {
                                                expandedFarms.remove(farmId);
                                              } else {
                                                expandedFarms.add(farmId);
                                                if (farmBatches[farmId] ==
                                                    null) {
                                                  _loadBatchesForFarm(farmId);
                                                }
                                              }
                                            });
                                          },
                                          child: Center(
                                            child: Icon(
                                              isExpanded
                                                  ? Icons.expand_less
                                                  : Icons.expand_more,
                                              color: const Color(0xFF347928),
                                            ),
                                          ),
                                        ),
                                      ),
                                      onTap: () => _onFarmTap(farmId, farmName),
                                      onLongPress: () async {
                                        final controller =
                                            TextEditingController(
                                              text: farmName,
                                            );
                                        final newName = await showDialog<
                                          String
                                        >(
                                          context: context,
                                          builder:
                                              (context) => AlertDialog(
                                                title: const Text(
                                                  'Rename Farm',
                                                ),
                                                content: TextField(
                                                  controller: controller,
                                                  decoration:
                                                      const InputDecoration(
                                                        hintText:
                                                            'Enter new farm name',
                                                      ),
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed:
                                                        () => Navigator.pop(
                                                          context,
                                                        ),
                                                    child: const Text('Cancel'),
                                                  ),
                                                  TextButton(
                                                    onPressed:
                                                        () => Navigator.pop(
                                                          context,
                                                          controller.text
                                                              .trim(),
                                                        ),
                                                    child: const Text('Rename'),
                                                  ),
                                                ],
                                              ),
                                        );
                                        if (newName != null &&
                                            newName.isNotEmpty &&
                                            newName != farmName) {
                                          await _renameFarm(
                                            farmId,
                                            farmName,
                                            newNameParam: newName,
                                          );
                                        }
                                      },
                                    ),
                                    if (isExpanded)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        child: SizedBox(
                                          height: 220,
                                          child:
                                              batches == null
                                                  ? const Center(
                                                    child:
                                                        CircularProgressIndicator(),
                                                  )
                                                  : batches.isEmpty
                                                  ? const Center(
                                                    child: Text(
                                                      'No batches for this fruit.',
                                                    ),
                                                  )
                                                  : ListView.builder(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 8,
                                                          horizontal: 8,
                                                        ),
                                                    itemCount: batches.length,
                                                    itemBuilder: (
                                                      context,
                                                      idx,
                                                    ) {
                                                      final batch =
                                                          batches[idx];
                                                      final batchName =
                                                          batch['name'] ?? '';
                                                      final month = _monthName(
                                                        batch['month'],
                                                      );
                                                      final year =
                                                          batch['year'] ?? '';
                                                      return Padding(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              vertical: 4,
                                                            ),
                                                        child: GestureDetector(
                                                          onTap:
                                                              () => _onBatchTap(
                                                                batch,
                                                              ),
                                                          child: Container(
                                                            decoration: BoxDecoration(
                                                              color:
                                                                  Colors.white,
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    10,
                                                                  ),
                                                              border: Border.all(
                                                                color: Color(
                                                                  0xFF347928,
                                                                ),
                                                                width: 2,
                                                              ),
                                                              boxShadow: [
                                                                BoxShadow(
                                                                  color: Colors
                                                                      .black
                                                                      .withOpacity(
                                                                        0.05,
                                                                      ),
                                                                  blurRadius: 4,
                                                                  offset:
                                                                      const Offset(
                                                                        0,
                                                                        2,
                                                                      ),
                                                                ),
                                                              ],
                                                            ),
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  vertical: 14,
                                                                  horizontal:
                                                                      18,
                                                                ),
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  batchName,
                                                                  style: const TextStyle(
                                                                    fontFamily:
                                                                        'Roboto',
                                                                    fontSize:
                                                                        17,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: Color(
                                                                      0xFF347928,
                                                                    ),
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  height: 2,
                                                                ),
                                                                Text(
                                                                  'Month: $month, Year: $year',
                                                                  style: const TextStyle(
                                                                    fontFamily:
                                                                        'Roboto',
                                                                    fontSize:
                                                                        14,
                                                                    color: Color(
                                                                      0xFF347928,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          heroTag: 'farm_add',
          onPressed: _addFarm,
          backgroundColor: const Color(0xFF347928),
          tooltip: 'Add Farm',
          child: const Icon(Icons.add, color: Color(0xFFFCCD2A), size: 32),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      ),
    );
  }
}

// Dummy TreesPage for navigation (replace with your actual TreesPage)
class TreesPage extends StatelessWidget {
  final String batchId;
  final String batchName;
  final String farmId; // <-- Add this
  final int fruitId; // <-- Add this

  const TreesPage({
    super.key,
    required this.batchId,
    required this.batchName,
    required this.farmId, // <-- Add this
    required this.fruitId, // <-- Add this
  });

  @override
  Widget build(BuildContext context) {
    // Redirect to TreeListPage as soon as this widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder:
              (context) => TreeListPage(
                batchId: batchId,
                batchName: batchName, // Add the batch name
                fruitId: fruitId, // <-- Use the correct fruitId
                farmId: farmId, // <-- Use the correct farmId
              ),
        ),
      );
    });

    // Return an empty container while redirecting
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

// Dummy BatchesPage for navigation (replace with your actual BatchesPage)
class BatchesPage extends StatelessWidget {
  final String farmId;
  final String farmName;
  final String fruitName;
  const BatchesPage({
    super.key,
    required this.farmId,
    required this.farmName,
    required this.fruitName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Batches for $farmName ($fruitName)')),
      body: Center(
        child: Text(
          'Display batches for farm $farmId and fruit $fruitName here',
        ),
      ),
    );
  }
}

String _monthName(dynamic month) {
  final monthNames = [
    '', // so that monthNames[1] is 'January'
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  int m = int.tryParse(month.toString()) ?? 0;
  return (m >= 1 && m <= 12) ? monthNames[m] : month.toString();
}
