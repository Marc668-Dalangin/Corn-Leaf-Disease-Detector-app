class OfflineAnalysisRecord {
  OfflineAnalysisRecord({
    required this.id,
    required this.uid,
    required this.diseaseName,
    required this.confidence,
    required this.localImagePath,
    required this.status,
    required this.createdAtMs,
    this.errorMessage,
    this.syncStatus = 'pending',
    this.firestoreDocId,
    this.pendingRemoteAction,
  });

  final int id;
  final String uid;
  final String diseaseName;
  final double confidence;
  final String localImagePath;
  final String status;
  final int createdAtMs;
  final String? errorMessage;
  final String syncStatus;
  final String? firestoreDocId;
  final String? pendingRemoteAction;

  OfflineAnalysisRecord copyWith({
    int? id,
    String? uid,
    String? diseaseName,
    double? confidence,
    String? localImagePath,
    String? status,
    int? createdAtMs,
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
      localImagePath: localImagePath ?? this.localImagePath,
      status: status ?? this.status,
      createdAtMs: createdAtMs ?? this.createdAtMs,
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
        'localImagePath': localImagePath,
        'status': status,
        'createdAtMs': createdAtMs,
        'errorMessage': errorMessage,
        'syncStatus': syncStatus,
        'firestoreDocId': firestoreDocId,
        'pendingRemoteAction': pendingRemoteAction,
      };

  factory OfflineAnalysisRecord.fromJson(Map<String, dynamic> json) {
    return OfflineAnalysisRecord(
      id: (json['id'] as num).toInt(),
      uid: json['uid'] as String,
      diseaseName: json['diseaseName'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      localImagePath: json['localImagePath'] as String,
      status: json['status'] as String,
      createdAtMs: (json['createdAtMs'] as num).toInt(),
      errorMessage: json['errorMessage'] as String?,
      syncStatus: json['syncStatus'] as String? ?? 'pending',
      firestoreDocId: json['firestoreDocId'] as String?,
      pendingRemoteAction: json['pendingRemoteAction'] as String?,
    );
  }
}
