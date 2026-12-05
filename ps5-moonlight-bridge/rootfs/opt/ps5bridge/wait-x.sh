#!/bin/bash
# Runs the given command once the X display answers.
for _ in $(seq 1 100); do
    xdpyinfo >/dev/null 2>&1 && exec "$@"
    sleep 0.2
done
echo "[ps5bridge] X-Display $DISPLAY antwortet nicht" >&2
exit 1
