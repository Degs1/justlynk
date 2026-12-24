import 'package:flutter/foundation.dart';

import '../../dashboard/domain/dashboard_models.dart';
import '../../projects/domain/project_models.dart';
import '../../variables/domain/variable_models.dart';

@immutable
class TemplateVariableSpec {
  const TemplateVariableSpec({
    required this.identifier,
    required this.label,
    required this.dataType,
    required this.accessMode,
    this.unit = '',
    this.initialValue = '0',
  });

  final String identifier;
  final String label;
  final VariableDataType dataType;
  final VariableAccessMode accessMode;
  final String unit;
  final String initialValue;
}

@immutable
class TemplateWidgetSpec {
  const TemplateWidgetSpec({
    required this.type,
    required this.label,
    required this.variableKey,
    this.w = 1,
    this.h = 1,
    this.config = const {},
  });

  final WidgetType type;
  final String label;
  final String variableKey;
  final int w;
  final int h;
  final Map<String, dynamic> config;
}

@immutable
class TemplateModel {
  const TemplateModel({
    required this.id,
    required this.name,
    required this.shortDescription,
    required this.fullDescription,
    required this.category,
    required this.protocols,
    required this.hardwareBadge,
    required this.iconKind,
    required this.variables,
    required this.widgets,
    this.featured = false,
  });

  final String id;
  final String name;
  final String shortDescription;
  final String fullDescription;
  final String category;
  final List<String> protocols;
  final String hardwareBadge;
  final ProjectIconKind iconKind;
  final List<TemplateVariableSpec> variables;
  final List<TemplateWidgetSpec> widgets;
  final bool featured;

  String get protocolSummary => protocols.join('/');

  String get metaSummary =>
      '${widgets.length} Widgets · ${variables.length} Variables · $hardwareBadge';
}
