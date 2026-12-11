import 'dart:io';

import 'package:test/test.dart';

/// Resolve product entry sources whether cwd is repo root or apps/studio_demo.
File _demoMain() {
  final candidates = [
    File('apps/studio_demo/lib/main.dart'),
    File('lib/main.dart'),
  ];
  return candidates.firstWhere(
    (f) => f.existsSync(),
    orElse: () => File('apps/studio_demo/lib/main.dart'),
  );
}

File _webMain() {
  final candidates = [
    File('apps/studio_web/lib/main.dart'),
    File('../studio_web/lib/main.dart'),
  ];
  return candidates.firstWhere(
    (f) => f.existsSync(),
    orElse: () => File('apps/studio_web/lib/main.dart'),
  );
}

/// Product Linux entry must inject S1NativeCpuFrameSource when libstudio_media
/// can load. Web entry must not invent solid-color program frames.
void main() {
  test('studio_demo main wires programCompositor with S1NativeCpuFrameSource', () {
    final mainFile = _demoMain();
    expect(
      mainFile.existsSync(),
      isTrue,
      reason: 'expected apps/studio_demo/lib/main.dart from repo root or apps/studio_demo',
    );
    final src = mainFile.readAsStringSync();
    expect(src.contains('S1NativeCpuFrameSource'), isTrue);
    expect(src.contains('programCompositor:'), isTrue);
    expect(src.contains('programAudioEvaluator:'), isTrue);
    expect(src.contains('NativeProductShellProgramAudioEvaluator'), isTrue);
    expect(
      src.contains('libstudio_media') || src.contains('STUDIO_MEDIA_LIBRARY'),
      isTrue,
    );
    expect(
      src.contains('onComposeLiveDocumentBound'),
      isTrue,
      reason: 'Product must rebind native liveDocument to workbench nleDocument',
    );
    expect(
      src.contains('liveDocument: () => workspace.current'),
      isFalse,
      reason: 'Must not hard-wire StudioWorkspace.current as monitor compose doc',
    );
  });

  test('studio_web main does not invent solid-color program frames', () {
    final webMain = _webMain();
    expect(
      webMain.existsSync(),
      isTrue,
      reason: 'expected apps/studio_web/lib/main.dart from repo root or apps/studio_demo',
    );
    final src = webMain.readAsStringSync();
    // Web cannot load .so — leave compositor unset / honest unavailable.
    expect(src.contains('S1NativeCpuFrameSource'), isFalse);
  });

  test('studio_demo rebinds coverageForCaption from workbench fontRefs on compose bind', () {
    final mainFile = _demoMain();
    expect(mainFile.existsSync(), isTrue);
    final body = mainFile.readAsStringSync();
    expect(body.contains('onComposeLiveDocumentBound'), isTrue);
    expect(body.contains('coverageForCaptionFromProjectFontRefs'), isTrue);
    expect(
      body.contains('c.coverageForCaption = fromRefs'),
      isTrue,
      reason: 'workbench bind must assign coverage from project fontRefs',
    );
  });

  test('studio_demo wires resolveBlobFile so program audio prefers CAS blobs', () {
    final src = _demoMain().readAsStringSync();
    expect(src.contains('NativeProductShellProgramAudioEvaluator'), isTrue);
    expect(
      src.contains('resolveBlobFile:'),
      isTrue,
      reason:
          'ready assets with originalBlobHash must resolve via CAS; '
          'without resolveBlobFile the evaluator falls through to externalLocator '
          'and can diverge from picture admit (which prefers the blob)',
    );
    expect(
      src.contains('resolveBlobFile: workspace.resolveBlob') ||
          src.contains('resolveBlobFile:workspace.resolveBlob'),
      isTrue,
      reason: 'demo must pass workspace.resolveBlob into the evaluator',
    );
  });

  test('studio_demo wires exportMediaSnapshotCopier at workbench bind', () {
    final src = _demoMain().readAsStringSync();
    expect(src.contains('exportMediaSnapshotCopier'), isTrue);
    expect(src.contains('snapshotExportMediaFiles'), isTrue);
    expect(src.contains('export-media-snapshots'), isTrue);
  });



  test('studio_demo main injects rgbaToYuv420 and yuv420ToDisplayRgba from NativeMedia', () {
    final src = _demoMain().readAsStringSync();
    expect(
      src.contains('rgbaToYuv420:'),
      isTrue,
      reason:
          'Product export calls composeProgramYuv420; without rgbaToYuv420 '
          'encode throws S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE',
    );
    expect(
      src.contains('convertProgramRgbaToYuv420'),
      isTrue,
      reason: 'Must wire native convertProgramRgbaToYuv420, not a Dart invent',
    );
    expect(
      src.contains('yuv420ToDisplayRgba:'),
      isTrue,
      reason:
          'Monitor must display final YUV420 via native preview_pixels '
          '(max_long_edge=0); inject yuv420ToDisplayRgba',
    );
    expect(
      src.contains('previewProgramYuv420'),
      isTrue,
      reason: 'Display convert must call native previewProgramYuv420',
    );
  });

}
