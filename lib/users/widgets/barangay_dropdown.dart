import 'package:flutter/material.dart';

class BarangayDropdown extends StatelessWidget {
  final String? value;
  final List<String> items;
  final ValueChanged<String?>? onChanged;
  final String label;
  final IconData icon;
  final String? Function(String?)? validator;

  const BarangayDropdown({
    Key? key,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.label,
    required this.icon,
    this.validator,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Create a set to ensure unique items
    final Set<String> itemsSet = items.toSet();
    
    // Determine the selected barangay with smart matching
    String? selectedBarangay;
    
    if (value != null && value!.isNotEmpty) {
      // Try exact match first
      if (items.contains(value)) {
        selectedBarangay = value;
      } else {
        // Try case-insensitive match
        final match = items.firstWhere(
          (item) => item.toLowerCase().trim() == value!.toLowerCase().trim(),
          orElse: () => '',
        );
        
        if (match.isNotEmpty) {
          selectedBarangay = match;
        } else {
          // If user's barangay is not in the list, add it
          selectedBarangay = value;
          itemsSet.add(value!);
        }
      }
    }
    
    // Convert to sorted list for dropdown
    final uniqueItems = itemsSet.toList()..sort();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 8),
          child: Text(
            label,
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
            value: selectedBarangay,
            menuMaxHeight: 48.0 * 5, // Show only 5 items at a time
            decoration: InputDecoration(
              floatingLabelBehavior: FloatingLabelBehavior.never,
              hintText: label,
              hintStyle: TextStyle(
                color: Colors.grey[600],
                fontWeight: FontWeight.normal,
              ),
              prefixIcon: Container(
                margin: const EdgeInsets.all(8),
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
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xFF347928),
                  width: 1.5,
                ),
              ),
            ),
            items: uniqueItems.map((String item) {
              return DropdownMenuItem<String>(
                value: item,
                child: Text(item),
              );
            }).toList(),
            onChanged: onChanged,
            validator: validator,
          ),
        ),
      ],
    );
  }
}