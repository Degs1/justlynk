import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../../../core/widgets/justlynk_logo.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../notifications/notifications_sheet.dart';
import '../domain/template_models.dart';
import 'template_preview_sheet.dart';
import 'templates_controller.dart';

/// Global Templates tab matching `docs/stitch/templates/screen.png`.
class TemplatesScreen extends ConsumerStatefulWidget {
  const TemplatesScreen({super.key});

  @override
  ConsumerState<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends ConsumerState<TemplatesScreen> {
  static const List<String> _categories = [
    'All',
    'Smart Home',
    'Agriculture',
    'Energy',
    'Robotics',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedCategory = 'All';
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final topInset = MediaQuery.paddingOf(context).top;
    final templates = ref.watch(templatesProvider);
    final auth = ref.watch(authControllerProvider);

    final filtered = templates.where((t) {
      if (_selectedCategory != 'All' && t.category != _selectedCategory) {
        return false;
      }
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return t.name.toLowerCase().contains(q) ||
          t.shortDescription.toLowerCase().contains(q) ||
          t.category.toLowerCase().contains(q) ||
          t.hardwareBadge.toLowerCase().contains(q) ||
          t.variables.any((v) => v.identifier.toLowerCase().contains(q));
    }).toList();

    final featured = filtered.where((t) => t.featured).firstOrNull;
    final others = filtered.where((t) => t.id != featured?.id).toList();

    return ColoredBox(
      color: c.background,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          topInset + AppSpacing.md,
          AppSpacing.md,
          124,
        ),
        children: [
          // Top Brand Bar
          Row(
            children: [
              const JustLynkLogo(size: 32),
              const SizedBox(width: AppSpacing.compact),
              Text(
                'JustLynk',
                style: JustLynkTypography.titleMd(c.onBackground)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              const NotificationBellButton(),
              const SizedBox(width: AppSpacing.compact),
              UserAvatar(
                size: 40,
                initials: auth.user?.initials ?? 'AK',
                avatarUrl: auth.user?.avatarUrl,
                tooltip: 'Account',
                onTap: () => context.go('/settings'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          Text(
            'Templates',
            style: JustLynkTypography.headlineLg(c.onBackground),
          ),
          const SizedBox(height: 2),
          Text(
            'Start faster with pre-configured dashboards',
            style: JustLynkTypography.bodySm(c.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),

          JustLynkSearchField(
            controller: _searchCtrl,
            hintText: 'Search templates, sensors, ESP32...',
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Category chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final cat in _categories) ...[
                  InkWell(
                    borderRadius: AppRadii.fullAll,
                    onTap: () => setState(() => _selectedCategory = cat),
                    child: AnimatedContainer(
                      duration: AppMotion.press,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _selectedCategory == cat ? c.primary : c.surface,
                        borderRadius: AppRadii.fullAll,
                        border: _selectedCategory == cat
                            ? null
                            : Border.all(color: c.border),
                      ),
                      child: Text(
                        cat,
                        style: JustLynkTypography.labelSm(
                          _selectedCategory == cat
                              ? c.onPrimary
                              : c.onSurfaceVariant,
                        ).copyWith(
                          fontWeight: _selectedCategory == cat
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  if (cat != _categories.last) const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          if (filtered.isEmpty)
            SurfaceCard(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                children: [
                  Icon(
                    Icons.grid_view_outlined,
                    size: 32,
                    color: c.onSurfaceVariant,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'No templates match your search',
                    style: JustLynkTypography.titleMd(c.onSurface),
                  ),
                  const SizedBox(height: AppSpacing.micro),
                  Text(
                    'Try another category or clear your search filter.',
                    style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                  ),
                ],
              ),
            )
          else ...[
            if (featured != null) ...[
              _FeaturedTemplateCard(
                template: featured,
                onTap: () => showTemplatePreviewSheet(context, featured),
                onUse: () => instantiateTemplate(
                  context: context,
                  ref: ref,
                  template: featured,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            for (final tpl in others) ...[
              _TemplateListCard(
                template: tpl,
                onTap: () => showTemplatePreviewSheet(context, tpl),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        ],
      ),
    );
  }
}

class _FeaturedTemplateCard extends StatelessWidget {
  const _FeaturedTemplateCard({
    required this.template,
    required this.onTap,
    required this.onUse,
  });

  final TemplateModel template;
  final VoidCallback onTap;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: AppRadii.fullAll,
                      border: Border.all(color: c.border),
                    ),
                    child: Text(
                      'Featured',
                      style: JustLynkTypography.labelSm(c.onSurface)
                          .copyWith(fontSize: 11),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    template.metaSummary,
                    style: JustLynkTypography.monoSm(c.onSurfaceVariant)
                        .copyWith(fontSize: 10.5),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Miniature 3-tile preview
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.background,
                  borderRadius: AppRadii.baseAll,
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: AppRadii.smAll,
                              border: Border.all(color: c.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Temp',
                                  style: JustLynkTypography.bodySm(
                                    c.onSurfaceVariant,
                                  ).copyWith(fontSize: 11),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '27.4 °C',
                                  style: JustLynkTypography.monoLg(c.onSurface)
                                      .copyWith(fontSize: 16),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: AppRadii.smAll,
                              border: Border.all(color: c.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Soil',
                                        style: JustLynkTypography.bodySm(
                                          c.onSurfaceVariant,
                                        ).copyWith(fontSize: 11),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '64%',
                                        style: JustLynkTypography.monoLg(
                                          c.onSurface,
                                        ).copyWith(fontSize: 16),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CustomPaint(
                                    painter: _MiniRingPainter(
                                      color: c.primary,
                                      trackColor: c.border,
                                      progress: 0.64,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: AppRadii.smAll,
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Climate Trend',
                            style: JustLynkTypography.bodySm(c.onSurfaceVariant)
                                .copyWith(fontSize: 11),
                          ),
                          const Spacer(),
                          SizedBox(
                            width: 96,
                            height: 18,
                            child: CustomPaint(
                              painter: _FeaturedSparkPainter(color: c.primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          template.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: JustLynkTypography.titleMd(c.onSurface)
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          template.shortDescription,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  PrimaryButton(
                    label: 'Use Template',
                    fullWidth: false,
                    onPressed: onUse,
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

class _TemplateListCard extends StatelessWidget {
  const _TemplateListCard({
    required this.template,
    required this.onTap,
  });

  final TemplateModel template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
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
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: AppRadii.baseAll,
                  border: Border.all(color: c.border),
                ),
                alignment: Alignment.center,
                child: Icon(
                  template.iconKind.iconData,
                  size: 20,
                  color: c.onSurface,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            template.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: JustLynkTypography.titleMd(c.onSurface)
                                .copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface2,
                            borderRadius: AppRadii.fullAll,
                            border: Border.all(color: c.border),
                          ),
                          child: Text(
                            template.protocolSummary,
                            style: JustLynkTypography.monoSm(
                              c.onSurfaceVariant,
                            ).copyWith(fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      template.shortDescription,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: JustLynkTypography.bodySm(c.onSurfaceVariant)
                          .copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniRingPainter extends CustomPainter {
  const _MiniRingPainter({
    required this.color,
    required this.trackColor,
    required this.progress,
  });

  final Color color;
  final Color trackColor;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final active = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect.deflate(2), track);
    canvas.drawArc(
      rect.deflate(2),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      active,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniRingPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.progress != progress;
  }
}

class _FeaturedSparkPainter extends CustomPainter {
  const _FeaturedSparkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(0, size.height * 0.85)
      ..lineTo(size.width * 0.2, size.height * 0.55)
      ..lineTo(size.width * 0.4, size.height * 0.7)
      ..lineTo(size.width * 0.62, size.height * 0.28)
      ..lineTo(size.width * 0.8, size.height * 0.45)
      ..lineTo(size.width, size.height * 0.12);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _FeaturedSparkPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
