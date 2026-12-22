import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readnext/state/auth_provider.dart';
import 'package:readnext/state/license_provider.dart';
import 'package:readnext/ui/screens/main_shell.dart';
import 'package:readnext/ui/screens/register_screen.dart';
import 'package:readnext/ui/screens/login_screen.dart';

import 'test_helpers.dart';

ProviderContainer _containerWith(InMemoryAuthStorage storage) {
  final container = ProviderContainer(
    overrides: [authStorageProvider.overrideWithValue(storage)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthNotifier (unit)', () {
    test('register validates username, password and confirmation', () async {
      final container = _containerWith(InMemoryAuthStorage());
      final auth = container.read(authProvider.notifier);

      expect(await auth.register('ab', 'secret123'), isFalse);
      expect(container.read(authProvider).error, contains('3–24'));

      expect(await auth.register('demo', 'secret123'), isFalse);
      expect(container.read(authProvider).error, contains('reserved'));

      expect(await auth.register('alice', '123'), isFalse);
      expect(container.read(authProvider).error, contains('6 characters'));

      expect(
        await auth.register('alice', 'secret123', confirmPassword: 'different'),
        isFalse,
      );
      expect(container.read(authProvider).error, contains('do not match'));
      expect(container.read(authProvider).isAuthenticated, isFalse);
    });

    test(
      'register persists salted hash, signs in and supports logout/login',
      () async {
        final storage = InMemoryAuthStorage();
        final container = _containerWith(storage);
        final auth = container.read(authProvider.notifier);

        final ok = await auth.register(
          'Alice',
          'secret123',
          confirmPassword: 'secret123',
          displayName: 'Alice Walker',
        );
        expect(ok, isTrue);

        final state = container.read(authProvider);
        expect(state.status, AuthStatus.authenticated);
        expect(state.user?.username, 'alice');
        expect(state.user?.displayName, 'Alice Walker');
        expect(state.user?.initials, 'AW');
        expect(state.user?.isDemo, isFalse);

        // Stored record contains a salted hash, never the plain password
        final rawUsers = storage.values[AuthNotifier.usersKey]!;
        expect(rawUsers, isNot(contains('secret123')));
        final decoded = jsonDecode(rawUsers) as List;
        expect(decoded.length, 1);
        final record = decoded.first as Map<String, dynamic>;
        expect(record['username'], 'alice');
        expect((record['passwordHash'] as String).length, 64);
        expect(record['salt'], isNotEmpty);
        expect(storage.values[AuthNotifier.sessionKey], 'alice');

        // Duplicate username is rejected
        await auth.logout();
        expect(container.read(authProvider).status, AuthStatus.unauthenticated);
        expect(storage.values[AuthNotifier.sessionKey], '');
        expect(await auth.register('alice', 'another1'), isFalse);
        expect(container.read(authProvider).error, contains('already taken'));

        // Wrong password and unknown user are rejected
        expect(await auth.login('alice', 'wrongpass'), isFalse);
        expect(
          container.read(authProvider).error,
          contains('Incorrect password'),
        );
        expect(await auth.login('nobody', 'secret123'), isFalse);
        expect(container.read(authProvider).error, contains('No account'));

        // Valid credentials sign back in
        expect(await auth.login('alice', 'secret123'), isTrue);
        expect(container.read(authProvider).isAuthenticated, isTrue);
        expect(storage.values[AuthNotifier.sessionKey], 'alice');
      },
    );

    test('login requires both username and password', () async {
      final container = _containerWith(InMemoryAuthStorage());
      final auth = container.read(authProvider.notifier);

      expect(await auth.login('', ''), isFalse);
      expect(
        container.read(authProvider).error,
        'Enter your username and password.',
      );
    });

    test(
      'demo enters without credentials, unlocks Pro and resets on logout',
      () async {
        final storage = InMemoryAuthStorage();
        final container = _containerWith(storage);
        final auth = container.read(authProvider.notifier);

        expect(container.read(licenseProvider).isPremium, isFalse);

        await auth.enterDemo();
        final state = container.read(authProvider);
        expect(state.status, AuthStatus.authenticated);
        expect(state.user?.isDemo, isTrue);
        expect(container.read(licenseProvider).isPremium, isTrue);
        expect(
          storage.values[AuthNotifier.sessionKey],
          AuthNotifier.demoUsername,
        );

        await auth.logout();
        expect(container.read(authProvider).isAuthenticated, isFalse);
        expect(container.read(licenseProvider).isPremium, isFalse);

        // Demo account cannot be opened via the username/password form
        expect(await auth.login('demo', 'anything'), isFalse);
        expect(container.read(authProvider).error, contains('Demo button'));
      },
    );

    test('registering after demo clears demo Pro access', () async {
      final container = _containerWith(InMemoryAuthStorage());
      final auth = container.read(authProvider.notifier);

      await auth.enterDemo();
      expect(container.read(licenseProvider).isPremium, isTrue);

      expect(await auth.register('bob', 'secret123'), isTrue);
      expect(container.read(authProvider).user?.username, 'bob');
      expect(container.read(licenseProvider).isPremium, isFalse);
    });

    test('restores persisted session in a fresh container', () async {
      final storage = InMemoryAuthStorage();
      final first = _containerWith(storage);
      await first.read(authProvider.notifier).register('carol', 'secret123');
      expect(first.read(authProvider).isAuthenticated, isTrue);

      final second = _containerWith(storage);
      // Reading initializes the notifier and kicks off the async restore.
      expect(second.read(authProvider).status, AuthStatus.loading);
      await pumpEventQueue();
      expect(second.read(authProvider).status, AuthStatus.authenticated);
      expect(second.read(authProvider).user?.username, 'carol');
    });
  });

  group('Login, Register and Demo UI flows', () {
    testWidgets(
      'login screen offers Username, Password, Create New User and Demo',
      (WidgetTester tester) async {
        final storage = InMemoryAuthStorage();
        final container = await pumpReadNextApp(
          tester,
          size: const Size(1280, 900),
          signIn: false,
          storage: storage,
        );

        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byKey(const Key('login_username')), findsOneWidget);
        expect(find.byKey(const Key('login_password')), findsOneWidget);
        expect(find.byKey(const Key('login_submit')), findsOneWidget);
        expect(find.byKey(const Key('login_create_user')), findsOneWidget);
        expect(find.byKey(const Key('login_demo')), findsOneWidget);
        expect(find.text('Create New User'), findsOneWidget);
        expect(find.text('Try Demo — no sign-in needed'), findsOneWidget);
        expect(container.read(authProvider).isAuthenticated, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Demo button enters MainShell without credentials and unlocks Pro',
      (WidgetTester tester) async {
        final storage = InMemoryAuthStorage();
        final container = await pumpReadNextApp(
          tester,
          size: const Size(1280, 900),
          signIn: false,
          storage: storage,
        );

        final demoButton = find.byKey(const Key('login_demo'));
        await tester.ensureVisible(demoButton);
        await tester.pumpAndSettle();
        await tester.tap(demoButton);
        await tester.pumpAndSettle();

        expect(find.byType(LoginScreen), findsNothing);
        expect(find.byType(MainShell), findsOneWidget);
        expect(container.read(authProvider).user?.isDemo, isTrue);
        expect(container.read(licenseProvider).isPremium, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Create New User registers, signs in, logs out and signs back in',
      (WidgetTester tester) async {
        final storage = InMemoryAuthStorage();
        final container = await pumpReadNextApp(
          tester,
          size: const Size(1280, 900),
          signIn: false,
          storage: storage,
        );

        // Open register screen
        final createUser = find.byKey(const Key('login_create_user'));
        await tester.ensureVisible(createUser);
        await tester.pumpAndSettle();
        await tester.tap(createUser);
        await tester.pumpAndSettle();
        expect(find.byType(RegisterScreen), findsOneWidget);
        expect(find.text('Create New User'), findsWidgets);

        // Fill in the form and submit
        await tester.enterText(
          find.byKey(const Key('register_display_name')),
          'Priya Sharma',
        );
        await tester.enterText(
          find.byKey(const Key('register_username')),
          'priya',
        );
        await tester.enterText(
          find.byKey(const Key('register_password')),
          'secret123',
        );
        await tester.enterText(
          find.byKey(const Key('register_confirm')),
          'secret123',
        );
        final submit = find.byKey(const Key('register_submit'));
        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        await tester.tap(submit);
        await tester.pumpAndSettle();

        // Registered user lands on the main shell with Free plan
        expect(find.byType(RegisterScreen), findsNothing);
        expect(find.byType(MainShell), findsOneWidget);
        expect(container.read(authProvider).user?.username, 'priya');
        expect(container.read(authProvider).user?.displayName, 'Priya Sharma');
        expect(container.read(licenseProvider).isPremium, isFalse);

        // Log out through the account menu
        await tester.tap(find.byTooltip('Account & plan'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Log out'));
        await tester.pumpAndSettle();
        expect(find.byType(MainShell), findsNothing);
        expect(find.byType(LoginScreen), findsOneWidget);

        // Wrong password shows an error and keeps the user on login
        await tester.enterText(
          find.byKey(const Key('login_username')),
          'priya',
        );
        await tester.enterText(
          find.byKey(const Key('login_password')),
          'wrongpass',
        );
        final signIn = find.byKey(const Key('login_submit'));
        await tester.ensureVisible(signIn);
        await tester.pumpAndSettle();
        await tester.tap(signIn);
        await tester.pumpAndSettle();
        expect(find.textContaining('Incorrect password'), findsOneWidget);
        expect(find.byType(MainShell), findsNothing);

        // Correct password signs back in
        await tester.enterText(
          find.byKey(const Key('login_password')),
          'secret123',
        );
        await tester.ensureVisible(signIn);
        await tester.pumpAndSettle();
        await tester.tap(signIn);
        await tester.pumpAndSettle();
        expect(find.byType(MainShell), findsOneWidget);
        expect(container.read(authProvider).user?.username, 'priya');
      },
    );

    testWidgets(
      'Demo session restores after recreating the app with same storage',
      (WidgetTester tester) async {
        final storage = InMemoryAuthStorage();
        await pumpReadNextApp(
          tester,
          size: const Size(1280, 900),
          signIn: false,
          storage: storage,
        );
        await tester.tap(find.byKey(const Key('login_demo')));
        await tester.pumpAndSettle();
        expect(find.byType(MainShell), findsOneWidget);

        // Re-pump a fresh app sharing the same storage; the session restores.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        final container = await pumpReadNextApp(
          tester,
          size: const Size(1280, 900),
          signIn: false,
          storage: storage,
        );
        expect(find.byType(MainShell), findsOneWidget);
        expect(container.read(authProvider).user?.isDemo, isTrue);
      },
    );
  });
}
