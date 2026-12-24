import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/justlynk_controls.dart';
import 'user_prefs_controller.dart';

/// Bottom sheet accent picker matching `docs/stitch/accent_color/screen.png`.
Future<void> showAccentColorSheet(BuildContext context) {
  return showJustLynkSheet<void>(
    context: context,
    builder: (_) => const _AccentColorSheet(),
  );
}

class _AccentColorSheet extends ConsumerWidget {
  const _AccentColorSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.jl;
    final themeState = ref.watch(themeControllerProvider);
    final themeCtrl = ref.read(themeControllerProvider.notifier);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.compact,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Accent Color',
                      style: JustLynkTypography.headlineMd(c.onBackground),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Semantic status colors remain unchanged.',
                      style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: c.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Live preview strip showing accent vs independent semantic dots
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: c.background,
              borderRadius: AppRadii.mdAll,
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: c.primary,
                    borderRadius: AppRadii.fullAll,
                  ),
                  child: Text(
                    'Active',
                    style: JustLynkTypography.labelSm(c.onPrimary)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                JustLynkSwitch(value: true, onChanged: (_) {}),
                const Spacer(),
                const _SemanticPreviewDot(color: AppSemanticColors.successTint),
                const SizedBox(width: 6),
                const _SemanticPreviewDot(color: AppSemanticColors.warningTint),
                const SizedBox(width: 6),
                const _SemanticPreviewDot(color: AppSemanticColors.errorTint),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 2-column preset grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
              mainAxisExtent: 68,
            ),
            itemCount: AppAccentPresets.all.length,
            itemBuilder: (context, index) {
              final preset = AppAccentPresets.all[index];
              final selected =
                  (preset.isDefault && themeState.customAccent == null) ||
                      themeState.customAccent?.toARGB32() ==
                          preset.color.toARGB32();
              return Material(
                color: selected ? c.surface2 : c.background,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.mdAll,
                  side: BorderSide(
                    color: selected ? c.primary : c.border,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    themeCtrl.setAccentColor(
                      preset.isDefault ? null : preset.color,
                    );
                    ref
                        .read(userPrefsControllerProvider.notifier)
                        .syncToBackend(accentHex: preset.hex);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: preset.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: preset.isDefault
                                  ? c.border
                                  : Colors.transparent,
                            ),
                          ),
                          child: selected
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: preset.color.computeLuminance() > 0.45
                                      ? const Color(0xFF09090B)
                                      : Colors.white,
                                )
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                preset.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: JustLynkTypography.labelSm(c.onSurface)
                                    .copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                preset.hex,
                                style: JustLynkTypography.monoSm(
                                  c.onSurfaceVariant,
                                ).copyWith(fontSize: 10.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SemanticPreviewDot extends StatelessWidget {
  const _SemanticPreviewDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
