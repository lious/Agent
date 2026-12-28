import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show S1NativeCpuFrameSource;

SourcePreviewFrame _previewFrame(int w, int h, Uint8List rgba) =>
    SourcePreviewFrame({
      'width': w,
      'height': h,
      'rgba': rgba,
      'pts': '0',
      'startPts': '0',
      'timeBase': doc.Q.of(1).toJson(),
      'packetsRead': 1,
    });

Uint8List _solidRgba(int w, int h, int r, int g, int b, [int a = 255]) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }
  return out;
}

doc.ProjectDocument _docForClip(
  String clipId, {
  int w = 8,
  int h = 8,
  int fpsNum = 30,
  int durationSec = 1,
}) {
  const hash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  const assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
  const streamId = '$assetId:stream-0';
  const rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
  const v1Id = '01950000-0000-7000-8000-000000000103';
  return doc.ProjectDocument.fromJson({
    'assets': [
      {
        'contentFingerprint': hash,
        'externalLocator': null,
        'id': assetId,
        'kind': 'video',
        'name': 'input.mp4',
        'originalBlobHash': hash,
        'proxyRefs': <dynamic>[],
        'rightsId': rightsId,
        'status': 'ready',
        'streams': [
          {
            'channelLayout': null,
            'channels': null,
            'codec': 'h264',
            'color': {
              'alpha': 'none',
              'bitDepth': 8,
              'matrix': 'bt709',
              'primaries': 'bt709',
              'range': 'limited',
              'transfer': 'bt709',
            },
            'duration': doc.Q.of(durationSec + 1).toJson(),
            'height': h,
            'id': streamId,
            'nominalFrameRate': {'d': 1, 'n': fpsNum},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 15360, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': w,
          },
        ],
        'version': '1',
      },
    ],
    'audioBuses': [
      {
        'effectIds': <String>[],
        'gainDb': 0,
        'id': 'bus-master',
        'inputBusIds': <String>[],
        'muted': false,
        'name': 'Master',
        'outputBusId': null,
        'pan': 0,
        'solo': false,
      },
    ],
    'blobs': [
      {
        'bytes': '91961',
        'hash': hash,
        'mime': 'application/octet-stream',
        'packagePath':
            'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'role': 'original',
      },
    ],
    'briefs': <dynamic>[],
    'captions': <dynamic>[],
    'characters': <dynamic>[],
    'defaultFontRef': null,
    'effects': <dynamic>[],
    'extensions': <String, dynamic>{},
    'fontRefs': <dynamic>[],
    'generationRecords': <dynamic>[],
    'imageDocuments': <dynamic>[],
    'linkGroups': <dynamic>[],
    'markers': <dynamic>[],
    'minReaderVersion': '2.0.0',
    'modelRefs': <dynamic>[],
    'namespace': {'appId': 'test', 'tenantId': 'local', 'workspaceId': 'test'},
    'projectId': 'proj-ui-motion-pec',
    'requiredFeatures': <String>[],
    'retainedSources': <dynamic>[],
    'revision': '0',
    'rightsRecords': [
      {
        'allowedUses': <String>[],
        'assetIds': [assetId],
        'consentId': null,
        'evidenceBlobHash': null,
        'expiresAt': null,
        'holder': 'unknown',
        'id': rightsId,
        'kind': 'license',
        'providerTermsRef': null,
        'statement': 'Test fixture.',
        'territories': <String>[],
        'verified': false,
      },
    ],
    'rootSequenceId': 'sequence-main',
    'scenes': <dynamic>[],
    'schemaVersion': '2.0.0',
    'scripts': <dynamic>[],
    'selectionGroups': <dynamic>[],
    'sequences': [
      {
        'backgroundRGBA': [0, 0, 0, 1],
        'canvas': {
          'height': h,
          'pixelAspect': {'d': 1, 'n': '1'},
          'width': w,
        },
        'duration': doc.Q.of(durationSec).toJson(),
        'frameRate': {'d': 1, 'n': fpsNum},
        'id': 'sequence-main',
        'markerIds': <String>[],
        'masterBusId': 'bus-master',
        'name': 'Main',
        'outputColor': 'rec709',
        'sampleRate': 48000,
        'tracks': [
          {
            'busId': null,
            'id': v1Id,
            'items': [
              {
                'candidateId': null,
                'effectIds': <String>[],
                'enabled': true,
                'id': clipId,
                'linkGroupId': null,
                'lockedFields': <String>[],
                'name': 'input.mp4',
                'provenanceId': null,
                'selectionGroupId': null,
                'shotId': null,
                'source': {
                  'id': assetId,
                  'kind': 'asset',
                  'streamId': streamId,
                  'version': '1',
                },
                'sourceRange': {
                  'duration': doc.Q.of(durationSec).toJson(),
                  'start': doc.Q.of(0).toJson(),
                },
                'timeMap': {'kind': 'linear', 'rate': doc.Q.of(1).toJson()},
                'timelineRange': {
                  'duration': doc.Q.of(durationSec).toJson(),
                  'start': doc.Q.of(0).toJson(),
                },
                'trackId': v1Id,
                'version': '1',
              },
            ],
            'kind': 'video',
            'locked': false,
            'muted': false,
            'name': 'Video 1',
            'order': 0,
            'sequenceId': 'sequence-main',
            'solo': false,
            'syncLock': true,
            'targeted': true,
          },
        ],
        'version': '1',
        'workingColor': 'linear-rec709',
      },
    ],
    'shots': <dynamic>[],
    'title': 'UI Motion PEC Fixture',
    'transitions': <dynamic>[],
  });
}

class _StubLocalExecutor implements exchange.RenderJobExecutor {
  @override
  bool get supportsLocalEncode => true;

  @override
  String get capabilityNote => 'stub local executor for motion PEC test';

  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async {
    throw UnimplementedError('S1 encode override should handle execution');
  }

  @override
  Future<void> cancel(String jobId) async {}
}

void main() {
  testWidgets(
    'T3 & T4: multi-frame Bezier curve + feathered ellipse mask matches byte-for-byte between monitor and product export (3933-3942 rebuild) and freeze isolation holds',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      final src = _solidRgba(8, 8, 190, 110, 70);
      final projectDoc = _docForClip(c.clipId, w: 8, h: 8, fpsNum: 30, durationSec: 1);

      doc.NormalizedTimelineSnapshot? monitorSnapshot;
      final monitorFrames = <int, Uint8List>{};
      doc.NormalizedTimelineSnapshot? exportSnapshot;
      final exportFrames = <int, Uint8List>{};

      final innerSource = S1NativeCpuFrameSource(
        liveDocument: () => projectDoc,
        previewDocumentAt: (_, _) async => _previewFrame(8, 8, src),
      );
      final compositor = doc.S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        nativeFrameSource: (input) async {
          final px = await innerSource(input);
          if (input.snapshot.fixedProjectJson == null) {
            monitorSnapshot = input.snapshot;
            monitorFrames[input.deliveryFrameIndex] = Uint8List.fromList(px.rgba);
          } else {
            exportSnapshot = input.snapshot;
            exportFrames[input.deliveryFrameIndex] = Uint8List.fromList(px.rgba);
          }
          return px;
        },
        rgbaToYuv420: (px) => doc.ProgramYuv420Pixels(
          frame: px.frame,
          width: px.width,
          height: px.height,
          y: Uint8List(px.width * px.height),
          u: Uint8List((px.width ~/ 2) * (px.height ~/ 2)),
          v: Uint8List((px.width ~/ 2) * (px.height ~/ 2)),
        ),
        yuv420ToDisplayRgba: (yuv, {int maxLongEdge = 0}) =>
            doc.ProgramFramePixels(
              frame: yuv.frame,
              width: yuv.width,
              height: yuv.height,
              rgba: monitorFrames[yuv.frame.deliveryFrameIndex] ??
                  Uint8List(yuv.width * yuv.height * 4),
            ),
      );

      final outDir = Directory.systemTemp.createTempSync('gb1-motion-pec-');
      addTearDown(() {
        if (outDir.existsSync()) outDir.deleteSync(recursive: true);
      });
      c.programCompositor = compositor;
      c.workbenchProgramDocument = () => projectDoc;
      c.renderExecutor = _StubLocalExecutor();
      c.renderOutputDirectory = outDir.path;

      // Configure feathered ellipse mask + Bezier easing opacity curve across 0..1s
      c.setMany({
        'mask': 'ellipse',
        'feather': 0.15,
        'maskInvert': false,
      });
      c.selectMotionProperty('opacity');
      c.writeMotionCurve(
        motion.KeyframeTrack(
          property: 'opacity',
          schema: motion.AnimatedPropertySchema.registered('opacity'),
          keys: [
            motion.BezierKeyframe(
              time: 0.0,
              value: 0.2,
              interpolation: motion.KeyframeInterpolation.bezier,
              outHandle: motion.BezierHandle(0.42, 0.0),
            ),
            motion.BezierKeyframe(
              time: 1.0,
              value: 0.9,
              inHandle: motion.BezierHandle(0.58, 1.0),
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              height: 240,
              child: ProgramCompositorMonitor(
                session: session,
                compositor: compositor,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(monitorSnapshot, isNotNull);
      expect(monitorSnapshot!.clipMotionMasksByClipId, isNotNull);
      expect(monitorSnapshot!.clipMotionMasksByClipId!.containsKey(c.clipId), isTrue);

      // Sample monitor compositor directly at f=0, f=15, f=29 using monitor's snapshot
      for (final f in [0, 15, 29]) {
        await compositor.composePixels(
          doc.ProgramCompositorInput(
            snapshot: monitorSnapshot!,
            deliveryFrameIndex: f,
            limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
          ),
        );
      }
      // Verify frames differ along the Bezier curve
      expect(monitorFrames[0], isNot(orderedEquals(monitorFrames[15]!)));
      expect(monitorFrames[15], isNot(orderedEquals(monitorFrames[29]!)));

      final frozenMonitorFrames = {
        for (final e in monitorFrames.entries) e.key: Uint8List.fromList(e.value),
      };

      // Enqueue export (freezes ExportTaskFixedContent)
      final jobId = c.enqueue(exchange.ExportPreset.h264);

      // T4: Mutate workbench mask & curve AFTER enqueue
      c.setMany({
        'mask': 'none',
        'feather': 0.0,
      });
      c.selectMotionProperty('opacity');
      c.writeMotionCurve(
        motion.KeyframeTrack(
          property: 'opacity',
          schema: motion.AnimatedPropertySchema.registered('opacity'),
          keys: [
            motion.BezierKeyframe(time: 0.0, value: 1.0),
            motion.BezierKeyframe(time: 1.0, value: 1.0),
          ],
        ),
      );

      // Run product export (passes through professional_workbench_controller.dart:3933-3942 rebuild)
      await tester.runAsync(() => c.runQueuedJob(jobId));

      expect(exportSnapshot, isNotNull);
      expect(exportSnapshot!.clipMotionMasksByClipId, isNotNull);
      expect(exportSnapshot!.clipGainsByClipId.containsKey(c.clipId), isTrue);
      final frozenCfg = exportSnapshot!.clipMotionMasksByClipId![c.clipId]!;
      expect(frozenCfg['mask'], 'ellipse');
      expect(frozenCfg['feather'], 0.15);

      // Export frame 0, 15, 29 match monitor frame 0, 15, 29 byte-for-byte!
      for (final f in [0, 15, 29]) {
        expect(exportFrames.containsKey(f), isTrue, reason: 'missing export frame $f');
        expect(exportFrames[f], orderedEquals(frozenMonitorFrames[f]!), reason: 'mismatch at frame $f');
      }
    },
  );

  test(
    'T5: non-opacity properties write valid schema, survive reopen & undo, and pre-fix saved schema mismatch is repaired by storedMotionCurve and compositor',
    () async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      session.selectClip('clip-v1');

      // Default masks getter is empty when unset or 'none'
      expect(c.masks.entries, isEmpty);

      for (final prop in ['position.x', 'scale.x', 'rotation', 'crop.left']) {
        c.selectMotionProperty(prop);
        final defaultTrack = c.motionTrack;
        expect(defaultTrack.property, prop);
        expect(defaultTrack.schema.id, prop);

        final edited = motion.KeyframeTrack(
          property: prop,
          schema: motion.AnimatedPropertySchema.registered(prop),
          keys: [
            motion.BezierKeyframe(time: 0.0, value: prop == 'scale.x' ? 0.5 : 0.25),
            motion.BezierKeyframe(time: 1.0, value: prop == 'scale.x' ? 1.5 : 0.75),
          ],
        );
        final depthBefore = session.undoDepth;
        c.writeMotionCurve(edited);
        expect(session.undoDepth, depthBefore + 1);
        final stored = c.storedMotionCurve(prop);
        expect(stored, isNotNull);
        expect(stored!.schema.id, prop);
      }

      // Save & reopen preserves all 4 non-opacity curves
      final savedJson = session.toProjectJson();
      final reopened = DesktopWorkbenchSession();
      addTearDown(reopened.dispose);
      expect(reopened.restoreProjectJson(savedJson), isTrue);
      reopened.selectClip('clip-v1');
      for (final prop in ['position.x', 'scale.x', 'rotation', 'crop.left']) {
        final stored = reopened.professional.storedMotionCurve(prop);
        expect(stored, isNotNull, reason: 'lost $prop after reopen');
        expect(stored!.schema.id, prop);
      }

      // Undo restores last property edit
      session.undo();
      expect(c.storedMotionCurve('crop.left'), isNull);

      // Pre-fix saved bucket: property='position.x', schema.id='opacity'
      final legacySession = DesktopWorkbenchSession();
      addTearDown(legacySession.dispose);
      legacySession.selectClip('clip-v1');
      final lc = legacySession.professional;
      lc.set('curve', {
        'position.x': {
          'version': 1,
          'property': 'position.x',
          'schema': {
            'id': 'opacity',
            'unit': 'scalar',
            'minimum': 0.0,
            'maximum': 1.0,
          },
          'keys': [
            {'time': 0.0, 'value': 0.25, 'interpolation': 'linear', 'preset': 'linear'},
            {'time': 1.0, 'value': 0.25, 'interpolation': 'linear', 'preset': 'linear'},
          ],
        },
      });
      final repairedTrack = lc.storedMotionCurve('position.x');
      expect(repairedTrack, isNotNull);
      expect(repairedTrack!.property, 'position.x');
      expect(repairedTrack.schema.id, 'position.x');

      // Monitor & compositor evaluate repaired bucket identically to correct schema
      final projectDoc = _docForClip(lc.clipId, w: 8, h: 8, fpsNum: 1, durationSec: 1);
      final src = _solidRgba(8, 8, 100, 150, 200);
      final comp = doc.S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => projectDoc,
          previewDocumentAt: (_, _) async => _previewFrame(8, 8, src),
        ).call,
      );
      final snapRepaired = doc.NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        clipMotionMasksByClipId: motion.extractClipMotionMasksByClipId(
          legacySession.professionalData['clips'],
          clipIds: {lc.clipId},
        ),
      );
      final snapValid = doc.NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        clipMotionMasksByClipId: {
          lc.clipId: {
            'curve': {
              'position.x': motion.KeyframeTrack(
                property: 'position.x',
                schema: motion.AnimatedPropertySchema.registered('position.x'),
                keys: [
                  motion.BezierKeyframe(time: 0.0, value: 0.25),
                  motion.BezierKeyframe(time: 1.0, value: 0.25),
                ],
              ).toJson(),
            },
          },
        },
      );
      final pxRepaired = await comp.composePixels(
        doc.ProgramCompositorInput(
          snapshot: snapRepaired,
          deliveryFrameIndex: 0,
          limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
        ),
      );
      final pxValid = await comp.composePixels(
        doc.ProgramCompositorInput(
          snapshot: snapValid,
          deliveryFrameIndex: 0,
          limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(pxRepaired.rgba, orderedEquals(pxValid.rgba));
    },
  );

  testWidgets('Motion panel defaults shape mask to none and displays updated honesty copy', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.selectClip('clip-v1');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfessionalInspector(
            controller: session.professional,
            tab: '动效',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('d3-motion-curve-banner')), findsOneWidget);
    expect(
      find.textContaining('12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出'),
      findsOneWidget,
    );
    expect(
      find.textContaining('本页形状蒙版、羽化与反转蒙版已接入节目监视器与桌面导出，但不覆写文档级 nleDocument mask 效果'),
      findsOneWidget,
    );
    expect(session.professional.masks.entries, isEmpty);
    session.professional.set('mask', 'rectangle');
    expect(session.professional.masks.entries, hasLength(1));
  });
}
