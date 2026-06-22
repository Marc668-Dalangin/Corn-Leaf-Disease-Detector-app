import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Centralizes offline storage locations.
///
/// IMPORTANT:
/// - Never write offline “Recent Results” into `Directory.systemTemp`.
///   Temp directories can be purged automatically, making it look like the
///   user’s saved results were deleted.
/// - We store under a deterministic app-local folder below the application
///   support directory for persistence across app restarts.
class OfflineStoragePaths {
  OfflineStoragePaths._();

  static const String _baseDirName = 'offline_persist';

  static Future<Directory> getBaseDir() async {
    Directory? base;

    Future<Directory> tryDirectory(
        Future<Directory> Function() resolver) async {
      final directory = await resolver();
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      return directory;
    }

    final candidates = <Future<Directory> Function()>[
      () => tryDirectory(getApplicationSupportDirectory),
      () => tryDirectory(getApplicationDocumentsDirectory),
      () => tryDirectory(() async {
            final current = Directory.current;
            return current;
          }),
    ];

    for (final candidate in candidates) {
      try {
        final candidateDir = await candidate();
        if (await candidateDir.exists()) {
          base = candidateDir;
          break;
        }
      } catch (_) {
        continue;
      }
    }

    base ??= Directory.systemTemp;
    if (!await base.exists()) {
      await base.create(recursive: true);
    }

    final dir = Directory(p.join(base.path, _baseDirName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<File> getDbFile() async {
    final base = await getBaseDir();
    final dbDir = Directory(p.join(base.path, 'offline'));
    if (!await dbDir.exists()) {
      await dbDir.create(recursive: true);
    }
    return File(p.join(dbDir.path, 'offline_analysis.json'));
  }

  static Future<Directory> getImagesDir({required String uid}) async {
    final base = await getBaseDir();
    final dir = Directory(p.join(base.path, 'offline_images', uid));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}
