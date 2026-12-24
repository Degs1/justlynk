import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../domain/dashboard_models.dart';

/// Opens the 12-widget catalog bottom sheet matching
/// `docs/stitch/widget_library/screen.png`.
Future<WidgetType?> showWidgetLibrarySheet(BuildContext context) {
  return showJustLynkSheet<WidgetType>(
    context: context,
    builder: (_) => const WidgetLibrarySheet(),
  );
}

class WidgetLibrarySheet extends StatefulWidget {
  const WidgetLibrarySheet({super.key});

  @override
  State<WidgetLibrarySheet> createState() => _WidgetLibrarySheetState();
}

class _WidgetLibrarySheetState extends State<WidgetLibrarySheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _group = 'All';

  static const List<String> _groups = [
    'All',
    'Display',
    'Control',
    'Media & Location',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<WidgetType> _filtered() {
    final q = _query.trim().toLowerCase();
    return WidgetType.values.where((t) {
      final matchesGroup = _group == 'All' || t.libraryGroup == _group;
      final matchesQuery = q.isEmpty ||
          t.displayName.toLowerCase().contains(q) ||
          t.shortDescription.toLowerCase().contains(q);
      return matchesGroup && matchesQuery;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final items = _filtered();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    'Widget Library',
                    style: JustLynkTypography.headlineMd(c.onBackground),
                  ),
                  const Spacer(),
                  AppIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              JustLynkSearchField(
                controller: _searchController,
                hintText: 'Search widgets...',
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: AppSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final g in _groups) ...[
                      InkWell(
                        borderRadius: AppRadii.fullAll,
                        onTap: () => setState(() => _group = g),
                        child: AnimatedContainer(
                          duration: AppMotion.stateChange,
                          curve: AppMotion.stateChangeCurve,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.compact,
                          ),
                          decoration: BoxDecoration(
                            color: _group == g ? c.primary : c.surface,
                            borderRadius: AppRadii.fullAll,
                            border:
                                _group == g ? null : Border.all(color: c.border),
                          ),
                          child: Text(
                            g,
                            style: JustLynkTypography.labelSm(
                              _group == g ? c.onPrimary : c.onSurfaceVariant,
                            ).copyWith(
                              fontWeight: _group == g
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      if (g != _groups.last)
                        const SizedBox(width: AppSpacing.compact),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
        Flexible(
          child: GridView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.micro,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              childAspectRatio: 1.05,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final type = items[index];
              return _WidgetCatalogTile(
                type: type,
                onTap: () => Navigator.of(context).pop(type),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WidgetCatalogTile extends StatelessWidget {
  const _WidgetCatalogTile({
    required this.type,
    required this.onTap,
  });

  final WidgetType type;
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
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: AppRadii.smAll,
                    border: Border.all(color: c.border),
                  ),
                  alignment: Alignment.center,
                  child: _MiniWidgetPreview(type: type),
                ),
              ),
              const SizedBox(height: AppSpacing.compact),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      type.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: JustLynkTypography.labelMd(c.onSurface)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: AppRadii.fullAll,
                      border: Border.all(color: c.border),
                    ),
                    child: Text(
                      type.sizeLabel,
                      style: JustLynkTypography.monoSm(c.onSurfaceVariant)
                          .copyWith(fontSize: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                type.shortDescription,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: JustLynkTypography.bodySm(c.onSurfaceVariant)
                    .copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniWidgetPreview extends StatelessWidget {
  const _MiniWidgetPreview({required this.type});

  final WidgetType type;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return switch (type) {
      WidgetType.value => Text(
          '1,024',
          style: JustLynkTypography.monoLg(c.onSurface).copyWith(fontSize: 20),
        ),
      WidgetType.gauge => SizedBox(
          width: 38,
          height: 38,
          child: CircularProgressIndicator(
            value: 0.68,
            strokeWidth: 4,
            backgroundColor: c.surface3,
            color: c.primary,
          ),
        ),
      WidgetType.chart => SizedBox(
          width: 84,
          height: 28,
          child: CustomPaint(
            painter: _MiniLinePainter(color: c.primary),
          ),
        ),
      WidgetType.led => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: AppSemanticColors.successTint,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text('HIGH', style: JustLynkTypography.monoSm(c.onSurface)),
          ],
        ),
      WidgetType.label => Text(
          'Zone A · Ready',
          style: JustLynkTypography.labelSm(c.onSurface),
        ),
      WidgetType.temperature => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.device_thermostat_rounded,
              size: 16,
              color: c.onSurface,
            ),
            const SizedBox(width: 4),
            Text('27.4 °C', style: JustLynkTypography.monoSm(c.onSurface)),
          ],
        ),
      WidgetType.switchControl => Container(
          width: 40,
          height: 22,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: c.primary,
            borderRadius: AppRadii.fullAll,
          ),
          alignment: Alignment.centerRight,
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: c.onPrimary,
              shape: BoxShape.circle,
            ),
          ),
        ),
      WidgetType.slider => SizedBox(
          width: 88,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 4,
                decoration: BoxDecoration(
                  color: c.surface3,
                  borderRadius: AppRadii.fullAll,
                ),
              ),
              Container(
                width: 58,
                height: 4,
                decoration: BoxDecoration(
                  color: c.primary,
                  borderRadius: AppRadii.fullAll,
                ),
              ),
              Positioned(
                left: 52,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: c.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        ),
      WidgetType.button => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: c.primary,
            borderRadius: AppRadii.fullAll,
          ),
          child: Text(
            'Trigger',
            style: JustLynkTypography.labelSm(c.onPrimary)
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      WidgetType.joystick => Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.surface3,
            border: Border.all(color: c.border),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
          ),
        ),
      WidgetType.image => Icon(
          Icons.photo_camera_outlined,
          size: 24,
          color: c.onSurfaceVariant,
        ),
      WidgetType.map => Icon(
          Icons.location_on_outlined,
          size: 24,
          color: c.onSurface,
        ),
    };
  }
}

class _MiniLinePainter extends CustomPainter {
  const _MiniLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = [0.85, 0.55, 0.65, 0.30, 0.45, 0.15];
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = (i / (pts.length - 1)) * size.width;
      final y = pts[i] * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniLinePainter oldDelegate) => false;
}
