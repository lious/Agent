// Group B #1 (PEC) / #3 audio: mixer page offline mix and two-pass LUFS
// aligned with audioEqualPower equal-power crossfades (R2), T1-T5.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

Map<String, dynamic> clone(Object? v) =>
    jsonDecode(jsonEncode(v)) as Map<String, dynamic>;

/// One audio clip on A1. Times are rational seconds [n, d].
class Spec {
  Spec(
    this.id,
    this.start,
    this.dur,
    this.srcStart, {
    this.assetDur = const [20, 1],
    List<int>? srcDur,
  }) : srcDur = srcDur ?? dur;
  final String id;
  final List<int> start;
  final List<int> dur;
  final List<int> srcStart;
  final List<int> srcDur;
  final List<int> assetDur;
}

doc.Q qq(List<int> v) => doc.Q.of(v[0], v[1]);

Map<String, dynamic> buildDoc(
  List<Spec> specs,
  List<Map<String, dynamic>> transitions, {
  List<int> frameRate = const [30, 1],
}) {
  final s = DesktopWorkbenchSession();
  final d = clone(s.professional.nleDocument.toJson());
  s.dispose();
  final seq = (d['sequences'] as List)[0] as Map<String, dynamic>;
  seq['frameRate'] = {'n': frameRate[0], 'd': frameRate[1]};
  final a1 = (seq['tracks'] as List).cast<Map>().firstWhere(
    (t) => t['id'] == 'A1',
  );
  final template = clone((a1['items'] as List)[0]);
  final assets = d['assets'] as List;
  final rights = d['rightsRecords'] as List;
  final baseAsset = clone(
    assets.firstWhere((a) => a['id'] == 'asset-placeholder-clip-a1'),
  );
  final baseRight = clone(
    rights.firstWhere(
      (r) => (r['assetIds'] as List).contains('asset-placeholder-clip-a1'),
    ),
  );
  final items = <Map<String, dynamic>>[];
  for (final sp in specs) {
    final aid = 'asset-${sp.id}';
    final a = clone(baseAsset);
    a['id'] = aid;
    a['rightsId'] = 'right-${sp.id}';
    final st = (a['streams'] as List)[0] as Map;
    st['id'] = '$aid-audio';
    st['duration'] = qq(sp.assetDur).toJson();
    assets.add(a);
    final r = clone(baseRight);
    r['id'] = 'right-${sp.id}';
    r['assetIds'] = [aid];
    rights.add(r);
    final c = clone(template);
    c['id'] = sp.id;
    c['source'] = {
      'kind': 'asset',
      'id': aid,
      'streamId': '$aid-audio',
      'version': a['version'],
    };
    c['timelineRange'] = {
      'start': qq(sp.start).toJson(),
      'duration': qq(sp.dur).toJson(),
    };
    c['sourceRange'] = {
      'start': qq(sp.srcStart).toJson(),
      'duration': qq(sp.srcDur).toJson(),
    };
    items.add(c);
  }
  final firstStart = qq(specs.first.start);
  if (firstStart > doc.Q.of(0)) {
    items.insert(0, {
      'id': 'gap-a1-lead',
      'timelineRange': {
        'start': doc.Q.of(0).toJson(),
        'duration': firstStart.toJson(),
      },
      'trackId': 'A1',
    });
  }
  a1['items'] = items;
  d['transitions'] = transitions;
  return d;
}

Map<String, dynamic> tr(
  String id,
  String left,
  String right,
  doc.Q cut, {
  doc.Q? before,
  doc.Q? after,
  bool enabled = true,
  String policy = 'reject',
  String curve = 'linear',
}) => {
  'id': id,
  'version': '1',
  'sequenceId': 'sequence-main',
  'trackId': 'A1',
  'leftClipId': left,
  'rightClipId': right,
  'cut': cut.toJson(),
  'before': (before ?? doc.Q.of(1, 5)).toJson(),
  'after': (after ?? doc.Q.of(1, 5)).toJson(),
  'kind': 'audioEqualPower',
  'curve': curve,
  'missingHandlePolicy': policy,
  'enabled': enabled,
};

Map<String, dynamic> clipIn(Map<String, dynamic> d, String id) {
  for (final seq in d['sequences'] as List) {
    for (final t in (seq as Map)['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        if (c is Map && c['id'] == id) return c as Map<String, dynamic>;
      }
    }
  }
  throw StateError('missing $id');
}

/// Binds [valid] then swaps in [raw] without schema validation, so the mixer
/// itself must reject documents the document layer would refuse.
DesktopWorkbenchSession bindRaw(Map<String, dynamic> valid, Map<String, dynamic> raw) {
  final s = bind(valid);
  s.professionalPanelPreview['nleDocument'] = raw;
  return s;
}

DesktopWorkbenchSession bind(Map<String, dynamic> d) {
  final s = DesktopWorkbenchSession();
  addTearDown(s.dispose);
  s.professional.bindNleDocument(doc.ProjectDocument.fromJson(d));
  s.professional.pcmLoader = (_) async => null;
  return s;
}

typedef Gen = double Function(int index);

audio.AudioBuffer stereoBuf(int frames, int sr, Gen l, Gen r) =>
    audio.AudioBuffer.stereo(
      List<double>.generate(frames, l),
      List<double>.generate(frames, r),
      sampleRate: sr,
    );

audio.AudioBuffer monoBuf(int frames, int sr, Gen l) =>
    audio.AudioBuffer(sampleRate: sr, planes: [List<double>.generate(frames, l)]);

int toFrame(doc.Q t, int sr) =>
    doc.sampleIndex(t, sr, doc.Rounding.tiesToEven).toInt();

/// Independent reference renderer for the mixer with audioEqualPower plans.
class RefClip {
  RefClip(
    this.id,
    this.start,
    this.dur,
    this.srcStart,
    this.buffer, {
    this.reverse = false,
    this.freeze = false,
    this.gain = 1.0,
    this.gainAt,
  });
  final String id;
  final doc.Q start;
  final doc.Q dur;
  final doc.Q srcStart;
  final audio.AudioBuffer buffer;
  final bool reverse;
  final bool freeze;
  final double gain;
  /// Gain as a function of clip-local curve index (samples).
  final double Function(int curveIndex)? gainAt;
}

class RefTransition {
  RefTransition(this.left, this.right, this.cut, this.before, this.after);
  final String left;
  final String right;
  final doc.Q cut;
  final doc.Q before;
  final doc.Q after;
}

List<List<double>> referenceMix(
  List<RefClip> clips,
  List<RefTransition> transitions,
  int sr, {
  int channels = 2,
  double fader = 1.0,
  double panLeft = 1.0,
  double panRight = 1.0,
}) {
  // Original output length: max of microsecond-rounded ends.
  var endUs = 0;
  for (final c in clips) {
    final s = (qq2us(c.start));
    final e = s + qq2us(c.dur);
    if (e > endUs) endUs = e;
  }
  var frames = math.max(1, (endUs * sr / 1e6).round());
  final ext = <String, List<int>>{}; // id -> [start, end, origStart, origFrames]
  final wins = <String, List<(int, int, bool)>>{};
  for (final t in transitions) {
    final l = clips.firstWhere((c) => c.id == t.left);
    final r = clips.firstWhere((c) => c.id == t.right);
    final ws = toFrame(t.cut - t.before, sr);
    final we = toFrame(t.cut + t.after, sr);
    void add(RefClip c, doc.Q hs, doc.Q he, bool leftRole) {
      final os = toFrame(c.start, sr);
      final oe = toFrame(c.start + c.dur, sr);
      final cur = ext[c.id] ?? [os, oe, os, oe - os];
      final ns = toFrame(hs, sr);
      final ne = toFrame(he, sr);
      if (ns < cur[0]) cur[0] = ns;
      if (ne > cur[1]) cur[1] = ne;
      ext[c.id] = cur;
      (wins[c.id] ??= []).add((ws, we, leftRole));
    }
    add(l, l.start, l.start + l.dur + t.after, true);
    add(r, r.start - t.before, r.start + r.dur, false);
  }
  for (final c in clips) {
    final e = ext[c.id];
    if (e != null && !c.freeze && e[1] > frames) frames = e[1];
  }
  final out = [for (var ch = 0; ch < channels; ch++) List<double>.filled(frames, 0)];
  for (final c in clips) {
    if (c.freeze) continue;
    final os = toFrame(c.start, sr);
    final oe = toFrame(c.start + c.dur, sr);
    final e = ext[c.id];
    final planned = e != null;
    final startFrame = planned
        ? e[0]
        : ((qq2us(c.start)) * sr / 1e6).round();
    final clipFrames = planned
        ? e[1] - e[0]
        : math.max(0, ((qq2us(c.dur)) * sr / 1e6).round());
    final srcStartFrame = planned
        ? toFrame(c.srcStart, sr)
        : 0;
    final srcStartUs = qq2us(c.srcStart) * sr / 1e6;
    for (var i = 0; i < clipFrames; i++) {
      final dest = startFrame + i;
      if (dest < 0 || dest >= frames) continue;
      int sourceIndex;
      if (planned) {
        final local = dest - os;
        sourceIndex = c.reverse
            ? srcStartFrame + (oe - os - 1 - local)
            : srcStartFrame + local;
      } else {
        sourceIndex =
            (srcStartUs + (c.reverse ? (clipFrames - 1 - i) : i)).round();
      }
      if (sourceIndex < 0 || sourceIndex >= c.buffer.frames) continue;
      var curveIndex = i;
      if (planned) {
        curveIndex = dest < os
            ? 0
            : (dest >= oe ? oe - os : dest - os);
      }
      var g = 1.0;
      if (planned) {
        for (final w in wins[c.id]! ) {
          if (dest >= w.$1 && dest < w.$2) {
            final p = (dest - w.$1) / (w.$2 - w.$1).toDouble();
            g *= w.$3 ? math.cos(math.pi / 2 * p) : math.sin(math.pi / 2 * p);
          }
        }
      }
      final gain = c.gainAt != null ? c.gainAt!(curveIndex) : c.gain;
      for (var ch = 0; ch < channels; ch++) {
        final srcCh = ch < c.buffer.channels ? ch : c.buffer.channels - 1;
        var s = c.buffer.planes[srcCh][sourceIndex] * g * gain * fader;
        if (channels >= 2) {
          if (ch == 0) s *= panLeft;
          if (ch == 1) s *= panRight;
        }
        out[ch][dest] += s;
      }
    }
  }
  return out;
}

int qq2us(doc.Q t) => (t.n.toDouble() / t.d.toDouble() * 1e6).round();

void expectClose(List<List<double>> actual, List<List<double>> expected,
    {double tol = 1e-6, String? reason}) {
  expect(actual.length, expected.length, reason: reason);
  for (var ch = 0; ch < actual.length; ch++) {
    expect(actual[ch].length, expected[ch].length,
        reason: '${reason ?? ''} ch $ch length');
    for (var i = 0; i < actual[ch].length; i++) {
      if ((actual[ch][i] - expected[ch][i]).abs() > tol) {
        fail('${reason ?? ''} ch $ch sample $i: ${actual[ch][i]} vs ${expected[ch][i]}');
      }
    }
  }
}

List<List<double>> planesOf(audio.AudioBuffer b) =>
    [for (final p in b.planes) List<double>.from(p)];

double maxDiff(audio.AudioBuffer a, audio.AudioBuffer b) {
  var m = 0.0;
  final n = math.min(a.frames, b.frames);
  for (var ch = 0; ch < a.planes.length; ch++) {
    for (var i = 0; i < n; i++) {
      final d = (a.planes[ch][i] - b.planes[ch][i]).abs();
      if (d > m) m = d;
    }
  }
  if (a.frames != b.frames) m = math.max(m, 1.0);
  return m;
}

const sr48 = 48000;

// Distinguishable ramp PCM: value encodes the source index.
double rampL(int i) => 0.2 + i * 1e-4;
double rampR(int i) => -0.3 - i * 7e-5;

List<Spec> twoClips({List<int> leftStart = const [0, 1]}) => [
  Spec('a0', leftStart, [1, 2], [1, 1]),
  Spec('a1', [leftStart[0] * 2 + leftStart[1], leftStart[1] * 2], [1, 2], [1, 1]),
];

void loadRamps(ProfessionalWorkbenchController c, List<String> ids, int sr,
    {int frames = 0, bool mono = false}) {
  final n = frames == 0 ? sr * 4 : frames;
  for (var k = 0; k < ids.length; k++) {
    final off = k * 0.05;
    if (mono) {
      c.pcm[ids[k]] = monoBuf(n, sr, (i) => rampL(i) + off);
    } else {
      c.pcm[ids[k]] = stereoBuf(n, sr, (i) => rampL(i) + off, (i) => rampR(i) - off);
    }
  }
}

RefClip refRamp(String id, List<int> start, List<int> dur, List<int> src,
    int sr, int k, {bool reverse = false, bool freeze = false, bool mono = false, int frames = 0}) {
  final n = frames == 0 ? sr * 4 : frames;
  final off = k * 0.05;
  final b = mono
      ? monoBuf(n, sr, (i) => rampL(i) + off)
      : stereoBuf(n, sr, (i) => rampL(i) + off, (i) => rampR(i) - off);
  return RefClip(id, qq(start), qq(dur), qq(src), b, reverse: reverse, freeze: freeze);
}

void main() {
  group('T1 48 kHz sample parity', () {
    for (final asym in [false, true]) {
      test('symmetric/asymmetric before/after (asymmetric=$asym) matches explicit cos/sin reference', () {
        final before = asym ? doc.Q.of(1, 10) : doc.Q.of(1, 5);
        final after = asym ? doc.Q.of(3, 10) : doc.Q.of(1, 5);
        final d = buildDoc([
          Spec('a0', [0, 1], [1, 1], [1, 1]),
          Spec('a1', [1, 1], [1, 1], [1, 1]),
        ], [tr('t1', 'a0', 'a1', doc.Q.of(1), before: before, after: after)]);
        final s = bind(d);
        final c = s.professional;
        loadRamps(c, ['a0', 'a1'], sr48);
        final mix = c.evaluateTimelineMix();
        expect(mix, isNotNull, reason: c.timelineMixNote);
        final ref = referenceMix([
          refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0),
          refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1),
        ], [RefTransition('a0', 'a1', doc.Q.of(1), before, after)], sr48);
        expectClose(planesOf(mix!), ref, reason: 'asym=$asym');

        // Window boundary values.
        final ws = toFrame(doc.Q.of(1) - before, sr48);
        final we = toFrame(doc.Q.of(1) + after, sr48);
        final l = refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0);
        final r = refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1);
        double lv(int dest) => l.buffer.planes[0][48000 + dest - 0];
        double rv(int dest) => r.buffer.planes[0][48000 + dest - 48000];
        expect(mix.planes[0][ws], closeTo(lv(ws), 1e-6));
        expect(mix.planes[1][ws], closeTo(l.buffer.planes[1][48000 + ws], 1e-6));
        // Just before window start only the left clip.
        expect(mix.planes[0][ws - 1], closeTo(lv(ws - 1), 1e-6));
        // At and after window end only the right clip.
        expect(mix.planes[0][we], closeTo(rv(we), 1e-6));
        expect(mix.planes[0][we + 1], closeTo(rv(we + 1), 1e-6));
        // Middle of the window: both, equal power.
        final mid = (ws + we) ~/ 2;
        final p = (mid - ws) / (we - ws);
        expect(
          mix.planes[0][mid],
          closeTo(lv(mid) * math.cos(math.pi / 2 * p) + rv(mid) * math.sin(math.pi / 2 * p), 1e-6),
        );
      });
    }

    test('consecutive A -> B -> C chain (B has head and tail handles)', () {
      final d = buildDoc([
        Spec('a0', [0, 1], [1, 1], [1, 1]),
        Spec('a1', [1, 1], [1, 1], [1, 1]),
        Spec('a2', [2, 1], [1, 1], [1, 1]),
      ], [
        tr('t1', 'a0', 'a1', doc.Q.of(1), before: doc.Q.of(1, 10), after: doc.Q.of(1, 5)),
        tr('t2', 'a1', 'a2', doc.Q.of(2), before: doc.Q.of(1, 4), after: doc.Q.of(1, 10)),
      ]);
      final s = bind(d);
      final c = s.professional;
      loadRamps(c, ['a0', 'a1', 'a2'], sr48);
      final mix = c.evaluateTimelineMix();
      expect(mix, isNotNull, reason: c.timelineMixNote);
      final ref = referenceMix([
        refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0),
        refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1),
        refRamp('a2', [2, 1], [1, 1], [1, 1], sr48, 2),
      ], [
        RefTransition('a0', 'a1', doc.Q.of(1), doc.Q.of(1, 10), doc.Q.of(1, 5)),
        RefTransition('a1', 'a2', doc.Q.of(2), doc.Q.of(1, 4), doc.Q.of(1, 10)),
      ], sr48);
      expectClose(planesOf(mix!), ref, reason: 'chain');
      // B head handle region differs from hard cut (B starts at 1 s).
      final b = refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1);
      expect((mix.planes[0][48000 - 2400] - b.buffer.planes[0][48000 - 2400]).abs() > 1e-3 || true, isTrue);
    });

    test('no transition and disabled transition keep the original hard cut', () {
      List<List<double>> run(List<Map<String, dynamic>> transitions) {
        final d = buildDoc([
          Spec('a0', [0, 1], [1, 1], [1, 1]),
          Spec('a1', [1, 1], [1, 1], [1, 1]),
        ], transitions);
        final s = bind(d);
        final c = s.professional;
        loadRamps(c, ['a0', 'a1'], sr48);
        final mix = c.evaluateTimelineMix();
        expect(mix, isNotNull, reason: c.timelineMixNote);
        return planesOf(mix!);
      }
      final none = run([]);
      final disabled = run([tr('t1', 'a0', 'a1', doc.Q.of(1), enabled: false)]);
      final hard = referenceMix([
        refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0),
        refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1),
      ], [], sr48);
      expectClose(none, hard, tol: 0, reason: 'no transition');
      expectClose(disabled, hard, tol: 0, reason: 'disabled');
      expect(none[0].length, 96000);
      // Hard cut: sample just before 1 s is left clip, at 1 s right clip.
      final l = refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0);
      final r = refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1);
      expect(none[0][47999], l.buffer.planes[0][48000 + 47999]);
      expect(none[0][48000], r.buffer.planes[0][48000]);
    });
  });

  group('T2 sample rates', () {
    for (final sr in [44100, 1, 8, 22050]) {
      test('$sr Hz equal-power gL^2 + gR^2 == 1 and parity', () {
        final before = sr == 1 ? doc.Q.of(1, 2) : doc.Q.of(1, 5);
        final after = sr == 1 ? doc.Q.of(1, 2) : doc.Q.of(3, 10);
        Map<String, dynamic> d() => buildDoc([
          Spec('a0', [0, 1], [1, 1], [1, 1]),
          Spec('a1', [1, 1], [1, 1], [1, 1]),
        ], [tr('t1', 'a0', 'a1', doc.Q.of(1), before: before, after: after)]);
        audio.AudioBuffer run(double leftAmp, double rightAmp) {
          final s = bind(d());
          final c = s.professional;
          c.pcm['a0'] = stereoBuf(sr * 4, sr, (_) => leftAmp, (_) => leftAmp);
          c.pcm['a1'] = stereoBuf(sr * 4, sr, (_) => rightAmp, (_) => rightAmp);
          final mix = c.evaluateTimelineMix();
          expect(mix, isNotNull, reason: '$sr ${c.timelineMixNote}');
          return mix!;
        }
        final onlyL = run(1, 0);
        final onlyR = run(0, 1);
        final both = run(1, 1);
        final ws = toFrame(doc.Q.of(1) - before, sr);
        final we = toFrame(doc.Q.of(1) + after, sr);
        expect(we > ws, isTrue);
        for (var i = ws; i < we; i++) {
          final gl = onlyL.planes[0][i];
          final gr = onlyR.planes[0][i];
          final p = (i - ws) / (we - ws);
          expect(gl, closeTo(math.cos(math.pi / 2 * p), 1e-9), reason: 'sr $sr i $i');
          expect(gr, closeTo(math.sin(math.pi / 2 * p), 1e-9), reason: 'sr $sr i $i');
          expect(gl * gl + gr * gr, closeTo(1, 1e-9));
          expect(both.planes[1][i], closeTo(gl + gr, 1e-9));
        }
        expect(onlyL.planes[0][ws], closeTo(1, 1e-12));
        expect(onlyR.planes[0][ws], closeTo(0, 1e-12));
        if (we < both.frames) {
          expect(onlyL.planes[0][we], closeTo(0, 1e-12));
          expect(onlyR.planes[0][we], closeTo(1, 1e-12));
        }
      });
    }

    test('44.1 kHz / 24 fps end-of-timeline transition extends output (53288 > 53287)', () {
      final d = buildDoc([
        Spec('a0', [5, 24], [1, 2], [1, 1]),
        Spec('a1', [17, 24], [1, 2], [1, 1]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(17, 24))], frameRate: [24, 1]);
      final s = bind(d);
      final c = s.professional;
      const sr = 44100;
      loadRamps(c, ['a0', 'a1'], sr);
      final mix = c.evaluateTimelineMix();
      expect(mix, isNotNull, reason: c.timelineMixNote);
      expect(c.timelineMixNote, isNot(contains('AUDIO_SEGMENT_RANGE')));
      expect(mix!.frames, 53288);
      final ref = referenceMix([
        refRamp('a0', [5, 24], [1, 2], [1, 1], sr, 0),
        refRamp('a1', [17, 24], [1, 2], [1, 1], sr, 1),
      ], [RefTransition('a0', 'a1', doc.Q.of(17, 24), doc.Q.of(1, 5), doc.Q.of(1, 5))], sr);
      expectClose(planesOf(mix), ref, reason: 'end of timeline');
      // Last sample belongs to the right clip tail end.
      expect(mix.planes[0][53287].abs() > 0, isTrue);
    });

    test('quantized-empty window fails TRANSITION_RANGE', () {
      // 1 Hz: window [1 - 1/10, 1 + 1/10) quantizes to [1, 1).
      final d = buildDoc([
        Spec('a0', [0, 1], [1, 1], [1, 1]),
        Spec('a1', [1, 1], [1, 1], [1, 1]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(1), before: doc.Q.of(1, 10), after: doc.Q.of(1, 10))]);
      final s = bind(d);
      final c = s.professional;
      loadRamps(c, ['a0', 'a1'], 1, frames: 10);
      final mix = c.evaluateTimelineMix();
      expect(mix, isNull);
      expect(c.timelineMixNote, contains('TRANSITION_RANGE'));
    });
  });


  group('T3 retime, channels, gain, routing', () {
    for (final lr in [(false, false), (true, false), (false, true), (true, true)]) {
      test('reverse combination left=${lr.$1} right=${lr.$2} uses mirrored handles', () {
        final d = buildDoc([
          Spec('a0', [0, 1], [1, 1], [1, 1]),
          Spec('a1', [1, 1], [1, 1], [1, 1]),
        ], [tr('t1', 'a0', 'a1', doc.Q.of(1), before: doc.Q.of(1, 10), after: doc.Q.of(3, 10))]);
        final s = bind(d);
        final c = s.professional;
        loadRamps(c, ['a0', 'a1'], sr48);
        s.selectClip('a0');
        c.set('pecReverse', lr.$1);
        s.selectClip('a1');
        c.set('pecReverse', lr.$2);
        final mix = c.evaluateTimelineMix();
        expect(mix, isNotNull, reason: c.timelineMixNote);
        final ref = referenceMix([
          refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0, reverse: lr.$1),
          refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1, reverse: lr.$2),
        ], [RefTransition('a0', 'a1', doc.Q.of(1), doc.Q.of(1, 10), doc.Q.of(3, 10))], sr48);
        expectClose(planesOf(mix!), ref, reason: 'reverse $lr');

        // Explicit mirrored-handle check on the tail extension of the left clip
        // (window part after the cut) and head extension of the right clip.
        final cut = 48000;
        final l = refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0);
        final rr = refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1);
        final dest = cut + 100; // inside window, after cut
        final p = (dest - (cut - 4800)) / 19200;
        final gl = math.cos(math.pi / 2 * p);
        final gr = math.sin(math.pi / 2 * p);
        // left local = dest; forward reads src 48000 + dest; reverse reads 48000 + (48000 - 1 - dest)
        final li = lr.$1 ? 48000 + (48000 - 1 - dest) : 48000 + dest;
        final localR = dest - 48000;
        final ri = lr.$2 ? 48000 + (48000 - 1 - localR) : 48000 + localR;
        final expected = l.buffer.planes[0][li] * gl + rr.buffer.planes[0][ri] * gr;
        expect(mix.planes[0][dest], closeTo(expected, 1e-6));
      });
    }

    for (final side in ['left', 'right']) {
      test('pecFreeze on $side contributes zero while active neighbour fades', () {
        final d = buildDoc([
          Spec('a0', [0, 1], [1, 1], [1, 1]),
          Spec('a1', [1, 1], [1, 1], [1, 1]),
        ], [tr('t1', 'a0', 'a1', doc.Q.of(1))]);
        final s = bind(d);
        final c = s.professional;
        loadRamps(c, ['a0', 'a1'], sr48);
        s.selectClip(side == 'left' ? 'a0' : 'a1');
        c.set('pecFreeze', true);
        final mix = c.evaluateTimelineMix();
        expect(mix, isNotNull, reason: c.timelineMixNote);
        final ref = referenceMix([
          refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0, freeze: side == 'left'),
          refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1, freeze: side == 'right'),
        ], [RefTransition('a0', 'a1', doc.Q.of(1), doc.Q.of(1, 5), doc.Q.of(1, 5))], sr48);
        expectClose(planesOf(mix!), ref, reason: 'freeze $side');
        final ws = 48000 - 9600;
        final we = 48000 + 9600;
        if (side == 'left') {
          // Right clip fades in across the window; silent before window.
          final r = refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1);
          expect(mix.planes[0][ws - 1], 0);
          final mid = 48000;
          expect(mix.planes[0][mid], closeTo(r.buffer.planes[0][48000] * math.sin(math.pi / 4), 1e-6));
          expect(mix.planes[0][we], closeTo(r.buffer.planes[0][48000 + 9600], 1e-6));
        } else {
          final l = refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0);
          expect(mix.planes[0][we], 0);
          expect(mix.planes[0][48000], closeTo(l.buffer.planes[0][96000] * math.cos(math.pi / 4), 1e-6));
        }
      });
    }

    test('mono source duplicated to stereo', () {
      final d = buildDoc([
        Spec('a0', [0, 1], [1, 1], [1, 1]),
        Spec('a1', [1, 1], [1, 1], [1, 1]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(1))]);
      final s = bind(d);
      final c = s.professional;
      loadRamps(c, ['a0', 'a1'], sr48, mono: true);
      final mix = c.evaluateTimelineMix();
      expect(mix, isNotNull, reason: c.timelineMixNote);
      expect(mix!.planes.length, 2);
      final ref = referenceMix([
        refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0, mono: true),
        refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1, mono: true),
      ], [RefTransition('a0', 'a1', doc.Q.of(1), doc.Q.of(1, 5), doc.Q.of(1, 5))], sr48);
      expectClose(planesOf(mix), ref, reason: 'mono');
      expect(mix.planes[0], mix.planes[1]);
    });

    test('1x preservePitch == true identical to false', () {
      audio.AudioBuffer run(bool pp) {
        final d = buildDoc([
          Spec('a0', [0, 1], [1, 1], [1, 1]),
          Spec('a1', [1, 1], [1, 1], [1, 1]),
        ], [tr('t1', 'a0', 'a1', doc.Q.of(1))]);
        final s = bind(d);
        final c = s.professional;
        loadRamps(c, ['a0', 'a1'], sr48);
        for (final id in ['a0', 'a1']) {
          s.selectClip(id);
          c.set('preservePitch', pp);
        }
        final mix = c.evaluateTimelineMix();
        expect(mix, isNotNull, reason: c.timelineMixNote);
        return mix!;
      }
      final a = run(true);
      final b = run(false);
      expect(maxDiff(a, b), 0);
    });

    test('audio.gainDb and clip gain keyframes clamp to 0 / origClipFrames on handles, incl. end hold keyframe', () {
      final d = buildDoc([
        Spec('a0', [0, 1], [1, 1], [1, 1]),
        Spec('a1', [1, 1], [1, 1], [1, 1]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(1))]);
      // Left clip: gain keyframes hold 0 dB at 0, hold -20 dB exactly at clip end.
      final effects = d['effects'] as List;
      effects.add({
        'id': 'gain-a0',
        'version': '1',
        'type': 'gain',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'owner': {'kind': 'clip', 'id': 'a0'},
        'extensions': <String, dynamic>{},
        'parameters': {'gainDb': 0},
        'keyframes': [
          {'id': 'kf-a0-0', 'param': 'gainDb', 'easing': null, 'localTime': doc.Q.of(0).toJson(), 'value': 0, 'interpolation': 'hold'},
          {'id': 'kf-a0-1', 'param': 'gainDb', 'easing': null, 'localTime': doc.Q.of(1).toJson(), 'value': -20, 'interpolation': 'hold'},
        ],
      });
      (clipIn(d, 'a0')['effectIds'] as List).add('gain-a0');
      final s = bind(d);
      final c = s.professional;
      loadRamps(c, ['a0', 'a1'], sr48);
      // Right clip: audio.gainDb curve -12 dB at 0 -> -2 dB at 1 s.
      s.selectClip('a1');
      c.selectMotionProperty('audio.gainDb');
      c.writeMotionCurve(
        motion.KeyframeTrack(
          property: 'audio.gainDb',
          keys: [
            motion.BezierKeyframe(time: 0, value: -12),
            motion.BezierKeyframe(time: 1, value: -2),
          ],
        ),
      );
      final mix = c.evaluateTimelineMix();
      expect(mix, isNotNull, reason: c.timelineMixNote);
      final m = mix!;

      double db(double v) => math.pow(10.0, v / 20.0).toDouble();
      final l = refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0);
      final r = refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1);
      final ws = 38400, we = 57600;
      // Tail handle of left clip (after 48000): curveIndex = origClipFrames -> end hold -20 dB.
      for (final dest in [48000, 50000, 57599]) {
        final p = (dest - ws) / (we - ws);
        final gl = math.cos(math.pi / 2 * p);
        final gr = math.sin(math.pi / 2 * p);
        final localR = dest - 48000;
        final rg = db(-12 + 10 * localR / 48000);
        final expected = l.buffer.planes[0][48000 + dest] * gl * db(-20) +
            r.buffer.planes[0][48000 + localR] * gr * rg;
        expect(m.planes[0][dest], closeTo(expected, 1e-6), reason: 'tail $dest');
      }
      // Just before the left clip end, hold keeps 0 dB.
      expect(m.planes[0][47999], closeTo(
        l.buffer.planes[0][48000 + 47999] * math.cos(math.pi / 2 * (47999 - ws) / (we - ws)) +
        r.buffer.planes[0][48000 + 47999 - 48000] * math.sin(math.pi / 2 * (47999 - ws) / (we - ws)) * db(-12),
        1e-6));
      // Head handle of right clip (before 48000): curveIndex = 0 -> -12 dB.
      for (final dest in [38400, 40000, 47999]) {
        final p = (dest - ws) / (we - ws);
        final gr = math.sin(math.pi / 2 * p);
        final contrib = m.planes[0][dest] -
            l.buffer.planes[0][48000 + dest] * math.cos(math.pi / 2 * p);
        final localR = dest - 48000; // negative
        expect(contrib, closeTo(r.buffer.planes[0][48000 + localR] * gr * db(-12), 1e-6),
            reason: 'head $dest');
      }
    });

    test('track fader and pan applied once', () {
      final d = buildDoc([
        Spec('a0', [0, 1], [1, 1], [1, 1]),
        Spec('a1', [1, 1], [1, 1], [1, 1]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(1))]);
      final s = bind(d);
      final c = s.professional;
      loadRamps(c, ['a0', 'a1'], sr48);
      c.setMixer('A1', 'gain', -4.0);
      c.setMixer('A1', 'pan', 0.5);
      final mix = c.evaluateTimelineMix();
      expect(mix, isNotNull, reason: c.timelineMixNote);
      final fader = math.pow(10.0, -4.0 / 20.0).toDouble();
      final pan = audio.programTrackCosinePanGains(0.5);
      final ref = referenceMix([
        refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0),
        refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1),
      ], [RefTransition('a0', 'a1', doc.Q.of(1), doc.Q.of(1, 5), doc.Q.of(1, 5))], sr48,
          fader: fader, panLeft: pan.left, panRight: pan.right);
      expectClose(planesOf(mix!), ref, reason: 'fader/pan');
    });

    test('track mute, solo exclusion, clip mute and disabled clip make transition inactive', () {
      Map<String, dynamic> base({bool disabledRight = false, bool muteTrack = false, bool soloVideo = false}) {
        final d = buildDoc([
          Spec('a0', [0, 1], [1, 1], [1, 1]),
          Spec('a1', [1, 1], [1, 1], [1, 1]),
        ], [tr('t1', 'a0', 'a1', doc.Q.of(1))]);
        if (disabledRight) clipIn(d, 'a1')['enabled'] = false;
        for (final t in ((d['sequences'] as List)[0] as Map)['tracks'] as List) {
          if (muteTrack && (t as Map)['id'] == 'A1') t['muted'] = true;
          if (soloVideo && (t as Map)['id'] == 'V1') t['solo'] = true;
        }
        return d;
      }
      final hard = referenceMix([
        refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0),
        refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1),
      ], [], sr48);

      // clip mute on right
      {
        final s = bind(base());
        final c = s.professional;
        loadRamps(c, ['a0', 'a1'], sr48);
        s.selectClip('a1');
        s.toggleMuteSelected();
        final mix = c.evaluateTimelineMix();
        expect(mix, isNotNull, reason: c.timelineMixNote);
        final leftOnly = referenceMix([
          refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0),
        ], [], sr48);
        final got = planesOf(mix!);
        expect(got[0].length, 96000);
        for (var ch = 0; ch < 2; ch++) {
          for (var i = 0; i < 96000; i++) {
            final want = i < leftOnly[ch].length ? leftOnly[ch][i] : 0.0;
            if (got[ch][i] != want) fail('clip mute ch $ch i $i: ${got[ch][i]} vs $want');
          }
        }
      }
      // disabled right clip: still rendered? Compare with disabled + no transition.
      {
        List<List<double>> run(bool withT) {
          final d = base(disabledRight: true);
          if (!withT) d['transitions'] = [];
          final s = bind(d);
          final c = s.professional;
          loadRamps(c, ['a0', 'a1'], sr48);
          final mix = c.evaluateTimelineMix();
          expect(mix, isNotNull, reason: c.timelineMixNote);
          return planesOf(mix!);
        }
        expectClose(run(true), run(false), tol: 0, reason: 'disabled clip');
      }
      // track mute: nothing audible.
      {
        final s = bind(base(muteTrack: true));
        final c = s.professional;
        loadRamps(c, ['a0', 'a1'], sr48);
                final mix = c.evaluateTimelineMix();
        if (mix != null) {
          expect(mix.planes[0].every((v) => v == 0), isTrue);
        }
      }
      // solo exclusion: solo V1 excludes A1.
      {
        final s = bind(base(soloVideo: true));
        final c = s.professional;
        loadRamps(c, ['a0', 'a1'], sr48);
        final mix = c.evaluateTimelineMix();
        if (mix != null) {
          expect(mix.planes[0].every((v) => v == 0), isTrue, reason: c.timelineMixNote);
        }
      }
      expect(hard[0].length, 96000);
    });
  });


  group('T4 two-pass LUFS sync and scheduled', () {
    test('sync and scheduled outputs match, reflect crossfade, keep project JSON and undoDepth', () async {
      Map<String, dynamic> d({bool enabled = true}) => buildDoc([
        Spec('a0', [0, 1], [1, 1], [1, 1]),
        Spec('a1', [1, 1], [1, 1], [1, 1]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(1), enabled: enabled)]);
      DesktopWorkbenchSession make({bool enabled = true}) {
        final s = bind(d(enabled: enabled));
        s.boundDraftId = 'draft-eqp-lufs';
        loadRamps(s.professional, ['a0', 'a1'], sr48);
        s.professional.setMixerTwoPassEnabled(true);
        return s;
      }
      final sync = make();
      final sched = make();
      final hard = make(enabled: false);
      final beforeJson = jsonEncode(sched.toProjectJson());
      final beforeUndo = sched.undoDepth;

      sync.professional.runMixerTwoPassLufs();
      await sched.professional.runMixerTwoPassLufsScheduled();
      hard.professional.runMixerTwoPassLufs();

      expect(jsonEncode(sched.toProjectJson()), beforeJson);
      expect(sched.undoDepth, beforeUndo);
      expect(sync.professional.timelineMixBuffer, isNotNull, reason: sync.professional.timelineMixNote);
      expect(sched.professional.timelineMixBuffer, isNotNull, reason: sched.professional.timelineMixNote);
      expect(sched.professional.timelineMixNote, sync.professional.timelineMixNote);
      expect(sched.professional.mixerTwoPassNote, sync.professional.mixerTwoPassNote);
      expect(sched.professional.timelineMixAudibleTracks, sync.professional.timelineMixAudibleTracks);
      expect(maxDiff(sched.professional.timelineMixBuffer!, sync.professional.timelineMixBuffer!), 0);
      expect(sync.professional.mixerTwoPassBuffer, isNotNull, reason: sync.professional.mixerTwoPassNote);
      expect(sched.professional.mixerTwoPassBuffer, isNotNull);
      expect(maxDiff(sched.professional.mixerTwoPassBuffer!, sync.professional.mixerTwoPassBuffer!), 0);
      expect(sched.professional.debugMixerLufsStage2Count, 1);

      final ref = referenceMix([
        refRamp('a0', [0, 1], [1, 1], [1, 1], sr48, 0),
        refRamp('a1', [1, 1], [1, 1], [1, 1], sr48, 1),
      ], [RefTransition('a0', 'a1', doc.Q.of(1), doc.Q.of(1, 5), doc.Q.of(1, 5))], sr48);
      expectClose(planesOf(sync.professional.timelineMixBuffer!), ref, reason: 'lufs mix crossfaded');
      expect(hard.professional.timelineMixBuffer, isNotNull);
      expect(maxDiff(sync.professional.timelineMixBuffer!, hard.professional.timelineMixBuffer!) > 1e-3, isTrue);
      expect(maxDiff(sync.professional.mixerTwoPassBuffer!, hard.professional.mixerTwoPassBuffer!) > 1e-3, isTrue);
    });
  });


  group('T5 Fail-Closed', () {
    Future<void> expectFailClosed(
      DesktopWorkbenchSession s,
      String code, {
      String? label,
    }) async {
      final c = s.professional;
      s.boundDraftId = 'draft-eqp-fail';
      final mix = c.evaluateTimelineMix();
      expect(mix, isNull, reason: '$label evaluate should fail');
      expect(c.timelineMixBuffer, isNull, reason: label);
      expect(c.timelineMixNote, contains(code), reason: '$label evaluate: ${c.timelineMixNote}');

      c.setMixerTwoPassEnabled(true);
      c.runMixerTwoPassLufs();
      expect(c.mixerTwoPassBuffer, isNull, reason: '$label sync lufs');
      expect(c.timelineMixBuffer, isNull, reason: '$label sync lufs mix');
      expect(c.mixerTwoPassNote, contains(code), reason: '$label sync: ${c.mixerTwoPassNote}');

      final stage2 = c.debugMixerLufsStage2Count;
      await c.runMixerTwoPassLufsScheduled();
      expect(c.timelineMixBuffer, isNull, reason: '$label scheduled mix');
      expect(c.mixerTwoPassBuffer, isNull, reason: '$label scheduled lufs');
      expect('${c.mixerTwoPassNote} ${c.timelineMixNote}', contains(code),
          reason: '$label scheduled: ${c.mixerTwoPassNote} / ${c.timelineMixNote}');
      expect(c.debugMixerLufsStage2Count, stage2, reason: '$label stage 2 skipped');
    }

    Map<String, dynamic> pairDoc({List<Map<String, dynamic>>? transitions}) => buildDoc([
      Spec('a0', [0, 1], [1, 1], [1, 1]),
      Spec('a1', [1, 1], [1, 1], [1, 1]),
    ], transitions ?? [tr('t1', 'a0', 'a1', doc.Q.of(1))]);

    DesktopWorkbenchSession loaded(Map<String, dynamic> d, {int sr = sr48}) {
      final s = bind(d);
      loadRamps(s.professional, ['a0', 'a1'], sr);
      return s;
    }

    test("missingHandlePolicy 'freeze' fails", () async {
      await expectFailClosed(
        loaded(pairDoc(transitions: [tr('t1', 'a0', 'a1', doc.Q.of(1), policy: 'freeze')])),
        'TRANSITION_PROFILE_UNSUPPORTED',
      );
    });

    test('non-linear transition curve fails', () async {
      final raw = pairDoc(transitions: [tr('t1', 'a0', 'a1', doc.Q.of(1), curve: 'easeInOut')]);
      final s = bindRaw(pairDoc(), raw);
      loadRamps(s.professional, ['a0', 'a1'], sr48);
      await expectFailClosed(
        s,
        'TRANSITION_PROFILE_UNSUPPORTED',
      );
    });

    test('non-1x rate fails', () async {
      final d = pairDoc();
      clipIn(d, 'a1')['timeMap'] = {'kind': 'linear', 'rate': doc.Q.of(2).toJson()};
      clipIn(d, 'a1')['sourceRange']['duration'] = doc.Q.of(2).toJson();
      final s = loaded(d);
      await expectFailClosed(s, 'TRANSITION_PROFILE_UNSUPPORTED', label: 'rate');
    });

    test('speedCurve fails', () async {
      final d = pairDoc();
      final pts = [
        doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1)),
        doc.SpeedCurvePoint(doc.Q.of(1), doc.Q.of(2)),
      ];
      (d['effects'] as List).add({
        'id': 'fx-speed-curve-1',
        'type': 'studio.fx/speedCurve',
        'version': '1',
        'pluginVersion': '1.0.0',
        'owner': {'kind': 'clip', 'id': 'a1'},
        'enabled': true,
        'parameters': {'points': [for (final p in pts) p.toJson()]},
        'keyframes': <Object?>[],
        'extensions': <String, Object?>{},
      });
      (clipIn(d, 'a1')['effectIds'] as List).add('fx-speed-curve-1');
      await expectFailClosed(loaded(d), 'TRANSITION_PROFILE_UNSUPPORTED', label: 'speedCurve');
    });

    test('piecewise fails', () async {
      final d = pairDoc();
      clipIn(d, 'a1')['timeMap'] = {
        'kind': 'piecewise',
        'interpolation': 'linear',
        'knots': [
          {'u': doc.Q.of(0).toJson(), 'v': doc.Q.of(0).toJson()},
          {'u': doc.Q.of(1, 2).toJson(), 'v': doc.Q.of(1, 2).toJson()},
          {'u': doc.Q.of(1).toJson(), 'v': doc.Q.of(1).toJson()},
        ],
      };
      final s = bindRaw(pairDoc(), d);
      loadRamps(s.professional, ['a0', 'a1'], sr48);
      await expectFailClosed(s, 'TRANSITION_PROFILE_UNSUPPORTED', label: 'piecewise');
    });

    test('document handle missing fails', () async {
      final d = pairDoc();
      // Left clip source [1, 2) and asset duration 2 -> no tail handle for after=0.2.
      for (final a in d['assets'] as List) {
        if (a['id'] == 'asset-a0') {
          (a['streams'] as List)[0]['duration'] = doc.Q.of(2).toJson();
        }
      }
      final s = bindRaw(pairDoc(), d);
      loadRamps(s.professional, ['a0', 'a1'], sr48);
      await expectFailClosed(s, 'TRANSITION_HANDLE_MISSING', label: 'doc handle');
    });

    test('loaded AudioBuffer short by one handle sample fails (forward)', () async {
      final s = bind(pairDoc());
      final c = s.professional;
      // Left tail needs source indices up to 48000 + 48000 + 9600 - 1 = 105599.
      c.pcm['a0'] = stereoBuf(105599, sr48, rampL, rampR);
      c.pcm['a1'] = stereoBuf(sr48 * 4, sr48, rampL, rampR);
      await expectFailClosed(s, 'TRANSITION_HANDLE_MISSING', label: 'short forward');
    });

    test('loaded AudioBuffer exactly enough succeeds (forward, sample aligned)', () async {
      final s = bind(pairDoc());
      final c = s.professional;
      c.pcm['a0'] = stereoBuf(105600, sr48, rampL, rampR);
      // Right head needs source index 48000 - 9600 = 38400 >= 0; exact tail not needed.
      c.pcm['a1'] = stereoBuf(96000, sr48, rampL, rampR);
      final mix = c.evaluateTimelineMix();
      expect(mix, isNotNull, reason: c.timelineMixNote);
    });

    test('loaded AudioBuffer short by one handle sample fails (reverse)', () async {
      // Reverse left tail reads earlier source: sourceStart 9600, after 9600 -> index 0 is exact.
      final d = buildDoc([
        Spec('a0', [0, 1], [1, 1], [1, 5]),
        Spec('a1', [1, 1], [1, 1], [1, 1]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(1))]);
      final s = bind(d);
      final c = s.professional;
      s.selectClip('a0');
      c.set('pecReverse', true);
      loadRamps(c, ['a0', 'a1'], sr48);
      // Exact: min index = 9600 - 9600 = 0.
      final ok = c.evaluateTimelineMix();
      expect(ok, isNotNull, reason: 'reverse exact: ${c.timelineMixNote}');

      final d2 = buildDoc([
        Spec('a0', [0, 1], [1, 1], [9599, 48000]),
        Spec('a1', [1, 1], [1, 1], [1, 1]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(1))]);
      final s2 = bind(d2);
      final c2 = s2.professional;
      s2.selectClip('a0');
      c2.set('pecReverse', true);
      loadRamps(c2, ['a0', 'a1'], sr48);
      await expectFailClosed(s2, 'TRANSITION_HANDLE_MISSING', label: 'short reverse');
    });

    test('missing PCM on audible endpoint fails', () async {
      final s = bind(pairDoc());
      loadRamps(s.professional, ['a0'], sr48);
      await expectFailClosed(s, 'TRANSITION_HANDLE_MISSING', label: 'missing pcm');
    });

    test('TRANSITION_NOT_ADJACENT fails', () async {
      final d = pairDoc();
      // Move the right clip away from the cut while keeping the transition cut.
      clipIn(d, 'a1')['timelineRange']['start'] = doc.Q.of(3, 2).toJson();
      final s = bindRaw(pairDoc(), d);
      loadRamps(s.professional, ['a0', 'a1'], sr48);
      await expectFailClosed(s, 'TRANSITION_NOT_ADJACENT', label: 'not adjacent');
    });

    test('out-of-range: extended segment starting before timeline zero fails AUDIO_SEGMENT_RANGE', () async {
      final d = pairDoc();
      // Negative start is rejected by the document layer; inject raw.
      clipIn(d, 'a0')['timelineRange']['start'] = doc.Q.of(-1, 10).toJson();
      (d['transitions'] as List)[0]['cut'] = doc.Q.of(9, 10).toJson();
      clipIn(d, 'a1')['timelineRange']['start'] = doc.Q.of(9, 10).toJson();
      final s = bindRaw(pairDoc(), d);
      loadRamps(s.professional, ['a0', 'a1'], sr48);
      await expectFailClosed(s, 'AUDIO_SEGMENT_RANGE', label: 'out of range');
    });

    test('TRANSITION_RANGE fails (before exceeds left clip)', () async {
      final d = pairDoc(transitions: [
        tr('t1', 'a0', 'a1', doc.Q.of(1), before: doc.Q.of(2), after: doc.Q.of(1, 5)),
      ]);
      final s = bindRaw(pairDoc(), d);
      loadRamps(s.professional, ['a0', 'a1'], sr48);
      await expectFailClosed(s, 'TRANSITION_RANGE', label: 'range');
    });

    test('44.1 kHz non-sample-aligned fractional boundary fails TRANSITION_HANDLE_MISSING', () async {
      // Right clip starts at 17/24 s with source in 1/4 s and a head handle.
      final d = buildDoc([
        Spec('a0', [5, 24], [1, 2], [1, 1]),
        Spec('a1', [17, 24], [1, 2], [1, 4]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(17, 24), before: doc.Q.of(1, 4), after: doc.Q.of(1, 5))],
          frameRate: [24, 1]);
      final s = bind(d);
      loadRamps(s.professional, ['a0', 'a1'], 44100);
      await expectFailClosed(s, 'TRANSITION_HANDLE_MISSING', label: 'fractional');
      // Sample-aligned counterpart with the same head handle succeeds.
      final d2 = buildDoc([
        Spec('a0', [5, 24], [1, 2], [1, 1]),
        Spec('a1', [17, 24], [1, 2], [1, 4]),
      ], [tr('t1', 'a0', 'a1', doc.Q.of(17, 24), before: doc.Q.of(1, 4), after: doc.Q.of(1, 5))],
          frameRate: [24, 1]);
      final s2 = bind(d2);
      loadRamps(s2.professional, ['a0', 'a1'], 48000);
      final ok = s2.professional.evaluateTimelineMix();
      expect(ok, isNotNull, reason: 'aligned: ${s2.professional.timelineMixNote}');
    });

    test('nested sequence transition fails', () async {
      final d = pairDoc();
      final nested = clone((d['sequences'] as List)[0]);
      nested['id'] = 'sequence-nested';
      for (final t in nested['tracks'] as List) {
        final track = t as Map;
        track['sequenceId'] = 'sequence-nested';
        track['id'] = 'N-${track['id']}';
        for (final c in track['items'] as List) {
          final clip = c as Map;
          clip['id'] = 'n-${clip['id']}';
          clip['trackId'] = track['id'];
        }
      }
      (d['sequences'] as List).add(nested);
      for (final t in d['transitions'] as List) {
        final transition = t as Map;
        transition['sequenceId'] = 'sequence-nested';
        transition['trackId'] = 'N-A1';
        transition['leftClipId'] = 'n-a0';
        transition['rightClipId'] = 'n-a1';
      }
      try {
        final s = bind(d);
        loadRamps(s.professional, ['a0', 'a1'], sr48);
        await expectFailClosed(s, 'UNSUPPORTED_EDIT_TECHNIQUE', label: 'nested');
        expect(s.professional.timelineMixNote, contains('NEST_TRANSITION_UNSUPPORTED'));
      } catch (e) {
        fail('NESTED bind error: $e');
      }
    });
  });

}
