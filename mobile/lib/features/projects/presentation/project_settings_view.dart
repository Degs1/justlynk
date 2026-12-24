import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../domain/project_models.dart';
import 'projects_controller.dart';

/// Project Settings view matching `docs/stitch/project_settings/screen.png`.
class ProjectSettingsView extends ConsumerStatefulWidget {
  const ProjectSettingsView({super.key, required this.project});

  final ProjectModel project;

  @override
  ConsumerState<ProjectSettingsView> createState() =>
      _ProjectSettingsViewState();
}

class _ProjectSettingsViewState extends ConsumerState<ProjectSettingsView> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late Set<String> _protocols;
  late int _offlineTimeoutSec;
  String? _oneTimeRotatedKey;

  static const List<int> _timeoutOptions = [30, 60, 120, 300];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.project.name);
    _descController = TextEditingController(text: widget.project.description);
    _protocols = {...widget.project.settings.allowedProtocols};
    _offlineTimeoutSec = widget.project.settings.offlineTimeoutSec;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _saveGeneral() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    try {
      await ref.read(projectsControllerProvider.notifier).updateProject(
            widget.project.id,
            name: name,
            description: _descController.text.trim(),
            settings: ProjectSettingsModel(
              allowedProtocols: _protocols,
              offlineTimeoutSec: _offlineTimeoutSec,
            ),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Project settings saved'),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(extractApiError(e, fallback: 'Failed to save settings')),
          ),
        );
    }
  }

  void _toggleProtocol(String protocol, bool enabled) {
    setState(() {
      if (enabled) {
        _protocols.add(protocol);
      } else if (_protocols.length > 1) {
        _protocols.remove(protocol);
      }
    });
    ref.read(projectsControllerProvider.notifier).updateProject(
          widget.project.id,
          settings: ProjectSettingsModel(
            allowedProtocols: _protocols,
            offlineTimeoutSec: _offlineTimeoutSec,
          ),
        );
  }

  Future<void> _rotateKey() async {
    final confirmed = await showJustLynkConfirmDialog(
      context: context,
      title: 'Rotate Project Key?',
      message:
          'The current project key will be revoked immediately. The new jk_prj_ key is shown only once.',
      confirmLabel: 'Rotate Key',
    );
    if (!confirmed || !mounted) return;
    try {
      final rawKey = await ref
          .read(projectsControllerProvider.notifier)
          .rotateProjectKey(widget.project.id);
      if (mounted) setState(() => _oneTimeRotatedKey = rawKey);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(extractApiError(e, fallback: 'Failed to rotate key')),
          ),
        );
    }
  }

  Future<void> _revokeKey() async {
    final confirmed = await showRevokeConfirmSheet(
      context: context,
      title: 'Revoke Project Key?',
      targetName: widget.project.projectKey.masked,
      description:
          'will immediately lose access for any integration using this key.',
      confirmLabel: 'Revoke Key',
    );
    if (!confirmed || !mounted) return;
    ref
        .read(projectsControllerProvider.notifier)
        .revokeProjectKey(widget.project.id);
    setState(() => _oneTimeRotatedKey = null);
  }

  Future<void> _deleteProject() async {
    final confirmed = await showTypedConfirmDialog(
      context: context,
      title: "Delete '${widget.project.name}'?",
      message:
          'This will permanently delete ${widget.project.deviceCount} devices, variables, dashboards, and all event logs. This action cannot be undone.',
      requiredText: widget.project.name,
      confirmLabel: 'Delete Project',
    );
    if (!confirmed || !mounted) return;
    try {
      await ref
          .read(projectsControllerProvider.notifier)
          .deleteProject(widget.project.id);
      if (mounted) context.go('/projects');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(extractApiError(e, fallback: 'Failed to delete project')),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final pad = MediaQuery.viewPaddingOf(context);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        (pad.bottom > 0 ? pad.bottom : AppSpacing.md) + AppSpacing.xl,
      ),
      children: [
        // General Info
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'General Info',
                style: JustLynkTypography.headlineMd(c.onBackground),
              ),
              const SizedBox(height: AppSpacing.md),
              JustLynkTextField(
                controller: _nameController,
                label: 'Project Name',
              ),
              const SizedBox(height: AppSpacing.sm),
              JustLynkTextField(
                controller: _descController,
                label: 'Description',
                maxLines: 2,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Project ID',
                style: JustLynkTypography.labelMd(c.onSurface),
              ),
              const SizedBox(height: AppSpacing.compact),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 10,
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
                        widget.project.id,
                        style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                      ),
                    ),
                    InkWell(
                      borderRadius: AppRadii.smAll,
                      onTap: () => copyWithFeedback(
                        context,
                        widget.project.id,
                        label: 'Project ID copied',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.copy_rounded,
                              size: 14,
                              color: c.onSurface,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Copy',
                              style: JustLynkTypography.labelSm(c.onSurface),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: 'Save Changes',
                onPressed: _saveGeneral,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Project Credentials & Access
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Project Credentials & Access',
                style: JustLynkTypography.headlineMd(c.onBackground),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_oneTimeRotatedKey != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppSemanticColors.warning.withValues(alpha: 0.12),
                    borderRadius: AppRadii.baseAll,
                    border: Border.all(
                      color: AppSemanticColors.warningTint.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.key_rounded,
                            size: 16,
                            color: AppSemanticColors.warningTint,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'New Project Key (One-time reveal)',
                              style: JustLynkTypography.labelSm(
                                c.onBackground,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () =>
                                setState(() => _oneTimeRotatedKey = null),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: c.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.compact),
                      SelectableText(
                        _oneTimeRotatedKey!,
                        style: JustLynkTypography.monoSm(c.onSurface),
                      ),
                      const SizedBox(height: AppSpacing.compact),
                      SecondaryButton(
                        label: 'Copy Project Key',
                        leadingIcon: Icons.copy_rounded,
                        onPressed: () => copyWithFeedback(
                          context,
                          _oneTimeRotatedKey!,
                          label: 'Project key copied',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.project.projectKey.masked,
                            style: JustLynkTypography.monoSm(
                              widget.project.projectKey.revoked
                                  ? AppSemanticColors.errorTint
                                  : c.onSurface,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.compact,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface3,
                            borderRadius: AppRadii.fullAll,
                            border: Border.all(color: c.border),
                          ),
                          child: Text(
                            'Telemetry & Commands',
                            style: JustLynkTypography.labelSm(
                              c.onSurfaceVariant,
                            ).copyWith(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.compact),
                    Text(
                      'Secrets are only revealed once upon generation.',
                      style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: SecondaryButton(
                      label: 'Rotate Credential',
                      leadingIcon: Icons.refresh_rounded,
                      onPressed: _rotateKey,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.compact),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        foregroundColor: AppSemanticColors.errorTint,
                        side: const BorderSide(
                          color: AppSemanticColors.errorTint,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.baseAll,
                        ),
                      ),
                      onPressed: widget.project.projectKey.revoked
                          ? null
                          : _revokeKey,
                      child: const Text('Revoke'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Protocol Preferences
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Device & Protocol Preferences',
                style: JustLynkTypography.headlineMd(c.onBackground),
              ),
              const SizedBox(height: AppSpacing.compact),
              Text(
                'Allowed Protocol Adapters',
                style: JustLynkTypography.labelSm(c.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ProtocolToggleRow(
                title: 'MQTT',
                subtitle: 'Pub/Sub telemetry & low-latency commands',
                value: _protocols.contains('mqtt'),
                onChanged: (v) => _toggleProtocol('mqtt', v),
              ),
              Divider(height: 20, color: c.border),
              _ProtocolToggleRow(
                title: 'HTTP',
                subtitle: 'REST ingestion for periodic sensor bursts',
                value: _protocols.contains('http'),
                onChanged: (v) => _toggleProtocol('http', v),
              ),
              Divider(height: 20, color: c.border),
              _ProtocolToggleRow(
                title: 'WebSocket',
                subtitle: 'Persistent bidirectional stream',
                value: _protocols.contains('ws'),
                onChanged: (v) => _toggleProtocol('ws', v),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Offline Timeout Threshold',
                style: JustLynkTypography.labelMd(c.onSurface),
              ),
              const SizedBox(height: AppSpacing.compact),
              DropdownButtonFormField<int>(
                initialValue: _offlineTimeoutSec,
                dropdownColor: c.surface2,
                style: JustLynkTypography.bodyMd(c.onSurface),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: c.surface2,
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
                items: [
                  for (final sec in _timeoutOptions)
                    DropdownMenuItem(
                      value: sec,
                      child: Text('$sec seconds'),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _offlineTimeoutSec = value);
                  ref.read(projectsControllerProvider.notifier).updateProject(
                        widget.project.id,
                        settings: ProjectSettingsModel(
                          allowedProtocols: _protocols,
                          offlineTimeoutSec: value,
                        ),
                      );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Danger Zone
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppSemanticColors.error.withValues(alpha: 0.08),
            borderRadius: AppRadii.mdAll,
            border: Border.all(
              color: AppSemanticColors.errorTint.withValues(alpha: 0.45),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Danger Zone',
                style: JustLynkTypography.titleMd(AppSemanticColors.errorTint)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: AppSpacing.compact),
              Text(
                'Delete Project',
                style: JustLynkTypography.labelMd(c.onBackground),
              ),
              const SizedBox(height: 2),
              Text(
                'Permanently removes devices, variables, dashboards, and logs',
                style: JustLynkTypography.bodySm(c.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppSemanticColors.error,
                  foregroundColor: AppSemanticColors.onError,
                  minimumSize: const Size(double.infinity, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.baseAll,
                  ),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Delete Project'),
                onPressed: _deleteProject,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProtocolToggleRow extends StatelessWidget {
  const _ProtocolToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: JustLynkTypography.titleMd(c.onSurface)),
              Text(
                subtitle,
                style: JustLynkTypography.bodySm(c.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        JustLynkSwitch(
          value: value,
          semanticLabel: 'Toggle $title adapter',
          onChanged: onChanged,
        ),
      ],
    );
  }
}
