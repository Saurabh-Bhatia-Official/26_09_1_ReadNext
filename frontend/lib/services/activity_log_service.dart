import 'dart:convert';

import '../data/database/app_database.dart';

/// A single operation performed by the user (merge, compress, export, etc.).
class ActivityEntry {
  final String id;
  final String operation;
  final String title;
  final String? detail;
  final String? outputPath;
  final DateTime timestamp;
  final bool success;

  const ActivityEntry({
    required this.id,
    required this.operation,
    required this.title,
    this.detail,
    this.outputPath,
    required this.timestamp,
    this.success = true,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'operation': operation,
    'title': title,
    'detail': detail,
    'outputPath': outputPath,
    'timestamp': timestamp.toIso8601String(),
    'success': success,
  };

  factory ActivityEntry.fromJson(Map<String, dynamic> json) => ActivityEntry(
    id: json['id'] as String? ?? '',
    operation: json['operation'] as String? ?? 'Operation',
    title: json['title'] as String? ?? '',
    detail: json['detail'] as String?,
    outputPath: json['outputPath'] as String?,
    timestamp:
        DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
    success: json['success'] as bool? ?? true,
  );

  /// Export/convert style entries are the ones with a saved output file.
  bool get hasOutput => outputPath != null && outputPath!.trim().isNotEmpty;

  String get formattedTime {
    final local = timestamp.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.day.toString().padLeft(2, '0')} ${_months[local.month - 1]} ${local.year}, '
        '${two(local.hour)}:${two(local.minute)}';
  }

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
}

/// Persists operation history used by "PDF Export & History",
/// "Advanced Analytics & History" and "Enterprise Tools".
class ActivityLogService {
  static const String prefKey = 'activity_history_v1';
  static const int _maxEntries = 250;
  static int _counter = 0;

  static Future<List<ActivityEntry>> load() async {
    try {
      final raw = await AppDatabase.instance.getPreference(prefKey);
      if (raw == null || raw.trim().isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => ActivityEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<ActivityEntry> add({
    required String operation,
    required String title,
    String? detail,
    String? outputPath,
    bool success = true,
  }) async {
    final entry = ActivityEntry(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_counter++}',
      operation: operation,
      title: title,
      detail: detail,
      outputPath: outputPath,
      timestamp: DateTime.now(),
      success: success,
    );
    try {
      final entries = await load();
      entries.insert(0, entry);
      if (entries.length > _maxEntries) {
        entries.removeRange(_maxEntries, entries.length);
      }
      await AppDatabase.instance.setPreference(
        prefKey,
        jsonEncode(entries.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      // History persistence is best-effort.
    }
    return entry;
  }

  static Future<void> clear() async {
    try {
      await AppDatabase.instance.setPreference(prefKey, '[]');
    } catch (_) {}
  }
}
