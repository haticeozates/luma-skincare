import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:luma_flutter/ui/widgets/disposing_builder.dart';

void showManualProductSheet(BuildContext context, WidgetRef ref) {
  final name = TextEditingController();
  final brand = TextEditingController();
  final active = TextEditingController();
  var category = ProductCategory.serum;
  var usage = RoutineTime.both;
  // Optional (K5): unknown unless the user picks a value.
  int? paoMonths;
  String? openedAt;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: disposingBuilder([name, brand, active], (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          return SheetScaffold(
            title: 'Ürünü elle ekle',
            child: Column(
              children: [
                TextField(
                  controller: brand,
                  decoration: const InputDecoration(labelText: 'Marka'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Ürün adı'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: active,
                  decoration: const InputDecoration(
                    labelText: 'Aktif / not (isteğe bağlı)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ProductCategory>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: ProductCategory.values
                      .map(
                        (item) => DropdownMenuItem(
                          value: item,
                          child: Text(categoryLabels[item]!),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => category = value ?? category),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<RoutineTime>(
                  initialValue: usage,
                  decoration: const InputDecoration(labelText: 'Kullanım'),
                  items: RoutineTime.values
                      .map(
                        (item) => DropdownMenuItem(
                          value: item,
                          child: Text(routineTimeLabels[item]!),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => usage = value ?? usage),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  initialValue: paoMonths,
                  decoration: const InputDecoration(
                    labelText: 'PAO (isteğe bağlı)',
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Bilinmiyor'),
                    ),
                    for (final months in paoMonthChoices)
                      DropdownMenuItem<int?>(
                        value: months,
                        child: Text('$months ay'),
                      ),
                  ],
                  onChanged: (value) => setState(() => paoMonths = value),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Açılış tarihi: ${openedAt == null ? 'Bilinmiyor' : shortDate(parseDateKey(openedAt!))}',
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          firstDate: DateTime(2000),
                          lastDate: now,
                          initialDate: now,
                        );
                        if (picked != null) {
                          setState(() => openedAt = todayKey(picked));
                        }
                      },
                      child: const Text('Seç'),
                    ),
                    if (openedAt != null)
                      TextButton(
                        onPressed: () => setState(() => openedAt = null),
                        child: const Text('Temizle'),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    ref
                        .read(lumaControllerProvider)
                        .addManualProduct(
                          name: name.text,
                          brand: brand.text,
                          category: category,
                          usage: usage,
                          active: active.text,
                          openedAt: openedAt,
                          paoMonths: paoMonths,
                        );
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Dolaba ekle'),
                ),
              ],
            ),
          );
        },
      );
    }),
  );
}
