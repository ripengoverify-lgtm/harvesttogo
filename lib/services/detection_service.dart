import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class DetectionService {
  // Update base URL to match your actual backend path
  final String baseUrl = 'https://harvesttogo.is-great.org/back';

  Future<Map<String, dynamic>> saveDetectionResults(
    Map<String, dynamic> data,
  ) async {
    try {
      final url = '$baseUrl/add/save_result.php';
      debugPrint('Sending to: $url');
      debugPrint('Sending data: $data');

      // Validate required fields
      if (!data.containsKey('fruit_name') ||
          !data.containsKey('fruit_category')) {
        throw Exception(
          'Missing required fields: fruit_name and fruit_category are required',
        );
      }

      // Create multipart request
      final request = http.MultipartRequest('POST', Uri.parse(url));

      // Add text fields with proper error handling and validation
      request.fields.addAll({
        'tree_id': data['tree_id']?.toString() ?? '',
        'batch_id': data['batch_id']?.toString() ?? '',
        'ripeness_label': data['ripeness_label']?.toString() ?? '',
        'fruits_num': data['fruits_num']?.toString() ?? '1',
        'percentage': data['percentage']?.toString() ?? '0.0',
        'fruit_name': data['fruit_name'],
        'fruit_category': data['fruit_category'],
      });

      // Add image if present
      if (data['image_path'] != null) {
        try {
          final file = await http.MultipartFile.fromPath(
            'image',
            data['image_path'],
            filename: 'image_${DateTime.now().millisecondsSinceEpoch}.jpg',
          );
          request.files.add(file);
        } catch (e) {
          debugPrint('Error adding image to request: $e');
        }
      }

      // Send request with timeout
      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw TimeoutException('Request timed out'),
      );

      final response = await http.Response.fromStream(streamedResponse);
      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final decoded = jsonDecode(response.body);
          return {
            'success': decoded['success'] ?? false,
            'message':
                decoded['message'] ?? decoded['error'] ?? 'Unknown response',
            'data': decoded['data'],
          };
        } catch (e) {
          debugPrint('JSON decode error: $e');
          debugPrint('Raw response: ${response.body}');
          throw FormatException('Invalid server response: ${response.body}');
        }
      }

      throw Exception('Server error: ${response.statusCode}');
    } catch (e) {
      debugPrint('Network error: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<List<dynamic>> fetchDetectionResults({String? treeId}) async {
    try {
      String url = '$baseUrl/get/get_results.php';
      if (treeId != null) url += '?tree_id=$treeId';

      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        if (response.body.trim().startsWith('<')) {
          throw Exception(
            'Server returned HTML instead of JSON. Possible PHP error.',
          );
        }
        final decoded = jsonDecode(response.body);
        return decoded['data'] ?? [];
      } else {
        throw Exception(
          'Server error ${response.statusCode}: ${response.body}',
        );
      }
    } catch (e) {
      throw Exception('Failed to fetch detection results: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getFruitCategories() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/get/get_fruit_category.php'),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
        throw Exception(decoded['error'] ?? 'Failed to get fruit categories');
      }
      throw Exception('Server error: ${response.statusCode}');
    } catch (e) {
      debugPrint('Error getting fruit categories: $e');
      throw Exception('Failed to get fruit categories: $e');
    }
  }

  Future<Map<String, dynamic>> addFruitCategory(
    String fruitName,
    String category,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/add/add_fruit.php'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'fruit_name': fruitName, 'fruit_category': category}),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) {
          return decoded['data'];
        }
        throw Exception(decoded['error'] ?? 'Failed to add fruit category');
      }
      throw Exception('Server error: ${response.statusCode}');
    } catch (e) {
      debugPrint('Error adding fruit category: $e');
      throw Exception('Failed to add fruit category: $e');
    }
  }
}
