# Increment 4.17 evidence — I-013 shared obligation

DEV-PURE `SharedObligationAdmission` officializes s1a
「代码、权重、VAE、tokenizer、phonemizer、声库、训练数据和参考素材逐项SBOM/权利核验；保许可证/NOTICE/修改说明/归因/AUP」.

- Plan: `docs/studio/spec/s1a-shared-obligation-v1.md`
- ADR: `docs/adr/0301-s1a-shared-obligation.md`
- Admission: `packages/studio_shared_obligation_probe`
- Dart tests: `test/license/s1a_shared_obligation_test.dart`
- Python contract: `tools/tests/test_s1a_shared_obligation.py`

Increment 3.35 UPSTREAM_CONDITIONS_WASHED and the Increment
4.08 package-public-license-info contract are already complete
and are not re-qualified here. No packing runtime or
secret-store is invented. I-013 stays partial.
