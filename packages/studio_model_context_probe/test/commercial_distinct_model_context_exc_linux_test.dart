import 'package:studio_model_context_probe/studio_model_context_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — ModelContextAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = ModelContextAdmission();

  test('L0604 EXC.MODEL_CONTEXT_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const ModelContextRequest(
        kind: 'nope',
      )),
      code('MODEL_CONTEXT_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.PROVIDER_PORT_NOT_SESSION_DB', () {
    expect(
      () => a.admit(const ModelContextRequest(
        kind: 'harnessContext', providerOwnsSessionDatabase: true,
      )),
      code('PROVIDER_PORT_NOT_SESSION_DB'),
    );
  });

  test('L0604 EXC.FORMATS_NOT_RERENDERED', () {
    expect(
      () => a.admit(const ModelContextRequest(
        kind: 'harnessContext', rerendersFormatsOnSwitch: false,
      )),
      code('FORMATS_NOT_RERENDERED'),
    );
  });

  test('L0604 EXC.KV_CACHE_NOT_MIGRATED', () {
    expect(
      () => a.admit(const ModelContextRequest(
        kind: 'harnessContext', migratesKvCache: true,
      )),
      code('KV_CACHE_NOT_MIGRATED'),
    );
  });

  test('L0604 EXC.VENDOR_REASONING_NOT_MIGRATED', () {
    expect(
      () => a.admit(const ModelContextRequest(
        kind: 'harnessContext', migratesVendorReasoning: true,
      )),
      code('VENDOR_REASONING_NOT_MIGRATED'),
    );
  });

  test('L0604 EXC.IMPLICIT_CONTEXT_NOT_SHARED', () {
    expect(
      () => a.admit(const ModelContextRequest(
        kind: 'harnessContext', agentsShareImplicitContext: true,
      )),
      code('IMPLICIT_CONTEXT_NOT_SHARED'),
    );
  });

  test('L0604 ModelContextAdmission happy', () {
    final r = a.admit(const ModelContextRequest(
      kind: 'harnessContext',
    ));
    expect(r, isNotNull);
  });

}
