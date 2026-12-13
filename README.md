# Nexora

The Nexora HR and ERP app for Android, Windows and Linux (iOS and macOS once the
Apple account exists). Its servers are the HRM API and ERP API repositories.

```sh
flutter run --flavor staging --dart-define-from-file=config/staging.json   # Android
flutter run -d linux --dart-define-from-file=config/staging.json           # no --flavor on Linux or Windows
```

Use the pinned SDK (`.fvmrc`). Linux builds need
`ninja-build libgtk-3-dev libsecret-1-dev clang cmake`.

- [config/README.md](config/README.md): which servers a build talks to
- [TESTING.md](TESTING.md): the tests and how to run them
- [docs/RELEASING.md](docs/RELEASING.md): releases, and what to set up for them
- `FEATURE_DEVELOPMENT_GUIDE.md`: how features are built
