// shared_config.dart - Configuration file for Flutter and React apps to share
// This file helps ensure consistent configuration between Flutter and React apps

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class SharedConfig {
  // Base URL for API endpoints
  static String _baseApiUrl = 'https://harvesttogo.is-great.org/back';
  static String get baseApiUrl => _baseApiUrl;

  // Environment settings
  static bool isProduction = true;
  static String version = '1.0.0';

  // Feature flags
  static bool enableEmailVerification = true;
  static bool enablePasswordReset = true;
  static bool enableRememberMe = true;

  // Network settings
  static int timeoutMs = 30000; // 30 seconds
  static int retryAttempts = 3;

  // Load config from the server
  static Future<void> loadFromServer() async {
    try {
      if (kReleaseMode) {
        // Use production URL in release mode
        _baseApiUrl = 'https://your-production-domain.com/back';
        isProduction = true;
      }

      final response = await http
          .get(Uri.parse('$_baseApiUrl/shared_config.php'))
          .timeout(Duration(seconds: 10));

      if (response.statusCode == 200) {
        final config = jsonDecode(response.body);

        // Update settings from server
        _baseApiUrl = config['api']['base_url'] ?? _baseApiUrl;
        version = config['version'] ?? version;
        enableEmailVerification =
            config['features']['email_verification'] ?? true;
        enablePasswordReset = config['features']['password_reset'] ?? true;
        enableRememberMe = config['features']['remember_me'] ?? true;
        timeoutMs = config['api']['timeout'] ?? 30000;
        retryAttempts = config['api']['retry_attempts'] ?? 3;

        debugPrint('✅ Loaded shared config from server');
      } else {
        debugPrint('❌ Failed to load shared config: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('❌ Error loading shared config: $e');
      // Continue with default values
    }
  }
}
