import 'package:flutter/material.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class CoverageCard extends StatelessWidget {
  const CoverageCard({super.key, required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      color: const Color(0xFFF7F9FC),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dolap kapsaması',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: controller.coverage.map((item) {
              return Chip(
                avatar: Icon(
                  item.isCovered
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 18,
                ),
                label: Text(item.label),
                backgroundColor: item.isCovered
                    ? sage.withValues(alpha: .55)
                    : Colors.white,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
