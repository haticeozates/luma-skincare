import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

void showManualBarcodeSheet(BuildContext context, WidgetRef parentRef) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => const _ManualBarcodeSheet(),
  );
}

class _ManualBarcodeSheet extends ConsumerStatefulWidget {
  const _ManualBarcodeSheet();
  @override
  ConsumerState<_ManualBarcodeSheet> createState() =>
      _ManualBarcodeSheetState();
}

class _ManualBarcodeSheetState extends ConsumerState<_ManualBarcodeSheet> {
  late final TextEditingController _barcode;

  @override
  void initState() {
    super.initState();
    _barcode = TextEditingController();
  }

  @override
  void dispose() {
    _barcode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final controller = ref.read(lumaControllerProvider);
    final text = _barcode.text;
    final product = await controller.lookupBarcodeProduct(text);
    if (!mounted) return;
    if (product == null) return;

    // Save context and ref before pop
    final nav = Navigator.of(context);
    final currentRef = ref;

    nav.pop();
    showProductDetailSheet(context, currentRef, product);
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(lumaControllerProvider);
    return SheetScaffold(
      title: 'Barkodu elle gir',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _barcode,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.qr_code_2_outlined),
              labelText: 'Barkod numarası',
              hintText: 'Örn: 3337875597197',
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (controller.barcodeLookupError != null)
            InlineNotice(
              icon: Icons.search_off,
              text: controller.barcodeLookupError!,
            ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: controller.isBarcodeLookupLoading ? null : _submit,
            icon: controller.isBarcodeLookupLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.manage_search_outlined),
            label: const Text('Ürünü bul'),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              showManualProductSheet(context, ref);
            },
            icon: const Icon(Icons.edit_note_outlined),
            label: const Text('Barkod yoksa ürünü elle ekle'),
          ),
        ],
      ),
    );
  }
}
