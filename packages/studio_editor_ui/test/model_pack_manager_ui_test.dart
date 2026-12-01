import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';

const _token = 'hf_UNIT_TEST_SECRET_TOKEN_DO_NOT_LEAK_4d72';

final class _ScriptedGatedPort implements GatedTokenAttemptPort {
  _ScriptedGatedPort(this.result);
  final GatedTokenAttemptResult result;
  String? lastToken;

  @override
  Future<GatedTokenAttemptResult> attempt({required String token}) async {
    lastToken = token;
    return GatedTokenAttemptResult(
      errorCode: result.errorCode,
      cardUrl: result.cardUrl,
      statusCode: result.statusCode,
      diagnostics: result.diagnostics,
    );
  }
}

Widget _host(EditorModelCatalogController controller) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: ModelPackManagerPanel(controller: controller),
    ),
  ),
);

void main() {
  test('catalog exposes 12 official pins and an unpinned V-017 row', () {
    final catalog = EditorModelCatalogController();
    expect(officialEditorPinnedPackIds, hasLength(12));
    expect(catalog.packs, hasLength(13));
    expect(
      catalog.packs.map((pack) => pack.id).toList(),
      [...officialEditorPinnedPackIds, v017CatalogId],
    );
    for (final id in officialEditorPinnedPackIds) {
      final entry = catalog.entryFor(id);
      expect(officialStudioPackPins.containsKey(id), isTrue);
      expect(entry.status, ModelPackUiStatus.notInstalled);
      expect(entry.licenseStatus, 'unknown');
      expect(entry.licenseDisposition, 'allow_with_warning');
      expect(entry.commercialGrantClaimed, isFalse);
      expect(entry.pinnedDigestsReady, isTrue);
      expect(entry.licenseBanner, contains('no commercial grant recorded'));
    }
    expect(catalog.v017Entry.gated, isTrue);
    expect(catalog.v017Entry.pinnedDigestsReady, isFalse);
    expect(catalog.v017Entry.status, ModelPackUiStatus.gatedUnpinned);
    expect(
      catalog.v017Entry.cardUrl.toString(),
      'https://huggingface.co/stabilityai/stable-audio-open-small',
    );
    expect(catalog.v017Entry.validationTaskId, 'V-017');
    expect(catalog.tokenPersisted, isFalse);
    expect(catalog.commercialGrantMinted, isFalse);
    expect(catalog.snapshot().toString(), isNot(contains('hf_')));
  });

  test('capability preflight refuses missing, unready, or gated packs and keeps editing', () {
    final catalog = EditorModelCatalogController(
      packStatuses: {
        packWhisperBase: ModelPackUiStatus.installed,
        packDemucsHtdemucs: ModelPackUiStatus.ready,
      },
    );
    final missing = catalog.preflight('imageSmartMask');
    expect(missing.ready, isFalse);
    expect(missing.refusalCode, modelNotInstalled);
    expect(missing.manualEditingAvailable, isTrue);

    final unready = catalog.preflight('asrSubtitles');
    expect(unready.ready, isFalse);
    expect(unready.refusalCode, modelPackNotReady);
    expect(unready.manualEditingAvailable, isTrue);

    final ready = catalog.preflight('audioStemSplit');
    expect(ready.ready, isTrue);
    expect(ready.refusalCode, isNull);
    expect(ready.manualEditingAvailable, isTrue);

    final gated = catalog.preflight('localSfxGated');
    expect(gated.ready, isFalse);
    expect(gated.refusalCode, gatedTokenRequired);
    expect(gated.manualEditingAvailable, isTrue);
    expect(catalog.manualEditingAvailable, isTrue);
  });

  test('gated submit never stores the raw token and redacts diagnostics', () async {
    final port = _ScriptedGatedPort(
      GatedTokenAttemptResult(
        errorCode: gatedAuthUnauthorized,
        cardUrl: officialV017StableAudioOpenSmallRepo.cardUrl,
        statusCode: 401,
        diagnostics: 'upstream rejected Bearer $_token',
      ),
    );
    final catalog = EditorModelCatalogController(gatedPort: port);
    await catalog.submitGatedToken(_token);
    expect(catalog.gatedErrorCode, gatedAuthUnauthorized);
    expect(
      catalog.gatedCardUrl.toString(),
      officialV017StableAudioOpenSmallRepo.cardUrl.toString(),
    );
    expect(catalog.gatedDiagnostics, isNot(contains(_token)));
    expect(catalog.gatedDiagnostics, contains('***'));
    expect(catalog.toString(), isNot(contains(_token)));
    expect(catalog.snapshot().toString(), isNot(contains(_token)));
    expect(port.lastToken, _token);
    expect(catalog.tokenPersisted, isFalse);
  });

  testWidgets('panel renders 12 pins plus V-017 with license warnings', (
    tester,
  ) async {
    await tester.pumpWidget(_host(EditorModelCatalogController()));
    expect(find.byKey(const Key('model-pack-manager-panel')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('model-pack-manager-panel')));
    await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
    await tester.pumpAndSettle();
    for (final id in officialEditorPinnedPackIds) {
      expect(find.byKey(Key('model-pack-row-$id')), findsOneWidget);
    }
    expect(
      find.byKey(const Key('model-pack-row-v017-stable-audio-open-small')),
      findsOneWidget,
    );
    expect(find.textContaining('pinnedDigestsReady=false'), findsWidgets);
    expect(find.byKey(const Key('model-pack-license-banner')), findsOneWidget);
    expect(find.textContaining('allow_with_warning'), findsWidgets);
    expect(
      find.byKey(const Key('model-pack-manual-edit-available')),
      findsOneWidget,
    );
  });

  testWidgets('capability rows refuse missing packs while editing stays available', (
    tester,
  ) async {
    await tester.pumpWidget(_host(EditorModelCatalogController()));
    await tester.ensureVisible(find.byKey(const Key('model-pack-manager-panel')));
    await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('model-pack-capability-asrSubtitles')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('model-pack-capability-preflight-asrSubtitles')),
      findsOneWidget,
    );
    expect(find.textContaining(modelNotInstalled), findsWidgets);
    expect(find.textContaining(gatedTokenRequired), findsWidgets);
    expect(find.textContaining('manual editing available'), findsWidgets);
  });

  testWidgets('gated token field is obscured and empty submit is GATED_TOKEN_REQUIRED', (
    tester,
  ) async {
    await tester.pumpWidget(_host(EditorModelCatalogController()));
    await tester.ensureVisible(find.byKey(const Key('model-pack-manager-panel')));
    await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const Key('gated-token-field')),
    );
    expect(field.obscureText, isTrue);
    await tester.ensureVisible(find.byKey(const Key('gated-token-submit')));
    await tester.tap(find.byKey(const Key('gated-token-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gated-error')), findsOneWidget);
    expect(find.textContaining(gatedTokenRequired), findsWidgets);
    expect(
      find.textContaining(
        'https://huggingface.co/stabilityai/stable-audio-open-small',
      ),
      findsWidgets,
    );
    expect(find.textContaining(_token), findsNothing);
  });

  testWidgets('401 and 403 show official codes and card URL without leaking the token', (
    tester,
  ) async {
    Future<void> runCase(String code) async {
      final port = _ScriptedGatedPort(
        GatedTokenAttemptResult(
          errorCode: code,
          cardUrl: officialV017StableAudioOpenSmallRepo.cardUrl,
          diagnostics: 'received $_token',
        ),
      );
      final catalog = EditorModelCatalogController(gatedPort: port);
      await tester.pumpWidget(_host(catalog));
      await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('gated-token-field')));
      await tester.enterText(find.byKey(const Key('gated-token-field')), _token);
      await tester.ensureVisible(find.byKey(const Key('gated-token-submit')));
      await tester.tap(find.byKey(const Key('gated-token-submit')));
      await tester.pumpAndSettle();
      expect(find.textContaining(code), findsWidgets);
      expect(
        find.textContaining(
          'https://huggingface.co/stabilityai/stable-audio-open-small',
        ),
        findsWidgets,
      );
      expect(find.textContaining(_token), findsNothing);
      expect(catalog.toString(), isNot(contains(_token)));
      expect(catalog.snapshot().toString(), isNot(contains(_token)));
      expect(
        tester.widget<TextField>(find.byKey(const Key('gated-token-field'))).controller!.text,
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
    }

    await runCase(gatedAuthUnauthorized);
    await runCase(gatedLicenseNotAccepted);
  });
}
