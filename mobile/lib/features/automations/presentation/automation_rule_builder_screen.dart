import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../devices/presentation/devices_controller.dart';
import '../../logs/domain/event_log_models.dart';
import '../../logs/presentation/event_logs_controller.dart';
import '../../variables/domain/variable_models.dart';
import '../../variables/presentation/variables_controller.dart';
import '../domain/automation_models.dart';
import 'automations_controller.dart';

/// Full-screen IF → THEN Rule Builder matching `docs/stitch/automation_rule_builder/screen.png`.
class AutomationRuleBuilderScreen extends ConsumerStatefulWidget {
  const AutomationRuleBuilderScreen({
    super.key,
    required this.projectId,
    this.existing,
  });

  final String projectId;
  final AutomationModel? existing;

  @override
  ConsumerState<AutomationRuleBuilderScreen> createState() =>
      _AutomationRuleBuilderScreenState();
}

class _AutomationRuleBuilderScreenState
    extends ConsumerState<AutomationRuleBuilderScreen> {
  static const List<int> _cooldownOptions = [60, 300, 900, 1800, 3600];
  static const List<int> _durationOptions = [60, 300, 900, 1800];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _thresholdCtrl;
  late int _cooldownSec;
  late AutomationTriggerType _triggerType;
  late String _triggerVarKey;
  late ConditionOperator _operator;
  late String _triggerDeviceId;
  late String _triggerDeviceName;
  late String _triggerDeviceStatus;
  late int _triggerDurationSec;
  late List<_EditableAction> _actions;
  String? _nameError;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final vars = ref
        .read(variablesControllerProvider)
        .where((v) => v.projectId == widget.projectId)
        .toList();
    final devices = ref
        .read(devicesControllerProvider)
        .where((d) => d.projectId == widget.projectId)
        .toList();

    _nameCtrl = TextEditingController(
      text: existing?.name ?? 'Auto-Water Dry Soil',
    );
    _cooldownSec = existing?.cooldownSec ?? 300;

    final t = existing?.trigger;
    _triggerType = t?.type ?? AutomationTriggerType.variableCondition;
    _triggerVarKey = (t?.variableKey.isNotEmpty == true)
        ? t!.variableKey
        : (vars.firstOrNull?.identifier ?? 'soil_moisture');
    _operator = t?.operator ?? ConditionOperator.lt;
    _thresholdCtrl = TextEditingController(text: t?.threshold ?? '35');
    _triggerDeviceId = (t?.deviceId.isNotEmpty == true)
        ? t!.deviceId
        : (devices.firstOrNull?.id ?? 'dev_default');
    _triggerDeviceName = (t?.deviceName.isNotEmpty == true)
        ? t!.deviceName
        : (devices.firstOrNull?.name ?? 'ESP32-Device-01');
    _triggerDeviceStatus = t?.deviceStatus ?? 'offline';
    _triggerDurationSec = t?.durationSec ?? 300;

    if (existing != null && existing.actions.isNotEmpty) {
      _actions = existing.actions
          .map(
            (a) => _EditableAction(
              type: a.type,
              variableKey: a.variableKey.isNotEmpty
                  ? a.variableKey
                  : _defaultWritableVarKey(vars),
              value: a.value,
              unit: a.unit,
              notificationCtrl: TextEditingController(
                text: a.notificationMessage.isEmpty
                    ? '${_nameCtrl.text} triggered'
                    : a.notificationMessage,
              ),
              valueCtrl: TextEditingController(text: a.value),
            ),
          )
          .toList();
    } else {
      final defaultKey = _defaultWritableVarKey(vars);
      final defaultVar = vars.where((v) => v.identifier == defaultKey).firstOrNull;
      _actions = [
        _EditableAction(
          type: AutomationActionType.setVariable,
          variableKey: defaultKey,
          value: defaultVar?.dataType == VariableDataType.boolean ? 'true' : '100',
          unit: defaultVar?.unit ?? '',
          notificationCtrl: TextEditingController(
            text: 'Alert triggered for ${widget.projectId}',
          ),
          valueCtrl: TextEditingController(
            text:
                defaultVar?.dataType == VariableDataType.boolean ? 'true' : '100',
          ),
        ),
      ];
    }
  }

  String _defaultWritableVarKey(List<VariableModel> vars) {
    final pump = vars.where((v) => v.identifier == 'pump_status').firstOrNull;
    if (pump != null) return pump.identifier;
    final rw = vars
        .where((v) => v.accessMode != VariableAccessMode.telemetryOnly)
        .firstOrNull;
    return rw?.identifier ?? vars.firstOrNull?.identifier ?? 'pump_status';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _thresholdCtrl.dispose();
    for (final a in _actions) {
      a.dispose();
    }
    super.dispose();
  }

  void _cycleCooldown() {
    final idx = _cooldownOptions.indexOf(_cooldownSec);
    setState(() {
      _cooldownSec = _cooldownOptions[(idx + 1) % _cooldownOptions.length];
    });
  }

  AutomationTrigger _buildTrigger(List<VariableModel> vars) {
    final boundVar =
        vars.where((v) => v.identifier == _triggerVarKey).firstOrNull;
    return AutomationTrigger(
      type: _triggerType,
      variableKey: _triggerVarKey,
      operator: _operator,
      threshold: _thresholdCtrl.text.trim().isEmpty
          ? '0'
          : _thresholdCtrl.text.trim(),
      unit: boundVar?.unit ?? '',
      deviceId: _triggerDeviceId,
      deviceName: _triggerDeviceName,
      deviceStatus: _triggerDeviceStatus,
      durationSec: _triggerDurationSec,
    );
  }

  List<AutomationAction> _buildActions(List<VariableModel> vars) {
    return _actions.map((a) {
      final boundVar =
          vars.where((v) => v.identifier == a.variableKey).firstOrNull;
      final val = boundVar?.dataType == VariableDataType.boolean
          ? a.value
          : (a.valueCtrl.text.trim().isEmpty ? '0' : a.valueCtrl.text.trim());
      return AutomationAction(
        type: a.type,
        variableKey: a.variableKey,
        value: val,
        unit: boundVar?.unit ?? a.unit,
        notificationMessage: a.notificationCtrl.text.trim(),
      );
    }).toList();
  }

  Future<void> _save(List<VariableModel> vars) async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Rule name is required');
      return;
    }

    final trigger = _buildTrigger(vars);
    final actions = _buildActions(vars);

    final rule = AutomationModel(
      id: widget.existing?.id ?? IdGenerator.shortId('aut', length: 7),
      projectId: widget.projectId,
      name: name,
      enabled: widget.existing?.enabled ?? true,
      cooldownSec: _cooldownSec,
      trigger: trigger,
      actions: actions,
      runCount: widget.existing?.runCount ?? 0,
      lastTriggeredLabel: widget.existing?.lastTriggeredLabel,
    );

    final ctrl = ref.read(automationsControllerProvider.notifier);
    try {
      if (_isEditing) {
        await ctrl.updateRule(rule);
      } else {
        await ctrl.createRule(rule);
      }
      if (!mounted) return;
      if (!ref.read(isLiveBackendSessionProvider)) {
        ref.read(eventLogsControllerProvider.notifier).appendSimple(
              projectId: widget.projectId,
              type: EventLogType.automation,
              sourceType: 'user',
              sourceName: 'Dashboard',
              message:
                  'Rule "${rule.name}" ${_isEditing ? 'updated' : 'created'}',
              activitySummary:
                  "Automation '${rule.name}' ${_isEditing ? 'updated' : 'created'}",
            );
      }
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _nameError = extractApiError(e, fallback: 'Failed to save rule'));
    }
  }

  Future<void> _delete() async {
    final ok = await showJustLynkConfirmDialog(
      context: context,
      title: 'Delete rule?',
      message: 'This automation will stop running immediately.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref
          .read(automationsControllerProvider.notifier)
          .deleteRule(widget.existing!.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(extractApiError(e, fallback: 'Failed to delete rule')),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final pad = MediaQuery.viewPaddingOf(context);
    final vars = ref
        .watch(variablesControllerProvider)
        .where((v) => v.projectId == widget.projectId)
        .toList();
    final writableVars = vars
        .where((v) => v.accessMode != VariableAccessMode.telemetryOnly)
        .toList();
    final actionVars = writableVars.isNotEmpty ? writableVars : vars;
    final devices = ref
        .watch(devicesControllerProvider)
        .where((d) => d.projectId == widget.projectId)
        .toList();

    final triggerVar =
        vars.where((v) => v.identifier == _triggerVarKey).firstOrNull;
    final previewTrigger = _buildTrigger(vars);
    final previewActions = _buildActions(vars);

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          // Sticky Top Bar (no BackdropFilter for 60fps keyboard)
          Container(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              pad.top + AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: c.background,
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: c.onSurfaceVariant,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 38),
                  ),
                  child: const Text('Cancel'),
                ),
                Expanded(
                  child: Text(
                    _isEditing ? 'Edit Automation' : 'New Automation',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: JustLynkTypography.titleMd(c.onBackground)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                PrimaryButton(
                  label: 'Save Rule',
                  fullWidth: false,
                  onPressed: () => _save(vars),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                (pad.bottom > 0 ? pad.bottom : AppSpacing.md) + AppSpacing.xl,
              ),
              children: [
                JustLynkTextField(
                  controller: _nameCtrl,
                  label: 'Rule name',
                  hintText: 'e.g. Auto-Water Dry Soil',
                  errorText: _nameError,
                  onChanged: (_) {
                    if (_nameError != null) setState(() => _nameError = null);
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // WHEN Trigger Card
                SurfaceCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _StepBadge(label: 'WHEN'),
                          const SizedBox(width: 8),
                          Text(
                            'Trigger',
                            style: JustLynkTypography.titleMd(c.onSurface)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                          const Spacer(),
                          InkWell(
                            borderRadius: AppRadii.fullAll,
                            onTap: _cycleCooldown,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: c.surface2,
                                borderRadius: AppRadii.fullAll,
                                border: Border.all(color: c.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.timer_outlined,
                                    size: 13,
                                    color: c.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Cooldown: ${(_cooldownSec / 60).round()} min',
                                    style: JustLynkTypography.labelSm(
                                      c.onSurfaceVariant,
                                    ).copyWith(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _SegmentedPair<AutomationTriggerType>(
                        selected: _triggerType,
                        leftValue: AutomationTriggerType.variableCondition,
                        leftLabel: 'Variable Condition',
                        rightValue: AutomationTriggerType.deviceStatus,
                        rightLabel: 'Device Status',
                        onChanged: (next) =>
                            setState(() => _triggerType = next),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      if (_triggerType ==
                          AutomationTriggerType.variableCondition) ...[
                        _FieldLabelRow(
                          label: 'Variable',
                          trailingPill: triggerVar?.dataType.label ?? 'Float',
                        ),
                        const SizedBox(height: 6),
                        _StyledDropdown<String>(
                          value: vars.any((v) => v.identifier == _triggerVarKey)
                              ? _triggerVarKey
                              : (vars.firstOrNull?.identifier ?? ''),
                          items: [
                            for (final v in vars)
                              DropdownMenuItem(
                                value: v.identifier,
                                child: Text(
                                  v.identifier,
                                  overflow: TextOverflow.ellipsis,
                                  style: JustLynkTypography.monoSm(c.onSurface)
                                      .copyWith(fontSize: 13),
                                ),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _triggerVarKey = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Condition',
                                    style: JustLynkTypography.labelSm(
                                      c.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _StyledDropdown<ConditionOperator>(
                                    value: _operator,
                                    items: [
                                      for (final op in ConditionOperator.values)
                                        DropdownMenuItem(
                                          value: op,
                                          child: Text(
                                            op.dropdownLabel,
                                            overflow: TextOverflow.ellipsis,
                                            style: JustLynkTypography.bodySm(
                                              c.onSurface,
                                            ),
                                          ),
                                        ),
                                    ],
                                    onChanged: (op) {
                                      if (op != null) {
                                        setState(() => _operator = op);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: JustLynkTextField(
                                controller: _thresholdCtrl,
                                label: 'Threshold',
                                mono: true,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                suffixWidget: (triggerVar?.unit.isNotEmpty ==
                                        true)
                                    ? Padding(
                                        padding: const EdgeInsets.only(
                                          right: 12,
                                          top: 14,
                                        ),
                                        child: Text(
                                          triggerVar!.unit,
                                          style: JustLynkTypography.monoSm(
                                            c.textMuted,
                                          ),
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        Text(
                          'Device',
                          style: JustLynkTypography.labelSm(c.onSurfaceVariant),
                        ),
                        const SizedBox(height: 6),
                        _StyledDropdown<String>(
                          value: devices.any((d) => d.id == _triggerDeviceId)
                              ? _triggerDeviceId
                              : (devices.firstOrNull?.id ?? 'dev_default'),
                          items: devices.isEmpty
                              ? [
                                  DropdownMenuItem(
                                    value: 'dev_default',
                                    child: Text(
                                      _triggerDeviceName,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ]
                              : [
                                  for (final d in devices)
                                    DropdownMenuItem(
                                      value: d.id,
                                      child: Text(
                                        d.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: JustLynkTypography.bodySm(
                                          c.onSurface,
                                        ),
                                      ),
                                    ),
                                ],
                          onChanged: (id) {
                            if (id == null) return;
                            final found =
                                devices.where((d) => d.id == id).firstOrNull;
                            setState(() {
                              _triggerDeviceId = id;
                              _triggerDeviceName =
                                  found?.name ?? _triggerDeviceName;
                            });
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Status',
                                    style: JustLynkTypography.labelSm(
                                      c.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _StyledDropdown<String>(
                                    value: _triggerDeviceStatus,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'offline',
                                        child: Text('Offline'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'online',
                                        child: Text('Online'),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(
                                          () => _triggerDeviceStatus = v,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Duration',
                                    style: JustLynkTypography.labelSm(
                                      c.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  _StyledDropdown<int>(
                                    value: _durationOptions
                                            .contains(_triggerDurationSec)
                                        ? _triggerDurationSec
                                        : 300,
                                    items: [
                                      for (final sec in _durationOptions)
                                        DropdownMenuItem(
                                          value: sec,
                                          child: Text(
                                            '${sec ~/ 60}m',
                                            style: JustLynkTypography.monoSm(
                                              c.onSurface,
                                            ),
                                          ),
                                        ),
                                    ],
                                    onChanged: (sec) {
                                      if (sec != null) {
                                        setState(
                                          () => _triggerDurationSec = sec,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // Connector Arrow
                SizedBox(
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(width: 1, height: 44, color: c.border),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c.surface2,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.border),
                        ),
                        child: Icon(
                          Icons.arrow_downward_rounded,
                          size: 15,
                          color: c.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),

                // THEN Actions Card
                SurfaceCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _StepBadge(label: 'THEN'),
                          const SizedBox(width: 8),
                          Text(
                            'Action',
                            style: JustLynkTypography.titleMd(c.onSurface)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (var i = 0; i < _actions.length; i++) ...[
                        _buildActionEditor(c, i, actionVars),
                        if (i < _actions.length - 1) ...[
                          const SizedBox(height: AppSpacing.md),
                          Divider(height: 1, color: c.border),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      TextButton.icon(
                        onPressed: () {
                          final nextVar = actionVars.firstOrNull;
                          setState(() {
                            _actions.add(
                              _EditableAction(
                                type: AutomationActionType.pushNotification,
                                variableKey:
                                    nextVar?.identifier ?? 'pump_status',
                                value: 'true',
                                unit: nextVar?.unit ?? '',
                                notificationCtrl: TextEditingController(
                                  text: 'Automation alert triggered',
                                ),
                                valueCtrl: TextEditingController(text: 'true'),
                              ),
                            );
                          });
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: c.onSurfaceVariant,
                          padding: EdgeInsets.zero,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Add another action'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Natural-Language Summary Preview Card
                SurfaceCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Icon(
                          Icons.bolt_rounded,
                          size: 16,
                          color: c.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Text(
                              'If',
                              style: JustLynkTypography.bodySm(
                                c.onSurfaceVariant,
                              ),
                            ),
                            _SummaryPill(text: previewTrigger.summary),
                            Text(
                              ',',
                              style: JustLynkTypography.bodySm(
                                c.onSurfaceVariant,
                              ),
                            ),
                            if (previewActions.isNotEmpty) ...[
                              Text(
                                previewActions.first.type ==
                                        AutomationActionType.setVariable
                                    ? 'set'
                                    : 'send',
                                style: JustLynkTypography.bodySm(
                                  c.onSurfaceVariant,
                                ),
                              ),
                              _SummaryPill(
                                text: previewActions.first.type ==
                                        AutomationActionType.setVariable
                                    ? previewActions.first.variableKey
                                    : 'push alert',
                              ),
                              if (previewActions.first.type ==
                                  AutomationActionType.setVariable) ...[
                                Text(
                                  'to',
                                  style: JustLynkTypography.bodySm(
                                    c.onSurfaceVariant,
                                  ),
                                ),
                                _SummaryPill(
                                  text: previewActions.first.displayValue,
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (_isEditing) ...[
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _delete,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppSemanticColors.errorTint,
                        side: BorderSide(
                          color: AppSemanticColors.errorTint
                              .withValues(alpha: 0.45),
                        ),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.baseAll,
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Delete Rule'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionEditor(
    JustLynkColors c,
    int index,
    List<VariableModel> actionVars,
  ) {
    final action = _actions[index];
    final targetVar =
        actionVars.where((v) => v.identifier == action.variableKey).firstOrNull;
    final isBoolean = targetVar?.dataType == VariableDataType.boolean;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_actions.length > 1) ...[
          Row(
            children: [
              Text(
                'Action ${index + 1}',
                style: JustLynkTypography.labelSm(c.onSurfaceVariant),
              ),
              const Spacer(),
              InkWell(
                onTap: () {
                  setState(() {
                    _actions.removeAt(index).dispose();
                  });
                },
                child: Text(
                  'Remove',
                  style: JustLynkTypography.labelSm(
                    AppSemanticColors.errorTint,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        _SegmentedPair<AutomationActionType>(
          selected: action.type,
          leftValue: AutomationActionType.setVariable,
          leftLabel: 'Set Variable',
          rightValue: AutomationActionType.pushNotification,
          rightLabel: 'Push Notification',
          onChanged: (next) => setState(() => action.type = next),
        ),
        const SizedBox(height: AppSpacing.md),
        if (action.type == AutomationActionType.setVariable) ...[
          _FieldLabelRow(
            label: 'Target variable',
            trailingPill: targetVar?.dataType.label ?? 'Boolean',
          ),
          const SizedBox(height: 6),
          _StyledDropdown<String>(
            value: actionVars.any((v) => v.identifier == action.variableKey)
                ? action.variableKey
                : (actionVars.firstOrNull?.identifier ?? ''),
            items: [
              for (final v in actionVars)
                DropdownMenuItem(
                  value: v.identifier,
                  child: Text(
                    v.identifier,
                    overflow: TextOverflow.ellipsis,
                    style: JustLynkTypography.monoSm(c.onSurface)
                        .copyWith(fontSize: 13),
                  ),
                ),
            ],
            onChanged: (nextKey) {
              if (nextKey == null) return;
              final nextVar =
                  actionVars.where((v) => v.identifier == nextKey).firstOrNull;
              setState(() {
                action.variableKey = nextKey;
                action.unit = nextVar?.unit ?? '';
                if (nextVar?.dataType == VariableDataType.boolean) {
                  action.value = 'true';
                } else {
                  action.valueCtrl.text = '100';
                }
              });
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          if (isBoolean) ...[
            Text(
              'Target value',
              style: JustLynkTypography.labelSm(c.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            _SegmentedPair<String>(
              selected: action.value.toLowerCase() == 'false' ? 'false' : 'true',
              leftValue: 'true',
              leftLabel: 'true (ON)',
              rightValue: 'false',
              rightLabel: 'false (OFF)',
              mono: true,
              onChanged: (next) => setState(() => action.value = next),
            ),
          ] else
            JustLynkTextField(
              controller: action.valueCtrl,
              label: 'Target value',
              mono: true,
              onChanged: (_) => setState(() {}),
            ),
        ] else
          JustLynkTextField(
            controller: action.notificationCtrl,
            label: 'Notification message',
            hintText: 'Device needs attention',
            onChanged: (_) => setState(() {}),
          ),
      ],
    );
  }
}

class _EditableAction {
  _EditableAction({
    required this.type,
    required this.variableKey,
    required this.value,
    required this.unit,
    required this.notificationCtrl,
    required this.valueCtrl,
  });

  AutomationActionType type;
  String variableKey;
  String value;
  String unit;
  final TextEditingController notificationCtrl;
  final TextEditingController valueCtrl;

  void dispose() {
    notificationCtrl.dispose();
    valueCtrl.dispose();
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: AppRadii.smAll,
        border: Border.all(color: c.border),
      ),
      child: Text(
        label,
        style: JustLynkTypography.monoSm(c.onSurface).copyWith(
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _FieldLabelRow extends StatelessWidget {
  const _FieldLabelRow({
    required this.label,
    required this.trailingPill,
  });

  final String label;
  final String trailingPill;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Row(
      children: [
        Text(label, style: JustLynkTypography.labelSm(c.onSurfaceVariant)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: AppRadii.fullAll,
            border: Border.all(color: c.border),
          ),
          child: Text(
            trailingPill,
            style: JustLynkTypography.labelSm(c.onSurfaceVariant)
                .copyWith(fontSize: 10),
          ),
        ),
      ],
    );
  }
}

class _SegmentedPair<T> extends StatelessWidget {
  const _SegmentedPair({
    required this.selected,
    required this.leftValue,
    required this.leftLabel,
    required this.rightValue,
    required this.rightLabel,
    required this.onChanged,
    this.mono = false,
  });

  final T selected;
  final T leftValue;
  final String leftLabel;
  final T rightValue;
  final String rightLabel;
  final ValueChanged<T> onChanged;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    Widget buildSide(T value, String label) {
      final active = selected == value;
      final style = mono
          ? JustLynkTypography.monoSm(
              active ? c.onPrimary : c.onSurfaceVariant,
            )
          : JustLynkTypography.labelSm(
              active ? c.onPrimary : c.onSurfaceVariant,
            );
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: AppMotion.stateChange,
            curve: AppMotion.stateChangeCurve,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? c.primary : Colors.transparent,
              borderRadius: AppRadii.smAll,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: AppRadii.baseAll,
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          buildSide(leftValue, leftLabel),
          buildSide(rightValue, rightLabel),
        ],
      ),
    );
  }
}

class _StyledDropdown<T> extends StatelessWidget {
  const _StyledDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: AppRadii.baseAll,
        border: Border.all(color: c.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          dropdownColor: c.surface2,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: c.onSurfaceVariant,
          ),
          style: JustLynkTypography.bodySm(c.onSurface),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: AppRadii.fullAll,
        border: Border.all(color: c.border),
      ),
      child: Text(
        text,
        style: JustLynkTypography.monoSm(c.onSurface).copyWith(fontSize: 11),
      ),
    );
  }
}
