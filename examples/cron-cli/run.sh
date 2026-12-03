#!/usr/bin/env bash
# Run the cron CLI: ./run.sh <command> [args...]
#
# `-L` puts cron.crush (../../src), kaal.crush, table.crush and the facet
# checkout on the import path. FACET_DIR picks another facet; it defaults to
# the sibling checkout next to the repos root, where this workspace keeps it.
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$(cd ../.. && pwd)"
REPOS="$(cd ../../.. && pwd)"
FACET_DIR="${FACET_DIR:-$REPOS/facet}"
[ -f "$FACET_DIR/facet.crush" ] || { echo "run: no facet.crush in $FACET_DIR (set FACET_DIR=)" >&2; exit 1; }
exec "${CRUSH:-crush}" run -L "$ROOT/src" -L "$REPOS/kaal-crush/src" -L "$REPOS/table-crush/src" -L "$FACET_DIR" main.crush -- "$@"
