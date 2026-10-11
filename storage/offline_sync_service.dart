import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import 'package:path/path.dart' as p;

import '../services/detection_history_firestore_service.dart';
import '../services/detection_image_upload_service.dart';
import 'offline_analysis_storage.dart';
import 'offline_analysis_storage_model.dart';
import '../utils/offline_storage_paths.dart';

class SyncReport {
  const SyncReport({
    required this.internetAvailable,
    this.syncedRecordIds = const <int>{},
    this.failedRecordIds = const <int>{},
  });

  final bool internetAvailable;
  final Set<int> syncedRecordIds;
  final Set<int> failedRecordIds;
}

class OfflineSyncService {
  OfflineSyncService._();

  static final OfflineSyncService instance = OfflineSyncService._();

  Future<SyncReport>? _pendingSyncFuture;
  bool _isHistorySyncing = false;
  bool _hasStarted = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _historySubscription;

  Future<SyncReport> syncPending() => syncPendingRecords();

  Future<SyncReport> syncPendingRecords() {
    final activeSync = _pendingSyncFuture;
    if (activeSync != null) {
      return activeSync.then((_) => syncPendingRecords());
    }

    final syncFuture = _syncPendingRecords();
    late final Future<SyncReport> trackedSync;
    trackedSync = syncFuture.whenComplete(() {
      if (identical(_pendingSyncFuture, trackedSync)) {
        _pendingSyncFuture = null;
      }
    });
    _pendingSyncFuture = trackedSync;
    return trackedSync;
  }

  Future<bool> hasInternetAccess() async {
    try {
      return await InternetConnection().hasInternetAccess;
    } catch (error, stackTrace) {
      developer.log(
        'Could not verify internet access',
        error: error,
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  Future<SyncReport> _syncPendingRecords() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        return const SyncReport(internetAvailable: false);
      }

      final connectivityResult = await Connectivity().checkConnectivity();
      if (!_hasNetworkConnection(connectivityResult) ||
          !await hasInternetAccess()) {
        return const SyncReport(internetAvailable: false);
      }

      final pendingRecords =
          await OfflineAnalysisStorage.instance.getPending(uid: user.uid);
      final syncedRecordIds = <int>{};
      final failedRecordIds = <int>{};
      for (final record in pendingRecords) {
        if (record.syncStatus == 'synced') {
          continue;
        }

        await OfflineAnalysisStorage.instance.updateSyncStatus(
          id: record.id,
          syncStatus: 'uploading',
        );

        var storageUploadFailed = false;
        try {
          String? imageUrl = record.imageUrl;
          if (imageUrl == null) {
            try {
              imageUrl = await DetectionImageUploadService.instance.uploadImage(
                imageFile: File(record.localImagePath),
                uid: user.uid,
                timestamp: record.createdAtMs,
              );
            } on FirebaseException catch (error, stackTrace) {
              storageUploadFailed = true;
              print('Storage upload skipped: $error');
              developer.log(
                'Detection image upload failed; saving detection without image URL',
                error: error,
                stackTrace: stackTrace,
              );
            } catch (error, stackTrace) {
              storageUploadFailed = true;
              print('Storage upload skipped: $error');
              developer.log(
                'Detection image is unavailable; saving detection without image URL',
                error: error,
                stackTrace: stackTrace,
              );
            }
          }

          if (imageUrl != null && record.imageUrl == null) {
            await OfflineAnalysisStorage.instance.updateImageUrl(
              id: record.id,
              imageUrl: imageUrl,
            );
          }
          final docId =
              await DetectionHistoryFirestoreService.instance.saveRecord(
            uid: user.uid,
            record: record.copyWith(imageUrl: imageUrl),
          );
          await OfflineAnalysisStorage.instance.updateSyncStatus(
            id: record.id,
            syncStatus: storageUploadFailed ? 'pending' : 'synced',
            firestoreDocId: docId,
            firestoreCollection: 'detections',
          );
          if (storageUploadFailed) {
            failedRecordIds.add(record.id);
          } else {
            syncedRecordIds.add(record.id);
          }
          if (record.pendingRemoteAction == 'trash') {
            await OfflineAnalysisStorage.instance
                .clearPendingRemoteAction(record.id);
          }
        } catch (error, stackTrace) {
          print('Cloud Sync Error: $error');
          developer.log(
            'Failed to upload detection image or save detection record',
            error: error,
            stackTrace: stackTrace,
          );
          await OfflineAnalysisStorage.instance.updateSyncStatus(
            id: record.id,
            syncStatus: 'pending',
          );
          failedRecordIds.add(record.id);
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
              collection: record.firestoreCollection,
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
                collection: record.firestoreCollection,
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
                collection: record.firestoreCollection,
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
      return SyncReport(
        internetAvailable: true,
        syncedRecordIds: syncedRecordIds,
        failedRecordIds: failedRecordIds,
      );
    } catch (error, stackTrace) {
      developer.log(
        'Failed to process pending detection sync',
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  bool _hasNetworkConnection(Iterable<ConnectivityResult> results) {
    return results.any(
      (result) =>
          result == ConnectivityResult.wifi ||
          result == ConnectivityResult.mobile ||
          result == ConnectivityResult.ethernet,
    );
  }

  Future<void> startAutoSync() async {
    if (_hasStarted) return;
    _hasStarted = true;

    FirebaseAuth.instance.authStateChanges().listen((user) {
      unawaited(_listenToRemoteHistoryChanges());
      if (user != null) {
        unawaited(_syncWithLogging());
        unawaited(_syncHistoryWithLogging());
      }
    });
    Connectivity().onConnectivityChanged.listen(
      (results) {
        if (_hasNetworkConnection(results) &&
            FirebaseAuth.instance.currentUser != null) {
          unawaited(_syncWithLogging());
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        developer.log(
          'Failed to monitor network connectivity',
          error: error,
          stackTrace: stackTrace,
        );
      },
    );
    await _listenToRemoteHistoryChanges();
    if (FirebaseAuth.instance.currentUser != null) {
      unawaited(_syncWithLogging());
      unawaited(_syncHistoryWithLogging());
    }
    unawaited(_runBackgroundSync());
  }

  Future<void> _syncWithLogging() async {
    try {
      await syncPendingRecords();
    } catch (error, stackTrace) {
      developer.log(
        'Automatic detection sync failed',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _syncHistoryWithLogging() async {
    try {
      await syncUserHistory();
    } catch (error, stackTrace) {
      developer.log(
        'Automatic history recovery failed',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> syncUserHistory() async {
    if (_isHistorySyncing) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _isHistorySyncing = true;
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      if (!_hasNetworkConnection(connectivityResult) ||
          !await hasInternetAccess()) {
        return;
      }

      for (final collection in <String>['detections', 'detection_history']) {
        final snapshot =
            await DetectionHistoryFirestoreService.instance.fetchHistory(
          uid: user.uid,
          includeLegacy: collection == 'detection_history',
        );
        for (final document in snapshot.docs) {
          await OfflineAnalysisStorage.instance.applyRemoteHistoryUpdate(
            uid: user.uid,
            docId: document.id,
            data: document.data(),
            firestoreCollection: collection,
          );
        }
      }
    } catch (error, stackTrace) {
      developer.log(
        'Failed to synchronize detection history',
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    } finally {
      _isHistorySyncing = false;
    }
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
            firestoreCollection: 'detections',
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
        await syncPendingRecords();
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
    unawaited(
      syncPending()
          .then<void>((_) {})
          .catchError((Object error, StackTrace stackTrace) {
        developer.log(
          'Failed to sync result lifecycle updates',
          error: error,
          stackTrace: stackTrace,
        );
      }),
    );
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
          collection: record.firestoreCollection,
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
