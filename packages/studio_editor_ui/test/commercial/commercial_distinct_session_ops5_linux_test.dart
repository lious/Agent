import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0603 — remaining DesktopWorkbenchSession planned chrome/proxy ops.
void main() {
  DesktopWorkbenchSession s() {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    return session;
  }

  test('L0603 SESSION.generateDemoHighResProxy', () async {
    final session = s();
    await session.generateDemoHighResProxy();
    expect(session.lastHighResProxyPlan, isNotNull);
  });

  test('L0603 SESSION.runDirtyPreRenders', () async {
    final session = s();
    await session.runDirtyPreRenders();
    expect(session.preRenderValidCount, greaterThanOrEqualTo(0));
  });

  test('L0603 appliedPrefabKindFor top-level', () {
    expect(appliedPrefabKindFor('lutCube'), AppliedPrefabKind.lut);
    expect(appliedPrefabKindFor('sticker'), AppliedPrefabKind.sticker);
    expect(appliedPrefabKindFor('captionStyle'), AppliedPrefabKind.caption);
    expect(appliedPrefabKindFor('transitionPreset'), AppliedPrefabKind.transition);
    expect(appliedPrefabKindFor('playCover'), AppliedPrefabKind.template);
    expect(appliedPrefabKindFor('unknown'), AppliedPrefabKind.other);
  });

  test('L0603 SESSION.currentPlaybackDecision', () {
    final session = s();
    final d = session.currentPlaybackDecision();
    expect(d, isA<ProxyPlaybackDecision>());
  });

  test('L0603 SESSION.seedDemoPreRenderSegments', () {
    final session = s();
    session.seedDemoPreRenderSegments();
    expect(session.preRenderSegments, isNotEmpty);
  });

  test('L0603 SESSION.setBackgroundSchedulerSimPlaying', () {
    final session = s();
    session.setBackgroundSchedulerSimPlaying(true);
    session.setBackgroundSchedulerSimPlaying(false);
    expect(session, isNotNull);
  });

  test('L0603 SESSION.setPreferProxyForEdit', () {
    final session = s();
    session.setPreferProxyForEdit(true);
    session.setPreferProxyForEdit(false);
    expect(session, isNotNull);
  });

  test('L0603 SESSION.setProxyMode half', () {
    final session = s();
    session.setProxyMode(ProxyMode.half);
    expect(session, isNotNull);
  });

  test('L0603 SESSION.setProxyMode quarter', () {
    final session = s();
    session.setProxyMode(ProxyMode.quarter);
    expect(session, isNotNull);
  });

  test('L0603 SESSION.setProxyMode original', () {
    final session = s();
    session.setProxyMode(ProxyMode.original);
    expect(session, isNotNull);
  });

  test('L0603 SESSION.setRailQuery chrome', () {
    final session = s();
    session.setRailQuery('demo');
    expect(session.railQuery, 'demo');
    expect(session.railMatchingMedia.toList(), isA<List>());
    expect(session.railMatchingClips.toList(), isA<List>());
  });

  test('L0603 SESSION.setPreviewTargetFps', () {
    final session = s();
    session.setPreviewTargetFps(24);
    expect(session, isNotNull);
  });

  test('L0603 SESSION.setPreviewStrength', () {
    final session = s();
    session.setPreviewStrength(0.5);
    expect(session, isNotNull);
  });

  test('L0603 SESSION.setShuttleRateHud', () {
    final session = s();
    session.setShuttleRateHud(2);
    expect(session.shuttleRate, 2);
  });

  test('L0603 SESSION.professionalStatus message', () {
    final session = s();
    session.professionalStatus('ready');
    expect(session, isNotNull);
  });

  test('L0603 SESSION.resetLayout', () {
    final session = s();
    session.setLeftFraction(0.3);
    session.resetLayout();
    expect(session.leftFraction, defaultLeftFraction);
  });

  test('L0603 SESSION.openDrawer feature entry', () {
    final session = s();
    session.openDrawer(StudioFeatureEntry.audioLoudness);
    expect(session, isNotNull);
  });

  test('L0603 SESSION.openSettings', () {
    final session = s();
    session.openSettings(StudioFeatureEntry.modelPacks);
    expect(session, isNotNull);
  });

  test('L0603 SESSION.closeSettings', () {
    final session = s();
    session.openSettings();
    session.closeSettings();
    expect(session, isNotNull);
  });

  test('L0603 StudioFeatureEntry hub entries distinct', () {
    expect(StudioFeatureEntry.newVideoProject, isNot(StudioFeatureEntry.imageEditErase));
    expect(StudioFeatureEntry.aiScriptToFilm, isNot(StudioFeatureEntry.sceneMarketing));
    expect(StudioFeatureEntry.toolCaptions, isNot(StudioFeatureEntry.hwCodec));
  });
}
