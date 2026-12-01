# Evidence — s10 YuE2 official pack pin (Increment 4.68)

Timezone: Asia/Shanghai (UTC+8).

This folder records the official `yue2-3b@1.0.0` pin-and-install
(`m-a-p/YuE2-3B` + `m-a-p/YuE2-Vae`) after a live anonymous check
showed official V-017 `stabilityai/stable-audio-open-small` is
gated (HTTP 401, `GatedRepo`). Weights live under
`/workspace/studio-model-packs` and are not committed.

- `contract.json` — pin identity, V-017 gated status, non-claims
- `official-pin.json` — catalog and per-file official digests
- `install-report.json` — shared-module install result
- `YuE2-3B.LICENSE` — official CC BY-NC 4.0 weight license
- `YuE.MODEL_LICENSE` — official GitHub personal-creator addendum
- `YuE.Apache-2.0.LICENSE` — official GitHub code license
- `YuE2-3B.README.md` — official model card
- `v017-gated/` — exact anonymous 401 / gated API evidence
- `reviews.md` — plan binding, acceptance gates, non-claims
