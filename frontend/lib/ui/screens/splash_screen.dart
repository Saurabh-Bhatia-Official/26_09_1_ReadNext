import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_constants.dart';
import 'auth_gate.dart';

/// Corporate Splash Screen displayed when opening the app/site.
/// Features a crisp white executive background, the ReadNext software logo,
/// animated progress bar, drifting ambient glows, dynamic status updates,
/// and a smooth fade transition to the workspace.
class SplashScreen extends StatefulWidget {
  final Duration duration;
  final Widget? nextScreen;

  const SplashScreen({
    super.key,
    this.duration = const Duration(milliseconds: 1400),
    this.nextScreen,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _ambientController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _progressAnimation;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.5, curve: Curves.easeIn),
    );

    _scaleAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
      ),
    );

    _progressAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.1, 0.95, curve: Curves.easeInOutCubic),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _proceedToWorkspace();
      }
    });

    _controller.forward();
  }

  void _proceedToWorkspace() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            widget.nextScreen ?? const AuthGate(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOut,
              ),
              child: child,
            ),
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _proceedToWorkspace,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          color: Colors.white,
          child: Stack(
            children: [
              // Drifting Ambient Corporate Glows
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _ambientController,
                    builder: (context, _) {
                      final t = _ambientController.value;
                      final wobble = Curves.easeInOut.transform(t);
                      return Stack(
                        children: [
                          Align(
                            alignment: Alignment(
                              -0.25 + wobble * 0.12,
                              -0.35 + wobble * 0.1,
                            ),
                            child: Container(
                              width: 520,
                              height: 520,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    const Color(
                                      0xFF2563EB,
                                    ).withValues(alpha: 0.08 + wobble * 0.04),
                                    const Color(
                                      0xFF0284C7,
                                    ).withValues(alpha: 0.02),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.5, 1.0],
                                ),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment(
                              0.35 - wobble * 0.16,
                              0.45 - wobble * 0.12,
                            ),
                            child: Container(
                              width: 380,
                              height: 380,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    const Color(
                                      0xFF06B6D4,
                                    ).withValues(alpha: 0.09 + wobble * 0.03),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),

              // Skip Action in Top-Right
              Positioned(
                top: 24,
                right: 24,
                child: SafeArea(
                  child: TextButton.icon(
                    onPressed: _proceedToWorkspace,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF475569),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(
                          color: Color(0xFFE2E8F0),
                          width: 1,
                        ),
                      ),
                      backgroundColor: const Color(0xFFF8FAFC),
                    ),
                    icon: const Icon(Icons.arrow_forward, size: 14),
                    label: const Text(
                      'Skip to App',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),

              // Central Brand & Progress Area
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: ScaleTransition(
                      scale: _scaleAnimation,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Floating Software Logo with soft pulsing halo
                            AnimatedBuilder(
                              animation: _ambientController,
                              builder: (context, child) {
                                final t = _ambientController.value;
                                final pulse =
                                    0.5 +
                                    (Curves.easeInOut.transform(
                                          t < 0.5 ? t * 2 : (1 - t) * 2,
                                        ) *
                                        0.5);
                                final float = (pulse - 0.5) * 8;
                                return Transform.translate(
                                  offset: Offset(0, -float),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(30),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF2563EB)
                                              .withValues(
                                                alpha: 0.16 + pulse * 0.1,
                                              ),
                                          blurRadius: 32 + pulse * 16,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                    child: child,
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(30),
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF60A5FA),
                                      Color(0xFF2563EB),
                                      Color(0xFF06B6D4),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(26),
                                  ),
                                  child: Image.asset(
                                    AppConstants.appLogo,
                                    width: 132,
                                    height: 132,
                                    fit: BoxFit.contain,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        width: 132,
                                        height: 132,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF1E3A8A),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        child: const Center(
                                          child: Icon(
                                            Icons.picture_as_pdf,
                                            size: 60,
                                            color: Colors.white,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 28),

                            // App Name
                            ShaderMask(
                              blendMode: BlendMode.srcIn,
                              shaderCallback: (bounds) => const LinearGradient(
                                colors: [
                                  Color(0xFF0F172A),
                                  Color(0xFF1D4ED8),
                                  Color(0xFF0E7490),
                                ],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ).createShader(bounds),
                              child: const Text(
                                AppConstants.appName,
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  height: 1.1,
                                ),
                              ),
                            ),

                            const SizedBox(height: 8),

                            // Tagline
                            const Text(
                              'Read. Manage. Move Forward.',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1D4ED8),
                                letterSpacing: 0.4,
                              ),
                            ),

                            const SizedBox(height: 16),

                            // Corporate Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                  width: 1,
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified_user_outlined,
                                    size: 14,
                                    color: Color(0xFF0284C7),
                                  ),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Enterprise Edition • Client-Side Privacy',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF475569),
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 36),

                            // Gradient Progress Bar & Dynamic Status Indicator
                            AnimatedBuilder(
                              animation: _progressAnimation,
                              builder: (context, child) {
                                final progress = _progressAnimation.value;
                                String statusText;
                                IconData statusIcon;
                                if (progress < 0.35) {
                                  statusText =
                                      'Initializing secure PDF engine...';
                                  statusIcon = Icons.memory;
                                } else if (progress < 0.70) {
                                  statusText =
                                      'Loading client-side toolchain & workspace...';
                                  statusIcon = Icons.tune;
                                } else if (progress < 0.95) {
                                  statusText = 'Applying privacy policies...';
                                  statusIcon = Icons.shield_outlined;
                                } else {
                                  statusText = 'Ready';
                                  statusIcon = Icons.check_circle_outline;
                                }

                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 260,
                                      child: ShaderMask(
                                        blendMode: BlendMode.srcIn,
                                        shaderCallback: (bounds) =>
                                            const LinearGradient(
                                              colors: [
                                                Color(0xFF2563EB),
                                                Color(0xFF06B6D4),
                                                Color(0xFF7C3AED),
                                              ],
                                            ).createShader(bounds),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            99,
                                          ),
                                          child: SizedBox(
                                            height: 5,
                                            child: LinearProgressIndicator(
                                              value: progress,
                                              backgroundColor: const Color(
                                                0xFFE2E8F0,
                                              ),
                                              valueColor:
                                                  const AlwaysStoppedAnimation<
                                                    Color
                                                  >(Color(0xFF1D4ED8)),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        key: ValueKey(statusText),
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            statusIcon,
                                            size: 13,
                                            color: const Color(0xFF64748B),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            statusText,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom Footer
              Positioned(
                bottom: 24,
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    '${AppConstants.developerName} • v${AppConstants.appVersion}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF94A3B8),
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
