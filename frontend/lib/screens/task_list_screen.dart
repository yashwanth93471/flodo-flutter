import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../widgets/task_card.dart';
import 'task_form_screen.dart';

/// Main screen that displays the task list with search & filter controls.
class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  final _searchController = TextEditingController();
  late final TaskProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = context.read<TaskProvider>();

    // Listen for error changes and show Snackbar.
    _provider.addListener(_onProviderChanged);

    // Fetch tasks on first load.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _provider.fetchTasks();
    });
  }

  /// Track last-seen error to fire Snackbar only on new errors.
  String? _lastShownError;

  void _onProviderChanged() {
    if (!mounted) return;
    final error = _provider.error;
    if (error != null && error != _lastShownError) {
      _lastShownError = error;
      _showErrorSnackbar(error);
    } else if (error == null) {
      _lastShownError = null;
    }
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: 'Dismiss',
            onPressed: () => context.read<TaskProvider>().clearError(),
          ),
        ),
      );
  }

  @override
  void dispose() {
    _provider.removeListener(_onProviderChanged);
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flodo'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Task'),
      ),
      body: Column(
        children: [
          // ── Search + Filter Bar ──
          _SearchFilterBar(searchController: _searchController),

          // ── Task List ──
          const Expanded(child: _TaskListBody()),
        ],
      ),
    );
  }

  // ── Open Create / Edit Form ────────────────────────────────────

  Future<void> _openForm(BuildContext context, {Task? task}) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskFormScreen(task: task),
      ),
    );
    if (result != true && context.mounted) {
      context.read<TaskProvider>().fetchTasks();
    }
  }
}

// ═══════════════════════════════════════════════════════════════════
// Extracted widgets — each subscribes to only the slices it needs.
// ═══════════════════════════════════════════════════════════════════

// ── Search + Filter Bar ──────────────────────────────────────────

class _SearchFilterBar extends StatefulWidget {
  final TextEditingController searchController;
  const _SearchFilterBar({required this.searchController});

  @override
  State<_SearchFilterBar> createState() => _SearchFilterBarState();
}

class _SearchFilterBarState extends State<_SearchFilterBar> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      context.read<TaskProvider>().setSearchQuery(value);
    });
  }

  void _clearSearch() {
    widget.searchController.clear();
    _debounce?.cancel();
    setState(() {});
    context.read<TaskProvider>().setSearchQuery(null);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          // ── Search field ──
          Expanded(
            child: TextField(
              controller: widget.searchController,
              decoration: InputDecoration(
                hintText: 'Search tasks…',
                hintStyle: TextStyle(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                  fontWeight: FontWeight.w400,
                ),
                prefixIcon: Icon(Icons.search_rounded,
                    size: 20, color: colorScheme.onSurfaceVariant),
                suffixIcon: widget.searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.close_rounded,
                            size: 18, color: colorScheme.onSurfaceVariant),
                        onPressed: _clearSearch,
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      BorderSide(color: colorScheme.primary, width: 1.5),
                ),
              ),
              style: const TextStyle(fontSize: 14),
              onChanged: _onSearchChanged,
            ),
          ),

          const SizedBox(width: 10),

          // ── Status filter chips ──
          Selector<TaskProvider, TaskStatus?>(
            selector: (_, p) => p.statusFilter,
            builder: (context, statusFilter, __) {
              return _FilterChipDropdown(
                currentFilter: statusFilter,
                onChanged: (value) =>
                    context.read<TaskProvider>().setStatusFilter(value),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ── Minimal filter dropdown button ───────────────────────────────

class _FilterChipDropdown extends StatelessWidget {
  final TaskStatus? currentFilter;
  final ValueChanged<TaskStatus?> onChanged;

  const _FilterChipDropdown({
    required this.currentFilter,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isActive = currentFilter != null;

    return PopupMenuButton<TaskStatus?>(
      onSelected: onChanged,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      position: PopupMenuPosition.under,
      offset: const Offset(0, 4),
      itemBuilder: (_) => [
        _buildMenuItem(null, 'All', currentFilter == null, colorScheme),
        ...TaskStatus.values.map(
          (s) => _buildMenuItem(s, s.value, currentFilter == s, colorScheme),
        ),
      ],
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? colorScheme.primaryContainer.withValues(alpha: 0.6)
              : colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(12),
          border: isActive
              ? Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.3),
                )
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_list_rounded,
              size: 18,
              color: isActive
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            if (isActive) ...[
              const SizedBox(width: 6),
              Text(
                currentFilter!.value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  PopupMenuItem<TaskStatus?> _buildMenuItem(
    TaskStatus? value,
    String label,
    bool isSelected,
    ColorScheme colorScheme,
  ) {
    return PopupMenuItem<TaskStatus?>(
      value: value,
      child: Row(
        children: [
          if (isSelected)
            Icon(Icons.check_rounded, size: 18, color: colorScheme.primary)
          else
            const SizedBox(width: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              color: isSelected ? colorScheme.primary : null,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Task List Body ───────────────────────────────────────────────

class _TaskListBody extends StatelessWidget {
  const _TaskListBody();

  @override
  Widget build(BuildContext context) {
    return Selector<TaskProvider,
        ({bool isLoading, List<Task> tasks, String? search})>(
      selector: (_, p) =>
          (isLoading: p.isLoading, tasks: p.tasks, search: p.searchQuery),
      shouldRebuild: (prev, next) =>
          prev.isLoading != next.isLoading ||
          prev.search != next.search ||
          !_listEquals(prev.tasks, next.tasks),
      builder: (context, data, __) {
        if (data.isLoading && data.tasks.isEmpty) {
          return const _LoadingSkeleton();
        }

        if (data.tasks.isEmpty) {
          return _buildEmptyState(context, hasSearch: data.search != null);
        }

        final provider = context.read<TaskProvider>();

        return RefreshIndicator(
          onRefresh: provider.fetchTasks,
          color: Theme.of(context).colorScheme.primary,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: ListView.separated(
              key: ValueKey(data.tasks.length),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              itemCount: data.tasks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final task = data.tasks[index];
                return TaskCard(
                  task: task,
                  searchQuery: data.search,
                  onTap: () => _openForm(context, task: task),
                  onDelete: () => _confirmDelete(context, task),
                );
              },
            ),
          ),
        );
      },
    );
  }

  static bool _listEquals(List<Task> a, List<Task> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Widget _buildEmptyState(BuildContext context, {required bool hasSearch}) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                hasSearch
                    ? Icons.search_off_rounded
                    : Icons.checklist_rounded,
                size: 40,
                color: colorScheme.primary.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              hasSearch ? 'No matching tasks' : 'No tasks yet',
              style: theme.textTheme.titleLarge?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasSearch
                  ? 'Try adjusting your search or filter'
                  : 'Create your first task to get started',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openForm(BuildContext context, {Task? task}) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskFormScreen(task: task),
      ),
    );
    if (result != true && context.mounted) {
      context.read<TaskProvider>().fetchTasks();
    }
  }

  Future<void> _confirmDelete(BuildContext context, Task task) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (ctx) => _DeleteConfirmDialog(task: task),
    );

    if (deleted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${task.title}" deleted'),
        ),
      );
    }
  }
}

// ── Loading Skeleton ─────────────────────────────────────────────

class _LoadingSkeleton extends StatefulWidget {
  const _LoadingSkeleton();

  @override
  State<_LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<_LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final opacity = 0.06 + (_anim.value * 0.08);
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          itemCount: 5,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            return Container(
              height: 100,
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: opacity),
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 14,
                    width: (index.isEven ? 0.65 : 0.45) *
                        MediaQuery.of(context).size.width,
                    decoration: BoxDecoration(
                      color:
                          colorScheme.onSurface.withValues(alpha: opacity + 0.03),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    height: 10,
                    width: (index.isEven ? 0.35 : 0.55) *
                        MediaQuery.of(context).size.width,
                    decoration: BoxDecoration(
                      color:
                          colorScheme.onSurface.withValues(alpha: opacity + 0.02),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 10,
                    width: 80,
                    decoration: BoxDecoration(
                      color:
                          colorScheme.onSurface.withValues(alpha: opacity + 0.02),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ── Stateful Delete Confirmation Dialog ──────────────────────────

class _DeleteConfirmDialog extends StatefulWidget {
  final Task task;
  const _DeleteConfirmDialog({required this.task});

  @override
  State<_DeleteConfirmDialog> createState() => _DeleteConfirmDialogState();
}

class _DeleteConfirmDialogState extends State<_DeleteConfirmDialog> {
  bool _isDeleting = false;

  Future<void> _performDelete() async {
    setState(() => _isDeleting = true);
    final success =
        await context.read<TaskProvider>().deleteTask(widget.task.id);
    if (mounted) {
      Navigator.pop(context, success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: !_isDeleting,
      child: AlertDialog(
        title: const Text('Delete Task'),
        content: Text(
            'Are you sure you want to delete "${widget.task.title}"? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: _isDeleting ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _isDeleting ? null : _performDelete,
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
            ),
            child: _isDeleting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
