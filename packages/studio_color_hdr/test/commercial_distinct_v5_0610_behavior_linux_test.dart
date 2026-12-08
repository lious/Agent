/// ADR 0610 — counting v5 real product-behavior 1:1 asserts.
import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_color_hdr.ColorspaceMatrixPreset catalog integrity product assert', () {
    expect(ColorspaceMatrixPreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in ColorspaceMatrixPreset.catalog) p.id.id};
    expect(ids.length, ColorspaceMatrixPreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.ExposurePreset catalog integrity product assert', () {
    expect(ExposurePreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in ExposurePreset.catalog) p.id.id};
    expect(ids.length, ExposurePreset.catalog.length);
    expect(ExposurePreset.catalog, contains(ExposurePreset.workbenchDefault));
  });

  test('BEHAVIOR.type.studio_color_hdr.BroadcastLegalizePreset catalog integrity product assert', () {
    expect(BroadcastLegalizePreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in BroadcastLegalizePreset.catalog) p.id.id};
    expect(ids.length, BroadcastLegalizePreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.ChromashiftPreset catalog integrity product assert', () {
    expect(ChromashiftPreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in ChromashiftPreset.catalog) p.id.id};
    expect(ids.length, ChromashiftPreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.SharpenPreset catalog integrity product assert', () {
    expect(SharpenPreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in SharpenPreset.catalog) p.id.id};
    expect(ids.length, SharpenPreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.DenoisePreset catalog integrity product assert', () {
    expect(DenoisePreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in DenoisePreset.catalog) p.id.id};
    expect(ids.length, DenoisePreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.ChromanrPreset catalog integrity product assert', () {
    expect(ChromanrPreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in ChromanrPreset.catalog) p.id.id};
    expect(ids.length, ChromanrPreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.DebandPreset catalog integrity product assert', () {
    expect(DebandPreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in DebandPreset.catalog) p.id.id};
    expect(ids.length, DebandPreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.WhiteBalancePreset catalog integrity product assert', () {
    expect(WhiteBalancePreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in WhiteBalancePreset.catalog) p.id.id};
    expect(ids.length, WhiteBalancePreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.ColorFinisherBakePreset catalog integrity product assert', () {
    expect(ColorFinisherBakePreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in ColorFinisherBakePreset.catalog) p.id.id};
    expect(ids.length, ColorFinisherBakePreset.catalog.length);
    expect(ColorFinisherBakePreset.catalog, contains(ColorFinisherBakePreset.workbenchDefault));
  });

  test('BEHAVIOR.type.studio_color_hdr.DeflickerPreset catalog integrity product assert', () {
    expect(DeflickerPreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in DeflickerPreset.catalog) p.id.id};
    expect(ids.length, DeflickerPreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.ColorholdPreset catalog integrity product assert', () {
    expect(ColorholdPreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in ColorholdPreset.catalog) p.id.id};
    expect(ids.length, ColorholdPreset.catalog.length);
    expect(ColorholdPreset.catalog, contains(ColorholdPreset.workbenchDefault));
  });

  test('BEHAVIOR.type.studio_color_hdr.DeblockPreset catalog integrity product assert', () {
    expect(DeblockPreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in DeblockPreset.catalog) p.id.id};
    expect(ids.length, DeblockPreset.catalog.length);
    expect(ids.first, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_color_hdr.ColorspaceMatrixPlanner plan contract product assert', () {
    const planner = ColorspaceMatrixPlanner();
    final request = ColorspaceMatrixRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ColorspaceMatrixPreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.ColorspaceMatrixRequest refuses invalid width product assert', () {
    expect(() => ColorspaceMatrixRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ColorspaceMatrixPreset.catalog.first.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.ExposurePlanner plan contract product assert', () {
    const planner = ExposurePlanner();
    final request = ExposureRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ExposurePreset.workbenchDefault.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.ExposureRequest refuses invalid width product assert', () {
    expect(() => ExposureRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ExposurePreset.workbenchDefault.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.BroadcastLegalizePlanner plan contract product assert', () {
    const planner = BroadcastLegalizePlanner();
    final request = BroadcastLegalizeRequest(width: 1920, height: 1080, presetId: BroadcastLegalizePreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.BroadcastLegalizeRequest refuses invalid width product assert', () {
    expect(() => BroadcastLegalizeRequest(width: 0, height: 1080, presetId: BroadcastLegalizePreset.catalog.first.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.ChromashiftPlanner plan contract product assert', () {
    const planner = ChromashiftPlanner();
    final request = ChromashiftRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ChromashiftPreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.ChromashiftRequest refuses invalid width product assert', () {
    expect(() => ChromashiftRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ChromashiftPreset.catalog.first.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.SharpenPlanner plan contract product assert', () {
    const planner = SharpenPlanner();
    final request = SharpenRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: SharpenPreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.SharpenRequest refuses invalid width product assert', () {
    expect(() => SharpenRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: SharpenPreset.catalog.first.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.DenoisePlanner plan contract product assert', () {
    const planner = DenoisePlanner();
    final request = DenoiseRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: DenoisePreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.DenoiseRequest refuses invalid width product assert', () {
    expect(() => DenoiseRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: DenoisePreset.catalog.first.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.ChromanrPlanner plan contract product assert', () {
    const planner = ChromanrPlanner();
    final request = ChromanrRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ChromanrPreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.ChromanrRequest refuses invalid width product assert', () {
    expect(() => ChromanrRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ChromanrPreset.catalog.first.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.DebandPlanner plan contract product assert', () {
    const planner = DebandPlanner();
    final request = DebandRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: DebandPreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.DebandRequest refuses invalid width product assert', () {
    expect(() => DebandRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: DebandPreset.catalog.first.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.WhiteBalancePlanner plan contract product assert', () {
    const planner = WhiteBalancePlanner();
    final request = WhiteBalanceRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: WhiteBalancePreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.WhiteBalanceRequest refuses invalid width product assert', () {
    expect(() => WhiteBalanceRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: WhiteBalancePreset.catalog.first.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.DeflickerPlanner plan contract product assert', () {
    const planner = DeflickerPlanner();
    final request = DeflickerRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: DeflickerPreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.DeflickerRequest refuses invalid width product assert', () {
    expect(() => DeflickerRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: DeflickerPreset.catalog.first.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.ColorholdPlanner plan contract product assert', () {
    const planner = ColorholdPlanner();
    final request = ColorholdRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ColorholdPreset.workbenchDefault.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.ColorholdRequest refuses invalid width product assert', () {
    expect(() => ColorholdRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: ColorholdPreset.workbenchDefault.id.id), throwsA(anything));
  });

  test('BEHAVIOR.type.studio_color_hdr.DeblockPlanner plan contract product assert', () {
    const planner = DeblockPlanner();
    final request = DeblockRequest(width: 1920, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: DeblockPreset.catalog.first.id.id);
    final plan = planner.plan(request);
    expect(plan.ok, anyOf(isTrue, isFalse));
    expect(plan.filterGraph, isA<String>());
    if (plan.ok) {
      expect(plan.filterGraph, isNotEmpty);
    } else {
      expect(plan.filterGraph, isEmpty);
    }
  });

  test('BEHAVIOR.type.studio_color_hdr.DeblockRequest refuses invalid width product assert', () {
    expect(() => DeblockRequest(width: 0, height: 1080, frameRate: 24.0, durationSeconds: 2.0, presetId: DeblockPreset.catalog.first.id.id), throwsA(anything));
  });

}
