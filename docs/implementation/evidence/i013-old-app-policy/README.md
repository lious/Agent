# Increment 4.28 evidence — I-013 old App policy support

DEV-PURE `OldAppPolicyAdmission` officializes s1c
「未实现策略的旧App标不支持，不能伪称当前App已执行」.

- Plan: `docs/studio/spec/s1c-old-app-policy-v1.md`
- ADR: `docs/adr/0312-s1c-old-app-policy.md`
- Admission: `packages/studio_old_app_policy_probe`
- Dart tests: `test/license/s1c_old_app_policy_test.dart`
- Python contract: `tools/tests/test_s1c_old_app_policy.py`

This is not Increment 4.10 CrossAppRecheckAdmission. No App
Group runtime, secret-store, billing runtime, or paid API is
invented. I-013 stays partial.
