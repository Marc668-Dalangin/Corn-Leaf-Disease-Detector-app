import 'package:flutter/material.dart';

import '../../storage/offline_analysis_storage.dart';
import '../../storage/offline_sync_service.dart';
import '../../widgets/results_section.dart';

class HistoryPageFE extends StatelessWidget {
  const HistoryPageFE({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detection History'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            try {
              await OfflineSyncService.instance.syncPendingRecords();
            } finally {
              await OfflineSyncService.instance.fetchUserHistoryFromCloud();
              OfflineAnalysisStorage.instance.notifyChanged();
            }
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cloud_sync_outlined,
                        size: 16,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Pull down to sync cloud history',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const ResultsSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
