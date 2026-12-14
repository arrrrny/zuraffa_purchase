#!/usr/bin/env bash
# mutation_gate.sh — the production-surface mutation gate of this monorepo.
#
# Runs the sweep pinned by packages/zuraffa_purchase/mutation-test.xml over
# every hand-written file in lib/src, then grades the xunit report: a mutant
# is green only when the configured test slice kills it. `mutation_test`
# itself always exits 0 after a run, so the report is the verdict.
#
# When a coverage report exists it is handed to the sweep: mutants on lines no
# test covers are then not executed (they would survive anyway, and the
# coverage gate already fails them).
#
# Usage:
#   bash scripts/mutation_gate.sh [--package <dir>] [--coverage <lcov>]
#                                 [--report <xunit>]
#
# Exit codes: 0 every mutant killed, 1 survivors/non-killed mutants, 2 usage,
# 3 the sweep itself failed before writing a report.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGE="packages/zuraffa_purchase"
LCOV="coverage/lcov.info"
REPORT="mutation-out/mutation-test.xunit.xml"
while [ $# -gt 0 ]; do
    case "$1" in
        --package) PACKAGE="$2"; shift 2 ;;
        --coverage) LCOV="$2"; shift 2 ;;
        --report) REPORT="$2"; shift 2 ;;
        -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "mutation_gate: unknown argument: $1" >&2; exit 2 ;;
    esac
done

PKG_DIR="$ROOT_DIR/$PACKAGE"
[ -f "$PKG_DIR/mutation-test.xml" ] || {
    echo "mutation_gate: no mutation-test.xml in $PKG_DIR" >&2
    exit 2
}

cd "$PKG_DIR"
OUT_DIR="$(dirname "$REPORT")"
mkdir -p "$OUT_DIR"

args=(mutation-test.xml -f xunit -o "$OUT_DIR")
if [ -f "$LCOV" ]; then
    args=(mutation-test.xml --coverage "$LCOV" -f xunit -o "$OUT_DIR")
else
    echo "mutation_gate: no coverage report at $LCOV; sweeping every mutant" >&2
fi

dart run mutation_test "${args[@]}" || {
    echo "mutation_gate: the sweep failed before producing a verdict" >&2
    exit 3
}

python3 - "$REPORT" <<'PY'
import sys
import xml.etree.ElementTree as ET

report = sys.argv[1]
root = ET.parse(report).getroot()
total = killed = 0
rows = []
for case in root.iter('testcase'):
    total += 1
    if case.find('failure') is not None or case.find('error') is not None:
        rows.append(f"{case.get('classname', '?')} :: {case.get('name', '?')}")
    else:
        killed += 1

score = 100.0 * killed / total if total else 0.0
print(f'MUTATION: {killed}/{total} killed ({score:.1f}%)')
for row in rows:
    print('  non-killed: ' + row)
sys.exit(0 if total and not rows else 1)
PY
