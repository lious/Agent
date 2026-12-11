import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

import '../professional/project_fixture.dart';

/// Task13: product OfflineRenderOutlet path, export-clone isolation, and
/// session mute/solo freeze (design 3.9 / 3.11#7). Does not claim preview=export.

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

final class _RecordingEvaluator implements doc.ProductShellProgramAudioEvaluator {
  final List<List<String>> contributionIds = <List<String>>[];
  final List<Map<String, bool>> trackSoloById = <Map<String, bool>>[];
  final List<Map<String, bool>> trackMutedById = <Map<String, bool>>[];

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<doc.ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required doc.ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    final sequences = projectDocument['sequences'];
    final solos = <String, bool>{};
    final mutes = <String, bool>{};
    final ids = <String>[];
    if (sequences is List && sequences.isNotEmpty && sequences.first is Map) {
      final seq = Map<String, dynamic>.from(sequences.first as Map);
      for (final raw in (seq['tracks'] as List? ?? const [])) {
        if (raw is! Map) continue;
        final id = raw['id'] as String?;
        if (id != null) {
          solos[id] = raw['solo'] == true;
          mutes[id] = raw['muted'] == true;
        }
      }
      final contribs = doc.collectProgramAudioContributions(
        sequence: seq,
        includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
      );
      ids.addAll(contribs.map((c) => c.clipId));
    }
    contributionIds.add(ids);
    trackSoloById.add(solos);
    trackMutedById.add(mutes);
    return doc.ProductShellProgramAudioEvaluation(
      path: '$directory/mix.f32',
      sampleCount: 48000,
      appliedLimiter: limiterChoice.enabled,
      peak: 0.25,
    );
  }

  @override
  void playProgramAudio({
    required doc.ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {}

  @override
  void seekProgramAudio({required int sample}) {}

  @override
  void pauseProgramAudio() {}

  @override
  void stopProgramAudio() {}
}

doc.ProjectDocument _fixtureDoc(String projectId) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  raw['projectId'] = projectId;
  return doc.ProjectDocument.fromJson(raw);
}

doc.S1ProgramCompositor _compositor({
  required void Function(int delivery) onCompose,
  required Uint8List rgbaPattern,
}) {
  return doc.S1ProgramCompositor(
    canvasWidth: 16,
    canvasHeight: 8,
    nativeFrameSource: (input) {
      onCompose(input.deliveryFrameIndex);
      return doc.ProgramFramePixels(
        frame: doc.ProgramFrame(
          deliveryFrameIndex: input.deliveryFrameIndex,
          effectEvaluationId: 'task13-${input.deliveryFrameIndex}',
        ),
        width: 16,
        height: 8,
        rgba: Uint8List.fromList(rgbaPattern),
      );
    },
  );
}

Uint8List _solid(int r, int g, int b) {
  final rgba = Uint8List(16 * 8 * 4);
  for (var i = 0; i < 16 * 8; i++) {
    final o = i * 4;
    rgba[o] = r;
    rgba[o + 1] = g;
    rgba[o + 2] = b;
    rgba[o + 3] = 255;
  }
  return rgba;
}

void main() {
  test(
    'product export encodes OfflineRenderOutlet frames from the same compositor',
    () async {
      final root = Directory.systemTemp.createTempSync('task13-product-path-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = _LocalEncodeOk();
      session.insertClip(
        label: 'stub',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 100000,
      );

      final pattern = _solid(10, 200, 30);
      final composed = <int>[];
      final compositor = _compositor(
        onCompose: composed.add,
        rgbaPattern: pattern,
      );
      session.professional.programCompositor = compositor;

      // Monitor-side composePixels (RealtimePlaybackOutlet / ProgramCompositorMonitor).
      final monitorFrame = await compositor.composePixels(
        doc.ProgramCompositorInput(
          deliveryFrameIndex: 0,
          limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
          snapshot: doc.NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
          ),
        ),
      );

      final id = session.professional.enqueue(ExportPreset.h264);
      expect(
        session.professional.programCompositorExportNote,
        contains('OfflineRenderOutlet'),
      );
      await session.professional.runQueuedJob(id);

      expect(composed, isNotEmpty, reason: 'export must call same compositor');
      expect(
        session.professional.programCompositorExportNote,
        contains('已经 OfflineRenderOutlet 编码合成器节目帧序列'),
      );
      final result = session.professional.jobResults[id];
      expect(result, isNotNull);
      expect(result!.encoderNote, contains('OfflineRenderOutlet'));
      expect(File(result.outputPath).existsSync(), isTrue);

      // Same compositor instance produced monitor frame 0 pattern.
      expect(monitorFrame.rgba, pattern);
      // Product must not fall back to trim/concat / finisher bake here.
      expect(
        session.professional.programCompositorExportNote,
        isNot(contains('trim/concat')),
      );
    },
  );

  test(
    'export-clone task-fixed snapshot ignores later live delete/gain/rate/effect',
    () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      final start = _fixtureDoc('clone-start-A');
      session.professional.bindNleDocument(start);
      session.professional.bindExportCloneForExportStart();
      expect(
        session.professional.debugExportFixedProjectJson!['projectId'],
        'clone-start-A',
      );

      // Live edit timeline after export start: new document stands for
      // delete / gain / rate / effect edits on the edit timeline.
      session.professional.bindNleDocument(_fixtureDoc('live-after-B'));
      expect(
        session.professional.nleDocument.toJson()['projectId'],
        'live-after-B',
      );
      expect(
        session.professional.debugExportFixedProjectJson!['projectId'],
        'clone-start-A',
        reason: 'live NLE rewrite must not rewrite task-fixed export clone',
      );
      expect(
        session.professional
            .debugExportComposeSnapshot()
            .fixedProjectJson!['projectId'],
        'clone-start-A',
      );

      // Working-clone separate edit must not rewrite task-fixed content or live.
      final clone = session.professional.exportTimelineClone!;
      final liveIdBefore =
          session.professional.nleDocument.toJson()['projectId'];
      doc.applyExportCloneEdit(
        clone,
        (timeline) {
          final project = Map<String, dynamic>.from(
            timeline['projectDocument'] as Map? ?? const {},
          );
          project['projectId'] = 'clone-working-edit-C';
          timeline['projectDocument'] = project;
          // Stand-ins for clone-side delete/gain/rate/effect edits.
          timeline['clips'] = <Map<String, dynamic>>[];
          timeline['clipGainsByClipId'] = <String, dynamic>{
            'gone': {'staticDb': -12.0},
          };
        },
        summary: 'working clone delete/gain-like edits',
      );
      expect(
        session.professional
            .debugExportComposeSnapshot()
            .fixedProjectJson!['projectId'],
        'clone-start-A',
        reason: 'working-clone edit must not change task-fixed compose snapshot',
      );
      expect(
        session.professional.nleDocument.toJson()['projectId'],
        liveIdBefore,
        reason: 'working-clone edit must not mutate edit-timeline NLE',
      );
    },
  );

  test(
    'export prepare keeps pinned track solo; caption solo freezes like audio solo',
    () async {
      final root = Directory.systemTemp.createTempSync('task13-solo-pin-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      // Two audio clips on A1/A2; both audible until solo.
      session.addTrack('A');
      session.addTrack('A');
      session.insertClip(
        label: 'a1',
        assetId: 'clip-1',
        trackId: 'A1',
        durationUs: 1000000,
      );
      session.insertClip(
        label: 'a2',
        assetId: 'clip-2',
        trackId: 'A2',
        durationUs: 1000000,
      );
      session.addTrack('C');
      // Solo caption track only — design 3.11#7: non-solo audio silent.
      session.setTrack('C1', solo: true);
      expect(session.trackAudible('A1'), isFalse);
      expect(session.trackAudible('A2'), isFalse);
      expect(session.trackAudible('C1'), isTrue);

      final fake = _RecordingEvaluator();
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.programAudioEvaluator = fake;
      session.professional.programAudioScratchDirectory = root.path;
      session.professional.programCompositor = _compositor(
        onCompose: (_) {},
        rgbaPattern: _solid(1, 2, 3),
      );
      // Ensure workbenchProgramDocument rebuilds from session (mute/solo).
      session.professional.workbenchProgramDocument =
          () => session.professional.nleDocument;

      final id = session.professional.enqueue(ExportPreset.h264);

      // After enqueue, clear caption solo — export must keep pin.
      session.setTrack('C1', solo: false);
      expect(session.trackAudible('A1'), isTrue);

      await session.professional.runQueuedJob(id);

      expect(fake.preparedOrEmpty(), isTrue);
      expect(fake.contributionIds, isNotEmpty);
      expect(
        fake.trackSoloById.last['C1'],
        isTrue,
        reason: 'pinned export projectDocument must keep caption solo',
      );
      expect(
        fake.contributionIds.last,
        isEmpty,
        reason: 'caption solo pin must keep non-solo audio out of program audio',
      );
    },
  );
}

extension on _RecordingEvaluator {
  bool preparedOrEmpty() => contributionIds.isNotEmpty || trackSoloById.isNotEmpty;
}
