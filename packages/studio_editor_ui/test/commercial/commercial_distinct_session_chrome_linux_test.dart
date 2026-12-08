import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0596 — distinct Linux session chrome/state paths (t421u/t422u).
/// Formal acceptances unmarked. Linux floor only.
void main() {
  test('L0596 zoom clamps to minZoom', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.zoomTimeline(0.01);
    expect(s.zoom, minZoom);
  });

  test('L0596 zoom clamps to maxZoom', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.zoomTimeline(999);
    expect(s.zoom, maxZoom);
  });

  test('L0596 panTimeline clamps scrollOffset non-negative', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.panTimeline(-5000);
    expect(s.scrollOffset, 0);
  });

  test('L0596 scrubTo clamps to timeline', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.scrubTo(-100);
    expect(s.playheadUs, 0);
    s.scrubTo(1 << 50);
    expect(s.playheadUs, s.timelineDurationUs);
  });

  test('L0596 setProxyMode original', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setProxyMode(ProxyMode.half);
    s.setProxyMode(ProxyMode.original);
    expect(s.proxyMode, ProxyMode.original);
  });

  test('L0596 setProxyMode half', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setProxyMode(ProxyMode.half);
    expect(s.proxyMode, ProxyMode.half);
  });

  test('L0596 setProxyMode quarter', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setProxyMode(ProxyMode.quarter);
    expect(s.proxyMode, ProxyMode.quarter);
  });

  test('L0596 setPreferProxyForEdit toggles', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setPreferProxyForEdit(true);
    expect(s.preferProxyForEdit, isTrue);
    s.setPreferProxyForEdit(false);
    expect(s.preferProxyForEdit, isFalse);
  });

  test('L0596 setPreviewStrength clamps 0..1', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setPreviewStrength(2);
    expect(s.previewStrength, 1);
    s.setPreviewStrength(-1);
    expect(s.previewStrength, 0);
  });

  test('L0596 setPreviewStrength non-finite refused', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setPreviewStrength(0.5);
    s.setPreviewStrength(double.nan);
    expect(s.previewStrength, 0.5);
  });

  test('L0596 setPreviewTargetFps 24', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setPreviewTargetFps(24);
    expect(s.previewTargetFps, 24);
  });

  test('L0596 setPreviewTargetFps 25', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setPreviewTargetFps(25);
    expect(s.previewTargetFps, 25);
  });

  test('L0596 setPreviewTargetFps 30', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setPreviewTargetFps(30);
    expect(s.previewTargetFps, 30);
  });

  test('L0596 setPreviewTargetFps 60', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setPreviewTargetFps(60);
    expect(s.previewTargetFps, 60);
  });

  test('L0596 setPreviewTargetFps invalid refused', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setPreviewTargetFps(30);
    s.setPreviewTargetFps(48);
    expect(s.previewTargetFps, 30);
  });

  test('L0596 setShuttleRateHud discrete -2', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setShuttleRateHud(-2);
    expect(s.shuttleRate, -2);
  });

  test('L0596 setShuttleRateHud discrete 2', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setShuttleRateHud(2);
    expect(s.shuttleRate, 2);
  });

  test('L0596 setKeyframe opacity channel', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.scrubTo(1000000);
    s.setKeyframe(AdmittedKeyframeChannel.opacity, 0.4);
    expect(
      s.keyframes.any((k) => k.channel == AdmittedKeyframeChannel.opacity),
      isTrue,
    );
  });

  test('L0596 setKeyframe gain channel', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.scrubTo(1000000);
    s.setKeyframe(AdmittedKeyframeChannel.gain, -2.0);
    expect(
      s.keyframes.any((k) => k.channel == AdmittedKeyframeChannel.gain),
      isTrue,
    );
  });

  test('L0596 setKeyframe transform2d channel', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.scrubTo(1000000);
    s.setKeyframe(AdmittedKeyframeChannel.transform2d, 1.0);
    expect(
      s.keyframes.any((k) => k.channel == AdmittedKeyframeChannel.transform2d),
      isTrue,
    );
  });

  test('L0596 setKeyframe non-finite refused', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final n = s.keyframes.length;
    s.setKeyframe(AdmittedKeyframeChannel.opacity, double.infinity);
    expect(s.keyframes.length, n);
  });

  test('L0596 toggleMarker adds then removes at playhead', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.scrubTo(777000);
    s.toggleMarker();
    expect(s.markers.contains(777000), isTrue);
    s.toggleMarker();
    expect(s.markers.contains(777000), isFalse);
  });

  test('L0596 setLeftFraction clamps', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setLeftFraction(0.01);
    expect(s.leftFraction, greaterThanOrEqualTo(minLeftFraction));
    s.setLeftFraction(0.9);
    expect(s.leftFraction, lessThanOrEqualTo(0.4));
  });

  test('L0596 setRightFraction clamps', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setRightFraction(0.01);
    expect(s.rightFraction, greaterThan(0));
    s.setRightFraction(0.9);
    expect(s.rightFraction, lessThanOrEqualTo(0.45));
  });

  test('L0596 setTimelineFraction updates', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTimelineFraction(0.35);
    expect(s.timelineFraction, closeTo(0.35, 1e-9));
  });

  test('L0596 resetLayout restores defaults', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setLeftFraction(0.3);
    s.setRightFraction(0.3);
    s.resetLayout();
    expect(s.leftFraction, isNot(equals(0.3)));
  });

  test('L0596 bindDraft clears media and resets proxy', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setProxyMode(ProxyMode.half);
    s.putMedia(
      MediaBinEntry(
        source: MediaCacheSource(
          assetId: 'bind-clear',
          sourceHash: 'c' * 64,
          uri: 'x.mp4',
          durationUs: 1000000,
        ),
        name: 'x.mp4',
        type: MediaBinType.video,
      ),
    );
    s.bindDraft(draftId: 'fresh-draft');
    expect(s.media, isEmpty);
    expect(s.proxyMode, ProxyMode.original);
  });

  test('L0596 exportMasterPath returns master uri', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    expect(s.exportMasterPath(), contains('master://'));
  });

  test('L0596 seedDemoPreRenderSegments populates', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.seedDemoPreRenderSegments();
    expect(s.preRenderSegments, isNotEmpty);
  });

  test('L0596 seedDemoBackgroundSchedulerJobs populates', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.seedDemoBackgroundSchedulerJobs();
    expect(s.backgroundSchedulerSeeded, isTrue);
    expect(s.backgroundSchedulerPendingCount + s.backgroundSchedulerRunningCount, greaterThan(0));
  });

  test('L0596 setBackgroundSchedulerSimPlaying', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setBackgroundSchedulerSimPlaying(true);
    expect(s.backgroundSchedulerSimPlaying, isTrue);
  });

  test('L0596 setClipGain on unlocked clip', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setClipGain('clip-a1', -6.0);
    expect(s.clips.firstWhere((c) => c.id == 'clip-a1').gainDb, -6.0);
  });

  test('L0596 setClipGain locked refused', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTrack('A1', locked: true);
    final before = s.clips.firstWhere((c) => c.id == 'clip-a1').gainDb;
    s.setClipGain('clip-a1', -9.0);
    expect(s.clips.firstWhere((c) => c.id == 'clip-a1').gainDb, before);
  });

  test('L0596 setTrack visible false', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTrack('V1', visible: false);
    expect(s.trackById('V1').visible, isFalse);
  });

  test('L0596 setTrack gainDb', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTrack('A1', gainDb: -3.0);
    expect(s.trackById('A1').gainDb, -3.0);
  });

  test('L0596 addTrack unknown kind refused', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final n = s.tracks.length;
    s.addTrack('QQ');
    expect(s.tracks.length, n);
  });

  test('L0596 snapPosition with snapping off passthrough', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    if (s.snapping) s.toggleSnapping();
    expect(s.snapPosition('clip-v2', 2540000), 2540000);
  });

  test('L0596 snapPosition with snapping on snaps to edge', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    if (!s.snapping) s.toggleSnapping();
    final snapped = s.snapPosition('clip-v2', 4030000);
    expect(snapped, 4000000);
  });

  test('L0596 toProjectJson roundtrip restores playhead', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.scrubTo(2222000);
    final json = s.toProjectJson();
    final r = DesktopWorkbenchSession();
    addTearDown(r.dispose);
    expect(r.restoreProjectJson(json), isTrue);
    expect(r.playheadUs, 2222000);
  });

  test('L0596 restoreProjectJson rejects truncated empty map', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final before = s.clips.length;
    expect(s.restoreProjectJson(<String, dynamic>{}), isFalse);
    expect(s.clips.length, before);
  });
}
