This page documents the release architecture of the five-package `zuraffa_purchase` family: how one version is propagated across all manifests, how changelog content is made uniform, how hosted dependencies are ordered and proven resolvable before publication, and how the publish branch is promoted, tagged, or abandoned. The scope is the **release pipeline and version alignment mechanics** — local path linking stays in [Local Development and Monorepo Linking](7-local-development-and-monorepo-linking), topology in [Federated Package Topology and Acyclic Dependencies](10-federated-package-topology-and-acyclic-dependencies), and fleet-wide contribution/governance in [Fleet Governance and Contribution Rules](27-fleet-governance-and-contribution-rules).

## Release Model: One Version, Five Packages
The family follows a **mono-version policy**: every package shares one semantic version, and the publish order is fixed as app-facing facade first, then shared platform core, then the three native adapters. This order is not cosmetic — it is the only order in which each package's hosted in-family dependencies already exist on pub.dev when its turn comes. The authoritative ordering and the rationale are declared in the publish configuration and mirrored in the publish script's ordered array.

```mermaid
flowchart LR
    A["1. zuraffa_purchase<br/>facade · pure Dart"] --> B["2. zuraffa_purchase_platform<br/>shared store core"]
    B --> C["3. zuraffa_purchase_android"]
    B --> D["4. zuraffa_purchase_ios"]
    B --> E["5. zuraffa_purchase_macos"]
    style A fill:#e8f0fe
    style B fill:#e8f0fe
```

| Stage | Package | In-family hosted deps that must already be live | Native/store pin carried |
|---|---|---|---|
| 1 | `zuraffa_purchase` | none | none |
| 2 | `zuraffa_purchase_platform` | `zuraffa_purchase` | `in_app_purchase` (no native pin) |
| 3 | `zuraffa_purchase_android` | facade + platform | `in_app_purchase_android` |
| 4 | `zuraffa_purchase_ios` | facade + platform | `in_app_purchase_storekit` |
| 5 | `zuraffa_purchase_macos` | facade + platform | `in_app_purchase_storekit` |

Sources: [PUBLISH.md](PUBLISH.md#L5-L15), [publish.sh](scripts/publish.sh#L12-L16), [pubspec.yaml](packages/zuraffa_purchase_platform/pubspec.yaml#L13-L22)

## Phase 1 — Pre-Publish Preparation
`prepare_for_publish.sh <version> [-f]` is the single mutation point that turns a clean `master` into a release branch. It validates that the version is strict `X.Y.Z` semver, refuses a dirty tree, creates `publish-<version>`, then rewrites **every** package's `version:` to the same value and aligns the in-family caret constraints (`zuraffa_purchase`, `zuraffa_purchase_platform`) to `^<version>`. The `-f` flag (or any non-interactive shell) suppresses the commit-message prompt and defaults the message. The script then resolves changelog content, prints a pub.dev presence summary, fails on stray `path:` dependencies outside `dependency_overrides`, and commits everything on the publish branch.

| Step | Guard / Action | Failure behavior |
|---|---|---|
| Version parse | regex `^[0-9]+\.[0-9]+\.[0-9]+$` | exit 1 |
| Tree state | `git diff --quiet` | exit 1 if dirty |
| Branch | `git checkout -b publish-<version>` | exit 1 if branch exists |
| Version bump | `sed` across all five `pubspec.yaml` | set -e aborts |
| Path-dep audit | `awk` skips `dependency_overrides:` | exit 1 + prints offenders |
| Commit | `git add -A && git commit` | set -e aborts |

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L19-L43), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L89-L119)

## Changelog Resolution and Propagation
Changelog alignment is **root-source-of-truth with fallback generation**. The prep script extracts the body of the `## <version>` entry from the root `CHANGELOG.md`; if absent, it synthesizes an entry from git history since the last tag, grouping `feat`, `change/refactor/perf`, and `fix` subjects, and prepends a dated heading to the root changelog. That single body is then prepended — with one dated heading — to each package changelog, skipping any package that already carries `## <version>`. The result is byte-identical release notes across all five packages, with the root file remaining canonical.

```mermaid
flowchart TD
    R["Root CHANGELOG.md<br/>## &lt;version&gt; entry"] -->|"extract body"| E["Entry body"]
    G["git log last-tag..HEAD<br/>feat / change / fix"] -->|"only if root entry empty"| E
    E --> P1["packages/zuraffa_purchase/CHANGELOG.md"]
    E --> P2["packages/zuraffa_purchase_platform/CHANGELOG.md"]
    E --> P3["packages/zuraffa_purchase_android/CHANGELOG.md"]
    E --> P4["packages/zuraffa_purchase_ios/CHANGELOG.md"]
    E --> P5["packages/zuraffa_purchase_macos/CHANGELOG.md"]
```

The current tree demonstrates both the canonical root entries (`7.6.1`, `7.6.0`, …) and the propagation result: every package changelog opens with the identical `## 7.6.1 - 2026-11-20` block.

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L45-L77), [CHANGELOG.md](CHANGELOG.md#L1-L11), [CHANGELOG.md](packages/zuraffa_purchase/CHANGELOG.md#L1-L4), [CHANGELOG.md](packages/zuraffa_purchase_platform/CHANGELOG.md#L1-L4)

## Phase 2 — Ordered Publish with Resolvability Proofs
`publish.sh` is idempotent and dependency-ordered. For each package it first short-circuits if the exact version is already on pub.dev; otherwise it waits for every in-family dependency to be **both API-visible and pub-resolvable**. Resolvability is proven by generating a throwaway harness package that depends on `^<version>` and running `dart pub get` — API presence alone is explicitly rejected as insufficient. Only then does the package run `dart pub get` → non-mutating `dart format --set-exit-if-changed` → `dart analyze` → `dart pub publish --dry-run` → `dart pub publish --force`. Formatting is validation, never mutation, so the published archive matches the tagged commit.

| Gate | Command | Mutates? | Purpose |
|---|---|---|---|
| Presence | pub.dev API grep | no | skip already-published |
| Resolvable | temp harness `dart pub get` | no | prove solver can resolve dep |
| Resolution | `dart pub get` | lockfile only | final local resolve |
| Format | `dart format --output=none --set-exit-if-changed` | no | archive == commit |
| Analyze | `dart analyze` | no | static gate |
| Dry-run | `dart pub publish --dry-run` | no | archive validation |
| Publish | `dart pub publish --force` | yes | upload |

The wait loop is bounded (`MAX_RETRIES=30`, `RETRY_INTERVAL=20`), which is why the documented timeout is 20–30 minutes for a full family release.

Sources: [publish.sh](scripts/publish.sh#L18-L48), [publish.sh](scripts/publish.sh#L50-L119), [PUBLISH.md](PUBLISH.md#L36-L37)

## Tagging and Branch Promotion
After all five packages publish, `publish.sh` creates and pushes the release tag `<version>` idempotently. `push_to_master.sh [-f]` then merges the publish branch into `master` with `--no-ff`, tags, and pushes master with tags. In force mode it also auto-commits a dirty tree — but only after the **untracked-directory guard** refuses any untracked directory that carries committable content, unless explicitly allowlisted via `PUBLISH_UNTRACKED_ALLOW`. A branch with no commits beyond master is rejected before any merge attempt.

| Script | Merge/tag behavior | Safety gate |
|---|---|---|
| `publish.sh` | `git tag <version>` + push | tag-exists check |
| `push_to_master.sh` | `--no-ff` merge, tag, `push --tags` | non-empty branch, untracked-dir guard |
| `push_to_master.sh -f` | + auto-commit dirty tree, delete branch | `PUBLISH_UNTRACKED_ALLOW` |

Sources: [publish.sh](scripts/publish.sh#L121-L131), [push_to_master.sh](scripts/push_to_master.sh#L26-L78), [push_to_master.sh](scripts/push_to_master.sh#L97-L111)

## Abort and Restore
`revert_publish_changes.sh` is the only sanctioned abort path: it requires being on a `publish-*` branch, confirms the target branch (default `master`), optionally discards uncommitted changes, checks out the target, force-deletes the publish branch, and re-runs `restore_dev_setup.sh`. The restore step rebuilds each package's `dependency_overrides` with sibling paths while preserving non-family overrides, returning the checkout to dev-linked state without touching hosted constraints.

Sources: [revert_publish_changes.sh](scripts/revert_publish_changes.sh#L13-L49), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L20-L75)

## Hosted Constraints vs. Dev Overrides
Two override classes coexist and must never be confused. **Sibling `dependency_overrides` are dev-only and never committed** — pub does not strip them from the archive, it only ignores them in hosted resolution, so committing them pollutes published metadata. The **fleet `xml: 7.1.0` override is intentional and committed** in every manifest to keep graphs pulling abandoned `xml` 6.x resolvable; the re-link `awk` preserves it as a non-family entry. The prep script's path audit deliberately ignores the overrides section, catching only leaks into `dependencies:`.

| Override | Location | Committed? | Role |
|---|---|---|---|
| Sibling paths | `dependency_overrides` (regenerated) | never | local dev resolution |
| `xml: 7.1.0` | `dependency_overrides` | yes | fleet-wide resolvability pin |
| Stray `path:` | outside overrides | must not be | release blocker |

Sources: [PUBLISH.md](PUBLISH.md#L49-L54), [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L42-L45), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L3-L11), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L89-L107)

## Archive Hygiene and Fleet Version Governance
The published archive is shaped by `.pubignore`, which excludes TDD subjects/tests, specs, tooling, mutation reports, and local resolution state; the package-local receipt store is tracked on purpose (pub rejects files both tracked and git-ignored) and excluded from the archive via `.pubignore` instead. Fleet governance adds two release-time obligations: declared constraints must be aligned to what actually resolved before release, and any package held back by a constraint or transitive pin must be filed as a chore issue rather than blocking the publish. The fleet mono-version bump and README install-guide refresh are mandated together.

Sources: [.pubignore](packages/zuraffa_purchase/.pubignore#L1-L31), [.gitignore](.gitignore#L1-L12), [AGENTS.md](AGENTS.md#L176-L215), [PUBLISH.md](PUBLISH.md#L59-L59)

## Operational Checklist
Run the automated path as one chained command, or walk the manual steps; both end with master merged and tagged. The publish step is the long pole and is idempotent, so a rate-limit interruption is recovered by re-running it.

```bash
bash scripts/prepare_for_publish.sh <version> -f && \
  git push origin "publish-$(grep '^version:' packages/zuraffa_purchase/pubspec.yaml | sed 's/version: //' | tr -d '[:space:]')" && \
  bash scripts/publish.sh && \
  bash scripts/push_to_master.sh -f
```

| Symptom | Cause | Action |
|---|---|---|
| prep exits "dirty" | uncommitted work | commit/stash, rerun |
| prep exits "path dependencies" | leak outside overrides | move to overrides or remove |
| publish waits then fails | dep not resolvable | publish dep first; rerun (idempotent) |
| dry-run fails on sibling | hosted dep absent | publish in order; wait loop handles |
| push refuses untracked dir | committable untracked content | gitignore it or allowlist |
| tag exists warning | prior partial run | safe; script continues |

Sources: [PUBLISH.md](PUBLISH.md#L27-L55), [publish.sh](scripts/publish.sh#L62-L75), [push_to_master.sh](scripts/push_to_master.sh#L63-L68)

## Where to Go Next
For the graph that makes this ordering valid, read [Federated Package Topology and Acyclic Dependencies](10-federated-package-topology-and-acyclic-dependencies); for the dev/publish state toggle and override seam, read [Local Development and Monorepo Linking](7-local-development-and-monorepo-linking); for contribution rules, pool governance, and dependency-bump obligations, read [Fleet Governance and Contribution Rules](27-fleet-governance-and-contribution-rules).