import 'package:cloud_firestore/cloud_firestore.dart';

import '../storage/offline_analysis_storage_model.dart';

class DetectionHistoryFirestoreService {
  DetectionHistoryFirestoreService._();

  static final DetectionHistoryFirestoreService instance =
      DetectionHistoryFirestoreService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _historyRef(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('detection_history');
  }

  Future<String> saveRecord({
    required String uid,
    required OfflineAnalysisRecord record,
  }) async {
    final localDetectedAt =
        DateTime.fromMillisecondsSinceEpoch(record.createdAtMs);
    final stableId = record.syncId ?? 'legacy_${record.createdAtMs}_${record.id}';
    final docRef = _historyRef(uid).doc(stableId);
    await docRef.set({
      'uid': uid,
      'diseaseName': record.diseaseName,
      'confidence': record.confidence,
      'secondary_label': record.secondaryLabel,
      'secondary_confidence': record.secondaryConfidence,
      'localImagePath': record.localImagePath,
      'syncId': record.syncId,
      'localRecordId': record.id,
      'localCreatedAtMs': record.createdAtMs,
      'detectedAt': FieldValue.serverTimestamp(),
      'localDetectedAt': Timestamp.fromDate(localDetectedAt),
      'is_trashed': record.status == 'deleted',
      if (record.status == 'deleted') 'deletedAt': FieldValue.serverTimestamp(),
    });

    return docRef.id;
  }

  Future<void> markRecordDeleted({
    required String uid,
    required String docId,
  }) async {
    await _historyRef(uid).doc(docId).update({
      'is_trashed': true,
      'deletedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> restoreRecord({
    required String uid,
    required String docId,
  }) async {
    await _historyRef(uid).doc(docId).update({
      'is_trashed': false,
      'deletedAt': FieldValue.delete(),
    });
  }

  Future<void> deleteRecord({
    required String uid,
    required String docId,
  }) async {
    await _historyRef(uid).doc(docId).delete();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchHistory({
    required String uid,
  }) {
    // Avoid orderBy here: Firestore excludes documents without the ordered
    // field, which would hide older history records that predate this field.
    return _historyRef(uid).snapshots(includeMetadataChanges: true);
  }
}
