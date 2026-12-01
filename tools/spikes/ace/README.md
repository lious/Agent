# ACE-Step 1.5 Linux CPU spike

Official `ACE-Music/ACE-Step-1.5` CPU run path for the installed
`acestep-1.5@1.0.0` snapshot. Weights live under
`/workspace/studio-model-packs` and are never committed. The
toolchain lives under `/workspace/toolchains/acestep-src` and
`/workspace/toolchains/acestep-runtime`.

This is not a V-016 pass. Listening-review medians and official
promotional speed as an SLA are not invented.

- Setup: `tools/spikes/ace/setup_runtime.sh`
- Runner: `tools/spikes/ace/studio_acestep_run.py`
- Wrapper: `/workspace/toolchains/acestep-runtime/bin/studio-acestep-run`
- Probe: `tools/spikes/ace/run_probe.py --report /external/path.json`
