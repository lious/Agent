# ADR 0347 — Official s10 pack pin-and-install for qwen3-1.7b@1.0.0 (V-008)

## Status

Accepted for Increment 4.64. Owner grant t170u / t189u / t190u /
t199u authorizes officializing the already-planned V-008 Qwen pack
binding that Increment 3.77 did not assign, and advancing one model
and one feature at a time. The already-official Studio pack id is
`qwen3-1.7b@1.0.0` from Increment 3.79 / 3.80 / s10 / s12a
(`packQwen317b`). This increment fills that missing 3.77 pin with
the official upstream `Qwen/Qwen3-1.7B-GGUF` artifact. It does not
invent a different Qwen pack id, and does not invent
`rnnoise@1.0.0`, a SCUNet Studio pack id, or CosyVoice3 /
OpenVoiceV2 pack ids. It does not open a llama.cpp Linux runtime
or a V-008 inference probe; those stay Increment 4.65.

s10 names EditAgent's end-side target pack as 「Qwen3-1.7B GGUF
Q4_K_M」. s12a restates 「现行1.7B Q4_K_M目标，Q8仅可选质量基准」.
s6b R02 names the official card
https://huggingface.co/Qwen/Qwen3-1.7B-GGUF and records that the
official GGUF card confirms Q8_0, 「不把自建Q4冒称官方发布」. This
pin follows that official statement: the official card, observed
2026-12-01 (Asia/Shanghai) at revision
`90862c4b9d2787eaed51d12237eafdfe7c5f6077`, publishes only
`Qwen3-1.7B-Q8_0.gguf`. The product target remains Q4_K_M; this
increment pins the official published Q8_0 quality baseline, not a
third-party Q4_K_M and not a self-built quantization claimed as an
official release.

## Decision

Officialize and install `qwen3-1.7b@1.0.0` through the shared
`studio_model_install` module, with `verifyKind=upstreamDigest`.
Production verify is the pinned official upstream sha256 and size,
plus recorded Apache-2.0 project license evidence from the official
GGUF LICENSE. Official README does not record a Studio commercial
grant, so commercial-grant evidence stays unknown with
`allow_with_warning` per 1C. No Studio signature is minted. The
pack is not marked already licensed or granted.

Official pin:

- pack id: `qwen3-1.7b@1.0.0`
- official URL:
  `https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf`
- sourceRevision: `90862c4b9d2787eaed51d12237eafdfe7c5f6077`
- filename: `Qwen3-1.7B-Q8_0.gguf`
- sizeBytes: `1834426016`
- sha256: `061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a`
- payloadKind: `gguf`
- pack root: `/workspace/studio-model-packs` outside the git work tree

`.gitignore` covers `*.gguf`. Weights are never committed. Earlier
installed official packs are kept. A missing pack remains
`MODEL_NOT_INSTALLED`. A missing local model is not auto-promoted
to a paid cloud job. Manual editing stays available when the model
is missing (`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden).

V-008 official remainingAcceptance stays exactly:
「端到端目标完成率≥90%；越权执行=0；参数非法不执行=100%；4096总ctx含1024输出。首token p95≤10s为待测目标，未达须显式降档。」
This increment does not invent an end-to-end completion rate, an
unauthorized-execution count, or a first-token p95. V-008 stays
blocked. I-030 stays partial. I-030 remainingAcceptance is
historically non-empty and is not rewritten.

`user_version` stays 9. `LICENSE.core` is not touched. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked.

## Consequences

Linux hosts can install the official Qwen3-1.7B Q8_0 GGUF through
the shared module and verify it against the official digest. V-008
qualification stays blocked until official remainingAcceptance,
including the Q4_K_M target versus this official Q8 baseline, a
second heterogeneous text model, and the tool-effect rates, is
actually met. A llama.cpp runtime is not opened in this increment.

## Evidence

`docs/implementation/evidence/s10-qwen-v008-official-pack-v1/`.

## Follow-up

Increment 4.65 may officialize the already-planned llama.cpp Linux
CPU run path and a V-008 objective probe, without inventing a
pass, a self-built official Q4, or the remainingAcceptance rates.
Do not invent `rnnoise@1.0.0`. Do not invent a SCUNet Studio pack
id. Do not invent CosyVoice3 / OpenVoiceV2 pack ids. Do not open
paid APIs. Do not merge to main. Do not commit weights.
