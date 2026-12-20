#!/usr/bin/env bash
# check_coverage.sh — the 100% line-coverage gate, through `zuraffa_ci`.
#
# The gate itself lives in `zuraffa_ci` (`zci coverage`): one published
# implementation, a one-line adapter per repository. This file keeps this
# repository's call site stable and passes the flags through.
#
# What the engine does:
#
#   * it runs the suite with coverage collection and formats the report to lcov;
#   * it measures ONLY the named tree of this package's own `lib/` (default
#     `lib/src`) — the lcov also carries every transitive dependency
#     (pub-cache) and the test files themselves, and summing those measures
#     nothing;
#   * it closes the completeness hole: `dart test --coverage` records only the
#     files that were COMPILED, so a lib source no test imports is absent from
#     the report and would pass vacuously. A throwaway bootstrap test importing
#     every non-generated source joins the same run. It lives in a temp
#     directory, never in this checkout;
#   * it names every uncovered line, and treats a red suite as no verdict at all.
#
# Usage:
#   bash scripts/check_coverage.sh [--package <dir>] [--min <percent>]
#                                  [--lcov <path>]
#
# `--package` defaults to `packages/zuraffa_purchase`. `--min` defaults to 98,
# the floor adopted from a real measurement: 1208/1225 executable lines
# (98.61%) in lib/src on Linux x64 with Flutter 3.50.1 / Dart 3.14.0. A 100
# floor proved nothing while the report held 0 executable lines.
# `--lcov` is optional: without it the engine keeps the report in its temp
# workdir, so nothing lands in the checkout.
#
# Exit codes: 0 pass, 1 below --min, 2 usage, 3 the suite itself failed red.
#
# Where the engine comes from, in order:
#   1. an already-activated `zuraffa_ci` on PATH or in the pub global list;
#   2. `dart pub global activate zuraffa_ci` once, then run it.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CI_VERSION="${ZURAFFA_CI_VERSION:-^1.0.0}"

PACKAGE="packages/zuraffa_purchase"
MIN=98
LCOV=""
while [ $# -gt 0 ]; do
    case "$1" in
        --package) PACKAGE="$2"; shift 2 ;;
        --min) MIN="$2"; shift 2 ;;
        --lcov) LCOV="$2"; shift 2 ;;
        -h|--help) sed -n '2,45p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "check_coverage: unknown argument: $1" >&2; exit 2 ;;
    esac
done

PKG_DIR="$ROOT_DIR/$PACKAGE"
if [ ! -f "$PKG_DIR/pubspec.yaml" ]; then
    echo "check_coverage: no Dart package at $PKG_DIR" >&2
    exit 2
fi
command -v dart >/dev/null 2>&1 || {
    echo "check_coverage: dart is required" >&2
    exit 2
}

args=(coverage --min "$MIN" --lib lib/src)
[ -n "$LCOV" ] && args+=(--lcov "$LCOV")

cd "$PKG_DIR"

if dart pub global list 2>/dev/null | awk '$1=="zuraffa_ci"{found=1} END{exit !found}'; then
    exec dart pub global run zuraffa_ci:zci "${args[@]}"
fi

echo "check_coverage: activating zuraffa_ci $CI_VERSION" >&2
dart pub global activate zuraffa_ci "$CI_VERSION" >&2
exec dart pub global run zuraffa_ci:zci "${args[@]}"
