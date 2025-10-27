import 'package:flutter/material.dart';

class PapayaStageDescription {
  static Color getStageColor(String stage) {
    switch (stage) {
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
      case 'Harvest':
        return 'The papaya is mature and ready for harvest.';
      case 'Post-Harvest':
        return 'The papaya has been harvested and is in the ripening process.';
      case 'Ready to Eat':
        return 'The papaya is fully ripe and ready to eat.';
      default:
        return '';
    }
  }
}
