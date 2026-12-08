# I-023 cloud inventory (ADR 0589)

Timezone: Asia/Shanghai. `reviewClaimed=false`. Official I-023 remains **planned/unpassed**.

## Existing surfaces (pre-0589)

| Surface | Path | Official prepare→poll→dispatch? | Notes |
| --- | --- | --- | --- |
| Pulse smoke | `tools/acceptance/audio_sink/pulse_smoke.py` | yes (`pumpPolicy=pulse-event-poll-max2000us`, `eventSourcesDispatched`) | pause/seek/resume/rebind/underrun/device-lost; not 真机; not 60s A-V |
| Private Pulse harness | `tools/acceptance/audio_sink/run_private.py` | harness only | dbus-run-session + null sinks |
| SDK timeline Pulse | `packages/studio_sdk/test/timeline_audio_test.dart` (`@Tags(['audio_service'])`) | yes via workspace playback | ring ≤8192; pause/seek/rebind; needs Pulse env |
| CHAIN-audio-duck-loudness | commercial E2E | no (duck/LUFS, not Pulse clock) | `reviewClaimed=false`; not I-023 |
| I-023 varispeed/drift/downmix probes | `packages/studio_*_probe` | adjacent DSP only | underrun not claimed closed |
| GAP-I-023 | coverage matrix | official_open | probes underrun_not_claimed (pre-0589) |

## ADR 0589 adds

| Surface | Result |
| --- | --- |
| `commercial_i023_mute_solo_cloud_test.dart` | **16/16** mute/solo audible routing + honesty |
| `pulse_cloud_soak.py` → `covered_cloud_pulse_soak` | **passed** under `run_private.py`: ±1 sample refuse, 8s soak, ring≤8192, pause freeze, rebind to `second` |

## Still needs 真机 / official acceptance

- 60s A-V ≤20ms on physical DAC
- Human hearing / store / paid gates
- Do **not** mark I-023 complete from cloud
