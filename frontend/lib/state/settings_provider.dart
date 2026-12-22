import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../data/database/app_database.dart';
import '../../data/models/app_models.dart';
import '../../data/models/recent_document.dart';
import 'backend_providers.dart';

class SettingsState {
  final AppThemeMode themeMode;
  final AppAccent accent;
  final double textScale;
  final bool isSidebarOpen;
  final bool isLeftPanelOpen;
  final int
  sidebarActiveTab; // 0: Thumbnails, 1: Outline, 2: Bookmarks, 3: Annotations, 4: Search
  final bool isAnnotationRibbonOpen;
  final bool isFullscreen;
  final bool isPresentationMode;
  final bool isSystemThemeDark;
  final List<RecentDocument> recentDocuments;
  final DashboardConfig dashboardConfig;
  final ReadingActivitySummary readingActivity;
  final double readerBrightness;
  final bool appLockEnabled;
  final String? appLockPin;
  final bool isAppLocked;

  const SettingsState({
    this.themeMode = AppThemeMode.corporate,
    this.accent = AppAccent.cobalt,
    this.textScale = 1.0,
    this.isSidebarOpen = true,
    this.isLeftPanelOpen = true,
    this.sidebarActiveTab = 0,
    this.isAnnotationRibbonOpen = false,
    this.isFullscreen = false,
    this.isPresentationMode = false,
    this.isSystemThemeDark = true,
    this.recentDocuments = const [],
    this.dashboardConfig = const DashboardConfig(),
    this.readingActivity = ReadingActivitySummary.emptyConst,
    this.readerBrightness = 1.0,
    this.appLockEnabled = false,
    this.appLockPin,
    this.isAppLocked = false,
  });

  List<RecentDocument> get favoriteDocuments =>
      recentDocuments.where((d) => d.isFavorite).toList();

  /// The effective theme, resolving [AppThemeMode.system] using the platform
  /// brightness reported by the app shell.
  AppThemeMode get effectiveThemeMode => themeMode == AppThemeMode.system
      ? (isSystemThemeDark ? AppThemeMode.corporate : AppThemeMode.light)
      : themeMode;

  bool get isReminderDueNow {
    final goal = readingActivity.goal;
    if (!goal.reminderEnabled) return false;
    final now = DateTime.now();
    final afterReminderTime =
        now.hour > goal.reminderHour ||
        (now.hour == goal.reminderHour && now.minute >= goal.reminderMinute);
    return afterReminderTime &&
        readingActivity.todayPages < goal.dailyPagesTarget;
  }

  SettingsState copyWith({
    AppThemeMode? themeMode,
    AppAccent? accent,
    double? textScale,
    bool? isSidebarOpen,
    bool? isLeftPanelOpen,
    int? sidebarActiveTab,
    bool? isAnnotationRibbonOpen,
    bool? isFullscreen,
    bool? isPresentationMode,
    bool? isSystemThemeDark,
    List<RecentDocument>? recentDocuments,
    DashboardConfig? dashboardConfig,
    ReadingActivitySummary? readingActivity,
    double? readerBrightness,
    bool? appLockEnabled,
    String? appLockPin,
    bool clearAppLockPin = false,
    bool? isAppLocked,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      accent: accent ?? this.accent,
      textScale: textScale ?? this.textScale,
      isSidebarOpen: isSidebarOpen ?? this.isSidebarOpen,
      isLeftPanelOpen: isLeftPanelOpen ?? this.isLeftPanelOpen,
      sidebarActiveTab: sidebarActiveTab ?? this.sidebarActiveTab,
      isAnnotationRibbonOpen:
          isAnnotationRibbonOpen ?? this.isAnnotationRibbonOpen,
      isFullscreen: isFullscreen ?? this.isFullscreen,
      isPresentationMode: isPresentationMode ?? this.isPresentationMode,
      isSystemThemeDark: isSystemThemeDark ?? this.isSystemThemeDark,
      recentDocuments: recentDocuments ?? this.recentDocuments,
      dashboardConfig: dashboardConfig ?? this.dashboardConfig,
      readingActivity: readingActivity ?? this.readingActivity,
      readerBrightness: readerBrightness ?? this.readerBrightness,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      appLockPin: clearAppLockPin ? null : (appLockPin ?? this.appLockPin),
      isAppLocked: isAppLocked ?? this.isAppLocked,
    );
  }
}

class SettingsNotifier extends Notifier<SettingsState> {
  static const _dashboardConfigKey = 'dashboard_config_v1';
  static const _readingGoalKey = 'reading_goal_v1';
  static const _readingSessionsKey = 'reading_sessions_v1';

  @override
  SettingsState build() {
    ref.listen<String?>(activeUserIdProvider, (_, _) {
      Future<void>.microtask(refreshReadingActivity);
    });
    _loadInitialSettings();
    return const SettingsState();
  }

  Future<void> _loadInitialSettings() async {
    final db = AppDatabase.instance;
    final themeStr = await db.getPreference('themeMode');
    AppThemeMode mode = AppThemeMode.corporate;
    if (themeStr != null) {
      mode = AppThemeMode.values.firstWhere(
        (m) => m.name == themeStr,
        orElse: () => AppThemeMode.corporate,
      );
    }
    final accentStr = await db.getPreference('accent');
    AppAccent accent = AppAccent.cobalt;
    if (accentStr != null && accentStr.isNotEmpty) {
      accent = AppAccent.values.firstWhere(
        (a) => a.name == accentStr,
        orElse: () => AppAccent.cobalt,
      );
    }
    final textScaleStr = await db.getPreference('textScale');
    final parsedScale = double.tryParse(textScaleStr ?? '');
    final textScale = (parsedScale ?? 1.0).clamp(0.85, 1.25).toDouble();

    final leftPanelPref = await db.getPreference('isLeftPanelOpen');
    final isLeftOpen = leftPanelPref == null || leftPanelPref == 'true';

    DashboardConfig dashConfig = const DashboardConfig();
    final dashRaw = await db.getPreference(_dashboardConfigKey);
    if (dashRaw != null && dashRaw.isNotEmpty) {
      try {
        dashConfig = DashboardConfig.fromJson(
          Map<String, dynamic>.from(jsonDecode(dashRaw) as Map),
        );
      } catch (_) {}
    }

    final recentDocs = await db.getRecentDocuments();
    final brightnessRaw = await db.getPreference('readerBrightness');
    final readerBrightness = (double.tryParse(brightnessRaw ?? '') ?? 1.0)
        .clamp(0.3, 1.0)
        .toDouble();
    final appLockEnabled =
        (await db.getPreference('appLockEnabled')) == 'true';
    final appLockPin = await db.getPreference('appLockPin');

    state = state.copyWith(
      themeMode: mode,
      accent: accent,
      textScale: textScale,
      isLeftPanelOpen: isLeftOpen,
      recentDocuments: recentDocs,
      dashboardConfig: dashConfig,
      readerBrightness: readerBrightness,
      appLockEnabled: appLockEnabled && (appLockPin?.isNotEmpty ?? false),
      appLockPin: appLockPin,
      isAppLocked: appLockEnabled && (appLockPin?.isNotEmpty ?? false),
    );
    await refreshReadingActivity();
  }

  Future<void> setReaderBrightness(double brightness) async {
    final clamped = brightness.clamp(0.3, 1.0).toDouble();
    state = state.copyWith(readerBrightness: clamped);
    try {
      await AppDatabase.instance
          .setPreference('readerBrightness', clamped.toStringAsFixed(2))
          .catchError((_) {});
    } catch (_) {}
  }

  Future<void> configureAppLock({
    required bool enabled,
    String? pin,
  }) async {
    if (enabled) {
      final cleanPin = (pin ?? state.appLockPin ?? '').trim();
      if (cleanPin.length < 4) {
        throw ArgumentError('Enter a PIN of at least 4 digits.');
      }
      state = state.copyWith(
        appLockEnabled: true,
        appLockPin: cleanPin,
        isAppLocked: false,
      );
      try {
        await AppDatabase.instance
            .setPreference('appLockEnabled', 'true')
            .catchError((_) {});
        await AppDatabase.instance
            .setPreference('appLockPin', cleanPin)
            .catchError((_) {});
      } catch (_) {}
    } else {
      state = state.copyWith(
        appLockEnabled: false,
        isAppLocked: false,
        clearAppLockPin: true,
      );
      try {
        await AppDatabase.instance
            .setPreference('appLockEnabled', 'false')
            .catchError((_) {});
        await AppDatabase.instance
            .setPreference('appLockPin', '')
            .catchError((_) {});
      } catch (_) {}
    }
  }

  bool unlockWithPin(String pin) {
    if (!state.appLockEnabled || state.appLockPin == null) {
      state = state.copyWith(isAppLocked: false);
      return true;
    }
    if (pin.trim() == state.appLockPin) {
      state = state.copyWith(isAppLocked: false);
      return true;
    }
    return false;
  }

  void lockApp() {
    if (state.appLockEnabled && state.appLockPin != null) {
      state = state.copyWith(isAppLocked: true);
    }
  }

  Future<void> setTheme(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await AppDatabase.instance.setPreference('themeMode', mode.name);
  }

  Future<void> setAccent(AppAccent accent) async {
    state = state.copyWith(accent: accent);
    await AppDatabase.instance.setPreference('accent', accent.name);
  }

  Future<void> setTextScale(double scale) async {
    final clamped = scale.clamp(0.85, 1.25).toDouble();
    state = state.copyWith(textScale: clamped);
    await AppDatabase.instance.setPreference(
      'textScale',
      clamped.toStringAsFixed(2),
    );
  }

  void setSystemBrightness(bool isDark) {
    if (state.isSystemThemeDark != isDark) {
      state = state.copyWith(isSystemThemeDark: isDark);
    }
  }

  void toggleLeftPanel() {
    final next = !state.isLeftPanelOpen;
    state = state.copyWith(isLeftPanelOpen: next);
    AppDatabase.instance.setPreference('isLeftPanelOpen', next.toString());
  }

  void toggleSidebar() {
    state = state.copyWith(isSidebarOpen: !state.isSidebarOpen);
  }

  void setSidebarTab(int tabIndex) {
    state = state.copyWith(sidebarActiveTab: tabIndex, isSidebarOpen: true);
  }

  void toggleAnnotationRibbon() {
    state = state.copyWith(
      isAnnotationRibbonOpen: !state.isAnnotationRibbonOpen,
    );
  }

  void toggleFullscreen() {
    state = state.copyWith(isFullscreen: !state.isFullscreen);
  }

  void togglePresentationMode() {
    final next = !state.isPresentationMode;
    state = state.copyWith(
      isPresentationMode: next,
      isSidebarOpen: !next,
      isLeftPanelOpen: !next,
      isAnnotationRibbonOpen: false,
    );
  }

  Future<void> setDashboardConfig(DashboardConfig config) async {
    state = state.copyWith(dashboardConfig: config);
    await AppDatabase.instance.setPreference(
      _dashboardConfigKey,
      jsonEncode(config.toJson()),
    );
  }

  Future<void> refreshRecentDocuments() async {
    final recents = await AppDatabase.instance.getRecentDocuments();
    state = state.copyWith(recentDocuments: recents);
  }

  Future<void> toggleFavorite(String path) async {
    final matches = state.recentDocuments.where((d) => d.path == path);
    if (matches.isEmpty) return;
    final newFav = !matches.first.isFavorite;
    await AppDatabase.instance.toggleFavorite(path, newFav);
    await refreshRecentDocuments();
  }

  Future<void> removeRecentDocument(String path) async {
    await AppDatabase.instance.deleteRecentDocument(path);
    await refreshRecentDocuments();
  }

  Future<void> clearRecentDocuments() async {
    for (final doc in List<RecentDocument>.from(state.recentDocuments)) {
      await AppDatabase.instance.deleteRecentDocument(doc.path);
    }
    await refreshRecentDocuments();
  }

  Future<void> refreshReadingActivity() async {
    final userId = ref.read(activeUserIdProvider) ?? 'local';
    ReadingGoalModel goal = ReadingGoalModel(
      id: 'default',
      userId: userId,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    List<ReadingSessionModel> sessions = const [];

    if (userId != 'local') {
      try {
        final repo = ref.read(libraryRepoProvider);
        goal = await repo.getReadingGoal(userId);
        sessions = await repo.listReadingSessions(userId);
      } catch (_) {}
    } else {
      try {
        final rawGoal = await AppDatabase.instance.getPreference(
          _readingGoalKey,
        );
        if (rawGoal != null && rawGoal.isNotEmpty) {
          final m = jsonDecode(rawGoal) as Map<String, dynamic>;
          goal = ReadingGoalModel(
            id: m['id'] as String? ?? 'default',
            userId: userId,
            dailyPagesTarget: (m['dailyPagesTarget'] as num?)?.toInt() ?? 20,
            dailyMinutesTarget:
                (m['dailyMinutesTarget'] as num?)?.toInt() ?? 30,
            weeklyDocsTarget: (m['weeklyDocsTarget'] as num?)?.toInt() ?? 3,
            reminderEnabled: m['reminderEnabled'] == true,
            reminderHour: (m['reminderHour'] as num?)?.toInt() ?? 20,
            reminderMinute: (m['reminderMinute'] as num?)?.toInt() ?? 0,
            updatedAt:
                (m['updatedAt'] as num?)?.toInt() ??
                DateTime.now().millisecondsSinceEpoch,
          );
        }
        final rawSessions = await AppDatabase.instance.getPreference(
          _readingSessionsKey,
        );
        if (rawSessions != null && rawSessions.isNotEmpty) {
          final list = jsonDecode(rawSessions) as List<dynamic>;
          sessions = list.whereType<Map>().map((m) {
            return ReadingSessionModel(
              id: m['id'] as String? ?? '',
              userId: userId,
              documentId: m['documentId'] as String?,
              activityDate: m['activityDate'] as String? ?? '',
              pagesRead: (m['pagesRead'] as num?)?.toInt() ?? 0,
              secondsSpent: (m['secondsSpent'] as num?)?.toInt() ?? 0,
              updatedAt: (m['updatedAt'] as num?)?.toInt() ?? 0,
            );
          }).toList();
        }
      } catch (_) {}
    }

    final now = DateTime.now();
    final todayKey =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    int todayPages = 0;
    int todaySeconds = 0;
    int totalPages = 0;
    int totalSeconds = 0;
    for (final s in sessions) {
      totalPages += s.pagesRead;
      totalSeconds += s.secondsSpent;
      if (s.activityDate == todayKey) {
        todayPages += s.pagesRead;
        todaySeconds += s.secondsSpent;
      }
    }

    state = state.copyWith(
      readingActivity: ReadingActivitySummary(
        goal: goal,
        sessions: sessions,
        todayPages: todayPages,
        todaySeconds: todaySeconds,
        totalPagesRead: totalPages,
        totalSecondsRead: totalSeconds,
      ),
    );
  }

  Future<void> saveReadingGoal(ReadingGoalModel goal) async {
    final userId = ref.read(activeUserIdProvider) ?? 'local';
    if (userId != 'local') {
      try {
        await ref.read(libraryRepoProvider).saveReadingGoal(userId, goal);
        await ref.read(syncServiceProvider).refreshPendingCount();
      } catch (_) {}
    }
    try {
      await AppDatabase.instance.setPreference(
        _readingGoalKey,
        jsonEncode(goal.toSyncJson()),
      );
    } catch (_) {}
    await refreshReadingActivity();
  }

  Future<void> recordReadingProgress({
    String? documentId,
    int pagesDelta = 1,
    int secondsDelta = 20,
  }) async {
    final userId = ref.read(activeUserIdProvider) ?? 'local';
    if (userId != 'local') {
      try {
        await ref
            .read(libraryRepoProvider)
            .recordReadingActivity(
              userId,
              documentId: documentId,
              pagesDelta: pagesDelta,
              secondsDelta: secondsDelta,
            );
        await ref.read(syncServiceProvider).refreshPendingCount();
        await refreshReadingActivity();
        return;
      } catch (_) {}
    }

    final now = DateTime.now();
    final todayKey =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final current = List<ReadingSessionModel>.from(
      state.readingActivity.sessions,
    );
    final idx = current.indexWhere(
      (s) => s.activityDate == todayKey && s.documentId == documentId,
    );
    final nowMs = now.millisecondsSinceEpoch;
    if (idx >= 0) {
      final prev = current[idx];
      current[idx] = ReadingSessionModel(
        id: prev.id,
        userId: userId,
        documentId: documentId,
        activityDate: todayKey,
        pagesRead: prev.pagesRead + pagesDelta,
        secondsSpent: prev.secondsSpent + secondsDelta,
        updatedAt: nowMs,
      );
    } else {
      current.insert(
        0,
        ReadingSessionModel(
          id: '$todayKey-${documentId ?? 'all'}',
          userId: userId,
          documentId: documentId,
          activityDate: todayKey,
          pagesRead: pagesDelta,
          secondsSpent: secondsDelta,
          updatedAt: nowMs,
        ),
      );
    }
    try {
      await AppDatabase.instance.setPreference(
        _readingSessionsKey,
        jsonEncode(current.map((s) => s.toSyncJson()).toList()),
      );
    } catch (_) {}
    await refreshReadingActivity();
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(
  SettingsNotifier.new,
);
