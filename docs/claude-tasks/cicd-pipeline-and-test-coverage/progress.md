---
task: cicd-pipeline-and-test-coverage
status: IN_PROGRESS
---

# Objective

Finish the CI/CD pipeline plan (`~/.claude/plans/pasted-content-id-6be7-the-ap-stateful-cherny-of-853225ff-fbeb-408a-ab7d-5b7df27b8a69.md`) for the five Nexora repos, with the Flutter app's tests at plan coverage, and leave it ready for handoff.

# Current State

- App (`Nexora - App`, branch `farhan`): committed and pushed as `b3b70cd`. Full suite 7,533 pass, 5 skipped. 240 page goldens (Linux only). Desktop (Linux/macOS) apps, prod/staging flavors, build/staging/downloads/release/promote/rollout workflows, signing + packaging.
- HRM, ERP, Frontend (`farhan_v2`) and AI (`farhan_nexora_ai`): staging settings, CI + deploy-staging workflows, `deploy.yml needs: ci` are committed and pushed.
- 2026-12-07: CI proven on draft PRs `<branch> -> production` (#1 in HRM, ERP, Frontend, AI), all green. Titled "[DO NOT MERGE]": merging into production deploys.
- CI-proof fixes pushed: HRM `336c4f35` (0035 backfill skipped on a fresh DB; it selected 0038's column), Frontend `81e1a237b` (`vitest.config.mjs` was gitignored), AI `88c9858` (`SERVICE_NAME` in CI env).
- `origin/production` merged into HRM (`49442bec`), ERP (`77177b6a`), Frontend (`14607e54f`); AI had nothing new. 0 behind production.
- actionlint 1.7.12 (snap): no errors; only intentional-word-splitting shellcheck warnings, left as-is by the user's choice.
- App CI `b3b70cd`: 3 of 4 test shards hit the 30-min job timeout (goldens + crawls doubled the time). Split into 8 shards, pushed as `1012669`.
- App CI `1012669` (run 47807795789): all 8 shards pass (slowest 28.5 min); Coverage floors failed on services only, 81.3 < 81.9. Cause: `notification_service_test` started the real `xdg-open`. Fix (uncommitted): `NotificationService(openFile:)` + tests, test job timeout 45 min; projected services 82.4.
- Nothing run on the staging server.
- App CI green on `330c924` (run 47989836593).
- 2026-12-08: all four PR #1s merged into production and deployed, CI gate passing: Frontend `64b9da9`, ERP `4994e94`, HRM `69a934c`, AI `274667c`.
- HRM `6a04855f`: leave-flow tests failed once the test week crossed New Year (date-dependent fixtures, test-only fix).
- Pre-existing, not from this work: HRM deploy cannot resolve `nexora-ai.tclinformatix.com` (also in earlier deploy logs).
- Not verified: web site login, Celery workers answering `inspect`, AI service reachability.
- 2026-12-08/09: GitHub Actions blocked for `tclinformatix` by billing (payment failed or spending limit). Every job fails in seconds, deploys included, until the user fixes Billing & plans.
- App CI cut from ~160-220 min per push to an estimated 15-20 (not yet measured on GitHub): one "Checks" job on PRs into `main` with bundled tests (`tool/bundle_tests.dart`); slow tests in manual `full.yml` and local `tool/full_check.sh` (passed 2026-12-09: 7,524 quick + 26 crawl, coverage 85.4 vs floor 85.3); nightly schedule removed. Commits `f3b0198`, `594e4ac`.
- Staging now runs as user `nexora-staging` in `/srv/nexora-staging`, own Redis on 6390, root only via `/usr/local/sbin/nexora-staging-ctl`. Production merged into the four backends/web and `staging` branches created (HRM `615e0564`, ERP `649061a9`, Frontend `588a77a7f`, AI `3616af8`). The app has no `staging` branch yet (needs the Firebase staging app + secrets).
- ERP staging demo data (`seed_demo_company` + `system_manager/management/demo_operations.py`), all through the app's own services, verified on a throwaway DB (seeds twice without duplicates, debits = credits, stock reconciles with the ledger, zero drift): opening stock, POs + GRNs + QC (one rejection with draft debit note), production, sales O2C, project BOQ + budget, requisitions, transfers, material issues, adjustments, vendor bills + payment, customer collection + advance, asset register. ERP `fa91bd70`, `f34b49fd`, `14feebca` on `farhan_v2` (not on `staging` yet).
- Found while seeding, not fixed (production code, user to decide):
  - Both asset GL posting paths (`accounting/asset_management/utils/event_utils.py`, `asset_management/services/asset_posting_service.py`) build journal lines without `cost_center`, which `JournalLine` requires: the first fails with IntegrityError (seen); the second very likely. No tests cover either.
  - Weighted-average stock: emptying a bucket withdraws qty x rounded average, not its carried value; a transfer of all 100 polos (value 17,996.69, avg 179.967) left -0.01 subledger drift. A fix in `apply_out` alone moves the 0.01 to the receiving leg; every value-preserving second leg (transfer, QC release, ...) must take the withdrawn value.

# Completed

- [x] App pages: loan repayments, payroll records
- [x] Desktop platforms, flavors, update notice, release manifest tool
- [x] CI/release workflows for the app; docs `docs/RELEASING.md`, `TESTING.md`, `config/README.md`
- [x] Crawler fixed (reopens the page after Clear/Reset); runs under `tool/safe_test.sh -j 2`
- [x] Sample backend data for empty pages; 240 goldens, repeatable, date-independent
- [x] Crash fixes: budget item Edit with empty lists; bank advice template number format
- [x] Coverage floors raised (`coverage_thresholds.json`)
- [x] HRM/ERP `tests/baseline_failures.txt` (240 of 3,820 / 16 of 3,252)
- [x] App committed and pushed to `origin/farhan`

# Remaining

- [ ] User: fix GitHub billing; Cloudflare DNS `staging-hrm-api`, `staging-erp-api`, `staging-ai`, `staging-hrm`; send server `free -h` + `df -h` (needs ~3 GB RAM, 15 GB disk)
- [ ] After billing: one app CI run on PR #3, compare billed minutes with the 15-20 target; merge PR #3 into `main` only with the user's OK
- [ ] Staging server set-up (`TCL HRM API/deploy/staging/`): needs the user's go-ahead; touches the production server
- [ ] Bring the ERP demo-data commits onto `staging` (merge `farhan_v2`), with the user's OK
- [ ] App `staging` branch: Firebase staging app + secrets first
- [ ] Optional: other repos' secret scan on every push (~330 min/month)
- [ ] Contract tests against staging (`test/contract/live_api_test.dart`): needs the staging server + a test account
- [ ] Patrol on iOS: needs the Apple account
- [ ] Raise coverage to plan targets: total 85.4 (90), utils 91.7 (95), repositories 92.4 (95), services 82.0 (90), providers 84.5 (90), screens 82.9 (90)
- [ ] Build the placeholder page `/accounting/chart-of-accounts`
- [ ] Unverified: ERP `reset_staging` + ERP staging guard, web `next build`, `setup.sh`/`reset.sh` (only `bash -n`), installer run

# Relevant Files

- `docs/RELEASING.md`: branches, releasing, secrets/variables, "Not proven yet"
- `TESTING.md`: test layers, crawl/goldens, `safe_test.sh`
- `test/helpers/sample_backend.dart`: sample answers (`_byHand`, `_completed`) that make pages render
- `test/crawl/page_crawler.dart`: the crawler
- `test/goldens/pages_golden_test.dart`: 40 pages x light/dark x 3 widths
- `tool/safe_test.sh`: memory-capped runner
- `coverage_thresholds.json`, `tool/check_coverage.dart`: floors and check
- HRM `deploy/staging/` (README, setup.sh, reset.sh, units): staging runbook
- `.github/workflows/*.yml` in every repo: never run on GitHub

# Tests

- Added: 14 widget/service tests, `test/routes/app_routes_test.dart`, page goldens, crawl variants
- Run: full app suite with coverage, pass (7,533, 5 skipped). Earlier: AI 1666 OK; web `tsc` clean, guidance test 178/178; HRM/ERP migrate from nothing without drift
- Known failing (baseline files): HRM 240 (permission_test_cases 137, business_company 56, recruitment 41); ERP 16 (14 permission_manager, 2 bank_treasury.test_phase34, date-dependent near year end)

# Repository State

- App `farhan`: `594e4ac` (PR #3 into `main`, open)
- HRM `farhan_v2`: `615e0564`; ERP `farhan_v2`: `14feebca`; Frontend `farhan_v2`: `588a77a7f`; AI `farhan_nexora_ai`: `3616af8`; `staging` branches as listed in Current State
- User's own untracked files, never commit: HRM `.env.pre-truetest`, `dash_snap.yml`, `scratch_idsettings.yml`; Frontend `.env.local.pre-truetest`

# Decisions

- Phase 5 (staging) is code/scripts/workflows only; not run on the server (the user's report says it waits for a go-ahead)
- Windows: Inno installer only, MSIX left out
- Goldens are Linux-only (`@TestOn('linux')`); pages that draw today's date are left out
- Backends only ever run from scratch copies with no `.env` on throwaway Postgres/Redis (true_test .env points at remote DBs; ERP Redis DB 3 is shared with prod)

# Constraints

- No Co-Authored-By Claude trailer in commits; commit/push only when asked; show evidence before committing
- Flutter: `export PATH="$HOME/flutter-sdks/3.50.1/bin:$PATH" TZ=Asia/Dhaka`; run crawls via `tool/safe_test.sh -j 2` (they once crashed the desktop)
- Don't edit test/lib files while a suite runs; never read `FEATURE_DEVELOPMENT_GUIDE.md` whole

# Assumptions

- Payroll records page shows its empty state although its sample answer has data: cause not found

# Open Questions

- Go-ahead for the staging server set-up? Staging test account?
- Asset posting cost center: from the asset, its category, or the company default? Fix the stock emptying rounding?
- Other findings: web `EditCompanySalaryAppraisalSettingModal.jsx` calls undefined `showToast`; ~300 old web lint findings; unreachable app files (home_screen, filter_util_methods, multi_select_dropdown, ...); no attendance check-in endpoint in the app

# Next Action

Staging server set up 2026-12-09 (HRM `160dc4ad`, AI `1f6e7aa` on `staging`): user `nexora-staging`, read-only deploy key per repo, env files with generated secrets, databases + migrations, all services running (~1.4 GB), nginx + Let's Encrypt for the four hosts, Cloudflare DNS (proxied), pg_hba confines role `nexora_staging` to its 3 databases (backup `pg_hba.conf.bak-before-staging`). Production checked unchanged. Production AI `.env` and web `.env.local` chmod 600 (were world-readable). App PR #3 merged (`07c63569`); its CI took 8 min.
GitHub `staging` environments hold VPS_HOST/USER/PORT/SSH_KEY in HRM, ERP, AI, web; `STAGING_READY=true` in all four (set 2026-12-09 on the user's go). First deploys done: HRM, ERP, web via Actions; AI via the same steps over SSH (Actions billing blocked new jobs for a while). Web build OOM'd in its 3 GB cap: build-web now gets NODE_OPTIONS heap 3072 + MemoryMax=4G (HRM `7a2b175c`). Web `/` redirected to https://localhost:3900: nginx proxy_redirect added (HRM `57df3e10`; server file patched in place, backup /root/nexora-staging-nginx.bak-before-redirect). Reset+seed ran via `reset.sh` as nexora-staging (exit 0): 51 employees, MTX1001 signs in through the API (200), TCL10001 ok. "Reset staging" cannot be started from GitHub: workflow_dispatch-only files must exist on the default branch (`master`); until reset-staging.yml reaches master, run `sudo -iu nexora-staging bash /srv/nexora-staging/hrm-api/deploy/staging/reset.sh` on the server. Next: sign in on staging-hrm in a browser; optional secrets: web E2E_*, HRM/ERP APP_DISPATCH_TOKEN, app NEXORA_CONTRACT_*; app `staging` branch needs Firebase staging app.
App pipelines 2026-12-09: Firebase staging app `1:405379387514:android:af76d0019f0dc941142bc3` (project hrm-notification-ce0b8), config committed `7cb43ba`; App Distribution group `testers` = the 8 Play internal testers. Vars: FIREBASE_STAGING_ANDROID_APP, PLAY_BETA_TRACK=internal (Play has builds 1-4, 1.0.0, internal track). GCP service accounts github-appdist (Firebase App Distribution Admin) and github-play-release (invited in Play: NEXORA only, release to production + testing tracks + manage tracks); Play Android Developer API enabled. Original upload key lost: new upload key ~/keys/nexora-upload.jks (+ nexora-key.properties, nexora-upload-certificate.pem); Play upload key reset requested 2026-12-09; new key valid from 2026-12-11 16:26 (Dhaka). After that: push `farhan` to a new `production` branch -> release.yml -> build 1001 to the internal track. Keys in ~/keys (600): nexora-firebase-appdist-sa.json, nexora-play-release-sa.json. All four secrets set; FIREBASE_STAGING_READY=true; `staging` branch created: first run 48278033901 green, Nexora Staging 1.1.0 (1001) sent to the 8 testers.

2026-12-13: `farhan` pushed to new `production` branch → Release run 49094665589 green: Play internal upload accepted (so the 2026-12-09 upload-key reset went through), GitHub pre-release v1.1.0 (build 1001). Chart-of-accounts page built in the app (lazy tree from ERP `account/get-accounts?lazy=true`, `search-accounts`, companies from `accounting-utils/account/utils`); full suite 7,574 pass, floors hold (total 85.4). Not done: contract secrets (MTX1001 password is only in /srv/nexora-staging/demo.env; no VPS SSH key on this machine), `STAGING_READY` var in app repo, `beta`/`production` environments (gh token lacks repo admin, 403). Promote waits on those. HRM `reset-staging.yml` is on master and listed as active (never run). Frontend `farhan_v2` pushed (was 3 behind staging).
