import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show ClipColorGradeSpec, S1NativeCpuFrameSource;

const _invertCube = '''
TITLE "invert"
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _inputRangeCube = '''
TITLE "input-range"
LUT_3D_INPUT_RANGE 0.0 1.0
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _mixed1d3dCube = '''
TITLE "mixed-1d-3d"
LUT_1D_SIZE 32
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _dupTitleSizeCube = '''
TITLE "first"
TITLE "second"
LUT_3D_SIZE 4
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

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

doc.ProjectDocument _docForClip(String clipId, {int w = 2, int h = 2}) {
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
            'duration': doc.Q.of(2).toJson(),
            'height': h,
            'id': streamId,
            'nominalFrameRate': {'d': 1, 'n': 1},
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
    'projectId': 'proj-ui-pec',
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
        'duration': doc.Q.of(1).toJson(),
        'frameRate': {'d': 1, 'n': 1},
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
                  'duration': doc.Q.of(1).toJson(),
                  'start': doc.Q.of(0).toJson(),
                },
                'timeMap': {'kind': 'linear', 'rate': doc.Q.of(1).toJson()},
                'timelineRange': {
                  'duration': doc.Q.of(1).toJson(),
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
    'title': 'UI PEC Fixture',
    'transitions': <dynamic>[],
  });
}

class _StubLocalExecutor implements exchange.RenderJobExecutor {
  @override
  bool get supportsLocalEncode => true;

  @override
  String get capabilityNote => 'stub local executor for PEC test';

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
  test('T1 & T7: gradedPixels, applyClipColorGradeToRgba8, and S1ProgramCompositor.composePixels match byte-for-byte including warm, contrast, and prefab cube variants', () async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    final src = Uint8List.fromList([
      40, 120, 210, 255,
      180, 90, 30, 255,
      64, 200, 110, 255,
      220, 45, 160, 255,
    ]);
    c.pixels[c.clipId] = ProfessionalPixels(2, 2, src);
    final projectDoc = _docForClip(c.clipId, w: 2, h: 2);
    final compositor = doc.S1ProgramCompositor(
      canvasWidth: 2,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => projectDoc,
        previewDocumentAt: (_, _) async => _previewFrame(2, 2, src),
      ).call,
    );

    expect(c.importStageCube('inputLut', _invertCube), isNull);
    c.setMany({
      'creativeLut': 'warm',
      'lift': 0.08,
      'gammaG': 0.12,
      'gainB': -0.1,
      'hue': 20.0,
      'saturation': 1.15,
      'lumaCurvePoints': [
        {'x': 0.0, 'y': 0.0},
        {'x': 0.5, 'y': 0.65},
        {'x': 1.0, 'y': 1.0},
      ],
    });
    final spec = color.ClipColorGradeSpec.fromProfessionalClipConfig(c.config);
    final direct = color.applyClipColorGradeToRgba8(src, spec);
    final graded = c.gradedPixels!.rgba;
    final composed = await compositor.composePixels(
      doc.ProgramCompositorInput(
        snapshot: doc.NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
          clipColorGradesByClipId: color.extractClipColorGradesByClipId(
            session.professionalData['clips'],
          ),
        ),
        deliveryFrameIndex: 0,
        limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(graded, orderedEquals(direct));
    expect(composed.rgba, orderedEquals(direct));

    final s2 = DesktopWorkbenchSession();
    addTearDown(s2.dispose);
    final c2 = s2.professional;
    c2.pixels[c2.clipId] = ProfessionalPixels(2, 2, src);
    c2.set('rgbCurve', 'contrast');
    final spec2 = color.ClipColorGradeSpec.fromProfessionalClipConfig(c2.config);
    expect(spec2.isIdentity, isFalse);
    final doc2 = _docForClip(c2.clipId, w: 2, h: 2);
    final comp2 = doc.S1ProgramCompositor(
      canvasWidth: 2,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => doc2,
        previewDocumentAt: (_, _) async => _previewFrame(2, 2, src),
      ).call,
    );
    final composed2 = await comp2.composePixels(
      doc.ProgramCompositorInput(
        snapshot: doc.NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
          clipColorGradesByClipId: color.extractClipColorGradesByClipId(
            s2.professionalData['clips'],
          ),
        ),
        deliveryFrameIndex: 0,
        limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(c2.gradedPixels!.rgba, orderedEquals(composed2.rgba));

    for (final variant in [_inputRangeCube, _mixed1d3dCube, _dupTitleSizeCube]) {
      final s3 = DesktopWorkbenchSession();
      addTearDown(s3.dispose);
      final c3 = s3.professional;
      c3.pixels[c3.clipId] = ProfessionalPixels(2, 2, src);
      expect(c3.importStageCube('inputLut', variant), isNull);
      final doc3 = _docForClip(c3.clipId, w: 2, h: 2);
      final comp3 = doc.S1ProgramCompositor(
        canvasWidth: 2,
        canvasHeight: 2,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => doc3,
          previewDocumentAt: (_, _) async => _previewFrame(2, 2, src),
        ).call,
      );
      final composed3 = await comp3.composePixels(
        doc.ProgramCompositorInput(
          snapshot: doc.NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            clipColorGradesByClipId: color.extractClipColorGradesByClipId(
              s3.professionalData['clips'],
            ),
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(c3.gradedPixels!.rgba, orderedEquals(composed3.rgba));
    }
  });

  testWidgets('T2 & T3: monitor snapshot and product export path (3995-4006 rebuild) match byte-for-byte and freeze isolation holds', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    final src = Uint8List.fromList([
      50, 110, 200, 255,
      170, 80, 40, 255,
      90, 190, 120, 255,
      210, 60, 150, 255,
    ]);
    final projectDoc = _docForClip(c.clipId, w: 2, h: 2);

    doc.NormalizedTimelineSnapshot? monitorSnapshot;
    Uint8List? monitorRgba;
    doc.NormalizedTimelineSnapshot? exportSnapshot;
    Uint8List? exportRgba;

    final innerSource = S1NativeCpuFrameSource(
      liveDocument: () => projectDoc,
      previewDocumentAt: (_, _) async => _previewFrame(2, 2, src),
    );
    final compositor = doc.S1ProgramCompositor(
      canvasWidth: 2,
      canvasHeight: 2,
      nativeFrameSource: (input) async {
        final px = await innerSource(input);
        if (input.snapshot.fixedProjectJson == null) {
          monitorSnapshot = input.snapshot;
          monitorRgba = Uint8List.fromList(px.rgba);
        } else {
          exportSnapshot = input.snapshot;
          exportRgba = Uint8List.fromList(px.rgba);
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
            rgba: monitorRgba ?? Uint8List(yuv.width * yuv.height * 4),
          ),
    );

    final outDir = Directory.systemTemp.createTempSync('gb1-pec-export-');
    addTearDown(() {
      if (outDir.existsSync()) outDir.deleteSync(recursive: true);
    });
    c.programCompositor = compositor;
    c.workbenchProgramDocument = () => projectDoc;
    c.renderExecutor = _StubLocalExecutor();
    c.renderOutputDirectory = outDir.path;

    expect(c.importStageCube('inputLut', _invertCube), isNull);
    c.setMany({
      'creativeLut': 'warm',
      'lift': 0.1,
      'hue': 15.0,
      'rgbCurve': 'contrast',
    });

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
    expect(monitorSnapshot!.clipColorGradesByClipId, isNotNull);
    expect(monitorSnapshot!.clipColorGradesByClipId!.containsKey(c.clipId), isTrue);
    final frozenMonitorRgba = Uint8List.fromList(monitorRgba!);

    final jobId = c.enqueue(exchange.ExportPreset.h264);

    // T3: Mutate workbench color grade AFTER export enqueue!
    c.setMany({
      'inputLutBypass': true,
      'creativeLut': 'identity',
      'lift': -0.15,
      'hue': -60.0,
      'rgbCurve': 'linear',
    });

    await c.runQueuedJob(jobId);

    expect(exportSnapshot, isNotNull);
    expect(exportSnapshot!.clipColorGradesByClipId, isNotNull);
    final frozenGrade = exportSnapshot!.clipColorGradesByClipId![c.clipId]!;
    expect(frozenGrade['creativeLut'], 'warm');
    expect(frozenGrade['lift'], 0.1);
    expect(frozenGrade['rgbCurve'], 'contrast');
    expect(frozenGrade['inputLutBypass'], isNot(true));

    expect(exportRgba, isNotNull);
    expect(exportRgba, orderedEquals(frozenMonitorRgba));

    final liveSpec = color.ClipColorGradeSpec.fromProfessionalClipConfig(c.config);
    final liveRgba = color.applyClipColorGradeToRgba8(src, liveSpec);
    expect(exportRgba, isNot(orderedEquals(liveRgba)));
  });

  testWidgets('Color panel displays updated PEC honesty copy', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfessionalInspector(
            controller: session.professional,
            tab: '调色',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pro-color-pec-honesty')), findsOneWidget);
    expect(
      find.text(
        '三段 LUT、色轮、HSL 与曲线已接入节目监视器与桌面离线导出（单轨/底轨转场区段若含调色将显式拒绝；Web 导出在含非恒等片段调色时显式拒绝；HDR 实屏与硬编资格仍未验证）',
      ),
      findsOneWidget,
    );
  });

  test('T9: Web export override uses shared ClipColorGradeSpec.isIdentity from s1_native_cpu_frame_source.dart and refuses non-identity grades', () {
    expect(
      ClipColorGradeSpec.fromProfessionalClipConfig(const {}).isIdentity,
      isTrue,
    );
    expect(
      ClipColorGradeSpec.fromProfessionalClipConfig(const {
        'creativeLut': 'warm',
      }).isIdentity,
      isFalse,
    );
    expect(
      ClipColorGradeSpec.fromProfessionalClipConfig(const {
        'rgbCurve': 'contrast',
      }).isIdentity,
      isFalse,
    );
    expect(
      ClipColorGradeSpec.fromProfessionalClipConfig(const {
        'lift': 0.1,
      }).isIdentity,
      isFalse,
    );

    final webSrc = File(
      '${Directory.current.path}/../../apps/studio_web/lib/wasm_program_compositor.dart',
    ).readAsStringSync();
    expect(webSrc.contains('CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED'), isTrue);
    expect(webSrc.contains('ClipColorGradeSpec.fromProfessionalClipConfig'), isTrue);
    expect(webSrc.contains('s1_native_cpu_frame_source.dart'), isTrue);
    expect(webSrc.contains('package:studio_sdk/studio_sdk.dart'), isFalse);
    expect(webSrc.contains('package:studio_color_hdr/'), isFalse);
  });
}
