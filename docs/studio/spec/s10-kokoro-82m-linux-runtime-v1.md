# s10 official Linux Kokoro-82M run path and V-014 probe bindings v1 (Increment 4.53)

Status: official PLAN plus an implementation slice.
Base `b8f6475512aecef092f715665c7556f2a6f2488d` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment continues the same
model and feature as Increment 4.52: `kokoro-82m@1.0.0` for I-049 /
V-014. It is not an RNNoise, typography, XD v1.8, schema v10, I-004
attach, CosyVoice, or I-050 clone slice, and it does not continue
RealESRGAN / SCUNet / video, Demucs, or Whisper leftovers.

## R1 — scope and non-claims

This increment officializes the already-planned s8s / s8o / s8u Linux
Kokoro run path that
[s10 kokoro-82m official pack pin v1](s10-kokoro-82m-official-pack-pin-v1.md)
recorded as missing, and implements that path so it loads the
already-installed official pack through the shared
`packages/studio_model_install` module. Feature code must not invent a
second downloader. The pack is not re-downloaded unless the pin is
missing or the pinned digest fails.

It does not invent a fake TTS engine, does not use unofficial or
third-party quantizations, `kokoro-v0_19.pth`, or the sherpa-onnx
`kokoro-multi-lang-v1_0` tarball in place of the official pin, does
not copy espeak-ng-data as if Kokoro Apache-2.0 covered it, does not
hide or relicense eSpeak GPL, does not silently skip unknown phonemes,
does not hard-truncate long text, does not claim TTS is singing, does
not overwrite source media, does not auto-promote a missing local
model to a paid cloud job, does not mint a Studio signature, and does
not mark the pack licensed or granted. It does not invent
`rnnoise@1.0.0` or a new SCUNet Studio pack id. `user_version` stays
9. `LICENSE.core` is not touched. Weight files and pretrained voice
tensors are not committed.

## R2 — official runtime pin

s8o: “Kokoro-82M v1.0 Apache-2.0为轻TTS默认候选”; “手机Kokoro需音素/依赖/资源gate；未通过可显式用OS已下载离线voice。”
s8s: official code/weights are Apache-2.0 with 24 kHz mono output; the
model selects a pretrained voice and is not zero-shot cloning; official
graph ABI is int64 phoneme tokens (with boundaries), float style
`[1,256]`, float speed → float waveform; style is selected by phoneme
length from the official voice tensor; L and style_dim come from pack /
official config metadata; long text is split on legal phoneme
boundaries and is not hard-truncated; language / dictionary / token
mismatch reports `PHONEME_UNSUPPORTED`. Official sherpa examples pack
espeak-ng-data; eSpeak GPL is not covered by Kokoro Apache; a
closed-source mobile build must not copy that pack as-is. Official
Misaki is Apache-2.0 and does not license its optional GPL dependency.
s8u: a missing local model is not auto-promoted to a paid cloud job;
`MODEL_NOT_INSTALLED`, `MODEL_ABI_UNVERIFIED`, and
`PHONEME_UNSUPPORTED` stay named errors.

The official Linux runtime and frontend are:

- inference library: hexgrad/kokoro 0.9.4, source revision
  `dfb907a02bba8152ca444717ca5d78747ccb4bec` (same revision as the
  Increment 4.52 Apache-2.0 LICENSE pin; the repository has no git tags)
- G2P frontend: official hexgrad/misaki 0.9.4, source revision
  `fba1236595f2d2bf21d414ba6e57d25256afada3` (Apache-2.0)
- English OOD-word fallback: system Debian espeak-ng 1.52.0+dfsg-5,
  library `/usr/lib/x86_64-linux-gnu/libespeak-ng.so.1`, data
  `/usr/lib/x86_64-linux-gnu/espeak-ng-data`, license GPL-3. This is
  not copied into the Studio pack or the git work tree and is not
  relicensed as Apache-2.0. Process isolation is not claimed to waive
  GPL.
- Chinese G2P: official misaki[zh] (`pypinyin` MIT, `jieba` MIT). A
  Chinese CER is not reported in this slice because official Chinese
  gold is not invented.
- official config.json from hexgrad/Kokoro-82M (sha256
  `5abb01e2403b072bf03d04fde160443e209d7a0dad49a423be15196b9b43c17f`,
  2351 bytes): `style_dim` 128, `n_token` 178, context 512 (max 510
  phoneme chars plus BOS/EOS)
- official pretrained voice tensors from the same Hugging Face repo,
  not a second Studio pack id. Default American English voice
  `af_heart.pt` (sha256
  `0ab5709b8ffab19bfd849cd11d98f75b60af7733253ad0d67b12382a102cb4ff`,
  523425 bytes, shape `[510, 1, 256]`). Style used at inference is
  `pack[len(ps)-1]`, matching official `KPipeline.infer`.
- model payload: the already-installed official pack
  `/workspace/studio-model-packs/kokoro-82m@1.0.0/versions/1.0.0/kokoro-v1_0.pth`
  (sha256 `496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4`,
  327212226 bytes)
- entry: `studio-kokoro-run`
  (`tools/spikes/kokoro/studio_kokoro_run.py`), official CPU torch,
  installed outside the git work tree
- output: 24 kHz mono float waveform; unknown phonemes raise
  `PHONEME_UNSUPPORTED`; inference network requests = 0

A missing pack is `MODEL_NOT_INSTALLED`. A missing or failed official
runner is `MODEL_ABI_UNVERIFIED`. Manual editing stays possible
(ADR 0237). The Dart API is `KokoroLinuxRuntime` in
`packages/studio_voice`. Frozen I-049 tests
`packages/studio_voice/test/i049_dialogue_speech_test.dart` and
`i049_sentence_split_test.dart` are not rewritten.

This slice does not invent the full `native/studio_inference/` or
`workers/studio_torch_local/` product framework listed in s8o. The
already-planned s8s Linux Kokoro path plus this official kokoro /
misaki install are the official bindings landed here.

## R3 — V-014 measurements

V-014 remainingAcceptance stays exactly:

净文本回识别CER目标≤10%且人工可懂度中位≥4/5；拼接无NaN/clip；未知音素明确报错；离线网络请求=0。

The official probe is `python tools/spikes/kokoro/run_probe.py
--profile <FROZEN_PROFILE> --report artifacts/acceptance/V-014.json`
(also `tools/acceptance/cases/v014.py`). Objective clauses that can be
honestly measured on this host are recorded: splice NaN/clip, unknown
phoneme errors, offline network request count, and English net-text
re-recognition CER only along the already-official, non-invented
whisper.cpp 1.9.6 + `whisper-base@1.0.0` Linux path. Official Chinese
gold is not invented, so a Chinese CER is not reported. The human
intelligibility median is not invented and is not measured.

V-014 stays planned and I-049 stays partial unless official
remainingAcceptance is actually fully met. Because the human median
cannot be invented, V-014 is not marked passed and I-049 is not marked
complete. 87-task counts stay 0/62/12/13 in this increment.

## R4 — deferred

Human intelligibility listening, official Chinese gold, CharacterRepository
wiring, typography, cross-device v1.7/v1.8, schema v10, I-004 attach,
source-interval crop, MP4 burn-in, I-043 SAM/LaMa, I-044 SAM2, CosyVoice,
I-050 clone inference, paid APIs, and every later model pack remain out
of this slice. T-4 and the overall program stay unfinished.
