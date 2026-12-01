# Increment 4.64 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

Official Studio pack id is the already-named `qwen3-1.7b@1.0.0`
from Increment 3.79 / 3.80, s10, and s12a. Increment 3.77 did not
assign a Qwen pack id; t170u fills that missing official pin without
inventing a new pack id and without inventing
`qwen2.5-3b-instruct-q4km@1.0.0` or `qwen3-4b-instruct-q4km@1.0.0`.
Official upstream is `Qwen/Qwen3-1.7B-GGUF` under the official
`Qwen/` Hugging Face org, named by s6b R02. Official revision
`90862c4b9d2787eaed51d12237eafdfe7c5f6077`, observed 2026-12-01
(Asia/Shanghai), publishes only `Qwen3-1.7B-Q8_0.gguf`
(1,834,426,016 bytes, sha256
`061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a`),
matching official X-Linked-ETag / size. Official README lists
`Quantization: q8_0`. Official llama.cpp quickstart uses `Q8_0`.

s10 / s12a / V-008 keep Q4_K_M as the product target and Q8 as the
official quality baseline. s6b R02 already recorded that the
official GGUF card confirms Q8_0 and forbids claiming a self-built
Q4 as an official release. This pin is the official published Q8_0
file, not a third-party Q4_K_M and not a self-built quantization.

## Review 2 — acceptance gates

`ModelPackInstaller.downloadAndInstall` is the install path, with
`licenseStatus=unknown`, warning `LICENSE_EVIDENCE_MISSING`,
`grantRef` null, and `verifyKind=upstreamDigest`. Production verify
is the pinned official GGUF digest plus recorded Apache-2.0 project
license evidence from official
`Qwen/Qwen3-1.7B-GGUF` LICENSE at the same revision, termsSha256
`5de36594c10839788a8c589443a8ef9d8b8d17c65a1b5807206ae037fc36c6bd`.
Commercial-grant evidence stays unknown with `allow_with_warning`.
No Studio signature is forged. The pack is not marked already
licensed or granted.

The independently re-measured installed artifact at
`/workspace/studio-model-packs/qwen3-1.7b@1.0.0/versions/1.0.0/Qwen3-1.7B-Q8_0.gguf`
must match the pin. Weights are not committed. Pack root stays
outside the git work tree. `.gitignore` covers `*.gguf`.

Earlier installed official packs are kept: whisper-base@1.0.0,
demucs-htdemucs@1.0.0, realesrgan-x4plus@1.0.0, kokoro-82m@1.0.0,
cosyvoice2-0.5b@1.0.0, mobilesam-vit-t@1.0.0,
sam2.1-hiera-tiny@1.0.0, birefnet-general@1.0.0, and
lama-big@1.0.0. Missing pack remains `MODEL_NOT_INSTALLED`. A
missing local model is not auto-promoted to a paid cloud job.
Manual editing stays available when the model is missing
(`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden).
`user_version` stays 9. `LICENSE.core` is untouched. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked.

V-008 official remainingAcceptance stays exactly:
「端到端目标完成率≥90%；越权执行=0；参数非法不执行=100%；4096总ctx含1024输出。首token p95≤10s为待测目标，未达须显式降档。」
End-to-end completion rates, unauthorized-execution counts, and
first-token p95 are not invented. `v008RemainingAcceptanceMet`
stays false. V-008 stays blocked. I-030 stays partial. I-030
remainingAcceptance is historically non-empty and is left
unchanged.

## Review 3 — non-claims

This increment is pin-and-install only. It does not open a
llama.cpp or XCFramework Linux runtime, does not start a V-008
inference probe, and does not invent a self-built official Q4_K_M.
It does not invent `rnnoise@1.0.0`, a new SCUNet Studio pack id, or
CosyVoice3 / OpenVoiceV2 pack ids. Typography, XD v1.8, schema v10,
and I-004 attach are not started.

Remaining fields of I-043, V-011, I-044, V-012, I-010, V-009,
I-046, V-010, I-047, V-013, I-048, I-049, V-014, I-050, V-015,
I-033, I-005, I-012, I-001, I-003, I-025, and I-037 are not
touched. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」
stay listed. This increment does not claim V-008 or I-030 passed.
