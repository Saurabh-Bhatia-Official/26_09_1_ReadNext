import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../state/auth_provider.dart';
import '../../state/settings_provider.dart';
import 'login_screen.dart';
import 'main_shell.dart';

/// Routes between the loading state, the login screen and the main app shell
/// based on the local authentication session.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  final _pinController = TextEditingController();
  String? _pinError;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);

    switch (auth.status) {
      case AuthStatus.loading:
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        theme.colorScheme.primary,
                        const Color(0xFF06B6D4),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      AppConstants.appLogoIcon,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const SizedBox(
                  width: 140,
                  child: LinearProgressIndicator(minHeight: 4),
                ),
                const SizedBox(height: 12),
                Text(
                  'Preparing your workspace…',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        );
      case AuthStatus.authenticated:
        if (settings.appLockEnabled && settings.isAppLocked) {
          return Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Card(
                  margin: const EdgeInsets.all(24),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 44,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'ReadNext App Lock',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Enter your security PIN to unlock your documents.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _pinController,
                          obscureText: true,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Security PIN',
                            errorText: _pinError,
                            border: const OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _tryUnlock(),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _tryUnlock,
                            icon: const Icon(Icons.lock_open_rounded),
                            label: const Text('Unlock Workspace'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return const MainShell();
      case AuthStatus.unauthenticated:
        return const LoginScreen();
    }
  }

  void _tryUnlock() {
    final ok = ref
        .read(settingsProvider.notifier)
        .unlockWithPin(_pinController.text);
    if (!ok) {
      setState(() => _pinError = 'Incorrect PIN. Please try again.');
    } else {
      _pinController.clear();
      setState(() => _pinError = null);
    }
  }
}
