# Build environments

Each file sets compile-time values read by `lib/config/app_config.dart`.

| File | Backend | Used by |
|---|---|---|
| `prod.json` | production APIs | beta and production releases |
| `staging.json` | staging APIs (seeded demo company) | staging app |
| `dev.json` (yours, gitignored) | local servers | `flutter run` on your machine |

```sh
flutter run --dart-define-from-file=config/staging.json
flutter build appbundle --release --dart-define-from-file=config/prod.json
```

Without a file the app behaves as before: release builds use production, debug
builds use `10.0.2.2` (Android emulator), `192.168.11.68` (physical Android
device) or `127.0.0.1` (everything else), ports 8000 (HRM) and 4000 (ERP).

To point a physical device at your own machine, copy `dev.example.json` to
`dev.json`, set `DEV_LAN_HOST`, and run with `--dart-define-from-file=config/dev.json`.
