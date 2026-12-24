import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/devices/domain/device_models.dart';
import '../../features/devices/presentation/devices_controller.dart';
import '../../features/logs/domain/event_log_models.dart';
import '../../features/logs/presentation/event_logs_controller.dart';
import '../../features/projects/presentation/projects_controller.dart';
import '../../features/settings/user_prefs_controller.dart';
import '../../features/variables/presentation/variables_controller.dart';
import '../network/api_sync.dart';
import '../network/dio_client.dart';
import '../network/ws_client.dart';
import '../notifications/device_notification_service.dart';
import '../utils/id_generator.dart';

@immutable
class RealtimeActivityEvent {
  const RealtimeActivityEvent({
    required this.id,
    required this.projectId,
    required this.type,
    required this.sourceName,
    required this.message,
    required this.timeLabel,
    this.isPositive = true,
  });

  final String id;
  final String projectId;
  final String type; // telemetry | command | connected | disconnected | automation
  final String sourceName;
  final String message;
  final String timeLabel;
  final bool isPositive;
}

@immutable
class CommandToastState {
  const CommandToastState({
    required this.message,
    required this.badge,
    required this.seq,
    this.isError = false,
  });

  final String message;
  final String badge;
  final int seq;
  final bool isError;
}

@immutable
class RealtimeState {
  const RealtimeState({
    this.wsConnected = false,
    this.simulatingProjectId,
    this.events = const [],
    this.commandToast,
    this.tempSeries = const [26.2, 26.5, 26.8, 26.6, 27.1, 27.3, 27.4],
  });

  final bool wsConnected;
  final String? simulatingProjectId;
  final List<RealtimeActivityEvent> events;
  final CommandToastState? commandToast;
  final List<double> tempSeries;

  List<RealtimeActivityEvent> eventsForProject(String projectId) {
    return events.where((e) => e.projectId == projectId).take(5).toList();
  }

  RealtimeState copyWith({
    bool? wsConnected,
    String? simulatingProjectId,
    bool clearSimulating = false,
    List<RealtimeActivityEvent>? events,
    CommandToastState? commandToast,
    bool clearToast = false,
    List<double>? tempSeries,
  }) {
    return RealtimeState(
      wsConnected: wsConnected ?? this.wsConnected,
      simulatingProjectId: clearSimulating
          ? null
          : (simulatingProjectId ?? this.simulatingProjectId),
      events: events ?? this.events,
      commandToast: clearToast ? null : (commandToast ?? this.commandToast),
      tempSeries: tempSeries ?? this.tempSeries,
    );
  }
}

/// Manages `/ws/app` real-time stream parsing, optimistic command dispatch
/// with ACK / `DEVICE_OFFLINE` feedback, and optional local telemetry ticks
/// for Frontend-First Mode.
class RealtimeController extends Notifier<RealtimeState> {
  final Random _rng = Random();
  StreamSubscription<dynamic>? _wsSub;
  Timer? _simTimer;
  Timer? _toastTimer;
  Timer? _reconnectTimer;
  String? _activeProjectId;
  int _toastSeq = 0;

  bool get _isLive => ref.read(isLiveBackendSessionProvider);

  @override
  RealtimeState build() {
    final isLive = ref.watch(isLiveBackendSessionProvider);
    ref.onDispose(() {
      _wsSub?.cancel();
      _simTimer?.cancel();
      _toastTimer?.cancel();
      _reconnectTimer?.cancel();
    });

    if (isLive) {
      return const RealtimeState(events: [], tempSeries: []);
    }

    return const RealtimeState(
      events: [
        RealtimeActivityEvent(
          id: 'evt_seed_01',
          projectId: 'prj_7k29xm',
          type: 'telemetry',
          sourceName: 'ESP32-Greenhouse-01',
          message: 'soil_moisture updated to 64%',
          timeLabel: '12:58',
          isPositive: true,
        ),
        RealtimeActivityEvent(
          id: 'evt_seed_02',
          projectId: 'prj_7k29xm',
          type: 'command',
          sourceName: 'Dashboard',
          message: 'pump_status set to ON',
          timeLabel: '12:55',
          isPositive: false,
        ),
        RealtimeActivityEvent(
          id: 'evt_seed_03',
          projectId: 'prj_4m82ab',
          type: 'telemetry',
          sourceName: 'RP2040-Bench-Node',
          message: 'temperature updated to 21.3°C',
          timeLabel: '12:50',
          isPositive: true,
        ),
      ],
    );
  }

  String _nowLabel() {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  void _emitToast(String message, String badge, {bool isError = false}) {
    _toastTimer?.cancel();
    _toastSeq += 1;
    state = state.copyWith(
      commandToast: CommandToastState(
        message: message,
        badge: badge,
        seq: _toastSeq,
        isError: isError,
      ),
    );
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      state = state.copyWith(clearToast: true);
    });
  }

  /// Immediately clears the active command feedback toast (e.g. swipe-to-dismiss).
  void dismissCommandToast() {
    _toastTimer?.cancel();
    _toastTimer = null;
    if (state.commandToast != null) {
      state = state.copyWith(clearToast: true);
    }
  }

  void _prependEvent(RealtimeActivityEvent event) {
    state = state.copyWith(events: [event, ...state.events].take(40).toList());
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    final pid = _activeProjectId;
    if (!_isLive || pid == null || pid.isEmpty) return;
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      if (_isLive && _activeProjectId == pid && !state.wsConnected) {
        unawaited(attachProjectStream(pid));
      }
    });
  }

  /// Subscribes to `/ws/app` events per `API_CONTRACT.md` when a backend is live.
  Future<void> attachProjectStream(String projectId) async {
    _activeProjectId = projectId;
    final client = ref.read(wsClientProvider);
    try {
      if (!client.isConnected) {
        await client.connect();
        await _wsSub?.cancel();
        _wsSub = client.stream?.listen(
          _handleIncomingWsFrame,
          onError: (_) {
            state = state.copyWith(wsConnected: false);
            unawaited(client.disconnect());
            _scheduleReconnect();
          },
          onDone: () {
            state = state.copyWith(wsConnected: false);
            unawaited(client.disconnect());
            _scheduleReconnect();
          },
        );
      }
      client.subscribeProject(projectId);
      state = state.copyWith(wsConnected: true);
    } catch (_) {
      state = state.copyWith(wsConnected: false);
      _scheduleReconnect();
    }
  }

  bool _shouldNotifyForEventType(EventLogType type) {
    return type == EventLogType.automation ||
        type == EventLogType.disconnected ||
        type == EventLogType.authFailure ||
        type == EventLogType.error;
  }

  String _alertTitleForEventType(EventLogType type) {
    return switch (type) {
      EventLogType.automation => 'Automation Triggered',
      EventLogType.disconnected => 'Device Disconnected',
      EventLogType.authFailure => 'Authentication Failed',
      EventLogType.error => 'Device Error',
      _ => 'JustLynk Alert',
    };
  }

  void _handleIncomingWsFrame(dynamic raw) {
    try {
      final msg = jsonDecode(raw.toString()) as Map<String, dynamic>;
      final type = msg['type'] as String?;
      switch (type) {
        case 'var_update':
          final pid = msg['project_id'] as String?;
          final variable = msg['variable'] as String?;
          final value = msg['value'];
          if (pid != null && variable != null) {
            final valueStr = '$value';
            ref
                .read(variablesControllerProvider.notifier)
                .updateVariableValue(pid, variable, valueStr);
            ref
                .read(projectsControllerProvider.notifier)
                .touchTelemetry(pid, 'Just now');
            if (variable == 'temperature') {
              final parsed = double.tryParse(valueStr);
              if (parsed != null) {
                final next = [...state.tempSeries, parsed];
                state = state.copyWith(
                  tempSeries:
                      next.length > 20 ? next.sublist(next.length - 20) : next,
                );
              }
            }
          }
        case 'device_status':
          final pid = msg['project_id'] as String?;
          final did = msg['device_id'] as String?;
          final status = (msg['status'] as String?) ?? 'offline';
          final protocol = msg['protocol'] as String?;
          if (pid != null && did != null) {
            ref
                .read(devicesControllerProvider.notifier)
                .applyDeviceStatus(pid, did, status, protocol);
            if (status.toLowerCase() == 'offline' &&
                ref.read(userPrefsControllerProvider).pushNotifications) {
              unawaited(
                DeviceNotificationService.showAlert(
                  title: 'Device Offline',
                  body: '$did went offline.',
                ),
              );
            }
          }
        case 'cmd_ack':
          final status = (msg['status'] as String?) ?? 'delivered';
          _emitToast(
            'Command acknowledged',
            status.toUpperCase(),
            isError: status == 'failed',
          );
        case 'event_log':
          final ev = msg['event'] as Map<String, dynamic>?;
          if (ev != null) {
            final pid = (ev['project_id'] as String?) ?? _activeProjectId ?? '';
            final rawType = (ev['type'] as String?) ?? 'telemetry';
            final sourceName = (ev['source_name'] as String?) ?? 'Device';
            final message = (ev['message'] as String?) ?? '';
            final tsRaw = ev['ts'] as String?;
            final logType = EventLogType.fromApi(rawType);
            _prependEvent(
              RealtimeActivityEvent(
                id: (ev['id'] as String?) ?? IdGenerator.shortId('evt'),
                projectId: pid,
                type: rawType,
                sourceName: sourceName,
                message: message,
                timeLabel: formatShortClock(tsRaw),
                isPositive: !logType.isErrorSeverity &&
                    logType != EventLogType.disconnected,
              ),
            );
            ref.read(eventLogsControllerProvider.notifier).appendLiveEvent(
                  EventLogModel(
                    id: (ev['id'] as String?) ?? IdGenerator.shortId('evt'),
                    projectId: pid,
                    type: logType,
                    sourceType: rawType == 'command'
                        ? 'user'
                        : (rawType == 'automation' ? 'automation' : 'device'),
                    sourceName: sourceName,
                    message: message,
                    tsLabel: formatClockTs(tsRaw),
                    relativeLabel: formatRelativeTime(
                      tsRaw,
                      fallback: 'Just now',
                    ),
                    activitySummary: message,
                  ),
                );
            if (_shouldNotifyForEventType(logType) &&
                ref.read(userPrefsControllerProvider).pushNotifications) {
              unawaited(
                DeviceNotificationService.showAlert(
                  title: _alertTitleForEventType(logType),
                  body: message.isNotEmpty ? message : '$sourceName event logged.',
                ),
              );
            }
          }
      }
    } catch (_) {
      // Ignore malformed frames cleanly.
    }
  }

  /// Sends a control command to a variable and checks online device availability.
  void sendCommand({
    required String projectId,
    required String variableKey,
    required dynamic value,
    String? unitSuffix,
  }) {
    final valueStr = value.toString();
    final displayVal = unitSuffix != null && unitSuffix.isNotEmpty
        ? '$valueStr$unitSuffix'
        : valueStr;

    if (!_isLive) {
      final devices = ref
          .read(devicesControllerProvider)
          .where((d) => d.projectId == projectId)
          .toList();
      final hasOnline =
          devices.isEmpty || devices.any((d) => d.status == DeviceStatus.online);

      if (!hasOnline) {
        _emitToast(
          'Target device is offline',
          'DEVICE_OFFLINE',
          isError: true,
        );
        return;
      }

      ref
          .read(variablesControllerProvider.notifier)
          .updateVariableValue(projectId, variableKey, valueStr);

      final wsClient = ref.read(wsClientProvider);
      if (wsClient.isConnected) {
        wsClient.sendJson({
          'type': 'command',
          'req_id': IdGenerator.shortId('c', length: 5),
          'project_id': projectId,
          'variable': variableKey,
          'value': value,
        });
      }

      _prependEvent(
        RealtimeActivityEvent(
          id: IdGenerator.shortId('evt'),
          projectId: projectId,
          type: 'command',
          sourceName: 'Dashboard',
          message: '$variableKey = $displayVal',
          timeLabel: _nowLabel(),
          isPositive: false,
        ),
      );
      ref.read(eventLogsControllerProvider.notifier).appendSimple(
            projectId: projectId,
            type: EventLogType.command,
            sourceType: 'user',
            sourceName: 'User',
            message: '$variableKey → $displayVal (via Dashboard)',
            activitySummary: 'Command sent: $variableKey → $displayVal',
          );
      _emitToast('$variableKey = $displayVal', 'ACK');
      return;
    }

    // Live backend path: optimistic update + REST command dispatch with revert on failure.
    final prevVar = ref
        .read(variablesControllerProvider)
        .where((v) => v.projectId == projectId && v.identifier == variableKey)
        .firstOrNull;
    final previousValue = prevVar?.currentValue;

    ref
        .read(variablesControllerProvider.notifier)
        .updateVariableValue(projectId, variableKey, valueStr);

    unawaited(() async {
      try {
        await ref.read(dioClientProvider).post<Map<String, dynamic>>(
          '/projects/$projectId/variables/$variableKey/command',
          data: {'value': value},
        );
        _emitToast('$variableKey = $displayVal', 'ACK');
      } on DioException catch (e) {
        if (previousValue != null) {
          ref
              .read(variablesControllerProvider.notifier)
              .updateVariableValue(projectId, variableKey, previousValue);
        }
        final code = extractApiErrorCode(e) ??
            (e.response?.statusCode == 409 ? 'DEVICE_OFFLINE' : 'ERROR');
        _emitToast(
          extractApiError(e, fallback: 'Command failed'),
          code,
          isError: true,
        );
      } catch (e) {
        if (previousValue != null) {
          ref
              .read(variablesControllerProvider.notifier)
              .updateVariableValue(projectId, variableKey, previousValue);
        }
        _emitToast(extractApiError(e, fallback: 'Command failed'), 'ERROR',
            isError: true);
      }
    }());
  }

  /// Triggers one realistic simulated telemetry frame for frontend previewing.
  void triggerSimulatedTelemetryTick(String projectId) {
    final vars = ref.read(variablesControllerProvider);
    final tempVar = vars
        .where((v) => v.projectId == projectId && v.identifier == 'temperature')
        .firstOrNull;
    final soilVar = vars
        .where(
          (v) => v.projectId == projectId && v.identifier == 'soil_moisture',
        )
        .firstOrNull;

    final currentTemp = double.tryParse(tempVar?.currentValue ?? '') ?? 27.4;
    final deltaTemp = (_rng.nextDouble() - 0.45) * 0.6;
    final nextTemp = double.parse(
      (currentTemp + deltaTemp).clamp(18.0, 39.0).toStringAsFixed(1),
    );

    final varsCtrl = ref.read(variablesControllerProvider.notifier);
    varsCtrl.updateVariableValue(projectId, 'temperature', '$nextTemp');

    final nextSeries = state.tempSeries.isEmpty
        ? [nextTemp]
        : [...state.tempSeries.skip(1), nextTemp];

    String eventMsg = 'temperature updated to $nextTemp°C';
    if (soilVar != null) {
      final currentSoil = double.tryParse(soilVar.currentValue) ?? 64.0;
      final nextSoil = (currentSoil + (_rng.nextInt(5) - 2)).clamp(12, 95);
      final soilStr = soilVar.dataType.apiValue == 'integer'
          ? '${nextSoil.round()}'
          : nextSoil.toStringAsFixed(1);
      varsCtrl.updateVariableValue(projectId, 'soil_moisture', soilStr);
      eventMsg = 'temp $nextTemp°C · moisture ${nextSoil.round()}%';
    }

    ref
        .read(projectsControllerProvider.notifier)
        .touchTelemetry(projectId, 'Just now');

    state = state.copyWith(tempSeries: nextSeries);
    _prependEvent(
      RealtimeActivityEvent(
        id: IdGenerator.shortId('evt'),
        projectId: projectId,
        type: 'telemetry',
        sourceName: 'Sim-ESP32',
        message: eventMsg,
        timeLabel: _nowLabel(),
        isPositive: true,
      ),
    );
    ref.read(eventLogsControllerProvider.notifier).appendSimple(
          projectId: projectId,
          type: EventLogType.telemetry,
          sourceType: 'device',
          sourceName: 'Sim-ESP32',
          message: '$eventMsg (HTTP)',
          activitySummary: 'Sim-ESP32 telemetry: $eventMsg',
        );
  }

  /// Toggles a 2.5s simulated live stream loop for a project.
  void toggleSimulation(String projectId) {
    if (state.simulatingProjectId == projectId) {
      _simTimer?.cancel();
      _simTimer = null;
      state = state.copyWith(clearSimulating: true);
      return;
    }

    _simTimer?.cancel();
    state = state.copyWith(simulatingProjectId: projectId);
    triggerSimulatedTelemetryTick(projectId);
    _simTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      triggerSimulatedTelemetryTick(projectId);
    });
  }
}

final realtimeControllerProvider =
    NotifierProvider<RealtimeController, RealtimeState>(
  RealtimeController.new,
);
