import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'offline_analysis_storage_model.dart';
import '../utils/offline_storage_paths.dart';

class OfflineAnalysisStorage {
  OfflineAnalysisStorage._();

  static final OfflineAnalysisStorage instance = OfflineAnalysisStorage._();

  static const _oldDirName = 'offline';
  static const _oldDbFileName = 'offline_analysis.json';

  File? _dbFile;
  Future<File>? _dbInitFuture;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  Stream<void> get changes => _changesController.stream;

  Future<File> _ensureDbFile() async {
    if (_dbFile != null) return Future.value(_dbFile);
    _dbInitFuture ??= _initDbFile();
    return _dbInitFuture!;
  }

  Future<File> _initDbFile() async {
    final newFile = await OfflineStoragePaths.getDbFile();

    final oldFile = File(
      p.join(
        Directory.systemTemp.path,
        _oldDirName,
        _oldDbFileName,
      ),
    );

    if (!await newFile.exists()) {
      try {
        if (await oldFile.exists()) {
          await newFile.parent.create(recursive: true);
          await oldFile.copy(newFile.path);
        }
      } catch (_) {}
    }

    if (!await newFile.exists()) {
      await newFile.writeAsString('[]');
    }

    _dbFile = newFile;
    return newFile;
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
      await file.writeAsString('[]');
      return <OfflineAnalysisRecord>[];
    }
  }

  Future<void> _writeAll(List<OfflineAnalysisRecord> records) async {
    final file = await _ensureDbFile();
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await file.writeAsString(encoded);
    _changesController.add(null);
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
      syncStatus: 'pending',
    );

    records.insert(0, rec);
    await _writeAll(records);
    return nextId;
  }

  Future<List<OfflineAnalysisRecord>> getByUid({required String uid}) async {
    final records = await _readAll();
    final filtered = records
        .where((r) =>
            r.uid == uid &&
            r.status != 'deleted' &&
            r.status != 'pending_delete')
        .toList();
    filtered.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    return filtered;
  }

  Future<List<OfflineAnalysisRecord>> getTrashByUid(
      {required String uid}) async {
    final records = await _readAll();
    final filtered =
        records.where((r) => r.uid == uid && r.status == 'deleted').toList();
    filtered.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    return filtered;
  }

  Future<List<OfflineAnalysisRecord>> getPending() async {
    final records = await _readAll();
    final filtered = records
        .where((r) =>
            r.status == 'pending' ||
            (r.status == 'deleted' &&
                r.firestoreDocId == null &&
                r.pendingRemoteAction == 'trash'))
        .toList();
    filtered.sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
    return filtered;
  }

  Future<List<OfflineAnalysisRecord>> getSyncQueue() async {
    final records = await _readAll();
    final filtered = records
        .where((r) => r.status == 'pending' || r.status == 'failed')
        .toList();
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

  Future<void> moveToTrash(int id) async {
    final records = await _readAll();
    final idx = records.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    records[idx] = records[idx].copyWith(
      status: 'deleted',
      pendingRemoteAction: 'trash',
    );
    await _writeAll(records);
  }

  Future<void> restore(int id) async {
    final records = await _readAll();
    final idx = records.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    records[idx] = records[idx].copyWith(
      status: 'active',
      pendingRemoteAction: 'restore',
    );
    await _writeAll(records);
  }

  Future<void> markPendingPermanentDelete(int id) async {
    final records = await _readAll();
    final idx = records.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    records[idx] = records[idx].copyWith(
      status: 'pending_delete',
      pendingRemoteAction: 'delete',
    );
    await _writeAll(records);
  }

  Future<void> clearPendingRemoteAction(int id) async {
    final records = await _readAll();
    final idx = records.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    records[idx] = records[idx].copyWith(pendingRemoteAction: null);
    await _writeAll(records);
  }

  Future<OfflineAnalysisRecord?> getByFirestoreDocId(String docId) async {
    final records = await _readAll();
    return records
        .where((r) => r.firestoreDocId == docId)
        .cast<OfflineAnalysisRecord?>()
        .firstWhere(
          (record) => record != null,
          orElse: () => null,
        );
  }

  Future<void> deleteByFirestoreDocId(String docId) async {
    final records = await _readAll();
    final updated = records.where((r) => r.firestoreDocId != docId).toList();
    if (updated.length == records.length) return;
    await _writeAll(updated);
  }

  Future<void> applyRemoteHistoryUpdate({
    required String uid,
    required String docId,
    required Map<String, dynamic> data,
  }) async {
    final records = await _readAll();
    final idx =
        records.indexWhere((r) => r.uid == uid && r.firestoreDocId == docId);
    if (idx == -1) return;

    // A local lifecycle operation wins until its matching remote write has
    // been acknowledged. This prevents Firestore's interim server-timestamp
    // snapshot from undoing an offline or just-submitted trash/restore action.
    if (records[idx].pendingRemoteAction != null) return;

    final deletedAt = data['deletedAt'];
    final nextStatus = deletedAt == null ? 'active' : 'deleted';
    records[idx] = records[idx].copyWith(
      diseaseName: data['diseaseName'] as String? ?? records[idx].diseaseName,
      status: nextStatus,
      pendingRemoteAction: null,
      syncStatus: 'synced',
    );
    await _writeAll(records);
  }

  Future<void> updateSyncStatus({
    required int id,
    required String syncStatus,
    String? firestoreDocId,
  }) async {
    final records = await _readAll();
    final idx = records.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    records[idx] = records[idx].copyWith(
      syncStatus: syncStatus,
      firestoreDocId: firestoreDocId,
      errorMessage: null,
    );
    await _writeAll(records);
  }

  Future<void> moveManyToTrash(List<int> ids) async {
    if (ids.isEmpty) return;
    final records = await _readAll();
    for (var i = 0; i < records.length; i++) {
      if (ids.contains(records[i].id)) {
        records[i] = records[i].copyWith(status: 'deleted');
      }
    }
    await _writeAll(records);
  }

  Future<List<OfflineAnalysisRecord>> getAllRecords() async {
    final records = await _readAll();
    records.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    return records;
  }

  Future<void> delete(int id) async {
    final records = await _readAll();
    records.removeWhere((r) => r.id == id);
    await _writeAll(records);
  }

  Future<OfflineAnalysisRecord?> getById(int id) async {
    final records = await _readAll();
    for (final record in records) {
      if (record.id == id) {
        return record;
      }
    }
    return null;
  }

  Future<void> deleteMany(List<int> ids) async {
    if (ids.isEmpty) return;
    final records = await _readAll();
    records.removeWhere((r) => ids.contains(r.id));
    await _writeAll(records);
  }

  Future<void> deleteTrashForUid(String uid) async {
    final records = await _readAll();
    final filtered =
        records.where((r) => !(r.uid == uid && r.status == 'deleted')).toList();
    await _writeAll(filtered);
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
