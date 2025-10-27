import 'package:flutter/material.dart';

class TreeImageDetailPage extends StatelessWidget {
  final String imageUrl;
  final Map<String, dynamic> imageData;

  const TreeImageDetailPage({
    super.key,
    required this.imageUrl,
    required this.imageData,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: AppBar(
        title: const Text('Image Details'),
        foregroundColor: const Color(0xFFFCCD2A),
        backgroundColor: const Color(0xFF347928),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              color: Colors.black,
              child: Image.network(
                imageUrl,
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, size: 200),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              margin: const EdgeInsets.all(16),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _detailRow('Ripeness', imageData['ripeness_label'], Colors.orange),
                    const SizedBox(height: 8),
                    _detailRow('Quality', imageData['quality_label'], Colors.blue),
                    const SizedBox(height: 8),
                    _detailRow('Type', imageData['type_label'], Colors.green),
                    const SizedBox(height: 8),
                    _detailRow('Fruits Num', imageData['fruits_num'].toString(), Colors.brown),
                    const SizedBox(height: 8),
                    _detailRow('Percentage', '${imageData['percentage']}%', Colors.purple),
                    const SizedBox(height: 8),
                    _detailRow('Date', imageData['shot_date'], Colors.grey),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Description:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        imageData['description'] ?? '-',
                        style: const TextStyle(fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String? value, Color color) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 16),
        ),
        Expanded(
          child: Text(
            value ?? '-',
            style: const TextStyle(fontSize: 16),
          ),
        ),
      ],
    );
  }
}