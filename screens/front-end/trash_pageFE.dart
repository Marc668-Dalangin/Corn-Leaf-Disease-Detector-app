import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../storage/offline_analysis_storage.dart';
import '../../storage/offline_analysis_storage_model.dart';
import '../../storage/offline_sync_service.dart';
import '../../services/analysis_result_view_model.dart';
import '../../widgets/app_loading_overlay.dart';

class TrashPageFE extends StatefulWidget {
  const TrashPageFE({super.key});

  @override
  State<TrashPageFE> createState() => _TrashPageFEState();
}

class _TrashPageFEState extends State<TrashPageFE> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Set<int> _selectedIds = <int>{};
  bool _isSelectionMode = false;
  bool _isLoading = true;
  String? _loadError;
  int _loadGeneration = 0;
  List<OfflineAnalysisRecord> _trashItems = <OfflineAnalysisRecord>[];
  StreamSubscription<void>? _storageSubscription;

  @override
  void initState() {
    super.initState();
    _loadTrashItems();
    _storageSubscription = OfflineAnalysisStorage.instance.changes.listen((_) {
      if (!mounted) return;
      _loadTrashItems();
    });
  }

  @override
  void dispose() {
    _storageSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadTrashItems() async {
    final generation = ++_loadGeneration;
    final user = _auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _trashItems = <OfflineAnalysisRecord>[];
        _selectedIds.clear();
        _loadError = null;
        _isLoading = false;
      });
      return;
    }

    try {
      final items =
          await OfflineAnalysisStorage.instance.getTrashByUid(uid: user.uid);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _trashItems = items;
        _selectedIds.removeWhere(
          (id) => !items.any((item) => item.id == id),
        );
        _loadError = null;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loadError = 'Could not load Trash: $error';
        _isLoading = false;
      });
    }
  }

  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      _selectedIds.clear();
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selectedIds.length == _trashItems.length) {
        _selectedIds.clear();
      } else {
        _selectedIds.addAll(_trashItems.map((item) => item.id));
      }
    });
  }

  Future<void> _restoreItems(List<int> ids) async {
    if (ids.isEmpty) return;

    try {
      await runWithBulkLoadingDialog<void>(
        context: context,
        message: ids.length == 1
            ? 'Restoring result...'
            : 'Restoring ${ids.length} results...',
        operation: () => OfflineSyncService.instance.restoreRecords(ids),
        refresh: _loadTrashItems,
      );
      if (!mounted) return;
      setState(() {
        _selectedIds.clear();
        _isSelectionMode = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ids.length == 1 ? 'Item restored' : 'Selected items restored',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to restore items: $error')),
      );
    }
  }

  Future<void> _deletePermanently(List<int> ids) async {
    if (ids.isEmpty) return;

    _removeItemsFromTrash(ids);
    try {
      await OfflineSyncService.instance.deleteRecordsPermanently(ids);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ids.length == 1
                ? 'Item permanently deleted'
                : 'Selected items permanently deleted',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      await _loadTrashItems();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete items locally: $error')),
      );
    }
  }

  void _removeItemsFromTrash(List<int> ids) {
    final deletedIds = ids.toSet();
    setState(() {
      _trashItems = _trashItems
          .where((item) => !deletedIds.contains(item.id))
          .toList(growable: false);
      _selectedIds.removeAll(deletedIds);
      _isSelectionMode = false;
    });
  }

  Future<void> _emptyTrash() async {
    final user = _auth.currentUser;
    if (user == null || _trashItems.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Empty Trash'),
        content: const Text('Remove all trashed items permanently?'),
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
      ),
    );

    if (confirmed != true) return;

    final ids = _trashItems.map((item) => item.id).toList(growable: false);
    _removeItemsFromTrash(ids);
    try {
      await OfflineSyncService.instance.deleteRecordsPermanently(ids);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Trash emptied successfully')),
      );
    } catch (error) {
      if (!mounted) return;
      await _loadTrashItems();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to empty Trash locally: $error')),
      );
    }
  }

  Future<void> _confirmRestore(List<int> ids) async {
    if (ids.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore'),
        content: Text(
          ids.length == 1
              ? 'Restore this item to History?'
              : 'Restore ${ids.length} selected items to History?',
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
      ),
    );

    if (confirmed == true) {
      await _restoreItems(ids);
    }
  }

  Future<void> _confirmPermanentDelete(List<int> ids) async {
    if (ids.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Permanent Delete'),
        content: Text(
          ids.length == 1
              ? 'Permanently delete this item?'
              : 'Permanently delete ${ids.length} selected items?',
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
      ),
    );

    if (confirmed == true) {
      await _deletePermanently(ids);
    }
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
      const months = [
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
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Trash'),
        actions: [
          TextButton(
            onPressed: _trashItems.isEmpty ? null : _emptyTrash,
            child: const Text(
              'Empty trash now',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_loadError!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _loadTrashItems,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _trashItems.isEmpty
                  ? Center(
                      child: Text(
                        'Trash is empty',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Trash',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _toggleSelectionMode,
                                icon: Icon(
                                  _isSelectionMode
                                      ? Icons.close
                                      : Icons.checklist_outlined,
                                ),
                                label: Text(
                                  _isSelectionMode
                                      ? 'Cancel'
                                      : 'Select to delete permanently',
                                ),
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
                                      value: _selectedIds.length ==
                                          _trashItems.length,
                                      onChanged: (_) => _toggleSelectAll(),
                                    ),
                                    const Text('Select all'),
                                  ],
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: 'Restore selected',
                                  onPressed: _selectedIds.isEmpty
                                      ? null
                                      : () => _confirmRestore(
                                            _selectedIds.toList(),
                                          ),
                                  icon: const Icon(
                                    Icons.restore,
                                    color: Colors.green,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  tooltip: 'Delete selected permanently',
                                  onPressed: _selectedIds.isEmpty
                                      ? null
                                      : () => _confirmPermanentDelete(
                                            _selectedIds.toList(),
                                          ),
                                  icon: const Icon(
                                    Icons.delete_forever,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: ListView.builder(
                            itemCount: _trashItems.length,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemBuilder: (context, index) {
                              final item = _trashItems[index];
                              final formattedDate = _formatDateTime(
                                DateTime.fromMillisecondsSinceEpoch(
                                    item.createdAtMs),
                              );
                              final isSelected = _selectedIds.contains(item.id);

                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 8,
                                ),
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
                                    leading: _isSelectionMode
                                        ? Checkbox(
                                            value: isSelected,
                                            onChanged: (_) {
                                              setState(() {
                                                if (isSelected) {
                                                  _selectedIds.remove(item.id);
                                                } else {
                                                  _selectedIds.add(item.id);
                                                }
                                              });
                                            },
                                          )
                                        : Container(
                                            width: 50,
                                            height: 50,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF3BA745),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: const Icon(
                                              Icons.delete,
                                              color: Colors.white,
                                              size: 28,
                                            ),
                                          ),
                                    title: Text(
                                      AnalysisResultViewModel.formatDiseaseName(
                                        item.diseaseName,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        formattedDate,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.color
                                              ?.withValues(alpha: 0.75),
                                        ),
                                      ),
                                    ),
                                    trailing: _isSelectionMode
                                        ? null
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.restore,
                                                  color: Colors.green,
                                                  size: 20,
                                                ),
                                                onPressed: () =>
                                                    _confirmRestore(
                                                  [item.id],
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.delete_forever,
                                                  color: Colors.red,
                                                  size: 20,
                                                ),
                                                onPressed: () =>
                                                    _confirmPermanentDelete(
                                                  [item.id],
                                                ),
                                              ),
                                            ],
                                          ),
                                    onTap: _isSelectionMode
                                        ? () {
                                            setState(() {
                                              if (isSelected) {
                                                _selectedIds.remove(item.id);
                                              } else {
                                                _selectedIds.add(item.id);
                                              }
                                            });
                                          }
                                        : null,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
    );
  }
}
