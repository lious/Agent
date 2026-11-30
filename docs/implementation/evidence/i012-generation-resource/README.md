# Increment 3.99 evidence — I-012 in-generation resources

Official plan: `docs/studio/spec/s5b-generation-resource-v1.md`
ADR: `docs/adr/0293-s5b-generation-resource.md`

This slice fills the missing I-012 / s5b 「生成中的资源」
component-interface contract, then lands a DEV-PURE admission
binding. Long-running tasks write progress in the workspace
outbox or candidate table and must not mint a project revision
or recopy weights. In-progress candidates must not forge a ready
Asset. Planned shots may be Shot+Gap. Unfinished tasks record
only logicalId and stateAtFreeze, never a resumable remote token.
Export of unreadied sources is PENDING_MEDIA. Project save is
allowed and must disclose unfinished shots. This slice does not
invent attach, a job-archival coordinator, a generation runtime,
or production weights, re-qualify Increment 2.50 packMode or the
s5c PENDING_MEDIA complete-archive sentence, or mark I-012
complete.

## Tests

- `packages/studio_generation_resource_probe/test/storage/save/i012_generation_resource_test.dart`
- frozen Increment 3.97 SaveAsCopyAdmission suite
- `tools/tests/test_s5b_generation_resource.py`
