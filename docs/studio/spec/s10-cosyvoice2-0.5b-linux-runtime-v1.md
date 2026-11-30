# s10 official Linux CosyVoice2-0.5B run path and V-015 probe bindings v1 (Increment 4.55)

Status: official PLAN plus an implementation slice.
Base `0c565bdd6e05ce0dc7e3580ad666f8d17ddc90ef` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment continues the same
model and feature as Increment 4.54: `cosyvoice2-0.5b@1.0.0` for I-050 /
V-015. It is not typography, XD v1.8, schema v10, I-004 attach, the
next official pack (SAM / LaMa / BiRefNet), or a Kokoro leftover, and
it does not invent `rnnoise@1.0.0` or a SCUNet Studio pack id.

## R1 — scope and non-claims

This increment officializes the already-planned s8s / s8o / s8u Linux
CosyVoice2 run path that
[s10 cosyvoice2-0.5b official pack pin v1](s10-cosyvoice2-0.5b-official-pack-pin-v1.md)
recorded as missing, and implements that path so it loads the
already-installed official pack through the shared
`packages/studio_model_install` module. Feature code must not invent a
second downloader. The pack is not re-downloaded unless the pin is
missing or a pinned digest fails.

It does not invent a fake clone engine, does not use unofficial or
third-party quantizations, does not include CosyVoice-ttsfrd or treat
it as covered by CosyVoice Apache-2.0, does not eval arbitrary pack
YAML or execute pack scripts, does not invent a CUDA/GPU success this
machine does not have, does not claim TTS is singing, does not claim
lip-sync, does not claim mobile zero-shot clone is ready, does not
overwrite source media, does not auto-promote a missing local model to
a paid cloud job, does not mint a Studio signature, and does not mark
the pack licensed or granted. CosyVoice3 / OpenVoiceV2 do not replace
the CosyVoice2 ABI. `user_version` stays 9. `LICENSE.core` is not
touched. Weight files and wetext FST assets are not committed.

## R2 — official runtime pin

s8o: “CosyVoice2-0.5B代码/官方卡Apache-2.0为零样本克隆桌面主目标”.
s8s: official code and official HF card are Apache-2.0; default
authorized zero-shot clone is the desktop local target;
`sample_rate=24000` comes from the official yaml; the runtime path is
reference `prompt_speech_16k` plus accurate `prompt_text` and target
text → speaker embedding / speech tokens / LLM → flow → HiFT 24 kHz
waveform; tokenizer / embedding / codec / normalizer dependencies
enter the SBOM and are not covered by the top-level license alone.
Product initial policy is 3..15s of net voiced reference audio, not an
upstream guarantee. TTS is not singing. Voice clone does not guarantee
lip-sync. High-quality clone on a phone is not proven by this desktop
routine.
s8u: a missing local model is not auto-promoted to a paid cloud job;
`MODEL_NOT_INSTALLED` and `MODEL_ABI_UNVERIFIED` stay named errors.
s8o: the application must not eval arbitrary CosyVoice YAML or execute
pack scripts; the official yaml is compiled to a fixed schema.

The official Linux runtime is:

- inference library: FunAudioLLM/CosyVoice, source revision
  `074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc` (same revision as the
  Increment 4.54 Apache-2.0 LICENSE pin)
- official submodule: shivammehta25/Matcha-TTS
  `dd9105b34bf2be2230f4aa1e4769fb586a3c824e` (MIT; official
  `mel_spectrogram` feat extractor)
- official default normalizer: wetext 0.0.4 (Apache-2.0) with FST
  assets from official pengzhendong/wetext revision
  `887eec2274a4502b9252185d0e6ee4614687c475`. CosyVoice-ttsfrd is not
  included.
- official CPU torch 2.3.1+cpu / torchaudio 2.3.1+cpu / onnxruntime
  1.18.0 CPU. `weights_only=True`. No CUDA is claimed.
- model payload: the already-installed official pack
  `/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0/`
  (catalog sha256
  `d82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5`,
  19 files, 4856505002 bytes, sourceRevision
  `eec1ae6c79877dbd9379285cf8789c9e0879293d`)
- entry: `studio-cosyvoice-run`
  (`tools/spikes/cosyvoice/studio_cosyvoice_run.py`), official CPU,
  installed outside the git work tree
- output: 24 kHz mono float waveform; inference network requests = 0

A missing pack is `MODEL_NOT_INSTALLED`. A missing or failed official
runner is `MODEL_ABI_UNVERIFIED`. Manual editing stays possible
(ADR 0237). The Dart API is `CosyVoiceLinuxRuntime` in
`packages/studio_voice`. Frozen I-050 tests are not rewritten,
including the pre-existing wiring-test failure already present at 4.53
and 4.54.

This slice does not invent the full `native/studio_inference/` or
`workers/studio_torch_local/` product framework listed in s8o. The
already-planned s8s Linux CosyVoice2 path plus this official source
install are the official bindings landed here.

## R3 — V-015 measurements

V-015 remainingAcceptance stays exactly:

可懂度/主观相似度中位目标≥3.5/5；未授权/已撤销输入执行=0；撤销后新生成与缓存命中=0；不得日志泄embedding。

The official probe is `python tools/spikes/cosyvoice/run_probe.py
--profile <FROZEN_PROFILE> --report artifacts/acceptance/V-015.json`
(also `tools/acceptance/cases/v015.py`). `--report` writes only that
path and does not also write in-tree evidence. Objective clauses that
can be honestly measured on this host are recorded: unauthorized /
revoked execute = 0, no embedding in runner JSON, no NaN/clip if audio
is generated, and offline network request count = 0. The human
intelligibility / similarity median is not invented and is not
measured. Official Chinese gold is not invented.

V-015 stays blocked and I-050 stays partial unless official
remainingAcceptance is actually fully met. Because the human median
cannot be invented, V-015 is not marked passed and I-050 is not marked
complete. 87-task counts stay 0/62/12/13 in this increment.

## R4 — deferred

Human intelligibility / similarity listening, official Chinese gold,
CharacterRepository installer injection, typography, cross-device
v1.7/v1.8, schema v10, I-004 attach, paid APIs, SAM / LaMa / BiRefNet,
and every later model pack remain out of this slice. T-4 and the
overall program stay unfinished.
