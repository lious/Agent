# s10 model-pack install and update module v1 (Increment 3.74)

Status: official PLAN plus a DEV/interface implementation slice.
Base `bd6c229b512af6cab5fb953c2b2440088f684e55` was clean and matched
origin/feat/studio-foundation-20261125 before editing. This binds the
[s10.md](s10.md) 模型管理 row (download to staging, 断点续传, signed
manifest + sha256 verify → installed; disk-insufficient or verify-failure
isolates the pack and keeps the old version) together with t166u and
t167u. It is not a real inference runtime, not a production weight
download, and not V-008–V-013 or V-015–V-018 qualification.

## M1 — scope and non-claims

t166u requires model-dependent features to depend on an installed pack,
downloads to support chunked/sliced transfer and resume, and the concrete
feature to be usable only after download and verify→installed complete.
t167u requires model download and update to be one shared generic module,
and requires a feature that depends on several models to wait until every
required pack is installed.

This increment does not authorize downloading production Qwen, Whisper,
Demucs, SAM, LaMa, RealESRGAN, CosyVoice, ACE-Step, Stable Audio, or YuE
weights, filling the disk, running those real-inference qualifications, or
marking V-008–V-013 or V-015–V-018 passed. t165u (download those packs now?)
was skipped and is not a yes.

The bound interface:

- lives in `packages/studio_model_install` as one generic install/update
  module reused by all model-dependent features
- uses only small synthetic fixture packs and a fixture or Range transport
- does not invent a separate downloader or updater per feature (ASR,
  denoise, TTS, clone, upscale, or any other)
- does not write ProjectDocument or change user_version (stays 9)
- does not instantiate production FTS/RAG, rewrite frozen I-036
  `fts5Enabled==false` assertions, apply a CraftProposal, or call
  CommandCoordinator
- does not invent art-page widget APIs, a production publisher root, or
  default-entrypoint chrome
- does not open real llama.cpp / XCFramework / configured cloud text /
  on-device inference runtimes already left unopened by I-046–I-050 and
  I-030
- does not start I-035, I-055, I-059, I-061, or I-016–I-019

load/ready/drain/unload remain independent states in s10 but are a later
slice; binding them now would invent a real inference runtime. File size
is still not peak RAM. I-030 remains partial. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked unless a later official
status change is honest.

A memory store or a local fixture HTTP endpoint used in tests is a DEV
interface, not a production CDN, model store, or publisher-root deployment.

## M2 — one generic download and update module

`ModelPackInstaller` is the shared module. Every model-dependent feature
depends on this module's installed / query / download / update APIs. Feature
code must not invent its own staging layout, Range/resume client, manifest
verifier, or installed pointer.

One pipeline is used for first install and for update of an already-installed
pack:

1. download bytes to staging, never straight to installed
2. sliced/chunked transfer, resuming from the last complete chunk after a
   process kill or connection drop
3. signed manifest plus payload sha256 verification
4. only a successful verify promotes the pack to installed
5. verify failure or insufficient disk isolates the bad pack and keeps any
   previously installed version

The DEV trusted-signature map is a development policy. It is not a
production publisher root and does not provision real signing keys.

## M3 — staging, resume, and verify

Downloads write under a per-packId/version staging layout plus a progress
sidecar `{offset, sizeBytes, digestSha256, signatureSha256}`. A later call
with the same manifest resumes at the last complete chunk. A changed digest,
signature, or size isolates stale staging and starts over.

Transfer interruption leaves staging and progress in place so resume can
continue. It does not isolate the pack and does not install it.

Only after signature and sha256 both succeed does the pack become
`installed`. Mid-transfer bytes are not visible as installed and must not
be treated as a usable model.

## M4 — update uses the same module

`update` is not a second pipeline. It runs the same staging / resume /
verify / installed steps for a new manifest of an already-installed
`packId`. If that pack is not yet installed, `update` refuses with
`MODEL_NOT_INSTALLED` and names the pack. The previously installed version
remains the current installed pointer until the new payload verifies. A
failed update isolates the bad staging of the new version and keeps the
old version. Successful verify may retain the previous version in the
store; it must not delete the last good copy as part of promotion.

## M5 — model-dependent features and multiple required packs

A feature declares the pack ids it requires and queries the generic module.
The concrete feature may be used only when every required pack is
installed (download plus verify complete).

If any required pack is missing, still staging, interrupted, isolated, or
failed verify, the feature entrypoint refuses with `MODEL_NOT_INSTALLED`
and names the missing requirement or requirements in the exception path
(comma-separated pack ids, in declaration order). It must not run a
partial model set, must not silently substitute a different installed pack,
and must not run a fake model as if installed.

A single-pack feature is the same rule with a requirement list of one.

## M6 — manual editing and local recovery

ADR 0237 / Increment 3.38 remains in force: if a model is not installed,
manual editing must still be possible. Blocking manual editing because a
model is missing is `MODEL_MISSING_BLOCKS_MANUAL_EDIT`. This module's
default is to allow manual editing while packs are missing.

s8u remains in force: `MODEL_NOT_INSTALLED` and related errors offer local
retry / change-params / supplement options (`retry`, `changeParams`,
`supplement`) and must not automatically convert into a paid cloud job.

## M7 — errors

- `MODEL_NOT_INSTALLED` — a required pack is not installed; path names the
  missing pack id or ids
- `MODEL_PACK_BAD_SIGNATURE` — trusted signature mismatch, or payload
  sha256 / size does not match the manifest
- `MODEL_PACK_DISK_INSUFFICIENT` — staging would exceed the available disk
  budget
- `MODEL_PACK_TRANSFER_INTERRUPTED` — a slice failed; staging is kept for
  resume
- `MODEL_MISSING_BLOCKS_MANUAL_EDIT` — already official in ADR 0237; must
  not be raised by a missing pack on the default path
- `PAID_CLOUD_AUTO_PROMOTE_FORBIDDEN` — a missing local model must not be
  auto-promoted to a paid cloud job

## M8 — deferred

load / ready / drain / unload, busy-pointer refusal, real weight download,
real inference, memory-budget enforcement against peak RAM, production
publisher roots, and V-008–V-013 / V-015–V-022 remain out of this slice.
I-030 remains partial. T-4 / the overall program stay unfinished.
