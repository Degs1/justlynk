import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/design_states.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/justlynk_controls.dart';

/// 1×1 Temperature metric widget matching `docs/stitch/project_dashboard`.
class TemperatureWidgetCard extends StatelessWidget {
  const TemperatureWidgetCard({
    super.key,
    required this.title,
    required this.valueText,
    this.unit = '°C',
    this.trendText = '+0.6 °C / 1h',
    this.isStale = false,
    this.staleLabel = 'Stale · 2m ago',
  });

  final String title;
  final String valueText;
  final String unit;
  final String trendText;
  final bool isStale;
  final String staleLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final valueColor =
        isStale ? c.onSurface.withValues(alpha: 0.6) : c.onSurface;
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
                Icons.device_thermostat_rounded,
                size: 18,
                color: c.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  valueText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: JustLynkTypography.monoLg(valueColor),
                ),
              ),
              const SizedBox(width: 4),
              Text(unit, style: JustLynkTypography.labelSm(c.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (isStale)
            StaleFooterBadge(label: staleLabel)
          else
            Row(
              children: [
                const Icon(
                  Icons.trending_up_rounded,
                  size: 15,
                  color: AppSemanticColors.warningTint,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    trendText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: JustLynkTypography.labelSm(c.onSurfaceVariant),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 1×1 Circular arc gauge widget wrapped in `RepaintBoundary` for smooth frames.
class ArcGaugeWidgetCard extends StatelessWidget {
  const ArcGaugeWidgetCard({
    super.key,
    required this.title,
    required this.value,
    this.min = 0,
    this.max = 100,
    this.unit = '%',
    this.warnBelow = 30,
    this.isStale = false,
    this.staleLabel = 'Stale · 2m ago',
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final String unit;
  final double warnBelow;
  final bool isStale;
  final String staleLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final ratio = ((value - min) / (max - min)).clamp(0.0, 1.0);
    final isLow = value < warnBelow;
    final statusText = isLow ? 'Low moisture' : 'Optimal range';
    final statusColor =
        isLow ? AppSemanticColors.warningTint : c.onSurfaceVariant;
    final arcColor = isStale
        ? c.textMuted
        : (isLow ? AppSemanticColors.warningTint : c.primary);
    final textColor =
        isStale ? c.onSurface.withValues(alpha: 0.6) : c.onSurface;

    return SurfaceCard(
      child: Column(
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
                Icons.water_drop_outlined,
                size: 18,
                color: c.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.compact),
          RepaintBoundary(
            child: SizedBox(
              width: 82,
              height: 82,
              child: CustomPaint(
                painter: _ArcGaugePainter(
                  progress: ratio,
                  trackColor: c.surface3,
                  valueColor: arcColor,
                ),
                child: Center(
                  child: Text(
                    '${value.round()}$unit',
                    style: JustLynkTypography.monoSm(textColor).copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.compact),
          if (isStale)
            StaleFooterBadge(label: staleLabel)
          else
            Text(
              statusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: JustLynkTypography.labelSm(statusColor),
            ),
        ],
      ),
    );
  }
}

class _ArcGaugePainter extends CustomPainter {
  const _ArcGaugePainter({
    required this.progress,
    required this.trackColor,
    required this.valueColor,
  });

  final double progress;
  final Color trackColor;
  final Color valueColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - 10) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const startAngle = -math.pi / 2; // 12 o'clock matching Stitch SVG
    const maxSweep = math.pi * 1.5; // 270° arc

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final valuePaint = Paint()
      ..color = valueColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, maxSweep, false, trackPaint);
    if (progress > 0) {
      canvas.drawArc(rect, startAngle, maxSweep * progress, false, valuePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ArcGaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.valueColor != valueColor;
  }
}

/// 1×1 Switch control widget dispatching commands on toggle.
class SwitchWidgetCard extends StatelessWidget {
  const SwitchWidgetCard({
    super.key,
    required this.title,
    required this.variableKey,
    required this.value,
    required this.onChanged,
    this.disabledOffline = false,
  });

  final String title;
  final String variableKey;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool disabledOffline;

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
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                    ),
                    if (disabledOffline) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 13,
                        color: c.textMuted,
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: disabledOffline
                      ? c.textMuted
                      : (value ? AppSemanticColors.successTint : c.textMuted),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  disabledOffline ? 'Paused' : (value ? 'ON' : 'OFF'),
                  style: JustLynkTypography.titleMd(
                    disabledOffline ? c.onSurfaceVariant : c.onSurface,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              IgnorePointer(
                ignoring: disabledOffline,
                child: Opacity(
                  opacity: disabledOffline ? 0.45 : 1,
                  child: JustLynkSwitch(
                    value: disabledOffline ? false : value,
                    semanticLabel: 'Toggle $title',
                    onChanged: disabledOffline ? (_) {} : onChanged,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (disabledOffline)
            const OfflinePausedBadge()
          else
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

/// 1×1 Value + LED indicator widget matching `Grow Light` card in Stitch.
class ValueLedWidgetCard extends StatelessWidget {
  const ValueLedWidgetCard({
    super.key,
    required this.title,
    required this.valueText,
    required this.unit,
    required this.ledLabel,
    this.isActive = true,
  });

  final String title;
  final String valueText;
  final String unit;
  final String ledLabel;
  final bool isActive;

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
              Icon(Icons.bolt_rounded, size: 18, color: c.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  valueText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: JustLynkTypography.monoLg(c.onSurface),
                ),
              ),
              const SizedBox(width: 4),
              Text(unit, style: JustLynkTypography.labelSm(c.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: isActive ? AppSemanticColors.successTint : c.textMuted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Text(
                  isActive ? ledLabel : 'Standby',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: JustLynkTypography.labelSm(c.onSurface),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum ChartRange {
  h1('1H', 'Last 1 hour'),
  h6('6H', 'Last 6 hours'),
  h24('24H', 'Last 24 hours');

  const ChartRange(this.shortLabel, this.longLabel);
  final String shortLabel;
  final String longLabel;
}

/// 2×1 Historical dual-line chart widget powered by `fl_chart`.
class HistoryChartWidgetCard extends StatefulWidget {
  const HistoryChartWidgetCard({
    super.key,
    required this.title,
    required this.currentTempText,
    required this.humidityValue,
    required this.liveTempSeries,
  });

  final String title;
  final String currentTempText;
  final int humidityValue;
  final List<double> liveTempSeries;

  @override
  State<HistoryChartWidgetCard> createState() => _HistoryChartWidgetCardState();
}

class _HistoryChartWidgetCardState extends State<HistoryChartWidgetCard> {
  ChartRange _range = ChartRange.h1;

  List<double> _tempPoints() {
    return switch (_range) {
      ChartRange.h1 => widget.liveTempSeries,
      ChartRange.h6 => const [25.4, 25.8, 26.1, 26.8, 27.1, 27.3, 27.4],
      ChartRange.h24 => const [24.6, 25.1, 26.3, 27.0, 26.6, 26.9, 27.4],
    };
  }

  List<double> _humidityPoints() {
    return switch (_range) {
      ChartRange.h1 => const [26.0, 26.2, 26.1, 26.4, 26.6, 26.5, 26.8],
      ChartRange.h6 => const [26.8, 26.6, 26.4, 26.2, 26.5, 26.7, 26.8],
      ChartRange.h24 => const [27.1, 26.8, 26.4, 26.0, 26.3, 26.6, 26.8],
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final rawTempPts = _tempPoints();
    final tempPts = rawTempPts.isEmpty
        ? const [26.0, 26.0]
        : (rawTempPts.length == 1 ? [rawTempPts.first, rawTempPts.first] : rawTempPts);
    final humPts = _humidityPoints();
    final allY = <double>[...tempPts, ...humPts];
    final minVal = allY.reduce((a, b) => a < b ? a : b);
    final maxVal = allY.reduce((a, b) => a > b ? a : b);
    final span = (maxVal - minVal) < 0.8 ? 1.6 : (maxVal - minVal);
    final chartMinY = minVal - (span * 0.2);
    final chartMaxY = maxVal + (span * 0.2);
    final chartInterval = ((chartMaxY - chartMinY) / 3).clamp(0.5, 100.0);

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: JustLynkTypography.titleMd(c.onSurface).copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${widget.currentTempText} °C · ${widget.humidityValue}% RH',
                      style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final r in ChartRange.values) ...[
                    InkWell(
                      borderRadius: AppRadii.fullAll,
                      onTap: () => setState(() => _range = r),
                      child: AnimatedContainer(
                        duration: AppMotion.stateChange,
                        curve: AppMotion.stateChangeCurve,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _range == r ? c.primary : c.surface2,
                          borderRadius: AppRadii.fullAll,
                          border:
                              _range == r ? null : Border.all(color: c.border),
                        ),
                        child: Text(
                          r.shortLabel,
                          style: JustLynkTypography.labelSm(
                            _range == r ? c.onPrimary : c.onSurfaceVariant,
                          ).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    if (r != ChartRange.h24) const SizedBox(width: 4),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          RepaintBoundary(
            child: SizedBox(
              height: 86,
              child: LineChart(
                duration: AppMotion.stateChange,
                LineChartData(
                  minY: chartMinY,
                  maxY: chartMaxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: chartInterval,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: c.border,
                      strokeWidth: 1,
                      dashArray: [3, 3],
                    ),
                  ),
                  titlesData: const FlTitlesData(show: false),
                  borderData: FlBorderData(show: false),
                  lineTouchData: const LineTouchData(enabled: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < humPts.length; i++)
                          FlSpot(i.toDouble(), humPts[i]),
                      ],
                      isCurved: false,
                      color: c.textMuted,
                      barWidth: 2,
                      dotData: const FlDotData(show: false),
                    ),
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < tempPts.length; i++)
                          FlSpot(i.toDouble(), tempPts[i]),
                      ],
                      isCurved: false,
                      color: c.primary,
                      barWidth: 2.3,
                      dotData: const FlDotData(show: false),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.compact),
          Row(
            children: [
              _LegendDot(color: c.primary, label: 'Temp'),
              const SizedBox(width: AppSpacing.md),
              _LegendDot(color: c.textMuted, label: 'Humidity'),
              const Spacer(),
              Text(
                _range.longLabel,
                style: JustLynkTypography.monoSm(c.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 2, color: color),
        const SizedBox(width: 6),
        Text(label, style: JustLynkTypography.labelSm(c.onSurfaceVariant)),
      ],
    );
  }
}

/// 2×1 Monochrome slider control widget dispatching command on release.
class SliderWidgetCard extends StatefulWidget {
  const SliderWidgetCard({
    super.key,
    required this.title,
    required this.variableKey,
    required this.value,
    this.min = 0,
    this.max = 100,
    this.unit = '%',
    required this.onChangeEnd,
    this.disabledOffline = false,
  });

  final String title;
  final String variableKey;
  final double value;
  final double min;
  final double max;
  final String unit;
  final ValueChanged<int> onChangeEnd;
  final bool disabledOffline;

  @override
  State<SliderWidgetCard> createState() => _SliderWidgetCardState();
}

class _SliderWidgetCardState extends State<SliderWidgetCard> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final current = (_dragValue ?? widget.value).clamp(widget.min, widget.max);
    final disabled = widget.disabledOffline;

    return SurfaceCard(
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.air_rounded, size: 20, color: c.onSurfaceVariant),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: JustLynkTypography.titleMd(
                          disabled ? c.onSurfaceVariant : c.onSurface,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (disabled) ...[
                      const SizedBox(width: 6),
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 14,
                        color: c.textMuted,
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                '${current.round()}${widget.unit}',
                style: JustLynkTypography.monoLg(
                  disabled ? c.onSurfaceVariant : c.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.compact),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 8,
              activeTrackColor: disabled ? c.textMuted : c.primary,
              inactiveTrackColor: c.surface3,
              thumbColor: disabled ? c.textMuted : c.primary,
              overlayColor: c.primary.withValues(alpha: 0.14),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
              trackShape: const RoundedRectSliderTrackShape(),
            ),
            child: Slider(
              value: current,
              min: widget.min,
              max: widget.max,
              onChanged: disabled
                  ? null
                  : (v) => setState(() => _dragValue = v),
              onChangeEnd: disabled
                  ? null
                  : (v) {
                      setState(() => _dragValue = null);
                      widget.onChangeEnd(v.round());
                    },
            ),
          ),
          if (disabled)
            const Align(
              alignment: Alignment.centerLeft,
              child: OfflinePausedBadge(),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${widget.min.round()}${widget.unit}',
                  style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                ),
                Text(
                  widget.variableKey,
                  style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                ),
                Text(
                  '${widget.max.round()}${widget.unit}',
                  style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
