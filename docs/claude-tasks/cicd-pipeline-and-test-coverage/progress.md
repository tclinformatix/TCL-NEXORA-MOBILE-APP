---
task: cicd-pipeline-and-test-coverage
status: IN_PROGRESS
---

# Objective

Finish the CI/CD pipeline plan (`~/.claude/plans/pasted-content-id-6be7-the-ap-stateful-cherny-of-853225ff-fbeb-408a-ab7d-5b7df27b8a69.md`) for the five Nexora repos, with the Flutter app's tests at plan coverage, and leave it ready for handoff.

# Current State

- App (`Nexora - App`, branch `farhan`): committed and pushed as `b3b70cd`. Full suite 7,533 pass, 5 skipped. 240 page goldens (Linux only). Desktop (Linux/macOS) apps, prod/staging flavors, build/staging/downloads/release/promote/rollout workflows, signing + packaging.
- HRM, ERP, Frontend, AI: staging settings, CI + deploy-staging workflows, `deploy.yml needs: ci` exist but are UNCOMMITTED and UNPUSHED (see Repository State).
- Nothing was run on GitHub or on the staging server.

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

- [ ] Commit + push HRM, ERP, Frontend, AI (branches differ: HRM/ERP/Frontend `farhan_v2`, AI `farhan_nexora_ai`). User said "to farhan"; confirm branch mapping first.
- [ ] Prove CI on a PR in each repo BEFORE merging (`deploy.yml needs: ci` blocks prod deploys until CI is green)
- [ ] Run actionlint on every workflow (never done)
- [ ] Staging server set-up (`TCL HRM API/deploy/staging/`): needs the user's go-ahead; touches the production server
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

- App: clean after `b3b70cd` on `farhan` (plus this handoff folder, uncommitted)
- HRM (`farhan_v2`): 16 changed paths, uncommitted
- ERP (`farhan_v2`): 13 changed paths, uncommitted
- Frontend (`farhan_v2`): 7 changed paths, uncommitted
- AI (`farhan_nexora_ai`): 6 changed paths, uncommitted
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

- "Push to farhan" meant the app's `farhan` branch; other repos not yet decided
- Payroll records page shows its empty state although its sample answer has data: cause not found

# Open Questions

- Which branch for HRM/ERP/Frontend/AI (their current branches, or a `farhan` branch)?
- Go-ahead for the staging server set-up? Staging test account?
- Other findings: web `EditCompanySalaryAppraisalSettingModal.jsx` calls undefined `showToast`; ~300 old web lint findings; unreachable app files (home_screen, filter_util_methods, multi_select_dropdown, ...); no attendance check-in endpoint in the app

# Next Action

Ask the user for the branch of each backend/web repo, then commit and push them (separate messages per repo, no Claude trailer). Then open a PR in each and watch the first CI run.
