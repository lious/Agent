# Increment 4.16 evidence — I-013 D/R distribution compatibility

DEV-PURE `DistributionCompatibilityAdmission` officializes s1a
「D/R需核验App商店条款、链接/源代码义务与权重再分发是否相容」.

- Plan: `docs/studio/spec/s1a-distribution-compatibility-v1.md`
- ADR: `docs/adr/0300-s1a-distribution-compatibility.md`
- Admission: `packages/studio_distribution_compatibility_probe`
- Dart tests: `test/license/s1a_distribution_compatibility_test.dart`
- Python contract: `tools/tests/test_s1a_distribution_compatibility.py`

「不因有API就推断获得自托管权利」 is already complete under
Increment 4.11 A_DOES_NOT_IMPLY_SELF_HOSTING and is not
re-qualified here. No store-terms runtime is invented.
Store-release is not claimed. I-013 stays partial.
