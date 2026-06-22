import 'dart:io';

import 'package:flutter/foundation.dart';

import 'offline_analysis_storage.dart';

class OfflineSyncService {
  OfflineSyncService._();

  static final OfflineSyncService instance = OfflineSyncService._();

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
