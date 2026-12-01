import 'package:studio_contracts/studio_contracts.dart';

/// Injectable billing clock. Paid grants are never derived from a
/// client-controlled rollback of this clock.
abstract interface class BillingClock {
  int now();
}

/// Deterministic clock for tests and the in-app simulator.
final class ManualBillingClock implements BillingClock {
  ManualBillingClock([this._now = 1]);

  int _now;
  final _history = <int>[];

  @override
  int now() => _now;

  void advanceTo(int value) {
    if (value < _now || (_history.isNotEmpty && value < _history.last)) {
      throw const StudioException('CLOCK_ROLLBACK', 'offline');
    }
    _now = value;
    _history.add(value);
  }

  void advanceBy(int delta) {
    if (delta < 0) {
      throw const StudioException('CLOCK_ROLLBACK', 'offline');
    }
    advanceTo(_now + delta);
  }
}

/// Default catalog window lengths used by the quota meter. These are
/// code-layer periods, not live store billing cycles.
const dailyWindowSeconds = 24 * 60 * 60;
const monthlyWindowSeconds = 30 * 24 * 60 * 60;
const defaultCacheTtlSeconds = 7 * 24 * 60 * 60;
