# Official Linux BiRefNet general run path

Increment 4.61 officializes the already-planned s6b / s8o Linux
BiRefNet general run path for the already-installed
`birefnet-general@1.0.0` pack.

- Source (outside the git work tree): official ZhengPeng7/BiRefNet
  `847fd9c325820b8b1649306d9f5afe0daf937f39`
- Runtime venv: `/workspace/toolchains/birefnet-runtime`
- Wrapper: `/workspace/toolchains/birefnet-runtime/bin/studio-birefnet-run`
- In-tree launcher: `tools/spikes/birefnet/studio-birefnet-run`
- Official probe: `tools/spikes/birefnet/run_probe.py --report <path>`

This is not a V-011 pass. The probe writes only the `--report` path
and does not also write in-tree evidence when that path is outside
the repo. `trust_remote_code` is not used.
