import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/glass_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../devices/domain/device_models.dart';
import '../../devices/presentation/devices_controller.dart';
import '../../logs/domain/event_log_models.dart';
import '../../logs/presentation/event_logs_controller.dart';
import '../../projects/domain/project_models.dart';

/// Live activity payload returned by `GET /api/v1/projects/{pid}/activity?range=...`.
class ActivityApiData {
  const ActivityApiData({
    required this.telemetryCount,
    required this.commandCount,
    required this.activeDevices,
    required this.totalDevices,
    required this.protocolSplit,
    required this.seriesCounts,
    required this.recentEvents,
  });

  final int telemetryCount;
  final int commandCount;
  final int activeDevices;
  final int totalDevices;
  final Map<String, int> protocolSplit;
  final List<int> seriesCounts;
  final List<EventLogModel> recentEvents;
}

final projectActivityProvider =
    FutureProvider.family<ActivityApiData?, (String, String)>((ref, args) async {
  final isLive = ref.watch(isLiveBackendSessionProvider);
  if (!isLive) return null;

  final (projectId, rangeKey) = args;
  try {
    final res = await ref.read(dioClientProvider).get<Map<String, dynamic>>(
      '/projects/$projectId/activity',
      queryParameters: {'range': rangeKey},
    );
    final data = res.data;
    if (data == null) return null;

    final rawSplit = (data['protocol_split'] as Map<String, dynamic>?) ?? const {};
    final split = <String, int>{
      for (final e in rawSplit.entries) e.key: (e.value as num?)?.toInt() ?? 0,
    };

    final rawSeries = (data['series'] as List<dynamic>?) ?? const [];
    final seriesCounts = rawSeries
        .whereType<Map<String, dynamic>>()
        .map((e) => (e['count'] as num?)?.toInt() ?? 0)
        .toList();

    final rawRecent = (data['recent_events'] as List<dynamic>?) ?? const [];
    final recentEvents = rawRecent
        .whereType<Map<String, dynamic>>()
        .map(eventLogFromJson)
        .toList();

    return ActivityApiData(
      telemetryCount: (data['telemetry_count'] as num?)?.toInt() ?? 0,
      commandCount: (data['command_count'] as num?)?.toInt() ?? 0,
      activeDevices: (data['active_devices'] as num?)?.toInt() ?? 0,
      totalDevices: (data['total_devices'] as num?)?.toInt() ?? 0,
      protocolSplit: split,
      seriesCounts: seriesCounts,
      recentEvents: recentEvents,
    );
  } catch (_) {
    return null;
  }
});

enum _ActivityRange {
  h24('24H', '24h ago', '940 msg/h', 14200, 86),
  d7('7D', '7d ago', '1.4k msg/h', 96400, 512),
  d30('30D', '30d ago', '2.1k msg/h', 412800, 2140);

  const _ActivityRange(
    this.label,
    this.startLabel,
    this.peakLabel,
    this.baseTelemetry,
    this.baseCommands,
  );

  final String label;
  final String startLabel;
  final String peakLabel;
  final int baseTelemetry;
  final int baseCommands;
}

/// Project Activity analytics view matching `docs/stitch/project_activity/screen.png`.
class ProjectActivityView extends ConsumerStatefulWidget {
  const ProjectActivityView({
    super.key,
    required this.project,
    required this.onViewEventLogs,
  });

  final ProjectModel project;
  final VoidCallback onViewEventLogs;

  @override
  ConsumerState<ProjectActivityView> createState() =>
      _ProjectActivityViewState();
}

class _ProjectActivityViewState extends ConsumerState<ProjectActivityView> {
  _ActivityRange _range = _ActivityRange.h24;

  static const Map<_ActivityRange, List<double>> _trafficBars = {
    _ActivityRange.h24: [
      0.42,
      0.66,
      0.55,
      0.80,
      0.92,
      0.70,
      0.58,
      0.84,
      0.98,
      0.76,
      0.64,
      0.86,
    ],
    _ActivityRange.d7: [
      0.52,
      0.60,
      0.74,
      0.68,
      0.85,
      0.90,
      0.72,
      0.66,
      0.78,
      0.94,
      0.88,
      0.80,
    ],
    _ActivityRange.d30: [
      0.38,
      0.48,
      0.62,
      0.58,
      0.71,
      0.80,
      0.76,
      0.88,
      0.91,
      0.82,
      0.95,
      0.89,
    ],
  };

  String _formatCompactCount(int value) {
    if (value >= 100000) {
      return '${(value / 1000).round()}k';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }
    return '$value';
  }

  Color _dotColorForType(JustLynkColors c, EventLogType type) {
    return switch (type) {
      EventLogType.connected ||
      EventLogType.telemetry =>
        AppSemanticColors.successTint,
      EventLogType.command => c.onSurface,
      EventLogType.automation => AppSemanticColors.warningTint,
      EventLogType.disconnected ||
      EventLogType.authFailure ||
      EventLogType.error =>
        AppSemanticColors.errorTint,
    };
  }

  List<(String, int)> _protocolSplit() {
    final allowed = widget.project.settings.allowedProtocols;
    if (allowed.isEmpty) {
      return const [('MQTT', 100)];
    }
    if (allowed.contains('mqtt') && allowed.contains('http')) {
      return const [('MQTT', 82), ('HTTP', 18)];
    }
    if (allowed.contains('mqtt') && allowed.contains('ws')) {
      return const [('MQTT', 76), ('WS', 24)];
    }
    if (allowed.contains('http') && allowed.contains('ws')) {
      return const [('HTTP', 62), ('WS', 38)];
    }
    final first = allowed.first.toUpperCase();
    return [(first, 100)];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final pad = MediaQuery.viewPaddingOf(context);
    final isLive = ref.watch(isLiveBackendSessionProvider);
    final liveActivityAsync = ref.watch(
      projectActivityProvider((widget.project.id, _range.label.toLowerCase())),
    );
    final liveData = isLive ? liveActivityAsync.asData?.value : null;

    final devices = ref
        .watch(devicesControllerProvider)
        .where((d) => d.projectId == widget.project.id)
        .toList();
    final onlineCount = liveData?.activeDevices ??
        (devices.isEmpty
            ? widget.project.onlineDeviceCount
            : devices.where((d) => d.status == DeviceStatus.online).length);
    final totalDevices = liveData?.totalDevices ??
        (devices.isEmpty ? widget.project.deviceCount : devices.length);

    final logsState = ref.watch(eventLogsControllerProvider);
    final projectLogs = logsState.forProject(widget.project.id);
    final extraTelemetry = projectLogs
        .where(
          (l) =>
              l.type == EventLogType.telemetry && l.relativeLabel == 'Just now',
        )
        .length;
    final extraCommands = projectLogs
        .where(
          (l) =>
              l.type == EventLogType.command && l.relativeLabel == 'Just now',
        )
        .length;

    final telemetryCount =
        liveData?.telemetryCount ?? (_range.baseTelemetry + extraTelemetry);
    final commandCount =
        liveData?.commandCount ?? (_range.baseCommands + extraCommands);

    final List<double> bars;
    final String peakText;
    if (liveData != null && liveData.seriesCounts.isNotEmpty) {
      final maxVal = liveData.seriesCounts.reduce((a, b) => a > b ? a : b);
      bars = liveData.seriesCounts
          .map((v) => maxVal == 0 ? 0.08 : (v / maxVal).clamp(0.08, 1.0))
          .toList();
      peakText = '$maxVal msg/bin';
    } else {
      bars = _trafficBars[_range]!;
      peakText = _range.peakLabel;
    }

    final List<(String, int)> splits;
    if (liveData != null && liveData.protocolSplit.isNotEmpty) {
      final total =
          liveData.protocolSplit.values.fold<int>(0, (acc, v) => acc + v);
      splits = total == 0
          ? const [('MQTT', 0)]
          : liveData.protocolSplit.entries
              .map((e) => (e.key.toUpperCase(), ((e.value * 100) / total).round()))
              .toList();
    } else {
      splits = _protocolSplit();
    }

    final recentLogs = liveData != null
        ? liveData.recentEvents
        : projectLogs.take(4).toList();

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        (pad.bottom > 0 ? pad.bottom : AppSpacing.md) + AppSpacing.xl,
      ),
      children: [
        // Header + Range Switcher
        Row(
          children: [
            Expanded(
              child: Text(
                'Project Activity',
                style: JustLynkTypography.headlineMd(c.onBackground),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: AppRadii.baseAll,
                border: Border.all(color: c.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final r in _ActivityRange.values)
                    GestureDetector(
                      onTap: () => setState(() => _range = r),
                      child: AnimatedContainer(
                        duration: AppMotion.stateChange,
                        curve: AppMotion.stateChangeCurve,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _range == r ? c.primary : Colors.transparent,
                          borderRadius: AppRadii.smAll,
                        ),
                        child: Text(
                          r.label,
                          style: JustLynkTypography.monoSm(
                            _range == r ? c.onPrimary : c.onSurfaceVariant,
                          ).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // KPI Row 1
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SurfaceCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Telemetry Received',
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: _formatCompactCount(telemetryCount),
                              style: JustLynkTypography.monoLg(c.onSurface)
                                  .copyWith(fontSize: 28),
                            ),
                            TextSpan(
                              text: ' msgs',
                              style: JustLynkTypography.bodySm(
                                c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SurfaceCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Commands Sent',
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: _formatCompactCount(commandCount),
                              style: JustLynkTypography.monoLg(c.onSurface)
                                  .copyWith(fontSize: 28),
                            ),
                            TextSpan(
                              text: ' cmds',
                              style: JustLynkTypography.bodySm(
                                c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // KPI Row 2
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SurfaceCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Active Devices',
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '$onlineCount / $totalDevices',
                              style: JustLynkTypography.monoLg(c.onSurface)
                                  .copyWith(fontSize: 24),
                            ),
                            TextSpan(
                              text: ' online',
                              style: JustLynkTypography.bodySm(
                                c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SurfaceCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Protocol Split',
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (proto, pct) in splits) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: c.surface2,
                                borderRadius: AppRadii.fullAll,
                                border: Border.all(color: c.border),
                              ),
                              child: Text(
                                '$proto  $pct%',
                                style: JustLynkTypography.monoSm(c.onSurface)
                                    .copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if ((proto, pct) != splits.last)
                              const SizedBox(height: 6),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Telemetry Traffic Bar Chart Card
        SurfaceCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Telemetry Traffic',
                      style: JustLynkTypography.titleMd(c.onSurface)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    'Peak $peakText',
                    style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              RepaintBoundary(
                child: SizedBox(
                  height: 112,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _DashedGridPainter(
                            color: c.border.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < bars.length; i++) ...[
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: AnimatedContainer(
                                  duration: AppMotion.sheetEnter,
                                  curve: AppMotion.stateChangeCurve,
                                  height: (bars[i] * 104).clamp(16.0, 104.0),
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  decoration: BoxDecoration(
                                    color: c.primary.withValues(
                                      alpha: (0.24 + (bars[i] * 0.76))
                                          .clamp(0.24, 1.0),
                                    ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.compact),
              Row(
                children: [
                  Text(
                    _range.startLabel,
                    style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                  ),
                  const Spacer(),
                  Text(
                    'Now',
                    style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Recent Activity Card
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.compact,
                ),
                child: Text(
                  'Recent Activity',
                  style: JustLynkTypography.titleMd(c.onSurface)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (recentLogs.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'No activity recorded for this project yet.',
                    style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                  ),
                )
              else
                for (var i = 0; i < recentLogs.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: _dotColorForType(c, recentLogs[i].type),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            recentLogs[i].activitySummary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: JustLynkTypography.bodySm(
                              recentLogs[i].type == EventLogType.disconnected
                                  ? c.onSurfaceVariant
                                  : c.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.compact),
                        Text(
                          recentLogs[i].relativeLabel,
                          style: JustLynkTypography.monoSm(c.textMuted),
                        ),
                      ],
                    ),
                  ),
                  if (i < recentLogs.length - 1)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: c.border.withValues(alpha: 0.65),
                    ),
                ],
              Divider(height: 1, thickness: 1, color: c.border),
              InkWell(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadii.md),
                ),
                onTap: widget.onViewEventLogs,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'View full Event Logs',
                          style: JustLynkTypography.titleMd(c.onSurface)
                              .copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: c.onSurface,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DashedGridPainter extends CustomPainter {
  const _DashedGridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (final fraction in [0.18, 0.48, 0.78]) {
      final y = size.height * fraction;
      for (double x = 0; x < size.width; x += 12) {
        canvas.drawLine(
          Offset(x, y),
          Offset((x + 6).clamp(0, size.width), y),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedGridPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
