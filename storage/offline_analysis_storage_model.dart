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
    this.pendingRemoteAction,
  });

  final int id;
  final String uid;
  final String diseaseName;
  final double confidence;
  final String? secondaryLabel;
  final double? secondaryConfidence;
  final String localImagePath;
  final String status;
  final int createdAtMs;
  final String? syncId;
  final String? errorMessage;
  final String syncStatus;
  final String? firestoreDocId;
  final String? pendingRemoteAction;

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
    String? pendingRemoteAction,
  }) {
    return OfflineAnalysisRecord(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      diseaseName: diseaseName ?? this.diseaseName,
      confidence: confidence ?? this.confidence,
      secondaryLabel: secondaryLabel ?? this.secondaryLabel,
      secondaryConfidence: secondaryConfidence ?? this.secondaryConfidence,
      localImagePath: localImagePath ?? this.localImagePath,
      status: status ?? this.status,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      syncId: syncId ?? this.syncId,
      errorMessage: errorMessage ?? this.errorMessage,
      syncStatus: syncStatus ?? this.syncStatus,
      firestoreDocId: firestoreDocId ?? this.firestoreDocId,
      pendingRemoteAction: pendingRemoteAction ?? this.pendingRemoteAction,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'diseaseName': diseaseName,
        'confidence': confidence,
        'secondary_label': secondaryLabel,
        'secondary_confidence': secondaryConfidence,
        'localImagePath': localImagePath,
        'status': status,
        'createdAtMs': createdAtMs,
        'syncId': syncId,
        'errorMessage': errorMessage,
        'syncStatus': syncStatus,
        'firestoreDocId': firestoreDocId,
        'pendingRemoteAction': pendingRemoteAction,
      };

  factory OfflineAnalysisRecord.fromJson(Map<String, dynamic> json) {
    final secondaryConfidenceValue =
        json['secondary_confidence'] ?? json['secondaryConfidence'];
    return OfflineAnalysisRecord(
      id: (json['id'] as num).toInt(),
      uid: json['uid'] as String,
      diseaseName: json['diseaseName'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      secondaryLabel:
          (json['secondary_label'] ?? json['secondaryLabel']) as String?,
      secondaryConfidence: secondaryConfidenceValue is num
          ? secondaryConfidenceValue.toDouble()
          : null,
      localImagePath: json['localImagePath'] as String,
      status: json['status'] as String,
      createdAtMs: (json['createdAtMs'] as num).toInt(),
      syncId: json['syncId'] as String?,
      errorMessage: json['errorMessage'] as String?,
      syncStatus: json['syncStatus'] as String? ?? 'pending',
      firestoreDocId: json['firestoreDocId'] as String?,
      pendingRemoteAction: json['pendingRemoteAction'] as String?,
    );
  }
}
