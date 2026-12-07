import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:image_picker/image_picker.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/luma_storage.dart';
import 'package:luma_flutter/services/progress_photo_service.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K2 · Deletion safety and V1 scope gates. Synthetic data only: no real
/// health data, no real photos.

/// Records every call; picking a photo is a test failure while the gate is off.
class _RecordingPhotoService extends ProgressPhotoService {
  int pickCalls = 0;
  final deleted = <String>[];

  @override
  Future<String?> pickAndStore(ImageSource source) async {
    pickCalls += 1;
    return null;
  }

  @override
  Future<bool> deleteStoredPhoto(String path) async {
    deleted.add(path);
    return true;
  }

  @override
  Future<int> deleteAllStoredPhotos() async => 0;
}

class _MemoryKeyStore implements BoxKeyStore {
  List<int>? value;
  bool serveNull = false;

  @override
  Future<List<int>?> read() async => serveNull ? null : value;

  @override
  Future<void> write(List<int> key) async {
    value = List<int>.from(key);
    serveNull = false;
  }
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 100));

SkinProgressEntry _syntheticEntry(String id, String path) => SkinProgressEntry(
  id: id,
  date: '2026-01-05',
  imagePath: path,
  skinScore: 3,
  concerns: const [],
  note: 'sentetik not',
  cyclePhase: CyclePhase.follicular,
);

Future<void> _pumpCard(
  WidgetTester tester,
  LumaController controller,
  Widget card,
) async {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [lumaControllerProvider.overrideWith((ref) => controller)],
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: card)),
      ),
    ),
  );
}

/// Card thumbnails may show an endless loading spinner, so dialog
/// animations are pumped for a fixed time instead of pumpAndSettle.
Future<void> _pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tapDelete(WidgetTester tester, String tooltip) async {
  await tester.tap(find.byTooltip(tooltip).first);
  await _pumpUi(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('delete confirmation: cancel changes nothing, confirm deletes', () {
    testWidgets('product', (tester) async {
      final controller = LumaController()..loadDemoData();
      final product = controller.products.first;
      final before = controller.products.length;
      await _pumpCard(tester, controller, ShelfProductCard(product: product));

      await _tapDelete(tester, 'Sil');
      expect(find.text('Ürün silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await _pumpUi(tester);
      expect(controller.products, hasLength(before));

      await _tapDelete(tester, 'Sil');
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await _pumpUi(tester);
      expect(controller.products.map((p) => p.id), isNot(contains(product.id)));
      expect(controller.products, hasLength(before - 1));
    });

    testWidgets('routine', (tester) async {
      final controller = LumaController()..loadDemoData();
      final routine = controller.routines.first;
      final before = controller.routines.length;
      await _pumpCard(tester, controller, PlannerRoutineCard(routine: routine));

      await _tapDelete(tester, 'Sil');
      expect(find.text('Rutin silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await _pumpUi(tester);
      expect(controller.routines, hasLength(before));

      await _tapDelete(tester, 'Sil');
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await _pumpUi(tester);
      expect(controller.routines.map((r) => r.id), isNot(contains(routine.id)));
    });

    testWidgets('progress entry: only the app copy path is removed', (
      tester,
    ) async {
      final photos = _RecordingPhotoService();
      final controller = LumaController(progressPhotoService: photos);
      final entry = _syntheticEntry('progress-k2', '/app/photos/k2.jpg');
      controller.progressEntries = [entry];
      await _pumpCard(tester, controller, ProgressEntryCard(entry: entry));

      await _tapDelete(tester, 'Kaydı sil');
      expect(find.text('İlerleme kaydı silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await _pumpUi(tester);
      expect(controller.progressEntries, hasLength(1));
      expect(photos.deleted, isEmpty);

      await _tapDelete(tester, 'Kaydı sil');
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await _pumpUi(tester);
      expect(controller.progressEntries, isEmpty);
      expect(photos.deleted, ['/app/photos/k2.jpg']);
    });

    testWidgets('dismissing the dialog counts as cancel', (tester) async {
      final controller = LumaController()..loadDemoData();
      final before = controller.products.length;
      await _pumpCard(
        tester,
        controller,
        ShelfProductCard(product: controller.products.first),
      );
      await _tapDelete(tester, 'Sil');
      await tester.tapAt(const Offset(5, 5)); // barrier
      await _pumpUi(tester);
      expect(controller.products, hasLength(before));
    });
  });

  group('deleting a record keeps related history', () {
    test('routine deletion keeps past check marks', () {
      final controller = LumaController()..loadDemoData();
      final routine = controller.routines.first;
      final step = routine.steps.first;
      controller.toggleRoutineStep(routine.id, step.id);
      final marks = Map<String, bool>.from(controller.completedSteps);
      expect(marks, isNotEmpty);

      controller.deleteRoutine(routine.id);
      expect(controller.completedSteps, marks);
    });

    test('product deletion keeps routine steps and check marks', () {
      final controller = LumaController()..loadDemoData();
      final routine = controller.routines.firstWhere(
        (r) => r.steps.any((s) => s.productId != null),
      );
      final step = routine.steps.firstWhere((s) => s.productId != null);
      controller.toggleRoutineStep(routine.id, step.id);
      final marks = Map<String, bool>.from(controller.completedSteps);
      final stepCount = routine.steps.length;

      controller.removeProduct(step.productId!);
      final after = controller.routines.firstWhere((r) => r.id == routine.id);
      expect(after.steps, hasLength(stepCount));
      expect(after.steps.firstWhere((s) => s.id == step.id).productId, isNull);
      expect(controller.completedSteps, marks);
    });
  });

  group('V1 scope gates', () {
    test('flags are off in V1', () {
      expect(AppEdition.progressPhotosEnabled, isFalse);
      expect(AppEdition.cameraBarcodeEnabled, isFalse);
      expect(AppEdition.plainTextBackupEnabled, isFalse);
    });

    test('adding a photo neither picks nor stores and keeps old entries', () async {
      final photos = _RecordingPhotoService();
      final controller = LumaController(progressPhotoService: photos);
      controller.progressEntries = [_syntheticEntry('old', '/app/photos/a.jpg')];

      for (final source in ImageSource.values) {
        expect(await controller.addProgressPhoto(source), isFalse);
      }
      expect(photos.pickCalls, 0);
      expect(controller.progressEntries.map((e) => e.id), ['old']);
      expect(
        controller.progressPhotoError,
        LumaController.progressPhotosDisabledMessage,
      );
    });

    testWidgets('progress page offers no add, but shows and deletes old entries', (
      tester,
    ) async {
      final controller = LumaController(
        progressPhotoService: _RecordingPhotoService(),
      );
      controller.progressEntries = [_syntheticEntry('old', '/app/photos/a.jpg')];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => controller)],
          child: const MaterialApp(home: Scaffold(body: ProgressPage())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Fotoğraf ekle'), findsNothing);
      expect(find.text('Fotoğraf ekle'), findsNothing);
      expect(find.textContaining('bu sürümde kapalı'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byTooltip('Kaydı sil'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byTooltip('Kaydı sil'), findsOneWidget);
    });

    testWidgets('camera barcode path falls back to manual entry', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Column(
                  children: [
                    TextButton(
                      onPressed: () => showBarcodeScannerSheet(context, ref),
                      child: const Text('sheet'),
                    ),
                    TextButton(
                      onPressed: () => showBarcodeCameraSheet(context, ref),
                      child: const Text('camera'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Kamerayı aç'), findsNothing);
      expect(find.text('Kamerayla barkod tara'), findsNothing);
      expect(find.text('Barkodu elle gir'), findsWidgets);
      await tester.tap(find.text('Ürün adıyla aramaya dön'));
      await tester.pumpAndSettle();

      // Even a direct call to the camera path opens no scanner.
      await tester.tap(find.text('camera'));
      await tester.pumpAndSettle();
      expect(find.text('Barkodu okut'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('data card shows no plain-text backup actions', (tester) async {
      final controller = LumaController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DataVaultCard(summary: controller.dataVaultSummary),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Yerel veri yedeğini kopyala'), findsNothing);
      expect(find.text('Yedeği içe aktar'), findsNothing);
      expect(find.textContaining('Yedek alma ve geri yükleme'), findsOneWidget);
    });
  });

  group('full reset and quarantined records', () {
    late Directory root;
    late Directory secure;
    late _MemoryKeyStore keys;

    setUp(() {
      root = Directory.systemTemp.createTempSync('luma_k2_test');
      secure = Directory('${root.path}/secure')..createSync();
      Directory('${root.path}/legacy').createSync();
      keys = _MemoryKeyStore();
    });

    tearDown(() async {
      await Hive.close();
      LumaStorage.status = StorageStatus.ready;
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    Future<StorageStatus> openStorage() => LumaStorage.open(
      secureDir: secure.path,
      legacyDir: '${root.path}/legacy',
      keyStore: keys,
    );

    List<String> names() =>
        secure
            .listSync()
            .whereType<File>()
            .map((f) => f.uri.pathSegments.last)
            .where((n) => !n.endsWith('.lock'))
            .toList()
          ..sort();

    /// Writes a synthetic record, loses the key, and confirms the recovery
    /// "keep aside and start empty" reset.
    Future<LumaController> keepAsideReset() async {
      expect(await openStorage(), StorageStatus.ready);
      LumaController().addManualProduct(
        name: 'SentetikUrun-K2',
        brand: 'Test',
        category: ProductCategory.serum,
        usage: RoutineTime.night,
        active: '',
      );
      await _settle();
      await LumaStorage.box!.flush();
      await Hive.close();
      keys.serveNull = true;
      await openStorage();
      final controller = LumaController();
      await controller.hydrate();
      expect(controller.canResetStorage, isTrue);
      await controller.discardUnreadableAndReset();
      await _settle();
      return controller;
    }

    test('keep-aside recovery keeps the quarantined file', () async {
      final controller = await keepAsideReset();
      expect(controller.needsRecovery, isFalse);
      expect(controller.quarantinedRecordCount, 1);
      expect(LumaStorage.quarantinedFiles(), isNotEmpty);
    });

    test('confirmed full reset also removes quarantine, and only it', () async {
      final controller = await keepAsideReset();
      // Unrelated files in the same folder must survive.
      File('${secure.path}/notes.txt').writeAsStringSync('sentetik');
      File('${secure.path}/luma_box_enc.unreadable-x.hive')
          .writeAsStringSync('sentetik');
      expect(controller.quarantinedRecordCount, 1);

      await controller.resetAllLocalData();
      await _settle();
      expect(controller.quarantinedRecordCount, 0);
      expect(LumaStorage.quarantinedFiles(), isEmpty);
      final left = names();
      expect(left, contains('notes.txt'));
      expect(left, contains('luma_box_enc.unreadable-x.hive'));
      expect(left, contains('luma_box_enc.hive'));
      expect(controller.products, isEmpty);
    });

    testWidgets('reset dialog names the quarantined count; cancel keeps it', (
      tester,
    ) async {
      late bool result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showResetConfirmDialog(
                context,
                quarantinedRecords: 2,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('2 okunamayan kayıt dosyası da silinir'),
        findsOneWidget,
      );
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(result, isFalse);
    });
  });
}
