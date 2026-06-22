import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'offline_analysis_storage_model.dart';

/// Lightweight offline storage using a local JSON file.
///
/// Implementation note:
/// - The original requirement was SQLite, but the current environment is
///   missing `sqflite` / `path_provider`.
/// - This file unblocks the offline feature using JSON.
/// - After you run `flutter pub get` with `sqflite`, this can be replaced by
///   a real SQLite implementation.
class OfflineAnalysisStorage {
  OfflineAnalysisStorage._();

  static final OfflineAnalysisStorage instance = OfflineAnalysisStorage._();

  File? _dbFile;
  Future<File>? _dbInitFuture;

  Future<File> _ensureDbFile() {
    // Single-flight initialization to avoid LateInitializationError under
    // concurrent calls.
    if (_dbFile != null) return Future.value(_dbFile);
    _dbInitFuture ??= _initDbFile();
    return _dbInitFuture!;
  }

  Future<File> _initDbFile() async {
    // Directory.current may be read-only in some environments.
    // Use systemTemp to guarantee write access.
    final dir = Directory.systemTemp;
    final dbDir = Directory(p.join(dir.path, 'offline'));
    if (!await dbDir.exists()) {
      await dbDir.create(recursive: true);
    }

    final file = File(p.join(dbDir.path, 'offline_analysis.json'));
    if (!await file.exists()) {
      await file.writeAsString('[]');
    }

    _dbFile = file;
    return file;
  }

  Future<List<OfflineAnalysisRecord>> _readAll() async {
    final file = await _ensureDbFile();
    final content = await file.readAsString();
    final trimmed = content.trim();
    if (trimmed.isEmpty) return <OfflineAnalysisRecord>[];

    try {
      final decoded = jsonDecode(trimmed) as List;
      return decoded
          .map((e) => OfflineAnalysisRecord.fromJson(
                e as Map<String, dynamic>,
              ))
          .toList();
    } catch (_) {
      // If the file is corrupted, reset it to an empty list.
      await file.writeAsString('[]');
      return <OfflineAnalysisRecord>[];
    }
  }

  Future<void> _writeAll(List<OfflineAnalysisRecord> records) async {
    final file = await _ensureDbFile();
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await file.writeAsString(encoded);
  }

  Future<int> insertPending({
    required String uid,
    required String diseaseName,
    required double confidence,
    required String localImagePath,
  }) async {
    final records = await _readAll();
    final nextId =
        (records.map((e) => e.id).fold<int>(0, (a, b) => b > a ? b : a)) + 1;

    final rec = OfflineAnalysisRecord(
      id: nextId,
      uid: uid,
      diseaseName: diseaseName,
      confidence: confidence,
      localImagePath: localImagePath,
      status: 'pending',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    records.insert(0, rec);
    await _writeAll(records);
    return nextId;
  }

  Future<List<OfflineAnalysisRecord>> getByUid({required String uid}) async {
    final records = await _readAll();
    final filtered = records.where((r) => r.uid == uid).toList();
    filtered.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    return filtered;
  }

  Future<List<OfflineAnalysisRecord>> getPending() async {
    final records = await _readAll();
    final filtered = records.where((r) => r.status == 'pending').toList();
    filtered.sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
    return filtered;
  }

  Future<void> markSynced(int id) async {
    final records = await _readAll();
    final idx = records.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    records[idx] = records[idx].copyWith(status: 'synced', errorMessage: null);
    await _writeAll(records);
  }

  Future<void> markFailed(int id, String message) async {
    final records = await _readAll();
    final idx = records.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    records[idx] =
        records[idx].copyWith(status: 'failed', errorMessage: message);
    await _writeAll(records);
  }

  Future<void> delete(int id) async {
    final records = await _readAll();
    records.removeWhere((r) => r.id == id);
    await _writeAll(records);
  }

  Future<void> deleteSyncedForUid(String uid) async {
    final records = await _readAll();
    final filtered =
        records.where((r) => !(r.uid == uid && r.status == 'synced')).toList();
    await _writeAll(filtered);
  }

  Future<void> clear() async {
    await _writeAll(<OfflineAnalysisRecord>[]);
  }

  Future<File?> getLocalImageFile(String path) async {
    final f = File(path);
    if (await f.exists()) return f;
    return null;
  }
}
