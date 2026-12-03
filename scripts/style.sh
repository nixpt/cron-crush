#!/usr/bin/env bash
# Style gate for cron.crush, run through polish (../polish by default).
#
#   ./scripts/style.sh            # check
#   ./scripts/style.sh --fix      # rewrite the files with polish fmt
#
# The formatter must be clean, and so must the linter: any finding fails,
# P-LINE-LEN included. A long import list is split across several `import`
# statements of the same module (one list cannot be wrapped: a multi-line list
# does not parse, and polish never reflows).
set -uo pipefail
cd "$(dirname "$0")/.."

POLISH_DIR="${POLISH_DIR:-../polish}"
POLISH="$POLISH_DIR/scripts/polish"
if [ ! -x "$POLISH" ]; then
    echo "style: no polish at $POLISH_DIR (set POLISH_DIR=)" >&2
    exit 1
fi

files=$(ls src/*.crush tests/lib/*.crush tests/*.crush)

if [ "${1:-}" = "--fix" ]; then
    # shellcheck disable=SC2086
    "$POLISH" fmt $files
    echo "style: formatted"
    exit 0
fi

status=0

# `fmt --diff` is `fmt --check` that also prints the patch it would apply: a
# formatting failure shows what to change, not just which files are off.
# shellcheck disable=SC2086
"$POLISH" fmt --diff $files || status=1

# shellcheck disable=SC2086
findings=$("$POLISH" lint $files 2>&1) || true
codes=$(printf '%s\n' "$findings" | grep -o 'P-[A-Z-]*' | sort -u || true)
if [ -n "$codes" ]; then
    printf '%s\n' "$findings"
    echo "style: lint findings: $codes" >&2
    status=1
elif [ "$status" -eq 0 ]; then
    echo "style: polish clean"
else
    echo "style: formatting differs; apply the patch above with scripts/style.sh --fix"
fi

exit "$status"
