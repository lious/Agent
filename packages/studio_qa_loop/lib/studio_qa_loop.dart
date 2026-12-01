/// Additive I-035 QA loop and I-045 erase-session guards.
/// This library does not import dart:io, does not auto-pass findings,
/// does not rewrite locked captions, does not auto-accept erase results,
/// does not call EraseLayerSession.proposeSmartMask, and does not mark
/// I-035 or I-045 complete.
library;

export 'src/codes.dart';
export 'src/erase_session.dart';
export 'src/qa_coordinator.dart';
export 'src/snapshot.dart';
