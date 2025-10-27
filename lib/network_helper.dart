import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

/// Network Helper class to check backend connectivity
class NetworkHelper {
  /// Base URL for the API
  final String baseUrl;
  
  /// Debug mode flag
  final bool debug;
  
  /// Constructor
  NetworkHelper({required this.baseUrl, this.debug = false});
  
  /// Test connection to the PHPMailer backend
  Future<Map<String, dynamic>> testPHPMailerConnection() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/check_phpmailer.php'),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 10));
      
      if (debug) {
        debugPrint('PHPMailer Check Response: ${response.body}');
      }
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        return {
          'success': false,
          'message': 'HTTP Error: ${response.statusCode}',
          'body': response.body
        };
      }
    } catch (e) {
      if (debug) {
        debugPrint('PHPMailer Check Error: $e');
      }
      return {
        'success': false,
        'message': 'Connection error: $e'
      };
    }
  }
  
  /// Check if backend is reachable
  Future<bool> isBackendReachable() async {
    try {
      final response = await http.get(
        Uri.parse(baseUrl),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      if (debug) {
        debugPrint('Backend Connectivity Error: $e');
      }
      return false;
    }
  }
  
  /// Show connectivity test dialog
  static Future<void> showConnectivityTestDialog(BuildContext context, String baseUrl) async {
    final helper = NetworkHelper(baseUrl: baseUrl, debug: true);
    
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Testing Backend Connection'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Testing connection to backend...'),
            ],
          ),
        );
      },
    );
    
    // Test connection
    final result = await helper.testPHPMailerConnection();
    
    // Pop loading dialog
    if (context.mounted) Navigator.of(context).pop();
    
    // Show result dialog
    if (context.mounted) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(result['success'] == true 
              ? 'Connection Successful' 
              : 'Connection Failed'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(result['message'] ?? 'No message'),
                  const SizedBox(height: 16),
                  const Text('Details:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(const JsonEncoder.withIndent('  ').convert(result)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      );
    }
  }
}
