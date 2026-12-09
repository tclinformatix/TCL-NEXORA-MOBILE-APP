# Releasing Nexora

The full guide, with the commands to run before pushing, is the Developer Book chapter
*Part V — Delivery & Operations → CI/CD and staging* (`Nexora Developer Documentations/NEXORA DELIVERY/ci-cd-and-staging/`).

| Branch | What a push does | Who gets it |
|---|---|---|
| pull request into `main` | `ci.yml`: the quick checks, 1 machine | nobody |
| `staging` | `staging.yml`: checks, then the staging app (installs beside the real one, staging servers) | testers |
| `production` | `release.yml`: checks, production packages, `vX.Y.Z` pre-release | Play internal testers |
| (by hand) | `promote.yml`: the same packages, not rebuilt | everyone |

## Make a release

1. Raise `version:` in `pubspec.yaml` (the part before `+`; CI sets the build
   number). `release.yml` refuses a version that is not newer than the last tag.
2. Merge into `staging` and try the staging app. Run `tool/full_check.sh` on your own
   machine, with an Android emulator started: the slow tests are not on GitHub, where
   they would use up the account's minutes. (*Full checks* runs them there, by hand.)
3. Merge into `production`. When `release.yml` is green, the build is on the Play
   track `PLAY_BETA_TRACK` names (internal testing) and on GitHub as a pre-release titled `vX.Y.Z (build N)`.
4. Run **Promote to production** with that tag. It needs *Staging checks* to
   have passed in the last two days (start it by hand); until its secrets `NEXORA_CONTRACT_USER`/`NEXORA_CONTRACT_PASSWORD`
   and the variable `STAGING_READY` are set, tick *without staging check*. A reviewer of the `production` environment approves.
5. Watch crashes, then run **Play rollout**: `raise`, then `complete`, with
   build number N.

## Something is wrong

- **Before promotion**: do nothing; only internal testers have it. Fix and release again.
- **During the rollout**: run **Play rollout** with `halt`. It does not wait for
  a reviewer. Those who updated keep the build: release a fix with a higher version.
- **Desktop**: to stop offering a build, edit `stable.json` in the bucket back to the
  previous version, build and addresses; its packages are still in
  `stable/<build>/`. Those who updated keep the new one.
- Play never goes back to an older build. To undo a change, revert the commit
  and release it as a new version.

## Set up once

Everything below is in GitHub → Settings. A job whose variable is not `true` is
skipped, so each part can be switched on by itself.

### Environments and branches

- Environments `staging`, `beta` and `production`. Required reviewers on
  `production` only.
- Branches `staging` and `production`, protected: pull request and CI required.

### Android (needed for the first release)

| Secret | Value |
|---|---|
| `ANDROID_UPLOAD_KEYSTORE_B64` | `base64 -w0` of the upload keystore |
| `KEY_PROPERTIES` | the text of `key.properties`, with `storeFile=upload.jks` |
| `PLAY_SERVICE_ACCOUNT_JSON` | a Play Console service account with release permission |

The variable `PLAY_BETA_TRACK` names the Play testing track (`internal`, where builds 1–4
already are); empty means `alpha`, Play's default closed testing track.
Build numbers start at 1001; Play refuses one lower than its newest.

### The rest

| Switch (variable) | Turns on | Also needs |
|---|---|---|
| `FIREBASE_STAGING_READY` | staging APK to testers | variable `FIREBASE_STAGING_ANDROID_APP`, secret `FIREBASE_APPDIST_SA`, a Firebase tester group `testers` |
| `DESKTOP_READY` | Windows and Linux packages; debug builds for every desktop and Apple platform in CI | nothing; on before `R2_READY` or `SNAP_READY` |
| `R2_READY` | Windows and Linux downloads, in-app update notice | variables `R2_BUCKET`, `DOWNLOADS_ORIGIN` (the bucket's public https address); secrets `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_ENDPOINT` |
| `SNAP_READY` | Snap store | secret `SNAPCRAFT_STORE_CREDENTIALS`; the name `nexora` registered |
| `STAGING_READY` | *Staging checks* | secrets `NEXORA_CONTRACT_USER`, `NEXORA_CONTRACT_PASSWORD`; the server (below) |
| `APPLE_READY` | iPhone and Mac, through TestFlight | Apple developer account; secrets `ASC_API_KEY`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `MATCH_GIT_URL`, `MATCH_PASSWORD`, `MATCH_GIT_BASIC_AUTHORIZATION`; bundle ids `com.tclinformatix.nexora` and `.staging` |

### Staging server

The runbook is `deploy/staging/README.md` in the HRM API repository. It sets up
all four services on the production host with their own databases and Redis
numbers, and fills them with a demo company.

## Not proven yet

None of these workflows has run on GitHub. Expect to fix small things on the
first `staging` push; do that before merging to `production`.
