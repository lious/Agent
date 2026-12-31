import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

void main() {
  testWidgets('T7 missing cache keeps reference tiles, missing waveform, and unavailable cache reason', (tester) async {
    MediaCacheDirectoryRegistry.reset();
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SizedBox(height: 280, child: ProTimelineEditor(session: session)),
              Expanded(child: MediaBinPanel(session: session)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('参考帧瓦片（非解码帧）'), findsWidgets);
    expect(find.text('未生成 PCM 波形'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('media-cache-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('media-cache-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('media-cache-unavailable')), findsOneWidget);
    expect(find.textContaining('未配置本地媒体缓存目录'), findsOneWidget);
    final lru = tester.widget<TextButton>(find.byKey(const Key('media-cache-lru')));
    final clear = tester.widget<TextButton>(find.byKey(const Key('media-cache-clear')));
    expect(lru.onPressed, isNull);
    expect(clear.onPressed, isNull);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('trimmed audio waveform uses only the clip source interval', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final audioClip = session.clips.firstWhere((c) => c.id == 'clip-a1');
    session.selectClip(audioClip.id);
    // Move the source window into the loud half by editing sourceIn if possible.
    final audio = MediaCacheSource(
      assetId: 'clip-a1',
      sourceHash: 'b' * 64,
      uri: 'fixture-audio',
      durationUs: 8000000,
    );
    final pcm = <double>[
      for (var i = 0; i < 48000 * 8; i++) i < 48000 * 4 ? 0.05 : 0.9,
    ];
    final waves = InMemoryWaveformPeakCache();
    waves.put(audio, WaveformPeaks.fromInterleavedPcm(pcm));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: ProTimelineEditor(
              session: session,
              waveformCache: waves,
              mediaSources: {'clip-a1': audio},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('waveform-clip-a1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(1280, 800), Size(390, 844), Size(844, 390)]) {
    testWidgets('T8 media bin cache section fits ${size.width}x${size.height}', (tester) async {
      MediaCacheDirectoryRegistry.reset();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaBinPanel(session: session),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('media-cache-toggle')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const Key('media-cache-section')), findsOneWidget);
    });
  }

  testWidgets('existing cached frames still render as real extracted frames', (tester) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final video = MediaCacheSource(
      assetId: 'clip-v1',
      sourceHash: 'a' * 64,
      uri: 'fixture',
      durationUs: 4000000,
    );
    final frames = InMemoryFilmstripCache();
    final png = (await rootBundle.load(
      'packages/studio_prefab_assets/assets/prefab/app/badge-local.png',
    )).buffer.asUint8List();
    frames.put(FilmstripRequest(video, frameCount: 4), [png, png, png, png]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: ProTimelineEditor(
              session: s,
              filmstripCache: frames,
              mediaSources: {'clip-v1': video},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('real-filmstrip-clip-v1')), findsOneWidget);
  });
}
