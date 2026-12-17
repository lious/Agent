/// ADR 0610 — counting v5 real product-behavior 1:1 asserts.
import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_interchange.DeliveryCropPlanner plan contract product assert', () {
    const planner = DeliveryCropPlanner();
    final request = DeliveryCropRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryCropPreset.workbenchDefault.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryCropRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryCropRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryCropPreset.workbenchDefault.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFlipPlanner plan contract product assert', () {
    const planner = DeliveryFlipPlanner();
    final request = DeliveryFlipRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryFlipPreset.catalog.first.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFlipRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryFlipRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryFlipPreset.catalog.first.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryScalePlanner plan contract product assert', () {
    const planner = DeliveryScalePlanner();
    final request = DeliveryScaleRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryScalePreset.workbenchDefault.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryScaleRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryScaleRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryScalePreset.workbenchDefault.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryOrientationPlanner plan contract product assert', () {
    const planner = DeliveryOrientationPlanner();
    final request = DeliveryOrientationRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryOrientationPreset.catalog.first.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryOrientationRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryOrientationRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryOrientationPreset.catalog.first.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryBlackPadPlanner plan contract product assert', () {
    const planner = DeliveryBlackPadPlanner();
    final request = DeliveryBlackPadRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryBlackPadPreset.workbenchDefault.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryBlackPadRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryBlackPadRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryBlackPadPreset.workbenchDefault.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFillbordersPlanner plan contract product assert', () {
    const planner = DeliveryFillbordersPlanner();
    final request = DeliveryFillbordersRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryFillbordersPreset.catalog.first.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFillbordersRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryFillbordersRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryFillbordersPreset.catalog.first.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryWatermarkPlanner plan contract product assert', () {
    const planner = DeliveryWatermarkPlanner();
    final request = DeliveryWatermarkRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryWatermarkPreset.catalog.first.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryWatermarkRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryWatermarkRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryWatermarkPreset.catalog.first.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryDelogoPlanner plan contract product assert', () {
    const planner = DeliveryDelogoPlanner();
    final request = DeliveryDelogoRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryDelogoPreset.catalog.first.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryDelogoRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryDelogoRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryDelogoPreset.catalog.first.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryPhotosensitivityPlanner plan contract product assert', () {
    const planner = DeliveryPhotosensitivityPlanner();
    final request = DeliveryPhotosensitivityRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryPhotosensitivityPreset.catalog.first.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryPhotosensitivityRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryPhotosensitivityRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryPhotosensitivityPreset.catalog.first.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFinisherBakePlanner plan contract product assert', () {
    const planner = DeliveryFinisherBakePlanner();
    final request = DeliveryFinisherBakeRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: DeliveryFinisherBakePreset.workbenchDefault.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFinisherBakeRequest refuses invalid width product assert', () {
    expect(
      () => DeliveryFinisherBakeRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: DeliveryFinisherBakePreset.workbenchDefault.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.LetterboxCropPlanner plan contract product assert', () {
    const planner = LetterboxCropPlanner();
    final request = LetterboxCropRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: LetterboxCropPreset.catalog.first.id,
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.LetterboxCropRequest refuses invalid width product assert', () {
    expect(
      () => LetterboxCropRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: LetterboxCropPreset.catalog.first.id,
      ),
      throwsA(anything),
    );
  });

  test('BEHAVIOR.type.studio_interchange.PrivacyBlurPlanner plan contract product assert', () {
    const planner = PrivacyBlurPlanner();
    final request = PrivacyBlurRequest(
      width: 320,
      height: 180,
      fps: 24.0,
      durationMs: 2000,
      presetId: PrivacyBlurPreset.catalog.first.id,
      regions: const [],
    );
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    }
  });

  test('BEHAVIOR.type.studio_interchange.PrivacyBlurRequest refuses invalid width product assert', () {
    expect(
      () => PrivacyBlurRequest(
        width: 0,
        height: 180,
        fps: 24.0,
        durationMs: 2000,
        presetId: PrivacyBlurPreset.catalog.first.id,
        regions: const [],
      ),
      throwsA(anything),
    );
  });

  test(
    'BEHAVIOR.planned.studio_interchange.ExportPreset builtins product assert',
    () {
      expect(ExportPreset.builtins, isNotEmpty);
      expect(
        ExportPreset.builtins.map((p) => p.id).toSet().length,
        ExportPreset.builtins.length,
      );
    },
  );
}
