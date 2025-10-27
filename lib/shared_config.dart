import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:http/http.dart' as http;

/// Shared configuration class for cross-platform settings
class SharedConfig {
  /// Whether the app is running on the web
  static bool get isWeb => kIsWeb;
  
  /// Whether the app is running on Android
  static bool get isAndroid => !kIsWeb && Platform.isAndroid;
  
  /// Whether the app is running on iOS
  static bool get isIOS => !kIsWeb && Platform.isIOS;
  
  /// API base URL
  static String get apiBaseUrl {
    // Use production URL for all platforms
    return 'https://harvesttogo.is-great.org/back';
  }
  
  /// PHPMailer base paths
  static Map<String, String> get phpMailerPaths {
    return {
      'flutter': 'ripengo-001/ripengo/assets/phpmailer/PHPMailer-6.8.1',
      'react': 'ripen/src/assets/phpmailer/PHPMailer-6.8.1'
    };
  }
  
  /// Test if the connection to the backend is working
  static Future<bool> testBackendConnection() async {
    try {
      // Simple HTTP GET request to test connectivity
      final response = await http.get(
        Uri.parse('$apiBaseUrl/check_phpmailer.php'),
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('Error testing backend connection: $e');
      return false;
    }
  }
}
