# Increment 4.55 reviews

## What landed

A real Linux official FunAudioLLM/CosyVoice
`074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc` CPU run path that loads
the already-installed official `cosyvoice2-0.5b@1.0.0` pack through
`packages/studio_model_install`. The official yaml is sha256-gated
and bound as a fixed compiled schema; HyperPyYAML is not used. The
official default normalizer is wetext 0.0.4 with pinned local FST
assets; CosyVoice-ttsfrd is not included. Official `torch.load` uses
`weights_only=True`. A missing pack is `MODEL_NOT_INSTALLED`. A
missing runner is `MODEL_ABI_UNVERIFIED`. Consent and revoke, when a
ledger is provided, are required before inference and embeddings are
not written into runner JSON.

## What was measured

On this Linux cloud host, with the official CosyVoice example prompt
and prompt_text, a short technical smoke target `你好。` produced a
24 kHz waveform (28800 samples, 1.2s) with no NaN or clip (peak
0.5520). Offline network request count was 0. Unauthorized and
revoked execute counts are 0. Runner JSON has no embedding keys.
Post-revoke cache hits are 0 because this slice does not implement a
clone embedding cache. The official example prompt is 3.48s total and
about 2.64s net voiced under a simple energy VAD, which is outside
the product 3..15s net-voiced target; that policy is not an upstream
guarantee and was not silently padded.

## What was not claimed

The human intelligibility / similarity median was not invented and
was not measured. Official Chinese gold was not invented. V-015
remains blocked. I-050 remains partial. 87-task counts stay 0
complete / 62 partial / 12 planned / 13 blocked. TTS is not singing.
Lip-sync is not claimed. This Linux path does not prove mobile
zero-shot clone. The pack was not re-downloaded, not signed, and not
marked licensed or granted. CosyVoice-ttsfrd, CosyVoice3, and
OpenVoiceV2 were not used in place of the CosyVoice2 ABI. A CUDA
success was not invented on this CPU host.
