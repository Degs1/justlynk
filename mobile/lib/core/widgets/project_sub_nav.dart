import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Project-scoped horizontal pill navigation matching `docs/stitch/project_dashboard`.
enum ProjectSection {
  dashboard('Dashboard'),
  devices('Devices'),
  variables('Variables'),
  activity('Activity'),
  automations('Automations'),
  logs('Event Logs'),
  settings('Settings');

  const ProjectSection(this.label);
  final String label;
}

class ProjectSubNav extends StatefulWidget {
  const ProjectSubNav({
    super.key,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.md),
  });

  final ProjectSection selected;
  final ValueChanged<ProjectSection> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  State<ProjectSubNav> createState() => _ProjectSubNavState();
}

class _ProjectSubNavState extends State<ProjectSubNav> {
  final Map<ProjectSection, GlobalKey> _keys = {
    for (final s in ProjectSection.values) s: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    if (widget.selected != ProjectSection.dashboard) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
    }
  }

  @override
  void didUpdateWidget(covariant ProjectSubNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
    }
  }

  void _scrollToSelected() {
    final ctx = _keys[widget.selected]?.currentContext;
    if (ctx == null || !mounted) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.4,
      duration: AppMotion.stateChange,
      curve: AppMotion.stateChangeCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: widget.padding,
        itemCount: ProjectSection.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.compact),
        itemBuilder: (context, index) {
          final section = ProjectSection.values[index];
          final isActive = section == widget.selected;

          return InkWell(
            key: _keys[section],
            borderRadius: AppRadii.fullAll,
            onTap: () => widget.onSelected(section),
            child: AnimatedContainer(
              duration: AppMotion.stateChange,
              curve: AppMotion.stateChangeCurve,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.micro,
              ),
              decoration: BoxDecoration(
                color: isActive ? c.primary : c.surface,
                borderRadius: AppRadii.fullAll,
                border: isActive ? null : Border.all(color: c.border),
              ),
              child: Text(
                section.label,
                style: JustLynkTypography.labelSm(
                  isActive ? c.onPrimary : c.onSurfaceVariant,
                ).copyWith(
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
