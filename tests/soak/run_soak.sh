#!/bin/sh
# Runs the soak test and also fails on any engine ERROR / SCRIPT ERROR line in the log.
# Usage: sh tests/soak/run_soak.sh [soak arguments, e.g. seeds=2 maps=museum]
LOG="${SOAK_LOG:-/tmp/soak_test.log}"
timeout "${SOAK_TIMEOUT:-3000}" godot --headless --fixed-fps 60 res://tests/soak/soak_test.tscn -- "$@" > "$LOG" 2>&1
CODE=$?
grep -E "SOAK|VIOLATION|WARN|seed" "$LOG" | tail -n 60
ERRORS=$(grep -E "ERROR" "$LOG" | grep -vc "still in use at exit")
echo "engine ERROR lines: $ERRORS (log: $LOG)"
grep -E "ERROR" "$LOG" | sort | uniq -c | sort -rn | head -20
[ "$CODE" -eq 0 ] && [ "$ERRORS" -eq 0 ]
