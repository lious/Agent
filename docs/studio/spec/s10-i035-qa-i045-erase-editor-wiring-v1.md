# S10 I-035 QA loop and I-045 erase-session editor wiring (Increment 4.89)

This supplement binds a web-safe QA check/fix-proposal loop and a
guarded erase-session review to the editor UI. Official I-035 stays
`planned`. Official I-045 stays `partial`. SQLite `user_version`
stays 9. Frozen QaService / RepairPlanner / ReviewSession,
EraseLayerSession, and VideoEraseSession sources and tests are not
rewritten. `EraseLayerSession.proposeSmartMask` is not called.

## QA loop

`QaCheckCoordinator.evaluate` inspects a `QaTimelineSnapshot` for:

- black-frame ranges and inter-clip gaps
- caption overlap, safe-margin, and duration bounds
- loudness ceiling violations
- missing media links

Findings are never auto-passed (`QA_AUTO_PASS_FORBIDDEN`). Fix
proposals apply only after explicit user acceptance
(`QA_UNGATED_AUTO_ACCEPT_FORBIDDEN`) and never mutate a locked or
manual caption (`QA_LOCKED_CAPTION_PROTECTED`). An accepted fix is a
single undoable transaction with a before/after audit log.

## Erase session

`EraseSessionEngine` stages brush, polygon, or smart-mask region
proposals. Locked tiles cannot be painted (`ERASE_LOCKED_REGION_PROTECTED`).
Accept requires a side-by-side review and an explicit user accept
(`ERASE_REVIEW_REQUIRED`, `ERASE_UNGATED_AUTO_ACCEPT_FORBIDDEN`).
Honesty flags stay false: `i035Claimed`, `i045Claimed`,
`autoPassEnabled`.

## UI

`QaAndEraseWorkbenchPanel` is wired into FoundationApp and
WebStudioApp. The honesty badge is “code-layer QA & erase wiring /
I-035 planned, I-045 partial”.
