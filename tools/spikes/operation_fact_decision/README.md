# operation fact-decision recording spike (Increment 4.41)

DEV-PURE admission only. The official entry is
`packages/studio_operation_fact_decision_probe/lib/operation_fact_decision_admission.dart`.

This spike does not open a paid API, a typography runtime,
a packing runtime, a secret-store, a billing runtime, an
I-013 job-archival runtime, a second-account runtime, an
alternate-endpoint runtime, an auth-bypass runtime, or a
CommercialUseContext evaluator. `run_probe.py` and
`run_qualification.py` are not opened. Existing 8D evidence
records are reused.

The first-check leftover 「构建完整性仍固定sourceRevision、文件SHA256与依赖SBOM」
is already complete under s1c 「不覆盖」, Increment 3.35, and
Increment 4.17, and is not officialized here.
