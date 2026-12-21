#!/usr/bin/env bash
# check_coverage.sh — the line-coverage gate, through `zuraffa_ci`.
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
# the floor adopted from a real measurement: ubuntu-latest run 50562471422
# reported the same per-file lib/src counts as a Linux x64 host (its wider
# default lib/ aggregate, 1208/1225 executable lines = 98.61%, reproduces
# exactly there), and lib/src alone measures 863/880 covered (98.07%). 98 is
# that value rounded down; a 100 floor proved nothing while the report held 0
# executable lines.
# `--lcov` is optional: without it the engine keeps the report in its temp
# workdir, so nothing lands in the checkout. When given, the report is
# collected under a sibling name and moved into place: zci hands the path to
# Flutter's own coverage writer, so the default `coverage/lcov.info` would be
# copied onto itself and truncated to 0 bytes (arrrrny/zuraffa_ci#169).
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
        -h|--help) awk 'NR > 1 { if ($0 !~ /^#/) exit; sub(/^# ?/, ""); print }' "$0"; exit 0 ;;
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
REQUESTED_LCOV=""
if [ -n "$LCOV" ]; then
    # Never hand zci the path Flutter itself writes: it passes --lcov to
    # `flutter test --coverage-path`, copies the checkout report onto itself
    # (truncating it to 0 bytes) and the gate then measures 0 lines
    # (arrrrny/zuraffa_ci#169). Collect under a sibling name and move the
    # report into place after a green run.
    # Resolve against the invocation cwd now: the mkdir and the final move
    # must agree even though the engine runs from $PKG_DIR.
    case "$LCOV" in
        /*) ;;
        *) LCOV="$PWD/$LCOV" ;;
    esac
    mkdir -p "$(dirname "$LCOV")"
    REQUESTED_LCOV="$LCOV"
    LCOV="$(dirname "$LCOV")/.zci-$$-lcov.info"
    args+=(--lcov "$LCOV")
fi

cd "$PKG_DIR"

if ! dart pub global list 2>/dev/null | awk '$1=="zuraffa_ci"{found=1} END{exit !found}'; then
    echo "check_coverage: activating zuraffa_ci $CI_VERSION" >&2
    dart pub global activate zuraffa_ci "$CI_VERSION" >&2
fi

status=0
dart pub global run zuraffa_ci:zci "${args[@]}" || status=$?
if [ -n "$REQUESTED_LCOV" ]; then
    if [ -s "$LCOV" ]; then
        mv "$LCOV" "$REQUESTED_LCOV"
    else
        # A requested report that the engine never produced must not leave an
        # older file behind: a downstream reader would grade stale data.
        rm -f "$REQUESTED_LCOV"
        echo "check_coverage: no lcov report was produced; removed $REQUESTED_LCOV" >&2
    fi
fi
exit "$status"
