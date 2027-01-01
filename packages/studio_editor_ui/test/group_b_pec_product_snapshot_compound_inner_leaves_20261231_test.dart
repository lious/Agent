import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_color_hdr/studio_color_hdr.dart'
    show
        ClipColorGradeSpec,
        applyClipColorGradeToRgba8,
        extractClipColorGradesByClipId;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/reachable_document_clip_ids.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        AnimatedPropertySchema,
        BezierKeyframe,
        KeyframeTrack,
        extractClipMotionMasksByClipId,
        extractClipAdjustmentLayersByClipId,
        extractClipRetimeByClipId;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart'
    show planProductShellProgramAudioRetime;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show S1NativeCpuFrameSource;

import 'support/fake_program_yuv420.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
const _v1Id = '01950000-0000-7000-8000-000000000103';
const _v2Id = '01950000-0000-7000-8000-000000000104';
const _v3Id = '01950000-0000-7000-8000-000000000105';

const _swapRbCubeLut = '''
TITLE "SwapRB"
LUT_3D_SIZE 2
0.0 0.0 0.0
0.0 0.0 1.0
0.0 1.0 0.0
0.0 1.0 1.0
1.0 0.0 0.0
1.0 0.0 1.0
1.0 1.0 0.0
1.0 1.0 1.0
''';

const _badCubeLut = 'corrupt cube';

const _leafGrade = <String, dynamic>{'saturation': 0.0};
const _outerGrade = <String, dynamic>{'lift': 0.15, 'gain': 0.8};
const _lutGrade = <String, dynamic>{
  'inputLutData': {'cubeText': _swapRbCubeLut},
};
const _wheelsGrade = <String, dynamic>{'lift': 0.1, 'gamma': 1.3, 'gain': 0.7};
const _hslGrade = <String, dynamic>{
  'hue': 40.0,
  'saturation': 1.4,
  'lightness': 0.9,
};
const _curvesGrade = <String, dynamic>{
  'lumaCurvePoints': [
    {'x': 0.0, 'y': 0.1},
    {'x': 0.5, 'y': 0.65},
    {'x': 1.0, 'y': 0.95},
  ],
};

SourcePreviewFrame _frame(int w, int h, Uint8List rgba) => SourcePreviewFrame({
  'width': w,
  'height': h,
  'rgba': rgba,
  'pts': '0',
  'startPts': '0',
  'timeBase': Q.of(1).toJson(),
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

Uint8List _grade(Uint8List rgba, Map<String, dynamic> cfg) =>
    applyClipColorGradeToRgba8(
      rgba,
      ClipColorGradeSpec.fromProfessionalClipConfig(cfg),
    );

Map<String, dynamic> _range(Q start, Q dur) => {
  'start': start.toJson(),
  'duration': dur.toJson(),
};

Map<String, dynamic> _clipJson(
  String id,
  String trackId, {
  Q? start,
  required Q dur,
  Q? sourceStart,
  String sourceKind = 'asset',
  String? sourceId,
}) => {
  'candidateId': null,
  'effectIds': <String>[],
  'enabled': true,
  'id': id,
  'linkGroupId': null,
  'lockedFields': <String>[],
  'name': id,
  'provenanceId': null,
  'selectionGroupId': null,
  'shotId': null,
  'source': {
    'id': sourceId ?? _assetId,
    'kind': sourceKind,
    'streamId': sourceKind == 'asset' ? _streamId : null,
    'version': '1',
  },
  'sourceRange': _range(sourceStart ?? Q.of(0), dur),
  'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
  'timelineRange': _range(start ?? Q.of(0), dur),
  'trackId': trackId,
  'version': '1',
};

Map<String, dynamic> _videoTrackJson(
  String id,
  int order,
  String sequenceId,
  List<Map<String, dynamic>> items,
) => {
  'busId': null,
  'id': id,
  'items': items,
  'kind': 'video',
  'locked': false,
  'muted': false,
  'name': 'Video ${order + 1}',
  'order': order,
  'sequenceId': sequenceId,
  'solo': false,
  'syncLock': true,
  'targeted': order == 0,
};

Map<String, dynamic> _sequenceJson({
  required String id,
  required List<num> background,
  required Q duration,
  required int fpsNum,
  required int fpsDen,
  required List<Map<String, dynamic>> tracks,
  int canvas = 8,
}) => {
  'backgroundRGBA': background,
  'canvas': {
    'height': canvas,
    'pixelAspect': {'d': 1, 'n': '1'},
    'width': canvas,
  },
  'duration': duration.toJson(),
  'frameRate': {'d': fpsDen, 'n': fpsNum},
  'id': id,
  'markerIds': <String>[],
  'masterBusId': 'bus-master',
  'name': id,
  'outputColor': 'rec709',
  'sampleRate': 48000,
  'tracks': tracks,
  'version': '1',
  'workingColor': 'linear-rec709',
};

/// Root sequence with [rootTracks]; child sequence `seq-child` with transparent
/// background unless overridden.
ProjectDocument _buildDoc({
  required List<Map<String, dynamic>> rootTracks,
  List<Map<String, dynamic>>? childTracks,
  List<Map<String, dynamic>> extraSequences = const [],
  List<num> rootBackground = const [0, 0, 0, 1],
  List<num> childBackground = const [0, 0, 0, 0],
  Q? duration,
  Q? childDuration,
  int fpsNum = 10,
  int fpsDen = 1,
  List<Map<String, dynamic>> effects = const [],
  int canvas = 8,
}) {
  final dur = duration ?? Q.of(4);
  final json = <String, dynamic>{
    'assets': [
      {
        'contentFingerprint': _hash,
        'externalLocator': null,
        'id': _assetId,
        'kind': 'video',
        'name': 'input.mp4',
        'originalBlobHash': _hash,
        'proxyRefs': <dynamic>[],
        'rightsId': _rightsId,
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
            'duration': Q.of(60).toJson(),
            'height': canvas,
            'id': _streamId,
            'nominalFrameRate': {'d': fpsDen, 'n': fpsNum},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 15360, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': canvas,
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
        'hash': _hash,
        'mime': 'application/octet-stream',
        'packagePath': 'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'role': 'original',
      },
    ],
    'briefs': <dynamic>[],
    'captions': <dynamic>[],
    'characters': <dynamic>[],
    'defaultFontRef': null,
    'effects': effects,
    'extensions': <String, dynamic>{},
    'fontRefs': <dynamic>[],
    'generationRecords': <dynamic>[],
    'imageDocuments': <dynamic>[],
    'linkGroups': <dynamic>[],
    'markers': <dynamic>[],
    'minReaderVersion': '2.0.0',
    'modelRefs': <dynamic>[],
    'namespace': {'appId': 'test', 'tenantId': 'local', 'workspaceId': 'test'},
    'projectId': 'gb2-compound-grade-fixture',
    'requiredFeatures': <String>[],
    'retainedSources': <dynamic>[],
    'revision': '0',
    'rightsRecords': [
      {
        'allowedUses': <String>[],
        'assetIds': [_assetId],
        'consentId': null,
        'evidenceBlobHash': null,
        'expiresAt': null,
        'holder': 'unknown',
        'id': _rightsId,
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
      _sequenceJson(
        id: 'sequence-main',
        background: rootBackground,
        duration: dur,
        fpsNum: fpsNum,
        fpsDen: fpsDen,
        tracks: rootTracks,
        canvas: canvas,
      ),
      if (childTracks != null)
        _sequenceJson(
          id: 'seq-child',
          background: childBackground,
          duration: childDuration ?? dur,
          fpsNum: fpsNum,
          fpsDen: fpsDen,
          tracks: childTracks,
          canvas: canvas,
        ),
      ...extraSequences,
    ],
    'shots': <dynamic>[],
    'title': 'GB2 Compound Grade Fixture',
    'transitions': <dynamic>[],
  };
  return ProjectDocument.fromJson(json);
}

class _Calls {
  int preview = 0;
  int layer = 0;
  int get total => preview + layer;
}

S1NativeCpuFrameSource _source(
  ProjectDocument doc,
  Uint8List rgba, {
  _Calls? calls,
  bool withLayer = true,
  int w = 8,
  int h = 8,
}) => S1NativeCpuFrameSource(
  liveDocument: () => doc,
  previewDocumentAt: (_, _) async {
    calls?.preview++;
    return _frame(w, h, rgba);
  },
  previewLayerDocumentAt: withLayer
      ? (_, _) async {
          calls?.layer++;
          return _frame(w, h, rgba);
        }
      : null,
);

Future<ProgramFramePixels> _render(
  S1NativeCpuFrameSource source,
  NormalizedTimelineSnapshot snapshot, {
  int frame = 0,
}) => source(
  ProgramCompositorInput(
    snapshot: snapshot,
    deliveryFrameIndex: frame,
    limiterChoice: const ProgramLimiterChoice(enabled: false),
  ),
);

typedef J = Map<String, dynamic>;
final _src = _solidRgba(8, 8, 90, 140, 200);
int _uidCounter = 0;
String _uid() => 'product-test-${++_uidCounter}';

J _clone(Map value) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);

J _seq(J d, String id) =>
    (d['sequences'] as List).cast<J>().singleWhere((s) => s['id'] == id);

Map _item(J d, String id) {
  for (final s in d['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      for (final i in (t as Map)['items'] as List) {
        if ((i as Map)['id'] == id) return i;
      }
    }
  }
  throw StateError('missing clip $id');
}

J _audioTrack(String id, int order, String seq, List<J> items) => {
  ..._videoTrackJson(id, order, seq, items),
  'kind': 'audio',
  'busId': 'bus-master',
};

ProjectDocument _flat({
  String layout = 'single',
  bool audio = false,
  bool adjust = false,
}) {
  final leaf = _clipJson('leaf-v1', _v1Id, dur: Q.of(4));
  final tracks = <J>[];
  if (audio && layout == 'audio-only') {
    tracks.add(
      _audioTrack('audio-track', 0, 'sequence-main', [
        _clipJson('leaf-a1', 'audio-track', dur: Q.of(4)),
      ]),
    );
  } else if (layout == 'upper') {
    tracks.add(
      _videoTrackJson(_v2Id, 0, 'sequence-main', [
        _clipJson('plain-1', _v2Id, dur: Q.of(4)),
      ]),
    );
    tracks.add(_videoTrackJson(_v1Id, 1, 'sequence-main', [leaf]));
  } else {
    tracks.add(_videoTrackJson(_v1Id, 0, 'sequence-main', [leaf]));
    if (layout == 'bottom') {
      tracks.add(
        _videoTrackJson(_v2Id, 1, 'sequence-main', [
          _clipJson('plain-1', _v2Id, dur: Q.of(4)),
        ]),
      );
    }
  }
  if (audio && layout != 'audio-only') {
    tracks.add(
      _audioTrack('audio-track', 2, 'sequence-main', [
        _clipJson('leaf-a1', 'audio-track', dur: Q.of(4)),
      ]),
    );
  }
  if (adjust) {
    tracks.add(
      _videoTrackJson(_v3Id, 3, 'sequence-main', [
        _clipJson('root-adj', _v3Id, dur: Q.of(4)),
      ]),
    );
  }
  final J json;
  if (audio) {
    final initial = _buildDoc(
      rootTracks: [
        _videoTrackJson(_v1Id, 0, 'sequence-main', [leaf]),
      ],
    ).toJson();
    json = _clone(initial);
    (json['sequences'] as List).first['tracks'] = tracks;
  } else {
    json = _clone(_buildDoc(rootTracks: tracks).toJson());
  }
  if (audio) {
    final asset = (json['assets'] as List).first as Map;
    final audioAsset = _clone(asset);
    final pure = layout == 'audio-only';
    final audioId = pure ? _assetId : 'audio-asset';
    audioAsset['id'] = audioId;
    audioAsset['kind'] = 'audio';
    audioAsset['name'] = 'input.wav';
    final stream = (audioAsset['streams'] as List).first as Map;
    stream.addAll(<String, dynamic>{
      'id': '$audioId:stream-0',
      'type': 'audio',
      'codec': 'pcm_s16le',
      'channelLayout': 'stereo',
      'channels': 2,
      'sampleRate': 48000,
      'color': null,
      'height': null,
      'width': null,
      'nominalFrameRate': null,
      'pixelFormat': null,
      'rotationDeg': 0,
    });
    if (pure) {
      (json['assets'] as List)[0] = audioAsset;
    } else {
      (json['assets'] as List).add(audioAsset);
      final rights = (json['rightsRecords'] as List).first as Map;
      (rights['assetIds'] as List).add(audioId);
    }
    (_item(json, 'leaf-a1')['source'] as Map).addAll(<String, String?>{
      'id': audioId,
      'streamId': '$audioId:stream-0',
    });
  }
  return ProjectDocument.fromJson(json);
}

final class _Executor implements exchange.RenderJobExecutor {
  @override
  bool get supportsLocalEncode => true;
  @override
  String get capabilityNote => 'product snapshot test executor';
  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async => throw StateError('unexpected trim executor');
  @override
  Future<void> cancel(String jobId) async {}
}

final class _AudioRecorder implements ProductShellProgramAudioEvaluator {
  final documents = <J>[];
  final errors = <StudioException>[];
  Object? otherError;

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    documents.add(_clone(projectDocument));
    try {
      planProductShellProgramAudioRetime(
        projectDocument: projectDocument,
        includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
      );
    } on StudioException catch (e) {
      errors.add(e);
      rethrow;
    } catch (e) {
      otherError = e;
      rethrow;
    }
    Directory(directory).createSync(recursive: true);
    final file = File('$directory/mix.f32');
    file.writeAsBytesSync(Uint8List(4800 * 8));
    return ProductShellProgramAudioEvaluation(
      path: file.path,
      sampleCount: 4800,
      appliedLimiter: limiterChoice.enabled,
      peak: 0,
    );
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {}
  @override
  void seekProgramAudio({required int sample}) {}
  @override
  void pauseProgramAudio() {}
  @override
  void stopProgramAudio() {}
  @override
  PlaybackAudioStatus readStatus() => PlaybackAudioStatus.unavailable;
}

class _Product {
  _Product([ProjectDocument? initial]) {
    session = DesktopWorkbenchSession();
    tmp = Directory.systemTemp.createTempSync('product-inner-leaves-');
    addTearDown(() {
      session.dispose();
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });
    c.bindNleDocument(initial ?? _flat());
    c.renderOutputDirectory = tmp.path;
    c.renderExecutor = _Executor();
    c.programCompositor = compositor;
  }

  late final DesktopWorkbenchSession session;
  late final Directory tmp;
  ProfessionalWorkbenchController get c => session.professional;
  NormalizedTimelineSnapshot? monitorSnapshot;
  final _AudioRecorder audio = _AudioRecorder();

  J get json => _clone(c.nleDocument.toJson());
  Set<String> get roots => {for (final clip in session.clips) clip.id};

  late final S1ProgramCompositor compositor = S1ProgramCompositor(
    canvasWidth: 8,
    canvasHeight: 8,
    nativeFrameSource: (input) {
      monitorSnapshot = input.snapshot;
      final index = input.deliveryFrameIndex;
      return ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: index,
          effectEvaluationId: 'capture-$index',
        ),
        width: 8,
        height: 8,
        rgba: Uint8List.fromList(_src),
      );
    },
    rgbaToYuv420: fakeProgramRgbaToYuv420,
    yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
  );

  void set(String id, J config, {bool replace = false, bool panel = false}) {
    final data = _clone(session.professionalPanelPreview);
    final clips = data['clips'] is Map
        ? Map<String, dynamic>.from(data['clips'] as Map)
        : <String, dynamic>{};
    final old = !replace && clips[id] is Map
        ? Map<String, dynamic>.from(clips[id] as Map)
        : <String, dynamic>{};
    clips[id] = {...old, ...config};
    data['clips'] = clips;
    if (panel) {
      session.commitProfessionalPanelPreview(data);
    } else {
      session.commitProfessional(data);
    }
  }

  String nestFor(String seqId, {String? trackId}) {
    final message = session.editMessage;
    for (final s in json['sequences'] as List) {
      for (final t in (s as Map)['tracks'] as List) {
        if (trackId != null && (t as Map)['id'] != trackId) continue;
        for (final i in (t as Map)['items'] as List) {
          final source = (i as Map)['source'];
          if (source is Map &&
              source['kind'] == 'sequence' &&
              source['id'] == seqId) {
            return i['id'] as String;
          }
        }
      }
    }
    throw StateError('no compound for $seqId: $message');
  }

  String compound({
    List<String> ids = const ['leaf-v1'],
    String seq = 'seq-child',
    bool transparent = true,
  }) {
    c.applyNle(nle.CreateCompoundClipOp(clipIds: ids, newSequenceId: seq));
    final message = session.editMessage;
    expect(
      (json['sequences'] as List).any((s) => (s as Map)['id'] == seq),
      isTrue,
      reason: 'compound creation failed: $message',
    );
    if (transparent) background(seq, [0, 0, 0, 0]);
    return nestFor(seq);
  }

  void edit(void Function(J d) change) {
    final d = json;
    change(d);
    c.bindNleDocument(ProjectDocument.fromJson(d));
  }

  void background(String seq, List<num> rgba) =>
      edit((d) => _seq(d, seq)['backgroundRGBA'] = rgba);

  void storeRaw(J d) {
    final data = session.professionalData;
    data['nleDocument'] = d;
    session.commitProfessional(data);
  }

  void opacity(String id, double value) {
    var serial = 1;
    final d = applyEdit(
      c.nleDocument,
      SetOpacityKeyframe(id, Q.of(0), value),
      newId: _uid,
      nextVersion: (_) => (++serial).toString(),
    );
    c.bindNleDocument(d);
  }

  Future<NormalizedTimelineSnapshot> mount(
    WidgetTester tester, {
    bool playing = false,
  }) async {
    monitorSnapshot = null;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    if (playing) session.isPlaying = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 240,
            child: ProgramCompositorMonitor(
              key: UniqueKey(),
              session: session,
              compositor: compositor,
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(monitorSnapshot, isNotNull, reason: session.editMessage);
    return monitorSnapshot!;
  }

  NormalizedTimelineSnapshot freeze() {
    c.bindExportCloneForExportStart();
    return c.debugExportComposeSnapshot();
  }

  Set<String> collect() => collectReachableDocumentClipIds(json, roots);
}

J _maps(NormalizedTimelineSnapshot s) => {
  'clipColorGradesByClipId': s.clipColorGradesByClipId ?? <String, dynamic>{},
  'clipMotionMasksByClipId': s.clipMotionMasksByClipId ?? <String, dynamic>{},
  'clipAdjustmentLayersByClipId':
      s.clipAdjustmentLayersByClipId ?? <String, dynamic>{},
  'clipRetimeByClipId': s.clipRetimeByClipId ?? <String, dynamic>{},
};

void _expectSame(
  _Product p,
  NormalizedTimelineSnapshot preview,
  NormalizedTimelineSnapshot exported,
) {
  expect(_maps(exported), equals(_maps(preview)));
  final direct = p.c.exportCloneTimelineFromSession();
  for (final key in _maps(preview).keys) {
    expect(direct[key], equals(_maps(preview)[key]), reason: key);
  }
}

Future<(NormalizedTimelineSnapshot, NormalizedTimelineSnapshot)> _both(
  WidgetTester tester,
  _Product p,
) async {
  final preview = await p.mount(tester);
  final exported = p.freeze();
  _expectSame(p, preview, exported);
  return (preview, exported);
}

Future<StudioException> _failure(FutureOr<Object?> Function() run) async {
  try {
    await run();
  } on StudioException catch (e) {
    return e;
  }
  fail('Expected StudioException');
}

Future<void> _rejectBoth(
  _Product p,
  (NormalizedTimelineSnapshot, NormalizedTimelineSnapshot) snaps, {
  String code = 'UNSUPPORTED_EDIT_TECHNIQUE',
  String? path = 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
}) async {
  final failures = <StudioException>[];
  for (final entry in [
    (snaps.$1, p.c.nleDocument),
    (snaps.$2, ProjectDocument.fromJson(p.c.debugExportFixedProjectJson!)),
  ]) {
    final calls = _Calls();
    final source = _source(entry.$2, _src, calls: calls);
    final compositor = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: source.call,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
    );
    ProgramFramePixels? returned;
    final error = await _failure(() async {
      returned = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: entry.$1,
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      return returned;
    });
    expect(error.code, code, reason: '$error');
    if (path != null) expect(error.path, path, reason: '$error');
    expect(calls.total, 0);
    expect(returned, isNull);
    failures.add(error);
  }
  expect(failures[0].code, failures[1].code);
}

void _samePixels(ProgramFramePixels a, ProgramFramePixels b) {
  expect(a.width, b.width);
  expect(a.height, b.height);
  expect(a.rgba, orderedEquals(b.rgba));
}

J _motion() => {
  'curve': {
    'opacity': KeyframeTrack(
      property: 'opacity',
      schema: AnimatedPropertySchema.registered('opacity'),
      keys: [
        BezierKeyframe(time: 0, value: 0.2),
        BezierKeyframe(time: 4, value: 0.8),
      ],
    ).toJson(),
  },
};

void main() {
  final grades = <String, J>{
    'LUT': _lutGrade,
    'wheels': _wheelsGrade,
    'HSL': _hslGrade,
    'curves': _curvesGrade,
  };

  for (final grade in grades.entries) {
    final name = grade.key;
    testWidgets(
      'T1: $name before creating compound reaches preview and export',
      (tester) async {
        final p = _Product(_flat(adjust: true));
        p.set('leaf-v1', {...grade.value});
        const adjustment = <String, dynamic>{'adjustment': true, 'lift': 0.2};
        p.set('root-adj', {...adjustment});
        final nest = p.compound();
        p.set(nest, _outerGrade);

        expect(_item(p.json, 'leaf-v1')['id'], 'leaf-v1');
        expect(p.roots, isNot(contains('leaf-v1')));
        expect(p.roots, contains(nest));
        expect(
          (p.session.professionalData['clips'] as Map)['leaf-v1'],
          equals(grade.value),
        );

        final snaps = await _both(tester, p);
        for (final s in [snaps.$1, snaps.$2]) {
          expect(s.clipColorGradesByClipId!['leaf-v1'], equals(grade.value));
          expect(s.clipColorGradesByClipId![nest], equals(_outerGrade));
          expect(s.clipAdjustmentLayersByClipId!['root-adj'], isNotNull);
        }

        final previewCompositor = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          nativeFrameSource: _source(p.c.nleDocument, _src).call,
        );
        final preview = await previewCompositor.composePixels(
          ProgramCompositorInput(
            snapshot: snaps.$1,
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );

        final expectedInput = _grade(_grade(_src, grade.value), _outerGrade);
        final plain = _buildDoc(
          rootTracks: [
            _videoTrackJson(_v1Id, 0, 'sequence-main', [
              _clipJson('plain-1', _v1Id, dur: Q.of(4)),
            ]),
            _videoTrackJson(_v3Id, 3, 'sequence-main', [
              _clipJson('root-adj', _v3Id, dur: Q.of(4)),
            ]),
          ],
        );
        final reference = await _render(
          _source(plain, expectedInput),
          NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            clipAdjustmentLayersByClipId: snaps.$1.clipAdjustmentLayersByClipId,
          ),
        );
        _samePixels(preview, reference);
        expect(preview.rgba, isNot(orderedEquals(expectedInput)));

        final encoded = await tester.runAsync(
          () => encodeS1ProgramFrameSequence(
            compositor: S1ProgramCompositor(
              canvasWidth: 8,
              canvasHeight: 8,
              rgbaToYuv420: fakeProgramRgbaToYuv420,
              nativeFrameSource: _source(
                ProjectDocument.fromJson(p.c.debugExportFixedProjectJson!),
                _src,
              ).call,
            ),
            snapshot: snaps.$2,
            frameCount: 1,
            outputPath: '${p.tmp.path}/out.mp4',
            fpsNum: 10,
            fpsDen: 1,
            captureFrames: const [0],
          ),
        );
        expect(encoded, isNotNull);
        final caps = encoded!['preEncoderRgbaDiagnostic'] as List;
        final captured = caps.single as Map;
        expect(captured['width'] ?? 8, preview.width);
        expect(captured['height'] ?? 8, preview.height);
        expect(
          (captured['rgba'] as List).cast<int>(),
          orderedEquals(preview.rgba),
        );
      },
    );
  }

  testWidgets('T2: outer-only, inner and outer, and cancelled panel preview', (
    tester,
  ) async {
    final p = _Product(_flat(adjust: true));
    final nest = p.compound();
    p.set(nest, _outerGrade);
    var snaps = await _both(tester, p);
    expect(snaps.$1.clipColorGradesByClipId, {nest: _outerGrade});

    p.set('leaf-v1', {..._leafGrade, 'mask': 'circle', 'pecReverse': true});
    p.set('root-adj', {'adjustment': true, 'lift': 0.2});
    snaps = await _both(tester, p);
    expect(snaps.$1.clipColorGradesByClipId, {
      'leaf-v1': _leafGrade,
      nest: _outerGrade,
      'root-adj': {'lift': 0.2},
    });
    final committed = _clone(_maps(snaps.$1));

    p.session.beginPanelSession(label: 'inner grade');
    p.set(
      'leaf-v1',
      {..._wheelsGrade, 'mask': 'rectangle', 'pecFreeze': true},
      replace: true,
      panel: true,
    );
    p.set(
      'root-adj',
      {'adjustment': true, 'lift': 0.4},
      replace: true,
      panel: true,
    );
    final live = await p.mount(tester);
    expect(live.clipColorGradesByClipId!['leaf-v1'], _wheelsGrade);
    expect(live.clipMotionMasksByClipId!['leaf-v1'], {'mask': 'rectangle'});
    expect(live.clipRetimeByClipId!['leaf-v1'], {'pecFreeze': true});
    final duringExport = p.freeze();
    expect(_maps(duringExport), equals(_maps(live)));

    p.session.cancelPanelSession();
    snaps = await _both(tester, p);
    expect(_maps(snaps.$1), equals(committed));
    expect(_maps(snaps.$2), equals(committed));
  });

  final unsupported =
      <String, ({String map, J config, String code, String? path})>{
        'invalid LUT': (
          map: 'clipColorGradesByClipId',
          config: {
            'inputLutData': {'cubeText': _badCubeLut},
          },
          code: 'CLIP_COLOR_GRADE_LUT_INVALID',
          path: null,
        ),
        'invalid mask': (
          map: 'clipMotionMasksByClipId',
          config: {'mask': 'hexagon'},
          code: 'CLIP_MOTION_MASK_INVALID',
          path: null,
        ),
        'inner adjustment': (
          map: 'clipAdjustmentLayersByClipId',
          config: {'adjustment': true, 'lift': 0.5},
          code: 'UNSUPPORTED_EDIT_TECHNIQUE',
          path: 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
        ),
        'reverse': (
          map: 'clipRetimeByClipId',
          config: {'pecReverse': true},
          code: 'UNSUPPORTED_EDIT_TECHNIQUE',
          path: 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
        ),
        'freeze': (
          map: 'clipRetimeByClipId',
          config: {'pecFreeze': true},
          code: 'UNSUPPORTED_EDIT_TECHNIQUE',
          path: 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
        ),
      };

  for (final layout in ['single', 'bottom', 'upper']) {
    for (final entry in unsupported.entries) {
      final name = entry.key;
      testWidgets('T3: $layout rejects unsupported $name before sampling', (
        tester,
      ) async {
        final p = _Product(_flat(layout: layout));
        p.set('leaf-v1', {...entry.value.config});
        p.compound();
        final snaps = await _both(tester, p);
        for (final s in [snaps.$1, snaps.$2]) {
          expect(
            (_maps(s)[entry.value.map] as Map)['leaf-v1'],
            equals(entry.value.config),
          );
        }
        await _rejectBoth(
          p,
          snaps,
          code: entry.value.code,
          path: entry.value.path,
        );
      });
    }
  }

  // PEC 2-c3-b3: leaf shape mask and motion mask on the depth-2 transparent
  // single-leaf compound render in preview and both exports, byte-identical.
  final c3b3Supported = <String, J>{
    'mask': {'mask': 'circle'},
    'motion': _motion(),
  };
  for (final layout in ['single', 'bottom', 'upper']) {
    for (final entry in c3b3Supported.entries) {
      testWidgets(
        'T3: $layout renders supported ${entry.key} in preview and both exports',
        (tester) async {
          final p = _Product(_flat(layout: layout));
          p.set('leaf-v1', {...entry.value});
          p.compound();
          final snaps = await _both(tester, p);
          for (final s in [snaps.$1, snaps.$2]) {
            expect(
              (s.clipMotionMasksByClipId ?? const {})['leaf-v1'],
              equals(entry.value),
            );
          }
          Future<ProgramFramePixels> compose(
            ProjectDocument doc,
            NormalizedTimelineSnapshot snap,
          ) => S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            rgbaToYuv420: fakeProgramRgbaToYuv420,
            nativeFrameSource: _source(doc, _src).call,
          ).composePixels(
            ProgramCompositorInput(
              snapshot: snap,
              deliveryFrameIndex: 0,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          final preview = await compose(p.c.nleDocument, snaps.$1);
          final frozenDoc = ProjectDocument.fromJson(
            p.c.debugExportFixedProjectJson!,
          );
          final frozenExport = await compose(frozenDoc, snaps.$2);
          _samePixels(preview, frozenExport);

          final encoded = await tester.runAsync(
            () => encodeS1ProgramFrameSequence(
              compositor: S1ProgramCompositor(
                canvasWidth: 8,
                canvasHeight: 8,
                rgbaToYuv420: fakeProgramRgbaToYuv420,
                nativeFrameSource: _source(frozenDoc, _src).call,
              ),
              snapshot: snaps.$2,
              frameCount: 1,
              outputPath: '${p.tmp.path}/c3b3-${entry.key}-$layout.mp4',
              fpsNum: 10,
              fpsDen: 1,
              captureFrames: const [0],
            ),
          );
          expect(encoded, isNotNull);
          final caps = encoded!['preEncoderRgbaDiagnostic'] as List;
          expect(
            ((caps.single as Map)['rgba'] as List).cast<int>(),
            orderedEquals(preview.rgba),
          );

        },
      );
    }
  }

  for (final effect in ['pecReverse', 'pecFreeze', 'preservePitch']) {
    testWidgets(
      'T3: pure-audio compound $effect rejects preview and both exports',
      (tester) async {
        final p = _Product(_flat(layout: 'audio-only', audio: true));
        if (effect == 'preservePitch') {
          p.edit((d) {
            final leaf = _item(d, 'leaf-a1');
            leaf['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
            leaf['sourceRange'] = _range(Q.of(0), Q.of(8));
          });
        }
        p.set('leaf-a1', {effect: true});
        final nest = p.compound(ids: ['leaf-a1']);
        expect(p.roots, {nest});
        expect(_seq(p.json, 'seq-child')['tracks'][0]['kind'], 'audio');

        p.c
          ..programAudioEvaluator = p.audio
          ..programAudioScratchDirectory = ('${p.tmp.path}/audio')
          ..includeEmbeddedAudioInProgramAudio = false;

        final preview = await p.mount(tester, playing: true);
        final expected = {
          'leaf-a1': {effect: true},
        };
        expect(preview.clipRetimeByClipId, equals(expected));
        expect(p.audio.otherError, isNull);
        expect(
          p.audio.documents,
          isNotEmpty,
          reason: 'preview must prepare program audio',
        );
        expect(p.audio.documents.last['_clipRetimeByClipId'], equals(expected));
        expect(p.audio.errors, isNotEmpty);

        p.session.isPlaying = false;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        await tester.runAsync(() async {
          final pinned = p.c.enqueue(exchange.ExportPreset.audioOnly);
          final job = p.c.queue.job(pinned)!;
          expect(
            job.pinnedParameters[exportCloneTaskFixedTimelinePinKey],
            isNotNull,
          );
          await p.c.runQueuedJob(pinned);
        });
        expect(
          p.audio.documents,
          hasLength(2),
          reason:
              "pinned export audio preparation; ${p.c.queue.jobs.map((j) => j.errorMessage).join(' | ')}",
        );

        await tester.runAsync(() async {
          final original = p.c.queue.jobs.last;
          final pins = Map<String, String>.from(original.pinnedParameters)
            ..remove(exportCloneTaskFixedTimelinePinKey);
          final unpinned = p.c.queue.enqueue(
            id: 'unpinned-audio',
            timelineId: original.timelineId,
            outputName: original.outputName,
            preset: original.preset,
            revision: original.revision,
            pinnedParameters: pins,
            outputSelection: original.outputSelection,
          );
          expect(
            p.c.queue
                .job(unpinned)!
                .pinnedParameters
                .containsKey(exportCloneTaskFixedTimelinePinKey),
            isFalse,
          );
          await p.c.runQueuedJob(unpinned);
        });
        expect(p.audio.otherError, isNull);
        expect(
          p.audio.documents,
          hasLength(3),
          reason:
              "unpinned export audio preparation; ${p.c.queue.jobs.map((j) => j.errorMessage).join(' | ')}",
        );
        for (final document in p.audio.documents) {
          expect(document['_clipRetimeByClipId'], equals(expected));
        }
        expect(p.audio.errors, hasLength(3));
        for (final error in p.audio.errors) {
          expect(error.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
          expect(error.path, 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED');
        }
      },
    );
  }

  testWidgets(
    'T4: video, audio, shared diamonds, unreachable and stale clips',
    (tester) async {
      final p = _Product(_flat(audio: true));
      for (final id in ['leaf-v1', 'leaf-a1', 'orphan-leaf', 'deleted-clip']) {
        p.set(id, {..._leafGrade, 'pecReverse': true});
      }
      p.compound(ids: ['leaf-v1', 'leaf-a1']);
      final videoNest = p.nestFor('seq-child', trackId: _v1Id);
      final audioNest = p.nestFor('seq-child', trackId: 'audio-track');
      final d = p.json;
      final root = _seq(d, 'sequence-main');
      (root['tracks'] as List).add(
        _videoTrackJson(_v2Id, 4, 'sequence-main', [
          _clipJson(
            'branch-nest',
            _v2Id,
            dur: Q.of(4),
            sourceKind: 'sequence',
            sourceId: 'seq-branch',
          ),
        ]),
      );
      (d['sequences'] as List).addAll([
        _sequenceJson(
          id: 'seq-branch',
          background: const [0, 0, 0, 0],
          duration: Q.of(4),
          fpsNum: 10,
          fpsDen: 1,
          tracks: [
            _videoTrackJson('branch-track', 0, 'seq-branch', [
              _clipJson(
                'branch-shared',
                'branch-track',
                dur: Q.of(4),
                sourceKind: 'sequence',
                sourceId: 'seq-child',
              ),
            ]),
          ],
        ),
        _sequenceJson(
          id: 'seq-orphan',
          background: const [0, 0, 0, 0],
          duration: Q.of(4),
          fpsNum: 10,
          fpsDen: 1,
          tracks: [
            _videoTrackJson('orphan-track', 0, 'seq-orphan', [
              {..._clipJson('orphan-leaf', 'orphan-track', dur: Q.of(4))},
            ]),
          ],
        ),
      ]);
      p.c.bindNleDocument(ProjectDocument.fromJson(_clone(d)));
      final expected = <String>{
        videoNest,
        audioNest,
        'branch-nest',
        'branch-shared',
        'leaf-v1',
        'leaf-a1',
      };
      expect(p.collect(), unorderedEquals(expected));

      final linked = p.json;
      _item(linked, 'leaf-v1')['linkGroupId'] = 'cross-link';
      _item(linked, 'orphan-leaf')['linkGroupId'] = 'cross-link';
      (linked['linkGroups'] as List).add({
        'id': 'cross-link',
        'anchorClipId': 'leaf-v1',
        'syncPolicy': 'preserve',
        'members': [
          {'clipId': 'leaf-v1', 'offset': Q.of(0).toJson()},
          {'clipId': 'orphan-leaf', 'offset': Q.of(0).toJson()},
        ],
      });
      p.c.workbenchProgramDocument = () => ProjectDocument.fromJson(_clone(d));
      expect(
        collectReachableDocumentClipIds(linked, p.roots),
        unorderedEquals(expected),
      );
      final snaps = await _both(tester, p);
      for (final s in [snaps.$1, snaps.$2]) {
        expect(
          s.clipColorGradesByClipId!.keys,
          unorderedEquals(['leaf-v1', 'leaf-a1']),
        );
        expect(
          s.clipRetimeByClipId!.keys,
          unorderedEquals(['leaf-v1', 'leaf-a1']),
        );
      }
    },
  );

  testWidgets(
    'T4: recursive compound nest collects inner clips but refuses rendering',
    (tester) async {
      final p = _Product();
      p.set('leaf-v1', _leafGrade);
      final first = p.compound(seq: 'seq-child');
      final second = p.compound(ids: [first], seq: 'seq-middle');
      expect(p.collect(), unorderedEquals([second, first, 'leaf-v1']));
      await _rejectBoth(p, await _both(tester, p));
      final third = p.compound(ids: [second], seq: 'seq-outer');
      expect(p.collect(), unorderedEquals([third, second, first, 'leaf-v1']));
      await _rejectBoth(p, await _both(tester, p));
    },
  );

  testWidgets('T4: removing compound excludes deleted clip configuration', (
    tester,
  ) async {
    final p = _Product();
    p.set('leaf-v1', _leafGrade);
    p.compound();
    p.edit((d) {
      (_seq(d, 'sequence-main')['tracks'] as List).first['items'] = [
        _clipJson('replacement', _v1Id, dur: Q.of(4)),
      ];
    });
    expect(p.collect(), {'replacement'});
    final snaps = await _both(tester, p);
    for (final s in [snaps.$1, snaps.$2]) {
      expect(s.clipColorGradesByClipId ?? {}, isEmpty);
    }
    expect((p.session.professionalData['clips'] as Map), contains('leaf-v1'));
  });

  testWidgets('T4: cycles and depth limits fail explicitly', (tester) async {
    final p = _Product();
    p.set('leaf-v1', _leafGrade);
    p.compound();
    final original = p.json;

    Matcher code(String value) =>
        throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

    final cycle = _clone(original);
    final leaf = _item(cycle, 'leaf-v1');
    leaf['source'] = <String, dynamic>{
      'kind': 'sequence',
      'id': 'sequence-main',
      'streamId': null,
      'version': '1',
    };
    expect(
      () => collectReachableDocumentClipIds(cycle, p.roots),
      code('NEST_CYCLE'),
    );

    for (final rootId in [null, 'unmatched-root']) {
      final fallback = _clone(cycle);
      if (rootId == null) {
        fallback.remove('rootSequenceId');
      } else {
        fallback['rootSequenceId'] = rootId;
      }
      expect(
        () => collectReachableDocumentClipIds(fallback, p.roots),
        code('NEST_CYCLE'),
      );
    }

    J chain(int depth) {
      final d = _clone(_flat().toJson());
      final root = _seq(d, 'sequence-main');
      root['tracks'] = [
        _videoTrackJson(_v1Id, 0, 'sequence-main', [
          _clipJson(
            'chain-1',
            _v1Id,
            dur: Q.of(4),
            sourceKind: 'sequence',
            sourceId: 'depth-2',
          ),
        ]),
      ];
      for (var i = 2; i <= depth; i++) {
        final id = 'depth-$i';
        final track = 'depth-track-$i';
        final next = i + 1;
        (d['sequences'] as List).add(
          _sequenceJson(
            id: id,
            background: const [0, 0, 0, 0],
            duration: Q.of(4),
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson(track, 0, id, [
                _clipJson(
                  'chain-$i',
                  track,
                  dur: Q.of(4),
                  sourceKind: i == depth ? 'asset' : 'sequence',
                  sourceId: i == depth ? null : 'depth-$next',
                ),
              ]),
            ],
          ),
        );
      }
      return _clone(d);
    }

    expect(
      collectReachableDocumentClipIds(chain(8), ['chain-1']),
      contains('chain-8'),
    );
    final deep = chain(9);
    expect(
      () => collectReachableDocumentClipIds(deep, ['chain-1']),
      code('NEST_DEPTH'),
    );

    // Visit the shared sequence through a short path first. Only the longer
    // path makes its descendant exceed the maximum depth.
    final terminal = chain(8);
    (terminal['sequences'] as List).addAll([
      _sequenceJson(
        id: 'shared-terminal',
        background: const [0, 0, 0, 0],
        duration: Q.of(4),
        fpsNum: 10,
        fpsDen: 1,
        tracks: [
          _videoTrackJson('terminal-track', 0, 'shared-terminal', [
            _clipJson(
              'terminal-clip',
              'terminal-track',
              dur: Q.of(4),
              sourceKind: 'sequence',
              sourceId: 'terminal-child',
            ),
          ]),
        ],
      ),
      _sequenceJson(
        id: 'terminal-child',
        background: const [0, 0, 0, 0],
        duration: Q.of(4),
        fpsNum: 10,
        fpsDen: 1,
        tracks: [
          _videoTrackJson('terminal-child-track', 0, 'terminal-child', [
            _clipJson(
              'terminal-child-clip',
              'terminal-child-track',
              dur: Q.of(4),
            ),
          ]),
        ],
      ),
    ]);
    (_seq(terminal, 'sequence-main')['tracks'] as List).insert(
      0,
      _videoTrackJson(_v2Id, 1, 'sequence-main', [
        _clipJson(
          'short-to-terminal',
          _v2Id,
          dur: Q.of(4),
          sourceKind: 'sequence',
          sourceId: 'shared-terminal',
        ),
      ]),
    );
    _seq(terminal, 'depth-7')['tracks'] = [
      _videoTrackJson('depth-track-7', 0, 'depth-7', [
        _clipJson(
          'chain-7',
          'depth-track-7',
          dur: Q.of(4),
          sourceKind: 'sequence',
          sourceId: 'shared-terminal',
        ),
      ]),
    ];
    expect(
      () => collectReachableDocumentClipIds(_clone(terminal), ['chain-1']),
      code('NEST_DEPTH'),
    );

    // Product exports must reject invalid documents rather than silently
    // returning a root-only snapshot.
    for (final bad in [cycle, deep]) {
      p.storeRaw(bad);
      p.c.workbenchProgramDocument = null;
      await expectLater(
        Future<Object?>.sync(p.c.exportCloneTimelineFromSession),
        throwsA(isA<StudioException>()),
      );
      expect(
        p.c.bindExportCloneForExportStart,
        throwsA(isA<StudioException>()),
      );
    }
  });

  testWidgets('T5: default opaque inner background renders graded leaf composite', (
    tester,
  ) async {
    final p = _Product();
    p.set('leaf-v1', _leafGrade);
    p.compound(transparent: false);
    expect(_seq(p.json, 'seq-child')['backgroundRGBA'], [0, 0, 0, 1]);
    final snaps = await _both(tester, p);
    expect(snaps.$1.clipColorGradesByClipId, {'leaf-v1': _leafGrade});
    final preview = await _render(_source(p.c.nleDocument, _src), snaps.$1);
    final exported = await _render(
      _source(
        ProjectDocument.fromJson(p.c.debugExportFixedProjectJson!),
        _src,
      ),
      snaps.$2,
    );
    // Opaque leaf graded, composited over the opaque black inner background.
    expect(preview.rgba, orderedEquals(_grade(_src, _leafGrade)));
    expect(exported.rgba, orderedEquals(_grade(_src, _leafGrade)));
    _samePixels(preview, exported);
  });

  testWidgets('T5: transparent compound applies semitransparency once', (
    tester,
  ) async {
    final p = _Product();
    p.set('leaf-v1', _leafGrade);
    final nest = p.compound();
    p.set(nest, _outerGrade);
    final graded = _grade(_grade(_src, _leafGrade), _outerGrade);
    for (final opacity in [0.5, 0.0]) {
      p.opacity(nest, opacity);
      final snaps = await _both(tester, p);
      final preview = await _render(_source(p.c.nleDocument, _src), snaps.$1);
      final exported = await _render(
        _source(
          ProjectDocument.fromJson(p.c.debugExportFixedProjectJson!),
          _src,
        ),
        snaps.$2,
      );
      _samePixels(preview, exported);
      final expected = opacity == 0
          ? _solidRgba(8, 8, 0, 0, 0)
          : composeVideoTrackStackLinearLightReference(
              width: 8,
              height: 8,
              layers: [LinearTrackStackLayer(rgba: graded, opacityQ16: 32768)],
            );
      expect(preview.rgba, orderedEquals(expected));
      if (opacity == 0.5) {
        final twice = composeVideoTrackStackLinearLightReference(
          width: 8,
          height: 8,
          layers: [LinearTrackStackLayer(rgba: graded, opacityQ16: 16384)],
        );
        expect(preview.rgba, isNot(orderedEquals(twice)));
      }
    }
  });

  test('T6: null documents, root fallback, and malformed traversal fields', () {
    expect(collectReachableDocumentClipIds(null, ['b', 'a', 'b']).toList(), [
      'b',
      'a',
    ]);
    final p = _Product();
    final nest = p.compound();
    for (final value in [null, '', 'unknown', 42]) {
      final d = p.json;
      if (value == null) {
        d.remove('rootSequenceId');
      } else {
        d['rootSequenceId'] = value;
      }
      final before = jsonEncode(d);
      expect(collectReachableDocumentClipIds(d, p.roots).toList(), [
        nest,
        'leaf-v1',
      ]);
      expect(jsonEncode(d), before);
    }
    expect(
      collectReachableDocumentClipIds(
        {
          'sequences': [null],
        },
        ['root'],
      ),
      {'root'},
    );
    expect(
      collectReachableDocumentClipIds({'sequences': 'invalid'}, ['root']),
      {'root'},
    );
    final malformed = p.json;
    (_seq(malformed, 'sequence-main')['tracks'] as List).addAll([
      null,
      {'tracks': null, 'items': 'invalid'},
    ]);
    _seq(malformed, 'seq-child')['tracks'] = 'invalid';
    expect(collectReachableDocumentClipIds(malformed, [nest]), {nest});
  });

  testWidgets('T6: non-nested project snapshots preserve root-only behavior', (
    tester,
  ) async {
    final p = _Product(_flat(layout: 'bottom'));
    p.set('leaf-v1', {..._leafGrade, 'mask': 'circle', 'pecReverse': true});
    p.set('plain-1', {'adjustment': true, 'lift': 0.2});
    p.set('stale', {
      ..._outerGrade,
      'mask': 'rectangle',
      'adjustment': true,
      'pecFreeze': true,
    });
    final snaps = await _both(tester, p);
    final clips = p.session.professionalData['clips'];
    final expected = {
      'clipColorGradesByClipId':
          extractClipColorGradesByClipId(clips, clipIds: p.roots) ?? {},
      'clipMotionMasksByClipId':
          extractClipMotionMasksByClipId(clips, clipIds: p.roots) ?? {},
      'clipAdjustmentLayersByClipId':
          extractClipAdjustmentLayersByClipId(clips, clipIds: p.roots) ?? {},
      'clipRetimeByClipId':
          extractClipRetimeByClipId(clips, clipIds: p.roots) ?? {},
    };
    expect(_maps(snaps.$1), equals(expected));
    expect(_maps(snaps.$2), equals(expected));
    expect(p.collect().toList(), p.roots.toList());
    final exported = p.c.exportCloneTimelineFromSession();
    expect(
      (exported['clips'] as List).map((c) => (c as Map)['id']),
      orderedEquals(p.roots),
    );
    expect(
      (exported['mediaVersionsByClipId'] as Map).keys,
      everyElement(isIn(p.roots)),
    );
    expect(
      (exported['clipGainsByClipId'] as Map).keys,
      unorderedEquals(p.roots),
    );
  });

  testWidgets(
    'T6: workbench document takes precedence and frozen export is isolated',
    (tester) async {
      final p = _Product();
      final flat = p.c.nleDocument;
      p.set('leaf-v1', _leafGrade);
      final nest = p.compound();
      final nested = p.c.nleDocument;

      p.c.workbenchProgramDocument = () => flat;
      p.c.liveProgramDocument = () => nested;
      expect(
        p.c.exportCloneTimelineFromSession()['clipColorGradesByClipId'],
        isEmpty,
      );
      expect(p.freeze().clipColorGradesByClipId ?? {}, isEmpty);
      expect(p.c.debugExportFixedProjectJson!['sequences'], hasLength(1));

      p.c.bindNleDocument(flat);
      var calls = 0;
      p.c.workbenchProgramDocument = () {
        calls++;
        return nested;
      };
      p.c.liveProgramDocument = () => flat;
      final frozen = p.freeze();
      expect(calls, 1);
      expect(
        frozen.clipColorGradesByClipId,
        containsPair('leaf-v1', _leafGrade),
      );
      final before = jsonEncode(
        p.c.exportTimelineClone!.taskFixedContent!.timeline,
      );
      final beforeDoc = jsonEncode(p.c.debugExportFixedProjectJson);

      p.c.workbenchProgramDocument = () => p.c.nleDocument;
      p.c.bindNleDocument(nested);
      p.set('leaf-v1', _wheelsGrade, replace: true);
      p.set(nest, _outerGrade);
      p.c.bindNleDocument(flat);
      expect(
        jsonEncode(p.c.exportTimelineClone!.taskFixedContent!.timeline),
        before,
      );
      expect(jsonEncode(p.c.debugExportFixedProjectJson), beforeDoc);
      expect(_maps(p.c.debugExportComposeSnapshot()), equals(_maps(frozen)));
      expect(p.c.exportCloneTimelineFromSession()['clipColorGradesByClipId'], {
        'leaf-v1': _wheelsGrade,
      });

      // Without an explicit workbench getter, the stored document is used.
      p.c.bindNleDocument(nested);
      p.c.workbenchProgramDocument = null;
      expect(p.freeze().clipColorGradesByClipId, {
        'leaf-v1': _wheelsGrade,
        nest: _outerGrade,
      });
    },
  );

  testWidgets('T6: undo and decompose retain original clip configuration', (
    tester,
  ) async {
    final p = _Product();
    p.set('leaf-v1', _leafGrade);
    p.compound(transparent: false);
    final initial = await _both(tester, p);
    expect(initial.$1.clipColorGradesByClipId, {'leaf-v1': _leafGrade});
    p.session.undo();
    expect(p.roots, {'leaf-v1'});
    final undone = await _both(tester, p);
    expect(undone.$1.clipColorGradesByClipId, {'leaf-v1': _leafGrade});

    final nest = p.compound(seq: 'seq-second', transparent: false);
    p.c.applyNle(nle.DecomposeCompoundClipOp(clipId: nest));
    expect(p.roots, {'leaf-v1'}, reason: p.session.editMessage);
    final snaps = await _both(tester, p);
    expect(snaps.$1.clipColorGradesByClipId, {'leaf-v1': _leafGrade});
    expect(snaps.$2.clipColorGradesByClipId, {'leaf-v1': _leafGrade});
  });
}
