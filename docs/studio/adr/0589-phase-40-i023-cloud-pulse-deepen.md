# ADR 0589 — I-023 cloud-verifiable Pulse deepen (official path)

- **Status**: Accepted (cloud deepen only; official I-023 still planned/unpassed)
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Owner bar**: t419u / launch honesty
- **Depends on**: ADR 0588 tip `fa4f73304d8791f6cf9cc78172985c0159b569ce`
- **Frozen**: do not edit `work-items` I-023 acceptance strings

## Decision

1. Inventory existing I-023 / Pulse prepare-poll-dispatch evidence and
   `CHAIN-audio-duck-loudness` (`reviewClaimed=false`).
2. Add cloud tests that exercise the **official** prepare → poll → dispatch
   path (`pumpPolicy=pulse-event-poll-max2000us`), not iterate+sleep workarounds.
3. Cover mute/solo routing, ring bounds, pause/rebind on simulated sink switch,
   and pulse length ±1 sample at unit/native level.
4. Land bounded Linux Pulse soak as `covered_cloud_pulse_soak` with
   `reviewClaimed=false` / acceptancePolicy false — **never** claim 真机 or
   60s A-V ≤20ms from cloud.
5. Keep GAP-I-023 `severity=official_open`.

## Cloud proved

| Check | Evidence |
| --- | --- |
| Mute/solo audible matrix | `commercial_i023_mute_solo_cloud_test.dart` **16/16** |
| ±1 sample PCM refuse | soak: `PLAYBACK_PCM_FILE` for sampleCount ±1 |
| Official pump policy | `pulse-event-poll-max2000us` + `eventSourcesDispatched>0` |
| Ring / server bounds | `ringHighWaterFrames≤8192`, `serverMaxBytes≤32768` during soak |
| Pause freezes presented | presentedSample unchanged across 200ms while paused |
| Device switch pause/rebind | rebind `studio_test`→`second`, epoch advances |
| Bounded underrun soak label | `covered_cloud_pulse_soak` via `run_private.py` |

Prior official-path surfaces remain: `pulse_smoke.py`, SDK
`timeline_audio_test.dart` (audio_service tag).

## Not claimed

- I-023 official acceptance / status complete
- 60s A-V ≤20ms
- Physical DAC / human hearing / 真机
- Store / paid / Web encode / I-010 / XD formal
- `CHAIN-audio-duck-loudness` as I-023 closeout

## Consequences

I-023 cloud ceiling for software-null-sink deepen is documented. Remaining
acceptance still requires 真机 soak under frozen profile. acceptancePolicy
`markI023Complete=false`.
