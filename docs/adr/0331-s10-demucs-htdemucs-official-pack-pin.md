# ADR 0331 — Official demucs-htdemucs@1.0.0 pin and upstream-digest verify

## Status

Accepted for Increment 4.48. Owner grant t189u / t190u authorizes
downloading official model weights and advancing one model and one
feature at a time, uninstalling an earlier pack if cloud disk is
insufficient. This uses the shared `studio_model_install` module
already landed in Increment 4.45. It does not authorize opening paid
APIs or paid cloud jobs, merging to main, marking real-inference /
real-device / store-release / paid-API acceptance as passed without
meeting official remainingAcceptance, inventing unrelated product
surfaces, downloading every pack at once, or committing weight files
into git. It does not invent `rnnoise@1.0.0`. It does not continue
Whisper leftovers already closed as implementable in Increment 4.47.

## Decision

The next official pack is `demucs-htdemucs@1.0.0` (s8o / s8r / s10),
the official facebookresearch/demucs v4 Hybrid Transformer `htdemucs`
single model, not the `htdemucs_ft` four-model bag, and not an
unofficial or third-party quantization. RNNoise stays built-in and has
no pack id. The already-installed `whisper-base@1.0.0` pack is kept;
cloud disk is sufficient, so no earlier pack is uninstalled.

The official artifact, independently confirmed on 2026-11-30
(Asia/Shanghai) from `demucs/remote/files.txt` and
`demucs/remote/htdemucs.yaml` as released in v4.0.1
(`ef66d254cd6d558e207eeff2c4b8d053db2e77dd`, mapping unchanged at main
`e976d93ecc3865e5757426930257e200846a520a`) and from a HEAD of the
official `dl.fbaipublicfiles.com` object, is:

- URL: `https://dl.fbaipublicfiles.com/demucs/hybrid_transformer/955717e8-8726e21a.th`
- filename: `955717e8-8726e21a.th`
- size: `84141911` bytes
- sha256: `8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4`
- sourceRevision: facebookresearch/demucs v4.0.1
  `ef66d254cd6d558e207eeff2c4b8d053db2e77dd`

The official LocalRepo checksum is only the first eight hex digits of
the sha256 (the `8726e21a` filename suffix). Production verify is the
full pinned official upstream digest and size, plus recorded MIT
project license evidence. The DEV trusted-signature map is not a
production publisher root (Increment 3.74) and is not filled with a
forged Studio signature. Missing commercial-grant evidence stays
`unknown` / missing with `allow_with_warning` per s1c / 1C. The pack
is not marked already licensed or granted, and `grantRef` is not
minted.

Install goes through the shared generic module
`packages/studio_model_install`. Feature code must not invent a second
downloader. The pack root is outside the git work tree
(`/workspace/studio-model-packs`). Weight files, including `*.th`, are
not git-added. The official payload kind is `torch-th`. Install
verifies the pinned digest and does not unpickle the checkpoint.
Untrusted `payloadKind` `pickle` / YAML `!new` / `trust_remote_code`
remain refused.

Manual editing stays possible when a pack is missing (ADR 0237). A
missing local model is not auto-promoted to a paid cloud job (s8u).
Missing pack is `MODEL_NOT_INSTALLED`; missing runtime is
`MODEL_ABI_UNVERIFIED`. `V010_GATE_UNMET` must not auto-accept.
`user_version` stays 9. `LICENSE.core` is not touched. Typography,
cross-device v1.7/v1.8, schema v10, I-004 attach, source-interval crop,
MP4 burn-in, and later packs are not started.

V-010 official remainingAcceptance stays exactly: 「已知混音SI-SDR改善目标≥3dB；输出无NaN/clip；含residual重建相对RMS误差≤1e-5；10段语音主观中位≥3.5/5。」
This increment does not invent a Linux htdemucs run path or report a
fake runtime success. The 10-clip subjective median is not invented.
V-010 stays blocked. I-047 stays partial.

## Consequences

`demucs-htdemucs@1.0.0` can be downloaded, sha256-verified, installed,
and uninstalled through the shared module. This is not a Demucs
inference runtime. V-010 still requires a real htdemucs run path, the
objective SI-SDR / NaN / clip / residual measurements, and a 10-clip
subjective median ≥ 3.5/5 that this increment does not invent.
87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked.

## Evidence

`docs/implementation/evidence/s10-demucs-htdemucs-official-pack-v1/`.

## Follow-up

The next increment may officialize the already-planned s8r Linux
htdemucs run path now that this pack is installed, or take the next
already-official pack and feature, one at a time, and may uninstall a
pack if disk is insufficient. Do not invent the 10-clip subjective
median. Do not invent `rnnoise@1.0.0`. Do not mark V-010 or I-047
complete until official remainingAcceptance is actually met. Do not
open paid APIs. Do not merge to main. Do not commit weights. Do not
continue inventing Whisper leftovers.
