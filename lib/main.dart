import 'package:flutter/material.dart';
import 'login_page.dart';
import 'users/user_dashboard.dart';
import 'signup.dart';
import 'admin/admin_dashboard.dart';
import 'widgets/notification_overlay_manager.dart';
import 'services/notification_service.dart';
import 'services/local_notification_service.dart';
import 'services/background_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize notification services (simplified version)
  await _initializeNotifications();
  
  runApp(const RipeNGoApp());
}

Future<void> _initializeNotifications() async {
  // Initialize in-app notification service
  final notificationService = NotificationService();
  notificationService.init();
  
  // Initialize simplified local notification service
  final localNotificationService = LocalNotificationService();
  await localNotificationService.init();
  
  // Initialize simplified background service
  try {
    await BackgroundService.initializeBackgroundService();
  } catch (e) {
    debugPrint('Error initializing background service: $e');
  }
}

class RipeNGoApp extends StatelessWidget {
  const RipeNGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return NotificationOverlayManager(
      child: MaterialApp(
        theme: ThemeData(
          useMaterial3: false,
          colorScheme: ColorScheme.fromSeed(seedColor: Color(0xFF347928)),
          fontFamily: 'Roboto', // Set default font family
          textTheme: const TextTheme(
            headlineLarge: TextStyle(fontFamily: 'Roboto Condensed'),
            headlineMedium: TextStyle(fontFamily: 'Roboto Condensed'),
            headlineSmall: TextStyle(fontFamily: 'Roboto Condensed'),
            titleLarge: TextStyle(fontFamily: 'Roboto Condensed'),
            titleMedium: TextStyle(fontFamily: 'Roboto Condensed'),
            titleSmall: TextStyle(fontFamily: 'Roboto Condensed'),
            bodyLarge: TextStyle(fontFamily: 'Roboto'),
            bodyMedium: TextStyle(fontFamily: 'Roboto'),
            bodySmall: TextStyle(fontFamily: 'Roboto'),
            labelLarge: TextStyle(fontFamily: 'Roboto SemiCondensed'),
            labelMedium: TextStyle(fontFamily: 'Roboto SemiCondensed'),
            labelSmall: TextStyle(fontFamily: 'Roboto SemiCondensed'),
          ),
        ),
        debugShowCheckedModeBanner: false,
        home: MainScreen(),
        routes: {
          '/admin_dashboard':
              (context) => AdminDashboard(
                userRole: 1,
                userData: {
                  'id': '', // Add default values
                  'name': '', // Add default values
                  'email': '', // Add default values
                  'role': '1', // Add default values
                },
              ),
          '/user_dashboard': (context) => UserDash(),
          '/signup': (context) => SignUpScreen(),
        },
      ),
    );
  }

}

class MainScreen extends StatelessWidget {
  // Ensure the class name is consistent
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    
    // Calculate responsive sizes
    final logoHeight = screenHeight * 0.15; // 15% of screen height
    final buttonWidth = screenWidth * 0.75; // 75% of screen width
    final padding = screenWidth * 0.1; // 10% of screen width for horizontal padding
    
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: padding),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: screenHeight - MediaQuery.of(context).padding.top - MediaQuery.of(context).padding.bottom,
            ),
            child: IntrinsicHeight(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Flexible spacing at the top
                  Flexible(
                    flex: 2,
                    child: SizedBox(height: screenHeight * 0.05),
                  ),
                  
                  // Logo with responsive height
                  Image.asset(
                    'assets/logo2.png', 
                    height: logoHeight.clamp(80.0, 200.0), // Minimum 80, maximum 200
                  ),
                  
                  SizedBox(height: screenHeight * 0.025),
                  
                  // Title text
                  Text(
                    "Explore the app",
                    style: TextStyle(
                      fontSize: screenWidth * 0.06, // Responsive font size
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF347928),
                    ),
                  ),
                  
                  SizedBox(height: screenHeight * 0.015),
                  
                  // Description text with responsive font size
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                    child: Text(
                      "Equipping farmers with a smart solution to monitor, analyze, and manage fruit ripeness and productivity in one place.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: (screenWidth * 0.04).clamp(12.0, 18.0), // Responsive with limits
                        color: Colors.black54,
                      ),
                    ),
                  ),
                  
                  SizedBox(height: screenHeight * 0.04),
                  
                  // Sign In button
                  SizedBox(
                    width: buttonWidth.clamp(250.0, 350.0), // Responsive width with limits
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          horizontal: 50, 
                          vertical: screenHeight * 0.015,
                        ),
                        backgroundColor: Colors.white.withOpacity(0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: BorderSide(color: Color(0xFF347928), width: 1.5),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => LoginPage()),
                        );
                      },
                      child: Text(
                        "Sign In",
                        style: TextStyle(
                          color: Color(0xFF347928),
                          fontWeight: FontWeight.w600,
                          fontSize: (screenWidth * 0.04).clamp(14.0, 18.0),
                        ),
                      ),
                    ),
                  ),
                  
                  SizedBox(height: screenHeight * 0.015),
                  
                  // Create account button
                  SizedBox(
                    width: buttonWidth.clamp(250.0, 350.0), // Responsive width with limits
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          horizontal: 50, 
                          vertical: screenHeight * 0.015,
                        ),
                        backgroundColor: Colors.white.withOpacity(0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: BorderSide(color: Color(0xFF347928), width: 1.5),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => SignUpScreen()),
                        );
                      },
                      child: Text(
                        "Create account",
                        style: TextStyle(
                          color: Color(0xFF347928),
                          fontSize: (screenWidth * 0.04).clamp(14.0, 18.0),
                        ),
                      ),
                    ),
                  ),
                  
                  // Flexible spacing at the bottom
                  Flexible(
                    flex: 1,
                    child: SizedBox(height: screenHeight * 0.02),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
