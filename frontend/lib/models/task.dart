// ── Task Status Enum ────────────────────────────────────────────

enum TaskStatus {
  todo('To-Do'),
  inProgress('In Progress'),
  done('Done');

  final String value;
  const TaskStatus(this.value);

  /// Parse from the API string value (e.g. "In Progress").
  factory TaskStatus.fromJson(String json) {
    return TaskStatus.values.firstWhere(
      (e) => e.value == json,
      orElse: () => TaskStatus.todo,
    );
  }

  String toJson() => value;
}

// ── Task Brief (nested blocker / dependent reference) ───────────

class TaskBrief {
  final int id;
  final String title;
  final TaskStatus status;

  const TaskBrief({
    required this.id,
    required this.title,
    required this.status,
  });

  factory TaskBrief.fromJson(Map<String, dynamic> json) {
    return TaskBrief(
      id: json['id'] as int,
      title: json['title'] as String,
      status: TaskStatus.fromJson(json['status'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'status': status.toJson(),
      };
}

// ── Task Model ──────────────────────────────────────────────────

class Task {
  final int id;
  final String title;
  final String? description;
  final String? dueDate;
  final TaskStatus status;
  final int? blockedById;
  final TaskBrief? blocker;
  final List<TaskBrief> dependents;

  const Task({
    required this.id,
    required this.title,
    this.description,
    this.dueDate,
    this.status = TaskStatus.todo,
    this.blockedById,
    this.blocker,
    this.dependents = const [],
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'] as int,
      title: json['title'] as String,
      description: json['description'] as String?,
      dueDate: json['due_date'] as String?,
      status: TaskStatus.fromJson(json['status'] as String),
      blockedById: json['blocked_by_id'] as int?,
      blocker: json['blocker'] != null
          ? TaskBrief.fromJson(json['blocker'] as Map<String, dynamic>)
          : null,
      dependents: (json['dependents'] as List<dynamic>?)
              ?.map((e) => TaskBrief.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'due_date': dueDate,
        'status': status.toJson(),
        'blocked_by_id': blockedById,
        'blocker': blocker?.toJson(),
        'dependents': dependents.map((e) => e.toJson()).toList(),
      };

  /// Create a modified copy of this task.
  Task copyWith({
    int? id,
    String? title,
    String? Function()? description,
    String? Function()? dueDate,
    TaskStatus? status,
    int? Function()? blockedById,
    TaskBrief? Function()? blocker,
    List<TaskBrief>? dependents,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description != null ? description() : this.description,
      dueDate: dueDate != null ? dueDate() : this.dueDate,
      status: status ?? this.status,
      blockedById: blockedById != null ? blockedById() : this.blockedById,
      blocker: blocker != null ? blocker() : this.blocker,
      dependents: dependents ?? this.dependents,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Task &&
          other.id == id &&
          other.title == title &&
          other.description == description &&
          other.dueDate == dueDate &&
          other.status == status &&
          other.blockedById == blockedById);

  @override
  int get hashCode => Object.hash(id, title, description, dueDate, status, blockedById);

  @override
  String toString() => 'Task(id=$id, title="$title", status=${status.value})';
}
