import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import 'package:path/path.dart' as p;

import '../services/detection_history_firestore_service.dart';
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
      return activeSync;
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
    var processStep = 0;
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

      processStep = 1;
      final pendingRecords =
          (await OfflineAnalysisStorage.instance.getPending(uid: user.uid))
              .where((record) => record.syncStatus == 'pending')
              .toList(growable: false);
      final syncedRecordIds = <int>{};
      final failedRecordIds = <int>{};
      for (final record in pendingRecords) {
        if (record.syncStatus == 'synced') {
          continue;
        }

        print('[SYNC START] Syncing record: ${record.syncId}');
        var step = 1;
        try {
          final syncId =
              record.syncId ?? 'legacy_${record.createdAtMs}_${record.id}';
          final localImagePath = record.localImagePath;
          if (localImagePath == null ||
              localImagePath.isEmpty ||
              !File(localImagePath).existsSync()) {
            throw FileSystemException(
              'Local image does not exist: ${localImagePath ?? ''}',
              localImagePath,
            );
          }
          final localImageFile = File(localImagePath);
          print('[SYNC] Starting upload for image: $localImagePath');
          await OfflineAnalysisStorage.instance.updateSyncStatus(
            id: record.id,
            syncStatus: 'uploading',
          );
          step = 2;
          final List<int> imageBytes = await localImageFile.readAsBytes();
          final String base64Image = base64Encode(imageBytes);

          step = 3;
          final detectedAt = DateTime.fromMillisecondsSinceEpoch(
            record.createdAtMs,
          );
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .collection('detections')
              .doc(syncId)
              .set(
            <String, dynamic>{
              'uid': user.uid,
              'userId': user.uid,
              'firestoreCollection': 'detections',
              'diseaseName': record.diseaseName,
              'confidence': record.confidence,
              'timestamp': FieldValue.serverTimestamp(),
              'localDetectedAt': Timestamp.fromDate(detectedAt),
              'detectedAt': FieldValue.serverTimestamp(),
              'symptoms': record.symptoms,
              'recommendations': record.recommendations,
              'secondary_label': record.secondaryLabel,
              'secondary_confidence': record.secondaryConfidence,
              'syncId': record.syncId,
              'localRecordId': record.id,
              'localCreatedAtMs': record.createdAtMs,
              'imageBase64': base64Image,
              'syncStatus': 'synced',
              'is_trashed': record.status == 'deleted',
              if (record.status == 'deleted')
                'deletedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
          print(
            '[SPARK SYNC SUCCESS] Image Base64 saved to Firestore for syncId: ${record.syncId}',
          );

          step = 4;
          await OfflineAnalysisStorage.instance.updateSyncStatus(
            id: record.id,
            syncStatus: 'synced',
            firestoreDocId: syncId,
            firestoreCollection: 'detections',
            clearImageUrl: true,
            imageBase64: base64Image,
          );
          print('[SYNC SUCCESS] Record updated to synced!');
          print('[SYNC COMPLETE] Local JSON updated to synced');
          syncedRecordIds.add(record.id);
          if (record.pendingRemoteAction == 'trash') {
            await OfflineAnalysisStorage.instance
                .clearPendingRemoteAction(record.id);
          }
        } on FirebaseException catch (error, stackTrace) {
          print('[SYNC ERROR] Failed at step $step: $error');
          print('SYNC FAILED AT STEP $step: $error');
          developer.log(
            'Detection sync failed at step $step',
            error: error,
            stackTrace: stackTrace,
          );
          failedRecordIds.add(record.id);
          await _restorePendingStatus(record.id);
        } catch (error, stackTrace) {
          print('[SYNC ERROR] Failed at step $step: $error');
          print('SYNC FAILED AT STEP $step: $error');
          developer.log(
            'Detection sync failed at step $step',
            error: error,
            stackTrace: stackTrace,
          );
          failedRecordIds.add(record.id);
          await _restorePendingStatus(record.id);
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
      print('[SYNC ERROR] Failed at step $processStep: $error');
      developer.log(
        'Failed to process pending detection sync',
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    } finally {
      OfflineAnalysisStorage.instance.notifyChanged();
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

  Future<void> _restorePendingStatus(int id) async {
    try {
      await OfflineAnalysisStorage.instance.updateSyncStatus(
        id: id,
        syncStatus: 'pending',
      );
    } catch (error, stackTrace) {
      print('SYNC FAILED AT STEP 5: $error');
      developer.log(
        'Could not restore pending local sync status',
        error: error,
        stackTrace: stackTrace,
      );
    }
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
    var wasOnline = false;
    try {
      wasOnline = _hasNetworkConnection(
        await Connectivity().checkConnectivity(),
      );
    } catch (error, stackTrace) {
      developer.log(
        'Could not read initial connectivity state',
        error: error,
        stackTrace: stackTrace,
      );
    }
    Connectivity().onConnectivityChanged.listen(
      (results) {
        final isOnline = _hasNetworkConnection(results);
        final transitionedOnline = isOnline && !wasOnline;
        wasOnline = isOnline;
        if (transitionedOnline && FirebaseAuth.instance.currentUser != null) {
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
    InternetConnection().onStatusChange.listen(
      (status) {
        if (status == InternetStatus.connected &&
            FirebaseAuth.instance.currentUser != null) {
          unawaited(_syncWithLogging());
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        developer.log(
          'Failed to monitor internet status',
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

      final cloudDocumentKeys = <String>{};
      final cloudSyncIds = <String>{};
      for (final collection in <String>['detections', 'detection_history']) {
        final snapshot =
            await DetectionHistoryFirestoreService.instance.fetchHistory(
          uid: user.uid,
          includeLegacy: collection == 'detection_history',
        );
        for (final document in snapshot.docs) {
          final documentData = document.data();
          cloudDocumentKeys.add('$collection/${document.id}');
          final remoteSyncId = documentData['syncId'];
          if (remoteSyncId is String && remoteSyncId.isNotEmpty) {
            cloudSyncIds.add(remoteSyncId);
          }
          await OfflineAnalysisStorage.instance.applyRemoteHistoryUpdate(
            uid: user.uid,
            docId: document.id,
            data: documentData,
            firestoreCollection: collection,
          );
        }
      }
      await OfflineAnalysisStorage.instance.reconcileCloudRecords(
        uid: user.uid,
        cloudDocumentKeys: cloudDocumentKeys,
        cloudSyncIds: cloudSyncIds,
      );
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

  Future<void> fetchUserHistoryFromCloud() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      if (!_hasNetworkConnection(connectivityResult) ||
          !await hasInternetAccess()) {
        return;
      }

      final snapshot = await DetectionHistoryFirestoreService.instance
          .fetchHistory(uid: user.uid);
      for (final document in snapshot.docs) {
        final documentData = document.data();
        final imageUrl = OfflineAnalysisRecord.sanitizeImageUrl(
          documentData['imageUrl'],
        );
        await OfflineAnalysisStorage.instance.applyRemoteHistoryUpdate(
          uid: user.uid,
          docId: document.id,
          data: <String, dynamic>{...documentData, 'imageUrl': imageUrl},
        );
      }
    } catch (error, stackTrace) {
      developer.log(
        'Failed to fetch user history from cloud',
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      OfflineAnalysisStorage.instance.notifyChanged();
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
      final localImagePath = record.localImagePath;
      if (localImagePath == null || localImagePath.isEmpty) continue;
      try {
        final imagesDir =
            await OfflineStoragePaths.getImagesDir(uid: record.uid);
        final imagePath = p.normalize(p.absolute(localImagePath));
        if (!p.isWithin(p.normalize(p.absolute(imagesDir.path)), imagePath)) {
          continue;
        }
        final file = File(imagePath);
        if (await file.exists()) await file.delete();
      } catch (error) {
        failures.add('$localImagePath: $error');
      }
    }
    if (failures.isNotEmpty) {
      throw FileSystemException(
        'Could not remove stored result images: ${failures.join('; ')}',
      );
    }
  }
}
