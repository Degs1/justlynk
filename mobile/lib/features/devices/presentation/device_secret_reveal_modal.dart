import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/server_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../domain/device_models.dart';

/// Non-dismissible One-Time Device Secret Reveal modal matching
/// `docs/stitch/register_device_secret_reveal/screen.png`.
Future<void> showDeviceSecretRevealModal(
  BuildContext context, {
  required String projectId,
  required OneTimeDeviceSecret result,
}) {
  return showJustLynkSheet<void>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => DeviceSecretRevealModal(
      projectId: projectId,
      result: result,
    ),
  );
}

class DeviceSecretRevealModal extends ConsumerStatefulWidget {
  const DeviceSecretRevealModal({
    super.key,
    required this.projectId,
    required this.result,
  });

  final String projectId;
  final OneTimeDeviceSecret result;

  @override
  ConsumerState<DeviceSecretRevealModal> createState() =>
      _DeviceSecretRevealModalState();
}

enum _QuickProtocol { mqtt, http, ws }

class _DeviceSecretRevealModalState
    extends ConsumerState<DeviceSecretRevealModal> {
  _QuickProtocol _protocol = _QuickProtocol.mqtt;
  bool _confirmedSaved = false;

  String _configText(ServerConfig server) {
    final pid = widget.projectId;
    final did = widget.result.device.id;
    final secret = widget.result.rawSecret;
    return switch (_protocol) {
      _QuickProtocol.mqtt =>
        'Host: ${server.mqttUrl ?? 'mqtts://mqtt.justlynk.cloud:8883'}\n'
            'User: $did\n'
            'Pass: $secret\n'
            'Pub:  justlynk/$pid/$did/telemetry\n'
            'Sub:  justlynk/$pid/$did/command',
      _QuickProtocol.http =>
        'POST ${server.apiBaseUrl}/ingest/telemetry\n'
            'X-Device-ID: $did\n'
            'X-Device-Secret: $secret',
      _QuickProtocol.ws =>
        'URL: ${server.resolvedWsDeviceUrl}\n'
            'X-Device-ID: $did\n'
            'X-Device-Secret: $secret',
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final server = ref.watch(serverConfigProvider);
    final device = widget.result.device;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Shield success emblem
          Center(
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppSemanticColors.success.withValues(alpha: 0.16),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppSemanticColors.successTint.withValues(alpha: 0.55),
                ),
              ),
              child: const Icon(
                Icons.verified_user_outlined,
                size: 26,
                color: AppSemanticColors.successTint,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Device Registered',
            textAlign: TextAlign.center,
            style: JustLynkTypography.headlineMd(c.onBackground),
          ),
          const SizedBox(height: AppSpacing.micro),
          Text.rich(
            TextSpan(
              style: JustLynkTypography.bodySm(c.onSurfaceVariant),
              children: [
                TextSpan(
                  text: device.name,
                  style: JustLynkTypography.bodySm(c.onSurface)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
                const TextSpan(text: ' is ready to connect.'),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),

          // Amber warning banner
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppSemanticColors.warning.withValues(alpha: 0.10),
              borderRadius: AppRadii.baseAll,
              border: Border.all(
                color: AppSemanticColors.warningTint.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppSemanticColors.warningTint,
                ),
                const SizedBox(width: AppSpacing.compact),
                Expanded(
                  child: Text(
                    'Save your Device Secret now. For security, it will never be shown again after you close this screen.',
                    style: JustLynkTypography.bodySm(c.onSurface),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Credential rows
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadii.mdAll,
              border: Border.all(color: c.border),
            ),
            child: Column(
              children: [
                _CopyCredentialRow(
                  label: 'Project ID',
                  value: widget.projectId,
                ),
                Divider(height: 16, color: c.border),
                _CopyCredentialRow(
                  label: 'Device ID',
                  value: device.id,
                ),
                Divider(height: 16, color: c.border),
                _CopyCredentialRow(
                  label: 'Device Secret · One-time reveal',
                  value: widget.result.rawSecret,
                  highlight: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Quick connect protocol snippet switcher
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadii.mdAll,
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    for (final (proto, label) in [
                      (_QuickProtocol.mqtt, 'MQTT'),
                      (_QuickProtocol.http, 'HTTP'),
                      (_QuickProtocol.ws, 'WebSocket'),
                    ]) ...[
                      InkWell(
                        borderRadius: AppRadii.fullAll,
                        onTap: () => setState(() => _protocol = proto),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _protocol == proto
                                ? c.primary
                                : Colors.transparent,
                            borderRadius: AppRadii.fullAll,
                          ),
                          child: Text(
                            label,
                            style: JustLynkTypography.labelSm(
                              _protocol == proto
                                  ? c.onPrimary
                                  : c.onSurfaceVariant,
                            ).copyWith(
                              fontWeight: _protocol == proto
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                    ],
                    const Spacer(),
                    InkWell(
                      borderRadius: AppRadii.smAll,
                      onTap: () => copyWithFeedback(
                        context,
                        _configText(server),
                        label: '${_protocol.name.toUpperCase()} config copied',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.copy_rounded,
                              size: 13,
                              color: c.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Copy Config',
                              style: JustLynkTypography.labelSm(
                                c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.compact),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: c.background,
                    borderRadius: AppRadii.baseAll,
                    border: Border.all(color: c.border),
                  ),
                  child: SelectableText(
                    _configText(server),
                    style: JustLynkTypography.monoSm(c.onSurface),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Mandatory acknowledgment checkbox
          InkWell(
            borderRadius: AppRadii.smAll,
            onTap: () => setState(() => _confirmedSaved = !_confirmedSaved),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Checkbox(
                    value: _confirmedSaved,
                    activeColor: c.primary,
                    checkColor: c.onPrimary,
                    side: BorderSide(color: c.border, width: 1.5),
                    onChanged: (v) =>
                        setState(() => _confirmedSaved = v ?? false),
                  ),
                  Expanded(
                    child: Text(
                      'I have saved this device secret securely.',
                      style: JustLynkTypography.bodySm(c.onSurface),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.compact),

          PrimaryButton(
            label: 'Done',
            onPressed: _confirmedSaved
                ? () => Navigator.of(context).pop()
                : null,
          ),
        ],
      ),
    );
  }
}

class _CopyCredentialRow extends StatelessWidget {
  const _CopyCredentialRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (highlight) ...[
                    const Icon(
                      Icons.key_rounded,
                      size: 13,
                      color: AppSemanticColors.warningTint,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: JustLynkTypography.labelSm(
                        highlight ? c.onBackground : c.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: JustLynkTypography.monoSm(c.onSurface),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.compact),
        if (highlight)
          PrimaryButton(
            label: 'Copy',
            leadingIcon: Icons.copy_rounded,
            fullWidth: false,
            onPressed: () => copyWithFeedback(
              context,
              value,
              label: 'Device secret copied',
            ),
          )
        else
          SecondaryButton(
            label: 'Copy',
            leadingIcon: Icons.copy_rounded,
            fullWidth: false,
            onPressed: () => copyWithFeedback(
              context,
              value,
              label: '$label copied',
            ),
          ),
      ],
    );
  }
}
