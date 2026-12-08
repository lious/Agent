import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// Phase 40 density: bounded timeline stress (ADR 0582 / t418u).
/// 250 user-scale session ops with invariants. Session API surface when
/// commercial shell lacks a dedicated button — labeled honestly.
void seed(DesktopWorkbenchSession s) {
  for (final e in [
    ('p40-v', MediaBinType.video, 'v.mp4', 5000000),
    ('p40-a', MediaBinType.audio, 'a.wav', 5000000),
    ('p40-i', MediaBinType.image, 'i.png', 3000000),
  ]) {
    s.putMedia(
      MediaBinEntry(
        source: MediaCacheSource(
          assetId: e.$1,
          sourceHash: e.$1.hashCode.toRadixString(16).padLeft(64, '0'),
          uri: e.$3,
          durationUs: e.$4,
        ),
        name: e.$3,
        type: e.$2,
      ),
    );
  }
}

void assertInvariants(DesktopWorkbenchSession s) {
  expect(s.playheadUs, greaterThanOrEqualTo(0));
  final ids = <String>{};
  for (final c in s.clips) {
    expect(c.startUs, greaterThanOrEqualTo(0));
    expect(c.durationUs, greaterThan(0));
    expect(c.sourceInUs, greaterThanOrEqualTo(0));
    expect(c.rate, greaterThan(0));
    expect(c.gainDb.isFinite, isTrue);
    expect(ids.add(c.id), isTrue, reason: 'duplicate clip id ${c.id}');
  }
  if (s.inPointUs != null) expect(s.inPointUs!, greaterThanOrEqualTo(0));
  if (s.outPointUs != null) expect(s.outPointUs!, greaterThanOrEqualTo(0));
  for (final m in s.markers) {
    expect(m, greaterThanOrEqualTo(0));
  }
}

void main() {
  test('stress: 250 timeline ops keep invariants (session_surface)', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    seed(s);
    assertInvariants(s);

    const ops = 250;
    for (var i = 0; i < ops; i++) {
      final step = i % 12;
      switch (step) {
        case 0:
          s.scrubTo((i * 120000) % 4000000);
          s.insertClip(
            assetId: i.isEven ? 'p40-v' : 'p40-a',
            label: 'ins-$i',
            trackId: i.isEven ? 'V1' : 'A1',
            durationUs: 400000 + (i % 5) * 100000,
            overwrite: i % 5 == 0,
          );
        case 1:
          s.scrubTo(s.playheadUs + 100000);
          if (s.clips.isNotEmpty) {
            s.selectClip(s.clips[i % s.clips.length].id);
            s.splitAtPlayhead();
          }
        case 2:
          if (s.clips.isNotEmpty) {
            s.selectClip(s.clips.first.id);
            s.trimSelected(leftDeltaUs: 1000, rightDeltaUs: -1000);
          }
        case 3:
          if (s.clips.isNotEmpty) {
            s.selectClip(s.clips.last.id);
            s.handleShortcut(DesktopShortcutId.deleteSelection);
          }
        case 4:
          if (s.clips.isNotEmpty) {
            s.selectClip(s.clips.first.id);
            s.handleShortcut(DesktopShortcutId.extractSelection);
          }
        case 5:
          s.handleShortcut(DesktopShortcutId.undo);
        case 6:
          s.handleShortcut(DesktopShortcutId.redo);
        case 7:
          s.scrubTo((i * 90000) % 3500000);
          s.inPointUs = s.playheadUs;
          s.scrubTo(s.playheadUs + 250000);
          s.outPointUs = s.playheadUs;
        case 8:
          s.toggleMarker();
        case 9:
          s.toggleSnapping();
        case 10:
          if (s.clips.isNotEmpty) {
            s.selectClip(s.clips[i % s.clips.length].id);
            s.duplicateSelected();
          }
        case 11:
          if (s.clips.isNotEmpty) {
            s.selectClip(s.clips.first.id);
            s.toggleMuteSelected();
            s.rateStretchSelected(i.isEven ? 1.5 : 0.5);
          }
      }
      if (i % 25 == 24) {
        assertInvariants(s);
        final json = s.toProjectJson();
        final clone = DesktopWorkbenchSession();
        expect(clone.restoreProjectJson(json), isTrue);
        assertInvariants(clone);
        expect(clone.inPointUs, s.inPointUs);
        expect(clone.outPointUs, s.outPointUs);
        clone.dispose();
      }
    }
    assertInvariants(s);
    expect(ops, 250);
  });
}
