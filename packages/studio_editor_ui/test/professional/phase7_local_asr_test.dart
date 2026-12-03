import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

final class _FakeAsr implements LocalAsrTranscriber {
  @override
  bool get supportsLocalInference => true;

  @override
  String get capabilityNote => 'fake local whisper';

  @override
  Future<AsrTranscriptionResult> transcribe(
    AsrTranscriptionRequest request,
  ) async =>
      const AsrTranscriptionResult(
        status: LocalAsrStatus.ok,
        model: 'tiny.en',
        language: 'en',
        durationMs: 1200,
        elapsedMs: 10,
        backend: 'fake',
        words: [
          AsrWordToken(text: 'hello', startMs: 0, endMs: 400),
          AsrWordToken(text: 'world', startMs: 400, endMs: 900),
          AsrWordToken(text: 'studio', startMs: 900, endMs: 1200),
        ],
      );
}

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  LocalAsrTranscriber? asr,
}) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.linuxDesktop,
      session: s,
      initialWidth: 1600,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: const UnavailableRenderExecutor(),
      asrTranscriber: asr ?? const UnavailableLocalAsrTranscriber(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

void main() {
  testWidgets('7.01 Web/unavailable ASR shows honest note', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p6-whisper-asr')), findsOneWidget);
    expect(find.byKey(const Key('p6-whisper-asr-note')), findsOneWidget);
    expect(find.textContaining('Web 端暂不支持本地 Whisper'), findsWidgets);
    await click(t, 'p6-whisper-asr');
    expect(s.professional.asrNote, contains('Web'));
    expect(s.professional.config['asrWords'], isNull);
  });

  testWidgets('7.01 fake local ASR fills word chips for 6.02 delete', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professional.set('asrMediaPath', '/tmp/fake-media.wav');
    await pumpShell(t, s, asr: _FakeAsr());
    await click(t, 'pro-tab-动态字幕');
    await click(t, 'p6-whisper-asr');
    expect(s.professional.asrResult, isNotNull);
    expect(s.professional.config['asrWords'], isA<List>());
    expect(find.byKey(const Key('p6-word-0')), findsOneWidget);
    expect(find.byKey(const Key('p6-word-1')), findsOneWidget);
    s.professional.toggleWordSelection(1);
    await t.pumpAndSettle();
    await click(t, 'p6-word-delete');
    expect(find.byKey(const Key('p6-text-edit-note')), findsOneWidget);
    final text = s.professional.text('primaryText', '');
    expect(text.toLowerCase().contains('world'), isFalse);
  });
}
