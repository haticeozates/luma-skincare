import 'package:flutter/material.dart';

class EmptyMiniTile extends StatelessWidget {
  const EmptyMiniTile({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8F5F2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE8DCD6)),
      ),
      child: AspectRatio(
        aspectRatio: .82,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      ),
    );
  }
}
