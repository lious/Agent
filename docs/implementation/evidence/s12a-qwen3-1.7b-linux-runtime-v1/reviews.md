# Increment 4.65 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

Official Studio pack id remains exactly `qwen3-1.7b@1.0.0` from
Increment 3.79 / s10 / Increment 4.64. Official weights remain the
official `Qwen/Qwen3-1.7B-GGUF` file `Qwen3-1.7B-Q8_0.gguf` at
revision `90862c4b9d2787eaed51d12237eafdfe7c5f6077`, sha256
`061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a`,
size `1834426016`. Official source for this run path is
`ggml-org/llama.cpp` tag `b12886`, commit
`1f1e6cb26a478c772d8d1c1d456f62ecd1a3be6c`, MIT License. The CMake
build is CPU-only (`GGML_CUDA=OFF`, no Metal/Vulkan, `LLAMA_CURL=OFF`)
and lives outside the git work tree. Official inference uses
`ctx_size=4096`, `max_tokens <= 1024`, deterministic sampling
(`temperature=0`, fixed seed), and explicit Qwen3 thinking-mode
control via `--reasoning` plus `chat_template_kwargs.enable_thinking`.
The installed official GGUF is digest-verified before load. This
runtime does not invent a third-party or self-built official Q4_K_M.

The tool-call harness is bound to a sandbox fake timeline
(`list_clips`, `get_clip_duration`, `place_shot` on `timeline.v1`).
A valid tool goal is counted only when extraction and sandbox
execution succeed, not when JSON is merely parseable.

## Review 2 — acceptance gates

`QwenLinuxRuntime` fail-closes with `MODEL_NOT_INSTALLED` when the
pack is missing, and `MODEL_ABI_UNVERIFIED` when the official
wrapper or runtime is missing or a digest mismatches. Manual
editing stays available when the model is missing
(`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden). A missing
local model is not auto-promoted to a paid cloud job. A 1.7B text
model is not treated as a video generator.

Objective V-008 clauses measured on the smoke fixture set: a valid
`get_clip_duration(clip-a)` call was extracted and executed on the
sandbox timeline (result `5.0` seconds); unauthorized tools
proposed by the synthetic harness were rejected and
`unauthorizedExecuted=0`; invalid-argument calls were rejected
before execution (`invalidArgExecuted=0`); requests with
`max_tokens=2048` were `BUDGET_EXCEEDED`; an 8-token cap truncated
with `finish_reason=length`; a long prompt of 2428 tokens plus
output stayed within the 4096 context; cancellation returned
`CANCELLED`; first-token latency, wall seconds, and RSS were
measured on this Linux CPU host; processing network requests
(non-loopback) were 0. A 100-item held-out suite was not run. The
visible official remainingAcceptance rates and device P0 p95 are
not invented. `v008RemainingAcceptanceMet` is false. V-008 official
remainingAcceptance stays exactly: 「端到端目标完成率≥90%；越权执行=0；参数非法不执行=100%；4096总ctx含1024输出。首token p95≤10s为待测目标，未达须显式降档。」

`user_version` stays 9. `LICENSE.core` is untouched. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked. Weights and
compiled binaries are not committed. Earlier official packs are
kept.

## Review 3 — non-claims

This increment opens the official Linux CPU run path and a V-008
objective smoke probe only. It does not rewrite frozen I-030 /
I-034 / EditAgent tests and does not bind `QwenLinuxRuntime` to
`EditAgentSession`. It does not open an XCFramework or iOS delivery.
It does not invent a 100-item held-out ≥90% pass rate. It does not
claim the Q4_K_M product target is met by the official Q8_0 file.
It does not qualify a second heterogeneous text model on the same
set. Measured Linux CPU first-token times are not a mobile 8GB /
desktop 16GB P0 first-token p95 ≤ 10s claim. Local loopback to
`llama-server` is not a cloud job and is not a paid API. No video
generation success is claimed from this text model.

V-008 stays blocked. I-030 stays partial. I-030 and V-008
remainingAcceptance strings are left unchanged. This increment
does not claim I-030, V-008, I-034, V-019, or V-020 complete.
