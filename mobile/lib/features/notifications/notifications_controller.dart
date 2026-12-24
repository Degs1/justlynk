import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logs/domain/event_log_models.dart';
import '../logs/presentation/event_logs_controller.dart';
import '../projects/presentation/projects_controller.dart';

@immutable
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.projectId,
    required this.projectName,
    required this.type,
    required this.title,
    required this.message,
    required this.timeLabel,
    required this.isUnread,
  });

  final String id;
  final String projectId;
  final String projectName;
  final EventLogType type;
  final String title;
  final String message;
  final String timeLabel;
  final bool isUnread;
}

class NotificationsReadController extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void markRead(String id) {
    if (state.contains(id)) return;
    state = {...state, id};
  }

  void markAllRead(Iterable<String> ids) {
    final next = {...state, ...ids};
    if (next.length != state.length) {
      state = next;
    }
  }
}

final notificationsReadProvider =
    NotifierProvider<NotificationsReadController, Set<String>>(
  NotificationsReadController.new,
);

String _titleForEvent(EventLogType type) {
  return switch (type) {
    EventLogType.automation => 'Automation Triggered',
    EventLogType.disconnected => 'Device Disconnected',
    EventLogType.authFailure => 'Authentication Rejected',
    EventLogType.error => 'System Error',
    EventLogType.connected => 'Device Connected',
    EventLogType.command => 'Command Dispatched',
    EventLogType.telemetry => 'Telemetry Update',
  };
}

/// Derives live in-app notifications from `eventLogsControllerProvider`
/// (prioritizing alerts, automations, connection events, and commands).
final notificationsListProvider = Provider<List<NotificationItem>>((ref) {
  final logs = ref.watch(eventLogsControllerProvider).logs;
  final projects = ref.watch(projectsControllerProvider);
  final readIds = ref.watch(notificationsReadProvider);

  final projectNames = <String, String>{
    for (final p in projects) p.id: p.name,
  };

  final candidates = logs.where((l) => l.type != EventLogType.telemetry).toList();
  final source = candidates.isNotEmpty ? candidates : logs;

  return source.take(25).map((log) {
    return NotificationItem(
      id: log.id,
      projectId: log.projectId,
      projectName: projectNames[log.projectId] ?? log.projectId,
      type: log.type,
      title: _titleForEvent(log.type),
      message: log.message,
      timeLabel: log.relativeLabel,
      isUnread: !readIds.contains(log.id),
    );
  }).toList();
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final items = ref.watch(notificationsListProvider);
  return items.where((i) => i.isUnread).length;
});
