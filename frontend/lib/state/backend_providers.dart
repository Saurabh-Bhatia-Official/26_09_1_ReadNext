import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/readnext_db.dart';
import '../core/network/api_client.dart';
import '../core/services/pdf_engine_service.dart';
import '../core/synchronization/sync_service.dart';
import '../data/models/app_models.dart';
import '../data/repositories/library_repository.dart';

final readNextDbProvider = Provider<ReadNextDatabase>(
  (ref) => ReadNextDatabase.instance,
);

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

final libraryRepoProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(dbProvider: ref.watch(readNextDbProvider)),
);

final pdfEngineProvider = Provider<PdfEngineService>(
  (ref) => PdfEngineService(apiClient: ref.watch(apiClientProvider)),
);

final syncServiceProvider = Provider<SyncService>((ref) {
  final svc = SyncService(
    apiClient: ref.watch(apiClientProvider),
    repository: ref.watch(libraryRepoProvider),
    db: ref.watch(readNextDbProvider),
  );
  ref.onDispose(svc.dispose);
  return svc;
});

/// Active user ID for SQLite/Sync operations. Set by [AuthNotifier].
final activeUserIdProvider = NotifierProvider<ActiveUserIdNotifier, String?>(
  ActiveUserIdNotifier.new,
);

class ActiveUserIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setUserId(String? userId) {
    state = userId;
  }
}

/// Persisted Dashboard layout customization flags.
class DashboardConfig {
  final bool showQuickActions;
  final bool showDailyActivity;
  final bool showReadingStats;
  final bool showReadingProgress;
  final bool showRecentDocuments;
  final bool showWorkspaceNav;
  final bool showDragDrop;
  final bool showGoalsWidget;

  const DashboardConfig({
    this.showQuickActions = true,
    this.showDailyActivity = true,
    this.showReadingStats = true,
    this.showReadingProgress = true,
    this.showRecentDocuments = true,
    this.showWorkspaceNav = true,
    this.showDragDrop = true,
    this.showGoalsWidget = true,
  });

  DashboardConfig copyWith({
    bool? showQuickActions,
    bool? showDailyActivity,
    bool? showReadingStats,
    bool? showReadingProgress,
    bool? showRecentDocuments,
    bool? showWorkspaceNav,
    bool? showDragDrop,
    bool? showGoalsWidget,
  }) => DashboardConfig(
    showQuickActions: showQuickActions ?? this.showQuickActions,
    showDailyActivity: showDailyActivity ?? this.showDailyActivity,
    showReadingStats: showReadingStats ?? this.showReadingStats,
    showReadingProgress: showReadingProgress ?? this.showReadingProgress,
    showRecentDocuments: showRecentDocuments ?? this.showRecentDocuments,
    showWorkspaceNav: showWorkspaceNav ?? this.showWorkspaceNav,
    showDragDrop: showDragDrop ?? this.showDragDrop,
    showGoalsWidget: showGoalsWidget ?? this.showGoalsWidget,
  );

  Map<String, dynamic> toJson() => {
    'showQuickActions': showQuickActions,
    'showDailyActivity': showDailyActivity,
    'showReadingStats': showReadingStats,
    'showReadingProgress': showReadingProgress,
    'showRecentDocuments': showRecentDocuments,
    'showWorkspaceNav': showWorkspaceNav,
    'showDragDrop': showDragDrop,
    'showGoalsWidget': showGoalsWidget,
  };

  factory DashboardConfig.fromJson(Map<String, dynamic> json) =>
      DashboardConfig(
        showQuickActions: json['showQuickActions'] != false,
        showDailyActivity: json['showDailyActivity'] != false,
        showReadingStats: json['showReadingStats'] != false,
        showReadingProgress: json['showReadingProgress'] != false,
        showRecentDocuments: json['showRecentDocuments'] != false,
        showWorkspaceNav: json['showWorkspaceNav'] != false,
        showDragDrop: json['showDragDrop'] != false,
        showGoalsWidget: json['showGoalsWidget'] != false,
      );
}

class ReadingActivitySummary {
  final ReadingGoalModel goal;
  final List<ReadingSessionModel> sessions;
  final int todayPages;
  final int todaySeconds;
  final int totalPagesRead;
  final int totalSecondsRead;

  const ReadingActivitySummary({
    required this.goal,
    required this.sessions,
    required this.todayPages,
    required this.todaySeconds,
    required this.totalPagesRead,
    required this.totalSecondsRead,
  });

  static const ReadingActivitySummary emptyConst = ReadingActivitySummary(
    goal: ReadingGoalModel(
      id: 'default',
      userId: 'local',
      updatedAt: 0,
    ),
    sessions: [],
    todayPages: 0,
    todaySeconds: 0,
    totalPagesRead: 0,
    totalSecondsRead: 0,
  );

  factory ReadingActivitySummary.empty(String userId) => ReadingActivitySummary(
    goal: ReadingGoalModel(
      id: 'default',
      userId: userId,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ),
    sessions: const [],
    todayPages: 0,
    todaySeconds: 0,
    totalPagesRead: 0,
    totalSecondsRead: 0,
  );
}
