import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../../variables/presentation/variables_controller.dart';
import '../domain/dashboard_models.dart';
import 'dashboard_controller.dart';
import 'widget_config_screen.dart';
import 'widget_library_sheet.dart';

/// Full-screen Dashboard Builder matching `docs/stitch/dashboard_builder/screen.png`.
class DashboardBuilderScreen extends ConsumerStatefulWidget {
  const DashboardBuilderScreen({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<DashboardBuilderScreen> createState() =>
      _DashboardBuilderScreenState();
}

class _DashboardBuilderScreenState
    extends ConsumerState<DashboardBuilderScreen> {
  late List<DashboardWidgetModel> _draft;
  final List<List<DashboardWidgetModel>> _undoStack = [];
  final List<List<DashboardWidgetModel>> _redoStack = [];
  String? _selectedId;
  bool _snapEnabled = true;
  bool _dirty = false;
  _ActiveResizePreview? _activeResize;

  @override
  void initState() {
    super.initState();
    final current =
        ref.read(dashboardControllerProvider)[widget.projectId]?.widgets ??
            const [];
    _draft = [...current];
    if (_draft.length > 1) {
      _selectedId = _draft[1].id;
    } else if (_draft.isNotEmpty) {
      _selectedId = _draft.first.id;
    }
  }

  void _commitDraftChange(VoidCallback mutate) {
    _undoStack.add([..._draft]);
    _redoStack.clear();
    setState(() {
      mutate();
      _dirty = true;
    });
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add([..._draft]);
    setState(() {
      _draft = _undoStack.removeLast();
      _dirty = true;
      if (!_draft.any((w) => w.id == _selectedId)) {
        _selectedId = _draft.firstOrNull?.id;
      }
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add([..._draft]);
    setState(() {
      _draft = _redoStack.removeLast();
      _dirty = true;
      if (!_draft.any((w) => w.id == _selectedId)) {
        _selectedId = _draft.firstOrNull?.id;
      }
    });
  }

  Future<void> _addWidget() async {
    final type = await showWidgetLibrarySheet(context);
    if (type == null || !mounted) return;
    final vars = ref
        .read(variablesControllerProvider)
        .where((v) => v.projectId == widget.projectId)
        .toList();
    final defaultVar = vars.firstOrNull;
    final created = DashboardWidgetModel(
      id: IdGenerator.shortId('wdg', length: 5),
      type: type,
      label: type.displayName,
      variableId: defaultVar?.id ?? '',
      variableKey: defaultVar?.identifier ??
          (type == WidgetType.switchControl ? 'pump_status' : 'temperature'),
      layout: WidgetLayout(
        x: 0,
        y: _draft.length,
        w: type.defaultW,
        h: type.defaultH,
      ),
      config: type == WidgetType.gauge
          ? const {'unit': '%', 'min': 0, 'max': 100}
          : type == WidgetType.temperature
              ? const {'unit': '°C'}
              : const {},
    );
    _commitDraftChange(() {
      _draft.add(created);
      _selectedId = created.id;
    });
  }

  void _resizeWidget(String id, int w, int h) {
    _commitDraftChange(() {
      _draft = [
        for (final item in _draft)
          if (item.id == id)
            item.copyWith(layout: item.layout.copyWith(w: w, h: h))
          else
            item,
      ];
    });
  }

  void _deleteWidget(String id) {
    _commitDraftChange(() {
      _draft.removeWhere((w) => w.id == id);
      if (_selectedId == id) _selectedId = null;
    });
  }

  void _moveWidget(String id, int delta) {
    final idx = _draft.indexWhere((w) => w.id == id);
    final target = idx + delta;
    if (idx < 0 || target < 0 || target >= _draft.length) return;
    _commitDraftChange(() {
      final item = _draft.removeAt(idx);
      _draft.insert(target, item);
    });
  }

  Future<void> _configureWidget(DashboardWidgetModel model) async {
    final result = await Navigator.of(context).push<WidgetConfigResult>(
      MaterialPageRoute(
        builder: (_) => WidgetConfigScreen(
          projectId: widget.projectId,
          widgetModel: model,
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (result.removed) {
      _deleteWidget(model.id);
    } else if (result.updated != null) {
      _commitDraftChange(() {
        _draft = [
          for (final item in _draft)
            if (item.id == model.id) result.updated! else item,
        ];
      });
    }
  }

  Future<void> _handleCancel() async {
    if (_dirty) {
      final discard = await showJustLynkConfirmDialog(
        context: context,
        title: 'Discard changes?',
        message: 'You have unsaved layout changes on this dashboard.',
        confirmLabel: 'Discard',
        destructive: true,
      );
      if (!discard || !mounted) return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/projects/${widget.projectId}');
    }
  }

  Future<void> _save() async {
    try {
      await ref
          .read(dashboardControllerProvider.notifier)
          .saveDashboard(widget.projectId, _draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Dashboard saved'),
          ),
        );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/projects/${widget.projectId}');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(extractApiError(e, fallback: 'Failed to save dashboard')),
          ),
        );
    }
  }

  List<Widget> _buildEditableRows(double contentWidth) {
    final rows = <Widget>[];
    final halfBuffer = <DashboardWidgetModel>[];
    final halfWidth = (contentWidth - AppSpacing.sm) / 2;

    void flushRow() {
      if (halfBuffer.isEmpty) return;
      final containsSelected = halfBuffer.any((w) => w.id == _selectedId);
      final selectedInRow = containsSelected
          ? halfBuffer.firstWhere((w) => w.id == _selectedId)
          : null;

      if (halfBuffer.length == 2) {
        final leftModel = halfBuffer[0];
        final rightModel = halfBuffer[1];
        final expandingInRow = _activeResize != null &&
            _activeResize!.isExpandingWidth &&
            (_activeResize!.widgetId == leftModel.id ||
                _activeResize!.widgetId == rightModel.id);
        final rowContent = IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildDraggableTile(
                  leftModel,
                  isRightColumn: false,
                  availableWidth: halfWidth,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _buildDraggableTile(
                  rightModel,
                  isRightColumn: true,
                  availableWidth: halfWidth,
                ),
              ),
            ],
          ),
        );
        rows.add(
          Stack(
            clipBehavior: Clip.none,
            children: [
              rowContent,
              if (expandingInRow)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: IgnorePointer(
                    child: _ExpansionGhostOverlay(
                      previewW: _activeResize!.previewW,
                      previewH: _activeResize!.previewH,
                      label: _activeResize!.label,
                    ),
                  ),
                ),
            ],
          ),
        );
      } else {
        final soloModel = halfBuffer[0];
        final expandingInRow = _activeResize != null &&
            _activeResize!.isExpandingWidth &&
            _activeResize!.widgetId == soloModel.id;
        final rowContent = IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildDraggableTile(
                  soloModel,
                  isRightColumn: false,
                  availableWidth: halfWidth,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _SnapSlotCard(onTap: _addWidget)),
            ],
          ),
        );
        rows.add(
          Stack(
            clipBehavior: Clip.none,
            children: [
              rowContent,
              if (expandingInRow)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: IgnorePointer(
                    child: _ExpansionGhostOverlay(
                      previewW: _activeResize!.previewW,
                      previewH: _activeResize!.previewH,
                      label: _activeResize!.label,
                    ),
                  ),
                ),
            ],
          ),
        );
      }
      rows.add(const SizedBox(height: AppSpacing.sm));
      if (selectedInRow != null) {
        rows.add(_buildSelectedToolbar(selectedInRow));
        rows.add(const SizedBox(height: AppSpacing.sm));
      }
      halfBuffer.clear();
    }

    for (final w in _draft) {
      if (w.layout.isFullWidth) {
        flushRow();
        rows.add(
          _buildDraggableTile(
            w,
            isRightColumn: false,
            availableWidth: contentWidth,
          ),
        );
        rows.add(const SizedBox(height: AppSpacing.sm));
        if (w.id == _selectedId) {
          rows.add(_buildSelectedToolbar(w));
          rows.add(const SizedBox(height: AppSpacing.sm));
        }
      } else {
        halfBuffer.add(w);
        if (halfBuffer.length == 2) flushRow();
      }
    }
    flushRow();
    return rows;
  }

  Widget _buildDraggableTile(
    DashboardWidgetModel model, {
    required bool isRightColumn,
    required double availableWidth,
  }) {
    final isSelected = model.id == _selectedId;
    final tile = _EditableWidgetTile(
      key: ValueKey('tile_${model.id}'),
      model: model,
      selected: isSelected,
      isRightColumn: isRightColumn,
      availableWidth: availableWidth,
      onTap: () => setState(() => _selectedId = model.id),
      onRemove: () => _deleteWidget(model.id),
      onResizePreviewChanged: (preview) {
        if (!mounted) return;
        setState(() => _activeResize = preview);
      },
      onResize: (w, h) {
        if (w != model.layout.w || h != model.layout.h) {
          _resizeWidget(model.id, w, h);
          setState(() {
            _activeResize = null;
            _selectedId = model.id;
          });
        } else if (_activeResize != null || _selectedId != model.id) {
          setState(() {
            _activeResize = null;
            _selectedId = model.id;
          });
        }
      },
    );

    return DragTarget<String>(
      onAcceptWithDetails: (details) {
        final fromIdx = _draft.indexWhere((w) => w.id == details.data);
        final toIdx = _draft.indexWhere((w) => w.id == model.id);
        if (fromIdx < 0 || toIdx < 0 || fromIdx == toIdx) return;
        _commitDraftChange(() {
          final moved = _draft.removeAt(fromIdx);
          _draft.insert(toIdx, moved);
        });
      },
      builder: (context, candidates, rejected) {
        return LongPressDraggable<String>(
          data: model.id,
          feedback: Material(
            color: Colors.transparent,
            child: Opacity(
              opacity: 0.9,
              child: SizedBox(width: 170, child: tile),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.35, child: tile),
          child: candidates.isNotEmpty
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: AppRadii.mdAll,
                    border: Border.all(
                      color: AppSemanticColors.successTint,
                      width: 2,
                    ),
                  ),
                  child: tile,
                )
              : tile,
        );
      },
    );
  }

  Widget _buildSelectedToolbar(DashboardWidgetModel model) {
    final c = context.jl;
    final idx = _draft.indexWhere((w) => w.id == model.id);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.compact),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: c.glassBorder),
      ),
      child: Row(
        children: [
          // Configure
          InkWell(
            borderRadius: AppRadii.smAll,
            onTap: () => _configureWidget(model),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: c.surface3,
                borderRadius: AppRadii.smAll,
                border: Border.all(color: c.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tune_rounded, size: 15, color: c.onSurface),
                  const SizedBox(width: 5),
                  Text(
                    'Configure',
                    style: JustLynkTypography.labelSm(c.onSurface),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Size presets
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (pw, ph, lbl) in [
                    (1, 1, '1×1'),
                    (1, 2, '1×2'),
                    (2, 1, '2×1'),
                    (2, 2, '2×2'),
                  ]) ...[
                    InkWell(
                      borderRadius: AppRadii.smAll,
                      onTap: () => _resizeWidget(model.id, pw, ph),
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: (model.layout.w == pw && model.layout.h == ph)
                              ? c.primary
                              : c.surface3,
                          borderRadius: AppRadii.smAll,
                          border: (model.layout.w == pw && model.layout.h == ph)
                              ? null
                              : Border.all(color: c.border),
                        ),
                        child: Text(
                          lbl,
                          style: JustLynkTypography.monoSm(
                            (model.layout.w == pw && model.layout.h == ph)
                                ? c.onPrimary
                                : c.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  // Quick reorder arrows
                  InkWell(
                    borderRadius: AppRadii.smAll,
                    onTap: idx > 0 ? () => _moveWidget(model.id, -1) : null,
                    child: Container(
                      width: 32,
                      height: 36,
                      decoration: BoxDecoration(
                        color: c.surface3,
                        borderRadius: AppRadii.smAll,
                        border: Border.all(color: c.border),
                      ),
                      child: Icon(
                        Icons.arrow_upward_rounded,
                        size: 15,
                        color: idx > 0 ? c.onSurface : c.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    borderRadius: AppRadii.smAll,
                    onTap: idx < _draft.length - 1
                        ? () => _moveWidget(model.id, 1)
                        : null,
                    child: Container(
                      width: 32,
                      height: 36,
                      decoration: BoxDecoration(
                        color: c.surface3,
                        borderRadius: AppRadii.smAll,
                        border: Border.all(color: c.border),
                      ),
                      child: Icon(
                        Icons.arrow_downward_rounded,
                        size: 15,
                        color:
                            idx < _draft.length - 1 ? c.onSurface : c.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          // Delete
          InkWell(
            borderRadius: AppRadii.smAll,
            onTap: () => _deleteWidget(model.id),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: AppSemanticColors.error,
                borderRadius: AppRadii.smAll,
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                size: 16,
                color: AppSemanticColors.onError,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final pad = MediaQuery.viewPaddingOf(context);

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          // Subtle dotted grid canvas background
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _DotGridPainter(
                  dotColor: c.border.withValues(alpha: c.isDark ? 0.65 : 0.9),
                ),
              ),
            ),
          ),
          Column(
            children: [
              // Sticky Top Builder Bar
              Container(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  pad.top + AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: c.background.withValues(alpha: 0.94),
                  border: Border(bottom: BorderSide(color: c.border)),
                ),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: _handleCancel,
                      style: TextButton.styleFrom(
                        foregroundColor: c.onSurfaceVariant,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 38),
                      ),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              'Edit Dashboard',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: JustLynkTypography.titleMd(c.onBackground)
                                  .copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: AppRadii.fullAll,
                            onTap: () =>
                                setState(() => _snapEnabled = !_snapEnabled),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: c.surface2,
                                borderRadius: AppRadii.fullAll,
                                border: Border.all(color: c.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: _snapEnabled
                                          ? AppSemanticColors.successTint
                                          : c.textMuted,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Snap',
                                    style: JustLynkTypography.labelSm(
                                      c.onSurface,
                                    ).copyWith(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    PrimaryButton(
                      label: 'Save',
                      fullWidth: false,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),

              // Editable Grid Canvas
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final contentWidth =
                        (constraints.maxWidth - (AppSpacing.md * 2))
                            .clamp(0.0, double.infinity);
                    return ListView(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.md,
                        (pad.bottom > 0 ? pad.bottom : AppSpacing.md) + 104,
                      ),
                      children: _draft.isEmpty
                          ? [
                              _SnapSlotCard(
                                onTap: _addWidget,
                                minHeight: 168,
                              ),
                            ]
                          : _buildEditableRows(contentWidth),
                    );
                  },
                ),
              ),
            ],
          ),

          // Bottom Floating Liquid Glass Builder Toolbar
          Positioned(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: (pad.bottom > 0 ? pad.bottom : AppSpacing.sm) +
                AppSpacing.micro,
            child: Builder(
              builder: (ctx) {
                final useBlur = c.liquidGlassEnabled;
                final bar = Container(
                  padding: const EdgeInsets.all(AppSpacing.compact),
                  decoration: BoxDecoration(
                    color: c.glassSurface.withValues(
                      alpha: useBlur
                          ? (c.isDark ? 0.74 : 0.80)
                          : (c.isDark ? 0.88 : 0.92),
                    ),
                    borderRadius: AppRadii.xlAll,
                    border: Border.all(color: c.glassBorder),
                    gradient: useBlur
                        ? LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(
                                alpha: c.isDark ? 0.08 : 0.30,
                              ),
                              Colors.transparent,
                            ],
                          )
                        : null,
                    boxShadow: useBlur
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: c.isDark ? 0.32 : 0.10,
                              ),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: 'Add Widget',
                          leadingIcon: Icons.add_rounded,
                          onPressed: _addWidget,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.compact),
                      _BuilderIconBtn(
                        icon: Icons.undo_rounded,
                        tooltip: 'Undo',
                        enabled: _undoStack.isNotEmpty,
                        onTap: _undo,
                      ),
                      const SizedBox(width: 6),
                      _BuilderIconBtn(
                        icon: Icons.redo_rounded,
                        tooltip: 'Redo',
                        enabled: _redoStack.isNotEmpty,
                        onTap: _redo,
                      ),
                      const SizedBox(width: 6),
                      _BuilderIconBtn(
                        icon: Icons.grid_on_rounded,
                        tooltip: 'Toggle Snap Grid',
                        active: _snapEnabled,
                        onTap: () =>
                            setState(() => _snapEnabled = !_snapEnabled),
                      ),
                    ],
                  ),
                );
                if (!useBlur) return bar;
                return RepaintBoundary(
                  child: ClipRRect(
                    borderRadius: AppRadii.xlAll,
                    clipBehavior: Clip.hardEdge,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: 5.5,
                        sigmaY: 5.5,
                        tileMode: TileMode.clamp,
                      ),
                      child: bar,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Public 2-line diagonal edge-scale grip icon (classic bottom-right resize handle).
class ResizeGripIcon extends StatelessWidget {
  const ResizeGripIcon({
    super.key,
    required this.color,
    this.size = 16,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ResizeGripPainter(color: color),
      ),
    );
  }
}

class _ResizeGripPainter extends CustomPainter {
  const _ResizeGripPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;

    // Two crisp parallel diagonal lines in bottom-right corner
    canvas.drawLine(
      Offset(size.width * 0.22, size.height * 0.92),
      Offset(size.width * 0.92, size.height * 0.22),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.56, size.height * 0.92),
      Offset(size.width * 0.92, size.height * 0.56),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ResizeGripPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Immediately claims the gesture arena inside the small 40×40 bottom-right
/// resize corner so dragging works in any direction without scrolling the list.
class _ImmediatePanGestureRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _ActiveResizePreview {
  const _ActiveResizePreview({
    required this.widgetId,
    required this.label,
    required this.startW,
    required this.previewW,
    required this.previewH,
  });

  final String widgetId;
  final String label;
  final int startW;
  final int previewW;
  final int previewH;

  bool get isExpandingWidth => startW == 1 && previewW == 2;
}

class _ExpansionGhostOverlay extends StatelessWidget {
  const _ExpansionGhostOverlay({
    required this.previewW,
    required this.previewH,
    required this.label,
  });

  final int previewW;
  final int previewH;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final targetHeight = previewH >= 2 ? 204.0 : 132.0;

    return AnimatedContainer(
      duration: AppMotion.stateChange,
      curve: AppMotion.stateChangeCurve,
      height: targetHeight,
      decoration: BoxDecoration(
        color: c.primary.withValues(alpha: 0.12),
        borderRadius: AppRadii.mdAll,
        border: Border.all(
          color: c.primary,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: c.primary.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: c.primary,
            borderRadius: AppRadii.fullAll,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.open_in_full_rounded, size: 13, color: c.onPrimary),
              const SizedBox(width: 6),
              Text(
                '$label · $previewW×$previewH',
                style: JustLynkTypography.monoSm(c.onPrimary)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedSlotPainter extends CustomPainter {
  const _DashedSlotPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashLength = 7.0;
    const gapLength = 5.0;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedSlotPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

class _EditableWidgetTile extends StatefulWidget {
  const _EditableWidgetTile({
    super.key,
    required this.model,
    required this.selected,
    required this.isRightColumn,
    required this.availableWidth,
    required this.onTap,
    required this.onRemove,
    required this.onResizePreviewChanged,
    required this.onResize,
  });

  final DashboardWidgetModel model;
  final bool selected;
  final bool isRightColumn;
  final double availableWidth;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final ValueChanged<_ActiveResizePreview?> onResizePreviewChanged;
  final void Function(int w, int h) onResize;

  @override
  State<_EditableWidgetTile> createState() => _EditableWidgetTileState();
}

class _EditableWidgetTileState extends State<_EditableWidgetTile> {
  static const double _snapThresholdX = 44;
  static const double _snapThresholdY = 38;

  bool _resizing = false;
  int _startW = 1;
  int _startH = 1;
  int _previewW = 1;
  int _previewH = 1;
  double _dx = 0;
  double _dy = 0;

  void _emitPreview() {
    if (!_resizing) {
      widget.onResizePreviewChanged(null);
      return;
    }
    widget.onResizePreviewChanged(
      _ActiveResizePreview(
        widgetId: widget.model.id,
        label: widget.model.label,
        startW: _startW,
        previewW: _previewW,
        previewH: _previewH,
      ),
    );
  }

  void _onResizeStart(DragStartDetails _) {
    // Do NOT switch _selectedId on start: moving the inline toolbar while the
    // finger is down shifts the card vertically and drops the gesture arena.
    HapticFeedback.selectionClick();
    setState(() {
      _resizing = true;
      _startW = widget.model.layout.w;
      _startH = widget.model.layout.h;
      _previewW = _startW;
      _previewH = _startH;
      _dx = 0;
      _dy = 0;
    });
    _emitPreview();
  }

  void _onResizeUpdate(DragUpdateDetails details) {
    _dx += details.delta.dx;
    _dy += details.delta.dy;
    final nextW = (_startW +
            (_dx > _snapThresholdX ? 1 : (_dx < -_snapThresholdX ? -1 : 0)))
        .clamp(1, 2);
    final nextH = (_startH +
            (_dy > _snapThresholdY ? 1 : (_dy < -_snapThresholdY ? -1 : 0)))
        .clamp(1, 2);
    if (nextW != _previewW || nextH != _previewH) {
      HapticFeedback.selectionClick();
      setState(() {
        _previewW = nextW;
        _previewH = nextH;
      });
      _emitPreview();
    }
  }

  void _onResizeEnd(DragEndDetails _) {
    final targetW = _previewW;
    final targetH = _previewH;
    setState(() => _resizing = false);
    widget.onResizePreviewChanged(null);
    widget.onResize(targetW, targetH);
  }

  void _onResizeCancel() {
    setState(() => _resizing = false);
    widget.onResizePreviewChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final model = widget.model;
    final isHighlighted = widget.selected || _resizing;
    final displayW = _resizing ? _previewW : model.layout.w;
    final displayH = _resizing ? _previewH : model.layout.h;
    final isShrinkingWidth = _resizing && _startW == 2 && _previewW == 1;
    final isExpandingWidth = _resizing && _startW == 1 && _previewW == 2;
    final sizeLabel = '$displayW×$displayH';
    final targetHeight = displayH >= 2 ? 204.0 : 132.0;

    final tileWidth = widget.availableWidth;
    final cardWidth =
        isShrinkingWidth ? (tileWidth - AppSpacing.sm) / 2 : tileWidth;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Ghost dashed slot behind card while shrinking 2×* → 1×*
        if (isShrinkingWidth)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: 0.04),
                borderRadius: AppRadii.mdAll,
              ),
              child: CustomPaint(
                painter: _DashedSlotPainter(
                  color: c.primary.withValues(alpha: 0.45),
                  radius: AppRadii.md,
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.md),
                    child: Text(
                      'Release for 1×$_previewH',
                      style: JustLynkTypography.labelSm(
                        c.primary.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Align(
          alignment: widget.isRightColumn
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: AppMotion.stateChange,
              curve: AppMotion.stateChangeCurve,
              width: cardWidth,
              constraints: BoxConstraints(minHeight: targetHeight),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: isExpandingWidth
                    ? c.surface.withValues(alpha: 0.55)
                    : c.surface,
                borderRadius: AppRadii.mdAll,
                border: Border.all(
                  color: isHighlighted ? c.primary : c.border,
                  width: isHighlighted ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.drag_indicator_rounded,
                        size: 18,
                        color: isHighlighted ? c.primary : c.onSurfaceVariant,
                      ),
                      const Spacer(),
                      InkWell(
                        borderRadius: AppRadii.fullAll,
                        onTap: widget.onRemove,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: c.surface2,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.border),
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: c.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.compact),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        model.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${model.type.displayName} · ${model.variableKey}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: JustLynkTypography.titleMd(c.onSurface).copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.compact),
                  Row(
                    children: [
                      if (_resizing)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.primary,
                            borderRadius: AppRadii.fullAll,
                          ),
                          child: Text(
                            sizeLabel,
                            style: JustLynkTypography.monoSm(c.onPrimary)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                        )
                      else
                        Text(
                          sizeLabel,
                          style: JustLynkTypography.monoSm(
                            isHighlighted ? c.primary : c.onSurfaceVariant,
                          ),
                        ),
                      const Spacer(),
                      // Visual space reserved for the interactive corner grip overlay
                      const SizedBox(width: 20, height: 18),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        // Bottom-right interactive drag-to-resize hit target (40×40)
        // Kept fixed on the outer slot so gesture arena & pointer stream never drop mid-drag.
        Positioned(
          right: 0,
          bottom: 0,
          child: Semantics(
            label: 'Resize ${model.label}',
            child: RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              gestures: <Type, GestureRecognizerFactory>{
                _ImmediatePanGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                        _ImmediatePanGestureRecognizer>(
                  _ImmediatePanGestureRecognizer.new,
                  (_ImmediatePanGestureRecognizer instance) {
                    instance
                      ..onStart = _onResizeStart
                      ..onUpdate = _onResizeUpdate
                      ..onEnd = _onResizeEnd
                      ..onCancel = _onResizeCancel;
                  },
                ),
              },
              child: SizedBox(
                width: 40,
                height: 40,
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10, bottom: 10),
                    child: ResizeGripIcon(
                      size: 14,
                      color: isHighlighted ? c.primary : c.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SnapSlotCard extends StatelessWidget {
  const _SnapSlotCard({required this.onTap, this.minHeight = 132});

  final VoidCallback onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Material(
      color: c.surface.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.mdAll,
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_circle_outline_rounded,
                size: 22,
                color: c.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.compact),
              Text(
                'Snap slot · 1×1',
                style: JustLynkTypography.labelSm(c.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BuilderIconBtn extends StatelessWidget {
  const _BuilderIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.enabled = true,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool enabled;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? c.primary : c.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.baseAll,
          side: active ? BorderSide.none : BorderSide(color: c.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 20,
              color: active
                  ? c.onPrimary
                  : (enabled ? c.onSurface : c.textMuted),
            ),
          ),
        ),
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter({required this.dotColor});

  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = dotColor;
    const step = 20.0;
    for (double y = step / 2; y < size.height; y += step) {
      for (double x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) {
    return oldDelegate.dotColor != dotColor;
  }
}
