enum UsageEventType { breakCompleted, blinkTrainingCompleted }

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
    return UsageEvent(
      id: map['id'] as int,
      type: UsageEventType.values.firstWhere((value) => value.name == typeName),
      completedAt: DateTime.fromMillisecondsSinceEpoch(map['completed_at'] as int),
      durationSeconds: map['duration_seconds'] as int,
    );
  }
}
