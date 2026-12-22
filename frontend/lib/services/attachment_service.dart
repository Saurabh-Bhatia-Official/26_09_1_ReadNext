import 'dart:convert';
import 'dart:io';

import '../data/database/app_database.dart';

class AttachmentRecord {
  final String name;
  final String path;
  final int sizeBytes;
  final DateTime addedAt;

  const AttachmentRecord({
    required this.name,
    required this.path,
    required this.sizeBytes,
    required this.addedAt,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'path': path,
    'sizeBytes': sizeBytes,
    'addedAt': addedAt.toIso8601String(),
  };

  factory AttachmentRecord.fromJson(Map<String, dynamic> json) =>
      AttachmentRecord(
        name: json['name'] as String? ?? 'Attachment',
        path: json['path'] as String? ?? '',
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        addedAt:
            DateTime.tryParse(json['addedAt'] as String? ?? '') ??
            DateTime.now(),
      );

  String get sizeLabel {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

/// Stores supporting file attachments keyed by document path/title.
class AttachmentService {
  static const String prefKey = 'attachments_v1';

  static Future<Map<String, List<AttachmentRecord>>> loadAll() async {
    try {
      final raw = await AppDatabase.instance.getPreference(prefKey);
      if (raw == null || raw.trim().isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final result = <String, List<AttachmentRecord>>{};
      decoded.forEach((key, value) {
        if (value is List) {
          result[key.toString()] = value
              .whereType<Map>()
              .map((e) => AttachmentRecord.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  static Future<void> _saveAll(
    Map<String, List<AttachmentRecord>> all,
  ) async {
    try {
      final encoded = <String, dynamic>{};
      all.forEach((key, value) {
        encoded[key] = value.map((e) => e.toJson()).toList();
      });
      await AppDatabase.instance.setPreference(prefKey, jsonEncode(encoded));
    } catch (_) {}
  }

  static Future<List<AttachmentRecord>> loadFor(String documentKey) async {
    final all = await loadAll();
    return all[documentKey] ?? const [];
  }

  static Future<List<AttachmentRecord>> addPickedFiles(
    String documentKey,
    List<({String name, String path, int sizeBytes})> pickedFiles,
  ) async {
    final all = await loadAll();
    final list = List<AttachmentRecord>.from(all[documentKey] ?? const []);
    for (final f in pickedFiles) {
      list.add(
        AttachmentRecord(
          name: f.name,
          path: f.path,
          sizeBytes: f.sizeBytes,
          addedAt: DateTime.now(),
        ),
      );
    }
    all[documentKey] = list;
    await _saveAll(all);
    return list;
  }

  static Future<List<AttachmentRecord>> addFiles(
    String documentKey,
    List<String> paths,
  ) async {
    final all = await loadAll();
    final list = List<AttachmentRecord>.from(all[documentKey] ?? const []);
    for (final path in paths) {
      final name = path.split(RegExp(r'[\\/]')).last;
      var size = 0;
      try {
        size = await File(path).length();
      } catch (_) {}
      list.add(
        AttachmentRecord(
          name: name,
          path: path,
          sizeBytes: size,
          addedAt: DateTime.now(),
        ),
      );
    }
    all[documentKey] = list;
    await _saveAll(all);
    return list;
  }

  static Future<List<AttachmentRecord>> remove(
    String documentKey,
    String path,
  ) async {
    final all = await loadAll();
    final list = List<AttachmentRecord>.from(all[documentKey] ?? const [])
      ..removeWhere((a) => a.path == path);
    all[documentKey] = list;
    await _saveAll(all);
    return list;
  }
}
