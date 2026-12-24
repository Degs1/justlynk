import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../domain/variable_models.dart';
import 'variables_controller.dart';

/// Opens the Create / Edit Variable bottom sheet matching
/// `docs/stitch/create_variable_bottom_sheet/screen.png`.
Future<void> showCreateVariableSheet(
  BuildContext context, {
  required String projectId,
  VariableModel? existing,
}) {
  return showJustLynkSheet<void>(
    context: context,
    builder: (_) => CreateVariableSheet(
      projectId: projectId,
      existing: existing,
    ),
  );
}

class CreateVariableSheet extends ConsumerStatefulWidget {
  const CreateVariableSheet({
    super.key,
    required this.projectId,
    this.existing,
  });

  final String projectId;
  final VariableModel? existing;

  @override
  ConsumerState<CreateVariableSheet> createState() =>
      _CreateVariableSheetState();
}

class _CreateVariableSheetState extends ConsumerState<CreateVariableSheet> {
  late final TextEditingController _labelController;
  late final TextEditingController _identifierController;
  late final TextEditingController _unitController;
  late final TextEditingController _defaultController;
  late VariableDataType _dataType;
  late VariableAccessMode _accessMode;
  bool _identifierManuallyEdited = false;
  String? _labelError;
  String? _identifierError;

  static final RegExp _identifierRegex = RegExp(r'^[a-z][a-z0-9_]*$');

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _labelController = TextEditingController(text: e?.label ?? '');
    _identifierController = TextEditingController(text: e?.identifier ?? '');
    _unitController = TextEditingController(text: e?.unit ?? '');
    _defaultController = TextEditingController(text: e?.defaultValue ?? '0.0');
    _dataType = e?.dataType ?? VariableDataType.float;
    _accessMode = e?.accessMode ?? VariableAccessMode.rw;
    _identifierManuallyEdited = _isEditing;
  }

  @override
  void dispose() {
    _labelController.dispose();
    _identifierController.dispose();
    _unitController.dispose();
    _defaultController.dispose();
    super.dispose();
  }

  String _toSnakeCase(String input) {
    return input
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  Future<void> _save() async {
    final label = _labelController.text.trim();
    final identifier = _identifierController.text.trim();

    String? labelErr;
    String? idErr;
    if (label.isEmpty) labelErr = 'Display name is required';
    if (!_identifierRegex.hasMatch(identifier)) {
      idErr = 'Use lowercase letters, numbers, and underscores';
    }

    if (labelErr != null || idErr != null) {
      setState(() {
        _labelError = labelErr;
        _identifierError = idErr;
      });
      return;
    }

    final ctrl = ref.read(variablesControllerProvider.notifier);
    try {
      if (_isEditing) {
        await ctrl.updateVariable(
          widget.existing!.id,
          label: label,
          dataType: _dataType,
          accessMode: _accessMode,
          unit: _unitController.text,
          defaultValue: _defaultController.text,
        );
      } else {
        await ctrl.createVariable(
          projectId: widget.projectId,
          label: label,
          identifier: identifier,
          dataType: _dataType,
          accessMode: _accessMode,
          unit: _unitController.text,
          defaultValue: _defaultController.text,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _identifierError =
            extractApiError(e, fallback: 'Failed to save variable');
      });
    }
  }

  Future<void> _delete() async {
    final confirmed = await showJustLynkConfirmDialog(
      context: context,
      title: 'Delete "${widget.existing!.label}"?',
      message:
          'Widgets bound to ${widget.existing!.identifier} will show no data until rebound.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref
          .read(variablesControllerProvider.notifier)
          .deleteVariable(widget.existing!.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(extractApiError(e, fallback: 'Failed to delete variable')),
          ),
        );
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
                _isEditing ? 'Edit Variable' : 'New Variable',
                style: JustLynkTypography.headlineMd(c.onBackground),
              ),
              const Spacer(),
              if (_isEditing) ...[
                AppIconButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Delete Variable',
                  onPressed: _delete,
                ),
                const SizedBox(width: AppSpacing.compact),
              ],
              AppIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          JustLynkTextField(
            controller: _labelController,
            label: 'Display name',
            hintText: 'Soil Moisture',
            errorText: _labelError,
            onChanged: (v) {
              if (_labelError != null) setState(() => _labelError = null);
              if (!_identifierManuallyEdited && !_isEditing) {
                _identifierController.text = _toSnakeCase(v);
              }
            },
          ),
          const SizedBox(height: AppSpacing.md),

          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadii.mdAll,
              border: Border.all(color: c.border),
            ),
            child: JustLynkTextField(
              controller: _identifierController,
              label: 'Variable identifier',
              trailingTag: 'SDK Key',
              hintText: 'soil_moisture',
              helperText:
                  'Used in device SDK & API payloads (lowercase, numbers, underscores).',
              prefixIcon: Icons.terminal_rounded,
              mono: true,
              readOnly: _isEditing,
              errorText: _identifierError,
              onChanged: (_) {
                _identifierManuallyEdited = true;
                if (_identifierError != null) {
                  setState(() => _identifierError = null);
                }
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          Text('Data type', style: JustLynkTypography.labelMd(c.onSurface)),
          const SizedBox(height: AppSpacing.compact),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.compact,
            crossAxisSpacing: AppSpacing.compact,
            childAspectRatio: 3.1,
            children: [
              for (final type in VariableDataType.values)
                _DataTypeTile(
                  type: type,
                  selected: _dataType == type,
                  onTap: () => setState(() {
                    _dataType = type;
                    if (!_isEditing) {
                      _defaultController.text =
                          type.sample.replaceAll('"', '');
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          Row(
            children: [
              Expanded(
                child: JustLynkTextField(
                  controller: _unitController,
                  label: 'Unit',
                  hintText: '%',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: JustLynkTextField(
                  controller: _defaultController,
                  label: 'Default value',
                  hintText: '0.0',
                  mono: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          Text('Access mode', style: JustLynkTypography.labelMd(c.onSurface)),
          const SizedBox(height: AppSpacing.compact),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadii.baseAll,
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                for (final mode in VariableAccessMode.values)
                  Expanded(
                    child: InkWell(
                      borderRadius: AppRadii.smAll,
                      onTap: () => setState(() => _accessMode = mode),
                      child: AnimatedContainer(
                        duration: AppMotion.stateChange,
                        curve: AppMotion.stateChangeCurve,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          vertical: 9,
                          horizontal: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _accessMode == mode
                              ? c.primary
                              : Colors.transparent,
                          borderRadius: AppRadii.smAll,
                        ),
                        child: Text(
                          mode.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: JustLynkTypography.labelSm(
                            _accessMode == mode
                                ? c.onPrimary
                                : c.onSurfaceVariant,
                          ).copyWith(
                            fontSize: 11,
                            fontWeight: _accessMode == mode
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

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
                  label: 'Save Variable',
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DataTypeTile extends StatelessWidget {
  const _DataTypeTile({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final VariableDataType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return InkWell(
      borderRadius: AppRadii.baseAll,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.stateChange,
        curve: AppMotion.stateChangeCurve,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          color: selected ? c.primary : c.surface,
          borderRadius: AppRadii.baseAll,
          border: selected ? null : Border.all(color: c.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                type.label,
                style: JustLynkTypography.labelMd(
                  selected ? c.onPrimary : c.onSurface,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              type.sample,
              style: JustLynkTypography.monoSm(
                selected ? c.onPrimary.withValues(alpha: 0.72) : c.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
