import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:flutter/services.dart';

class DataVaultCard extends StatelessWidget {
  const DataVaultCard({
    super.key,
    required this.summary,
    this.onCopyExport,
    this.onImportBackup,
  });

  final DataVaultSummary summary;

  /// Null hides the action (V1: plain-text backup is switched off).
  final VoidCallback? onCopyExport;
  final VoidCallback? onImportBackup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - value)),
            child: child,
          ),
        );
      },
      child: LumaCard(
      color: const Color(0xFFFFFBF7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_outline, color: Color(0xFF8A5A64)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(summary.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(summary.summary, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              StatPill(
                icon: Icons.inventory_2_outlined,
                label: '${summary.totalRecords} kayıt',
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...summary.sections.map(
            (section) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 34,
                    child: ScoreBubble(
                      label: '${section.count}',
                      caption: 'adet',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(section.label, style: theme.textTheme.labelLarge),
                        Text(
                          section.description,
                          style: theme.textTheme.bodySmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          InlineNotice(icon: Icons.info_outline, text: summary.privacyNote),
          if (onCopyExport == null && onImportBackup == null)
            const InlineNotice(
              icon: Icons.lock_clock_outlined,
              text:
                  'Yedek alma ve geri yükleme bu sürümde kapalı: şifresiz yedek güvenli değil. Kayıtların bu cihazda kalır.',
            ),
          if (onCopyExport != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onCopyExport!();
                },
                icon: const Icon(Icons.copy_all_outlined),
                label: const Text('Yerel veri yedeğini kopyala'),
              ),
            ),
          ],
          if (onImportBackup != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onImportBackup!();
                },
                icon: const Icon(Icons.restore_outlined),
                label: const Text('Yedeği içe aktar'),
              ),
            ),
          ],
        ],
      ),
    ));
  }
}
