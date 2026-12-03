#!/usr/bin/env bash
# Smoke tests for the cron CLI: exact output per command, plus the exit status
# for an invalid expression and for bad arguments.
set -uo pipefail
cd "$(dirname "$0")"

failed=0

check() {
    local want="$1"
    shift
    local got
    got=$("$@" 2>&1)
    if [ "$got" != "$want" ]; then
        printf 'FAIL %s\n  got:  %s\n  want: %s\n' "$*" "$got" "$want"
        failed=1
    else
        printf 'ok   %s -> %s\n' "$*" "$got"
    fi
}

check "2024-01-01T09:00:00Z" ./run.sh next "0 9 * * 1-5" 2024-01-01T00:00:00Z
check "+---+----------------------+-----------+
| # | instant (UTC)        | weekday   |
+---+----------------------+-----------+
| 1 | 2024-01-01T09:00:00Z | Monday    |
| 2 | 2024-01-02T09:00:00Z | Tuesday   |
| 3 | 2024-01-03T09:00:00Z | Wednesday |
+---+----------------------+-----------+" ./run.sh list "0 9 * * 1-5" 2024-01-01T00:00:00Z 3
check "match" ./run.sh match "*/15 * * * *" 2024-01-01T00:15:00Z
check "no match" ./run.sh match "0 9 * * 1-5" 2024-01-06T09:00:00Z
check "ok @daily" ./run.sh validate "@daily"
check "ok 0 9 * * 1-5" ./run.sh validate "0 9 * * 1-5"
check "cron 0.1.0" ./run.sh --version

# An invalid expression prints its reason and exits 1.
out=$(./run.sh validate "0 25 * * *" 2>&1)
status=$?
if [ "$status" -eq 1 ] && [ "$out" = "invalid hour: out of range 0-23: 25" ]; then
    echo "ok   invalid expression exits 1 -> $out"
else
    printf 'FAIL invalid expression: exit %s, output %s\n' "$status" "$out"
    failed=1
fi

# Bad arguments exit 2 (facet's contract), and still say why.
if ./run.sh next "0 9 * * *" notatime >/dev/null 2>&1; then
    echo "FAIL bad instant exited 0"
    failed=1
else
    status=$?
    if [ "$status" -eq 2 ]; then
        echo "ok   bad instant exits 2"
    else
        echo "FAIL bad instant exits $status, want 2"
        failed=1
    fi
fi

if ./run.sh >/dev/null 2>&1; then
    echo "FAIL no subcommand exited 0"
    failed=1
else
    echo "ok   no subcommand exits non-zero"
fi

if [ "$failed" -ne 0 ]; then
    exit 1
fi
echo "all cron-cli tests passed"
