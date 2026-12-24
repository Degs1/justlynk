import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_sync.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/justlynk_controls.dart';
import '../domain/project_models.dart';
import 'projects_controller.dart';

/// Opens the `New Project` bottom sheet matching
/// `docs/stitch/create_project_bottom_sheet/screen.png`.
Future<ProjectModel?> showCreateProjectSheet(BuildContext context) {
  return showJustLynkSheet<ProjectModel>(
    context: context,
    builder: (_) => const CreateProjectSheet(),
  );
}

class CreateProjectSheet extends ConsumerStatefulWidget {
  const CreateProjectSheet({super.key});

  @override
  ConsumerState<CreateProjectSheet> createState() => _CreateProjectSheetState();
}

class _CreateProjectSheetState extends ConsumerState<CreateProjectSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  ProjectIconKind _selectedIcon = ProjectIconKind.leaf;
  bool _startFromTemplate = false;
  bool _submitting = false;
  String? _nameError;

  static const List<ProjectIconKind> _iconChoices = [
    ProjectIconKind.leaf,
    ProjectIconKind.bolt,
    ProjectIconKind.home,
    ProjectIconKind.chip,
    ProjectIconKind.droplet,
    ProjectIconKind.compass,
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Project name is required');
      return;
    }

    setState(() {
      _submitting = true;
      _nameError = null;
    });
    try {
      final created =
          await ref.read(projectsControllerProvider.notifier).createProject(
                name: name,
                description: _descController.text,
                icon: _selectedIcon,
                templateId: _startFromTemplate ? 'tpl_greenhouse' : null,
              );
      if (mounted) Navigator.of(context).pop(created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(extractApiError(e, fallback: 'Failed to create project')),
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
          // Header
          Row(
            children: [
              Text(
                'New Project',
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
          const SizedBox(height: AppSpacing.md),

          // Icon Picker
          Text(
            'Project icon',
            style: JustLynkTypography.labelMd(c.onSurface),
          ),
          const SizedBox(height: AppSpacing.compact),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final icon in _iconChoices)
                InkWell(
                  borderRadius: AppRadii.fullAll,
                  onTap: () => setState(() => _selectedIcon = icon),
                  child: AnimatedContainer(
                    duration: AppMotion.stateChange,
                    curve: AppMotion.stateChangeCurve,
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _selectedIcon == icon ? c.primary : c.surface2,
                      shape: BoxShape.circle,
                      border: _selectedIcon == icon
                          ? null
                          : Border.all(color: c.border),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icon.iconData,
                      size: 20,
                      color: _selectedIcon == icon
                          ? c.onPrimary
                          : c.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Name
          JustLynkTextField(
            controller: _nameController,
            label: 'Project name',
            trailingTag: 'Required',
            hintText: 'Smart Greenhouse',
            errorText: _nameError,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: AppSpacing.md),

          // Description
          JustLynkTextField(
            controller: _descController,
            label: 'Description',
            trailingTag: 'Optional',
            hintText: 'Automated hydroponic & soil monitoring',
            maxLines: 3,
          ),
          const SizedBox(height: AppSpacing.md),

          // Start from Template toggle
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadii.baseAll,
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.dashboard_customize_outlined,
                  size: 20,
                  color: c.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Start from a Template',
                        style: JustLynkTypography.labelMd(c.onSurface),
                      ),
                      Text(
                        'Pre-load widgets & variables',
                        style: JustLynkTypography.bodySm(c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                JustLynkSwitch(
                  value: _startFromTemplate,
                  semanticLabel: 'Start from a template',
                  onChanged: (v) => setState(() => _startFromTemplate = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.compact),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              borderRadius: AppRadii.smAll,
              onTap: () {
                Navigator.of(context).pop();
                context.go('/templates');
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                child: Text(
                  'Or browse pre-built templates →',
                  style: JustLynkTypography.labelSm(c.onSurfaceVariant),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Actions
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
                  label: 'Create Project',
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
