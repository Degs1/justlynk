import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../domain/variable_models.dart';
import 'create_variable_sheet.dart';
import 'variables_controller.dart';

/// Project Variables view matching `docs/stitch/project_variables/screen.png`.
class ProjectVariablesView extends ConsumerStatefulWidget {
  const ProjectVariablesView({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<ProjectVariablesView> createState() =>
      _ProjectVariablesViewState();
}

class _ProjectVariablesViewState extends ConsumerState<ProjectVariablesView> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  VariableDataType? _typeFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VariableModel> _filtered(List<VariableModel> list) {
    final q = _query.trim().toLowerCase();
    return list.where((v) {
      final matchesQuery = q.isEmpty ||
          v.label.toLowerCase().contains(q) ||
          v.identifier.toLowerCase().contains(q);
      final matchesType = _typeFilter == null || v.dataType == _typeFilter;
      return matchesQuery && matchesType;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final all = ref
        .watch(variablesControllerProvider)
        .where((v) => v.projectId == widget.projectId)
        .toList();
    final visible = _filtered(all);
    final pad = MediaQuery.viewPaddingOf(context);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        (pad.bottom > 0 ? pad.bottom : AppSpacing.md) + AppSpacing.xl,
      ),
      children: [
        // Search + New Variable row
        Row(
          children: [
            Expanded(
              child: JustLynkSearchField(
                controller: _searchController,
                hintText: 'Filter variables...',
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(width: AppSpacing.compact),
            Material(
              color: c.primary,
              borderRadius: AppRadii.baseAll,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => showCreateVariableSheet(
                  context,
                  projectId: widget.projectId,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 17, color: c.onPrimary),
                      const SizedBox(width: 4),
                      Text(
                        'New Variable',
                        style: JustLynkTypography.labelSm(c.onPrimary)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Type Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _TypeFilterPill(
                label: 'All',
                selected: _typeFilter == null,
                onTap: () => setState(() => _typeFilter = null),
              ),
              for (final type in VariableDataType.values) ...[
                const SizedBox(width: AppSpacing.compact),
                _TypeFilterPill(
                  label: type.label,
                  selected: _typeFilter == type,
                  onTap: () => setState(() => _typeFilter = type),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Header count
        Row(
          children: [
            Text(
              'Project Variables',
              style: JustLynkTypography.labelMd(c.onSurfaceVariant),
            ),
            const Spacer(),
            Text(
              '${visible.length} variable${visible.length == 1 ? '' : 's'}',
              style: JustLynkTypography.monoSm(c.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.compact),

        if (visible.isEmpty)
          SurfaceCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                Icon(Icons.tune_rounded, size: 32, color: c.onSurfaceVariant),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'No variables yet',
                  style: JustLynkTypography.titleMd(c.onSurface),
                ),
                const SizedBox(height: AppSpacing.micro),
                Text(
                  'Create variables to bridge device telemetry and dashboard widgets.',
                  textAlign: TextAlign.center,
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < visible.length; i++) ...[
            _VariableCard(
              variable: visible[i],
              onTap: () => showCreateVariableSheet(
                context,
                projectId: widget.projectId,
                existing: visible[i],
              ),
            ),
            if (i < visible.length - 1) const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}

class _VariableCard extends StatelessWidget {
  const _VariableCard({
    required this.variable,
    required this.onTap,
  });

  final VariableModel variable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final valueColor = variable.isBooleanTrue
        ? AppSemanticColors.successTint
        : c.onBackground;

    return SurfaceCard(
      onTap: onTap,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            variable.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: JustLynkTypography.titleMd(c.onSurface)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.compact),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface2,
                            borderRadius: AppRadii.fullAll,
                            border: Border.all(color: c.border),
                          ),
                          child: Text(
                            variable.dataType.label,
                            style: JustLynkTypography.labelSm(
                              c.onSurfaceVariant,
                            ).copyWith(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.compact),
                    InkWell(
                      borderRadius: AppRadii.smAll,
                      onTap: () => copyWithFeedback(
                        context,
                        variable.identifier,
                        label: 'Copied "${variable.identifier}"',
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            variable.identifier,
                            style: JustLynkTypography.monoSm(
                              c.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.copy_rounded,
                            size: 13,
                            color: c.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    variable.displayValue,
                    style: JustLynkTypography.monoLg(valueColor),
                  ),
                  if (variable.unit.isNotEmpty)
                    Text(
                      variable.unit,
                      style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                    ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Divider(height: 1, color: c.border),
          ),
          Row(
            children: [
              Text(
                variable.updatedAgo,
                style: JustLynkTypography.monoSm(c.onSurfaceVariant),
              ),
              const Spacer(),
              Text(
                'Linked to ${variable.linkedWidgetsCount} widget${variable.linkedWidgetsCount == 1 ? '' : 's'}',
                style: JustLynkTypography.bodySm(c.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TypeFilterPill extends StatelessWidget {
  const _TypeFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return InkWell(
      borderRadius: AppRadii.fullAll,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.stateChange,
        curve: AppMotion.stateChangeCurve,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.compact,
        ),
        decoration: BoxDecoration(
          color: selected ? c.primary : c.surface,
          borderRadius: AppRadii.fullAll,
          border: selected ? null : Border.all(color: c.border),
        ),
        child: Text(
          label,
          style: JustLynkTypography.labelSm(
            selected ? c.onPrimary : c.onSurfaceVariant,
          ).copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
        ),
      ),
    );
  }
}
