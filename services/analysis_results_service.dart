import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as p;

class AnalysisResultItem {
  AnalysisResultItem({
    required this.id,
    required this.uid,
    required this.diseaseName,
    required this.confidence,
    required this.imageUrl,
    required this.storagePath,
    required this.createdAtMs,
  });

  final String id;
  final String uid;
  final String diseaseName;
  final double confidence;
  final String imageUrl;
  final String storagePath;
  final int createdAtMs;

  factory AnalysisResultItem.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return AnalysisResultItem(
      id: doc.id,
      uid: (data['uid'] as String?) ?? '',
      diseaseName: (data['diseaseName'] as String?) ?? 'Unknown',
      confidence: ((data['confidence'] as num?) ?? 0).toDouble(),
      imageUrl: (data['imageUrl'] as String?) ?? '',
      storagePath: (data['storagePath'] as String?) ?? '',
      createdAtMs: (data['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class AnalysisResultsService {
  AnalysisResultsService._();

  static final AnalysisResultsService instance = AnalysisResultsService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> _resultsRef(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('analysis_results');
  }

  Stream<List<AnalysisResultItem>> watchResults(String uid) {
    return _resultsRef(uid)
        .orderBy('createdAtMs', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AnalysisResultItem.fromDoc(doc))
              .toList(),
        );
  }

  Future<void> saveResult({
    required String uid,
    required String diseaseName,
    required double confidence,
    required File imageFile,
  }) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final ext = p.extension(imageFile.path).replaceFirst('.', '').toLowerCase();
    final safeExt = ext.isEmpty ? 'jpg' : ext;
    final objectPath = 'users/$uid/analysis_images/$nowMs.$safeExt';

    final uploadRef = _storage.ref().child(objectPath);
    await uploadRef.putFile(imageFile);
    final imageUrl = await uploadRef.getDownloadURL();

    await _resultsRef(uid).add({
      'uid': uid,
      'diseaseName': diseaseName,
      'confidence': confidence,
      'imageUrl': imageUrl,
      'storagePath': objectPath,
      'createdAtMs': nowMs,
      'createdAtServer': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteResult({
    required String uid,
    required String docId,
    String? storagePath,
  }) async {
    await _resultsRef(uid).doc(docId).delete();

    if (storagePath != null && storagePath.isNotEmpty) {
      try {
        await _storage.ref().child(storagePath).delete();
      } catch (_) {
        // Ignore storage cleanup failures so UI delete still succeeds.
      }
    }
  }
}
