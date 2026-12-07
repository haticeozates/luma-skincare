import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:luma_flutter/ui/widgets/disposing_builder.dart';

/// Asks for explicit confirmation before cycle data is deleted by turning tracking off.
Future<bool> showCycleOffConfirmDialog(
  BuildContext context, {
  int quarantinedRecords = 0,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Döngü takibi kapatılsın mı?'),
      content: Text(
        'Kaydet’e bastığında bu cihazdaki döngü bilgisi silinir: son başlangıç tarihi, döngü uzunluğu, bütün günlerin regl akışı kayıtları ve ilerleme kayıtlarındaki döngü fazı etiketleri. Bu işlem geri alınamaz.'
        '${quarantinedRecords > 0 ? ' Daha önce kenara alınmış $quarantinedRecords okunamayan kayıt dosyası açılamadığı için içindeki döngü bilgisi temizlenemez; onları da silmek için yerel veriyi sıfırlayabilirsin.' : ''}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Kapat ve sil'),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Resetting deletes everything at once, so it always asks first.
Future<bool> showResetConfirmDialog(
  BuildContext context, {
  int quarantinedRecords = 0,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Tüm yerel veri silinsin mi?'),
      content: Text(
        'Ürünlerin, rutinlerin, bütün günlerin cilt günlüğü, döngü ve ilerleme kayıtların, uygulamadaki fotoğraf kopyaları ve hatırlatmalar silinir.'
        '${quarantinedRecords > 0 ? ' Daha önce kenara alınmış $quarantinedRecords okunamayan kayıt dosyası da silinir.' : ''}'
        ' Galerindeki özgün fotoğraflara dokunulmaz. Bu işlem geri alınamaz.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Sıfırla'),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showProfileSheet(BuildContext context, WidgetRef ref) {
  final controller = ref.read(lumaControllerProvider);
  final name = TextEditingController(text: controller.profile.name);
  var skinType = controller.profile.skinType;
  var skinTypeChosen = controller.profile.skinTypeChosen;
  var goals = Set<RoutineGoal>.from(controller.profile.goals);
  SensitivityLevel? sensitivity = controller.profile.sensitivityChosen
      ? controller.profile.sensitivityLevel
      : null;
  var tracksCycle = controller.profile.tracksCycle;
  var reminders = controller.reminderSettings;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: disposingBuilder([name], (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          final watched = ref.watch(lumaControllerProvider);
          return SheetScaffold(
            title: 'Profil ve ayarlar',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Ad'),
                ),
                const SizedBox(height: 10),
                Text(
                  'Cilt tipi',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SkinType.values.map((item) {
                    return ChoiceChip(
                      label: Text(skinTypeLabels[item]!),
                      selected: skinTypeChosen && skinType == item,
                      onSelected: (_) => setState(() {
                        skinType = item;
                        skinTypeChosen = true;
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Text(
                  'Hedefler',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: RoutineGoal.values.map((item) {
                    return FilterChip(
                      label: Text(routineGoalLabels[item]!),
                      selected: goals.contains(item),
                      onSelected: (_) => setState(() {
                        goals.contains(item)
                            ? goals.remove(item)
                            : goals.add(item);
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<SensitivityLevel>(
                  initialValue: sensitivity,
                  hint: const Text('Seçilmedi'),
                  decoration: const InputDecoration(labelText: 'Hassasiyet'),
                  items: SensitivityLevel.values
                      .map(
                        (item) => DropdownMenuItem(
                          value: item,
                          child: Text(sensitivityLevelLabels[item]!),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => sensitivity = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Regl/döngü takibi'),
                  subtitle: Text(
                    tracksCycle
                        ? 'Açık. Döngü bilgisi yalnızca bu cihazda tutulur.'
                        : 'Kapalı. Döngü bilgisi hiç kullanılmaz.',
                  ),
                  value: tracksCycle,
                  onChanged: (value) async {
                    if (!value && controller.hasCycleData) {
                      final confirmed = await showCycleOffConfirmDialog(
                        context,
                        quarantinedRecords: controller.quarantinedRecordCount,
                      );
                      if (!confirmed) return;
                    }
                    setState(() => tracksCycle = value);
                  },
                ),
                if (controller.hasCycleData && !tracksCycle)
                  const InlineNotice(
                    icon: Icons.delete_outline,
                    text:
                        'Kaydet’e bastığında kayıtlı döngü bilgisi bu cihazdan silinecek.',
                  ),
                const Divider(height: 24),
                Text(
                  'Rutin hatırlatmaları',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sabah/akşam bildirimleri'),
                  subtitle: Text(
                    '${formatTime(reminders.morningHour, reminders.morningMinute)} · ${formatTime(reminders.nightHour, reminders.nightMinute)}',
                  ),
                  value: reminders.isEnabled,
                  onChanged: (value) => setState(
                    () => reminders = reminders.copyWith(isEnabled: value),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await pickReminderTime(
                            context,
                            reminders.morningHour,
                            reminders.morningMinute,
                          );
                          if (picked != null) {
                            setState(
                              () => reminders = reminders.copyWith(
                                morningHour: picked.hour,
                                morningMinute: picked.minute,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.wb_sunny_outlined),
                        label: const Text('Sabah'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await pickReminderTime(
                            context,
                            reminders.nightHour,
                            reminders.nightMinute,
                          );
                          if (picked != null) {
                            setState(
                              () => reminders = reminders.copyWith(
                                nightHour: picked.hour,
                                nightMinute: picked.minute,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.nightlight_round),
                        label: const Text('Akşam'),
                      ),
                    ),
                  ],
                ),
                if (watched.reminderError != null)
                  InlineNotice(
                    icon: Icons.notifications_off_outlined,
                    text: watched.reminderError!,
                  ),
                const Divider(height: 24),
                const InlineNotice(
                  icon: Icons.lock_outline,
                  text:
                      'Kayıtların yalnızca bu cihazda, şifreli tutulur. İnternete yalnızca Ara’ya bastığında yazdığın sözcük veya girdiğin barkod (Open Beauty Facts) gider. Ürün görselleri yalnız “Görseli yükle”ye bastığında oradan alınır.',
                ),
                const SizedBox(height: 8),
                if (AppEdition.premiumPreviewEnabled) ...[
                  OutlinedButton.icon(
                    onPressed: () => showPremiumSheet(context, ref),
                    icon: const Icon(Icons.workspace_premium_outlined),
                    label: const Text('Luma Plus önizlemesi'),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  onPressed: () => showLegalSheet(context),
                  icon: const Icon(Icons.policy_outlined),
                  label: const Text('Gizlilik, kullanım ve kaynak notları'),
                ),
                const SizedBox(height: 12),
                if (AppEdition.buildSettingsVisible) ...[
                  CloudCatalogStatusCard(
                    controller: watched,
                    onRefresh: watched.refreshCloudCatalog,
                  ),
                  const SizedBox(height: 12),
                ],
                DataVaultCard(
                  summary: watched.dataVaultSummary,
                  // Plain-text clipboard backup is switched off in V1 (see
                  // AppEdition.plainTextBackupEnabled); V2 brings an encrypted file.
                  onCopyExport: !AppEdition.plainTextBackupEnabled
                      ? null
                      : () async {
                    final confirmed = await _confirmExport(context);
                    if (confirmed != true) return;
                    final text = watched.exportLocalDataJson();
                    await Clipboard.setData(ClipboardData(text: text));
                    // Best effort: clear the clipboard again after a minute if it
                    // still holds this backup (works while the app is open).
                    Timer(const Duration(seconds: 60), () async {
                      final current = await Clipboard.getData(
                        Clipboard.kTextPlain,
                      );
                      if (current?.text == text) {
                        await Clipboard.setData(const ClipboardData(text: ''));
                      }
                    });
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Yedek panoya kopyalandı; 1 dakika sonra pano temizlenir.',
                          ),
                        ),
                      );
                    }
                  },
                  onImportBackup: !AppEdition.plainTextBackupEnabled
                      ? null
                      : () => _showImportBackupDialog(context, ref),
                ),
                if (AppEdition.storeReadinessEnabled) ...[
                  StoreLaunchCard(
                    kit: watched.storeLaunchKit,
                    onCopyListing: () async {
                      await Clipboard.setData(
                        ClipboardData(text: watched.exportStoreListingCopy()),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Mağaza metinleri panoya kopyalandı.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  ReleaseReadinessCard(report: watched.releaseReadiness),
                  const SizedBox(height: 12),
                ],
                FilledButton.icon(
                  onPressed: () async {
                    final profile = UserProfile(
                      name: name.text.trim(),
                      skinType: skinType,
                      skinTypeChosen: skinTypeChosen,
                      goals: goals.toList(),
                      sensitivityLevel:
                          sensitivity ?? controller.profile.sensitivityLevel,
                      sensitivityChosen: sensitivity != null,
                      tracksCycle: tracksCycle,
                      onboardingCompleted: true,
                    );
                    final state = ref.read(lumaControllerProvider);
                    state.updateProfile(profile);
                    await state.updateReminderSettings(reminders);
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Kaydet'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final state = ref.read(lumaControllerProvider);
                    final confirmed = await showResetConfirmDialog(
                      context,
                      quarantinedRecords: state.quarantinedRecordCount,
                    );
                    if (!confirmed || !context.mounted) return;
                    Navigator.pop(context);
                    await state.resetAllLocalData();
                  },
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Yerel veriyi sıfırla'),
                ),
              ],
            ),
          );
        },
      );
    }),
  );
}

Future<bool?> _confirmExport(BuildContext context) async {
  // V1 gate: even if this handler is reached, no plain-text copy is made.
  if (!AppEdition.plainTextBackupEnabled) return false;
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Yedek şifrelenmez'),
      content: const Text(
        'Yedek, cilt notların ve (açıksa) döngü bilgin dahil düz metin olarak panoya kopyalanır. Panoya erişebilen diğer uygulamalar ve cihazlar bunu okuyabilir. Fotoğraflar yedeğe girmez. Yapıştırdıktan sonra yedeği güvenli bir yerde sakla.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Yine de kopyala'),
        ),
      ],
    ),
  );
}

void _showImportBackupDialog(BuildContext context, WidgetRef ref) {
  // V1 gate: the paste-in import stays closed; nothing is replaced.
  if (!AppEdition.plainTextBackupEnabled) return;
  final backup = TextEditingController();
  showDialog<void>(
    context: context,
    builder: disposingBuilder([backup], (dialogContext) {
      return AlertDialog(
        title: const Text('Yedeği içe aktar'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Şu anki kayıtların yedekteki verilerle değiştirilir. Fotoğraflar yedeğe dahil değildir.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: backup,
              minLines: 6,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'Luma JSON yedeği',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Vazgeç'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final result = await ref
                  .read(lumaControllerProvider)
                  .importLocalDataJson(backup.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(result.message)));
              }
            },
            icon: const Icon(Icons.restore_outlined),
            label: const Text('İçe aktar'),
          ),
        ],
      );
    }),
  );
}
