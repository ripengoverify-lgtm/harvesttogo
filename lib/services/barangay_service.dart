import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/barangay.dart';
import '../config/shared_config.dart';

class BarangayService {
  static Future<List<Barangay>> getBarangays() async {
    try {
      final response = await http.get(
        Uri.parse('${SharedConfig.baseApiUrl}/get/get_barangays.php'),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        if (data['success'] == true && data['data'] is List) {
          return (data['data'] as List)
              .map((item) => Barangay.fromJson(item))
              .toList();
        }
      }
      throw Exception('Failed to load barangays');
    } catch (e) {
      print('Error fetching barangays: $e');
      throw Exception('Failed to load barangays');
    }
  }
}