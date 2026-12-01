# Evidence — S10 FFmpeg LGPL hardware codec ports v1

Increment 4.78 / ADR 0361 implements t208u: an FFmpeg LGPL unified
hardware port layer and four thin native-bridge contracts.

- `contract.json` records frozen counts and remainingAcceptance
  strings. I-016–I-019 stay planned.
- `linux-ffmpeg-probe.json` is a live probe of this host's `ffmpeg
  -buildconf`, `ffmpeg -hwaccels`, `ffmpeg -encoders`, and
  `/dev/dri/renderD*`. The observed Debian FFmpeg is GPL-configured;
  no VAAPI render node is present.
- `reviews.md` holds three independent reviews (plan binding,
  acceptance gates, non-claims).

Official V-017 card:
https://huggingface.co/stabilityai/stable-audio-open-small

This bundle does not claim I-016–I-019 or V-017 / V-025 passed, does
not include model weights, and does not include `build/` artifacts.
