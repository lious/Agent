# ADR 0336 — Official Linux Kokoro-82M run path for the installed kokoro-82m@1.0.0 pack

## Status

Accepted for Increment 4.53. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment continues the same model and feature
as Increment 4.52 (`kokoro-82m@1.0.0` / I-049 / V-014). It does not
start the next pack. RNNoise has no pack id and one is not invented.
A new SCUNet Studio pack id is not invented. RealESRGAN / SCUNet /
video leftovers already closed as implementable in Increment 4.51, and
Demucs and Whisper leftovers already closed as implementable in
Increment 4.47–4.49, are not continued.

## Decision

Officialize the already-planned s8s / s8o / s8u Linux Kokoro run path
now that Increment 4.52 has pinned and installed the official pack,
plus a Linux CPU run path that loads that already-installed pack
through official hexgrad/kokoro 0.9.4 (source revision
`dfb907a02bba8152ca444717ca5d78747ccb4bec`) and official
hexgrad/misaki 0.9.4 G2P (source revision
`fba1236595f2d2bf21d414ba6e57d25256afada3`).

The official `.pth` is not re-downloaded. Official pretrained voice
tensors (`voices/*.pt`) and `config.json` from the same
hexgrad/Kokoro-82M repository are runtime assets, not a second Studio
pack id, and live outside the git work tree. No Studio signature is
minted and the pack is not marked licensed or granted.

Unknown phonemes raise `PHONEME_UNSUPPORTED`. Official
`KModel.forward` silently filters vocab misses, and official
`KPipeline` may pass `unk=''`; this run path maps tokens strictly and
errors instead of skipping. Long text is split on legal phoneme
boundaries and is not hard-truncated. TTS is not singing. Inference is
offline: Hugging Face downloads are disabled and new network sockets
are counted and refused after load.

The G2P frontend is official Misaki (Apache-2.0). English OOD-word
fallback uses the already-installed system Debian espeak-ng
1.52.0+dfsg-5 (GPL-3). That copyleft component is not covered by
Kokoro or Misaki Apache-2.0, is not copied into the Studio pack or the
git work tree, and is not relicensed. Process isolation is not claimed
to waive GPL. A closed-source mobile build must not treat this path as
a license to ship espeak-ng-data under Apache-2.0. Chinese G2P uses
official misaki[zh]; official Chinese gold is not invented, so a
Chinese CER is not reported.

The shared module `packages/studio_model_install` remains the only
downloader. The run path verifies the pinned official upstream sha256
`496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4`
and size `327212226`, and does not re-download unless the pin is
missing or that digest fails. A missing pack is `MODEL_NOT_INSTALLED`.
A missing or failed official runner is `MODEL_ABI_UNVERIFIED`. Manual
editing stays possible when the runtime or pack is missing (ADR 0237).
A missing local model is not auto-promoted to a paid cloud job.
Unofficial or third-party quantizations, `kokoro-v0_19.pth`, and the
sherpa-onnx `kokoro-multi-lang-v1_0` tarball are not used in place of
the official pin. Source media is never overwritten.

V-014 official remainingAcceptance stays exactly: 「净文本回识别CER目标≤10%且人工可懂度中位≥4/5；拼接无NaN/clip；未知音素明确报错；离线网络请求=0。」 This increment does not rewrite it. The human
intelligibility median is not invented. Official Chinese gold is not
invented. If the objective clauses (splice no NaN/clip, unknown-phoneme
errors, offline network = 0, and English net-text re-recognition CER
along the already-official whisper.cpp + whisper-base path) can be
honestly measured on this host, they are recorded. V-014 and I-049 are
not marked complete unless official remainingAcceptance is actually
fully met. Because the human median cannot be invented, V-014 stays
planned even when the measured objective clauses pass.

`user_version` stays 9. `LICENSE.core` is not touched. Weight files
and pretrained voice tensors are not git-added.

The Dart API is `KokoroLinuxRuntime` in `packages/studio_voice`.
Frozen I-049 suites under `packages/studio_voice/test/` are not
rewritten.

## Consequences

Linux hosts can run real official Kokoro-82M v1.0 inference on the
installed official pack and emit objective V-014 measurements.
Qualification stays planned while the human intelligibility median is
unmet. Counts stay 0 complete / 62 partial / 12 planned / 13 blocked
unless a later increment actually meets the frozen remainingAcceptance.
The next pack is not started.

## Evidence

`docs/implementation/evidence/s10-kokoro-82m-linux-runtime-v1/`.
Increment 4.52 evidence in
`docs/implementation/evidence/s10-kokoro-82m-official-pack-v1/`
stays frozen.

## Follow-up

Do not mark V-014 passed until official remainingAcceptance is
actually met, including the human intelligibility median, which this
increment does not invent. Do not invent official Chinese gold. Do not
invent `rnnoise@1.0.0`. The next increment may take the next
already-official pack and feature, one at a time, or continue V-014 if
a real human intelligibility review becomes available. Do not open paid
APIs. Do not merge to main. Do not commit weights. Do not copy
espeak-ng-data as if Kokoro Apache covered it. Do not claim TTS is
singing.
