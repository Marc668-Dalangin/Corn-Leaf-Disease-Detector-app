import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../screens/analysis_description_page.dart';
import '../storage/offline_analysis_storage.dart';
import '../storage/offline_analysis_storage_model.dart';
import '../storage/offline_sync_service.dart';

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

  @override
  void initState() {
    super.initState();
    _refreshResults();
    _storageSubscription = OfflineAnalysisStorage.instance.changes.listen((_) {
      if (!mounted) return;
      _refreshResults(force: true);
    });
  }

  @override
  void dispose() {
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

    if (uid == null) {
      if (!mounted) return;
      setState(() {
        _currentUid = null;
        _results = <OfflineAnalysisRecord>[];
        _isLoadingResults = false;
      });
      return;
    }

    if (!force &&
        _currentUid == uid &&
        !_isLoadingResults &&
        _results.isNotEmpty) {
      return;
    }

    if (!mounted) return;
    setState(() {
      _currentUid = uid;
      _isLoadingResults = true;
    });

    try {
      final results = await _loadLocalResultsForUser(uid);
      if (!mounted) return;
      setState(() {
        _currentUid = uid;
        _results = results;
        _isLoadingResults = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _currentUid = uid;
        _results = <OfflineAnalysisRecord>[];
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
      await OfflineSyncService.instance.moveRecordsToTrash(ids);
      if (!mounted) return;
      setState(() {
        _results.removeWhere((item) => ids.contains(item.id));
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to move result to Trash: $error')),
      );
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
                    diseaseName,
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
    final user = _auth.currentUser;
    if (user == null) {
      return const SizedBox.shrink();
    }

    return _buildLocalFallbackResults(user.uid);
  }
}
