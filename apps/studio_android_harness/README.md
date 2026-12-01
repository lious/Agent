# studio_android_harness

Same-box Android target for the Linux + Web + Android loopback harness.
It runs shared `BuiltinCompute` locally and can ping the Linux
`loopback_compute_server` through `adb reverse`.

This is not physical-device E2E, not XD-010, and not authenticated
device transport. See `tools/3platform/README.md`.
