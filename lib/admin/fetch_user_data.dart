import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart';

class FetchUserData {
  static String get baseUrl {
    return 'https://harvesttogo.is-great.org/back';
  }

  static Future<List<Map<String, dynamic>>> fetchUserReports(int userId) async {
    try {
      debugPrint('Fetching reports for user ID: $userId');
      final response = await http.get(
        Uri.parse('$baseUrl/back/report/fetch_reports.php?user_id=$userId'),
      );

      debugPrint('Reports API Response: ${response.body}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true && data['reports'] != null) {
          final reports = List<Map<String, dynamic>>.from(data['reports']);
          debugPrint('Fetched ${reports.length} reports');
          return reports;
        }
      }
      debugPrint('No reports found or invalid response');
      return [];
    } catch (e) {
      debugPrint('Error fetching user reports: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchUserDistributions(
    int userId,
  ) async {
    try {
      debugPrint('Fetching distributions for user ID: $userId');
      final response = await http.get(
        Uri.parse('$baseUrl/back/get/get_distributions.php?user_id=$userId'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      debugPrint('Distributions API Response: ${response.body}');
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<Map<String, dynamic>> distributions = [];

        if (data is Map &&
            data['success'] == true &&
            data['distributions'] != null) {
          distributions =
              (data['distributions'] as List)
                  .map((item) => _parseDistributionItem(item))
                  .toList();
          debugPrint(
            'Parsed from distributions: ${distributions.length} items',
          );
        } else if (data is List) {
          distributions =
              data.map((item) => _parseDistributionItem(item)).toList();
          debugPrint('Parsed from array: ${distributions.length} items');
        }

        debugPrint('Final distributions count: ${distributions.length}');
        return distributions;
      }

      debugPrint('No distributions found or invalid response');
      return [];
    } catch (e) {
      debugPrint('Error fetching user distributions: $e');
      return [];
    }
  }

  static Map<String, dynamic> _parseDistributionItem(dynamic item) {
    final parsedItem = {
      'id': item['distribution_id']?.toString() ?? '',
      'user_id': item['user_id']?.toString() ?? '',
      'support_type':
          item['support_type'] ?? item['item_name'] ?? 'Unknown Item',
      'quantity': item['quantity']?.toString() ?? '0',
      'date_received':
          item['date_given'] ??
          item['date_received'] ??
          item['created_at'] ??
          'N/A',
      'remarks': item['remarks'] ?? item['notes'] ?? '',
      'farmer_name': item['farmer_name'] ?? '',
      'barangay': item['barangay'] ?? '',
      'given_by': item['given_by'] ?? '',
    };
    debugPrint('Parsed distribution item: $parsedItem');
    return parsedItem;
  }
}
