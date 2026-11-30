# Increment 4.19 evidence — I-013 end-user exception

DEV-PURE `EndUserExceptionAdmission` officializes s1b
「最终用户例外不解除发行方义务」.

- Plan: `docs/studio/spec/s1b-end-user-exception-v1.md`
- ADR: `docs/adr/0303-s1b-end-user-exception.md`
- Admission: `packages/studio_end_user_exception_probe`
- Dart tests: `test/license/s1b_end_user_exception_test.dart`
- Python contract: `tools/tests/test_s1b_end_user_exception.py`

「用户主动下载不自动免除发行方责任」 is already complete under
Increment 4.15 USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER and is
not re-qualified here. No CommercialUseContext evaluator or
revenue-aggregation runtime is invented. I-013 stays partial.
