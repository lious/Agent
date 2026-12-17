import 'package:studio_contracts/studio_contracts.dart';

/// Web/non-IO stub: POSIX rename/fsync publication is unavailable.
/// No `dart:ffi` / `dart:io`. Callers on Web must not use this path.
final class AtomicFilePublisher {
  Never _refuse() =>
      throw const StudioException('ATOMIC_STORAGE_PLATFORM_UNVALIDATED');

  /// Staging helpers are IO-only; Web refuses before any path work.
  Never stagingFor(Object destination) => _refuse();

  Never publish(Object stage, Object destination) => _refuse();

  Never publishNew(Object stage, Object destination) => _refuse();

  Never syncPublished(Object destination) => _refuse();

  Never syncDirectory(Object directory) => _refuse();

  Never write(Object destination, List<int> bytes) => _refuse();
}
