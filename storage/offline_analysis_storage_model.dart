import 'package:cloud_firestore/cloud_firestore.dart';

class RemoteHistoryDocument {
  const RemoteHistoryDocument({
    required this.docId,
    required this.data,
    this.firestoreCollection = 'detections',
  });

  final String docId;
  final Map<String, dynamic> data;
  final String firestoreCollection;
}

class OfflineAnalysisRecord {
  OfflineAnalysisRecord({
    required this.id,
    required this.uid,
    required this.diseaseName,
    required this.confidence,
    this.secondaryDiseaseName,
    this.secondaryConfidence,
    required this.localImagePath,
    required this.status,
    required this.createdAtMs,
    this.syncId,
    this.errorMessage,
    this.syncStatus = 'pending',
    this.firestoreDocId,
    this.firestoreCollection = 'detections',
    this.pendingRemoteAction,
    this.symptoms = const <String>[],
    this.recommendations = const <String>[],
    this.imageUrl,
    this.imageBase64,
  });

  final int id;
  final String uid;
  final String diseaseName;
  final double confidence;
  final String? secondaryDiseaseName;
  final double? secondaryConfidence;
  final String? localImagePath;
  final String status;
  final int createdAtMs;
  final String? syncId;
  final String? errorMessage;
  final String syncStatus;
  final String? firestoreDocId;
  final String firestoreCollection;
  final String? pendingRemoteAction;
  final List<String> symptoms;
  final List<String> recommendations;
  final String? imageUrl;
  final String? imageBase64;

  static String? sanitizeImageUrl(Object? value) {
    if (value is! String || value.isEmpty || value == 'null') return null;
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || !uri.hasAuthority) {
      return null;
    }
    return value;
  }

  OfflineAnalysisRecord copyWith({
    int? id,
    String? uid,
    String? diseaseName,
    double? confidence,
    String? secondaryDiseaseName,
    double? secondaryConfidence,
    String? localImagePath,
    String? status,
    int? createdAtMs,
    String? syncId,
    String? errorMessage,
    String? syncStatus,
    String? firestoreDocId,
    String? firestoreCollection,
    String? pendingRemoteAction,
    List<String>? symptoms,
    List<String>? recommendations,
    String? imageUrl,
    String? imageBase64,
    bool clearImageUrl = false,
    bool clearImageBase64 = false,
    bool clearLocalImagePath = false,
  }) {
    return OfflineAnalysisRecord(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      diseaseName: diseaseName ?? this.diseaseName,
      confidence: confidence ?? this.confidence,
      secondaryDiseaseName: secondaryDiseaseName ?? this.secondaryDiseaseName,
      secondaryConfidence: secondaryConfidence ?? this.secondaryConfidence,
      localImagePath: clearLocalImagePath
          ? null
          : localImagePath == null || localImagePath.isEmpty
              ? this.localImagePath
              : localImagePath,
      status: status ?? this.status,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      syncId: syncId ?? this.syncId,
      errorMessage: errorMessage ?? this.errorMessage,
      syncStatus: syncStatus ?? this.syncStatus,
      firestoreDocId: firestoreDocId ?? this.firestoreDocId,
      firestoreCollection: firestoreCollection ?? this.firestoreCollection,
      pendingRemoteAction: pendingRemoteAction ?? this.pendingRemoteAction,
      symptoms: symptoms ?? this.symptoms,
      recommendations: recommendations ?? this.recommendations,
      imageUrl: clearImageUrl ? null : imageUrl ?? this.imageUrl,
      imageBase64: clearImageBase64 ? null : imageBase64 ?? this.imageBase64,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'userId': uid,
        'diseaseName': diseaseName,
        'confidence': confidence,
        'secondaryDiseaseName': secondaryDiseaseName,
        'secondaryConfidence': secondaryConfidence,
        'localImagePath': localImagePath,
        'status': status,
        'createdAtMs': createdAtMs,
        'timestamp': createdAtMs,
        'syncId': syncId,
        'errorMessage': errorMessage,
        'syncStatus': syncStatus,
        'firestoreDocId': firestoreDocId,
        'firestoreCollection': firestoreCollection,
        'pendingRemoteAction': pendingRemoteAction,
        'symptoms': symptoms,
        'recommendations': recommendations,
        'imageUrl': sanitizeImageUrl(imageUrl),
        'imageBase64': imageBase64,
      };

  factory OfflineAnalysisRecord.fromJson(Map<String, dynamic> json) {
    final id = _parseInt(json['id']);
    final uid = _stringValue(json['uid']) ?? _stringValue(json['userId']);
    final diseaseName = _stringValue(json['diseaseName']);
    if (id == null || uid == null || diseaseName == null) {
      throw const FormatException('Local detection history entry is invalid.');
    }

    return OfflineAnalysisRecord(
      id: id,
      uid: uid,
      diseaseName: diseaseName,
      confidence: _parseDouble(json['confidence']) ?? 0.0,
      secondaryDiseaseName: _stringValue(json['secondaryDiseaseName']),
      secondaryConfidence: _parseDouble(json['secondaryConfidence']),
      localImagePath: _stringValue(json['localImagePath']),
      status: _stringValue(json['status']) ?? 'active',
      createdAtMs: _parseTimestampMillis(
            json['createdAtMs'] ?? json['timestamp'],
          ) ??
          0,
      syncId: _stringValue(json['syncId']),
      errorMessage: _stringValue(json['errorMessage']),
      syncStatus: _stringValue(json['syncStatus']) ?? 'pending',
      firestoreDocId: _stringValue(json['firestoreDocId']),
      firestoreCollection: _stringValue(json['firestoreCollection']) ??
          (json['firestoreDocId'] != null ? 'detection_history' : 'detections'),
      pendingRemoteAction: _stringValue(json['pendingRemoteAction']),
      symptoms: _stringList(json['symptoms']),
      recommendations: _stringList(json['recommendations']),
      imageUrl: sanitizeImageUrl(json['imageUrl']),
      imageBase64: _stringValue(json['imageBase64']),
    );
  }

  static String? _stringValue(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  static double? _parseDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _parseInt(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static int? _parseTimestampMillis(Object? value) {
    if (value is Timestamp) return value.toDate().millisecondsSinceEpoch;
    if (value is DateTime) return value.millisecondsSinceEpoch;
    if (value is num) return value.toInt();
    if (value is String) {
      return int.tryParse(value) ??
          DateTime.tryParse(value)?.millisecondsSinceEpoch;
    }
    return null;
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) return const <String>[];
    return value.whereType<String>().toList(growable: false);
  }
}
