import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/realtime/realtime_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_states.dart';
import '../../projects/domain/project_models.dart';
import '../../settings/user_prefs_controller.dart';
import '../../variables/domain/variable_models.dart';
import '../../variables/presentation/variables_controller.dart';
import '../domain/dashboard_models.dart';
import 'dashboard_controller.dart';
import 'widgets/dashboard_widgets.dart';
import 'widgets/extra_widgets.dart';

/// Interactive Project Dashboard view matching `docs/stitch/project_dashboard`.
class ProjectDashboardView extends ConsumerWidget {
  const ProjectDashboardView({super.key, required this.project});

  final ProjectModel project;

  VariableModel? _findVar(List<VariableModel> vars, String key) {
    for (final v in vars) {
      if (v.projectId == project.id && v.identifier == key) return v;
    }
    return null;
  }

  Widget _wrapHeightIfTall(DashboardWidgetModel model, Widget child) {
    if (model.layout.h >= 2) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 210),
        child: child,
      );
    }
    return child;
  }

  Widget _buildWidgetCard(
    BuildContext context,
    WidgetRef ref,
    DashboardWidgetModel widgetModel,
    List<VariableModel> allVars,
    RealtimeState realtime, {
    required bool isOffline,
    required TemperatureUnit tempUnit,
  }) {
    final bound = _findVar(allVars, widgetModel.variableKey);
    final realtimeCtrl = ref.read(realtimeControllerProvider.notifier);
    final staleLabel = 'Stale · ${project.lastTelemetryAgo}';

    final Widget card = switch (widgetModel.type) {
      WidgetType.temperature => () {
          final rawUnit =
              (widgetModel.config['unit'] as String?) ?? bound?.unit ?? '°C';
          final isCelsius = rawUnit == '°C';
          return TemperatureWidgetCard(
            title: widgetModel.label,
            valueText: isCelsius
                ? formatTemperature(bound?.currentValue ?? '--', tempUnit)
                : (bound?.currentValue ?? '--'),
            unit: isCelsius ? tempUnit.symbol : rawUnit,
            trendText:
                (widgetModel.config['trend'] as String?) ?? 'Live reading',
            isStale: isOffline,
            staleLabel: staleLabel,
          );
        }(),
      WidgetType.gauge => ArcGaugeWidgetCard(
          title: widgetModel.label,
          value: double.tryParse(bound?.currentValue ?? '') ?? 0,
          min: (widgetModel.config['min'] as num?)?.toDouble() ?? 0,
          max: (widgetModel.config['max'] as num?)?.toDouble() ?? 100,
          unit: (widgetModel.config['unit'] as String?) ?? '%',
          warnBelow:
              (widgetModel.config['warn_below'] as num?)?.toDouble() ?? 30,
          isStale: isOffline,
          staleLabel: staleLabel,
        ),
      WidgetType.switchControl => SwitchWidgetCard(
          title: widgetModel.label,
          variableKey: widgetModel.variableKey,
          value: (bound?.currentValue ?? 'false').toLowerCase() == 'true',
          disabledOffline: isOffline,
          onChanged: (next) => realtimeCtrl.sendCommand(
            projectId: project.id,
            variableKey: widgetModel.variableKey,
            value: next,
          ),
        ),
      WidgetType.value => ValueLedWidgetCard(
          title: widgetModel.label,
          valueText: bound?.currentValue ?? '--',
          unit: (widgetModel.config['unit'] as String?) ?? bound?.unit ?? '',
          ledLabel: (widgetModel.config['led_label'] as String?) ?? 'Active',
          isActive: (double.tryParse(bound?.currentValue ?? '') ?? 0) > 0,
        ),
      WidgetType.chart => HistoryChartWidgetCard(
          title: widgetModel.label,
          currentTempText:
              _findVar(allVars, 'temperature')?.currentValue ?? '27.4',
          humidityValue: (widgetModel.config['secondary_value'] as int?) ?? 68,
          liveTempSeries: realtime.tempSeries,
        ),
      WidgetType.slider => SliderWidgetCard(
          title: widgetModel.label,
          variableKey: widgetModel.variableKey,
          value: double.tryParse(bound?.currentValue ?? '') ?? 70,
          min: (widgetModel.config['min'] as num?)?.toDouble() ?? 0,
          max: (widgetModel.config['max'] as num?)?.toDouble() ?? 100,
          unit: (widgetModel.config['unit'] as String?) ?? '%',
          disabledOffline: isOffline,
          onChangeEnd: (next) => realtimeCtrl.sendCommand(
            projectId: project.id,
            variableKey: widgetModel.variableKey,
            value: next,
            unitSuffix: '%',
          ),
        ),
      WidgetType.button => ButtonWidgetCard(
          title: widgetModel.label,
          variableKey: widgetModel.variableKey,
          onTrigger: () => realtimeCtrl.sendCommand(
            projectId: project.id,
            variableKey: widgetModel.variableKey,
            value: (widgetModel.config['command_value'] as String?) ?? 'true',
          ),
        ),
      WidgetType.led => LedWidgetCard(
          title: widgetModel.label,
          variableKey: widgetModel.variableKey,
          isHigh: () {
            final raw = (bound?.currentValue ?? 'false').toLowerCase();
            return raw == 'true' || raw == '1' || raw == 'high';
          }(),
        ),
      WidgetType.label => LabelWidgetCard(
          title: widgetModel.label,
          variableKey: widgetModel.variableKey,
          text: bound?.currentValue ??
              (widgetModel.config['fallback'] as String?) ??
              'Ready',
        ),
      WidgetType.joystick => JoystickWidgetCard(
          title: widgetModel.label,
          variableKey: widgetModel.variableKey,
          onVectorEnd: (x, y) => realtimeCtrl.sendCommand(
            projectId: project.id,
            variableKey: widgetModel.variableKey,
            value: '$x,$y',
          ),
        ),
      WidgetType.image => ImageWidgetCard(
          title: widgetModel.label,
          variableKey: widgetModel.variableKey,
          imageUrl: bound?.currentValue,
        ),
      WidgetType.map => MapWidgetCard(
          title: widgetModel.label,
          variableKey: widgetModel.variableKey,
          coordinates: (bound?.currentValue.contains(',') == true)
              ? bound!.currentValue
              : ((widgetModel.config['fallback'] as String?) ??
                  '-6.2088, 106.8456'),
        ),
    };

    return _wrapHeightIfTall(widgetModel, card);
  }

  List<Widget> _buildGridRows(
    BuildContext context,
    WidgetRef ref,
    List<DashboardWidgetModel> widgets,
    List<VariableModel> allVars,
    RealtimeState realtime, {
    required bool isOffline,
    required TemperatureUnit tempUnit,
  }) {
    final rows = <Widget>[];
    final halfBuffer = <DashboardWidgetModel>[];

    void flushHalfBuffer() {
      if (halfBuffer.isEmpty) return;
      if (halfBuffer.length == 2) {
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildWidgetCard(
                    context,
                    ref,
                    halfBuffer[0],
                    allVars,
                    realtime,
                    isOffline: isOffline,
                    tempUnit: tempUnit,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _buildWidgetCard(
                    context,
                    ref,
                    halfBuffer[1],
                    allVars,
                    realtime,
                    isOffline: isOffline,
                    tempUnit: tempUnit,
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        rows.add(
          Row(
            children: [
              Expanded(
                child: _buildWidgetCard(
                  context,
                  ref,
                  halfBuffer[0],
                  allVars,
                  realtime,
                  isOffline: isOffline,
                  tempUnit: tempUnit,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
        );
      }
      rows.add(const SizedBox(height: AppSpacing.sm));
      halfBuffer.clear();
    }

    for (final w in widgets) {
      if (w.layout.isFullWidth) {
        flushHalfBuffer();
        rows.add(
          _buildWidgetCard(
            context,
            ref,
            w,
            allVars,
            realtime,
            isOffline: isOffline,
            tempUnit: tempUnit,
          ),
        );
        rows.add(const SizedBox(height: AppSpacing.sm));
      } else {
        halfBuffer.add(w);
        if (halfBuffer.length == 2) flushHalfBuffer();
      }
    }
    flushHalfBuffer();
    return rows;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.jl;
    final dashboard = ref.watch(dashboardControllerProvider)[project.id];
    final allVars = ref.watch(variablesControllerProvider);
    final realtime = ref.watch(realtimeControllerProvider);
    final prefs = ref.watch(userPrefsControllerProvider);
    final isSimulating = realtime.simulatingProjectId == project.id;
    final pad = MediaQuery.viewPaddingOf(context);
    final widgets = dashboard?.widgets ?? const [];
    final isOffline = prefs.simulateOffline ||
        (project.deviceCount > 0 && project.onlineDeviceCount == 0);

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            (pad.bottom > 0 ? pad.bottom : AppSpacing.md) + AppSpacing.xl,
          ),
          children: [
            if (prefs.simulateLoading)
              const DashboardSkeletonView()
            else if (widgets.isEmpty)
              Column(
                children: [
                  JustLynkEmptyCard(
                    icon: Icons.grid_view_outlined,
                    title: 'Your dashboard is empty',
                    message:
                        'Add widgets and link them to variables to start monitoring your devices.',
                    primaryLabel: 'Open Dashboard Builder',
                    onPrimary: () =>
                        context.push('/projects/${project.id}/builder'),
                    secondaryLabel: 'Browse Templates',
                    onSecondary: () => context.go('/templates'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: () => ref
                        .read(dashboardControllerProvider.notifier)
                        .loadStarterWidgets(project.id),
                    child: Text(
                      'Add Starter Widgets',
                      style: JustLynkTypography.labelMd(c.onSurfaceVariant),
                    ),
                  ),
                ],
              )
            else ...[
              if (isOffline) ...[
                CloudOfflineBanner(
                  lastSync: project.lastTelemetryAgo,
                  onRetry: () => ref
                      .read(userPrefsControllerProvider.notifier)
                      .setSimulateOffline(false),
                ),
                const SizedBox(height: AppSpacing.sm),
              ] else ...[
                // Subtle live telemetry simulation strip for Frontend-First verification
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: isSimulating || realtime.wsConnected
                            ? AppSemanticColors.successTint
                            : c.textMuted,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.compact),
                    Expanded(
                      child: Text(
                        isSimulating
                            ? 'Simulating live telemetry (2.5s)'
                            : realtime.wsConnected
                                ? 'WebSocket live stream connected'
                                : 'Tap Simulate to preview live updates',
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                    ),
                    InkWell(
                      borderRadius: AppRadii.fullAll,
                      onTap: () => ref
                          .read(realtimeControllerProvider.notifier)
                          .toggleSimulation(project.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isSimulating ? c.primary : c.surface2,
                          borderRadius: AppRadii.fullAll,
                          border:
                              isSimulating ? null : Border.all(color: c.border),
                        ),
                        child: Text(
                          isSimulating ? 'Stop Live' : 'Simulate',
                          style: JustLynkTypography.labelSm(
                            isSimulating ? c.onPrimary : c.onSurface,
                          ).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              ..._buildGridRows(
                context,
                ref,
                widgets,
                allVars,
                realtime,
                isOffline: isOffline,
                tempUnit: prefs.tempUnit,
              ),
            ],
          ],
        ),
        // Floating zero-shift command feedback toast (ACK / DEVICE_OFFLINE)
        Positioned(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: (pad.bottom > 0 ? pad.bottom : AppSpacing.sm) + AppSpacing.sm,
          child: IgnorePointer(
            ignoring: realtime.commandToast == null,
            child: _FloatingCommandToast(
              toast: realtime.commandToast,
              onDismiss: () => ref
                  .read(realtimeControllerProvider.notifier)
                  .dismissCommandToast(),
            ),
          ),
        ),
      ],
    );
  }
}

class _FloatingCommandToast extends StatefulWidget {
  const _FloatingCommandToast({
    required this.toast,
    required this.onDismiss,
  });

  final CommandToastState? toast;
  final VoidCallback onDismiss;

  @override
  State<_FloatingCommandToast> createState() => _FloatingCommandToastState();
}

class _FloatingCommandToastState extends State<_FloatingCommandToast> {
  CommandToastState? _lastToast;
  int? _dismissedSeq;

  @override
  void initState() {
    super.initState();
    _lastToast = widget.toast;
  }

  @override
  void didUpdateWidget(covariant _FloatingCommandToast oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.toast != null) {
      if (_lastToast?.seq != widget.toast!.seq) {
        _dismissedSeq = null;
      }
      _lastToast = widget.toast;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final toast = _lastToast;
    if (toast == null || _dismissedSeq == toast.seq) {
      return const SizedBox.shrink();
    }

    final visible = widget.toast != null;
    final isError = toast.isError;
    final useBlur = c.liquidGlassEnabled;
    final baseSurface = c.glassSurface.withValues(
      alpha: useBlur ? (c.isDark ? 0.78 : 0.84) : (c.isDark ? 0.90 : 0.94),
    );
    final bgColor = isError
        ? Color.alphaBlend(
            AppSemanticColors.error.withValues(alpha: 0.22),
            baseSurface,
          )
        : baseSurface;
    final borderColor = isError
        ? AppSemanticColors.errorTint.withValues(alpha: 0.55)
        : c.glassBorder;
    final badgeColor =
        isError ? AppSemanticColors.errorTint : AppSemanticColors.successTint;

    final pill = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadii.fullAll,
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.34 : 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            isError
                ? Icons.cloud_off_rounded
                : Icons.check_circle_outline_rounded,
            size: 16,
            color: badgeColor,
          ),
          const SizedBox(width: AppSpacing.compact),
          Expanded(
            child: Text(
              toast.message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: JustLynkTypography.bodySm(c.onSurface),
            ),
          ),
          const SizedBox(width: AppSpacing.compact),
          Text(
            toast.badge,
            style: JustLynkTypography.monoSm(badgeColor)
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );

    return AnimatedSlide(
      duration: AppMotion.stateChange,
      curve: AppMotion.stateChangeCurve,
      offset: visible ? Offset.zero : const Offset(0, 0.35),
      child: AnimatedOpacity(
        duration: AppMotion.stateChange,
        curve: AppMotion.stateChangeCurve,
        opacity: visible ? 1 : 0,
        child: Dismissible(
          key: ValueKey('cmd_toast_${toast.seq}'),
          direction: DismissDirection.horizontal,
          dismissThresholds: const {
            DismissDirection.startToEnd: 0.2,
            DismissDirection.endToStart: 0.2,
          },
          onDismissed: (_) {
            setState(() => _dismissedSeq = toast.seq);
            widget.onDismiss();
          },
          child: useBlur
              ? RepaintBoundary(
                  child: ClipRRect(
                    borderRadius: AppRadii.fullAll,
                    clipBehavior: Clip.hardEdge,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: 5.5,
                        sigmaY: 5.5,
                        tileMode: TileMode.clamp,
                      ),
                      child: pill,
                    ),
                  ),
                )
              : pill,
        ),
      ),
    );
  }
}
