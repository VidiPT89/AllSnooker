#!/usr/bin/env bash
# Runs the engine, rules, rival, storage and text tests on macOS, without a simulator.
# Optimised build: the rival plays whole matches in these tests.
set -euo pipefail
cd "$(dirname "$0")/.."
swift test -c release -Xswiftc -enable-testing "$@"
