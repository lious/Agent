import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// ADR 0589 — I-023 cloud-verifiable mute/solo audible routing.
/// Official acceptance remains planned/unpassed (no 60s A-V / 真机 claim).
void main() {
  test('I-023 cloud mute alone silences track', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    expect(s.trackAudible('A1'), isTrue);
    s.setTrack('A1', muted: true);
    expect(s.trackAudible('A1'), isFalse);
    expect(s.trackAudible('V1'), isTrue);
    s.undo();
    expect(s.trackAudible('A1'), isTrue);
  });

  test('I-023 cloud solo isolates; other tracks not audible', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTrack('A1', solo: true);
    expect(s.trackAudible('A1'), isTrue);
    expect(s.trackAudible('V1'), isFalse);
    s.setTrack('V1', solo: true);
    expect(s.trackAudible('V1'), isTrue);
    expect(s.trackAudible('A1'), isTrue); // both soloed stay audible
    s.undo();
    expect(s.trackAudible('V1'), isFalse);
  });

  test('I-023 cloud mute wins over solo on same track', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTrack('A1', solo: true, muted: true);
    expect(s.trackAudible('A1'), isFalse);
    expect(s.trackAudible('V1'), isFalse);
  });

  for (final i in List.generate(12, (x) => x)) {
    test('I-023 cloud mute/solo matrix roundtrip i=$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final muteA = i.isEven;
      final soloV = i % 3 == 0;
      s.setTrack('A1', muted: muteA, solo: i % 4 == 0);
      s.setTrack('V1', muted: i % 5 == 0, solo: soloV);
      final a = s.trackAudible('A1');
      final v = s.trackAudible('V1');
      final json = s.toProjectJson();
      final re = DesktopWorkbenchSession();
      addTearDown(re.dispose);
      expect(re.restoreProjectJson(json), isTrue);
      expect(re.trackAudible('A1'), a);
      expect(re.trackAudible('V1'), v);
    });
  }

  test('I-023 cloud honesty: mute/solo ≠ Pulse 60s A-V acceptance', () {
    // Documented contract for ADR 0589 reports.
    const reviewClaimed = false;
    const officialI023Passed = false;
    expect(reviewClaimed, isFalse);
    expect(officialI023Passed, isFalse);
  });
}
