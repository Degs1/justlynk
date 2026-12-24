import 'package:flutter/foundation.dart';

/// Enum values match `DB_SCHEMA.md` §8 (`automations.trigger.type`).
enum AutomationTriggerType {
  variableCondition('variable_condition', 'Variable Condition'),
  deviceStatus('device_status', 'Device Status');

  const AutomationTriggerType(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// Enum values match `DB_SCHEMA.md` §8 (`operator`).
enum ConditionOperator {
  lt('lt', '<', '< Less than'),
  lte('lte', '<=', '<= Less or equal'),
  gt('gt', '>', '> Greater than'),
  gte('gte', '>=', '>= Greater or equal'),
  eq('eq', '==', '== Equals'),
  neq('neq', '!=', '!= Not equal');

  const ConditionOperator(this.apiValue, this.symbol, this.dropdownLabel);
  final String apiValue;
  final String symbol;
  final String dropdownLabel;
}

/// Enum values match `DB_SCHEMA.md` §8 (`actions[].type`).
enum AutomationActionType {
  setVariable('set_variable', 'Set Variable'),
  pushNotification('push_notification', 'Push Notification');

  const AutomationActionType(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

@immutable
class AutomationTrigger {
  const AutomationTrigger({
    required this.type,
    this.variableKey = '',
    this.operator = ConditionOperator.lt,
    this.threshold = '35',
    this.unit = '',
    this.deviceId = '',
    this.deviceName = '',
    this.deviceStatus = 'offline',
    this.durationSec = 300,
  });

  final AutomationTriggerType type;
  final String variableKey;
  final ConditionOperator operator;
  final String threshold;
  final String unit;
  final String deviceId;
  final String deviceName;
  final String deviceStatus; // 'offline' | 'online'
  final int durationSec;

  String get durationLabel {
    if (durationSec >= 3600) return '${durationSec ~/ 3600}h';
    if (durationSec >= 60) return '${durationSec ~/ 60}m';
    return '${durationSec}s';
  }

  String get summary {
    if (type == AutomationTriggerType.variableCondition) {
      final unitSuffix = unit.isEmpty
          ? ''
          : (unit == '%' ? '%' : ' $unit');
      return '$variableKey ${operator.symbol} $threshold$unitSuffix';
    }
    final statusTitle = deviceStatus == 'online' ? 'Online' : 'Offline';
    return '$deviceName is $statusTitle > $durationLabel';
  }

  AutomationTrigger copyWith({
    AutomationTriggerType? type,
    String? variableKey,
    ConditionOperator? operator,
    String? threshold,
    String? unit,
    String? deviceId,
    String? deviceName,
    String? deviceStatus,
    int? durationSec,
  }) {
    return AutomationTrigger(
      type: type ?? this.type,
      variableKey: variableKey ?? this.variableKey,
      operator: operator ?? this.operator,
      threshold: threshold ?? this.threshold,
      unit: unit ?? this.unit,
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      deviceStatus: deviceStatus ?? this.deviceStatus,
      durationSec: durationSec ?? this.durationSec,
    );
  }
}

@immutable
class AutomationAction {
  const AutomationAction({
    required this.type,
    this.variableKey = '',
    this.value = 'true',
    this.unit = '',
    this.notificationMessage = '',
  });

  final AutomationActionType type;
  final String variableKey;
  final String value;
  final String unit;
  final String notificationMessage;

  String get displayValue {
    final lower = value.toLowerCase();
    if (lower == 'true') return 'ON';
    if (lower == 'false') return 'OFF';
    if (unit.isEmpty) return value;
    return unit == '%' ? '$value%' : '$value $unit';
  }

  String get summary {
    if (type == AutomationActionType.pushNotification) {
      return notificationMessage.trim().isEmpty
          ? 'Send Push Notification'
          : 'Notify: ${notificationMessage.trim()}';
    }
    return 'set $variableKey = $displayValue';
  }

  AutomationAction copyWith({
    AutomationActionType? type,
    String? variableKey,
    String? value,
    String? unit,
    String? notificationMessage,
  }) {
    return AutomationAction(
      type: type ?? this.type,
      variableKey: variableKey ?? this.variableKey,
      value: value ?? this.value,
      unit: unit ?? this.unit,
      notificationMessage: notificationMessage ?? this.notificationMessage,
    );
  }
}

@immutable
class AutomationModel {
  const AutomationModel({
    required this.id,
    required this.projectId,
    required this.name,
    required this.enabled,
    this.cooldownSec = 300,
    required this.trigger,
    required this.actions,
    this.runCount = 0,
    this.lastTriggeredLabel,
  });

  /// Readable ID prefixed with `aut_` per `DB_SCHEMA.md`.
  final String id;
  final String projectId;
  final String name;
  final bool enabled;
  final int cooldownSec;
  final AutomationTrigger trigger;
  final List<AutomationAction> actions;
  final int runCount;
  final String? lastTriggeredLabel;

  String get ifSummary => trigger.summary;

  String get thenSummary {
    if (actions.isEmpty) return 'No action configured';
    if (actions.length == 1) return actions.first.summary;
    return '${actions.first.summary} (+${actions.length - 1} more)';
  }

  String get cooldownLabel => '${(cooldownSec / 60).round()} min';

  String get footerStats {
    if (!enabled) {
      return lastTriggeredLabel == null
          ? 'Paused · Never triggered'
          : 'Paused · Last run $lastTriggeredLabel';
    }
    if (runCount == 0 || lastTriggeredLabel == null) {
      return 'Never triggered';
    }
    return 'Last triggered $lastTriggeredLabel · $runCount runs';
  }

  AutomationModel copyWith({
    String? name,
    bool? enabled,
    int? cooldownSec,
    AutomationTrigger? trigger,
    List<AutomationAction>? actions,
    int? runCount,
    String? lastTriggeredLabel,
  }) {
    return AutomationModel(
      id: id,
      projectId: projectId,
      name: name ?? this.name,
      enabled: enabled ?? this.enabled,
      cooldownSec: cooldownSec ?? this.cooldownSec,
      trigger: trigger ?? this.trigger,
      actions: actions ?? this.actions,
      runCount: runCount ?? this.runCount,
      lastTriggeredLabel: lastTriggeredLabel ?? this.lastTriggeredLabel,
    );
  }
}
