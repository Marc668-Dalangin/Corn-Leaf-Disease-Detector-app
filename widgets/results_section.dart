import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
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
  String? _currentUid;
  List<OfflineAnalysisRecord> _results = <OfflineAnalysisRecord>[];
  DateTime? _expandedHistoryDate;
  DateTime? _selectionDate;
  bool _isLoadingResults = true;
  bool _isRecoveringCloudHistory = false;
  String? _resultsLoadError;
  String? _cloudHistoryError;
  StreamSubscription<void>? _storageSubscription;
  StreamSubscription<User?>? _authSubscription;
  int _refreshGeneration = 0;
  String? _cloudSyncStartedForUid;
  bool _isResolvingUser = true;
  bool _hasMoreResults = true;
  bool _isLoadingAllResults = false;
  bool _isSyncingCloudHistory = false;

  @override
  void initState() {
    super.initState();
    _refreshResults(syncCloud: true);
    _authSubscription = _auth.authStateChanges().listen((user) {
      _refreshResults(force: true, syncCloud: user != null);
    });
    _storageSubscription = OfflineAnalysisStorage.instance.changes.listen((_) {
      if (!mounted) return;
      if (_isSyncingCloudHistory || _isLoadingAllResults) return;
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

  Future<List<OfflineAnalysisRecord>> _loadLocalResultsForUser(
    String uid, {
    int? limit = OfflineAnalysisStorage.historyPageSize,
  }) {
    return OfflineAnalysisStorage.instance.getByUid(
      uid: uid,
      limit: limit,
    );
  }

  Future<bool> _loadAllResults() async {
    final uid = _currentUid;
    if (uid == null || _isLoadingAllResults || _isLoadingResults) {
      return false;
    }
    if (_isSyncingCloudHistory) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cloud history is syncing. Try again in a moment.'),
        ),
      );
      return false;
    }

    if (!mounted) return false;
    final generation = ++_refreshGeneration;
    setState(() => _isLoadingAllResults = true);
    try {
      final fetchedFromCloud =
          await OfflineSyncService.instance.fetchAllUserHistoryFromCloud();
      if (!mounted) return false;
      if (_currentUid != uid || generation != _refreshGeneration) {
        setState(() => _isLoadingAllResults = false);
        return false;
      }
      if (!fetchedFromCloud) {
        setState(() => _isLoadingAllResults = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('An internet connection is required to load history.'),
          ),
        );
        return false;
      }

      final allResults = await _loadLocalResultsForUser(uid, limit: null);
      if (!mounted) return false;
      if (_currentUid != uid || generation != _refreshGeneration) {
        setState(() => _isLoadingAllResults = false);
        return false;
      }
      final uniqueResults = <int, OfflineAnalysisRecord>{
        for (final result in allResults) result.id: result,
      };
      setState(() {
        _results = uniqueResults.values.toList(growable: false);
        _selectedResultIds.removeWhere(
          (id) => !uniqueResults.containsKey(id),
        );
        _hasMoreResults = false;
        _isLoadingAllResults = false;
      });
      return true;
    } catch (error, stackTrace) {
      developer.log(
        'Failed to load all detection history',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return false;
      setState(() => _isLoadingAllResults = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load all history: $error')),
      );
      return false;
    }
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
    final loadLimit = hasChangedUser || _hasMoreResults
        ? OfflineAnalysisStorage.historyPageSize
        : null;
    setState(() {
      if (hasChangedUser) {
        _results = <OfflineAnalysisRecord>[];
        _expandedHistoryDate = null;
        _selectionDate = null;
        _selectedResultIds.clear();
      }
      if (hasChangedUser) _hasMoreResults = true;
      _isLoadingAllResults = false;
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
      final results = await _loadLocalResultsForUser(uid, limit: loadLimit);
      if (!mounted || generation != _refreshGeneration) return;
      final uniqueResults = <int, OfflineAnalysisRecord>{
        for (final result in results) result.id: result,
      };
      setState(() {
        _currentUid = uid;
        _results = uniqueResults.values.toList(growable: false);
        _hasMoreResults = loadLimit != null;
        _isLoadingAllResults = false;
        _isLoadingResults = false;
        _resultsLoadError = null;
      });
      if (syncCloud &&
          !GuestSessionService.instance.isGuest &&
          _cloudSyncStartedForUid != uid) {
        _cloudSyncStartedForUid = uid;
        if (uniqueResults.isEmpty) {
          if (!mounted) return;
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
        await OfflineSyncService.instance.fetchUserHistoryFromCloud();
        final localResults = await _loadLocalResultsForUser(
          uid,
          limit: loadLimit,
        );
        if (!mounted || generation != _refreshGeneration) return;
        setState(() {
          _currentUid = uid;
          _results = localResults;
          _hasMoreResults = loadLimit != null;
          _isLoadingAllResults = false;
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
    if (!mounted) return;
    setState(() {
      _resultsLoadError = null;
      _cloudHistoryError = null;
    });
    await _refreshResults(force: true);
    if (!mounted) return;

    final uid = _currentUid;
    if (uid == null || GuestSessionService.instance.isGuest) return;
    unawaited(_syncCloudHistoryInBackground(uid));
  }

  Future<void> _syncCloudHistoryInBackground(String uid) async {
    if (_isSyncingCloudHistory) return;
    _isSyncingCloudHistory = true;
    try {
      await OfflineSyncService.instance.fetchUserHistoryFromCloud();
    } catch (error, stackTrace) {
      developer.log(
        'Background history recovery failed',
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      _isSyncingCloudHistory = false;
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

  Widget _buildEmptyHistoryList(
    String message, {
    TextStyle? style,
    Key? key,
    bool showLoadAll = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) => ListView.builder(
        key: key,
        physics: const AlwaysScrollableScrollPhysics(),
        cacheExtent: 500.0,
        itemCount: 1,
        itemBuilder: (_, __) => SizedBox(
          height: constraints.maxHeight,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(message, style: style),
                if (showLoadAll) ...[
                  const SizedBox(height: 12),
                  if (_isLoadingAllResults) ...[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 8),
                    const Text('Loading complete history...'),
                  ],
                  TextButton.icon(
                    onPressed: _isLoadingAllResults ? null : _loadAllResults,
                    icon: const Icon(Icons.cloud_download_outlined),
                    label: const Text('Load complete history'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocalFallbackResults(String uid) {
    final colorScheme = Theme.of(context).colorScheme;
    final localResults = _results;

    if ((_isLoadingResults || _isRecoveringCloudHistory) &&
        localResults.isEmpty) {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: ListView.builder(
          key: const ValueKey<String>('history-loading'),
          physics: const AlwaysScrollableScrollPhysics(),
          cacheExtent: 500.0,
          itemCount: 5,
          itemBuilder: (_, __) => const HistorySkeletonCard(),
        ),
      );
    }

    if (localResults.isEmpty) {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _buildEmptyHistoryList(
          _resultsLoadError ?? _cloudHistoryError ?? 'No history records yet',
          key: const ValueKey<String>('history-empty'),
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          showLoadAll: true,
        ),
      );
    }

    final entries = _buildGroupedHistoryEntries(localResults);
    const footerRowCount = 1;
    return ListView.builder(
      key: const ValueKey<String>('history-loaded'),
      physics: const AlwaysScrollableScrollPhysics(),
      cacheExtent: 500.0,
      itemCount: entries.length + footerRowCount,
      itemBuilder: (context, index) {
        if (index < entries.length) {
          final entry = entries[index];
          if (entry.isDateHeader) {
            final date = entry.date!;
            final isExpanded = _expandedHistoryDate == date;
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      key: ValueKey<DateTime>(date),
                      title: Text(
                        _formatDateHeader(date),
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface,
                                ),
                      ),
                      subtitle: Text(
                        isExpanded
                            ? "Tap to hide this date's results"
                            : "Tap to view this date's results",
                      ),
                      trailing: Icon(
                        isExpanded ? Icons.expand_less : Icons.expand_more,
                      ),
                      onTap: () {
                        setState(() {
                          _selectionDate = null;
                          _selectedResultIds.clear();
                          _expandedHistoryDate = isExpanded ? null : date;
                        });
                      },
                    ),
                  ],
                ),
              ),
            );
          }
          if (entry.isDateActions) {
            final date = entry.date!;
            final dateResults = entry.records!;
            final isSelectionMode = _selectionDate == date;
            final selectedIds = dateResults
                .where((result) => _selectedResultIds.contains(result.id))
                .map((result) => result.id)
                .toList(growable: false);
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                runSpacing: 4,
                children: [
                  if (isSelectionMode) ...[
                    TextButton.icon(
                      onPressed: () => _exitDateSelection(dateResults),
                      icon: const Icon(Icons.close),
                      label: const Text('Cancel'),
                    ),
                    if (selectedIds.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _confirmAndMoveToTrash(selectedIds),
                        icon: const Icon(Icons.delete_outline),
                        label: Text('Delete selected (${selectedIds.length})'),
                      ),
                  ] else
                    TextButton.icon(
                      onPressed: () => _enterDateSelection(date),
                      icon: const Icon(Icons.checklist),
                      label: const Text('Select to delete'),
                    ),
                ],
              ),
            );
          }
          return _buildHistoryCard(
            entry.record!,
            colorScheme,
            showSelection: _selectionDate == entry.date,
          );
        }

        if (index == entries.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isLoadingAllResults) ...[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 8),
                    const Text('Loading complete history...'),
                  ],
                  TextButton.icon(
                    onPressed: _isLoadingAllResults ? null : _loadAllResults,
                    icon: const Icon(Icons.cloud_download_outlined),
                    label: const Text('Load complete history'),
                  ),
                ],
              ),
            ),
          );
        }

        return const SizedBox.shrink();
      },
    );
  }

  List<_HistoryListEntry> _buildGroupedHistoryEntries(
    List<OfflineAnalysisRecord> records,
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
    final returnEntries = <_HistoryListEntry>[];
    for (final date in dates) {
      final recordsForDate = groupedRecords[date]!;
      returnEntries.add(_HistoryListEntry.date(date, recordsForDate));
      if (_expandedHistoryDate == date) {
        returnEntries.add(_HistoryListEntry.dateActions(date, recordsForDate));
        returnEntries.addAll(
          recordsForDate.map(
            (record) => _HistoryListEntry.record(record, date),
          ),
        );
      }
    }
    return returnEntries;
  }

  void _enterDateSelection(DateTime date) {
    setState(() {
      _selectionDate = date;
      _selectedResultIds.clear();
    });
  }

  void _exitDateSelection(List<OfflineAnalysisRecord> dateResults) {
    final dateIds = dateResults.map((result) => result.id).toSet();
    setState(() {
      _selectionDate = null;
      _selectedResultIds.removeAll(dateIds);
    });
  }

  Future<void> _confirmAndMoveToTrash(List<int> ids) async {
    if (ids.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Move to Trash'),
        content: Text(
          ids.length == 1
              ? 'Move this result to Trash?'
              : 'Move ${ids.length} selected results to Trash?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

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
        _selectedResultIds.removeAll(ids);
        if (_selectedResultIds.isEmpty) _selectionDate = null;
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
        SnackBar(content: Text('Failed to move results to Trash: $error')),
      );
    }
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

  Widget _buildHistoryCard(OfflineAnalysisRecord item, ColorScheme colorScheme,
      {required bool showSelection}) {
    final diseaseName = item.diseaseName;
    final displayDiseaseName =
        AnalysisResultViewModel.formatDiseaseName(diseaseName);
    final formattedDate = _formatDateTime(
      DateTime.fromMillisecondsSinceEpoch(item.createdAtMs),
    );
    return Padding(
      key: ValueKey<int>(item.id),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          onTap: () {
            if (showSelection) {
              _toggleResultSelection(item.id);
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
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showSelection)
                Checkbox(
                  value: _selectedResultIds.contains(item.id),
                  onChanged: (_) => _toggleResultSelection(item.id),
                ),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 50,
                  height: 50,
                  child: _buildResultThumbnail(item),
                ),
              ),
            ],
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
              IconButton(
                tooltip: 'Move result to Trash',
                onPressed: () => _confirmAndMoveToTrash([item.id]),
                icon: const Icon(
                  Icons.delete_outline,
                  color: Colors.red,
                  size: 20,
                ),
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
      cacheWidth: 150,
      cacheHeight: 150,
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

  void _toggleResultSelection(int id) {
    setState(() {
      if (!_selectedResultIds.add(id)) {
        _selectedResultIds.remove(id);
      }
    });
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
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: ListView.builder(
            key: const ValueKey<String>('history-user-loading'),
            physics: const AlwaysScrollableScrollPhysics(),
            cacheExtent: 500.0,
            itemCount: 5,
            itemBuilder: (_, __) => const HistorySkeletonCard(),
          ),
        );
      }
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _buildEmptyHistoryList(
          'No history records yet',
          key: const ValueKey<String>('history-no-user'),
        ),
      );
    }

    return _buildLocalFallbackResults(uid);
  }
}

class _HistoryListEntry {
  const _HistoryListEntry.date(this.date, this.records)
      : record = null,
        isDateHeader = true,
        isDateActions = false;
  const _HistoryListEntry.record(this.record, this.date)
      : records = null,
        isDateHeader = false,
        isDateActions = false;
  const _HistoryListEntry.dateActions(this.date, this.records)
      : record = null,
        isDateHeader = false,
        isDateActions = true;

  final DateTime? date;
  final OfflineAnalysisRecord? record;
  final List<OfflineAnalysisRecord>? records;
  final bool isDateHeader;
  final bool isDateActions;
}

class HistorySkeletonCard extends StatelessWidget {
  const HistorySkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: Shimmer.fromColors(
          baseColor: Colors.grey[850]!,
          highlightColor: Colors.grey[700]!,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                _SkeletonShape(width: 50, height: 50, radius: 8),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      _SkeletonShape(width: 156, height: 14),
                      SizedBox(height: 10),
                      _SkeletonShape(width: 94, height: 11),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 76,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: const [
                      _SkeletonShape(width: 20, height: 20, radius: 10),
                      SizedBox(width: 8),
                      _SkeletonShape(width: 24, height: 24, radius: 12),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SkeletonShape extends StatelessWidget {
  const _SkeletonShape({
    required this.width,
    required this.height,
    this.radius = 4,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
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
