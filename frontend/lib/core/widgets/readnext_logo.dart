import 'package:material_ui/material_ui.dart';
import '../config/app_config.dart';

class ReadNextLogo extends StatelessWidget {
  const ReadNextLogo({
    super.key,
    this.height = 44,
    this.borderRadius = 10,
    this.showShadow = false,
  });

  final double height;
  final double borderRadius;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        color: Colors.white,
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Image.asset(
        AppConfig.logoAssetPath,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.picture_as_pdf_rounded, size: height * 0.72, color: const Color(0xFF1D4ED8)),
            const SizedBox(width: 8),
            Text(
              AppConfig.appName,
              style: TextStyle(
                fontSize: height * 0.48,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
