# s10 model-pack verify license evidence and untrusted-format refusal v1 (Increment 3.78)

Status: official PLAN plus a DEV/interface implementation slice.
Base `fb0ca43a85f28c4d60a1db3303545f1453706864` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This binds the already-written [s8o](s8o.md) `ModelPackManager.verify`
arguments `licenseEvidence` and `quota`, the [s8o](s8o.md) / [s1c](s1c.md)
rule that a commercial-license gap is `allow_with_warning` and must not
fabricate a grant, and the [s8o](s8o.md) rule that a ModelPack refuses
untrusted pickle / YAML `!new` / `trust_remote_code`. It does not invent
a run-model surface, a LicenseComplianceGate product UI, a ShareGrant,
or new pack ids. It is not a real inference runtime, not a production
weight download, and not V-008–V-014 or V-015–V-022 qualification.

## V1 — scope and non-claims

t155u authorizes completing 「尚未写清的协议绑定」. Increment 3.74 already
bound signed-manifest + sha256 verify and the disk quota check
(`MODEL_PACK_DISK_INSUFFICIENT`). The official s8o verify signature also
includes `licenseEvidence`, and s8o / s1c / s8u already name the warning
codes and the security refusal. Those bindings were not yet on the
shared `packages/studio_model_install` module.

This increment does not invent new model names, pack ids, or product
features. It does not invent a run-SAM / SAM2 / Whisper / Kokoro /
CosyVoice / RealESRGAN / Demucs surface, or attach a ready gate. It does
not invent pack ids for RNNoise, DeepFilterNet3, SCUNet, CosyVoice3,
OpenVoiceV2, or Qwen. It does not download production weights, open real
inference runtimes, or mark V-008–V-013, V-014, or V-015–V-018 passed.
It does not write ProjectDocument, change user_version (stays 9),
instantiate production FTS/RAG, rewrite frozen I-036
`fts5Enabled==false` assertions, or start I-035 / I-055 / I-059 / I-061
/ I-016–I-019. Increments 3.74, 3.75, and 3.77 are not requalified.

quota in s8o `verify(..., quota)` is the disk budget already officialized
in install v1. This increment does not invent a second quota type.

I-030, I-037, I-042, and I-043–I-050 remain partial. Counts stay
0/62/12/13.

## V2 — license evidence is a warning, not an install block

`ModelPackInstaller.downloadAndInstall` / `update` assess
`ModelLicenseEvidence` at verify time and record the result on
`ModelInstallRecord`. Omitted or empty evidence is `missing`.

- `LICENSE_EVIDENCE_MISSING` — evidence is missing or unknown. The pack
  still installs (`allow_with_warning`, s1c / s8o 按1C风险放行).
- `COMMERCIAL_LICENSE_REQUIRED` — evidence is present as restricted /
  commercially required, with no grant. The pack still installs, as a
  warning, not a hard block (s8o 缺商业许可仅warning；s1c maps this code
  to a license warning).
- `grantRef` stays null unless status is `allowed` and a `termsSha256`
  is present. The module does not mint a grant, does not write
  `verified`, and does not invent an official license URL (s1c
  不签发不存在的grant；s8o 不编造许可). A caller that supplies a
  `grantRef` or `allowed` status without `termsSha256`, or an
  `evidenceUrl` that is not a local `urn:studio:missing-license:`
  record, is refused as schema/integrity (`INVALID_ID`). That refusal
  is a non-license hard gate, not a license gap.
- A license warning must not automatically substitute another pack, and
  must not be auto-promoted to a paid cloud job (s8u; ADR 0237 remains:
  a missing model must not block manual editing).
- Existing 3.74 / 3.75 / 3.77 callers that omit license evidence still
  install. They now surface `LICENSE_EVIDENCE_MISSING` as a warning on
  the install record. This is an explicit official amendment of the
  verify record, not a silent rewrite of those frozen suites.

ABI / signature / digest / disk failures remain hard blocks.
`MODEL_ABI_UNVERIFIED` is unchanged and is not a substitute for a
license warning.

## V3 — untrusted pickle / YAML / trust_remote_code is a hard security gate

s8o: a ModelPack refuses untrusted pickle / YAML `!new` /
`trust_remote_code`; the app must not eval arbitrary LaMa / CosyVoice
YAML or execute scripts inside a pack. s1c: security and integrity stay
block, and a license warning must not bypass them.

On the shared module, a manifest may declare `payloadKind` (default
`opaque`) and `trustRemoteCode` (default false). The following are
refused with `UNTRUSTED_MODEL_PACK_FORMAT` and are not installed:

- `trustRemoteCode == true`
- `payloadKind` of `pickle`, `yaml-new`, or `eval-script`

This is a DEV manifest declaration check, not a pickle parser, not a
YAML loader, and not a claim that opaque synthetic fixture bytes have
been scanned for smuggled payloads. Real pack-build fingerprinting and
native format detection remain deferred.

## V4 — deferred

Real weight download, real inference, ready-gates on 3.77 sessions,
run-model entrypoints, production publisher roots, production FTS/RAG,
a LicenseComplianceGate UI, SQLite `studio.license-execution.v1`
persistence, and V-008–V-022 remain out of this slice.
I-030, I-037, I-042, and I-043–I-050 remain partial.
