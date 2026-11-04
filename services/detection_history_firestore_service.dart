import 'package:cloud_firestore/cloud_firestore.dart';

import 'detection_image_upload_service.dart';
import 'guest_session_service.dart';
import '../storage/offline_analysis_storage.dart';
import '../storage/offline_analysis_storage_model.dart';

class DetectionHistoryFirestoreService {
  DetectionHistoryFirestoreService._();

  static final DetectionHistoryFirestoreService instance =
      DetectionHistoryFirestoreService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _historyRef(String uid) {
    return _firestore.collection('users').doc(uid).collection('detections');
  }

  CollectionReference<Map<String, dynamic>> _legacyHistoryRef(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('detection_history');
  }

  Future<QuerySnapshot<Map<String, dynamic>>> fetchHistory({
    required String uid,
    bool includeLegacy = false,
    Source source = Source.serverAndCache,
    int limit = OfflineAnalysisStorage.historyPageSize,
    DocumentSnapshot<Map<String, dynamic>>? startAfterDocument,
  }) {
    Query<Map<String, dynamic>> query =
        (includeLegacy ? _legacyHistoryRef(uid) : _historyRef(uid))
            .limit(limit);
    if (startAfterDocument != null) {
      query = query.startAfterDocument(startAfterDocument);
    }
    return query.get(GetOptions(source: source));
  }

  Future<QuerySnapshot<Map<String, dynamic>>> fetchRecentHistory({
    required String uid,
    int limit = OfflineAnalysisStorage.historyPageSize,
    Source source = Source.serverAndCache,
  }) {
    return _historyRef(uid)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get(GetOptions(source: source));
  }

  Future<String> saveRecord({
    required String uid,
    required OfflineAnalysisRecord record,
    required String imageUrl,
  }) async {
    if (GuestSessionService.instance.isGuest) {
      throw StateError('Guest results cannot be saved.');
    }

    if (!DetectionImageUploadService.isValidHttpsDownloadUrl(imageUrl)) {
      throw ArgumentError.value(
          imageUrl, 'imageUrl', 'Must be a valid HTTPS URL.');
    }

    final localDetectedAt =
        DateTime.fromMillisecondsSinceEpoch(record.createdAtMs);
    final stableId =
        record.syncId ?? 'legacy_${record.createdAtMs}_${record.id}';
    final docRef = _historyRef(uid).doc(stableId);
    final data = <String, dynamic>{
      'uid': uid,
      'userId': uid,
      'firestoreCollection': 'detections',
      'diseaseName': record.diseaseName,
      'confidence': record.confidence,
      if (record.secondaryDiseaseName != null)
        'secondaryDiseaseName': record.secondaryDiseaseName,
      if (record.secondaryConfidence != null)
        'secondaryConfidence': record.secondaryConfidence,
      'timestamp': Timestamp.fromDate(localDetectedAt),
      'symptoms': record.symptoms,
      'recommendations': record.recommendations,
      'imageUrl': imageUrl,
      'syncId': record.syncId,
      'localRecordId': record.id,
      'localCreatedAtMs': record.createdAtMs,
      'detectedAt': FieldValue.serverTimestamp(),
      'localDetectedAt': Timestamp.fromDate(localDetectedAt),
      'is_trashed': record.status == 'deleted',
      if (record.status == 'deleted') 'deletedAt': FieldValue.serverTimestamp(),
    };
    await docRef.set(data, SetOptions(merge: true));
    print('SAVED TO FIRESTORE WITH URL: ${data["imageUrl"]}');

    return docRef.id;
  }

  Future<void> markRecordDeleted({
    required String uid,
    required String docId,
    String collection = 'detections',
  }) async {
    if (GuestSessionService.instance.isGuest) return;

    await _refFor(uid, collection).doc(docId).update({
      'is_trashed': true,
      'deletedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> restoreRecord({
    required String uid,
    required String docId,
    String collection = 'detections',
  }) async {
    if (GuestSessionService.instance.isGuest) return;

    await _refFor(uid, collection).doc(docId).update({
      'is_trashed': false,
      'deletedAt': FieldValue.delete(),
    });
  }

  Future<void> deleteRecord({
    required String uid,
    required String docId,
    String collection = 'detections',
  }) async {
    if (GuestSessionService.instance.isGuest) return;

    await _refFor(uid, collection).doc(docId).delete();
  }

  CollectionReference<Map<String, dynamic>> _refFor(
    String uid,
    String collection,
  ) {
    return collection == 'detection_history'
        ? _legacyHistoryRef(uid)
        : _historyRef(uid);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchHistory({
    required String uid,
  }) {
    // Avoid orderBy here: Firestore excludes documents without the ordered
    // field, which would hide older history records that predate this field.
    return _historyRef(uid).snapshots(includeMetadataChanges: true);
  }
}
