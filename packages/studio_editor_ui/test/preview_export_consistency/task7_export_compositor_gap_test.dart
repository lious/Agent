import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

/// Documents Task 7 gap: product enqueue binds the export clone, but default
/// encode path is still not OfflineRenderOutlet of native compositor frames
/// when no native frame source is injected. Do not read a green contract test
/// as product preview↔export consistency.
void main() {
  test('enqueue without native source records compositor-export gap note', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    expect(session.professional.programCompositor, isNull);

    session.professional.enqueue(ExportPreset.h264);

    expect(session.professional.exportTimelineClone, isNotNull);
    expect(
      session.professional.programCompositorExportNote,
      contains('仍非合成器节目帧序列'),
    );
  });
}
