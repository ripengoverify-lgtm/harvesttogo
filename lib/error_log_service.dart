import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Service for logging errors to the backend
///
/// Optional dependencies (add to pubspec.yaml for enhanced features):
/// - device_info_plus: ^10.1.0  # For detailed device information
/// - package_info_plus: ^8.0.0  # For app version information
class ErrorLogService {
  static const String _baseUrl = 'https://harvesttogo.is-great.org/back';

  /// Log an error to the backend
  static Future<void> logError({
    required String errorType,
    required String errorMessage,
    String? stackTrace,
    int? userId,
    bool silent = true,
  }) async {
    try {
      // Get device info (basic)
      String deviceInfo = _getBasicDeviceInfo();

      // App version (you can hardcode or get from elsewhere)
      String appVersion = '1.0.0';

      // Send error log to backend
      final response = await http
          .post(
            Uri.parse('$_baseUrl/log_error.php'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode({
              'user_id': userId,
              'error_type': errorType,
              'error_message': errorMessage,
              'stack_trace': stackTrace,
              'device_info': deviceInfo,
              'app_version': appVersion,
            }),
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success' && !silent) {
          debugPrint('✅ Error logged successfully (ID: ${data['log_id']})');
        }
      } else if (!silent) {
        debugPrint('❌ Failed to log error: HTTP ${response.statusCode}');
      }
    } catch (e) {
      if (!silent) {
        debugPrint('❌ Error logging failed: $e');
      }
    }
  }

  /// Log a critical error
  static Future<void> logCritical(
    String message, {
    String? stackTrace,
    int? userId,
  }) async {
    await logError(
      errorType: 'critical',
      errorMessage: message,
      stackTrace: stackTrace,
      userId: userId,
    );
  }

  /// Log a standard error
  static Future<void> logErrorEvent(
    String message, {
    String? stackTrace,
    int? userId,
  }) async {
    await logError(
      errorType: 'error',
      errorMessage: message,
      stackTrace: stackTrace,
      userId: userId,
    );
  }

  /// Log a warning
  static Future<void> logWarning(
    String message, {
    String? stackTrace,
    int? userId,
  }) async {
    await logError(
      errorType: 'warning',
      errorMessage: message,
      stackTrace: stackTrace,
      userId: userId,
    );
  }

  /// Log an info message
  static Future<void> logInfo(String message, {int? userId}) async {
    await logError(errorType: 'info', errorMessage: message, userId: userId);
  }

  /// Get basic device information
  static String _getBasicDeviceInfo() {
    if (Platform.isAndroid) {
      return 'Android Device';
    } else if (Platform.isIOS) {
      return 'iOS Device';
    } else if (Platform.isWindows) {
      return 'Windows Desktop';
    } else if (Platform.isMacOS) {
      return 'macOS Desktop';
    } else if (Platform.isLinux) {
      return 'Linux Desktop';
    }

    return 'Unknown Platform';
  }

  /// Initialize error logging for the entire app
  /// Call this in main() to catch all Flutter errors
  static void initializeGlobalErrorLogging({int? userId}) {
    // Catch Flutter framework errors
    FlutterError.onError = (FlutterErrorDetails details) async {
      // Log the error
      await logCritical(
        details.exceptionAsString(),
        stackTrace: details.stack?.toString(),
        userId: userId,
      );

      // Also print to console in debug mode
      if (kDebugMode) {
        FlutterError.dumpErrorToConsole(details);
      }
    };

    // Catch Dart errors outside Flutter framework
    PlatformDispatcher.instance.onError = (error, stack) {
      logCritical(
        error.toString(),
        stackTrace: stack.toString(),
        userId: userId,
      );
      return true;
    };
  }

  /// Show error dialog and log the error
  static Future<void> showErrorAndLog({
    required BuildContext context,
    required String title,
    required String message,
    String? stackTrace,
    String errorType = 'error',
    int? userId,
  }) async {
    // Log the error
    await logError(
      errorType: errorType,
      errorMessage: '$title: $message',
      stackTrace: stackTrace,
      userId: userId,
    );

    // Show dialog to user
    if (context.mounted) {
      showDialog(
        context: context,
        builder:
            (context) => AlertDialog(
              title: Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    color: errorType == 'critical' ? Colors.red : Colors.orange,
                  ),
                  const SizedBox(width: 8),
                  Text(title),
                ],
              ),
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('OK'),
                ),
              ],
            ),
      );
    }
  }
}

/// Example usage:
/// 
/// In main.dart:
/// ```dart
/// void main() {
///   // Initialize global error logging
///   ErrorLogService.initializeGlobalErrorLogging();
///   
///   runApp(MyApp());
/// }
/// ```
/// 
/// In your code:
/// ```dart
/// try {
///   // Your code
///   await someRiskyOperation();
/// } catch (e, stackTrace) {
///   await ErrorLogService.logErrorEvent(
///     e.toString(),
///     stackTrace: stackTrace.toString(),
///     userId: currentUserId, // optional
///   );
/// }
/// ```
/// 
/// Or show error to user:
/// ```dart
/// try {
///   await uploadImage();
/// } catch (e, stackTrace) {
///   await ErrorLogService.showErrorAndLog(
///     context: context,
///     title: 'Upload Failed',
///     message: 'Could not upload image: $e',
///     stackTrace: stackTrace.toString(),
///     userId: currentUserId, // optional
///   );
/// }
/// ```
/// 
/// Quick logging without details:
/// ```dart
/// ErrorLogService.logWarning('Slow network detected');
/// ErrorLogService.logInfo('User completed onboarding');
/// ```
