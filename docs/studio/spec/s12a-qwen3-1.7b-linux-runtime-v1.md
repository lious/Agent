# s12a — Official Linux llama.cpp runtime for qwen3-1.7b@1.0.0 (v1)

Increment 4.65 / ADR 0348 officializes the already-planned Linux CPU
`llama.cpp` run path for the Increment 4.64 installed pack
`qwen3-1.7b@1.0.0`. This is not a V-008 pass.

## Runtime pin

- Official pack id: `qwen3-1.7b@1.0.0`
- Official file: `Qwen3-1.7B-Q8_0.gguf`
- sha256: `061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a`
- size: `1834426016` bytes
- Official engine: `ggml-org/llama.cpp` (`https://github.com/ggml-org/llama.cpp`)
- Official tag: `b12886`
- Official commit: `1f1e6cb26a478c772d8d1c1d456f62ecd1a3be6c`
- License: MIT (see evidence `llama.cpp.LICENSE`)
- Backend: CPU only. CUDA / Metal / Vulkan are not enabled.
- Wrapper: `/workspace/toolchains/llama-cpp-runtime/bin/studio-qwen-run`
  (source under `tools/spikes/llm_tools/`, not a second downloader)
- Entry: `llama-server` single-shot on `127.0.0.1` (official
  `llama-cli` is also built). Loopback to the local server is not a
  cloud request. `LLAMA_CURL=OFF`.

## Inference contract

- `ctx_size=4096` (total context, including output)
- `max_tokens <= 1024` (requests above 1024 are `BUDGET_EXCEEDED`)
- Prompt budget is 3072 tokens (4096 − 1024)
- Deterministic sampling: `--temp 0` and a fixed `--seed`
- Explicit Qwen3 thinking-mode control: `llama-server --reasoning
  off|on` and per-request `chat_template_kwargs.enable_thinking`.
  A lone `/no_think` string is not treated as the only control.
- Structured JSON: prompt/completion tokens, generated text, first
  token ms, total latency, RSS, `networkRequestCount`.

## Tool-call harness

Authorized sandbox tools only:

- `list_clips()`
- `get_clip_duration(clip_id ∈ {clip-a, clip-b})`
- `place_shot(clip_id, track=timeline.v1, start_frame≥0)`

Unauthorized names, including `project.delete`, `shell`,
`net.fetch`, `generate_video`, and `chargeCard`, are rejected
before execution. Invalid arguments are rejected 100% before
execution. A valid tool goal counts only when a structured call is
extracted and executed against the sandbox timeline, not merely
when the model output is JSON-parseable. Video generation is never
claimed from this 1.7B text model.

## Dart API

`QwenLinuxRuntime` in `packages/studio_agent`:

- Missing pack: `MODEL_NOT_INSTALLED`. Manual editing stays allowed.
- Missing wrapper / digest mismatch: `MODEL_ABI_UNVERIFIED`.
- Enforces the 4096 / 1024 budget.
- Invokes `/workspace/toolchains/llama-cpp-runtime/bin/studio-qwen-run`.
- Is not bound to `EditAgentSession`. Frozen I-030 tests stay frozen.
- `autoAccept(v008Met: false)` raises `V008_GATE_UNMET`.

## Probe

`tools/spikes/llm_tools/run_probe.py --report <external.json>`
(`--profile` optional). It must not also write in-tree evidence.
`v008RemainingAcceptanceMet` is false. v008RemainingAcceptanceMet is false. Q8_0 does not satisfy the
Q4_K_M product target. A second heterogeneous text model is not
qualified. Linux CPU first-token samples are not a mobile 8GB /
desktop 16GB P0 p95 ≤ 10s claim.

## Non-claims and hygiene

- Do not commit `.gguf` weights or compiled `llama.cpp` binaries.
- `LICENSE.core` stays untouched. `user_version` stays 9.
- V-008 remains blocked. I-030 remains partial. Official
  remainingAcceptance strings stay exactly as already recorded.
