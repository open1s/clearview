import 'dart:io';

import 'package:file_selector/file_selector.dart';

import '../models/usage_event.dart';
import 'usage_event_store.dart';

class UsageExportService {
  const UsageExportService(this._store);

  final UsageEventStore _store;

  Future<String?> exportCsv() async {
    final location = await getSaveLocation(
      suggestedName: 'clearview-usage.csv',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'CSV', extensions: ['csv']),
      ],
    );
    if (location == null) return null;

    final events = await _store.listSince(DateTime.fromMillisecondsSinceEpoch(0));
    final rows = <String>[
      'id,event_type,completed_at,duration_seconds',
      for (final event in events)
        '${event.id},${event.type.name},${event.completedAt.toUtc().toIso8601String()},${event.durationSeconds}',
    ];
    await File(location.path).writeAsString('${rows.join('\n')}\n', flush: true);
    return location.path;
  }
}
