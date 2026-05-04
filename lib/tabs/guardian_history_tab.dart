import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../ui/guardian_ui.dart';
import 'guardian_history_service.dart';

class GuardianHistoryTab extends StatefulWidget {
  const GuardianHistoryTab({super.key});

  @override
  State<GuardianHistoryTab> createState() => _GuardianHistoryTabState();
}

class _GuardianHistoryTabState extends State<GuardianHistoryTab> {
  static const Color _headerIconColor = Color(0xFFBFE9FF);
  static const Color _linkIconColor = Color(0xFF315EDE);

  bool _isClearingAll = false;
  bool _isDeletingSelected = false;
  bool _isSelectionMode = false;
  final Set<String> _selectedIds = <String>{};

  String _formatDateTime(int millis) {
    if (millis <= 0) return 'Unknown time';

    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year.toString();
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');

    return '$day/$month/$year  $hour:$minute';
  }

  String _shortLink(String link) {
    if (link.trim().isEmpty) return '';
    if (link.length <= 52) return link;
    return '${link.substring(0, 52)}...';
  }

  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      if (!_isSelectionMode) {
        _selectedIds.clear();
      }
    });
  }

  void _enterSelectionModeWithItem(String id) {
    setState(() {
      _isSelectionMode = true;
      _selectedIds.add(id);
    });
  }

  void _toggleItemSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }

      if (_selectedIds.isEmpty) {
        _isSelectionMode = false;
      }
    });
  }

  void _selectAll(List<GuardianHistoryItem> items) {
    setState(() {
      _isSelectionMode = true;
      _selectedIds
        ..clear()
        ..addAll(items.map((e) => e.id));
    });
  }

  Future<void> _confirmClearAll({
    required String guardianId,
    required int itemCount,
  }) async {
    if (_isClearingAll || itemCount == 0) return;

    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Clear all history?'),
          content: Text(
            'All history records will be deleted ($itemCount records). '
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade600,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Clear all'),
            ),
          ],
        );
      },
    );

    if (shouldClear == true) {
      await _clearAllHistory(guardianId);
    }
  }

  Future<void> _confirmClearSelected({
    required String guardianId,
    required List<String> selectedIds,
  }) async {
    if (_isDeletingSelected || selectedIds.isEmpty) return;

    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Clear selected history?'),
          content: Text(
            '${selectedIds.length} selected record(s) will be deleted.  '
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade600,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Clear selected'),
            ),
          ],
        );
      },
    );

    if (shouldClear == true) {
      await _clearSelectedHistory(
        guardianId: guardianId,
        selectedIds: selectedIds,
      );
    }
  }

  Future<void> _clearAllHistory(String guardianId) async {
    if (_isClearingAll) return;

    setState(() => _isClearingAll = true);

    try {
      await GuardianHistoryService().clearHistory(guardianId);

      if (!mounted) return;

      setState(() {
        _isSelectionMode = false;
        _selectedIds.clear();
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('All history has been cleared successfully.'),
          ),
        );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Failed to clear history: $e'),
            backgroundColor: Colors.red.shade600,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isClearingAll = false);
      }
    }
  }

  Future<void> _clearSelectedHistory({
    required String guardianId,
    required List<String> selectedIds,
  }) async {
    if (_isDeletingSelected || selectedIds.isEmpty) return;

    setState(() => _isDeletingSelected = true);

    try {
      await GuardianHistoryService().deleteSelectedHistory(
        guardianId: guardianId,
        historyIds: selectedIds,
      );

      if (!mounted) return;

      setState(() {
        _selectedIds.removeWhere((id) => selectedIds.contains(id));
        if (_selectedIds.isEmpty) {
          _isSelectionMode = false;
        }
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${selectedIds.length} selected record(s) deleted successfully.',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Failed to clear selected history: $e'),
            backgroundColor: Colors.red.shade600,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isDeletingSelected = false);
      }
    }
  }

  Widget _infoChip({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.14)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(fontFamily: 'inherit'),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.black.withOpacity(0.70),
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.black.withOpacity(0.86),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionChip({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback? onTap,
    bool loading = false,
  }) {
    final enabled = onTap != null;

    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withOpacity(0.18)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                )
              else
                Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(color: color, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectionBadge({required bool selected}) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? kPrimaryNavy : Colors.white,
        border: Border.all(
          color: selected ? kPrimaryNavy : Colors.black.withOpacity(0.18),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Icon(
        selected ? Icons.check_rounded : Icons.circle_outlined,
        size: 16,
        color: selected ? Colors.white : Colors.grey.shade600,
      ),
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    GuardianHistoryItem item,
    int index,
    bool isSelected,
  ) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _isSelectionMode ? () => _toggleItemSelection(item.id) : null,
      onLongPress: !_isSelectionMode
          ? () => _enterSelectionModeWithItem(item.id)
          : null,
      child: Stack(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: isSelected
                  ? kPrimaryNavy.withOpacity(0.06)
                  : Colors.transparent,
            ),
            child: NeonOutline(
              radius: BorderRadius.circular(24),
              stroke: 1,
              child: GlassCard(
                opacity: 0.96,
                borderRadius: BorderRadius.circular(24),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                kPrimaryNavy,
                                kPrimaryNavy.withOpacity(0.82),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: kPrimaryNavy.withOpacity(0.18),
                                blurRadius: 16,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.location_searching_rounded,
                            color: _headerIconColor,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Emergency Alert',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: onSurface.withOpacity(0.94),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDateTime(item.openedAt),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: onSurface.withOpacity(0.62),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!_isSelectionMode)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: kPrimaryNavy.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: kPrimaryNavy.withOpacity(0.12),
                              ),
                            ),
                            child: Text(
                              '#${index + 1}',
                              style: const TextStyle(
                                color: kPrimaryNavy,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _infoChip(
                      icon: Icons.my_location_rounded,
                      label: 'Latitude',
                      value: item.lat.toStringAsFixed(6),
                      color: const Color(0xFF0F766E),
                    ),
                    const SizedBox(height: 10),
                    _infoChip(
                      icon: Icons.place_outlined,
                      label: 'Longitude',
                      value: item.lng.toStringAsFixed(6),
                      color: const Color(0xFF7C3AED),
                    ),
                    if (item.victimId.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _infoChip(
                        icon: Icons.person_outline_rounded,
                        label: 'Victim ID',
                        value: item.victimId,
                        color: const Color(0xFFEA580C),
                      ),
                    ],
                    if (item.rawLink.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.62),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: kPrimaryNavy.withOpacity(0.10),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.link_rounded,
                                size: 18,
                                color: _linkIconColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _shortLink(item.rawLink),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: onSurface.withOpacity(0.66),
                                  height: 1.4,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (_isSelectionMode)
            Positioned(
              top: 12,
              right: 12,
              child: _selectionBadge(selected: isSelected),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader({
    required String guardianId,
    required List<GuardianHistoryItem> items,
    required List<String> visibleSelectedIds,
  }) {
    final selectedCount = visibleSelectedIds.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle("History"),
        if (items.isNotEmpty) const SizedBox(height: 12),
        if (items.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (_isSelectionMode)
                _actionChip(
                  label: 'Cancel',
                  icon: Icons.close_rounded,
                  color: Colors.grey.shade700,
                  onTap: () {
                    setState(() {
                      _isSelectionMode = false;
                      _selectedIds.clear();
                    });
                  },
                )
              else
                _actionChip(
                  label: 'Select',
                  icon: Icons.checklist_rounded,
                  color: kPrimaryNavy,
                  onTap: _toggleSelectionMode,
                ),
              if (_isSelectionMode)
                _actionChip(
                  label: 'Select all',
                  icon: Icons.done_all_rounded,
                  color: const Color(0xFF0F766E),
                  onTap: items.isEmpty ? null : () => _selectAll(items),
                ),
              _actionChip(
                label: _isClearingAll ? 'Clearing...' : 'Clear all',
                icon: Icons.delete_sweep_rounded,
                color: Colors.red,
                loading: _isClearingAll,
                onTap: _isClearingAll || _isDeletingSelected
                    ? null
                    : () => _confirmClearAll(
                        guardianId: guardianId,
                        itemCount: items.length,
                      ),
              ),
              if (_isSelectionMode)
                _actionChip(
                  label: _isDeletingSelected
                      ? 'Deleting...'
                      : 'Clear selected ($selectedCount)',
                  icon: Icons.delete_outline_rounded,
                  color: const Color(0xFFD97706),
                  loading: _isDeletingSelected,
                  onTap:
                      selectedCount == 0 ||
                          _isDeletingSelected ||
                          _isClearingAll
                      ? null
                      : () => _confirmClearSelected(
                          guardianId: guardianId,
                          selectedIds: visibleSelectedIds,
                        ),
                ),
            ],
          ),
        if (_isSelectionMode) const SizedBox(height: 10),
        if (_isSelectionMode)
          Text(
            selectedCount == 0
                ? 'Selection mode is on. Tap cards to select items.'
                : '$selectedCount item(s) selected',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.black.withOpacity(0.62),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom + 110;
    final guardianId = FirebaseAuth.instance.currentUser?.uid ?? '';

    if (guardianId.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPad),
        children: const [
          SectionTitle("History"),
          SizedBox(height: 14),
          EmptyTabCard(
            icon: Icons.lock_outline_rounded,
            title: "History unavailable",
            message: "Guardian login required.",
          ),
        ],
      );
    }

    return StreamBuilder<List<GuardianHistoryItem>>(
      stream: GuardianHistoryService().watchHistory(guardianId),
      builder: (context, snapshot) {
        final items = snapshot.data ?? <GuardianHistoryItem>[];
        final currentIds = items.map((e) => e.id).toSet();
        final visibleSelectedIds = _selectedIds
            .where((id) => currentIds.contains(id))
            .toList();

        return ListView(
          padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPad),
          children: [
            _buildHeader(
              guardianId: guardianId,
              items: items,
              visibleSelectedIds: visibleSelectedIds,
            ),
            const SizedBox(height: 14),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.only(top: 30),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (snapshot.hasError)
              const EmptyTabCard(
                icon: Icons.error_outline_rounded,
                title: "History load nahi ho rahi",
                message: "There is an issue reading records from the database.",
              )
            else if (items.isEmpty)
              const EmptyTabCard(
                icon: Icons.history_rounded,
                title: "No history yet",
                message:
                    "When the guardian opens an alert link, the record will appear here.",
              )
            else
              ...List.generate(items.length, (index) {
                final item = items[index];
                final isSelected = visibleSelectedIds.contains(item.id);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildHistoryCard(context, item, index, isSelected),
                );
              }),
          ],
        );
      },
    );
  }
}
