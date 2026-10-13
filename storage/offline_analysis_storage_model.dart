class OfflineAnalysisRecord {
  OfflineAnalysisRecord({
    required this.id,
    required this.uid,
    required this.diseaseName,
    required this.confidence,
    this.secondaryLabel,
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
  final String? secondaryLabel;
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
    String? secondaryLabel,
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
      secondaryLabel: secondaryLabel ?? this.secondaryLabel,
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
        'secondary_label': secondaryLabel,
        'secondary_confidence': secondaryConfidence,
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
    final secondaryConfidenceValue =
        json['secondary_confidence'] ?? json['secondaryConfidence'];
    return OfflineAnalysisRecord(
      id: (json['id'] as num).toInt(),
      uid: (json['uid'] ?? json['userId']) as String,
      diseaseName: json['diseaseName'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      secondaryLabel:
          (json['secondary_label'] ?? json['secondaryLabel']) as String?,
      secondaryConfidence: secondaryConfidenceValue is num
          ? secondaryConfidenceValue.toDouble()
          : null,
      localImagePath: json['localImagePath'] as String?,
      status: json['status'] as String,
      createdAtMs: ((json['createdAtMs'] ?? json['timestamp']) as num).toInt(),
      syncId: json['syncId'] as String?,
      errorMessage: json['errorMessage'] as String?,
      syncStatus: json['syncStatus'] as String? ?? 'pending',
      firestoreDocId: json['firestoreDocId'] as String?,
      firestoreCollection: json['firestoreCollection'] as String? ??
          (json['firestoreDocId'] != null ? 'detection_history' : 'detections'),
      pendingRemoteAction: json['pendingRemoteAction'] as String?,
      symptoms: (json['symptoms'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<String>()
          .toList(growable: false),
      recommendations:
          (json['recommendations'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<String>()
              .toList(growable: false),
      imageUrl: sanitizeImageUrl(json['imageUrl']),
      imageBase64: json['imageBase64'] as String?,
    );
  }
}
