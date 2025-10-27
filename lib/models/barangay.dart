class Barangay {
  final int id;
  final String barangayName;
  final String city;
  final String province;

  Barangay({
    required this.id,
    required this.barangayName,
    required this.city,
    required this.province,
  });

  factory Barangay.fromJson(Map<String, dynamic> json) {
    return Barangay(
      id: json['id'] is String ? int.parse(json['id']) : json['id'] as int,
      barangayName: json['barangay_name'] as String,
      city: json['city'] as String,
      province: json['province'] as String,
    );
  }
}