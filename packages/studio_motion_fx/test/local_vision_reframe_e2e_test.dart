import 'dart:convert';
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

const fixtureFileName = 'local_vision_track_moving_subject.json';

File _resolveFixture() {
  final candidates = <File>[
    File('test/fixtures/$fixtureFileName'),
    File('packages/studio_motion_fx/test/fixtures/$fixtureFileName'),
  ];
  final script = Platform.script;
  if (script.scheme == 'file' || script.path.isNotEmpty) {
    candidates.add(
      File.fromUri(script.resolve('../fixtures/$fixtureFileName')),
    );
  }
  for (final file in candidates) {
    if (file.existsSync()) return file;
  }
  return candidates.first;
}

Map<String, dynamic> _loadJson(String path) {
  final file = File(path);
  expect(
    file.existsSync(),
    isTrue,
    reason: 'missing vision JSON at $path (cwd=${Directory.current.path})',
  );
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

void _assertFollowsSubject(String label, Map<String, dynamic> raw) {
  final vision = LocalVisionTrackJsonParser.parse(raw);
  expect(vision.available, isTrue, reason: label);
  expect(vision.performsModelInference, isTrue, reason: label);
  expect(vision.runnerId, isNotEmpty, reason: label);
  expect(vision.modelId, isNotEmpty, reason: label);
  expect(vision.canClaimModelInference, isTrue, reason: label);
  expect(vision.usableFrameCount, greaterThan(10), reason: label);

  final path = vision.toMotionTrackPath();
  expect(path.provenance, TrackingProvenance.localVision);
  final centers = [
    for (final sample in path.samples)
      if (!sample.occluded && sample.confidence > 0) sample.position.x,
  ];
  expect(centers, isNotEmpty, reason: label);
  expect(
    centers.last,
    greaterThan(centers.first + 0.15),
    reason: '$label subject center $centers.first -> $centers.last',
  );

  const planner = AutoReframePlanner();
  for (final target in AdmittedAspects.targets) {
    final plan = planner.planFromVisionTrack(
      targetAspect: target,
      vision: vision,
      smoothing: const ReframeSmoothing.none(),
    );
    expect(
      plan.metadata.performsModelInference,
      isTrue,
      reason: '$label $target',
    );
    expect(plan.metadata.runnerId, vision.runnerId);
    expect(plan.metadata.modelId, vision.modelId);
    expect(plan.metadata.inferenceDeclaration, contains(vision.runnerId));
    expect(plan.metadata.driver, ReframeDriver.motionTrackPath);
    for (var i = 1; i < plan.keys.length; i++) {
      expect(
        plan.keys[i].rect.x + 0.02,
        greaterThanOrEqualTo(plan.keys[i - 1].rect.x),
        reason: '$label ${target.toJson()} crop moved backwards at i=$i',
      );
    }
    expect(
      plan.keys.last.rect.x,
      greaterThan(plan.keys.first.rect.x + 0.08),
      reason:
          '$label ${target.toJson()} crop did not follow left-to-right '
          '(${plan.keys.first.rect.x.toStringAsFixed(4)} -> '
          '${plan.keys.last.rect.x.toStringAsFixed(4)})',
    );
  }
}

void main() {
  test(
    'committed real-runner fixture follows the subject into 9:16/1:1/4:5 crops',
    () {
      _assertFollowsSubject('fixture', _loadJson(_resolveFixture().path));
    },
  );

  test('live runner JSON from STUDIO_LOCAL_VISION_E2E_JSON follows the subject', () {
    final live = Platform.environment['STUDIO_LOCAL_VISION_E2E_JSON'];
    if (live == null || live.isEmpty) {
      // `tools/local_vision/run_e2e_verify.sh` sets this for the live pipeline.
      // The committed fixture test above still exercises a real runner dump.
      return;
    }
    _assertFollowsSubject('live', _loadJson(live));
  });
}
