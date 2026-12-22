import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/app_error.dart';
import '../data/database/app_database.dart';
import '../data/models/app_models.dart';
import 'backend_providers.dart';
import 'license_provider.dart';

enum AuthStatus { loading, unauthenticated, authenticated }

/// A signed-in ReadNext user.
class AuthUser {
  final String id;
  final String username;
  final String displayName;
  final DateTime createdAt;
  final bool isDemo;
  final bool isBackendSynced;

  const AuthUser({
    String? id,
    required this.username,
    required this.displayName,
    required this.createdAt,
    this.isDemo = false,
    this.isBackendSynced = false,
  }) : id = id ?? username;

  String get initials {
    final source = displayName.trim().isNotEmpty
        ? displayName.trim()
        : username;
    final parts = source
        .split(RegExp(r'[\s._-]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, min(2, parts.first.length)).toUpperCase();
    }
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }

  String get roleLabel =>
      isDemo ? 'Demo workspace · Pro unlocked' : 'Local account';
}

class AuthState {
  final AuthStatus status;
  final AuthUser? user;
  final String? error;
  final bool isBusy;

  const AuthState({
    this.status = AuthStatus.loading,
    this.user,
    this.error,
    this.isBusy = false,
  });

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    AuthUser? user,
    String? error,
    bool clearError = false,
    bool? isBusy,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      error: clearError ? null : (error ?? this.error),
      isBusy: isBusy ?? this.isBusy,
    );
  }
}

/// Storage abstraction so authentication can be exercised in tests without a
/// platform database.
abstract class AuthStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class DbAuthStorage implements AuthStorage {
  const DbAuthStorage();

  @override
  Future<String?> read(String key) async {
    try {
      return await AppDatabase.instance.getPreference(key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await AppDatabase.instance.setPreference(key, value);
    } catch (_) {
      // Best-effort persistence.
    }
  }
}

class InMemoryAuthStorage implements AuthStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

final authStorageProvider = Provider<AuthStorage>(
  (ref) => const DbAuthStorage(),
);

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

class _StoredUser {
  final String username;
  final String displayName;
  final String salt;
  final String passwordHash;
  final String createdAt;
  final bool isDemo;

  const _StoredUser({
    required this.username,
    required this.displayName,
    required this.salt,
    required this.passwordHash,
    required this.createdAt,
    this.isDemo = false,
  });

  Map<String, dynamic> toJson() => {
    'username': username,
    'displayName': displayName,
    'salt': salt,
    'passwordHash': passwordHash,
    'createdAt': createdAt,
    'isDemo': isDemo,
  };

  factory _StoredUser.fromJson(Map<String, dynamic> json) => _StoredUser(
    username: (json['username'] as String? ?? '').toLowerCase(),
    displayName:
        json['displayName'] as String? ?? json['username'] as String? ?? '',
    salt: json['salt'] as String? ?? '',
    passwordHash: json['passwordHash'] as String? ?? '',
    createdAt: json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
    isDemo: json['isDemo'] == true,
  );

  AuthUser toAuthUser() => AuthUser(
    username: username,
    displayName: displayName.isEmpty ? username : displayName,
    createdAt: DateTime.tryParse(createdAt) ?? DateTime.now(),
    isDemo: isDemo,
  );
}

class AuthNotifier extends Notifier<AuthState> {
  static const usersKey = 'auth_users_v1';
  static const sessionKey = 'auth_session_v1';
  static const tokenKey = 'auth_access_token_v1';
  static const userIdKey = 'auth_user_id_v1';
  static const demoUsername = 'demo';
  static const demoLicenseKey = 'DEMO-PREMIUM-UNLOCKED';

  List<_StoredUser> _users = [];
  Future<void>? _loading;
  bool _disposed = false;

  AuthStorage get _storage => ref.read(authStorageProvider);
  bool get _useBackendAndSqlite => _storage is! InMemoryAuthStorage;

  @override
  AuthState build() {
    ref.onDispose(() => _disposed = true);
    _loading = _restore();
    return const AuthState(status: AuthStatus.loading);
  }

  Future<void> _restore() async {
    try {
      final usersRaw = await _storage.read(usersKey);
      _users = _decodeUsers(usersRaw);
      final session = await _storage.read(sessionKey);
      if (_disposed) return;

      if (_useBackendAndSqlite && session != null && session.isNotEmpty) {
        final db = ref.read(readNextDbProvider);
        final api = ref.read(apiClientProvider);
        final savedToken = await _storage.read(tokenKey);
        final savedUserId = await _storage.read(userIdKey);
        if (savedToken != null && savedToken.isNotEmpty) {
          api.setToken(savedToken);
        }
        if (savedUserId != null && savedUserId.isNotEmpty) {
          final dbUser = await db.getUserById(savedUserId);
          if (dbUser != null && !_disposed) {
            await _activateSession(
              user: AuthUser(
                id: dbUser.id,
                username: dbUser.username,
                displayName: dbUser.displayName,
                createdAt: DateTime.fromMillisecondsSinceEpoch(
                  dbUser.createdAt,
                ),
                isDemo: dbUser.isDemo,
                isBackendSynced: api.hasToken,
              ),
              isDemo: dbUser.isDemo,
              syncPlanFromDb: !dbUser.isDemo,
              plan: dbUser.plan,
            );
            return;
          }
        }
      }

      final match = _findByUsername(session ?? '');
      if (match != null) {
        final authUser = match.toAuthUser();
        if (_useBackendAndSqlite) {
          await _activateSession(
            user: authUser,
            isDemo: match.isDemo,
            syncPlanFromDb: false,
          );
        } else {
          state = AuthState(
            status: AuthStatus.authenticated,
            user: authUser,
          );
        }
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    } catch (_) {
      if (!_disposed) {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    }
  }

  Future<void> _activateSession({
    required AuthUser user,
    required bool isDemo,
    bool syncPlanFromDb = true,
    String? plan,
  }) async {
    if (_disposed) return;
    ref.read(activeUserIdProvider.notifier).setUserId(user.id);
    if (syncPlanFromDb && plan != null) {
      await ref.read(licenseProvider.notifier).syncPlanFromServer(plan);
    }
    state = AuthState(status: AuthStatus.authenticated, user: user);
    if (_useBackendAndSqlite) {
      try {
        await ref
            .read(syncServiceProvider)
            .start(user.id, isDemo: isDemo);
      } catch (_) {}
    }
  }

  Future<void> _ensureLoaded() async {
    if (_loading != null) await _loading;
  }

  List<_StoredUser> _decodeUsers(String? raw) {
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => _StoredUser.fromJson(Map<String, dynamic>.from(e)))
          .where((u) => u.username.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  _StoredUser? _findByUsername(String username) {
    final key = username.trim().toLowerCase();
    if (key.isEmpty) return null;
    for (final user in _users) {
      if (user.username == key) return user;
    }
    return null;
  }

  Future<void> _persistUsers() async {
    await _storage.write(
      usersKey,
      jsonEncode(_users.map((u) => u.toJson()).toList()),
    );
  }

  Future<void> _setSession(String username) async {
    await _storage.write(sessionKey, username);
  }

  static String _hashPassword(String salt, String password) {
    return sha256.convert(utf8.encode('$salt:$password')).toString();
  }

  static String _generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }

  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }

  /// Signs in with an existing local account. Demo accounts are only opened
  /// through the Demo button so they can never be entered with blank details.
  Future<bool> login(String username, String password) async {
    if (state.isBusy) return false;
    await _ensureLoaded();
    final cleanUser = username.trim().toLowerCase();
    if (cleanUser.isEmpty || password.isEmpty) {
      state = state.copyWith(error: 'Enter your username and password.');
      return false;
    }
    state = state.copyWith(isBusy: true, clearError: true);

    if (_useBackendAndSqlite) {
      final api = ref.read(apiClientProvider);
      final db = ref.read(readNextDbProvider);
      try {
        final serverUp = await api.checkHealth();
        if (serverUp) {
          final res = await api.postJson('/auth/login', {
            'username': cleanUser,
            'password': password,
          });
          final data = res['data'] as Map<String, dynamic>;
          final token = data['accessToken'] as String;
          final remoteUser = AppUserModel.fromJson(
            data['user'] as Map<String, dynamic>,
          );
          api.setToken(token);
          await db.upsertSyncedUser(
            remoteUser,
            passwordForLocalCache: password,
          );
          await _storage.write(tokenKey, token);
          await _storage.write(userIdKey, remoteUser.id);
          await _setSession(remoteUser.username);
          await _activateSession(
            user: AuthUser(
              id: remoteUser.id,
              username: remoteUser.username,
              displayName: remoteUser.displayName,
              createdAt: DateTime.fromMillisecondsSinceEpoch(
                remoteUser.createdAt,
              ),
              isDemo: remoteUser.isDemo,
              isBackendSynced: true,
            ),
            isDemo: remoteUser.isDemo,
            plan: remoteUser.plan,
          );
          return true;
        }

        // Offline SQLite fallback
        final dbUser = await db.authenticateLocalUser(cleanUser, password);
        if (dbUser != null) {
          api.setToken(null);
          await _storage.write(tokenKey, '');
          await _storage.write(userIdKey, dbUser.id);
          await _setSession(dbUser.username);
          await _activateSession(
            user: AuthUser(
              id: dbUser.id,
              username: dbUser.username,
              displayName: dbUser.displayName,
              createdAt: DateTime.fromMillisecondsSinceEpoch(dbUser.createdAt),
              isDemo: dbUser.isDemo,
            ),
            isDemo: dbUser.isDemo,
            plan: dbUser.plan,
          );
          return true;
        }
      } on AppError catch (e) {
        state = state.copyWith(isBusy: false, error: e.message);
        return false;
      } catch (_) {
        // Fall through to legacy local AuthStorage check
      }
    }

    final stored = _findByUsername(cleanUser);
    if (stored == null) {
      state = state.copyWith(
        isBusy: false,
        error:
            'No account found for "$cleanUser". Create a new user to get started.',
      );
      return false;
    }
    if (stored.isDemo) {
      state = state.copyWith(
        isBusy: false,
        error: 'Use the Demo button to open the demo workspace instantly.',
      );
      return false;
    }
    if (_hashPassword(stored.salt, password) != stored.passwordHash) {
      state = state.copyWith(
        isBusy: false,
        error: 'Incorrect password. Please try again.',
      );
      return false;
    }

    await _setSession(stored.username);
    // A previous demo session should not leak Pro access into a free account.
    if (ref.read(licenseProvider).licenseKey == demoLicenseKey) {
      await ref.read(licenseProvider.notifier).setFreeTier();
    }
    if (_disposed) return true;
    final authUser = stored.toAuthUser();
    if (_useBackendAndSqlite) {
      try {
        final db = ref.read(readNextDbProvider);
        var dbUser = await db.authenticateLocalUser(cleanUser, password);
        dbUser ??= await db.registerLocalUser(
          username: cleanUser,
          password: password,
        );
        await _storage.write(userIdKey, dbUser.id);
        await _activateSession(
          user: AuthUser(
            id: dbUser.id,
            username: dbUser.username,
            displayName: dbUser.displayName,
            createdAt: DateTime.fromMillisecondsSinceEpoch(dbUser.createdAt),
          ),
          isDemo: false,
          plan: dbUser.plan,
        );
        return true;
      } catch (_) {}
    }
    state = AuthState(
      status: AuthStatus.authenticated,
      user: authUser,
    );
    return true;
  }

  /// Creates a new local account and signs straight into it.
  Future<bool> register(
    String username,
    String password, {
    String? confirmPassword,
    String? displayName,
  }) async {
    if (state.isBusy) return false;
    await _ensureLoaded();
    final cleanUser = username.trim().toLowerCase();
    final cleanDisplay = (displayName ?? '').trim();

    if (!RegExp(r'^[a-z0-9._-]{3,24}$').hasMatch(cleanUser)) {
      state = state.copyWith(
        error:
            'Username must be 3–24 characters using letters, numbers, dot, dash or underscore.',
      );
      return false;
    }
    if (cleanUser == demoUsername) {
      state = state.copyWith(
        error: 'That username is reserved. Please choose another.',
      );
      return false;
    }
    if (_findByUsername(cleanUser) != null) {
      state = state.copyWith(error: 'That username is already taken.');
      return false;
    }
    if (password.length < 6) {
      state = state.copyWith(error: 'Password must be at least 6 characters.');
      return false;
    }
    if (confirmPassword != null && confirmPassword != password) {
      state = state.copyWith(error: 'Passwords do not match.');
      return false;
    }

    state = state.copyWith(isBusy: true, clearError: true);

    if (_useBackendAndSqlite) {
      final api = ref.read(apiClientProvider);
      final db = ref.read(readNextDbProvider);
      try {
        final serverUp = await api.checkHealth();
        if (serverUp) {
          final res = await api.postJson('/auth/register', {
            'username': cleanUser,
            'password': password,
            'confirmPassword': confirmPassword ?? password,
          });
          final data = res['data'] as Map<String, dynamic>;
          final token = data['accessToken'] as String;
          final remoteUser = AppUserModel.fromJson(
            data['user'] as Map<String, dynamic>,
          );
          api.setToken(token);
          await db.upsertSyncedUser(
            remoteUser,
            passwordForLocalCache: password,
          );
          await _storage.write(tokenKey, token);
          await _storage.write(userIdKey, remoteUser.id);
          await _setSession(remoteUser.username);
          if (ref.read(licenseProvider).licenseKey == demoLicenseKey) {
            await ref.read(licenseProvider.notifier).setFreeTier();
          }
          await _activateSession(
            user: AuthUser(
              id: remoteUser.id,
              username: remoteUser.username,
              displayName: remoteUser.displayName,
              createdAt: DateTime.fromMillisecondsSinceEpoch(
                remoteUser.createdAt,
              ),
              isBackendSynced: true,
            ),
            isDemo: false,
            plan: remoteUser.plan,
          );
          return true;
        }
      } on AppError catch (e) {
        state = state.copyWith(isBusy: false, error: e.message);
        return false;
      } catch (_) {}
    }

    final salt = _generateSalt();
    final stored = _StoredUser(
      username: cleanUser,
      displayName: cleanDisplay.isEmpty ? username.trim() : cleanDisplay,
      salt: salt,
      passwordHash: _hashPassword(salt, password),
      createdAt: DateTime.now().toIso8601String(),
    );
    _users.add(stored);
    await _persistUsers();
    await _setSession(stored.username);
    if (ref.read(licenseProvider).licenseKey == demoLicenseKey) {
      await ref.read(licenseProvider.notifier).setFreeTier();
    }
    if (_disposed) return true;
    if (_useBackendAndSqlite) {
      try {
        final db = ref.read(readNextDbProvider);
        final dbUser = await db.registerLocalUser(
          username: cleanUser,
          password: password,
        );
        await _storage.write(userIdKey, dbUser.id);
        await _activateSession(
          user: AuthUser(
            id: dbUser.id,
            username: dbUser.username,
            displayName: dbUser.displayName,
            createdAt: DateTime.fromMillisecondsSinceEpoch(dbUser.createdAt),
          ),
          isDemo: false,
          plan: dbUser.plan,
        );
        return true;
      } catch (_) {}
    }
    state = AuthState(
      status: AuthStatus.authenticated,
      user: stored.toAuthUser(),
    );
    return true;
  }

  /// One-click demo workspace — requires no credentials and unlocks Pro.
  Future<void> enterDemo() async {
    if (state.isBusy) return;
    await _ensureLoaded();
    state = state.copyWith(isBusy: true, clearError: true);

    var demo = _findByUsername(demoUsername);
    if (demo == null) {
      demo = _StoredUser(
        username: demoUsername,
        displayName: 'Demo Explorer',
        salt: '',
        passwordHash: '',
        createdAt: DateTime.now().toIso8601String(),
        isDemo: true,
      );
      _users.add(demo);
      await _persistUsers();
    }
    await _setSession(demo.username);
    await ref.read(licenseProvider.notifier).setDemoPremium(true);
    if (_disposed) return;

    if (_useBackendAndSqlite) {
      try {
        final db = ref.read(readNextDbProvider);
        final dbDemo = await db.getOrCreateDemoUser();
        await _storage.write(userIdKey, dbDemo.id);
        await _storage.write(tokenKey, '');
        ref.read(apiClientProvider).setToken(null);
        await _activateSession(
          user: AuthUser(
            id: dbDemo.id,
            username: demo.username,
            displayName: demo.displayName,
            createdAt: DateTime.tryParse(demo.createdAt) ?? DateTime.now(),
            isDemo: true,
          ),
          isDemo: true,
          syncPlanFromDb: false,
        );
        return;
      } catch (_) {}
    }

    state = AuthState(
      status: AuthStatus.authenticated,
      user: demo.toAuthUser(),
    );
  }

  Future<void> logout() async {
    await _setSession('');
    await _storage.write(tokenKey, '');
    await _storage.write(userIdKey, '');
    if (_useBackendAndSqlite) {
      ref.read(apiClientProvider).setToken(null);
      ref.read(syncServiceProvider).stop();
      ref.read(activeUserIdProvider.notifier).setUserId(null);
    }
    if (ref.read(licenseProvider).licenseKey == demoLicenseKey) {
      await ref.read(licenseProvider.notifier).setFreeTier();
    }
    if (_disposed) return;
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}
