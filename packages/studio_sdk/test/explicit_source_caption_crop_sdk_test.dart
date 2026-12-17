import 'dart:io';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

import 'multi_move_fixture.dart';

void main() {
  late Directory dir;
  late StudioWorkspace workspace;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('sdk-src-caption-crop-');
    workspace = openMoveWorkspace(dir);
    workspace.openDemo();
    final clip = File('${dir.path}/clip2s.mp4');
    final gen = await Process.run('ffmpeg', [
      '-v', 'error',
      '-f', 'lavfi',
      '-i', 'color=c=blue:s=128x72:r=30:d=2',
      '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-an',
      clip.path,
    ]);
    expect(gen.exitCode, 0, reason: '${gen.stderr}');
    await workspace.importVideo(
      LocalFileGrant.fromUserSelection(clip),
      expectedRevision: workspace.current.revision,
      acknowledgeVideoOnly: true,
    );
  });

  tearDown(() {
    workspace.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  CaptionCue attachSourceCue(
    String id,
    TimeRange range,
    String text,
  ) {
    final d = workspace.current.toJson();
    final clipId = coveringCaptionHostClipId(d, range)!;
    Map? host;
    for (final t in d['sequences'][0]['tracks'] as List) {
      for (final item in t['items'] as List) {
        if (item['id'] == clipId) host = item as Map;
      }
    }
    final cue = CaptionCue(
      id,
      range,
      text,
      manualFields: const {'text', 'timing'},
    ).anchoredToSource(
      clipId: clipId,
      clipStart: Q.fromJson(host!['timelineRange']['start']),
      clipDuration: Q.fromJson(host['timelineRange']['duration']),
      sourceDuration: Q.fromJson(host['sourceRange']['duration']),
      rate: Q.fromJson(host['timeMap']['rate']),
    );
    workspace.edit(
      SetCaptions(CaptionStore([cue])),
      expectedRevision: workspace.current.revision,
    );
    return cue;
  }

  test('previewExplicitSourceCaptionCrop is read-only and reports full §4.1 summary', () {
    final cue = attachSourceCue(
      'src-cue-1',
      TimeRange(Q.of(0), Q.of(2)),
      'Hello source crop',
    );
    final revBefore = workspace.current.revision;
    final srcStart = cue.anchorRange!.start;

    // Split in the middle: remove [srcStart + 1/2, srcStart + 3/2)
    final splitPreview = workspace.previewExplicitSourceCaptionCrop(
      captionId: cue.id,
      removeStart: srcStart + Q.of(1, 2),
      removeDuration: Q.of(1),
    );
    expect(workspace.current.revision, revBefore);
    expect(splitPreview.canApply, isTrue);
    expect(splitPreview.captionId, 'src-cue-1');
    expect(splitPreview.text, 'Hello source crop');
    expect(splitPreview.beforeSourceRange!.start, cue.anchorRange!.start);
    expect(splitPreview.beforeSourceRange!.duration, cue.anchorRange!.duration);
    expect(splitPreview.beforeTimelineRange!.start, cue.range.start);
    expect(splitPreview.beforeTimelineRange!.duration, cue.range.duration);
    expect(splitPreview.shape, ExplicitSourceCaptionCropShape.split);
    expect(splitPreview.afterPieces, hasLength(2));
    expect(splitPreview.afterPieces[0].captionId, 'src-cue-1');
    expect(splitPreview.afterPieces[1].captionId, '<new-id>');
    expect(splitPreview.splitWarning, isNotNull);
    expect(splitPreview.splitWarning, contains('拆成左右两段'));

    // Cropped empty preview
    final emptyPreview = workspace.previewExplicitSourceCaptionCrop(
      captionId: cue.id,
      removeStart: srcStart,
      removeDuration: Q.of(5),
    );
    expect(emptyPreview.canApply, isTrue);
    expect(emptyPreview.shape, ExplicitSourceCaptionCropShape.croppedEmpty);
    expect(emptyPreview.afterPieces, isEmpty);

    // No intersection: codeless refusal (refusalCode must stay null)
    final noHit = workspace.previewExplicitSourceCaptionCrop(
      captionId: cue.id,
      removeStart: srcStart + Q.of(10),
      removeDuration: Q.of(1),
    );
    expect(noHit.canApply, isFalse);
    expect(noHit.refusal, ExplicitSourceCaptionCropRefusal.noSourceIntersection);
    expect(noHit.refusalCode, isNull);
    expect(noHit.refusalMessage, isNotNull);

    // Coded refusal: missing cue id
    final missing = workspace.previewExplicitSourceCaptionCrop(
      captionId: 'does-not-exist',
      removeStart: Q.of(0),
      removeDuration: Q.of(1),
    );
    expect(missing.canApply, isFalse);
    expect(missing.refusal, isNull);
    expect(missing.refusalCode, 'REF_NOT_FOUND');
    expect(workspace.current.revision, revBefore);
  });

  test('codeless refusals return unchanged document without inserting history', () {
    final cue = attachSourceCue(
      'src-cue-2',
      TimeRange(Q.of(0), Q.of(2)),
      'Unchanged cue',
    );
    final revBefore = workspace.current.revision;
    final srcStart = cue.anchorRange!.start;

    // 1) notConfirmed
    final r1 = workspace.explicitSourceCaptionCrop(
      captionId: cue.id,
      removeStart: srcStart,
      removeDuration: Q.of(1),
      confirmed: false,
      expectedRevision: revBefore,
    );
    expect(r1.revision, revBefore);

    // 2) noSourceIntersection
    final r2 = workspace.explicitSourceCaptionCrop(
      captionId: cue.id,
      removeStart: srcStart + Q.of(20),
      removeDuration: Q.of(1),
      confirmed: true,
      expectedRevision: revBefore,
    );
    expect(r2.revision, revBefore);

    // 3) notSourceAnchored
    workspace.edit(
      SetCaptions(CaptionStore([
        CaptionCue('abs-1', TimeRange(Q.of(0), Q.of(1)), 'Abs'),
      ])),
      expectedRevision: workspace.current.revision,
    );
    final revAbs = workspace.current.revision;
    final r3 = workspace.explicitSourceCaptionCrop(
      captionId: 'abs-1',
      removeStart: Q.of(0),
      removeDuration: Q.of(1),
      confirmed: true,
      expectedRevision: revAbs,
    );
    expect(r3.revision, revAbs);
  });

  test('split, croppedEmpty, undo, sidecars (SRT/VTT/ASS) and captionEntriesFromProjectJson stay consistent', () {
    final cue = attachSourceCue(
      'src-cue-3',
      TimeRange(Q.of(0), Q.of(2)),
      'Line stays verbatim',
    );
    final srcStart = cue.anchorRange!.start;

    // Split in middle: remove [srcStart + 1/2, srcStart + 3/2)
    final splitDoc = workspace.explicitSourceCaptionCrop(
      captionId: cue.id,
      removeStart: srcStart + Q.of(1, 2),
      removeDuration: Q.of(1),
      confirmed: true,
      expectedRevision: workspace.current.revision,
    );
    final splitCaps = (splitDoc.toJson()['captions'] as List).cast<Map>();
    expect(splitCaps, hasLength(2));
    expect(splitCaps[0]['id'], 'src-cue-3');
    expect(splitCaps[0]['text'], 'Line stays verbatim');
    expect(splitCaps[1]['id'], isNot('src-cue-3'));
    expect(splitCaps[1]['text'], 'Line stays verbatim');

    // Program compositor caption entries match split timeline ranges
    final entriesAfterSplit = captionEntriesFromProjectJson(splitDoc.toJson());
    expect(entriesAfterSplit, hasLength(2));
    expect(Q.fromJson(entriesAfterSplit[0]['timelineRange']['start']), Q.of(0));
    expect(Q.fromJson(entriesAfterSplit[0]['timelineRange']['duration']), Q.of(1, 2));
    expect(Q.fromJson(entriesAfterSplit[1]['timelineRange']['start']), Q.of(3, 2));
    expect(Q.fromJson(entriesAfterSplit[1]['timelineRange']['duration']), Q.of(1, 2));

    // SRT / VTT / ASS sidecars reflect split cues
    final srtSplit = File('${dir.path}/split.srt');
    final vttSplit = File('${dir.path}/split.vtt');
    final assSplit = File('${dir.path}/split.ass');
    workspace.exportCaptions(srtSplit, CaptionFormat.srt);
    workspace.exportCaptions(vttSplit, CaptionFormat.vtt);
    workspace.exportCaptions(
      assSplit,
      CaptionFormat.ass,
      fontPolicy: AssFontLayoutPolicy(
        requestedFontFamily: 'Noto Sans',
        availableFontFamilies: {'Noto Sans'},
        playResX: 1280,
        playResY: 720,
      ),
    );
    expect('Line stays verbatim'.allMatches(srtSplit.readAsStringSync()), hasLength(2));
    expect('Line stays verbatim'.allMatches(vttSplit.readAsStringSync()), hasLength(2));
    expect('Line stays verbatim'.allMatches(assSplit.readAsStringSync()), hasLength(2));

    // Undo restores single original cue & removes split right id
    workspace.undo(expectedRevision: workspace.current.revision);
    final restoredCaps = (workspace.current.toJson()['captions'] as List).cast<Map>();
    expect(restoredCaps, hasLength(1));
    expect(restoredCaps[0]['id'], 'src-cue-3');
    expect(captionEntriesFromProjectJson(workspace.current.toJson()), hasLength(1));

    // Crop empty: disappears from both sidecars and captionEntriesFromProjectJson
    workspace.explicitSourceCaptionCrop(
      captionId: cue.id,
      removeStart: srcStart,
      removeDuration: Q.of(5),
      confirmed: true,
      expectedRevision: workspace.current.revision,
    );
    expect((workspace.current.toJson()['captions'] as List), isEmpty);
    expect(captionEntriesFromProjectJson(workspace.current.toJson()), isEmpty);
    final srtEmpty = File('${dir.path}/empty.srt');
    workspace.exportCaptions(srtEmpty, CaptionFormat.srt);
    expect(srtEmpty.readAsStringSync().trim(), isEmpty);

    // Undo restores cropped-empty cue
    workspace.undo(expectedRevision: workspace.current.revision);
    expect((workspace.current.toJson()['captions'] as List), hasLength(1));
    expect(captionEntriesFromProjectJson(workspace.current.toJson()), hasLength(1));
  });

  test('host with studio.fx/speedCurve refuses preview & explicitSourceCaptionCrop with honest message and no history write', () {
    final cue = attachSourceCue(
      'src-cue-curve',
      TimeRange(Q.of(0), Q.of(1)),
      'Curve host cue',
    );
    final clipId = cue.anchorClipId!;
    workspace.edit(
      SetSpeedCurve(clipId, [
        SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
        SpeedCurvePoint(Q.of(2), Q.of(1)),
      ]),
      expectedRevision: workspace.current.revision,
    );
    final revBefore = workspace.current.revision;
    final srcStart = cue.anchorRange!.start;

    final preview = workspace.previewExplicitSourceCaptionCrop(
      captionId: cue.id,
      removeStart: srcStart,
      removeDuration: Q.of(1, 2),
    );
    expect(preview.canApply, isFalse);
    expect(preview.refusal, isNull);
    expect(preview.refusalCode, speedCurveEditRequiresConstantRate);
    expect(preview.refusalMessage, contains('变速曲线'));
    expect(preview.refusalMessage, contains(speedCurveEditRequiresConstantRate));
    expect(workspace.current.revision, revBefore);

    expect(
      () => workspace.explicitSourceCaptionCrop(
        captionId: cue.id,
        removeStart: srcStart,
        removeDuration: Q.of(1, 2),
        confirmed: true,
        expectedRevision: workspace.current.revision,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          speedCurveEditRequiresConstantRate,
        ),
      ),
    );
    expect(workspace.current.revision, revBefore);
  });
}
