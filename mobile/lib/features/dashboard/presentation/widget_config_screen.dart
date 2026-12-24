import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../../variables/domain/variable_models.dart';
import '../../variables/presentation/create_variable_sheet.dart';
import '../../variables/presentation/variables_controller.dart';
import '../domain/dashboard_models.dart';
import 'widgets/dashboard_widgets.dart';
import 'widgets/extra_widgets.dart';

class WidgetConfigResult {
  const WidgetConfigResult({this.updated, this.removed = false});

  final DashboardWidgetModel? updated;
  final bool removed;
}

/// Full-screen Widget Configuration view matching
/// `docs/stitch/widget_configuration/screen.png`.
class WidgetConfigScreen extends ConsumerStatefulWidget {
  const WidgetConfigScreen({
    super.key,
    required this.projectId,
    required this.widgetModel,
  });

  final String projectId;
  final DashboardWidgetModel widgetModel;

  @override
  ConsumerState<WidgetConfigScreen> createState() => _WidgetConfigScreenState();
}

class _WidgetConfigScreenState extends ConsumerState<WidgetConfigScreen> {
  late final TextEditingController _labelController;
  late final TextEditingController _unitController;
  late final TextEditingController _minController;
  late final TextEditingController _maxController;
  late final TextEditingController _extraValueController;
  late String _selectedVarKey;
  late String _selectedVarId;
  late int _decimals;
  late int _w;
  late int _h;
  late bool _thresholdHighlight;

  @override
  void initState() {
    super.initState();
    final w = widget.widgetModel;
    _labelController = TextEditingController(text: w.label);
    _unitController = TextEditingController(
      text: (w.config['unit'] as String?) ?? '',
    );
    _minController = TextEditingController(
      text: '${w.config['min'] ?? 0}',
    );
    _maxController = TextEditingController(
      text: '${w.config['max'] ?? 100}',
    );
    _extraValueController = TextEditingController(
      text: (w.config['command_value'] as String?) ??
          (w.config['fallback'] as String?) ??
          '',
    );
    _selectedVarKey = w.variableKey;
    _selectedVarId = w.variableId;
    _decimals = (w.config['decimals'] as int?) ?? 0;
    _w = w.layout.w;
    _h = w.layout.h;
    _thresholdHighlight = (w.config['threshold_highlight'] as bool?) ?? true;
  }

  @override
  void dispose() {
    _labelController.dispose();
    _unitController.dispose();
    _minController.dispose();
    _maxController.dispose();
    _extraValueController.dispose();
    super.dispose();
  }

  void _done() {
    final nextConfig = <String, dynamic>{
      ...widget.widgetModel.config,
      'unit': _unitController.text.trim(),
      'decimals': _decimals,
      'min': num.tryParse(_minController.text.trim()) ?? 0,
      'max': num.tryParse(_maxController.text.trim()) ?? 100,
      'threshold_highlight': _thresholdHighlight,
    };
    if (widget.widgetModel.type == WidgetType.button) {
      nextConfig['command_value'] = _extraValueController.text.trim().isEmpty
          ? 'true'
          : _extraValueController.text.trim();
    } else if (widget.widgetModel.type == WidgetType.label ||
        widget.widgetModel.type == WidgetType.map) {
      nextConfig['fallback'] = _extraValueController.text.trim();
    }

    final updated = widget.widgetModel.copyWith(
      label: _labelController.text.trim().isEmpty
          ? widget.widgetModel.label
          : _labelController.text.trim(),
      variableId: _selectedVarId,
      variableKey: _selectedVarKey,
      layout: widget.widgetModel.layout.copyWith(w: _w, h: _h),
      config: nextConfig,
    );
    Navigator.of(context).pop(WidgetConfigResult(updated: updated));
  }

  Widget _buildLivePreview(List<VariableModel> projectVars) {
    final bound =
        projectVars.where((v) => v.identifier == _selectedVarKey).firstOrNull;
    final label = _labelController.text.trim().isEmpty
        ? widget.widgetModel.label
        : _labelController.text.trim();
    final unit = _unitController.text.trim();
    final min = double.tryParse(_minController.text.trim()) ?? 0;
    final max = double.tryParse(_maxController.text.trim()) ?? 100;
    final numericVal = double.tryParse(bound?.currentValue ?? '') ?? 64;

    return switch (widget.widgetModel.type) {
      WidgetType.gauge => ArcGaugeWidgetCard(
          title: label,
          value: numericVal,
          min: min,
          max: max <= min ? min + 100 : max,
          unit: unit.isEmpty ? '%' : unit,
          warnBelow: _thresholdHighlight ? min + (max - min) * 0.3 : -999,
        ),
      WidgetType.temperature => TemperatureWidgetCard(
          title: label,
          valueText: bound?.currentValue ?? '27.4',
          unit: unit.isEmpty ? '°C' : unit,
        ),
      WidgetType.switchControl => SwitchWidgetCard(
          title: label,
          variableKey: _selectedVarKey,
          value: (bound?.currentValue ?? 'true').toLowerCase() == 'true',
          onChanged: (_) {},
        ),
      WidgetType.value => ValueLedWidgetCard(
          title: label,
          valueText: bound?.currentValue ?? '12.1',
          unit: unit,
          ledLabel: 'Active',
        ),
      WidgetType.slider => SliderWidgetCard(
          title: label,
          variableKey: _selectedVarKey,
          value: numericVal,
          min: min,
          max: max <= min ? min + 100 : max,
          unit: unit.isEmpty ? '%' : unit,
          onChangeEnd: (_) {},
        ),
      WidgetType.button => ButtonWidgetCard(
          title: label,
          variableKey: _selectedVarKey,
          onTrigger: () {},
        ),
      WidgetType.led => LedWidgetCard(
          title: label,
          variableKey: _selectedVarKey,
          isHigh: true,
        ),
      WidgetType.label => LabelWidgetCard(
          title: label,
          variableKey: _selectedVarKey,
          text: bound?.currentValue ?? 'Zone A · Ready',
        ),
      WidgetType.joystick => JoystickWidgetCard(
          title: label,
          variableKey: _selectedVarKey,
          onVectorEnd: (_, _) {},
        ),
      WidgetType.image => ImageWidgetCard(
          title: label,
          variableKey: _selectedVarKey,
        ),
      WidgetType.map => MapWidgetCard(
          title: label,
          variableKey: _selectedVarKey,
        ),
      WidgetType.chart => HistoryChartWidgetCard(
          title: label,
          currentTempText: bound?.currentValue ?? '27.4',
          humidityValue: 68,
          liveTempSeries: const [26.2, 26.5, 26.8, 26.6, 27.1, 27.3, 27.4],
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final projectVars = ref
        .watch(variablesControllerProvider)
        .where((v) => v.projectId == widget.projectId)
        .toList();
    final pad = MediaQuery.viewPaddingOf(context);
    final isCompactPreview = _w == 1;

    return Scaffold(
      backgroundColor: c.background,
      body: Column(
        children: [
          // Top Sticky Header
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
                AppIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Configure Widget',
                        style: JustLynkTypography.titleMd(c.onBackground)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${widget.widgetModel.type.displayName} Widget',
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                PrimaryButton(
                  label: 'Done',
                  fullWidth: false,
                  onPressed: _done,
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
                // LIVE PREVIEW
                SurfaceCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            'LIVE PREVIEW',
                            style: JustLynkTypography.labelSm(
                              c.onSurfaceVariant,
                            ).copyWith(letterSpacing: 0.8),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.surface2,
                              borderRadius: AppRadii.fullAll,
                              border: Border.all(color: c.border),
                            ),
                            child: Text(
                              '$_w×$_h',
                              style:
                                  JustLynkTypography.monoSm(c.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isCompactPreview ? 210 : double.infinity,
                          ),
                          child: _buildLivePreview(projectVars),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Data Binding Card
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.link_rounded,
                            size: 18,
                            color: c.onSurface,
                          ),
                          const SizedBox(width: AppSpacing.compact),
                          Text(
                            'Data Binding',
                            style: JustLynkTypography.titleMd(c.onSurface)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                          const Spacer(),
                          Text(
                            'Required',
                            style: JustLynkTypography.labelSm(c.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      DropdownButtonFormField<String>(
                        initialValue: projectVars.any(
                          (v) => v.identifier == _selectedVarKey,
                        )
                            ? _selectedVarKey
                            : null,
                        hint: Text(
                          _selectedVarKey.isEmpty
                              ? 'Select variable...'
                              : _selectedVarKey,
                          style: JustLynkTypography.monoSm(c.onSurfaceVariant),
                        ),
                        dropdownColor: c.surface2,
                        style: JustLynkTypography.monoSm(c.onSurface),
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
                          for (final v in projectVars)
                            DropdownMenuItem(
                              value: v.identifier,
                              child: Row(
                                children: [
                                  Text(
                                    v.identifier,
                                    style:
                                        JustLynkTypography.monoSm(c.onSurface),
                                  ),
                                  const SizedBox(width: AppSpacing.compact),
                                  Text(
                                    v.dataType.label,
                                    style: JustLynkTypography.labelSm(
                                      c.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        onChanged: (val) {
                          if (val == null) return;
                          final picked = projectVars
                              .where((v) => v.identifier == val)
                              .firstOrNull;
                          setState(() {
                            _selectedVarKey = val;
                            _selectedVarId = picked?.id ?? '';
                          });
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      InkWell(
                        borderRadius: AppRadii.smAll,
                        onTap: () => showCreateVariableSheet(
                          context,
                          projectId: widget.projectId,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_rounded, size: 17, color: c.primary),
                              const SizedBox(width: 4),
                              Text(
                                'Create New Variable',
                                style: JustLynkTypography.labelMd(c.onSurface),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Display Settings Card
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Display Settings',
                        style: JustLynkTypography.titleMd(c.onSurface)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      JustLynkTextField(
                        controller: _labelController,
                        label: 'Widget Label',
                        onChanged: (_) => setState(() {}),
                      ),
                      if (widget.widgetModel.type.isNumericType) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: JustLynkTextField(
                                controller: _unitController,
                                label: 'Unit',
                                hintText: '%',
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Decimals',
                                    style:
                                        JustLynkTypography.labelMd(c.onSurface),
                                  ),
                                  const SizedBox(height: AppSpacing.compact),
                                  Row(
                                    children: [
                                      for (final d in [0, 1, 2]) ...[
                                        Expanded(
                                          child: InkWell(
                                            borderRadius: AppRadii.baseAll,
                                            onTap: () =>
                                                setState(() => _decimals = d),
                                            child: Container(
                                              height: 44,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: _decimals == d
                                                    ? c.primary
                                                    : c.surface2,
                                                borderRadius: AppRadii.baseAll,
                                                border: _decimals == d
                                                    ? null
                                                    : Border.all(
                                                        color: c.border,
                                                      ),
                                              ),
                                              child: Text(
                                                '$d',
                                                style:
                                                    JustLynkTypography.monoSm(
                                                  _decimals == d
                                                      ? c.onPrimary
                                                      : c.onSurface,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (d != 2) const SizedBox(width: 6),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: JustLynkTextField(
                                controller: _minController,
                                label: 'Min Value',
                                mono: true,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: JustLynkTextField(
                                controller: _maxController,
                                label: 'Max Value',
                                mono: true,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                      ] else if (widget.widgetModel.type ==
                          WidgetType.button) ...[
                        const SizedBox(height: AppSpacing.sm),
                        JustLynkTextField(
                          controller: _extraValueController,
                          label: 'Command Value',
                          hintText: 'true',
                          mono: true,
                        ),
                      ] else if (widget.widgetModel.type == WidgetType.label ||
                          widget.widgetModel.type == WidgetType.map) ...[
                        const SizedBox(height: AppSpacing.sm),
                        JustLynkTextField(
                          controller: _extraValueController,
                          label: 'Fallback Value',
                          hintText: widget.widgetModel.type == WidgetType.map
                              ? '-6.2088, 106.8456'
                              : 'Ready',
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Layout & Style Card
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Layout & Style',
                        style: JustLynkTypography.titleMd(c.onSurface)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Widget Size',
                        style: JustLynkTypography.labelMd(c.onSurface),
                      ),
                      const SizedBox(height: AppSpacing.compact),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: c.surface2,
                          borderRadius: AppRadii.baseAll,
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          children: [
                            for (final (pw, ph, lbl) in [
                              (1, 1, '1×1'),
                              (1, 2, '1×2'),
                              (2, 1, '2×1'),
                              (2, 2, '2×2'),
                            ])
                              Expanded(
                                child: InkWell(
                                  borderRadius: AppRadii.smAll,
                                  onTap: () => setState(() {
                                    _w = pw;
                                    _h = ph;
                                  }),
                                  child: Container(
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: (_w == pw && _h == ph)
                                          ? c.primary
                                          : Colors.transparent,
                                      borderRadius: AppRadii.smAll,
                                    ),
                                    child: Text(
                                      lbl,
                                      style: JustLynkTypography.monoSm(
                                        (_w == pw && _h == ph)
                                            ? c.onPrimary
                                            : c.onSurfaceVariant,
                                      ).copyWith(fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (widget.widgetModel.type == WidgetType.gauge ||
                          widget.widgetModel.type ==
                              WidgetType.temperature) ...[
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Threshold highlight',
                                    style:
                                        JustLynkTypography.labelMd(c.onSurface),
                                  ),
                                  Text(
                                    'Highlight arc when value drops below 30%.',
                                    style: JustLynkTypography.bodySm(
                                      c.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            JustLynkSwitch(
                              value: _thresholdHighlight,
                              semanticLabel: 'Toggle threshold highlight',
                              onChanged: (v) =>
                                  setState(() => _thresholdHighlight = v),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Remove Widget button
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    foregroundColor: AppSemanticColors.errorTint,
                    side: BorderSide(
                      color: AppSemanticColors.errorTint.withValues(alpha: 0.45),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.baseAll,
                    ),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Remove Widget'),
                  onPressed: () async {
                    final ok = await showJustLynkConfirmDialog(
                      context: context,
                      title: 'Remove Widget?',
                      message:
                          'Remove "${widget.widgetModel.label}" from this dashboard?',
                      confirmLabel: 'Remove',
                      destructive: true,
                    );
                    if (ok && context.mounted) {
                      Navigator.of(context)
                          .pop(const WidgetConfigResult(removed: true));
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
