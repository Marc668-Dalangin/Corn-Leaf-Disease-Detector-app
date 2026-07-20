import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../services/detection_history_firestore_service.dart';
import 'offline_analysis_storage.dart';

class OfflineSyncService {
  OfflineSyncService._();

  static final OfflineSyncService instance = OfflineSyncService._();

  bool _isSyncing = false;
  bool _hasStarted = false;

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
        } catch (_) {
          await OfflineAnalysisStorage.instance.updateSyncStatus(
            id: record.id,
            syncStatus: 'pending',
          );
        }
      }
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> startAutoSync() async {
    if (_hasStarted) return;
    _hasStarted = true;

    unawaited(_runBackgroundSync());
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
    if (user == null) return;

    for (final id in ids) {
      final record = await OfflineAnalysisStorage.instance.getById(id);
      if (record == null) continue;

      if (record.syncStatus == 'synced' && record.firestoreDocId != null) {
        try {
          await DetectionHistoryFirestoreService.instance.deleteRecord(
            uid: user.uid,
            docId: record.firestoreDocId!,
          );
        } catch (_) {
          // Keep local deletion behavior intact even if Firestore cleanup fails.
        }
      }

      await OfflineAnalysisStorage.instance.moveToTrash(id);
    }
  }

  Future<void> deleteRecordsPermanently(List<int> ids) async {
    if (ids.isEmpty) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    for (final id in ids) {
      final record = await OfflineAnalysisStorage.instance.getById(id);
      if (record == null) continue;

      if (record.syncStatus == 'synced' && record.firestoreDocId != null) {
        try {
          await DetectionHistoryFirestoreService.instance.deleteRecord(
            uid: user.uid,
            docId: record.firestoreDocId!,
          );
        } catch (_) {
          // Keep local delete behavior intact even if Firestore cleanup fails.
        }
      }

      await OfflineAnalysisStorage.instance.delete(id);
    }
  }
}
