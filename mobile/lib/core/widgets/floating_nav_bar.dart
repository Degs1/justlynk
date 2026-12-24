import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

class FloatingNavItem {
  const FloatingNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Floating Liquid Glass bottom navigation bar matching DESIGN.md & Stitch:
/// 4 global items (`Live`, `Projects`, `Templates`, `Settings`).
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.items = defaultItems,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<FloatingNavItem> items;

  static const List<FloatingNavItem> defaultItems = [
    FloatingNavItem(
      label: 'Live',
      icon: Icons.sensors_rounded,
      activeIcon: Icons.sensors_rounded,
    ),
    FloatingNavItem(
      label: 'Projects',
      icon: Icons.folder_outlined,
      activeIcon: Icons.folder_rounded,
    ),
    FloatingNavItem(
      label: 'Templates',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
    FloatingNavItem(
      label: 'Settings',
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final useBlur = c.liquidGlassEnabled;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final dock = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.compact,
        vertical: AppSpacing.compact,
      ),
      decoration: BoxDecoration(
        color: c.glassSurface.withValues(
          alpha: useBlur ? (c.isDark ? 0.78 : 0.82) : (c.isDark ? 0.88 : 0.92),
        ),
        borderRadius: AppRadii.xlAll,
        border: Border.all(color: c.glassBorder),
        gradient: useBlur
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: c.isDark
                    ? [
                        Colors.white.withValues(alpha: 0.11),
                        Colors.white.withValues(alpha: 0.02),
                        Colors.transparent,
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.42),
                        Colors.white.withValues(alpha: 0.08),
                        Colors.transparent,
                      ],
                stops: const [0.0, 0.35, 1.0],
              )
            : null,
        boxShadow: useBlur
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.32 : 0.10),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: _NavTabButton(
                item: items[i],
                selected: i == currentIndex,
                onTap: () => onTap(i),
              ),
            ),
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        (bottomInset > 0 ? bottomInset : AppSpacing.sm) + AppSpacing.micro,
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: useBlur
              ? RepaintBoundary(
                  child: ClipRRect(
                    borderRadius: AppRadii.xlAll,
                    clipBehavior: Clip.hardEdge,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: 5.5,
                        sigmaY: 5.5,
                        tileMode: TileMode.clamp,
                      ),
                      child: dock,
                    ),
                  ),
                )
              : dock,
        ),
      ),
    );
  }
}

class _NavTabButton extends StatelessWidget {
  const _NavTabButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final FloatingNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final fg = selected ? c.primary : c.onSurfaceVariant;
    final bg = selected
        ? c.primary.withValues(alpha: c.isDark ? 0.12 : 0.10)
        : Colors.transparent;

    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: InkWell(
        borderRadius: AppRadii.mdAll,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.stateChange,
          curve: AppMotion.stateChangeCurve,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.micro),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppRadii.mdAll,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? item.activeIcon : item.icon,
                size: 22,
                color: fg,
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: JustLynkTypography.labelSm(fg).copyWith(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
