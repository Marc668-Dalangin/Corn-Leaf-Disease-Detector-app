class OfflineSyncService {
  OfflineSyncService._();

  static final OfflineSyncService instance = OfflineSyncService._();

  Future<void> syncPending() async {
    // Intentionally no-op: results are stored locally only.
  }
}
