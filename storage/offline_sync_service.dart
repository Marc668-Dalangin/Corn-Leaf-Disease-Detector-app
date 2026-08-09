import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../services/detection_history_firestore_service.dart';
import 'offline_analysis_storage.dart';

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
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _historySubscription?.cancel();
    _historySubscription = DetectionHistoryFirestoreService.instance
        .watchHistory(uid: user.uid)
        .listen((snapshot) async {
      for (final change in snapshot.docChanges) {
        final doc = change.doc;
        final data = doc.data();
        if (data == null) {
          await OfflineAnalysisStorage.instance.deleteByFirestoreDocId(doc.id);
          continue;
        }

        await OfflineAnalysisStorage.instance.applyRemoteHistoryUpdate(
          uid: user.uid,
          docId: doc.id,
          data: data,
        );
      }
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

    final user = FirebaseAuth.instance.currentUser;

    for (final id in ids) {
      final record = await OfflineAnalysisStorage.instance.getById(id);
      if (record == null) continue;

      await OfflineAnalysisStorage.instance.moveToTrash(id);

      if (user != null &&
          record.syncStatus == 'synced' &&
          record.firestoreDocId != null) {
        try {
          await DetectionHistoryFirestoreService.instance.markRecordDeleted(
            uid: user.uid,
            docId: record.firestoreDocId!,
          );
          await OfflineAnalysisStorage.instance.clearPendingRemoteAction(id);
        } catch (_) {
          // The queued local action will retry when connectivity is restored.
        }
      }
    }
  }

  Future<void> restoreRecords(List<int> ids) async {
    if (ids.isEmpty) return;

    final user = FirebaseAuth.instance.currentUser;

    for (final id in ids) {
      final record = await OfflineAnalysisStorage.instance.getById(id);
      if (record == null) continue;

      await OfflineAnalysisStorage.instance.restore(id);

      if (user != null &&
          record.syncStatus == 'synced' &&
          record.firestoreDocId != null) {
        try {
          await DetectionHistoryFirestoreService.instance.restoreRecord(
            uid: user.uid,
            docId: record.firestoreDocId!,
          );
          await OfflineAnalysisStorage.instance.clearPendingRemoteAction(id);
        } catch (_) {
          // The queued local action will retry when connectivity is restored.
        }
      }
    }
  }

  Future<void> deleteRecordsPermanently(List<int> ids) async {
    if (ids.isEmpty) return;

    final user = FirebaseAuth.instance.currentUser;

    for (final id in ids) {
      final record = await OfflineAnalysisStorage.instance.getById(id);
      if (record == null) continue;

      if (user != null &&
          record.syncStatus == 'synced' &&
          record.firestoreDocId != null) {
        try {
          await DetectionHistoryFirestoreService.instance.deleteRecord(
            uid: user.uid,
            docId: record.firestoreDocId!,
          );
          await OfflineAnalysisStorage.instance.delete(id);
        } catch (_) {
          await OfflineAnalysisStorage.instance.markPendingPermanentDelete(id);
          continue;
        }
      } else if (record.firestoreDocId == null) {
        await OfflineAnalysisStorage.instance.delete(id);
      } else {
        await OfflineAnalysisStorage.instance.markPendingPermanentDelete(id);
      }
    }
  }
}
