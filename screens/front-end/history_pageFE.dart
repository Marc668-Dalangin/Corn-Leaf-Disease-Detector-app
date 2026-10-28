import 'package:flutter/material.dart';

import '../../widgets/results_section.dart';

class HistoryPageFE extends StatefulWidget {
  const HistoryPageFE({super.key});

  @override
  State<HistoryPageFE> createState() => _HistoryPageFEState();
}

class _HistoryPageFEState extends State<HistoryPageFE> {
  final GlobalKey<ResultsSectionState> _resultsKey =
      GlobalKey<ResultsSectionState>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Detection History'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              _resultsKey.currentState?.refreshHistory() ??
              Future<void>.value(),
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
                ResultsSection(key: _resultsKey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
