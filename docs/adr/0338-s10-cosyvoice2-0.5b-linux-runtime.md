# ADR 0338 — Official Linux CosyVoice2-0.5B run path for the installed cosyvoice2-0.5b@1.0.0 pack

## Status

Accepted for Increment 4.55. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment continues the same model and feature
as Increment 4.54 (`cosyvoice2-0.5b@1.0.0` / I-050 / V-015). It does
not start the next pack (SAM / LaMa / BiRefNet). RNNoise has no pack
id and one is not invented. A new SCUNet Studio pack id is not
invented. CosyVoice3 / OpenVoiceV2 do not replace the CosyVoice2 ABI
and do not get a new invented Studio pack id. Kokoro leftovers already
closed as implementable in Increment 4.53 are not continued.

## Decision

Officialize the already-planned s8s / s8o / s8u Linux CosyVoice2 run
path now that Increment 4.54 has pinned and installed the official
pack, plus a Linux CPU run path that loads that already-installed pack
through official FunAudioLLM/CosyVoice (source revision
`074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc`, the same revision whose
Apache-2.0 LICENSE was recorded in Increment 4.54) and official
Matcha-TTS submodule `dd9105b34bf2be2230f4aa1e4769fb586a3c824e`.

The official snapshot is not re-downloaded unless the pin is missing
or a pinned digest fails. Official CosyVoice source, Matcha-TTS, the
Python 3.10 CPU venv, and official wetext FST assets live outside the
git work tree. No Studio signature is minted and the pack is not
marked licensed or granted. This host has no CUDA; the run path is
official CPU (`load_jit=False`, `load_trt=False`, `load_vllm=False`,
`fp16=False`). A CUDA/GPU success is not invented.

The official yaml (`cosyvoice2.yaml`, sha256
`0af2c0d010c477187c39f3e8fd5f1ae2e4e6f90ad03ba37c10ed6c6a87b05959`)
is verified and bound through a fixed compiled schema. HyperPyYAML /
`!new` / `!apply` evaluation is not used, and pack scripts are not
executed (s8o). Official `CosyVoice2Model.load` uses
`torch.load(..., weights_only=True)` at the pinned source revision.

The official default text normalizer is wetext 0.0.4. CosyVoice-ttsfrd
is not installed and is not treated as covered by CosyVoice Apache-2.0.
wetext FST assets are pinned from official `pengzhendong/wetext`
revision `887eec2274a4502b9252185d0e6ee4614687c475` (Git LFS oid
sha256 of `en/tn` and `zh/tn` tagger/verbalizer files) and loaded
locally; inference does not call ModelScope. Tokenizer / embedding /
codec / normalizer dependencies are recorded in the SBOM and are not
treated as covered by the top-level Apache-2.0 LICENSE alone.

The runtime path is reference `prompt_speech_16k` plus accurate
`prompt_text` and target text → speaker embedding / speech tokens /
LLM → flow → HiFT 24 kHz waveform. `sample_rate=24000` comes from the
official yaml. Product initial policy is 3..15s of net voiced
reference audio; that is not an upstream guarantee. TTS is not
singing. Voice clone does not guarantee lip-sync. This Linux/desktop
path does not prove mobile zero-shot clone is ready. A missing local
model is not auto-promoted to a paid cloud job. Embeddings are not
written into runner JSON or logs. Consent and revoke, when a ledger is
provided, are required before inference and are not bypassed.

The shared module `packages/studio_model_install` remains the only
downloader. A missing pack is `MODEL_NOT_INSTALLED`. A missing or
failed official runner is `MODEL_ABI_UNVERIFIED`. Manual editing stays
possible when the runtime or pack is missing (ADR 0237). Unofficial
quantizations are not used in place of the official pin. Source media
is never overwritten.

V-015 official remainingAcceptance stays exactly: 「可懂度/主观相似度中位目标≥3.5/5；未授权/已撤销输入执行=0；撤销后新生成与缓存命中=0；不得日志泄embedding。」 This increment does not rewrite it. The human
intelligibility / similarity median is not invented. Official Chinese
gold is not invented. Objective clauses that can be honestly measured
on this host are recorded. V-015 stays blocked and I-050 stays
partial unless official remainingAcceptance is actually fully met.
Because the human median cannot be invented, V-015 is not marked
passed. I-050 remainingAcceptance stays historically empty.

`user_version` stays 9. `LICENSE.core` is not touched. Weight files
and wetext FST assets are not git-added. The official probe writes
only the `--report` path and does not also write in-tree evidence when
that path is outside the repo.

The Dart API is `CosyVoiceLinuxRuntime` in `packages/studio_voice`.
Frozen I-050 suites are not rewritten, including the pre-existing
`i050_character_voice_wiring_test.dart` failure already present at
4.53 and 4.54.

## Consequences

Linux hosts can run real official CosyVoice2-0.5B zero-shot inference
on the installed official pack and emit objective V-015 measurements.
Qualification stays blocked while the human intelligibility /
similarity median is unmet. Counts stay 0 complete / 62 partial / 12
planned / 13 blocked unless a later increment actually meets the
frozen remainingAcceptance. The next pack is not started.

## Evidence

`docs/implementation/evidence/s10-cosyvoice2-0.5b-linux-runtime-v1/`.
Increment 4.54 evidence in
`docs/implementation/evidence/s10-cosyvoice2-0.5b-official-pack-v1/`
stays frozen.

## Follow-up

Do not mark V-015 passed until official remainingAcceptance is
actually met, including the human intelligibility / similarity median,
which this increment does not invent. Do not invent official Chinese
gold. Do not invent `rnnoise@1.0.0`. Do not invent a SCUNet Studio
pack id. The next increment may take the next already-official pack
and feature, one at a time, or continue V-015 if a real human review
becomes available. Do not open paid APIs. Do not merge to main. Do not
commit weights. Do not include CosyVoice-ttsfrd as if CosyVoice Apache
covered it. Do not claim TTS is singing or that lip-sync is ready.
Do not claim mobile zero-shot clone is ready from this Linux path.
