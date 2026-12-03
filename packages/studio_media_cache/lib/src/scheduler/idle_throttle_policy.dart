/// Idle / playback / thermal / battery / disk throttle policy.
/// Web-safe: this library does not import the dart IO library.
library;

import 'scheduler_exceptions.dart';

/// Device thermal state reported to the scheduler.
enum SchedulerThermalState {
  nominal,
  fair,
  serious,
  critical;

  String get wireName => name;

  static SchedulerThermalState fromWire(String raw) {
    for (final value in SchedulerThermalState.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'Unknown SchedulerThermalState: $raw',
    );
  }
}

/// Stable throttle reason codes. Wire form is the screaming-snake name.
enum SchedulerThrottleReason {
  none('NONE', '调度就绪', 'Scheduler ready'),
  playbackActive('PLAYBACK_ACTIVE', '正在播放，后台作业已暂停或降并发', 'Playback is active; background work is paused or reduced'),
  waitingIdleWindow('WAITING_IDLE_WINDOW', '尚未达到空闲恢复窗口', 'Still waiting for the idle resume window'),
  lowBattery('LOW_BATTERY', '电量低于阈值且未在充电，已自动暂停', 'Battery is below the threshold and the device is not charging; work is paused'),
  thermalThrottled('THERMAL_THROTTLED', '设备处于严重或临界热状态，已自动暂停', 'Thermal state is serious or critical; work is paused'),
  thermalFairReduced('THERMAL_FAIR_REDUCED', '设备较热，已降低后台并发', 'Thermal state is fair; concurrency is reduced'),
  insufficientDiskBudget('INSUFFICIENT_DISK_BUDGET', '可用磁盘预算不足，已自动暂停', 'Available disk budget is insufficient; work is paused');

  const SchedulerThrottleReason(this.wireName, this.messageZh, this.messageEn);

  /// Stable machine code such as `PLAYBACK_ACTIVE`.
  final String wireName;
  final String messageZh;
  final String messageEn;

  static SchedulerThrottleReason fromWire(String raw) {
    for (final value in SchedulerThrottleReason.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'Unknown SchedulerThrottleReason: $raw',
    );
  }
}

/// Precedence used to pick a single primary reason when several apply.
const List<SchedulerThrottleReason> kThrottleReasonPrecedence = [
  SchedulerThrottleReason.insufficientDiskBudget,
  SchedulerThrottleReason.thermalThrottled,
  SchedulerThrottleReason.lowBattery,
  SchedulerThrottleReason.playbackActive,
  SchedulerThrottleReason.waitingIdleWindow,
  SchedulerThrottleReason.thermalFairReduced,
];

/// Explicit runtime inputs. The policy never reads a wall clock itself.
final class SchedulerRuntimeSignals {
  SchedulerRuntimeSignals({
    required this.isPlaying,
    required this.lastActivityAt,
    required this.now,
    required this.batteryLevelPercent,
    required this.isCharging,
    required this.thermalState,
    required this.availableDiskBudgetBytes,
  }) {
    if (batteryLevelPercent < 0 || batteryLevelPercent > 100) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'batteryLevelPercent must be between 0 and 100',
      );
    }
    if (availableDiskBudgetBytes < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'availableDiskBudgetBytes must be >= 0',
      );
    }
  }

  final bool isPlaying;

  /// Last user interaction or playback-stop timestamp (UTC).
  final DateTime lastActivityAt;

  /// Caller-supplied current time (UTC). Used instead of a wall clock.
  final DateTime now;

  /// Battery charge 0–100.
  final int batteryLevelPercent;

  final bool isCharging;
  final SchedulerThermalState thermalState;

  /// Remaining disk budget in bytes, before this scheduler's reservations
  /// are subtracted by [BackgroundMediaJobScheduler].
  final int availableDiskBudgetBytes;

  Map<String, Object?> toJson() => {
        'availableDiskBudgetBytes': availableDiskBudgetBytes,
        'batteryLevelPercent': batteryLevelPercent,
        'isCharging': isCharging,
        'isPlaying': isPlaying,
        'lastActivityAt': lastActivityAt.toUtc().toIso8601String(),
        'now': now.toUtc().toIso8601String(),
        'thermalState': thermalState.wireName,
      };

  factory SchedulerRuntimeSignals.fromJson(Object? json) {
    final map = _asObject(json, 'SchedulerRuntimeSignals');
    return SchedulerRuntimeSignals(
      isPlaying: _requireBool(map, 'isPlaying'),
      lastActivityAt: _requireDateTime(map, 'lastActivityAt'),
      now: _requireDateTime(map, 'now'),
      batteryLevelPercent: _requireInt(map, 'batteryLevelPercent'),
      isCharging: _requireBool(map, 'isCharging'),
      thermalState: SchedulerThermalState.fromWire(
        _requireString(map, 'thermalState'),
      ),
      availableDiskBudgetBytes: _requireInt(map, 'availableDiskBudgetBytes'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SchedulerRuntimeSignals &&
      other.isPlaying == isPlaying &&
      other.lastActivityAt.toUtc() == lastActivityAt.toUtc() &&
      other.now.toUtc() == now.toUtc() &&
      other.batteryLevelPercent == batteryLevelPercent &&
      other.isCharging == isCharging &&
      other.thermalState == thermalState &&
      other.availableDiskBudgetBytes == availableDiskBudgetBytes;

  @override
  int get hashCode => Object.hash(
        isPlaying,
        lastActivityAt.toUtc(),
        now.toUtc(),
        batteryLevelPercent,
        isCharging,
        thermalState,
        availableDiskBudgetBytes,
      );

  SchedulerRuntimeSignals copyWith({
    bool? isPlaying,
    DateTime? lastActivityAt,
    DateTime? now,
    int? batteryLevelPercent,
    bool? isCharging,
    SchedulerThermalState? thermalState,
    int? availableDiskBudgetBytes,
  }) {
    return SchedulerRuntimeSignals(
      isPlaying: isPlaying ?? this.isPlaying,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      now: now ?? this.now,
      batteryLevelPercent: batteryLevelPercent ?? this.batteryLevelPercent,
      isCharging: isCharging ?? this.isCharging,
      thermalState: thermalState ?? this.thermalState,
      availableDiskBudgetBytes:
          availableDiskBudgetBytes ?? this.availableDiskBudgetBytes,
    );
  }
}

/// Configuration for idle resume, playback, thermal, battery and disk gates.
final class IdleThrottlePolicy {
  IdleThrottlePolicy({
    this.idleConcurrency = 2,
    this.playbackConcurrency = 0,
    this.idleResumeDelay = const Duration(seconds: 5),
    this.lowBatteryThresholdPercent = 20,
    this.fairThermalMaxConcurrency = 1,
    this.minAvailableDiskBudgetBytes = 0,
  }) {
    if (idleConcurrency < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'idleConcurrency must be >= 0',
      );
    }
    if (playbackConcurrency < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'playbackConcurrency must be >= 0',
      );
    }
    if (idleResumeDelay.isNegative) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'idleResumeDelay must be >= 0',
      );
    }
    if (lowBatteryThresholdPercent < 0 || lowBatteryThresholdPercent > 100) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'lowBatteryThresholdPercent must be between 0 and 100',
      );
    }
    if (fairThermalMaxConcurrency != null && fairThermalMaxConcurrency! < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'fairThermalMaxConcurrency must be >= 0',
      );
    }
    if (minAvailableDiskBudgetBytes < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'minAvailableDiskBudgetBytes must be >= 0',
      );
    }
  }

  /// Default policy used when the caller does not supply one.
  static final defaults = IdleThrottlePolicy();

  /// Max concurrent jobs while idle and fully recovered.
  final int idleConcurrency;

  /// Max concurrent jobs while [SchedulerRuntimeSignals.isPlaying] is true.
  /// `0` means a full pause during playback.
  final int playbackConcurrency;

  /// Wait this long after [SchedulerRuntimeSignals.lastActivityAt] before
  /// restoring [idleConcurrency].
  final Duration idleResumeDelay;

  /// When the device is not charging and the battery is strictly below this
  /// percent, all work is paused.
  final int lowBatteryThresholdPercent;

  /// Optional concurrency cap applied when the thermal state is `fair`.
  /// `null` leaves concurrency unchanged for the fair state.
  final int? fairThermalMaxConcurrency;

  /// Pause when [SchedulerRuntimeSignals.availableDiskBudgetBytes] is
  /// strictly below this floor.
  final int minAvailableDiskBudgetBytes;

  /// Deterministically evaluate [signals] against this policy.
  ThrottleDecision evaluate(SchedulerRuntimeSignals signals) {
    final reasons = <SchedulerThrottleReason>[];
    var allowed = idleConcurrency;
    var paused = false;

    if (signals.availableDiskBudgetBytes < minAvailableDiskBudgetBytes) {
      reasons.add(SchedulerThrottleReason.insufficientDiskBudget);
      paused = true;
    }

    if (signals.thermalState == SchedulerThermalState.serious ||
        signals.thermalState == SchedulerThermalState.critical) {
      reasons.add(SchedulerThrottleReason.thermalThrottled);
      paused = true;
    }

    if (!signals.isCharging &&
        signals.batteryLevelPercent < lowBatteryThresholdPercent) {
      reasons.add(SchedulerThrottleReason.lowBattery);
      paused = true;
    }

    if (signals.isPlaying) {
      reasons.add(SchedulerThrottleReason.playbackActive);
      if (playbackConcurrency <= 0) {
        paused = true;
      } else if (!paused) {
        allowed = allowed < playbackConcurrency ? allowed : playbackConcurrency;
      }
    } else {
      final readyAt = signals.lastActivityAt.toUtc().add(idleResumeDelay);
      if (signals.now.toUtc().isBefore(readyAt)) {
        reasons.add(SchedulerThrottleReason.waitingIdleWindow);
        paused = true;
      }
    }

    if (!paused &&
        signals.thermalState == SchedulerThermalState.fair &&
        fairThermalMaxConcurrency != null) {
      final cap = fairThermalMaxConcurrency!;
      if (allowed > cap) {
        allowed = cap;
        reasons.add(SchedulerThrottleReason.thermalFairReduced);
      }
      if (allowed <= 0) {
        paused = true;
      }
    }

    if (paused) {
      allowed = 0;
    }

    final primary = reasons.isEmpty
        ? SchedulerThrottleReason.none
        : _primaryReason(reasons);

    return ThrottleDecision(
      allowedConcurrency: allowed,
      isPaused: paused,
      primaryReason: primary,
      reasons: reasons,
      messageZh: primary.messageZh,
      messageEn: primary.messageEn,
    );
  }

  Map<String, Object?> toJson() => {
        'fairThermalMaxConcurrency': fairThermalMaxConcurrency,
        'idleConcurrency': idleConcurrency,
        'idleResumeDelayMs': idleResumeDelay.inMilliseconds,
        'lowBatteryThresholdPercent': lowBatteryThresholdPercent,
        'minAvailableDiskBudgetBytes': minAvailableDiskBudgetBytes,
        'playbackConcurrency': playbackConcurrency,
      };

  factory IdleThrottlePolicy.fromJson(Object? json) {
    final map = _asObject(json, 'IdleThrottlePolicy');
    return IdleThrottlePolicy(
      idleConcurrency: _requireInt(map, 'idleConcurrency'),
      playbackConcurrency: _requireInt(map, 'playbackConcurrency'),
      idleResumeDelay: Duration(
        milliseconds: _requireInt(map, 'idleResumeDelayMs'),
      ),
      lowBatteryThresholdPercent: _requireInt(
        map,
        'lowBatteryThresholdPercent',
      ),
      fairThermalMaxConcurrency: _optionalInt(
        map,
        'fairThermalMaxConcurrency',
      ),
      minAvailableDiskBudgetBytes: _requireInt(
        map,
        'minAvailableDiskBudgetBytes',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is IdleThrottlePolicy &&
      other.idleConcurrency == idleConcurrency &&
      other.playbackConcurrency == playbackConcurrency &&
      other.idleResumeDelay == idleResumeDelay &&
      other.lowBatteryThresholdPercent == lowBatteryThresholdPercent &&
      other.fairThermalMaxConcurrency == fairThermalMaxConcurrency &&
      other.minAvailableDiskBudgetBytes == minAvailableDiskBudgetBytes;

  @override
  int get hashCode => Object.hash(
        idleConcurrency,
        playbackConcurrency,
        idleResumeDelay,
        lowBatteryThresholdPercent,
        fairThermalMaxConcurrency,
        minAvailableDiskBudgetBytes,
      );
}

/// Deterministic result of [IdleThrottlePolicy.evaluate].
final class ThrottleDecision {
  ThrottleDecision({
    required this.allowedConcurrency,
    required this.isPaused,
    required this.primaryReason,
    required List<SchedulerThrottleReason> reasons,
    required this.messageZh,
    required this.messageEn,
  }) : reasons = List<SchedulerThrottleReason>.unmodifiable(
         List<SchedulerThrottleReason>.from(reasons),
       ) {
    if (allowedConcurrency < 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'allowedConcurrency must be >= 0',
      );
    }
    if (isPaused && allowedConcurrency != 0) {
      throw const BackgroundSchedulerException(
        BackgroundSchedulerErrorCode.invalidField,
        'a paused decision must have allowedConcurrency == 0',
      );
    }
  }

  final int allowedConcurrency;
  final bool isPaused;
  final SchedulerThrottleReason primaryReason;
  final List<SchedulerThrottleReason> reasons;
  final String messageZh;
  final String messageEn;

  Map<String, Object?> toJson() => {
        'allowedConcurrency': allowedConcurrency,
        'isPaused': isPaused,
        'messageEn': messageEn,
        'messageZh': messageZh,
        'primaryReason': primaryReason.wireName,
        'reasons': [for (final reason in reasons) reason.wireName],
      };

  factory ThrottleDecision.fromJson(Object? json) {
    final map = _asObject(json, 'ThrottleDecision');
    return ThrottleDecision(
      allowedConcurrency: _requireInt(map, 'allowedConcurrency'),
      isPaused: _requireBool(map, 'isPaused'),
      primaryReason: SchedulerThrottleReason.fromWire(
        _requireString(map, 'primaryReason'),
      ),
      reasons: [
        for (final item in _requireList(map, 'reasons'))
          SchedulerThrottleReason.fromWire('$item'),
      ],
      messageZh: _requireString(map, 'messageZh'),
      messageEn: _requireString(map, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThrottleDecision &&
      other.allowedConcurrency == allowedConcurrency &&
      other.isPaused == isPaused &&
      other.primaryReason == primaryReason &&
      _listEquals(other.reasons, reasons) &&
      other.messageZh == messageZh &&
      other.messageEn == messageEn;

  @override
  int get hashCode => Object.hash(
        allowedConcurrency,
        isPaused,
        primaryReason,
        Object.hashAll(reasons),
        messageZh,
        messageEn,
      );
}

SchedulerThrottleReason _primaryReason(List<SchedulerThrottleReason> reasons) {
  for (final candidate in kThrottleReasonPrecedence) {
    if (reasons.contains(candidate)) {
      return candidate;
    }
  }
  return reasons.first;
}

Map<String, Object?> _asObject(Object? json, String label) {
  if (json is Map<String, Object?>) {
    return json;
  }
  if (json is Map) {
    return json.map((key, value) => MapEntry('$key', value));
  }
  throw BackgroundSchedulerException(
    BackgroundSchedulerErrorCode.invalidJson,
    '$label must be a JSON object',
  );
}

String _requireString(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is String) {
    return value;
  }
  throw BackgroundSchedulerException(
    value == null
        ? BackgroundSchedulerErrorCode.missingField
        : BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be a string',
  );
}

int _requireInt(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is int) {
    return value;
  }
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw BackgroundSchedulerException(
    value == null
        ? BackgroundSchedulerErrorCode.missingField
        : BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be an integer',
  );
}

int? _optionalInt(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw BackgroundSchedulerException(
    BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be an integer or null',
  );
}

bool _requireBool(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is bool) {
    return value;
  }
  throw BackgroundSchedulerException(
    value == null
        ? BackgroundSchedulerErrorCode.missingField
        : BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be a boolean',
  );
}

DateTime _requireDateTime(Map<String, Object?> map, String key) {
  final raw = _requireString(map, key);
  try {
    return DateTime.parse(raw).toUtc();
  } on FormatException {
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'Field "$key" must be an ISO-8601 timestamp',
    );
  }
}

List<Object?> _requireList(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is List) {
    return List<Object?>.from(value);
  }
  throw BackgroundSchedulerException(
    value == null
        ? BackgroundSchedulerErrorCode.missingField
        : BackgroundSchedulerErrorCode.invalidField,
    'Field "$key" must be a list',
  );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
