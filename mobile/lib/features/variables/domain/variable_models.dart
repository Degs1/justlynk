import 'package:flutter/foundation.dart';

/// Enum values match `DB_SCHEMA.md` verbatim.
enum VariableDataType {
  float('float', 'Float', '0.0'),
  integer('integer', 'Integer', '42'),
  boolean('boolean', 'Boolean', 'true'),
  string('string', 'String', '"abc"');

  const VariableDataType(this.apiValue, this.label, this.sample);
  final String apiValue;
  final String label;
  final String sample;
}

/// Enum values match `DB_SCHEMA.md` (`rw` | `telemetry_only` | `command_only`).
enum VariableAccessMode {
  rw('rw', 'Read & Write'),
  telemetryOnly('telemetry_only', 'Telemetry Only'),
  commandOnly('command_only', 'Command Only');

  const VariableAccessMode(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

@immutable
class VariableModel {
  const VariableModel({
    required this.id,
    required this.projectId,
    required this.identifier,
    required this.label,
    required this.dataType,
    required this.accessMode,
    required this.unit,
    required this.defaultValue,
    required this.currentValue,
    required this.linkedWidgetsCount,
    required this.updatedAgo,
  });

  final String id;
  final String projectId;
  final String identifier;
  final String label;
  final VariableDataType dataType;
  final VariableAccessMode accessMode;
  final String unit;
  final String defaultValue;
  final String currentValue;
  final int linkedWidgetsCount;
  final String updatedAgo;

  String get displayValue =>
      dataType == VariableDataType.string && !currentValue.startsWith('"')
          ? '"$currentValue"'
          : currentValue;

  bool get isBooleanTrue =>
      dataType == VariableDataType.boolean &&
      currentValue.toLowerCase() == 'true';

  VariableModel copyWith({
    String? identifier,
    String? label,
    VariableDataType? dataType,
    VariableAccessMode? accessMode,
    String? unit,
    String? defaultValue,
    String? currentValue,
    int? linkedWidgetsCount,
    String? updatedAgo,
  }) {
    return VariableModel(
      id: id,
      projectId: projectId,
      identifier: identifier ?? this.identifier,
      label: label ?? this.label,
      dataType: dataType ?? this.dataType,
      accessMode: accessMode ?? this.accessMode,
      unit: unit ?? this.unit,
      defaultValue: defaultValue ?? this.defaultValue,
      currentValue: currentValue ?? this.currentValue,
      linkedWidgetsCount: linkedWidgetsCount ?? this.linkedWidgetsCount,
      updatedAgo: updatedAgo ?? this.updatedAgo,
    );
  }
}
