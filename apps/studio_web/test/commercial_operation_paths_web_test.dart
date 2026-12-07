import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_drafts_storage.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_web/creation_drafts_web_storage.dart';

/// Phase 40 Web commercial paths that do not require local encode.
void main() {
  test('Web commercial: encode path stays RENDER_EXECUTOR_UNAVAILABLE', () async {
    const executor = UnavailableRenderExecutor();
    expect(executor.supportsLocalEncode, isFalse);
    await expectLater(
      executor.execute(
        RenderExecutionRequest(
          jobId: 'web-chain',
          preset: ExportPreset.h264,
          outputPath: 'memory://out.mp4',
          inputs: const [
            RenderInputClip(
              path: 'memory://in.mp4',
              timelineStartUs: 0,
              durationUs: 1000000,
            ),
          ],
          fingerprint: 'web-chain',
          range: InterchangeRange.fromStartDuration(
            start: InterchangeTime.zero,
            duration: InterchangeTime.seconds(1),
          ),
        ),
      ),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'RENDER_EXECUTOR_UNAVAILABLE',
        ),
      ),
    );
  });

  test('Web commercial: drafts codec + injectable browser storage round-trip', () async {
    final values = <String, String>{};
    final storage = WebCreationDraftsStorage(
      getItem: (k) => values[k],
      setItem: (k, v) => values[k] = v,
    );
    final drafts = [
      CreationDraft(
        id: 'd1',
        title: 'commercial-web',
        kind: CreationDraftKind.video,
        updatedAt: DateTime.utc(2026, 12, 7),
      ),
    ];
    final encoded = CreationDraftsCodec.encode(drafts);
    await storage.write(encoded);
    expect(await storage.read(), encoded);
    final loaded = CreationDraftsCodec.decode(await storage.read());
    expect(loaded.drafts.single.id, 'd1');
    expect(loaded.drafts.single.title, 'commercial-web');
    expect(loaded.warning, isNull);
  });

  test(
    'Web commercial: draft project payload survives browser storage reopen (no encode)',
    () async {
      final values = <String, String>{};
      final storage = WebCreationDraftsStorage(
        getItem: (k) => values[k],
        setItem: (k, v) => values[k] = v,
      );
      final project = <String, dynamic>{
        'clips': [
          {
            'id': 'clip-v1',
            'trackId': 'V1',
            'label': 'A',
            'startUs': 0,
            'durationUs': 1000000,
            'sourceInUs': 0,
            'assetId': 'web-media',
            'rate': 1,
            'gainDb': 0,
            'muted': false,
            'selected': false,
          },
        ],
        'professional': {
          'finisherBake': {
            'videoFilterGraph': 'smartblur=1[vout]',
            'audioFilterGraph': 'anull[aout]',
          },
        },
        'media': <dynamic>[],
        'tracks': [
          {
            'id': 'V1',
            'locked': false,
            'solo': false,
            'visible': true,
            'gainDb': 0,
            'muted': false,
          },
        ],
        'prefabs': <dynamic>[],
        'keyframes': <dynamic>[],
        'markers': <dynamic>[],
        'snapping': true,
        'playheadUs': 0,
        'previewStrength': 1,
        'proxyMode': 'original',
        'prefabSeq': 0,
      };
      final drafts = [
        CreationDraft(
          id: 'd-reopen',
          title: 'web-reopen',
          kind: CreationDraftKind.video,
          updatedAt: DateTime.utc(2026, 12, 7),
          project: project,
        ),
      ];
      await storage.write(CreationDraftsCodec.encode(drafts));
      final loaded = CreationDraftsCodec.decode(await storage.read());
      expect(loaded.warning, isNull);
      final roundTrip = loaded.drafts.single;
      expect(roundTrip.id, 'd-reopen');
      expect(roundTrip.project['clips'], hasLength(1));
      expect(
        (roundTrip.project['professional'] as Map)['finisherBake'],
        isA<Map>(),
      );
      expect(
        ((roundTrip.project['professional'] as Map)['finisherBake']
            as Map)['videoFilterGraph'],
        'smartblur=1[vout]',
      );
      // Encode remains unavailable on Web — reopen of project JSON is not encode success.
      expect(const UnavailableRenderExecutor().supportsLocalEncode, isFalse);
    },
  );

  test('Web commercial: UnavailableRenderExecutor capability note stays fail-closed', () async {
    const executor = UnavailableRenderExecutor();
    expect(executor.supportsLocalEncode, isFalse);
    expect(executor.capabilityNote, contains('FFmpeg'));
    await expectLater(
      executor.execute(
        RenderExecutionRequest(
          jobId: 'web-note',
          preset: ExportPreset.h264,
          outputPath: 'memory://out.mp4',
          inputs: const [
            RenderInputClip(
              path: 'memory://in.mp4',
              timelineStartUs: 0,
              durationUs: 1000000,
            ),
          ],
          fingerprint: 'web-note',
          range: InterchangeRange.fromStartDuration(
            start: InterchangeTime.zero,
            duration: InterchangeTime.seconds(1),
          ),
        ),
      ),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'RENDER_EXECUTOR_UNAVAILABLE',
        ),
      ),
    );
  });

  test('Web commercial: bake graphs in draft do not unlock encode', () async {
    const executor = UnavailableRenderExecutor();
    expect(executor.supportsLocalEncode, isFalse);
    final values = <String, String>{};
    final storage = WebCreationDraftsStorage(
      getItem: (k) => values[k],
      setItem: (k, v) => values[k] = v,
    );
    final project = <String, dynamic>{
      'clips': [
        {
          'id': 'clip-bake',
          'trackId': 'V1',
          'label': 'bake',
          'startUs': 0,
          'durationUs': 1000000,
          'sourceInUs': 0,
          'assetId': 'web-bake',
          'rate': 1,
          'gainDb': 0,
          'muted': false,
          'selected': false,
        },
      ],
      'professional': {
        'finisherBake': {
          'videoFilterGraph': 'smartblur=1[vout]',
          'audioFilterGraph': 'dynaudnorm=f=75[aout]',
        },
      },
      'media': <dynamic>[],
      'tracks': [
        {
          'id': 'V1',
          'locked': false,
          'solo': false,
          'visible': true,
          'gainDb': 0,
          'muted': false,
        },
      ],
      'prefabs': <dynamic>[],
      'keyframes': <dynamic>[],
      'markers': <dynamic>[],
      'snapping': true,
      'playheadUs': 0,
      'previewStrength': 1,
      'proxyMode': 'original',
      'prefabSeq': 0,
    };
    final drafts = [
      CreationDraft(
        id: 'd-bake',
        title: 'web-bake-path',
        kind: CreationDraftKind.video,
        updatedAt: DateTime.utc(2026, 12, 8),
        project: project,
      ),
    ];
    await storage.write(CreationDraftsCodec.encode(drafts));
    final loaded = CreationDraftsCodec.decode(await storage.read());
    final bake = (loaded.drafts.single.project['professional']
        as Map)['finisherBake'] as Map;
    expect(bake['videoFilterGraph'], contains('smartblur='));
    expect(bake['audioFilterGraph'], contains('dynaudnorm='));
    await expectLater(
      executor.execute(
        RenderExecutionRequest(
          jobId: 'web-bake-refuse',
          preset: ExportPreset.h264,
          outputPath: 'memory://out.mp4',
          inputs: const [
            RenderInputClip(
              path: 'memory://in.mp4',
              timelineStartUs: 0,
              durationUs: 1000000,
            ),
          ],
          fingerprint: 'web-bake-refuse',
          videoFilterComplex: bake['videoFilterGraph'] as String,
          audioFilterComplex: bake['audioFilterGraph'] as String,
          range: InterchangeRange.fromStartDuration(
            start: InterchangeTime.zero,
            duration: InterchangeTime.seconds(1),
          ),
        ),
      ),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'RENDER_EXECUTOR_UNAVAILABLE',
        ),
      ),
    );
  });

  test('Web commercial: multi-clip draft reopen keeps UnavailableEncode barrier', () async {
    const executor = UnavailableRenderExecutor();
    final values = <String, String>{};
    final storage = WebCreationDraftsStorage(
      getItem: (k) => values[k],
      setItem: (k, v) => values[k] = v,
    );
    final project = <String, dynamic>{
      'clips': [
        for (final i in [1, 2])
          {
            'id': 'clip-v$i',
            'trackId': 'V1',
            'label': 'C$i',
            'startUs': (i - 1) * 1000000,
            'durationUs': 1000000,
            'sourceInUs': 0,
            'assetId': 'web-media-$i',
            'rate': 1,
            'gainDb': 0,
            'muted': false,
            'selected': false,
          },
      ],
      'professional': <String, dynamic>{},
      'media': <dynamic>[],
      'tracks': [
        {
          'id': 'V1',
          'locked': false,
          'solo': false,
          'visible': true,
          'gainDb': 0,
          'muted': false,
        },
      ],
      'prefabs': <dynamic>[],
      'keyframes': <dynamic>[],
      'markers': <dynamic>[],
      'snapping': true,
      'playheadUs': 0,
      'previewStrength': 1,
      'proxyMode': 'original',
      'prefabSeq': 0,
    };
    await storage.write(
      CreationDraftsCodec.encode([
        CreationDraft(
          id: 'd-multi',
          title: 'web-multi',
          kind: CreationDraftKind.video,
          updatedAt: DateTime.utc(2026, 12, 8),
          project: project,
        ),
      ]),
    );
    final loaded = CreationDraftsCodec.decode(await storage.read());
    expect(loaded.drafts.single.project['clips'], hasLength(2));
    expect(executor.supportsLocalEncode, isFalse);
    expect(executor.capabilityNote, contains('Web'));
  });
}
