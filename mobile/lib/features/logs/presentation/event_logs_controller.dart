import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/id_generator.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/event_log_models.dart';

@immutable
class EventLogsState {
  const EventLogsState({
    this.logs = const [],
    this.liveTailEnabled = true,
    this.nextCursorByProject = const {},
    this.loadingMoreProjects = const {},
  });

  final List<EventLogModel> logs;
  final bool liveTailEnabled;
  final Map<String, String?> nextCursorByProject;
  final Set<String> loadingMoreProjects;

  List<EventLogModel> forProject(String projectId) {
    return logs.where((l) => l.projectId == projectId).toList();
  }

  String? nextCursorFor(String projectId) => nextCursorByProject[projectId];

  bool isLoadingMore(String projectId) =>
      loadingMoreProjects.contains(projectId);

  EventLogsState copyWith({
    List<EventLogModel>? logs,
    bool? liveTailEnabled,
    Map<String, String?>? nextCursorByProject,
    Set<String>? loadingMoreProjects,
  }) {
    return EventLogsState(
      logs: logs ?? this.logs,
      liveTailEnabled: liveTailEnabled ?? this.liveTailEnabled,
      nextCursorByProject: nextCursorByProject ?? this.nextCursorByProject,
      loadingMoreProjects: loadingMoreProjects ?? this.loadingMoreProjects,
    );
  }
}

class EventLogsController extends Notifier<EventLogsState> {
  static const int pageSize = 20;
  static const int _maxLogs = 500;

  @override
  EventLogsState build() {
    final isLive = ref.watch(isLiveBackendSessionProvider);
    if (isLive) return const EventLogsState(logs: []);
    return const EventLogsState(logs: _seedLogs);
  }

  bool get _isLive => ref.read(isLiveBackendSessionProvider);

  static const List<EventLogModel> _seedLogs = [
    EventLogModel(
      id: 'evt_01jfx06',
      projectId: 'prj_7k29xm',
      type: EventLogType.telemetry,
      sourceType: 'device',
      sourceName: 'ESP32-Greenhouse-01',
      message: 'temperature=27.4, soil_moisture=64 (MQTT)',
      tsLabel: '21:14:08.42',
      relativeLabel: '2m ago',
      activitySummary: 'ESP32-Greenhouse-01 connected via MQTT',
    ),
    EventLogModel(
      id: 'evt_01jfx05',
      projectId: 'prj_7k29xm',
      type: EventLogType.command,
      sourceType: 'user',
      sourceName: 'User',
      message: 'pump_status → true (via Dashboard)',
      tsLabel: '21:13:51.10',
      relativeLabel: '14m ago',
      activitySummary: 'Command sent: pump_status → ON',
    ),
    EventLogModel(
      id: 'evt_01jfx04',
      projectId: 'prj_7k29xm',
      type: EventLogType.automation,
      sourceType: 'automation',
      sourceName: 'Automation',
      message: 'Rule "Auto-Water Dry Soil" executed',
      tsLabel: '21:10:12.05',
      relativeLabel: '1h ago',
      activitySummary: "Automation 'High Temp Alert' triggered",
    ),
    EventLogModel(
      id: 'evt_01jfx03',
      projectId: 'prj_7k29xm',
      type: EventLogType.authFailure,
      sourceType: 'system',
      sourceName: 'dev_4a9c10',
      message: 'Invalid token from dev_4a9c10 (HTTP 401)',
      tsLabel: '21:08:44.89',
      relativeLabel: '2h ago',
      activitySummary: 'Auth rejected for dev_4a9c10 (HTTP 401)',
    ),
    EventLogModel(
      id: 'evt_01jfx02',
      projectId: 'prj_7k29xm',
      type: EventLogType.disconnected,
      sourceType: 'device',
      sourceName: 'ESP8266-PumpNode',
      message: 'ESP8266-PumpNode lost heartbeat',
      tsLabel: '19:14:02.18',
      relativeLabel: '3h ago',
      activitySummary: 'ESP8266-PumpNode disconnected',
    ),
    EventLogModel(
      id: 'evt_01jfx01',
      projectId: 'prj_7k29xm',
      type: EventLogType.connected,
      sourceType: 'device',
      sourceName: 'ESP32-Greenhouse-01',
      message: 'Authenticated session established (MQTT)',
      tsLabel: '19:02:19.04',
      relativeLabel: '3h ago',
      activitySummary: 'ESP32-Greenhouse-01 session established',
    ),
    EventLogModel(
      id: 'evt_w02',
      projectId: 'prj_4m82ab',
      type: EventLogType.telemetry,
      sourceType: 'device',
      sourceName: 'RP2040-Bench-Node',
      message: 'temperature=21.3, extractor_on=false (HTTP)',
      tsLabel: '21:12:04.11',
      relativeLabel: '42s ago',
      activitySummary: 'RP2040-Bench-Node telemetry received',
    ),
    EventLogModel(
      id: 'evt_w01',
      projectId: 'prj_4m82ab',
      type: EventLogType.connected,
      sourceType: 'device',
      sourceName: 'RP2040-Bench-Node',
      message: 'Authenticated session established (HTTP)',
      tsLabel: '20:40:18.02',
      relativeLabel: '32m ago',
      activitySummary: 'RP2040-Bench-Node connected via HTTP',
    ),
    EventLogModel(
      id: 'evt_s02',
      projectId: 'prj_9c15xy',
      type: EventLogType.telemetry,
      sourceType: 'device',
      sourceName: 'ESP32-Solar-01',
      message: 'temperature=29.1, battery=78% (MQTT)',
      tsLabel: '21:06:30.55',
      relativeLabel: '8m ago',
      activitySummary: 'ESP32-Solar-01 reported battery 78%',
    ),
    EventLogModel(
      id: 'evt_s01',
      projectId: 'prj_9c15xy',
      type: EventLogType.disconnected,
      sourceType: 'device',
      sourceName: 'ESP32-Solar-02',
      message: 'ESP32-Solar-02 missed keepalive interval',
      tsLabel: '20:51:12.40',
      relativeLabel: '23m ago',
      activitySummary: 'ESP32-Solar-02 disconnected',
    ),
  ];

  String _formatNowTs() {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    final cs = (now.millisecond ~/ 10).toString().padLeft(2, '0');
    return '$hh:$mm:$ss.$cs';
  }

  Future<void> fetchForProject(
    String projectId, {
    String? type,
    String? query,
  }) async {
    if (!_isLive) return;
    final cleanType = (type != null && type.trim().isNotEmpty) ? type.trim() : null;
    final cleanQuery =
        (query != null && query.trim().isNotEmpty) ? query.trim() : null;
    try {
      final res = await ref.read(dioClientProvider).get<Map<String, dynamic>>(
        '/projects/$projectId/logs',
        queryParameters: <String, dynamic>{
          'limit': pageSize,
          'type': ?cleanType,
          'q': ?cleanQuery,
        },
      );
      final raw = (res.data?['logs'] as List<dynamic>?) ?? const [];
      final loaded = raw
          .whereType<Map<String, dynamic>>()
          .map(eventLogFromJson)
          .toList();
      final nextCursor = res.data?['next_cursor'] as String?;
      final others = state.logs.where((l) => l.projectId != projectId).toList();
      final cursors = Map<String, String?>.from(state.nextCursorByProject)
        ..[projectId] = (nextCursor != null && nextCursor.isNotEmpty)
            ? nextCursor
            : null;
      state = state.copyWith(
        logs: [...loaded, ...others].take(_maxLogs).toList(),
        nextCursorByProject: cursors,
      );
    } catch (_) {
      // Keep current logs on transient failure.
    }
  }

  Future<void> loadMoreForProject(
    String projectId, {
    String? type,
    String? query,
  }) async {
    if (!_isLive || state.isLoadingMore(projectId)) return;
    final cursor = state.nextCursorFor(projectId);
    if (cursor == null || cursor.isEmpty) return;

    final cleanType = (type != null && type.trim().isNotEmpty) ? type.trim() : null;
    final cleanQuery =
        (query != null && query.trim().isNotEmpty) ? query.trim() : null;

    state = state.copyWith(
      loadingMoreProjects: {...state.loadingMoreProjects, projectId},
    );
    try {
      final res = await ref.read(dioClientProvider).get<Map<String, dynamic>>(
        '/projects/$projectId/logs',
        queryParameters: <String, dynamic>{
          'limit': pageSize,
          'cursor': cursor,
          'type': ?cleanType,
          'q': ?cleanQuery,
        },
      );
      final raw = (res.data?['logs'] as List<dynamic>?) ?? const [];
      final loaded = raw
          .whereType<Map<String, dynamic>>()
          .map(eventLogFromJson)
          .toList();
      final nextCursor = res.data?['next_cursor'] as String?;
      final existingIds = state.logs.map((l) => l.id).toSet();
      final deduped = loaded.where((l) => !existingIds.contains(l.id)).toList();
      final cursors = Map<String, String?>.from(state.nextCursorByProject)
        ..[projectId] = (nextCursor != null && nextCursor.isNotEmpty)
            ? nextCursor
            : null;
      state = state.copyWith(
        logs: [...state.logs, ...deduped].take(_maxLogs).toList(),
        nextCursorByProject: cursors,
      );
    } catch (_) {
      // Keep existing logs and cursor so user can retry.
    } finally {
      final nextLoading = Set<String>.from(state.loadingMoreProjects)
        ..remove(projectId);
      state = state.copyWith(loadingMoreProjects: nextLoading);
    }
  }

  void toggleLiveTail() {
    state = state.copyWith(liveTailEnabled: !state.liveTailEnabled);
  }

  void appendLog(EventLogModel log) {
    state = state.copyWith(logs: [log, ...state.logs].take(_maxLogs).toList());
  }

  /// Prepends a streamed `/ws/app` event log only when Live Tail is active.
  void appendLiveEvent(EventLogModel log) {
    if (!state.liveTailEnabled) return;
    if (state.logs.any((l) => l.id == log.id)) return;
    appendLog(log);
  }

  void appendSimple({
    required String projectId,
    required EventLogType type,
    required String sourceType,
    required String sourceName,
    required String message,
    String? activitySummary,
  }) {
    appendLog(
      EventLogModel(
        id: IdGenerator.shortId('evt', length: 7),
        projectId: projectId,
        type: type,
        sourceType: sourceType,
        sourceName: sourceName,
        message: message,
        tsLabel: _formatNowTs(),
        relativeLabel: 'Just now',
        activitySummary: activitySummary ?? message,
      ),
    );
  }
}

final eventLogsControllerProvider =
    NotifierProvider<EventLogsController, EventLogsState>(
  EventLogsController.new,
);
