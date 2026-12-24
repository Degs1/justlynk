import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../dashboard/domain/dashboard_models.dart';
import '../../projects/domain/project_models.dart';
import '../../variables/domain/variable_models.dart';
import '../domain/template_models.dart';

const List<TemplateModel> _builtInTemplates = [
  TemplateModel(
    id: 'tpl_greenhouse',
    name: 'Smart Greenhouse Kit',
    shortDescription: 'Automated irrigation & climate monitoring',
    fullDescription:
        'Monitor temperature, humidity, and soil moisture with automated water pump control.',
    category: 'Agriculture',
    protocols: ['MQTT', 'HTTP', 'WS'],
    hardwareBadge: 'ESP32',
    iconKind: ProjectIconKind.leaf,
    featured: true,
    variables: [
      TemplateVariableSpec(
        identifier: 'temperature',
        label: 'Temperature',
        dataType: VariableDataType.float,
        accessMode: VariableAccessMode.telemetryOnly,
        unit: '°C',
        initialValue: '27.4',
      ),
      TemplateVariableSpec(
        identifier: 'soil_moisture',
        label: 'Soil Moisture',
        dataType: VariableDataType.float,
        accessMode: VariableAccessMode.rw,
        unit: '%',
        initialValue: '64',
      ),
      TemplateVariableSpec(
        identifier: 'pump_status',
        label: 'Water Pump',
        dataType: VariableDataType.boolean,
        accessMode: VariableAccessMode.rw,
        initialValue: 'true',
      ),
      TemplateVariableSpec(
        identifier: 'fan_rpm',
        label: 'Fan RPM',
        dataType: VariableDataType.integer,
        accessMode: VariableAccessMode.commandOnly,
        unit: '%',
        initialValue: '70',
      ),
      TemplateVariableSpec(
        identifier: 'grow_light',
        label: 'Grow Light',
        dataType: VariableDataType.boolean,
        accessMode: VariableAccessMode.rw,
        initialValue: 'true',
      ),
    ],
    widgets: [
      TemplateWidgetSpec(
        type: WidgetType.temperature,
        label: 'Temperature',
        variableKey: 'temperature',
        config: {'unit': '°C', 'trend': '+0.4 °C / 1h'},
      ),
      TemplateWidgetSpec(
        type: WidgetType.gauge,
        label: 'Soil Moisture',
        variableKey: 'soil_moisture',
        config: {'unit': '%', 'min': 0, 'max': 100},
      ),
      TemplateWidgetSpec(
        type: WidgetType.switchControl,
        label: 'Water Pump',
        variableKey: 'pump_status',
      ),
      TemplateWidgetSpec(
        type: WidgetType.chart,
        label: 'Climate Trend',
        variableKey: 'temperature',
        w: 2,
      ),
      TemplateWidgetSpec(
        type: WidgetType.led,
        label: 'Grow Light',
        variableKey: 'grow_light',
      ),
      TemplateWidgetSpec(
        type: WidgetType.slider,
        label: 'Fan Speed',
        variableKey: 'fan_rpm',
        w: 2,
        config: {'unit': '%', 'min': 0, 'max': 100},
      ),
    ],
  ),
  TemplateModel(
    id: 'tpl_power_monitor',
    name: 'Home Power Monitor',
    shortDescription: 'Gauge, Chart, Value · Voltage/Current/Watt',
    fullDescription:
        'Track household line voltage, live current draw, and total wattage with a remote breaker toggle.',
    category: 'Energy',
    protocols: ['MQTT', 'HTTP'],
    hardwareBadge: 'ESP32',
    iconKind: ProjectIconKind.bolt,
    variables: [
      TemplateVariableSpec(
        identifier: 'voltage',
        label: 'Line Voltage',
        dataType: VariableDataType.float,
        accessMode: VariableAccessMode.telemetryOnly,
        unit: 'V',
        initialValue: '221.4',
      ),
      TemplateVariableSpec(
        identifier: 'current_a',
        label: 'Current Draw',
        dataType: VariableDataType.float,
        accessMode: VariableAccessMode.telemetryOnly,
        unit: 'A',
        initialValue: '4.8',
      ),
      TemplateVariableSpec(
        identifier: 'wattage',
        label: 'Power Usage',
        dataType: VariableDataType.integer,
        accessMode: VariableAccessMode.telemetryOnly,
        unit: 'W',
        initialValue: '1062',
      ),
      TemplateVariableSpec(
        identifier: 'breaker_on',
        label: 'Main Relay',
        dataType: VariableDataType.boolean,
        accessMode: VariableAccessMode.rw,
        initialValue: 'true',
      ),
    ],
    widgets: [
      TemplateWidgetSpec(
        type: WidgetType.gauge,
        label: 'Line Voltage',
        variableKey: 'voltage',
        config: {'unit': 'V', 'min': 180, 'max': 250},
      ),
      TemplateWidgetSpec(
        type: WidgetType.value,
        label: 'Power Usage',
        variableKey: 'wattage',
        config: {'unit': 'W', 'led_label': 'Load Active'},
      ),
      TemplateWidgetSpec(
        type: WidgetType.chart,
        label: 'Load Trend',
        variableKey: 'wattage',
        w: 2,
      ),
      TemplateWidgetSpec(
        type: WidgetType.switchControl,
        label: 'Main Relay',
        variableKey: 'breaker_on',
      ),
    ],
  ),
  TemplateModel(
    id: 'tpl_water_tank',
    name: 'Water Tank Level Control',
    shortDescription: 'Gauge, Switch, LED · Ultrasonic · Auto pump',
    fullDescription:
        'Read ultrasonic water tank level continuously and automate refill pump control with overflow warning LED.',
    category: 'Smart Home',
    protocols: ['MQTT'],
    hardwareBadge: 'ESP8266',
    iconKind: ProjectIconKind.droplet,
    variables: [
      TemplateVariableSpec(
        identifier: 'tank_level',
        label: 'Tank Level',
        dataType: VariableDataType.integer,
        accessMode: VariableAccessMode.telemetryOnly,
        unit: '%',
        initialValue: '72',
      ),
      TemplateVariableSpec(
        identifier: 'pump_relay',
        label: 'Refill Pump',
        dataType: VariableDataType.boolean,
        accessMode: VariableAccessMode.rw,
        initialValue: 'false',
      ),
      TemplateVariableSpec(
        identifier: 'overflow_led',
        label: 'Overflow Alert',
        dataType: VariableDataType.boolean,
        accessMode: VariableAccessMode.telemetryOnly,
        initialValue: 'false',
      ),
    ],
    widgets: [
      TemplateWidgetSpec(
        type: WidgetType.gauge,
        label: 'Tank Level',
        variableKey: 'tank_level',
        config: {'unit': '%', 'min': 0, 'max': 100, 'warn_below': 20},
      ),
      TemplateWidgetSpec(
        type: WidgetType.switchControl,
        label: 'Refill Pump',
        variableKey: 'pump_relay',
      ),
      TemplateWidgetSpec(
        type: WidgetType.led,
        label: 'Overflow Alert',
        variableKey: 'overflow_led',
      ),
      TemplateWidgetSpec(
        type: WidgetType.button,
        label: 'Prime Pump',
        variableKey: 'pump_relay',
        config: {'command_value': 'true'},
      ),
    ],
  ),
  TemplateModel(
    id: 'tpl_rc_rover',
    name: 'RC Rover Controller',
    shortDescription: 'Joystick, Image stream, GPS Map pin',
    fullDescription:
        'Low-latency WebSocket cockpit for wheeled rovers with directional joystick, live camera feed, and GPS tracking.',
    category: 'Robotics',
    protocols: ['WebSocket'],
    hardwareBadge: 'ESP32-CAM',
    iconKind: ProjectIconKind.compass,
    variables: [
      TemplateVariableSpec(
        identifier: 'drive_vector',
        label: 'Drive Vector',
        dataType: VariableDataType.string,
        accessMode: VariableAccessMode.commandOnly,
        initialValue: '0,0',
      ),
      TemplateVariableSpec(
        identifier: 'cam_stream',
        label: 'Camera Snapshot',
        dataType: VariableDataType.string,
        accessMode: VariableAccessMode.telemetryOnly,
        initialValue: '',
      ),
      TemplateVariableSpec(
        identifier: 'gps_coords',
        label: 'Rover Location',
        dataType: VariableDataType.string,
        accessMode: VariableAccessMode.telemetryOnly,
        initialValue: '-6.2088, 106.8456',
      ),
      TemplateVariableSpec(
        identifier: 'horn_btn',
        label: 'Signal Horn',
        dataType: VariableDataType.boolean,
        accessMode: VariableAccessMode.commandOnly,
        initialValue: 'false',
      ),
    ],
    widgets: [
      TemplateWidgetSpec(
        type: WidgetType.image,
        label: 'Camera Feed',
        variableKey: 'cam_stream',
        w: 2,
      ),
      TemplateWidgetSpec(
        type: WidgetType.joystick,
        label: 'Drive Control',
        variableKey: 'drive_vector',
        w: 2,
        h: 2,
      ),
      TemplateWidgetSpec(
        type: WidgetType.map,
        label: 'GPS Pin',
        variableKey: 'gps_coords',
        w: 2,
      ),
      TemplateWidgetSpec(
        type: WidgetType.button,
        label: 'Signal Horn',
        variableKey: 'horn_btn',
      ),
    ],
  ),
  TemplateModel(
    id: 'tpl_room_climate',
    name: 'Room Climate & Air Quality',
    shortDescription: 'Temperature, Chart, Alert automation',
    fullDescription:
        'Keep indoor spaces healthy with continuous temperature, relative humidity, and CO₂ monitoring.',
    category: 'Smart Home',
    protocols: ['MQTT'],
    hardwareBadge: 'ESP32',
    iconKind: ProjectIconKind.home,
    variables: [
      TemplateVariableSpec(
        identifier: 'temperature',
        label: 'Room Temp',
        dataType: VariableDataType.float,
        accessMode: VariableAccessMode.telemetryOnly,
        unit: '°C',
        initialValue: '24.6',
      ),
      TemplateVariableSpec(
        identifier: 'co2_ppm',
        label: 'CO₂ Level',
        dataType: VariableDataType.integer,
        accessMode: VariableAccessMode.telemetryOnly,
        unit: 'ppm',
        initialValue: '612',
      ),
      TemplateVariableSpec(
        identifier: 'humidity',
        label: 'Humidity',
        dataType: VariableDataType.integer,
        accessMode: VariableAccessMode.telemetryOnly,
        unit: '%',
        initialValue: '54',
      ),
      TemplateVariableSpec(
        identifier: 'air_alert',
        label: 'Vent Alert',
        dataType: VariableDataType.boolean,
        accessMode: VariableAccessMode.telemetryOnly,
        initialValue: 'false',
      ),
    ],
    widgets: [
      TemplateWidgetSpec(
        type: WidgetType.temperature,
        label: 'Room Temp',
        variableKey: 'temperature',
        config: {'unit': '°C', 'trend': 'Optimal'},
      ),
      TemplateWidgetSpec(
        type: WidgetType.value,
        label: 'CO₂ Level',
        variableKey: 'co2_ppm',
        config: {'unit': 'ppm', 'led_label': 'Good Air'},
      ),
      TemplateWidgetSpec(
        type: WidgetType.chart,
        label: 'Climate History',
        variableKey: 'temperature',
        w: 2,
      ),
      TemplateWidgetSpec(
        type: WidgetType.led,
        label: 'Vent Alert',
        variableKey: 'air_alert',
      ),
    ],
  ),
];

final templatesProvider = Provider<List<TemplateModel>>((ref) {
  return _builtInTemplates;
});
