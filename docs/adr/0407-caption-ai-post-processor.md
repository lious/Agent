# ADR 0407 — Caption AI Post-Processor (8.04)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 8.04
- Baseline tip before cherry-pick: `50749ba9160d69f77fc97907b1aa16cf9b212786`
- Source commit (teammate clone, unchanged): `37f9b4b2e4c9c3d58311262d3d6bb2b3f36d6f91`

## Context

Whisper word timestamps (7.01) need deterministic line-breaking, glossary
replacement, and bilingual timeline alignment before burn-in / export. The
processor must stay Web-safe and must never invent ASR timestamps.

## Decision

Add pure Dart `CaptionPostProcessor` in `packages/studio_document`
(zero `dart:io`): CJK/Latin display-width line breaks with pause/punctuation
preference, glossary rules that preserve word timings, bilingual overlap /
misalignment checks with deterministic alignment suggestions, and honest
skipping of hand-edited protected cues.

## Honesty boundaries

This is post-processing of existing word timings. It does not run Whisper,
does not invent timestamps, and does not claim platform caption certification.

## Consequences

Workbench UI wiring lands in Increment 8.05.
