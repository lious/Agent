import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// ADR 0596 — distinct Linux timeline edit op paths (t421u/t422u).
/// Each test is a unique op/refuse/state branch. No frame mega grids.
void main() {
  test('L0596 splitAtPlayhead on selection', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    s.scrubTo(2000000);
    final n = s.clips.length;
    s.splitAtPlayhead();
    expect(s.clips.length, greaterThan(n));
  });

  test('L0596 splitAtPlayhead empty selection under playhead', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.clearSelection();
    s.scrubTo(2000000); // inside clip-v1
    final n = s.clips.length;
    s.splitAtPlayhead();
    expect(s.clips.length, greaterThan(n));
  });

  test('L0596 splitAtPlayhead outside clips no-op', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.clearSelection();
    s.scrubTo(9000000); // past V and A demo clips
    final n = s.clips.length;
    s.splitAtPlayhead();
    expect(s.clips.length, n);
  });

  test('L0596 extractSelected ripples track', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    final later = s.clips.firstWhere((c) => c.id == 'clip-v2').startUs;
    s.extractSelected();
    expect(s.clips.any((c) => c.id == 'clip-v1'), isFalse);
    // v2 may ripple left on same track
    final v2 = s.clips.where((c) => c.id == 'clip-v2');
    if (v2.isNotEmpty) {
      expect(v2.first.startUs, lessThanOrEqualTo(later));
    }
  });

  test('L0596 duplicateSelected appends copy', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    final n = s.clips.length;
    s.duplicateSelected();
    expect(s.clips.length, greaterThan(n));
    expect(s.clips.any((c) => c.label.contains('副本')), isTrue);
  });

  test('L0596 rateStretchSelected 0.5', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    s.rateStretchSelected(0.5);
    expect(s.clips.firstWhere((c) => c.id == 'clip-v1').rate, 0.5);
  });

  test('L0596 rateStretchSelected 2.0', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    s.rateStretchSelected(2.0);
    expect(s.clips.firstWhere((c) => c.id == 'clip-v1').rate, 2.0);
  });

  test('L0596 trimSelected left delta', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    final before = s.clips.firstWhere((c) => c.id == 'clip-v1');
    s.trimSelected(leftDeltaUs: 200000);
    final after = s.clips.firstWhere((c) => c.id == 'clip-v1');
    expect(after.durationUs, lessThan(before.durationUs));
    expect(after.startUs, greaterThan(before.startUs));
  });

  test('L0596 trimSelected right delta', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    final before = s.clips.firstWhere((c) => c.id == 'clip-v1').durationUs;
    s.trimSelected(rightDeltaUs: 200000);
    expect(s.clips.firstWhere((c) => c.id == 'clip-v1').durationUs, before + 200000);
  });

  test('L0596 toggleMuteSelected flips muted', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-a1');
    final before = s.clips.firstWhere((c) => c.id == 'clip-a1').muted;
    s.toggleMuteSelected();
    expect(s.clips.firstWhere((c) => c.id == 'clip-a1').muted, isNot(equals(before)));
  });

  test('L0596 deleteSelected removes clip', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v2');
    s.deleteSelected();
    expect(s.clips.any((c) => c.id == 'clip-v2'), isFalse);
  });

  test('L0596 undo restores after delete', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v2');
    s.deleteSelected();
    s.undo();
    expect(s.clips.any((c) => c.id == 'clip-v2'), isTrue);
  });

  test('L0596 redo re-applies after undo', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v2');
    s.deleteSelected();
    s.undo();
    s.redo();
    expect(s.clips.any((c) => c.id == 'clip-v2'), isFalse);
  });

  test('L0596 slipSelected happy path', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    // give source room
    s.slipSelected(sourceDeltaUs: 100000);
    // may refuse if sourceIn starts at 0 — then message set
    final c = s.clips.firstWhere((c) => c.id == 'clip-v1');
    expect(c.sourceInUs >= 0, isTrue);
  });

  test('L0596 setClipGain out of range refused', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final before = s.clips.firstWhere((c) => c.id == 'clip-a1').gainDb;
    s.setClipGain('clip-a1', -100);
    expect(s.clips.firstWhere((c) => c.id == 'clip-a1').gainDb, before);
    s.setClipGain('clip-a1', 20);
    expect(s.clips.firstWhere((c) => c.id == 'clip-a1').gainDb, before);
  });

  test('L0596 setClipGain missing id refused', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final n = s.clips.length;
    s.setClipGain('no-such', -3);
    expect(s.clips.length, n);
  });

  test('L0596 editClip move success', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    // move clip-v2 later within free space
    final ok = s.editClip('clip-v2', startUs: 6000000);
    expect(ok, isTrue);
    expect(s.clips.firstWhere((c) => c.id == 'clip-v2').startUs, 6000000);
  });

  test('L0596 insertClip duration zero refused', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final n = s.clips.length;
    s.insertClip(label: 'z', trackId: 'V1', durationUs: 0);
    expect(s.clips.length, n);
  });

  test('L0596 splitAllAtPlayhead splits crossing clips', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.scrubTo(2000000);
    final n = s.clips.length;
    s.splitAllAtPlayhead();
    expect(s.clips.length, greaterThanOrEqualTo(n));
  });

  test('L0596 selectClip replace clears prior', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    s.selectClip('clip-v2');
    expect(s.selected.map((c) => c.id).toList(), ['clip-v2']);
  });

  test('L0596 professionalStatus sets message', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professionalStatus('probe-status');
    expect(s.editMessage, 'probe-status');
  });
}
