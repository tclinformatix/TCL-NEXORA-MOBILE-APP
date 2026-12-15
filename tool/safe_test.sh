#!/usr/bin/env bash
# Runs `flutter test` under a memory cap (Linux, systemd), so a run that grows
# too big is stopped instead of the desktop. For host tests, not devices.
#
#   tool/safe_test.sh test/crawl
#   TEST_MEM=8G tool/safe_test.sh -j 1 test/crawl
set -euo pipefail
cd "$(dirname "$0")/.."

flutter="$HOME/flutter-sdks/3.50.1/bin/flutter"
[[ -x "$flutter" ]] || flutter=flutter

# /tmp is RAM on many distros, and every test file compiles to ~150 MB there.
mkdir -p "$HOME/.cache"
TMPDIR="$(mktemp -d "$HOME/.cache/nexora-test.XXXXXX")"
export TMPDIR TZ=Asia/Dhaka
trap 'rm -rf -- "$TMPDIR"' EXIT

# Left by tool/bundle_tests.dart: the same tests again, 40 files to a process.
[[ "$*" == *test/bundled* ]] || rm -rf test/bundled

# --enable-vmservice lets the crawl collect garbage between pages
# (test/helpers/collect_garbage.dart).

systemd-run --user --scope --quiet --collect \
  -p MemoryMax="${TEST_MEM:-10G}" -p MemorySwapMax=1G -p OOMPolicy=kill \
  -- "$flutter" test --enable-vmservice "$@"
