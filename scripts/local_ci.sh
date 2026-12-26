#!/usr/bin/env sh
# The local gate: zci reproduces this repository's pull_request workflows.
set -eu

# Guard the zuraffa_ci engine against the pin (scripts/zci_engine.sh; default
# ^1.5.7) before running the workflow reproduction, so a stale or foreign
# engine fails loudly instead of silently running a different CI.
. "$(dirname "$0")/zci_engine.sh"
zci_engine_guard || exit 2

exec dart run zuraffa_ci:local_ci "$@"
