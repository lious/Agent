import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

/// Product enqueue binds the export clone. When no native frame source is
/// injected, execution of a non-audio-only job fails honestly (no trim/concat,
/// no SmartRenderCache reuse). The enqueue note must say that refusal instead
/// of implying a non-compositor export is the default path. Do not read a
/// green test as product preview↔export consistency.
void main() {
  test('enqueue without native source records honest refusal note', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    expect(session.professional.programCompositor, isNull);

    session.professional.enqueue(ExportPreset.h264);

    expect(session.professional.exportTimelineClone, isNotNull);
    expect(
      session.professional.programCompositorExportNote,
      '导出任务已绑定克隆；缺 native CPU 合成源。非纯音频导出执行时诚实失败：'
      '节目合成器未接 native CPU 合成（真实媒体）。不以 trim/concat 或缓存冒充节目帧。',
    );
    expect(
      session.professional.programCompositorExportNote,
      isNot(contains('仍非合成器节目帧序列')),
    );
    expect(
      session.professional.programCompositorExportNote,
      isNot(contains('默认导出')),
    );
  });
}
