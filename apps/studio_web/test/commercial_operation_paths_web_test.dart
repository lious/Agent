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
}
