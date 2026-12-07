import 'package:test/test.dart';
import 'package:studio_interchange/studio_interchange.dart';

ExportMultiInputStreamFacts vid({
  int w = 320,
  int h = 180,
  String pix = 'yuv420p',
  bool audio = true,
  int sr = 48000,
  int ch = 2,
  String path = 'a.mp4',
}) =>
    ExportMultiInputStreamFacts(
      hasVideo: true,
      hasAudio: audio,
      width: w,
      height: h,
      pixFmt: pix,
      sampleRate: audio ? sr : null,
      channels: audio ? ch : null,
      path: path,
    );

void main() {
  const preflight = ExportMultiInputBakePreflight();

  test('no-op for empty bake or single input', () {
    final a = preflight.plan(
      inputCount: 2,
      bakeIsNoOp: true,
      facts: [vid(), vid(path: 'b.mp4')],
    );
    expect(a.ok, isTrue);
    expect(a.isNoOp, isTrue);

    final b = preflight.plan(
      inputCount: 1,
      bakeIsNoOp: false,
      facts: [vid()],
    );
    expect(b.ok, isTrue);
    expect(b.isNoOp, isTrue);
  });

  test('homogeneous dual inputs ok', () {
    final plan = preflight.plan(
      inputCount: 2,
      bakeIsNoOp: false,
      facts: [vid(path: 'a.mp4'), vid(path: 'b.mp4')],
      requireAudioParams: true,
    );
    expect(plan.ok, isTrue);
    expect(plan.isNoOp, isFalse);
    expect(plan.canonical!.width, 320);
    expect(plan.coverageNotes, contains('multiInputBakeHomogeneous'));
  });

  test('geometry mismatch → inhomogeneous', () {
    final plan = preflight.plan(
      inputCount: 2,
      bakeIsNoOp: false,
      facts: [
        vid(path: 'a.mp4'),
        vid(w: 640, h: 360, path: 'b.mp4'),
      ],
    );
    expect(plan.ok, isFalse);
    expect(plan.isInhomogeneous, isTrue);
    expect(plan.issues.first.code.id, 'EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS');
  });

  test('sampleRate mismatch → inhomogeneous', () {
    final plan = preflight.plan(
      inputCount: 2,
      bakeIsNoOp: false,
      facts: [
        vid(sr: 48000, path: 'a.mp4'),
        vid(sr: 44100, path: 'b.mp4'),
      ],
      requireAudioParams: true,
    );
    expect(plan.ok, isFalse);
    expect(plan.isInhomogeneous, isTrue);
  });

  test('hasAudio declaration mismatch → inhomogeneous', () {
    final plan = preflight.plan(
      inputCount: 2,
      bakeIsNoOp: false,
      facts: [
        vid(audio: true, path: 'a.mp4'),
        vid(audio: false, path: 'b.mp4'),
      ],
    );
    expect(plan.ok, isFalse);
    expect(plan.isInhomogeneous, isTrue);
  });

  test('missing video probe → probeFailed', () {
    final plan = preflight.plan(
      inputCount: 2,
      bakeIsNoOp: false,
      facts: [
        vid(path: 'a.mp4'),
        const ExportMultiInputStreamFacts(
          hasVideo: true,
          hasAudio: false,
          path: 'b.mp4',
        ),
      ],
    );
    expect(plan.ok, isFalse);
    expect(plan.isProbeFailed, isTrue);
    expect(plan.issues.first.code.id, 'EXPORT_BAKE_MULTI_INPUT_PROBE_FAILED');
  });

  test('fact count mismatch → probeFailed', () {
    final plan = preflight.plan(
      inputCount: 2,
      bakeIsNoOp: false,
      facts: [vid()],
    );
    expect(plan.ok, isFalse);
    expect(plan.isProbeFailed, isTrue);
  });
}
