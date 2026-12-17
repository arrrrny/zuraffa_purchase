# Chore Assessment: Held dependency upgrades after 8.0.0-dev.47

- **Slug**: held-dependency-upgrades
- **Created**: 2026-12-17
- **Source**: pasted text (arrrrny/zuraffa_purchase issue #41)
- **Verdict**: in scope
- **Size**: small

## Report (summarized)

The 8.0.0-dev.47 release survey found six packages whose declared constraint
or a transitive pin refused an available upgrade. The issue tracks them:

- `cupertino_icons` 1.0.9 → 2.0.0 (Resolvable)
- `material_color_utilities` 0.13.0 → 0.13.1 (Latest-only)
- `test` 1.32.0 → 1.34.0 (Latest-only)
- `test_api` 0.7.14 → 0.7.16 (Latest-only)
- `test_core` 0.6.20 → 0.6.22 (Latest-only)
- `xml` 7.1.0 → 7.2.0 (Latest-only; intentionally overridden fleet-wide)

## Summary

Take the one upgrade a constraint edit can reach (`cupertino_icons`), and
record a per-package decision with evidence for the five that a transitive
pin or an intentional override holds. This is dependency maintenance, not a
bug or a feature.

## Constitution Check

`.specify/memory/constitution.md` is the unfilled template (no ratified
principles), so nothing beyond the repo `AGENTS.md` binds: the fleet
`dependency-bump-chore` rule (file/track held upgrades, never block a
release), the test-concurrency cap of 2, and "never hand-edit generated
code". The approach honors all three.

## Affected Paths

- `packages/zuraffa_purchase/example/pubspec.yaml:14` — `cupertino_icons: ^1.0.8`,
  the only declared constraint blocking a resolvable upgrade.
- `pubspec.yaml:25` — `xml: 7.1.0` under `dependency_overrides` (fleet policy).
- `packages/zuraffa_purchase/pubspec.yaml:29` — `test: ^1.25.0` (constraint is
  already wide enough; the hold is transitive).
- Flutter SDK pins (not this repo's files):
  `/home/arrrrny/flutter/packages/flutter/pubspec.yaml:20` pins
  `material_color_utilities: 0.13.0`;
  `/home/arrrrny/flutter/packages/flutter_test/pubspec.yaml:21` pins
  `test_api: 0.7.14`, which holds the whole `test`/`test_api`/`test_core`
  family.

## Proposed Approach

**Preferred**: bump the example's `cupertino_icons` constraint to `^2.0.0`,
resolve the workspace, and verify the example. For each Latest-only row,
record the decision in the PR body:

| Package | Decision |
|---|---|
| `material_color_utilities` | no action — pinned exactly by the Flutter SDK (`flutter` package), not by this repo |
| `test` / `test_api` / `test_core` | no action — `flutter_test` pins `test_api 0.7.14` exactly; `test 1.34.0` needs `test_api 0.7.16`, so the whole family moves together only when the SDK does |
| `xml` | no action — intentional fleet-wide override to `7.1.0`; `Latest` is policy, not drift |

**Paths likely to change**:
- `packages/zuraffa_purchase/example/pubspec.yaml`

**Verification to run**:
- `flutter pub get` (workspace resolution)
- `flutter pub outdated` (cupertino_icons no longer listed as held)
- `cd packages/zuraffa_purchase/example && flutter test --concurrency=2`
- `dart format --set-exit-if-changed` and `dart analyze --fatal-infos` on the
  touched path

## Risks & Considerations

- `cupertino_icons` 2.0.0 is a major bump, but the package ships a bundled icon
  font only (no Dart API surface); the example's compile/test is the check.
- The remaining holds are outside this repo's control; forcing them would
  break resolution against the Flutter SDK.

## Open Questions

- None. The issue's per-package classification (`Resolvable` vs `Latest-only`)
  matches what this clone measures.
