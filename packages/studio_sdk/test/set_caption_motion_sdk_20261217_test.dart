import 'dart:io';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

import 'multi_move_fixture.dart';

void main() {
  late Directory dir;
  late StudioWorkspace workspace;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sdk-caption-motion-');
    workspace = openMoveWorkspace(dir);
    workspace.openDemo();
    workspace.edit(
      SetCaptions(
        CaptionStore([
          CaptionCue(
            'cue-m1',
            TimeRange(Q.of(0), Q.of(2)),
            'Motion cue',
            manualFields: const {'text', 'timing'},
          ),
        ]),
      ),
      expectedRevision: workspace.current.revision,
    );
  });

  tearDown(() {
    workspace.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('setCaptionMotion / captionMotionFor round-trip with snapshot undo/redo', () {
    expect(workspace.captionMotionFor('cue-m1'), isNull);

    final spec = CaptionMotionSpec(
      enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 300),
      exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 200),
    );
    workspace.setCaptionMotion(
      captionId: 'cue-m1',
      spec: spec,
      expectedRevision: workspace.current.revision,
    );
    expect(workspace.captionMotionFor('cue-m1')?.enter.preset, 'fadeIn');
    expect(workspace.captionMotionFor('cue-m1')?.exit.preset, 'fadeOut');

    workspace.undo(expectedRevision: workspace.current.revision);
    expect(workspace.captionMotionFor('cue-m1'), isNull);

    workspace.redo(expectedRevision: workspace.current.revision);
    expect(workspace.captionMotionFor('cue-m1')?.enter.preset, 'fadeIn');

    workspace.setCaptionMotion(
      captionId: 'cue-m1',
      spec: null,
      expectedRevision: workspace.current.revision,
    );
    expect(workspace.captionMotionFor('cue-m1'), isNull);

    workspace.undo(expectedRevision: workspace.current.revision);
    expect(workspace.captionMotionFor('cue-m1')?.enter.preset, 'fadeIn');
  });

  test('locked caption track refuses setCaptionMotion with FIELD_LOCKED and no revision bump', () {
    final capTrackId = ((workspace.current.toJson()['sequences'][0]['tracks']
            as List)
        .cast<Map>())
        .singleWhere((t) => t['kind'] == 'caption')['id'] as String;
    workspace.edit(
      SetTrackState(capTrackId, locked: true),
      expectedRevision: workspace.current.revision,
    );
    final revBefore = workspace.current.revision;
    expect(
      () => workspace.setCaptionMotion(
        captionId: 'cue-m1',
        spec: CaptionMotionSpec(
          enter: CaptionMotionEnter(preset: 'scaleIn', durationMs: 250),
        ),
        expectedRevision: workspace.current.revision,
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'FIELD_LOCKED'),
      ),
    );
    expect(workspace.current.revision, revBefore);
  });
}
