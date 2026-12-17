import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;
import 'definition_fingerprint_test.dart' show sequenceHash;

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

var _seq = 10;
String nextVer(String _) => '${_seq++}';
String nextId() => 'id-${_seq++}';

ProjectDocument projectWithCue() {
  final (base, video, _) = src.linked();
  return src.attachSource(base, video, duration: Q.of(1));
}

void main() {
  test('SetCaptionMotion writes, updates, clears, and no-ops cleanly', () {
    final p0 = projectWithCue();
    final spec = CaptionMotionSpec(
      enter: CaptionMotionEnter(
        preset: 'slideIn',
        durationMs: 300,
        direction: 'left',
        easing: 'easeOut',
      ),
      exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 250),
      loop: CaptionMotionLoop(
        preset: 'breathe',
        cycleMs: 800,
        amplitudePermille: 120,
      ),
    );

    final p1 = applyEdit(
      p0,
      SetCaptionMotion(captionId: 'cue-1', spec: spec),
      nextVersion: nextVer,
      newId: nextId,
    );
    final motion1 = readProjectCaptionMotion(p1.toJson());
    expect(motion1.byCaptionId['cue-1']?.enter.preset, 'slideIn');
    expect(motion1.byCaptionId['cue-1']?.enter.direction, 'left');
    expect(motion1.byCaptionId['cue-1']?.exit.preset, 'fadeOut');
    expect(motion1.byCaptionId['cue-1']?.loop.preset, 'breathe');

    // Local admission, definition fingerprint, and resource closure all admit
    // studio.captionMotion.v2 without breaking unknown-extension rejection.
    expect(() => requireLocalEditingWritable(p1), returnsNormally);
    expect(sequenceHash(p1), isNotEmpty);
    expect(
      (projectResourceClosure(p1)['issues'] as List).where((i) => i['code'] == 'UNRESOLVED_EXTENSION_CLOSURE'),
      isEmpty,
    );

    // Identical write is a no-op (returns before).
    final p1Same = applyEdit(
      p1,
      SetCaptionMotion(captionId: 'cue-1', spec: spec),
      nextVersion: nextVer,
      newId: nextId,
    );
    expect(identical(p1Same, p1), isTrue);

    // Clearing removes the captionId and cleans up extensions map.
    final p2 = applyEdit(
      p1,
      const SetCaptionMotion(captionId: 'cue-1', spec: null),
      nextVersion: nextVer,
      newId: nextId,
    );
    expect(readProjectCaptionMotion(p2.toJson()).byCaptionId, isEmpty);
    expect((p2.toJson()['extensions'] as Map).isEmpty, isTrue);

    // Clearing again is a no-op.
    final p2Same = applyEdit(
      p2,
      const SetCaptionMotion(captionId: 'cue-1', spec: null),
      nextVersion: nextVer,
      newId: nextId,
    );
    expect(identical(p2Same, p2), isTrue);
  });

  test('SetCaptionMotion refuses missing caption with REF_NOT_FOUND', () {
    final p0 = projectWithCue();
    expect(
      () => applyEdit(
        p0,
        SetCaptionMotion(
          captionId: 'missing-cue',
          spec: CaptionMotionSpec(
            enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 200),
          ),
        ),
        nextVersion: nextVer,
        newId: nextId,
      ),
      code('REF_NOT_FOUND'),
    );
  });

  test('SetCaptionMotion refuses locked caption track with FIELD_LOCKED', () {
    final p0 = projectWithCue();
    final d = p0.toJson();
    for (final t in d['sequences'][0]['tracks'] as List) {
      if (t['kind'] == 'caption') t['locked'] = true;
    }
    final locked = ProjectDocument.fromJson(d);
    final beforeJson = jsonEncode(locked.toJson());
    expect(
      () => applyEdit(
        locked,
        SetCaptionMotion(
          captionId: 'cue-1',
          spec: CaptionMotionSpec(
            enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 200),
          ),
        ),
        nextVersion: nextVer,
        newId: nextId,
      ),
      code('FIELD_LOCKED'),
    );
    expect(jsonEncode(locked.toJson()), beforeJson);
  });

  test('unknown extension keys remain rejected by admission and fingerprint', () {
    final p0 = projectWithCue();
    final d = p0.toJson();
    d['extensions'] = {'vendor.unknown': {'a': 1}};
    final bad = ProjectDocument.fromJson(d);
    expect(() => requireLocalEditingWritable(bad), code('FEATURE_NOT_IMPLEMENTED'));
    expect(() => sequenceHash(bad), code('UNRESOLVED_EXTENSION_CLOSURE'));
  });
}
