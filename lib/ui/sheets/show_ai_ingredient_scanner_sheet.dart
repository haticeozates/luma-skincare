import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

void showAiIngredientScannerSheet(
  BuildContext context,
  WidgetRef ref, {
  String? initialText,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.9,
        child: _IngredientAnalyzerSheet(initialText: initialText),
      );
    },
  );
}

class _IngredientAnalyzerSheet extends ConsumerStatefulWidget {
  const _IngredientAnalyzerSheet({this.initialText});

  final String? initialText;

  @override
  ConsumerState<_IngredientAnalyzerSheet> createState() =>
      _IngredientAnalyzerSheetState();
}

class _IngredientAnalyzerSheetState
    extends ConsumerState<_IngredientAnalyzerSheet> {
  late final TextEditingController _controller;
  IngredientAnalysis? _analysis;
  bool _showEmptyError = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _analyze() {
    final text = _controller.text.trim();
    setState(() {
      _showEmptyError = text.isEmpty;
      _analysis = text.isEmpty
          ? null
          : analyzeIngredientText(
              text,
              profile: ref.read(lumaControllerProvider).profile,
              checkIn: ref.read(lumaControllerProvider).checkIn,
            );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SheetScaffold(
      title: 'Luma içerik analizi',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InlineNotice(
            icon: Icons.science_outlined,
            text:
                'Ürünün INCI/içindekiler listesini yapıştır; Luma aktifleri, bariyer desteklerini ve dikkat notlarını yorumlasın.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            minLines: 5,
            maxLines: 8,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              labelText: 'İçindekiler listesi',
              hintText:
                  'Aqua, Glycerin, Niacinamide, Salicylic Acid, Panthenol...',
              alignLabelWithHint: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onChanged: (_) {
              if (_showEmptyError) setState(() => _showEmptyError = false);
            },
          ),
          if (_showEmptyError) ...[
            const SizedBox(height: 8),
            const InlineNotice(
              icon: Icons.info_outline,
              text: 'Analiz için önce içerik listesini yaz veya yapıştır.',
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _analyze,
            icon: const Icon(Icons.auto_awesome_outlined),
            label: const Text('İçeriği analiz et'),
          ),
          const SizedBox(height: 16),
          if (_analysis != null) _IngredientResultCard(analysis: _analysis!),
          if (_analysis == null) ...[
            LumaCard(
              color: const Color(0xFFFFFBF7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Luma neye bakacak?',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  const Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SmallChip(label: 'Niasinamid', icon: Icons.add),
                      SmallChip(label: 'BHA/AHA', icon: Icons.warning_amber),
                      SmallChip(label: 'Retinol', icon: Icons.nights_stay),
                      SmallChip(label: 'Parfüm', icon: Icons.spa_outlined),
                      SmallChip(label: 'Bariyer desteği', icon: Icons.shield),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _IngredientResultCard extends StatelessWidget {
  const _IngredientResultCard({required this.analysis});

  final IngredientAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LumaCard(
      color: const Color(0xFFF4FAF6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // K6: no numeric score; the label and the matched terms are the result.
          Text(analysis.scoreLabel, style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(analysis.summary, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 14),
          if (analysis.positives.isNotEmpty)
            _BulletSection(
              title: 'Tanınan destekleyici terimler',
              icon: Icons.check_circle_outline,
              items: analysis.positives,
            ),
          if (analysis.cautions.isNotEmpty) ...[
            const SizedBox(height: 10),
            _BulletSection(
              title: 'Dikkat notları',
              icon: Icons.error_outline,
              items: analysis.cautions,
            ),
          ],
          const SizedBox(height: 10),
          _BulletSection(
            title: 'Rutine eklerken',
            icon: Icons.checklist_outlined,
            items: analysis.routineTips,
          ),
          const SizedBox(height: 12),
          InlineNotice(
            icon: Icons.medical_information_outlined,
            text: analysis.safetyNote,
          ),
        ],
      ),
    );
  }
}

class _BulletSection extends StatelessWidget {
  const _BulletSection({
    required this.title,
    required this.icon,
    required this.items,
  });

  final String title;
  final IconData icon;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFF8A5A64)),
            const SizedBox(width: 6),
            Text(title, style: theme.textTheme.labelLarge),
          ],
        ),
        const SizedBox(height: 6),
        ...items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Text('• $item', style: theme.textTheme.bodySmall),
          ),
        ),
      ],
    );
  }
}
