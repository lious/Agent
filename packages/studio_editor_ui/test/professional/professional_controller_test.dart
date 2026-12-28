import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';

import 'project_fixture.dart';

void main() {
  late DesktopWorkbenchSession s;
  late ProfessionalWorkbenchController c;
  setUp(() {
    s = DesktopWorkbenchSession();
    c = s.professional;
  });
  tearDown(() => s.dispose());
  test('selected config persists and shared undo is exact', () {
    final before = jsonEncode(s.toProjectJson());
    c.set('gain', 1.25);
    s.undo();
    expect(jsonEncode(s.toProjectJson()), before);
    s.redo();
    expect(c.number('gain', 1), 1.25);
    final other = DesktopWorkbenchSession();
    addTearDown(other.dispose);
    expect(other.restoreProjectJson(s.toProjectJson()), isTrue);
    expect(other.professional.number('gain', 1), 1.25);
  });
  test('motion ramp reverse freeze masks adjustment use real evaluators', () {
    c.set('ramp', 'heroTime');
    c.set('reverse', true);
    c.set('freeze', true);
    c.set('preservePitch', true);
    expect(c.ramp.reverse, isTrue);
    expect(c.ramp.freezes, hasLength(1));
    expect(c.ramp.preservePitch, isTrue);
    c.set('mask', 'ellipse');
    c.set('maskInvert', true);
    c.set('adjustment', true);
    expect(c.masks.entries.single.mask.invert, isTrue);
    expect(c.adjustments, hasLength(1));
    s.undo();
    expect(c.adjustments, isEmpty);
    s.redo();
    expect(c.adjustments, hasLength(1));
  });
  test('missing pixels and PCM never invent data or beats', () {
    final before = List<int>.of(s.markers);
    expect(c.scopes, isNull);
    expect(c.mix(), isNull);
    c.detectBeats();
    expect(s.markers, before);
    expect(s.editMessage, contains('未生成 PCM'));
  });
  test('supplied decoded pixels drive real color and scopes', () {
    c.pixels[c.clipId] = ProfessionalPixels(
      2,
      1,
      Uint8List.fromList([255, 0, 0, 255, 0, 255, 0, 255]),
    );
    expect(c.scopes!.pixelCount, 2);
    expect(c.scopes!.histogram.luma.reduce((a, b) => a + b), 2);
    final before = c.gradedPixels!.rgba.toList();
    c.set('gain', 0.0);
    expect(c.gradedPixels!.rgba.take(3), everyElement(0));
    s.undo();
    expect(c.gradedPixels!.rgba.toList(), before);
  });
  test('invalid decoded frame refuses unsafe memory shape', () {
    expect(() => ProfessionalPixels(2, 2, Uint8List(4)), throwsArgumentError);
  });
  test('PCM mixer actually changes samples with fader', () {
    final clip = s.clips.firstWhere((v) => v.trackId == 'A1');
    c.pcm[clip.id] = AudioBuffer(
      sampleRate: 48000,
      planes: [List.filled(4096, .2)],
    );
    final initial = c.mix()!;
    c.setMixer('A1', 'gain', -20.0);
    expect(
      c.mix()!.planes.first[200].abs(),
      lessThan(initial.planes.first[200].abs()),
    );
    c.setMixer('A1', 'gate', true);
    expect(c.mix()!.frames, 4096);
  });
  test('PCM beat detector creates reversible timeline markers', () {
    final clip = s.clips.firstWhere((v) => v.trackId == 'A1');
    s.selectClip(clip.id);
    final samples = List<double>.filled(48000, 0);
    for (final start in [5000, 20000, 35000]) {
      for (var i = 0; i < 2048; i++) {
        samples[start + i] = .9 * math.sin(2 * math.pi * i / 32);
      }
    }
    c.pcm[clip.id] = AudioBuffer(sampleRate: 48000, planes: [samples]);
    final before = List<int>.of(s.markers);
    c.detectBeats();
    expect(s.markers, isNotEmpty);
    expect(s.editMessage, contains('真实 PCM'));
    s.undo();
    expect(s.markers, before);
    s.redo();
    expect(s.markers, isNotEmpty);
  });
  test('manual bilingual text exports through all real format engines', () {
    c.set('primaryText', '你好');
    c.set('secondaryText', 'Hello');
    expect(c.caption().words, hasLength(2));
    expect(c.bilingual.cues.single.secondaryText, 'Hello');
    for (final format in doc.CaptionFormat.values) {
      if (format == doc.CaptionFormat.ass) {
        expect(() => c.captionExport(format), throwsA(anything));
        expect(
          c
              .captionExport(
                format,
                fontPolicy: doc.AssFontLayoutPolicy(
                  requestedFontFamily: 'Test',
                  availableFontFamilies: const {'Test'},
                ),
              )
              .replaceAll(RegExp(r'\{[^}]*\}'), ''),
          contains('你好'),
        );
      } else {
        expect(c.captionExport(format), contains('你好'));
      }
    }
  });
  test('real NLE ripple validates inverse and shares undo', () {
    c.bindNleDocument(
      doc.ProjectDocument.fromJson(
        jsonDecode(projectFixture) as Map<String, dynamic>,
      ),
    );
    final before = s.clips.single.durationUs;
    c.setMode(ProfessionalEditMode.ripple);
    c.stepProfessional(-1);
    expect(s.editMessage, contains('已执行'));
    expect(s.clips.single.durationUs, lessThan(before));
    expect(c.data['lastNleOp'], 'RippleTrimOp');
    s.undo();
    expect(s.clips.single.durationUs, before);
    s.redo();
    expect(s.clips.single.durationUs, lessThan(before));
  });
  test('locked NLE track refuses without partial mutation', () {
    final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
    raw['sequences'][0]['tracks'][0]['locked'] = true;
    c.bindNleDocument(doc.ProjectDocument.fromJson(raw));
    c.setMode(ProfessionalEditMode.ripple);
    final before = jsonEncode(s.toProjectJson());
    c.stepProfessional(-1);
    expect(s.editMessage, contains('同步锁冲突'));
    expect(jsonEncode(s.toProjectJson()), before);
  });
  test('unbound reference refuses without inventing media', () {
    s.selectClip(s.clips.first.id);
    c.setMode(ProfessionalEditMode.slip);
    final before = jsonEncode(s.toProjectJson());
    c.stepProfessional(1);
    expect(s.editMessage, contains('约束'));
    expect(jsonEncode(s.toProjectJson()), before);
  });
  test('three interchange formats parse and import is undoable', () {
    for (final f in ['OTIO', 'FCPXML', 'EDL']) {
      expect(
        c.importPreview(f, c.exportProject(f).document).timeline,
        isNotNull,
      );
    }
    final before = jsonEncode(s.toProjectJson());
    c.importTimeline(
      c.importPreview('OTIO', c.exportProject('OTIO').document).timeline!,
    );
    expect(s.editMessage, contains('媒体尚未重连'));
    s.undo();
    expect(jsonEncode(s.toProjectJson()), before);
  });
  test('queue and smart cache use actual states, never fake encode', () {
    final id = c.enqueue(exchange.ExportPreset.h264);
    expect(c.queue.job(id)!.status, exchange.RenderJobStatus.queued);
    expect(c.jobCache[id]!.isMiss, isTrue);
    c.queue.pause(id);
    c.queue.resume(id);
    expect(c.queue.startNext()!.id, id);
    c.queue.fail(id, 'No renderer');
    expect(c.queue.job(id)!.status, exchange.RenderJobStatus.failed);
    c.queue.retry(id);
    c.queue.cancel(id);
    expect(c.queue.job(id)!.status, exchange.RenderJobStatus.cancelled);
  });
  test(
    'registered real-source metadata enables NLE without inventing hashes',
    () {
      final fixture = jsonDecode(projectFixture) as Map<String, dynamic>;
      final hash = (fixture['assets'][0]['contentFingerprint'] as String)
          .substring(7);
      final clip = s.clips.first;
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: clip.id,
            sourceHash: hash,
            uri: 'fixture.mp4',
            durationUs: 10000000,
          ),
          name: 'Fixture',
          type: MediaBinType.video,
        ),
      );
      s.selectClip(clip.id);
      c.setMode(ProfessionalEditMode.ripple);
      c.stepProfessional(-1);
      expect(s.editMessage, contains('已执行'));
      expect(
        (c.data['nleDocument'] as Map)['assets'][0]['contentFingerprint'],
        'sha256:$hash',
      );
    },
  );
  test(
    'two real PCM strips mix and auto duck without claiming device output',
    () {
      s.commitProfessional(
        {},
        tracks: [
          ...s.tracks,
          const WorkbenchTrack(id: 'A2'),
        ],
        clips: [
          ...s.clips,
          const WorkbenchClip(
            id: 'second-audio',
            trackId: 'A2',
            label: 'Voice',
            startUs: 0,
            durationUs: 1000000,
          ),
        ],
      );
      final first = s.clips.firstWhere((v) => v.trackId == 'A1');
      c.pcm[first.id] = AudioBuffer(
        sampleRate: 48000,
        planes: [List.filled(4096, .2)],
      );
      c.pcm['second-audio'] = AudioBuffer(
        sampleRate: 48000,
        planes: [List.filled(4096, .4)],
      );
      final initial = c.mix()!.planes.first[3000];
      c.duck(true);
      expect(c.mix()!.planes.first[3000], lessThan(initial));
      c.pcm['second-audio'] = AudioBuffer(
        sampleRate: 44100,
        planes: [List.filled(4096, .4)],
      );
      expect(c.mix, throwsStateError);
    },
  );
  test('beat detection preserves unrelated markers outside selected range', () {
    final clip = s.clips.firstWhere((v) => v.trackId == 'A1');
    s.selectClip(clip.id);
    s.markers = [9000000];
    c.pcm[clip.id] = AudioBuffer(
      sampleRate: 48000,
      planes: [List.filled(2048, 0)],
    );
    c.detectBeats();
    expect(s.markers, contains(9000000));
  });
}
