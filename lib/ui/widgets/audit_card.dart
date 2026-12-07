import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class AuditCard extends StatelessWidget {
  const AuditCard({super.key, required this.audit});

  final RoutineAudit audit;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      color: const Color(0xFFFFF8EA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // K6: no score; the card lists which rule produced each line.
          Text(audit.title, style: Theme.of(context).textTheme.titleLarge),
          Text(audit.summary, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...audit.strengths.map(
                (item) =>
                    SmallChip(label: item, icon: Icons.check_circle_outline),
              ),
              ...audit.gaps.map(
                (item) =>
                    SmallChip(label: item, icon: Icons.add_circle_outline),
              ),
              ...audit.cautions.map(
                (item) => SmallChip(label: item, icon: Icons.info_outline),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
