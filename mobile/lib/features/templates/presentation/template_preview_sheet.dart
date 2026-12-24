import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/network/live_sync_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../dashboard/domain/dashboard_models.dart';
import '../../dashboard/presentation/dashboard_controller.dart';
import '../../projects/presentation/projects_controller.dart';
import '../../variables/presentation/variables_controller.dart';
import '../domain/template_models.dart';

Future<void> showTemplatePreviewSheet(
  BuildContext context,
  TemplateModel template,
) {
  return showJustLynkSheet<void>(
    context: context,
    builder: (_) => _TemplatePreviewSheet(template: template),
  );
}

/// Instantiates a project, its variables, and starter dashboard from a template.
Future<void> instantiateTemplate({
  required BuildContext context,
  required WidgetRef ref,
  required TemplateModel template,
  bool closeSheet = false,
}) async {
  try {
    final isLive = ref.read(isLiveBackendSessionProvider);
    final project =
        await ref.read(projectsControllerProvider.notifier).createProject(
              name: template.name,
              description: template.shortDescription,
              icon: template.iconKind,
              templateId: isLive ? template.id : null,
            );

    if (isLive) {
      await ref.read(liveSyncProvider).syncProject(project.id, force: true);
    } else {
      final varsCtrl = ref.read(variablesControllerProvider.notifier);
      final createdVarIds = <String, String>{};
      for (final spec in template.variables) {
        final v = await varsCtrl.createVariable(
          projectId: project.id,
          label: spec.label,
          identifier: spec.identifier,
          dataType: spec.dataType,
          accessMode: spec.accessMode,
          unit: spec.unit,
          defaultValue: spec.initialValue,
        );
        createdVarIds[spec.identifier] = v.id;
      }

      final widgets = <DashboardWidgetModel>[
        for (var i = 0; i < template.widgets.length; i++)
          DashboardWidgetModel(
            id: IdGenerator.shortId('wdg', length: 5),
            type: template.widgets[i].type,
            label: template.widgets[i].label,
            variableId: createdVarIds[template.widgets[i].variableKey] ?? '',
            variableKey: template.widgets[i].variableKey,
            layout: WidgetLayout(
              x: 0,
              y: i,
              w: template.widgets[i].w,
              h: template.widgets[i].h,
            ),
            config: template.widgets[i].config,
          ),
      ];

      await ref
          .read(dashboardControllerProvider.notifier)
          .saveDashboard(project.id, widgets);
    }

    if (!context.mounted) return;
    if (closeSheet) {
      Navigator.of(context, rootNavigator: true).pop();
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Project created from "${template.name}"'),
        ),
      );
    context.push('/projects/${project.id}');
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(extractApiError(e, fallback: 'Failed to create project')),
        ),
      );
  }
}

class _TemplatePreviewSheet extends ConsumerWidget {
  const _TemplatePreviewSheet({required this.template});

  final TemplateModel template;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.jl;
    final maxH = MediaQuery.sizeOf(context).height * 0.82;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Miniature Live Preview Box
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: c.background,
                      borderRadius: AppRadii.mdAll,
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppSemanticColors.successTint,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Live Preview',
                              style: JustLynkTypography.labelSm(c.onSurface),
                            ),
                            const Spacer(),
                            Text(
                              '${template.widgets.length} widgets',
                              style: JustLynkTypography.monoSm(
                                c.onSurfaceVariant,
                              ).copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: _PreviewMiniCard(
                                title: template.variables.firstOrNull?.label ??
                                    'Metric',
                                child: Text(
                                  '${template.variables.firstOrNull?.initialValue ?? '0'} ${template.variables.firstOrNull?.unit ?? ''}'
                                      .trim(),
                                  style: JustLynkTypography.monoLg(c.onSurface)
                                      .copyWith(fontSize: 16),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _PreviewMiniCard(
                                title: template.variables.length > 1
                                    ? template.variables[1].label
                                    : 'Status',
                                child: Row(
                                  children: [
                                    Text(
                                      template.variables.length > 1
                                          ? '${template.variables[1].initialValue}${template.variables[1].unit}'
                                          : 'OK',
                                      style: JustLynkTypography.monoLg(
                                        c.onSurface,
                                      ).copyWith(fontSize: 16),
                                    ),
                                    const Spacer(),
                                    Container(
                                      width: 24,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: c.primary,
                                        borderRadius: AppRadii.fullAll,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _PreviewMiniCard(
                                title: 'Trend',
                                child: SizedBox(
                                  height: 22,
                                  width: double.infinity,
                                  child: CustomPaint(
                                    painter: _MiniSparkPainter(color: c.primary),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _PreviewMiniCard(
                                title: 'Control',
                                child: Row(
                                  children: [
                                    Text(
                                      'ON',
                                      style: JustLynkTypography.monoSm(
                                        c.onSurface,
                                      ).copyWith(fontWeight: FontWeight.w600),
                                    ),
                                    const Spacer(),
                                    Container(
                                      width: 30,
                                      height: 16,
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: c.primary,
                                        borderRadius: AppRadii.fullAll,
                                      ),
                                      alignment: Alignment.centerRight,
                                      child: Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: c.onPrimary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Category + Protocols
                  Row(
                    children: [
                      _MetaPill(label: template.category),
                      const Spacer(),
                      for (final proto in template.protocols) ...[
                        _MetaPill(label: proto, mono: true),
                        if (proto != template.protocols.last)
                          const SizedBox(width: 6),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  Text(
                    template.name,
                    style: JustLynkTypography.headlineMd(c.onBackground),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    template.fullDescription,
                    style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Included Widgets Card
                  SurfaceCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Included Widgets',
                              style: JustLynkTypography.titleMd(c.onSurface)
                                  .copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${template.widgets.length}',
                              style: JustLynkTypography.monoSm(
                                c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final w in template.widgets)
                              _MetaPill(label: w.type.displayName),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Pre-Configured Variables Card
                  SurfaceCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Pre-Configured Variables',
                              style: JustLynkTypography.titleMd(c.onSurface)
                                  .copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${template.variables.length}',
                              style: JustLynkTypography.monoSm(
                                c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.compact),
                        for (var i = 0; i < template.variables.length; i++) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    template.variables[i].identifier,
                                    style: JustLynkTypography.monoSm(
                                      c.onSurface,
                                    ).copyWith(fontSize: 12),
                                  ),
                                ),
                                _MetaPill(
                                  label: template.variables[i].dataType.label,
                                ),
                              ],
                            ),
                          ),
                          if (i < template.variables.length - 1)
                            Divider(height: 1, color: c.border),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Sticky CTA
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.compact,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: PrimaryButton(
              label: 'Use This Template',
              onPressed: () => instantiateTemplate(
                context: context,
                ref: ref,
                template: template,
                closeSheet: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewMiniCard extends StatelessWidget {
  const _PreviewMiniCard({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppRadii.baseAll,
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.bodySm(c.onSurfaceVariant)
                .copyWith(fontSize: 11),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    this.mono = false,
  });

  final String label;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: AppRadii.fullAll,
        border: Border.all(color: c.border),
      ),
      child: Text(
        label,
        style: mono
            ? JustLynkTypography.monoSm(c.onSurfaceVariant)
                .copyWith(fontSize: 10)
            : JustLynkTypography.labelSm(c.onSurface).copyWith(fontSize: 11),
      ),
    );
  }
}

class _MiniSparkPainter extends CustomPainter {
  const _MiniSparkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(0, size.height * 0.8)
      ..lineTo(size.width * 0.22, size.height * 0.55)
      ..lineTo(size.width * 0.42, size.height * 0.68)
      ..lineTo(size.width * 0.62, size.height * 0.28)
      ..lineTo(size.width * 0.80, size.height * 0.44)
      ..lineTo(size.width, size.height * 0.16);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MiniSparkPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
