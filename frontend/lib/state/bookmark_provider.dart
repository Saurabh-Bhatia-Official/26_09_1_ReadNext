import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../data/database/app_database.dart';
import '../../data/models/bookmark_model.dart';
import '../../services/pdf/i_pdf_engine.dart';
import 'backend_providers.dart';

class BookmarkState {
  final List<BookmarkModel> bookmarks;
  final List<OutlineItemModel> outline;

  const BookmarkState({
    this.bookmarks = const [],
    this.outline = const [],
  });

  BookmarkState copyWith({
    List<BookmarkModel>? bookmarks,
    List<OutlineItemModel>? outline,
  }) {
    return BookmarkState(
      bookmarks: bookmarks ?? this.bookmarks,
      outline: outline ?? this.outline,
    );
  }
}

class BookmarkNotifier extends Notifier<BookmarkState> {
  @override
  BookmarkState build() {
    return const BookmarkState();
  }

  Future<void> loadForDocument(String? docKey, IPdfEngine engine) async {
    final outlineItems = await engine.getOutline();
    List<BookmarkModel> userBookmarks = [];
    if (docKey != null && docKey.isNotEmpty) {
      try {
        userBookmarks = await AppDatabase.instance.getBookmarksForDocument(docKey);
      } catch (_) {}
      final userId = ref.read(activeUserIdProvider);
      if (userId != null) {
        try {
          final repoBookmarks = await ref
              .read(libraryRepoProvider)
              .listBookmarks(userId, docKey);
          final existingIds = userBookmarks.map((b) => b.id).toSet();
          for (final b in repoBookmarks) {
            if (!existingIds.contains(b.id)) {
              userBookmarks.add(
                BookmarkModel(
                  id: b.id,
                  documentPath: b.documentId,
                  pageNumber: b.pageNumber,
                  title: b.title,
                  createdAt: DateTime.fromMillisecondsSinceEpoch(b.createdAt),
                ),
              );
            }
          }
        } catch (_) {}
      }
    }
    state = state.copyWith(
      outline: outlineItems,
      bookmarks: userBookmarks,
    );
  }

  Future<void> addBookmark(String docKey, int pageNumber, String title) async {
    final cleanTitle = title.isEmpty ? 'Page $pageNumber Bookmark' : title;
    final newBookmark = BookmarkModel(
      id: const Uuid().v4(),
      documentPath: docKey,
      pageNumber: pageNumber,
      title: cleanTitle,
    );
    try {
      await AppDatabase.instance.addBookmark(newBookmark);
    } catch (_) {}
    final userId = ref.read(activeUserIdProvider);
    if (userId != null) {
      try {
        await ref.read(libraryRepoProvider).addBookmark(
              userId: userId,
              documentId: docKey,
              pageNumber: pageNumber,
              title: cleanTitle,
            );
        await ref.read(syncServiceProvider).refreshPendingCount();
      } catch (_) {}
    }
    state = state.copyWith(bookmarks: [...state.bookmarks, newBookmark]);
  }

  Future<void> deleteBookmark(String id) async {
    try {
      await AppDatabase.instance.deleteBookmark(id);
    } catch (_) {}
    final userId = ref.read(activeUserIdProvider);
    if (userId != null) {
      try {
        await ref.read(libraryRepoProvider).deleteBookmark(userId, id);
        await ref.read(syncServiceProvider).refreshPendingCount();
      } catch (_) {}
    }
    state = state.copyWith(
      bookmarks: state.bookmarks.where((b) => b.id != id).toList(),
    );
  }
}

final bookmarkProvider = NotifierProvider<BookmarkNotifier, BookmarkState>(
  BookmarkNotifier.new,
);
