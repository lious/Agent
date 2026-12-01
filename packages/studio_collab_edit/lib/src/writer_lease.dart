import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'collab_intent.dart';

final class WriterLease {
  const WriterLease({
    required this.leaseId,
    required this.deviceId,
    required this.generation,
  });

  final String leaseId;
  final String deviceId;
  final int generation;

  Map<String, Object> toJson() => {
    'leaseId': leaseId,
    'deviceId': deviceId,
    'generation': generation,
  };
}

/// Single-writer lease. Workers can never acquire it. Re-acquire by the same
/// device is idempotent and returns the existing lease.
final class WriterLeaseLedger {
  WriterLease? _current;
  var _generation = 0;

  WriterLease? get current => _current;

  bool isHeldBy(String deviceId) => _current?.deviceId == deviceId;

  WriterLease acquire({
    required String deviceId,
    required CollabActorKind actorKind,
  }) {
    requireId(deviceId);
    if (actorKind == CollabActorKind.worker) {
      throw const StudioException(workerDirectEditForbidden);
    }
    final held = _current;
    if (held != null && held.deviceId != deviceId) {
      throw const StudioException(writerLeaseHeld);
    }
    if (held != null) return held;
    _generation += 1;
    final lease = WriterLease(
      leaseId: 'lease-$_generation',
      deviceId: deviceId,
      generation: _generation,
    );
    _current = lease;
    return lease;
  }

  void release({required String leaseId, required String deviceId}) {
    final held = _current;
    if (held == null) return;
    if (held.leaseId != leaseId || held.deviceId != deviceId) {
      throw const StudioException(writerLeaseHeld);
    }
    _current = null;
  }
}
