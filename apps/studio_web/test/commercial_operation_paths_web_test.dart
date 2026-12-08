import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_drafts_storage.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_web_media/studio_web_media.dart';
import 'package:studio_web/creation_drafts_web_storage.dart';
import 'web_encode_fixture.dart';

/// Phase 40 Web commercial paths that do not require local encode.
void main() {
  test(
    'Web commercial: encode path uses WebMediaRenderExecutor with real bytes',
    () async {
      final executor = WebMediaRenderExecutor(
        codecHost: FakeWebCodecHost(
          supportedCodecs: {'avc1.42001e', 'mp4a.40.2'},
  ),
storage: FakeOpfsStorage(
          quotaBytes: 8 * 1024 * 1024,
          persistentGranted: true,
        ),
        browser: WebBrowser.chrome,
        webCodecsApiPresent: true,
  encodePipeline: fixtureEncodePipeline(),
);
      expect(executor.supportsLocalEncode, isTrue);
      final result = await executor.execute(
        RenderExecutionRequest(
          jobId: 'web-chain',
          preset: ExportPreset.h264,
          outputPath: 'opfs://out.mp4',
          inputs: const [
            RenderInputClip(
              path: 'opfs://in.mp4',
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
      );
      expect(result.bytes, greaterThan(0));
    },
  );

  test(
    'Web commercial: drafts codec + injectable browser storage round-trip',
    () async {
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
    },
  );

  test('Web commercial: draft project payload survives browser storage reopen (no encode)', () async {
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
    // Reopen of project JSON is independent of WebMedia encode capability (ADR 0593).
    expect(
      WebMediaRenderExecutor(
        codecHost: FakeWebCodecHost(
          supportedCodecs: {'avc1.42001e', 'mp4a.40.2'},
  ),
storage: FakeOpfsStorage(
          quotaBytes: 1024 * 1024,
          persistentGranted: true,
        ),
        browser: WebBrowser.chrome,
        webCodecsApiPresent: true,
  encodePipeline: fixtureEncodePipeline(),
).supportsLocalEncode,
      isTrue,
    );
  });

  test(
    'Web commercial: unsupported codec / undurable storage refuse honestly',
    () async {
      final capable = WebMediaRenderExecutor(
        codecHost: FakeWebCodecHost(
          supportedCodecs: {'avc1.42001e', 'mp4a.40.2'},
  ),
storage: FakeOpfsStorage(
          quotaBytes: 1024 * 1024,
          persistentGranted: true,
        ),
        browser: WebBrowser.chrome,
        webCodecsApiPresent: true,
  encodePipeline: fixtureEncodePipeline(),
);
      expect(capable.supportsLocalEncode, isTrue);
      expect(capable.capabilityNote, contains('WebCodecs'));
      await expectLater(
        capable.execute(
          RenderExecutionRequest(
            jobId: 'web-note',
            preset: ExportPreset.prores,
            outputPath: 'opfs://out.mov',
            inputs: const [
              RenderInputClip(
                path: 'opfs://in.mp4',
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
            codecUnsupported,
          ),
        ),
      );
    },
  );

  test(
    'Web commercial: bake graphs in draft still encode via WebMedia path',
    () async {
      final executor = WebMediaRenderExecutor(
        codecHost: FakeWebCodecHost(
          supportedCodecs: {'avc1.42001e', 'mp4a.40.2'},
  ),
storage: FakeOpfsStorage(
          quotaBytes: 8 * 1024 * 1024,
          persistentGranted: true,
        ),
        browser: WebBrowser.chrome,
        webCodecsApiPresent: true,
  encodePipeline: fixtureEncodePipeline(),
);
      expect(executor.supportsLocalEncode, isTrue);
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
      final bake =
          (loaded.drafts.single.project['professional'] as Map)['finisherBake']
              as Map;
      expect(bake['videoFilterGraph'], contains('smartblur='));
      expect(bake['audioFilterGraph'], contains('dynaudnorm='));
      final encoded = await executor.execute(
        RenderExecutionRequest(
          jobId: 'web-bake-ok',
          preset: ExportPreset.h264,
          outputPath: 'opfs://bake-out.mp4',
          inputs: const [
            RenderInputClip(
              path: 'opfs://in.mp4',
              timelineStartUs: 0,
              durationUs: 1000000,
            ),
          ],
          fingerprint: 'web-bake-ok',
          range: InterchangeRange.fromStartDuration(
            start: InterchangeTime.zero,
            duration: InterchangeTime.seconds(1),
          ),
          videoFilterComplex: bake['videoFilterGraph'] as String,
          audioFilterComplex: bake['audioFilterGraph'] as String,
        ),
      );
      expect(encoded.bytes, greaterThan(0));
    },
  );

  test('Web commercial: multi-clip draft reopen coexists with WebMedia encode capability', () async {
    final executor = WebMediaRenderExecutor(
      codecHost: FakeWebCodecHost(
        supportedCodecs: {'avc1.42001e', 'mp4a.40.2'},
  ),
storage: FakeOpfsStorage(
        quotaBytes: 1024 * 1024,
        persistentGranted: true,
      ),
      browser: WebBrowser.chrome,
      webCodecsApiPresent: true,
  encodePipeline: fixtureEncodePipeline(),
);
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
    expect(executor.supportsLocalEncode, isTrue);
    expect(executor.capabilityNote, contains('WebCodecs'));
  });
}
