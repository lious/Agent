import 'dart:io';

import 'package:test/test.dart';

/// Product Linux entry must inject S1NativeCpuFrameSource when libstudio_media
/// can load. Web entry must not invent solid-color program frames.
void main() {
  test('studio_demo main wires programCompositor with S1NativeCpuFrameSource', () {
    final mainFile = File('lib/main.dart');
    expect(mainFile.existsSync(), isTrue);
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
    final webMain = File('../studio_web/lib/main.dart');
    expect(webMain.existsSync(), isTrue);
    final src = webMain.readAsStringSync();
    // Web cannot load .so — leave compositor unset / honest unavailable.
    expect(src.contains('S1NativeCpuFrameSource'), isFalse);
  });

  test('studio_demo rebinds coverageForCaption from workbench fontRefs on compose bind', () {
    final mainFile = File('lib/main.dart');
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
}
