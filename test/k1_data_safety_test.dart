import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/luma_storage.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K1 · Kayıt kaybını durdur. Only synthetic data is used here.
const _key = 'luma_flutter_state_v1';

class _ThrowingKeyStore implements BoxKeyStore {
  @override
  Future<List<int>?> read() async => throw Exception('keychain locked');

  @override
  Future<void> write(List<int> key) async => throw Exception('keychain locked');
}

/// Reads nothing and silently fails to store a new key.
class _ForgetfulKeyStore implements BoxKeyStore {
  @override
  Future<List<int>?> read() async => null;

  @override
  Future<void> write(List<int> key) async {}
}

Map<String, dynamic> _syntheticData({List<Map<String, dynamic>>? progress}) {
  final source = LumaController();
  source.addManualProduct(
    name: 'SentetikUrun-K1',
    brand: 'Test',
    category: ProductCategory.serum,
    usage: RoutineTime.night,
    active: 'test aktif',
  );
  final data = Map<String, dynamic>.from(
    jsonDecode(source.exportLocalDataJson())['data'] as Map,
  );
  if (progress != null) data['progressEntries'] = progress;
  return data;
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 100));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory secure;
  late Directory legacy;
  late MemoryBoxKeyStore keys;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('luma_k1_test');
    secure = Directory('${root.path}/secure')..createSync();
    legacy = Directory('${root.path}/legacy')..createSync();
    keys = MemoryBoxKeyStore();
  });

  tearDown(() async {
    await Hive.close();
    LumaStorage.status = StorageStatus.ready;
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<StorageStatus> openStorage([BoxKeyStore? store]) => LumaStorage.open(
    secureDir: secure.path,
    legacyDir: legacy.path,
    keyStore: store ?? keys,
  );

  Future<void> addSomething(LumaController controller) async {
    controller.addManualProduct(
      name: 'YeniUrun',
      brand: 'Test',
      category: ProductCategory.cleanser,
      usage: RoutineTime.morning,
      active: '',
    );
    await _settle();
  }

  group('unreadable records are never deleted or overwritten', () {
    test('broken JSON stays byte-for-byte after load and later actions', () async {
      await openStorage();
      const raw = '{"products": [ {"id": "x"';
      await LumaStorage.box!.put(_key, raw);

      final controller = LumaController();
      await controller.hydrate();
      expect(controller.recoveryReason, DataRecoveryReason.unreadableRecord);
      expect(LumaStorage.box!.get(_key), raw);

      await addSomething(controller);
      expect(LumaStorage.box!.get(_key), raw);
    });

    test('a record from a newer version is not overwritten', () async {
      await openStorage();
      final data = _syntheticData()..['schemaVersion'] = 99;
      final raw = jsonEncode(data);
      await LumaStorage.box!.put(_key, raw);

      final controller = LumaController();
      await controller.hydrate();
      expect(controller.recoveryReason, DataRecoveryReason.newerVersion);
      await addSomething(controller);
      expect(LumaStorage.box!.get(_key), raw);
    });

    test('retry stays in recovery; confirmed reset removes the record and starts clean',
        () async {
      await openStorage();
      await LumaStorage.box!.put(_key, '{broken');
      final controller = LumaController();
      await controller.hydrate();
      await controller.retryLoad();
      expect(controller.needsRecovery, isTrue);
      expect(LumaStorage.box!.get(_key), '{broken');

      await controller.discardUnreadableAndReset();
      await _settle();
      expect(controller.needsRecovery, isFalse);
      expect(controller.products, isEmpty);
      final saved = jsonDecode(LumaStorage.box!.get(_key) as String) as Map;
      expect(saved['schemaVersion'], LumaController.dataSchemaVersion);
    });

    test('a damaged backup import changes nothing', () async {
      final controller = LumaController();
      controller.addManualProduct(
        name: 'MevcutUrun',
        brand: 'Test',
        category: ProductCategory.serum,
        usage: RoutineTime.night,
        active: '',
      );
      final backup = {
        'schemaVersion': 'luma-local-export-v1',
        'data': _syntheticData(progress: [
          {'id': 1},
        ]),
      };
      final result = await controller.importLocalDataJson(jsonEncode(backup));
      expect(result.isSuccess, isFalse);
      expect(controller.products.map((p) => p.name), ['MevcutUrun']);
    });

    test('a wrongly typed field loads nothing and deletes nothing', () async {
      await openStorage();
      final data = _syntheticData(progress: [
        {'id': 7, 'imagePath': 42},
      ]);
      final raw = jsonEncode(data);
      await LumaStorage.box!.put(_key, raw);

      final controller = LumaController();
      await controller.hydrate();
      // No half-loaded state: the valid product list was not applied either.
      expect(controller.products, isEmpty);
      expect(LumaStorage.box!.get(_key), raw);

      await addSomething(controller);
      expect(LumaStorage.box!.get(_key), raw);
    });

    test('closing and reopening the app keeps the unreadable record', () async {
      await openStorage();
      const raw = 'not json at all';
      await LumaStorage.box!.put(_key, raw);
      await LumaController().hydrate();
      await Hive.close();

      await openStorage();
      final again = LumaController();
      await again.hydrate();
      expect(LumaStorage.box!.get(_key), raw);
    });
  });

  group('key problems keep the encrypted file intact', () {
    Future<List<int>> writeEncryptedRecord() async {
      await openStorage();
      await LumaStorage.box!.put(_key, jsonEncode(_syntheticData()));
      await LumaStorage.box!.flush();
      await Hive.close();
      return File('${secure.path}/luma_box_enc.hive').readAsBytesSync();
    }

    test('a key store that throws does not crash start-up or touch files', () async {
      final before = await writeEncryptedRecord();
      final status = await openStorage(_ThrowingKeyStore());
      expect(status, StorageStatus.unavailable);
      expect(LumaStorage.box, isNull);

      final controller = LumaController();
      await controller.hydrate();
      expect(controller.recoveryReason, DataRecoveryReason.storageUnavailable);
      await addSomething(controller);
      await Hive.close();
      expect(File('${secure.path}/luma_box_enc.hive').readAsBytesSync(), before);
    });

    test('a key that cannot be stored never opens the existing file', () async {
      final before = await writeEncryptedRecord();
      final status = await openStorage(_ForgetfulKeyStore());
      expect(status, StorageStatus.unavailable);
      await Hive.close();
      expect(File('${secure.path}/luma_box_enc.hive').readAsBytesSync(), before);
    });

    test('recovery retry opens storage once the key store works again', () async {
      await writeEncryptedRecord();
      await openStorage(_ThrowingKeyStore());
      final controller = LumaController();
      await controller.hydrate();
      expect(controller.needsRecovery, isTrue);

      // The key store recovers; retry with the real key.
      await LumaStorage.open(
        secureDir: secure.path,
        legacyDir: legacy.path,
        keyStore: keys,
      );
      await Hive.close();
      LumaStorage.status = StorageStatus.unavailable;
      await controller.retryLoad();
      expect(controller.needsRecovery, isFalse);
      expect(controller.products.map((p) => p.name), contains('SentetikUrun-K1'));
    });

    // Updated in K1B: the file is moved aside only after a confirmed reset.
    test('a lost key keeps the old file aside after a confirmed reset and Today explains it',
        () async {
      await writeEncryptedRecord();
      keys.value = List<int>.filled(32, 3);
      final status = await openStorage();
      expect(status, StorageStatus.unavailable);
      final controller = LumaController();
      await controller.hydrate();
      expect(controller.canResetStorage, isTrue);

      await controller.discardUnreadableAndReset();
      final kept = secure
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('unreadable'));
      expect(kept, isNotEmpty);
      expect(controller.startedAfterUnreadableStore, isTrue);
      expect(controller.needsRecovery, isFalse);
    });
  });

  group('history and older data', () {
    test('a progress entry whose photo file is missing is kept after saving', () async {
      await openStorage();
      final data = _syntheticData(progress: [
        {
          'id': 'progress-k1',
          'date': '2026-11-01',
          'imagePath': '${root.path}/missing/progress-1.jpg',
          'skinScore': 0,
          'concerns': <String>[],
          'note': '',
          'cyclePhase': 'follicular',
        },
      ]);
      await LumaStorage.box!.put(_key, jsonEncode(data));

      final controller = LumaController();
      await controller.hydrate();
      await addSomething(controller);
      await Hive.close();

      await openStorage();
      final again = LumaController();
      await again.hydrate();
      expect(again.progressEntries.map((e) => e.id), contains('progress-k1'));
    });

    test('healthy data from the previous version loads completely', () async {
      await openStorage();
      final data = _syntheticData();
      data.remove('schemaVersion');
      await LumaStorage.box!.put(_key, jsonEncode(data));

      final controller = LumaController();
      await controller.hydrate();
      expect(controller.needsRecovery, isFalse);
      expect(controller.products.map((p) => p.name), contains('SentetikUrun-K1'));

      await addSomething(controller);
      final saved = jsonDecode(LumaStorage.box!.get(_key) as String) as Map;
      expect(saved['schemaVersion'], LumaController.dataSchemaVersion);
      expect((saved['products'] as List).length, 2);
    });
  });

  group('recovery screen', () {
    Future<LumaController> pumpRecovery(WidgetTester tester) async {
      final controller = LumaController()
        ..recoveryReason = DataRecoveryReason.unreadableRecord
        ..isReady = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => controller)],
          child: const MaterialApp(home: LumaHome()),
        ),
      );
      await tester.pump();
      return controller;
    }

    testWidgets('shows recovery instead of the app and asks before deleting',
        (tester) async {
      final controller = await pumpRecovery(tester);
      expect(find.text('Kayıtların açılamadı'), findsOneWidget);
      expect(find.text('Yeniden dene'), findsOneWidget);
      expect(find.text('Bugün'), findsNothing);

      await tester.tap(find.text('Kayıtları sil ve yeniden başla'));
      await tester.pumpAndSettle();
      expect(find.text('Okunamayan kayıtlar silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(controller.needsRecovery, isTrue);
    });

    testWidgets('storage problems offer retry but no delete', (tester) async {
      final controller = LumaController()
        ..recoveryReason = DataRecoveryReason.storageUnavailable
        ..isReady = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => controller)],
          child: const MaterialApp(home: LumaHome()),
        ),
      );
      await tester.pump();
      expect(find.text('Yeniden dene'), findsOneWidget);
      expect(find.text('Kayıtları sil ve yeniden başla'), findsNothing);
    });
  });
}
