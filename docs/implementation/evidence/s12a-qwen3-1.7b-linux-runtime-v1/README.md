# s12a-qwen3-1.7b-linux-runtime-v1

Increment 4.65 evidence for the official Linux CPU `llama.cpp`
runtime and V-008 objective probe on the already-installed
`qwen3-1.7b@1.0.0` (`Qwen3-1.7B-Q8_0.gguf`) pack.

Timezone: Asia/Shanghai (UTC+8).

## Contents

- `contract.json` — runtime pin, budgets, and non-claims
- `probe-report.json` — objective smoke-fixture measurements
- `reviews.md` — three real reviews (plan binding, acceptance
  gates, non-claims)
- `llama.cpp.LICENSE` — official MIT license text from
  `ggml-org/llama.cpp` tag `b12886`

Weights and compiled `llama.cpp` binaries are not stored here.
The official GGUF remains under `/workspace/studio-model-packs`.
The official CPU build lives under `/workspace/toolchains/llama-cpp-src`.
The wrapper is `/workspace/toolchains/llama-cpp-runtime/bin/studio-qwen-run`.

`v008RemainingAcceptanceMet` is false. This is not a V-008 pass.
