import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import '../../core/constants/app_constants.dart';
import '../../data/database/app_database.dart';
import '../../data/models/annotation_model.dart';
import 'backend_providers.dart';

enum AnnotationTool {
  select,
  highlight,
  underline,
  strikethrough,
  textBox,
  ink,
  stickyNote,
  rectangle,
  circle,
  line,
  arrow,
  signature,
  stamp,
  eraser,
}

class AnnotationState {
  final AnnotationTool activeTool;
  final Color selectedColor;
  final double strokeWidth;
  final double opacity;
  final String stampText;
  final List<AnnotationModel> annotations;
  final AnnotationModel? selectedAnnotation;
  final List<List<AnnotationModel>> undoStack;
  final List<List<AnnotationModel>> redoStack;

  const AnnotationState({
    this.activeTool = AnnotationTool.select,
    this.selectedColor = const Color(0xFFFFEB3B),
    this.strokeWidth = 3.0,
    this.opacity = 1.0,
    this.stampText = 'APPROVED',
    this.annotations = const [],
    this.selectedAnnotation,
    this.undoStack = const [],
    this.redoStack = const [],
  });

  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;

  List<AnnotationModel> getAnnotationsForPage(int page) {
    return annotations.where((a) => a.pageNumber == page).toList();
  }

  AnnotationState copyWith({
    AnnotationTool? activeTool,
    Color? selectedColor,
    double? strokeWidth,
    double? opacity,
    String? stampText,
    List<AnnotationModel>? annotations,
    AnnotationModel? selectedAnnotation,
    bool clearSelected = false,
    List<List<AnnotationModel>>? undoStack,
    List<List<AnnotationModel>>? redoStack,
  }) {
    return AnnotationState(
      activeTool: activeTool ?? this.activeTool,
      selectedColor: selectedColor ?? this.selectedColor,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      opacity: opacity ?? this.opacity,
      stampText: stampText ?? this.stampText,
      annotations: annotations ?? this.annotations,
      selectedAnnotation: clearSelected ? null : (selectedAnnotation ?? this.selectedAnnotation),
      undoStack: undoStack ?? this.undoStack,
      redoStack: redoStack ?? this.redoStack,
    );
  }
}

class AnnotationNotifier extends Notifier<AnnotationState> {
  @override
  AnnotationState build() {
    return const AnnotationState();
  }

  void setTool(AnnotationTool tool) {
    Color defaultColor = state.selectedColor;
    double defaultWidth = state.strokeWidth;
    double defaultOpacity = state.opacity;

    switch (tool) {
      case AnnotationTool.highlight:
        defaultColor = AppConstants.highlightColors.first;
        defaultOpacity = 0.45;
        break;
      case AnnotationTool.underline:
      case AnnotationTool.strikethrough:
        defaultColor = Colors.red;
        defaultWidth = 2.0;
        defaultOpacity = 1.0;
        break;
      case AnnotationTool.ink:
        defaultColor = Colors.black;
        defaultWidth = 3.0;
        defaultOpacity = 1.0;
        break;
      case AnnotationTool.stickyNote:
        defaultColor = Colors.amber;
        break;
      case AnnotationTool.stamp:
        defaultColor = Colors.red;
        break;
      default:
        break;
    }

    state = state.copyWith(
      activeTool: tool,
      selectedColor: defaultColor,
      strokeWidth: defaultWidth,
      opacity: defaultOpacity,
      clearSelected: true,
    );
  }

  void setColor(Color color) {
    state = state.copyWith(selectedColor: color);
    if (state.selectedAnnotation != null) {
      updateAnnotation(state.selectedAnnotation!.copyWith(color: color));
    }
  }

  void setStrokeWidth(double width) {
    state = state.copyWith(strokeWidth: width);
    if (state.selectedAnnotation != null) {
      updateAnnotation(state.selectedAnnotation!.copyWith(strokeWidth: width));
    }
  }

  void setOpacity(double opacity) {
    state = state.copyWith(opacity: opacity);
    if (state.selectedAnnotation != null) {
      updateAnnotation(state.selectedAnnotation!.copyWith(opacity: opacity));
    }
  }

  void selectAnnotation(AnnotationModel? anno) {
    state = state.copyWith(
      selectedAnnotation: anno,
      clearSelected: anno == null,
    );
  }

  Future<void> loadAnnotationsForDocument(String docPath) async {
    List<AnnotationModel> list = [];
    try {
      list = await AppDatabase.instance.getAnnotationsForDocument(docPath);
    } catch (_) {}
    final userId = ref.read(activeUserIdProvider);
    if (userId != null) {
      try {
        final repoList = await ref
            .read(libraryRepoProvider)
            .listAnnotations(userId, docPath);
        final existingIds = list.map((a) => a.id).toSet();
        for (final r in repoList) {
          if (!existingIds.contains(r.id)) {
            final bounds = r.decodedBounds;
            final rect = bounds != null
                ? Rect.fromLTWH(
                    bounds['x'] ?? 0,
                    bounds['y'] ?? 0,
                    bounds['w'] ?? 60,
                    bounds['h'] ?? 24,
                  )
                : const Rect.fromLTWH(40, 40, 80, 30);
            list.add(
              AnnotationModel(
                id: r.id,
                documentPath: r.documentId,
                pageNumber: r.pageNumber,
                type: AnnotationType.values.firstWhere(
                  (t) => t.name.toLowerCase() == r.type.toLowerCase(),
                  orElse: () => AnnotationType.highlight,
                ),
                color: Color(r.color),
                strokeWidth: r.strokeWidth,
                rect: rect,
                text: r.content ?? '',
                points: r.decodedPoints
                    .map((pt) => DrawingPoint(pt['x'] ?? 0, pt['y'] ?? 0))
                    .toList(),
              ),
            );
          }
        }
      } catch (_) {}
    }
    state = state.copyWith(
      annotations: list,
      undoStack: [],
      redoStack: [],
      clearSelected: true,
    );
  }

  void _syncSaveAnnotation(AnnotationModel a) {
    try {
      AppDatabase.instance.saveAnnotation(a).catchError((_) {});
    } catch (_) {}
    final userId = ref.read(activeUserIdProvider);
    if (userId != null) {
      try {
        ref.read(libraryRepoProvider).saveAnnotation(
              userId: userId,
              id: a.id,
              documentId: a.documentPath,
              pageNumber: a.pageNumber,
              type: a.type.name,
              color: a.color.toARGB32(),
              strokeWidth: a.strokeWidth,
              boundsJson: jsonEncode({
                'x': a.rect.left,
                'y': a.rect.top,
                'w': a.rect.width,
                'h': a.rect.height,
              }),
              pointsJson: a.points.isEmpty
                  ? null
                  : jsonEncode(
                      a.points.map((p) => {'x': p.x, 'y': p.y}).toList(),
                    ),
              content: a.text,
            );
        ref.read(syncServiceProvider).refreshPendingCount();
      } catch (_) {}
    }
  }

  void setStampText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(stampText: trimmed);
  }

  bool eraseAt(int pageNumber, Offset pdfPoint, {double radius = 16.0}) {
    final hit = state.annotations.where((a) {
      if (a.pageNumber != pageNumber) return false;
      if (a.points.isNotEmpty) {
        return a.points.any(
          (pt) => (Offset(pt.x, pt.y) - pdfPoint).distance <= radius + a.strokeWidth,
        );
      }
      return a.rect.inflate(radius).contains(pdfPoint);
    }).toList();
    if (hit.isEmpty) return false;
    _pushUndoSnapshot();
    final hitIds = hit.map((e) => e.id).toSet();
    final remaining = state.annotations.where((a) => !hitIds.contains(a.id)).toList();
    state = state.copyWith(
      annotations: remaining,
      clearSelected: state.selectedAnnotation != null &&
          hitIds.contains(state.selectedAnnotation!.id),
    );
    for (final a in hit) {
      try {
        AppDatabase.instance.deleteAnnotation(a.id).catchError((_) {});
      } catch (_) {}
      final userId = ref.read(activeUserIdProvider);
      if (userId != null) {
        try {
          ref.read(libraryRepoProvider).deleteAnnotation(userId, a.id);
        } catch (_) {}
      }
    }
    final userId = ref.read(activeUserIdProvider);
    if (userId != null) {
      try {
        ref.read(syncServiceProvider).refreshPendingCount();
      } catch (_) {}
    }
    return true;
  }

  void addAnnotation(AnnotationModel annotation) {
    _pushUndoSnapshot();
    final updated = [...state.annotations, annotation];
    state = state.copyWith(annotations: updated);
    _syncSaveAnnotation(annotation);
  }

  void updateAnnotation(AnnotationModel updated) {
    _pushUndoSnapshot();
    final list = state.annotations.map((a) => a.id == updated.id ? updated : a).toList();
    state = state.copyWith(
      annotations: list,
      selectedAnnotation: state.selectedAnnotation?.id == updated.id ? updated : state.selectedAnnotation,
    );
    _syncSaveAnnotation(updated);
  }

  void deleteAnnotation(String id) {
    _pushUndoSnapshot();
    final list = state.annotations.where((a) => a.id != id).toList();
    state = state.copyWith(
      annotations: list,
      clearSelected: state.selectedAnnotation?.id == id,
    );
    try {
      AppDatabase.instance.deleteAnnotation(id).catchError((_) {});
    } catch (_) {}
    final userId = ref.read(activeUserIdProvider);
    if (userId != null) {
      try {
        ref.read(libraryRepoProvider).deleteAnnotation(userId, id);
        ref.read(syncServiceProvider).refreshPendingCount();
      } catch (_) {}
    }
  }

  void clearAllAnnotations(String docPath) {
    _pushUndoSnapshot();
    state = state.copyWith(annotations: [], clearSelected: true);
    AppDatabase.instance.clearAnnotationsForDocument(docPath);
  }

  void undo() {
    if (!state.canUndo) return;
    final previousList = state.undoStack.last;
    final newUndoStack = List<List<AnnotationModel>>.from(state.undoStack)..removeLast();
    final newRedoStack = List<List<AnnotationModel>>.from(state.redoStack)..add(state.annotations);

    state = state.copyWith(
      annotations: previousList,
      undoStack: newUndoStack,
      redoStack: newRedoStack,
      clearSelected: true,
    );
  }

  void redo() {
    if (!state.canRedo) return;
    final nextList = state.redoStack.last;
    final newRedoStack = List<List<AnnotationModel>>.from(state.redoStack)..removeLast();
    final newUndoStack = List<List<AnnotationModel>>.from(state.undoStack)..add(state.annotations);

    state = state.copyWith(
      annotations: nextList,
      undoStack: newUndoStack,
      redoStack: newRedoStack,
      clearSelected: true,
    );
  }

  void _pushUndoSnapshot() {
    final newUndo = List<List<AnnotationModel>>.from(state.undoStack)..add(state.annotations);
    if (newUndo.length > 30) {
      newUndo.removeAt(0);
    }
    state = state.copyWith(
      undoStack: newUndo,
      redoStack: [],
    );
  }
}

final annotationProvider = NotifierProvider<AnnotationNotifier, AnnotationState>(AnnotationNotifier.new);
