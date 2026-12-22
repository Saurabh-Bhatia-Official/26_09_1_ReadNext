import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../core/local_storage/file_storage.dart';
import '../core/services/pdf_text_extractor.dart';
import '../data/database/app_database.dart';
import 'file_service.dart';

class LibraryFolder {
  final String id;
  final String name;
  final int colorValue;
  final String createdAt;

  const LibraryFolder({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.createdAt,
  });

  LibraryFolder copyWith({String? name, int? colorValue}) => LibraryFolder(
    id: id,
    name: name ?? this.name,
    colorValue: colorValue ?? this.colorValue,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'colorValue': colorValue,
    'createdAt': createdAt,
  };

  factory LibraryFolder.fromJson(Map<String, dynamic> json) => LibraryFolder(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'Folder',
    colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF2563EB,
    createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
  );
}

class LibraryTag {
  final String id;
  final String name;
  final String category;
  final int colorValue;
  final String createdAt;

  const LibraryTag({
    required this.id,
    required this.name,
    this.category = 'General',
    this.colorValue = 0xFF2563EB,
    required this.createdAt,
  });

  LibraryTag copyWith({String? name, String? category, int? colorValue}) =>
      LibraryTag(
        id: id,
        name: name ?? this.name,
        category: category ?? this.category,
        colorValue: colorValue ?? this.colorValue,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'colorValue': colorValue,
    'createdAt': createdAt,
  };

  factory LibraryTag.fromJson(Map<String, dynamic> json) => LibraryTag(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'Tag',
    category: json['category'] as String? ?? 'General',
    colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF2563EB,
    createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
  );
}

class LibraryItem {
  final String id;
  final String title;
  final String? path;
  final String? storageKey;
  final String? folderId;
  final List<String> tags;
  final bool isFavorite;
  final bool isPinned;
  final bool isTrashed;
  final String? trashedAt;
  final String addedAt;
  final int pageCount;
  final int lastPage;
  final double readingProgress;
  final String? lastOpenedAt;
  final int sizeBytes;
  final bool isSampleFallback;

  const LibraryItem({
    required this.id,
    required this.title,
    this.path,
    this.storageKey,
    this.folderId,
    this.tags = const [],
    this.isFavorite = false,
    this.isPinned = false,
    this.isTrashed = false,
    this.trashedAt,
    required this.addedAt,
    this.pageCount = 0,
    this.lastPage = 1,
    this.readingProgress = 0.0,
    this.lastOpenedAt,
    this.sizeBytes = 0,
    this.isSampleFallback = false,
  });

  LibraryItem copyWith({
    String? title,
    String? path,
    String? storageKey,
    String? folderId,
    bool clearFolder = false,
    List<String>? tags,
    bool? isFavorite,
    bool? isPinned,
    bool? isTrashed,
    String? trashedAt,
    bool clearTrashedAt = false,
    int? pageCount,
    int? lastPage,
    double? readingProgress,
    String? lastOpenedAt,
    bool clearLastOpenedAt = false,
    int? sizeBytes,
    bool? isSampleFallback,
  }) {
    return LibraryItem(
      id: id,
      title: title ?? this.title,
      path: path ?? this.path,
      storageKey: storageKey ?? this.storageKey,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      isPinned: isPinned ?? this.isPinned,
      isTrashed: isTrashed ?? this.isTrashed,
      trashedAt: clearTrashedAt ? null : (trashedAt ?? this.trashedAt),
      addedAt: addedAt,
      pageCount: pageCount ?? this.pageCount,
      lastPage: lastPage ?? this.lastPage,
      readingProgress: readingProgress ?? this.readingProgress,
      lastOpenedAt: clearLastOpenedAt
          ? null
          : (lastOpenedAt ?? this.lastOpenedAt),
      sizeBytes: sizeBytes ?? this.sizeBytes,
      isSampleFallback: isSampleFallback ?? this.isSampleFallback,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'path': path,
    'storageKey': storageKey,
    'folderId': folderId,
    'tags': tags,
    'isFavorite': isFavorite,
    'isPinned': isPinned,
    'isTrashed': isTrashed,
    'trashedAt': trashedAt,
    'addedAt': addedAt,
    'pageCount': pageCount,
    'lastPage': lastPage,
    'readingProgress': readingProgress,
    'lastOpenedAt': lastOpenedAt,
    'sizeBytes': sizeBytes,
    'isSampleFallback': isSampleFallback,
  };

  factory LibraryItem.fromJson(Map<String, dynamic> json) => LibraryItem(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? 'Document.pdf',
    path: json['path'] as String?,
    storageKey: json['storageKey'] as String?,
    folderId: json['folderId'] as String?,
    tags: (json['tags'] as List?)?.whereType<String>().toList() ?? const [],
    isFavorite: json['isFavorite'] == true,
    isPinned: json['isPinned'] == true,
    isTrashed: json['isTrashed'] == true,
    trashedAt: json['trashedAt'] as String?,
    addedAt: json['addedAt'] as String? ?? DateTime.now().toIso8601String(),
    pageCount: (json['pageCount'] as num?)?.toInt() ?? 0,
    lastPage: ((json['lastPage'] as num?)?.toInt() ?? 1).clamp(1, 999999),
    readingProgress: (json['readingProgress'] as num?)?.toDouble() ?? 0.0,
    lastOpenedAt: json['lastOpenedAt'] as String?,
    sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
    isSampleFallback: json['isSampleFallback'] == true,
  );

  bool get hasLocalFile {
    if (storageKey != null && storageKey!.isNotEmpty) return true;
    final itemPath = path;
    if (itemPath == null || itemPath.isEmpty) return false;
    if (kIsWeb) return false;
    try {
      return File(itemPath).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// Days remaining until automatic 30-day trash cleanup.
  int? get daysUntilPurge {
    if (!isTrashed || trashedAt == null) return null;
    final trashedDate = DateTime.tryParse(trashedAt!);
    if (trashedDate == null) return null;
    final elapsed = DateTime.now().difference(trashedDate).inDays;
    return (30 - elapsed).clamp(0, 30);
  }

  String get sizeLabel {
    if (sizeBytes <= 0) return '—';
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

/// Local-first persistence for the Library workspace (folders, favorites,
/// pinned items, colored tags, offline text index, and trash with 30-day auto-purge).
class LibraryService {
  static const String foldersKey = 'library_folders_v1';
  static const String itemsKey = 'library_items_v1';
  static const String tagsKey = 'library_tags_v1';
  static const String textIndexKey = 'library_text_index_v1';
  static const String seededKey = 'library_seeded_v1';
  static const Uuid _uuid = Uuid();

  static int _safePageCount(List<int> bytes) {
    try {
      return PdfTextExtractor.parse(Uint8List.fromList(bytes)).pageCount;
    } catch (_) {
      return 0;
    }
  }

  /// Lightweight pure-Dart page counter for imported PDFs.
  static int probePageCount(List<int> bytes) => _safePageCount(bytes);

  static String extractPlainText(Uint8List bytes) {
    try {
      return PdfTextExtractor.parse(bytes).fullText;
    } catch (_) {
      return '';
    }
  }

  static String computeChecksum(List<int> bytes) =>
      sha256.convert(bytes).toString();

  static Future<List<LibraryFolder>> loadFolders() async {
    try {
      final raw = await AppDatabase.instance.getPreference(foldersKey);
      if (raw == null || raw.trim().isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => LibraryFolder.fromJson(Map<String, dynamic>.from(e)))
          .where((f) => f.id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveFolders(List<LibraryFolder> folders) async {
    try {
      await AppDatabase.instance.setPreference(
        foldersKey,
        jsonEncode(folders.map((f) => f.toJson()).toList()),
      );
    } catch (_) {}
  }

  static Future<List<LibraryTag>> loadTags() async {
    try {
      final raw = await AppDatabase.instance.getPreference(tagsKey);
      if (raw == null || raw.trim().isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => LibraryTag.fromJson(Map<String, dynamic>.from(e)))
          .where((t) => t.id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveTags(List<LibraryTag> tags) async {
    try {
      await AppDatabase.instance.setPreference(
        tagsKey,
        jsonEncode(tags.map((t) => t.toJson()).toList()),
      );
    } catch (_) {}
  }

  static Future<Map<String, String>> loadTextIndex() async {
    try {
      final raw = await AppDatabase.instance.getPreference(textIndexKey);
      if (raw == null || raw.trim().isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveTextIndex(Map<String, String> index) async {
    try {
      await AppDatabase.instance.setPreference(textIndexKey, jsonEncode(index));
    } catch (_) {}
  }

  static Future<List<LibraryItem>> loadItems() async {
    try {
      final raw = await AppDatabase.instance.getPreference(itemsKey);
      if (raw == null || raw.trim().isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => LibraryItem.fromJson(Map<String, dynamic>.from(e)))
          .where((i) => i.id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveItems(List<LibraryItem> items) async {
    try {
      await AppDatabase.instance.setPreference(
        itemsKey,
        jsonEncode(items.map((i) => i.toJson()).toList()),
      );
    } catch (_) {}
  }

  static Future<bool> isSeeded() async {
    try {
      return await AppDatabase.instance.getPreference(seededKey) == 'true';
    } catch (_) {
      return false;
    }
  }

  static Future<void> markSeeded() async {
    try {
      await AppDatabase.instance.setPreference(seededKey, 'true');
    } catch (_) {}
  }

  static Future<String?> storeBytes(
    String storageKey,
    Uint8List bytes,
  ) async {
    try {
      return await LocalFileStorage.saveBytes(storageKey, bytes);
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List?> readItemBytes(LibraryItem item) async {
    if (item.storageKey != null && item.storageKey!.isNotEmpty) {
      try {
        final stored = await LocalFileStorage.readBytes(
          item.storageKey!,
          localPath: item.path,
        );
        if (stored != null && stored.isNotEmpty) return stored;
      } catch (_) {}
    }
    if (!kIsWeb && item.path != null && item.path!.isNotEmpty) {
      try {
        final f = File(item.path!);
        if (await f.exists()) return await f.readAsBytes();
      } catch (_) {}
    }
    return null;
  }

  static Future<void> deleteItemBytes(LibraryItem item) async {
    if (item.storageKey != null && item.storageKey!.isNotEmpty) {
      try {
        await LocalFileStorage.deleteBytes(
          item.storageKey!,
          localPath: item.path,
        );
      } catch (_) {}
    }
  }

  /// Removes items whose `trashedAt` is older than 30 days.
  static Future<({List<LibraryItem> items, int purgedCount})>
  purgeExpiredTrash(List<LibraryItem> items) async {
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final kept = <LibraryItem>[];
    int purged = 0;
    for (final item in items) {
      if (item.isTrashed && item.trashedAt != null) {
        final dt = DateTime.tryParse(item.trashedAt!);
        if (dt != null && dt.isBefore(cutoff)) {
          await deleteItemBytes(item);
          purged++;
          continue;
        }
      }
      kept.add(item);
    }
    return (items: kept, purgedCount: purged);
  }

  static Future<String?> _writeSampleFile(
    String storageKey,
    String fileName,
    List<int> bytes,
  ) async {
    final uBytes = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    final stored = await storeBytes(storageKey, uBytes);
    if (stored != null) return stored;
    if (kIsWeb) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final libraryDir = Directory(p.join(dir.path, 'ReadNext Library'));
      await libraryDir.create(recursive: true);
      final file = File(p.join(libraryDir.path, fileName));
      await file.writeAsBytes(uBytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  /// First-run content so Library, Favorites, Tags and Trash are immediately
  /// useful on a fresh installation.
  static Future<
    ({
      List<LibraryFolder> folders,
      List<LibraryTag> tags,
      List<LibraryItem> items,
      Map<String, String> textIndex,
    })
  >
  seedDefaults() async {
    final now = DateTime.now().toIso8601String();
    final folders = <LibraryFolder>[
      LibraryFolder(
        id: 'folder_work',
        name: 'Work',
        colorValue: 0xFF2563EB,
        createdAt: now,
      ),
      LibraryFolder(
        id: 'folder_personal',
        name: 'Personal',
        colorValue: 0xFF059669,
        createdAt: now,
      ),
      LibraryFolder(
        id: 'folder_study',
        name: 'Study',
        colorValue: 0xFFD97706,
        createdAt: now,
      ),
    ];

    final tags = <LibraryTag>[
      LibraryTag(
        id: 'tag_guide',
        name: 'guide',
        category: 'Reference',
        colorValue: 0xFF7C3AED,
        createdAt: now,
      ),
      LibraryTag(
        id: 'tag_readnext',
        name: 'readnext',
        category: 'General',
        colorValue: 0xFF2563EB,
        createdAt: now,
      ),
      LibraryTag(
        id: 'tag_proposal',
        name: 'proposal',
        category: 'Work',
        colorValue: 0xFF059669,
        createdAt: now,
      ),
      LibraryTag(
        id: 'tag_2026',
        name: '2026',
        category: 'Year',
        colorValue: 0xFFD97706,
        createdAt: now,
      ),
      LibraryTag(
        id: 'tag_notes',
        name: 'notes',
        category: 'Study',
        colorValue: 0xFF0891B2,
        createdAt: now,
      ),
    ];

    List<int>? sampleBytes;
    try {
      sampleBytes = await FileService.loadSamplePdf();
    } catch (_) {
      sampleBytes = null;
    }

    final items = <LibraryItem>[];
    final textIndex = <String, String>{};
    if (sampleBytes != null && sampleBytes.isNotEmpty) {
      final uBytes = Uint8List.fromList(sampleBytes);
      final pages = _safePageCount(uBytes);
      final sampleText = extractPlainText(uBytes);
      final definitions = <({
        String title,
        String fileName,
        String folderId,
        List<String> tags,
        bool favorite,
        bool pinned,
      })>[
        (
          title: 'ReadNext Feature Guide.pdf',
          fileName: 'ReadNext Feature Guide.pdf',
          folderId: 'folder_work',
          tags: ['guide', 'readnext'],
          favorite: true,
          pinned: true,
        ),
        (
          title: 'Project Proposal.pdf',
          fileName: 'Project Proposal.pdf',
          folderId: 'folder_work',
          tags: ['proposal', '2026'],
          favorite: false,
          pinned: false,
        ),
        (
          title: 'Study Notes.pdf',
          fileName: 'Study Notes.pdf',
          folderId: 'folder_personal',
          tags: ['notes'],
          favorite: false,
          pinned: false,
        ),
      ];
      for (final def in definitions) {
        final id = _uuid.v4();
        final sKey = '${id}_${def.fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}';
        final path = await _writeSampleFile(sKey, def.fileName, uBytes);
        items.add(
          LibraryItem(
            id: id,
            title: def.title,
            path: path,
            storageKey: sKey,
            folderId: def.folderId,
            tags: def.tags,
            isFavorite: def.favorite,
            isPinned: def.pinned,
            addedAt: now,
            pageCount: pages,
            sizeBytes: uBytes.length,
            isSampleFallback: path == null,
          ),
        );
        if (sampleText.isNotEmpty) {
          textIndex[id] = sampleText;
        }
      }
    }
    return (folders: folders, tags: tags, items: items, textIndex: textIndex);
  }

  /// Builds a fresh library item from raw PDF bytes (used for imports and
  /// the "Add sample document" action).
  static Future<LibraryItem> itemFromBytes({
    required String title,
    required List<int> bytes,
    String? folderId,
    List<String> tags = const [],
  }) async {
    var fileName = title.toLowerCase().endsWith('.pdf') ? title : '$title.pdf';
    fileName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final id = _uuid.v4();
    final sKey = '${id}_${fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}';
    final path = await _writeSampleFile(sKey, fileName, bytes);
    return LibraryItem(
      id: id,
      title: fileName,
      path: path,
      storageKey: sKey,
      folderId: folderId,
      tags: tags,
      addedAt: DateTime.now().toIso8601String(),
      pageCount: _safePageCount(bytes),
      sizeBytes: bytes.length,
      isSampleFallback: path == null,
    );
  }
}
