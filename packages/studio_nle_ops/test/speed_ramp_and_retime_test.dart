import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  var previous = -1;
  for (final key in keys) {
    final token = '"$key"';
    final index = encoded.indexOf(token);
    expect(index, greaterThan(-1), reason: 'missing key $key in $encoded');
    expect(index, greaterThan(previous), reason: 'key order broke at $key');
    previous = index;
  }
}

Map<String, Object?> decodeMap(String encoded) {
  return jsonDecode(encoded) as Map<String, Object?>;
}

void expectInverse(
  SpeedRampCurve curve,
  double sourceSec, {
  double eps = 1e-9,
}) {
  final output = curve.sourceToOutputTime(sourceSec);
  final recovered = curve.outputToSourceTime(output);
  expect(
    recovered,
    closeTo(sourceSec, eps),
    reason:
        'inverse failed at source=$sourceSec output=$output recovered=$recovered',
  );
}

SpeedRampRetimeSpec constantSpec({
  double durationSec = 2.0,
  double fps = 30,
  double speed = 1.0,
  RetimeFrameInterpMode interpMode = RetimeFrameInterpMode.nearest,
  bool keepAudioPitch = true,
  List<FreezeFrameSegment> freezeSegments = const [],
  List<ReverseSegment> reverseSegments = const [],
}) {
  return SpeedRampRetimeSpec.seconds(
    sourceDurationSec: durationSec,
    sourceFps: fps,
    targetFps: fps,
    curve: SpeedRampCurve.constant(speed),
    interpMode: interpMode,
    keepAudioPitch: keepAudioPitch,
    freezeSegments: freezeSegments,
    reverseSegments: reverseSegments,
  );
}

void main() {
  const planner = SpeedRampRetimePlanner();

  group('RetimeFrameInterpMode', () {
    test('maps nearest, frameBlend and opticalFlow to FFmpeg 7.1.5 filters', () {
      expect(RetimeFrameInterpMode.nearest.interpolateFilter(30), 'fps=30.0');
      expect(
        RetimeFrameInterpMode.frameBlend.interpolateFilter(30),
        'minterpolate=fps=30.0:mi_mode=blend',
      );
      expect(
        RetimeFrameInterpMode.opticalFlow.interpolateFilter(30),
        'minterpolate=fps=30.0:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1',
      );
    });

    test('parses wire names and rejects unknown values', () {
      expect(
        RetimeFrameInterpMode.fromWire('opticalFlow'),
        RetimeFrameInterpMode.opticalFlow,
      );
      expect(
        () => RetimeFrameInterpMode.fromWire('motion'),
        throwsArgumentError,
      );
    });
  });

  group('SpeedRampPoint', () {
    test('accepts the 0.05..64.0 bounds and seconds constructor', () {
      final low = SpeedRampPoint(sourceTimeUs: 0, speed: 0.05);
      final high = SpeedRampPoint.seconds(sourceTimeSec: 1.5, speed: 64);
      expect(low.speed, 0.05);
      expect(high.sourceTimeUs, 1500000);
      expect(high.interpolation, SpeedRampInterpolation.linear);
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final point = SpeedRampPoint(
        sourceTimeUs: 250000,
        speed: 1.5,
        interpolation: SpeedRampInterpolation.easeInOut,
      );
      final encoded = point.toCanonicalJson();
      expectKeyOrder(encoded, SpeedRampPoint.jsonKeys);
      final restored = SpeedRampPoint.fromJson(decodeMap(encoded));
      expect(restored, point);
      expect(restored.toCanonicalJson(), encoded);
      expect(point.toCanonicalJson(), point.toCanonicalJson());
    });

    test('rejects non-finite, out-of-range and negative times', () {
      expect(
        () => SpeedRampPoint(sourceTimeUs: -1, speed: 1),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampPoint(sourceTimeUs: 0, speed: 0.049),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampPoint(sourceTimeUs: 0, speed: 64.01),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampPoint(sourceTimeUs: 0, speed: double.nan),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampPoint(sourceTimeUs: 0, speed: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampPoint.seconds(sourceTimeSec: -0.1, speed: 1),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampInterpolation.fromWire('cubic'),
        throwsArgumentError,
      );
    });
  });

  group('SpeedRampCurve', () {
    test('constant 0.5x and 2.0x integrals and inverses are exact', () {
      final slow = SpeedRampCurve.constant(0.5);
      final fast = SpeedRampCurve.constant(2.0);
      expect(slow.sourceToOutputTime(2.0), closeTo(4.0, 1e-12));
      expect(fast.sourceToOutputTime(2.0), closeTo(1.0, 1e-12));
      expect(slow.outputDurationUs(2000000), 4000000);
      expect(fast.outputDurationUs(2000000), 1000000);
      expect(slow.averageSpeed(2.0), closeTo(0.5, 1e-12));
      expect(fast.averageSpeed(2.0), closeTo(2.0, 1e-12));
      expect(slow.isConstantSpeed, isTrue);
      expect(fast.constantSpeed, 2.0);
      expectInverse(slow, 0);
      expectInverse(slow, 2);
      expectInverse(fast, 1.25);
    });

    test('linear ramp uses the closed-form ln integral', () {
      final curve = SpeedRampCurve(
        points: [
          SpeedRampPoint(sourceTimeUs: 0, speed: 1.0),
          SpeedRampPoint(sourceTimeUs: 1000000, speed: 2.0),
        ],
      );
      final expected = math.log(2.0);
      expect(curve.sourceToOutputTime(1.0), closeTo(expected, 1e-12));
      expect(curve.isConstantSpeed, isFalse);
      expectInverse(curve, 0.0);
      expectInverse(curve, 0.25);
      expectInverse(curve, 0.5);
      expectInverse(curve, 1.0);
      // Midpoint of a 1→2 linear ramp is v=1.5; t = ln(1.5).
      expect(curve.sourceToOutputTime(0.5), closeTo(math.log(1.5), 1e-12));
    });

    test('nearly-equal speeds degenerate to Δs / v0 without blowing up', () {
      final curve = SpeedRampCurve(
        points: [
          SpeedRampPoint(sourceTimeUs: 0, speed: 1.0),
          SpeedRampPoint(sourceTimeUs: 1000000, speed: 1.0 + 1e-16),
        ],
      );
      expect(curve.sourceToOutputTime(1.0), closeTo(1.0, 1e-9));
      expectInverse(curve, 0.7, eps: 1e-8);
    });

    test('step interpolation holds the left rate', () {
      final curve = SpeedRampCurve(
        points: [
          SpeedRampPoint(
            sourceTimeUs: 0,
            speed: 1.0,
            interpolation: SpeedRampInterpolation.step,
          ),
          SpeedRampPoint(sourceTimeUs: 1000000, speed: 2.0),
        ],
      );
      expect(curve.sourceToOutputTime(1.0), closeTo(1.0, 1e-12));
      expect(curve.sourceToOutputTime(0.4), closeTo(0.4, 1e-12));
      expectInverse(curve, 0.4);
      expectInverse(curve, 1.0);
    });

    test('easeInOut is strictly monotonic and invertible', () {
      final curve = SpeedRampCurve(
        points: [
          SpeedRampPoint(
            sourceTimeUs: 0,
            speed: 1.0,
            interpolation: SpeedRampInterpolation.easeInOut,
          ),
          SpeedRampPoint(sourceTimeUs: 2000000, speed: 2.0),
        ],
      );
      var previous = 0.0;
      for (var i = 1; i <= 20; i++) {
        final source = i / 10.0;
        final output = curve.sourceToOutputTime(source);
        expect(output, greaterThan(previous));
        expectInverse(curve, source, eps: 1e-8);
        previous = output;
      }
      // Bounded by the constant-speed extremes 2s/2=1s and 2s/1=2s.
      expect(curve.sourceToOutputTime(2.0), greaterThan(1.0));
      expect(curve.sourceToOutputTime(2.0), lessThan(2.0));
    });

    test('prefix, suffix and multi-point curves stay monotonic', () {
      final curve = SpeedRampCurve(
        points: [
          SpeedRampPoint.seconds(sourceTimeSec: 0.5, speed: 1.0),
          SpeedRampPoint.seconds(sourceTimeSec: 1.5, speed: 2.0),
        ],
      );
      // [0, 0.5] holds 1.0; (0.5, 1.5] ramps 1→2; (1.5, …] holds 2.0.
      expect(curve.sourceToOutputTime(0.5), closeTo(0.5, 1e-12));
      expect(
        curve.sourceToOutputTime(1.5),
        closeTo(0.5 + math.log(2.0), 1e-12),
      );
      expect(
        curve.sourceToOutputTime(2.5),
        closeTo(0.5 + math.log(2.0) + 0.5, 1e-12),
      );
      expectInverse(curve, 0.25);
      expectInverse(curve, 1.0);
      expectInverse(curve, 2.5);
    });

    test('rejects an empty or non-increasing point list', () {
      expect(() => SpeedRampCurve(points: const []), throwsArgumentError);
      expect(
        () => SpeedRampCurve(
          points: [
            SpeedRampPoint(sourceTimeUs: 1000, speed: 1),
            SpeedRampPoint(sourceTimeUs: 1000, speed: 2),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampCurve(
          points: [
            SpeedRampPoint(sourceTimeUs: 2000, speed: 1),
            SpeedRampPoint(sourceTimeUs: 1000, speed: 2),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final curve = SpeedRampCurve(
        points: [
          SpeedRampPoint(sourceTimeUs: 0, speed: 0.5),
          SpeedRampPoint(
            sourceTimeUs: 1000000,
            speed: 1.25,
            interpolation: SpeedRampInterpolation.easeInOut,
          ),
        ],
      );
      final encoded = curve.toCanonicalJson();
      expectKeyOrder(encoded, SpeedRampCurve.jsonKeys);
      final restored = SpeedRampCurve.fromJson(decodeMap(encoded));
      expect(restored, curve);
      expect(restored.toCanonicalJson(), encoded);
    });
  });

  group('FreezeFrameSegment and ReverseSegment', () {
    test('accept legal values and round-trip JSON', () {
      final freeze = FreezeFrameSegment.seconds(
        sourceTimeSec: 1.0,
        holdDurationSec: 0.5,
      );
      expect(freeze.sourceTimeUs, 1000000);
      expect(freeze.holdDurationUs, 500000);
      expect(freeze.muteAudio, isTrue);
      final freezeJson = freeze.toCanonicalJson();
      expectKeyOrder(freezeJson, FreezeFrameSegment.jsonKeys);
      expect(FreezeFrameSegment.fromJson(decodeMap(freezeJson)), freeze);
      expect(
        FreezeFrameSegment.fromJson(decodeMap(freezeJson)).toCanonicalJson(),
        freezeJson,
      );

      final reverse = ReverseSegment(
        sourceStartUs: 0,
        sourceEndUs: 2000000,
        reverseAudio: false,
      );
      final reverseJson = reverse.toCanonicalJson();
      expectKeyOrder(reverseJson, ReverseSegment.jsonKeys);
      expect(ReverseSegment.fromJson(decodeMap(reverseJson)), reverse);
    });

    test('rejects illegal holds, ranges and overlaps at the spec layer', () {
      expect(
        () => FreezeFrameSegment(sourceTimeUs: 0, holdDurationUs: 0),
        throwsArgumentError,
      );
      expect(
        () => FreezeFrameSegment(sourceTimeUs: -1, holdDurationUs: 10),
        throwsArgumentError,
      );
      expect(
        () => ReverseSegment(sourceStartUs: 10, sourceEndUs: 10),
        throwsArgumentError,
      );
      expect(
        () => ReverseSegment(sourceStartUs: 20, sourceEndUs: 10),
        throwsArgumentError,
      );
      expect(
        () => constantSpec(
          freezeSegments: [
            FreezeFrameSegment(sourceTimeUs: 2000001, holdDurationUs: 1000),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => constantSpec(
          reverseSegments: [
            ReverseSegment(sourceStartUs: 0, sourceEndUs: 2000001),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => constantSpec(
          reverseSegments: [
            ReverseSegment(sourceStartUs: 0, sourceEndUs: 1500000),
            ReverseSegment(sourceStartUs: 1000000, sourceEndUs: 2000000),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('allows touching reverse ranges and in-range freezes', () {
      final spec = constantSpec(
        freezeSegments: [
          FreezeFrameSegment(sourceTimeUs: 0, holdDurationUs: 100000),
          FreezeFrameSegment(sourceTimeUs: 2000000, holdDurationUs: 200000),
        ],
        reverseSegments: [
          ReverseSegment(sourceStartUs: 0, sourceEndUs: 1000000),
          ReverseSegment(sourceStartUs: 1000000, sourceEndUs: 2000000),
        ],
      );
      expect(spec.outputDurationUs, 2000000 + 100000 + 200000);
    });
  });

  group('AtempoChain', () {
    test('splits rates into [0.5, 2.0] factors whose product matches', () {
      final cases = <double, List<double>>{
        1.0: [],
        0.5: [0.5],
        2.0: [2.0],
        0.25: [0.5, 0.5],
        4.0: [2.0, 2.0],
        8.0: [2.0, 2.0, 2.0],
        0.125: [0.5, 0.5, 0.5],
        3.0: [2.0, 1.5],
        0.3: [0.5, 0.6],
        0.05: [0.5, 0.5, 0.5, 0.5, 0.8],
      };
      cases.forEach((speed, expected) {
        final factors = AtempoChain.split(speed);
        expect(factors, expected, reason: 'speed $speed');
        if (factors.isEmpty) {
          expect(AtempoChain.compile(speed), 'anull');
        } else {
          var product = 1.0;
          for (final factor in factors) {
            expect(factor, inInclusiveRange(0.5, 2.0));
            product *= factor;
          }
          expect(product, closeTo(speed, AtempoChain.productTolerance));
          expect(
            AtempoChain.compile(speed),
            factors
                .map(
                  (f) =>
                      'atempo=${f == f.roundToDouble() ? f.toStringAsFixed(1) : f}',
                )
                .join(','),
          );
        }
      });
      expect(AtempoChain.compile(0.25), 'atempo=0.5,atempo=0.5');
      expect(AtempoChain.compile(4.0), 'atempo=2.0,atempo=2.0');
      expect(AtempoChain.compile(0.5), 'atempo=0.5');
      expect(AtempoChain.compile(2.0), 'atempo=2.0');
    });

    test('rejects rates outside 0.05..64.0', () {
      expect(() => AtempoChain.split(0.049), throwsArgumentError);
      expect(() => AtempoChain.split(64.01), throwsArgumentError);
      expect(() => AtempoChain.compile(double.nan), throwsArgumentError);
    });
  });

  group('SpeedRampRetimePlanner', () {
    test('compiles 0.5x optical-flow slow-mo with atempo=0.5', () {
      final plan = planner.compile(
        constantSpec(speed: 0.5, interpMode: RetimeFrameInterpMode.opticalFlow),
      );
      expect(plan.outputDurationUs, 4000000);
      expect(plan.outputDurationSec, closeTo(4.0, 1e-9));
      expect(plan.averageSpeed, closeTo(0.5, 1e-12));
      expect(plan.constantSpeed, isTrue);
      expect(plan.usesFilterComplex, isFalse);
      expect(
        plan.videoFilterGraph,
        'setpts=2.0*PTS,minterpolate=fps=30.0:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1',
      );
      expect(plan.audioFilterGraph, 'atempo=0.5');
      expect(plan.segments, hasLength(1));
      expect(plan.segments.single.direction, RetimePlayDirection.forward);
      expect(plan.samples, isNotEmpty);
      expect(plan.samples.first.outputTimeUs, 0);
      expect(plan.samples.last.outputTimeUs, 4000000);
    });

    test('compiles 2.0x nearest fast-forward with atempo=2.0', () {
      final plan = planner.compileConstant(
        sourceDurationUs: 2000000,
        sourceFps: 30,
        targetFps: 30,
        speed: 2.0,
      );
      expect(plan.outputDurationUs, 1000000);
      expect(plan.videoFilterGraph, 'setpts=0.5*PTS,fps=30.0');
      expect(plan.audioFilterGraph, 'atempo=2.0');
    });

    test('compiles frame-blend slow-mo and identity anull audio', () {
      final blend = planner.compile(
        constantSpec(speed: 0.5, interpMode: RetimeFrameInterpMode.frameBlend),
      );
      expect(
        blend.videoFilterGraph,
        'setpts=2.0*PTS,minterpolate=fps=30.0:mi_mode=blend',
      );
      final identity = planner.compile(constantSpec(speed: 1.0));
      expect(identity.videoFilterGraph, 'setpts=1.0*PTS,fps=30.0');
      expect(identity.audioFilterGraph, 'anull');
      expect(identity.outputDurationUs, 2000000);
    });

    test('compiles a trailing freeze with tpad and apad', () {
      final plan = planner.compile(
        constantSpec(
          freezeSegments: [
            FreezeFrameSegment(sourceTimeUs: 2000000, holdDurationUs: 500000),
          ],
        ),
      );
      expect(plan.outputDurationUs, 2500000);
      expect(plan.usesFilterComplex, isFalse);
      expect(plan.videoFilterGraph, contains('tpad='));
      expect(plan.videoFilterGraph, contains('stop_mode=clone'));
      expect(plan.videoFilterGraph, contains('stop_duration=0.5'));
      expect(plan.audioFilterGraph, contains('apad=pad_dur=0.5'));
      expect(
        plan.segments.where((s) => s.direction == RetimePlayDirection.freeze),
        hasLength(1),
      );
    });

    test('compiles a leading freeze with tpad start and adelay', () {
      final plan = planner.compile(
        constantSpec(
          freezeSegments: [
            FreezeFrameSegment(sourceTimeUs: 0, holdDurationUs: 250000),
          ],
        ),
      );
      expect(plan.outputDurationUs, 2250000);
      expect(plan.videoFilterGraph, contains('start_mode=clone'));
      expect(plan.videoFilterGraph, contains('start_duration=0.25'));
      expect(plan.audioFilterGraph, contains('adelay=delays=250.0:all=1'));
    });

    test('compiles a full-clip reverse with reverse + areverse', () {
      final plan = planner.compile(
        constantSpec(
          reverseSegments: [
            ReverseSegment(sourceStartUs: 0, sourceEndUs: 2000000),
          ],
        ),
      );
      expect(plan.outputDurationUs, 2000000);
      expect(plan.usesFilterComplex, isFalse);
      expect(plan.videoFilterGraph, startsWith('reverse,setpts=PTS-STARTPTS,'));
      expect(
        plan.audioFilterGraph,
        startsWith('areverse,asetpts=PTS-STARTPTS'),
      );
      expect(plan.segments.single.direction, RetimePlayDirection.reverse);
    });

    test('mid-clip freeze uses trim+tpad concat and anullsrc silence', () {
      final plan = planner.compile(
        constantSpec(
          freezeSegments: [
            FreezeFrameSegment(sourceTimeUs: 1000000, holdDurationUs: 500000),
          ],
        ),
      );
      expect(plan.outputDurationUs, 2500000);
      expect(plan.usesFilterComplex, isTrue);
      expect(plan.videoFilterGraph, startsWith('[0:v]split='));
      expect(plan.videoFilterGraph, contains('tpad=stop_mode=clone'));
      expect(plan.videoFilterGraph, contains('concat=n='));
      expect(plan.audioFilterGraph, contains('anullsrc='));
      expect(plan.audioFilterGraph, contains('concat=n='));
      expect(plan.samples.length, greaterThanOrEqualTo(4));
      // Output times are strictly non-decreasing.
      for (var i = 1; i < plan.samples.length; i++) {
        expect(
          plan.samples[i].outputTimeUs,
          greaterThanOrEqualTo(plan.samples[i - 1].outputTimeUs),
        );
      }
    });

    test('variable-speed ramps still emit a duration-correct plan', () {
      final spec = SpeedRampRetimeSpec.seconds(
        sourceDurationSec: 1.0,
        sourceFps: 30,
        targetFps: 30,
        curve: SpeedRampCurve(
          points: [
            SpeedRampPoint.seconds(sourceTimeSec: 0, speed: 1.0),
            SpeedRampPoint.seconds(sourceTimeSec: 1.0, speed: 2.0),
          ],
        ),
      );
      final plan = planner.compile(spec);
      expect(plan.constantSpeed, isFalse);
      expect(plan.outputDurationUs, (math.log(2.0) * 1000000).round());
      expect(plan.outputDurationSec, closeTo(math.log(2.0), 1e-6));
      expect(plan.averageSpeed, closeTo(1.0 / math.log(2.0), 1e-6));
      expect(plan.videoFilterGraph, isNotEmpty);
      expect(plan.audioFilterGraph, isNotEmpty);
    });

    test('keepAudioPitch=false uses asetrate + aresample', () {
      final plan = planner.compile(
        constantSpec(speed: 2.0, keepAudioPitch: false),
      );
      expect(plan.audioFilterGraph, 'asetrate=96000.0,aresample=48000');
      expect(plan.audioFilterGraph, isNot(contains('atempo')));
    });

    test('toJson / fromJson / toCanonicalJson are byte-identical', () {
      final plan = planner.compile(
        constantSpec(
          speed: 0.5,
          interpMode: RetimeFrameInterpMode.opticalFlow,
          freezeSegments: [
            FreezeFrameSegment(sourceTimeUs: 2000000, holdDurationUs: 100000),
          ],
        ),
      );
      final encoded = plan.toCanonicalJson();
      expectKeyOrder(encoded, SpeedRampRetimePlan.jsonKeys);
      expectKeyOrder(plan.spec.toCanonicalJson(), SpeedRampRetimeSpec.jsonKeys);
      final restored = SpeedRampRetimePlan.fromJson(decodeMap(encoded));
      expect(restored, plan);
      expect(restored.toCanonicalJson(), encoded);
      expect(plan.toCanonicalJson(), encoded);
    });

    test('rejects illegal frame rates and durations', () {
      expect(
        () => SpeedRampRetimeSpec(
          sourceDurationUs: 0,
          sourceFps: 30,
          targetFps: 30,
          curve: SpeedRampCurve.constant(1),
        ),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampRetimeSpec(
          sourceDurationUs: 1000,
          sourceFps: 0.5,
          targetFps: 30,
          curve: SpeedRampCurve.constant(1),
        ),
        throwsArgumentError,
      );
      expect(
        () => SpeedRampRetimeSpec(
          sourceDurationUs: 1000,
          sourceFps: 30,
          targetFps: 241,
          curve: SpeedRampCurve.constant(1),
        ),
        throwsArgumentError,
      );
    });
  });
}
