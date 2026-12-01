# ADR 0352 — Official Linux CPU runtime and V-018 probe for YuE2

## Status

Accepted for Increment 4.69. Owner grant t170u / t189u / t190u / t199u
authorizes continuing official model work one item at a time. Increment
4.68 already pinned and installed `yue2-3b@1.0.0` after official V-017
`stabilityai/stable-audio-open-small` was live-checked as gated
(HTTP 401, `GatedRepo`). This increment officializes the already-planned
Linux CPU run path and a V-018 objective probe. It does not invent a
V-018 pass, a 3-clip listening median, a generic cover interface, or
downloadable vocal/instrumental audio stems. RNNoise has no pack id and
one is not invented. A new SCUNet Studio pack id is not invented.
CosyVoice3 / OpenVoiceV2 do not get a new invented Studio pack id.
Typography, XD v1.8, schema v10, and I-004 attach are not started.

## Decision

s8d already names official `m-a-p/YuE2-3B + YuE2-Vae` and the staged
API `plan → generate_semantic → synthesize → decode`, 48 kHz stereo.
Native Vocal/Ins parts are symbolic score voices, not official
downloadable audio stems. V-018 remainingAcceptance stays
「3份plan可roundtrip无字段丢失；3段生成至少2段审听≥3.5/5；分轨SR/时码对齐；缺许可默认警告而非商业硬阻。」
Cover is verified only as the official `cot="melody"` + supplied ABC
path; a generic cover interface is not invented.

Official source is `multimodal-art-projection/YuE` at
`1116bea76032bee5668e5f097294d082fa0b84f0` (`yue2-infer` 0.1.6,
official main observed at Increment 4.68). The official snapshot
wheels recorded in the pack are 0.1.3 and 0.1.5; the runtime uses the
pinned official source tree rather than those wheels. Official
YuE2-3B AR/NAR dtype is already `bfloat16` and official YuE2-Vae
dtype is `float32`; this is the official preset, not a host-only
deviation. This 15 GiB host used `memory_budget_gib=10` and a short
official-API token budget (ABC max 64, semantic max 75, official ODE
32 steps) so a ~3 s 48 kHz stereo clip could finish on CPU.

The runner `/workspace/toolchains/yue2-runtime/bin/studio-yue2-run`
loads only the verified local snapshot
`/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0/` after
checking `officialSnapshotCatalogDigest`
`4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0`.
Execution is offline (`HF_HUB_OFFLINE=1`, `TRANSFORMERS_OFFLINE=1`,
`networkRequestCount=0`). `trust_remote_code` is not used; classes
come from the pinned source tree.

The probe at the planned path `tools/spikes/yue2/run_probe.py`
accepts `--report /external/path.json` and does not also write
in-tree evidence. Dart `Yue2LinuxRuntime` follows the same
`MODEL_NOT_INSTALLED` / `MODEL_ABI_UNVERIFIED` / allow_with_warning
conventions as `AceStepLinuxRuntime`. Frozen tests are not rewritten.

License evidence stays `unknown`, `grantRef` null,
`LICENSE_EVIDENCE_MISSING`, `allow_with_warning`. A missing
commercial grant is not a commercial hard block. No Studio signature
or grant is minted.

## Consequences

V-018 stays blocked because listening medians were not invented and
remainingAcceptance is unmet. Official remainingAcceptance is
unchanged. Weights and wav files are not committed. `LICENSE.core` is
untouched. SQLite `user_version` stays 9. Earlier official packs are
kept. The next increment may officialize the next already-planned
model or feature item without inventing a pass.
