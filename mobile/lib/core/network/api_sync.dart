import 'package:dio/dio.dart';

import '../../features/automations/domain/automation_models.dart';
import '../../features/dashboard/domain/dashboard_models.dart';
import '../../features/devices/domain/device_models.dart';
import '../../features/logs/domain/event_log_models.dart';
import '../../features/projects/domain/project_models.dart';
import '../../features/variables/domain/variable_models.dart';

/// Extracts a human-readable message from a backend `API_CONTRACT.md` error envelope.
String extractApiError(Object error, {String fallback = 'Request failed'}) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      final errObj = data['error'];
      if (errObj is Map<String, dynamic>) {
        final msg = errObj['message'] as String?;
        if (msg != null && msg.trim().isNotEmpty) return msg.trim();
      }
    }
    if (error.message != null && error.message!.trim().isNotEmpty) {
      return error.message!.trim();
    }
  }
  final text = error.toString().trim();
  if (text.isNotEmpty) return text;
  return fallback;
}

/// Extracts the backend `error.code` string (e.g. `DEVICE_OFFLINE`) when present.
String? extractApiErrorCode(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      final errObj = data['error'];
      if (errObj is Map<String, dynamic>) {
        final code = errObj['code'] as String?;
        if (code != null && code.trim().isNotEmpty) return code.trim();
      }
    }
  }
  return null;
}

String formatRelativeTime(String? isoTs, {String fallback = 'Never seen'}) {
  if (isoTs == null || isoTs.trim().isEmpty) return fallback;
  final parsed = DateTime.tryParse(isoTs);
  if (parsed == null) return fallback;
  final diff = DateTime.now().toUtc().difference(parsed.toUtc());
  if (diff.isNegative || diff.inSeconds < 5) return 'Just now';
  if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

String formatClockTs(String? isoTs) {
  final dt = (isoTs != null ? DateTime.tryParse(isoTs) : null)?.toLocal() ??
      DateTime.now();
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  final ss = dt.second.toString().padLeft(2, '0');
  final cs = (dt.millisecond ~/ 10).toString().padLeft(2, '0');
  return '$hh:$mm:$ss.$cs';
}

String formatShortClock(String? isoTs) {
  final dt = (isoTs != null ? DateTime.tryParse(isoTs) : null)?.toLocal() ??
      DateTime.now();
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

dynamic coerceJsonValueForBackend(VariableDataType dataType, String raw) {
  final trimmed = raw.trim();
  return switch (dataType) {
    VariableDataType.float => double.tryParse(trimmed) ?? 0.0,
    VariableDataType.integer =>
      int.tryParse(trimmed) ?? double.tryParse(trimmed)?.round() ?? 0,
    VariableDataType.boolean =>
      trimmed.toLowerCase() == 'true' || trimmed == '1' || trimmed.toLowerCase() == 'on',
    VariableDataType.string => trimmed,
  };
}

dynamic coerceDynamicThreshold(String raw) {
  final trimmed = raw.trim();
  final lower = trimmed.toLowerCase();
  if (lower == 'true') return true;
  if (lower == 'false') return false;
  final asInt = int.tryParse(trimmed);
  if (asInt != null) return asInt;
  final asDouble = double.tryParse(trimmed);
  if (asDouble != null) return asDouble;
  return trimmed;
}

ProjectIconKind parseProjectIcon(String? raw) {
  for (final kind in ProjectIconKind.values) {
    if (kind.keyName == raw) return kind;
  }
  return ProjectIconKind.chip;
}

ProjectModel projectFromJson(Map<String, dynamic> json) {
  final keyJson = (json['project_key'] as Map<String, dynamic>?) ?? const {};
  final settingsJson = (json['settings'] as Map<String, dynamic>?) ?? const {};
  final rawScopes = (keyJson['scopes'] as List<dynamic>?) ?? const [];
  final rawProtocols =
      (settingsJson['allowed_protocols'] as List<dynamic>?) ?? const [];

  return ProjectModel(
    id: (json['id'] as String?) ?? '',
    name: (json['name'] as String?) ?? 'Untitled Project',
    description: (json['description'] as String?) ?? '',
    icon: parseProjectIcon(json['icon'] as String?),
    projectKey: ProjectKeyMeta(
      last4: (keyJson['last4'] as String?) ?? '0000',
      scopes: rawScopes.isEmpty
          ? const ['telemetry:write', 'command:read']
          : rawScopes.map((e) => e.toString()).toList(),
      revoked: (keyJson['revoked'] as bool?) ?? false,
    ),
    settings: ProjectSettingsModel(
      allowedProtocols: rawProtocols.isEmpty
          ? const {'mqtt', 'http', 'ws'}
          : rawProtocols.map((e) => e.toString().toLowerCase()).toSet(),
      offlineTimeoutSec: (settingsJson['offline_timeout_sec'] as num?)?.toInt() ?? 60,
    ),
    deviceCount: (json['device_count'] as num?)?.toInt() ?? 0,
    onlineDeviceCount: (json['online_device_count'] as num?)?.toInt() ?? 0,
    lastTelemetryAgo: formatRelativeTime(
      json['last_telemetry_at'] as String?,
      fallback: 'No telemetry yet',
    ),
  );
}

DeviceModel deviceFromJson(Map<String, dynamic> json) {
  final statusRaw = ((json['status'] as String?) ?? 'offline').toLowerCase();
  final activeProto = (json['active_protocol'] as String?)?.trim();
  return DeviceModel(
    id: (json['id'] as String?) ?? '',
    projectId: (json['project_id'] as String?) ?? '',
    name: (json['name'] as String?) ?? 'Device',
    hardwareTag: (json['hardware_tag'] as String?) ?? 'ESP32',
    secretLast4: (json['secret_last4'] as String?) ?? '0000',
    status: statusRaw == 'online' ? DeviceStatus.online : DeviceStatus.offline,
    activeProtocol: (activeProto != null && activeProto.isNotEmpty)
        ? activeProto.toLowerCase()
        : 'mqtt',
    lastSeenAgo: formatRelativeTime(
      json['last_seen_at'] as String?,
      fallback: 'Never seen',
    ),
  );
}

VariableDataType _parseVarDataType(String? raw) {
  for (final t in VariableDataType.values) {
    if (t.apiValue == raw) return t;
  }
  return VariableDataType.float;
}

VariableAccessMode _parseVarAccessMode(String? raw) {
  for (final m in VariableAccessMode.values) {
    if (m.apiValue == raw) return m;
  }
  return VariableAccessMode.rw;
}

VariableModel variableFromJson(
  Map<String, dynamic> json, {
  int linkedWidgetsCount = 0,
}) {
  return VariableModel(
    id: (json['id'] as String?) ?? '',
    projectId: (json['project_id'] as String?) ?? '',
    identifier: (json['identifier'] as String?) ?? '',
    label: (json['label'] as String?) ?? (json['identifier'] as String? ?? ''),
    dataType: _parseVarDataType(json['data_type'] as String?),
    accessMode: _parseVarAccessMode(json['access_mode'] as String?),
    unit: (json['unit'] as String?) ?? '',
    defaultValue: json['default_value']?.toString() ?? '',
    currentValue: json['current_value']?.toString() ?? '',
    linkedWidgetsCount: linkedWidgetsCount,
    updatedAgo: formatRelativeTime(
      json['updated_at'] as String?,
      fallback: 'Just now',
    ),
  );
}

DashboardModel dashboardFromJson(Map<String, dynamic> json) {
  final rawWidgets = (json['widgets'] as List<dynamic>?) ?? const [];
  final widgets = <DashboardWidgetModel>[];
  for (final item in rawWidgets) {
    if (item is! Map<String, dynamic>) continue;
    final layoutJson = (item['layout'] as Map<String, dynamic>?) ?? const {};
    final configJson = (item['config'] as Map<String, dynamic>?) ?? const {};
    widgets.add(
      DashboardWidgetModel(
        id: (item['id'] as String?) ?? '',
        type: WidgetType.fromApi((item['type'] as String?) ?? 'value'),
        label: (item['label'] as String?) ?? '',
        variableId: (item['variable_id'] as String?) ?? '',
        variableKey: (item['variable_key'] as String?) ?? '',
        layout: WidgetLayout(
          x: (layoutJson['x'] as num?)?.toInt() ?? 0,
          y: (layoutJson['y'] as num?)?.toInt() ?? 0,
          w: ((layoutJson['w'] as num?)?.toInt() ?? 1).clamp(1, 2),
          h: ((layoutJson['h'] as num?)?.toInt() ?? 1).clamp(1, 2),
        ),
        config: Map<String, dynamic>.from(configJson),
      ),
    );
  }
  return DashboardModel(
    id: (json['id'] as String?) ?? '',
    projectId: (json['project_id'] as String?) ?? '',
    gridColumns: (json['grid_columns'] as num?)?.toInt() ?? 2,
    widgets: widgets,
  );
}

Map<String, dynamic> dashboardWidgetToJson(DashboardWidgetModel w) => {
      'id': w.id,
      'type': w.type.apiValue,
      'label': w.label,
      'variable_id': w.variableId,
      'variable_key': w.variableKey,
      'layout': {
        'x': w.layout.x,
        'y': w.layout.y,
        'w': w.layout.w.clamp(1, 2),
        'h': w.layout.h.clamp(1, 2),
      },
      if (w.config.isNotEmpty) 'config': w.config,
    };

EventLogModel eventLogFromJson(Map<String, dynamic> json) {
  final tsRaw = json['ts'] as String?;
  final msg = (json['message'] as String?) ?? '';
  return EventLogModel(
    id: (json['id'] as String?) ?? '',
    projectId: (json['project_id'] as String?) ?? '',
    type: EventLogType.fromApi((json['type'] as String?) ?? 'telemetry'),
    sourceType: (json['source_type'] as String?) ?? 'system',
    sourceName: (json['source_name'] as String?) ?? 'System',
    message: msg,
    tsLabel: formatClockTs(tsRaw),
    relativeLabel: formatRelativeTime(tsRaw, fallback: 'Just now'),
    activitySummary: msg,
  );
}

ConditionOperator _parseConditionOp(String? raw) {
  for (final op in ConditionOperator.values) {
    if (op.apiValue == raw) return op;
  }
  return ConditionOperator.lt;
}

AutomationModel automationFromJson(Map<String, dynamic> json) {
  final tJson = (json['trigger'] as Map<String, dynamic>?) ?? const {};
  final rawType = (tJson['type'] as String?) ?? 'variable_condition';
  final trigger = AutomationTrigger(
    type: rawType == 'device_status'
        ? AutomationTriggerType.deviceStatus
        : AutomationTriggerType.variableCondition,
    variableKey: (tJson['variable_key'] as String?) ?? '',
    operator: _parseConditionOp(tJson['operator'] as String?),
    threshold: tJson['threshold']?.toString() ?? '0',
    deviceId: (tJson['device_id'] as String?) ?? '',
    deviceName: (tJson['device_id'] as String?) ?? 'Any device',
    deviceStatus: (tJson['status'] as String?) ?? 'offline',
    durationSec: (tJson['duration_sec'] as num?)?.toInt() ?? 0,
  );

  final rawActions = (json['actions'] as List<dynamic>?) ?? const [];
  final actions = <AutomationAction>[];
  for (final item in rawActions) {
    if (item is! Map<String, dynamic>) continue;
    final aType = (item['type'] as String?) ?? 'set_variable';
    actions.add(
      AutomationAction(
        type: aType == 'push_notification'
            ? AutomationActionType.pushNotification
            : AutomationActionType.setVariable,
        variableKey: (item['variable_key'] as String?) ?? '',
        value: item['value']?.toString() ?? '',
        notificationMessage: (item['message'] as String?) ?? '',
      ),
    );
  }

  final lastTriggeredRaw = json['last_triggered_at'] as String?;
  return AutomationModel(
    id: (json['id'] as String?) ?? '',
    projectId: (json['project_id'] as String?) ?? '',
    name: (json['name'] as String?) ?? 'Rule',
    enabled: (json['enabled'] as bool?) ?? true,
    cooldownSec: (json['cooldown_sec'] as num?)?.toInt() ?? 300,
    trigger: trigger,
    actions: actions,
    runCount: (json['run_count'] as num?)?.toInt() ?? 0,
    lastTriggeredLabel: lastTriggeredRaw != null && lastTriggeredRaw.isNotEmpty
        ? formatRelativeTime(lastTriggeredRaw, fallback: 'Just now')
        : null,
  );
}

Map<String, dynamic> automationToJson(AutomationModel rule) {
  final triggerMap = rule.trigger.type == AutomationTriggerType.variableCondition
      ? {
          'type': 'variable_condition',
          'variable_key': rule.trigger.variableKey,
          'operator': rule.trigger.operator.apiValue,
          'threshold': coerceDynamicThreshold(rule.trigger.threshold),
        }
      : {
          'type': 'device_status',
          if (rule.trigger.deviceId.isNotEmpty &&
              rule.trigger.deviceId != 'dev_default')
            'device_id': rule.trigger.deviceId,
          'status': rule.trigger.deviceStatus,
          'duration_sec': rule.trigger.durationSec,
        };

  final actionList = rule.actions
      .map((a) => a.type == AutomationActionType.setVariable
          ? {
              'type': 'set_variable',
              'variable_key': a.variableKey,
              'value': coerceDynamicThreshold(a.value),
            }
          : {
              'type': 'push_notification',
              'message': a.notificationMessage.trim(),
            })
      .toList();

  return {
    'name': rule.name,
    'enabled': rule.enabled,
    'cooldown_sec': rule.cooldownSec.clamp(10, 86400),
    'trigger': triggerMap,
    'actions': actionList,
  };
}
