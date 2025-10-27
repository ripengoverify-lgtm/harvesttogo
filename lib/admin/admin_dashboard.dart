import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:ui';
import 'admin_bnbar.dart';
import 'admin_tips.dart';
import 'admin_umngmnt.dart';
import 'adminprofile.dart';
import '../mysql_auth_service.dart';
import 'admin_statistics.dart';
import 'distritracking.dart';
import 'user_reports.dart';

class AdminDashboard extends StatefulWidget {
  final int userRole;
  final Map<String, dynamic> userData;

  const AdminDashboard({
    super.key,
    required this.userRole,
    required this.userData,
  });

  @override
  AdminDashboardState createState() => AdminDashboardState();
}

class AdminDashboardState extends State<AdminDashboard> {
  int _selectedIndex = 0;
  int _statisticsInitialTab = 0; // Track which statistics tab to show

  late List<Widget> _widgetOptions;

  @override
  void initState() {
    super.initState();
    // Use a logger instead of print
    // print('Admin Role: ${widget.userRole}');
    // print('Admin Data: ${widget.userData}');

    _widgetOptions = [
      const _NoBack(child: HomePage()),
      _NoBack(
        child: AdminStatisticsPage(
          key: ValueKey(_statisticsInitialTab),
          initialTab: _statisticsInitialTab,
        ),
      ),
      const _NoBack(child: AdminTipsPage()),
      const _NoBack(child: UserManagementPage()),
      _NoBack(
        child: AdminProfilePage(
          userRole: widget.userRole,
          userData: widget.userData,
        ),
      ),
    ];
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _navigateToStatisticsTab(int tabIndex) {
    setState(() {
      _statisticsInitialTab = tabIndex;
      _selectedIndex = 1; // Navigate to statistics page
      // Rebuild widget options with new tab
      _widgetOptions[1] = _NoBack(
        child: AdminStatisticsPage(
          key: ValueKey(_statisticsInitialTab),
          initialTab: _statisticsInitialTab,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      body: _widgetOptions[_selectedIndex],
      bottomNavigationBar: AdminBottomNavBar(
        selectedIndex: _selectedIndex,
        onItemTapped: _onItemTapped,
      ),
    );
  }
}

// --- Home Page Header Widget ---
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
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
      body: SingleChildScrollView(
        // No horizontal padding here, so header is full width
        padding: const EdgeInsets.only(top: 0, left: 0, right: 0, bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: full width, no horizontal padding, attached below app bar
            Container(
              height: 140,
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                image: const DecorationImage(
                  image: AssetImage("assets/Untitled-1.png"),
                  fit: BoxFit.cover,
                  colorFilter: ColorFilter.mode(
                    Colors.black54,
                    BlendMode.darken,
                  ),
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(10),
                  bottomRight: Radius.circular(10),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    children: [
                      Image.asset("assets/logo2.png", height: 80),
                      Positioned(
                        left: 0,
                        top: 0,
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                          child: Image.asset(
                            "assets/logo2.png",
                            height: 80,
                            color: Color.fromRGBO(0, 0, 0, 0.5),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        child: Image.asset("assets/logo2.png", height: 80),
                      ),
                    ],
                  ),
                  const SizedBox(width: 20),
                  const Text(
                    "Harvest To Go",
                    style: TextStyle(
                      fontSize: 35,
                      fontWeight: FontWeight.bold,
                      color: Color.fromRGBO(151, 237, 0, 1),
                      shadows: [
                        Shadow(
                          offset: Offset(0, 3),
                          blurRadius: 5.0,
                          color: Colors.black54,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // The rest of your scrollable content with padding for spacing
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: _DashboardContent(),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Prevent back navigation ---
class _NoBack extends StatelessWidget {
  final Widget child;
  const _NoBack({required this.child});
  @override
  Widget build(BuildContext context) {
    return PopScope(canPop: false, child: child);
  }
}

// --- Dashboard Content Widget ---
class _DashboardContent extends StatefulWidget {
  const _DashboardContent();

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  int userCount = 0;
  int verifiedUserCount = 0;
  int pendingUserCount = 0;
  int farmCount = 0;
  int tipsPublished = 0;
  int tipsDraft = 0;
  int reportCount = 0;
  String latestUser = '';
  String latestUserEmail = '';
  String latestTip = '';
  String latestTipAuthor = '';
  List<String> barangayLabels = [];
  List<int> barangayData = [];
  List<String> barangayFruitTypes = []; // NEW: Store fruit types
  List<String> farmerLabels = [];
  List<int> farmerData = [];
  // Shot statistics data
  int totalShots = 0;
  Map<String, int> shotsByStage = {};

  @override
  void initState() {
    super.initState();
    fetchStats();
    fetchShotStatistics();
  }

  // Helper to safely decode JSON responses and avoid crashing on HTML/error pages
  dynamic safeJsonDecode(String body) {
    try {
      final trimmed = body.trimLeft();
      // quick check: if body starts with '<' it's likely HTML (error page)
      if (trimmed.isEmpty) return null;
      if (trimmed.startsWith('<')) {
        debugPrint(
          'safeJsonDecode: response looks like HTML; skipping JSON parse',
        );
        return null;
      }
      return json.decode(body);
    } catch (e) {
      debugPrint(
        'safeJsonDecode: JSON parse failed: $e -- body snippet: ${body.replaceAll(RegExp(r"\n"), ' ').substring(0, body.length > 200 ? 200 : body.length)}',
      );
      return null;
    }
  }

  Future<void> fetchShotStatistics() async {
    try {
      // Get current month data
      final now = DateTime.now();

      // Build request body for POST request
      Map<String, dynamic> requestBody = {
        'period': 'month',
        'year': now.year,
        'month': now.month,
      };

      final url = Uri.http(
        'harvesttogo.is-great.org',
        '/back/get/get_shot_statistics.php',
      );
      debugPrint('📊 Dashboard Fetching Shot Statistics: $url');
      debugPrint('📤 Request Body: ${json.encode(requestBody)}');

      final response = await http.post(
        url,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: json.encode(requestBody),
      );

      debugPrint('📡 Shot Stats Response Status: ${response.statusCode}');
      debugPrint(
        '📄 Shot Stats Response Body: ${response.body.length > 500 ? "${response.body.substring(0, 500)}..." : response.body}',
      );

      if (response.statusCode == 200) {
        final data = safeJsonDecode(response.body);

        if (data != null && data['success'] == true && data['data'] != null) {
          final statsData = data['data'];

          setState(() {
            // Calculate total shots from all stages
            totalShots =
                (statsData['harvest_count'] ?? 0) +
                (statsData['post_harvest_count'] ?? 0) +
                (statsData['ready_to_eat_count'] ?? 0);

            // Build shotsByStage map
            shotsByStage = {
              'Harvest': statsData['harvest_count'] ?? 0,
              'Post-Harvest': statsData['post_harvest_count'] ?? 0,
              'Ready to Eat': statsData['ready_to_eat_count'] ?? 0,
            };
          });

          debugPrint('✅ Dashboard loaded shot statistics: Total=$totalShots');
        } else {
          debugPrint(
            '⚠️ Invalid data format or no data: ${data?['message'] ?? 'Unknown error'}',
          );
        }
      } else {
        debugPrint('❌ HTTP ${response.statusCode}: ${response.reasonPhrase}');
      }
    } catch (e) {
      debugPrint('❌ fetchShotStatistics error: $e');
    }
  }

  Future<void> fetchStats() async {
    // Helper to perform GET requests with optional session cookie
    Future<http.Response> getWithCookie(String url) async {
      final headers = <String, String>{'Accept': 'application/json'};
      // Attach stored PHP session cookie if available
      try {} catch (_) {}
      if (MySQLAuthService.sessionCookie != null) {
        headers['Cookie'] = MySQLAuthService.sessionCookie!;
      }
      final res = await http.get(Uri.parse(url), headers: headers);
      debugPrint(
        'GET $url -> status=${res.statusCode}, bodySnippet=${res.body.replaceAll(RegExp(r"\n"), ' ').substring(0, res.body.length > 200 ? 200 : res.body.length)}',
      );
      return res;
    }

    // Users - using fetch_all.php for total count
    final usersRes = await getWithCookie(
      'https://harvesttogo.is-great.org/back/fetch_all.php',
    );
    if (!mounted) return; // Check if widget is still mounted

    debugPrint('👥 Users API Status: ${usersRes.statusCode}');

    if (usersRes.statusCode == 200) {
      final data = safeJsonDecode(usersRes.body);
      debugPrint(
        '👥 Users API Response: ${data != null ? "Parsed successfully" : "Failed to parse"}',
      );

      if (data != null &&
          data['status'] == 'success' &&
          data['users'] is List &&
          mounted) {
        debugPrint('👥 Total users: ${data['users'].length}');

        final usersList = List<Map<String, dynamic>>.from(data['users']);

        // Count verified and pending users separately
        int verified = 0;
        int pending = 0;

        for (var user in usersList) {
          final status = user['status']?.toString().toLowerCase() ?? '';
          if (status == 'verified') {
            verified++;
          } else if (status == 'pending') {
            pending++;
          }
        }

        setState(() {
          userCount = data['users'].length;
          verifiedUserCount = verified;
          pendingUserCount = pending;

          debugPrint('👥 Verified: $verified, Pending: $pending');

          if (usersList.isNotEmpty) {
            // Filter for pending or verified users only
            final filteredUsers =
                usersList.where((user) {
                  final status = user['status']?.toString().toLowerCase() ?? '';
                  return status == 'pending' || status == 'verified';
                }).toList();

            if (filteredUsers.isNotEmpty) {
              // Sort by user_id (highest/latest ID first)
              filteredUsers.sort((a, b) {
                final aId = int.tryParse(a['id']?.toString() ?? '0') ?? 0;
                final bId = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
                return bId.compareTo(aId); // Highest ID first (latest user)
              });

              final u = filteredUsers.first;
              latestUser = '${u['firstname']} ${u['lastname']}';
              latestUserEmail = u['email'] ?? '';
              debugPrint(
                '👥 Latest user: $latestUser (ID: ${u['id']}, Email: $latestUserEmail) - Status: ${u['status']}',
              );
            } else {
              debugPrint('⚠️ No pending or verified users found');
            }
          }
        });
      } else {
        debugPrint('❌ Users API: Invalid data or structure');
        if (data != null) {
          debugPrint('❌ Data keys: ${data.keys.toList()}');
        }
      }
    } else {
      debugPrint('❌ Users API HTTP Error: ${usersRes.statusCode}');
    }

    if (!mounted) return; // Check if widget is still mounted before continuing

    // Farms
    final farmRes = await getWithCookie(
      'https://harvesttogo.is-great.org/back/fetch_farm.php',
    );
    if (!mounted) return; // Check again after async operation

    if (farmRes.statusCode == 200) {
      final data = safeJsonDecode(farmRes.body);
      if (data != null && mounted) {
        // Check mounted before setState
        setState(() {
          farmCount = data['farm_count'] ?? 0;
        });
      } else {
        debugPrint(
          'fetchStats: fetch_farm.php returned non-JSON or malformed response',
        );
      }
    }

    if (!mounted) return; // Check if widget is still mounted before continuing

    // Tips
    final tipsRes = await getWithCookie(
      'https://harvesttogo.is-great.org/back/fetch_tips_stats.php',
    );
    if (tipsRes.statusCode == 200) {
      final data = safeJsonDecode(tipsRes.body);
      if (data != null) {
        setState(() {
          tipsPublished = data['published'] ?? 0;
          tipsDraft = data['drafts'] ?? 0;
        });
      } else {
        debugPrint(
          'fetchStats: fetch_tips_stats.php returned non-JSON or malformed response',
        );
      }
    }
    // Reports
    final reportRes = await getWithCookie(
      'https://harvesttogo.is-great.org/back/report/fetch_reports.php',
    );
    if (reportRes.statusCode == 200) {
      final data = safeJsonDecode(reportRes.body);
      if (data != null) {
        setState(() {
          reportCount = (data['reports'] as List?)?.length ?? 0;
        });
      } else {
        debugPrint(
          'fetchStats: report/fetch_reports.php returned non-JSON or malformed response',
        );
      }
    }
    // Latest Tip
    final latestTipRes = await getWithCookie(
      'https://harvesttogo.is-great.org/back/get/get_tips.php?status=published',
    );
    if (latestTipRes.statusCode == 200) {
      final data = safeJsonDecode(latestTipRes.body);
      if (data != null &&
          data['status'] == 'success' &&
          data['tips'] is List &&
          data['tips'].isNotEmpty) {
        final sorted = List<Map<String, dynamic>>.from(data['tips'])..sort(
          (a, b) => DateTime.parse(
            b['created_at'],
          ).compareTo(DateTime.parse(a['created_at'])),
        );
        setState(() {
          latestTip = sorted.first['title'] ?? '';
          latestTipAuthor = sorted.first['author_name'] ?? 'Admin';
        });
      } else if (data == null) {
        debugPrint(
          'fetchStats: get_tips.php returned non-JSON or malformed response',
        );
      }
    }
    // Barangay Rankings - Current Month
    final now = DateTime.now();
    // Note: PHP expects month index (0-11), so we subtract 1
    final monthIndex = now.month - 1;
    final barangayUrl =
        'https://harvesttogo.is-great.org/back/fetch_barangay_stats.php?period=monthly&year=${now.year}&month=$monthIndex';
    debugPrint('📊 Fetching Barangay Rankings: $barangayUrl');

    final rankingRes = await getWithCookie(barangayUrl);
    if (rankingRes.statusCode == 200) {
      final data = safeJsonDecode(rankingRes.body);
      debugPrint('📊 Barangay Response Status: ${rankingRes.statusCode}');
      debugPrint(
        '📄 Barangay Response: ${rankingRes.body.length > 300 ? "${rankingRes.body.substring(0, 300)}..." : rankingRes.body}',
      );

      if (data != null && data['success'] == true && data['data'] != null) {
        final barangayList = List<Map<String, dynamic>>.from(data['data']);
        setState(() {
          barangayLabels =
              barangayList.map((b) => b['barangay'].toString()).toList();
          barangayData =
              barangayList.map((b) {
                final harvest = b['total_harvest'];
                if (harvest is num) {
                  return harvest.toInt();
                }
                return int.tryParse(harvest.toString()) ?? 0;
              }).toList();
          barangayFruitTypes =
              barangayList
                  .map((b) => b['fruit_types']?.toString() ?? 'Unknown')
                  .toList();
        });
        debugPrint(
          '✅ Loaded ${barangayLabels.length} barangays for ${now.month}/${now.year}',
        );
      } else {
        debugPrint(
          '⚠️ Barangay stats returned no data or failed: ${data?['error'] ?? 'Unknown error'}',
        );
        setState(() {
          barangayLabels = [];
          barangayData = [];
          barangayFruitTypes = [];
        });
      }
    } else {
      debugPrint('❌ Barangay stats HTTP ${rankingRes.statusCode}');
      setState(() {
        barangayLabels = [];
        barangayData = [];
        barangayFruitTypes = [];
      });
    }

    // Keep farmer data empty for now (not needed for dashboard)
    setState(() {
      farmerLabels = [];
      farmerData = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        // Stats Row - Make cards clickable
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.7, // Adjust for your preferred width:height
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            GestureDetector(
              onTap: () {
                // Navigate to User Management tab (index 3)
                final dashboardState =
                    context.findAncestorStateOfType<AdminDashboardState>();
                dashboardState?._onItemTapped(3);
              },
              child: _StatCard(
                label: "Total Users",
                value: verifiedUserCount.toString(),
                subValue: "Pending: $pendingUserCount",
              ),
            ),
            _StatCard(label: "Total Farms", value: farmCount.toString()),
            GestureDetector(
              onTap: () {
                // Navigate to Tips Management tab (index 2)
                final dashboardState =
                    context.findAncestorStateOfType<AdminDashboardState>();
                dashboardState?._onItemTapped(2);
              },
              child: _StatCard(
                label: "Tips Uploaded",
                value: tipsPublished.toString(),
                subValue: "Drafts: $tipsDraft",
              ),
            ),
            GestureDetector(
              onTap: () {
                // Navigate to User Reports - this can be a push since it's not in bottom nav
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => AdminReportsPage()),
                );
              },
              child: _StatCard(
                label: "Total Reports",
                value: reportCount.toString(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // --- Monitor and Report Buttons - Modern Responsive Design ---
        LayoutBuilder(
          builder: (context, constraints) {
            final screenWidth = MediaQuery.of(context).size.width;
            final isSmallScreen = screenWidth < 360;

            return Row(
              children: [
                Expanded(
                  child: _ModernActionButton(
                    icon: Icons.monitor_heart_outlined,
                    label: "Monitor",
                    subtitle: "Track Distribution",
                    gradientColors: [Color(0xFF347928), Color(0xFF4a9d35)],
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => DistriTrackingPage(),
                        ),
                      );
                    },
                    isSmallScreen: isSmallScreen,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _ModernActionButton(
                    icon: Icons.report_outlined,
                    label: "Reports",
                    subtitle: "View Reports",
                    gradientColors: [Color(0xFF347928), Color(0xFF4a9d35)],
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AdminReportsPage(),
                        ),
                      );
                    },
                    isSmallScreen: isSmallScreen,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        // --- End move ---

        // Harvest Rankings Section
        const Text(
          "Harvest Rankings",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () {
            // Navigate to Statistics page with Harvest Rankings tab (0)
            final dashboardState =
                context.findAncestorStateOfType<AdminDashboardState>();
            dashboardState?._navigateToStatisticsTab(0);
          },
          child: _HarvestRankingsTable(
            barangayLabels: barangayLabels,
            barangayData: barangayData,
            barangayFruitTypes: barangayFruitTypes,
          ),
        ),
        const SizedBox(height: 24),

        // Statistics Section
        const Text(
          "Statistics",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () {
            // Navigate to Statistics page with Statistics tab (1)
            final dashboardState =
                context.findAncestorStateOfType<AdminDashboardState>();
            dashboardState?._navigateToStatisticsTab(1);
          },
          child: _ShotStatisticsTable(
            totalShots: totalShots,
            shotsByStage: shotsByStage,
          ),
        ),
        const SizedBox(height: 24),
        // Latest User & Tip
        const Text(
          "Tips",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Color(0xFF347928),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _InfoCard(
              title: "Latest User",
              content:
                  latestUser.isNotEmpty
                      ? "$latestUser\n${latestUserEmail.isNotEmpty ? latestUserEmail : ''}"
                      : "No users found.",
              onTap: () {
                // Navigate to User Management tab (index 3)
                final dashboardState =
                    context.findAncestorStateOfType<AdminDashboardState>();
                dashboardState?._onItemTapped(3);
              },
            ),
            _InfoCard(
              title: "Latest Tip Uploaded",
              content:
                  latestTip.isNotEmpty
                      ? "$latestTip\nby $latestTipAuthor"
                      : "No tips found.",
              onTap: () {
                // Navigate to Tips Management tab (index 2)
                final dashboardState =
                    context.findAncestorStateOfType<AdminDashboardState>();
                dashboardState?._onItemTapped(2);
              },
              maxLines: 2, // Ensures ellipsis if too long
            ),
          ],
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

// Stat Card Widget - Modernized with consistent design
class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? subValue;
  const _StatCard({required this.label, required this.value, this.subValue});
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 360;
    final isTinyScreen = screenWidth < 340;

    // Responsive font sizes - reduced for small screens
    double labelFontSize = isTinyScreen ? 11.0 : (isSmallScreen ? 11.5 : 13.0);
    double valueFontSize = isTinyScreen ? 24.0 : (isSmallScreen ? 26.0 : 32.0);
    double subValueFontSize = isTinyScreen ? 8.0 : (isSmallScreen ? 8.5 : 10.0);
    double cardPadding = isTinyScreen ? 8.0 : (isSmallScreen ? 10.0 : 16.0);
    double spacing = isTinyScreen ? 4.0 : (isSmallScreen ? 5.0 : 8.0);

    return Container(
      width: (screenWidth - 56) / 2,
      padding: EdgeInsets.all(cardPadding),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Color(0xFFFAFAFA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF347928).withOpacity(0.15),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: Color(0xFF347928).withOpacity(0.08),
          width: 1.5,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: labelFontSize,
                    color: Color(0xFF347928).withOpacity(0.8),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    height: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              SizedBox(height: spacing),
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: valueFontSize,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF347928),
                      height: 1,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              if (subValue != null) ...[
                SizedBox(height: spacing * 0.5),
                Flexible(
                  child: Text(
                    subValue!,
                    style: TextStyle(
                      fontSize: subValueFontSize,
                      color: Colors.black45,
                      fontWeight: FontWeight.w500,
                      height: 1.1,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

// Info Card Widget - Modernized with consistent design
class _InfoCard extends StatelessWidget {
  final String title;
  final String content;
  final VoidCallback? onTap;
  final int maxLines;
  const _InfoCard({
    required this.title,
    required this.content,
    this.onTap,
    this.maxLines = 2,
  });
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 360;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: (screenWidth - 56) / 2,
          height: isSmallScreen ? 90 : 100,
          padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0xFF347928).withOpacity(0.08),
                Color(0xFF347928).withOpacity(0.12),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Color(0xFF347928).withOpacity(0.15),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
            border: Border.all(
              color: Color(0xFF347928).withOpacity(0.15),
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: isSmallScreen ? 11 : 12,
                  color: Color(0xFF347928).withOpacity(0.8),
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Text(
                  content,
                  style: TextStyle(
                    fontSize: isSmallScreen ? 12 : 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF347928),
                  ),
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Harvest Rankings Table Widget
class _HarvestRankingsTable extends StatelessWidget {
  final List<String> barangayLabels;
  final List<int> barangayData;
  final List<String> barangayFruitTypes;

  const _HarvestRankingsTable({
    required this.barangayLabels,
    required this.barangayData,
    required this.barangayFruitTypes,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthName =
        [
          'January',
          'February',
          'March',
          'April',
          'May',
          'June',
          'July',
          'August',
          'September',
          'October',
          'November',
          'December',
        ][now.month - 1];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Color(0xFFFAFAFA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF347928).withOpacity(0.15),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: Color(0xFF347928).withOpacity(0.08),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.emoji_events, color: Color(0xFF347928), size: 22),
              const SizedBox(width: 8),
              Text(
                'Barangay Rankings - $monthName ${now.year}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Color(0xFF347928),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (barangayLabels.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No data available for this month',
                  style: TextStyle(color: Colors.black54, fontSize: 14),
                ),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Color(0xFF347928).withOpacity(0.2),
                  width: 1,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Table(
                  columnWidths: const {
                    0: FixedColumnWidth(45), // Rank
                    1: FlexColumnWidth(2), // Barangay
                    2: FlexColumnWidth(2), // Fruit Types
                    3: FixedColumnWidth(70), // Harvest
                  },
                  border: TableBorder.symmetric(
                    inside: BorderSide(
                      color: Color(0xFF347928).withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  children: [
                    // Header
                    TableRow(
                      decoration: BoxDecoration(
                        color: Color(0xFF347928).withOpacity(0.1),
                      ),
                      children: [
                        _buildTableCell('Rank', isHeader: true),
                        _buildTableCell('Barangay', isHeader: true),
                        _buildTableCell('Fruits', isHeader: true),
                        _buildTableCell('Harvest', isHeader: true),
                      ],
                    ),
                    // Data rows (top 5)
                    ...List.generate(
                      barangayLabels.length > 5 ? 5 : barangayLabels.length,
                      (i) => TableRow(
                        children: [
                          _buildTableCell((i + 1).toString()),
                          _buildTableCell(barangayLabels[i]),
                          _buildTableCell(
                            i < barangayFruitTypes.length
                                ? barangayFruitTypes[i]
                                : 'Unknown',
                          ),
                          _buildTableCell(
                            barangayData[i].toString(),
                            isBold: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (barangayLabels.length > 5)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Tap to view all ${barangayLabels.length} barangays',
                style: TextStyle(
                  color: Color(0xFF347928),
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeaderCell(String text) {
    return _buildTableCell(text, isHeader: true);
  }

  Widget _buildTableCell(
    String text, {
    bool isHeader = false,
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: isHeader ? 13 : 12,
          fontWeight: isHeader || isBold ? FontWeight.bold : FontWeight.normal,
          color: isHeader ? Color(0xFF347928) : Colors.black87,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

// Shot Statistics Table Widget
class _ShotStatisticsTable extends StatelessWidget {
  final int totalShots;
  final Map<String, int> shotsByStage;

  const _ShotStatisticsTable({
    required this.totalShots,
    required this.shotsByStage,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthName =
        [
          'January',
          'February',
          'March',
          'April',
          'May',
          'June',
          'July',
          'August',
          'September',
          'October',
          'November',
          'December',
        ][now.month - 1];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Color(0xFFFAFAFA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF347928).withOpacity(0.15),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: Color(0xFF347928).withOpacity(0.08),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.analytics, color: Color(0xFF347928), size: 22),
              const SizedBox(width: 8),
              Text(
                'Shot Statistics - $monthName ${now.year}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Color(0xFF347928),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Total Summary
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Color(0xFF347928).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Color(0xFF347928).withOpacity(0.2)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Total Shots',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                Text(
                  totalShots.toString(),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF347928),
                  ),
                ),
              ],
            ),
          ),
          if (shotsByStage.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Color(0xFF347928).withOpacity(0.2),
                  width: 1,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(),
                    1: FixedColumnWidth(80),
                    2: FixedColumnWidth(80),
                  },
                  border: TableBorder.symmetric(
                    inside: BorderSide(
                      color: Color(0xFF347928).withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  children: [
                    // Header
                    TableRow(
                      decoration: BoxDecoration(
                        color: Color(0xFF347928).withOpacity(0.1),
                      ),
                      children: [
                        _buildTableCell('Stage', isHeader: true),
                        _buildTableCell('Count', isHeader: true),
                        _buildTableCell('%', isHeader: true),
                      ],
                    ),
                    // Data rows
                    ...shotsByStage.entries.map((entry) {
                      final percentage =
                          totalShots > 0
                              ? ((entry.value / totalShots) * 100)
                                  .toStringAsFixed(1)
                              : '0.0';
                      return TableRow(
                        children: [
                          _buildTableCell(entry.key),
                          _buildTableCell(entry.value.toString(), isBold: true),
                          _buildTableCell('$percentage%'),
                        ],
                      );
                    }).toList(),
                  ],
                ),
              ),
            ),
          ],
          if (shotsByStage.isEmpty && totalShots == 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No shot data available for this month',
                  style: TextStyle(color: Colors.black54, fontSize: 14),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTableCell(
    String text, {
    bool isHeader = false,
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: isHeader ? 13 : 12,
          fontWeight: isHeader || isBold ? FontWeight.bold : FontWeight.normal,
          color: isHeader ? Color(0xFF347928) : Colors.black87,
        ),
        textAlign: isHeader || isBold ? TextAlign.center : TextAlign.left,
      ),
    );
  }
}

// Modern Action Button Widget - Responsive and Beautiful
class _ModernActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final List<Color> gradientColors;
  final VoidCallback onPressed;
  final bool isSmallScreen;

  const _ModernActionButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.gradientColors,
    required this.onPressed,
    this.isSmallScreen = false,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final iconSize = isSmallScreen ? 28.0 : 32.0;
    final labelSize = isSmallScreen ? 15.0 : 17.0;
    final subtitleSize = isSmallScreen ? 10.0 : 12.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: EdgeInsets.symmetric(
            vertical: isSmallScreen ? 16 : 20,
            horizontal: isSmallScreen ? 12 : 16,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: gradientColors[0].withOpacity(0.4),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: iconSize, color: Colors.white),
              ),
              SizedBox(height: isSmallScreen ? 8 : 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: labelSize,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 0.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: subtitleSize,
                  color: Colors.white.withOpacity(0.9),
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
