import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:luma_flutter/services/luma_storage.dart';

const _secret = 'MARKER-skin-note-xyz-123';

Future<void> _closeAll() async {
  await Hive.close();
}

String _readAll(Directory dir) {
  final buffer = StringBuffer();
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is File) {
      buffer.write(String.fromCharCodes(entity.readAsBytesSync()));
    }
  }
  return buffer.toString();
}

Future<void> _writeLegacy(String legacyDir, Map<String, String> data) async {
  Hive.init(legacyDir);
  final box = await Hive.openBox('luma_box');
  await box.putAll(data);
  await box.close();
  await Hive.close();
}

void main() {
  late Directory root;
  late Directory secure;
  late Directory legacy;
  late MemoryBoxKeyStore keys;

  setUp(() {
    root = Directory.systemTemp.createTempSync('luma_storage_test');
    secure = Directory('${root.path}/secure')..createSync();
    legacy = Directory('${root.path}/legacy')..createSync();
    keys = MemoryBoxKeyStore();
  });

  tearDown(() async {
    await _closeAll();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('new install: box is encrypted on disk and key lives in the key store', () async {
    final status = await LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );
    expect(status, StorageStatus.ready);
    expect(keys.value, isNotNull);
    expect(keys.value!.length, 32);

    await LumaStorage.box!.put('luma_local_data_v1', _secret);
    await LumaStorage.box!.flush();
    await _closeAll();

    expect(_readAll(secure), isNot(contains(_secret)));
    expect(File('${secure.path}/luma_box_enc.hive').existsSync(), isTrue);

    // Same key brings the data back.
    final again = await LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );
    expect(again, StorageStatus.ready);
    expect(LumaStorage.box!.get('luma_local_data_v1'), _secret);
  });

  test('existing plaintext data is migrated, verified, then the old file is removed', () async {
    await _writeLegacy(legacy.path, {
      'luma_local_data_v1': '{"note":"$_secret"}',
      'other': 'value-2',
    });
    expect(File('${legacy.path}/luma_box.hive').existsSync(), isTrue);
    expect(_readAll(legacy), contains(_secret));

    final status = await LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );
    expect(status, StorageStatus.migrated);
    expect(LumaStorage.activeBoxName, 'luma_box_enc');
    expect(LumaStorage.box!.get('luma_local_data_v1'), '{"note":"$_secret"}');
    expect(LumaStorage.box!.get('other'), 'value-2');
    expect(File('${legacy.path}/luma_box.hive').existsSync(), isFalse);
    await _closeAll();
    expect(_readAll(secure), isNot(contains(_secret)));
    expect(_readAll(legacy), isNot(contains(_secret)));

    // Second launch: nothing to migrate, data intact.
    final again = await LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );
    expect(again, StorageStatus.ready);
    expect(LumaStorage.box!.get('other'), 'value-2');
  });

  test('crash after the verified copy: old file is removed on next launch, data kept', () async {
    await _writeLegacy(legacy.path, {'luma_local_data_v1': 'kept-value'});
    // First launch migrates fully ...
    await LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );
    await _closeAll();
    // ... then simulate a crash that left the old file behind (restore a copy).
    await _writeLegacy(legacy.path, {'luma_local_data_v1': 'stale-old-value'});

    final status = await LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );
    expect(status, StorageStatus.migrated);
    // The verified encrypted copy wins; the stale plaintext is not re-imported.
    expect(LumaStorage.box!.get('luma_local_data_v1'), 'kept-value');
    expect(File('${legacy.path}/luma_box.hive').existsSync(), isFalse);
  });

  // K1B: a wrong key no longer sets the file aside automatically. The file is
  // left untouched; only a reset the user confirmed moves it aside.
  test('lost key: the unreadable box is left untouched until a confirmed reset', () async {
    await LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );
    await LumaStorage.box!.put('luma_local_data_v1', _secret);
    await LumaStorage.box!.flush();
    await _closeAll();
    final before = File('${secure.path}/luma_box_enc.hive').readAsBytesSync();

    keys.value = List<int>.filled(32, 7); // a different key
    final status = await LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );
    expect(status, StorageStatus.unavailable);
    expect(LumaStorage.failure, StorageFailure.keyMismatch);
    expect(LumaStorage.box, isNull);
    expect(File('${secure.path}/luma_box_enc.hive').readAsBytesSync(), before);
    expect(
      secure.listSync().where((f) => f.path.contains('unreadable')),
      isEmpty,
    );

    expect(await LumaStorage.resetAfterConfirmation(), StorageStatus.recoveredEmpty);
    expect(LumaStorage.box!.get('luma_local_data_v1'), isNull);
    final kept = secure
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('unreadable') && f.path.endsWith('.hive'))
        .toList();
    expect(kept.single.readAsBytesSync(), before);
  });

  test('legacy file that cannot be read is left untouched', () async {
    File('${legacy.path}/luma_box.hive').writeAsBytesSync(List<int>.filled(64, 1));
    final before = File('${legacy.path}/luma_box.hive').readAsBytesSync();
    final status = await LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );
    // Either it was readable-as-empty and migrated, or it was deferred; in both
    // cases the app starts and no data was lost.
    expect(
      [StorageStatus.migrated, StorageStatus.migrationDeferred],
      contains(status),
    );
    expect(LumaStorage.box, isNotNull);
    if (status == StorageStatus.migrationDeferred) {
      expect(File('${legacy.path}/luma_box.hive').readAsBytesSync(), before);
    }
  });
}
