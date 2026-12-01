import 'package:studio_contracts/studio_contracts.dart';

/// Deterministic Lamport-style logical clock. Tie-breaks by device id.
/// This is an ordering key, not a CRDT merge function.
final class LogicalClock implements Comparable<LogicalClock> {
  LogicalClock(this.ticks, this.deviceId) {
    if (ticks < 0) {
      throw const StudioException('INVALID_LOGICAL_CLOCK');
    }
    requireId(deviceId);
  }

  final int ticks;
  final String deviceId;

  LogicalClock tick() => LogicalClock(ticks + 1, deviceId);

  LogicalClock observe(LogicalClock other) {
    final next = ticks > other.ticks ? ticks + 1 : other.ticks + 1;
    return LogicalClock(next, deviceId);
  }

  factory LogicalClock.zero(String deviceId) => LogicalClock(0, deviceId);

  @override
  int compareTo(LogicalClock other) {
    final byTicks = ticks.compareTo(other.ticks);
    return byTicks != 0 ? byTicks : deviceId.compareTo(other.deviceId);
  }

  bool operator <(LogicalClock other) => compareTo(other) < 0;
  bool operator <=(LogicalClock other) => compareTo(other) <= 0;
  bool operator >(LogicalClock other) => compareTo(other) > 0;
  bool operator >=(LogicalClock other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is LogicalClock && ticks == other.ticks && deviceId == other.deviceId;

  @override
  int get hashCode => Object.hash(ticks, deviceId);

  Map<String, Object> toJson() => {'ticks': ticks, 'deviceId': deviceId};

  factory LogicalClock.fromJson(Map<String, dynamic> json) => LogicalClock(
    json['ticks'] as int,
    json['deviceId'] as String,
  );

  @override
  String toString() => '$ticks@$deviceId';
}
