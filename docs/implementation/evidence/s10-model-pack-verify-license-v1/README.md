# Increment 3.78 — Model-pack verify license evidence and untrusted-format refusal

Base `fb0ca43a85f28c4d60a1db3303545f1453706864` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 model-pack verify license v1](../../../studio/spec/s10-model-pack-verify-license-v1.md)
and ADR 0276 on the shared `packages/studio_model_install` module.
A commercial-license gap is a warning and still installs. The module
does not mint a grant. Untrusted pickle / YAML `!new` / `trust_remote_code`
is a hard security block. quota remains the install-v1 disk budget.
Increments 3.74, 3.75, and 3.77 are not requalified.

Official checks: Dart interface tests for studio_model_install (24:
10 install + 8 lifecycle + 6 license/format); `dart analyze`;
`dart format`; `tools/tests/test_s10_model_pack_verify_license.py`;
the historical acceptance suite (still 5 pass / 1 known
remainingAcceptance inequality, not rewritten).
