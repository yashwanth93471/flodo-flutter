import 'package:flutter/foundation.dart';

import '../models/task.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';

/// Manages task state for the entire app via Provider.
class TaskProvider extends ChangeNotifier {
  final ApiService _api;

  TaskProvider({ApiService? apiService}) : _api = apiService ?? ApiService();

  // ── State ──────────────────────────────────────────────────────

  List<Task> _tasks = [];
  List<Task> get tasks => List.unmodifiable(_tasks);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  bool _isDeleting = false;
  bool get isDeleting => _isDeleting;

  String? _error;
  String? get error => _error;

  /// Incremented on every successful mutation so listeners can detect changes.
  int _mutationCount = 0;
  int get mutationCount => _mutationCount;

  // Active filters
  TaskStatus? _statusFilter;
  TaskStatus? get statusFilter => _statusFilter;

  String? _searchQuery;
  String? get searchQuery => _searchQuery;

  // ── Filter Setters ─────────────────────────────────────────────

  void setStatusFilter(TaskStatus? status) {
    _statusFilter = status;
    fetchTasks();
  }

  void setSearchQuery(String? query) {
    _searchQuery = (query != null && query.trim().isEmpty) ? null : query;
    fetchTasks();
  }

  // ── CRUD ───────────────────────────────────────────────────────

  /// Fetch all tasks (with current filters).
  Future<void> fetchTasks() async {
    _setLoading(true);
    _clearError();

    try {
      _tasks = await _api.getTasks(
        status: _statusFilter,
        search: _searchQuery,
      );
    } on ApiException catch (e) {
      _setError(e.message);
    } catch (e) {
      _setError('Failed to load tasks. Please try again.');
    } finally {
      _setLoading(false);
    }
  }

  /// Create a new task. Returns `true` on success.
  Future<bool> createTask({
    required String title,
    String? description,
    String? dueDate,
    TaskStatus status = TaskStatus.todo,
    int? blockedById,
  }) async {
    if (_isSubmitting) return false; // prevent duplicate submissions
    _setSubmitting(true);
    _clearError();

    try {
      await _api.createTask(
        title: title,
        description: description,
        dueDate: dueDate,
        status: status,
        blockedById: blockedById,
      );
      _mutationCount++;
      await fetchTasks(); // full refresh to get consistent blocker/dependent data
      return true;
    } on ApiException catch (e) {
      _setError(e.message);
      return false;
    } catch (e) {
      _setError('Failed to create task. Please try again.');
      return false;
    } finally {
      _setSubmitting(false);
    }
  }

  /// Update an existing task. Returns `true` on success.
  Future<bool> updateTask(int id, Map<String, dynamic> fields) async {
    if (_isSubmitting) return false;
    _setSubmitting(true);
    _clearError();

    try {
      await _api.updateTask(id, fields);
      _mutationCount++;
      await fetchTasks();
      return true;
    } on ApiException catch (e) {
      _setError(e.message);
      return false;
    } catch (e) {
      _setError('Failed to update task. Please try again.');
      return false;
    } finally {
      _setSubmitting(false);
    }
  }

  /// Delete a task. Returns `true` on success.
  Future<bool> deleteTask(int id) async {
    if (_isDeleting) return false;
    _isDeleting = true;
    _clearError();
    notifyListeners();

    try {
      await _api.deleteTask(id);
      _mutationCount++;
      _isDeleting = false;
      await fetchTasks();
      return true;
    } on ApiException catch (e) {
      _isDeleting = false;
      _setError(e.message);
      return false;
    } catch (e) {
      _isDeleting = false;
      _setError('Failed to delete task. Please try again.');
      return false;
    }
  }

  // ── Internal Helpers ───────────────────────────────────────────

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setSubmitting(bool value) {
    _isSubmitting = value;
    notifyListeners();
  }

  void _setError(String message) {
    _error = message;
    notifyListeners();
  }

  void _clearError() {
    if (_error != null) {
      _error = null;
      // Don't notify here — callers will notify after their own state change.
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }
}
