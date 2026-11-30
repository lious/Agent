# ADR 0289 — s4 P1/P2 speed-mapping / reverse / freeze display-only DEV interface

Status: accepted Increment 3.91 plan plus DEV/interface implementation.
Base `30fe6c3fa8b19de7f817928addd892c9bcd26dd8` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s4 P1/P2 speed-mapping / reverse / freeze availability display DEV API v1](../studio/spec/s4-speed-mapping-display-v1.md).

s4 already writes that the first-opened UI constant-speed control is
linear rate 0.25..4x, that piecewise-linear TimeMap is expressible
in first-version data but curve-point editing stays phase-2, and
that unimplemented reverse, freeze, and smooth curves must not be
converted into ordinary positive-speed retiming. ADR 0123 already
officialized P1 `RetimeMap` sampling and refused optical-flow,
reverse, freeze, and smooth curves as phase-2. I-007 remainingScope
still lists P2 implementation, in-child persist edits, and V-003 as
unopened. This increment fills the missing display component-
interface contract and does not open an I-007 remapping or nest
runtime.

## Decision

1. Present linear rate 0.25..4x as the first-opened UI constant-
   speed window. A positive rate outside that window is not shown
   as that first-opened control.
2. Present piecewise-linear TimeMap as expressible in official P1
   data, and curve-point editing as not opened.
3. Present reverse, freeze, and smooth curves as unimplemented,
   and refuse to present them as ordinary positive-speed
   retiming. Optical-flow stays `RETIME_INTERP_UNSUPPORTED`.
4. Do not start remapping, nest, or in-child persist runtimes, and
   do not claim V-003. I-007 remains partial. `user_version`
   stays 9. EffectRegistry availability display and earlier
   3.87–3.90 slices are not reopened.

## Consequences

A later official I-007 slice may implement P2 reverse / freeze /
smooth curves or in-child persist edits after those surfaces are
opened. This increment does not open them, download production
weights, or mark I-007 complete.
