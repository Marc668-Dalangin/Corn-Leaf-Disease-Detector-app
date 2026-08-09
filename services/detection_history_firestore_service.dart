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
    final docRef = await _historyRef(uid).add({
      'uid': uid,
      'diseaseName': record.diseaseName,
      'confidence': record.confidence,
      'localImagePath': record.localImagePath,
      'detectedAt': FieldValue.serverTimestamp(),
      'localDetectedAt': Timestamp.fromDate(localDetectedAt),
      if (record.status == 'deleted') 'deletedAt': FieldValue.serverTimestamp(),
    });

    return docRef.id;
  }

  Future<void> markRecordDeleted({
    required String uid,
    required String docId,
  }) async {
    await _historyRef(uid).doc(docId).update({
      'deletedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> restoreRecord({
    required String uid,
    required String docId,
  }) async {
    await _historyRef(uid)
        .doc(docId)
        .update({'deletedAt': FieldValue.delete()});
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
    return _historyRef(uid)
        .orderBy('localDetectedAt', descending: true)
        .snapshots();
  }
}
