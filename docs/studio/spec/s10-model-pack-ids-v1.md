# Official Studio model pack-id bindings and entrypoint gates v1 (Increment 3.77)

Status: official PLAN plus a DEV/interface implementation slice.
Base `1094420dff675bc5e5276c2ec99db0586f0967e2` was clean and matched
origin/feat/studio-foundation-20261125 before editing. This completes
the protocol binding left open by Increment 3.76: existing model-dependent
feature entrypoints could not be wired to
[install v1](s10-model-pack-install-v1.md) /
[lifecycle v1](s10-model-pack-lifecycle-v1.md) because several already
named models had no Studio pack id, and frozen suites used
`MODEL_ABI_UNVERIFIED` as a stand-in for a missing pack. This increment
officializes those pack ids, amends the entrypoint contracts, and wires
the already-official entrypoints to the shared module. It is not a real
inference runtime, not a production weight download, and not V-008–V-014
or V-015–V-022 qualification.

## P1 — scope and non-claims

t155u authorizes completing 「尚未写清的协议绑定」. t166u / t167u / t169u
require model-dependent features to use the shared generic module, and
to run only when every required Studio pack is installed. This increment
does not invent new model names or new product features. It does not
invent a “run Whisper / SAM / LaMa / SAM2 / Kokoro / CosyVoice” runtime
surface that the official DEV-PURE sessions do not already have. It does
not attach a ready/load requirement to those sessions. load/ready/drain/
unload remain on the shared module for later use when an official
run-model entrypoint exists.

It does not download production weights, open real Whisper / RNNoise /
Demucs / RealESRGAN / CosyVoice / Kokoro / llama.cpp / XCFramework
runtimes, or mark V-008–V-013, V-014, or V-015–V-018 passed. I-043–I-050
remain partial. Counts stay 0/62/12/13. user_version stays 9.

## P2 — official Studio pack ids

s8o already states that `@1.0.0` is the Studio adaptation-contract
version, not a forged upstream version. The following identities are
already official in s8o and are restated here only for the shared
module catalog:

- `mobilesam-vit-t@1.0.0` — 智能Mask
- `sam2.1-hiera-tiny@1.0.0` — 记忆追踪
- `birefnet-general@1.0.0` — 抠图
- `lama-big@1.0.0` — 智能图像擦除
- `demucs-htdemucs@1.0.0` — 人声分离

The following identities are now official, derived only from names
already written in s8o / s8r / s8s / s8t, using the same
`name@1.0.0` convention (lowercase, hyphenated Studio tokens):

- `whisper-base@1.0.0` — s8o / s8r “Whisper base”
- `realesrgan-x4plus@1.0.0` — s8o / s8t “RealESRGAN_x4plus”
- `kokoro-82m@1.0.0` — s8s “Kokoro-82M v1.0”
- `cosyvoice2-0.5b@1.0.0` — s8s “CosyVoice2-0.5B”

RNNoise is officially specified as built-in C weights with no Studio
pack id (s8o 语音降噪; s8r RNNoise). This increment does not invent
`rnnoise@1.0.0` or any other RNNoise pack id. DeepFilterNet3, SCUNet,
CosyVoice3, OpenVoiceV2, and Qwen remain officially named models
without a new Studio pack id in this increment.

## P3 — required packs per already-official entrypoint

A missing installer is treated as no pack installed. A miss is
`MODEL_NOT_INSTALLED` and names the pack id (or ids, in declaration
order). DEV backends may remain, but they must not pretend a pack is
installed when it is not. This slice does not require `ready`.

- I-046 `TranscriptionJob.transcribe`: compiling speech/silence/music
  windows requires `whisper-base@1.0.0`. `noAudio`, `sourceDeleted`,
  and `cancelled` do not require a pack. `requestCloudAsr` remains
  `TOOL_NOT_ALLOWED` and is checked before the install gate, so a
  missing pack is never auto-promoted to a paid cloud job.
  `requestDiarization` remains `UNSUPPORTED_EDIT_TECHNIQUE` and is also
  checked first. `accept` stays a planned receipt and does not require
  a pack. Locked or hand-edited cues stay unoverwritten (ADR 0237).
- I-047 `AudioRestoreSession.preview` and `downgradeProposal` require
  `demucs-htdemucs@1.0.0` (stems). Denoise State create/cancel/use,
  preprocess, OLA admission, and locked-caption protection do not
  require a Studio pack, because RNNoise is built-in and has no pack
  id. This is not a partial-set substitution: the only official pack
  required by this session is the stems pack. Separation and denoise
  remain distinct techniques.
- I-048 `RestoreImageJob.preview`, `deliverDownsampledX2`, and
  `resumeAfterOs` (which returns a preview) require
  `realesrgan-x4plus@1.0.0`. Policy refusals that do not produce an
  enhance receipt do not require a pack.
- I-049 `SpeechJob.renderSentence` and `splice` require
  `kokoro-82m@1.0.0`. Constructing a job, updating sentence text,
  and caption/clip locks do not require a pack (manual dialogue edit
  stays possible). TTS-as-singing remains refused at construction.
  A revoked voice pin is checked before the install gate.
- I-050 `CloneJob.execute` requires `cosyvoice2-0.5b@1.0.0` after
  consent succeeds. Missing or revoked consent is still
  `CONSENT_REQUIRED` / `CONSENT_REVOKED` and is checked first. When
  the pack is installed, inference remains `CLONE_INFERENCE_UNAVAILABLE`;
  this increment does not open a clone runtime.
- I-043 `EraseLayerSession.propose(removeAndFill)` and
  `accept(removeAndFill)` require `lama-big@1.0.0`. Alpha-only propose
  and accept, coordinate mapping, locked-mask refine, and undo stay
  available without a pack (manual brush / alpha edit, s8o: 模型缺失时
  只保留明确的手工画笔). This increment does not invent a run-MobileSAM
  or run-BiRefNet entrypoint.
- I-044 `MaskTrackService` and I-045 `VideoEraseSession` have no
  official run-SAM2 or run-temporal-inpaint entrypoint to attach a
  pack gate to. Their already-official s8o ids are catalogued, but
  those sessions are not given a new run-model surface here.

## P4 — official contract amendment: install vs ABI

This is an explicit official amendment of the Increment 2.64 / 2.67 /
2.68 (and related I-046 / I-049 / I-050) entrypoint contracts, not a
silent test rewrite.

- `MODEL_NOT_INSTALLED` — a required Studio pack is not installed
  (or no shared module was supplied). Path names the pack id(s).
- `MODEL_PACK_NOT_READY` — reserved for a later official ready
  requirement; this increment does not attach one.
- `MODEL_ABI_UNVERIFIED` — the pack is installed (or the caller
  invokes the explicit ABI probe `fillWithoutQualifiedPack`) but the
  ABI / qualified-pack verification has not passed. It is not a
  substitute for a missing install.
- Install is checked before ABI on `propose(removeAndFill)` /
  `accept(removeAndFill)`. A missing pack is not reported as
  `MODEL_ABI_UNVERIFIED`.
- ADR 0237 remains: a missing model must not block manual editing
  (`MODEL_MISSING_BLOCKS_MANUAL_EDIT` stays forbidden on the default
  path).
- s8u remains: a missing local model is not auto-promoted to a paid
  cloud job.

The official suites for I-043, I-046, I-047, I-048, I-049, and I-050
are updated to this amended contract: model-dependent paths install a
synthetic fixture first; a new (or amended) case asserts
`MODEL_NOT_INSTALLED` when the required pack is absent; ABI cases
install the fixture and then still assert `MODEL_ABI_UNVERIFIED`.
DEV-PURE proposal / lock / provenance behavior is otherwise unchanged
and still does not claim real inference.

## P5 — deferred

Real weight download, real inference, ready-gates on these sessions,
run-SAM / run-SAM2 / run-BiRefNet / run-temporal-inpaint entrypoints,
V-008–V-014 and V-015–V-022, production FTS/RAG, and I-016–I-019 /
I-035 / I-055 / I-059 / I-061 remain out of this slice.
I-043–I-050, I-030, and I-037 remain partial.
