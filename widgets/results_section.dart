import 'dart:async';
import 'dart:developer' as developer;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../screens/analysis_description_page.dart';
import '../storage/offline_analysis_storage.dart';
import '../storage/offline_analysis_storage_model.dart';
import '../storage/offline_sync_service.dart';
import 'app_loading_overlay.dart';

class ResultsSection extends StatefulWidget {
  const ResultsSection({super.key});

  @override
  State<ResultsSection> createState() => _ResultsSectionState();
}

class _ResultsSectionState extends State<ResultsSection> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Set<int> _selectedResultIds = <int>{};
  bool _isSelectionMode = false;
  String? _currentUid;
  List<OfflineAnalysisRecord> _results = <OfflineAnalysisRecord>[];
  bool _isLoadingResults = true;
  StreamSubscription<void>? _storageSubscription;
  StreamSubscription<User?>? _authSubscription;
  int _refreshGeneration = 0;

  @override
  void initState() {
    super.initState();
    _refreshResults();
    _authSubscription = _auth.authStateChanges().listen((_) {
      _refreshResults(force: true);
    });
    _storageSubscription = OfflineAnalysisStorage.instance.changes.listen((_) {
      if (!mounted) return;
      _refreshResults(force: true);
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _storageSubscription?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ResultsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _refreshResults();
  }

  Future<List<OfflineAnalysisRecord>> _loadLocalResultsForUser(String uid) {
    return OfflineAnalysisStorage.instance.getByUid(uid: uid);
  }

  Future<void> _refreshResults({bool force = false}) async {
    final user = _auth.currentUser;
    final uid = user?.uid;

    // Auth can briefly expose no current user while its session is restoring.
    // Keep the last local snapshot until a valid user is available again.
    if (uid == null) {
      return;
    }

    final generation = ++_refreshGeneration;
    if (!force &&
        _currentUid == uid &&
        !_isLoadingResults &&
        _results.isNotEmpty) {
      return;
    }

    if (!mounted) return;
    final hasChangedUser = _currentUid != uid;
    final shouldShowLoading = _results.isEmpty || hasChangedUser;
    setState(() {
      if (hasChangedUser) _results = <OfflineAnalysisRecord>[];
      _currentUid = uid;
      _isLoadingResults = shouldShowLoading;
    });

    try {
      final results = await _loadLocalResultsForUser(uid);
      if (!mounted || generation != _refreshGeneration) return;
      final uniqueResults = <int, OfflineAnalysisRecord>{
        for (final result in results) result.id: result,
      };
      setState(() {
        _currentUid = uid;
        _results = uniqueResults.values.toList(growable: false);
        _isLoadingResults = false;
      });
    } catch (error) {
      if (!mounted || generation != _refreshGeneration) return;
      developer.log('Failed to refresh recent results', error: error);
      setState(() {
        _currentUid = uid;
        _isLoadingResults = false;
      });
    }
  }

  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      if (!_isSelectionMode) {
        _selectedResultIds.clear();
      }
    });
  }

  void _toggleSelectAll(List<OfflineAnalysisRecord> results) {
    setState(() {
      if (_selectedResultIds.length == results.length) {
        _selectedResultIds.clear();
      } else {
        _selectedResultIds.addAll(results.map((result) => result.id));
      }
    });
  }

  Future<void> _moveLocalResultsToTrash(List<int> ids) async {
    if (ids.isEmpty) return;

    try {
      await runWithBulkLoadingDialog<void>(
        context: context,
        message: ids.length == 1
            ? 'Moving result to Trash...'
            : 'Moving ${ids.length} results to Trash...',
        operation: () => OfflineSyncService.instance.moveRecordsToTrash(ids),
        refresh: () => _refreshResults(force: true),
      );
      if (!mounted) return;
      setState(() {
        final selectedIds = ids.toSet();
        _results = _results
            .where((result) => !selectedIds.contains(result.id))
            .toList(growable: false);
        _selectedResultIds.clear();
        _isSelectionMode = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ids.length == 1
                ? 'Result moved to Trash'
                : 'Selected results moved to Trash',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Failed to move result to Trash: $error'),
      ));
    }
  }

  Future<void> _confirmAndDeleteLocalResults(List<int> ids) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final isPlural = ids.length > 1;
        return AlertDialog(
          title: const Text('Move to Trash'),
          content: Text(
            isPlural
                ? 'Are you sure you want to move ${ids.length} selected results to Trash?'
                : 'Are you sure you want to move this result to Trash?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Yes'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await _moveLocalResultsToTrash(ids);
    }
  }

  Widget _buildLocalFallbackResults(String uid) {
    final colorScheme = Theme.of(context).colorScheme;
    final localResults = _results;

    if (_isLoadingResults && localResults.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (localResults.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text(
            'No results yet',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Recent Results',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _toggleSelectionMode(),
                icon: Icon(
                  _isSelectionMode ? Icons.close : Icons.checklist_outlined,
                  size: 18,
                ),
                label: Text(_isSelectionMode ? 'Cancel' : 'Select to delete'),
              ),
            ],
          ),
        ),
        if (_isSelectionMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                Row(
                  children: [
                    Checkbox(
                      value: localResults.isNotEmpty &&
                          _selectedResultIds.length == localResults.length,
                      onChanged: (_) => _toggleSelectAll(localResults),
                    ),
                    const Text('Select all'),
                  ],
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Delete selected',
                  onPressed: _selectedResultIds.isEmpty
                      ? null
                      : () => _confirmAndDeleteLocalResults(
                            _selectedResultIds.toList(),
                          ),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: localResults.length,
          itemBuilder: (context, index) {
            final item = localResults[index];
            final diseaseName = item.diseaseName;
            final formattedDate = _formatDateTime(
              DateTime.fromMillisecondsSinceEpoch(item.createdAtMs),
            );

            final isSelected = _selectedResultIds.contains(item.id);

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  onTap: () {
                    if (_isSelectionMode) {
                      setState(() {
                        if (isSelected) {
                          _selectedResultIds.remove(item.id);
                        } else {
                          _selectedResultIds.add(item.id);
                        }
                      });
                      return;
                    }

                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AnalysisDescriptionPage(
                          diseaseName: diseaseName,
                          localImagePath: item.localImagePath,
                          primaryConfidence: item.confidence,
                          secondaryLabel: item.secondaryLabel,
                          secondaryConfidence: item.secondaryConfidence,
                        ),
                      ),
                    );
                  },
                  leading: _isSelectionMode
                      ? Checkbox(
                          value: isSelected,
                          onChanged: (_) {
                            setState(() {
                              if (isSelected) {
                                _selectedResultIds.remove(item.id);
                              } else {
                                _selectedResultIds.add(item.id);
                              }
                            });
                          },
                        )
                      : Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: const Color(0xFF3BA745),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.eco,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                  title: Text(
                    '$diseaseName — ${(item.confidence * 100).round()}%',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      formattedDate,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  trailing: _isSelectionMode
                      ? null
                      : IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 20,
                          ),
                          onPressed: () => _confirmAndDeleteLocalResults(
                            [item.id],
                          ),
                        ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateToCheck = DateTime(dateTime.year, dateTime.month, dateTime.day);

    String dayPart;
    if (dateToCheck == today) {
      dayPart = 'Today';
    } else if (dateToCheck == yesterday) {
      dayPart = 'Yesterday';
    } else {
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      dayPart =
          '${months[dateTime.month - 1]} ${dateTime.day}, ${dateTime.year}';
    }

    final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour < 12 ? 'AM' : 'PM';

    return '$dayPart - $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final uid = _auth.currentUser?.uid ?? _currentUid;
    if (uid == null) {
      return const SizedBox.shrink();
    }

    return _buildLocalFallbackResults(uid);
  }
}
