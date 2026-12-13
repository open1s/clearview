/// FR-06 event taxonomy: routine completions reconcile with what the user
/// actually finished; guidance signal events record what the product offered
/// and what the user chose. Deferred/dismissed signals must never be counted
/// as completions.
enum UsageEventType {
  breakCompleted,
  blinkTrainingCompleted,
  offered,
  accepted,
  deferred,
  skipped,
  interrupted;

  /// The two completion types the statistics aggregate on.
  bool get isRoutineCompletion =>
      this == breakCompleted || this == blinkTrainingCompleted;

  static UsageEventType? tryParse(String name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}

class UsageEvent {
  const UsageEvent({
    required this.id,
    required this.type,
    required this.completedAt,
    required this.durationSeconds,
  });

  final int id;
  final UsageEventType type;
  final DateTime completedAt;
  final int durationSeconds;

  Map<String, Object?> toDatabaseMap() => {
        'id': id == 0 ? null : id,
        'type': type.name,
        'completed_at': completedAt.millisecondsSinceEpoch,
        'duration_seconds': durationSeconds,
      };

  factory UsageEvent.fromDatabaseMap(Map<String, Object?> map) {
    final typeName = map['type'] as String;
    final type = UsageEventType.tryParse(typeName);
    if (type == null) {
      throw ArgumentError.value(typeName, 'type', 'Unknown usage event type.');
    }
    return UsageEvent(
      id: map['id'] as int,
      type: type,
      completedAt: DateTime.fromMillisecondsSinceEpoch(map['completed_at'] as int),
      durationSeconds: map['duration_seconds'] as int,
    );
  }
}
