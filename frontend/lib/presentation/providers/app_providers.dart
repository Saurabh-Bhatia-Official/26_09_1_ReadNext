import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/readnext_db.dart';
import '../../core/network/api_client.dart';
import '../../core/services/pdf_engine_service.dart';
import '../../core/synchronization/sync_service.dart';
import '../../core/themes/app_theme.dart';
import '../../data/models/app_models.dart';
import '../../data/repositories/library_repository.dart';

final dbProvider = Provider<ReadNextDatabase>(
  (ref) => ReadNextDatabase.instance,
);
final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());
final libraryRepoProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(dbProvider: ref.watch(dbProvider)),
);
final pdfEngineProvider = Provider<PdfEngineService>(
  (ref) => PdfEngineService(apiClient: ref.watch(apiClientProvider)),
);

final syncServiceProvider = Provider<SyncService>((ref) {
  final svc = SyncService(
    apiClient: ref.watch(apiClientProvider),
    repository: ref.watch(libraryRepoProvider),
    db: ref.watch(dbProvider),
  );
  ref.onDispose(svc.dispose);
  return svc;
});

class AuthState {
  const AuthState({
    this.user,
    this.subscription,
    this.isRestoring = true,
    this.isBusy = false,
    this.errorMessage,
  });

  final AppUserModel? user;
  final SubscriptionModel? subscription;
  final bool isRestoring;
  final bool isBusy;
  final String? errorMessage;

  bool get isAuthenticated => user != null;
  bool get isPro => subscription?.isPro ?? (user?.isPro ?? false);

  AuthState copyWith({
    AppUserModel? user,
    bool clearUser = false,
    SubscriptionModel? subscription,
    bool clearSubscription = false,
    bool? isRestoring,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
  }) => AuthState(
    user: clearUser ? null : (user ?? this.user),
    subscription: clearSubscription
        ? null
        : (subscription ?? this.subscription),
    isRestoring: isRestoring ?? this.isRestoring,
    isBusy: isBusy ?? this.isBusy,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
  );
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(_restoreSession);
    return const AuthState();
  }

  ReadNextDatabase get _db => ref.read(dbProvider);
  ApiClient get _api => ref.read(apiClientProvider);
  LibraryRepository get _repo => ref.read(libraryRepoProvider);
  SyncService get _sync => ref.read(syncServiceProvider);

  Future<void> _restoreSession() async {
    try {
      await _restoreSessionInternal().timeout(const Duration(seconds: 5));
    } catch (_) {}
    state = state.copyWith(isRestoring: false);
  }

  Future<void> _restoreSessionInternal() async {
    final savedUserId = await _db.getSetting('active_user_id');
    final savedToken = await _db.getSetting('active_access_token');
    if (savedUserId != null && savedUserId.isNotEmpty) {
      final user = await _db.getUserById(savedUserId);
      if (user != null) {
        if (savedToken != null && savedToken.isNotEmpty) {
          _api.setToken(savedToken);
        }
        final sub = await _repo.getSubscription(user.id);
        state = state.copyWith(
          user: user,
          subscription: sub,
          isRestoring: false,
        );
        await _sync.start(user.id, isDemo: user.isDemo);
      }
    }
  }

  Future<bool> login(String username, String password) async {
    final u = username.trim();
    if (u.isEmpty || password.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Username and password are required.',
      );
      return false;
    }
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      // Try backend first if reachable
      final serverUp = await _api.checkHealth();
      if (serverUp) {
        final res = await _api.postJson('/auth/login', {
          'username': u,
          'password': password,
        });
        final data = res['data'] as Map<String, dynamic>;
        final token = data['accessToken'] as String;
        final user = AppUserModel.fromJson(
          data['user'] as Map<String, dynamic>,
        );
        _api.setToken(token);
        await _db.upsertSyncedUser(user, passwordForLocalCache: password);
        await _db.setSetting('active_user_id', user.id);
        await _db.setSetting('active_access_token', token);
        final sub = await _repo.getSubscription(user.id);
        state = state.copyWith(
          user: user,
          subscription: sub,
          isBusy: false,
          clearError: true,
        );
        await _sync.start(user.id, isDemo: false);
        return true;
      }

      // Offline SQLite fallback
      final localUser = await _db.authenticateLocalUser(u, password);
      if (localUser == null) {
        state = state.copyWith(
          isBusy: false,
          errorMessage: 'Invalid username or password.',
        );
        return false;
      }
      _api.setToken(null);
      await _db.setSetting('active_user_id', localUser.id);
      await _db.deleteSetting('active_access_token');
      final sub = await _repo.getSubscription(localUser.id);
      state = state.copyWith(
        user: localUser,
        subscription: sub,
        isBusy: false,
        clearError: true,
      );
      await _sync.start(localUser.id, isDemo: localUser.isDemo);
      return true;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> register(
    String username,
    String password,
    String confirmPassword,
  ) async {
    final u = username.trim();
    if (u.isEmpty || password.isEmpty || confirmPassword.isEmpty) {
      state = state.copyWith(errorMessage: 'All fields are required.');
      return false;
    }
    if (u.length < 3) {
      state = state.copyWith(
        errorMessage: 'Username must be at least 3 characters.',
      );
      return false;
    }
    if (password.length < 6) {
      state = state.copyWith(
        errorMessage: 'Password must be at least 6 characters.',
      );
      return false;
    }
    if (password != confirmPassword) {
      state = state.copyWith(errorMessage: 'Passwords do not match.');
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final serverUp = await _api.checkHealth();
      if (serverUp) {
        final res = await _api.postJson('/auth/register', {
          'username': u,
          'password': password,
          'confirmPassword': confirmPassword,
        });
        final data = res['data'] as Map<String, dynamic>;
        final token = data['accessToken'] as String;
        final user = AppUserModel.fromJson(
          data['user'] as Map<String, dynamic>,
        );
        _api.setToken(token);
        await _db.upsertSyncedUser(user, passwordForLocalCache: password);
        await _db.setSetting('active_user_id', user.id);
        await _db.setSetting('active_access_token', token);
        final sub = await _repo.getSubscription(user.id);
        state = state.copyWith(
          user: user,
          subscription: sub,
          isBusy: false,
          clearError: true,
        );
        await _sync.start(user.id, isDemo: false);
        return true;
      }

      // Offline local account creation
      final localUser = await _db.registerLocalUser(
        username: u,
        password: password,
      );
      _api.setToken(null);
      await _db.setSetting('active_user_id', localUser.id);
      await _db.deleteSetting('active_access_token');
      final sub = await _repo.getSubscription(localUser.id);
      state = state.copyWith(
        user: localUser,
        subscription: sub,
        isBusy: false,
        clearError: true,
      );
      await _sync.start(localUser.id, isDemo: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<void> enterDemoMode() async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final demoUser = await _db.getOrCreateDemoUser();
      _api.setToken(null);
      await _db.setSetting('active_user_id', demoUser.id);
      await _db.deleteSetting('active_access_token');
      final sub = await _repo.getSubscription(demoUser.id);
      state = state.copyWith(
        user: demoUser,
        subscription: sub,
        isBusy: false,
        clearError: true,
      );
      await _sync.start(demoUser.id, isDemo: true);
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Failed to launch Demo Version: $e',
      );
    }
  }

  Future<void> refreshSubscription() async {
    final user = state.user;
    if (user == null) return;
    if (_api.hasToken) {
      try {
        final res = await _api.getJson('/v1/subscription');
        final data = res['data'] as Map<String, dynamic>;
        final plan = data['plan'] as String? ?? 'FREE';
        if (plan != user.plan) {
          await _db.upsertSyncedUser(user.copyWith(plan: plan));
        }
      } catch (_) {}
    }
    final sub = await _repo.getSubscription(user.id);
    final refreshedUser = await _db.getUserById(user.id) ?? user;
    state = state.copyWith(user: refreshedUser, subscription: sub);
  }

  Future<void> upgradeToPro({
    required String paymentMethod,
    bool simulateFailure = false,
  }) async {
    final user = state.user;
    if (user == null) return;
    if (_api.hasToken) {
      await _api.postJson('/v1/subscription/upgrade', {
        'testPaymentMethod': paymentMethod,
        'simulateFailure': simulateFailure,
        'durationDays': 30,
      });
    }
    final sub = await _repo.upgradeToPro(
      user.id,
      paymentMethod: paymentMethod,
      simulateFailure: simulateFailure,
    );
    final refreshed = await _db.getUserById(user.id);
    state = state.copyWith(
      user: refreshed ?? user.copyWith(plan: 'PRO'),
      subscription: sub,
    );
  }

  Future<void> downgradeToFree({String? reason}) async {
    final user = state.user;
    if (user == null) return;
    if (_api.hasToken) {
      await _api.postJson('/v1/subscription/downgrade', {
        'reason': reason ?? 'User downgraded to Free',
      });
    }
    final sub = await _repo.downgradeToFree(
      user.id,
      reason: reason ?? 'User downgraded to Free (all data preserved)',
    );
    final refreshed = await _db.getUserById(user.id);
    state = state.copyWith(
      user: refreshed ?? user.copyWith(plan: 'FREE'),
      subscription: sub,
    );
  }

  Future<void> updateDisplayName(String newName) async {
    final user = state.user;
    if (user == null) return;
    final normalizedName = newName.trim();
    if (normalizedName.isEmpty) {
      throw const FormatException('Display name is required.');
    }
    AppUserModel updatedUser = user.copyWith(displayName: normalizedName);
    if (_api.hasToken) {
      final response = await _api.putJson('/auth/profile', {
        'displayName': normalizedName,
      });
      updatedUser = AppUserModel.fromJson(
        response['data'] as Map<String, dynamic>,
      );
    }
    await _db.updateUserProfile(user.id, normalizedName);
    state = state.copyWith(user: updatedUser);
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = state.user;
    if (user == null) return false;
    if (currentPassword.isEmpty || newPassword.length < 6) {
      throw const FormatException(
        'Enter the current password and a new password of at least 6 characters.',
      );
    }

    if (_api.hasToken) {
      final response = await _api.postJson('/auth/change-password', {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });
      final updatedUser = AppUserModel.fromJson(
        (response['data'] as Map<String, dynamic>?) ?? user.toJson(),
      );
      await _db.upsertSyncedUser(
        updatedUser,
        passwordForLocalCache: newPassword,
      );
      state = state.copyWith(user: updatedUser);
      return true;
    }

    return _db.changeLocalPassword(user.id, currentPassword, newPassword);
  }

  Future<void> logout() async {
    _sync.stop();
    _api.setToken(null);
    await _db.deleteSetting('active_user_id');
    await _db.deleteSetting('active_access_token');
    state = const AuthState(isRestoring: false);
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AppearanceState {
  const AppearanceState({
    this.preset = AppThemePreset.light,
    this.customSeedColor,
    this.fontScale = 1.0,
    this.compactDashboard = false,
    this.reduceMotion = false,
    this.defaultContinuousScroll = true,
  });

  final AppThemePreset preset;
  final Color? customSeedColor;
  final double fontScale;
  final bool compactDashboard;
  final bool reduceMotion;
  final bool defaultContinuousScroll;

  AppearanceState copyWith({
    AppThemePreset? preset,
    Color? customSeedColor,
    bool clearCustomSeed = false,
    double? fontScale,
    bool? compactDashboard,
    bool? reduceMotion,
    bool? defaultContinuousScroll,
  }) => AppearanceState(
    preset: preset ?? this.preset,
    customSeedColor: clearCustomSeed
        ? null
        : (customSeedColor ?? this.customSeedColor),
    fontScale: fontScale ?? this.fontScale,
    compactDashboard: compactDashboard ?? this.compactDashboard,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    defaultContinuousScroll:
        defaultContinuousScroll ?? this.defaultContinuousScroll,
  );
}

class AppearanceController extends Notifier<AppearanceState> {
  @override
  AppearanceState build() {
    Future.microtask(_load);
    return const AppearanceState();
  }

  ReadNextDatabase get _db => ref.read(dbProvider);

  Future<void> _load() async {
    try {
      final presetName = await _db.getSetting('theme_preset');
      final seedInt = await _db.getSetting('theme_seed');
      final scaleStr = await _db.getSetting('font_scale');
      final compactStr = await _db.getSetting('compact_dashboard');
      final motionStr = await _db.getSetting('reduce_motion');
      final scrollStr = await _db.getSetting('default_continuous');

      final preset = AppThemePreset.values.firstWhere(
        (e) => e.name == presetName,
        orElse: () => AppThemePreset.light,
      );
      state = AppearanceState(
        preset: preset,
        customSeedColor: seedInt != null ? Color(int.parse(seedInt)) : null,
        fontScale: scaleStr != null ? (double.tryParse(scaleStr) ?? 1.0) : 1.0,
        compactDashboard: compactStr == '1',
        reduceMotion: motionStr == '1',
        defaultContinuousScroll: scrollStr != '0',
      );
    } catch (_) {}
  }

  Future<void> setPreset(AppThemePreset preset) async {
    state = state.copyWith(preset: preset, clearCustomSeed: true);
    await _db.setSetting('theme_preset', preset.name);
    await _db.deleteSetting('theme_seed');
  }

  Future<void> setCustomAccent(Color color) async {
    state = state.copyWith(customSeedColor: color);
    await _db.setSetting('theme_seed', color.toARGB32().toString());
  }

  Future<void> setFontScale(double scale) async {
    state = state.copyWith(fontScale: scale);
    await _db.setSetting('font_scale', scale.toStringAsFixed(2));
  }

  Future<void> setCompactDashboard(bool v) async {
    state = state.copyWith(compactDashboard: v);
    await _db.setSetting('compact_dashboard', v ? '1' : '0');
  }

  Future<void> setReduceMotion(bool v) async {
    state = state.copyWith(reduceMotion: v);
    await _db.setSetting('reduce_motion', v ? '1' : '0');
  }

  Future<void> setDefaultContinuousScroll(bool v) async {
    state = state.copyWith(defaultContinuousScroll: v);
    await _db.setSetting('default_continuous', v ? '1' : '0');
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceController, AppearanceState>(
      AppearanceController.new,
    );

class LibraryState {
  const LibraryState({
    this.documents = const [],
    this.folders = const [],
    this.tags = const [],
    this.operations = const [],
    this.isLoading = false,
  });

  final List<DocumentModel> documents;
  final List<FolderModel> folders;
  final List<TagModel> tags;
  final List<OperationHistoryModel> operations;
  final bool isLoading;

  LibraryState copyWith({
    List<DocumentModel>? documents,
    List<FolderModel>? folders,
    List<TagModel>? tags,
    List<OperationHistoryModel>? operations,
    bool? isLoading,
  }) => LibraryState(
    documents: documents ?? this.documents,
    folders: folders ?? this.folders,
    tags: tags ?? this.tags,
    operations: operations ?? this.operations,
    isLoading: isLoading ?? this.isLoading,
  );
}

class LibraryController extends Notifier<LibraryState> {
  @override
  LibraryState build() {
    final auth = ref.watch(authProvider);
    if (auth.user != null) {
      Future.microtask(() => reload(auth.user!.id));
    }
    return const LibraryState();
  }

  LibraryRepository get _repo => ref.read(libraryRepoProvider);
  SyncService get _sync => ref.read(syncServiceProvider);

  Future<void> reload([String? explicitUserId]) async {
    final uid = explicitUserId ?? ref.read(authProvider).user?.id;
    if (uid == null) return;
    state = state.copyWith(isLoading: true);
    final docs = await _repo.listDocuments(uid);
    final folders = await _repo.listFolders(uid);
    final tags = await _repo.listTags(uid);
    final ops = await _repo.listOperations(uid);
    state = LibraryState(
      documents: docs,
      folders: folders,
      tags: tags,
      operations: ops,
      isLoading: false,
    );
    await _sync.refreshPendingCount();
  }
}

final libraryProvider = NotifierProvider<LibraryController, LibraryState>(
  LibraryController.new,
);
