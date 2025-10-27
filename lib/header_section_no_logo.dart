import 'package:flutter/material.dart';

class HeaderSectionNoLogo extends StatelessWidget {
  final String title;

  const HeaderSectionNoLogo({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18.0, horizontal: 16.0),
      decoration: const BoxDecoration(
        color: Color(0xFF347928),
        borderRadius: BorderRadius.zero,
      ),
      child: Row(
        children: [
          const SizedBox(width: 48), // Reserve space for the back button
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFFFCCD2A),
                shadows: [
                  Shadow(
                    offset: Offset(0, 2),
                    blurRadius: 3,
                    color: Colors.black54,
                  ),
                ],
              ),
              textAlign: TextAlign.left,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
