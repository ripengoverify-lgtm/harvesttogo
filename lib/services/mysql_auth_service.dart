class MySQLAuthService {
  static String? _sessionCookie;
  
  static String? get sessionCookie => _sessionCookie;
  
  static set sessionCookie(String? value) {
    _sessionCookie = value;
  }
}