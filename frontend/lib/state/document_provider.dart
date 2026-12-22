import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/database/app_database.dart';
import '../../data/models/pdf_document_meta.dart';
import '../../data/models/recent_document.dart';
import '../../services/file_service.dart';
import '../../services/library_service.dart';
import '../../services/pdf/i_pdf_engine.dart';
import '../../services/pdf/pdfx_engine_impl.dart';
import 'library_provider.dart';
import 'navigation_provider.dart';
import 'settings_provider.dart';

class DocumentState {
  final bool isLoading;
  final String? error;
  final IPdfEngine engine;
  final PdfDocumentMeta metadata;
  final String? currentPath;
  final String? documentId;
  final Uint8List? currentBytes;
  final bool isPasswordProtected;

  const DocumentState({
    required this.isLoading,
    this.error,
    required this.engine,
    required this.metadata,
    this.currentPath,
    this.documentId,
    this.currentBytes,
    this.isPasswordProtected = false,
  });

  bool get hasDocument => engine.isOpen;

  /// Stable identifier for persisting bookmarks, annotations, notes and reading progress
  /// across both native paths and Web/memory-backed library items.
  String get persistenceKey =>
      (documentId != null && documentId!.isNotEmpty)
          ? documentId!
          : (currentPath != null && currentPath!.isNotEmpty)
              ? currentPath!
              : (metadata.title.isNotEmpty ? metadata.title : 'sample.pdf');

  DocumentState copyWith({
    bool? isLoading,
    String? error,
    IPdfEngine? engine,
    PdfDocumentMeta? metadata,
    String? currentPath,
    bool clearCurrentPath = false,
    String? documentId,
    bool clearDocumentId = false,
    Uint8List? currentBytes,
    bool clearCurrentBytes = false,
    bool? isPasswordProtected,
  }) {
    return DocumentState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      engine: engine ?? this.engine,
      metadata: metadata ?? this.metadata,
      currentPath: clearCurrentPath ? null : (currentPath ?? this.currentPath),
      documentId: clearDocumentId ? null : (documentId ?? this.documentId),
      currentBytes:
          clearCurrentBytes ? null : (currentBytes ?? this.currentBytes),
      isPasswordProtected: isPasswordProtected ?? this.isPasswordProtected,
    );
  }
}

class DocumentNotifier extends Notifier<DocumentState> {
  @override
  DocumentState build() {
    return DocumentState(
      isLoading: false,
      engine: PdfxEngineImpl(),
      metadata: PdfDocumentMeta.empty(),
    );
  }

  Future<int> _resolveSavedPage(String? path, String? docId, int totalPages) async {
    int savedPage = 1;
    try {
      final libItem = ref.read(libraryProvider).findByPathOrId(id: docId, path: path);
      if (libItem != null && libItem.lastPage > 1) {
        savedPage = libItem.lastPage;
      }
    } catch (_) {}

    if (savedPage <= 1 && path != null && path.isNotEmpty) {
      try {
        final recents = await AppDatabase.instance.getRecentDocuments();
        for (final r in recents) {
          if (r.path == path && r.lastPage > 1) {
            savedPage = r.lastPage;
            break;
          }
        }
      } catch (_) {}
    }
    return savedPage.clamp(1, totalPages < 1 ? 1 : totalPages);
  }

  Future<void> openFile(String path, {String? password}) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await state.engine.openFile(path, password: password);
      final meta = state.engine.metadata;
      final libItem = ref.read(libraryProvider).findByPathOrId(path: path);
      final restoredPage = await _resolveSavedPage(path, libItem?.id, meta.pageCount);

      final recentDoc = RecentDocument(
        id: libItem?.id ?? path,
        path: path,
        title: meta.title,
        pageCount: meta.pageCount,
        lastPage: restoredPage,
        fileSize: meta.fileSize,
        lastOpened: DateTime.now(),
        isFavorite: libItem?.isFavorite ?? false,
      );
      try {
        await AppDatabase.instance.upsertRecentDocument(recentDoc);
        await ref.read(settingsProvider.notifier).refreshRecentDocuments();
      } catch (_) {}

      state = state.copyWith(
        isLoading: false,
        currentPath: path,
        documentId: libItem?.id,
        clearDocumentId: libItem == null,
        currentBytes: state.engine.currentBytes,
        metadata: meta,
        isPasswordProtected: false,
      );

      ref.read(navigationProvider.notifier).setTotalPages(meta.pageCount);
      ref.read(navigationProvider.notifier).setPage(restoredPage);
      if (libItem != null) {
        await ref.read(libraryProvider.notifier).updateReadingPosition(
              libItem.id,
              page: restoredPage,
              totalPages: meta.pageCount,
            );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to open document: $e',
      );
    }
  }

  Future<void> openPickedPdf(PickedPdfFile picked, {String? password}) async {
    if (!kIsWeb && picked.path != null && picked.path!.isNotEmpty) {
      await openFile(picked.path!, password: password);
      return;
    }
    await openBytes(picked.bytes, name: picked.name, password: password);
  }

  Future<void> openLibraryItem(LibraryItem item, {String? password}) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      Uint8List? bytes = await LibraryService.readItemBytes(item);
      if ((bytes == null || bytes.isEmpty) &&
          !kIsWeb &&
          item.path != null &&
          item.path!.isNotEmpty) {
        await openFile(item.path!, password: password);
        return;
      }
      if (bytes == null || bytes.isEmpty) {
        bytes = await FileService.loadSamplePdf();
      }
      await state.engine.openBytes(
        bytes,
        password: password,
        documentName: item.title,
      );
      final meta = state.engine.metadata;
      final restoredPage = item.lastPage.clamp(
        1,
        meta.pageCount < 1 ? 1 : meta.pageCount,
      );

      final recordPath = item.path ?? 'lib://${item.id}';
      try {
        await AppDatabase.instance.upsertRecentDocument(
          RecentDocument(
            id: item.id,
            path: recordPath,
            title: item.title,
            pageCount: meta.pageCount,
            lastPage: restoredPage,
            fileSize: bytes.length,
            lastOpened: DateTime.now(),
            isFavorite: item.isFavorite,
          ),
        );
        await ref.read(settingsProvider.notifier).refreshRecentDocuments();
      } catch (_) {}

      state = state.copyWith(
        isLoading: false,
        currentPath: item.path,
        clearCurrentPath: item.path == null,
        documentId: item.id,
        currentBytes: bytes,
        metadata: meta,
        isPasswordProtected: false,
      );

      ref.read(navigationProvider.notifier).setTotalPages(meta.pageCount);
      ref.read(navigationProvider.notifier).setPage(restoredPage);
      await ref.read(libraryProvider.notifier).updateReadingPosition(
            item.id,
            page: restoredPage,
            totalPages: meta.pageCount,
          );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to open document: $e',
      );
    }
  }

  Future<void> openBytes(
    Uint8List bytes, {
    String? name,
    String? password,
    String? documentId,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await state.engine.openBytes(
        bytes,
        password: password,
        documentName: name,
      );
      final meta = state.engine.metadata;
      final restoredPage = await _resolveSavedPage(null, documentId, meta.pageCount);

      try {
        final recentPath = documentId != null ? 'lib://$documentId' : 'mem://${meta.title}';
        await AppDatabase.instance.upsertRecentDocument(
          RecentDocument(
            id: documentId ?? recentPath,
            path: recentPath,
            title: meta.title,
            pageCount: meta.pageCount,
            lastPage: restoredPage,
            fileSize: bytes.length,
            lastOpened: DateTime.now(),
          ),
        );
        await ref.read(settingsProvider.notifier).refreshRecentDocuments();
      } catch (_) {}

      state = state.copyWith(
        isLoading: false,
        clearCurrentPath: true,
        documentId: documentId,
        clearDocumentId: documentId == null,
        currentBytes: bytes,
        metadata: meta,
        isPasswordProtected: false,
      );

      ref.read(navigationProvider.notifier).setTotalPages(meta.pageCount);
      ref.read(navigationProvider.notifier).setPage(restoredPage);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to open document: $e',
      );
    }
  }

  Future<void> openSample() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final sampleBytes = await FileService.loadSamplePdf();
      await openBytes(sampleBytes, name: 'Sample_Specification.pdf');
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load sample document: $e',
      );
    }
  }

  Future<void> closeDocument() async {
    await state.engine.close();
    state = state.copyWith(
      isLoading: false,
      clearCurrentPath: true,
      clearDocumentId: true,
      clearCurrentBytes: true,
      metadata: PdfDocumentMeta.empty(),
    );
  }
}

final documentProvider = NotifierProvider<DocumentNotifier, DocumentState>(
  DocumentNotifier.new,
);
