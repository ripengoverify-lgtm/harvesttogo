import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart';

class MySQLAuthService {
  static Map<String, dynamic>? userData;
  // Store session cookie string (e.g., PHPSESSID=...; path=/; HttpOnly)
  static String? sessionCookie;

  // Get the current user's barangay name
  static String getUserBarangay() {
    return userData?['barangay']?.toString() ?? '';
  }

  Future<Map<String, dynamic>?> loginUser({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('https://harvesttogo.is-great.org/back/login.php'),
      headers: <String, String>{
        'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Accept': 'application/json, text/plain, */*',
        'Accept-Language': 'en-US,en;q=0.9',
        'Accept-Encoding': 'gzip, deflate, br',
        'Connection': 'keep-alive',
        'Origin': 'https://harvesttogo.is-great.org',
        'Referer': 'https://harvesttogo.is-great.org/',
      },
      body: {'email': email, 'password': password},
    );

  if (response.statusCode == 200) {
      try {
        // Capture Set-Cookie header if present so we can reuse session for subsequent requests
        final setCookie = response.headers['set-cookie'];
        if (setCookie != null && setCookie.isNotEmpty) {
          // Keep only the cookie name=value pair (strip attributes like Path, HttpOnly)
          final cookiePair = setCookie.split(';').first.trim();
          sessionCookie = cookiePair;
      debugPrint('MySQLAuthService: captured sessionCookie=$sessionCookie');
        }
        final responseBody = jsonDecode(response.body);
        if (responseBody['status'] == 'success') {
          userData = responseBody['data']; // <-- Save user data statically
          return responseBody['data'];
        } else {
          userData = null; // <-- Clear on failed login
          return {'error': responseBody['message']};
        }
      } catch (e) {
        debugPrint("Response body is not valid JSON: ${response.body}");
        debugPrint("Error details: $e");
        userData = null;
        // Check if response is HTML (anti-bot protection)
        if (response.body.trim().startsWith('<')) {
          return {'error': 'Server anti-bot protection detected. Please contact support or try a different hosting provider.'};
        }
        return {'error': 'Invalid response from server'};
      }
    } else {
      userData = null;
      return {'error': 'Error: ${response.reasonPhrase}'};
    }
  }

  Future<Map<String, dynamic>?> logoutUser({
    required String userId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('https://harvesttogo.is-great.org/back/logout.php'),
        headers: <String, String>{
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Accept': 'application/json, text/plain, */*',
          'Accept-Language': 'en-US,en;q=0.9',
          'Connection': 'keep-alive',
        },
        body: {'user_id': userId},
      );

      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        userData = null; // Clear user data on logout
        return responseBody;
      } else {
        return {'error': 'Error: ${response.reasonPhrase}'};
      }
    } catch (e) {
      debugPrint("Logout error: $e");
      return {'error': 'Network error during logout'};
    }
  }
}

// Get the current user's barangay information
class UserBarangay {
  final String name;
  final int id;

  UserBarangay({required this.name, required this.id});
}

UserBarangay getCurrentUserBarangay() {
  if (MySQLAuthService.userData != null) {
    return UserBarangay(
      name: MySQLAuthService.userData!['barangay']?.toString() ?? '',
      id: int.tryParse(MySQLAuthService.userData!['barangay_id']?.toString() ?? '0') ?? 0
    );
  }
  return UserBarangay(name: '', id: 0);
}
