import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path/path.dart' as p;

import 'offline_analysis_storage_model.dart';
import '../services/guest_session_service.dart';
import '../utils/offline_storage_paths.dart';

class OfflineAnalysisStorage {
  OfflineAnalysisStorage._();

  static final OfflineAnalysisStorage instance = OfflineAnalysisStorage._();
  static const int historyPageSize = 15;

  static const _oldDirName = 'offline';
  static const _oldDbFileName = 'offline_analysis.json';

  File? _dbFile;
  Future<File>? _dbInitFuture;
  Future<void> _mutationQueue = Future<void>.value();
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  Stream<void> get changes => _changesController.stream;

  void notifyChanged() {
    if (!_changesController.isClosed) _changesController.add(null);
  }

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
    return Isolate.run(() => _decodeOfflineAnalysisRecords(content));
  }

  Future<void> _writeAll(List<OfflineAnalysisRecord> records) async {
    if (GuestSessionService.instance.isGuest) return;

    final file = await _ensureDbFile();
    final encoded = await Isolate.run(
      () => _encodeOfflineAnalysisRecords(records),
    );
    await file.writeAsString(encoded);
    notifyChanged();
  }

  Future<T> _serializeMutation<T>(Future<T> Function() mutation) async {
    final previousMutation = _mutationQueue;
    final completed = Completer<void>();
    _mutationQueue = completed.future;
    await previousMutation;
    try {
      return await mutation();
    } finally {
      completed.complete();
    }
  }

  Future<int> insertPending({
    required String uid,
    required String diseaseName,
    required double confidence,
    required String localImagePath,
    String? secondaryDiseaseName,
    double? secondaryConfidence,
    List<String> symptoms = const <String>[],
    List<String> recommendations = const <String>[],
  }) async {
    return _serializeMutation(() async {
      if (GuestSessionService.instance.isGuest) return -1;

      final records = await _readAll();
      final nextId =
          (records.map((e) => e.id).fold<int>(0, (a, b) => b > a ? b : a)) + 1;

      final rec = OfflineAnalysisRecord(
        id: nextId,
        uid: uid,
        diseaseName: diseaseName,
        confidence: confidence,
        secondaryDiseaseName: secondaryDiseaseName,
        secondaryConfidence: secondaryConfidence,
        localImagePath: localImagePath,
        symptoms: symptoms,
        recommendations: recommendations,
        status: 'pending',
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        syncId: _newSyncId(),
        syncStatus: 'pending',
      );

      records.insert(0, rec);
      await _writeAll(records);
      return nextId;
    });
  }

  String _newSyncId() {
    final random = math.Random.secure();
    return List<String>.generate(
      4,
      (_) => random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0'),
    ).join();
  }

  Future<List<OfflineAnalysisRecord>> getByUid({
    required String uid,
    int? limit,
    int offset = 0,
  }) async {
    if (limit != null && limit <= 0) return <OfflineAnalysisRecord>[];
    final file = await _ensureDbFile();
    final content = await file.readAsString();
    return Isolate.run(
      () => _decodeOfflineAnalysisPage(
        content,
        uid: uid,
        limit: limit,
        offset: offset,
      ),
    );
  }

  Future<List<OfflineAnalysisRecord>> getTrashByUid(
      {required String uid}) async {
    final records = await _readAll();
    final filtered =
        records.where((r) => r.uid == uid && r.status == 'deleted').toList();
    filtered.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    return filtered;
  }

  Future<List<OfflineAnalysisRecord>> getPending({required String uid}) async {
    final records = await _readAll();
    final filtered = records
        .where((record) =>
            record.uid == uid &&
            record.syncStatus != 'synced' &&
            record.status != 'pending_delete')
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
    await _serializeMutation(() async {
      final records = await _readAll();
      final idx = records.indexWhere((r) => r.id == id);
      if (idx == -1) return;
      records[idx] =
          records[idx].copyWith(status: 'synced', errorMessage: null);
      await _writeAll(records);
    });
  }

  Future<void> markFailed(int id, String message) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final idx = records.indexWhere((r) => r.id == id);
      if (idx == -1) return;
      records[idx] =
          records[idx].copyWith(status: 'failed', errorMessage: message);
      await _writeAll(records);
    });
  }

  Future<void> moveToTrash(int id) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final idx = records.indexWhere((r) => r.id == id);
      if (idx == -1) return;
      records[idx] = records[idx].copyWith(
        status: 'deleted',
        pendingRemoteAction: 'trash',
      );
      await _writeAll(records);
    });
  }

  Future<void> moveManyToTrash(List<int> ids) async {
    if (ids.isEmpty) return;
    await _serializeMutation(() async {
      final selectedIds = ids.toSet();
      final records = await _readAll();
      var changed = false;
      for (var i = 0; i < records.length; i++) {
        final record = records[i];
        if (selectedIds.contains(record.id) &&
            record.status != 'deleted' &&
            record.status != 'pending_delete') {
          records[i] = record.copyWith(
            status: 'deleted',
            pendingRemoteAction: 'trash',
          );
          changed = true;
        }
      }
      if (changed) await _writeAll(records);
    });
  }

  Future<void> restore(int id) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final idx = records.indexWhere((r) => r.id == id);
      if (idx == -1) return;
      records[idx] = records[idx].copyWith(
        status: 'active',
        pendingRemoteAction: 'restore',
      );
      await _writeAll(records);
    });
  }

  Future<void> restoreMany(List<int> ids) async {
    if (ids.isEmpty) return;
    await _serializeMutation(() async {
      final selectedIds = ids.toSet();
      final records = await _readAll();
      var changed = false;
      for (var i = 0; i < records.length; i++) {
        final record = records[i];
        if (selectedIds.contains(record.id) && record.status == 'deleted') {
          records[i] = record.copyWith(
            status: 'active',
            pendingRemoteAction: 'restore',
          );
          changed = true;
        }
      }
      if (changed) await _writeAll(records);
    });
  }

  Future<void> markPendingPermanentDelete(int id) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final idx = records.indexWhere((r) => r.id == id);
      if (idx == -1) return;
      records[idx] = records[idx].copyWith(
        status: 'pending_delete',
        pendingRemoteAction: 'delete',
      );
      await _writeAll(records);
    });
  }

  Future<void> markManyPendingPermanentDelete(List<int> ids) async {
    if (ids.isEmpty) return;
    await _serializeMutation(() async {
      final selectedIds = ids.toSet();
      final records = await _readAll();
      var changed = false;
      for (var i = 0; i < records.length; i++) {
        if (selectedIds.contains(records[i].id)) {
          records[i] = records[i].copyWith(
            status: 'pending_delete',
            pendingRemoteAction: 'delete',
          );
          changed = true;
        }
      }
      if (changed) await _writeAll(records);
    });
  }

  Future<void> clearPendingRemoteAction(int id) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final idx = records.indexWhere((r) => r.id == id);
      if (idx == -1) return;
      records[idx] = records[idx].copyWith(pendingRemoteAction: null);
      await _writeAll(records);
    });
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

  Future<void> deleteByFirestoreDocId({
    required String uid,
    required String docId,
    required String firestoreCollection,
  }) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final updated = records
          .where((record) =>
              record.uid != uid ||
              record.firestoreDocId != docId ||
              record.firestoreCollection != firestoreCollection)
          .toList();
      if (updated.length == records.length) return;
      await _writeAll(updated);
    });
  }

  Future<void> applyRemoteHistoryUpdate({
    required String uid,
    required String docId,
    required Map<String, dynamic> data,
    String firestoreCollection = 'detections',
  }) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      if (_applyRemoteHistoryUpdateToRecords(
        records,
        uid: uid,
        docId: docId,
        data: data,
        firestoreCollection: firestoreCollection,
      )) {
        await _writeAll(records);
      }
    });
  }

  Future<void> applyRemoteHistoryUpdates({
    required String uid,
    required List<RemoteHistoryDocument> documents,
  }) async {
    if (documents.isEmpty) return;

    await _serializeMutation(() async {
      final records = await _readAll();
      var changed = false;
      for (final document in documents) {
        changed = _applyRemoteHistoryUpdateToRecords(
              records,
              uid: uid,
              docId: document.docId,
              data: document.data,
              firestoreCollection: document.firestoreCollection,
            ) ||
            changed;
      }
      if (changed) await _writeAll(records);
    });
  }

  bool _applyRemoteHistoryUpdateToRecords(
    List<OfflineAnalysisRecord> records, {
    required String uid,
    required String docId,
    required Map<String, dynamic> data,
    required String firestoreCollection,
  }) {
    final remoteSyncId =
        data['syncId'] is String ? data['syncId'] as String : null;
    final remoteLocalRecordId = data['localRecordId'];
    final remoteLocalCreatedAtMs = data['localCreatedAtMs'];
    final idx = records.indexWhere(
      (record) =>
          record.uid == uid &&
          ((record.firestoreDocId == docId &&
                  record.firestoreCollection == firestoreCollection) ||
              (remoteSyncId != null && record.syncId == remoteSyncId) ||
              (remoteLocalRecordId is num &&
                  remoteLocalCreatedAtMs is num &&
                  record.id == remoteLocalRecordId.toInt() &&
                  record.createdAtMs == remoteLocalCreatedAtMs.toInt())),
    );
    final diseaseName = _firstString(<Object?>[
      data['diseaseName'],
      data['label'],
      data['className'],
      data['result'],
    ]);
    if (diseaseName == null || diseaseName.isEmpty) return false;

    final confidenceValue = data['confidence'];
    final confidence =
        confidenceValue is num ? confidenceValue.toDouble() : 0.0;
    final secondaryDiseaseName = _firstString(<Object?>[
      data['secondaryDiseaseName'],
      data['secondaryDiagnosis'],
    ]);
    final secondaryConfidenceValue = data['secondaryConfidence'];
    final secondaryConfidence = secondaryConfidenceValue is num
        ? secondaryConfidenceValue.toDouble()
        : secondaryConfidenceValue is String
            ? double.tryParse(secondaryConfidenceValue)
            : null;
    final imageUrl = OfflineAnalysisRecord.sanitizeImageUrl(
      data['imageUrl'] ?? (idx == -1 ? null : records[idx].imageUrl),
    );
    final remoteImageBase64 = data['imageBase64'];
    final imageBase64 =
        remoteImageBase64 is String && remoteImageBase64.isNotEmpty
            ? remoteImageBase64
            : idx == -1
                ? null
                : records[idx].imageBase64;
    final symptoms = _stringList(data['symptoms']);
    final recommendations = _stringList(data['recommendations']);
    final timestamp = data['localDetectedAt'] ??
        data['timestamp'] ??
        data['detectedAt'] ??
        data['createdAt'];
    final createdAtMs = _remoteTimestampMillis(timestamp);
    final isTrashed = data['is_trashed'] == true || data['deletedAt'] != null;

    if (idx == -1) {
      final nextId = records.fold<int>(
            0,
            (maxId, record) => record.id > maxId ? record.id : maxId,
          ) +
          1;
      records.add(OfflineAnalysisRecord(
        id: nextId,
        uid: uid,
        diseaseName: diseaseName,
        confidence: confidence,
        secondaryDiseaseName: secondaryDiseaseName,
        secondaryConfidence: secondaryConfidence,
        localImagePath: null,
        status: isTrashed ? 'deleted' : 'active',
        createdAtMs: createdAtMs,
        syncId: remoteSyncId,
        syncStatus: 'synced',
        firestoreDocId: docId,
        firestoreCollection: firestoreCollection,
        symptoms: symptoms,
        recommendations: recommendations,
        imageUrl: imageUrl,
        imageBase64: imageBase64,
      ));
      return true;
    }

    // A local lifecycle operation wins until its matching remote write has
    // been acknowledged. This prevents Firestore's interim server-timestamp
    // snapshot from undoing an offline or just-submitted trash/restore action.
    if (records[idx].pendingRemoteAction != null) return false;

    final currentLocalImagePath = records[idx].localImagePath;
    final hasLocalImage = _hasLocalImageFile(currentLocalImagePath);
    final hasRemoteImageBase64 =
        remoteImageBase64 is String && remoteImageBase64.isNotEmpty;
    final hasRemoteImageUrl = data['imageUrl'] != null && imageUrl != null;
    final hasRemoteImage = hasRemoteImageBase64 || hasRemoteImageUrl;

    records[idx] = records[idx].copyWith(
      diseaseName: diseaseName,
      confidence: confidenceValue is num ? confidence : records[idx].confidence,
      secondaryDiseaseName:
          secondaryDiseaseName ?? records[idx].secondaryDiseaseName,
      secondaryConfidence:
          secondaryConfidence ?? records[idx].secondaryConfidence,
      createdAtMs: timestamp == null ? records[idx].createdAtMs : createdAtMs,
      status: isTrashed ? 'deleted' : 'active',
      firestoreDocId: docId,
      firestoreCollection: firestoreCollection,
      pendingRemoteAction: null,
      syncStatus: 'synced',
      localImagePath: hasRemoteImage
          ? null
          : hasLocalImage
              ? currentLocalImagePath
              : null,
      clearLocalImagePath: hasRemoteImage || !hasLocalImage,
      symptoms: symptoms.isEmpty ? records[idx].symptoms : symptoms,
      recommendations: recommendations.isEmpty
          ? records[idx].recommendations
          : recommendations,
      imageUrl: imageUrl,
      imageBase64: imageBase64,
    );
    return true;
  }

  bool _hasLocalImageFile(String? path) {
    if (path == null || path.isEmpty) return false;
    try {
      return File(path).existsSync();
    } on FileSystemException {
      return false;
    }
  }

  List<String> _stringList(Object? value) {
    if (value is! List) return const <String>[];
    return value.whereType<String>().toList(growable: false);
  }

  String? _firstString(List<Object?> values) {
    for (final value in values) {
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }

  int _remoteTimestampMillis(Object? value) {
    if (value is Timestamp) return value.toDate().millisecondsSinceEpoch;
    if (value is DateTime) return value.millisecondsSinceEpoch;
    if (value is num) return value.toInt();
    if (value is String) {
      return DateTime.tryParse(value)?.millisecondsSinceEpoch ??
          DateTime.now().millisecondsSinceEpoch;
    }
    return DateTime.now().millisecondsSinceEpoch;
  }

  Future<void> updateSyncStatus({
    required int id,
    required String syncStatus,
    String? firestoreDocId,
    String? firestoreCollection,
    String? imageUrl,
    String? imageBase64,
    bool clearImageUrl = false,
    bool clearImageBase64 = false,
  }) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final idx = records.indexWhere((r) => r.id == id);
      if (idx == -1) return;
      records[idx] = records[idx].copyWith(
        syncStatus: syncStatus,
        firestoreDocId: firestoreDocId,
        firestoreCollection: firestoreCollection,
        imageUrl: imageUrl,
        imageBase64: imageBase64,
        clearImageUrl: clearImageUrl,
        clearImageBase64: clearImageBase64,
        errorMessage: null,
      );
      await _writeAll(records);
    });
  }

  Future<void> reconcileCloudRecords({
    required String uid,
    required Set<String> cloudDocumentKeys,
    required Set<String> cloudSyncIds,
  }) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final retainedRecords = records.where((record) {
        if (record.uid != uid || record.firestoreDocId == null) return true;

        final documentKey =
            '${record.firestoreCollection}/${record.firestoreDocId}';
        final cloudDocumentExists = cloudDocumentKeys.contains(documentKey) ||
            (record.syncId != null && cloudSyncIds.contains(record.syncId));
        return cloudDocumentExists;
      }).toList(growable: false);

      if (retainedRecords.length != records.length) {
        await _writeAll(retainedRecords);
      }
    });
  }

  Future<void> updateImageUrl({
    required int id,
    required String imageUrl,
  }) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final idx = records.indexWhere((record) => record.id == id);
      if (idx == -1) return;
      records[idx] = records[idx].copyWith(imageUrl: imageUrl);
      await _writeAll(records);
    });
  }

  Future<List<OfflineAnalysisRecord>> getAllRecords() async {
    final records = await _readAll();
    records.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    return records;
  }

  Future<void> delete(int id) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      records.removeWhere((r) => r.id == id);
      await _writeAll(records);
    });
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
    await _serializeMutation(() async {
      final records = await _readAll();
      final selectedIds = ids.toSet();
      final updated =
          records.where((r) => !selectedIds.contains(r.id)).toList();
      if (updated.length != records.length) await _writeAll(updated);
    });
  }

  Future<List<OfflineAnalysisRecord>> getRecordsByIds(List<int> ids) async {
    if (ids.isEmpty) return <OfflineAnalysisRecord>[];
    final selectedIds = ids.toSet();
    final records = await _readAll();
    return records.where((record) => selectedIds.contains(record.id)).toList();
  }

  Future<void> deleteTrashForUid(String uid) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final filtered = records
          .where((r) => !(r.uid == uid && r.status == 'deleted'))
          .toList();
      await _writeAll(filtered);
    });
  }

  Future<void> deleteSyncedForUid(String uid) async {
    await _serializeMutation(() async {
      final records = await _readAll();
      final filtered = records
          .where((r) => !(r.uid == uid && r.status == 'synced'))
          .toList();
      await _writeAll(filtered);
    });
  }

  Future<void> clear() async {
    await _serializeMutation(
      () => _writeAll(<OfflineAnalysisRecord>[]),
    );
  }

  Future<File?> getLocalImageFile(String path) async {
    final f = File(path);
    if (await f.exists()) return f;
    return null;
  }
}

List<OfflineAnalysisRecord> _decodeOfflineAnalysisRecords(String content) {
  final trimmed = content.trim();
  if (trimmed.isEmpty) return <OfflineAnalysisRecord>[];

  final List<dynamic> decoded;
  try {
    final value = jsonDecode(trimmed);
    if (value is! List) {
      throw const FormatException('Local detection history is not a list.');
    }
    decoded = value;
  } catch (error, stackTrace) {
    developer.log(
      'Local detection history cache is malformed; keeping it untouched',
      error: error,
      stackTrace: stackTrace,
    );
    return <OfflineAnalysisRecord>[];
  }

  final records = <OfflineAnalysisRecord>[];
  for (final value in decoded) {
    try {
      if (value is! Map<String, dynamic>) {
        throw const FormatException(
          'Local detection history entry is not a map.',
        );
      }
      records.add(OfflineAnalysisRecord.fromJson(value));
    } catch (error, stackTrace) {
      developer.log(
        'Skipping malformed local detection history entry',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
  return records;
}

List<OfflineAnalysisRecord> _decodeOfflineAnalysisPage(
  String content, {
  required String uid,
  required int? limit,
  required int offset,
}) {
  final filtered = _decodeOfflineAnalysisRecords(content)
      .where((record) =>
          record.uid == uid &&
          record.status != 'deleted' &&
          record.status != 'pending_delete')
      .toList()
    ..sort((first, second) {
      final byCreatedAt = second.createdAtMs.compareTo(first.createdAtMs);
      return byCreatedAt != 0 ? byCreatedAt : second.id.compareTo(first.id);
    });
  if (limit != null && limit <= 0) return <OfflineAnalysisRecord>[];
  return filtered
      .skip(math.max(0, offset))
      .take(limit ?? filtered.length)
      .toList(growable: false);
}

String _encodeOfflineAnalysisRecords(List<OfflineAnalysisRecord> records) {
  return jsonEncode(records.map((record) => record.toJson()).toList());
}
