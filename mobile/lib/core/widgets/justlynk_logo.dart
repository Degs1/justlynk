import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Official JustLynk JL monogram mark cropped from `docs/logo_pack.jpeg`.
/// Dynamically tinted with the active accent color (`context.jl.primary`).
class JustLynkLogo extends StatelessWidget {
  const JustLynkLogo({
    super.key,
    this.size = 20,
    this.color,
    this.strokeWidth = 2.0,
  });

  final double size;
  final Color? color;

  /// Retained for API compatibility with existing call sites.
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? context.jl.primary;
    return Image.asset(
      'assets/images/justlynk_logo_mark.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: effectiveColor,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
    );
  }
}
