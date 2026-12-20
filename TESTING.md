# Testing the Nexora app

Use the pinned SDK (`.fvmrc`, Flutter 3.50.x). Tests assume Dhaka time, so
prefix commands with `TZ=Asia/Dhaka` on Linux and macOS.

| What | Where | Run it with | In CI |
|---|---|---|---|
| Models, utils, services, providers, widgets, screens | `test/` | `flutter test` | every push, 8 shards |
| Repositories: every endpoint's request and answer | `test/repositories/` | `flutter test test/repositories` | every push |
| Every page opens in five server states | `test/routes/every_route_opens_test.dart` | `flutter test test/routes` | every push |
| Every control on every page is pressed, at phone and tablet width; forms are filled in, and records are shown draft, approved, rejected and completed | `test/crawl/` | `flutter test test/crawl` | every push |
| Golden images of widgets (same on every OS) and of 40 pages, light and dark, at three widths (Linux only) | `test/goldens/` | `flutter test test/goldens` | every push |
| App routes exist on the deployed backends | `test/contract/backend_routes_test.dart` | `flutter test test/contract` | every push |
| Journeys: sign-in, leave, payroll | `integration_test/flows/` | `flutter test test/flows` (host), `flutter test integration_test -d <device>` | host every push; emulator on PRs and nightly |
| Android's own UI: permission prompt, notification shade, file picker, Downloads | `patrol_test/` | `patrol test -d <device>` | emulator on PRs and nightly |
| The app against a real API (read-only) | `test/contract/live_api_test.dart` | see the file | nightly, once staging credentials exist |

The crawls and full runs can use up a desktop's memory. On Linux, run them under
a memory cap: `tool/safe_test.sh` for everything, or `tool/safe_test.sh -j 2
test/crawl`. `dart_test.yaml` runs at most four files at once. The script also
passes `--enable-vmservice`, which the crawl needs to collect garbage between
pages (`test/helpers/collect_garbage.dart`); without it each crawl file grows to
2.5-4 GB.

A test that boots the whole app and presses "preview" or "open" must pass
`buildApp(openFile: ...)` a fake, or the real viewer starts on your desktop.

## Fakes

- `test/helpers/fake_server.dart` answers HTTP from Dart. Hand it to the app
  with `buildApp(dio: server.dio())`; every repository then talks to it.
- `test/helpers/sample_backend.dart` serves `test/fixtures/sample_backend.json`:
  the answers the repository tests read. After changing a repository test,
  rebuild it:

  ```sh
  mkdir -p /tmp/rec
  NEXORA_RECORD_BACKEND=/tmp/rec flutter test test/repositories
  dart run tool/build_sample_backend.dart /tmp/rec
  python3 tool/synthesize_samples.py /tmp/rec
  ```

  This also rewrites `test/contract/app_endpoints.json`. Where a repository
  test answered with nothing (`{}`), `synthesize_samples.py` builds an answer
  from the model the app reads it into (every key its `fromJson` reads) and
  writes it to `test/fixtures/synthesized_backend.json`; recorded answers with
  data always win.
  An answer that still leaves a page empty is written by hand in
  `_byHand` in `sample_backend.dart`, and wins over both.
- `test/helpers/provider_world.dart` runs the app's own providers and
  repositories on that sample backend, and again on a failing server
  (`test/providers/world/`).

## Backend route snapshots

`test/contract/{hrm,erp}_routes.json` are the URL tables of the backends'
`production` branches. Refresh them when a backend's URLs change, from the
backend repo with its own venv (only the code is imported; no database is
touched):

```sh
DJANGO_SETTINGS_MODULE=tcl_hrm_api.settings.true_test PYTHONPATH=. \
  .venv/bin/python "../Nexora - App/tool/dump_django_routes.py" "../Nexora - App/test/contract/hrm_routes.json"
```

## Goldens

```sh
flutter test --update-goldens test/goldens   # after an intended UI change
```

Pages are pictured in `pages_golden_test.dart`. Leave out any page that draws
today's date. Text shows as blocks: that is the test font.

A mismatch leaves expected, actual and diff images in `test/goldens/failures/`.

## Coverage

```sh
dart run tool/gen_coverage_imports.dart && flutter test --coverage
dart run tool/check_coverage.dart            # fails below coverage_thresholds.json
dart run tool/check_coverage.dart --update   # raise the floors after adding tests
```

## Patrol on a device

```sh
dart pub global activate patrol_cli 4.10.0
patrol test -d <device id>                   # adb must be on PATH
```

The test runner settings in `android/app/build.gradle.kts` only affect these
instrumentation tests; the app's own builds are unchanged.
