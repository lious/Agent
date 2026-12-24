import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/program_audio_contributions.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import '../support/fake_program_yuv420.dart';

/// Row 244: product monitor + export prepareProgramAudio must honor session /
/// pinned clip mute and track solo (program audio only).
const _originalUri = 'file:///media/original/clip.mp4';
const _sourceHash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _sourceHash2 =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

final class _RecordingEvaluator implements ProductShellProgramAudioEvaluator {
  final List<Map<String, dynamic>> prepared = <Map<String, dynamic>>[];
  final List<List<String>> contributionIds = <List<String>>[];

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
    final sequences = projectDocument['sequences'];
    final ids = <String>[];
    if (sequences is List && sequences.isNotEmpty && sequences.first is Map) {
      final contribs = collectProgramAudioContributions(
        sequence: Map<String, dynamic>.from(sequences.first as Map),
        includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
      );
      ids.addAll(contribs.map((c) => c.clipId));
    }
    contributionIds.add(ids);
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
          effectEvaluationId: 'mute-solo-${input.deliveryFrameIndex}',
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

DesktopWorkbenchSession _sessionWithAudioClips() {
  final session = DesktopWorkbenchSession();
  // Drop prefab clips without media so contributions are only our inserts.
  for (final id in [...session.clips.map((c) => c.id)]) {
    session.selectClip(id);
  }
  // select all then deleteSelected if available; else rebuild by clearing via
  // professional commit is heavy — insert on A1/A2 with assets is enough if
  // prefab clips lack source. Prefab clips have no assetId → no source → skip.
  session.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'clip-1',
        sourceHash: _sourceHash,
        uri: _originalUri,
        durationUs: 1000000,
      ),
      name: 'clip1',
      type: MediaBinType.audio,
    ),
  );
  session.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'clip-2',
        sourceHash: _sourceHash2,
        uri: 'file:///media/original/clip2.mp4',
        durationUs: 1000000,
      ),
      name: 'clip2',
      type: MediaBinType.audio,
    ),
  );
  session.addTrack('A'); // A2
  session.insertClip(
    label: 'clip1',
    assetId: 'clip-1',
    trackId: 'A1',
    durationUs: 1000000,
  );
  session.insertClip(
    label: 'clip2',
    assetId: 'clip-2',
    trackId: 'A2',
    durationUs: 1000000,
  );
  return session;
}

bool _itemMuted(Map<String, dynamic> project, String clipId) {
  final sequences = project['sequences'];
  if (sequences is! List) return false;
  for (final seq in sequences) {
    if (seq is! Map) continue;
    final tracks = seq['tracks'];
    if (tracks is! List) continue;
    for (final track in tracks) {
      if (track is! Map) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is Map && item['id'] == clipId) {
          return item['muted'] == true;
        }
      }
    }
  }
  return false;
}

bool _itemEnabled(Map<String, dynamic> project, String clipId) {
  final sequences = project['sequences'];
  if (sequences is! List) return false;
  for (final seq in sequences) {
    if (seq is! Map) continue;
    final tracks = seq['tracks'];
    if (tracks is! List) continue;
    for (final track in tracks) {
      if (track is! Map) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is Map && item['id'] == clipId) {
          return item['enabled'] != false;
        }
      }
    }
  }
  return false;
}

void main() {
  testWidgets(
    'monitor program audio prepare skips live session muted clip',
    (tester) async {
      final session = _sessionWithAudioClips();
      addTearDown(session.dispose);
      final clip1 = _clipIdWithAsset(session, 'clip-1');
      final clip2 = _clipIdWithAsset(session, 'clip-2');
      session.selectClip(clip1);
      session.toggleMuteSelected();
      expect(session.clips.firstWhere((c) => c.id == clip1).muted, isTrue);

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
            reason: 'clip mute monitor test',
          ),
          programCompositor: _compositor(),
          programAudioEvaluator: fake,
          programAudioScratchDirectory: '/tmp/studio-program-audio-mute-test',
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
      expect(_itemMuted(fake.prepared.last, clip1), isTrue);
      expect(_itemEnabled(fake.prepared.last, clip1), isTrue);
      expect(fake.contributionIds.last, isNot(contains(clip1)));
      expect(fake.contributionIds.last, contains(clip2));
    },
  );

  testWidgets(
    'monitor program audio prepare skips non-solo tracks under live solo',
    (tester) async {
      final session = _sessionWithAudioClips();
      addTearDown(session.dispose);
      final clip1 = _clipIdWithAsset(session, 'clip-1');
      final clip2 = _clipIdWithAsset(session, 'clip-2');
      session.setTrack('A2', solo: true);
      expect(session.trackAudible('A1'), isFalse);
      expect(session.trackAudible('A2'), isTrue);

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
            reason: 'track solo monitor test',
          ),
          programCompositor: _compositor(),
          programAudioEvaluator: fake,
          programAudioScratchDirectory: '/tmp/studio-program-audio-solo-test',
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
      expect(fake.contributionIds.last, isNot(contains(clip1)));
      expect(fake.contributionIds.last, contains(clip2));
    },
  );

  test(
    'export program audio prepare uses pinned mute/solo, not later live change',
    () async {
      final root =
          Directory.systemTemp.createTempSync('s3-clip-mute-solo-export-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final session = _sessionWithAudioClips();
      addTearDown(session.dispose);
      final clip1 = _clipIdWithAsset(session, 'clip-1');
      final clip2 = _clipIdWithAsset(session, 'clip-2');
      session.selectClip(clip1);
      session.toggleMuteSelected();
      session.setTrack('A2', solo: true);

      final pinnedPayload =
          session.professional.exportCloneTimelineFromSession();
      final mutedPinned = mutedClipIdsFromExportCloneTimeline(pinnedPayload);
      expect(mutedPinned, contains(clip1));
      expect(mutedPinned, isNot(contains(clip2)));

      final fake = _RecordingEvaluator();
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.programAudioEvaluator = fake;
      session.professional.programAudioScratchDirectory = root.path;
      session.professional.programCompositor = _compositor();

      final id = session.professional.enqueue(ExportPreset.h264);
      // After enqueue, unmute clip1 and clear solo — export must keep pin.
      session.selectClip(clip1);
      session.toggleMuteSelected();
      expect(session.clips.firstWhere((c) => c.id == clip1).muted, isFalse);
      session.setTrack('A2', solo: false);
      expect(session.trackAudible('A1'), isTrue);

      await session.professional.runQueuedJob(id);

      expect(fake.prepared, isNotEmpty);
      expect(
        _itemMuted(fake.prepared.last, clip1),
        isTrue,
        reason: 'export prepare must keep pinned clip mute',
      );
      expect(_itemEnabled(fake.prepared.last, clip1), isTrue);
      expect(
        fake.contributionIds.last,
        isNot(contains(clip1)),
        reason: 'muted clip must not contribute on pinned export prepare',
      );
      expect(
        fake.contributionIds.last,
        contains(clip2),
        reason: 'solo pin must keep A2 audible and exclude A1',
      );
      expect(
        fake.contributionIds.last,
        isNot(contains(clip1)),
      );
    },
  );
}
