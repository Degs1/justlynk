import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/server_config.dart';
import '../../../core/config/server_health_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/glass_card.dart';
import '../data/auth_repository.dart';
import '../domain/auth_models.dart';

/// Server Selection screen matching `docs/stitch/server_selection/screen.png`.
/// Supports switching between Official Cloud and Self-Hosted instances before
/// or after login with live `GET /api/v1/server/info` testing.
class ServerSelectionScreen extends ConsumerStatefulWidget {
  const ServerSelectionScreen({super.key});

  @override
  ConsumerState<ServerSelectionScreen> createState() =>
      _ServerSelectionScreenState();
}

class _ServerSelectionScreenState extends ConsumerState<ServerSelectionScreen> {
  late DeploymentType _selectedMode;
  late final TextEditingController _urlController;
  bool _testing = false;
  bool _saving = false;
  bool _showAdvanced = false;
  ServerInfoResult? _lastInfo;
  String? _statusMessage;
  Color? _statusColor;
  String? _toastMessage;
  ServerReachability _cloudStatus = ServerReachability.checking;
  int? _cloudLatencyMs;

  @override
  void initState() {
    super.initState();
    final current = ref.read(serverConfigProvider);
    _selectedMode = current.deployment;
    _urlController = TextEditingController(
      text: current.deployment == DeploymentType.selfHosted
          ? current.baseUrl
          : 'https://iot.yourdomain.com',
    );
    _statusMessage = 'Tap Test Connection to verify /api/v1/server/info';
    Future.microtask(_probeOfficialCloud);
  }

  Future<void> _probeOfficialCloud() async {
    if (!mounted) return;
    setState(() => _cloudStatus = ServerReachability.checking);
    try {
      final info = await ref
          .read(authRepositoryProvider)
          .testServerConnection(ServerConfig.officialCloud.baseUrl);
      if (!mounted) return;
      setState(() {
        _cloudStatus = ServerReachability.online;
        _cloudLatencyMs = info.latencyMs;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cloudStatus = ServerReachability.offline;
        _cloudLatencyMs = null;
      });
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  String _resolvedMqttPreview() {
    if (_lastInfo?.mqttTlsUrl != null && _lastInfo!.mqttTlsUrl!.isNotEmpty) {
      return _lastInfo!.mqttTlsUrl!;
    }
    final uri = Uri.tryParse(_urlController.text.trim());
    final host = (uri != null && uri.host.isNotEmpty)
        ? uri.host
        : 'iot.yourdomain.com';
    return 'mqtts://$host:8883';
  }

  String _resolvedWsPreview() {
    if (_lastInfo?.wsAppUrl != null && _lastInfo!.wsAppUrl!.isNotEmpty) {
      return _lastInfo!.wsAppUrl!;
    }
    return '/ws/app';
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _statusMessage = 'Probing /api/v1/server/info...';
      _statusColor = context.jl.onSurfaceVariant;
    });

    try {
      final info = await ref
          .read(authRepositoryProvider)
          .testServerConnection(_urlController.text);
      if (!mounted) return;
      final uri = Uri.tryParse(_urlController.text.trim());
      final schemeLabel =
          uri?.scheme == 'https' ? 'TLS Valid' : 'Local HTTP (Debug)';
      setState(() {
        _lastInfo = info;
        _statusMessage =
            'Reachable · $schemeLabel · v${info.version} (${info.latencyMs} ms)';
        _statusColor = AppSemanticColors.successTint;
      });
      final normalized = _urlController.text.trim().replaceAll(RegExp(r'/+$'), '');
      if (normalized == ref.read(serverConfigProvider).baseUrl.trim()) {
        ref.read(serverHealthControllerProvider.notifier).markOnline(
              baseUrl: normalized,
              latencyMs: info.latencyMs,
              info: info,
            );
      }
    } on ServerCheckException catch (e) {
      if (!mounted) return;
      setState(() {
        _lastInfo = null;
        _statusMessage = e.message;
        _statusColor = e.isTlsWarning
            ? AppSemanticColors.warningTint
            : AppSemanticColors.errorTint;
      });
      final normalized = _urlController.text.trim().replaceAll(RegExp(r'/+$'), '');
      if (normalized == ref.read(serverConfigProvider).baseUrl.trim()) {
        ref.read(serverHealthControllerProvider.notifier).markOffline(
              baseUrl: normalized,
              errorMessage: e.message,
            );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _lastInfo = null;
        _statusMessage = 'Unable to verify server compatibility';
        _statusColor = AppSemanticColors.errorTint;
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _showConnectFailureDialog({
    required String host,
    required String message,
  }) async {
    if (!mounted) return;
    final retry = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final c = dialogCtx.jl;
        return AlertDialog(
          backgroundColor: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.lgAll,
            side: BorderSide(color: c.border),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 20,
                color: AppSemanticColors.errorTint,
              ),
              const SizedBox(width: AppSpacing.compact),
              Expanded(
                child: Text(
                  'Failed to Connect to Server',
                  style: JustLynkTypography.titleMd(c.onBackground),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                host,
                style: JustLynkTypography.monoSm(c.onSurface)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: AppSpacing.compact),
              Text(
                message,
                style: JustLynkTypography.bodySm(c.onSurfaceVariant),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(
                'Close',
                style: JustLynkTypography.labelMd(c.onSurfaceVariant),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.primary,
                foregroundColor: c.onPrimary,
                shape: RoundedRectangleBorder(borderRadius: AppRadii.baseAll),
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Retry'),
            ),
          ],
        );
      },
    );
    if (retry == true && mounted) {
      await _saveAndConnect();
    }
  }

  Future<void> _saveAndConnect() async {
    final notifier = ref.read(serverConfigProvider.notifier);
    final healthNotifier = ref.read(serverHealthControllerProvider.notifier);
    final isCloud = _selectedMode == DeploymentType.officialCloud;
    final rawUrl = isCloud
        ? ServerConfig.officialCloud.baseUrl
        : _urlController.text.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(rawUrl);

    if (!isCloud && (uri == null || !uri.hasScheme || uri.host.isEmpty)) {
      setState(() {
        _statusMessage = 'Enter a valid server URL before saving';
        _statusColor = AppSemanticColors.warningTint;
      });
      return;
    }

    setState(() => _saving = true);
    ServerInfoResult info;
    try {
      info = await ref
          .read(authRepositoryProvider)
          .testServerConnection(rawUrl);
    } on ServerCheckException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _lastInfo = null;
        if (isCloud) {
          _cloudStatus = ServerReachability.offline;
          _cloudLatencyMs = null;
        } else {
          _statusMessage = e.message;
          _statusColor = AppSemanticColors.errorTint;
        }
      });
      if (rawUrl == ref.read(serverConfigProvider).baseUrl.trim()) {
        healthNotifier.markOffline(baseUrl: rawUrl, errorMessage: e.message);
      }
      await _showConnectFailureDialog(
        host: uri?.host.isNotEmpty == true ? uri!.host : rawUrl,
        message: e.message,
      );
      return;
    } catch (_) {
      if (!mounted) return;
      const msg = 'Unable to reach server. Make sure the backend is online.';
      setState(() {
        _saving = false;
        _lastInfo = null;
        if (isCloud) {
          _cloudStatus = ServerReachability.offline;
          _cloudLatencyMs = null;
        } else {
          _statusMessage = msg;
          _statusColor = AppSemanticColors.errorTint;
        }
      });
      if (rawUrl == ref.read(serverConfigProvider).baseUrl.trim()) {
        healthNotifier.markOffline(baseUrl: rawUrl, errorMessage: msg);
      }
      await _showConnectFailureDialog(
        host: uri?.host.isNotEmpty == true ? uri!.host : rawUrl,
        message: msg,
      );
      return;
    }

    if (isCloud) {
      await notifier.save(
        ServerConfig.officialCloud.copyWith(
          version: info.version,
          googleClientId: info.googleClientId,
          wsAppUrl: info.wsAppUrl,
          mqttUrl: info.mqttTlsUrl,
          wsDeviceUrl: info.wsDeviceUrl,
        ),
      );
      if (!mounted) return;
      setState(() {
        _cloudStatus = ServerReachability.online;
        _cloudLatencyMs = info.latencyMs;
        _saving = false;
        _toastMessage = 'Connected (${info.latencyMs} ms)';
      });
    } else {
      await notifier.save(
        ServerConfig(
          name: info.name,
          baseUrl: rawUrl,
          deployment: DeploymentType.selfHosted,
          version: info.version,
          googleClientId: info.googleClientId,
          wsAppUrl: info.wsAppUrl,
          mqttUrl: info.mqttTlsUrl,
          wsDeviceUrl: info.wsDeviceUrl,
        ),
      );
      if (!mounted) return;
      setState(() {
        _lastInfo = info;
        _statusMessage = 'Reachable · v${info.version} (${info.latencyMs} ms)';
        _statusColor = AppSemanticColors.successTint;
        _saving = false;
        _toastMessage = 'Connected to ${uri!.host} (${info.latencyMs} ms)';
      });
    }

    healthNotifier.markOnline(
      baseUrl: rawUrl,
      latencyMs: info.latencyMs,
      info: info,
    );

    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/sign-in');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final pad = MediaQuery.viewPaddingOf(context);
    final isCloud = _selectedMode == DeploymentType.officialCloud;
    final effectiveStatusColor = _statusColor ?? c.onSurfaceVariant;

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          // Focused Top Bar
          Container(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              pad.top + AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: c.background.withValues(alpha: 0.92),
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: Row(
              children: [
                AppIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/sign-in');
                    }
                  },
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Server Selection',
                  style: JustLynkTypography.headlineMd(c.onBackground),
                ),
              ],
            ),
          ),

          // Scrollable Body
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (_toastMessage != null) ...[
                  GlassCard(
                    borderRadius: AppRadii.baseAll,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.compact,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _toastMessage!,
                            style: JustLynkTypography.bodySm(c.onSurface),
                          ),
                        ),
                        Text(
                          'OK',
                          style: JustLynkTypography.monoSm(
                            AppSemanticColors.successTint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Text(
                  'Choose where your projects, devices, and telemetry are hosted.',
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.md),

                // Option 1: Official Cloud
                GlassCard(
                  enableBlur: false,
                  borderColor: isCloud ? c.primary : c.glassBorder,
                  onTap: () => setState(
                    () => _selectedMode = DeploymentType.officialCloud,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: _RadioCircle(selected: isCloud),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.cloud_done_outlined,
                              size: 20,
                              color: c.onSurface,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.compact),
                          Expanded(
                            child: Text(
                              'JustLynk Official\nCloud',
                              style: JustLynkTypography.titleMd(c.onSurface),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.compact),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.compact,
                              vertical: AppSpacing.micro,
                            ),
                            decoration: BoxDecoration(
                              color: c.primary,
                              borderRadius: AppRadii.fullAll,
                            ),
                            child: Text(
                              'Recommended',
                              style: JustLynkTypography.labelSm(c.onPrimary)
                                  .copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Managed cloud infrastructure with MQTT, HTTP, and WebSocket ready out of the box.',
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Divider(height: 1, color: c.border),
                      const SizedBox(height: AppSpacing.compact),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: serverDotColor(_cloudStatus),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.compact),
                          Text(
                            switch (_cloudStatus) {
                              ServerReachability.online =>
                                'Operational · ${_cloudLatencyMs ?? '--'} ms',
                              ServerReachability.offline =>
                                'Unreachable · Offline',
                              ServerReachability.checking =>
                                'Checking status...',
                            },
                            style: JustLynkTypography.bodySm(
                              _cloudStatus == ServerReachability.offline
                                  ? AppSemanticColors.errorTint
                                  : c.onSurface,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'api.justlynk.cloud',
                            style: JustLynkTypography.monoSm(
                              c.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // Option 2: Self-Hosted Server
                GlassCard(
                  enableBlur: false,
                  borderColor: !isCloud ? c.primary : c.glassBorder,
                  onTap: () => setState(
                    () => _selectedMode = DeploymentType.selfHosted,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _RadioCircle(selected: !isCloud),
                          const SizedBox(width: AppSpacing.sm),
                          Icon(
                            Icons.dns_outlined,
                            size: 20,
                            color: c.onSurface,
                          ),
                          const SizedBox(width: AppSpacing.compact),
                          Expanded(
                            child: Text(
                              'Self-Hosted Server',
                              style: JustLynkTypography.titleMd(c.onSurface),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.compact),
                      Text(
                        'Connect to your own Go + MongoDB JustLynk instance.',
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                      if (!isCloud) ...[
                        const SizedBox(height: AppSpacing.md),
                        Divider(height: 1, color: c.border),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Server URL',
                          style: JustLynkTypography.labelMd(c.onSurface),
                        ),
                        const SizedBox(height: AppSpacing.micro),
                        TextField(
                          controller: _urlController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          style: JustLynkTypography.monoSm(c.onSurface),
                          decoration: InputDecoration(
                            hintText: 'https://iot.yourdomain.com',
                            hintStyle: JustLynkTypography.monoSm(
                              c.textMuted,
                            ),
                            filled: true,
                            fillColor: c.surface,
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              size: 18,
                              color: AppSemanticColors.successTint,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 12,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: AppRadii.baseAll,
                              borderSide: BorderSide(color: c.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: AppRadii.baseAll,
                              borderSide: BorderSide(color: c.primary),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SecondaryButton(
                          label: _testing
                              ? 'Testing Connection...'
                              : 'Test Connection',
                          leadingIcon: Icons.network_check_rounded,
                          onPressed: _testing ? null : _testConnection,
                        ),
                        const SizedBox(height: AppSpacing.compact),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.compact,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: AppRadii.baseAll,
                            border: Border.all(color: c.border),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: effectiveStatusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.compact),
                              Expanded(
                                child: Text(
                                  _statusMessage ?? '',
                                  style: JustLynkTypography.monoSm(
                                    effectiveStatusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.compact),
                        // Expandable Advanced Protocol Endpoints
                        Container(
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: AppRadii.baseAll,
                            border: Border.all(color: c.border),
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                borderRadius: AppRadii.baseAll,
                                onTap: () => setState(
                                  () => _showAdvanced = !_showAdvanced,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: AppSpacing.compact,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Advanced Protocol Endpoints',
                                          style: JustLynkTypography.labelSm(
                                            c.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        _showAdvanced
                                            ? Icons.expand_less_rounded
                                            : Icons.expand_more_rounded,
                                        size: 18,
                                        color: c.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (_showAdvanced)
                                Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.sm,
                                    AppSpacing.compact,
                                    AppSpacing.sm,
                                    AppSpacing.sm,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      top: BorderSide(color: c.border),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      _EndpointRow(
                                        label: 'MQTT Broker (TLS)',
                                        value: _resolvedMqttPreview(),
                                      ),
                                      const SizedBox(height: AppSpacing.compact),
                                      _EndpointRow(
                                        label: 'WebSocket Stream',
                                        value: _resolvedWsPreview(),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Sticky Bottom Action Bar
          Container(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              (pad.bottom > 0 ? pad.bottom : AppSpacing.sm) + AppSpacing.micro,
            ),
            decoration: BoxDecoration(
              color: c.background.withValues(alpha: 0.94),
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: PrimaryButton(
              label: 'Save & Connect Server',
              isLoading: _saving,
              onPressed: _saving ? null : _saveAndConnect,
            ),
          ),
        ],
      ),
    );
  }
}

class _RadioCircle extends StatelessWidget {
  const _RadioCircle({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? c.primary : c.onSurfaceVariant,
          width: 2,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: c.primary,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}

class _EndpointRow extends StatelessWidget {
  const _EndpointRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Row(
      children: [
        Text(label, style: JustLynkTypography.labelSm(c.onSurfaceVariant)),
        const SizedBox(width: AppSpacing.compact),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: JustLynkTypography.monoSm(c.onSurface),
          ),
        ),
      ],
    );
  }
}
