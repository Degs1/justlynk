import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/live_sync_controller.dart';
import '../../core/notifications/device_notification_service.dart';
import '../../core/realtime/realtime_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/justlynk_controls.dart';
import '../../core/widgets/justlynk_logo.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/user_avatar.dart';
import '../auth/presentation/auth_controller.dart';
import '../devices/presentation/devices_controller.dart';
import '../notifications/notifications_sheet.dart';
import '../projects/presentation/projects_controller.dart';
import '../settings/user_prefs_controller.dart';
import '../variables/domain/variable_models.dart';
import '../variables/presentation/variables_controller.dart';

/// Live Page synchronized via Riverpod with Projects, Variables, Devices,
/// and the Realtime `/ws/app` controller.
class LiveScreen extends ConsumerStatefulWidget {
  const LiveScreen({super.key});

  @override
  ConsumerState<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends ConsumerState<LiveScreen> {
  String? _selectedProjectId;
  String? _lastSyncedProjectId;
  bool _prefsLoaded = false;

  VariableModel? _findVar(
    List<VariableModel> vars,
    String projectId,
    String key,
  ) {
    for (final v in vars) {
      if (v.projectId == projectId && v.identifier == key) return v;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final projects = ref.watch(projectsControllerProvider);
    final allVars = ref.watch(variablesControllerProvider);
    final allDevices = ref.watch(devicesControllerProvider);
    final realtime = ref.watch(realtimeControllerProvider);
    final auth = ref.watch(authControllerProvider);
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    if (projects.isEmpty) {
      return ColoredBox(
        color: c.background,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No active project yet',
                  style: JustLynkTypography.headlineMd(c.onBackground),
                ),
                const SizedBox(height: AppSpacing.compact),
                Text(
                  'Create a project to start monitoring live telemetry.',
                  textAlign: TextAlign.center,
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Open Projects',
                  fullWidth: false,
                  onPressed: () => context.go('/projects'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final project = projects.firstWhere(
      (p) => p.id == _selectedProjectId,
      orElse: () => projects.first,
    );
    if (ref.watch(isLiveBackendSessionProvider)) {
      if (!_prefsLoaded) {
        _prefsLoaded = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(userPrefsControllerProvider.notifier).loadFromBackend();
            if (ref.read(userPrefsControllerProvider).pushNotifications) {
              DeviceNotificationService.requestPermission();
            }
          }
        });
      }
      if (_lastSyncedProjectId != project.id) {
        _lastSyncedProjectId = project.id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(liveSyncProvider).syncProject(project.id);
          }
        });
      }
    }
    final tempVar = _findVar(allVars, project.id, 'temperature');
    final moistureVar = _findVar(allVars, project.id, 'soil_moisture');
    final switchVar = _findVar(allVars, project.id, 'pump_status') ??
        _findVar(allVars, project.id, 'extractor_on');
    final switchKey = switchVar?.identifier ?? 'pump_status';
    final isSwitchOn =
        (switchVar?.currentValue ?? 'false').toLowerCase() == 'true';
    final moisturePct = double.tryParse(moistureVar?.currentValue ?? '') ?? 42;
    final projectDevices =
        allDevices.where((d) => d.projectId == project.id).toList();
    final primaryDevice = projectDevices.firstOrNull;
    final recentEvents = realtime.eventsForProject(project.id);
    final isSimulating = realtime.simulatingProjectId == project.id;

    return ColoredBox(
      color: c.background,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                topInset + AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: AppRadii.smAll,
                      border: Border.all(color: c.border),
                    ),
                    alignment: Alignment.center,
                    child: JustLynkLogo(size: 22, color: c.primary),
                  ),
                  const SizedBox(width: AppSpacing.compact),
                  Text(
                    'JustLynk',
                    style: JustLynkTypography.titleMd(c.onBackground),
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
            ),
          ),

          // Quick Project Switcher pills synced with projectsControllerProvider
          SliverToBoxAdapter(
            child: SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 4,
                ),
                itemCount: projects.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.compact),
                itemBuilder: (context, index) {
                  final p = projects[index];
                  final active = p.id == project.id;
                  final dotColor = switch (p.statusKind) {
                    StatusKind.online => AppSemanticColors.successTint,
                    StatusKind.warning => AppSemanticColors.warningTint,
                    _ => AppSemanticColors.errorTint,
                  };

                  return InkWell(
                    borderRadius: AppRadii.fullAll,
                    onTap: () => setState(() => _selectedProjectId = p.id),
                    child: AnimatedContainer(
                      duration: AppMotion.stateChange,
                      curve: AppMotion.stateChangeCurve,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: active ? c.primary : c.surface,
                        borderRadius: AppRadii.fullAll,
                        border: active ? null : Border.all(color: c.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.compact),
                          Text(
                            p.name,
                            style: JustLynkTypography.labelSm(
                              active ? c.onPrimary : c.onSurfaceVariant,
                            ).copyWith(
                              fontWeight:
                                  active ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // Main Content
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
              bottomInset + 120,
            ),
            sliver: SliverList.list(
              children: [
                // Hero Project Header
                Row(
                  children: [
                    Text(
                      'LIVE PROJECT',
                      style: JustLynkTypography.labelSm(c.onSurfaceVariant)
                          .copyWith(letterSpacing: 0.8),
                    ),
                    const Spacer(),
                    StatusPill(
                      label: project.statusLabel,
                      kind: project.statusKind,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.micro),
                Text(
                  project.name,
                  style: JustLynkTypography.headlineLg(c.onBackground),
                ),
                const SizedBox(height: 2),
                Text(
                  'Last telemetry · ${project.lastTelemetryAgo}',
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Open Project Dashboard',
                  leadingIcon: Icons.grid_view_rounded,
                  trailingIcon: Icons.arrow_forward_rounded,
                  onPressed: () =>
                      context.push('/projects/${project.id}?tab=dashboard'),
                ),

                const SizedBox(height: AppSpacing.lg),

                // Live Telemetry Header + Simulate chip
                Row(
                  children: [
                    Text(
                      'Live Telemetry',
                      style: JustLynkTypography.headlineMd(c.onBackground),
                    ),
                    const Spacer(),
                    InkWell(
                      borderRadius: AppRadii.fullAll,
                      onTap: () => ref
                          .read(realtimeControllerProvider.notifier)
                          .toggleSimulation(project.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.compact,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isSimulating ? c.primary : c.surface2,
                          borderRadius: AppRadii.fullAll,
                          border:
                              isSimulating ? null : Border.all(color: c.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: isSimulating
                                    ? AppSemanticColors.successTint
                                    : c.textMuted,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isSimulating ? 'Live Sim ON' : 'Simulate',
                              style: JustLynkTypography.labelSm(
                                isSimulating ? c.onPrimary : c.onSurfaceVariant,
                              ).copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                // 2-column sensor widgets (equal height)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _MetricCard(
                          title: tempVar?.label ?? 'Temperature',
                          icon: Icons.device_thermostat_rounded,
                          value: tempVar?.currentValue ?? '--',
                          unit: tempVar?.unit.isNotEmpty == true
                              ? tempVar!.unit
                              : '°C',
                          bottom: RepaintBoundary(
                            child: SizedBox(
                              height: 22,
                              child: CustomPaint(
                                size: const Size(double.infinity, 22),
                                painter: _MiniSparklinePainter(
                                  values: realtime.tempSeries,
                                  color: c.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _MetricCard(
                          title: moistureVar?.label ?? 'Soil Moisture',
                          icon: Icons.water_drop_outlined,
                          value: moistureVar != null
                              ? '${moisturePct.round()}'
                              : '--',
                          unit: moistureVar?.unit.isNotEmpty == true
                              ? moistureVar!.unit
                              : '%',
                          bottom: SizedBox(
                            height: 22,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: ClipRRect(
                                borderRadius: AppRadii.fullAll,
                                child: Container(
                                  height: 6,
                                  color: c.surface3,
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor:
                                        (moisturePct / 100).clamp(0.0, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: c.primary,
                                        borderRadius: AppRadii.fullAll,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                // Full-width control widget synced with realtimeControllerProvider
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: AppRadii.mdAll,
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: c.surface2,
                          borderRadius: AppRadii.smAll,
                          border: Border.all(color: c.border),
                        ),
                        child: Icon(
                          Icons.power_settings_new_rounded,
                          size: 20,
                          color: isSwitchOn ? c.primary : c.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              switchVar?.label ?? 'Irrigation Pump',
                              style: JustLynkTypography.titleMd(c.onSurface),
                            ),
                            Text(
                              isSwitchOn
                                  ? 'Active · Synced with $switchKey'
                                  : 'Off · Standby',
                              style: JustLynkTypography.bodySm(
                                c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.compact),
                      JustLynkSwitch(
                        value: isSwitchOn,
                        semanticLabel: 'Toggle ${switchVar?.label ?? 'control'}',
                        onChanged: (v) => ref
                            .read(realtimeControllerProvider.notifier)
                            .sendCommand(
                              projectId: project.id,
                              variableKey: switchKey,
                              value: v,
                            ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),

                // Controllers & Activity
                Row(
                  children: [
                    Text(
                      'Controllers & Activity',
                      style: JustLynkTypography.headlineMd(c.onBackground),
                    ),
                    const Spacer(),
                    Text(
                      '${project.onlineDeviceCount} of ${project.deviceCount} online',
                      style: JustLynkTypography.labelSm(c.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: AppRadii.mdAll,
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.memory_rounded,
                            size: 18,
                            color: c.onSurfaceVariant,
                          ),
                          const SizedBox(width: AppSpacing.compact),
                          Expanded(
                            child: Text(
                              primaryDevice?.name ?? 'No controller registered',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: JustLynkTypography.bodyMd(c.onSurface),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.compact),
                          ProtocolBadge(
                            protocol: primaryDevice?.activeProtocol ?? 'MQTT',
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: Divider(height: 1, color: c.border),
                      ),
                      if (recentEvents.isEmpty)
                        _ActivityRow(
                          dotColor: c.textMuted,
                          text: 'Waiting for incoming telemetry...',
                          time: '--:--',
                        )
                      else
                        for (var i = 0; i < recentEvents.take(2).length; i++) ...[
                          _ActivityRow(
                            dotColor: recentEvents[i].isPositive
                                ? AppSemanticColors.successTint
                                : c.onSurfaceVariant,
                            text: recentEvents[i].message,
                            time: recentEvents[i].timeLabel,
                            highlight: i == 0,
                          ),
                          if (i == 0 && recentEvents.length > 1)
                            const SizedBox(height: AppSpacing.compact),
                        ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.icon,
    required this.value,
    required this.unit,
    required this.bottom,
  });

  final String title;
  final IconData icon;
  final String value;
  final String unit;
  final Widget bottom;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
              Icon(icon, size: 18, color: c.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: JustLynkTypography.monoLg(c.onSurface),
                ),
              ),
              const SizedBox(width: 4),
              Text(unit, style: JustLynkTypography.labelSm(c.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          bottom,
        ],
      ),
    );
  }
}

class _MiniSparklinePainter extends CustomPainter {
  const _MiniSparklinePainter({
    required this.values,
    required this.color,
  });

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minVal = values.reduce((a, b) => a < b ? a : b) - 0.3;
    final maxVal = values.reduce((a, b) => a > b ? a : b) + 0.3;
    final span = (maxVal - minVal) == 0 ? 1.0 : (maxVal - minVal);

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = (values[i] - minVal) / span;
      final y = size.height - (norm * size.height);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MiniSparklinePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.values != values;
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.dotColor,
    required this.text,
    required this.time,
    this.highlight = false,
  });

  final Color dotColor;
  final String text;
  final String time;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.compact),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.bodySm(
              highlight ? c.onSurface : c.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.compact),
        Text(time, style: JustLynkTypography.monoSm(c.onSurfaceVariant)),
      ],
    );
  }
}
