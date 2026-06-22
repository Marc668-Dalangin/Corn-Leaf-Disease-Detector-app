import 'dart:io';

import 'package:flutter/foundation.dart';

import 'offline_analysis_storage.dart';

/// Offline-only mode.
///
/// This app originally attempted to sync pending analysis results to
/// Firebase Storage + Firestore. The task requirement is to remove all
/// Firebase online persistence for results/images.
class OfflineSyncService {
  OfflineSyncService._();

  static final OfflineSyncService instance = OfflineSyncService._();

  /// In offline-only mode, nothing is uploaded. We keep the queued items as-is.
  ///
  /// Optionally, we can mark items as failed if their local image is missing.
  Future<void> syncPending() async {
    final pending = await OfflineAnalysisStorage.instance.getPending();
    if (pending.isEmpty) return;

    for (final item in pending) {
      try {
        final localFile = File(item.localImagePath);
        if (!await localFile.exists()) {
          await OfflineAnalysisStorage.instance.markFailed(
            item.id,
            'Local image file missing at: ${item.localImagePath}',
          );
        }
      } catch (e, st) {
        debugPrint('Offline sync check failed for item id=${item.id}: $e');
        debugPrintStack(stackTrace: st);
        await OfflineAnalysisStorage.instance.markFailed(item.id, e.toString());
      }
    }
  }
}
