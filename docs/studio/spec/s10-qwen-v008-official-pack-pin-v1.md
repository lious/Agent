# s10-qwen-v008-official-pack-pin-v1

Increment 4.64 official pack pin-and-install for the already-named
Studio pack `qwen3-1.7b@1.0.0` (ADR 0347 / V-008). This is not a
llama.cpp runtime, not a V-008 pass, and not a self-built Q4 claimed
as an official release.

## Official identity

- Official Studio pack id: `qwen3-1.7b@1.0.0` (`packQwen317b`),
  already named in Increment 3.79 / 3.80, s10, s10-model-pack-ids,
  and s10-dev-run-model-entrypoints (I-030
  `EditAgentSession.proposeEditCommands`). Increment 3.77 did not
  assign a Qwen pack id; t170u fills that missing pin without
  inventing a new pack id.
- Official upstream: `Qwen/Qwen3-1.7B-GGUF` under the official
  `Qwen/` Hugging Face org, named by s6b R02.
- Official sourceRevision: `90862c4b9d2787eaed51d12237eafdfe7c5f6077`
  (official card main, observed 2026-12-01, Asia/Shanghai).
- Official published file: `Qwen3-1.7B-Q8_0.gguf` only. Official
  README lists `Quantization: q8_0`. Official llama.cpp quickstart
  uses `Qwen/Qwen3-1.7B-GGUF:Q8_0`.
- Official URL:
  `https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf`
- sizeBytes: `1834426016`
- sha256: `061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a`
- payloadKind: `gguf`
- verifyKind: `upstreamDigest`

s10 / s12a / V-008 remainingScope keep Q4_K_M as the product target
and Q8 as the official quality baseline. s6b R02: 「官方Qwen GGUF卡确认Q8_0，不把自建Q4冒称官方发布。」 This pin does not use a
third-party Q4_K_M and does not invent `qwen2.5-3b-instruct-q4km@1.0.0`
or `qwen3-4b-instruct-q4km@1.0.0`.

## License

Official Apache-2.0 LICENSE from official
`Qwen/Qwen3-1.7B-GGUF` at the same revision, termsSha256
`5de36594c10839788a8c589443a8ef9d8b8d17c65a1b5807206ae037fc36c6bd`.
`licenseStatus=unknown`, `grantRef` null, warning
`LICENSE_EVIDENCE_MISSING`, `allow_with_warning`. No Studio grant or
signature is minted.

## Install

Install through `packages/studio_model_install/bin/install_official_pack.dart`
and `ModelPackInstaller` into
`/workspace/studio-model-packs/qwen3-1.7b@1.0.0/versions/1.0.0/Qwen3-1.7B-Q8_0.gguf`.
`.gitignore` covers `*.gguf`. Weights are not committed. Earlier
official packs are kept. A missing pack remains `MODEL_NOT_INSTALLED`.
A missing local model is not auto-promoted to a paid cloud job.
Manual editing stays available when the model is missing.

## V-008 / I-030

V-008 official remainingAcceptance stays exactly:
「端到端目标完成率≥90%；越权执行=0；参数非法不执行=100%；4096总ctx含1024输出。首token p95≤10s为待测目标，未达须显式降档。」

V-008 stays blocked. I-030 stays partial. I-030 remainingAcceptance
is historically non-empty and is left unchanged. This increment does
not invent tool-effect rates, a first-token p95, or a Q4 official
release. A llama.cpp runtime is not opened.

## Non-claims

No llama.cpp / XCFramework runtime. No V-008 pass. No unofficial
quantization. No `rnnoise@1.0.0`, new SCUNet, CosyVoice3, or
OpenVoiceV2 pack ids. `user_version` stays 9. `LICENSE.core` is
untouched. Typography, XD v1.8, schema v10, and I-004 attach are
not started.
