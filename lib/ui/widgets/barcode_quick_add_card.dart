import 'package:flutter/material.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class BarcodeQuickAddCard extends ConsumerWidget {
  const BarcodeQuickAddCard({super.key, required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LumaCard(
      color: const Color(0xFFF5FAF7),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: sage.withValues(alpha: .7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.qr_code_scanner, color: ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Barkodla ürün bul',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  controller.barcodeLookupError ??
                      (AppEdition.cameraBarcodeEnabled
                          ? 'Barkodu okut; ürün Open Beauty Facts’te aranır.'
                          : 'Ambalajdaki barkod numarasını yaz; ürün Open Beauty Facts’te aranır.'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: AppEdition.cameraBarcodeEnabled
                ? 'Barkod tara'
                : 'Barkod numarasıyla ürün bul',
            onPressed: controller.isBarcodeLookupLoading
                ? null
                : () => showBarcodeScannerSheet(context, ref),
            icon: controller.isBarcodeLookupLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.center_focus_strong),
          ),
        ],
      ),
    );
  }
}
