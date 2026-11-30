# s10 Kokoro-82M Linux runtime evidence (Increment 4.53)

This directory records the official Linux Kokoro-82M v1.0 run path
landed in Increment 4.53 and the objective V-014 probe run on this
host. It is not a V-014 pass. The human intelligibility median was
not invented. Official Chinese gold was not invented.

- `contract.json` — runtime pins, license disclosure, and non-claims
- `v014-report.json` — objective probe report (CER, NaN/clip, unknown
  phonemes, offline network). `remainingAcceptanceMet` is false.
- `reviews.md` — short review notes

Runtime toolchain (outside the git work tree, not committed):

- `/workspace/toolchains/kokoro-src` at
  `dfb907a02bba8152ca444717ca5d78747ccb4bec`
- `/workspace/toolchains/misaki-src` at
  `fba1236595f2d2bf21d414ba6e57d25256afada3`
- `/workspace/toolchains/kokoro-runtime/` (venv, wrapper, official
  `config.json` and `voices/af_heart.pt` / `zf_xiaoxiao.pt`)

The already-installed official pack
`/workspace/studio-model-packs/kokoro-82m@1.0.0/versions/1.0.0/kokoro-v1_0.pth`
was verified and was not re-downloaded. Increment 4.52 evidence in
`s10-kokoro-82m-official-pack-v1/` stays frozen.
