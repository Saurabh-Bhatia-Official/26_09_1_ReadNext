import 'package:material_ui/material_ui.dart';

/// Shared motion tokens used across the app so timing stays consistent.
class AppMotion {
  AppMotion._();

  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 420);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve emphasized = Curves.easeOutBack;
  static const Curve spring = Curves.easeOutQuart;
}

/// Fades and slides [child] into place. Use [delay] to create staggered
/// reveals for grids and lists.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset beginOffset;
  final bool scaleFrom;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 340),
    this.beginOffset = const Offset(0, 0.08),
    this.scaleFrom = false,
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _controller, curve: AppMotion.enter);
    final child = widget.child;
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: widget.beginOffset,
          end: Offset.zero,
        ).animate(curved),
        child: widget.scaleFrom
            ? ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
                child: child,
              )
            : child,
      ),
    );
  }
}

/// Lifts and scales a card while the pointer hovers over it and gently
/// presses it down on tap. Gives surfaces a tactile, responsive feel.
class HoverLift extends StatefulWidget {
  final Widget child;
  final double hoverScale;
  final double pressedScale;
  final double lift;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final Color? glowColor;
  final bool enabled;

  const HoverLift({
    super.key,
    required this.child,
    this.hoverScale = 1.03,
    this.pressedScale = 0.97,
    this.lift = 4,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.glowColor,
    this.enabled = true,
  });

  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled;
    final scale = !active
        ? 1.0
        : _pressed
        ? widget.pressedScale
        : _hovered
        ? widget.hoverScale
        : 1.0;
    final glow = widget.glowColor ?? Theme.of(context).colorScheme.primary;

    return MouseRegion(
      cursor: widget.onTap != null && active
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) {
        if (active) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered || _pressed) {
          setState(() {
            _hovered = false;
            _pressed = false;
          });
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap != null && active
            ? (_) => setState(() => _pressed = true)
            : null,
        onTapUp: widget.onTap != null && active
            ? (_) => setState(() => _pressed = false)
            : null,
        onTapCancel: widget.onTap != null && active
            ? () => setState(() => _pressed = false)
            : null,
        onTap: widget.onTap != null && active ? widget.onTap : null,
        child: AnimatedScale(
          scale: scale,
          duration: _pressed ? AppMotion.instant : AppMotion.normal,
          curve: AppMotion.enter,
          child: AnimatedContainer(
            duration: AppMotion.normal,
            curve: AppMotion.enter,
            transform: Matrix4.translationValues(
              0,
              _hovered && !_pressed ? -widget.lift : 0,
              0,
            ),
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              boxShadow: [
                if (_hovered && active)
                  BoxShadow(
                    color: glow.withValues(alpha: 0.22),
                    blurRadius: 20,
                    spreadRadius: 0.5,
                    offset: const Offset(0, 10),
                  )
                else
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
              ],
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Wraps any tappable element and plays a quick scale-down press animation.
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final BorderRadius borderRadius;

  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.95,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: _pressed ? AppMotion.instant : AppMotion.normal,
        curve: AppMotion.emphasized,
        child: widget.child,
      ),
    );
  }
}

/// A soft ambient blob used behind hero sections to add depth without noise.
class AmbientGlow extends StatelessWidget {
  final Color color;
  final double size;
  final double opacity;

  const AmbientGlow({
    super.key,
    required this.color,
    this.size = 240,
    this.opacity = 0.28,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small pill that softly pulses, used for "live" indicators.
class PulseDot extends StatefulWidget {
  final Color color;
  final double size;

  const PulseDot({super.key, this.color = Colors.greenAccent, this.size = 8});

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return SizedBox(
          width: widget.size * 2.2,
          height: widget.size * 2.2,
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Opacity(
                  opacity: (1 - t).clamp(0.0, 1.0) * 0.6,
                  child: Container(
                    width: widget.size + (widget.size * 1.2 * t),
                    height: widget.size + (widget.size * 1.2 * t),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withValues(alpha: 0.5),
                    ),
                  ),
                ),
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Animates a number from 0 to [value] once it first appears.
class AnimatedCounter extends StatelessWidget {
  final int value;
  final TextStyle? style;
  final Duration duration;
  final String Function(int)? formatter;

  const AnimatedCounter({
    super.key,
    required this.value,
    this.style,
    this.duration = const Duration(milliseconds: 650),
    this.formatter,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: AppMotion.enter,
      builder: (context, animated, _) {
        final rounded = animated.round();
        return Text(formatter?.call(rounded) ?? '$rounded', style: style);
      },
    );
  }
}

/// A slow, subtle shimmer placeholder surface for loading states.
class ShimmerBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    this.height = 14,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    final highlight = Theme.of(context).colorScheme.surfaceContainerHigh;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            gradient: LinearGradient(
              begin: Alignment(-1 + t * 2, 0),
              end: Alignment(-0.4 + t * 2, 0),
              colors: [
                base.withValues(alpha: 0.55),
                highlight.withValues(alpha: 0.9),
                base.withValues(alpha: 0.55),
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}
