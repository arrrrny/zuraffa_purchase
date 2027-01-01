# Workaround: pin the zfa CLI to 8.0.0-dev.71 (8.0.0-dev.72-.74 do not build zfa)

- Issue: https://github.com/arrrrny/zuraffa_codegen/issues/2676
- Reported: 2027-01-01

## Why
`dart pub global activate zuraffa_codegen ^8.0.0-dev.51` in the workspace CI
job resolves to 8.0.0-dev.74 (or .72/.73), whose zfa executable fails to
compile: duplicate `Field` import between `code_builder` and
`zorphy_annotation`'s `query/field.dart`, via the zuraffa_core barrel
re-export (zuraffa_core#881) — the emitters don't `hide Field` on the
zuraffa_core import. The proof-check step dies before it starts.
8.0.0-dev.71 is the newest version whose zfa builds, and it passes
`zfa proof check` on this repo.

## What
`.github/workflows/ci.yml` pins the CLI to the exact 8.0.0-dev.71 instead
of the caret range. No behavior change; the proof check runs against the
same blueprints (verified green locally with .71).

## Proper implementation plan
Upstream fixes the emitters with `hide Field` on the zuraffa_core import
(see zuraffa_codegen#2676); then relax the pin to a caret floor of the fixed
version and drop this workaround.

## Exit criteria
`dart pub global activate zuraffa_codegen ^8.0.0-dev.72` (or later) builds
the zfa executable and `zfa proof check` passes; then bump the ci.yml pin
to that version and remove this doc and the WORKAROUND marker.