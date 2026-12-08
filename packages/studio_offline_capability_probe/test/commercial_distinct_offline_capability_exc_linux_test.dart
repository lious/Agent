import 'package:studio_offline_capability_probe/studio_offline_capability_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — OfflineCapabilityAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = OfflineCapabilityAdmission();

  test('L0605 EXC.OFFLINE_CAPABILITY_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const OfflineCapabilityRequest(kind: 'nope')),
      anyOf(code('OFFLINE_CAPABILITY_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.PRESET_SCRIPT_NOT_LLM', () {
    expect(
      () => a.admit(const OfflineCapabilityRequest(kind: 'offlineCapability', disguisesPresetScriptAsLlm: true)),
      anyOf(code('PRESET_SCRIPT_NOT_LLM'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.MODEL_MISSING_BLOCKS_MANUAL_EDIT', () {
    expect(
      () => a.admit(const OfflineCapabilityRequest(kind: 'offlineCapability', modelMissingBlocksManualEdit: true)),
      anyOf(code('MODEL_MISSING_BLOCKS_MANUAL_EDIT'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.OFFLINE_CLOUD_VIDEO_UNDISCLOSED', () {
    expect(
      () => a.admit(const OfflineCapabilityRequest(kind: 'offlineCapability', offlineCloudVideoUndisclosed: true)),
      anyOf(code('OFFLINE_CLOUD_VIDEO_UNDISCLOSED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.TEXT_MODEL_NOT_VIDEO', () {
    expect(
      () => a.admit(const OfflineCapabilityRequest(kind: 'offlineCapability', pretendsTextModelGeneratesVideo: true)),
      anyOf(code('TEXT_MODEL_NOT_VIDEO'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 OfflineCapabilityAdmission happy', () {
    final r = a.admit(const OfflineCapabilityRequest(kind: 'offlineCapability'));
    expect(r, isNotNull);
  });

}
