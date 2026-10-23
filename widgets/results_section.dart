import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/detection_image_upload_service.dart';
import '../services/analysis_result_view_model.dart';
import '../services/guest_session_service.dart';
import '../screens/analysis_description_page.dart';
import '../storage/offline_analysis_storage.dart';
import '../storage/offline_analysis_storage_model.dart';
import '../storage/offline_sync_service.dart';
import 'app_loading_overlay.dart';
import 'result_image_preview.dart';

class ResultsSection extends StatefulWidget {
  const ResultsSection({super.key});

  @override
  ResultsSectionState createState() => ResultsSectionState();
}

class ResultsSectionState extends State<ResultsSection> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Set<int> _selectedResultIds = <int>{};
  bool _isSelectionMode = false;
  String? _currentUid;
  List<OfflineAnalysisRecord> _results = <OfflineAnalysisRecord>[];
  final Set<int> _optimisticallyRemovedResultIds = <int>{};
  bool _isLoadingResults = true;
  bool _isRecoveringCloudHistory = false;
  String? _resultsLoadError;
  String? _cloudHistoryError;
  StreamSubscription<void>? _storageSubscription;
  StreamSubscription<User?>? _authSubscription;
  int _refreshGeneration = 0;
  String? _cloudSyncStartedForUid;
  bool _isResolvingUser = true;

  @override
  void initState() {
    super.initState();
    _refreshResults(syncCloud: true);
    _authSubscription = _auth.authStateChanges().listen((user) {
      _refreshResults(force: true, syncCloud: user != null);
    });
    _storageSubscription = OfflineAnalysisStorage.instance.changes.listen((_) {
      if (!mounted) return;
      if (_optimisticallyRemovedResultIds.isNotEmpty) return;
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

  Future<String?> _resolveUserId() async {
    final activeUid = _auth.currentUser?.uid;
    if (activeUid != null && activeUid.isNotEmpty) {
      try {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString('user_id', activeUid);
      } catch (error, stackTrace) {
        developer.log(
          'Failed to cache active history user ID',
          error: error,
          stackTrace: stackTrace,
        );
      }
      return activeUid;
    }

    try {
      final preferences = await SharedPreferences.getInstance();
      final cachedUid = preferences.getString('user_id');
      return cachedUid == null || cachedUid.isEmpty ? null : cachedUid;
    } catch (error, stackTrace) {
      developer.log(
        'Failed to resolve cached history user ID',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  Future<void> _refreshResults({
    bool force = false,
    bool syncCloud = false,
  }) async {
    final generation = ++_refreshGeneration;
    final uid = await _resolveUserId();
    if (!mounted || generation != _refreshGeneration) return;

    if (uid == null || uid.isEmpty) {
      setState(() {
        _isResolvingUser = false;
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
    final hasChangedUser = _currentUid != uid;
    final shouldShowLoading = _results.isEmpty && hasChangedUser;
    setState(() {
      if (hasChangedUser) _results = <OfflineAnalysisRecord>[];
      if (hasChangedUser) {
        _resultsLoadError = null;
        _cloudHistoryError = null;
        _isRecoveringCloudHistory = false;
      }
      _currentUid = uid;
      _isResolvingUser = false;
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
        _results = uniqueResults.values
            .where((result) =>
                !_optimisticallyRemovedResultIds.contains(result.id))
            .toList(growable: false);
        _isLoadingResults = false;
        _resultsLoadError = null;
      });
      if (syncCloud &&
          !GuestSessionService.instance.isGuest &&
          _cloudSyncStartedForUid != uid) {
        _cloudSyncStartedForUid = uid;
        if (uniqueResults.isEmpty) {
          setState(() => _isRecoveringCloudHistory = true);
        }
        unawaited(_syncCloudHistoryInBackground(uid));
      }
    } catch (error) {
      if (!mounted || generation != _refreshGeneration) return;
      developer.log(
        '[HISTORY ERROR] Local history read failed; retrying cloud sync',
        error: error,
      );
      try {
        await OfflineSyncService.instance.syncUserHistory();
        final localResults = await _loadLocalResultsForUser(uid);
        if (!mounted || generation != _refreshGeneration) return;
        setState(() {
          _currentUid = uid;
          _results = localResults;
          _isLoadingResults = false;
          _isResolvingUser = false;
          _resultsLoadError = null;
        });
        return;
      } catch (syncError, stackTrace) {
        developer.log(
          '[HISTORY ERROR] Cloud fetch failed: $syncError',
          error: syncError,
          stackTrace: stackTrace,
        );
      }
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _currentUid = uid;
        _isLoadingResults = false;
        _isResolvingUser = false;
        _resultsLoadError = null;
      });
    }
  }

  Future<void> refreshHistory() async {
    if (mounted) {
      setState(() {
        _resultsLoadError = null;
        _cloudHistoryError = null;
        _isLoadingResults = true;
      });
    }

    await _refreshResults(force: true);
    if (!mounted) return;

    final uid = _currentUid;
    if (uid == null || GuestSessionService.instance.isGuest) return;

    try {
      await OfflineSyncService.instance.syncPendingRecords();
    } catch (error, stackTrace) {
      developer.log(
        'History refresh pending-record sync failed',
        error: error,
        stackTrace: stackTrace,
      );
    }
    try {
      await OfflineSyncService.instance.syncUserHistory();
    } catch (error, stackTrace) {
      developer.log(
        '[HISTORY ERROR] Cloud fetch failed: $error',
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      await _refreshResults(force: true);
      OfflineAnalysisStorage.instance.notifyChanged();
    }
  }

  Future<void> _syncCloudHistoryInBackground(String uid) async {
    try {
      await OfflineSyncService.instance.syncPendingRecords();
    } catch (error, stackTrace) {
      developer.log(
        'Background detection sync failed',
        error: error,
        stackTrace: stackTrace,
      );
    }
    try {
      await OfflineSyncService.instance.syncUserHistory();
    } catch (error, stackTrace) {
      developer.log(
        'Background history recovery failed',
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      if (mounted && FirebaseAuth.instance.currentUser?.uid == uid) {
        await _refreshResults(force: true);
        if (mounted && FirebaseAuth.instance.currentUser?.uid == uid) {
          setState(() {
            _isRecoveringCloudHistory = false;
            _cloudHistoryError = null;
          });
        }
      }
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

    if (ids.length == 1) {
      final id = ids.single;
      _optimisticallyRemovedResultIds.add(id);
      ++_refreshGeneration;
      setState(() {
        _results =
            _results.where((result) => result.id != id).toList(growable: false);
        _selectedResultIds.remove(id);
      });

      try {
        await OfflineSyncService.instance.moveRecordsToTrash(ids);
        if (!mounted) return;
        setState(() => _optimisticallyRemovedResultIds.remove(id));
        ++_refreshGeneration;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Result moved to Trash')),
        );
      } catch (error) {
        if (!mounted) return;
        setState(() => _optimisticallyRemovedResultIds.remove(id));
        ++_refreshGeneration;
        await _refreshResults(force: true);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to move result to Trash: $error'),
        ));
      }
      return;
    }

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

    if ((_isLoadingResults ||
            _isRecoveringCloudHistory ||
            _optimisticallyRemovedResultIds.isNotEmpty) &&
        localResults.isEmpty) {
      return const Column(
        children: [
          HistoryItemSkeleton(),
          HistoryItemSkeleton(),
          HistoryItemSkeleton(),
          HistoryItemSkeleton(),
          HistoryItemSkeleton(),
        ],
      );
    }

    if (localResults.isEmpty) {
      final emptyMessage =
          _resultsLoadError ?? _cloudHistoryError ?? 'No results yet';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text(
            emptyMessage,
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
                  'Detection History',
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
        ..._buildGroupedHistoryRows(localResults, colorScheme),
      ],
    );
  }

  List<Widget> _buildGroupedHistoryRows(
    List<OfflineAnalysisRecord> records,
    ColorScheme colorScheme,
  ) {
    final groupedRecords = <DateTime, List<OfflineAnalysisRecord>>{};
    for (final record in records) {
      final detectedAt =
          DateTime.fromMillisecondsSinceEpoch(record.createdAtMs);
      final date = DateTime(detectedAt.year, detectedAt.month, detectedAt.day);
      groupedRecords.putIfAbsent(date, () => <OfflineAnalysisRecord>[]);
      groupedRecords[date]!.add(record);
    }

    final dates = groupedRecords.keys.toList()
      ..sort((first, second) => second.compareTo(first));
    final rows = <Widget>[];
    for (final date in dates) {
      final recordsForDate = groupedRecords[date]!
        ..sort(
            (first, second) => second.createdAtMs.compareTo(first.createdAtMs));
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
          child: Text(
            _formatDateHeader(date),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
          ),
        ),
      );
      rows.addAll(recordsForDate.map((record) => _buildHistoryCard(
            record,
            colorScheme,
          )));
    }
    return rows;
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (date == today) return 'Today';
    if (date == today.subtract(const Duration(days: 1))) return 'Yesterday';

    const months = <String>[
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Widget _buildHistoryCard(
    OfflineAnalysisRecord item,
    ColorScheme colorScheme,
  ) {
    final diseaseName = item.diseaseName;
    final displayDiseaseName =
        AnalysisResultViewModel.formatDiseaseName(diseaseName);
    final formattedDate = _formatDateTime(
      DateTime.fromMillisecondsSinceEpoch(item.createdAtMs),
    );
    final isSelected = _selectedResultIds.contains(item.id);

    return Padding(
      key: ValueKey<int>(item.id),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
                  imageUrl: item.imageUrl,
                  imageBase64: item.imageBase64,
                  scanDate: DateTime.fromMillisecondsSinceEpoch(
                    item.createdAtMs,
                  ),
                  syncStatus: item.syncStatus,
                  primaryConfidence: item.confidence,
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
              : ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 50,
                    height: 50,
                    child: _buildResultThumbnail(item),
                  ),
                ),
          title: Text(
            '$displayDiseaseName — ${(item.confidence * 100).round()}%',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: colorScheme.onSurface,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formattedDate,
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                if (!_hasLocalImage(item) &&
                    (item.imageBase64 == null || item.imageBase64!.isEmpty) &&
                    !DetectionImageUploadService.isValidHttpsDownloadUrl(
                      item.imageUrl,
                    ))
                  const Text(
                    'Image not backed up before clear',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
              ],
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildSyncStatusIndicator(item),
              if (!_isSelectionMode)
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 20,
                  ),
                  onPressed: () => _confirmAndDeleteLocalResults([item.id]),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultThumbnail(OfflineAnalysisRecord record) {
    return ResultImagePreview(
      localImagePath: record.localImagePath,
      imageUrl: record.imageUrl,
      imageBase64: record.imageBase64,
      syncStatus: record.syncStatus,
      height: 50,
      loadingIndicatorSize: 20,
      gaplessPlayback: true,
    );
  }

  bool _hasLocalImage(OfflineAnalysisRecord record) {
    final localImagePath = record.localImagePath;
    if (localImagePath == null || localImagePath.isEmpty) return false;
    try {
      return File(localImagePath).existsSync();
    } on FileSystemException {
      return false;
    }
  }

  Widget _buildSyncStatusIndicator(OfflineAnalysisRecord record) {
    return _SyncStatusIndicator(
      syncStatus: record.syncStatus,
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
      if (_isResolvingUser || _isLoadingResults) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 28),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return const SizedBox.shrink();
    }

    return _buildLocalFallbackResults(uid);
  }
}

class HistoryItemSkeleton extends StatefulWidget {
  const HistoryItemSkeleton({super.key});

  @override
  State<HistoryItemSkeleton> createState() => _HistoryItemSkeletonState();
}

class _HistoryItemSkeletonState extends State<HistoryItemSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _SkeletonShape(
                controller: _controller,
                color: baseColor,
                width: 50,
                height: 50,
                radius: 8,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SkeletonShape(
                      controller: _controller,
                      color: baseColor,
                      width: 156,
                      height: 14,
                    ),
                    const SizedBox(height: 10),
                    _SkeletonShape(
                      controller: _controller,
                      color: baseColor,
                      width: 94,
                      height: 11,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _SkeletonShape(
                controller: _controller,
                color: baseColor,
                width: 46,
                height: 26,
                radius: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkeletonShape extends StatelessWidget {
  const _SkeletonShape({
    required this.controller,
    required this.color,
    required this.width,
    required this.height,
    this.radius = 4,
  });

  final AnimationController controller;
  final Color color;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) => Opacity(
        opacity: 0.45 + (controller.value * 0.4),
        child: child,
      ),
      child: SizedBox(
        width: width,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
    );
  }
}

class _SyncStatusIndicator extends StatefulWidget {
  const _SyncStatusIndicator({required this.syncStatus});

  final String syncStatus;

  @override
  State<_SyncStatusIndicator> createState() => _SyncStatusIndicatorState();
}

class _SyncStatusIndicatorState extends State<_SyncStatusIndicator> {
  @override
  void didUpdateWidget(covariant _SyncStatusIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.syncStatus != 'synced' && widget.syncStatus == 'synced') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text(
              'Database Verified: Image uploaded and saved to Firestore!',
            ),
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSynced = widget.syncStatus == 'synced';
    return Tooltip(
      message: isSynced ? 'Synced' : 'Pending sync',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Icon(
          isSynced ? Icons.cloud_done : Icons.cloud_upload,
          color: isSynced ? Colors.green : Colors.orange,
          size: 20,
        ),
      ),
    );
  }
}
