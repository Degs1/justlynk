import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../../projects/domain/project_models.dart';
import '../domain/automation_models.dart';
import 'automation_rule_builder_screen.dart';
import 'automations_controller.dart';

/// Project Automations list view matching `docs/stitch/project_automations/screen.png`.
class ProjectAutomationsView extends ConsumerWidget {
  const ProjectAutomationsView({super.key, required this.project});

  final ProjectModel project;

  void _openBuilder(
    BuildContext context, {
    AutomationModel? existing,
  }) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => AutomationRuleBuilderScreen(
          projectId: project.id,
          existing: existing,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.jl;
    final pad = MediaQuery.viewPaddingOf(context);
    final rules = ref
        .watch(automationsControllerProvider)
        .where((r) => r.projectId == project.id)
        .toList();
    final activeCount = rules.where((r) => r.enabled).length;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        (pad.bottom > 0 ? pad.bottom : AppSpacing.md) + AppSpacing.xl,
      ),
      children: [
        // Header row
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Automations',
                    style: JustLynkTypography.headlineMd(c.onBackground),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${rules.length} ${rules.length == 1 ? 'Rule' : 'Rules'} · $activeCount Active',
                    style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            PrimaryButton(
              label: '+ New Rule',
              fullWidth: false,
              onPressed: () => _openBuilder(context),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        if (rules.isEmpty)
          SurfaceCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                Icon(
                  Icons.bolt_rounded,
                  size: 32,
                  color: c.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'No automation rules yet',
                  style: JustLynkTypography.titleMd(c.onSurface),
                ),
                const SizedBox(height: AppSpacing.micro),
                Text(
                  'Create IF → THEN rules to trigger commands or alerts automatically.',
                  textAlign: TextAlign.center,
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: '+ New Rule',
                  fullWidth: false,
                  onPressed: () => _openBuilder(context),
                ),
              ],
            ),
          )
        else
          for (final rule in rules) ...[
            _AutomationRuleCard(
              rule: rule,
              onTap: () => _openBuilder(context, existing: rule),
              onToggle: () async {
                try {
                  await ref
                      .read(automationsControllerProvider.notifier)
                      .toggleEnabled(rule.id);
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        content: Text(extractApiError(e, fallback: 'Failed to update rule')),
                      ),
                    );
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}

class _AutomationRuleCard extends StatelessWidget {
  const _AutomationRuleCard({
    required this.rule,
    required this.onTap,
    required this.onToggle,
  });

  final AutomationModel rule;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final titleColor = rule.enabled ? c.onSurface : c.onSurfaceVariant;
    final textColor = rule.enabled ? c.onSurface : c.onSurfaceVariant;

    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.mdAll,
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      rule.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: JustLynkTypography.titleMd(titleColor)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  JustLynkSwitch(
                    value: rule.enabled,
                    onChanged: (_) => onToggle(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              _ConditionStrip(
                keyword: 'IF',
                text: rule.ifSummary,
                textColor: textColor,
              ),
              const SizedBox(height: 6),
              _ConditionStrip(
                keyword: 'THEN',
                text: rule.thenSummary,
                textColor: textColor,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      rule.footerStats,
                      style: JustLynkTypography.bodySm(c.onSurfaceVariant)
                          .copyWith(fontSize: 12),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: c.textMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConditionStrip extends StatelessWidget {
  const _ConditionStrip({
    required this.keyword,
    required this.text,
    required this.textColor,
  });

  final String keyword;
  final String text;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: AppRadii.smAll,
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Text(
            keyword,
            style: JustLynkTypography.monoSm(c.textMuted).copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: JustLynkTypography.monoSm(textColor).copyWith(
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
