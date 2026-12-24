import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/justlynk_controls.dart';

/// 1×1 momentary command trigger button widget.
class ButtonWidgetCard extends StatelessWidget {
  const ButtonWidgetCard({
    super.key,
    required this.title,
    required this.variableKey,
    required this.onTrigger,
    this.buttonLabel = 'Trigger',
  });

  final String title;
  final String variableKey;
  final String buttonLabel;
  final VoidCallback onTrigger;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.bodySm(c.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Material(
              color: c.primary,
              borderRadius: AppRadii.fullAll,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTrigger,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: 10,
                  ),
                  child: Text(
                    buttonLabel,
                    style: JustLynkTypography.labelMd(c.onPrimary)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            variableKey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.monoSm(c.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// 1×1 LED status indicator widget (`HIGH` / `LOW`).
class LedWidgetCard extends StatelessWidget {
  const LedWidgetCard({
    super.key,
    required this.title,
    required this.variableKey,
    required this.isHigh,
  });

  final String title;
  final String variableKey;
  final bool isHigh;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final dotColor = isHigh ? AppSemanticColors.successTint : c.textMuted;

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.bodySm(c.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                  boxShadow: isHigh
                      ? [
                          BoxShadow(
                            color: dotColor.withValues(alpha: 0.45),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: AppSpacing.compact),
              Text(
                isHigh ? 'HIGH' : 'LOW',
                style: JustLynkTypography.monoLg(c.onSurface),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            variableKey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.monoSm(c.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// 1×1 Dynamic text label block widget.
class LabelWidgetCard extends StatelessWidget {
  const LabelWidgetCard({
    super.key,
    required this.title,
    required this.variableKey,
    required this.text,
  });

  final String title;
  final String variableKey;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
              ),
              Icon(
                Icons.text_fields_rounded,
                size: 16,
                color: c.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            text.isEmpty ? 'Ready' : text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.titleMd(c.onBackground)
                .copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            variableKey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.monoSm(c.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// 2×2 Interactive directional joystick touch pad.
class JoystickWidgetCard extends StatefulWidget {
  const JoystickWidgetCard({
    super.key,
    required this.title,
    required this.variableKey,
    required this.onVectorEnd,
  });

  final String title;
  final String variableKey;
  final void Function(double x, double y) onVectorEnd;

  @override
  State<JoystickWidgetCard> createState() => _JoystickWidgetCardState();
}

class _JoystickWidgetCardState extends State<JoystickWidgetCard> {
  Offset _knob = Offset.zero; // normalized -1..1
  static const double _padSize = 148;
  static const double _maxRadius = 50;

  void _updatePosition(Offset localPosition) {
    const center = Offset(_padSize / 2, _padSize / 2);
    final delta = localPosition - center;
    final distance = delta.distance;
    final clamped = distance > _maxRadius
        ? Offset(
            delta.dx / distance * _maxRadius,
            delta.dy / distance * _maxRadius,
          )
        : delta;
    setState(() {
      _knob = Offset(
        (clamped.dx / _maxRadius).clamp(-1.0, 1.0),
        (-clamped.dy / _maxRadius).clamp(-1.0, 1.0),
      );
    });
  }

  void _resetAndEmit() {
    final x = double.parse(_knob.dx.toStringAsFixed(2));
    final y = double.parse(_knob.dy.toStringAsFixed(2));
    setState(() => _knob = Offset.zero);
    widget.onVectorEnd(x, y);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return SurfaceCard(
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.gamepad_outlined,
                size: 18,
                color: c.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Text(
                  widget.title,
                  style: JustLynkTypography.titleMd(c.onSurface)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                'X ${_knob.dx.toStringAsFixed(1)} · Y ${_knob.dy.toStringAsFixed(1)}',
                style: JustLynkTypography.monoSm(c.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: GestureDetector(
              onPanStart: (d) => _updatePosition(d.localPosition),
              onPanUpdate: (d) => _updatePosition(d.localPosition),
              onPanEnd: (_) => _resetAndEmit(),
              child: RepaintBoundary(
                child: SizedBox(
                  width: _padSize,
                  height: _padSize,
                  child: CustomPaint(
                    painter: _JoystickPainter(
                      knob: _knob,
                      maxRadius: _maxRadius,
                      trackColor: c.surface2,
                      borderColor: c.border,
                      accentColor: c.primary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.compact),
          Text(
            widget.variableKey,
            style: JustLynkTypography.monoSm(c.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _JoystickPainter extends CustomPainter {
  const _JoystickPainter({
    required this.knob,
    required this.maxRadius,
    required this.trackColor,
    required this.borderColor,
    required this.accentColor,
  });

  final Offset knob;
  final double maxRadius;
  final Color trackColor;
  final Color borderColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outerRadius = math.min(size.width, size.height) / 2 - 2;

    canvas.drawCircle(center, outerRadius, Paint()..color = trackColor);
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    final guidePaint = Paint()
      ..color = borderColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(center.dx - outerRadius + 14, center.dy),
      Offset(center.dx + outerRadius - 14, center.dy),
      guidePaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - outerRadius + 14),
      Offset(center.dx, center.dy + outerRadius - 14),
      guidePaint,
    );

    final knobCenter = Offset(
      center.dx + knob.dx * maxRadius,
      center.dy - knob.dy * maxRadius,
    );
    canvas.drawCircle(knobCenter, 22, Paint()..color = accentColor);
  }

  @override
  bool shouldRepaint(covariant _JoystickPainter oldDelegate) {
    return oldDelegate.knob != knob || oldDelegate.accentColor != accentColor;
  }
}

/// 2×1 Camera snapshot image widget with clean offline/placeholder fallback.
class ImageWidgetCard extends StatelessWidget {
  const ImageWidgetCard({
    super.key,
    required this.title,
    required this.variableKey,
    this.imageUrl,
  });

  final String title;
  final String variableKey;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final hasUrl = imageUrl != null && imageUrl!.startsWith('http');

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.photo_camera_outlined,
                size: 18,
                color: c.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Text(
                  title,
                  style: JustLynkTypography.titleMd(c.onSurface)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                variableKey,
                style: JustLynkTypography.monoSm(c.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppRadii.baseAll,
            child: Container(
              height: 112,
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: AppRadii.baseAll,
                border: Border.all(color: c.border),
              ),
              alignment: Alignment.center,
              child: hasUrl
                  ? Image.network(
                      imageUrl!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: 112,
                      errorBuilder: (_, _, _) => _ImageFallback(color: c.textMuted),
                    )
                  : _ImageFallback(color: c.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.photo_camera_outlined, size: 28, color: color),
        const SizedBox(height: 6),
        Text(
          'Waiting for snapshot stream',
          style: JustLynkTypography.bodySm(color),
        ),
      ],
    );
  }
}

/// 2×1 Monochrome GPS coordinate map widget.
class MapWidgetCard extends StatelessWidget {
  const MapWidgetCard({
    super.key,
    required this.title,
    required this.variableKey,
    this.coordinates = '-6.2088, 106.8456',
  });

  final String title;
  final String variableKey;
  final String coordinates;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 18,
                color: c.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Text(
                  title,
                  style: JustLynkTypography.titleMd(c.onSurface)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              InkWell(
                borderRadius: AppRadii.smAll,
                onTap: () => copyWithFeedback(
                  context,
                  coordinates,
                  label: 'Coordinates copied',
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.copy_rounded,
                    size: 14,
                    color: c.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppRadii.baseAll,
            child: SizedBox(
              height: 108,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _MiniMapGridPainter(
                          bgColor: c.surface2,
                          gridColor: c.border,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: c.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.background, width: 3),
                      ),
                      child: Icon(
                        Icons.location_on_rounded,
                        size: 18,
                        color: c.onPrimary,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.background.withValues(alpha: 0.85),
                        borderRadius: AppRadii.smAll,
                        border: Border.all(color: c.border),
                      ),
                      child: Text(
                        coordinates,
                        style: JustLynkTypography.monoSm(c.onSurface)
                            .copyWith(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMapGridPainter extends CustomPainter {
  const _MiniMapGridPainter({
    required this.bgColor,
    required this.gridColor,
  });

  final Color bgColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bgColor);
    final paint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    const step = 22.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // Stylized road lines for crisp visual context
    final road = Paint()
      ..color = gridColor.withValues(alpha: 0.9)
      ..strokeWidth = 3;
    canvas.drawLine(
      Offset(0, size.height * 0.7),
      Offset(size.width, size.height * 0.35),
      road,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniMapGridPainter oldDelegate) => false;
}
