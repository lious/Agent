# Evidence — S10 Web / Linux build walkthrough v1

Increment 4.77 / ADR 0360 implements t205u item 3: a real
`flutter build web` and Linux desktop build, plus cleanup of the
leftover `apps/studio_web` analyzer info finding.

- `contract.json` records frozen counts and remainingAcceptance
  strings.
- `build-report.json` records the exact build commands, exit codes,
  durations, and artifact sizes from this host (Asia/Shanghai).
- `reviews.md` holds three independent reviews (plan binding,
  acceptance gates, non-claims).

Official V-017 card:
https://huggingface.co/stabilityai/stable-audio-open-small

This bundle does not claim V-017 or V-025 passed, does not include
model weights, and does not include `build/` artifacts.
