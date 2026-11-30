# ADR 0328 — Official whisper-base@1.0.0 pin, upstream-digest verify, filesystem store, and HTTP Range transport

## Status

Accepted for Increment 4.45. Owner grant t189u / t190u authorizes
downloading official model weights and advancing one model and one
feature at a time, uninstalling an earlier pack if cloud disk is
insufficient. This supersedes the earlier ban on downloading production
weights. It does not authorize opening paid APIs or paid cloud jobs,
merging to main, marking real-inference / real-device / store-release /
paid-API acceptance as passed without meeting official
remainingAcceptance, inventing unrelated product surfaces, downloading
every pack at once, or committing weight files into git.

## Decision

The first official pack is `whisper-base@1.0.0` (s8o / s8r / s10), the
whisper.cpp multilingual Whisper base ggml, not `base.en` and not a
different model family. RNNoise stays built-in and has no pack id.

The official artifact, independently confirmed on 2026-11-30
(Asia/Shanghai) from the official whisper.cpp download script location
and the Hugging Face LFS pointer / `X-Linked-ETag`, is:

- URL: `https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin`
- filename: `ggml-base.bin`
- size: `147951465` bytes
- sha256: `60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe`

Production verify is that pinned official upstream digest and size, plus
recorded MIT license evidence for code and weights, listed separately.
The DEV trusted-signature map is not a production publisher root
(Increment 3.74) and is not filled with a forged Studio signature.
Missing commercial-grant evidence stays `unknown` / missing with
`allow_with_warning` per s1c / 1C. The pack is not marked already
licensed or granted, and `grantRef` is not minted.

The shared generic module `packages/studio_model_install` is extended
with a durable filesystem store, an HTTP Range transport, and uninstall.
Feature code must not invent a second downloader. The pack root is
outside the git work tree (`/workspace/studio-model-packs`). Weight
files are not git-added.

Manual editing stays possible when a pack is missing (ADR 0237). A
missing local model is not auto-promoted to a paid cloud job (s8u).
I-046 `requestCloudAsr` stays `TOOL_NOT_ALLOWED`. `user_version` stays 9.
`LICENSE.core` is not touched. Typography, cross-device v1.7/v1.8,
schema v10, I-004 attach, and later packs are not started.

No official Linux whisper.cpp runtime, V-009 probe, or gold fixtures
exist in this checkout. This increment does not invent a run-Whisper
product surface or report a fake runtime success. V-009
remainingAcceptance stays unmet and V-009 stays blocked. I-046 stays
partial.

## Consequences

`whisper-base@1.0.0` can be downloaded, sha256-verified, installed, and
uninstalled through the shared module. V-009 still requires a real
whisper.cpp runtime, official gold/probe paths, CER/WER ≤ 20% on clean
speech, word-timestamp median error ≤ 200 ms, 20 silence/music segments
with no directly auto-accepted hallucination, noise grouping, and the
human-review items that were not performed. 87-task counts stay
0 complete / 62 partial / 12 planned / 13 blocked.

## Evidence

`docs/implementation/evidence/s10-whisper-base-official-pack-v1/`.

## Follow-up

The next increment should take the next already-official pack and
feature, one at a time, and may uninstall this pack if disk is
insufficient. Do not start Demucs, SAM, LaMa, Qwen, Kokoro, CosyVoice,
ACE-Step, Stable Audio, YuE, or a video provider pack in the same
slice as a new first download. Do not invent `rnnoise@1.0.0`. Do not
mark V-009 passed until official remainingAcceptance is actually met.
Do not open paid APIs. Do not merge to main. Do not commit weights.
