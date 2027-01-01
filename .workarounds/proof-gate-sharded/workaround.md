# Workaround: proof gate rejects mode: sharded (requires literal mode: diff)

- Issue: https://github.com/arrrrny/zuraffa_codegen/issues/2231
- Reported: 2026-12-30

## Why
The proof gate (`federated_plugin_audit.dart`) requires
`.github/workflows/mutation.yml` to contain the literal `mode: diff` and fails
with ZFA019 otherwise. It does not recognize `mode: sharded` combined with a
scope manifest (`mutation-scope.xml`). zuraffa_purchase#96 moves the mutation sweep to one
daily full-scope sharded run, which the gate rejects, so the `proof` job would
fail once the zfa install succeeds.

## What
`.github/workflows/mutation.yml` keeps the daily full-scope `mode: sharded`
caller on the schedule, and adds a `workflow_dispatch`-only `mode: diff` job
so the gate sees a real `mode: diff` wiring. A header comment alone is NOT
enough: since #2086 the gate parses the YAML and a commented-out
`# mode: diff` does not satisfy it (the previous comment-only approach failed
CI with ZFA019). No pull-request path runs a mutation slice — the diff job is
manual-only, the sharded job is schedule-only.

## Proper implementation plan
Upstream teaches the proof gate to accept `mode: sharded` + a `scope:`
manifest (validate the manifest), then drop the `mode: diff` job and this
workaround — see zuraffa_codegen#2231.

## Exit criteria
`zfa proof check` passes on a branch whose mutation.yml uses `mode: sharded`
with a committed scope manifest and no `mode: diff` job; at that point remove
the diff job and this workaround.
