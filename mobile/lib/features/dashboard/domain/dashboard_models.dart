import 'package:flutter/foundation.dart';

/// All 12 locked widget types matching `DB_SCHEMA.md` verbatim.
enum WidgetType {
  value(
    'value',
    'Value',
    'Display',
    1,
    1,
    'Live numeric readout',
  ),
  gauge(
    'gauge',
    'Gauge',
    'Display',
    1,
    1,
    'Circular arc indicator',
  ),
  chart(
    'chart',
    'Chart',
    'Display',
    2,
    1,
    'Historical line graph',
  ),
  led(
    'led',
    'LED',
    'Display',
    1,
    1,
    'Status dot indicator',
  ),
  label(
    'label',
    'Label',
    'Display',
    1,
    1,
    'Dynamic text block',
  ),
  temperature(
    'temperature',
    'Temperature',
    'Display',
    1,
    1,
    'Thermal sensor readout',
  ),
  switchControl(
    'switch',
    'Switch',
    'Control',
    1,
    1,
    'Boolean ON/OFF toggle',
  ),
  slider(
    'slider',
    'Slider',
    'Control',
    2,
    1,
    'Numeric range control',
  ),
  button(
    'button',
    'Button',
    'Control',
    1,
    1,
    'Momentary command trigger',
  ),
  joystick(
    'joystick',
    'Joystick',
    'Control',
    2,
    2,
    'Directional control pad',
  ),
  image(
    'image',
    'Image',
    'Media & Location',
    2,
    1,
    'Live camera snapshot',
  ),
  map(
    'map',
    'Map',
    'Media & Location',
    2,
    1,
    'GPS coordinate pin',
  );

  const WidgetType(
    this.apiValue,
    this.displayName,
    this.libraryGroup,
    this.defaultW,
    this.defaultH,
    this.shortDescription,
  );

  final String apiValue;
  final String displayName;
  final String libraryGroup;
  final int defaultW;
  final int defaultH;
  final String shortDescription;

  String get sizeLabel => '$defaultW×$defaultH';

  bool get isNumericType =>
      this == WidgetType.value ||
      this == WidgetType.gauge ||
      this == WidgetType.temperature ||
      this == WidgetType.slider ||
      this == WidgetType.chart;

  static WidgetType fromApi(String raw) {
    for (final t in WidgetType.values) {
      if (t.apiValue == raw) return t;
    }
    return WidgetType.value;
  }
}

@immutable
class WidgetLayout {
  const WidgetLayout({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
  });

  final int x;
  final int y;
  final int w;
  final int h;

  bool get isFullWidth => w >= 2;
  String get sizeTag => '$w×$h';

  WidgetLayout copyWith({int? x, int? y, int? w, int? h}) {
    return WidgetLayout(
      x: x ?? this.x,
      y: y ?? this.y,
      w: w ?? this.w,
      h: h ?? this.h,
    );
  }
}

@immutable
class DashboardWidgetModel {
  const DashboardWidgetModel({
    required this.id,
    required this.type,
    required this.label,
    required this.variableId,
    required this.variableKey,
    required this.layout,
    this.config = const {},
  });

  final String id;
  final WidgetType type;
  final String label;
  final String variableId;
  final String variableKey;
  final WidgetLayout layout;
  final Map<String, dynamic> config;

  DashboardWidgetModel copyWith({
    WidgetType? type,
    String? label,
    String? variableId,
    String? variableKey,
    WidgetLayout? layout,
    Map<String, dynamic>? config,
  }) {
    return DashboardWidgetModel(
      id: id,
      type: type ?? this.type,
      label: label ?? this.label,
      variableId: variableId ?? this.variableId,
      variableKey: variableKey ?? this.variableKey,
      layout: layout ?? this.layout,
      config: config ?? this.config,
    );
  }
}

@immutable
class DashboardModel {
  const DashboardModel({
    required this.id,
    required this.projectId,
    this.gridColumns = 2,
    required this.widgets,
  });

  final String id;
  final String projectId;
  final int gridColumns;
  final List<DashboardWidgetModel> widgets;

  DashboardModel copyWith({
    int? gridColumns,
    List<DashboardWidgetModel>? widgets,
  }) {
    return DashboardModel(
      id: id,
      projectId: projectId,
      gridColumns: gridColumns ?? this.gridColumns,
      widgets: widgets ?? this.widgets,
    );
  }
}
