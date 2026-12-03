#!/usr/bin/env bash
# Runs every tests/test_*.crush. Each is a crush-test suite that exits 0 on
# success. `-L src` finds cron.crush, the second `-L` finds kaal.crush
# (KAAL_DIR, default ../kaal-crush) and CRUSH_TEST_DIR (default
# ../crush-test/src) finds crush_test.crush.
set -uo pipefail
cd "$(dirname "$0")"

KAAL_DIR="${KAAL_DIR:-../kaal-crush}"
if [ ! -f "$KAAL_DIR/src/kaal.crush" ]; then
    echo "run-tests: no kaal.crush under $KAAL_DIR/src (set KAAL_DIR=)" >&2
    exit 1
fi
CRUSH_TEST_DIR="${CRUSH_TEST_DIR:-../crush-test/src}"
if [ ! -f "$CRUSH_TEST_DIR/crush_test.crush" ]; then
    echo "run-tests: no crush_test.crush under $CRUSH_TEST_DIR (set CRUSH_TEST_DIR=)" >&2
    exit 1
fi

failed=0
for test in tests/test_*.crush; do
    if ! output=$(crush run -L src -L "$KAAL_DIR/src" -L "$CRUSH_TEST_DIR" --max-steps "${TEST_MAX_STEPS:-50000000}" "$test" 2>&1); then
        printf '%s\n%s\n' "FAILED: $test" "$output"
        failed=1
    else
        printf '%s\n' "$output"
    fi
done

if [ "$failed" -ne 0 ]; then
    exit 1
fi
echo "all cron.crush tests passed"
