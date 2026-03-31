import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/task.dart';
import 'api_exception.dart';

/// Centralised HTTP client for the FastAPI backend.
class ApiService {
  /// For Android emulator use http://10.0.2.2:8000
  /// For iOS simulator / web / desktop use http://127.0.0.1:8000
  /// For real device use your machine's LAN IP, e.g. http://192.168.x.x:8000
  static const String _baseUrl = 'http://127.0.0.1:8000';

  final http.Client _client;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  // ── Helpers ────────────────────────────────────────────────────

  Uri _uri(String path, [Map<String, String>? queryParams]) =>
      Uri.parse('$_baseUrl$path').replace(queryParameters: queryParams);

  Map<String, String> get _headers => {'Content-Type': 'application/json'};

  /// Decode the response body and throw [ApiException] on non-2xx.
  dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(response.body);
    }

    String detail;
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      detail = body['detail'] as String? ?? response.body;
    } catch (_) {
      detail = response.body;
    }
    throw ApiException(statusCode: response.statusCode, message: detail);
  }

  // ── Task Endpoints ─────────────────────────────────────────────

  /// POST /tasks
  Future<Task> createTask({
    required String title,
    String? description,
    String? dueDate,
    TaskStatus status = TaskStatus.todo,
    int? blockedById,
  }) async {
    final body = <String, dynamic>{
      'title': title,
      'status': status.toJson(),
    };
    if (description != null) body['description'] = description;
    if (dueDate != null) body['due_date'] = dueDate;
    if (blockedById != null) body['blocked_by_id'] = blockedById;

    final response = await _client.post(
      _uri('/tasks'),
      headers: _headers,
      body: jsonEncode(body),
    );
    return Task.fromJson(_handleResponse(response) as Map<String, dynamic>);
  }

  /// GET /tasks  (optional filters)
  Future<List<Task>> getTasks({
    TaskStatus? status,
    String? search,
  }) async {
    final params = <String, String>{};
    if (status != null) params['status'] = status.value;
    if (search != null && search.isNotEmpty) params['search'] = search;

    final response = await _client.get(
      _uri('/tasks', params.isNotEmpty ? params : null),
      headers: _headers,
    );

    final data = _handleResponse(response) as List<dynamic>;
    return data
        .map((e) => Task.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /tasks/{id}
  Future<Task> getTask(int id) async {
    final response = await _client.get(
      _uri('/tasks/$id'),
      headers: _headers,
    );
    return Task.fromJson(_handleResponse(response) as Map<String, dynamic>);
  }

  /// PUT /tasks/{id}
  Future<Task> updateTask(int id, Map<String, dynamic> fields) async {
    final response = await _client.put(
      _uri('/tasks/$id'),
      headers: _headers,
      body: jsonEncode(fields),
    );
    return Task.fromJson(_handleResponse(response) as Map<String, dynamic>);
  }

  /// DELETE /tasks/{id}
  Future<void> deleteTask(int id) async {
    final response = await _client.delete(
      _uri('/tasks/$id'),
      headers: _headers,
    );
    _handleResponse(response);
  }

  /// Close the underlying HTTP client.
  void close() => _client.close();
}
