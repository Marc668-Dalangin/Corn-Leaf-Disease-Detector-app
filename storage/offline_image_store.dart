import 'dart:io';

import 'package:path/path.dart' as p;

class OfflineImageStore {
  OfflineImageStore._();

  static final OfflineImageStore instance = OfflineImageStore._();

  /// Saves the image into app storage under:
  ///   {appDocuments}/offline_images/{uid}/
  ///
  /// Uses the directory returned by [Directory.current] when `path_provider`
  /// isn’t available. After adding `path_provider`, this should be migrated.
  Future<String> saveImageFile({
    required File sourceImage,
    required String uid,
  }) async {
    // Prefer a writeable directory.
    // Directory.current may be read-only in some environments/sandboxes.
    final baseDir = Directory.systemTemp;

    final imagesDir = Directory(p.join(baseDir.path, 'offline_images', uid));
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }

    final originalName = p.basename(sourceImage.path);
    final ext = p.extension(originalName);
    final safeExt = ext.isNotEmpty ? ext : '.jpg';

    final filename =
        '${DateTime.now().millisecondsSinceEpoch}_$originalName${safeExt}';
    final destPath = p.join(imagesDir.path, filename);

    await sourceImage.copy(destPath);
    return destPath;
  }
}
