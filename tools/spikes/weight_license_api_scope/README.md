# weight-license API-scope spike (Increment 4.36)

DEV-PURE admission only. The official entry is
`packages/studio_weight_license_scope_probe/lib/weight_license_scope_admission.dart`.

This spike does not open a paid API, a typography runtime,
a packing runtime, a secret-store, a billing runtime, a
second-account runtime, an alternate-endpoint runtime, an
auth-bypass runtime, or a CommercialUseContext evaluator.
`run_probe.py` and `run_qualification.py` are not opened.

The first-check leftover 「provider因许可拒绝的事实仍providerRefusal，不绕其鉴权/另接口/另一账号」
is already complete under s1c 「不覆盖」, Increment 3.32, and
the Increment 4.27 wrap, and is not officialized here.
