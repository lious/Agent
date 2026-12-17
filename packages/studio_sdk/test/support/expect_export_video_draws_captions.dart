import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

int _jsonInt(Object? raw, String field) {
  if (raw is int) return raw;
  if (raw is String) {
    final v = int.tryParse(raw);
    if (v != null) return v;
  }
  throw FormatException('expected int for $field, got $raw');
}

FrameRate _sequenceFps(Map<String, dynamic> project) {
  final fr = project['sequences'][0]['frameRate'] as Map;
  return FrameRate(
    _jsonInt(fr['n'], 'frameRate.n'),
    _jsonInt(fr['d'], 'frameRate.d'),
  );
}

Uint8List _bytes(Object? raw, String field) {
  if (raw is Uint8List) return raw;
  if (raw is List) return Uint8List.fromList(List<int>.from(raw));
  throw FormatException('expected byte list for $field, got ${raw.runtimeType}');
}

/// Final program frame before first encode: `preEncoderSamples` entry with
/// stage `program-yuv420-before-first-encode` (YUV420 planes y, u, v).
/// The diagnostic RGBA (`preEncoderRgbaDiagnostic`, stage
/// `program-rgba-before-first-encode`) is the intermediate before the YUV420
/// conversion and is deliberately NOT used as the caption comparison basis
/// (plan Q6: caption comparison uses the YUV420 program frame).
Uint8List _programYuv420(Map<String, dynamic> result) {
  final yuvSamples = result['preEncoderSamples'];
  expect(
    yuvSamples,
    isA<List>(),
    reason: 'caption export must provide encodeS1 program-frame samples',
  );
  expect(yuvSamples, isNotEmpty);
  final yuv0 = (yuvSamples as List).first as Map;
  expect(
    yuv0['stage'],
    'program-yuv420-before-first-encode',
    reason: 'final program frame before encode is YUV420 after captions',
  );
  final w = _jsonInt(yuv0['width'], 'width');
  final h = _jsonInt(yuv0['height'], 'height');
  final y = _bytes(yuv0['y'], 'y');
  final u = _bytes(yuv0['u'], 'u');
  final v = _bytes(yuv0['v'], 'v');
  final chroma = (w ~/ 2) * (h ~/ 2);
  expect(y.length, w * h, reason: 'Y plane length must be width*height');
  expect(u.length, chroma, reason: 'U plane length must be (w/2)*(h/2)');
  expect(v.length, chroma, reason: 'V plane length must be (w/2)*(h/2)');
  final out = Uint8List(y.length + u.length + v.length)
    ..setRange(0, y.length, y)
    ..setRange(y.length, y.length + u.length, u)
    ..setRange(y.length + u.length, y.length + u.length + v.length, v);
  return out;
}

int? _deliveryFrameCoveredByCaptions(List captions, FrameRate fps) {
  for (final raw in captions) {
    if (raw is! Map) continue;
    final range = raw['timelineRange'];
    if (range is! Map) continue;
    final start = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
    final duration =
        Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
    if (duration <= Q.of(0)) continue;
    final end = start + duration;
    var n = fps.frameIndex(start, Rounding.floor).toInt();
    if (n < 0) n = 0;
    for (var i = 0; i < 8; i++) {
      final t = fps.frameTime(BigInt.from(n + i));
      if (start <= t && t < end) return n + i;
      if (t >= end) break;
    }
  }
  return null;
}

bool _captionCoversFrame(List captions, FrameRate fps, int deliveryFrameIndex) {
  final t = fps.frameTime(BigInt.from(deliveryFrameIndex));
  for (final raw in captions) {
    if (raw is! Map) continue;
    final range = raw['timelineRange'];
    if (range is! Map) continue;
    final start = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
    final duration =
        Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
    if (duration <= Q.of(0)) continue;
    final end = start + duration;
    if (start <= t && t < end) return true;
  }
  return false;
}

Q _minQ(Q a, Q b) => a <= b ? a : b;

/// Design 3.11 item 5: [StudioWorkspace.exportVideo] must succeed with
/// non-empty project captions, write the file, and burn those captions into
/// the encodeS1 program frame.
///
/// Proof: export once with the project captions, then briefly replace them
/// with a non-empty caption list that does **not** cover the same delivery
/// frame (still forces encodeS1), export again, and require the two
/// final program-frame YUV420 captures (`preEncoderSamples`, stage
/// `program-yuv420-before-first-encode`; y/u/v planes concatenated) differ.
/// The diagnostic RGBA intermediate is not used for this comparison. The temporary edit is undone so the caller's
/// document and undo history are restored.
Future<void> expectExportVideoDrawsProjectCaptions(
  StudioWorkspace w,
  File destination, {
  String? expectedCaptionText,
}) async {
  final project = Map<String, dynamic>.from(w.current.toJson());
  final captions = project['captions'] as List? ?? const [];
  expect(
    captions,
    isNotEmpty,
    reason: 'export caption assert requires non-empty project captions',
  );
  if (expectedCaptionText != null) {
    expect(
      captions.map((c) => (c as Map)['text']).toSet(),
      contains(expectedCaptionText),
    );
  }

  final fps = _sequenceFps(project);
  final coveredFrame = _deliveryFrameCoveredByCaptions(captions, fps);
  expect(
    coveredFrame,
    isNotNull,
    reason: 'need a delivery frame covered by project captions',
  );

final withResult = await w.exportVideo(
    destination,
    captureFrames: [coveredFrame!],
  );
expect(
    destination.existsSync(),
    isTrue,
    reason: 'exportVideo must write the output file when captions are drawn',
  );
  expect(destination.lengthSync(), greaterThan(0));
  final withYuv = _programYuv420(withResult);

  final seqDur = Q.fromJson(
    Map<String, dynamic>.from(
      (project['sequences'][0] as Map)['duration'] as Map,
    ),
  );

  // Keep captions non-empty so encodeS1 still runs, but place them on a
  // different delivery frame. Clamp into sequence duration.
  final Q offStart;
  final Q offDur;
  if (coveredFrame == 0) {
    offStart = fps.frameTime(BigInt.one);
    expect(
      offStart < seqDur,
      isTrue,
      reason: 'need room after frame 0 for an off-frame caption baseline',
    );
    offDur = _minQ(Q.of(1), seqDur - offStart);
  } else {
    offStart = Q.of(0);
    offDur = _minQ(fps.frameTime(BigInt.one), seqDur);
  }
  expect(offDur > Q.of(0), isTrue);
  expect(offStart + offDur <= seqDur, isTrue);

  w.edit(
    SetCaptions(
      CaptionStore([
        CaptionCue(
          'off-frame-caption',
          TimeRange(offStart, offDur),
          'off',
          manualFields: {'text', 'timing'},
        ),
      ]),
    ),
    expectedRevision: w.current.revision,
  );
  expect(
    _captionCoversFrame(
      w.current.toJson()['captions'] as List,
      fps,
      coveredFrame,
    ),
    isFalse,
    reason: 'off-frame caption must not cover delivery frame $coveredFrame',
  );

  final withoutFile = File('${destination.path}.no-caption-on-frame.mp4');
  if (withoutFile.existsSync()) withoutFile.deleteSync();
  try {
final withoutResult = await w.exportVideo(
      withoutFile,
      captureFrames: [coveredFrame],
    );
expect(withoutFile.existsSync(), isTrue);
    final withoutYuv = _programYuv420(withoutResult);

    expect(
      withYuv.length,
      withoutYuv.length,
      reason: 'both encodeS1 captures must share the engineering canvas size',
    );
    expect(
      withYuv,
      isNot(equals(withoutYuv)),
      reason:
          'final YUV420 program frame with project captions on delivery frame $coveredFrame '
          'must differ from the same encodeS1 plate when captions do not cover '
          'that frame — otherwise captions were not burned into the program frame',
    );
  } finally {
    // Restore caller's captions and undo stack tip.
    if (w.canUndo) {
      w.undo(expectedRevision: w.current.revision);
    }
  }
  expect(
    (w.current.toJson()['captions'] as List).map((c) => (c as Map)['text']).toSet(),
    captions.map((c) => (c as Map)['text']).toSet(),
    reason: 'helper must restore project captions after the baseline export',
  );
}
