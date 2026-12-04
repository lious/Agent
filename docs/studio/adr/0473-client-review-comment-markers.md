# ADR 0473 — Client review comment markers, resolutions, and packet export

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 21.03

## Context

Phase 21 covers program loudness compliance, dialogue-driven B-roll
placement, client review notes, and shot-level grade transfer.
Increment 14.04 already ships an offline review-comment engine under
`packages/studio_document/lib/src/review/` (`ReviewCommentItem`,
`ReviewCommentThread`, `ReviewCommentsException`). Editors still need
a complementary, Web-safe *client review session* path: time-range
markers with severity and assignment, deterministic filtering,
unresolved-comment conflict clustering, a typed resolution audit
trail, and a shareable review packet — without replacing or renaming
the Phase 14 types. The work belongs in a new
`lib/src/review_comments/` module, must stay Web-safe (no `dart:io`,
no dart2js-unsupported 64-bit integer literals), must not claim a
reserved ADR number in the originating clone, and must not wire the
default workbench (reserved for a later assembly increment).

## Decision

1. **Public names stay non-colliding.** Exceptions and error codes
   are `ClientReviewException` / `ClientReviewCodes`. Phase 14 types
   `ReviewCommentItem`, `ReviewCommentThread`, and
   `ReviewCommentsException` are left untouched in `src/review/`.
   Both libraries can be exported together. The only
   `studio_document.dart` change is one appended
   `export 'src/review_comments/review_comments.dart';`.

2. **`ReviewComment` / `ReviewSession`** model a single-point or
   inclusive time-range marker with severity (`blocker` /
   `should_fix` / `nit` / `praise`), status (`open` / `in_progress`
   / `resolved` / `wontfix`), author, assignee, body, attachment
   refs, and thread replies. `ReviewCommentStore` is an immutable
   pure-functional store: deterministic filters by status, severity,
   assignee, author, time range, and keyword; `detectConflicts`
   clusters unresolved items by a default 1000 ms point window or
   by intersecting ranges; `resolve` / `reopen` / `wontFix` /
   `startProgress` append a `ReviewResolutionEvent` audit trail and
   reject illegal transitions or unknown IDs with a stable
   `ClientReviewException` code.

3. **`ReviewPacketExporter`** emits a canonical `ReviewPacket`
   (unresolved counts and conflict clusters) whose key-sorted JSON
   and `canonicalHash` (`sha256:…`) round-trip byte-identically, plus
   a Markdown resolution checklist sorted by timecode. This is a
   planner / packet writer; it does not talk to a network, write
   files, or import `dart:io`. Integer bounds saturate at the
   JS-safe maximum `(1 << 53) - 1` and never use `1 << 63` or int64
   max literals.

## Consequences

- New `lib/src/review_comments/` sources and
  `test/review_comments_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals. Phase 14 `src/review/` sources
  are unchanged.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p21-review-comments` @
  `6c9cd05e322a25e413dcbe2d5c0b882578dd4898` into
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_document`: 0 issues
  - `dart test packages/studio_document`: **839/839**
    (baseline 820 + **19/19** in `review_comments_test.dart`)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. The source clone was not modified (HEAD remained
  `6c9cd05e322a25e413dcbe2d5c0b882578dd4898`, working tree clean).
