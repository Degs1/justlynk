import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/automations/presentation/automations_controller.dart';
import '../../features/dashboard/presentation/dashboard_controller.dart';
import '../../features/devices/presentation/devices_controller.dart';
import '../../features/logs/presentation/event_logs_controller.dart';
import '../../features/variables/presentation/variables_controller.dart';
import '../config/server_health_controller.dart';
import '../realtime/realtime_controller.dart';

/// Coordinates parallel hydration of all project-scoped resources + `/ws/app` stream.
class LiveSyncCoordinator {
  LiveSyncCoordinator(this.ref);

  final Ref ref;
  final Set<String> _syncedProjects = {};

  Future<void> syncProject(String projectId, {bool force = false}) async {
    if (!ref.read(isLiveBackendSessionProvider)) return;
    if (!force && _syncedProjects.contains(projectId)) {
      await ref
          .read(realtimeControllerProvider.notifier)
          .attachProjectStream(projectId);
      return;
    }
    _syncedProjects.add(projectId);

    await Future.wait([
      ref.read(serverHealthControllerProvider.notifier).checkServer(),
      ref.read(variablesControllerProvider.notifier).fetchForProject(projectId),
      ref.read(devicesControllerProvider.notifier).fetchForProject(projectId),
      ref.read(dashboardControllerProvider.notifier).fetchForProject(projectId),
      ref.read(eventLogsControllerProvider.notifier).fetchForProject(projectId),
      ref
          .read(automationsControllerProvider.notifier)
          .fetchForProject(projectId),
      ref
          .read(realtimeControllerProvider.notifier)
          .attachProjectStream(projectId),
    ]);
  }
}

final liveSyncProvider = Provider<LiveSyncCoordinator>((ref) {
  ref.watch(isLiveBackendSessionProvider);
  return LiveSyncCoordinator(ref);
});
