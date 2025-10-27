import 'package:http/http.dart' as http;
import 'dart:convert';

class ApiService {
  // Make base URL configurable
  static const String baseUrl = 'https://harvesttogo.is-great.org/back';
  static const Duration timeout = Duration(seconds: 15);
  static const int maxRetries = 3;

  static Future<dynamic> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
  }) async {
    int attempts = 0;
    Exception? lastError;

    while (attempts < maxRetries) {
      try {
        final uri = Uri.parse('$baseUrl$endpoint').replace(
          queryParameters: queryParams?.map(
            (key, value) => MapEntry(key, value?.toString()),
          ),
        );

        final response = await http.get(
          uri,
          headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
            'Accept': 'application/json, text/plain, */*',
            'Accept-Language': 'en-US,en;q=0.9',
            'Connection': 'keep-alive',
          },
        ).timeout(timeout);

        // Check if response is valid JSON
        if (response.body.trim().isEmpty) {
          throw Exception('Empty response from server');
        }

        // Check if response starts with HTML (error page)
        if (response.body.trim().startsWith('<')) {
          throw Exception(
            'Invalid response format: received HTML instead of JSON',
          );
        }

        final data = json.decode(response.body);

        if (response.statusCode == 200) {
          if (data is Map && data.containsKey('success') && !data['success']) {
            throw Exception(data['message'] ?? 'Request failed');
          }
          return data;
        } else {
          throw Exception('Request failed with status: ${response.statusCode}');
        }
      } catch (e) {
        lastError = e is Exception ? e : Exception(e.toString());
        attempts++;
        if (attempts < maxRetries) {
          await Future.delayed(Duration(milliseconds: 500 * attempts));
          continue;
        }
      }
    }

    throw lastError ?? Exception('Request failed after $maxRetries attempts');
  }

  static Future<dynamic> post(
    String endpoint, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    int attempts = 0;
    Exception? lastError;

    while (attempts < maxRetries) {
      try {
        final uri = Uri.parse('$baseUrl$endpoint');
        final response = await http
            .post(
              uri,
              body: body != null ? json.encode(body) : null,
              headers: {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                'Accept-Language': 'en-US,en;q=0.9',
                'Connection': 'keep-alive',
                'Origin': 'https://harvesttogo.is-great.org',
                'Referer': 'https://harvesttogo.is-great.org/',
                ...?headers,
              },
            )
            .timeout(timeout);

        // Basic validation
        if (response.body.trim().isEmpty) {
          throw Exception('Empty response from server');
        }

        if (response.body.trim().startsWith('<')) {
          throw Exception(
            'Invalid response format: received HTML instead of JSON',
          );
        }

        final data = json.decode(response.body);

        if (response.statusCode == 200) {
          if (data is Map && data.containsKey('success') && !data['success']) {
            throw Exception(data['message'] ?? 'Request failed');
          }
          return data;
        } else {
          throw Exception('Request failed with status: ${response.statusCode}');
        }
      } catch (e) {
        lastError = e is Exception ? e : Exception(e.toString());
        attempts++;
        if (attempts < maxRetries) {
          await Future.delayed(Duration(milliseconds: 500 * attempts));
          continue;
        }
      }
    }

    throw lastError ?? Exception('Request failed after $maxRetries attempts');
  }
}
