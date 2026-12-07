import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive/hive.dart';

/// Holds the 32-byte box key outside the app's own files (iOS Keychain /
/// Android Keystore-wrapped preferences).
abstract class BoxKeyStore {
  Future<List<int>?> read();
  Future<void> write(List<int> key);
}

class SecureBoxKeyStore implements BoxKeyStore {
  SecureBoxKeyStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            // This device only, after the first unlock: the key is not part of
            // iCloud/iTunes backups and cannot be restored onto another device.
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  static const _entry = 'luma_box_key_v1';
  final FlutterSecureStorage _storage;

  @override
  Future<List<int>?> read() async {
    final value = await _storage.read(key: _entry);
    if (value == null || value.isEmpty) return null;
    try {
      final bytes = base64Decode(value);
      return bytes.length == 32 ? bytes : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(List<int> key) =>
      _storage.write(key: _entry, value: base64Encode(key));
}

/// Test double; never used in the shipped app.
class MemoryBoxKeyStore implements BoxKeyStore {
  List<int>? value;

  @override
  Future<List<int>?> read() async => value;

  @override
  Future<void> write(List<int> key) async => value = List<int>.from(key);
}

enum StorageStatus {
  /// Encrypted box opened normally (new install or later launches).
  ready,

  /// An older unencrypted box was copied into the encrypted box, verified,
  /// and then removed.
  migrated,

  /// After the user confirmed a reset: the unreadable encrypted file was kept
  /// aside (renamed, not deleted) and an empty box was started.
  recoveredEmpty,

  /// The copy could not be verified. The old unencrypted box stays in use and
  /// nothing is deleted. Encryption is retried on the next launch.
  migrationDeferred,

  /// Storage could not be opened safely (for example the key store could not
  /// be read, or a new key could not be saved). No box is open and no file was
  /// touched; the app shows a recovery screen instead of an empty state.
  unavailable,
}

/// Why local storage could not be opened (see [LumaStorage.failure]).
enum StorageFailure {
  /// The key store could not be read (for example the device is locked).
  keyStoreError,

  /// Encrypted records exist but no key was found for them.
  keyMissing,

  /// The stored key does not open the encrypted file (or it is damaged).
  keyMismatch,

  /// A new key for a first install could not be saved.
  keyNotSaved,

  /// Any other unexpected error while opening storage.
  openError,
}

/// Opens the local Hive box encrypted with AES-256 (Hive's `HiveAesCipher`),
/// migrating the older unencrypted `luma_box` without ever deleting it before
/// the encrypted copy has been verified.
class LumaStorage {
  LumaStorage._();

  static const encryptedBoxName = 'luma_box_enc';
  static const legacyBoxName = 'luma_box';
  static const migrationMarker = '__migrated_from_plaintext_v1';

  static String _activeBoxName = encryptedBoxName;
  static StorageStatus status = StorageStatus.ready;

  static String get activeBoxName => _activeBoxName;

  /// The open box, or null when storage has not been opened (some tests).
  static Box? get box =>
      Hive.isBoxOpen(_activeBoxName) ? Hive.box(_activeBoxName) : null;

  /// [secureDir] holds the encrypted box (the platform layer excludes it from
  /// backups). [legacyDir] is where the unencrypted `luma_box.hive` lived.
  static Future<StorageStatus> open({
    required String secureDir,
    required String legacyDir,
    required BoxKeyStore keyStore,
  }) async {
    _lastOpen = (secureDir: secureDir, legacyDir: legacyDir, keyStore: keyStore);
    try {
      return await _open(secureDir, legacyDir, keyStore);
    } catch (error) {
      // Never let a storage problem crash start-up or fall back to an empty
      // box that could later be saved over the real records.
      debugPrint('Yerel depo açılamadı: ${error.runtimeType}');
      await _closeQuietly();
      return _unavailable(StorageFailure.openError);
    }
  }

  static ({String secureDir, String legacyDir, BoxKeyStore keyStore})?
  _lastOpen;

  /// Why storage is [StorageStatus.unavailable]; null otherwise.
  static StorageFailure? failure;

  /// A reset may be offered (after confirmation) only when the key is missing
  /// or does not open the file, never while the key store is merely locked.
  static bool get canResetAfterConfirmation =>
      status == StorageStatus.unavailable &&
      (failure == StorageFailure.keyMissing ||
          failure == StorageFailure.keyMismatch);

  static StorageStatus _unavailable(StorageFailure reason) {
    failure = reason;
    status = StorageStatus.unavailable;
    return status;
  }

  static File _encryptedFile(String secureDir) =>
      File('$secureDir/$encryptedBoxName.hive');

  /// Only after the user confirmed: the unreadable encrypted file is renamed
  /// (kept, never deleted) and storage starts empty. A new key may be created
  /// here because no readable file is left for an older key.
  static Future<StorageStatus> resetAfterConfirmation() async {
    final last = _lastOpen;
    if (last == null || !canResetAfterConfirmation) return status;
    await _closeQuietly();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    try {
      await _setAsideUnreadable(last.secureDir);
    } catch (error) {
      debugPrint('Dosya kenara alınamadı: ${error.runtimeType}');
      return status;
    }
    final result = await open(
      secureDir: last.secureDir,
      legacyDir: last.legacyDir,
      keyStore: last.keyStore,
    );
    if (result == StorageStatus.ready || result == StorageStatus.migrated) {
      status = StorageStatus.recoveredEmpty;
    }
    return status;
  }

  /// Tries again with the arguments of the last [open] call (recovery screen).
  static Future<StorageStatus> reopen() async {
    final last = _lastOpen;
    if (last == null) return status;
    await _closeQuietly();
    return open(
      secureDir: last.secureDir,
      legacyDir: last.legacyDir,
      keyStore: last.keyStore,
    );
  }

  static Future<void> _closeQuietly() async {
    for (final name in const [encryptedBoxName, legacyBoxName]) {
      try {
        if (Hive.isBoxOpen(name)) await Hive.box(name).close();
      } catch (_) {}
    }
  }

  static Future<StorageStatus> _open(
    String secureDir,
    String legacyDir,
    BoxKeyStore keyStore,
  ) async {
    Hive.init(secureDir);
    _activeBoxName = encryptedBoxName;
    status = StorageStatus.ready;
    failure = null;

    List<int>? key;
    try {
      key = await keyStore.read();
    } catch (error) {
      // For example the keychain is locked. The real key may still exist, so
      // nothing is generated, opened or renamed.
      debugPrint('Anahtar okunamadı: ${error.runtimeType}');
      return _unavailable(StorageFailure.keyStoreError);
    }
    final hasEncryptedData = _encryptedFile(secureDir).existsSync();
    if (key == null && hasEncryptedData) {
      // Records exist but their key is not there (or not readable right now).
      // A new key would replace the real one for good, so nothing is created,
      // written, opened or moved; the user can retry or confirm a reset.
      return _unavailable(StorageFailure.keyMissing);
    }
    if (key == null) {
      // Truly empty first install (or a first encryption of old plain data):
      // the only automatic case in which a key is created.
      final random = Random.secure();
      key = List<int>.generate(32, (_) => random.nextInt(256));
      List<int>? check;
      try {
        await keyStore.write(key);
        // Read back: if the platform store silently failed, do not encrypt
        // data with a key that cannot be found again.
        check = await keyStore.read();
      } catch (error) {
        debugPrint('Anahtar kaydedilemedi: ${error.runtimeType}');
      }
      if (check == null || !listEquals(check, key)) {
        return _deferMigration(secureDir, legacyDir);
      }
    }
    final cipher = HiveAesCipher(key);

    final encrypted = await _tryOpenEncrypted(cipher);
    if (encrypted == null) {
      // Wrong key or damaged file. The file is left exactly where it is; a
      // later retry with the right key can still open it.
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await _closeQuietly();
      return _unavailable(StorageFailure.keyMismatch);
    }

    if (_legacyFile(legacyDir).existsSync()) {
      final migrated = await _migrate(encrypted, legacyDir);
      if (!migrated) return _deferMigration(secureDir, legacyDir);
      status = StorageStatus.migrated;
    }
    return status;
  }

  /// Opens the encrypted box; null when it cannot be read with this key.
  /// A wrong key makes Hive report the failure on a future nobody listens to,
  /// so the attempt runs in its own error zone to keep that from escaping.
  static Future<Box?> _tryOpenEncrypted(HiveCipher cipher) {
    final result = Completer<Box?>();
    runZonedGuarded(
      () async {
        try {
          result.complete(
            await Hive.openBox(
              encryptedBoxName,
              encryptionCipher: cipher,
              // A wrong key must raise instead of silently truncating the file.
              crashRecovery: false,
            ),
          );
        } catch (error) {
          debugPrint('Şifreli kutu açılamadı: $error');
          if (!result.isCompleted) result.complete(null);
        }
      },
      (error, stack) {
        if (!result.isCompleted) result.complete(null);
      },
    );
    return result.future;
  }

  static File _legacyFile(String legacyDir) =>
      File('$legacyDir/$legacyBoxName.hive');

  /// Copies every entry, verifies the copy, and only then deletes the old box.
  static Future<bool> _migrate(Box encrypted, String legacyDir) async {
    Box? legacy;
    try {
      legacy = await Hive.openBox(legacyBoxName, path: legacyDir);
    } catch (error) {
      debugPrint('Eski kutu okunamadı, dokunulmadı: $error');
      return false;
    }
    try {
      if (encrypted.containsKey(migrationMarker)) {
        // A previous run already verified the copy; only the delete was missing.
        await legacy.close();
        await Hive.deleteBoxFromDisk(legacyBoxName, path: legacyDir);
        return true;
      }
      // Start from a clean encrypted box so a half-finished earlier attempt
      // cannot mix with the copy.
      await encrypted.clear();
      final entries = Map<dynamic, dynamic>.from(legacy.toMap());
      await encrypted.putAll(entries);
      await encrypted.flush();
      for (final entry in entries.entries) {
        if (jsonEncode(encrypted.get(entry.key)) != jsonEncode(entry.value)) {
          await encrypted.clear();
          await legacy.close();
          return false;
        }
      }
      await encrypted.put(migrationMarker, true);
      await encrypted.flush();
      await legacy.close();
      await Hive.deleteBoxFromDisk(legacyBoxName, path: legacyDir);
      return true;
    } catch (error) {
      debugPrint('Geçiş tamamlanamadı, eski kutu korunuyor: $error');
      try {
        await encrypted.clear();
        await legacy.close();
      } catch (_) {}
      return false;
    }
  }

  static Future<StorageStatus> _deferMigration(
    String secureDir,
    String legacyDir,
  ) async {
    if (Hive.isBoxOpen(encryptedBoxName)) {
      await Hive.box(encryptedBoxName).close();
    }
    if (_legacyFile(legacyDir).existsSync()) {
      // Keep using the old box: the user must never see an empty app.
      if (!Hive.isBoxOpen(legacyBoxName)) {
        await Hive.openBox(legacyBoxName, path: legacyDir);
      }
      _activeBoxName = legacyBoxName;
    } else {
      // No legacy data and no usable key store. Opening the encrypted file with
      // a throwaway key would empty it, so no box is opened at all: the app
      // shows a recovery screen and nothing on disk is touched.
      _activeBoxName = encryptedBoxName;
      return _unavailable(StorageFailure.keyNotSaved);
    }
    status = StorageStatus.migrationDeferred;
    return status;
  }

  /// Renames the unreadable files (never deletes them).
  static final _quarantineName = RegExp(
    '^${RegExp.escape(encryptedBoxName)}\\.unreadable-\\d+\\.(hive|hivec)\$',
  );

  /// Unreadable encrypted files that a confirmed recovery reset kept aside.
  /// Only these exact names in the secure folder are ever listed.
  static List<File> quarantinedFiles() {
    final secureDir = _lastOpen?.secureDir;
    if (secureDir == null) return const [];
    final dir = Directory(secureDir);
    if (!dir.existsSync()) return const [];
    return dir
        .listSync()
        .whereType<File>()
        .where((f) => _quarantineName.hasMatch(f.uri.pathSegments.last))
        .toList();
  }

  /// Number of kept-aside records (one per reset; `.hive` files only).
  static int get quarantinedRecordCount =>
      quarantinedFiles().where((f) => f.path.endsWith('.hive')).length;

  /// Deletes the kept-aside files. Called only from the full local reset,
  /// after the user confirmed it. Returns how many files were removed.
  static Future<int> deleteQuarantinedFiles() async {
    var removed = 0;
    for (final file in quarantinedFiles()) {
      try {
        await file.delete();
        removed += 1;
      } catch (error) {
        debugPrint('Kenara alınan dosya silinemedi: ${error.runtimeType}');
      }
    }
    return removed;
  }

  static Future<void> _setAsideUnreadable(String secureDir) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    for (final suffix in const ['hive', 'hivec']) {
      final file = File('$secureDir/$encryptedBoxName.$suffix');
      if (file.existsSync()) {
        await file.rename(
          '$secureDir/$encryptedBoxName.unreadable-$stamp.$suffix',
        );
      }
    }
  }
}
