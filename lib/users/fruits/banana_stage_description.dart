import 'package:flutter/material.dart';

class BananaStageDescription {
  static String getQualityDescription(String quality) {
    switch (quality) {
      case 'Good':
        return 'The banana is in good condition, suitable for consumption or sale.';
      case 'Bad':
        return 'The banana shows signs of spoilage and is not suitable for eating.';
      default:
        return '';
    }
  }
  static Color getStageColor(String stage) {
    switch (stage) {
      case 'Pre-Harvest':
        return Colors.lightGreen;
      case 'Harvest':
        return Colors.green;
      case 'Post-Harvest':
        return Colors.orange;
      case 'Ready to Eat':
        return Colors.red;
      default:
        return Colors.black;
    }
  }

  static String getStageDescription(String stage) {
    switch (stage) {
      case 'Pre-Harvest':
        return 'The banana is still growing and not yet ready for harvest.';
      case 'Harvest':
        return 'The banana is mature and ready for harvest.';
      case 'Post-Harvest':
        return 'The banana has been harvested and is in the ripening process.';
      case 'Ready to Eat':
        return 'The banana is fully ripe and ready to eat.';
      default:
        return '';
    }
  }
}
