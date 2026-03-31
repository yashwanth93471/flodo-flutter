import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../services/draft_service.dart';

/// Shared screen for creating a new task or editing an existing one.
///
/// Pass [task] to enter edit mode; omit it for create mode.
class TaskFormScreen extends StatefulWidget {
  final Task? task;

  const TaskFormScreen({super.key, this.task});

  bool get isEditing => task != null;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TaskProvider _provider;

  DateTime? _dueDate;
  TaskStatus _status = TaskStatus.todo;
  int? _blockedById;

  DraftService? _draftService;
  bool _draftLoaded = false;

  /// Tracks the last error we surfaced as a Snackbar.
  String? _lastShownError;

  // ── Lifecycle ──────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController();
    _descCtrl = TextEditingController();
    _provider = context.read<TaskProvider>();

    // Listen for provider errors → Snackbar.
    _provider.addListener(_onProviderChanged);

    _initDraft();
  }

  void _onProviderChanged() {
    if (!mounted) return;
    final error = _provider.error;
    if (error != null && error != _lastShownError) {
      _lastShownError = error;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(error),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Dismiss',
              onPressed: () => context.read<TaskProvider>().clearError(),
            ),
          ),
        );
    } else if (error == null) {
      _lastShownError = null;
    }
  }

  Future<void> _initDraft() async {
    final prefs = await SharedPreferences.getInstance();
    _draftService = DraftService(prefs);

    // In edit mode, populate from the existing task first.
    if (widget.isEditing) {
      final t = widget.task!;
      _titleCtrl.text = t.title;
      _descCtrl.text = t.description ?? '';
      _dueDate = t.dueDate != null ? DateTime.tryParse(t.dueDate!) : null;
      _status = t.status;
      _blockedById = t.blockedById;
    }

    // Then overlay any saved draft (user may have partially edited).
    final draft = _draftService!.loadDraft(
      taskId: widget.task?.id,
    );
    if (draft != null) {
      if (draft['title'] != null && (draft['title'] as String).isNotEmpty) {
        _titleCtrl.text = draft['title'] as String;
      }
      // Use containsKey so that explicit null (cleared field) is restored.
      if (draft.containsKey('description')) {
        _descCtrl.text = (draft['description'] as String?) ?? '';
      }
      if (draft.containsKey('due_date')) {
        final raw = draft['due_date'] as String?;
        _dueDate = raw != null ? DateTime.tryParse(raw) : null;
      }
      if (draft['status'] != null) {
        _status = TaskStatus.fromJson(draft['status'] as String);
      }
      _blockedById = draft['blocked_by_id'] as int?;
    }

    setState(() => _draftLoaded = true);
  }

  @override
  void dispose() {
    _provider.removeListener(_onProviderChanged);
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  // ── Draft Persistence ──────────────────────────────────────────

  void _saveDraft() {
    _draftService?.saveDraft(
      taskId: widget.task?.id,
      title: _titleCtrl.text,
      description: _descCtrl.text.isEmpty ? null : _descCtrl.text,
      dueDate: _dueDate != null
          ? '${_dueDate!.year.toString().padLeft(4, '0')}-'
              '${_dueDate!.month.toString().padLeft(2, '0')}-'
              '${_dueDate!.day.toString().padLeft(2, '0')}'
          : null,
      status: _status.toJson(),
      blockedById: _blockedById,
    );
  }

  // ── Submission ─────────────────────────────────────────────────

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<TaskProvider>();

    final dueDateStr = _dueDate != null
        ? '${_dueDate!.year.toString().padLeft(4, '0')}-'
            '${_dueDate!.month.toString().padLeft(2, '0')}-'
            '${_dueDate!.day.toString().padLeft(2, '0')}'
        : null;

    bool success;

    if (widget.isEditing) {
      final fields = <String, dynamic>{
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim().isEmpty
            ? null
            : _descCtrl.text.trim(),
        'due_date': dueDateStr,
        'status': _status.toJson(),
        'blocked_by_id': _blockedById,
      };
      success = await provider.updateTask(widget.task!.id, fields);
    } else {
      success = await provider.createTask(
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim().isEmpty
            ? null
            : _descCtrl.text.trim(),
        dueDate: dueDateStr,
        status: _status,
        blockedById: _blockedById,
      );
    }

    if (success && mounted) {
      await _draftService?.clearDraft(taskId: widget.task?.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEditing
                ? 'Task updated successfully'
                : 'Task created successfully'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context, true);
      }
    }
  }

  // ── Date Picker ────────────────────────────────────────────────

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _dueDate = picked);
      _saveDraft();
    }
  }

  // ── Build ──────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Task' : 'New Task'),
      ),
      body: !_draftLoaded
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    'Loading…',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          : Selector<TaskProvider, bool>(
              selector: (_, p) => p.isSubmitting,
              builder: (context, isSubmitting, _) {
                return AbsorbPointer(
                  absorbing: isSubmitting,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ── Section: Details ──
                          _SectionHeader(
                            icon: Icons.edit_note_rounded,
                            title: 'Details',
                            colorScheme: colorScheme,
                          ),
                          const SizedBox(height: 12),

                          // ── Title ──
                          TextFormField(
                            controller: _titleCtrl,
                            decoration: _inputDecoration(
                              label: 'Title',
                              icon: Icons.title_rounded,
                            ),
                            textInputAction: TextInputAction.next,
                            validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Title is required'
                                    : null,
                            onChanged: (_) => _saveDraft(),
                          ),
                          const SizedBox(height: 14),

                          // ── Description ──
                          TextFormField(
                            controller: _descCtrl,
                            decoration: _inputDecoration(
                              label: 'Description',
                              icon: Icons.notes_rounded,
                            ),
                            maxLines: 3,
                            textInputAction: TextInputAction.newline,
                            onChanged: (_) => _saveDraft(),
                          ),

                          const SizedBox(height: 24),

                          // ── Section: Scheduling ──
                          _SectionHeader(
                            icon: Icons.calendar_month_rounded,
                            title: 'Scheduling',
                            colorScheme: colorScheme,
                          ),
                          const SizedBox(height: 12),

                          // ── Due Date ──
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: isSubmitting ? null : _pickDueDate,
                            child: InputDecorator(
                              decoration: _inputDecoration(
                                label: 'Due Date',
                                icon: Icons.calendar_today_rounded,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _dueDate != null
                                          ? '${_dueDate!.year.toString().padLeft(4, '0')}-'
                                              '${_dueDate!.month.toString().padLeft(2, '0')}-'
                                              '${_dueDate!.day.toString().padLeft(2, '0')}'
                                          : 'Select a date',
                                      style: TextStyle(
                                        color: _dueDate != null
                                            ? colorScheme.onSurface
                                            : colorScheme.onSurfaceVariant
                                                .withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ),
                                  if (_dueDate != null)
                                    IconButton(
                                      icon: Icon(Icons.close_rounded,
                                          size: 18,
                                          color: colorScheme.onSurfaceVariant),
                                      onPressed: isSubmitting
                                          ? null
                                          : () {
                                              setState(() => _dueDate = null);
                                              _saveDraft();
                                            },
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // ── Section: Configuration ──
                          _SectionHeader(
                            icon: Icons.tune_rounded,
                            title: 'Configuration',
                            colorScheme: colorScheme,
                          ),
                          const SizedBox(height: 12),

                          // ── Status ──
                          DropdownButtonFormField<TaskStatus>(
                            value: _status,
                            decoration: _inputDecoration(
                              label: 'Status',
                              icon: Icons.flag_rounded,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            items: TaskStatus.values
                                .map((s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s.value),
                                    ))
                                .toList(),
                            onChanged: isSubmitting
                                ? null
                                : (v) {
                                    if (v != null) {
                                      setState(() => _status = v);
                                      _saveDraft();
                                    }
                                  },
                          ),
                          const SizedBox(height: 14),

                          // ── Blocked By ──
                          Selector<TaskProvider, List<Task>>(
                            selector: (_, p) => p.tasks,
                            builder: (context, allTasks, __) {
                              return _buildBlockedByDropdown(
                                allTasks,
                                enabled: !isSubmitting,
                              );
                            },
                          ),

                          const SizedBox(height: 32),

                          // ── Submit Button ──
                          SizedBox(
                            height: 52,
                            child: FilledButton.icon(
                              onPressed: isSubmitting ? null : _submit,
                              icon: isSubmitting
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(widget.isEditing
                                      ? Icons.save_rounded
                                      : Icons.add_task_rounded),
                              label: Text(
                                isSubmitting
                                    ? 'Saving…'
                                    : widget.isEditing
                                        ? 'Update Task'
                                        : 'Create Task',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  // ── Blocked-by Dropdown ────────────────────────────────────────

  Widget _buildBlockedByDropdown(List<Task> allTasks, {bool enabled = true}) {
    // Show all tasks except the one being edited.
    final available = allTasks
        .where((t) => t.id != widget.task?.id)
        .toList();

    return DropdownButtonFormField<int?>(
      value: available.any((t) => t.id == _blockedById) ? _blockedById : null,
      decoration: _inputDecoration(
        label: 'Blocked By',
        icon: Icons.lock_outline_rounded,
      ),
      borderRadius: BorderRadius.circular(12),
      isExpanded: true,
      items: [
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('None'),
        ),
        ...available.map(
          (t) => DropdownMenuItem<int?>(
            value: t.id,
            child: Text(
              '#${t.id}  ${t.title}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: enabled
          ? (v) {
              setState(() => _blockedById = v);
              _saveDraft();
            }
          : null,
    );
  }

  // ── Shared Input Decoration ────────────────────────────────────

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20),
    );
  }
}

// ── Section Header ───────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final ColorScheme colorScheme;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: colorScheme.primary,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}
