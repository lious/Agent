# s10 model-pack load/ready/drain/unload and memory-budget v1 (Increment 3.75)

Status: official PLAN plus a DEV/interface implementation slice.
Base `461bd043d29451e96da0327257e1e3461a54b02c` was clean and matched
origin/feat/studio-foundation-20261125 before editing. This binds the
remainder of the [s10.md](s10.md) 模型管理 sentence that
[install v1](s10-model-pack-install-v1.md) M8 deferred:
load/ready/drain/unload are independent states; busy must not unload the
pointer; memory budget includes weights + KV + temporary buffers + the
media panel; file size is not peak RAM. It is not a real inference
runtime, not a production weight download, and not V-008–V-013 or
V-015–V-018 qualification.

## L1 — scope and non-claims

t166u and t167u remain in force: model-dependent features depend on the
shared generic module; a feature that requires several packs may be used
only when every required pack is in the required state. This increment
adds a state-machine and budget-admission API on
`packages/studio_model_install`. It does not invent a per-feature
loader, a llama.cpp or XCFramework runtime, a profiler surface, or a
new product UI. It does not download production weights, fill the disk,
or mark V-008–V-013 or V-015–V-018 passed.

The bound interface:

- lives in the same generic module as install/update
- uses only small synthetic fixtures and declared memory accounts
- records a pointer state and a reserved peak-RAM total; it does not map
  real weights into process memory or call an inference backend
- does not write ProjectDocument or change user_version (stays 9)
- does not instantiate production FTS/RAG, rewrite frozen I-036
  `fts5Enabled==false` assertions, apply a CraftProposal, or call
  CommandCoordinator
- does not invent art-page widget APIs, production publisher roots, or
  default-entrypoint chrome
- does not start I-035, I-055, I-059, I-061, or I-016–I-019

I-030 remains partial. Counts stay 0 complete / 62 partial / 12 planned /
13 blocked unless a later official status change is honest. T-4 / the
overall program stay unfinished.

## L2 — independent pointer states

Install (on disk, after verify) and the pointer states are independent.
An installed pack starts with no held pointer, which is the `unload`
state. The four official pointer states are `load`, `ready`, `drain`,
and `unload`. They are not collapsed into a single loaded boolean.

Legal transitions:

- `unload` → `load` by `load`, and only if the pack is installed
- `load` → `ready` by `markReady`
- `ready` → `drain` by `drain`
- `load` → `unload` by `unload` when not busy (cancel a load that never
  became ready)
- `drain` → `unload` by `unload` when not busy
- `unload` → `unload` by `unload` is idempotent
- `drain` → `drain` by `drain` is idempotent

Illegal transitions (including `ready` without `load`, `unload` from
`ready` without `drain`, `load` while already `load`/`ready`/`drain`,
and `markReady` from any state other than `load`) are
`MODEL_PACK_ILLEGAL_STATE`. `load` of a pack that is not installed is
`MODEL_NOT_INSTALLED` and names the pack.

At most one pointer is held per packId.

## L3 — busy must not unload the pointer

`beginUse` is allowed only in `ready` and increments a busy count.
`endUse` decrements it and must not go below zero
(`MODEL_PACK_ILLEGAL_STATE` if it would). `beginUse` in `drain`,
`load`, or `unload` is `MODEL_PACK_NOT_READY` and names the pack.

`drain` is allowed while busy: the pointer stops accepting new use but
keeps the in-flight count. `unload` while the busy count is greater
than zero is `MODEL_PACK_BUSY`, names the pack, and must leave the
pointer and its reservation in place.

## L4 — memory budget accounting

A `load` supplies a declared `ModelMemoryAccount` with four components:
weights, KV, temporary buffers, and the media panel, plus a file size
for contrast only. Peak RAM is the sum of those four components.
File size must not be used as peak RAM and must not decide admission.

`load` is admitted only when `reservedPeakRam + account.peakRam` is less
than or equal to the module memory budget. Otherwise it is
`MODEL_PACK_MEMORY_INSUFFICIENT`, names the pack, and must not change
any already-held pointer. Reservation is held in `load`, `ready`, and
`drain`, and released only on a successful `unload`.

This is fixture-provable accounting, not a process-memory profiler and
not a claim that a real model fits in device RAM.

## L5 — feature gates

The 3.74 install gate stays: every required pack must be installed, or
`use` refuses with `MODEL_NOT_INSTALLED` naming the missing pack ids.

A feature may also require packs to be `ready`. That feature may run
only when every required pack is installed and every ready-required pack
is in `ready`. If all required packs are installed but one or more
ready-required packs are not `ready`, `use` refuses with
`MODEL_PACK_NOT_READY` and names those pack ids, in declaration order.
It must not run a partial set and must not silently substitute another
pack that is ready.

Manual editing stays possible while a pack is missing, not loaded, or
not ready (ADR 0237). A missing or not-ready local model must not be
auto-promoted to a paid cloud job (s8u). Local recovery options remain
`retry`, `changeParams`, and `supplement`.

## L6 — errors

- `MODEL_NOT_INSTALLED` — as in install v1; also if `load` targets a
  pack that is not installed
- `MODEL_PACK_NOT_READY` — a ready-required pack is not in `ready`, or
  `beginUse` is not in `ready`
- `MODEL_PACK_BUSY` — `unload` while the pointer is busy
- `MODEL_PACK_MEMORY_INSUFFICIENT` — the declared peak RAM would exceed
  the module memory budget
- `MODEL_PACK_ILLEGAL_STATE` — a transition or `endUse` that the
  state machine does not allow
- `MODEL_MISSING_BLOCKS_MANUAL_EDIT` — already official in ADR 0237;
  must not be raised on the default path
- `PAID_CLOUD_AUTO_PROMOTE_FORBIDDEN` — already official in install v1

## L7 — deferred

Real weight download, real mapping of weights into process memory, real
llama.cpp / XCFramework / on-device inference, production publisher
roots, and V-008–V-013 / V-015–V-022 remain out of this slice.
I-030 remains partial.
