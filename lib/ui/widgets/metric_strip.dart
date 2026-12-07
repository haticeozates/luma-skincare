import 'package:flutter/material.dart';

class MetricStrip extends StatelessWidget {
  const MetricStrip({super.key, required this.items});

  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(spacing: 8, runSpacing: 8, children: items),
    );
  }
}
