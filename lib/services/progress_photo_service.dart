import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'platform_privacy.dart';

/// Stores progress photos as copies inside the app's own documents folder
/// (`luma_progress`). The originals in the device gallery are never touched.
class ProgressPhotoService {
  ProgressPhotoService({
    ImagePicker? picker,
    Future<Directory> Function()? documentsDirectory,
    Future<Directory> Function()? temporaryDirectory,
    Future<void> Function(String path)? protectDirectory,
  }) : _picker = picker ?? ImagePicker(),
       _documentsDirectory =
           documentsDirectory ?? getApplicationDocumentsDirectory,
       _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory,
       _protectDirectory =
           protectDirectory ??
           ((path) => PlatformPrivacy.protectDirectory(path, strict: true));

  static const folderName = 'luma_progress';

  final ImagePicker _picker;
  final Future<Directory> Function() _documentsDirectory;
  final Future<Directory> Function() _temporaryDirectory;
  final Future<void> Function(String path) _protectDirectory;

  Future<Directory> _photoDirectory() async {
    final directory = await _documentsDirectory();
    return Directory('${directory.path}/$folderName');
  }

  Future<String?> pickAndStore(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 82,
      maxWidth: 1600,
    );
    if (picked == null) return null;

    final photoDirectory = await _photoDirectory();
    if (!photoDirectory.existsSync()) {
      await photoDirectory.create(recursive: true);
    }
    // Not part of device backups; readable only while the device is unlocked.
    await _protectDirectory(photoDirectory.path);

    final extension = picked.path.split('.').last.toLowerCase();
    final safeExtension = extension.length <= 5 ? extension : 'jpg';
    final target =
        '${photoDirectory.path}/progress-${DateTime.now().millisecondsSinceEpoch}.$safeExtension';
    await File(picked.path).copy(target);
    await _deleteTemporaryCopy(picked.path);
    return target;
  }

  /// The picker hands back a copy in the app's temporary folder. Once the photo
  /// is stored, that extra copy is removed. Anything outside the temporary
  /// folder (for example a gallery original) is never deleted.
  Future<void> _deleteTemporaryCopy(String path) async {
    try {
      final root = (await _temporaryDirectory()).absolute.path;
      final file = File(path);
      final resolved = file.absolute.path;
      if (resolved.startsWith('$root/') &&
          !resolved.contains('/../') &&
          file.existsSync()) {
        await file.delete();
      }
    } catch (_) {}
  }

  /// Deletes one app-stored copy. Returns true only if a file was removed.
  /// Paths outside the app's own `luma_progress` folder are never deleted.
  Future<bool> deleteStoredPhoto(String path) async {
    if (path.isEmpty) return false;
    try {
      final photoDirectory = await _photoDirectory();
      final root = photoDirectory.absolute.path;
      final file = File(path);
      final resolved = file.absolute.path;
      if (!resolved.startsWith('$root/') || resolved.contains('/../')) {
        return false;
      }
      if (!file.existsSync()) return false;
      await file.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Deletes every file in the app's own `luma_progress` folder (used by reset).
  Future<int> deleteAllStoredPhotos() async {
    try {
      final photoDirectory = await _photoDirectory();
      if (!photoDirectory.existsSync()) return 0;
      var removed = 0;
      for (final entity in photoDirectory.listSync()) {
        if (entity is File) {
          await entity.delete();
          removed += 1;
        }
      }
      return removed;
    } catch (_) {
      return 0;
    }
  }
}
