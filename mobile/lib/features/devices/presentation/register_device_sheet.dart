import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../domain/device_models.dart';
import 'devices_controller.dart';

/// Opens the Register Device bottom sheet and returns a one-time secret payload.
Future<OneTimeDeviceSecret?> showRegisterDeviceSheet(
  BuildContext context, {
  required String projectId,
}) {
  return showJustLynkSheet<OneTimeDeviceSecret>(
    context: context,
    builder: (_) => RegisterDeviceSheet(projectId: projectId),
  );
}

class RegisterDeviceSheet extends ConsumerStatefulWidget {
  const RegisterDeviceSheet({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<RegisterDeviceSheet> createState() =>
      _RegisterDeviceSheetState();
}

class _RegisterDeviceSheetState extends ConsumerState<RegisterDeviceSheet> {
  final TextEditingController _nameController = TextEditingController();
  String _selectedTag = 'ESP32';
  bool _submitting = false;
  String? _nameError;

  static const List<String> _hardwareTags = [
    'ESP32',
    'ESP32-S3',
    'ESP8266',
    'Arduino',
    'RP2040',
    'Custom',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Device name is required');
      return;
    }

    setState(() {
      _submitting = true;
      _nameError = null;
    });
    try {
      final secret =
          await ref.read(devicesControllerProvider.notifier).registerDevice(
                projectId: widget.projectId,
                name: name,
                hardwareTag: _selectedTag,
              );
      if (mounted) Navigator.of(context).pop(secret);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _nameError = extractApiError(e, fallback: 'Failed to register device');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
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
              Text(
                'Register Device',
                style: JustLynkTypography.headlineMd(c.onBackground),
              ),
              const Spacer(),
              AppIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.micro),
          Text(
            'A one-time jk_dev_ secret will be generated after registration.',
            style: JustLynkTypography.bodySm(c.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),

          JustLynkTextField(
            controller: _nameController,
            label: 'Device Name',
            trailingTag: 'Required',
            hintText: 'ESP32-Greenhouse-02',
            errorText: _nameError,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: AppSpacing.md),

          Text('Hardware Tag', style: JustLynkTypography.labelMd(c.onSurface)),
          const SizedBox(height: AppSpacing.compact),
          Wrap(
            spacing: AppSpacing.compact,
            runSpacing: AppSpacing.compact,
            children: [
              for (final tag in _hardwareTags)
                InkWell(
                  borderRadius: AppRadii.fullAll,
                  onTap: () => setState(() => _selectedTag = tag),
                  child: AnimatedContainer(
                    duration: AppMotion.stateChange,
                    curve: AppMotion.stateChangeCurve,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.compact,
                    ),
                    decoration: BoxDecoration(
                      color: _selectedTag == tag ? c.primary : c.surface2,
                      borderRadius: AppRadii.fullAll,
                      border: _selectedTag == tag
                          ? null
                          : Border.all(color: c.border),
                    ),
                    child: Text(
                      tag,
                      style: JustLynkTypography.labelSm(
                        _selectedTag == tag ? c.onPrimary : c.onSurfaceVariant,
                      ).copyWith(
                        fontWeight: _selectedTag == tag
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: PrimaryButton(
                  label: 'Register',
                  isLoading: _submitting,
                  onPressed: _submitting ? null : _submit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
