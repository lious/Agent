import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

import '../professional/project_fixture.dart';

/// Task13 product-path / clone / session notes.
///
/// The OfflineRenderOutlet wiring test below uses a stub nativeFrameSource
/// (solid color). It only proves the product queue calls the injected
/// compositor — **not** that encoded frames match a real-media monitor.
/// Real-media pre-encode compares live in
/// `packages/studio_sdk/test/preview_export_consistency/task13_product_outlet_real_media_test.dart`
/// (encodeS1 + captureFrames test-only; product runQueuedJob has no
/// preEncoderSamples). Does not claim preview=export.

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

doc.ProjectDocument _fixtureDoc(String projectId, {int fpsN = 30}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  raw['projectId'] = projectId;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['frameRate'] = {'n': fpsN, 'd': 1};
  return doc.ProjectDocument.fromJson(raw);
}

Map<String, dynamic> _deepClone(Map<String, dynamic> m) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(m)) as Map);

void main() {
  test(
    'product queue calls injected compositor (stub source — wiring only)',
    () async {
      final root = Directory.systemTemp.createTempSync('task13-wiring-');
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

      final pattern = Uint8List(16 * 8 * 4);
      for (var i = 0; i < 16 * 8; i++) {
        final o = i * 4;
        pattern[o] = 10;
        pattern[o + 1] = 200;
        pattern[o + 2] = 30;
        pattern[o + 3] = 255;
      }
      var composeCount = 0;
      session.professional.programCompositor = doc.S1ProgramCompositor(
        canvasWidth: 16,
        canvasHeight: 8,
        nativeFrameSource: (input) {
          composeCount += 1;
          return doc.ProgramFramePixels(
            frame: doc.ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'stub-${input.deliveryFrameIndex}',
            ),
            width: 16,
            height: 8,
            rgba: Uint8List.fromList(pattern),
          );
        },
      );

      final id = session.professional.enqueue(ExportPreset.h264);
      expect(
        session.professional.programCompositorExportNote,
        contains('OfflineRenderOutlet'),
      );
      await session.professional.runQueuedJob(id);

      expect(
        composeCount,
        greaterThan(0),
        reason: 'wiring: product export must invoke injected compositor',
      );
      expect(
        session.professional.programCompositorExportNote,
        contains('已经 OfflineRenderOutlet 编码合成器节目帧序列'),
      );
      final result = session.professional.jobResults[id];
      expect(result, isNotNull);
      expect(result!.encoderNote, contains('OfflineRenderOutlet'));
      expect(File(result.outputPath).existsSync(), isTrue);
      // Explicitly NOT asserting encoded pixels vs real media / monitor.
    },
  );

  test(
    'export-clone isolation: real delete/gain/rate/effect content on live and working clone',
    () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      final start = _fixtureDoc('clone-start-A');
      session.professional.bindNleDocument(start);
      session.professional.bindExportCloneForExportStart();

      final frozenAtStart = _deepClone(
        session.professional.debugExportFixedProjectJson!,
      );
      expect(frozenAtStart['projectId'], 'clone-start-A');
      final frozenSeq =
          (frozenAtStart['sequences'] as List).first as Map<String, dynamic>;
      final frozenTracks = frozenSeq['tracks'] as List;
      final frozenVideo = frozenTracks.cast<Map>().firstWhere(
            (t) => t['kind'] == 'video',
          );
      final frozenItemCount = (frozenVideo['items'] as List).length;
      expect(frozenItemCount, greaterThan(0));
      final frozenFirstClipId =
          (frozenVideo['items'] as List).first['id'] as String;
      final frozenEffectsLen = (frozenAtStart['effects'] as List).length;

      // --- Live edit timeline: gain + opacity effect + rate on remaining clips ---
      // Keep contiguous timeline layout valid (DURATION_MISMATCH-safe): do not
      // delete mid-pack items with gaps; change gain/effect/rate in place.
      final live = _deepClone(session.professional.nleDocument.toJson());
      live['projectId'] = 'live-after-edits-B';
      final liveSeq =
          Map<String, dynamic>.from((live['sequences'] as List).first as Map);
      final liveTracks = (liveSeq['tracks'] as List)
          .map((t) => Map<String, dynamic>.from(t as Map))
          .toList();
      String? liveClipId;
      for (final t in liveTracks) {
        if (t['kind'] != 'video') continue;
        final items = (t['items'] as List)
            .map((i) => Map<String, dynamic>.from(i as Map))
            .toList();
        for (final item in items) {
          if (item['source'] == null) continue;
          liveClipId ??= item['id'] as String;
          // Rate 1→2 with matching timeline duration (source duration fixed).
          final sr = Map<String, dynamic>.from(item['sourceRange'] as Map);
          final srDur = doc.Q.fromJson(
            Map<String, dynamic>.from(sr['duration'] as Map),
          );
          final rate = doc.Q.of(2);
          final tr = Map<String, dynamic>.from(item['timelineRange'] as Map);
          final trStart = doc.Q.fromJson(
            Map<String, dynamic>.from(tr['start'] as Map),
          );
          final trDur = srDur / rate;
          item['timeMap'] = {'kind': 'linear', 'rate': rate.toJson()};
          item['timelineRange'] = {
            'start': trStart.toJson(),
            'duration': trDur.toJson(),
          };
          item['effectIds'] = [
            ...((item['effectIds'] as List?) ?? const []),
            'live-effect-1',
          ];
        }
        // After shortening clips, rebuild duration from contiguous end.
        t['items'] = items;
      }
      doc.Q maxEnd = doc.Q.of(0);
      for (final t in liveTracks) {
        doc.Q cursor = doc.Q.of(0);
        final rebuilt = <Map<String, dynamic>>[];
        for (final raw in (t['items'] as List)) {
          final item = Map<String, dynamic>.from(raw as Map);
          if (item['timelineRange'] == null) {
            rebuilt.add(item);
            continue;
          }
          final tr = Map<String, dynamic>.from(item['timelineRange'] as Map);
          final start = doc.Q.fromJson(
            Map<String, dynamic>.from(tr['start'] as Map),
          );
          final dur = doc.Q.fromJson(
            Map<String, dynamic>.from(tr['duration'] as Map),
          );
          // Drop implicit gaps by packing from cursor for video/audio content
          // items; keep gap placeholders only when packing would leave a hole
          // we intentionally fill by shifting.
          if (item['source'] != null) {
            item['timelineRange'] = {
              'start': cursor.toJson(),
              'duration': dur.toJson(),
            };
            rebuilt.add(item);
            cursor = cursor + dur;
          }
        }
        if (t['kind'] == 'video' || t['kind'] == 'audio') {
          t['items'] = rebuilt;
        }
        if (cursor > maxEnd) maxEnd = cursor;
      }
      if (maxEnd <= doc.Q.of(0)) maxEnd = doc.Q.of(1);
      liveSeq['duration'] = maxEnd.toJson();
      liveSeq['tracks'] = liveTracks;
      live['sequences'] = [liveSeq];
      live['effects'] = [
        ...((live['effects'] as List?) ?? const []),
        {
          'id': 'live-effect-1',
          'version': '1',
          'owner': {'kind': 'clip', 'id': liveClipId ?? frozenFirstClipId},
          'pluginVersion': '1.0.0',
          'enabled': true,
          'keyframes': <dynamic>[],
          'extensions': <String, dynamic>{},
          'type': 'opacity',
          'parameters': {'value': 0.5},
        },
      ];
      if (session.clips.isNotEmpty) {
        session.setClipGain(session.clips.first.id, -6);
      }
      session.professional.bindNleDocument(doc.ProjectDocument.fromJson(live));

      final stillFrozen = session.professional.debugExportFixedProjectJson!;
      expect(stillFrozen['projectId'], 'clone-start-A');
      final stillSeq =
          (stillFrozen['sequences'] as List).first as Map<String, dynamic>;
      final stillVideo = (stillSeq['tracks'] as List).cast<Map>().firstWhere(
            (t) => t['kind'] == 'video',
          );
      expect(
        (stillVideo['items'] as List).length,
        frozenItemCount,
        reason: 'task-fixed clone must keep clip list after live rate/effect edits',
      );
      expect(
        (stillVideo['items'] as List).first['id'],
        frozenFirstClipId,
        reason: 'task-fixed first clip id must be unchanged',
      );
      expect(
        (stillFrozen['effects'] as List).length,
        frozenEffectsLen,
        reason: 'task-fixed effects must ignore live effect add',
      );
      // Live document really changed.
      final liveNow = session.professional.nleDocument.toJson();
      expect(liveNow['projectId'], 'live-after-edits-B');
      final liveVideoNow = ((liveNow['sequences'] as List).first
              as Map)['tracks'] as List;
      final liveV = liveVideoNow.cast<Map>().firstWhere((t) => t['kind'] == 'video');
      final liveContent = (liveV['items'] as List)
          .where((i) => i is Map && i['source'] != null)
          .toList();
      expect(liveContent, isNotEmpty);
      expect(
        (liveContent.first as Map)['timeMap']['rate'],
        {'n': '2', 'd': 1},
        reason: 'live timeline must actually carry rate edit',
      );
      expect(
        (liveNow['effects'] as List).any((e) => e is Map && e['id'] == 'live-effect-1'),
        isTrue,
        reason: 'live timeline must carry new opacity effect',
      );

      // --- Working-clone edits: delete clips pin, gain map, rate-like fields ---
      final clone = session.professional.exportTimelineClone!;
      final liveIdBefore = liveNow['projectId'];
      final fixedBeforeEdit = jsonEncode(
        session.professional.debugExportComposeSnapshot().fixedProjectJson,
      );
      doc.applyExportCloneEdit(
        clone,
        (timeline) {
          timeline['clips'] = <Map<String, dynamic>>[]; // delete all clone clips
          timeline['clipGainsByClipId'] = <String, dynamic>{
            frozenFirstClipId: {'staticDb': -12.0},
          };
          final project = Map<String, dynamic>.from(
            timeline['projectDocument'] as Map,
          );
          final pSeq = Map<String, dynamic>.from(
            (project['sequences'] as List).first as Map,
          );
          final pTracks = (pSeq['tracks'] as List)
              .map((t) => Map<String, dynamic>.from(t as Map))
              .toList();
          for (final t in pTracks) {
            if (t['kind'] != 'video') continue;
            final items = (t['items'] as List)
                .map((i) => Map<String, dynamic>.from(i as Map))
                .toList();
            for (final item in items) {
              if (item['source'] == null) continue;
              item['timeMap'] = {
                'kind': 'linear',
                'rate': {'n': '3', 'd': 1},
              };
              item['effectIds'] = ['clone-only-effect'];
            }
            // Delete: drop all items on working clone project copy.
            t['items'] = <dynamic>[];
          }
          pSeq['tracks'] = pTracks;
          project['sequences'] = [pSeq];
          project['effects'] = [
            {
              'id': 'clone-only-effect',
              'version': '1',
              'owner': {'kind': 'sequence', 'id': pSeq['id']},
              'pluginVersion': '1.0.0',
              'enabled': true,
              'keyframes': <dynamic>[],
              'extensions': <String, dynamic>{},
              'type': 'opacity',
              'parameters': {'value': 0.2},
            },
          ];
          timeline['projectDocument'] = project;
        },
        summary: 'working clone delete/gain/rate/effect',
      );

      expect(
        jsonEncode(
          session.professional.debugExportComposeSnapshot().fixedProjectJson,
        ),
        fixedBeforeEdit,
        reason: 'working-clone edits must not change task-fixed compose JSON',
      );
      expect(
        session.professional.nleDocument.toJson()['projectId'],
        liveIdBefore,
        reason: 'working-clone edits must not mutate edit-timeline NLE',
      );
      // Working timeline really changed.
      expect(clone.workingTimeline['clips'], isEmpty);
      expect(
        (clone.workingTimeline['clipGainsByClipId']
            as Map)[frozenFirstClipId]['staticDb'],
        -12.0,
      );
    },
  );

  test(
    'design 3.11#7 caption solo pin survives later live clear (document content)',
    () async {
      final root = Directory.systemTemp.createTempSync('task13-caption-solo-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      // Seed an NLE document that already has a caption track so the adapter
      // keeps kind=caption (session addTrack('C') alone becomes video).
      final seeded = _fixtureDoc('caption-seed');
      final seedJson = seeded.toJson();
      final seedSeq =
          Map<String, dynamic>.from((seedJson['sequences'] as List).first as Map);
      final seedTracks = (seedSeq['tracks'] as List)
          .map((t) => Map<String, dynamic>.from(t as Map))
          .toList();
      seedTracks.add({
        'id': 'C1',
        'sequenceId': seedSeq['id'],
        'name': 'Caption 1',
        'kind': 'caption',
        'order': seedTracks.length,
        'locked': false,
        'muted': false,
        'solo': false,
        'syncLock': true,
        'targeted': true,
        'busId': null,
        'items': <dynamic>[],
      });
      seedSeq['tracks'] = seedTracks;
      seedJson['sequences'] = [seedSeq];
      session.professional.bindNleDocument(
        doc.ProjectDocument.fromJson(seedJson),
      );
      // Ensure session has C1 + two audio tracks for solo semantics.
      if (!session.tracks.any((t) => t.id == 'C1')) {
        session.addTrack('C');
      }
      if (!session.tracks.any((t) => t.id == 'A2')) {
        session.addTrack('A');
      }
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
      session.setTrack('C1', solo: true);

      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.programCompositor = doc.S1ProgramCompositor(
        canvasWidth: 16,
        canvasHeight: 8,
        nativeFrameSource: (input) => doc.ProgramFramePixels(
          frame: doc.ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'x',
          ),
          width: 16,
          height: 8,
          rgba: Uint8List(16 * 8 * 4),
        ),
      );
      session.professional.workbenchProgramDocument =
          () => session.professional.nleDocument;

      final id = session.professional.enqueue(ExportPreset.h264);
      final pinned = jsonDecode(
        session.professional.queue.job(id)!.pinnedParameters[
            exportCloneTaskFixedTimelinePinKey]!,
      ) as Map;
      final project = pinned['projectDocument'] as Map;
      final tracks =
          ((project['sequences'] as List).first as Map)['tracks'] as List;
      final c1 = tracks.cast<Map>().firstWhere((t) => t['id'] == 'C1');
      expect(c1['solo'], isTrue);
      expect(c1['kind'], 'caption');

      session.setTrack('C1', solo: false);
      // Re-read pin — must still be solo on the job.
      final pinned2 = jsonDecode(
        session.professional.queue.job(id)!.pinnedParameters[
            exportCloneTaskFixedTimelinePinKey]!,
      ) as Map;
      final c1b = (((pinned2['projectDocument'] as Map)['sequences'] as List)
                  .first as Map)['tracks'] as List;
      final c1Pinned =
          c1b.cast<Map>().firstWhere((t) => t['id'] == 'C1');
      expect(c1Pinned['solo'], isTrue);
      expect(session.tracks.firstWhere((t) => t.id == 'C1').solo, isFalse);
    },
  );
}
