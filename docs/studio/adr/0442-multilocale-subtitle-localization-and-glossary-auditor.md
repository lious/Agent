# ADR 0442 — Multi-locale subtitle tracks, glossary compliance, and bundle export

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 15.04 / @字幕导出

## Context

Phase 15 needed a Web-safe document model for multi-language subtitle
tracks: BCP-47 locales, a translation workflow with lock protection, a
terminology glossary that can refuse or rewrite terms, locale-aware
timing compliance, and deterministic batched SRT / WebVTT / ASS export
(including bilingual stacks and bidi isolation). The work must not
import `dart:io` into `packages/studio_document`, must not use
Dart2JS-unsafe int64-max sentinels (unbounded intervals stay `int?`),
and must not claim a live captioning or machine-translation service.

## Decision

1. **`Bcp47Locale`** / **`SubtitleLocaleTrack`** / **`LocalizedSubtitleCue`**
   record an immutable per-locale track. Tags are normalized with a
   conservative RFC 5646 / BCP-47 structural check and infer
   `LocaleScriptFamily` (`latin` / `cjk` / `rtl` / `other`) plus a
   default RTL flag. Cues carry source and optional translated text,
   optional primary/secondary bilingual binding, and a workflow status
   of `untranslated` / `machineDraft` / `reviewed` / `locked`. A locked
   cue cannot be rewritten (`MULTILOCALE_CUE_LOCKED`). Duplicate ids,
   illegal times, and malformed structure throw stable
   `MultilocaleSubtitleCodes`. Schema id is
   `studio.multilocaleSubtitles.v1`.

2. **`TranslationGlossary`** stores `doNotTranslate` and locale-specific
   term entries, with optional case-sensitive and whole-word Latin
   matching (CJK uses substring). `detectViolations` reports missing
   target terms and leaked do-not-translate phrases in canonical order.
   `suggestReplacements` applies deterministic auto-replace suggestions
   to unlocked cues and reports locked cues instead of mutating them.

3. **`LocaleTimingComplianceAuditor`** applies differentiated reading
   rules by script family (Latin: 20 CPS / 42 chars/line; CJK: 13 CPS /
   18 chars/line; RTL: 17 CPS / 38 chars/line; all default to 2 lines
   and 700–7000 ms dwell). `maxDwellMs` is nullable and means “no upper
   bound” — never an int64-max sentinel. The auditor flags CPS, line
   length, line count, dwell, reversed/zero-duration, and overlap
   issues. It also batch-exports monolingual or bilingual-stacked SRT,
   WebVTT, and ASS with Unicode bidi isolates, sorted locale keys, and
   a canonical JSON manifest / hash round-trip.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`. New localization
  sources contain no `0x7fff…` or `1 << 63` literals.
- This is a document-layer planner and exporter. It does not invent
  translations, call a machine-translation API, write files itself, or
  wire chrome into the default workbench (reserved for Increment 15.05).
