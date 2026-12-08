#!/usr/bin/env bash
# Every check there is, on this machine, so it costs no GitHub minutes. Run it
# before merging to production: CI runs only the quick tests.
#
# Start an Android emulator first, to include the tests that need one. Without
# one the rest still runs. Memory cap: TEST_MEM, as in tool/safe_test.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

[[ -x "$HOME/flutter-sdks/3.50.1/bin/flutter" ]] && export PATH="$HOME/flutter-sdks/3.50.1/bin:$PATH"
export PATH="$PATH:$HOME/Android/Sdk/platform-tools:$HOME/.pub-cache/bin" TZ=Asia/Dhaka
step() { printf '\n== %s\n' "$*"; }

step Packages and analysis
flutter pub get --enforce-lockfile
rm -rf test/bundled # the same tests again
flutter analyze --no-fatal-infos
for env in staging prod; do
  flutter test test/config --dart-define-from-file=config/$env.json
done

step All tests, with coverage
dart run tool/gen_coverage_imports.dart
rm -f coverage/lcov.info
tool/safe_test.sh --coverage --reporter failures-only -j "${TEST_JOBS:-4}"

step Coverage floors
dart run tool/check_coverage.dart

emulator=$(adb devices 2>/dev/null | awk '/^emulator-.*device$/ {print $1; exit}' || true)
if [[ -z "$emulator" ]]; then
  step "PASSED, BUT NOT ON ANDROID: no emulator is running. Start one and run this again."
  exit
fi
step "Android emulator ($emulator)"
flutter test integration_test -d "$emulator" --flavor prod --dart-define-from-file=config/staging.json
command -v patrol >/dev/null || dart pub global activate patrol_cli 4.10.0
patrol test -d "$emulator" --dart-define-from-file=config/staging.json

step ALL PASSED
