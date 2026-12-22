import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../state/license_provider.dart';
import 'tools_catalog.dart';

class SmallToolTile extends ConsumerStatefulWidget {
  final ToolItem tool;
  final void Function(int tabIndex)? onNavigateTab;
  final VoidCallback? onBeforeOpen;

  const SmallToolTile({
    super.key,
    required this.tool,
    this.onNavigateTab,
    this.onBeforeOpen,
  });

  @override
  ConsumerState<SmallToolTile> createState() => _SmallToolTileState();
}

class _SmallToolTileState extends ConsumerState<SmallToolTile> {
  bool _isHovered = false;
  bool _isPressed = false;
  bool _opening = false;

  Future<void> _handleTap() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      await ToolsCatalog.openTool(
        context,
        ref,
        widget.tool,
        onNavigateTab: widget.onNavigateTab,
        beforeOpen: widget.onBeforeOpen,
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isPremium = ref.watch(
      licenseProvider.select((state) => state.isPremium),
    );
    final t = widget.tool;
    final locked = t.isPro && !isPremium;

    final scale = _isPressed ? 0.95 : (_isHovered ? 1.03 : 1.0);
    final hoverColor = locked ? const Color(0xFFF59E0B) : t.color;

    return Tooltip(
      message:
          '${t.code} · ${t.title} (${t.tierLabel})\n${t.description}'
          '${locked ? '\nTap to unlock with ReadNext Pro' : ''}',
      waitDuration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      textStyle: const TextStyle(fontSize: 12, color: Colors.white),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(8),
      ),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() {
          _isHovered = false;
          _isPressed = false;
        }),
        cursor: SystemMouseCursors.click,
        child: AnimatedScale(
          scale: scale,
          duration: Duration(milliseconds: _isPressed ? 90 : 180),
          curve: _isPressed ? Curves.easeOut : Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(
              0,
              _isHovered && !_isPressed ? -3 : 0,
              0,
            ),
            decoration: BoxDecoration(
              gradient: _isHovered
                  ? LinearGradient(
                      colors: [
                        hoverColor.withValues(alpha: isDark ? 0.2 : 0.1),
                        theme.cardColor,
                        theme.cardColor,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: _isHovered ? null : theme.cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _isHovered
                    ? hoverColor.withValues(alpha: 0.75)
                    : theme.dividerColor.withValues(alpha: isDark ? 0.7 : 0.9),
                width: _isHovered ? 1.5 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: _isHovered
                      ? hoverColor.withValues(alpha: 0.24)
                      : Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                  blurRadius: _isHovered ? 14 : 4,
                  offset: Offset(0, _isHovered ? 6 : 1),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onHighlightChanged: (value) =>
                          setState(() => _isPressed = value),
                      onTap: _handleTap,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 22, 8, 8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Icon Badge
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOut,
                              width: _isHovered ? 42 : 40,
                              height: _isHovered ? 42 : 40,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    t.color.withValues(
                                      alpha: locked
                                          ? 0.08
                                          : (_isHovered ? 0.3 : 0.12),
                                    ),
                                    t.color.withValues(
                                      alpha: locked
                                          ? 0.05
                                          : (_isHovered ? 0.16 : 0.07),
                                    ),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: t.color.withValues(
                                    alpha: locked
                                        ? 0.1
                                        : (_isHovered ? 0.35 : 0.12),
                                  ),
                                ),
                              ),
                              child: Icon(
                                t.icon,
                                color: t.color.withValues(
                                  alpha: locked ? 0.55 : 1,
                                ),
                                size: 22,
                              ),
                            ),
                            const SizedBox(height: 6),

                            // Title
                            Flexible(
                              child: Text(
                                t.title,
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _isHovered
                                      ? (locked
                                            ? const Color(0xFFD97706)
                                            : t.color)
                                      : theme.colorScheme.onSurface.withValues(
                                          alpha: locked ? 0.62 : 1,
                                        ),
                                  height: 1.18,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Checklist number (top-left)
                Positioned(
                  top: 6,
                  left: 6,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.07,
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        t.code,
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // FREE / PRO tier badge (top-right)
                Positioned(
                  top: 6,
                  right: 6,
                  child: IgnorePointer(
                    child: _TierBadge(tool: t, locked: locked),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TierBadge extends StatelessWidget {
  final ToolItem tool;
  final bool locked;

  const _TierBadge({required this.tool, required this.locked});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!tool.isPro) {
      final green = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: green.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: green.withValues(alpha: 0.25)),
        ),
        child: Text(
          'FREE',
          style: TextStyle(
            fontSize: 8,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            color: green,
          ),
        ),
      );
    }

    if (locked) {
      final amber = isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
        decoration: BoxDecoration(
          color: amber.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: amber.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_rounded, size: 8.5, color: amber),
            const SizedBox(width: 2),
            Text(
              'PRO',
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: amber,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
        ),
        borderRadius: BorderRadius.circular(5),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.workspace_premium_rounded, size: 8.5, color: Colors.white),
          SizedBox(width: 2),
          Text(
            'PRO',
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
