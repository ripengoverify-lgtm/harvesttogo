import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../mysql_auth_service.dart';

class UserService {
  static String? _userId;
  static String? _userRole;
  static bool _isLoggedIn = false;

  static Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _userId = prefs.getString('user_id');
    _userRole = prefs.getString('user_role');
    _isLoggedIn = _userId != null;
    debugPrint('UserService initialized:');
    debugPrint('UserID: $_userId');
    debugPrint('UserRole: $_userRole');
  }

  static Future<void> login(String userId, String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_id', userId);
    await prefs.setString('user_role', role);
    _userId = userId;
    _userRole = role;
    _isLoggedIn = true;
    debugPrint('UserService.login called:');
    debugPrint('UserID: $_userId');
    debugPrint('UserRole: $_userRole');
  }

  static Future<Map<String, dynamic>?> logout() async {
    Map<String, dynamic>? result;
    
    // Call logout API if user is logged in
    if (_userId != null) {
      try {
        result = await MySQLAuthService().logoutUser(userId: _userId!);
        debugPrint('Logout API response: $result');
      } catch (e) {
        debugPrint('Error calling logout API: $e');
        result = {'error': 'Failed to update logout timestamp'};
      }
    }
    
    // Clear local storage regardless of API result
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_id');
    await prefs.remove('user_role');
    _userId = null;
    _userRole = null;
    _isLoggedIn = false;
    
    return result;
  }

  static String? get userId => _userId;
  static String? get userRole => _userRole;
  static bool get isLoggedIn => _isLoggedIn;
}
