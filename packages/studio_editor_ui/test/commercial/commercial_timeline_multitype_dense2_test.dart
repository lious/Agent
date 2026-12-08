import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0584 — fill media-type matrix (bin types + caption/subtitle writeback).
void put(
  DesktopWorkbenchSession s, {
  required String id,
  required MediaBinType type,
  required String uri,
}) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: id.hashCode.toRadixString(16).padLeft(64, '0'),
        uri: uri,
        durationUs: 3000000,
      ),
      name: uri,
      type: type,
    ),
  );
}

EditorAiActionOutcome _ok(String c) => EditorAiActionOutcome(
  capabilityId: c,
  status: EditorAiActionStatus.succeeded,
  summary: 'ok',
  networkRequestCount: 0,
  licenseStatus: 'unknown',
  licenseDisposition: 'allow_with_warning',
  runnerInvoked: true,
);

void main() {
  final types = [
    (MediaBinType.video, 'V1', 'v'),
    (MediaBinType.audio, 'A1', 'a'),
    (MediaBinType.image, 'V1', 'i'),
    (MediaBinType.prefab, 'V1', 'p'),
  ];

  for (final t in types) {
    for (final dur in [400000, 900000, 1500000, 2000000]) {
      test('media2 ${t.$1.name} insert dur=$dur + JSON', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final id = 'm2-${t.$3}-$dur';
        put(s, id: id, type: t.$1, uri: '$id.bin');
        s.scrubTo(100000);
        s.insertClip(
          assetId: id,
          trackId: t.$2,
          durationUs: dur,
          label: id,
        );
        expect(s.clips.any((c) => c.assetId == id), isTrue);
        final re = DesktopWorkbenchSession();
        addTearDown(re.dispose);
        expect(re.restoreProjectJson(s.toProjectJson()), isTrue);
        expect(re.clips.any((c) => c.assetId == id), isTrue);
      });
    }
  }

  // Caption/subtitle as document writeback (not MediaBinType)
  for (final i in List.generate(10, (x) => x)) {
    test('media2 caption/subtitle writeback slot=$i', () async {
      final port = MemoryProjectCommandPort(
        ProjectDocument.empty(
          namespace: Namespace('studio', 'local', 'm2'),
          projectId: 'm2',
          title: 'm2',
        ),
      );
      final wb = EditorAiWritebackController(port: port);
      await wb.applySucceededOutcome(
        _ok('asrSubtitles'),
        captions: [
          CaptionCue('cap-$i', TimeRange(Q.of(i * 2), Q.of(1)), 'sub-$i'),
        ],
      );
      final caps = (wb.project.toJson()['captions'] as List).cast<Map>();
      expect(caps.any((c) => c['id'] == 'cap-$i'), isTrue);
      await wb.undo();
      expect(
        (wb.project.toJson()['captions'] as List).cast<Map>().any(
          (c) => c['id'] == 'cap-$i',
        ),
        isFalse,
      );
    });
  }

  test('media2 all bin types coexist on V1/A1', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    for (final t in types) {
      put(s, id: 'co-${t.$3}', type: t.$1, uri: 'co-${t.$3}');
      s.scrubTo(t.$3.hashCode.abs() % 500000);
      s.insertClip(
        assetId: 'co-${t.$3}',
        trackId: t.$2,
        durationUs: 500000,
        label: t.$3,
      );
    }
    for (final t in types) {
      expect(s.clips.any((c) => c.assetId == 'co-${t.$3}'), isTrue);
    }
  });
}
