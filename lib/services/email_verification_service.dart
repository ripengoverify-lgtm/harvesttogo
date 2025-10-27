import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class EmailVerificationService {
  // Base URL - update based on your network configuration
  static String baseUrl = 'https://harvesttogo.is-great.org/back';

  // Configure based on your environment (development, testing, production)
  static void configureBaseUrl(String url) {
    baseUrl = url;
  }

  // Send verification code to email
  static Future<Map<String, dynamic>> sendVerificationEmail(
    String email,
  ) async {
    try {
      debugPrint('Sending verification to: $email');

      final response = await http.post(
        Uri.parse('$baseUrl/send_verification.php'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'email': email}),
      );

      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      // Check if response is HTML error (PHP error output)
      if (response.body.trim().startsWith('<')) {
        debugPrint('⚠️ PHP Error detected in response');
        // Extract error message from HTML
        String errorMsg =
            'Server configuration error. Please check PHPMailer setup.';
        if (response.body.contains('PHPMailer files not found')) {
          errorMsg =
              'PHPMailer configuration error. Please contact administrator.';
        }
        return {'success': false, 'message': errorMsg};
      }

      // Try to parse JSON response
      try {
        return jsonDecode(response.body);
      } catch (jsonError) {
        debugPrint('JSON parse error: $jsonError');
        return {
          'success': false,
          'message': 'Invalid server response. Please try again later.',
        };
      }
    } catch (e) {
      debugPrint('Send verification error: $e');
      return {'success': false, 'message': 'Network error: ${e.toString()}'};
    }
  }

  // Verify the code
  static Future<Map<String, dynamic>> verifyCode(
    String email,
    String code,
  ) async {
    try {
      debugPrint('Verifying code for: $email, code: $code');

      final response = await http.post(
        Uri.parse('$baseUrl/verify_email_code.php'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'email': email, 'code': code}),
      );

      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      // Check if response is HTML error (PHP error output)
      if (response.body.trim().startsWith('<')) {
        debugPrint('⚠️ PHP Error detected in response');
        return {
          'status': 'error',
          'message':
              'Server configuration error. Please contact administrator.',
          'verified': false,
        };
      }

      // Try to parse JSON response
      try {
        return jsonDecode(response.body);
      } catch (jsonError) {
        debugPrint('JSON parse error: $jsonError');
        return {
          'status': 'error',
          'message': 'Invalid server response. Please try again later.',
          'verified': false,
        };
      }
    } catch (e) {
      debugPrint('Verify code error: $e');
      return {
        'status': 'error',
        'message': 'Network error: ${e.toString()}',
        'verified': false,
      };
    }
  }

  // Register the user
  static Future<Map<String, dynamic>> registerUser(
    Map<String, dynamic> userData,
  ) async {
    try {
      debugPrint('Registering user with email: ${userData['email']}');

      // Create form data and convert everything to strings
      final data = <String, String>{};
      userData.forEach((key, value) {
        data[key] = value?.toString().trim() ?? '';
      });

      // Check for empty required fields
      final emptyFields =
          data.entries
              .where((entry) => entry.value.isEmpty)
              .map((entry) => entry.key)
              .toList();

      if (emptyFields.isNotEmpty) {
        debugPrint('Empty required fields: $emptyFields');
        return {
          'status': 'error',
          'message': 'Required fields missing: ${emptyFields.join(", ")}',
        };
      }

      debugPrint('Form data to be sent: ${jsonEncode(data)}');

      // Convert data to x-www-form-urlencoded format
      final encodedData = data.entries
          .map(
            (e) =>
                '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
          )
          .join('&');

      debugPrint('Encoded data: $encodedData');

      final response = await http.post(
        Uri.parse('$baseUrl/insert.php'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(data),
      );

      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      if (response.statusCode != 200) {
        return {
          'status': 'error',
          'message': 'Server error: ${response.statusCode}',
        };
      }

      try {
        // Check if response is HTML error
        if (response.body.trim().startsWith('<')) {
          return {
            'status': 'error',
            'message':
                'Server configuration error. Please contact administrator.',
          };
        }
        return jsonDecode(response.body);
      } catch (e) {
        debugPrint('Failed to parse response: $e');
        return {
          'status': 'error',
          'message': 'Server error. Please try again later.',
        };
      }
    } catch (e) {
      debugPrint('Register user error: $e');
      return {'status': 'error', 'message': 'Network error: ${e.toString()}'};
    }
  }
}
