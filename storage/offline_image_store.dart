import 'dart:io';

import '../services/guest_session_service.dart';
import 'package:path/path.dart' as p;

import '../utils/offline_storage_paths.dart';

class OfflineImageStore {
  OfflineImageStore._();

  static final OfflineImageStore instance = OfflineImageStore._();

  Future<String> saveImageFile({
    required File sourceImage,
    required String uid,
  }) async {
    if (GuestSessionService.instance.isGuest) return sourceImage.path;

    final imagesDir = await OfflineStoragePaths.getImagesDir(uid: uid);

    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }

    final originalName = p.basename(sourceImage.path);
    final ext = p.extension(originalName);
    final safeExt = ext.isNotEmpty ? ext : '.jpg';
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final sanitizedBaseName = _sanitizeFileName(
      p.basenameWithoutExtension(originalName),
    );

    final filename =
        '$timestamp${sanitizedBaseName.isNotEmpty ? '_$sanitizedBaseName' : ''}$safeExt';
    final destPath = p.join(imagesDir.path, filename);

    await sourceImage.copy(destPath);
    return destPath;
  }

  String _sanitizeFileName(String name) {
    final sanitized = name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    return sanitized.trim();
  }
}
