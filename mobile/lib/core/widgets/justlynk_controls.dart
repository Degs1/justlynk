import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Shared monochrome pill toggle (`48×28`) matching Stitch components.
class JustLynkSwitch extends StatelessWidget {
  const JustLynkSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel = 'Toggle setting',
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Semantics(
      toggled: value,
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: AppMotion.stateChange,
          curve: AppMotion.stateChangeCurve,
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: value ? c.primary : c.surface3,
            borderRadius: AppRadii.fullAll,
            border: value ? null : Border.all(color: c.border),
          ),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: value ? c.onPrimary : c.onSurfaceVariant,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable monochrome text field with optional label, tag, prefix icon, & mono style.
class JustLynkTextField extends StatelessWidget {
  const JustLynkTextField({
    super.key,
    required this.controller,
    this.label,
    this.trailingTag,
    this.hintText,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.mono = false,
    this.maxLines = 1,
    this.readOnly = false,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.suffixWidget,
  });

  final TextEditingController controller;
  final String? label;
  final String? trailingTag;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final IconData? prefixIcon;
  final bool mono;
  final int maxLines;
  final bool readOnly;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final Widget? suffixWidget;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final textStyle = mono
        ? JustLynkTypography.monoSm(c.onSurface).copyWith(fontSize: 13)
        : JustLynkTypography.bodyMd(c.onSurface);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Row(
            children: [
              Text(label!, style: JustLynkTypography.labelMd(c.onSurface)),
              const Spacer(),
              if (trailingTag != null)
                Text(
                  trailingTag!,
                  style: JustLynkTypography.labelSm(c.textMuted),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.compact),
        ],
        TextField(
          controller: controller,
          maxLines: maxLines,
          readOnly: readOnly,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onChanged: onChanged,
          autocorrect: !mono,
          style: textStyle,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: mono
                ? JustLynkTypography.monoSm(c.textMuted)
                : JustLynkTypography.bodyMd(c.textMuted),
            errorText: errorText,
            filled: true,
            fillColor: c.surface,
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, size: 18, color: c.onSurfaceVariant)
                : null,
            suffixIcon: suffixWidget,
            contentPadding: EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: maxLines > 1 ? 12 : 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: AppRadii.baseAll,
              borderSide: BorderSide(color: c.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: AppRadii.baseAll,
              borderSide: BorderSide(color: c.primary),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: AppRadii.baseAll,
              borderSide: const BorderSide(color: AppSemanticColors.errorTint),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: AppRadii.baseAll,
              borderSide: const BorderSide(color: AppSemanticColors.errorTint),
            ),
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: AppSpacing.micro),
          Text(
            helperText!,
            style: JustLynkTypography.bodySm(c.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

/// Compact search input used across Projects, Variables, & Logs lists.
class JustLynkSearchField extends StatelessWidget {
  const JustLynkSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: JustLynkTypography.bodyMd(c.onSurface),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: JustLynkTypography.bodyMd(c.textMuted),
        filled: true,
        fillColor: c.surface,
        isDense: true,
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 18,
          color: c.onSurfaceVariant,
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: c.onSurfaceVariant,
                ),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              )
            : null,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 11,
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
    );
  }
}

/// Shows a subtle Liquid Glass modal bottom sheet with drag handle,
/// keyboard inset padding, and Android system navigation safe area.
Future<T?> showJustLynkSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.65 : 0.32),
    builder: (sheetContext) => _JustLynkSheetShell(builder: builder),
  );
}

class _JustLynkSheetShell extends StatefulWidget {
  const _JustLynkSheetShell({required this.builder});

  final WidgetBuilder builder;

  @override
  State<_JustLynkSheetShell> createState() => _JustLynkSheetShellState();
}

class _JustLynkSheetShellState extends State<_JustLynkSheetShell> {
  Widget? _cachedChild;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Cache sheet body once so keyboard viewInsets ticks never rebuild forms.
    _cachedChild ??= RepaintBoundary(child: widget.builder(context));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final navBar = MediaQuery.viewPaddingOf(context).bottom;
    final topSafe = MediaQuery.viewPaddingOf(context).top;
    // Stable maxHeight prevents full layout thrashing during keyboard slide-up.
    final stableMaxHeight =
        (MediaQuery.sizeOf(context).height - topSafe - 16) * 0.92;
    // Keep Liquid Glass blur continuously active during drag & keyboard input.
    final useBlur = c.liquidGlassEnabled;
    const topRadius = BorderRadius.vertical(
      top: Radius.circular(AppRadii.xl),
    );
    final sheetSurface = c.isDark
        ? const Color(0xFF141414).withValues(alpha: useBlur ? 0.84 : 0.96)
        : Colors.white.withValues(alpha: useBlur ? 0.92 : 0.98);

    final sheetBox = Container(
      key: const ValueKey('justlynk_sheet_body'),
      constraints: BoxConstraints(
        maxHeight: stableMaxHeight > 220 ? stableMaxHeight : 220,
      ),
      decoration: BoxDecoration(
        color: sheetSurface,
        borderRadius: topRadius,
        border: Border(
          top: BorderSide(color: c.glassBorder),
          left: BorderSide(color: c.glassBorder),
          right: BorderSide(color: c.glassBorder),
        ),
        gradient: c.liquidGlassEnabled
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: c.isDark
                    ? [
                        Colors.white.withValues(alpha: 0.06),
                        Colors.transparent,
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.28),
                        Colors.transparent,
                      ],
                stops: const [0.0, 0.22],
              )
            : null,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: keyboard > 0
              ? AppSpacing.compact
              : (navBar > 0 ? navBar : AppSpacing.md),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.compact),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: c.border,
                borderRadius: AppRadii.fullAll,
              ),
            ),
            Flexible(child: _cachedChild!),
          ],
        ),
      ),
    );

    // Keep the widget tree topology constant across keyboard open/close so
    // TextField FocusNodes inside bottom sheets never unmount and drop focus.
    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.only(top: topSafe + 16, bottom: keyboard),
        child: ClipRRect(
          borderRadius: topRadius,
          clipBehavior: Clip.hardEdge,
          child: Stack(
            children: [
              Positioned.fill(
                child: useBlur
                    ? BackdropFilter(
                        filter: ImageFilter.blur(
                          sigmaX: 6,
                          sigmaY: 6,
                          tileMode: TileMode.clamp,
                        ),
                        child: const SizedBox.expand(),
                      )
                    : const SizedBox.shrink(),
              ),
              sheetBox,
            ],
          ),
        ),
      ),
    );
  }
}

/// Reusable confirmation dialog for destructive or security-sensitive actions.
Future<bool> showJustLynkConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final c = dialogContext.jl;
      return AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.lgAll,
          side: BorderSide(color: c.border),
        ),
        title: Text(title, style: JustLynkTypography.headlineMd(c.onBackground)),
        content: Text(
          message,
          style: JustLynkTypography.bodyMd(c.onSurfaceVariant),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancel',
              style: JustLynkTypography.labelMd(c.onSurfaceVariant),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor:
                  destructive ? AppSemanticColors.error : c.primary,
              foregroundColor:
                  destructive ? AppSemanticColors.onError : c.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: AppRadii.baseAll),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result == true;
}

/// High-severity confirmation dialog matching `docs/stitch/confirmation_dialogs/screen.png`
/// that keeps the destructive button disabled until [requiredText] is typed verbatim.
Future<bool> showTypedConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String requiredText,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _TypedConfirmDialog(
      title: title,
      message: message,
      requiredText: requiredText,
      confirmLabel: confirmLabel,
    ),
  );
  return result == true;
}

class _TypedConfirmDialog extends StatefulWidget {
  const _TypedConfirmDialog({
    required this.title,
    required this.message,
    required this.requiredText,
    required this.confirmLabel,
  });

  final String title;
  final String message;
  final String requiredText;
  final String confirmLabel;

  @override
  State<_TypedConfirmDialog> createState() => _TypedConfirmDialogState();
}

class _TypedConfirmDialogState extends State<_TypedConfirmDialog> {
  final TextEditingController _ctrl = TextEditingController();
  bool _matches = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.xlAll,
        side: BorderSide(color: c.border),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppSemanticColors.error.withValues(alpha: 0.16),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppSemanticColors.errorTint.withValues(alpha: 0.45),
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.warning_amber_rounded,
                size: 24,
                color: AppSemanticColors.errorTint,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: JustLynkTypography.headlineMd(c.onBackground),
            ),
            const SizedBox(height: AppSpacing.compact),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: JustLynkTypography.bodySm(c.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                  children: [
                    const TextSpan(text: 'Type '),
                    TextSpan(
                      text: widget.requiredText,
                      style: JustLynkTypography.monoSm(c.onSurface)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    const TextSpan(text: ' to confirm'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.compact),
            JustLynkTextField(
              controller: _ctrl,
              hintText: widget.requiredText,
              onChanged: (v) {
                final next = v.trim() == widget.requiredText;
                if (next != _matches) setState(() => _matches = next);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.onSurface,
                      side: BorderSide(color: c.border),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.baseAll,
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton(
                    onPressed:
                        _matches ? () => Navigator.of(context).pop(true) : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppSemanticColors.error,
                      disabledBackgroundColor:
                          AppSemanticColors.error.withValues(alpha: 0.35),
                      foregroundColor: AppSemanticColors.onError,
                      disabledForegroundColor:
                          AppSemanticColors.onError.withValues(alpha: 0.6),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.baseAll,
                      ),
                    ),
                    child: Text(widget.confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Revoke credentials confirmation bottom sheet matching `docs/stitch/confirmation_dialogs/screen.png`.
Future<bool> showRevokeConfirmSheet({
  required BuildContext context,
  required String title,
  required String targetName,
  required String description,
  required String confirmLabel,
}) async {
  final result = await showJustLynkSheet<bool>(
    context: context,
    builder: (sheetCtx) {
      final c = sheetCtx.jl;
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: JustLynkTypography.headlineMd(c.onBackground)),
            const SizedBox(height: AppSpacing.compact),
            Text.rich(
              TextSpan(
                style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                children: [
                  TextSpan(
                    text: targetName,
                    style: JustLynkTypography.monoSm(c.onSurface)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: ' $description'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.onSurface,
                      side: BorderSide(color: c.border),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.baseAll,
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppSemanticColors.error,
                      foregroundColor: AppSemanticColors.onError,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.baseAll,
                      ),
                    ),
                    child: Text(confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result == true;
}

/// Copies text to clipboard and displays a clean monochrome snackbar.
Future<void> copyWithFeedback(
  BuildContext context,
  String value, {
  String label = 'Copied to clipboard',
}) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (!context.mounted) return;
  final c = context.jl;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.baseAll,
          side: BorderSide(color: c.border),
        ),
        duration: const Duration(milliseconds: 1800),
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              size: 16,
              color: AppSemanticColors.successTint,
            ),
            const SizedBox(width: AppSpacing.compact),
            Text(label, style: JustLynkTypography.bodySm(c.onSurface)),
          ],
        ),
      ),
    );
}
