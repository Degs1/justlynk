import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Full-width primary action button with accent fill and 100ms press feedback.
class PrimaryButton extends StatefulWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.isLoading = false,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool fullWidth;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final enabled = widget.onPressed != null && !widget.isLoading;

    final button = AnimatedScale(
      scale: _pressed && enabled ? 0.98 : 1.0,
      duration: AppMotion.press,
      curve: AppMotion.pressCurve,
      child: Material(
        color: enabled ? c.primary : c.surface3,
        borderRadius: AppRadii.baseAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? widget.onPressed : null,
          onHighlightChanged: (v) => setState(() => _pressed = v),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: widget.isLoading
                ? Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.onPrimary,
                      ),
                    ),
                  )
                : Row(
                    mainAxisSize:
                        widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: widget.trailingIcon != null
                        ? MainAxisAlignment.spaceBetween
                        : MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.leadingIcon != null) ...[
                            Icon(
                              widget.leadingIcon,
                              size: 18,
                              color: enabled ? c.onPrimary : c.textMuted,
                            ),
                            const SizedBox(width: AppSpacing.compact),
                          ],
                          Text(
                            widget.label,
                            style: JustLynkTypography.labelMd(
                              enabled ? c.onPrimary : c.textMuted,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      if (widget.trailingIcon != null) ...[
                        const SizedBox(width: AppSpacing.compact),
                        Icon(
                          widget.trailingIcon,
                          size: 18,
                          color: enabled ? c.onPrimary : c.textMuted,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );

    return widget.fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Outlined secondary action button on surface2 with crisp border.
class SecondaryButton extends StatefulWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final bool fullWidth;

  @override
  State<SecondaryButton> createState() => _SecondaryButtonState();
}

class _SecondaryButtonState extends State<SecondaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final enabled = widget.onPressed != null;

    final button = AnimatedScale(
      scale: _pressed && enabled ? 0.98 : 1.0,
      duration: AppMotion.press,
      curve: AppMotion.pressCurve,
      child: Material(
        color: c.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.baseAll,
          side: BorderSide(color: c.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? widget.onPressed : null,
          onHighlightChanged: (v) => setState(() => _pressed = v),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.compact,
            ),
            child: Row(
              mainAxisSize:
                  widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.leadingIcon != null) ...[
                  Icon(
                    widget.leadingIcon,
                    size: 18,
                    color: enabled ? c.onSurface : c.textMuted,
                  ),
                  const SizedBox(width: AppSpacing.compact),
                ],
                Text(
                  widget.label,
                  style: JustLynkTypography.labelMd(
                    enabled ? c.onSurface : c.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return widget.fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// 40×40 circular icon button with surface background, border, and optional dot badge.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.showBadgeDot = false,
    this.badgeColor,
    this.label,
  });

  final IconData? icon;
  final String? label;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool showBadgeDot;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: label != null ? c.surface2 : c.surface,
        shape: CircleBorder(side: BorderSide(color: c.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (label != null)
                  Text(
                    label!,
                    style: JustLynkTypography.labelMd(c.onSurface),
                  )
                else if (icon != null)
                  Icon(icon, size: 20, color: c.onSurface),
                if (showBadgeDot)
                  Positioned(
                    top: 9,
                    right: 9,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: badgeColor ?? AppSemanticColors.successTint,
                        shape: BoxShape.circle,
                      ),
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
