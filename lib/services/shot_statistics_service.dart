import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/shot_statistics.dart';

class ShotStatisticsService {
  static const String baseUrl = 'https://harvesttogo.is-great.org/back';

  static Future<ShotStatistics> getShotStatistics({
    String? period,
    String? year,
    String? month,
    String? day,
    String fruitFilter = 'all',
  }) async {
    try {
      // Build query parameters
      final Map<String, String> queryParams = {
        'fruit_filter': fruitFilter,
      };

      if (period != null) queryParams['period'] = period;
      if (year != null) queryParams['year'] = year;
      if (month != null) queryParams['month'] = month;
      if (day != null) queryParams['day'] = day;

      final response = await http.get(
        Uri.parse('$baseUrl/get/get_shot_statistics.php')
            .replace(queryParameters: queryParams),
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch shot statistics');
      }

      final data = json.decode(response.body);
      
      if (!data['success']) {
        throw Exception(data['message'] ?? 'Failed to fetch shot statistics');
      }

      return ShotStatistics.fromJson(data['data']);
    } catch (e) {
      throw Exception('Error fetching shot statistics: $e');
    }
  }
}