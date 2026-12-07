import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

/// PAO choices offered in the editor (months, as printed on the jar symbol).
const paoMonthChoices = [3, 6, 9, 12, 18, 24, 36];

String _openedLabel(Product product) => isValidDateKey(product.openedAt)
    ? shortDate(parseDateKey(product.openedAt!))
    : 'Bilinmiyor';

String _paoLabel(Product product) => product.periodAfterOpeningMonths == null
    ? 'Bilinmiyor'
    : '${product.periodAfterOpeningMonths} ay';

bool _hasUnverified(Product product) =>
    (product.openedAt != null && !product.openedAtVerified) ||
    (product.periodAfterOpeningMonths != null && !product.paoVerified);

/// One-line status for the shelf card (K5). A definite "days left" or
/// "expired" text appears only for user-confirmed values.
String shelfLifeLabel(LumaController controller, Product product) {
  final daysLeft = controller.paoDaysLeft(product);
  if (daysLeft != null) {
    return daysLeft < 0 ? 'PAO süresi geçti' : 'PAO: $daysLeft gün kaldı';
  }
  final base = 'Açılış: ${_openedLabel(product)} · PAO: ${_paoLabel(product)}';
  return _hasUnverified(product) ? '$base · doğrulanmadı' : base;
}

void showProductShelfLifeSheet(BuildContext context, String productId) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => Consumer(
      builder: (context, ref, _) {
        final controller = ref.watch(lumaControllerProvider);
        final product = controller.products
            .where((item) => item.id == productId)
            .firstOrNull;
        if (product == null) return const SizedBox.shrink();
        final theme = Theme.of(context);
        return SheetScaffold(
          title: 'Açılış ve PAO',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'İkisi de isteğe bağlı. Bilmiyorsan boş bırak; Luma tahmin etmez. PAO, ambalajdaki açık kavanoz simgesindeki ay sayısıdır.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Açılış tarihi: ${_openedLabel(product)}',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (product.openedAt != null && !product.openedAtVerified)
                    const SmallChip(label: 'Doğrulanmadı'),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final now = DateTime.now();
                      final initial = isValidDateKey(product.openedAt)
                          ? parseDateKey(product.openedAt!)
                          : now;
                      final picked = await showDatePicker(
                        context: context,
                        firstDate: DateTime(2000),
                        lastDate: now,
                        initialDate: initial.isAfter(now) ? now : initial,
                      );
                      if (picked != null) {
                        controller.setProductOpenedAt(
                          product.id,
                          todayKey(picked),
                        );
                      }
                    },
                    icon: const Icon(Icons.event_outlined),
                    label: const Text('Tarih seç'),
                  ),
                  if (product.openedAt != null)
                    TextButton(
                      onPressed: () =>
                          controller.setProductOpenedAt(product.id, null),
                      child: const Text('Tarihi temizle'),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'PAO: ${_paoLabel(product)}',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (product.periodAfterOpeningMonths != null &&
                      !product.paoVerified)
                    const SmallChip(label: 'Doğrulanmadı'),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final months in paoMonthChoices)
                    ChoiceChip(
                      label: Text('$months ay'),
                      selected:
                          product.paoVerified &&
                          product.periodAfterOpeningMonths == months,
                      onSelected: (_) =>
                          controller.setProductPao(product.id, months),
                    ),
                  if (product.periodAfterOpeningMonths != null)
                    TextButton(
                      onPressed: () => controller.setProductPao(product.id, null),
                      child: const Text('PAO’yu temizle'),
                    ),
                ],
              ),
              if (_hasUnverified(product)) ...[
                const SizedBox(height: 12),
                const InlineNotice(
                  icon: Icons.help_outline,
                  text:
                      'Bu değerler eski bir kayıttan geldi ve doğrulanmadı. Doğruysa onayla; değilse değiştir ya da temizle. Onaylanana kadar son kullanım uyarısı gösterilmez.',
                ),
                FilledButton(
                  onPressed: () => controller.confirmProductShelfLife(product.id),
                  child: const Text('Bu değerler doğru'),
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Kapat'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
