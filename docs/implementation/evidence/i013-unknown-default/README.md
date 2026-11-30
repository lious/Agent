# Increment 4.18 evidence — I-013 unknown default

DEV-PURE `UnknownDefaultAdmission` officializes s1a
「地域不能为空；…未知不能当0；competes未知不能当false」.

- Plan: `docs/studio/spec/s1a-unknown-default-v1.md`
- ADR: `docs/adr/0302-s1a-unknown-default.md`
- Admission: `packages/studio_unknown_default_probe`
- Dart tests: `test/license/s1a_unknown_default_test.dart`
- Python contract: `tools/tests/test_s1a_unknown_default.py`

「可信AppProfile商业角色不可被LLM/外部Skill/个人模式降级」 is
already complete under Increment 3.35 ROLE_NOT_TRUSTED_CONFIG /
PERSONAL_EXEMPTION_SELF_SELECTED and is not re-qualified here.
No CommercialUseContext evaluator or affiliate revenue
aggregation is invented. I-013 stays partial.
