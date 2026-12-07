import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/config/gemma_config.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class LumaAiChatPage extends ConsumerStatefulWidget {
  const LumaAiChatPage({super.key});

  @override
  ConsumerState<LumaAiChatPage> createState() => _LumaAiChatPageState();
}

class _LumaAiChatPageState extends ConsumerState<LumaAiChatPage> {
  late final TextEditingController _questionController;

  @override
  void initState() {
    super.initState();
    _questionController = TextEditingController();
  }

  @override
  void dispose() {
    _questionController.dispose();
    super.dispose();
  }

  Future<void> _sendQuestion(String value) async {
    if (!AppEdition.freeTextCoachEnabled) return;
    final question = value.trim();
    if (question.isEmpty) return;
    final controller = ref.read(lumaControllerProvider);
    if (controller.isAiLoading) return;
    controller.setAiQuestion(question);
    _questionController.clear();
    await controller.refreshAiPlan();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(lumaControllerProvider);
    final plan = controller.aiPlan;

    return LumaScroll(
      children: [
        const AppHeader(
          title: 'Luma Koç',
          subtitle:
              'Bugünkü bakım planın ve rutin denetimin; sabit kurallara dayalı, cihaz içinde.',
        ),
        _AiStatusCard(controller: controller),
        const SizedBox(height: 12),
        AiCoachCardDeck(controller: controller),
        const SizedBox(height: 12),
        if (plan != null)
          AiPlanCard(
            plan: plan,
            suggested: AppEdition.shoppingFeaturesEnabled
                ? controller.advisorSuggestedProducts
                : const [],
          )
        else
          const _EmptyPlanCard(),
        const SizedBox(height: 12),
        WeeklyFocusCard(plan: controller.weeklyFocusPlan),
        const SizedBox(height: 12),
        AuditCard(audit: controller.routineAudit),
        const SizedBox(height: 12),
        if (AppEdition.shoppingFeaturesEnabled) ...[
          ShoppingReadinessCard(readiness: controller.shoppingReadiness),
          const SizedBox(height: 12),
        ],
        if (AppEdition.freeTextCoachEnabled)
          _AskLumaCard(
            controller: _questionController,
            isLoading: controller.isAiLoading,
            onSubmit: _sendQuestion,
          )
        else
          const _CoachRulesCard(),
        if (controller.isAiLoading) ...[
          const SizedBox(height: 12),
          const AiSkeleton(),
        ],
        if (controller.aiError != null) ...[
          const SizedBox(height: 12),
          InlineNotice(
            icon: Icons.offline_bolt_outlined,
            text:
                'Plan hazırlanırken bir sorun oluştu; yerel plan gösteriliyor.',
          ),
        ],
        if (controller.chatMessages.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Sohbet geçmişi',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (!AppEdition.freeTextCoachEnabled) ...[
            const SizedBox(height: 4),
            Text(
              'Önceki sürümden kalan kayıtlar; yalnız okunur. Yeni soru gönderilemez.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final confirmed = await confirmDeletion(
                    context,
                    title: 'Sohbet geçmişi silinsin mi?',
                    body:
                        '${controller.chatMessages.length} mesaj bu cihazdan kalıcı olarak silinir. Rutinlerin, ürünlerin ve günlük kayıtların değişmez.',
                  );
                  if (confirmed) controller.clearChatHistory();
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Sohbet geçmişini sil'),
              ),
            ),
          ],
          const SizedBox(height: 8),
          ...controller.chatMessages.reversed
              .take(6)
              .toList()
              .reversed
              .map((message) => _MessageTile(message: message)),
        ],
      ],
    );
  }
}

class _AiStatusCard extends StatelessWidget {
  const _AiStatusCard({required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      color: const Color(0xFFFFFBF7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.rule_folder_outlined, color: Color(0xFF9D6470)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Yerel kural motoru',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SmallChip(label: 'Cihaz içinde'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Bu plan bir yapay zekâ modeli kullanmaz ve internete veri göndermez. '
            'Luma; bugünkü kaydın, dolabındaki ürün kategorileri ve içerik notları, '
            'rutinlerin ve (açıksa) döngü bilgisine bakarak sabit kurallar ve şablon '
            'cümleler arasından seçim yapar. Ürün önermez, puan vermez. '
            'Tıbbi tavsiye, tanı veya tedavi değildir.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (AppEdition.onDeviceModelEnabled &&
              !controller.isGemmaInstalled) ...[
            const SizedBox(height: 10),
            _GemmaModelCard(controller: controller),
          ],
          if (AppEdition.onDeviceModelEnabled &&
              controller.gemmaDownloadError != null) ...[
            const SizedBox(height: 8),
            InlineNotice(
              icon: Icons.error_outline,
              text: controller.gemmaDownloadError!,
            ),
          ],
        ],
      ),
    );
  }
}

class _GemmaModelCard extends StatelessWidget {
  const _GemmaModelCard({required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    final percent = (controller.gemmaDownloadProgress * 100)
        .clamp(0, 100)
        .toStringAsFixed(0);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF4FAF6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFDCEBE2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.memory_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Cihaz içi AI paketi',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                SmallChip(label: 'opsiyonel'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${GemmaConfig.modelDisplayName} yaklaşık 2 GB+ olabilir. İndirirsen bazı Luma yanıtları cihaz içinde çalışır; indirmezsen yerel kural motoru kullanılmaya devam eder.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            if (controller.isGemmaDownloading) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: controller.gemmaDownloadProgress.clamp(0, 1),
                  minHeight: 7,
                  backgroundColor: Colors.white,
                  color: const Color(0xFF7C9A84),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '%$percent indiriliyor',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ] else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SmallChip(label: GemmaConfig.modelDisplayName),
                  SmallChip(label: GemmaConfig.modelLicense),
                  OutlinedButton.icon(
                    onPressed: controller.downloadGemmaModel,
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Lokal modeli indir'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _EmptyPlanCard extends StatelessWidget {
  const _EmptyPlanCard();

  @override
  Widget build(BuildContext context) {
    return const LumaCard(
      child: InlineNotice(
        icon: Icons.auto_awesome_outlined,
        text:
            'Plan henüz hazır değil. Profilini ve bugünkü cilt kaydını doldurduğunda burada görünür.',
      ),
    );
  }
}

/// V1 replacement for the free-text box (K6): lists the rules the coach uses.
class _CoachRulesCard extends StatelessWidget {
  const _CoachRulesCard();

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Luma Koç hangi kurallara bakar?',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const PlanSection(
            title: 'Kurallar',
            icon: Icons.rule_outlined,
            items: [
              'Dolabında temizleyici, nemlendirici ve SPF kategorisinde ürün var mı?',
              'Sabah ve akşam rutini tanımlı mı; SPF bir rutin adımına bağlı mı?',
              'Aynı rutinde retinol, AHA/BHA veya peeling gibi birden fazla güçlü aktif var mı?',
              'Bugünkü kayıtta hassasiyet, kızarıklık veya regl işaretlendi mi?',
            ],
          ),
          Text(
            'Serbest metinli soru bu sürümde kapalı: anahtar sözcük eşleştirmesi verdiği cevabı açıklayamıyordu.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AskLumaCard extends StatelessWidget {
  const _AskLumaCard({
    required this.controller,
    required this.isLoading,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool isLoading;
  final Future<void> Function(String value) onSubmit;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Odak seç veya soru yaz',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _QuickQuestion(
                label: 'Bu akşam ne yapayım?',
                onTap: () => onSubmit('Bu akşam cildime en uygun rutin ne?'),
              ),
              _QuickQuestion(
                label: 'Eksik ürün var mı?',
                onTap: () =>
                    onSubmit('Dolabımda gerçekten eksik kategori var mı?'),
              ),
              _QuickQuestion(
                label: 'Hassas gün rutini',
                onTap: () =>
                    onSubmit('Bugün hassas/regl günü için rutini sadeleştir.'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Yazdığın soruda sivilce, kuruluk, siyah nokta gibi anahtar sözcükler aranır ve plan buna göre düzenlenir; serbest sohbet değildir.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            minLines: 1,
            maxLines: 3,
            textInputAction: TextInputAction.send,
            onSubmitted: onSubmit,
            decoration: InputDecoration(
              hintText: 'Örn: Siyah nokta için elimdekilerle ne yapayım?',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isLoading ? null : () => onSubmit(controller.text),
              icon: const Icon(Icons.send_outlined),
              label: Text(isLoading ? 'Plan hazırlanıyor' : 'Planı güncelle'),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickQuestion extends StatelessWidget {
  const _QuickQuestion({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label),
      avatar: const Icon(Icons.auto_awesome_outlined, size: 16),
      onPressed: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LumaCard(
        color: isUser ? const Color(0xFFFFF0F4) : Colors.white,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isUser ? Icons.person_outline : Icons.auto_awesome,
              size: 18,
              color: const Color(0xFF9D6470),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message.text,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
