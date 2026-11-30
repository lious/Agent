# ADR 0276 — Model-pack verify license evidence and untrusted-format refusal

Status: accepted Increment 3.78 plan plus DEV/interface implementation.
Base `fb0ca43a85f28c4d60a1db3303545f1453706864` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s10 model-pack verify license v1](../studio/spec/s10-model-pack-verify-license-v1.md).

This increment officializes, on the shared `studio_model_install`
module, the already-written s8o `verify(..., licenseEvidence, quota)`
contract and the s8o refusal of untrusted pickle / YAML `!new` /
`trust_remote_code`. A commercial-license gap is a warning
(`LICENSE_EVIDENCE_MISSING` / `COMMERCIAL_LICENSE_REQUIRED`) and still
installs under s1c `allow_with_warning`; the module does not fabricate
a grant. Untrusted pack formats are a hard security block
(`UNTRUSTED_MODEL_PACK_FORMAT`). quota remains the install-v1 disk
budget. This is not a real inference runtime, not a production weight
download, and not a new product surface.
