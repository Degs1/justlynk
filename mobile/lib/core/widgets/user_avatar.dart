import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Circular user avatar that renders a Google OAuth profile photo (`avatar_url`)
/// with subtle zoom and crisp `ClipOval` framing, falling back cleanly to
/// monochrome initials when absent or offline.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.size,
    required this.initials,
    this.avatarUrl,
    this.onTap,
    this.tooltip,
    this.textStyle,
    this.backgroundColor,
    this.imageScale = 1.18,
  });

  final double size;
  final String initials;
  final String? avatarUrl;
  final VoidCallback? onTap;
  final String? tooltip;
  final TextStyle? textStyle;
  final Color? backgroundColor;
  final double imageScale;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final trimmedUrl = avatarUrl?.trim() ?? '';
    final fallback = Center(
      child: Text(
        initials,
        style: textStyle ??
            JustLynkTypography.labelSm(c.onSurface)
                .copyWith(fontWeight: FontWeight.w600),
      ),
    );

    Widget avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? c.surface,
        shape: BoxShape.circle,
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.border),
      ),
      child: ClipOval(
        child: trimmedUrl.isNotEmpty
            ? Transform.scale(
                scale: imageScale,
                child: Image.network(
                  trimmedUrl,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => fallback,
                ),
              )
            : fallback,
      ),
    );

    if (onTap != null) {
      avatar = Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: avatar,
        ),
      );
    }

    if (tooltip != null && tooltip!.isNotEmpty) {
      avatar = Tooltip(message: tooltip!, child: avatar);
    }
    return avatar;
  }
}
