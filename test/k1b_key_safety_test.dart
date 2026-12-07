import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/luma_storage.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K1B · A new key is only ever created on a truly empty first install or in
/// an explicitly confirmed reset. Only synthetic data is used here.
const _key = 'luma_flutter_state_v1';

/// Key store that records every write and can return null, a wrong key,
/// throw, or behave normally.
class _SpyKeyStore implements BoxKeyStore {
  List<int>? value;
  List<int>? served;
  bool serveNull = false;
  bool throwOnRead = false;
  int writes = 0;

  @override
  Future<List<int>?> read() async {
    if (throwOnRead) throw Exception('keychain locked');
    if (serveNull) return null;
    return served ?? value;
  }

  @override
  Future<void> write(List<int> key) async {
    writes += 1;
    value = List<int>.from(key);
    // A stored key is what the store returns from now on.
    serveNull = false;
    served = null;
  }
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 100));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory secure;
  late Directory legacy;
  late _SpyKeyStore keys;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('luma_k1b_test');
    secure = Directory('${root.path}/secure')..createSync();
    legacy = Directory('${root.path}/legacy')..createSync();
    keys = _SpyKeyStore();
  });

  tearDown(() async {
    await Hive.close();
    LumaStorage.status = StorageStatus.ready;
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<StorageStatus> openStorage() => LumaStorage.open(
    secureDir: secure.path,
    legacyDir: legacy.path,
    keyStore: keys,
  );

  File boxFile() => File('${secure.path}/luma_box_enc.hive');

  Set<String> hiveFileNames() => secure
      .listSync()
      .whereType<File>()
      .map((f) => f.uri.pathSegments.last)
      .where((name) => !name.endsWith('.lock'))
      .toSet();

  /// Writes a synthetic record with the real key, then closes storage.
  Future<({List<int> bytes, List<int> realKey, Set<String> files})>
  writeRecord() async {
    expect(await openStorage(), StorageStatus.ready);
    final source = LumaController();
    source.addManualProduct(
      name: 'SentetikUrun-K1B',
      brand: 'Test',
      category: ProductCategory.serum,
      usage: RoutineTime.night,
      active: '',
    );
    await _settle();
    await LumaStorage.box!.flush();
    await Hive.close();
    keys.writes = 0;
    return (
      bytes: boxFile().readAsBytesSync(),
      realKey: List<int>.from(keys.value!),
      files: hiveFileNames(),
    );
  }

  void expectUntouched(
    ({List<int> bytes, List<int> realKey, Set<String> files}) before,
  ) {
    expect(boxFile().readAsBytesSync(), before.bytes);
    expect(hiveFileNames(), before.files);
    expect(keys.writes, 0, reason: 'key store must not be written');
    expect(listEquals(keys.value, before.realKey), isTrue);
  }

  test('null key, then the right key: nothing is changed and data loads', () async {
    final before = await writeRecord();
    keys.serveNull = true;

    expect(await openStorage(), StorageStatus.unavailable);
    final controller = LumaController();
    await controller.hydrate();
    expect(controller.recoveryReason, DataRecoveryReason.storageUnavailable);
    await Hive.close();
    expectUntouched(before);

    keys.serveNull = false;
    await controller.retryLoad();
    expect(controller.needsRecovery, isFalse);
    expect(controller.products.map((p) => p.name), contains('SentetikUrun-K1B'));
  });

  test('wrong key, then the right key: nothing is changed and data loads', () async {
    final before = await writeRecord();
    keys.served = List<int>.filled(32, 9);

    expect(await openStorage(), StorageStatus.unavailable);
    final controller = LumaController();
    await controller.hydrate();
    expect(controller.needsRecovery, isTrue);
    await Hive.close();
    expectUntouched(before);

    keys.served = null;
    await controller.retryLoad();
    expect(controller.needsRecovery, isFalse);
    expect(controller.products.map((p) => p.name), contains('SentetikUrun-K1B'));
  });

  test('a key store that throws changes nothing, then recovers', () async {
    final before = await writeRecord();
    keys.throwOnRead = true;

    expect(await openStorage(), StorageStatus.unavailable);
    final controller = LumaController();
    await controller.hydrate();
    await Hive.close();
    expectUntouched(before);

    keys.throwOnRead = false;
    await controller.retryLoad();
    expect(controller.products.map((p) => p.name), contains('SentetikUrun-K1B'));
  });

  test('a truly empty first install creates exactly one key', () async {
    expect(hiveFileNames(), isEmpty);
    expect(await openStorage(), StorageStatus.ready);
    expect(keys.writes, 1);
    expect(keys.value, hasLength(32));
  });

  test('confirmed reset keeps the old file aside and only then creates a key',
      () async {
    final before = await writeRecord();
    keys.serveNull = true;
    await openStorage();
    final controller = LumaController();
    await controller.hydrate();
    expect(controller.canResetStorage, isTrue);
    expect(keys.writes, 0);

    await controller.discardUnreadableAndReset();
    await _settle();
    expect(controller.needsRecovery, isFalse);
    expect(LumaStorage.status, StorageStatus.recoveredEmpty);
    expect(keys.writes, 1);
    final kept = secure
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('unreadable') && f.path.endsWith('.hive'))
        .toList();
    expect(kept, hasLength(1));
    expect(kept.single.readAsBytesSync(), before.bytes);

    // The app now saves into a fresh box with the new key.
    controller.addManualProduct(
      name: 'YeniBaslangic',
      brand: 'Test',
      category: ProductCategory.cleanser,
      usage: RoutineTime.morning,
      active: '',
    );
    await _settle();
    final saved = jsonDecode(LumaStorage.box!.get(_key) as String) as Map;
    expect((saved['products'] as List).length, 1);
  });

  test('a temporarily locked key store offers no reset, only retry', () async {
    await writeRecord();
    keys.throwOnRead = true;
    await openStorage();
    final controller = LumaController();
    await controller.hydrate();
    expect(controller.needsRecovery, isTrue);
    expect(controller.canResetStorage, isFalse);
  });
}
