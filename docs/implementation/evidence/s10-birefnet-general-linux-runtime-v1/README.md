# s10-birefnet-general-linux-runtime-v1

Increment 4.61 evidence for the official Linux BiRefNet general run
path and the objective V-011 probe.

- `contract.json` — runtime pin, conversion-route (none), and
  non-claims. This is not a V-011 or I-043 pass.
- `v011-report.json` — official probe output. Locked-region pixel
  change and processing network requests were measured. IoU and
  fill-review medians were not invented.
- `reviews.md` — notes on official source, load flags, and what was
  not claimed.

Out-of-tree runtime:

- source: `/workspace/toolchains/birefnet-src` at
  `847fd9c325820b8b1649306d9f5afe0daf937f39`
- venv: `/workspace/toolchains/birefnet-runtime`
- wrapper: `/workspace/toolchains/birefnet-runtime/bin/studio-birefnet-run`

The official probe writes only the `--report` path and does not also
write in-tree evidence when that path is outside the repo.
