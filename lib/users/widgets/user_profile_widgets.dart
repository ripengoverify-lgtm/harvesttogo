import 'package:flutter/material.dart';

class BarangayDropdown extends StatelessWidget {
  final String value; // This will be the barangay_name
  final String? barangayId; // Add barangay_id
  final List<String> items;
  final void Function(String?) onChanged;
  final String? Function(String?)? validator;
  final String label;
  final IconData icon;
  final String fieldHeader;
  final double? flex;

  const BarangayDropdown({
    Key? key,
    required this.value,
    this.barangayId,
    required this.items,
    required this.onChanged,
    required this.label,
    required this.icon,
    this.validator,
    this.fieldHeader = 'Barangay',
    this.flex,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final Set<String> itemsSet = items.toSet();
    // Always include the user's barangay in the dropdown (case-insensitive match)
    String selectedBarangay = '';
    if (value.isNotEmpty) {
      // Try exact match first
      if (items.contains(value)) {
        selectedBarangay = value;
      } else {
        // Try case-insensitive match
        final match = items.firstWhere(
          (item) => item.toLowerCase().trim() == value.toLowerCase().trim(),
          orElse: () => ''
        );
        if (match.isNotEmpty) {
          selectedBarangay = match;
        } else {
          // If user's barangay is not in the list, add it
          selectedBarangay = value;
        }
      }
      itemsSet.add(selectedBarangay);
    } else {
      selectedBarangay = items.isNotEmpty ? items.first : '';
      itemsSet.add(selectedBarangay);
    }
    final uniqueItems = itemsSet.toList()..sort();
  // Show user's barangay as the field header ONLY if value is not empty
  final String headerText = value.isNotEmpty ? value : fieldHeader;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 8),
          child: Text(
            headerText,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Color(0xFF347928),
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.only(bottom: 16.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: DropdownButtonFormField<String>(
            value: selectedBarangay.isNotEmpty ? selectedBarangay : null,
            menuMaxHeight: 48.0 * 5, // Show only 5 items at a time
            items: uniqueItems.map((item) {
              return DropdownMenuItem<String>(
                value: item,
                child: Text(item),
              );
            }).toList(),
            onChanged: onChanged,
            validator: validator,
            decoration: InputDecoration(
              hintText: selectedBarangay.isEmpty ? "Select Barangay" : null,
              hintStyle: TextStyle(
                color: Colors.grey[600],
                fontWeight: FontWeight.normal,
              ),
              prefixIcon: Container(
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF347928).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: const Color(0xFF347928),
                  size: 20,
                ),
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: const Color(0xFF347928).withOpacity(0.3),
                  width: 1.5,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: const Color(0xFF347928).withOpacity(0.3),
                  width: 1.5,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xFF347928),
                  width: 2,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}