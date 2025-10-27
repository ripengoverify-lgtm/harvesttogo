import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../mysql_auth_service.dart';
import 'trees.dart';
import '../header_section_no_logo.dart'; // <-- Import the header
import 'harvestedbatches.dart';

class BatchListPage extends StatefulWidget {
  final String fruitName;
  final String? farmId;

  const BatchListPage({super.key, required this.fruitName, this.farmId});

  @override
  State<BatchListPage> createState() => _BatchListPageState();
}

class _BatchListPageState extends State<BatchListPage> {
  Future<void> _harvestBatch(Map<String, dynamic> batch) async {
    final batchId = batch['batch_id'].toString();
    final isHarvested =
        batch['is_harvested'] == true || batch['is_harvested'] == 1;
    if (isHarvested) return;
    if (!mounted) return;
    final confirm = await showDialog<bool>(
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
                  'Harvest Batch',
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
            content: const Text(
              'Are you sure you want to harvest (lock) this batch? Once locked, the batch will be marked as complete, and you will be asked to provide the total weight harvested.',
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
                onPressed: () => Navigator.pop(context, false),
                child: const Text('No', style: TextStyle(fontSize: 16)),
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
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Yes', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
    );
    if (confirm != true) return;

    final weightController = TextEditingController();
    final result = await showDialog<String>(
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
                  'Batch Finalization',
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
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: weightController,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: Color(0xFF347928)),
                  decoration: InputDecoration(
                    labelText: 'Total Weight Harvested (kg)',
                    labelStyle: const TextStyle(color: Color(0xFF347928)),
                    hintText: 'Enter total weight',
                    hintStyle: const TextStyle(color: Color(0xFF347928)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                        color: Color(0xFF347928),
                        width: 1,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                        color: Color(0xFF347928),
                        width: 1.5,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 18,
                    ),
                    fillColor: Colors.white,
                    filled: true,
                  ),
                ),
              ],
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
                onPressed: () {
                  if (weightController.text.isEmpty) return;
                  Navigator.pop(context, weightController.text);
                },
                child: const Text('Submit', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
    );
    if (result == null) return;

    final userId = MySQLAuthService.userData?['user_id'];
    final totalWeight = double.tryParse(result) ?? 0;
    final body = {
      'batch_id': int.tryParse(batchId),
      'name': batch['name'],
      'is_harvested': 1,
      'total_weight': totalWeight,
      'remaining_weight': totalWeight,
    };
    if (userId != null) {
      body['user_id'] = userId;
    }
    // Lock the batch and update info
    final response = await http.post(
      Uri.parse('$apiUrl/edit/edit_batch.php'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode(body),
    );
    final res = json.decode(response.body);
    // Lock the batch with harvest data
    if (res['success'] == true) {
      await http.post(
        Uri.parse('$apiUrl/edit/lock_batch.php'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'batch_id': int.tryParse(batchId),
          'total_weight': totalWeight,
          'remaining_weight': totalWeight,
        }),
      );
      _loadBatches();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Batch harvested and locked.\nTotal Weight: $totalWeight kg\nYou can now add income sales by tapping on the total weight in expense details.',
            ),
            duration: const Duration(seconds: 5),
            backgroundColor: const Color(0xFF347928),
          ),
        );
        // Inform user and navigate to harvested list
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Batch moved to harvested batches'),
            duration: Duration(seconds: 2),
            backgroundColor: Color(0xFFFCCD2A),
          ),
        );
        // Open harvested page
        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (context) => HarvestedBatchesPage(
                  fruitName: widget.fruitName,
                  farmId: widget.farmId,
                ),
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to harvest batch: \\${res['error'] ?? 'Unknown error'}',
            ),
          ),
        );
      }
    }
  }

  List<dynamic> batches = [];
  final String apiUrl = 'https://harvesttogo.is-great.org/back';

  // Help modal extracted to class scope so it can be called from the header help icon.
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
                    'This page allows you to view, add, edit, and delete batches for the selected fruit and farm. Use the + button to add a batch. Tap a batch to view its trees, long-press to edit, and harvest to lock it.',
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

  @override
  void initState() {
    super.initState();
    _loadBatches();
  }

  Future<void> _loadBatches() async {
    try {
      final fruitInt = fruitNameToInt(widget.fruitName);
      final userId = MySQLAuthService.userData!['user_id'];
      String url = '$apiUrl/get/get_batch.php?fruit=$fruitInt&user_id=$userId';
      if (widget.farmId != null) {
        url += '&farm_id=${widget.farmId}';
      }
      debugPrint('Fetching batches from: $url');
      final response = await http.get(Uri.parse(url));
      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      // Add detailed debug output for the first batch
      final decodedData = json.decode(response.body);
      if (decodedData is Map &&
          decodedData['success'] == true &&
          decodedData['batches'] is List) {
        final batches = decodedData['batches'];
        if (batches.isNotEmpty) {
          debugPrint('First batch data: ${json.encode(batches[0])}');
        }
      }
      if (response.statusCode == 200) {
        final decodedData = json.decode(response.body);
        if (decodedData is Map &&
            decodedData['success'] == true &&
            decodedData['batches'] is List) {
          // Only keep non-harvested batches here; harvested ones will be shown on the harvested page
          final all = decodedData['batches'] as List;
          final visible =
              all.where((b) {
                final val = b['is_harvested'];
                return !(val == 1 || val == true || val?.toString() == '1');
              }).toList();
          setState(() {
            batches = visible;
          });
        } else {
          debugPrint(
            'Invalid response format: expected Map with batches List, got ${decodedData.runtimeType}',
          );
          setState(() {
            batches = [];
          });
        }
      } else {
        throw Exception('Failed to load batches');
      }
    } catch (e) {
      debugPrint('Error loading batches: $e');
      setState(() {
        batches = [];
      });
    }
  }

  Future<void> _addBatch() async {
    final controller = TextEditingController();
    final now =
        DateTime.now(); // This will be used for the actual creation date
    final batchName = await showDialog<String>(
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
                  'New Batch',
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
                hintText: 'Enter batch name',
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
    if (batchName != null && batchName.isNotEmpty) {
      final userId = MySQLAuthService.userData?['user_id'];
      int fruitId = fruitNameToInt(widget.fruitName);
      // Fallback: if fruitId is 0, try to guess from fruitName string
      if (fruitId == 0) {
        final name = widget.fruitName.toLowerCase();
        if (name.contains('banana')) {
          fruitId = 1;
        } else if (name.contains('papaya')) {
          fruitId = 3;
        }
      }
      debugPrint(
        'Adding batch for fruitName: "${widget.fruitName}", resolved fruitId: $fruitId',
      );
      final createdAt =
          now.toIso8601String().split('T')[0]; // Get YYYY-MM-DD format
      final body = {
        'name': batchName,
        'fruit': fruitId,
        'month': now.month,
        'year': now.year,
        'date': createdAt,
        'created_at': createdAt, // Send both date and created_at
      };
      if (widget.farmId != null) {
        final farmIdInt = int.tryParse(widget.farmId!);
        if (farmIdInt != null) {
          body['farm_id'] = farmIdInt;
        }
      }
      if (userId != null) {
        body['user_id'] = userId;
      }
      final response = await http.post(
        Uri.parse('$apiUrl/add/add_batch.php'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(body),
      );
      final result = json.decode(response.body);
      if (result['success'] == true) {
        _loadBatches();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Batch added successfully'),
              backgroundColor: Color(0xFF347928),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 3),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to add batch: ${result['error'] ?? 'Unknown error'}',
              ),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteBatch(String batchId, String batchName) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            titlePadding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
            contentPadding: const EdgeInsets.fromLTRB(28, 18, 28, 8),
            actionsPadding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SizedBox(height: 8),
                Text(
                  'Delete Batch',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                  ),
                ),
                SizedBox(height: 6),
                Divider(color: Colors.red, thickness: 1.5, height: 1),
                SizedBox(height: 8),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Are you sure you want to delete "$batchName"?',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Type the batch name to confirm:',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    hintText: 'Enter "$batchName"',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                        color: Colors.red,
                        width: 1.5,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Colors.red, width: 2),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF347928),
                  side: const BorderSide(color: Color(0xFF347928), width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel', style: TextStyle(fontSize: 16)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                onPressed: () {
                  if (controller.text.trim() == batchName) {
                    Navigator.pop(context, true);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Batch name does not match'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                child: const Text('Delete', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
    );

    if (confirmed != true) return;

    final response = await http.post(
      Uri.parse('$apiUrl/delete/delete_batch.php'),
      body: {'batch_id': batchId},
    );
    final result = json.decode(response.body);
    if (result['success']) {
      _loadBatches();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Batch deleted successfully'),
            backgroundColor: Color(0xFF347928),
          ),
        );
      }
    } else {
      debugPrint('Failed to delete batch: ${result['error']}');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Problem: ${result['error']}')));
      }
    }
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
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                HeaderSectionNoLogo(title: "${widget.fruitName} Batches"),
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
                // Action icons at top-right (fix + harvested list + help)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Row(
                    children: [
                      // ...existing code...
                      // Harvested batches icon
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (context) => HarvestedBatchesPage(
                                    fruitName: widget.fruitName,
                                    farmId: widget.farmId,
                                  ),
                            ),
                          );
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: Color(0xFF347928),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFFCCD2A),
                              width: 2.5,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.archive,
                              color: Color(0xFFFCCD2A),
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      // Help icon
                      GestureDetector(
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
                    ],
                  ),
                ),
              ],
            ),
            // Description moved to help modal. Keep a small spacer here.
            const SizedBox(height: 8),
            Expanded(
              child:
                  batches.isEmpty
                      ? const Center(
                        child: Text(
                          'No batches yet. Tap + to add one.',
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                      )
                      : ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: batches.length,
                        itemBuilder: (context, index) {
                          final batch = batches[index];
                          final batchId = batch['batch_id'].toString();
                          final batchName = batch['name'] ?? 'Unnamed Batch';
                          final isHarvested =
                              batch['is_harvested'] == true ||
                              batch['is_harvested'] == 1;

                          return Dismissible(
                            key: Key(batchId),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (direction) async {
                              await _deleteBatch(batchId, batchName);
                              return false; // Don't auto-remove, let _deleteBatch handle it
                            },
                            background: Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              child: const Icon(
                                Icons.delete,
                                color: Colors.white,
                                size: 32,
                              ),
                            ),
                            child: Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(
                                  color: Color(0xFF347928),
                                  width: 1.5,
                                ),
                              ),
                              child: InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (context) => TreeListPage(
                                            batchId: batchId,
                                            batchName: batchName,
                                            fruitId: fruitNameToInt(
                                              widget.fruitName,
                                            ),
                                            farmId: widget.farmId ?? '',
                                            embedded: false,
                                            isLocked: isHarvested,
                                          ),
                                    ),
                                  );
                                },
                                onLongPress: () async {
                                  final controller = TextEditingController(
                                    text: batchName,
                                  );
                                  final newName = await showDialog<String>(
                                    context: context,
                                    builder:
                                        (context) => AlertDialog(
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                          ),
                                          titlePadding:
                                              const EdgeInsets.fromLTRB(
                                                28,
                                                24,
                                                28,
                                                0,
                                              ),
                                          contentPadding:
                                              const EdgeInsets.fromLTRB(
                                                28,
                                                18,
                                                28,
                                                8,
                                              ),
                                          actionsPadding:
                                              const EdgeInsets.fromLTRB(
                                                18,
                                                12,
                                                18,
                                                18,
                                              ),
                                          title: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: const [
                                              SizedBox(height: 8),
                                              Text(
                                                'Edit Batch Name',
                                                style: TextStyle(
                                                  color: Color(0xFF347928),
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 22,
                                                ),
                                              ),
                                              SizedBox(height: 6),
                                              Divider(
                                                color: Color(0xFF347928),
                                                thickness: 1.5,
                                                height: 1,
                                              ),
                                              SizedBox(height: 8),
                                            ],
                                          ),
                                          content: TextField(
                                            controller: controller,
                                            decoration: InputDecoration(
                                              hintText: 'Enter batch name',
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              enabledBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                borderSide: const BorderSide(
                                                  color: Color(0xFF347928),
                                                  width: 1.5,
                                                ),
                                              ),
                                              focusedBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                borderSide: const BorderSide(
                                                  color: Color(0xFF347928),
                                                  width: 2,
                                                ),
                                              ),
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              style: TextButton.styleFrom(
                                                backgroundColor: Colors.white,
                                                foregroundColor: const Color(
                                                  0xFF347928,
                                                ),
                                                side: const BorderSide(
                                                  color: Color(0xFF347928),
                                                  width: 2,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 20,
                                                      vertical: 10,
                                                    ),
                                              ),
                                              onPressed:
                                                  () => Navigator.pop(context),
                                              child: const Text(
                                                'Cancel',
                                                style: TextStyle(fontSize: 16),
                                              ),
                                            ),
                                            TextButton(
                                              style: TextButton.styleFrom(
                                                backgroundColor: const Color(
                                                  0xFF347928,
                                                ),
                                                foregroundColor: const Color(
                                                  0xFFFFEB3B,
                                                ),
                                                side: const BorderSide(
                                                  color: Color(0xFFFFEB3B),
                                                  width: 1.5,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 20,
                                                      vertical: 10,
                                                    ),
                                              ),
                                              onPressed:
                                                  () => Navigator.pop(
                                                    context,
                                                    controller.text.trim(),
                                                  ),
                                              child: const Text(
                                                'Save',
                                                style: TextStyle(fontSize: 16),
                                              ),
                                            ),
                                          ],
                                        ),
                                  );
                                  if (newName != null && newName.isNotEmpty) {
                                    await _editBatchName(batchId, newName);
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFF347928,
                                          ).withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Icon(
                                          isHarvested
                                              ? Icons.lock
                                              : Icons.folder_outlined,
                                          color: const Color(0xFF347928),
                                          size: 28,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              batchName,
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF347928),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              isHarvested
                                                  ? 'Harvested & Locked'
                                                  : 'Active Batch',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color:
                                                    isHarvested
                                                        ? Colors.orange[700]
                                                        : Colors.green[700],
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (!isHarvested)
                                        IconButton(
                                          icon: const Icon(
                                            Icons.agriculture,
                                            color: Color(0xFF347928),
                                          ),
                                          tooltip: 'Harvest Batch',
                                          onPressed: () => _harvestBatch(batch),
                                        ),
                                      const Icon(
                                        Icons.chevron_right,
                                        color: Color(0xFF347928),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          heroTag: 'add_batch',
          onPressed: _addBatch,
          backgroundColor: const Color(0xFF347928),
          tooltip: 'Add Batch',
          child: const Icon(Icons.add, color: Color(0xFFFCCD2A), size: 32),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      ),
    );
  }

  Future<void> _editBatchName(String batchId, String newName) async {
    final userId = MySQLAuthService.userData?['user_id'];
    final body = {'batch_id': int.tryParse(batchId), 'name': newName};
    if (userId != null) {
      body['user_id'] = userId;
    }
    final response = await http.post(
      Uri.parse('$apiUrl/edit/edit_batch.php'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode(body),
    );
    final result = json.decode(response.body);
    if (result['success'] == true) {
      _loadBatches();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Batch name updated')));
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: \\${result['error'] ?? 'Unknown error'}'),
          ),
        );
      }
    }
  }
}

// Helper function
int fruitNameToInt(String fruitName) {
  final name = fruitName.trim().toLowerCase();
  if (name == 'banana') return 1;
  if (name == '') return 2;
  if (name == 'papaya') return 3;
  // Try partial match
  if (name.contains('banana')) return 1;
  if (name.contains('papaya')) return 3;
  if (name.contains('')) return 2;
  return 0;
}
