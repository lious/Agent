# s10 CosyVoice2-0.5B Linux runtime evidence (Increment 4.55)

This directory records the official Linux CosyVoice2-0.5B run path
landed in Increment 4.55 and the objective V-015 probe run on this
host. It is not a V-015 pass. The human intelligibility / similarity
median was not invented. Official Chinese gold was not invented.

- `contract.json` — runtime pins, license disclosure, and non-claims
- `v015-report.json` — objective probe report (NaN/clip, network
  requests, embeddings absent from runner JSON, unauthorized/revoked
  execute). `remainingAcceptanceMet` is false.
- `reviews.md` — short review notes

Runtime toolchain (outside the git work tree, not committed):

- `/workspace/toolchains/cosyvoice-src` at
  `074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc`
- official Matcha-TTS submodule at
  `dd9105b34bf2be2230f4aa1e4769fb586a3c824e`
- official wetext FST assets from pengzhendong/wetext
  `887eec2274a4502b9252185d0e6ee4614687c475` under
  `/workspace/toolchains/cosyvoice-runtime/assets/wetext/`
- `/workspace/toolchains/cosyvoice-runtime/` (CPython 3.10.22 CPU
  venv and wrapper `bin/studio-cosyvoice-run`)

The already-installed official pack
`/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0/`
was verified (catalog sha256
`d82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5`)
and was not re-downloaded. Increment 4.54 evidence in
`s10-cosyvoice2-0.5b-official-pack-v1/` stays frozen.
