import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../mysql_auth_service.dart';
import 'notification.dart';
import 'bottomnavbar.dart';
import 'expenses.dart';
import 'userprofile.dart';
import 'batches.dart';
import 'fruits/banana.dart';
import 'fruits/papaya.dart';

import 'usertips.dart' as tips;

// Export the main dashboard widget for other files to use
export 'user_dashboard.dart' show UserDash;

// Wrapper classes for pages to prevent back navigation
class ExpensePageWithNoBack extends StatelessWidget {
  const ExpensePageWithNoBack({super.key});
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: const ExpensePage(),
    );
  }
}

class ProfilePageWithNoBack extends StatelessWidget {
  const ProfilePageWithNoBack({super.key});
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: const ProfilePage(),
    );
  }
}

class TipsPage extends StatelessWidget {
  const TipsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: const tips.TipsPage(),
    );
  }
}

// Main dashboard widget
class UserDash extends StatefulWidget {
  const UserDash({super.key});

  @override
  UserDashState createState() => UserDashState();
}

class UserDashState extends State<UserDash> {
  int _selectedIndex = 0;
  final PageController _pageController = PageController();

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
    _pageController.jumpToPage(index);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFFFFBE6),
        body: Stack(
          children: [
            PageView(
              controller: _pageController,
              onPageChanged: (i) => setState(() => _selectedIndex = i),
              children: [
                const HomePage(),
                const ExpensePageWithNoBack(),
                const TipsPage(),
                const ProfilePageWithNoBack(),
              ],
            ),
          ],
        ),
        bottomNavigationBar: BottomNavBar(
          selectedIndex: _selectedIndex,
          onItemTapped: _onItemTapped,
          onCameraSelection: (fruit, treeId, batchId, treeName, farmId) {
            // Navigate to the appropriate page based on fruit type
            if (fruit.toLowerCase() == 'banana') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => BananaPage(
                    treeId: treeId,
                    batchId: batchId,
                    treeName: treeName,
                    farmId: farmId,
                  ),
                ),
              );
            } else if (fruit.toLowerCase() == 'papaya') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PapayaPage(
                    treeId: treeId,
                    batchId: batchId,
                    treeName: treeName,
                    farmId: farmId,
                  ),
                ),
              );
            }
          },
        ),
      ),
    );
  }
}

// Homepage widget that shows the main content
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // Create a GlobalKey to access HomeBodyState
  final GlobalKey<HomeBodyState> _homeBodyKey = GlobalKey<HomeBodyState>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      body: Column(
      children: [
        // Custom header with image background
        SizedBox(
          height: 110, // Total header height
          child: Stack(
            children: [
              // Background image container with limited height and curved edges
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 120, // Visible height of the PNG
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(35)), // More curved bottom edges
                    image: DecorationImage(
                      image: const AssetImage('assets/Untitled-1.png'),
                      fit: BoxFit.cover,
                      colorFilter: ColorFilter.mode(
                        Colors.black.withOpacity(0.2), // Darker opacity overlay
                        BlendMode.darken,
                      ),
                    ),
                  ),
                ),
              ),
              // Header content that overlaps the image
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Image.asset(
                              'assets/logo2.png',
                              height: 40,
                              width: 40,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Harvest To Go',
                              style: TextStyle(
                                color: Color.fromARGB(255, 255, 252, 72),
                                fontWeight: FontWeight.bold,
                                fontSize: 24,
                                shadows: [
                                  Shadow(
                                    offset: Offset(1.0, 1.0),
                                    blurRadius: 3.0,
                                    color: Colors.black45,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        // Notification button with green background and yellow border, above the picture
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF347928), // Green background
                            shape: BoxShape.rectangle,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Color(0xFFFCCD2A), // Yellow border
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha((0.15 * 255).toInt()),
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                            child: IconButton(
                              icon: const Icon(Icons.notifications, color: Color.fromARGB(255, 255, 252, 72)),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const NotificationPage(),
                                  ),
                                );
                              },
                              iconSize: 28,
                              splashRadius: 28,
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
        // Main content area
        Expanded(
          child: Container(
            color: const Color(0xFFFFFBE6), // Light yellow background
            child: HomeBody(key: _homeBodyKey),
          ),
        ),
      ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'dashboard_add_farm',
        onPressed: () {
          // Use the GlobalKey to access _addFarm
          _homeBodyKey.currentState?._addFarm();
        },
        backgroundColor: const Color(0xFF347928),
        tooltip: 'Add Farm',
        child: const Icon(Icons.add, color: Color(0xFFFCCD2A), size: 32),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}

// Home body that contains the main content
class HomeBody extends StatefulWidget {
  const HomeBody({super.key});

  @override
  HomeBodyState createState() => HomeBodyState();
}

class HomeBodyState extends State<HomeBody> {
  final String apiUrl = 'https://harvesttogo.is-great.org/back';
  List<dynamic> farms = [];
  bool isLoading = true;
  String? error;
  
  // Selection state - only farm selection needed now
  String? selectedFarmId;
  String? selectedFarmName;

  // Safe setState wrapper
  void safeSetState(Function() fn) {
    if (!mounted) return;
    setState(fn);
  }

  @override
  void initState() {
    super.initState();
    _loadFarms();
  }

  Future<void> _loadFarms() async {
    try {
      setState(() {
        isLoading = true;
        error = null;
      });

      final userId = MySQLAuthService.userData!['user_id'];
      
      final response = await http.get(
        Uri.parse('$apiUrl/get/get_farm.php?user_id=$userId'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          farms = data;
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load farms: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        error = 'Error loading farms: $e';
        isLoading = false;
      });
    }
  }

  void _selectFarm(String farmId, String farmName) async {
    // Show fruit selection modal - exact same as View Farms modal
    final selectedFruit = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Select Fruit Type',
          style: TextStyle(
            color: Color(0xFF347928),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => Navigator.pop(context, 'Banana'),
                child: Container(
                  height: 70,
                  decoration: BoxDecoration(
                    color: Color(0xFF347928),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Color(0xFFFCCD2A), width: 2),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset('assets/banana.png', width: 32, height: 32),
                      const SizedBox(width: 8),
                      const Text(
                        'Banana',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFFCCD2A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: GestureDetector(
                onTap: () => Navigator.pop(context, 'Papaya'),
                child: Container(
                  height: 70,
                  decoration: BoxDecoration(
                    color: Color(0xFF347928),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Color(0xFFFCCD2A), width: 2),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset('assets/papaya.png', width: 32, height: 32),
                      const SizedBox(width: 8),
                      const Text(
                        'Papaya',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFFCCD2A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey[600],
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    // If fruit is selected, navigate to BatchListPage for this specific farm and fruit
    if (selectedFruit != null && mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => BatchListPage(
            fruitName: selectedFruit,
            farmId: farmId,
          ),
        ),
      );
      // Reload farms after returning
      _loadFarms();
    }
  }

  Future<void> _addFarm() async {
    final controller = TextEditingController();
    final farmName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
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
            hintText: 'Enter farm name',
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF347928), width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF347928), width: 1),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          ),
          style: const TextStyle(fontSize: 17),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Color(0xFF347928),
              side: const BorderSide(color: Color(0xFF347928), width: 2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(fontSize: 16)),
          ),
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: Color(0xFF347928),
              foregroundColor: Color(0xFFFFEB3B),
              side: const BorderSide(color: Color(0xFFFFEB3B), width: 1.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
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
        body: {
          'farm_name': farmName,
          'user_id': userId.toString(),
        },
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

  Future<void> _renameFarm(String farmId, String currentName) async {
    final controller = TextEditingController(text: currentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Rename Farm',
              style: TextStyle(
                color: Color(0xFF347928),
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 2,
              color: Color(0xFF347928),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: 'Enter new farm name',
                filled: true,
                fillColor: Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFF347928), width: 1.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(
                color: Color(0xFF347928),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFCCD2A), width: 1.5),
              color: const Color(0xFF347928),
            ),
            child: TextButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text(
                'Rename',
                style: TextStyle(
                  color: Color(0xFFFCCD2A),
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    
    if (newName != null && newName.isNotEmpty && newName != currentName) {
      final response = await http.post(
        Uri.parse('$apiUrl/edit/edit_farm.php'),
        body: {'farm_id': farmId, 'farm_name': newName},
      );
      final result = json.decode(response.body);
      if (result['success']) {
        _loadFarms();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Farm renamed successfully'),
              backgroundColor: Color(0xFF347928),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to rename farm: ${result['error']}')),
          );
        }
      }
    }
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
          const SnackBar(
            content: Text('Farm deleted successfully'),
            backgroundColor: Color(0xFF347928),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete farm: ${result['error']}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return isLoading
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF347928)))
        : error != null
            ? Center(child: Text(error!, style: const TextStyle(color: Colors.red)))
            : SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Farms section header
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.95),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        child: const Text(
                          'My Farms',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF347928),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Farm list
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: farms.length,
                        itemBuilder: (context, index) {
                          final farm = farms[index];
                          final farmId = farm['farm_id'].toString();
                          final farmName = farm['farm_name'] ?? 'Farm ${index + 1}';
                          
                          return Dismissible(
                            key: Key(farmId),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (direction) async {
                              // Show confirmation modal with farm name input
                              final controller = TextEditingController();
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                  titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                                  contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                                  actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                                  title: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Delete Farm',
                                        style: TextStyle(
                                          color: Color(0xFF347928),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 20,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        height: 2,
                                        color: Color(0xFF347928),
                                      ),
                                    ],
                                  ),
                                  content: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 8),
                                      Text(
                                        'Type "$farmName" to confirm deletion:',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: Colors.black87,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      TextField(
                                        controller: controller,
                                        decoration: InputDecoration(
                                          hintText: 'Farm name',
                                          filled: true,
                                          fillColor: Colors.white,
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            borderSide: const BorderSide(color: Color(0xFF347928), width: 1.5),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            borderSide: const BorderSide(color: Color(0xFF347928), width: 2),
                                          ),
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(context).pop(false),
                                      child: const Text(
                                        'Cancel',
                                        style: TextStyle(
                                          color: Color(0xFF347928),
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFFFCCD2A), width: 1.5),
                                        color: const Color(0xFF347928),
                                      ),
                                      child: TextButton(
                                        onPressed: () {
                                          if (controller.text.trim() == farmName) {
                                            Navigator.of(context).pop(true);
                                          } else {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('Farm name does not match'),
                                                backgroundColor: Colors.red,
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                          }
                                        },
                                        child: const Text(
                                          'Delete',
                                          style: TextStyle(
                                            color: Color(0xFFFCCD2A),
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              return confirmed == true;
                            },
                            onDismissed: (direction) {
                              _deleteFarm(farmId);
                            },
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Icon(Icons.delete, color: Colors.white, size: 28),
                                  SizedBox(width: 8),
                                  Text(
                                    'Delete',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.08),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                title: Text(
                                  farmName,
                                  style: const TextStyle(
                                    color: Color(0xFF347928),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.arrow_forward_ios,
                                  color: Color(0xFF347928),
                                  size: 18,
                                ),
                                onTap: () => _selectFarm(farmId, farmName),
                                onLongPress: () => _renameFarm(farmId, farmName),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
  }
}
