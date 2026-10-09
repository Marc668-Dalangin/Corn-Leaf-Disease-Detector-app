import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:path/path.dart' as p;

import '../services/detection_history_firestore_service.dart';
import 'offline_analysis_storage.dart';
import 'offline_analysis_storage_model.dart';
import '../utils/offline_storage_paths.dart';

class OfflineSyncService {
  OfflineSyncService._();

  static final OfflineSyncService instance = OfflineSyncService._();

  bool _isSyncing = false;
  bool _hasStarted = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _historySubscription;

  Future<void> syncPending() async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        return;
      }

      final connectivityResult = await Connectivity().checkConnectivity();
      final isOnline = connectivityResult.any(
        (result) =>
            result == ConnectivityResult.wifi ||
            result == ConnectivityResult.mobile ||
            result == ConnectivityResult.ethernet,
      );
      if (!isOnline) {
        return;
      }

      final pendingRecords = await OfflineAnalysisStorage.instance.getPending();
      for (final record in pendingRecords) {
        if (record.syncStatus == 'synced') {
          continue;
        }

        if (record.syncStatus == 'uploading') {
          continue;
        }

        await OfflineAnalysisStorage.instance.updateSyncStatus(
          id: record.id,
          syncStatus: 'uploading',
        );

        try {
          final docId =
              await DetectionHistoryFirestoreService.instance.saveRecord(
            uid: user.uid,
            record: record,
          );
          await OfflineAnalysisStorage.instance.updateSyncStatus(
            id: record.id,
            syncStatus: 'synced',
            firestoreDocId: docId,
          );
          if (record.pendingRemoteAction == 'trash') {
            await OfflineAnalysisStorage.instance
                .clearPendingRemoteAction(record.id);
          }
        } catch (_) {
          await OfflineAnalysisStorage.instance.updateSyncStatus(
            id: record.id,
            syncStatus: 'pending',
          );
        }
      }

      final queuedRecords =
          await OfflineAnalysisStorage.instance.getAllRecords();
      for (final record
          in queuedRecords.where((item) => item.pendingRemoteAction != null)) {
        if (record.pendingRemoteAction == 'trash') {
          if (record.firestoreDocId == null) {
            await OfflineAnalysisStorage.instance
                .clearPendingRemoteAction(record.id);
            continue;
          }

          try {
            await DetectionHistoryFirestoreService.instance.markRecordDeleted(
              uid: user.uid,
              docId: record.firestoreDocId!,
            );
            await OfflineAnalysisStorage.instance
                .clearPendingRemoteAction(record.id);
          } catch (_) {
            // Keep the queued operation until connectivity is restored.
          }
        } else if (record.pendingRemoteAction == 'restore') {
          var restored = false;
          if (record.firestoreDocId != null) {
            try {
              await DetectionHistoryFirestoreService.instance.restoreRecord(
                uid: user.uid,
                docId: record.firestoreDocId!,
              );
              restored = true;
            } catch (_) {
              // Keep the queued operation until connectivity is restored.
            }
          } else {
            restored = true;
          }
          if (restored) {
            await OfflineAnalysisStorage.instance
                .clearPendingRemoteAction(record.id);
          }
        } else if (record.pendingRemoteAction == 'delete') {
          var permanentlyDeleted = false;
          if (record.firestoreDocId != null) {
            try {
              await DetectionHistoryFirestoreService.instance.deleteRecord(
                uid: user.uid,
                docId: record.firestoreDocId!,
              );
              permanentlyDeleted = true;
            } catch (_) {
              // Keep the queued operation until connectivity is restored.
            }
          } else {
            permanentlyDeleted = true;
          }
          if (permanentlyDeleted) {
            await OfflineAnalysisStorage.instance.delete(record.id);
          }
        }
      }
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> startAutoSync() async {
    if (_hasStarted) return;
    _hasStarted = true;

    FirebaseAuth.instance.authStateChanges().listen((_) {
      unawaited(_listenToRemoteHistoryChanges());
    });
    await _listenToRemoteHistoryChanges();
    unawaited(_runBackgroundSync());
  }

  Future<void> _listenToRemoteHistoryChanges() async {
    await _historySubscription?.cancel();
    _historySubscription = null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    var updateQueue = Future<void>.value();
    _historySubscription = DetectionHistoryFirestoreService.instance
        .watchHistory(uid: user.uid)
        .listen((snapshot) {
      updateQueue = updateQueue.then((_) async {
        for (final change in snapshot.docChanges) {
          final doc = change.doc;
          final data = doc.data();
          if (data == null) {
            if (change.type == DocumentChangeType.removed &&
                !doc.metadata.isFromCache) {
              await OfflineAnalysisStorage.instance
                  .deleteByFirestoreDocId(doc.id);
            }
            continue;
          }
          await OfflineAnalysisStorage.instance.applyRemoteHistoryUpdate(
            uid: user.uid,
            docId: doc.id,
            data: data,
          );
        }
      }).catchError((Object error, StackTrace stackTrace) {
        developer.log(
          'Failed to apply Firestore detection history updates',
          error: error,
          stackTrace: stackTrace,
        );
      });
    }, onError: (Object error, StackTrace stackTrace) {
      developer.log(
        'Failed to receive Firestore detection history updates',
        error: error,
        stackTrace: stackTrace,
      );
    });
  }

  Future<void> _runBackgroundSync() async {
    while (true) {
      try {
        await syncPending();
      } catch (_) {
        // Keep background sync resilient and silent.
      }

      await Future<void>.delayed(const Duration(seconds: 10));
    }
  }

  Future<void> moveRecordsToTrash(List<int> ids) async {
    if (ids.isEmpty) return;

    await OfflineAnalysisStorage.instance.moveManyToTrash(ids);
    _scheduleSync();
  }

  Future<void> restoreRecords(List<int> ids) async {
    if (ids.isEmpty) return;

    await OfflineAnalysisStorage.instance.restoreMany(ids);
    _scheduleSync();
  }

  void _scheduleSync() {
    unawaited(syncPending().catchError((Object error, StackTrace stackTrace) {
      developer.log(
        'Failed to sync result lifecycle updates',
        error: error,
        stackTrace: stackTrace,
      );
    }));
  }

  Future<void> deleteRecordsPermanently(List<int> ids) async {
    if (ids.isEmpty) return;

    final user = FirebaseAuth.instance.currentUser;
    final records = await OfflineAnalysisStorage.instance.getRecordsByIds(ids);
    final locallyDeletableIds = <int>[];
    final pendingDeleteIds = <int>[];

    final remoteRecords = records
        .where((record) =>
            user != null &&
            record.syncStatus == 'synced' &&
            record.firestoreDocId != null)
        .toList(growable: false);
    final completedIds = await Future.wait(remoteRecords.map((record) async {
      try {
        await DetectionHistoryFirestoreService.instance.deleteRecord(
          uid: user!.uid,
          docId: record.firestoreDocId!,
        );
        return record.id;
      } catch (_) {
        return null;
      }
    }));
    final remotelyDeletedIds = completedIds.whereType<int>().toSet();

    for (final record in records) {
      if (record.firestoreDocId == null ||
          remotelyDeletedIds.contains(record.id)) {
        locallyDeletableIds.add(record.id);
      } else {
        pendingDeleteIds.add(record.id);
      }
    }

    await _deleteStoredImages(records);
    await OfflineAnalysisStorage.instance
        .markManyPendingPermanentDelete(pendingDeleteIds);
    await OfflineAnalysisStorage.instance.deleteMany(locallyDeletableIds);
  }

  Future<void> _deleteStoredImages(
    List<OfflineAnalysisRecord> records,
  ) async {
    final failures = <String>[];
    for (final record in records) {
      try {
        final imagesDir =
            await OfflineStoragePaths.getImagesDir(uid: record.uid);
        final imagePath = p.normalize(p.absolute(record.localImagePath));
        if (!p.isWithin(p.normalize(p.absolute(imagesDir.path)), imagePath)) {
          continue;
        }
        final file = File(imagePath);
        if (await file.exists()) await file.delete();
      } catch (error) {
        failures.add('${record.localImagePath}: $error');
      }
    }
    if (failures.isNotEmpty) {
      throw FileSystemException(
        'Could not remove stored result images: ${failures.join('; ')}',
      );
    }
  }
}
