# Official Linux CosyVoice2-0.5B run path (Increment 4.55)

Loads the already-installed official `cosyvoice2-0.5b@1.0.0` snapshot
through official FunAudioLLM/CosyVoice
`074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc` on CPU. The official yaml
is sha256-verified and bound as a fixed compiled schema; HyperPyYAML
is not used. Official `torch.load` uses `weights_only=True`. The
official default normalizer is wetext 0.0.4 with pinned
`pengzhendong/wetext` FST assets; CosyVoice-ttsfrd is not included.

```sh
# toolchain lives outside the git work tree
tools/spikes/cosyvoice/setup_runtime.sh

/workspace/toolchains/cosyvoice-runtime/bin/studio-cosyvoice-run \
  --text "你好。" \
  --prompt-text "希望你以后能够做的比我还好呦。" \
  --prompt-wav /workspace/toolchains/cosyvoice-src/asset/zero_shot_prompt.wav \
  --output-json /tmp/cv2.json \
  --output-wav /tmp/cv2.wav

python tools/spikes/cosyvoice/run_probe.py \
  --profile SMALL-AI-linux-cloud \
  --report /tmp/V-015.json
```

`--report` writes only the given path and does not also write in-tree
evidence. Missing pack is `MODEL_NOT_INSTALLED`. Missing runner is
`MODEL_ABI_UNVERIFIED`. TTS is not singing. Lip-sync is not claimed.
This Linux path does not prove mobile zero-shot clone.
