# s10 MobileSAM vit_t Linux runtime evidence (Increment 4.57)

This directory records the official Linux MobileSAM vit_t run path
landed in Increment 4.57 and the objective V-011 probe run on this
host. It is not a V-011 pass. The visible-object mask IoU median and
the fill-review median were not invented.

- `contract.json` — runtime pins, conversion disclosure, and non-claims
- `v011-report.json` — objective probe report (locked-region pixel
  change, processing network requests, official padding inverse).
  `remainingAcceptanceMet` is false.
- `reviews.md` — short review notes

Runtime toolchain (outside the git work tree, not committed):

- `/workspace/toolchains/mobilesam-src` at
  `f706ad9c4eb7f219c00d9050e46328518ffb65d2`
- `/workspace/toolchains/mobilesam-runtime/` (CPython 3.10.22 CPU
  venv and wrapper `bin/studio-mobilesam-run`)

The already-installed official checkpoint
`/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt`
was verified (sha256
`6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f`)
and was not re-downloaded. Increment 4.56 evidence in
`s10-mobilesam-vit-t-official-pack-v1/` stays frozen.
