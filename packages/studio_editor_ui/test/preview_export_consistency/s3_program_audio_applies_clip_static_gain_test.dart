import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/audio_mix_recipe.dart';
import 'package:studio_document/clip_gain.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import '../support/fake_program_yuv420.dart';

/// Product monitor + export prepareProgramAudio must apply session / pinned
/// clip static gain through officialClipGain (design 3.9).
const _originalUri = 'file:///media/original/clip.mp4';
const _sourceHash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

final class _RecordingEvaluator implements ProductShellProgramAudioEvaluator {
  final List<Map<String, dynamic>> prepared = <Map<String, dynamic>>[];

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    prepared.add(_cloneProject(projectDocument));
    return ProductShellProgramAudioEvaluation(
      path: '$directory/mix.f32',
      sampleCount: 48000,
      appliedLimiter: limiterChoice.enabled,
      peak: 0.25,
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

Map<String, dynamic> _cloneProject(Map<String, dynamic> project) {
  List cloneList(List list) => [
        for (final e in list)
          if (e is Map)
            Map<String, dynamic>.from({
              for (final entry in e.entries)
                entry.key: entry.value is List
                    ? cloneList(entry.value as List)
                    : entry.value is Map
                        ? Map<String, dynamic>.from(entry.value as Map)
                        : entry.value,
            })
          else
            e,
      ];
  return {
    for (final e in project.entries)
      e.key: e.value is List
          ? cloneList(e.value as List)
          : e.value is Map
              ? Map<String, dynamic>.from(e.value as Map)
              : e.value,
  };
}

double? _officialStaticDb(Map<String, dynamic> project, String clipId) {
  final sequences = project['sequences'];
  if (sequences is! List) return null;
  for (final seq in sequences) {
    if (seq is! Map) continue;
    final tracks = seq['tracks'];
    if (tracks is! List) continue;
    for (final track in tracks) {
      if (track is! Map) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is! Map || item['id'] != clipId || item['source'] == null) {
          continue;
        }
        return officialClipGain(project, item).staticDb;
      }
    }
  }
  return null;
}

final class _LocalEncodeOk implements RenderJobExecutor {
  @override
  String get capabilityNote => 'test local encode ok';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    throw StateError('S1 path must not fall through to trim/concat executor');
  }

  @override
  Future<void> cancel(String jobId) async {}
}

S1ProgramCompositor _compositor() => S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) => ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: input.deliveryFrameIndex,
          effectEvaluationId: 'gain-${input.deliveryFrameIndex}',
        ),
        width: 16,
        height: 8,
        rgba: Uint8List(16 * 8 * 4),
      ),
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );


String _clipIdWithAsset(DesktopWorkbenchSession session, String assetId) =>
    session.clips.firstWhere((c) => c.assetId == assetId).id;

DesktopWorkbenchSession _sessionWithClip() {
  final session = DesktopWorkbenchSession();
  session.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'clip-1',
        sourceHash: _sourceHash,
        uri: _originalUri,
        durationUs: 1000000,
      ),
      name: 'clip',
      type: MediaBinType.video,
    ),
  );
  session.insertClip(
    label: 'clip',
    assetId: 'clip-1',
    trackId: 'V1',
    durationUs: 1000000,
  );
  return session;
}

void main() {
  testWidgets(
    'monitor program audio prepare applies live session clip static gain',
    (tester) async {
      final session = _sessionWithClip();
      addTearDown(session.dispose);
      final clipId = _clipIdWithAsset(session, 'clip-1');
      session.setClipGain(clipId, -6);

      final fake = _RecordingEvaluator();
      tester.view.physicalSize = const Size(1600, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        StudioDesktopShellApp(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
          interactionOverride: DesktopInteractionPlatform.linux,
          session: session,
          initialWidth: 1600,
          initialRoute: StudioDesktopRoute.workbench,
          renderExecutor: const UnavailableRenderExecutor(
            reason: 'clip static gain monitor test',
          ),
          programCompositor: _compositor(),
          programAudioEvaluator: fake,
          programAudioScratchDirectory: '/tmp/studio-program-audio-gain-test',
        ),
      );
      await tester.pumpAndSettle();

      session.isPlaying = true;
      session.notifyListeners();
      await tester.pumpAndSettle();
      for (var i = 0; i < 40 && fake.prepared.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(fake.prepared, isNotEmpty);
      expect(_officialStaticDb(fake.prepared.last, clipId), -6);
      // Shared prepare segment fields must carry the same staticDb.
      final sequences = fake.prepared.last['sequences'] as List;
      final tracks = (sequences.first as Map)['tracks'] as List;
      Map? clip;
      for (final t in tracks) {
        for (final item in (t as Map)['items'] as List) {
          if (item is Map && item['id'] == clipId) clip = item;
        }
      }
      expect(clip, isNotNull);
      expect(
        officialClipGainForAudioSegment(fake.prepared.last, clip!),
        containsPair('gainDb', -6),
      );
    },
  );

  test(
    'export program audio prepare uses pinned clone gain, not later live gain',
    () async {
      final root = Directory.systemTemp.createTempSync('s3-clip-gain-export-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final session = _sessionWithClip();
      addTearDown(session.dispose);
      final clipId = _clipIdWithAsset(session, 'clip-1');
      session.setClipGain(clipId, -6);

      final fake = _RecordingEvaluator();
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.programAudioEvaluator = fake;
      session.professional.programAudioScratchDirectory = root.path;
      session.professional.programCompositor = _compositor();

      final id = session.professional.enqueue(ExportPreset.h264);
      // After enqueue, change live session gain — export must keep pinned -6.
      session.setClipGain(clipId, 6);
      expect(session.clips.firstWhere((c) => c.assetId == 'clip-1').gainDb, 6);

      await session.professional.runQueuedJob(id);

      expect(fake.prepared, isNotEmpty);
      expect(
        _officialStaticDb(fake.prepared.last, clipId),
        -6,
        reason: 'export prepare must use pinned clone staticDb, not live 6 dB',
      );
    },
  );

  test(
    'monitor live gain changes after play restart; export pin stays fixed',
    () async {
      final root = Directory.systemTemp.createTempSync('s3-clip-gain-live-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final session = _sessionWithClip();
      addTearDown(session.dispose);
      final clipId = _clipIdWithAsset(session, 'clip-1');
      session.setClipGain(clipId, 0);

      final project = Map<String, dynamic>.from(
        session.professional.nleDocument.toJson(),
      );
      patchProductShellClipStaticGains(
        project,
        staticDbByClipId: {for (final c in session.clips) c.id: c.gainDb},
      );
      expect(_officialStaticDb(project, clipId), 0);

      session.setClipGain(clipId, -6);
      final live = Map<String, dynamic>.from(
        session.professional.nleDocument.toJson(),
      );
      patchProductShellClipStaticGains(
        live,
        staticDbByClipId: {for (final c in session.clips) c.id: c.gainDb},
      );
      expect(_officialStaticDb(live, clipId), -6);

      // Pinned map from export clone payload stays at enqueue gain.
      final pinnedPayload = session.professional.exportCloneTimelineFromSession();
      session.setClipGain(clipId, 3);
      final pinnedGains = staticDbByClipIdFromExportCloneTimeline(pinnedPayload);
      final exportCopy = Map<String, dynamic>.from(
        session.professional.nleDocument.toJson(),
      );
      patchProductShellClipStaticGains(
        exportCopy,
        staticDbByClipId: pinnedGains,
      );
      expect(_officialStaticDb(exportCopy, clipId), -6);
      expect(session.clips.firstWhere((c) => c.assetId == 'clip-1').gainDb, 3);
    },
  );
}
