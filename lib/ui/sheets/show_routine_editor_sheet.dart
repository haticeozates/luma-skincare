import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

void showRoutineEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  Routine? routine,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _RoutineEditorSheet(routine: routine),
  );
}

class _RoutineEditorSheet extends ConsumerStatefulWidget {
  const _RoutineEditorSheet({this.routine});
  final Routine? routine;

  @override
  ConsumerState<_RoutineEditorSheet> createState() =>
      _RoutineEditorSheetState();
}

class _RoutineEditorSheetState extends ConsumerState<_RoutineEditorSheet> {
  late final TextEditingController _title;
  late RoutineTime _time;
  late RoutineTone _tone;
  late Set<RoutineDay> _days;
  late List<_EditableStep> _steps;

  @override
  void initState() {
    super.initState();
    final routine = widget.routine;
    _title = TextEditingController(text: routine?.title ?? '');
    _time = routine?.time == RoutineTime.both
        ? RoutineTime.morning
        : routine?.time ?? RoutineTime.morning;
    _tone = routine?.tone ?? RoutineTone.rose;
    _days = routine == null
        ? Set<RoutineDay>.from(RoutineDay.values)
        : Set<RoutineDay>.from(routine.scheduleDays);
    _steps = routine == null
        ? <_EditableStep>[
            _EditableStep(label: 'Temizleme'),
            _EditableStep(label: 'Nemlendirme'),
          ]
        : routine.steps
              .map(
                (step) => _EditableStep(
                  id: step.id,
                  label: step.label,
                  productId: step.productId,
                ),
              )
              .toList();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(lumaControllerProvider);
    return SheetScaffold(
      title: widget.routine == null ? 'Yeni rutin' : 'Rutini düzenle',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Rutin adı'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<RoutineTime>(
            initialValue: _time,
            decoration: const InputDecoration(labelText: 'Zaman'),
            items: const [
              DropdownMenuItem(
                value: RoutineTime.morning,
                child: Text('Sabah'),
              ),
              DropdownMenuItem(value: RoutineTime.night, child: Text('Akşam')),
            ],
            onChanged: (value) => setState(() => _time = value ?? _time),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: RoutineTone.values.map((item) {
              return ChoiceChip(
                label: Text(item == RoutineTone.rose ? 'Pembe' : 'Yeşil'),
                selected: _tone == item,
                onSelected: (_) => setState(() => _tone = item),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: RoutineDay.values.map((day) {
              return FilterChip(
                label: Text(weekdayLabels[day]!),
                selected: _days.contains(day),
                onSelected: (_) => setState(
                  () =>
                      _days.contains(day) ? _days.remove(day) : _days.add(day),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text('Adımlar', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ..._steps.asMap().entries.map((entry) {
            final index = entry.key;
            final step = entry.value;
            return Padding(
              // K8: keyed by the step itself. Without it, removing a step kept
              // the removed row's text and product on screen (field state is
              // matched by position), so the user saw and edited the wrong step.
              key: ObjectKey(step),
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 4,
                    child: TextFormField(
                      initialValue: step.label,
                      decoration: InputDecoration(
                        labelText: '${index + 1}. adım',
                      ),
                      onChanged: (value) => step.label = value,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: DropdownButtonFormField<String?>(
                      initialValue: step.productId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Ürün'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Ürün yok'),
                        ),
                        ...controller.products.map(
                          (product) => DropdownMenuItem<String?>(
                            value: product.id,
                            child: Text(
                              '${product.brand} ${product.name}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => step.productId = value),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Adımı kaldır',
                    onPressed: _steps.length <= 1
                        ? null
                        : () => setState(() => _steps.removeAt(index)),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            );
          }),
          TextButton.icon(
            onPressed: () =>
                setState(() => _steps.add(_EditableStep(label: 'Yeni adım'))),
            icon: const Icon(Icons.add),
            label: const Text('Adım ekle'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {
              final saved = Routine(
                id:
                    widget.routine?.id ??
                    'routine-${DateTime.now().millisecondsSinceEpoch}',
                title: _title.text.trim().isEmpty
                    ? 'Yeni rutin'
                    : _title.text.trim(),
                time: _time,
                tone: _tone,
                scheduleDays: _days.isEmpty
                    ? List<RoutineDay>.from(RoutineDay.values)
                    : _days.toList(),
                steps: _steps
                    .asMap()
                    .entries
                    .map(
                      (entry) => RoutineStep(
                        id:
                            entry.value.id ??
                            'step-${DateTime.now().microsecondsSinceEpoch}-${entry.key}',
                        label: entry.value.label.trim().isEmpty
                            ? 'Rutin adımı'
                            : entry.value.label.trim(),
                        productId: entry.value.productId,
                      ),
                    )
                    .toList(),
              );
              ref.read(lumaControllerProvider).saveRoutine(saved);
              Navigator.pop(context);
            },
            icon: const Icon(Icons.save_outlined),
            label: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}

class _EditableStep {
  _EditableStep({this.id, required this.label, this.productId});

  final String? id;
  String label;
  String? productId;
}
