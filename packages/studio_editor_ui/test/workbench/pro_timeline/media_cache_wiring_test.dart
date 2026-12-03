import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  testWidgets(
    'timeline uses verified cache frames and peaks, preserves honest fallback',
    (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final video = MediaCacheSource(
        assetId: 'clip-v1',
        sourceHash: 'a' * 64,
        uri: 'fixture',
        durationUs: 4000000,
      );
      final audio = MediaCacheSource(
        assetId: 'clip-a1',
        sourceHash: 'b' * 64,
        uri: 'fixture-audio',
        durationUs: 8000000,
      );
      final frames = InMemoryFilmstripCache();
      final png = (await rootBundle.load(
        'packages/studio_prefab_assets/assets/prefab/app/badge-local.png',
      )).buffer.asUint8List();
      frames.put(FilmstripRequest(video, frameCount: 4), [png, png, png, png]);
      final waves = InMemoryWaveformPeakCache();
      waves.put(audio, WaveformPeaks.fromInterleavedPcm([-.5, .25, -.1, .9]));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 300,
              child: ProTimelineEditor(
                session: s,
                filmstripCache: frames,
                waveformCache: waves,
                mediaSources: {'clip-v1': video, 'clip-a1': audio},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('real-filmstrip-clip-v1')), findsOneWidget);
      expect(find.textContaining('真实抽取帧'), findsOneWidget);
      expect(find.byKey(const Key('waveform-clip-a1')), findsOneWidget);
      expect(find.text('未生成 PCM 波形'), findsNothing);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(height: 300, child: ProTimelineEditor(session: s)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('real-filmstrip-clip-v1')), findsNothing);
      expect(find.textContaining('非解码帧'), findsWidgets);
      expect(find.text('未生成 PCM 波形'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
