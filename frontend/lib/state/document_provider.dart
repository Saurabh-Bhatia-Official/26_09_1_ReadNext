import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/database/app_database.dart';
import '../../data/models/annotation_model.dart';
import '../../data/models/pdf_document_meta.dart';
import '../../data/models/recent_document.dart';
import '../../services/activity_log_service.dart';
import '../../services/file_service.dart';
import '../../services/library_service.dart';
import '../../services/pdf/i_pdf_engine.dart';
import '../../services/pdf/pdf_export_service.dart';
import '../../services/pdf/pdf_security_service.dart';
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

  static bool isPasswordError(Object error) {
    final msg = error.toString().toLowerCase();
    return msg.contains('password') ||
        msg.contains('encrypted') ||
        msg.contains('security');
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
      final pwRequired = isPasswordError(e);
      state = state.copyWith(
        isLoading: false,
        isPasswordProtected: pwRequired,
        error: pwRequired
            ? 'Password required to open this PDF.'
            : 'Failed to open document: $e',
      );
      if (pwRequired) rethrow;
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
      final pwRequired = isPasswordError(e);
      state = state.copyWith(
        isLoading: false,
        isPasswordProtected: pwRequired,
        error: pwRequired
            ? 'Password required to open "${item.title}".'
            : 'Failed to open document: $e',
      );
      if (pwRequired) rethrow;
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
      final pwRequired = isPasswordError(e) ||
          PdfSecurityService.inspectPermissions(bytes).requiresPasswordToOpen;
      state = state.copyWith(
        isLoading: false,
        isPasswordProtected: pwRequired,
        error: pwRequired
            ? 'Password required to open "${name ?? 'PDF'}".'
            : 'Failed to open document: $e',
      );
      if (pwRequired) rethrow;
    }
  }

  /// Exports and atomically saves the open PDF (in-place or Save As) and
  /// refreshes state/recent history. Returns the saved path or null if cancelled.
  Future<String?> saveCurrentDocument({
    required List<AnnotationModel> annotations,
    bool saveAs = false,
  }) async {
    final currentBytes = state.currentBytes;
    if (currentBytes == null || currentBytes.isEmpty) {
      throw StateError('No active PDF document is open to save.');
    }

    final exportedBytes = await PdfExportService.exportAnnotatedPdf(
      originalBytes: currentBytes,
      annotations: annotations,
    );

    final baseTitle = state.metadata.title.isNotEmpty
        ? state.metadata.title
        : 'document.pdf';
    final fileName = baseTitle.toLowerCase().endsWith('.pdf')
        ? baseTitle
        : '$baseTitle.pdf';

    String? savedPath;
    if (!kIsWeb &&
        !saveAs &&
        state.currentPath != null &&
        state.currentPath!.isNotEmpty) {
      await PdfExportService.saveToDisk(exportedBytes, state.currentPath!);
      savedPath = state.currentPath!;
    } else {
      savedPath = await FileService.savePdfFile(
        fileName: fileName,
        bytes: exportedBytes,
        dialogTitle: saveAs ? 'Save PDF As' : 'Save PDF Document',
      );
      if (savedPath == null) return null;
    }

    final isLocalPath = !kIsWeb && !savedPath.startsWith('content://');
    final nextTitle = isLocalPath
        ? FileService.getFileName(savedPath)
        : state.metadata.title;
    final nextMeta = state.metadata.copyWith(
      title: nextTitle,
      filePath: isLocalPath ? savedPath : state.metadata.filePath,
      fileSize: exportedBytes.length,
      modificationDate: DateTime.now(),
    );

    state = state.copyWith(
      currentBytes: exportedBytes,
      currentPath: isLocalPath ? savedPath : state.currentPath,
      metadata: nextMeta,
    );

    try {
      await ActivityLogService.add(
        operation: saveAs ? 'Save PDF As' : 'Save PDF',
        title: 'Saved $nextTitle',
        detail: '${exportedBytes.length} bytes',
        outputPath: savedPath,
      );
      await AppDatabase.instance.upsertRecentDocument(
        RecentDocument(
          id: state.documentId ?? savedPath,
          path: isLocalPath ? savedPath : (state.currentPath ?? 'mem://$nextTitle'),
          title: nextTitle,
          pageCount: nextMeta.pageCount,
          lastPage: ref.read(navigationProvider).currentPage,
          fileSize: exportedBytes.length,
          lastOpened: DateTime.now(),
        ),
      );
      await ref.read(settingsProvider.notifier).refreshRecentDocuments();
    } catch (_) {}

    return savedPath;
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
