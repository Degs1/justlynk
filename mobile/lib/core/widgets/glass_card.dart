import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Subtle Liquid Glass container reserved ONLY for floating nav bars,
/// bottom sheets, modals, floating controls, and contextual overlays.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.borderRadius,
    this.borderColor,
    this.backgroundColor,
    this.blurSigma = 6,
    this.enableBlur = true,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final Color? borderColor;
  final Color? backgroundColor;
  final double blurSigma;
  final bool enableBlur;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final radius = borderRadius ?? AppRadii.mdAll;
    final useBlur = enableBlur && c.liquidGlassEnabled;
    final fill = backgroundColor ??
        c.glassSurface.withValues(
          alpha: useBlur ? (c.isDark ? 0.72 : 0.78) : (c.isDark ? 0.88 : 0.92),
        );
    final border = borderColor ?? c.glassBorder;

    final container = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        border: Border.all(color: border),
        gradient: c.liquidGlassEnabled
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: c.isDark
                    ? [
                        Colors.white.withValues(alpha: 0.08),
                        Colors.white.withValues(alpha: 0.015),
                        Colors.transparent,
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.36),
                        Colors.white.withValues(alpha: 0.06),
                        Colors.transparent,
                      ],
                stops: const [0.0, 0.38, 1.0],
              )
            : null,
        boxShadow: useBlur
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.24 : 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: child,
    );

    Widget content = useBlur
        ? RepaintBoundary(
            child: ClipRRect(
              borderRadius: radius,
              clipBehavior: Clip.hardEdge,
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: blurSigma,
                  sigmaY: blurSigma,
                  tileMode: TileMode.clamp,
                ),
                child: container,
              ),
            ),
          )
        : container;

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: content,
        ),
      );
    }

    return content;
  }
}

/// Solid monochrome card surface for data cards, device rows, lists, and forms.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.borderRadius,
    this.borderColor,
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final Color? borderColor;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final radius = borderRadius ?? AppRadii.mdAll;

    return Material(
      color: color ?? c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor ?? c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Padding(padding: padding, child: child),
            )
          : Padding(padding: padding, child: child),
    );
  }
}
