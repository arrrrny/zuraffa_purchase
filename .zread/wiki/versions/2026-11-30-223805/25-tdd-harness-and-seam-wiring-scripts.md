When `zfa tdd gen` and `zfa tdd compose` scaffold a feature's behavior suite, they emit **minimal compilable stubs** and vacuous scaffold tests designed to fail (or remain `BLOCKED` in the contract lane) rather than pass trivially. Bridging the gap between generated scaffolding and certified production behavior requires a deterministic **hand-step layer**: a set of shell certification drivers and Python seam-wiring scripts under `packages/zuraffa_purchase/tool/`. These scripts mechanically wire generated subject files in `lib/tdd/<feature>/` and their paired test files in `test/tdd/<feature>/` to the real domain implementation (`PurchaseService`, `PurchaseSubscriptionStore`, `StoreApiPurchasePort`, `RecordingStoreApi`, and `ScriptedPurchasePort`), while preserving the exact metadata and structure that the `zfa tdd` cycle engine relies upon.

Sources: [wire_contract_seams.py](packages/zuraffa_purchase/tool/wire_contract_seams.py#L1-L11), [wire_unit_seams.py](packages/zuraffa_purchase/tool/wire_unit_seams.py#L1-L12), [wire_seams_002.py](packages/zuraffa_purchase/tool/wire_seams_002.py#L1-L17), [wire_acceptance_002.py](packages/zuraffa_purchase/tool/wire_acceptance_002.py#L1-L21)

## Harness Topology and Execution Flow

The harness consists of **seven scripts** partitioned into two functional categories: three Bash **lane certification drivers** that orchestrate sequential `zfa tdd` invocations across behavior sets, and four Python **seam wiring rewriters** that perform deterministic AST/text transformations on generated Dart subjects and tests. To understand how these scripts interact with the `zfa tdd` state machine, consider the execution topology across both features currently certified in the package (`001-purchase-store` and `002-subscription-error-vocabulary`).

```mermaid
flowchart TD
    subgraph Drivers["Bash Lane Certification Drivers (tool/*.sh)"]
        LR["unit_lane_red.sh<br/>Certifies honest RED for U2..U13 (001)"]
        LG["unit_lane_green.sh<br/>Re-certifies GREEN for U2..U13 (001)"]
        CL["contract_lane.sh<br/>Loops A1..A28: stub -> BLOCKED -> wire -> born-green (001)"]
    end

    subgraph Rewriters["Python Seam Wiring Scripts (tool/*.py)"]
        WU1["wire_unit_seams.py<br/>Wires U2..U13 subjects + tests over RecordingStoreApi (001)"]
        WC1["wire_contract_seams.py --stub / --only<br/>Toggles A1..A28 contract seams + representative args (001)"]
        W2["wire_seams_002.py<br/>Wires U1..U7 + contract:A1..A4 over ScriptedPurchasePort (002)"]
        WA2["wire_acceptance_002.py<br/>Extends composed A1..A11 subjects + external assertions (002)"]
    end

    subgraph Engine["zfa tdd Engine & Evidence Store"]
        ZFA["zfa tdd verify-red / make / compose"]
        RCPT[".zfa/receipts/*.json + specs/&lt;feature&gt;/tdd/cycle-log.md"]
    end

    LR -->|"Before hand step"| ZFA
    WU1 -->|"Hand step: implement subjects & assertions"| LR
    LG -->|"After WU1 (--re-certify)"| ZFA
    WC1 -->|"--stub then --only per A1..A28"| CL
    CL --> ZFA
    W2 -->|"Hand step for 002 units & contracts"| ZFA
    WA2 -->|"Hand step for 002 composed acceptance"| ZFA
    ZFA --> RCPT
```

The division of labor between shell scripts and Python scripts reflects a fundamental constraint of the **red-first TDD protocol**: `zfa tdd verify-red` must execute and record an `assertionFailure` receipt *before* the subject implementation is modified. Consequently, `unit_lane_red.sh` runs first against untouched stubs, after which `wire_unit_seams.py` rewrites the subjects and tests, and finally `unit_lane_green.sh` invokes `zfa tdd verify-red --re-certify` to prove that the newly wired subjects pass with non-vacuous assertions.

Sources: [unit_lane_red.sh](packages/zuraffa_purchase/tool/unit_lane_red.sh#L1-L12), [unit_lane_green.sh](packages/zuraffa_purchase/tool/unit_lane_green.sh#L1-L12), [2026-10-21T21-31-25.528961Z-tdd_verify-red_--re-certify-U1.json](packages/zuraffa_purchase/.zfa/receipts/2026-10-21T21-31-25.528961Z-tdd_verify-red_--re-certify-U1.json#L1-L23)

## The Bash Lane Certification Drivers

The three shell scripts in `tool/` act as thin, idempotent batch runners over the `zfa` CLI. Each script resolves its working directory relative to `$(dirname "$0")/..` (`packages/zuraffa_purchase`) and pipes tail output (`tail -2`) so that cycle logs remain concise while preserving exit-code propagation under `set -u`.

| Script | Target Feature & Behaviors | Ordering Constraint | Underlying `zfa` Commands |
| :--- | :--- | :--- | :--- |
| `unit_lane_red.sh` | `001-purchase-store`: `A11`, `U2`–`U13` | **Must run before** `wire_unit_seams.py` | `zfa tdd verify-red "<id>"` |
| `unit_lane_green.sh` | `001-purchase-store`: `U2`–`U13` | **Must run after** `wire_unit_seams.py` | `zfa tdd verify-red "<id>" --re-certify` |
| `contract_lane.sh` | `001-purchase-store`: `contract:A1`–`contract:A28` | Per-row stub → verify-red → wire → make | `wire_contract_seams.py`, `zfa tdd verify-red`, `zfa tdd make --born-green` |

Sources: [unit_lane_red.sh](packages/zuraffa_purchase/tool/unit_lane_red.sh#L1-L11), [unit_lane_green.sh](packages/zuraffa_purchase/tool/unit_lane_green.sh#L1-L11), [contract_lane.sh](packages/zuraffa_purchase/tool/contract_lane.sh#L1-L21)

### The Contract Lane `BLOCKED` Loop

Standard unit and acceptance behaviors follow an **honest-red** lifecycle where an unimplemented stub fails an assertion (`classification: assertionFailure`). Contract behaviors (`contract:A1` through `contract:A28`) follow a fundamentally different state machine defined by issue #1007: a failing contract test is never `RED`, but **`BLOCKED`**. `contract_lane.sh` automates the four-step cycle required to transition a contract behavior from unimplemented to born-green:

1. **Stub the seam (`--stub`)**: `python3 tool/wire_contract_seams.py --stub --only "$A"` rewrites `lib/tdd/001-purchase-store/contract_a<n>_subject.dart` so its function body throws `UnimplementedError`.
2. **Certify `BLOCKED`**: `zfa tdd verify-red "contract:$A"` executes the paired test, observes the `UnimplementedError` assertion failure, and emits a `contract-blocked.A<n>.json` receipt rather than a `RED` cycle entry.
3. **Re-wire the seam (`--only "$A"`)**: `python3 tool/wire_contract_seams.py --only "$A"` replaces the stub with a real invocation against `PurchaseService`, `StoreApiPurchasePort`, `PurchaseSubscriptionStore`, or `RecordingStoreApi`, patches the test's `_arg0()` placeholder with a concrete argument, and inserts the hand-step attestation comment.
4. **Certify `born-green`**: `zfa tdd make "contract:$A" --born-green` verifies that the contract test passes, the attestation marker is present, and records the green receipt bound to the current subject hash.

Sources: [contract_lane.sh](packages/zuraffa_purchase/tool/contract_lane.sh#L4-L20), [wire_contract_seams.py](packages/zuraffa_purchase/tool/wire_contract_seams.py#L97-L130), [2026-10-21T21-49-58.477273Z-tdd_make_--born-green-contract_A18.json](packages/zuraffa_purchase/.zfa/receipts/2026-10-21T21-49-58.477273Z-tdd_make_--born-green-contract_A18.json#L1-L23)

## Python Seam Rewriters: Mechanics and Invariants

The four Python scripts in `tool/` perform structured text rewriting on the generated Dart files. Across all four scripts, three **architectural invariants** govern how files are mutated so that `zfa tdd` continues to recognize and grade behaviors accurately.

```mermaid
flowchart LR
    subgraph Invariant1["1. Metadata Preservation"]
        M1["Extract group('...') and test('...') via regex"]
        M2["Preserve GENERATED header & library directive"]
        M1 --> M2
    end
    subgraph Invariant2["2. Capture vs. Assertion Split"]
        C1["Subject returns Future&lt;Object?&gt; outcome"]
        C2["Test wraps invocation in try/catch (UnimplementedError)"]
        C3["Assertions execute OUTSIDE capture on awaited outcome"]
        C1 --> C2 --> C3
    end
    subgraph Invariant3["3. Idempotent Rewrites"]
        I1["Strip prior script-injected imports & notes"]
        I2["Strip prior id-scoped :hand attestation lines"]
        I3["Re-emit imports, notes, and single attestation marker"]
        I1 --> I2 --> I3
    end
```

**Metadata preservation** is critical because the `zfa tdd` cycle engine resolves a behavior by matching its exact `group(...)` description and `test(...)` title string. Every Python rewriter (`write_test` in `wire_unit_seams.py`, `write_subject`/`write_test` in `wire_seams_002.py`, and `rewrite_test` in `wire_acceptance_002.py`) extracts the existing `group` and `test` strings via regular expressions (`r"group\(\s*'([^']*)'"` and `r"test\(\s*'((?:[^'\\]|\\.)*)'"`) and re-emits them verbatim while replacing only imports, header notes, and assertion bodies. Similarly, `wire_unit_seams.py` partitions the file at `"library;\n"` to retain the generated `// GENERATED STUB` header block intact.

Sources: [wire_unit_seams.py](packages/zuraffa_purchase/tool/wire_unit_seams.py#L511-L543), [wire_seams_002.py](packages/zuraffa_purchase/tool/wire_seams_002.py#L385-L412), [wire_acceptance_002.py](packages/zuraffa_purchase/tool/wire_acceptance_002.py#L196-L238)

### Idempotence and Scoped Attestation Markers

Because `wire_*.py` scripts may be re-run during development or CI recovery, they must be **idempotent**. Naive string insertion of attestation headers (`// zfa:tdd: ...:hand — hand step completed before first red certification (issue #1411)`) or helper imports would duplicate lines on every execution (issue #1984). `wire_seams_002.py` addresses this by defining `_attestation_line(bid)`, a regular expression scoped specifically to `^// zfa:tdd: contract:<bid>:hand[^\n]*\n`. Scoping the regex to the exact behavior ID prevents `wire_seams_002.py` from accidentally stripping the acceptance lane's `// zfa:tdd: <id>:hand` markers inserted by `wire_acceptance_002.py`. Before writing a contract subject or test, the script strips any existing matching attestation line and re-inserts exactly one copy.

Sources: [wire_seams_002.py](packages/zuraffa_purchase/tool/wire_seams_002.py#L44-L58), [wire_seams_002.py](packages/zuraffa_purchase/tool/wire_seams_002.py#L415-L456), [wire_acceptance_002.py](packages/zuraffa_purchase/tool/wire_acceptance_002.py#L142-L157)

## Wiring Feature 001: Store Seam and Layer Contracts

Feature `001-purchase-store` is driven by two specialized Python scripts: `wire_unit_seams.py` for the 12 hand-stepped unit behaviors (`U2`–`U13`) and `wire_contract_seams.py` for the 28 declared layer contract methods (`A1`–`A28`).

### Unit Subjects over `RecordingStoreApi` (`wire_unit_seams.py`)

`wire_unit_seams.py` populates `SUBJECT_BODIES` (for `U2`–`U13`) and `TEST_BODIES` (with `TEST_IMPORTS`). Each subject instantiates the real `PurchaseService` or `PurchaseSubscriptionStore` over a scripted `RecordingStoreApi` and returns the observable domain outcome. For example, `subject_u2` constructs `RecordingStoreApi(available: false)`, wraps it in `StoreApiPurchasePort`, catches the resulting `PurchaseException`, and returns it so `u2_test.dart` can assert `error!.code == 'store_unavailable'` and `error.recoverable == false`. Note that `A11` (an acceptance behavior in `001-purchase-store` tracing `AC-11`) and `U1` were wired directly by hand prior to the scripted batch runs, which is why `unit_lane_red.sh` and `unit_lane_green.sh` iterate over `A11 U2 U3 ... U13` and `U2 ... U13` respectively.

Sources: [wire_unit_seams.py](packages/zuraffa_purchase/tool/wire_unit_seams.py#L36-L50), [wire_unit_seams.py](packages/zuraffa_purchase/tool/wire_unit_seams.py#L354-L372), [u2_subject.dart](packages/zuraffa_purchase/lib/tdd/001-purchase-store/u2_subject.dart#L31-L47), [u2_test.dart](packages/zuraffa_purchase/test/tdd/001-purchase-store/u2_test.dart#L20-L42)

### Contract Seam Matrix and Signature Resolution (`wire_contract_seams.py`)

`wire_contract_seams.py` is the most intricate rewriter in the harness because it bridges `spec.md` declarations, `test-list.md` rows, and three distinct contract test cases (issue #1541, #1751). At runtime, `spec_signatures()` parses `specs/001-purchase-store/spec.md` lines matching `^- \`<Class>\`: ...` and extracts method signatures of the form `method(Params) -> Return`. It then reads `specs/001-purchase-store/tdd/test-list.md` to enumerate all `contract:A1`–`contract:A28` rows and dispatches based on the `--stub` and `--only <ID>` flags.

| Contract Range | Target Class / API | Representative Argument (`arg0`) | Wiring Notes |
| :--- | :--- | :--- | :--- |
| `A1`–`A4` | `PurchaseService` (`api.SERVICE`) | `const []`, `PurchaseIntent(productId: 'pro.monthly')`, `None`, `'tx-1'` | Top-level domain facade |
| `A5`–`A8` | `PurchasePort` (`api.PORT`) | Same as `A1`–`A4` | Port interface contract |
| `A9`–`A12` | `StoreApiPurchasePort` (`api.PORT`) | Same as `A1`–`A4` | Store-to-domain adapter |
| `A13`–`A16` | `PurchaseSubscriptionStore` (`api.SUB_STORE`) | `const []`, `subs.PurchaseRequest(...)`, `None`, `'tx-1'` | Requires `NEEDS_SUBS` (`zuraffa_subscriptions`) import |
| `A17` | `PurchaseException.code` | `None` | Evaluates `api.PurchaseException.cancelled().code` |
| `A18` | `registerPurchaseDependencies` | `GetIt.asNewInstance()` | Block-bodied function; requires `NEEDS_ZF` (`package:zuraffa/zuraffa.dart`) import |
| `A19`–`A23` | `StoreApi` (`api.FAKE`) | `const []`, `const {}`, `StorePurchaseRequest(...)`, `None`, `'tx-1'` | `A19` & `A24` override return type to `Future<bool>` |
| `A24`–`A28` | `RecordingStoreApi` (`api.FAKE`) | Same as `A19`–`A23` | Concrete scriptable store implementation |

Sources: [wire_contract_seams.py](packages/zuraffa_purchase/tool/wire_contract_seams.py#L22-L78), [wire_contract_seams.py](packages/zuraffa_purchase/tool/wire_contract_seams.py#L133-L210), [contract_a1_subject.dart](packages/zuraffa_purchase/lib/tdd/001-purchase-store/contract_a1_subject.dart#L20-L40)

### The Three-Case Contract Test Structure

When `wire_contract_seams.py` runs without `--stub`, `rewrite_test(bid)` replaces `impl(_arg0())` with `impl(<representative_value>)`, strips the `_arg0()` `UnimplementedError` scaffold function, and adjusts type checks for asynchronous contracts (`Future<bool>` for `A19` and `A24`). The resulting contract test evaluates three enumerated cases inside a `_captured` wrapper:

1. **Case 1 (Exposure)**: Asserts that the function tearoff (`subject.products`) is non-null, proving method exposure without invoking it.
2. **Case 2 (Implementation)**: Invokes `impl(arg)` inside `_captured(...)` and asserts the result is not `isA<UnimplementedError>()`. If the implementation throws an `ArgumentError` or `TypeError` on the representative argument, `_captured` catches it as a valid rejection (issue #1541).
3. **Case 3 (Return / Rejection Signal)**: Checks the `_rejection` signal variable (rather than runtime-type guessing the outcome, which cannot distinguish a returned `Error` object from a thrown raw value). If `_rejection` is non-null, it asserts `_rejection` is `anyOf(isA<Error>(), isA<Exception>())`; otherwise, it asserts `outcome` satisfies the declared return type.

Sources: [wire_contract_seams.py](packages/zuraffa_purchase/tool/wire_contract_seams.py#L169-L210), [contract_a1_test.dart](packages/zuraffa_purchase/test/tdd/001-purchase-store/contract_a1_test.dart#L28-L95), [contract_a1_test.dart](packages/zuraffa_purchase/test/tdd/001-purchase-store/contract_a1_test.dart#L101-L130)

## Wiring Feature 002: Domain Port and Composed Acceptance

Feature `002-subscription-error-vocabulary` validates how `PurchaseSubscriptionStore` translates `PurchaseException` into `subs.SubscriptionException`. It is driven by two scripts: `wire_seams_002.py` (handling both unit behaviors `U1`–`U7` and contract seams `contract:A1`–`contract:A4`) and `wire_acceptance_002.py` (handling composed acceptance behaviors `A1`–`A11`).

### Unit and Contract Seams over `ScriptedPurchasePort` (`wire_seams_002.py`)

Unlike Feature 001, which drives `RecordingStoreApi` at the store boundary, Feature 002 drives the real `PurchaseSubscriptionStore` over `ScriptedPurchasePort` at the domain port boundary. Because `ScriptedPurchasePort.failure` is typed `Object?`, unit subjects `U1`–`U7` can script both domain-owned `PurchaseException` instances (with known codes like `cancelled`, `product_unavailable`, `store_unavailable`, `pending`, unknown code `'teapot'`, and `FormatException`) and verify that only `PurchaseException` is translated while foreign errors (`FormatException`) propagate untouched. Contract subjects `A1`–`A4` wire `PurchaseSubscriptionStore` over a `ScriptedPurchasePort` (with a scripted `CatalogProduct` carrying `period: 'P1M'` for `A1`) and replace `dynamic` `_arg0()` placeholders in `contract_a2_test.dart` and `contract_a4_test.dart` with `const subs.PurchaseRequest(productId: 'pro.monthly')` and `'tx-1'`.

Sources: [wire_seams_002.py](packages/zuraffa_purchase/tool/wire_seams_002.py#L62-L167), [wire_seams_002.py](packages/zuraffa_purchase/tool/wire_seams_002.py#L319-L375), [scripted_purchase_port.dart](packages/zuraffa_purchase/lib/src/scripted_purchase_port.dart#L23-L72), [contract_a1_subject.dart](packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/contract_a1_subject.dart#L18-L38)

### Composed Acceptance Extension (`wire_acceptance_002.py`)

When `zfa tdd compose A1`–`A11` runs, it generates acceptance subjects in `lib/tdd/002-subscription-error-vocabulary/a*_subject.dart` that import the feature's green unit subjects as `anchor0`–`anchor6`, list their function references in `composedUnitAnchors`, and return `null` without asserting the scenario outcome. If certified as-is, the acceptance test would pass vacuously ("vacuous green"). `wire_acceptance_002.py` eliminates vacuous green by performing two coordinated transformations:

1. **Subject Scenario Runner (`extend_subject`)**: Replaces the void/async skeleton with `Future<Object?> subject_a<x>() async`, preserves the `composedUnitAnchors` list, and invokes the specific green unit anchor (e.g., `return anchor0.subject_u1(const ['pro.monthly']);` for `A1`, or extracts a specific code from `anchor4.subject_u5()` for `A5`–`A8`).
2. **Test Assertion Split (`rewrite_test`)**: Structures the test body so that synchronous `UnimplementedError` capture is strictly separated from post-await behavioral assertions:
   - A synchronous IIFE `(() { try { return subject.subject_ax(); } on UnimplementedError catch (error) { return error; } })()` captures synchronous stub throws as the **red surface**.
   - `expect(result, isNot(isA<UnimplementedError>()))` and `final outcome = await (result as Future<Object?>);` bridge the capture to the resolved value.
   - Domain `expect(...)` calls execute **outside** the capture block, asserting `outcome` types, codes, and messages.

Sources: [wire_acceptance_002.py](packages/zuraffa_purchase/tool/wire_acceptance_002.py#L38-L139), [wire_acceptance_002.py](packages/zuraffa_purchase/tool/wire_acceptance_002.py#L149-L238), [a1_subject.dart](packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/a1_subject.dart#L42-L59), [a1_test.dart](packages/zuraffa_purchase/test/tdd/002-subscription-error-vocabulary/a1_test.dart#L22-L47)

## Harness Isolation, Runner Configuration, and Fleet Constraints

Placing TDD subjects under `lib/tdd/<feature>/` rather than `test/` is required by Dart's package URI resolution: generated tests import subjects via `package:zuraffa_purchase/tdd/<feature>/<id>_subject.dart`. Because `lib/` is published to `pub.dev` while `package:test` is a `dev_dependency`, `packages/zuraffa_purchase/lib/tdd/analysis_options.yaml` locally scopes `depend_on_referenced_packages: ignore` to `lib/tdd/` so static analysis passes without weakening lint rules on production code in `lib/src/`.

| Configuration / Rule | File & Declaration | Operational Consequence |
| :--- | :--- | :--- |
| **Scoped Lint Relaxation** | `lib/tdd/analysis_options.yaml` (`depend_on_referenced_packages: ignore`) | Allows `lib/tdd/` subjects to be imported by tests without triggering `depend_on_referenced_packages` errors in published `lib/` |
| **Default Test Tiers** | `dart_test.yaml` (`exclude_tags: slow`, `concurrency: 4`, `presets.integration`) | Excludes `@Tags(['slow'])` tests by default; opt-in via `dart test --preset=integration` |
| **Machine Profile Keys** | `.specify/memory/tdd-profile.md` (`runner: dart`, `analyze-gate: errors-only`) | Configures `zfa tdd` single/file/suite execution commands and error-only static analysis gate |
| **Fleet Concurrency Cap** | `AGENTS.md` (`test-concurrency` rule) | Caps test execution at `--concurrency=2` (`dart test -j 2`) to prevent host service starvation on shared CI/agent hosts |

Sources: [analysis_options.yaml](packages/zuraffa_purchase/lib/tdd/analysis_options.yaml#L1-L11), [dart_test.yaml](packages/zuraffa_purchase/dart_test.yaml#L1-L25), [tdd-profile.md](packages/zuraffa_purchase/.specify/memory/tdd-profile.md#L21-L31), [AGENTS.md](AGENTS.md#L154-L174)

## Next Steps

Having examined the internal mechanics of the seam wiring scripts and lane certification drivers, continue to [Federated Publishing and Version Alignment](26-federated-publishing-and-version-alignment) to see how certified packages are versioned and published across the monorepo, or revisit [Test Doubles and Scriptable Seams](24-test-doubles-and-scriptable-seams) and [Spec-Driven Development and TDD Workflow](9-spec-driven-development-and-tdd-workflow) for the underlying double implementations and pipeline concepts.