import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../data/database/app_database.dart';
import '../../state/library_provider.dart';
import '../widgets/tools/tool_common.dart';

class _ReviewComment {
  final String id;
  final String author;
  final String text;
  final String createdAt;

  const _ReviewComment({
    required this.id,
    required this.author,
    required this.text,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'author': author,
    'text': text,
    'createdAt': createdAt,
  };

  factory _ReviewComment.fromJson(Map<String, dynamic> json) => _ReviewComment(
    id: json['id'] as String? ?? '',
    author: json['author'] as String? ?? 'Reviewer',
    text: json['text'] as String? ?? '',
    createdAt: json['createdAt'] as String? ?? '',
  );

  String get formattedTime {
    final parsed = DateTime.tryParse(createdAt);
    if (parsed == null) return '';
    final local = parsed.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.day)}-${two(local.month)}-${local.year} ${two(local.hour)}:${two(local.minute)}';
  }
}

/// Module 47: Collaboration & Sharing — collect reviewer comments per document.
class CollaborationScreen extends ConsumerStatefulWidget {
  const CollaborationScreen({super.key});

  @override
  ConsumerState<CollaborationScreen> createState() =>
      _CollaborationScreenState();
}

class _CollaborationScreenState extends ConsumerState<CollaborationScreen> {
  static const _prefKey = 'collaboration_comments_v1';
  static const _generalKey = '__general__';
  static const _uuid = Uuid();

  String _documentKey = _generalKey;
  Map<String, List<_ReviewComment>> _all = {};
  bool _loading = true;
  final bool _busy = false;
  final _authorController = TextEditingController();
  final _commentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _authorController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final map = <String, List<_ReviewComment>>{};
    try {
      final raw = await AppDatabase.instance.getPreference(_prefKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is List) {
              map[key.toString()] = value
                  .whereType<Map>()
                  .map(
                    (e) => _ReviewComment.fromJson(Map<String, dynamic>.from(e)),
                  )
                  .where((c) => c.id.isNotEmpty)
                  .toList();
            }
          });
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _all = map;
      _loading = false;
    });
  }

  Future<void> _save() async {
    try {
      final encoded = <String, dynamic>{};
      _all.forEach((key, value) {
        encoded[key] = value.map((c) => c.toJson()).toList();
      });
      await AppDatabase.instance.setPreference(_prefKey, jsonEncode(encoded));
    } catch (_) {}
  }

  Future<void> _addComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) {
      showToolSnack(context, 'Write a review comment first.', isError: true);
      return;
    }
    final author = _authorController.text.trim().isEmpty
        ? 'Reviewer'
        : _authorController.text.trim();
    final comment = _ReviewComment(
      id: _uuid.v4(),
      author: author,
      text: text,
      createdAt: DateTime.now().toIso8601String(),
    );
    setState(() {
      _all = {
        ..._all,
        _documentKey: [comment, ...(_all[_documentKey] ?? const [])],
      };
      _commentController.clear();
    });
    await _save();
    if (mounted) showToolSnack(context, 'Review comment added.');
  }

  Future<void> _deleteComment(String id) async {
    setState(() {
      _all = {
        ..._all,
        _documentKey: (_all[_documentKey] ?? const [])
            .where((c) => c.id != id)
            .toList(),
      };
    });
    await _save();
  }

  void _copySummary(String documentLabel) {
    final comments = _all[_documentKey] ?? const <_ReviewComment>[];
    final buffer = StringBuffer()
      ..writeln('ReadNext review summary · $documentLabel')
      ..writeln('Comments: ${comments.length}')
      ..writeln();
    for (int i = comments.length - 1; i >= 0; i--) {
      final c = comments[i];
      buffer.writeln('${comments.length - i}. ${c.author} (${c.formattedTime})');
      buffer.writeln('   ${c.text}');
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    showToolSnack(context, 'Review summary copied to clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final library = ref.watch(libraryProvider);
    final items = library.activeItems;
    final selectedItem = _documentKey == _generalKey
        ? null
        : items.where((i) => (i.path ?? i.id) == _documentKey).firstOrNull;
    final documentLabel = _documentKey == _generalKey
        ? 'General review thread'
        : selectedItem?.title ?? 'Document';
    final comments = _all[_documentKey] ?? const <_ReviewComment>[];
    final totalComments = _all.values.fold<int>(0, (s, l) => s + l.length);

    return ToolScaffold(
      title: 'Collaboration & Sharing',
      subtitle:
          'Collect reviewer comments per document, keep feedback organised and copy a share-ready review summary.',
      icon: Icons.groups_outlined,
      accent: const Color(0xFFDB2777),
      children: [
        ToolSectionCard(
          title: 'Review thread',
          icon: Icons.forum_outlined,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFDB2777).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$totalComments comment${totalComments == 1 ? '' : 's'} total',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFFDB2777),
              ),
            ),
          ),
          child: DropdownButtonFormField<String>(
            initialValue: _documentKey,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Document thread',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.description_outlined),
            ),
            items: [
              DropdownMenuItem(
                value: _generalKey,
                child: Text(
                  'General review thread (${_all[_generalKey]?.length ?? 0})',
                ),
              ),
              for (final item in items)
                DropdownMenuItem(
                  value: item.path ?? item.id,
                  child: Text(
                    '${item.title} (${_all[item.path ?? item.id]?.length ?? 0})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) setState(() => _documentKey = value);
                  },
          ),
        ),
        ToolSectionCard(
          title: 'Add a review comment',
          icon: Icons.rate_review_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _authorController,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: 'Reviewer name',
                  hintText: 'e.g. Priya',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('collab_comment_field'),
                controller: _commentController,
                enabled: !_busy,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Comment',
                  hintText: 'e.g. Please update the totals on page 2 before approval.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  FilledButton.icon(
                    key: const Key('collab_add_button'),
                    onPressed: _busy ? null : _addComment,
                    icon: const Icon(Icons.add_comment_outlined, size: 18),
                    label: const Text('Add Comment'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: comments.isEmpty
                        ? null
                        : () => _copySummary(documentLabel),
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text('Copy Review Summary'),
                  ),
                ],
              ),
            ],
          ),
        ),
        ToolSectionCard(
          title: 'Comments on $documentLabel (${comments.length})',
          icon: Icons.comments_disabled_outlined,
          child: _loading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                )
              : comments.isEmpty
              ? ToolEmptyState(
                  icon: Icons.forum_outlined,
                  title: 'No review comments yet',
                  message:
                      'Add the first comment for $documentLabel. Comments stay on this device and can be shared as a text summary.',
                )
              : Column(
                  children: [
                    for (final comment in comments)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: theme.dividerColor.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: const Color(
                                0xFFDB2777,
                              ).withValues(alpha: 0.16),
                              child: Text(
                                comment.author.isNotEmpty
                                    ? comment.author[0].toUpperCase()
                                    : 'R',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFDB2777),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          comment.author,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        comment.formattedTime,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: theme.colorScheme.onSurface
                                              .withValues(alpha: 0.55),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    comment.text,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Delete comment',
                              onPressed: () => _deleteComment(comment.id),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
