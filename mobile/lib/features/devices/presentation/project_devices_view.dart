import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../../../core/widgets/status_pill.dart';
import '../../projects/domain/project_models.dart';
import '../domain/device_models.dart';
import 'device_secret_reveal_modal.dart';
import 'devices_controller.dart';
import 'register_device_sheet.dart';

/// Project Devices view matching `docs/stitch/project_devices/screen.png`.
class ProjectDevicesView extends ConsumerStatefulWidget {
  const ProjectDevicesView({super.key, required this.project});

  final ProjectModel project;

  @override
  ConsumerState<ProjectDevicesView> createState() => _ProjectDevicesViewState();
}

class _ProjectDevicesViewState extends ConsumerState<ProjectDevicesView> {
  OneTimeDeviceSecret? _bannerSecret;

  Future<void> _registerDevice() async {
    final result = await showRegisterDeviceSheet(
      context,
      projectId: widget.project.id,
    );
    if (result == null || !mounted) return;
    await showDeviceSecretRevealModal(
      context,
      projectId: widget.project.id,
      result: result,
    );
  }

  Future<void> _openCredentialsSheet(DeviceModel device) async {
    await showJustLynkSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final c = sheetCtx.jl;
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Device Credentials',
                      style: JustLynkTypography.headlineMd(c.onBackground),
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                device.name,
                style: JustLynkTypography.titleMd(c.onSurface),
              ),
              const SizedBox(height: AppSpacing.compact),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: AppRadii.baseAll,
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Device ID',
                      style: JustLynkTypography.labelSm(c.onSurfaceVariant),
                    ),
                    Text(
                      device.id,
                      style: JustLynkTypography.monoSm(c.onSurface),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Device Secret (hashed in database)',
                      style: JustLynkTypography.labelSm(c.onSurfaceVariant),
                    ),
                    Text(
                      device.maskedSecret,
                      style: JustLynkTypography.monoSm(c.onSurface),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: 'Rotate Device Secret',
                leadingIcon: Icons.refresh_rounded,
                onPressed: () async {
                  final ok = await showJustLynkConfirmDialog(
                    context: sheetCtx,
                    title: 'Rotate secret for ${device.name}?',
                    message:
                        'The existing secret (${device.maskedSecret}) will stop working immediately.',
                    confirmLabel: 'Rotate Secret',
                  );
                  if (!ok || !sheetCtx.mounted) return;
                  try {
                    final rotated = await ref
                        .read(devicesControllerProvider.notifier)
                        .rotateSecret(widget.project.id, device.id);
                    if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                    if (mounted) {
                      setState(() => _bannerSecret = rotated);
                    }
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          behavior: SnackBarBehavior.floating,
                          content: Text(extractApiError(e, fallback: 'Failed to rotate secret')),
                        ),
                      );
                  }
                },
              ),
              const SizedBox(height: AppSpacing.compact),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                  foregroundColor: AppSemanticColors.errorTint,
                  side: const BorderSide(color: AppSemanticColors.errorTint),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.baseAll,
                  ),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Revoke & Delete Device'),
                onPressed: () async {
                  final ok = await showJustLynkConfirmDialog(
                    context: sheetCtx,
                    title: 'Revoke "${device.name}"?',
                    message:
                        'Credentials will be revoked immediately and the device removed from this project.',
                    confirmLabel: 'Revoke & Delete',
                    destructive: true,
                  );
                  if (!ok || !sheetCtx.mounted) return;
                  try {
                    await ref
                        .read(devicesControllerProvider.notifier)
                        .revokeAndDeleteDevice(widget.project.id, device.id);
                    if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          behavior: SnackBarBehavior.floating,
                          content: Text(extractApiError(e, fallback: 'Failed to delete device')),
                        ),
                      );
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openDetailsSheet(DeviceModel device) async {
    await showJustLynkSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final c = sheetCtx.jl;
        return Padding(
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      device.name,
                      style: JustLynkTypography.headlineMd(c.onBackground),
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _DetailRow(label: 'Device ID', value: device.id, mono: true),
              _DetailRow(label: 'Hardware', value: device.hardwareTag),
              _DetailRow(
                label: 'Protocol',
                value: device.activeProtocol.toUpperCase(),
                mono: true,
              ),
              _DetailRow(label: 'Last Seen', value: device.lastSeenAgo),
              _DetailRow(
                label: 'Secret Hint',
                value: device.maskedSecret,
                mono: true,
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final devices = ref
        .watch(devicesControllerProvider)
        .where((d) => d.projectId == widget.project.id)
        .toList();
    final onlineCount =
        devices.where((d) => d.status == DeviceStatus.online).length;
    final pad = MediaQuery.viewPaddingOf(context);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        (pad.bottom > 0 ? pad.bottom : AppSpacing.md) + AppSpacing.xl,
      ),
      children: [
        // Header Row
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Devices',
                    style: JustLynkTypography.headlineLg(c.onBackground),
                  ),
                  Text(
                    '${devices.length} Device${devices.length == 1 ? '' : 's'} · $onlineCount Online',
                    style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Material(
              color: c.primary,
              borderRadius: AppRadii.baseAll,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _registerDevice,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 11,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 17, color: c.onPrimary),
                      const SizedBox(width: 4),
                      Text(
                        'Register Device',
                        style: JustLynkTypography.labelSm(c.onPrimary)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Dismissible One-Time Secret Banner (when rotated)
        if (_bannerSecret != null) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadii.mdAll,
              border: Border.all(
                color: AppSemanticColors.warningTint.withValues(alpha: 0.65),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.key_rounded,
                      size: 18,
                      color: AppSemanticColors.warningTint,
                    ),
                    const SizedBox(width: AppSpacing.compact),
                    Expanded(
                      child: Text(
                        'New Device Secret',
                        style: JustLynkTypography.titleMd(c.onBackground),
                      ),
                    ),
                    InkWell(
                      onTap: () => setState(() => _bannerSecret = null),
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.compact),
                Text(
                  'Copy this secret now. For security, it will not be shown again once dismissed.',
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: AppRadii.baseAll,
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _bannerSecret!.rawSecret,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: JustLynkTypography.monoSm(c.onSurface),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.compact),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.primary,
                          foregroundColor: c.onPrimary,
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.smAll,
                          ),
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 14),
                        label: const Text('Copy Secret'),
                        onPressed: () => copyWithFeedback(
                          context,
                          _bannerSecret!.rawSecret,
                          label: 'Device secret copied',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // Devices List
        if (devices.isEmpty)
          SurfaceCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                Icon(
                  Icons.memory_rounded,
                  size: 32,
                  color: c.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'No devices registered',
                  style: JustLynkTypography.titleMd(c.onSurface),
                ),
                const SizedBox(height: AppSpacing.micro),
                Text(
                  'Register your ESP32, ESP8266, or Arduino controller to get one-time cloud credentials.',
                  textAlign: TextAlign.center,
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < devices.length; i++) ...[
            _DeviceCard(
              device: devices[i],
              onCredentials: () => _openCredentialsSheet(devices[i]),
              onDetails: () => _openDetailsSheet(devices[i]),
            ),
            if (i < devices.length - 1) const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.onCredentials,
    required this.onDetails,
  });

  final DeviceModel device;
  final VoidCallback onCredentials;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final isOnline = device.status == DeviceStatus.online;

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.compact,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      device.name,
                      style: JustLynkTypography.titleMd(c.onSurface)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface2,
                        borderRadius: AppRadii.fullAll,
                        border: Border.all(color: c.border),
                      ),
                      child: Text(
                        device.hardwareTag,
                        style: JustLynkTypography.labelSm(c.onSurfaceVariant)
                            .copyWith(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.compact),
              isOnline
                  ? const StatusPill.online(compact: true)
                  : const StatusPill.offline(compact: true),
            ],
          ),
          const SizedBox(height: AppSpacing.compact),
          InkWell(
            borderRadius: AppRadii.smAll,
            onTap: () => copyWithFeedback(
              context,
              device.id,
              label: 'Device ID copied',
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  device.id,
                  style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                ),
                const SizedBox(width: 6),
                Icon(Icons.copy_rounded, size: 13, color: c.textMuted),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              ProtocolBadge(protocol: device.activeProtocol),
              const Spacer(),
              Text(
                device.lastSeenAgo,
                style: JustLynkTypography.monoSm(c.onSurfaceVariant),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Divider(height: 1, color: c.border),
          ),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Credentials',
                  leadingIcon: Icons.key_outlined,
                  onPressed: onCredentials,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SecondaryButton(
                  label: 'Details',
                  leadingIcon: Icons.info_outline_rounded,
                  onPressed: onDetails,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.mono = false,
  });

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.compact),
      child: Row(
        children: [
          Text(label, style: JustLynkTypography.bodySm(c.onSurfaceVariant)),
          const Spacer(),
          Text(
            value,
            style: mono
                ? JustLynkTypography.monoSm(c.onSurface)
                : JustLynkTypography.bodyMd(c.onSurface),
          ),
        ],
      ),
    );
  }
}
