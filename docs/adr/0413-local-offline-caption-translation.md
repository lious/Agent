# ADR 0413 — Local offline multilingual caption translation

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 9.02 / @字幕导出

## Context

Whisper word-timed captions need offline en→zh (and similar) translation that
preserves timestamps and never overwrites hand-edited protected segments.

## Decision

1. **Web-safe Dart contracts** (`CaptionTranslationRequest` / `Segment` /
   `Result`, `LocalCaptionTranslator`, `UnavailableLocalCaptionTranslator`,
   `CaptionTranslationMerger`) keep `dart:io` out of `studio_document` and
   report protected skips honestly.
2. **`tools/local_translate/`** drives Argos Translate 1.11.0 (CTranslate2
   OpenNMT) with the `translate-en_zh-1.9` package cached outside the repo at
   `/workspace/models/translate/` and a venv at `/workspace/venv-translate`.
3. E2E prints `E2E OK` only when offline neural inference runs
   (`performsModelInference=true`), timestamps match, and Chinese output is
   non-empty.

## Consequences

- Model weights / venv / `build/` stay out of git.
- Does not modify `studio_editor_ui`, ledgers, `LICENSE.core`, or SQLite v9.
