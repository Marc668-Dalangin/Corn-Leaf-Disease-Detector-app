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
      'detectedAt': FieldValue.serverTimestamp(),
      'localDetectedAt': Timestamp.fromDate(localDetectedAt),
    });

    return docRef.id;
  }

  Future<void> deleteRecord({
    required String uid,
    required String docId,
  }) async {
    await _historyRef(uid).doc(docId).delete();
  }
}
