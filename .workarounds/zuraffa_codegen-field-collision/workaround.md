# Workaround: pin zuraffa_codegen to 8.0.0-dev.70 (ambiguous `Field` import in dev.52/.66/.72/.74)

- Upstream: https://github.com/arrrrny/zuraffa_codegen/issues/2716 (and #2723 for the .74 self_host build)
- Reported: 2027-01-01 — zuraffa_purchase PR #99, branch `fix/issue-79`, head `7c2f4b5`
- Fleet precedent: #2639 and #2718 ("use 8.0.0-dev.70"); open chore #2642 aligns the fleet to .70

## Why
`ci.yml` activates `zuraffa_codegen ^8.0.0-dev.51`, which resolves to the newest dev release (.74 at report time). Several dev versions do not compile: their `self_host`/`builder` sources import `Field` from both `package:code_builder/src/specs/field.dart` and `package:zorphy_annotation/src/query/field.dart` (re-exported through `zuraffa_core`), so the `zfa` executable fails to build and the `zfa proof check` / `zfa tdd verify` CI steps never run. Verified broken by local build: 8.0.0-dev.51 (in some resolutions), .66, .72, .74. Verified good: 8.0.0-dev.70 and .71.

## What
`.github/workflows/ci.yml` pins the activation to `8.0.0-dev.70` — the last-known-good and the version the fleet is standardizing on per #2639/#2718/#2642. Verified on this branch (`7c2f4b5`): `zfa` builds with .70, `zfa proof check` passes (exit 0), and `zfa tdd verify --branch --no-tasks --base origin/master` passes (exit 0).

## Proper implementation plan
Upstream fixes the `Field` ambiguity in zuraffa_codegen (alias the code_builder `Field`, or stop re-exporting `zorphy_annotation/query/field.dart` through `zuraffa_core`) and ships a fixed 8.0.0-dev.72+ (or a stable). Then raise the pin / drop the workaround.

## Exit criteria
`dart pub global activate zuraffa_codegen` resolves a fixed .72+/stable, `zfa proof check` and `zfa tdd verify --branch` pass on a branch still using `^8.0.0-dev.51`, and the ci.yml pin plus this workaround are removed.