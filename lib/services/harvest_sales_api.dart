import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';
import '../widgets/period_filter.dart';
import '../models/harvest_sales_data.dart';

// API Service
class HarvestSalesApi {
  static const String baseUrl = 'https://harvesttogo.is-great.org/back';

  static Future<List<HarvestSalesData>> getHarvestSalesStats({
    String? period,
    String? year,
    String? month,
    String? week,
    String? fruit,
    String? barangay,
  }) async {
    try {
      // Fetch batch data
      final response = await http.get(
        Uri.parse('$baseUrl/get/get_batch.php').replace(
          queryParameters: {
            'year': year,
            'month': month?.isNotEmpty ?? false ? month : null,
            'week': week?.isNotEmpty ?? false ? week : null,
            'fruit_id': fruit != 'all' ? fruit : null,
            'user_id': '5',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch batch data');
      }

      final batchData = json.decode(response.body);
      
      if (!batchData['success']) {
        throw Exception(batchData['message'] ?? 'Failed to fetch batch data');
      }

      // Get sales data to calculate sold weights
      final salesResponse = await http.get(
        Uri.parse('$baseUrl/get/get_incomes.php').replace(
          queryParameters: {
            'year': year,
            'month': month?.isNotEmpty ?? false ? month : null,
            'week': week?.isNotEmpty ?? false ? week : null,
            'user_id': '5',
          },
        ),
      );

      if (salesResponse.statusCode != 200) {
        throw Exception('Failed to fetch sales data');
      }

      final salesData = json.decode(salesResponse.body);
      
      // Create a map of batch sales from income records
      final Map<String, double> batchSales = {};
      if (salesData['success'] && salesData['incomes'] != null) {
        for (var income in salesData['incomes']) {
          final batchName = income['batch_name']?.toString();
          final weight = double.tryParse(income['weight']?.toString() ?? '0') ?? 0.0;
          if (batchName != null) {
            batchSales[batchName] = (batchSales[batchName] ?? 0.0) + weight;
          }
        }
      }

      // Process and aggregate the data by barangay
      final Map<String, HarvestSalesData> barangayStats = {};
      
      if (batchData['batches'] != null) {
        for (var batch in batchData['batches']) {
          // Skip if not harvested
          if (batch['is_harvested'] != '1' && batch['is_harvested'] != 1) continue;

          final barangayName = batch['barangay'] ?? 'Unknown';
          final totalWeight = double.tryParse(batch['total_weight']?.toString() ?? '0') ?? 0.0;
          final soldWeight = double.tryParse(batchSales[batch['name']]?.toString() ?? '0') ?? 0.0;
          final remainingWeight = (totalWeight - soldWeight).clamp(0.0, double.infinity);

          if (barangayStats.containsKey(barangayName)) {
            var stat = barangayStats[barangayName]!;
            stat.totalHarvest += totalWeight;
            stat.soldWeight += soldWeight;
            stat.remainingWeight += remainingWeight;
            stat.batchCount += 1;
            stat.soldPercentage = stat.totalHarvest > 0 ? (stat.soldWeight / stat.totalHarvest * 100) : 0.0;
          } else {
            final soldPercentage = totalWeight > 0 ? (soldWeight / totalWeight * 100) : 0.0;
            barangayStats[barangayName] = HarvestSalesData(
              barangay: barangayName,
              totalHarvest: totalWeight,
              soldWeight: soldWeight,
              remainingWeight: remainingWeight,
              soldPercentage: soldPercentage,
              batchCount: 1,
            );
          }
        }
      }

      var stats = barangayStats.values.toList();
      if (barangay != null && barangay != 'all') {
        stats = stats.where((stat) => stat.barangay == barangay).toList();
      }
      
      return stats.where((stat) => stat.totalHarvest > 0).toList();
    } catch (e) {
      throw Exception('Failed to fetch harvest sales stats: $e');
    }
  }
}

// Rest of the file remains the same...