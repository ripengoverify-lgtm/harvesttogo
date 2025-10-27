import 'fruits/banana.dart';
import 'fruits/papaya.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../mysql_auth_service.dart';
import 'treeimage.dart';
import '../header_section_no_logo.dart';

class TreeListPage extends StatefulWidget {
  final String batchId;
  final String batchName;
  final int fruitId;
  final String farmId;
  final bool embedded;
  final bool isLocked;

  const TreeListPage({
    super.key,
    required this.batchId,
    required this.batchName,
    required this.fruitId,
    required this.farmId,
    this.embedded = false,
    this.isLocked = false,
  });

  @override
  State<TreeListPage> createState() => _TreeListPageState();
}

class _TreeListPageState extends State<TreeListPage> {
  Future<void> _addTree() async {
    final treeNameController = TextEditingController();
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
                  'New Tree',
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
              controller: treeNameController,
              decoration: InputDecoration(
                hintText: 'Enter tree name',
                labelText: 'Tree Name',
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
                onPressed: () {
                  Navigator.pop(context, treeNameController.text);
                },
                child: const Text('Add', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
    );

    if (!mounted) return;
    if (result != null) {
      if (result.isEmpty || result == '0') {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid tree name.')),
        );
        return;
      }
      // Show loading dialog
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );
      try {
        final userData = MySQLAuthService.userData;
        if (userData == null || userData['user_id'] == null) {
          if (!mounted) return;
          Navigator.of(context, rootNavigator: true).pop(); // Close loading
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('User not logged in. Please log in again.'),
            ),
          );
          return;
        }
        final userId = userData['user_id'].toString();
        debugPrint(
          '[ADD TREE] Sending data: ${{'farm_id': widget.farmId, 'batch_id': widget.batchId, 'tree_name': result, 'user_id': userId, 'fruit_categ_id': widget.fruitId.toString()}}',
        );
        final response = await http.post(
          Uri.parse('$apiUrl/add/add_tree.php'),
          body: {
            'farm_id': widget.farmId,
            'batch_id': widget.batchId,
            'tree_name': result,
            'user_id': userId,
            'fruit_categ_id': widget.fruitId.toString(),
          },
        );
        debugPrint('[ADD TREE] Backend response: \\${response.body}');
        final res = json.decode(response.body);
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).pop(); // Close loading
        if (res['success']) {
          setState(() {
            trees.add({
              'tree_id':
                  res['tree_id'] ??
                  DateTime.now().millisecondsSinceEpoch.toString(),
              'tree_name': result,
              'user_id': userId,
            });
          });

          // Check if an expense already exists for this tree
          final expenseCheckResponse = await http.get(
            Uri.parse(
              '$apiUrl/expenses.php?tree_name=$result&batch_name=${widget.batchName}',
            ),
          );

          final expenseCheckResult = json.decode(expenseCheckResponse.body);
          if (expenseCheckResult['success'] != true ||
              (expenseCheckResult['expenses'] is List &&
                  expenseCheckResult['expenses'].isEmpty)) {
            // Only create expense if one doesn't already exist
            // Use Philippine timezone (UTC+8)
            final phDateTime = DateTime.now().toUtc().add(
              const Duration(hours: 8),
            );
            final expenseBody = {
              'user_id': userId,
              'exp_cat': result, // Use the actual tree name as expense category
              'fruit_cat':
                  widget.fruitId == 1
                      ? 'Banana'
                      : widget.fruitId == 2
                      ? ''
                      : widget.fruitId == 3
                      ? 'Papaya'
                      : '',
              'price': 0.00, // Default tree cost is 0
              'date': phDateTime.toIso8601String().split('T')[0],
              'batch_name':
                  widget.batchName, // Use the actual batch name instead of ID
              'description':
                  'Tree added to batch: ${widget.batchName} (Please edit to add value or delete)',
            };
            await http.post(
              Uri.parse('$apiUrl/expenses.php'),
              headers: {'Content-Type': 'application/json'},
              body: json.encode(expenseBody),
            );
          }

          await _loadTreesAndImages();
          setState(() {
            for (var t in trees) {
              if (t['tree_name'] == null ||
                  t['tree_name'].toString().isEmpty ||
                  t['tree_name'].toString() == '0') {
                t['tree_name'] = result;
              }
            }
          });
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tree added successfully!'),
              backgroundColor: Color(0xFF347928),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 3),
            ),
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to add tree: ${res['error']}'),
              backgroundColor: Colors.red[700],
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).pop(); // Close loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding tree: $e'),
            backgroundColor: Colors.red[700],
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  List<Map<String, dynamic>> trees = [];
  Map<String, double> treeExpenses =
      {}; // Store the expense value for each tree
  bool isLoading = false;
  Map<String, List<String>> treeImages = {};
  final String apiUrl = 'https://harvesttogo.is-great.org/back';

  @override
  void initState() {
    super.initState();
    _loadTreesAndImages();
  }

  Future<void> _loadTreesAndImages() async {
    setState(() {
      isLoading = true;
    });
    try {
      final userData = MySQLAuthService.userData;
      if (userData == null || userData['user_id'] == null) {
        setState(() {
          trees = [];
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('User not logged in. Please log in again.'),
            ),
          );
        }
        return;
      }
      final userId = userData['user_id'].toString();
      final url =
          '$apiUrl/get/get_tree.php?batch_id=${widget.batchId}&farm_id=${widget.farmId}&user_id=$userId';

      debugPrint('Loading trees with URL: $url');

      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'batch_id': widget.batchId,
          'farm_id': widget.farmId,
          'user_id': userId,
        },
      );

      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map && decoded.containsKey('data')) {
          var data = decoded['data'];
          List<Map<String, dynamic>> treeList;
          if (data == null) {
            treeList = [];
          } else if (data is List) {
            treeList = List<Map<String, dynamic>>.from(data);
          } else if (data is Map) {
            treeList = [Map<String, dynamic>.from(data)];
          } else {
            treeList = [];
          }

          // Load expenses for the trees
          for (var tree in treeList) {
            try {
              final expenseResponse = await http.get(
                Uri.parse(
                  '$apiUrl/expenses.php?tree_name=${tree['tree_name']}&batch_name=${widget.batchName}',
                ),
              );
              if (expenseResponse.statusCode == 200) {
                final expenseData = json.decode(expenseResponse.body);
                if (expenseData['success'] == true &&
                    expenseData['expenses'] is List &&
                    expenseData['expenses'].isNotEmpty) {
                  final expense = expenseData['expenses'][0];
                  tree['price'] =
                      double.tryParse(expense['price'].toString()) ?? 0.0;
                } else {
                  tree['price'] = 0.0;
                }
              }
            } catch (e) {
              debugPrint('Error loading expense for tree: $e');
              tree['price'] = 0.0;
            }
          }

          setState(() {
            trees = treeList;
            debugPrint('Loaded ${trees.length} trees with prices');
          });
          // Now load images after trees are loaded
          await _loadTreeImages();
        } else {
          debugPrint('Invalid response format: $decoded');
          throw Exception('Invalid response format');
        }
      } else {
        throw Exception('Failed to load trees: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error loading trees: $e');
      setState(() {
        trees = [];
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading trees: $e')));
      }
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  // Load all tree images in one request for fast tree list display
  Future<void> _loadTreeImages() async {
    try {
      final response = await http.get(
        Uri.parse(
          '$apiUrl/get/get_tree_images.php?batch_id=${widget.batchId}&farm_id=${widget.farmId}',
        ),
      );
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded['status'] == 'success' && decoded['data'] != null) {
          Map<String, List<String>> imageMap = {};
          for (var image in decoded['data']) {
            String treeId = image['tree_id'].toString();
            if (!imageMap.containsKey(treeId)) {
              imageMap[treeId] = [];
            }
            final imagePath = image['image_path'].toString();
            final fullUrl =
                imagePath.startsWith('http') ? imagePath : '$apiUrl/$imagePath';
            imageMap[treeId]!.add(fullUrl);
          }
          setState(() {
            treeImages = imageMap;
          });
          debugPrint('treeImages keys: \\${treeImages.keys.toList()}');
          for (final k in treeImages.keys) {
            debugPrint('treeId: $k, images: \\${treeImages[k]}');
          }
          debugPrint(
            'Loaded tree images: ${treeImages.length} trees with images',
          );
        }
      }
    } catch (e) {
      debugPrint('Error loading tree images: $e');
    }
  }

  Future<void> _editTree(String treeId, Map<String, dynamic> tree) async {
    final nameController = TextEditingController(text: tree['tree_name'] ?? '');

    final result = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Text(
              'Edit Tree Name',
              style: TextStyle(
                color: Color(0xFF347928),
                fontWeight: FontWeight.bold,
              ),
            ),
            content: TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: 'Tree Name',
                hintText: 'Enter tree name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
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
                    width: 2,
                  ),
                ),
              ),
              autofocus: true,
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF347928),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF347928),
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final name = nameController.text.trim();
                  if (name.isEmpty) {
                    return;
                  }
                  Navigator.pop(context, name);
                },
                child: const Text('Save'),
              ),
            ],
          ),
    );

    if (result != null && result.isNotEmpty) {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      try {
        final response = await http.post(
          Uri.parse('$apiUrl/edit/edit_tree.php'),
          body: {
            'tree_id': treeId,
            'tree_name': result,
            'farm_id': widget.farmId,
            'batch_id': widget.batchId,
            'fruit_categ_id': widget.fruitId.toString(),
          },
        );

        debugPrint('Edit tree response status: ${response.statusCode}');
        debugPrint('Edit tree response body: ${response.body}');

        // Close loading dialog
        if (!mounted) return;
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }

        // Check if response is HTML/PHP error instead of JSON
        final responseBody = response.body.trim();
        if (responseBody.startsWith('<') ||
            responseBody.startsWith('Warning') ||
            responseBody.startsWith('Notice') ||
            responseBody.startsWith('Fatal') ||
            responseBody.startsWith('Parse')) {
          throw Exception(
            'Server returned an error. Please check server logs.',
          );
        }

        final res = json.decode(response.body);
        if (res['success'] == true) {
          // Update local data
          setState(() {
            for (var i = 0; i < trees.length; i++) {
              if (trees[i]['tree_id'].toString() == treeId) {
                trees[i]['tree_name'] = result;
                break;
              }
            }
          });

          // Refresh from server
          await _loadTreesAndImages();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Tree name updated successfully'),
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
                  'Failed to update tree: ${res['error'] ?? "Unknown error"}',
                ),
                backgroundColor: Colors.red[700],
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        }
      } catch (e) {
        // Close loading dialog if still open
        if (mounted && Navigator.canPop(context)) {
          Navigator.pop(context);
        }

        debugPrint('Tree edit error: $e');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error updating tree: $e'),
              backgroundColor: Colors.red[700],
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteTree(String treeId, String treeName) async {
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
                  'Delete Tree',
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
                  'Are you sure you want to delete \"$treeName\"?',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Type the tree name to confirm:',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    hintText: 'Enter \"$treeName\"',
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
                  if (controller.text.trim() == treeName) {
                    Navigator.pop(context, true);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Tree name does not match'),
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

    try {
      final userId = MySQLAuthService.userData!['user_id'];
      final response = await http.post(
        Uri.parse('$apiUrl/delete/delete_tree.php'),
        body: {'tree_id': treeId, 'user_id': userId.toString()},
      );
      final result = json.decode(response.body);
      if (result['success']) {
        await _loadTreesAndImages();
        await _loadTreeImages();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tree deleted successfully'),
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
              content: Text('Failed to delete tree: ${result['error']}'),
              backgroundColor: Colors.red[700],
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting tree: $e'),
            backgroundColor: Colors.red[700],
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final treeListWidget =
        isLoading
            ? const Center(child: CircularProgressIndicator())
            : (trees.isEmpty
                ? const Center(child: Text('No trees found'))
                : (widget.embedded
                    ? ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 8,
                      ),
                      itemCount: trees.length,
                      itemBuilder: (context, index) {
                        final tree = trees[index];
                        final treeName =
                            (tree['tree_name'] != null &&
                                    tree['tree_name'].toString().isNotEmpty)
                                ? tree['tree_name'].toString()
                                : 'Unknown Tree';
                        final treeId = tree['tree_id'].toString();
                        final price = tree['price'] ?? 0.0;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (context) => TreeImagePage(
                                        treeId: treeId,
                                        treeName: treeName,
                                        fruitId: widget.fruitId,
                                        batchId: widget.batchId,
                                        farmId: widget.farmId,
                                        isLocked:
                                            widget.isLocked, // <-- Pass it here
                                      ),
                                ),
                              );
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color:
                                    price == 0.0
                                        ? Colors.yellow[50]
                                        : Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Color(0xFF347928),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 16,
                                horizontal: 18,
                              ),
                              child: Text(
                                treeName,
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF347928),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                    : Column(
                      children: [
                        // List of trees
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 8,
                            ),
                            itemCount: trees.length,
                            itemBuilder: (context, index) {
                              final tree = trees[index];
                              final treeId = tree['tree_id'].toString();
                              final treeName =
                                  (tree['tree_name'] != null &&
                                          tree['tree_name']
                                              .toString()
                                              .isNotEmpty)
                                      ? tree['tree_name'].toString()
                                      : 'Unknown Tree';

                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Dismissible(
                                  key: Key(treeId),
                                  direction: DismissDirection.endToStart,
                                  confirmDismiss: (direction) async {
                                    if (!widget.isLocked) {
                                      await _deleteTree(treeId, treeName);
                                    }
                                    return false;
                                  },
                                  background: Container(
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
                                  child: InkWell(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (context) => TreeImagePage(
                                                treeId: treeId,
                                                treeName: treeName,
                                                fruitId: widget.fruitId,
                                                batchId: widget.batchId,
                                                farmId: widget.farmId,
                                                isLocked: widget.isLocked,
                                              ),
                                        ),
                                      ).then((_) {
                                        _loadTreeImages();
                                      });
                                    },
                                    onLongPress: () {
                                      if (!widget.isLocked) {
                                        _editTree(treeId, tree);
                                      }
                                    },
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFF347928),
                                          width: 1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(
                                              0.08,
                                            ),
                                            blurRadius: 6,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 18,
                                        horizontal: 20,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.park,
                                            color: const Color(0xFF347928),
                                            size: 28,
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  treeName,
                                                  style: const TextStyle(
                                                    fontFamily: 'Roboto',
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF347928),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (!widget.isLocked)
                                            ElevatedButton.icon(
                                              onPressed: () {
                                                int? fruitCategId;
                                                dynamic val =
                                                    tree['fruit_categ_id'];
                                                if (val == null ||
                                                    (val is String &&
                                                        val.trim().isEmpty)) {
                                                  fruitCategId = widget.fruitId;
                                                } else if (val is int) {
                                                  fruitCategId = val;
                                                } else if (val is String) {
                                                  fruitCategId = int.tryParse(
                                                    val,
                                                  );
                                                } else {
                                                  fruitCategId = widget.fruitId;
                                                }
                                                if (fruitCategId == 1) {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder:
                                                          (
                                                            context,
                                                          ) => BananaPage(
                                                            treeId: treeId,
                                                            batchId:
                                                                widget.batchId,
                                                            treeName: treeName,
                                                            farmId:
                                                                widget.farmId,
                                                          ),
                                                    ),
                                                  ).then((_) {
                                                    _loadTreeImages();
                                                  });
                                                } else if (fruitCategId == 3) {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder:
                                                          (
                                                            context,
                                                          ) => PapayaPage(
                                                            treeId: treeId,
                                                            batchId:
                                                                widget.batchId,
                                                            treeName: treeName,
                                                            farmId:
                                                                widget.farmId,
                                                          ),
                                                    ),
                                                  ).then((_) {
                                                    _loadTreeImages();
                                                  });
                                                } else {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        'Unsupported fruit type. fruit_categ_id: $fruitCategId',
                                                      ),
                                                    ),
                                                  );
                                                }
                                              },
                                              icon: const Icon(
                                                Icons.add_a_photo,
                                                size: 18,
                                              ),
                                              label: const Text(
                                                'Add Image',
                                                style: TextStyle(fontSize: 13),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(
                                                  0xFF347928,
                                                ),
                                                foregroundColor: Colors.white,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 8,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                              ),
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
                    )));

    if (widget.embedded) {
      return treeListWidget;
    } else {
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
                  const HeaderSectionNoLogo(title: 'Tree List'),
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
                ],
              ),
              Expanded(child: treeListWidget),
            ],
          ),
          floatingActionButton:
              widget.isLocked
                  ? null
                  : FloatingActionButton(
                    heroTag: 'add_tree',
                    onPressed: _addTree,
                    backgroundColor: const Color(0xFF347928),
                    tooltip: 'Add Tree',
                    child: const Icon(
                      Icons.add,
                      color: Color(0xFFFCCD2A),
                      size: 32,
                    ),
                  ),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        ),
      );
    }
  }
}
