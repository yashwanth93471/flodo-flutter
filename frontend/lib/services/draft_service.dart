import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists task form draft data to SharedPreferences.
///
/// Uses a single JSON key per draft slot. Create-mode uses key `draft_new`,
/// edit-mode uses key `draft_{taskId}`.
class DraftService {
  static const _prefix = 'task_draft_';

  final SharedPreferences _prefs;

  DraftService(this._prefs);

  String _key(int? taskId) => '$_prefix${taskId ?? 'new'}';

  /// Save form fields as a JSON map.
  Future<void> saveDraft({
    int? taskId,
    required String title,
    String? description,
    String? dueDate,
    String? status,
    int? blockedById,
  }) async {
    final data = <String, dynamic>{
      'title': title,
      'description': description,
      'due_date': dueDate,
      'status': status,
      'blocked_by_id': blockedById,
    };
    await _prefs.setString(_key(taskId), jsonEncode(data));
  }

  /// Load a previously saved draft. Returns `null` if none exists.
  Map<String, dynamic>? loadDraft({int? taskId}) {
    final raw = _prefs.getString(_key(taskId));
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// Clear the draft for the given task (or the create-new draft).
  Future<void> clearDraft({int? taskId}) async {
    await _prefs.remove(_key(taskId));
  }
}
