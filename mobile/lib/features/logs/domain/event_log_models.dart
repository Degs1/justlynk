import 'package:flutter/foundation.dart';

/// Enum values match `DB_SCHEMA.md` §9 (`event_logs.type`) verbatim.
enum EventLogType {
  connected('connected', 'CONNECTED', 'Connected'),
  disconnected('disconnected', 'DISCONNECTED', 'Disconnected'),
  telemetry('telemetry', 'TELEMETRY', 'Telemetry'),
  command('command', 'COMMAND', 'Command'),
  automation('automation', 'AUTOMATION', 'Automation'),
  authFailure('auth_failure', 'AUTH_FAIL', 'Auth Fail'),
  error('error', 'ERROR', 'Error');

  const EventLogType(this.apiValue, this.badgeLabel, this.filterLabel);

  final String apiValue;
  final String badgeLabel;
  final String filterLabel;

  bool get isErrorSeverity =>
      this == EventLogType.authFailure || this == EventLogType.error;

  static EventLogType fromApi(String raw) {
    for (final t in EventLogType.values) {
      if (t.apiValue == raw) return t;
    }
    return EventLogType.telemetry;
  }
}

@immutable
class EventLogModel {
  const EventLogModel({
    required this.id,
    required this.projectId,
    required this.type,
    required this.sourceType,
    required this.sourceName,
    required this.message,
    required this.tsLabel,
    required this.relativeLabel,
    required this.activitySummary,
  });

  /// Readable ID prefixed with `evt_` per `DB_SCHEMA.md`.
  final String id;
  final String projectId;
  final EventLogType type;

  /// One of `device` | `user` | `automation` | `system`.
  final String sourceType;
  final String sourceName;
  final String message;
  final String tsLabel;
  final String relativeLabel;
  final String activitySummary;
}
