# Build environments

Each file sets compile-time values read by `lib/config/app_config.dart`.

| File | Backend | Used by |
|---|---|---|
| `prod.json` | production APIs | beta and production releases |
| `staging.json` | staging APIs (seeded demo company) | staging app |
| `dev.json` (yours, gitignored) | local servers | `flutter run` on your machine |

```sh
flutter run --flavor staging --dart-define-from-file=config/staging.json
flutter build appbundle --release --flavor prod --dart-define-from-file=config/prod.json
```

Android, iOS and macOS also take `--flavor prod` or `--flavor staging`; the
staging app has its own id, so both can be installed. Linux and Windows have no
flavors. `DOWNLOADS_ORIGIN` and `UPDATE_CHANNEL` say where desktop builds look
for updates; CI fills them in, and an empty origin turns the check off.

Without a file the app behaves as before: release builds use production, debug
builds use `10.0.2.2` (Android emulator), `192.168.11.68` (physical Android
device) or `127.0.0.1` (everything else), ports 8000 (HRM), 4000 (ERP) and
8100 (AI).

To point a physical device at your own machine, copy `dev.example.json` to
`dev.json`, set `DEV_LAN_HOST`, and run with `--dart-define-from-file=config/dev.json`.
