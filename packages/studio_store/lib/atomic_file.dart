/// Conditional atomic file publication.
///
/// VM/desktop (default): POSIX same-directory rename + fsync.
/// Web (`dart.library.js_interop`): honest [ATOMIC_STORAGE_PLATFORM_UNVALIDATED]
/// — no `dart:ffi` / `dart:io`.
library;

export 'atomic_file_io.dart'
    if (dart.library.js_interop) 'atomic_file_stub.dart';
