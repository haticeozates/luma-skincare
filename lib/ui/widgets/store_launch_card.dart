import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class StoreLaunchCard extends StatelessWidget {
  const StoreLaunchCard({
    super.key,
    required this.kit,
    required this.onCopyListing,
  });

  final StoreLaunchKit kit;
  final VoidCallback onCopyListing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final warnings = kit.checklist
        .where((item) => item.status == ReadinessStatus.warning)
        .length;
    final blockers = kit.checklist
        .where((item) => item.status == ReadinessStatus.blocker)
        .length;
    final readyLabel = blockers == 0
        ? warnings == 0
              ? 'Hazır'
              : '$warnings uyarı'
        : '$blockers kritik';

    return LumaCard(
      color: const Color(0xFFFFFBF7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE3EA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.rocket_launch_outlined,
                  color: Color(0xFF8A5A64),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kit.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      kit.summary,
                      style: theme.textTheme.bodySmall,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatPill(icon: Icons.task_alt_outlined, label: readyLabel),
            ],
          ),
          const SizedBox(height: 14),
          Text(kit.draft.appName, style: theme.textTheme.titleLarge),
          const SizedBox(height: 2),
          Text(
            kit.draft.subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF8A7477),
            ),
          ),
          const SizedBox(height: 8),
          InlineNotice(
            icon: Icons.storefront_outlined,
            text: kit.draft.shortDescription,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: kit.draft.keywords
                .take(6)
                .map((keyword) => SmallChip(label: keyword))
                .toList(),
          ),
          const SizedBox(height: 14),
          Text('Screenshot metinleri', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          ...kit.draft.screenshotCaptions
              .take(3)
              .map(
                (caption) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.image_outlined,
                        size: 18,
                        color: Color(0xFF9A7B82),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          caption,
                          style: theme.textTheme.bodySmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 6),
          _ChecklistStrip(items: kit.checklist),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onCopyListing,
              icon: const Icon(Icons.copy_all_outlined),
              label: const Text('Mağaza metinlerini kopyala'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecklistStrip extends StatelessWidget {
  const _ChecklistStrip({required this.items});

  final List<ReleaseReadinessItem> items;

  @override
  Widget build(BuildContext context) {
    final pass = items
        .where((item) => item.status == ReadinessStatus.pass)
        .length;
    final warning = items
        .where((item) => item.status == ReadinessStatus.warning)
        .length;
    final blocker = items
        .where((item) => item.status == ReadinessStatus.blocker)
        .length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _StatusChip(
          icon: Icons.check_circle_outline,
          label: '$pass hazır',
          color: const Color(0xFF6F9477),
        ),
        _StatusChip(
          icon: Icons.error_outline,
          label: '$warning uyarı',
          color: const Color(0xFFC28A3A),
        ),
        _StatusChip(
          icon: Icons.cancel_outlined,
          label: '$blocker kritik',
          color: const Color(0xFFC66B73),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
