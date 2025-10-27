class ShotStatistics {
  final int harvestCount;
  final int postHarvestCount;
  final int readyToEatCount;
  final List<TypeCount> harvestDetails;
  final List<TypeCount> postHarvestDetails;
  final List<TypeCount> readyToEatDetails;
  final List<VarietyRipenessStats> varietyStats;

  ShotStatistics({
    required this.harvestCount,
    required this.postHarvestCount,
    required this.readyToEatCount,
    required this.harvestDetails,
    required this.postHarvestDetails,
    required this.readyToEatDetails,
    required this.varietyStats,
  });

  factory ShotStatistics.fromJson(Map<String, dynamic> json) {
    return ShotStatistics(
      harvestCount: json['harvest_count'] ?? 0,
      postHarvestCount: json['post_harvest_count'] ?? 0,
      readyToEatCount: json['ready_to_eat_count'] ?? 0,
      harvestDetails: (json['harvest_details'] as List?)
          ?.map((x) => TypeCount.fromJson(x))
          .toList() ?? [],
      postHarvestDetails: (json['post_harvest_details'] as List?)
          ?.map((x) => TypeCount.fromJson(x))
          .toList() ?? [],
      readyToEatDetails: (json['ready_to_eat_details'] as List?)
          ?.map((x) => TypeCount.fromJson(x))
          .toList() ?? [],
      varietyStats: (json['varietyRipenessStats'] as List?)
          ?.map((x) => VarietyRipenessStats.fromJson(x))
          .toList() ?? [],
    );
  }

  int get totalScans => harvestCount + postHarvestCount + readyToEatCount;
}

class TypeCount {
  final String typeLabel;
  final int count;

  TypeCount({
    required this.typeLabel,
    required this.count,
  });

  factory TypeCount.fromJson(Map<String, dynamic> json) {
    return TypeCount(
      typeLabel: json['type_label'] ?? '',
      count: json['count'] ?? 0,
    );
  }
}

class VarietyRipenessStats {
  final String fruit;
  final String variety;
  final String typeLabel;
  final String ripenessLabel;
  final int scanCount;

  VarietyRipenessStats({
    required this.fruit,
    required this.variety,
    required this.typeLabel,
    required this.ripenessLabel,
    required this.scanCount,
  });

  factory VarietyRipenessStats.fromJson(Map<String, dynamic> json) {
    return VarietyRipenessStats(
      fruit: json['fruit'] ?? '',
      variety: json['variety'] ?? '',
      typeLabel: json['type_label'] ?? '',
      ripenessLabel: json['ripeness_label'] ?? '',
      scanCount: int.parse(json['scan_count']?.toString() ?? '0'),
    );
  }
}