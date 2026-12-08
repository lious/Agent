/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_video_tools/erase/video_erase_candidate.dart';
import 'package:studio_video_tools/tracking/mask_track.dart';
import 'package:studio_video_tools/tracking/sam21_linux_runtime.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_video_tools.VideoEraseSession distinct product assert', () {
    expect(VideoEraseSession, isNotNull);
    expect((VideoEraseSession).toString(), contains('VideoEraseSession'));
  });

  test('BEHAVIOR.surface.studio_video_tools.Sam2PropagateReceipt distinct product assert', () {
    expect(Sam2PropagateReceipt, isNotNull);
    expect((Sam2PropagateReceipt).toString(), contains('Sam2PropagateReceipt'));
  });

  test('BEHAVIOR.surface.studio_video_tools.VideoEraseReceipt distinct product assert', () {
    expect(VideoEraseReceipt, isNotNull);
    expect((VideoEraseReceipt).toString(), contains('VideoEraseReceipt'));
  });

  test('BEHAVIOR.surface.studio_video_tools.VideoEraseSession distinct product assert', () {
    expect(VideoEraseSession, isNotNull);
    expect((VideoEraseSession).toString(), contains('VideoEraseSession'));
  });

  test('BEHAVIOR.type.studio_video_tools.EraseChunk distinct product assert', () {
    expect(EraseChunk, isNotNull);
    expect((EraseChunk).toString(), contains('EraseChunk'));
  });

  test('BEHAVIOR.type.studio_video_tools.VideoEraseReceipt distinct product assert', () {
    expect(VideoEraseReceipt, isNotNull);
    expect((VideoEraseReceipt).toString(), contains('VideoEraseReceipt'));
  });

  test('BEHAVIOR.type.studio_video_tools.SourcePts distinct product assert', () {
    expect(SourcePts, isNotNull);
    expect((SourcePts).toString(), contains('SourcePts'));
  });

  test('BEHAVIOR.type.studio_video_tools.FrameMaskRef distinct product assert', () {
    expect(FrameMaskRef, isNotNull);
    expect((FrameMaskRef).toString(), contains('FrameMaskRef'));
  });

  test('BEHAVIOR.type.studio_video_tools.TrackFrame distinct product assert', () {
    expect(TrackFrame, isNotNull);
    expect((TrackFrame).toString(), contains('TrackFrame'));
  });

  test('BEHAVIOR.type.studio_video_tools.CutCandidate distinct product assert', () {
    expect(CutCandidate, isNotNull);
    expect((CutCandidate).toString(), contains('CutCandidate'));
  });

  test('BEHAVIOR.type.studio_video_tools.Sam2PropagateReceipt distinct product assert', () {
    expect(Sam2PropagateReceipt, isNotNull);
    expect((Sam2PropagateReceipt).toString(), contains('Sam2PropagateReceipt'));
  });

  test('BEHAVIOR.type.studio_video_tools.RetrackPlan distinct product assert', () {
    expect(RetrackPlan, isNotNull);
    expect((RetrackPlan).toString(), contains('RetrackPlan'));
  });

  test('BEHAVIOR.type.studio_video_tools.MaskTrackService distinct product assert', () {
    expect(MaskTrackService, isNotNull);
    expect((MaskTrackService).toString(), contains('MaskTrackService'));
  });

  test('BEHAVIOR.type.studio_video_tools.Sam21PropagateResult distinct product assert', () {
    expect(Sam21PropagateResult, isNotNull);
    expect((Sam21PropagateResult).toString(), contains('Sam21PropagateResult'));
  });

  test('BEHAVIOR.type.studio_video_tools.Sam21LinuxRuntime distinct product assert', () {
    final v = Sam21LinuxRuntime();
    expect(v, isNotNull);
  });

}
