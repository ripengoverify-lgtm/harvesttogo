import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class NetworkHelper {
  // Check if the backend is reachable
  static Future<bool> isBackendReachable(String url) async {
    try {
      final response = await http.get(Uri.parse(url))
          .timeout(const Duration(seconds: 5));
      
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('Backend connectivity check failed: $e');
      return false;
    }
  }

  // Get the base URL based on environment
  static String getBaseUrl() {
    if (kReleaseMode) {
      // Production URL
      return 'https://your-production-domain.com/back';
    } else {
  // Try to determine local network configuration
  return 'https://harvesttogo.is-great.org/back';
    }
  }

  // Check if we're running on the same machine as the backend (useful for development)
  static Future<bool> isRunningOnSameMachine() async {
    try {
      final interfaces = await NetworkInterface.list();
      final ips = interfaces
          .expand((interface) => interface.addresses)
          .map((addr) => addr.address)
          .toList();

      // Check if our known backend IP matches one of our local IPs
  return ips.contains('harvesttogo.is-great.org');
    } catch (e) {
      debugPrint('Network interface check failed: $e');
      return false;
    }
  }
}
