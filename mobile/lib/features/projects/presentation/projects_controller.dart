import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/server_config.dart';
import '../../../core/config/server_health_controller.dart';
import '../../../core/network/api_sync.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/utils/id_generator.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/project_models.dart';

class ProjectsController extends Notifier<List<ProjectModel>> {
  @override
  List<ProjectModel> build() {
    final isLive = ref.watch(isLiveBackendSessionProvider);
    if (isLive) {
      Future.microtask(refreshFromBackend);
      return const [];
    }
    return _seedProjects;
  }

  bool get _isLive => ref.read(isLiveBackendSessionProvider);

  static const List<ProjectModel> _seedProjects = [
    ProjectModel(
      id: 'prj_7k29xm',
      name: 'Smart Greenhouse',
      description: 'Soil moisture, ambient temp, and auto-irrigation.',
      icon: ProjectIconKind.leaf,
      projectKey: ProjectKeyMeta(
        last4: '8f3a',
        scopes: ['telemetry:write', 'command:read'],
        revoked: false,
      ),
      settings: ProjectSettingsModel(
        allowedProtocols: {'mqtt', 'http', 'ws'},
        offlineTimeoutSec: 60,
      ),
      deviceCount: 3,
      onlineDeviceCount: 2,
      lastTelemetryAgo: '14s ago',
    ),
    ProjectModel(
      id: 'prj_4m82ab',
      name: 'Workshop Bench',
      description: 'Fume extractor relay and soldering power monitor.',
      icon: ProjectIconKind.wrench,
      projectKey: ProjectKeyMeta(
        last4: '4c1d',
        scopes: ['telemetry:write', 'command:read'],
        revoked: false,
      ),
      settings: ProjectSettingsModel(
        allowedProtocols: {'mqtt', 'http'},
        offlineTimeoutSec: 60,
      ),
      deviceCount: 2,
      onlineDeviceCount: 2,
      lastTelemetryAgo: '42s ago',
    ),
    ProjectModel(
      id: 'prj_9c15xy',
      name: 'Solar Shed',
      description: 'Battery inverter voltage and panel charge rate.',
      icon: ProjectIconKind.bolt,
      projectKey: ProjectKeyMeta(
        last4: '7b9e',
        scopes: ['telemetry:write', 'command:read'],
        revoked: false,
      ),
      settings: ProjectSettingsModel(
        allowedProtocols: {'mqtt', 'ws'},
        offlineTimeoutSec: 120,
      ),
      deviceCount: 2,
      onlineDeviceCount: 1,
      lastTelemetryAgo: '8m ago',
    ),
    ProjectModel(
      id: 'prj_2f61kp',
      name: 'Rooftop Weather',
      description: 'Barometric pressure, wind speed, and rain gauge.',
      icon: ProjectIconKind.weather,
      projectKey: ProjectKeyMeta(
        last4: '2e0a',
        scopes: ['telemetry:write', 'command:read'],
        revoked: false,
      ),
      settings: ProjectSettingsModel(
        allowedProtocols: {'http'},
        offlineTimeoutSec: 300,
      ),
      deviceCount: 1,
      onlineDeviceCount: 0,
      lastTelemetryAgo: '2d ago',
    ),
  ];

  ProjectModel? findById(String id) {
    for (final p in state) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> refreshFromBackend() async {
    if (!_isLive) return;
    final sw = Stopwatch()..start();
    try {
      final res =
          await ref.read(dioClientProvider).get<Map<String, dynamic>>('/projects');
      sw.stop();
      final raw = (res.data?['projects'] as List<dynamic>?) ?? const [];
      final loaded = raw
          .whereType<Map<String, dynamic>>()
          .map(projectFromJson)
          .toList();
      state = loaded;
      ref.read(serverHealthControllerProvider.notifier).markOnline(
            baseUrl: ref.read(serverConfigProvider).baseUrl,
            latencyMs: sw.elapsedMilliseconds,
          );
    } on DioException catch (e) {
      sw.stop();
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        ref.read(serverHealthControllerProvider.notifier).markOffline(
              baseUrl: ref.read(serverConfigProvider).baseUrl,
              errorMessage: 'Unable to reach ${ref.read(serverConfigProvider).displayHost}.',
            );
      }
    } catch (_) {
      // Keep existing state on transient errors.
    }
  }

  Future<ProjectModel> createProject({
    required String name,
    required String description,
    required ProjectIconKind icon,
    String? templateId,
  }) async {
    if (!_isLive) {
      final rawKey = IdGenerator.secretToken('jk_prj');
      final project = ProjectModel(
        id: IdGenerator.shortId('prj', length: 6),
        name: name.trim(),
        description: description.trim().isEmpty
            ? 'Cloud IoT monitoring project'
            : description.trim(),
        icon: icon,
        projectKey: ProjectKeyMeta(
          last4: IdGenerator.last4(rawKey),
          scopes: const ['telemetry:write', 'command:read'],
          revoked: false,
        ),
        settings: const ProjectSettingsModel(),
        deviceCount: 0,
        onlineDeviceCount: 0,
        lastTelemetryAgo: 'Just now',
      );
      state = [project, ...state];
      return project;
    }

    final payload = <String, dynamic>{
      'name': name.trim(),
      'description': description.trim(),
      'icon': icon.keyName,
      if (templateId != null && templateId.isNotEmpty) 'template_id': templateId,
    };
    final res = await ref
        .read(dioClientProvider)
        .post<Map<String, dynamic>>('/projects', data: payload);
    final projJson = res.data?['project'] as Map<String, dynamic>?;
    if (projJson == null) {
      throw StateError('Malformed create project response');
    }
    final created = projectFromJson(projJson);
    state = [created, ...state.where((p) => p.id != created.id)];
    return created;
  }

  Future<void> updateProject(
    String projectId, {
    String? name,
    String? description,
    ProjectSettingsModel? settings,
  }) async {
    if (_isLive) {
      final payload = <String, dynamic>{
        if (name != null) 'name': name.trim(),
        if (description != null) 'description': description.trim(),
        if (settings != null) ...{
          'allowed_protocols': settings.allowedProtocols.toList(),
          'offline_timeout_sec': settings.offlineTimeoutSec,
        },
      };
      final res = await ref.read(dioClientProvider).patch<Map<String, dynamic>>(
            '/projects/$projectId',
            data: payload,
          );
      if (res.data != null) {
        final updated = projectFromJson(res.data!);
        state = [
          for (final p in state)
            if (p.id == projectId) updated else p,
        ];
        return;
      }
    }

    state = [
      for (final p in state)
        if (p.id == projectId)
          p.copyWith(
            name: name,
            description: description,
            settings: settings,
          )
        else
          p,
    ];
  }

  /// Generates a fresh one-time `jk_prj_...` key and persists only `last4`.
  Future<String> rotateProjectKey(String projectId) async {
    if (_isLive) {
      final res = await ref
          .read(dioClientProvider)
          .post<Map<String, dynamic>>('/projects/$projectId/key/rotate');
      final rawKey = res.data?['project_key'] as String?;
      final last4 = res.data?['last4'] as String?;
      if (rawKey == null || last4 == null) {
        throw StateError('Malformed key rotation response');
      }
      state = [
        for (final p in state)
          if (p.id == projectId)
            p.copyWith(
              projectKey: p.projectKey.copyWith(last4: last4, revoked: false),
            )
          else
            p,
      ];
      return rawKey;
    }

    final rawKey = IdGenerator.secretToken('jk_prj');
    final last4 = IdGenerator.last4(rawKey);
    state = [
      for (final p in state)
        if (p.id == projectId)
          p.copyWith(
            projectKey: p.projectKey.copyWith(last4: last4, revoked: false),
          )
        else
          p,
    ];
    return rawKey;
  }

  void revokeProjectKey(String projectId) {
    state = [
      for (final p in state)
        if (p.id == projectId)
          p.copyWith(projectKey: p.projectKey.copyWith(revoked: true))
        else
          p,
    ];
  }

  void updateDeviceCounts(
    String projectId, {
    required int total,
    required int online,
  }) {
    state = [
      for (final p in state)
        if (p.id == projectId)
          p.copyWith(deviceCount: total, onlineDeviceCount: online)
        else
          p,
    ];
  }

  void touchTelemetry(String projectId, String lastTelemetryAgo) {
    state = [
      for (final p in state)
        if (p.id == projectId)
          p.copyWith(lastTelemetryAgo: lastTelemetryAgo)
        else
          p,
    ];
  }

  Future<void> deleteProject(String projectId) async {
    if (_isLive) {
      await ref.read(dioClientProvider).delete<void>('/projects/$projectId');
    }
    state = [
      for (final p in state)
        if (p.id != projectId) p,
    ];
  }
}

final projectsControllerProvider =
    NotifierProvider<ProjectsController, List<ProjectModel>>(
  ProjectsController.new,
);
