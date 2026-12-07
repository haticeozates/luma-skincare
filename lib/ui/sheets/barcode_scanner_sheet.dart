import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class BarcodeScannerSheet extends ConsumerWidget {
  const BarcodeScannerSheet({
    super.key,
    required this.ref,
    required this.parentContext,
  });

  final WidgetRef ref;
  final BuildContext parentContext;

  @override
  Widget build(BuildContext context, WidgetRef widgetRef) {
    const cameraEnabled = AppEdition.cameraBarcodeEnabled;
    return SheetScaffold(
      title: 'Barkodla ürün bul',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LumaCard(
            color: const Color(0xFFFFFBF7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0F4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.document_scanner_outlined,
                        color: Color(0xFF9D6470),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        cameraEnabled
                            ? 'Kamerayla barkod tara'
                            : 'Barkodu elle gir',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  cameraEnabled
                      ? 'Ürünün arkasındaki barkodu okut; Luma önce uygulamadaki ürün listesine, bulamazsa Open Beauty Facts’e bakar. Kamera yoksa veya izin verilmezse elle girişe dönebilirsin.'
                      : 'Ürünün arkasındaki barkod numarasını yaz; Luma önce uygulamadaki ürün listesine, bulamazsa Open Beauty Facts’e bakar. Kamerayla tarama bu sürümde kapalı.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          InlineNotice(
            icon: Icons.verified_user_outlined,
            text:
                'Barkod bulunamazsa ürününü elle ekleyebilirsin; bu akış dolabını bozmaz.',
          ),
          const SizedBox(height: 12),
          if (cameraEnabled) ...[
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                showBarcodeCameraSheet(parentContext, ref);
              },
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Kamerayı aç'),
            ),
            const SizedBox(height: 8),
          ],
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              showManualBarcodeSheet(parentContext, ref);
            },
            icon: const Icon(Icons.keyboard_outlined),
            label: const Text('Barkodu elle gir'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.search_outlined),
            label: const Text('Ürün adıyla aramaya dön'),
          ),
        ],
      ),
    );
  }
}

void showBarcodeCameraSheet(BuildContext context, WidgetRef ref) {
  // V1 gate: the camera path is closed, not only hidden. Fall back to manual entry
  // without asking for camera permission.
  if (!AppEdition.cameraBarcodeEnabled) {
    showManualBarcodeSheet(context, ref);
    return;
  }
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _BarcodeCameraSheet(parentContext: context),
  );
}

class _BarcodeCameraSheet extends ConsumerStatefulWidget {
  const _BarcodeCameraSheet({required this.parentContext});

  final BuildContext parentContext;

  @override
  ConsumerState<_BarcodeCameraSheet> createState() =>
      _BarcodeCameraSheetState();
}

class _BarcodeCameraSheetState extends ConsumerState<_BarcodeCameraSheet> {
  late final MobileScannerController _scannerController;
  bool _isHandlingBarcode = false;
  bool _hasCameraPermission = false;
  bool _isPermissionReady = false;

  @override
  void initState() {
    super.initState();
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [
        BarcodeFormat.ean13,
        BarcodeFormat.ean8,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE,
      ],
    );
    _requestPermission();
  }

  Future<void> _requestPermission() async {
    if (!AppEdition.cameraBarcodeEnabled) {
      setState(() => _isPermissionReady = true);
      return;
    }
    final status = await Permission.camera.request();
    if (!mounted) return;
    setState(() {
      _hasCameraPermission = status.isGranted || status.isLimited;
      _isPermissionReady = true;
    });
  }

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _handleBarcode(String? rawValue) async {
    if (_isHandlingBarcode || rawValue == null || rawValue.trim().isEmpty) {
      return;
    }
    setState(() => _isHandlingBarcode = true);
    final product = await ref
        .read(lumaControllerProvider)
        .lookupBarcodeProduct(rawValue);
    if (!mounted) return;
    if (product == null) {
      setState(() => _isHandlingBarcode = false);
      return;
    }
    await _scannerController.stop();
    if (!mounted || !widget.parentContext.mounted) return;
    Navigator.pop(context);
    showProductDetailSheet(widget.parentContext, ref, product);
  }

  void _openManualEntry() {
    Navigator.pop(context);
    showManualBarcodeSheet(widget.parentContext, ref);
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(lumaControllerProvider);
    return SheetScaffold(
      title: 'Barkodu okut',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 320,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: !_isPermissionReady
                  ? const _ScannerLoading()
                  : !_hasCameraPermission
                  ? BarcodeCameraFallback(
                      message:
                          'Kamera izni verilmedi. Barkodu elle girerek ürünü arayabilirsin.',
                      onManual: _openManualEntry,
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        MobileScanner(
                          controller: _scannerController,
                          onDetect: (capture) {
                            final rawValue = capture.barcodes
                                .map((barcode) => barcode.rawValue)
                                .whereType<String>()
                                .firstOrNull;
                            _handleBarcode(rawValue);
                          },
                          errorBuilder: (context, error) => BarcodeCameraFallback(
                            message:
                                'Simülatörde kamera olmayabilir. Barkodu elle girerek devam edebilirsin.',
                            onManual: _openManualEntry,
                          ),
                        ),
                        const _ScannerOverlay(),
                      ],
                    ),
            ),
          ),
          if (controller.barcodeLookupError != null)
            InlineNotice(
              icon: Icons.search_off,
              text: controller.barcodeLookupError!,
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _isHandlingBarcode ? null : _openManualEntry,
            icon: _isHandlingBarcode
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.keyboard_outlined),
            label: Text(
              _isHandlingBarcode ? 'Ürün aranıyor' : 'Barkodu elle gir',
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
            label: const Text('Kapat'),
          ),
        ],
      ),
    );
  }
}

class _ScannerLoading extends StatelessWidget {
  const _ScannerLoading();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF2D2627),
      child: Center(child: CircularProgressIndicator(color: Colors.white)),
    );
  }
}

class _ScannerOverlay extends StatelessWidget {
  const _ScannerOverlay();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .12)),
        child: Center(
          child: Container(
            width: 230,
            height: 130,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .44),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(8),
                  ),
                ),
                child: const Text(
                  'Barkodu çerçevenin içine getir',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
