import 'package:flutter/material.dart';
import 'package:luma_flutter/ui/ui.dart';

class ScoreBubble extends StatelessWidget {
  const ScoreBubble({
    super.key,
    required this.label,
    required this.caption,
    this.semanticLabel,
  });

  final String label;
  final String caption;

  /// Screen-reader text; a bare '–' would be read as a dash.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final spoken =
        semanticLabel ??
        (label == '–' ? '$caption: veri yok' : '$label $caption');
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Container(
        width: 72,
        height: 72,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE8DCD6)),
        ),
        // Large accessibility text sizes would overflow the fixed square.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  color: ink,
                ),
              ),
              Text(caption, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}
