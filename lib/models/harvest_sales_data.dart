import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';

class HarvestSalesData {
  String barangay;
  double totalHarvest;
  double soldWeight;
  double remainingWeight;
  double soldPercentage;
  int batchCount;
  String fruitTypes;

  HarvestSalesData({
    this.barangay = 'Unknown',
    this.totalHarvest = 0.0,
    this.soldWeight = 0.0,
    this.remainingWeight = 0.0,
    this.soldPercentage = 0.0,
    this.batchCount = 0,
    this.fruitTypes = 'Unknown',
  });

  factory HarvestSalesData.fromJson(Map<String, dynamic> json) {
    final totalHarvest = double.tryParse(json['total_harvest']?.toString() ?? '0') ?? 0.0;
    final soldWeight = double.tryParse(json['sold_weight']?.toString() ?? '0') ?? 0.0;
    final remainingWeight = double.tryParse(json['remaining_weight']?.toString() ?? '0') ?? 0.0;
    final soldPercentage = totalHarvest > 0 ? (soldWeight / totalHarvest * 100) : 0.0;

    return HarvestSalesData(
      barangay: json['barangay'] ?? 'Unknown',
      totalHarvest: totalHarvest,
      soldWeight: soldWeight,
      remainingWeight: remainingWeight,
      soldPercentage: soldPercentage,
      batchCount: int.tryParse(json['batch_count']?.toString() ?? '0') ?? 0,
      fruitTypes: json['fruit_types']?.toString() ?? 'Unknown',
    );
  }
}