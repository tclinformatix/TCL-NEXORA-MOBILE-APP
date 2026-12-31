# Nexora Flutter — Feature Development Guide

**Audience:** Claude agents building or modifying features in this app.
**Read this before starting new feature work** — especially the common "list + filters +
create/update/delete + audit history [+ tabbed details page]" shape, which covers most of the app.
The goal is consistency: a new feature should look and behave like it was built by the same person
who built the last one, not reinvent patterns that already exist.

This is a *living* document. If you establish a new reusable pattern, widget, or convention while
building a feature, add it here. If you find something here that's stale or wrong, fix it. Keep
feature-specific minutiae in the [Case Studies](#case-studies) section, near the bottom — everything
above it should stay generally applicable.

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [New Feature Checklist](#2-new-feature-checklist)
3. [Permissions](#3-permissions)
4. [Routing & Navigation](#4-routing--navigation)
5. [The Utils / Filter Convention](#5-the-utils--filter-convention)
6. [Reusable Global Widgets](#6-reusable-global-widgets)
7. [Screen Patterns](#7-screen-patterns)
8. [Screen File Organization (splitting large screens)](#8-screen-file-organization-splitting-large-screens)
9. [Provider Patterns](#9-provider-patterns)
10. [Model Conventions](#10-model-conventions)
11. [Known Gotchas & Lessons Learned](#11-known-gotchas--lessons-learned)
12. [Case Studies](#case-studies)
13. [Exemplar File Map](#13-exemplar-file-map)

---

## 1. Architecture Overview

Every feature is layered the same way:

```
Model  →  Repository  →  Provider  →  Screen / Widgets
```

- **Model** (`lib/models/<domain>/<feature>_models.dart`) — plain Dart classes with a
  `factory X.fromJson(Map<String, dynamic> json)` and, if the model is ever sent back to the API, a
  `Map<String, dynamic> toJson()`. See [Model Conventions](#10-model-conventions).
- **Repository** (`lib/repositories/<domain>Repositories/<feature>_repository.dart`) — one public
  method per API endpoint. Wraps `ApiService`, decodes the response with `_apiService.safeDecode`,
  and on a non-2xx status throws `ApiException(statusCode:, message: _apiService.extractMessage(decoded), details:)`.
  No UI-facing state lives here — it's a pure HTTP client for the feature.
- **Provider** (`lib/providers/<domain>Providers/<feature>_provider.dart`) — a `ChangeNotifier` that
  owns *all* UI state: `DataUiStatus` + error string per independent data slice, permission booleans,
  loaded data. Calls the repository, calls `notifyListeners()` after every state change. See
  [Provider Patterns](#9-provider-patterns).
- **Screen** (`lib/screens/<domain>/<feature>_screen.dart`, `..._details_screen.dart` if there's a
  details page) — `StatefulWidget`s that read/watch the provider and render purely off its state.
  `context.watch<XProvider>()` in `build()`, `context.read<XProvider>()` for one-off actions
  (button handlers, etc.).

**Registration:** every Repository and Provider is added to the root `MultiProvider` in
`lib/main.dart` — `Provider(create: (context) => XRepository(apiService: context.read<ApiService>()))`
for repositories, `ChangeNotifierProvider(create: (context) => XProvider(repository: context.read<XRepository>()))`
for providers. A details screen that needs its own state (permissions checked fresh, its own
paginated sub-lists) gets its *own* separate provider rather than reusing the list screen's — see
[Screen Patterns → Details screen](#details-screen-with-tabs) for why.

**Backend selection:** repositories take a `BackendSource backend` param (`BackendSource.hrm` or
`BackendSource.erp`), passed through to every `ApiService` call. HRM-side domains (Attendance,
Employees, Salary Advance, Payroll…) default to `.hrm`; ERP-side domains (Requisition, Accounting,
Asset Management, Project Management…) default to `.erp`. Check the API doc's base URL if unsure —
`/api/service_attendance/...` etc. is `.hrm`, most other prefixes are `.erp`. `BackendSource.ai` is the Nexora AI microservice
(`/api/nexora-ai/...`, port 8100); see the [Nexora AI](#nexora-ai-libscreensnexoraai-built-2026-12-03) case study.

**Folder/naming conventions** — follow these exactly, they're what let you find things by pattern-matching:

| What | Where | Naming |
|---|---|---|
| Models | `lib/models/<domain>/` | `<feature>_models.dart` |
| Repository | `lib/repositories/<domain>Repositories/` | `<feature>_repository.dart` |
| Provider | `lib/providers/<domain>Providers/` | `<feature>_provider.dart` |
| List screen | `lib/screens/<domain>/` | `<feature>_screen.dart` |
| Details screen | `lib/screens/<domain>/` | `<feature>_details_screen.dart` |
| A feature's own modals (once there are several) | `lib/screens/<domain>/modals/` | `<group>_modals.dart` — grouped by role, not one per modal; see [§8](#8-screen-file-organization-splitting-large-screens) |
| A feature's own shared helpers / small shared widgets | `lib/screens/<domain>/utils/` | `<feature>_utils.dart`, `<widget>.dart` |
| Cross-feature reusable widgets | `lib/widgets/<category>/` | see [§6](#6-reusable-global-widgets) for existing categories |

---

## 2. New Feature Checklist

Concrete steps for building a new feature end-to-end (list + create/update/delete + audit history,
optionally a tabbed details page). This is the exact sequence used to build the Workshifts feature.

1. **Read the feature's API doc file completely** before writing any code — it's usually left as a
   `.txt` file next to where the screen will live (e.g. `lib/screens/attendance/xxx_api_doc.txt`).
   Note every field name, every query param, every response shape. Don't guess field names.
2. **Add endpoint constants** to `lib/utils/api_endpoints.dart`, grouped under the feature's base URL
   constant (`static const String xBaseUrl = '...'`), following the existing naming pattern
   (`xFetch`, `xCreate`, `xUpdate(pk)`, `xDelete(pk)`, `xModelHistory`, `xHistoryById(pk)`, `xUtils`).
3. **Write the models** — see [§10](#10-model-conventions).
4. **Write the repository** — one method per endpoint, matching the model conventions above.
5. **Write the provider** — see [§9](#9-provider-patterns).
6. **Write the screen(s)** — see [§7](#7-screen-patterns). If the feature has more than two or three
   modals (bottom-sheet forms, export/report views, action modals), set up the
   `modals/` + `utils/` sub-folder split from the start rather than piling everything into one
   `<feature>_screen.dart` — see [§8](#8-screen-file-organization-splitting-large-screens).
7. **Permissions:** check `lib/utils/permission_registry.dart` for an existing `PermissionFeature`
   constant; add one if missing. **You don't need to touch `app_shell.dart`** — the sidebar is driven
   entirely by `PermissionsProvider.features` (fetched from the backend) filtered through the feature
   catalog (next item).
8. **The feature catalog (the one place a feature is described):** `lib/routes/feature_catalog.dart`
   lists every group and feature of the app, in drawer order. **A new page is one `FeatureSpec` entry**
   under its group; the drawer, the route table, `resolveRoute`, web/notification deep links, the
   permission list, the page finder and the labels all read it (`FeatureRegistry`, `feature_registry.dart`).
   See [The feature catalog](#the-feature-catalog-one-entry-per-feature) for the fields. A backend
   `(group, feature)` pair is only shown in the sidebar if the catalog lists it, in the catalog's order.
   The sidebar shows the **server's** label; the entry's `label` only stands in when the server sends none
   (and names the entries a superuser's locally built list shows); `useLocalLabel: true` shows the app's own
   name instead (`dashboards` → `analytics` is *Employee Workspace*). Screen app-bar titles are written in
   each screen, so rename those too.
9. **Routing:** add a route constant in `lib/routes/app_routes.dart` (needed only if another screen
   navigates to it by name; otherwise the catalog derives `/<group>/<slug>`). Put the screen builder in the
   catalog entry's `screen:`. A details screen reached only by pushing from a list card (never from the
   sidebar) is not a feature: give it a constant and a builder in `AppRoutes`' screen table (see
   `requisitionDetails` / `attendanceWorkshiftDetails`), and name it from its list's entry with `record:` if
   a link should open it.
10. **Register** the Repository (`Provider`) and Provider (`ChangeNotifierProvider`) in `lib/main.dart`.
11. **Verify:** run `flutter analyze --no-pub` and `dart format` on every touched file. Compare the
    issue count to the current baseline (see the note at the top of your session, or just re-run
    analyze before your changes to get a fresh baseline) rather than expecting exactly 0 — there are
    pre-existing unrelated warnings across the app. The bar is: introduce 0 *new* issues.
12. **Crawl the new pages and the ones tied to them**, not the whole app:
    `CRAWL_ONLY=<part of each route> flutter test --enable-vmservice test/crawl/scoped_crawl.dart`
    presses everything on those pages in every mode the full crawl has, in under a minute per couple of
    pages. Tied means pages that open them, that they open, or that show the same records. A change to
    code other pages share (a common widget, an app-wide provider, `ApiService`, the theme) needs the pages
    that use it too, or the whole of `test/crawl`. CI does not crawl: `tool/full_check.sh` runs the full
    crawl before a production merge.

---

## 3. Permissions

- Two flat registries in `lib/utils/permission_registry.dart`: `PermissionFeature` (one constant per
  feature key, matches the backend's feature name) and `PermissionAction` (`view`, `create`,
  `update`, `delete`, `auditView`, `auditViewModel`, plus feature-specific ones like `approve`,
  `reject`, `submit`, `export`, `excelExport`, `override` — **check what the feature's doc actually
  requires**, don't assume every feature needs only the standard six).
- Every provider gets a `checkActionPermissions({required BuildContext context, bool forceRefresh})`
  (or `checkPermissions` on details providers) that does one `PermissionsProvider.bulkCheckPermissions`
  call with a `PermissionCheckRequest(feature, action)` per action needed, then a `switch` over the
  results setting one bool field per permission, then `notifyListeners()`.
- **Even for a single permission, use `bulkCheckPermissions`.** `PermissionsProvider.checkPermission` (and the unused
  `PermissionGuard` built on it) calls `permission-check/check-permission/`. That endpoint only answers signed sibling services and
  reads `user_id`, so a user's token is refused. Every non-superuser got "no" from it, which hid the Nexora AI button until
  2026-12-03. Pass no `companyId` either, as the other screens do: a different one resets the shared permission cache.
- Screens call this in `initState`'s post-frame callback, `await`ed, before fetching any data — and
  again in pull-to-refresh. Always pass `forceRefresh: true` from screens: with the live channel up (below)
  it is served from the cache, and without it it asks the server.
- Gate the UI on `hasViewPermission`, rendering `NoPermissionDialog(requiredPermission: PermissionCheckRequest(feature, PermissionAction.view))`
  when false. `NoPermissionDialog` is a plain `AlertDialog`-shaped widget — render it directly as a
  child (inside a `SliverFillRemaining`/`Center`), not via `showDialog`.
- **Important pattern for details/standalone screens:** `hasViewPermission` defaults to `false`
  until the (forced, so never an instant cache hit) permission check resolves — if your `build()`
  checks `hasViewPermission` before an explicit "is the check even done yet" gate, the no-permission
  view **flashes** on every mount. Track a separate `permissionStatus` (`DataUiStatus`) on the
  provider (`loading` at the start of `checkPermissions`, `loaded` at the end), and have `build()`
  check `permissionStatus == initial || loading` first (show a spinner) before checking
  `hasViewPermission`. See `WorkshiftDetailsProvider`/`WorkshiftDetailsScreen` for the fix — several
  older list screens (`WorkshiftsScreen`, `AttendanceSettingsScreen`) still
  have the un-gated version and *may* exhibit the same flash; fix it if you touch one of them, don't
  go out of your way to fix others proactively.

### Live permission sync (built 2026-11-25)

- **The server pushes, the app doesn't ask.** `LiveSocket` (`lib/services/live_socket.dart`, `dart:io`
  WebSocket; one per session, a `Provider<LiveSocket>` in `main.dart`) opens HRM's notifications socket — `ws(s)://<hrm host>/ws/notifications/?ticket=…`, the ticket from `POST
  /auth/ws-ticket/` (single use, 60 s; never the access token in the URL) — and reads `{"type": "permission_version",
  "version": N}` (sent on every (re)connect and on any role / grant edit) into `onVersion`. It pings `{"action": "ping"}` every 25 s, drops a silent
  connection and reconnects with a growing, jittered delay (2 → 60 s). **The same socket carries the notifications** (see
  "Push notifications and the notifications screen" below): everything else it receives is on `LiveSocket.messages`.
- **`LiveSync`** (`widgets/general/`, wraps `MaterialApp`) runs it while someone is signed in and the app is in front. Superusers get
  it too (they need no permissions, but they have notifications). It was `PermissionSync` / `PermissionVersionSocket` until 2026-12-02.
- **`PermissionsProvider`** trusts its cache while the socket is up *and* the cache was read at the version last pushed *and* it is
  under 15 minutes old (a dated grant starts or ends without any write, so nothing is pushed). Then `forceRefresh` checks and
  `AppShell`'s `ensureLoaded(force: true)` make **no request**. A new version re-reads the feature list and every cached pair in the
  background (no `loading` state), after a 0.3 – 1 s random wait. **Not live ⇒ the old behaviour**, so a server or network without
  websockets loses nothing.
- **Open screens**: providers copy answers into their own flags, so `PermissionReload` (wrapped round every signed-in route in
  `AppRoutes.routes`) rebuilds a screen from scratch when a pair *it asked about* changed — after any sheet / dialog over it closes,
  keeping the filters it bound with `AppNavigation.bindState`. Screens pushed with a bare `MaterialPageRoute` aren't wrapped.
- **Tests**: `test/helpers/permission_sync_fixtures.dart` (`FakeGrants`, `LivePermissions` — `refreshDelay: Duration.zero`).

---

## 4. Routing & Navigation

- `lib/routes/app_routes.dart`: one `static const String` route constant per screen and the table of
  **non-feature** screens (auth, details, forms, modal-like pages); `AppRoutes.routes` is that table plus the
  screens of every catalog entry. `resolveRoute(groupKey, featureName)` is a thin call to
  `FeatureRegistry.routeFor` (a pair the catalog does not know gets a generic `featureRoute()` path no screen
  answers). Feature screens live in `lib/routes/feature_catalog.dart`, see
  [The feature catalog](#the-feature-catalog-one-entry-per-feature).
- The sidebar (built inside `AppShell`, driven by `PermissionsProvider.features`) calls
  `AppRoutes.resolveRoute(groupKey, featureName)` to get the route for each nav item and opens it
  with `AppNavigation.switchTo(route)` (never `pushReplacementNamed` / `pushNamed` — see
  [Navigation history](#navigation-history-appnavigation)). Sidebar-reachable screens need only their
  catalog entry.
- Screens pushed by tapping something (a list card → its details screen) use
  `AppRoutes.navigatorKey.currentState?.pushNamed(AppRoutes.xDetails, arguments: item.id)` and the
  routes-map builder reads the argument back out:
  ```dart
  xDetails: (context) {
    final args = ModalRoute.of(context)?.settings.arguments as int; // or String, per the id type
    return XDetailsScreen(xId: args);
  },
  ```
- Back navigation from a details/standalone screen: `AppRoutes.navigatorKey.currentState?.pop()`,
  used both for the AppBar back button and after a successful delete.

### Navigation history (`AppNavigation`)

Top-level destinations (everything in the drawer, plus Settings / My Profile / Change Password) are **not**
stacked on the Navigator. `lib/routes/app_navigation.dart` replaces the whole stack on each switch and records
`(route, arguments)` in a `NavigationHistory` (`lib/routes/navigation_history.dart`, pure Dart, newest last,
capped at 50). Back rebuilds the previous destination from that record; the exit-confirmation dialog appears
only when no earlier destination is left, whichever screen that is.

- **App start / sign-in:** `AppNavigation.launch()` resets the history to `[dashboard]`. Splash calls
  `launch(useDevLaunchRoute: true)`: in **debug builds** that opens `AppNavigation.devLaunchRoute` (the feature
  being worked on) with the dashboard seeded beneath it, so back behaves as in production. Release builds
  always start on the dashboard. Change the constant, don't edit splash.
- **Switching destinations:** `AppNavigation.switchTo(route, args: ...)`. Recorded chronologically — returning
  to the dashboard does not clear anything, so earlier pages stay reachable. Switching to the destination
  already shown (same route and equal args) is a no-op.
- **A screen that finishes by handing over to another** (the add-employee form → the list, the not-found screen
  → home): `AppNavigation.replaceCurrent(route)`, so back doesn't return to the finished screen.
- **Never** use `pushReplacementNamed` / `pushNamedAndRemoveUntil` for a drawer-level move; it bypasses the
  history. `pushReplacementNamed` is still right *within* a feature (details → details, e.g. opening a copy).
- **Pushes inside a feature** (list → details → edit, hub → sub-view) stay plain `pushNamed` calls on the real
  stack and pop normally; they are never recorded.
- **How `AppShell` decides:** a screen that is first on the Navigator stack (`ModalRoute.isFirst`) is a
  top-level destination, so back goes through `AppNavigation.goBack()` and, with nothing left, the exit dialog;
  back first closes an open drawer. An `AppShell` screen pushed on top of another (the hierarchy / tax /
  report sub-views) therefore needs no flag — there is no `canPop` parameter any more.
- **A top-level screen with unsaved changes** passes `AppShell(confirmLeave:)`: it is asked before back or the
  drawer leaves, and answers false to stay. A `PopScope` of the screen's own cannot do this, as `AppShell`'s would
  still run and navigate. Reference: `default_permissions_screen.dart`.
- **Only the route name and arguments are rebuilt.** A restored screen is built fresh: scroll position and
  unsaved local state are gone, and filters survive only if they live in a provider that outlives the screen.
- **Logout** (chosen or forced) calls `SessionScope.restart()`, which forgets the history and replaces the
  navigator and every provider — see [Sessions and sign-out](#sessions-and-sign-out).
- **Without a `BuildContext`:** every method goes through `AppRoutes.navigatorKey`, so it can be driven from a
  push-notification tap handler. Tests swap the screens with `AppNavigation.routeTableOverride` and the history
  with `AppNavigation.history`; `test/widgets/app_shell_navigation_test.dart` is the reference.

### Restoring a list's filters on back (opt-in)

Back navigation rebuilds a top-level screen, and the screen still runs `resetDataAndState()` first (see
[§9](#9-provider-patterns)), so filters would otherwise start from their defaults. A list can opt in to
getting the **user's choices** back — company, filters, search text, a date range — while everything else
(data, permissions) stays fresh. Built for the employee list first, then rolled out to the lists that reset
on entry; a screen that never resets its provider (assets, accounting, project management, My Loans / My
Advances) already keeps its filters and needs nothing.

- **The provider** `implements NavigationRestorable` (`lib/routes/navigation_restorable.dart`):
  `captureNavigationState()` returns a map of plain values, `restoreNavigationState(state)` sets the fields
  (and `notifyListeners()`), nothing more. It runs after `resetDataAndState()` and before the first fetch,
  so the fetch that follows uses the restored fields. Use the same keys in both; a nullable filter stays
  null, a non-null one takes a default (`(state['x'] as String?) ?? ''`).
- **The screen**, in the same post-frame callback, right after `provider.resetDataAndState()`:
  ```dart
  final restored = AppNavigation.bindRestorable(
    context,
    provider,
    extra: () => {'picks': captureFilterPicks(_pickControllers)}, // only with server-searched dropdowns
  );
  if (restored != null) {
    provider.restoreNavigationState(restored);
    _searchController.text = restored['search'] as String? ?? '';  // seed what the screen owns
    restoreFilterPicks(restored['picks'], _pickControllers);
    setState(() {});
  }
  ```
  `restored` is null on every visit that is not a back to this screen, so a normal drawer visit is
  unchanged. `bindRestorable` also registers the capture, which `AppNavigation` calls just before it
  replaces the screen, and forgets it on the next navigation (nothing keeps the screen alive).
- **What goes in a snapshot:** ids, strings, enums, `DateTime`s, a tab index, and the few selected option
  objects a dropdown needs. **Never** rows or other loaded data, widgets, `State`, `BuildContext`,
  controllers or providers; debug builds throw (reported, navigation still proceeds) for those and for any
  collection over 100 items. 50 history entries × a small map is negligible.
- **Seed what the screen owns.** Search boxes and date text fields are screen state: put the restored text
  back, or the list is filtered by something the box does not show. A filter that is derived from the
  provider when the drawer builds (some date controllers) needs no seeding. If a date is kept on the screen
  in a display format (the requisition lists), restore nothing for it rather than half of it.
- **Server-searched dropdowns** (`EntityFilterDropdown` with a `searchController`) show a pick that is not
  in the loaded page from a per-controller memory. Put it in the snapshot with `captureFilterPicks` /
  `restoreFilterPicks` (`entity_filter_dropdown.dart`), keyed by the names you choose. Dropdowns over a list
  that is loaded in full (companies, statuses) need nothing.
- **Validate on load.** A restored company or option that no longer exists must fall back to the default
  once the utils load (most `fetchUtils` already re-select the first company when the chosen one is not in
  the list).
- **Several lists under one route** (tabs in one screen, the holidays and overtime pages) give each list its
  own `slot: 'name'` in `bindRestorable`; each gets back only its own snapshot.
- **Shared list screens** wrapped by an "employee" management screen (resignations, working-location
  transfers, investments, early payouts) take `pickControllers:` from the wrapper, which owns the extra
  dropdowns' controllers; the subclass provider overrides capture/restore and extends `super`'s map.
- **Not worth it for** screens pushed on top of a hub (tax / hierarchy / report sub-views: back pops to the
  hub, which is never rebuilt), forms, calculators, details pages and the signatory-layer wizard.
- **No page number.** A list scrolls, so there is no page to restore: the snapshot holds the filters and search
  only, with no `'page'` key, and the restored provider's first `fetchX()` reads the list from the start.
  `resetDataAndState()` calls `list.reset()`. A list with nothing to restore (payroll run / disbursement cards,
  bank advice) restores filters only. Known edge: if the restored company no longer exists the provider falls
  back to its default company and shows that company's rows.
- **Screens that reset a personal portfolio** (My Loans, My Advances) call `resetState()` on entry, like
  every other list, so the last visit's or last user's data is never shown while the new load runs.
- **Tests:** `test/providers/navigation_restorable_providers_test.dart` (capture → reset → restore →
  capture) and `test/widgets/employee_list_navigation_state_test.dart` (the whole back journey) are the
  references; `test/widgets/navigation_state_test.dart` covers the mechanism.

### The feature catalog (one entry per feature)

`lib/routes/feature_catalog.dart` returns the app's `FeatureGroupSpec`s, each a drawer group holding
`FeatureSpec`s in the order the drawer shows them. `FeatureRegistry` (`feature_registry.dart`) builds lookups
over it once. **Adding a page to the app is one more `FeatureSpec`:**

```dart
FeatureSpec(
  'my-loans',                       // the backend's feature slug (permission list key)
  'My Loans',                       // label (server's wins unless useLocalLabel: true)
  screen: (context) => const MyLoansScreen(),
  record: RecordLink(               // a link /loan/my-loans/12 opens the details screen
    AppRoutes.myLoanDetails,
    args: (id, companyId) => MyLoanDetailsArgs(loanId: id, companyId: companyId),
  ),
),
```

What each field gives you, and what it defaults to:

- **Order and priority** = position in the list (groups and features alike); no numbers to renumber.
- **Route** = `/<group>/<slug>` for a built feature. Pass `route: AppRoutes.x` only when the path must differ
  (the web's name for it, or a constant other screens navigate to). Without a `screen` and a `route` the entry is
  "not built yet": the drawer opens "not found" and the page finder leaves it out.
- **Screen** = `screen:`; it is wrapped in `PermissionReload` like every signed-in screen. One entry per route:
  a second entry for the same route (an alias such as `role-permissions`) names `route:` and has no `screen`.
- **Web links** = a listed, built feature answers to its slug. If the web calls it something else, or it has
  several names, say `web: ['my-regularization-request']`. A page the drawer does not list is reachable by a
  link only when it says `web:`. `record:` names the details page a link to one record opens (`stringId: true`
  for ERP UUIDs; its own `web:` when the record's name differs from the page's). `listArguments:` pre-fills a
  list from the link's query (My Early Payouts).
- **Other names the server uses** = `aliases: ['employee']`. The server may send a feature under a different key than
  its slug (`employee` for Employee List, whose slug stays `employee-list` for older servers); the catalog answers to
  all of them (`answersTo`). If a server sends **both** names, `PrimaryFeatureModel.fromJsonWithKey` lists the feature once
  (the permitted one wins) — two drawer rows resolving to one route would share a `GlobalKey` and fail with "Duplicate
  keys found".
- **Hidden** = `listed: false` on a feature or group: the app can open it (`resolveRoute` answers) but the
  drawer and the finder do not show it. The ERP groups are hidden this way until they are shown.
- **Drawer section** = the group's `section:` (`DrawerSection.hrm` default, `.erp`, `.system`).

A feature that is **not** in the catalog is not in the drawer, even if the server returns it. A details screen
that a list pushes to is not a feature: keep its builder in `AppRoutes`' table and reference it from `record:`.
`test/routes/feature_registry_test.dart` fails if a listed feature opens no screen, two features open one
screen, two features claim a web segment, or a `record:` route is not registered.

### Page finder (search for a page)

Built 2026-12-06, after the web's top-bar page search (`HRM-SITE/.../TopNavigationBar/components/PageSearch.jsx`).
The drawer's search icon opens `PageFinderScreen` (`lib/screens/pageFinder/`): a search bar; with it empty, **Recent**
(last 8 opened) and **Frequently used** (top 6 by frecency, 2+ visits); typing lists matches grouped by drawer
group. Picking one pops the finder with the `FinderPage`; **`AppDrawer._openPageFinder` then opens it** (after the
same `confirmLeave` question a drawer tap asks, and doing nothing for the page already shown). The finder is a
pushed page, like Nexora AI, not a destination in the navigation history.

- **No list of its own.** `PageFinderIndex.fromFeatures` (`lib/models/pageFinder/page_finder_models.dart`) walks
  `PermissionsProvider.features` and asks `AppRoutes.resolveRoute` — exactly what the drawer does — so a new
  catalog entry makes a page searchable with no further step. Left out: features the user may not see, and
  features with no screen (`AppRoutes.isUnknownRoute`; the drawer shows those as "not found", search should not).
  Two features opening one screen are one page (first in drawer order). Four account pages (My Profile, Change
  Password, Notifications, Settings) are added because they are not features.
- **Identity is the route**, not the slug or label: visits are stored by route, so renaming a label loses nothing,
  and a route that no longer resolves to a page is silently dropped from the lists.
- **Ranking** is the web's: whole query = label 100 / label prefix 60 / label contains 40, each query word found
  in label + group + feature name as words +15 (+10 in the label, +5 in the group), **every word must match**; ties
  go to the page used more lately, then drawer order. Frecency = visits × (3 within 24 h, 2 within 3 days, 1.5
  within a week, 1, 0.5 beyond 30 days).
- **Recording** hooks one place: `AppNavigation.destinationObserver`, called by `switchTo` only (not back, launch or
  `replaceCurrent`, which are not the user choosing a page). So drawer taps, notification links and finder picks
  all count. `PageFinderProvider` registers itself (`lazy: false` in `main.dart`) and unregisters only if the
  observer is still its own, as a rebuilt `SessionScope` registers the new one first.
- **Storage:** one JSON value per user in `flutter_secure_storage` (`page_finder_visits_<userId>`, capped at 100
  pages by last visit), through `PageVisitStore` so tests use a memory fake. No SQL package: it is a hundred small
  records read whole. The provider exists before sign-in, so it loads the user's history on first use
  (`ensureLoaded`) and keeps a separate history per user id.
- **Not covered: tabs.** The web also finds a tab inside a page (a hand-written `QUICK_SUPPLEMENTARY_ITEMS` list of
  ~200 entries). Only four screens take an initial tab (`employee_details`, `asset_details`, `role_details`,
  `employee_access_details`), and tabs are not in any feature list here, so there is nothing to derive them from.
  When a screen can open on a given tab, add it as another `FinderPage` source (route + arguments) rather than a
  second list in the finder.

**Where a feature's name lives.** In one place: `lib/routes/feature_catalog.dart`
([below](#the-feature-catalog-one-entry-per-feature)). The finder, the drawer, the route table and the links all
read it, so they cannot drift; `test/routes/feature_registry_test.dart` checks that every entry is consistent.

Tests: `test/models/page_finder_models_test.dart` (index, ranking, frecency), `test/providers/page_finder_provider_test.dart`
(history, per-user, load race, observer, store), `test/widgets/page_finder_screen_test.dart` (the screen and the
whole drawer → finder → page flow).

### Push notifications and the notifications screen

Built 2026-12-02. The server pushes through FCM; the app shows every push as a system notification in the
tray (app in front, in the background or closed), keeps a notifications screen like the web's bell, and opens
the page a notification's web link names. Backend: `HRM-API/notification/` (`utils/service.py`,
`utils/devices.py`, `notification_viewset.py`).

**How the server works (read this before changing anything).**
- A device is registered by the **login or token-refresh body**: `fid` (the Firebase Installation ID), `device_type`,
  `device_id`, `device_name`, `app_version`. There is no register endpoint, and the server **no longer accepts
  `fcm_token`** (registration tokens are dropped; the 2026-12-02 migration deleted every stored one). The FID is tied to the login session
  (JWT `sid`); logout (`/auth/logout/`), password change or revocation switches it off, and a refresh
  re-touches it (devices not refreshed within the refresh-token lifetime are skipped).
- A push is `notification: {title, body}` (body cut at 100 chars) **plus** `data: {notification_id,
  user_notification_id, notification_type, link}`, Android `channel_id: 'default'`. `link` is a full **web**
  URL (`generate_link(path)`), empty when the sender had none.
- REST (HRM `/api/service_notification/notification/`): `fetch-user-notifications/`,
  `fetch-user-unread-notifications/` (page-numbered, `page`/`page_size`; the unread list's `count` is the bell),
  `mark-as-read/` (PUT, **multipart form**, `notification_ids` = *user-notification* ids; "all" is
  `mark_all=true` plus a blank id, because an empty id list is refused). **The REST lists know only pages**:
  date, search and unread-first filters exist only on the socket (`ws/notifications/`).
- Socket (`NotificationConsumer`): on connect it sends `{"type": "initial", "notifications": {…, "unread_count"}}`
  (newest 20), then `permission_version`; a notification created for the user arrives as `{"type":
  "new_notification", "notification": <the same row as REST>}`; `{"action": "fetch-notifications", page, page_size,
  start_date, end_date (yyyy-MM-dd), unread_only, unread_first, search}` is answered by `{"type": "notifications",
  "notifications": <a page, as REST>}`. **There is no request id**: answers come back in the order asked.
  The web's own comments say `new_notification` does not always arrive, hence its 30 s poll.

**Pieces** (`lib/services/push/`, `lib/routes/`, `lib/providers/notificationProviders/`):
- `PushService` (device-level, created in `main()` outside `SessionScope`, `PushService.current`) owns the
  token and the three message streams through a `PushTransport` seam (`FirebasePushTransport`; tests use a
  fake). It implements `DeviceRegistration`, which `ApiService` (every token refresh) and `AuthRepository`
  (sign-in, verify-email) call for the device fields; `confirmed()` records what the server accepted, so
  `registrationStale()` knows when a refresh must carry the token again.
- **Tray, by app state.** Background/closed: the *system* shows the server's `notification` block on the
  `default` channel; the app only has to have created that channel (`NotificationService.initialize`, importance
  max) and declared the default channel/icon/colour in `AndroidManifest.xml`. In front: FCM shows nothing, so
  `PushService._foreground` posts the same notification through `NotificationService.showPush`
  (flutter_local_notifications, `default` channel, `PushPayload` JSON as payload). A data-only message is
  shown by `firebaseMessagingBackgroundHandler` (top-level, `@pragma('vm:entry-point')`).
- **Taps** from all sources (`getInitialMessage`, `onMessageOpenedApp`, the local notification's response
  callback, plus `getNotificationAppLaunchDetails`) reach `NotificationLinkRouter.open(PushPayload)`. A tap can
  arrive before any session exists (splash, sign-in), so it only sets a **pending target**;
  `AppNavigation.launch()` calls `consumePendingAfterLaunch()`, and the target is dropped after 15 minutes or
  on sign-out. A target is opened as: no link -> the notifications screen; a link the app has no page for
  (or one it will not follow) -> the **not-found screen** (`AppRoutes.notFound`, title "Page Not Found", the same
  screen the drawer opens for an unrouted feature; the notifications screen's own tap does the same); a **detail**
  page -> `pushNamed` over what is on screen (back returns to it); a **list** -> `AppNavigation.switchTo`.
  Opening also marks the notification read, as every major app does (`NotificationLinkRouter.onOpened`, set by
  `PushSync`); verified on the emulator for a tap with the app in front, in the background and closed.
- `PushSync` (`lib/widgets/general/push_sync.dart`, wraps `LiveSync` in `MyApp`) is the session-scoped glue:
  after sign-in, when the token changes and on resume it asks `registrationStale()` and, if so,
  `ApiService.refreshSession()` (a refresh carrying the token); it also refreshes the bell's count and gives the
  router its download handler.
- `NotificationsProvider` (session provider) holds the unread count and the All / Unread feeds, applies read
  changes optimistically with rollback, remembers the ids this session marked read (`_readHere`) and applies them
  to every page that comes in (the refresh a tray tap's resume starts can be answered before the mark lands, and
  would otherwise show the item unread again; a refused mark is forgotten), drops answers to superseded requests (a generation counter per feed) and
  refreshes whatever is loaded when a push arrives in front (`PushService.onReceived`). **Live socket**
  (`live: LiveSocket.messages`): `initial` sets the unread count and catches up every loaded list (it is sent on every
  reconnect, so a trip to the background or a dropped connection loses nothing); `new_notification` puts the row on top
  of the lists it belongs in (deduplicated by id, honouring the date range), bumps the bell at once and then
  re-reads the server's count, so the push and the socket both announcing the same notification cannot leave it
  off by one. **Date range** (`NotificationRange`, `provider.range` / `setRange`, applies to both lists): changing it
  drops what was loaded, so the screen calls `load` again; while it is set the unread list no longer sets the bell
  (it is a subset).
- `NotificationRepository.fetchPage(range:)` reads a range **over the socket** (`LiveSocket.request`, which waits up
  to 12 s for a connection and for the answer; an answer that never comes closes the connection so a late one cannot
  be taken for the next request's); no range goes over REST as before, so the plain lists need no socket. With no
  connection the filtered list shows an error with Retry.
- Screen: `NotificationsScreen` (`/notifications`, a top-level destination: `AppNavigation.switchTo`). All /
  Unread via `CupertinoSlidingSegmentedControl`, grouped by day, infinite scroll, pull to refresh, Mark all as
  read. A Filters icon (badge = dates set) opens the end drawer (`FeatureFilterDrawer`: Start Date, End Date, Reset
  Filters) like other list pages. Style mapping (icon/colour by type and title wording) is the web's, in
  `notification_widgets.dart`.
- Entry points: the drawer's icon row under the branding header (theme switcher, find-a-page, Nexora AI when
  allowed, settings, notifications, in that order; `AppDrawer._buildQuickActions`, providers read nullable so it
  works wherever the drawer does) and a
  bell with the unread badge beside the approvals button in `WorkspaceTopBar`.

**Link mapping.** `AppLinks.resolve(link, apiHost:)` (`lib/routes/app_links.dart`) is the one mapper, shared
with the Employee Workspace (`workspaceLink` is now a thin wrapper). Only path and query are read (the web host
is irrelevant); the last segment is the record id and the one before it the page, a lone page name opens that
list. Only `http(s)` or relative links are accepted (never `javascript:`/`intent:`/`file:`), links over 2048 chars
are refused, and a `download-temp` link is followed **only** when it points at the app's own API host. Which
segment names which page is **not** in `AppLinks`: it reads the catalog (`FeatureSpec.web`, `.record`,
`.listArguments`). To support a new notification link, say so on the feature's entry (a `record:` for a details
page, with `args:` building the typed `*DetailsArgs` if the route takes one) and extend
`test/routes/app_links_test.dart`. Links the app cannot map
(`payroll/payroll-approval?id=`, the working-location-transfer ones that are sent blank) fall back to opening the
notifications screen.

**Sessions.** The server's logout is what stops pushes to a device, so `AuthRepository.signOut` now calls
`/auth/logout/` first (4 s cap, bearer sent by hand so an expired token cannot trigger the forced-logout path;
one `refreshSession()` retry on 401) and clears local data regardless. `SessionScope.restart` also clears the
pending tap and takes every notification out of the tray (`PushService.clearDelivered`). A push carries no
user id, so a tap on one that belongs to another account on the same phone opens a page that API will refuse.

**Firebase setup (not in the repo).** The app builds and runs without it; push is simply off
(`PushService.isAvailable == false`, nothing is sent to the server). To turn it on:
1. Register the Android app `com.tclinformatix.nexora` in the **same Firebase project the backend's service
   account belongs to** (`FIREBASE_CONFIG` in HRM-API settings) and put `google-services.json` in
   `android/app/`; the Gradle plugin is applied only when that file exists.
2. iOS: add `GoogleService-Info.plist` to `ios/Runner`, enable the Push Notifications capability and upload an
   APNs key to Firebase (`UIBackgroundModes: remote-notification` is already in `Info.plist`). Not built or
   tried on iOS.
3. The app addresses the device by **FID**: `FirebasePushTransport` calls `FirebaseMessaging.register()` at start-up
   and reads the FID from `onRegistered` (the only source; do not read it from Firebase Installations directly, the
   server warns that such an FID is not registered for messaging). `getToken()` / `onTokenRefresh` are deprecated
   and not used. `PushService.payload()` sends `fid` plus the device fields; `onFidChanged` re-sends after a new
   registration. **Android needs `<meta-data android:name="firebase_messaging_installation_id_enabled" android:value="true"/>` in `AndroidManifest.xml`**, or `register()` throws "API disabled" and no FID ever arrives (found on the emulator). The server sends with `MulticastMessage(fids=...)`, so its `firebase_admin` must be a version that
   supports it. Backend and app moved together: an old app build sending `fcm_token` registers nothing.

**Tests:** `test/routes/app_links_test.dart`, `test/routes/notification_link_router_test.dart`,
`test/services/push_service_test.dart` (fake transport), `test/providers/notifications_provider_test.dart`,
`test/widgets/notifications_screen_test.dart`, `test/widgets/notification_entry_points_test.dart`,
`test/repositories/notification_repository_test.dart`, `test/services/live_socket_test.dart` (a local `HttpServer`
socket), `test/widgets/live_sync_test.dart`;
`FakeNotificationRepository` / `FakeThemeProvider` in `test/helpers/notification_fixtures.dart`, and
`WorkspaceHarness` now provides a `NotificationsProvider` and theme. A real device with a real Firebase project
is the only way to test the tray itself; it was not done.

### Forced store update (built 2026-12-08)

An outdated app cannot be used. `ForceUpdateGate` (`lib/widgets/general/force_update_gate.dart`) sits in
`MaterialApp.builder`, above the navigator, and asks the store at start and on every resume. While there is a newer
version the navigator is **not in the tree**, so no route, back press or notification tap gets past it. New screens
need nothing.

| | Android (`PlayStoreUpdater`) | iOS (`AppStoreUpdater`) |
|---|---|---|
| Source of truth | Play In-App Updates, through `AppUpdateChannel.kt` | Apple's public lookup, `itunes.apple.com/lookup?bundleId=…` |
| Compared | Version code (the `+N` in `pubspec.yaml`) | Version name (`1.2.0`); only a **newer** store version blocks |
| What the user sees | Play's full-screen immediate update; an "Update required" screen if closed | An iOS-style alert with only "Update", which opens the store page |

- **Off in debug builds**, on web and on desktop (`AppUpdater.forPlatform`). Release and profile builds check.
- **A failed check lets the user in** (offline, sideloaded, store error), but never lifts a block already shown.
- It is all or nothing: every newer release is mandatory. There is no optional update or minimum-version setting.
- A build without the gate cannot be forced; it covers installs from the first release that contains it.
- Not the `in_app_update` plugin: it had a reported AGP 9 build failure. The dependency is
  `com.google.android.play:app-update` in `android/app/build.gradle.kts`.

**Every release:** raise the version code (Android) and the version name (iOS) in `pubspec.yaml`. A release that
raises only `+N` is not seen by iOS. A Play staged rollout forces only the users it has reached.

**Testing on Android** (needs a Play install; not yet done as of 2026-12-08): upload version code N to a test track
and install it from Play with a tester account, upload N+1, wait until Play offers it to that account, then reopen
the app. Internal app sharing also works: install N from its link, open the N+1 link without tapping Update, then
open the app.

#### Turning it on for iOS (once the App Store page exists)

Nothing has been built or run on iOS yet, and the app is not on the App Store, so the lookup finds nothing and
blocks nothing. **There is no placeholder URL or app ID to fill in:** the bundle ID is read from the installed app,
and the store page address comes back from the lookup (`trackViewUrl`).

1. Create the App Store Connect record with the bundle ID **`com.tclinformatix.nexora`** (what
   `ios/Runner.xcodeproj` uses). A different ID in either place means the lookup never finds the app.
2. Build the first iOS release from code that contains the gate, and publish it. TestFlight alone is not enough:
   the lookup only knows released versions.
3. **Check the countries the app is sold in** (App Store Connect → Pricing and Availability). The lookup asks the
   store of the device's region, then the US store. If the app is not available everywhere, a device whose region
   does not carry it and is not served by the US fallback is never blocked. In that case fix the storefront in
   `AppUpdater.forPlatform`, e.g. `AppStoreUpdater(countryCode: 'BD')`.
4. Once released, open `https://itunes.apple.com/lookup?bundleId=com.tclinformatix.nexora&country=bd` (use a country
   you sell in). Expect `"resultCount":1` with the released `version`. It can lag behind a release for a while.
5. Test on a **real iPhone** with a build older than the store: `flutter run --release --build-name=0.9.0` (any
   name lower than the released one). Expect the alert at start, "Update" opening the store page, and the alert
   still there on return. Then run with the released version name: no alert.

Keep in mind afterwards:

- TestFlight and App Review builds are ahead of the store, so they are not blocked.
- Phased release does not soften the block: everyone is asked as soon as the lookup shows the new version.
- **Before raising the minimum iOS version:** the lookup's `minimumOsVersion` is not checked, so a user whose iOS is
  too old for the newest release would be blocked with no way to update. Add that check to `AppStoreUpdater` first.

**Test:** `test/widgets/force_update_gate_test.dart` (a fake updater for the gate, a mock client for the lookup).

### Adaptive layout (phone, tablet, desktop)

Layouts pick their shape from the window size classes in `lib/theme/breakpoints.dart` (`context.windowClass`,
`context.isCompact`), never from the device type. Compact (under 600) is the only one with a drawer; a wider window
has a rail beside the page, and a large one (1200+) the permanent sidebar. **The default test surface is 800×600, so
a widget test sees the rail and dialogs unless it sets a phone size.** Every new screen uses these, and
`test/app/adaptive_calls_guard_test.dart` fails on the raw calls:

| Instead of | Use | Why |
|---|---|---|
| `showModalBottomSheet` | `showAppSheet` (`widgets/dialogs/app_sheet.dart`) | A sheet on a phone, a centred dialog (at most 720 wide) otherwise. Same arguments. `forceSheet: true` for content that only works as a sheet (`DraggableScrollableSheet`). |
| `showDialog` with an `AlertDialog`, `DeleteDialog` or `ActionConfirmationDialog` | `showAppDialog` (`widgets/dialogs/app_dialog.dart`) | Cupertino route on iOS / macOS. Custom `Dialog` bodies keep `showDialog`. |
| `showDatePicker` / `showTimePicker` / `showDateRangePicker` | `showAppDatePicker` / `showAppTimePicker` / `showAppDateRangePicker` (`widgets/general/app_pickers.dart`) | Typed entry on desktop (day first), a wheel on iOS. |
| `Switch` / `SwitchListTile` | `.adaptive` | Cupertino switch on Apple platforms. |

`dart run tool/migrate_sheets.dart` and `tool/migrate_pickers.dart` (with `--check` to preview) rename calls brought
in from an older branch. The menu all three layouts show is `buildNavDestinations` (`screens/shell/`), sectioned by
the feature catalog. The drawer's header actions (find a page, Nexora AI, notifications, theme) are in the drawer and
sidebar only; the rail reaches them through its menu button.

---

## 5. The Utils / Filter Convention

Backend convention (see `lib/screens/attendance/new_utils_and_filter_doc.txt` for the original
write-up) that every new feature's utils endpoint follows:

- `GET .../utils/` with no query params → empty/near-empty object.
- `?static=true` → the feature's small, fixed reference data (almost always `companies`, plus
  whatever other tiny fixed lists the feature needs).
- `?company_id=X&<flag>=true` → the flag's corresponding data, scoped to that company (e.g.
  `?company_id=1&location=true` → `locations`). Dependent data adds another id
  (`?company_id=1&location_id=1&department=true` → `departments` scoped to that location).
- Large sub-lists are **paginated**: `{ count, next, results }` instead of a bare array. `next` is a
  full URL to the following page — **don't hardcode a per-feature page-param name** (it varies,
  e.g. `locations_page`); parse the query params straight out of `next` and pass them through
  unchanged on the next request. This is exactly what `UtilsPaginatedList.nextPageQueryParams`
  (`lib/models/utils_paginated_list_model.dart`) does — use it as the return type for any repository
  method returning a paginated utils sub-list.
- **Company filter convention:** nearly every feature has one, and it always works the same way —
  fetch `static=true` once, auto-select the first company if none is selected yet, then fetch the
  rest of the utils scoped to that company. This two-step is implemented per-provider (not shared —
  see [§11](#11-known-gotchas--lessons-learned) on why), but the *widget* side is fully shared: use
  `CompanyFilterDropdown` (see [§6](#6-reusable-global-widgets)), which also auto-disables itself when
  there's only one company — required behavior for **every** company selector app-wide.
- **Cascading filters:** when one filter depends on another (department depends on location, if a
  location is selected), the *filter drawer* re-fetches the dependent list scoped by the parent's
  current selection, and clears the dependent selection when the parent changes. If a create/update
  *form* has the same fields but as independent selections (not literally "filter by"), decide per
  feature whether cascading still makes sense there — see the Workshifts case study for a worked
  example of doing it in both places consistently.
- **Batch dependent-filter fetches into one utils call.** When several lists share the same parent
  scope (e.g. both *department* and *employee* are scoped by the selected location), request them
  together — a single `fetchUtils(companyId:, locationId:, department: true, employee: true)` that
  returns every requested list at once — not one call per flag. The endpoint is built for this (any
  combination of flags in one request). This applies to the initial company-scoped load too
  (locations + departments + employees + … in one call). Only fall back to a single-flag call for a
  *single* list's server-side search or "Load More" pagination. `ManualAttendanceProvider` and
  `AttendanceRecordProvider` (both have a `_fetchScopedFilterOptions` used from
  `_loadCompanyScopedData`) are the reference; older providers
  (`WorkshiftsProvider._loadCompanyScopedData`) still `Future.wait` separate calls — migrate if you
  touch them. Note the initial company-scoped load has no filter selected yet, so even a normally
  location-scoped list (department) can be batched with the rest in that first call.
- **ERP utils follow the same contract, but not on the deployed ERP yet.** The refactor (shared
  `MetadataBuilder`: `static`, one flag per key, `<key>_search`, `<key>_page`) is on ERP-API branch
  `sakib2186_utils_refactor` and covers accounting, asset, inventory, procurement, project,
  requisition and system manager; it was not in `production` as of 2026-12-10. The deployed ERP
  answers the same keys with bare arrays and ignores the flags and the search. An ERP feature must
  read both until the merge — see `requisitionUtilsPage` and `RequisitionRepository.fetchUtilsPage`.

---

## 6. Reusable Global Widgets

All under `lib/widgets/`. **Check this list before writing a new filter/dropdown/card/dialog widget
— there's a good chance it already exists.**

### Filters — `lib/widgets/filters/`

| Widget | Use for |
|---|---|
| `SearchableDropdown` | Base single-select dropdown w/ optional search box and pagination (`hasMore`/`isLoadingMore`/`onLoadMore` → appends a "Load More" row). The search box only appears when a `searchController` is passed, and by default it filters nothing — pass `filterLocally: true` for a fully-loaded list (case-insensitive "contains" on the row text; hides the default "All …" row while typing; clears the query when the menu closes), or wire it to a server param yourself. Read the gotcha in [§11](#11-known-gotchas--lessons-learned) before using its search box for anything server-side. Its "Clear" is a ✕ inside the field, before the arrow (`ClearableFieldSuffix`), so a compact one is 48 tall too. |
| `EntityFilterDropdown<T>` | Generic single-select filter field bound to a `List<T>` — wraps `SearchableDropdown` and does the "match picked display string back to the model, extract its id" work via `displayText`/`idOf`/`onChanged(Object? id)`. Use for location/department/project/employee/etc. filters. **Remembers the last item picked through it, per `searchController`**, so a server-searched pick keeps displaying after the host clears the search (which reloads `items` without it) and after a filter drawer / bottom sheet is closed and reopened — see the gotcha in [§11](#11-known-gotchas--lessons-learned) for what that requires of the controller. `filterLocally` (default `false`) is passed through to `SearchableDropdown`. |
| `CompanyFilterDropdown<T>` | Specialized `EntityFilterDropdown<T>` for company selectors specifically — **use this, not a raw `EntityFilterDropdown`, for every company dropdown** (filter drawer *and* forms). Auto-disables when `items.length <= 1`; defaults `label`/`icon`/`defaultValue` to `'Company'`/`Icons.apartment_rounded`/`'Select Company'`. Optional `enabled` (default `true`, ANDed with the auto-disable check) lets a caller force it read-only, e.g. a view-mode form — see the Overtime case study. Also forwards `searchController`/`searchHint`/`filterLocally`. |
| `FeatureFilterDrawer` | The `Scaffold.endDrawer` chrome every filter drawer needs — header/close button, skeleton while utils load, error card on failure, optional "Reset Filters" button. Pass your dropdowns as `children`. |
| `FeatureFilterBottomSheet` + `showFeatureFilterBottomSheet()` | Modal-bottom-sheet counterpart to `FeatureFilterDrawer`, for a paginated list hosted inside a screen's **tab** rather than as its own routed screen — capped to at most half the screen height. See [§7 → List tab](#list-tab-a-paginated-list-hosted-inside-a-screens-tab). |
| `MultiSelectField` + `MultiSelectPickerSheet<T>` + `showMultiSelectPickerSheet()` | For a field whose payload is genuinely an array of **multiple** selected ids (rare — most "array in the API" fields still only ever hold one id in practice, see the Workshifts case study). The picker sheet is a bottom sheet with search/checkboxes/"Load More" that — unlike `SearchableDropdown` — updates *live* while open, if the caller wraps its `builder` in a `Consumer<YourProvider>`. |
| `MultiSelectSearchableDropdown<T>` + `MultiSelectOptionTile` | Multi-select that stays a form-field-styled dropdown (anchored `OverlayPortal` panel) instead of routing to a sheet — use when the multi-select should sit inline in a form like the single-select dropdowns do. **Controlled**: caller owns `selectedItems` (full objects, so chips survive a search) and gets the next full list via `onChanged`. The closed field shows the selection as removable chips in a height-capped, scrollable area (`chipsAreaMaxHeight`). Selected items are **removed** from the panel's option list (they're already chips), so option rows have no checkbox — tapping adds. `SELECT ALL` / `DESELECT ALL` are contextual (only the one that applies, both when the loaded page is partially selected) and act on loaded options only; the panel shows an empty state when every loaded option is selected, keeping "Load More Options" visible while `hasMore`. Row design is the caller's via `optionBuilder`; `MultiSelectOptionTile` (checkbox optional, tint, tap-to-toggle) is also usable standalone. Panel appends pages live while open (unlike `SearchableDropdown`). Reference: the employee picker in `ManualAttendanceBulkUpdateModal`. |

### Charts — `lib/widgets/charts/app_charts.dart`

Do not configure `fl_chart` directly in a feature. Import `app_charts.dart`, convert the API data to
`ChartDataPoint(name:, value:, color:)`, and use one of the app wrappers. `color` is optional on a
point; every chart deliberately requires `fallbackColor`, so an uncoloured point always has a
predictable result. For `AppTrendChart`, point colours are ignored and `fallbackColor` styles the
whole series.

| Widget | Use for |
|---|---|
| `AppBarChart` | Ordinary or ranked bars. Combine `dataOrder: ChartDataOrder.highestFirst` / `lowestFirst` with `itemLimit: 5` (or any limit) for top/bottom-N views. `swapAxes: true` produces horizontal bars. |
| `AppStackedBarChart` | One axis-free stacked composition bar. Its segments use the same `ChartDataPoint` list and can optionally render the shared legend. Values at or below zero are omitted. |
| `AppDonutChart` | Donut/status split. It includes an optional shared legend; touching a sector expands it and shows that point plus tooltip metadata in the centre. Values at or below zero are omitted. |
| `AppTrendChart` | A single-series line/trend. `swapAxes: true` switches category/value axes; `showDots`, `showArea`, and `isCurved` control the series presentation. Its value interval is calculated automatically from the resolved min/max range (roughly ten intervals, with a minimum of 2); pass `valueInterval` only to override it. |
| `AppMultiTrendChart` + `ChartSeries` | Several named lines sharing one category axis (e.g. "Disbursed" vs "Recovered" over pay periods) — each `ChartSeries` supplies its own name/color/values, bounds are derived across every series together so they share one y-axis, and a legend is always shown. Use instead of `AppTrendChart` the moment a panel needs more than one comparable line. |
| `AppStackedColumnChart` + `ChartSeries` | Columns split into named parts (e.g. regular hours and overtime per day). The value axis stays put while the columns scroll sideways, starting at the newest, once they would be narrower than `minSlotWidth`. |
| `AppRingGauge` (`app_ring_gauge.dart`) | One fraction as an animated ring with anything in the middle: a rate, a balance of its allocation, net pay of gross. A null `fraction` draws the empty track. |

Axis charts accept `minValue`, `maxValue`, `valueInterval`, category/value label styles, and a
`valueFormatter`. `AppBarChart`, `AppTrendChart`, and `AppMultiTrendChart` expose independent
`xAxisLabelRotation` and `yAxisLabelRotation` controls using `ChartXAxisLabelRotation`; use
`.automatic` to rotate labels 90 degrees only when they exceed their available space, or
`.horizontal`/`.vertical` to force the behaviour. Rotation follows the visual axes when
`swapAxes: true`. X defaults to `.automatic` and Y to `.horizontal`. `categoryInterval` on the
trend charts can thin a dense date series further.

Tooltip metadata is a map keyed by the exact point name, with a second map for the rows to display:

```dart
AppBarChart(
  fallbackColor: AppTheme.dangerColor,
  dataOrder: ChartDataOrder.highestFirst,
  itemLimit: 8,
  swapAxes: true,
  data: departments
      .map((d) => ChartDataPoint(name: d.name, value: d.absent))
      .toList(),
  tooltipData: {
    for (final d in departments)
      d.name: {'Scheduled': d.scheduled, 'Attendance': '${d.attendanceRate}%'},
  },
)
```

The Attendance Analytics modal is the complete reference for all four wrappers. The employee
period report is a smaller `AppBarChart` example.

### Cards — `lib/widgets/cards/`

| Widget | Use for |
|---|---|
| `InfoCard` + `InfoRow` | Read-only "detail" display sections (icon+title header, divider, list of label/value rows). `InfoRow` auto-distributes label/value column width based on relative text length (clamped 30/70) when both are plain text; pass `valueWidget` instead of `value` for a custom widget (badge, chip, etc.) in the value slot. `InfoCard.margin` is optional — omit it if you're spacing cards via an outer `Row`/`Column`, set it if cards stack in a plain vertical list. |
| `OutlinedInfoCard` / `OutlinedErrorCard` | Bordered info/error banners — used inside `FeatureFilterDrawer` for the utils-error state, and standalone elsewhere. |
| `StandardListCard` (`standard_list_card.dart`) | The **list card layout**, so a new list card is data, not layout. Status = `SolidColorChip` (labelLarge) **top right**; top left is a `GenericChip` `tag` for the one other thing worth a chip, or, with none, the primary `title` (with a tag the title comes under it); `subtitle` = what immediately relates to the title, plain labelLarge; `details` (`CardDetail`s → `TitleValueText` in a `Wrap`) on a translucent blue-grey panel; `footer` = plain "Created …" line **only if the item carries it and the web table has that column**; `footerChips` for flags; `menu` is the popup menu. `ErpCard` (asset module) and `RequisitionCard` / `TopSheetCard` are thin wrappers. Details are rich text: tests find them with `find.text('Qty: 2', findRichText: true)`. |

### General — `lib/widgets/general/`

| Widget | Use for |
|---|---|
| `CustomSliverAppBar` | The app bar for every list/details screen — `title`, `subtitle`, `appBarBottomWidget` (search field, or a `TabBar` for details screens), `actions` (on a details screen build them with `buildDetailsAppBarActions`). |
| `ModalHeaderSliverAppBar` | The header inside every `showAppSheet` form/modal — icon, title (or `titleWidget`), close button. |
| `buildDetailsAppBarActions` + `DetailsBarAction` (`details_app_bar_actions.dart`) | The `actions` of every details screen's `CustomSliverAppBar`: Signatories icon first, then the screen's other actions, collapsing by count (>3 → overflow menu, 3 → compact icons, <3 → normal). See [App bar actions](#app-bar-actions-on-a-details-screen). || `SignatoryDetailsSection` + `showSignatoryModal` (`lib/widgets/sections/`) | The signatory chain of any record, opened as a modal from an app-bar icon — layers, decisions, overall-status chip, and a history page inside the same modal. See [Signatory approval modal](#signatory-approval-modal). |
| `TimelineEntry` | Timeline row with an optional expandable body and connector. Pass `nodeChild` for a number, icon, or short text inside the circular node; it is padded and scaled down to stay inside the node. |
| `LeavePolicyApprovalWorkflow` (`lib/widgets/sections/`) | Shared responsive approval-hierarchy editor/viewer used by Leave Policy forms and details. It renders optional line-manager/department-lead stages, signatory-skip rules, the mandatory final-sanction stage, and a live flow preview. Omit callbacks for read-only details mode. |
| `PayrollBreakdownView` (`lib/widgets/sections/`) + `PayrollBreakdownModel` (`lib/models/payroll_breakdown_models.dart`) | The approved payroll snapshot (`payroll_breakdown` in a payroll-record-backed response): an Earnings & Additions / Deductions & Recoveries ledger (side by side from 640px wide, stacked below), payment-status chip, settlement strip ending in net payable, plus "Outstanding Brought Forward" (only when non-empty) and "Outstanding Deductions (Carried Forward)" cards. Mirrors the web `PayrollBreakdownView`; the model's getters take each figure from its section first and fall back to `totals`. Pass `breakdown: null` for the "no snapshot" card and `requestedAmount` to add a "Requested Early Payout" figure; `projected: true` swaps the payment status for an "Estimate" chip (the advance forms' projected payslip). Earned-basis payrolls (`totals.salary_basis == 'EARNED'`) start from "Earned Salary" and list the unpaid days in brackets, as the web does. |
| `InfiniteScroll` / `PagedListFooter` | (`infinite_scroll.dart`) How every main list scrolls; they replace the removed `PaginationNavigationWidget` page bar. Wrap the list's `CustomScrollView` in `InfiniteScroll(list: provider.list, child: …)` where the provider is watched, and end its slivers with `PagedListFooter(list: provider.list)`: a spinner while the next page is read, a Retry when that failed, "All N loaded" at the end. `InfiniteScroll` reads the next page when the user is within two screens of the end **and again whenever the list changes**, so a page too short to fill the screen brings the next by itself; it draws a thin progress line while `list.isSaving`. The footer clears a FAB with 88px of bottom padding (`bottomPadding:`); `loadedCount:` is for lists whose items are not one row each. See [Main-list pagination](#main-list-pagination). |
| `ExpandableFab` + `ActionButton` | Multi-action FAB (edit/delete/history/etc.) — pass 2+ `ActionButton`s as `children`. For exactly one available action, use a plain `FloatingActionButton` instead (see any `_buildFab` in the codebase for the "1 action → plain FAB, 2+ → ExpandableFab" branch). **Don't pass `distance`**: it follows the number of buttons (`ExpandableFab.distanceFor`: 1 → 50, 2 → 55, 3 → 70, 4 → 95, 5+ → 120), and a given value overrides it. The steps are sized for the 44px `ActionButton` (padding 10): changing its size means revisiting them. Six or more buttons would overlap at 120; no menu shows more than four today. |
| `selection_mode_widgets.dart` (`SelectionModeBar`, `SelectableListItem`, `BulkActionBar`) | The UI half of the [selection-mode bulk-action pattern](#list-screen-with-selection-mode-bulk-actions) — pairs with the `SelectionModeMixin` provider mixin ([§9](#9-provider-patterns)). `SelectableListItem` wraps a list card to add its checkbox/long-press/tap-to-toggle from the *outside*, so the card itself never needs to know selection mode exists. |
| `NoPermissionDialog` | See [§3](#3-permissions). |
| `GenericSkeletonLoader` / `SkeletonLoaderCard` | List/card loading placeholders. |
| `chips.dart` (`GenericChip`, `SolidColorChip`, `OutlinedChip`, `DualLabelChip`) | Status/label pills throughout cards and headers. |
| `text_item_display_widgets.dart` (`TitleValueText`, `LabelValueText`, `IconLeadingRow`, `TabHeader`) | Inline label/value text and `TabBar` tab labels (`TabHeader(title:, icon:)`). |
| `show_toast_message.dart` (`CustomToast`) | Every success/error/warning toast — `CustomToast.showToast(message, type: ToastType.success/error/warning/info)`. |

### Forms & Dialogs

| Widget | Use for |
|---|---|
| `CustomTextFormField` (`lib/widgets/forms/`) | Every text field — search boxes, form inputs, date/time picker triggers (`isReadOnly: true` + `onTap:`). A field that can be emptied passes `ClearableFieldSuffix` as its `suffixIcon`. Keep text buttons off the label row: their 48 dp target pushes the label away from the field. |
| `DeleteDialog` / `ActionConfirmationDialog` (`lib/widgets/dialogs/confirmation_dialogs.dart`) | Delete confirmation and generic confirm-with-optional-form dialogs. |
| `CupertinoSlidingSegmentedControl<T>` (`package:cupertino_ui/cupertino_ui.dart`) | **Always preferred over Material's `SegmentedButton`** for choosing one of a few options (view mode, number format, alignment, theme). `SegmentedButton` is not used anywhere in the app — don't introduce it. Wrap it in `SizedBox(width: double.infinity)`, give each segment a `Padding(vertical: 8, horizontal: 8)` + `Text` (`bodySmall`, `w600`, white in dark mode — the control's own text colour vanishes into the thumb), and guard `onValueChanged` against `null` and against read-only mode. Examples: `settings_screen.dart`, `template_block_form.dart` (alignment, with icons), `bank_advice_template_editor_screen.dart` (number format). |

#### Autofill and saved passwords (auth screens)

Added 2026-12-06. Credentials only autofill and save when **three** things are in place; a `AutofillGroup` alone does
nothing, which is why the first attempt (group + `finishAutofillContext`, no hints) showed no prompt.

- **Hints on every field** — `CustomTextFormField(autofillHints: const [AutofillHints.x])`. Login / sign-up / reset
  identifier = `username` (**not** `email`: an Employee ID is accepted too); Login password = `password`; Sign-up and
  Change Password new + confirm = `newPassword`; Change Password current = `password`; Verify Email code = `oneTimeCode`.
- **One `AutofillGroup` around the `Form`** on Login, Sign-up and Change Password, with
  `onDisposeAction: AutofillContextAction.cancel`. The default (`commit`) saves whenever the screen is disposed —
  including after a refused password, or on the forced-change path, where the credential is the default password.
- **An explicit `TextInput.finishAutofillContext()` on success only** (`import 'package:flutter/services.dart'`; it is
  not re-exported by `material_ui`), called **before** navigating away or clearing the controllers
  (`ChangePasswordScreen._resetForm`).

Emulator checks: Android needs an autofill service enabled (Settings → System → Languages & input → Autofill
service; Google's needs a signed-in account) or nothing ever prompts; use a cold run, not a hot restart. iOS saves
through the keychain prompt, but cross-app suggestions need an Associated Domains `webcredentials` entitlement (not
set up). The forced-change screen has no username field, so a saved entry from it can lack the ID.

Test: `test/widgets/auth_autofill_test.dart` — reads `tester.testTextInput.log` for `TextInput.finishAutofillContext`
(`true` = save, `false` = cancel) and the `TextField.autofillHints`. Assert `contains(true)` / `isNot(contains(true))`,
never "no call": the group's cancel-on-dispose always sends a `false`.

### Audit History — `lib/modals/`

| Widget | Use for |
|---|---|
| `AuditHistoryModal` | The feature-wide "model history" browser (year → month → date → entries drill-down) driven purely by a `baseEndpoint` — it manages its own fetching. Requires `PermissionAction.auditViewModel`. |
| `AuditHistoryByIdModal` | Single-record audit trail — the *caller* owns fetching (pass `fetchAuditHistory`, `data`, `status`, `error` from the provider) since it needs a specific record id. Requires `PermissionAction.auditView`. |

---

## 7. Screen Patterns

### List screen

Shape (see `workshifts_screen.dart` / `attendance_settings_screen.dart` / `requisition_list_view.dart`):

- `StatefulWidget` with a search `TextEditingController` (+ debounce `Timer`, ~800ms) and one
  `TextEditingController` per filter that has a search box. Declare these as `State` fields (disposed in
  `dispose()`), **one per dropdown, never created inside the drawer / sheet builder and never shared between
  two dropdowns** — `EntityFilterDropdown` keys its remembered selection on that controller.
- `initState`'s post-frame callback: `provider.resetDataAndState()` → `checkActionPermissions(forceRefresh: true)`
  → bail if `!hasViewPermission` → `fetchUtils()`.
- `build()`: `AppShell(currentRoute:, endDrawer: _buildFilters(), floatingActionButton: _buildFab(), child: RefreshIndicator(child: InfiniteScroll(list: provider.list, child: CustomScrollView(slivers: [CustomSliverAppBar(...), ...status-driven sliver..., PagedListFooter(list: provider.list)]))))`. The rows' `SliverPadding` is `top: 4` only: the footer carries the room for the FAB. There is no `bottomNavBar` and no page-jump controller.
- The status-driven sliver is an `if/else if` chain over provider status fields, roughly in this
  order: `!hasViewPermission` → `NoPermissionDialog`; `utilsStatus == loading` → skeleton;
  `utilsStatus == error` → error text; (feature-specific: `selectedCompany == null` → prompt);
  `listStatus == error` → error text; `listStatus == empty` → empty state (+ create button if
  `hasCreatePermission`); `listStatus == initial` → blank; else → the list itself.
- FAB: gate each action on its own permission; 1 available action → plain `FloatingActionButton`,
  2+ → `ExpandableFab`.
- List cards: wrap in `InkWell` with `onTap` pushing the details route if the feature has one (see
  [§4](#4-routing--navigation)); `PopupMenuButton` for Edit/Delete/View History, each item gated on
  its permission. A feature with **no details endpoint** has no details page: `onTap` opens a
  read-only bottom sheet of what the list row carries and every action stays in the card's menu (the
  menu is absent when none is permitted) — see [Salary Grades](#salary-grades-libscreenssalary).

### Reports catalogue and report screens

Use the shared `ReportCatalogueScreen` in
`lib/screens/reports/report_catalogue_screen.dart` for every feature's reports landing page. It is a
page-scoped `ReportCatalogueProvider` over the root-registered `ReportCatalogueRepository`; this is
intentional because the endpoint, backend and permission feature are configuration supplied by each
catalogue instance. A feature wrapper only supplies `title`, `currentRoute`, `permissionFeature`,
`catalogueEndpoint`, `backend`, and `onReportSelected`. The shared
screen owns permission-first loading, pull-to-refresh, skeleton/error/retry/empty/access-denied
states, the report-count subtitle, grouped responsive cards, and Material-icon fallbacks for API icon
names such as `solar:clipboard-list-broken`.

The catalogue response is parsed by `lib/models/reports/report_catalogue_models.dart` as
`ReportCatalogueResponse(groups, reportCount)` → `ReportCatalogueGroup(key, label, description,
icon, reports)` → `ReportCatalogueItem(slug, group, title, subtitle, description, icon, orientation,
filters)`. Each `ReportFilterDefinition` retains `key`, `label`, `type`, optional `source`, and
optional `placeholder`; parsing is defensive, and a missing `report_count` is derived from the
groups. Do not discard this metadata: the selected item is the contract passed through
`onReportSelected` to the feature's report page. Supply the callback in every finished feature so
cards navigate to its report route; the nullable callback exists only to keep the catalogue reusable
during incremental feature development.

Only `view` and `export` permissions are checked for reports. The catalogue itself is gated by
`view`; the provider retains `hasExportPermission` for the selected report flow. Catalogue list URLs
follow `.../reports/catalogue/list/`. The corresponding report page uses
`.../reports/catalogue/utils/?company_id=...` for select options, where each source named by a
filter maps to `[{id, name}]` (employee options may also have `code`), then
`.../reports/<slug>/preview/` with mandatory `company_id` plus pagination/search/filter query params.
Keep a text `search` filter under the report app bar; put all other filters in an end drawer or
bottom sheet, with its filter button inside the search field when search exists and in app-bar
actions otherwise. The drawer must always begin with `CompanyFilterDropdown`, populated from the
utils response's `companies: [{id, name}]` list and selected with the page's current company id;
every dropdown in the drawer (company and each catalogue `select` filter) is searchable: the report
screen's `State` owns one `TextEditingController` per dropdown and passes `searchController` plus
`filterLocally: true`, because the utils endpoint returns each source's full option list in one response
(no server-side search), so filtering happens client-side against the option's display text (employee
options match on code or name); a catalogue filter of type `boolean` renders as a label-left /
`Switch`-right row (`_BooleanFilterTile`; only the switch is tappable, not the whole row) whose initial
position is the filter's `default` (`ReportFilterDefinition.defaultValue`). The provider keeps a boolean
in `selectedFilters` **only while it differs from the default** — `setBooleanFilter` drops the entry when
the user flips back — so the preview/PDF/Excel calls send `<key>=true|false` only for a non-default
choice, and Reset returns every toggle to its default; a filter of type `multiselect` (the procurement reports'
vendors / projects / categories) renders as a `MultiSelectSearchableDropdown` over the utils' list for its `source`
(`ReportProvider.selectedOptions` / `setMultiFilter`; searched on the device, the picks are chips and the panel lists
only what is not yet picked) and is kept in `selectedFilters` as the **comma-separated ids** the API reads; a filter with `required: true` (in practice a `select`) gets
the `*` marker, and while any required filter has no value (`ReportProvider.missingRequiredFilters`) the
provider does **not** call preview/PDF/Excel — the API would reject it, and a "Try again" error card would
misrepresent a prerequisite as a failure. The body instead shows a neutral "Choose A, B, and C to run this
report." message with an "Open filters" button, the export menu is disabled, and a response that lands after
a required filter was cleared is discarded;
therefore it and its filter button remain available even when the catalogue declares no other
filters. Treat company as this implicit page-level filter and suppress any duplicate catalogue
definition keyed as `company`/`company_id` or sourced from `companies`. Changing company clears
search and all report-specific filters, reads the rows again from the start, and reloads both
company-scoped utils and preview data. Resetting filters does not change the selected company. PDF
view and Excel download belong in the report app-bar overflow menu, use
`.../reports/<slug>/pdf/` and `.../reports/<slug>/excel/`, pass the same filters, and are gated by
`export`. Surface backend errors (including PDF row-limit 404 responses) verbatim where practical.

A catalogue may also declare these, all handled by `ReportScreen` / `ReportProvider`:

- `remote: true` + `lookupPath`: a `select` searched on the server a page at a time
  (`{results: [{id, label}], next: bool}`). The wrapper passes `lookupEndpoint(path)`.
- `dependsOn` (+ `dependsOnParam`): disabled until the parent filter has a value, cleared when it
  changes. The value goes to the lookup, or for a utils `source` list refetches the utils with it.
- A `default` on a `date` filter: shown and sent until the user picks another.
- A backend with its own company ids (ERP): pass `companyReference` (the HRM company id) with
  `companyId: null`; the id is found in the utils `companies` by `reference_id`.
- `grouped_bar` / `stacked_bar` charts take `series: [[column, label], ...]`.
- Percentages arrive as 0–100 (`0.8` is 0.8%); never rescale them.
- A module with no `export` action passes `exportAction: PermissionAction.view` to `ReportScreen`
  (Emergency Payout Reports).

Leave Reports is the reference integration: `LeaveReportsScreen` configures the HRM backend,
`PermissionFeature.leaveReports`, `AppRoutes.leaveReports`, and
`ApiEndpoints.leaveReportsCatalogue`. Its endpoint family is declared in `api_endpoints.dart` as
`leaveReportsCatalogue`, `leaveReportsUtils`, `leaveReportPreview(slug)`, `leaveReportPdf(slug)`, and
`leaveReportExcel(slug)`. The sidebar entry already lives under `leave-management` as
`leave-reports`; routing must include both the `resolveRoute()` mapping and routes-map builder.

The shared detail renderer is `ReportScreen` (`lib/screens/reports/report_screen.dart`), hosted in an
`AppShell` with a pinned `CustomSliverAppBar`. Its page-scoped `ReportProvider` owns permission,
utils, active filters/search, preview pagination, and export state; configure it with the selected
`ReportCatalogueItem`, current company id, backend, permission key, and the four detail endpoints.
It renders preview sections in server order through `ReportSections`: `cards` uses the existing KPI
tiles, `info` uses an outlined section plus reusable label/value fields, `breakdown` uses the shared
donut/bar/trend charts plus a table, `table` uses `ReportDataTable`, and `note` uses
`OutlinedInfoCard`. Unknown section kinds display an explicit unsupported-section card instead of
crashing or silently disappearing.

`ReportDataTable` (`lib/widgets/reports/report_data_table.dart`) is the reusable dynamic table for
both breakdowns and record tables. It honors API column order, `fmt`, `align`, `serial`,
`share_column`, and `totals`; supports `__group__` rows with `__meta__` and `__subtotal__` rows;
computes serial offsets, shares, and requested sums; formats null/text/date/datetime/int/number/
currency/percentage/boolean values; and provides horizontal scrolling for wide reports. Preview
rows load as the table scrolls (the report provider holds a `rows` `PagedList`; the header shows the server's full total); on-screen repeat headers are unnecessary in
one continuous table, while the API's `repeat_header` remains available for document exporters.

`LeaveReportScreen` is the feature wrapper and obtains the current `company_id` from
`CommonPropertiesProvider`. `LeaveReportsScreen` passes the selected catalogue item through
`AppRoutes.leaveReport`; the detail wrapper derives preview/PDF/Excel URLs from its slug. Search and
all selected filters are preserved across pages and sent identically to preview and export calls.
Changing or resetting a filter returns to page 1, pull-to-refresh rechecks permission and reloads
utils/preview, and PDF/Excel actions expose busy state and user-visible backend errors.

#### Search bar & filters (top-level list screens)

The filter icon lives in the search bar's `suffixIcon`, not the app bar's `actions` — see
`salary_advance_management.dart` for the reference shape, now applied across the plain (non-tabbed)
list screens (`requisition_list_view.dart`, `asset_screen.dart`, `workshifts_screen.dart`, etc.):

```dart
appBarBottomWidget: PreferredSize(
  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
  child: Padding(
    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8, top: 6),
    child: CustomTextFormField(
      controller: _searchController,
      hint: 'Search X...',
      prefixIcon: const Icon(Icons.search_rounded),
      suffix: _searchController.text.isNotEmpty
          ? IconButton(onPressed: _clearSearch, icon: const Icon(Icons.close_rounded))
          : null,
      suffixIcon: IconButton(
        tooltip: 'X Filters',
        onPressed: () => Scaffold.of(context).openEndDrawer(),
        icon: Badge(
          isLabelVisible: provider.activeFilterCount > 0,
          label: Text('${provider.activeFilterCount}'),
          child: const Icon(Icons.filter_alt_rounded),
        ),
      ),
      onChanged: (v) => _onSearchChanged(v ?? ''),
      maxLines: 1,
    ),
  ),
),
```

`suffix` (the conditional clear button) renders before `suffixIcon` (the permanent filter button) —
both can be present at once, see `custom_text_form_field.dart`. `actions` on the `CustomSliverAppBar`
is then reserved for whatever else the screen needs (analytics, overview, a `PopupMenuButton`, …), or
dropped entirely if the filter icon was the only thing in it.

**Every filter button carries a count badge** (the `Badge` above — also on the app-bar, bottom-sheet
and inline expand/collapse variants). The provider exposes `int get activeFilterCount`, one per
filter that is set, and the screen shows it; hidden at 0. Rules:
- **Count only what the drawer can reset.** Search is not counted (the search field shows it), and
  neither is the company picker (a required scope that always has a value) — nor any other filter
  that always holds a default (a default status, the latest budget version). A filter whose default
  is a real value counts only when it differs (`employees_provider.dart`: status ≠
  `employeeDefaultStatusFilter`; `my_leave_balance_provider.dart`: year ≠ this year).
- A screen whose drawer holds nothing but the company picker (`voucher_type_management.dart`,
  `asset_category_screen.dart`, `project_types_screen.dart`, `payroll_settings_screen.dart`, …) has
  **no badge** — keep the plain icon.
- Write it next to `hasActiveFilters` as a sum of `(_x != null ? 1 : 0)` terms; keep the two
  consistent (`hasActiveFilters` is the count above zero, or a search). A subclass provider adds to
  `super.activeFilterCount` (`@override`). A list widget shared by several features reads it off its
  base provider (`_provider.activeFilterCount`). Filters kept in widget state (the pay-period picker
  modals' location) use a local test instead — `isLabelVisible: _location != null`, label `'1'`.
- Don't signal "filtered" some other way (tinting the icon, a bare dot with no count): use the badge.

This applies to a **single standalone paginated list with no tabs**. Other shapes keep filters
elsewhere, on purpose:
- **A screen whose tabs are each their own independent list** (Overtime Management, Holiday
  Management): each tab's filters open as a modal bottom sheet, not an end drawer — see
  [List tab](#list-tab-a-paginated-list-hosted-inside-a-screens-tab).
- **A screen with tabs that share one common filter** (Accounting Configuration): the shared filter
  stays as an app-bar `actions` icon, since it isn't scoped to any single tab's search bar. Existing
  tab-specific filters there already collapse under the search field rather than using a bottom
  sheet — that whole feature is due a larger refactor once its backend settles, so don't change its
  filter chrome incidentally while touching something else in it.
- **A screen with no search field at all** (`attendance_settings_screen.dart`,
  `my_regularization_request_screen.dart`, `voucher_type_management.dart`): there's nowhere to put a
  `suffixIcon`, so the filter icon stays in the app bar's `actions`.

#### Main-list pagination

Every main list **scrolls**: there is no page bar, page-size selector or jump field. The page-number bar
(`PaginationNavigationWidget`, `PaginationUtils.pageSizeOptions`, the provider's `currentPage` / `totalPages` /
`pageSize` / `changePageSize` / `jumpToPage` / `goTo…Page`) was removed in the `farhan` merge (2026-12-20), and
the asset and requisition lists were ported the same day. A list is a `PagedList<T>`
(`lib/providers/common/paged_list.dart`) held by its provider and shown with `InfiniteScroll` +
`PagedListFooter` (`lib/widgets/general/infinite_scroll.dart`, see [General widgets](#general--libwidgetsgeneral)).

```dart
// Provider
late final list = PagedList<Row>(
  fetch: _fetchPage,
  idOf: (row) => row.id,                 // drops a row that came twice because the pages shifted
  notify: notifyListeners,
  failure: 'Failed to load rows',        // said when the server refuses without a reason
);
List<Row> get rows => list.items;
DataUiStatus get listStatus => list.status;   // thin getters: the screen's status chain is unchanged
Future<void> fetchRows({bool silent = false}) => list.refresh(silent: silent);

Future<PageResult<Row>> _fetchPage(int page, int pageSize, CancelToken cancel) async {
  final r = await repository.fetchRows(
    search: _searchQuery, page: page, pageSize: pageSize, cancelToken: cancel);
  return (items: r.results, count: r.count, totalPages: r.totalPages);
}
```

- **What `PagedList` owns:** `items`, `status` (the first page's; later pages leave it `loaded`), `error`,
  `count` (the server's total), `hasMore`, `isLoadingMore`, `moreError`, `isSaving`. The page size is
  `PagedList.defaultPageSize` (30). The provider has no page fields of its own; a screen that needs the total
  reads `list.count`. Where an endpoint gives no total (requisitions) the provider passes the loaded length.
- **`refresh()` vs `refresh(silent: true)`.** A first load, a search and a filter change call `list.refresh()`: it
  clears the rows and shows the skeleton. After an edit, a delete, or a change made on a details page, call
  `refresh(silent: true)`: it keeps the rows and the scroll position and swaps in the new ones when they arrive
  (it asks for page 1 sized to the rows already loaded, up to 2000; if the server caps an answer lower it carries on
  after the last full page that came). So a delete no longer steps back a page, and `refreshList()` on a list
  provider is silent. `loadMore()` is called by `InfiniteScroll`; `retryMore()` by the footer's Retry.
- **Stale answers and cancelling.** A new `refresh()` cancels the request still in flight (the `CancelToken` is
  passed to `fetch`), and an answer that arrives after a `reset()` is dropped, so no `_listToken` of your own.
  Call `list.reset()` from `resetDataAndState()` and `dispose()`.
- **Repositories take the token.** Every list method accepts an optional `CancelToken? cancelToken` and passes it
  to `ApiService.get(..., cancelToken:)`. A fake `ApiService` in a test must accept `cancelToken` on
  get/post/put/patch/delete.
- **Saving.** Set `list.isSaving = true` for the length of an add / change / delete (then `false`) and the list
  stays on screen under `InfiniteScroll`'s progress line instead of blanking.
- **Screen.** Keep the `RefreshIndicator` outside, put `InfiniteScroll(list: provider.list, child: CustomScrollView(…))`
  inside it, end the slivers with `PagedListFooter(list: provider.list)`, and drop `bottomNavBar`, the page
  `jumpController` and the pagination imports. A tab hosting a list has its own `InfiniteScroll` (the footer belongs
  to the tab that shows the list). After returning from a details page call `fetch…(silent: true)`.
- **Several lists in one provider** (a details page's tabs, the step-by-step list, the analytics integrity sections)
  are one `PagedList` each; `PagedList<Object?>` is what `InfiniteScroll` and the footer take, so a getter can hand out
  "the list of the step on screen".
- **The server caps the size, and the two backends differ.** HRM allows 2000 (`96dd0f7e`); ERP still caps at 100
  (500 on one requisition paginator). With the default of 30 this only shows in a silent refresh of a long list,
  which `PagedList` handles by continuing from the last full page that came.
- Main-list repositories accept `page` and `pageSize`, and always send `page_size` with the request. Keep
  paginated utils/dropdown "Load More" handling separate (`PagedOptionList`) — it follows the `next` URL/query-param
  convention in [§5](#5-the-utils--filter-convention).
- Paginated response models parse `count`, `total_pages`, `current_page`, `page_size`, `next`, `previous`, and
  `results`.
- **Testing.** There is no "next page" button to tap. A page too short to fill the screen loads the next one by
  itself, so a widget test asserts the page-2 request (`api.callsTo(endpoint).map((c) => c.query['page'])`); a
  provider test calls `provider.list.loadMore()` and checks it stops at the last page. A page golden shows the
  footer ("All N loaded") where the bar was.

### List screen with selection mode (bulk actions)

A "select several rows, then act on all of them at once" mode — long-press (or an app-bar menu
entry) enters it; a checkbox per row toggles selection; a "Select All"/"Deselect All" control plus
a running count and a Cancel button sit under the search field; the FAB slot is replaced by one or
more bulk-action buttons. This will recur across features (bulk disburse, bulk approve, bulk
export, …), so it's built as reusable pieces rather than a one-off — the first feature to use it is
[Salary Advance Management](#salary-advance-management-libscreenssalaryadvance); read its case
study for the concrete wiring alongside this general shape.

- **State**: `SelectionModeMixin<T>` (`lib/providers/selection_mode_mixin.dart`), mixed into the
  feature's existing list provider (`class XProvider extends SafeChangeNotifier with
  SelectionModeMixin<int> { ... }` — `T` is the selected items' id type). It owns `isSelectionMode`,
  `selectedIds`/`selectedCount`/`isSelected(id)`, and `enterSelectionMode([initialId])` /
  `exitSelectionMode()` / `toggleSelection(id)` / `selectAll(ids)` / `deselectAll()` /
  `resetSelectionMode()` (call the last one from the provider's own `resetDataAndState()`).
  The mixin only owns the selection *set* — it has no notion of which ids are actually eligible for
  the bulk action (e.g. "only `APPROVED` rows"); the feature provider adds its own
  `selectableIds` getter and wraps entry points (`startSelectionMode(item)`,
  `toggleItemSelection(item)`) with that eligibility check so an ineligible row can never end up
  selected.
- **UI**: `SelectionModeBar` + `SelectableListItem` + `BulkActionBar`
  (`lib/widgets/general/selection_mode_widgets.dart`). `SelectionModeBar` is the extra row added
  under the search field, inside the same `appbarBottomWidget`'s `PreferredSize`. Take that height from
  `listHeaderHeight(selecting:)` and give the search field 4 below it instead of 8 while selecting. A number of the
  screen's own overflows once the title scrolls away (it did, by 16, when text buttons grew to 48); a guard test
  refuses one. `BulkActionBar`
  replaces the screen's `floatingActionButton` while selecting — a `SizedBox(width: screenWidth -
  36)` Row of one or more action buttons (`Expanded` each), per the "screenSize.width - 36" spec;
  this ships as a plain widget for that slot precisely so `AppShell` itself needed no changes.
- **List card stays selection-*unaware***: don't thread a checkbox or `isSelectionMode` into the
  card widget itself — wrap it in `SelectableListItem` at the call site instead:
  ```dart
  SelectableListItem(
    isSelectionMode: provider.isSelectionMode,
    isSelected: provider.isSelected(item.id),
    isSelectable: provider.isItemSelectable(item),        // feature's own eligibility check
    onLongPress: () => provider.startSelectionMode(item),
    onToggleSelected: () => provider.toggleItemSelection(item),
    child: XListCard(item: item, onDelete: isSelectionMode ? null : () => ...),
  )
  ```
  `SelectableListItem` renders the checkbox *outside* (to the left of) `child`, at the same
  `selectionModeLeadingInset` as `SelectionModeBar`'s own "Select All" checkbox so the two line up
  in one column — the whole point is a feature's card can be a `Card`, a `ListTile`, or anything
  else, without ever special-casing selection mode in its own layout. It also dims an ineligible
  row (`isSelectable: false`) once selection mode is active, but still calls `onLongPress` for one —
  don't silently no-op there; toast why (e.g. "only approved rows can be selected") so a long-press
  that "does nothing" doesn't look broken. To hide a card's own `PopupMenuButton` while selecting
  (avoids competing gestures), just pass its action callbacks as `null` at the call site — don't add
  an `isSelectionMode` param to the card for this either.
- **AppBar**: swap `title` to something like `'$selectedCount Selected'` and hide the normal
  `actions` (analytics/overview/other icons) while selecting — `Cancel` in the `SelectionModeBar`
  already covers exiting. The search bar's filter `suffixIcon` stays put; it isn't part of `actions`
  (see [Search bar & filters](#search-bar--filters-top-level-list-screens)). The entry point itself
  (a "Bulk …" `PopupMenuItem`) belongs in the *normal* `actions`' `PopupMenuButton`, gated on whatever
  permission the bulk action needs.

### List tab (a paginated list hosted inside a screen's tab)

When a paginated list is one of several tabs on a bigger screen — not a standalone routed screen — see
the [Overtime case study](#overtime). The shape above still applies (own `resetDataAndState()` →
`checkActionPermissions` → `fetchUtils()` in `initState`, own status-driven sliver chain, own FAB, own
`InfiniteScroll` + `PagedListFooter`, each tab as its own nested `Scaffold` per
[Details screen (with tabs)](#details-screen-with-tabs)) with **one difference: filters use a modal
bottom sheet, not an end drawer.**

An end drawer would only ever be reachable via that tab's own `Scaffold.of(context)` (the nearest
ancestor `Scaffold`), which works but reads oddly — a `Drawer` hanging off one tab of a screen, rather
than the screen as a whole. Instead:

- The tab's search field's `suffix` is a small `Row`, not a single widget: the existing clear-search
  `IconButton` (only when the search text is non-empty) followed by a permanent filter `IconButton`.
- Tapping the filter icon opens `FeatureFilterBottomSheet` via `showFeatureFilterBottomSheet(context,
  builder: ...)` (`lib/widgets/filters/feature_filter_bottom_sheet.dart`) — the modal-bottom-sheet
  counterpart to `FeatureFilterDrawer`, with the same utils-status-driven skeleton/error/reset shell.
  Capped to **at most half the screen height** (`isScrollControlled: true` +
  `constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5)`, both baked into
  `showFeatureFilterBottomSheet`) and shrinks to fit when there are only one or two filters.
- Everything inside the sheet — `CompanyFilterDropdown`/`EntityFilterDropdown` children, `onReset` —
  is identical to what would have gone in a `FeatureFilterDrawer`; only the shell changed. Drop the
  `width`/`isDense`-for-drawer-width plumbing (`LayoutBuilder` computing a max drawer width) since the
  sheet is already full-width.
- Like a drawer, the sheet's contents are disposed when it closes, so the search `TextEditingController`s must
  be fields of the **tab's** `State` (as in `OvertimeRecordTab`), not of anything built inside the sheet's
  `builder`. That is what lets `EntityFilterDropdown` keep showing a server-searched selection when the sheet
  is reopened.

**A paginated tab with a selection mode** (Payroll Disbursement's To Pay and On Hold tabs — see its case study) is
the two patterns above combined, plus three rules the plain versions never needed:

- **The selection outlives the page.** Page navigation, search and filters do not clear it, so the provider keeps
  the ticked *rows* (not just ids: the bulk bar and the confirmation need their amounts) next to the
  `SelectionModeMixin` set. `SelectionModeBar.selectableCount` is the **total matching** (`count`), and Select All
  fetches everyone the current filter and search match (the endpoint answers the whole filtered list when `page` is
  omitted) rather than ticking one page. Safe only if the server re-validates each ticked row on the write.
- **The bar sits under the search field, not above it.** The tab's search field (with the filter icon as `suffix`)
  stays first; `SelectionModeBar` and a one-line "n ticked · amount" follow it; the FAB slot becomes a
  `BulkActionBar`. Outside selection mode the FAB offers the entry point ("Select Employees") next to the tab's
  other action, as an `ExpandableFab` of two or a plain `FloatingActionButton` of one.
- **Tabs keep their state.** Each tab mixes in `AutomaticKeepAliveClientMixin` so swiping away does not dispose its
  list, filters and ticks; the list loads on first build (`status == initial`), not on every build.

### Step-by-step list screen (a chain of dependent selections)

For a feature whose main list endpoint has **several mandatory scope params** (e.g. Signatory Layers needs
`company_id` + `location_id` + `policy_id`), don't cram them into one filter drawer. Make the screen a
sequence of paginated lists — one per param — each step's pick feeding the next, ending on the real list.
Reference: `signatory_layers_screen.dart` + `SignatoryLayersProvider`.

- **One provider, one `PagedList` per step, one shared search.** Only one step is ever on screen, so the provider
  keeps a `PagedList` per step (`companiesList`, `locationsList`, …), hands out the one on screen as `list`
  (`_lists[_step.index]`) and a single `searchQuery`, and the screen scrolls it with `InfiniteScroll`. Add the selected
  item of each step. `enum XStep { … }` names the steps. `_enterStep(step)` resets search/page/filters,
  clears the lists from that step on, sets `listStatus = loading` **synchronously** (so the screen never
  renders the new step with the previous step's status), then fetches.
- **Guard against out-of-order responses** with a `_fetchToken` incremented per fetch and re-checked after
  every `await` — unlike a single list, the user can leave a step while its request is in flight, and a late
  response must not overwrite the step they moved to.
- **Breadcrumb:** `SignatoryLayerStepBreadcrumb` renders every step from the start; the current one is a
  highlighted container, earlier ones are tappable, later ones are dimmed and inert. Each step's label becomes
  the picked item's name (`provider.labelFor(step)`). It lives in the app bar's `appBarBottomWidget` under the
  search field (bump the `PreferredSize` height by the breadcrumb's height).
- **Going back** (`goToStep`) only allows *earlier* steps and clears the selections from that step onwards —
  they'd be stale once an earlier choice can change. The screen clears its search box on every step change.
- Create/bulk-create/audit actions (FAB) and the filter icon only appear on the **last** step; earlier steps
  are search-only.

### Details screen (with tabs)

Shape (see `workshift_details_screen.dart`, or `employee_details_screen.dart` for a version with
permission/data-driven *dynamic* tabs instead of a fixed set):

- Own `StatefulWidget` + own `ChangeNotifier` provider (separate from the list provider — even if it
  checks the exact same permission requests, this keeps "opening a details page" from mutating
  whatever the list screen is currently filtered to, and lets the details screen check permissions
  fresh and manage its own paginated sub-lists independently).
- Outer screen: `TabController` (`with SingleTickerProviderStateMixin`, `with TickerProviderStateMixin`
  if tabs are dynamic), permission-status gate (see [§3](#3-permissions)), then
  `Scaffold(body: NestedScrollView(headerSliverBuilder: [CustomSliverAppBar(..., appBarBottomWidget: TabBar(...))], body: TabBarView(children: [...])))`.
- Each tab is its **own** `Scaffold` (its own `floatingActionButton`/`bottomNavigationBar`) nested
  inside the `TabBarView` — this is the standard, working pattern for per-tab FABs and bottom bars in
  this codebase, not a hack.
- **A tab with a fixed search field or controls above its list can't sit under that `NestedScrollView`:**
  it has no overlap handling, so the body (search field and all) scrolls under the pinned header, and a
  non-collapsing header does not prevent it. Use `CustomScrollView(primary: false, physics:
  NeverScrollableScrollPhysics(), slivers: [CustomSliverAppBar(...), SliverLayoutBuilder → SliverToBoxAdapter(
  SizedBox(height: viewportMainAxisExtent - precedingScrollExtent, child: TabBarView))])`. Not
  `SliverFillRemaining`, which keeps a scroll range that focusing a field can move. Reference:
  `screens/permissions/shared/permission_details_scaffold.dart`; test it by scrolling a long list and asserting the
  field has not moved.
- "Details" tab: read-only `InfoCard`/`InfoRow` sections + a FAB for Edit/Delete/Audit History (each
  gated on its own permission). Edit reuses the list screen's create/update form modal.
- A paginated related-list tab (e.g. "Assigned Employees"): identical shape to a list screen's body —
  search field, skeleton/error/empty states, `SliverList.builder`, `PagedListFooter` (inside its own `InfiniteScroll`).
- After a mutating action (edit/delete) on the details screen, also refresh the **list** provider
  (`context.read<XProvider>().fetchX()`) so the list isn't stale if the user navigates back — the two
  providers don't share state, so this has to be explicit.
- **When a details page can open another record of the same kind** (a history tab listing the
  employee's other advances), don't register its provider app-wide: scope it to the route. The screen
  becomes a thin `StatelessWidget` that creates a `ChangeNotifierProvider` and builds the real view
  under it, so each pushed page has its own state and a back-press restores the previous one. Cost to
  remember: a `showModalBottomSheet` / dialog is built under the navigator, **above** the page, so it
  can't `context.read` that provider — pass the instance in (or `ListenableBuilder(listenable:
  provider, …)` for a sheet that must stay live). Reference: `SalaryAdvanceDetailsScreen`.
- **Several independent endpoints behind one details page** (the record, a statistics/schedule call,
  a disbursements call): one `DataUiStatus` + error per call, loaded together with `Future.wait`, each
  tab handling its own loading / error / retry. A failed secondary call must not blank the page — and
  an action that depends on one of them (Disburse needs the outstanding amount) should be disabled
  with a reason, not hidden.
- An id that a details page can't derive from its own response (here the company, needed by the ERP
  pickers) travels in the route arguments — use a small args class rather than overloading a bare int.
- **Signatories are not a tab.** If the record has an approval chain, add a Signatories icon to the app bar and open the
  [signatory modal](#signatory-approval-modal); the screen's tabs stay the record's own content. The app bar's `actions` come
  from [`buildDetailsAppBarActions`](#app-bar-actions-on-a-details-screen).

#### Signatory approval modal

A record's signatory chain is **never a tab**. Every details screen — ERP, HRM and leave — opens it as a
**modal**, from a `Signatories` icon in the app bar's `actions`, shown only once the chain has layers. The
chain is the same UI everywhere; what a decision *calls* is the only thing that varies. Do not rebuild the
layer cards, the approve/reject dialogs, the overall-status chip or the history view in a feature screen.

**The pieces** (`lib/widgets/sections/` unless noted):

| Piece | Role |
|---|---|
| `SignatoryDetailsSection` + `showSignatoryModal(context, section)` | The chain body and the call that opens it. The section is built with one of four constructors (below); `showSignatoryModal` wraps it in the modal. |
| `signatory_modal_shell.dart` (`showSignatorySheet`, `SignatoryModalScope`, `SignatoryModalHeader`) | The sheet: one fixed `ModalHeaderSliverAppBar` (title follows the page, close always closes the whole modal) over **a navigator of its own** — the chain is its first page, history a pushed page. `SignatoryModalScope.closeOf(context)` closes the whole modal from inside a page (a plain `Navigator.pop` would only leave the page). `SignatoryModalHeader` is the sub-header row used inside a page. |
| `SignatoryLayerCards`, `SignatoryStatusChip`, `signatoryStatusColor` | The layer cards, shared by the live chain and every past round (read-only when `onAction` is null). |
| `SignatoryHistoryPage` | The record's earlier approval rounds, one at a time, newest first, with Previous/Next. |
| `lib/widgets/general/details_app_bar_actions.dart` | `buildDetailsAppBarActions(signatories:, actions:)` — see [App bar actions](#app-bar-actions-on-a-details-screen). |
| `lib/models/signatory_details_model.dart` | `SignatoryDetailModel`, `HrmSignatoryDetails`, `SignatoryHistory`, `signatoryOverallStatus()`. |
| `lib/providers/signatory_details_provider.dart` | `SignatoryDecisions` (the four calls) and `SignatoryDetailsProvider` (the app-wide runner behind the ERP/HRM ones). |

**Pick the constructor by who decides and where it goes:**

| Constructor | For | Decisions go to |
|---|---|---|
| `.erp(taskType:, taskObjectId:, …)` | ERP records (requisition, voucher, budget header) | ERP host: `system-manager/signatory-layer-approval/{pk}/approve\|reject/`; an override finds the task by ERP content type (`signatory-utils/content-list/?model_name=`, cached) + the record's id |
| `.hrm(details: HrmSignatoryDetails, …)` | HRM records (salary advance, investment, encashment, early payout, regularization) | HRM bridge: `signatory/{pk}/approve\|reject/`; an override posts `task_type`, `task_content_type_id`, `task_object_id` **taken from the response's `signatory_details`** — no lookup |
| `.custom(decisions:, …)` | Leave requests, whose chain is its own (not ERP's engine) | Leave's endpoints, keyed by the signatory's **`approval_id`** (not the request id) — see `EmployeeLeaveManagementDetailsProvider.approvalDecisions` |
| `.viewOnly(…)` | The requester's own page ("My …"), which follows the chain and decides nothing | nothing; no buttons whatever the flags say |

**Data.**
- ERP responses put the layer map directly in `signatory_details`; HRM wraps it (`data`, plus `overall_status`,
  `task_type`, `task_content_type_id`, `task_object_id`). Parse an HRM wrapper with `HrmSignatoryDetails.fromJson` —
  never write a per-feature wrapper class. Leave's `approvals[].all_signatories[]` maps onto the same entry via
  `SignatoryDetailModel.leaveLayersFromJson` (`pk` = `approval_id`).
- The detail model carries **both** `signatoryDetails` and `signatoryHistory` (`SignatoryHistory.tryParse(json['signatory_history'])`).
  `null` means the feature has no history (leave) and hides the history button; an empty history shows an empty page.
- Pass the section the *loaded* details when the icon is pressed (a snapshot): the modal does not watch the provider.

**Which buttons exist is the server's call.** Each entry arrives with `can_approve` / `can_reject` /
`can_override_approve` / `can_override_reject` already worked out for the signed-in employee. ERP's and HRM's
endpoints check only that the caller is signed in, so **do not gate them on feature permissions and do not invent
approve/reject/override permission requests** (ERP declares none for requisition, so such a gate would hide the buttons
for good). Self-service responses come back with every flag off (`all_false`). The one exception is leave, whose endpoints
*do* enforce the `approve` / `reject` / `override` permissions: its provider narrows the server's flags by them
(`EmployeeLeaveManagementDetailsProvider.approvals`).

**The modal's structure.** The sheet owns one fixed `ModalHeaderSliverAppBar` — **Signatory Approval** on the chain,
**Signatory Approval History** once the history page is pushed — and its close button always closes the *whole* modal. The
nested navigator (chain page, history page) fills the space under it. Never put a `ModalHeaderSliverAppBar` inside a page of
this navigator: its `Navigator.of(context).pop()` would pop the page, not the modal, and leave a blank sheet. The chain page
opens with a row of the feature title, a status chip (the overall status — HRM's `overall_status`, else the last layer's
status via `signatoryOverallStatus`; leave passes the request's own `status` as `reportedStatus`), a **History** button when
the section has a `history`, and the decided-layers count. There is **no per-approver audit button and no signatory-history
endpoint** — the web dropped both. History is just `signatory_history` from the details response (`{count, results: [{round,
layers}]}`, newest round first, only the first page is ever sent) and opens as a *page of the same modal*, with a back arrow
and Previous/Next by round: never open a second modal on top of the first.

**After a decision** the modal closes itself and then calls `refreshData`, so the screen behind it never shows stale
buttons. `refreshData` should refetch the **details only** (re-running the permission check would flip the page to its
spinner) and, when the status shows in the list, the list too — the providers share no state.

**Tests.** Pump the modal through a button that calls `showSignatoryModal` (`signatory_details_section_test.dart` is the
template), with fake `SignatoryDecisions` that record calls. Dialog tests need the confirm button found inside the
`AlertDialog` (`find.bySubtype<ElevatedButton>()`), since the entry buttons share its label.

#### App bar actions on a details screen

Build a details screen's `CustomSliverAppBar.actions` with `buildDetailsAppBarActions`, never a hand-made list of
`IconButton`s. The ERP list shell (`ErpPagedListView`) builds its lists' app bars with it too. Describe each action as a `DetailsBarAction(label:, icon:, onPressed:, color:, loading:, menu:)` and pass the
Signatories icon separately as `signatories:`. How they are drawn depends on the count **including Signatories**:

- **more than 3** — Signatories and any action marked `pinned:` stay icon buttons (the Item list's summary); every
  other action moves into one overflow `PopupMenuButton`
  (an action that is itself a menu, like "which PDF", contributes its entries to it);
- **exactly 3** — three icon buttons at `VisualDensity.compact`;
- **fewer** — ordinary icon buttons.

`loading: true` shows a spinner (icon mode) or a disabled `label…` entry (overflow). The filter icon of a list screen is
unrelated — see [§7 → Search bar](#search-bar--filters-top-level-list-screens).

If removing the Signatories tab leaves a screen with a single tab, drop the `TabBar`/`TabBarView` and make that tab the
`NestedScrollView` body (Early Payout, Investment, Encashment, Regularization and Budget Items did).


### Form modal

Shape (see `WorkshiftFormModal` in `workshifts_screen.dart`, `AttendanceSettingsFormModal`,
`RequisitionFormModal`):

- `showAppSheet<Map<String, dynamic>>(useSafeArea: true, isScrollControlled: true, requestFocus: false, builder: ...)`
  (see [Adaptive layout](#adaptive-layout-phone-tablet-desktop)).
  The modal itself does **not** call the create/update API — it validates locally and
  `Navigator.pop(context, payloadMap)`; the *caller* awaits the result and calls
  `provider.createX(result)` / `provider.updateX(id, result)`.
- `isEdit` + optional `xId`/`initialData` constructor params select create vs. edit mode. Edit mode
  fetches its own full detail on open if the list/caller only has summary data (see the Workshifts
  case study for the tradeoff here).
- **The frame of every sheet** (forms, confirmations, pickers): `SafeArea(child: Padding(padding:
  EdgeInsets.only(left: 16, right: 16, top: 8, bottom: MediaQuery.of(context).viewInsets.bottom + 8), child:
  CustomScrollView(slivers: [ModalHeaderSliverAppBar(...), ...])))`. The frame owns the side padding, so
  slivers inside add only vertical padding (usually `symmetric(vertical: 16)`).
- Submit button calls a local `_submit()` that does field-by-field validation via
  `CustomToast.showToast(msg, type: ToastType.warning)` + early return (not a `Form`/`FormState`
  validator chain, for these multi-section modals — though `Form`+`GlobalKey<FormState>` is used
  where per-field validators pull their weight, e.g. `AttendanceSettingsFormModal`), then
  `Navigator.pop(context, payload)`.

### Split-view editor (live preview above, draggable tool sheet below)

For a screen where the user edits something *and* has to see the result while doing it — a document
template, a layout — and the edit controls are too many for one form modal. Reference: the application
template editor (`lib/screens/applicationTemplates/application_template_editor_screen.dart`, whose editor body is the document-agnostic
`TemplateEditorView` — the bank advice layout editor is the second document built on it, see [Bank Advice](#bank-advice--bank-advice-templates-libscreenspayroll)); read its
[case study](#application-template-settings-loan--salary-advance--early-payout-libscreensapplicationtemplates)
for the data side.

- **It is its own pushed route, not a modal**, with a plain `Scaffold` + `AppBar` (not `AppShell`): a full-screen
  editor needs the whole viewport, and a push from an `AppShell` list does not reload permissions. The caller
  hands over everything it already has in a small args class (`ApplicationTemplateEditorArgs`), including
  whether the user may *save* — without it the same screen is a viewer. It pops `true` after a save so the list
  refreshes. A route-scoped provider owns the draft (see [Details screen](#details-screen-with-tabs)); a back
  press with unsaved changes is caught by `PopScope(canPop: !isDirty)` and asks before discarding.
- **Layout:** a `Stack` — the preview in a `Positioned.fill` whose bottom padding is `sheetExtent × height`, over
  which a `DraggableScrollableSheet` sits (`snap: true`, three resting heights: peek 20%, default 45%, tall 85%;
  tapping the grab handle steps through them). The sheet's extent reaches the preview through a
  `ValueNotifier` fed by a `NotificationListener<DraggableScrollableNotification>`, so only the preview's
  padding rebuilds while dragging. Set the notifier in a post-frame callback when the scheduler is in the
  build/layout phase — a notification can arrive then. Keep the sheet's minimum large enough for its pinned
  header on a short (landscape) screen, and lift it (to 65%) when the keyboard opens — the body shrinks by the
  keyboard's height, so a 45% sheet would leave a text field a sliver.
- **Sheet content is one `CustomScrollView` driven by the sheet's own scroll controller** — a pinned
  `SliverPersistentHeader` (grab handle + tool tabs) then the selected tool's slivers — so one drag scrolls the
  controls while there is more to see and resizes the sheet once there is not. Give it
  `AlwaysScrollableScrollPhysics`, or a tool whose content is shorter than the sheet can't be dragged at all.
  Tool tabs are plain state (`EditorTool`), not a `TabBarView`; wrap each tab's label in a
  `FittedBox(scaleDown)` — a third of a narrow phone is not much.
- **Zoomable preview:** `InteractiveViewer(constrained: false)` around `SizedBox(width: viewportWidth,
  child: FittedBox(fit: BoxFit.fitWidth, child: page))`, with the page laid out at its natural (A4-points)
  width. 100% is "fit to width", so the sheet resizing the viewport's *height* never changes the scale. The
  `boundaryMargin` is what allows zooming out below 100% (`InteractiveViewer` will not scale the child smaller
  than its boundary needs to fill the viewport). Double-tap toggles fit ↔ 220%, animated with a
  `Matrix4Tween`; a chip shows the zoom and returns to fit. In tests the zoom is a paint transform:
  `getSize` still reports the layout size — measure `getBottomRight - getTopLeft`.
- **Re-orderable block list:** `SliverReorderableList` with no default drag handles and a
  `ReorderableDragStartListener` on a leading six-dot icon (`Icons.drag_indicator_rounded`) inside each tile; use
  `onReorderItem` (its `newIndex` is already adjusted — `onReorder` is deprecated) and a `findChildIndexCallback`
  keyed on a **stable local id** so a tile's state survives a reorder. Every tile is an expandable header with a
  trailing arrow (`AnimatedRotation`) and a body in an `AnimatedSize`; only one body is open at a time. The body
  carries Move up / Move down (the tap alternative to dragging) and Remove. After a tile opens, wait out its
  animation (`TemplateBlockTile.expandDuration`) before `Scrollable.ensureVisible`, or only its header is brought
  on screen.
- **Instant versus round-trip feedback:** decide per change whether it can alter what the server would send
  back. Anything that cannot (reorder, remove, accent colour, font size) repaints the preview from what is
  already resolved — each resolved block is kept by its local id — so it is instant; only an edit to a block's own
  fields or an added block asks the server, debounced (longer for keystrokes) with a token so a slower earlier
  response never overwrites a newer one. A block the server has not seen yet draws as a "Rendering…" stub.

---

## 8. Screen File Organization (splitting large screens)

A feature's screen file accumulates modals fast — a list screen plus a "pick a report type" chooser,
a few export/report bottom sheets, an analytics modal, a couple of action modals (sync, lock/unlock)
and all their private sub-widgets will blow past 1500 lines before you notice. Past that it stops
being navigable. **Split it.** The Attendance Records screen reached ~4600 lines in one file before
being broken up; don't let a file get anywhere near that.

**When to split**

- **Proactively**, from the first commit, if you already know the feature has more than two or three
  distinct modals. Set the folders up before you write them.
- **As a refactor** the moment an existing `<feature>_screen.dart` crosses ~1500 lines *or* you're
  adding its third/fourth distinct modal — whichever comes first. A pure move (no behavior change)
  is low-risk; do it as its own step, verify, then continue.

**Layout** — sub-folders next to `<feature>_screen.dart`:

```
lib/screens/<domain>/
├── <feature>_screen.dart              # screen widget(s) + list card + other non-modal widgets bound to the list
├── modals/
│   ├── <feature>_export_modals.dart   # generic/reusable modal scaffolding for THIS feature
│   ├── <axis-a>_export_modals.dart    # one file per audience / entity axis (e.g. company-level)
│   ├── <axis-b>_report_modals.dart    # …the other axis (e.g. employee-level)
│   ├── <feature>_action_modals.dart   # standalone action modals (sync, lock/unlock, bulk ops)
│   └── <feature>_analytics_modal.dart # a big standalone modal that shares nothing with the others
└── utils/
    ├── <feature>_utils.dart           # shared pure helpers, constant lookup maps, tiny formatters
    └── <shared_widget>.dart           # a small widget used by 2+ of the modal files
```

**Grouping rule for `modals/` — group by role, never one file per modal:**

- **Generic scaffolding used by several of the feature's own modals** → its own file (the generic
  export-sheet shell, the "choose a type" chooser shell, shared header/detail/button widgets, a
  shared read-only date field, shared note-card widget + its builder).
- **Each distinct audience or entity axis** → its own file (company-level exports in one file,
  employee-level reports in another). Modals in one axis file may share private sub-widgets freely.
- **Standalone action modals** (sync, lock/unlock, delete-range) → one `<feature>_action_modals.dart`.
- **A large standalone modal that shares nothing else** (analytics/summary) → its own file.

**What stays in `<feature>_screen.dart`:** the screen `StatefulWidget`(s) and state; the list card
widget and its private sub-widgets (it's part of the list, not a modal); the `_openXModal(...)`
handler methods (they belong to the screen — they just `showModalBottomSheet` a class imported from
`modals/`).

**Visibility rules when moving code out:**

- Keep everything that *can* stay `_private` private. A symbol used only within its new file keeps
  its `_` prefix.
- Promote to public **only** for a real cross-file dependency — a widget/function/const referenced
  from the screen file or from another modal file. Nothing else.
- Shared lookup tables: keep the raw maps `_private` in the utils file; export only the accessor
  functions (`statusColor(status)`) and any list another file iterates (`attendanceStatusOrder`).
- Don't rename for cosmetics. A faithful move keeps behavior byte-identical; renaming beyond
  `_x` → `x` invites silent diffs. Copy modal bodies verbatim.

**Import direction (no cycles):** `<feature>_screen.dart` → `modals/*` → `utils/*` and the feature's
generic `modals/<feature>_export_modals.dart`. The axis files (`company_*`, `employee_*`) import the
generic modal file and `utils/*`; they never import each other. `utils/*` imports nothing from
`modals/`.

**Verify after splitting:** `flutter analyze` scoped to the feature folder — 0 new issues, **and 0
`unused_import` warnings in the new files** (a clean import list is the signal you moved dependencies
correctly). Then `dart format` the new files.

See the [Attendance Records case study](#attendance-records-file-split) and
[§13](#13-exemplar-file-map) for the concrete split.

---

## 9. Provider Patterns

### Sessions and sign-out

Providers sit above `MaterialApp`, so they outlive every screen. Until 2026-11-30 they also outlived sign-out: the
next account saw the last one's data wherever a provider kept what it had loaded (reported on My Profile, whose
provider never refetches; unrelated to navigation history).

`SessionScope` (`lib/widgets/general/session_scope.dart`) wraps the app's `MultiProvider`. `AuthProvider` calls
`SessionScope.restart()` on sign-out and on forced logout: **every provider is disposed and created again** and the
app starts at the splash on a new navigator.

- **A new provider needs no logout code.** Register it in `main.dart` as usual. Don't add a hand-written "reset on
  logout" list.
- **It will be disposed**, so cancel its timers, subscriptions and listeners in `dispose()`.
- **Survives sign-out only what is made outside the scope** and passed with `.value`: `ThemeProvider` (theme and text
  size are device preferences), `NotificationService` and `PushService` (the push token belongs to the install).
- **State outside the widget tree is not covered.** A `static` or top-level cache of session data has to be cleared in
  `SessionScope.restart()` (as `PayrollDisbursementHandoff` and the pending notification tap are). Anything written to
  disk has to be cleared in `AuthRepository.signOut`, which also ends the login on the server (that is what stops
  pushes to the device) and `restart()` clears the notification tray.
- **`AppRoutes.navigatorKey` is replaced** on restart: read it where you use it, don't keep it in a field.
- A request still in flight at sign-out can finish after its provider is disposed. **Every provider extends
  `SafeChangeNotifier`** (`lib/providers/safe_change_notifier.dart`), never `ChangeNotifier`: it ignores
  `notifyListeners()` once disposed, so that answer goes nowhere instead of throwing "used after being disposed"
  (seen at launch after the app sat closed for days: the splash's common-properties fetch got a 401, the refresh
  failed, the forced logout disposed the providers, then the fetch finished). `isDisposed` is there for code that
  does more than notify after an `await`. `test/providers/safe_change_notifier_test.dart` fails if a class in `lib`
  extends `ChangeNotifier` directly.

Test: `test/widgets/session_scope_test.dart`.

### Sign-up and email verification

`signup/` → `verify-email/` (+ `resend-verification/`), screens in `lib/screens/auth/`. Synced with web/API 2026-11-30.

- **Verifying signs the user in**, so `AuthRepository.verifyEmail` must store what `signIn` stores: tokens **and the
  user** (`user` + top-level `super_user`). Without the user, permissions never load and the next launch asks to sign
  in again. (The web ignores the tokens and goes to Sign In.)
- **`User.lastLogin` is nullable:** the server sets `last_login` only in the login view, so a just-verified account
  has none.
- **Password rule at sign-up: 8 characters or more, nothing else** — all the backend serializer and the web ask for.
- The match with Confirm Password is checked by that field's validator, and Create Account is disabled while sending.
- The code lasts an hour. Verify Email counts it from when the code was sent (on the way in, or Resend) and shows no
  time for a verification picked up from storage.

Test: `test/widgets/sign_up_flow_test.dart`.

### Required password change, and password changes in general

- **Default password** (`{company prefix}@{employee id}`, HR-created accounts): `login/` answers 200 with
  `password_change_required` and an `access` token that only `change-password/` accepts (10 minutes, **no refresh
  token**). `AuthRepository.signIn` throws `PasswordChangeRequiredException`; nothing is saved.
- `AuthProvider` holds that token **in memory only** (`passwordChangeRequired`) and Sign In opens
  `AppRoutes.requiredPasswordChange` — `ChangePasswordScreen(mustChange: true)`: no `AppShell`, back returns to Sign In.
  `changeDefaultPassword` sends the token **by hand with `requiresAuth: false`**, so the interceptor neither replaces it
  nor refreshes on its 401 (which means it lapsed: back to Sign In).
- **Every password change ends all of the account's tokens** and answers with new ones (`access`, `refresh`, `user`).
  Save them — the menu's Change Password did not until 2026-11-30, and signed the user out on the next request.
- The server also refuses common, all-numeric and too-similar passwords; its `error` text is shown as is. The screen
  asks for 8+ characters with upper case, lower case and a digit, as the web's does (sign-up asks only for length).

Test: `test/widgets/required_password_change_test.dart`.

### Conventions

- **State shape:** one `DataUiStatus` (`initial | loading | loaded | error | empty`, from
  `lib/utils/common_primitives.dart`) + one nullable error `String?` per independent data slice
  (utils, list, a details record, a paginated sub-list, audit history…). Never a single global status
  for the whole provider.
- **Permissions:** see [§3](#3-permissions).
- **Fetch methods:** guard re-entrancy with `if (!force && status == loading) return;` at the top,
  set `status = loading` + clear the error + `notifyListeners()`, try/catch with two clauses —
  `on ApiException catch (e)` (use `e.message`) and a bare `catch (_)` (generic "Network error. Please
  check your connection and try again." message) — set `status = loaded`/`empty`/`error` accordingly,
  `notifyListeners()` (commonly in a `finally`).
- **`force` parameter convention:** `false` by default, means "skip if already loading/loaded";
  screens pass `force: true` on pull-to-refresh and after a mutation that needs fresh data.
- **CRUD methods** (`createX`/`updateX`/`deleteX`) return `Future<bool>` (success/fail), show a
  `CustomToast` on both success and failure themselves (screens don't toast redundantly), and
  re-fetch the affected list/detail on success so the UI never has to assume what the server did.
- **Company-scoped features:** the "fetch companies, auto-select first, fetch the rest scoped to it"
  two-step (see [§5](#5-the-utils--filter-convention)) is duplicated per-provider rather than shared
  via a base class/mixin — this was a deliberate scope decision made while building Workshifts (see
  the case study) to avoid touching already-shipped providers. If asked to generalize this further,
  extracting a shared mixin is the logical next step.
- **Selection mode (bulk actions):** unlike the above, this *is* a shared mixin —
  `SelectionModeMixin<T>` (`lib/providers/selection_mode_mixin.dart`). Mix it into a list provider
  (`class XProvider extends SafeChangeNotifier with SelectionModeMixin<int> { ... }`) rather than
  hand-rolling `isSelectionMode`/`selectedIds` state again. See
  [§7 → List screen with selection mode](#list-screen-with-selection-mode-bulk-actions) for the full
  pattern including its UI half, and the Salary Advance Management case study for a worked example.
- **State shared by two providers** (e.g. the ERP bank / cash / cheque-book pickers that both a list's
  bulk action and a details page's single action need) goes in a `mixin … on ChangeNotifier` with an
  abstract repository getter — `SalaryAdvanceErpPickersMixin` is the reference — and the shared widget
  takes the mixin type as a parameter and listens to it. Prefer that to copying the block into the
  second provider, and to a base class (these providers already mix in `SelectionModeMixin`).
- **Main-list state:** `PagedList<T>` (`lib/providers/common/paged_list.dart`) bundles the rows, status, total, the
  next-page read, its error and Retry, stale-answer dropping and request cancelling of one server-paginated list. A
  provider holds one per list and passes its own `notifyListeners`; the screen shows it with `InfiniteScroll` and
  `PagedListFooter`. Reuse it before hand-rolling `_page` / `_totalPages` / `_pageSize` or a fetch token — see
  [Main-list pagination](#main-list-pagination). It is the main-list counterpart of the dropdown `PagedOptionList` below.
- **Paginated utils dropdown state:** `PagedOptionList<T>`
  (`lib/providers/leaveManagementProviders/paged_option_list.dart`) bundles one paginated `utils` list with
  its server-side search text, "Load More" flag and stale-response handling (a search/page that lands after a
  newer search or a `reset()` is discarded). A provider holds one per dropdown and calls
  `list.search(query, fetch, notifyListeners)` / `list.loadMore(fetch, notifyListeners)` with a
  `PagedOptionFetcher` (returns `null` on failure). Prefer it over hand-rolling the
  `_xPage`/`_xLoadingMore`/`_xSearch` trio per list — `SignatoryLayerFormProvider` and
  `SignatoryLayersProvider` (filter) are the references. Where several *independent* pickers share one option
  source (one employee picker per layer in bulk create), keep the `PagedOptionList` in the picker widget's own
  state instead (`SignatoryEmployeePicker`) so one picker's search can't change another's options.
- **`resetDataAndState()` / `resetState()`:** every provider has one, called from the screen's
  `initState` before the first fetch — resets every field to its `initial` value. Keeps re-entering a
  screen (e.g. via bottom nav) from showing stale data from a previous visit while the fresh fetch is
  in flight. **Do not remove it to "keep filters":** it is also what stops one user's companies, rows and
  cached permissions showing to the next user on the same device (logout does not clear screen providers),
  what makes `fetchUtils()` (which returns early once `loaded`) run again, what re-checks permissions on
  every entry, and what keeps the provider's filters in step with the screen's own empty search boxes. To
  keep the user's *choices* across back navigation, opt in to the snapshot described in
  [§4 → Restoring a list's filters](#restoring-a-lists-filters-on-back-opt-in).

---

## 10. Model Conventions

- One class per API "shape" — utils response, list item, detail (often a different, richer shape
  than the list item — don't try to reuse the list item model for the detail response), audit
  history module data, paginated sub-list item.
- `factory X.fromJson(Map<String, dynamic> json)` — **parse defensively**, always. Never a bare
  `json['field'] as String` — use `json['field'] as String? ?? ''` (or a sensible non-empty default)
  for strings, and a small `_asInt(dynamic v, [int fallback = 0])` helper (`v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback`)
  for numeric ids that might arrive as either an `int` or a numeric `String` depending on backend
  serialization quirks. Nullable fields stay nullable (`String?`), don't invent a default for genuinely
  optional data.
- `Map<String, dynamic> toJson()` only on models that get sent back to the API as a request body —
  match the exact field names/shape the create/update endpoint expects (check the API doc's sample
  request, not the response — they sometimes differ).
- **Id typing:** match whatever the API doc's *utils/fetch-all/detail* responses actually use (int vs.
  string vs. UUID) — don't trust a create-request *sample* in isolation if it looks inconsistent with
  every other endpoint for the same feature (this happened with Workshifts — the create sample used
  UUID-looking placeholders while every other endpoint used plain integers; the integers won, treating
  the sample as a documentation placeholder — see the case study). Note the assumption in a comment
  and/or this guide's case-study section if you have to make this kind of judgment call.
- Paginated utils sub-lists: return type `UtilsPaginatedList<T>` (`lib/models/utils_paginated_list_model.dart`),
  not a bare `List<T>` — see [§5](#5-the-utils--filter-convention).

---

## 11. Known Gotchas & Lessons Learned

- **Expanding content animates; never swap it in with `if (open)`.** A bare conditional snaps, which the user rejected.
  Use `Expansible` with an `ExpansibleController` (header turns its arrow with `RotationTransition(turns: 0 → 0.5)`
  off the `animation` it is given; wrap the body in `SizedBox(width: double.infinity)`). In a lazy list keep the
  controllers in the screen's `State`, one per row, so a row stays open after scrolling away and can be opened from
  code (e.g. to show its error). Reference: `employee_attendance_edit_screen.dart`.
- **A server-searched `EntityFilterDropdown` selection used to vanish.** The dropdown only knows the options
  in `items`; a server search replaces `items` with the matches, and the host then typically clears the
  search box (`controller.clear()` in `onChanged`), which reloads the unfiltered first page — usually without
  the item just picked. Resolving `selectedId` against `items` alone then fails, so the field fell back to
  its default value (and hid "Clear") while the provider still held the id and any UI that depends on the
  selection stayed visible. Closing a filter drawer / bottom sheet made it worse by throwing away any state
  kept in the widget itself. `EntityFilterDropdown` now remembers the last picked item in a weak cache
  (`Expando`) keyed on its `searchController`, and uses it when `selectedId` isn't found in `items`. Rules
  that follow from this: give each searchable dropdown **its own** controller that lives in the host
  screen's `State` (not created in a drawer / sheet / `Consumer` builder), and don't rely on it for a
  `selectedId` that was set from outside the dropdown (e.g. restored from a saved filter) — that item still
  has to be in `items` (insert it yourself, as `OvertimeRecordFormModal` does with its `_edit*Ref`s). A
  dropdown with no `searchController` never has its `items` replaced by a search, so needs none of this.
  Keep the "remember it in the provider" alternative (pinning the picked model next to its
  `PagedOptionList`) in mind only if a selection must outlive its screen.
- **`SearchableDropdown`'s search box has no `onChanged`/`onSearchChanged` hook.** The
  `TextEditingController` you pass only backs the text field in the open panel; unless you opt in with
  `filterLocally: true` (right for a fully-loaded, unpaginated list, e.g. the report filter drawer),
  nothing filters the already-loaded options client-side. Never set `filterLocally` on a server-searched
  dropdown: `items` is already the server's matches, and a second client-side pass would hide results the
  server matched on a field other than the display text. If you need the search text to actually hit a server-side
  `?xxx_search=` param (which is the whole point once a list is paginated), attach your own
  `controller.addListener(...)` in `initState` and debounce a provider call from there — see
  `_onFilterLocationSearchChanged` / `_onLocationSearchChanged` in `workshifts_screen.dart`. This was
  a real shipped bug in the first version of the Workshifts filters (the debounce `Timer` fields
  existed, nothing ever triggered them) — don't repeat it.
- **`SearchableDropdown`'s "Load More" does not close the menu.** The panel is a live `OverlayPortal`
  (not a routed menu, as it was when it sat on `dropdown_button2`), so tapping "Load More" only calls
  `onLoadMore` and newly-appended `values` show up in the open panel, scroll position kept. Only picking
  a row (or tapping outside) closes it. For multi-select that appends live, see
  `MultiSelectSearchableDropdown` / `MultiSelectPickerSheet` (wrap the sheet's `builder` in a
  `Consumer<YourProvider>`).
- **A list screen loses its scroll position after you push a detail page and come back.** Without the live permission
  channel (§3), every new `AppShell` forces a permissions reload (`ensureLoaded(force: true)` in its `initState`), which flips
  `featureDataUiStatus` to loading; every `AppShell` underneath is watching it and swaps its body for the
  "Loading permissions..." spinner, disposing the list's `CustomScrollView` and its offset. Give the scroll view
  a `PageStorageKey` (`key: PageStorageKey('<feature>_<route>')`) so the offset is saved in the route's
  `PageStorage` and restored when it is rebuilt — see `ReportCatalogueScreen`. Needed on any screen that
  `pushNamed`s a page which hosts its own `AppShell` and should come back to where the user left off.
- **`Card`'s default `margin`** applies unless you pass `margin: null` explicitly or the widget you're
  using (like `InfoCard`) exposes its own `margin` param defaulting to `null`. If cards need to stack
  in a plain vertical list (no outer `Row`/`Column` providing spacing), pass an explicit margin.
- **The permission-flash bug** — see [§3](#3-permissions). Applies to every screen that gates on
  `hasViewPermission` with `forceRefresh: true` permission checks; only actually visible on
  screens reached by direct navigation (details pages) rather than as the app's landing screen, since
  by then any *cached* check from a previous screen visit would otherwise mask it.
- **API docs can be internally inconsistent** (a create-request sample using a different id format
  than every other endpoint for the same feature; ambiguous fields like `repeat_late_schedule: // 1,2,3,`
  with no label mapping given). When you have to make a judgment call, prefer whatever's consistent
  across the *majority* of the feature's endpoints, implement the safer/more literal interpretation,
  and document the assumption (in a code comment and/or this guide) rather than silently guessing.
- **"Array in the API" doesn't always mean "multi-select in the UI."** Workshifts' `company`/
  `department`/`location` fields are arrays in the payload, but the actual product behavior is
  single-select (confirmed by the user after a first pass built real multi-select and got corrected).
  Don't assume array-shaped fields need `MultiSelectField`/`MultiSelectPickerSheet` — check with the
  user if the intended UX isn't stated explicitly, and default to single-select-wrapped-in-a-list
  (`'field': [selectedId]`) when in doubt, since that's the more common shape.
- **Run `dart format` after any multi-line/multi-edit change**, then re-run `flutter analyze`. Manual
  paren-matching across large `Edit` calls is error-prone (a wrapped-in-`InkWell` edit once left a
  dangling unclosed paren); `dart format` also sometimes reflows a line past 80 chars in a way that
  trips the `curly_braces_in_flow_control_structures` lint on a pre-existing brace-less single-line
  `if` — just wrap it in braces, it's a 2-second fix.
- **The web page is a better spec than the API doc, and the backend is a better one than both.** The
  Salary Advance doc listed a management URL that was really the employee self-service route (a 403
  for management users), omitted an endpoint (`application/templates/`), and described `pay_period_id`
  as a list filter the backend ignores. When a doc and the web screen disagree, read the backend view
  and correct the doc as part of the work. Two cheap checks that paid off: grep the web client for the
  endpoint (what it actually calls, with which params) and read the backend `require_permission` on it.
- **A self-service twin can't borrow its HR twin's endpoints.** The employee holds `my-advances`, not
  `salary-advance-management`, so the management routes 403 for them even though the response shapes are
  identical. Read the `require_permission` on each route before wiring it; the employee routes are usually a
  separate `…/employee/…` block, and data the HR page gets from a dedicated endpoint (a recovery schedule) may
  only reach the employee inside a single "portfolio" response. Reuse the *widgets* and *models*, not the
  endpoints — see [My Advances](#my-advances-libscreenssalaryadvancemy_advances_screendart-my_advance_details_screendart).
- **A form that must not let the API be the validator.** If the backend can refuse a combination the
  utils endpoint already knows about (a pay period whose payroll is approved), surface it in the form
  — warning card + disabled submit — instead of letting the user fill everything in and hit a 400.
- **Compare analyzer output to a baseline, not to zero.** This app has a handful of pre-existing
  warnings/infos unrelated to any given feature (it was a single unused import in
  `report_sections.dart` when My Early Payouts was built, and ~53 earlier). Get a baseline count before your changes;
  your bar is 0 *new* issues, not 0 total.
- **Tests must use `material_ui`, and toasts leak between tests.** Import `package:material_ui/material_ui.dart`
  (never `package:flutter/material.dart`) in widget/provider tests: this app's `showDialog` needs `material_ui`'s own
  localizations, so a test built on Flutter's `MaterialApp` fails with "No MaterialLocalizations found". Anything that
  calls `CustomToast.showToast` also needs a `ToastificationWrapper` in the tree, and the toast manager is global —
  `pump(duration)` elapses *before* it builds a frame, so a toast shown in that frame is still on screen when the test
  ends and trips "Timer is still pending" in the next one. Settle with three pumps: `pump()` (show), `pump(10s)`
  (expire), `pump(1s)` (finish the dismiss animation).

- **`Navigator.pushNamed<T>` throws for a route from the `routes` table.** The table builds
  `MaterialPageRoute<void>`, which is not a `Route<T>?` for any other `T`, so `pushNamed<bool>(…)` fails with "type
  'MaterialPageRoute<dynamic>' is not a subtype of type 'Route<bool?>?'". Call it untyped and compare the result
  (`await pushNamed(route, arguments: …) == true`); the pushed screen can still `Navigator.pop(context, true)`. A test
  that pushes the screen with `Navigator.push<bool>(MaterialPageRoute(…))` directly will not catch this — drive it
  through the route name.
- **Never scroll a controller from `didUpdateWidget` (or `build`).** `ScrollController.jumpTo` sends a scroll
  notification synchronously, and the `AppBar` listens for them and calls `setState` — "setState() or markNeedsBuild()
  called during build". Do it in a post-frame callback, and only when the offset actually has to change (a no-op
  `jumpTo(0)` sends nothing, which is why a test that never scrolled first will not show it).
- **A sibling checkout can be behind the branch the web is built against.** When the web and the backend you
  have open disagree (the web calls a param or reads a field the viewset never mentions), it is usually the
  checkout, not the web: the local `HRM-API` was on a feature branch that lacked the commit adding
  `loan_adjustments`, while the web already used it. Check `git branch --show-current` and
  `git log origin/production -S<name>` in the backend before concluding a field doesn't exist, and read the
  files from `git show origin/production:<path>` rather than the working tree. The reverse also bites: a doc
  or app endpoint that still names a route the backend removed (`importable-emergency-records/`) — grep
  `urls.py`, not the doc.

---

## Case Studies

Feature-specific context that doesn't generalize, kept here in case it's useful when touching these
features again — not required reading for unrelated feature work.

### Workshifts (`lib/screens/attendance/workshifts_screen.dart`, `workshift_details_screen.dart`)

- All ids (`company`/`department`/`location`/`repeat_late_schedule`) are integers, parsed and sent as
  such — the create-request sample's UUID-looking placeholders were treated as a documentation
  inconsistency (see [§11](#11-known-gotchas--lessons-learned)).
- `repeat_late_schedule` is a plain digits-only text field labeled "Repeat Late Schedule (Count)",
  defaulting to `'0'` — no label mapping exists for its values because the API doc never gave one
  (`// 1,2,3,` with no further explanation).
- `is_24_hour_shift` is **not shown in the create/update form** (explicit instruction) but is still
  sent in the payload — `false` by default for new workshifts, preserved as-is (not forced false) when
  editing an existing record that already has it set, so editing unrelated fields can't silently flip
  it. It's still shown read-only in the Details tab.
- Company/Location/Department are single-select (`EntityFilterDropdown`/`CompanyFilterDropdown`) in
  **both** the filter drawer and the create/update form — not `MultiSelectField`, despite the API
  fields being arrays (see [§11](#11-known-gotchas--lessons-learned)). Department is scoped by the
  selected Location in both places too (cascading), but the form's location/department state is
  intentionally *separate* provider state from the filter drawer's — the form lets the user pick a
  different company than the one currently filtered, so it takes `companyId`/`locationId` as explicit
  params on its fetch methods rather than reading the filter's `_selectedCompanyId`/`_selectedLocationId`.
- Location/Department dropdown options display as `'name (code)'` via a small `_nameWithCode` helper
  (falls back to just the name when no code is present).
- Start/End time fields display 12-hour with AM/PM (`hh:mm a`-shaped, built manually via
  `TimeOfDay.hourOfPeriod`/`.period` rather than `intl`, since the payload still needs 24-hour
  `HH:mm:ss`) — same formatting is duplicated (as a private top-level function, since Dart's `_`
  prefix is file-private) in both `workshifts_screen.dart` (list card chip) and
  `workshift_details_screen.dart` (Details tab), matched by request per turn — keep them in sync if
  you change one.
- `MultiSelectField`/`MultiSelectPickerSheet` (`lib/widgets/filters/multi_select_dropdown.dart`) were
  built for this feature expecting a real multi-select need, then not used once that was clarified —
  kept for the next feature that genuinely needs one.
- The Details page (list of two tabs, "Details" + "Assigned Employees") was deferred in the original
  API doc ("Needed for detail page to be implemented later") and has since been built —
  `workshift_details_screen.dart` + `workshift_details_provider.dart` (`WorkshiftDetailsProvider`,
  separate from the list's `WorkshiftsProvider`). Known minor inefficiency: editing from the details
  screen re-fetches the workshift's detail a second time (once by `WorkshiftDetailsProvider`, again by
  `WorkshiftFormModal` internally via `WorkshiftsProvider.fetchWorkshiftDetail`) — not fixed, since it
  would mean giving the form modal an optional pre-loaded `initialData` param for one extra API call.

### Attendance Settings (`lib/screens/attendance/attendance_settings_screen.dart`)

- Singular per-company settings record (not a list) — `settingsStatus` of `empty` means "no settings
  configured yet for this company" (shows a "Configure" prompt/FAB) rather than "no search results".
  The repository treats three different backend response shapes (404, 200 with only an `error`
  message, non-2xx with the same message) as equally meaning "no settings configured" — see
  `AttendanceSettingsRepository.fetchSettings`'s doc comment. The backend now answers a plain 404
  (since 2026-10-07); the other two shapes are kept as harmless leniency for older deployments.
- **Update sends the whole record, not a diff.** `update_attendance_settings` builds its serializer
  without `partial=True` despite the route being a PATCH, so a diff body fails on the fields it leaves
  out (`company`, `tracking_methods`, `working_days`). `updateSettings` still diffs old vs new, but only
  to skip a no-op save; the body is `updated.toJson()`.
- **`working_days` comes back as labels** ("Monday"), in the backend's own order, while the form and
  the write side use keys ("monday"). `AttendanceSettingsModel.fromJson` lowercases them (as the web
  does); without that the edit form pre-selects nothing and every save looks like a change.
- **Punch window** (backend `0061_punch_window_settings`, 2026-11-02): three fields on the settings
  record — `punch_before_shift_minutes`, `punch_after_shift_minutes` (int 0–1440, **`null` = any time**,
  so `toJson` always sends them, null included) and `day_start_time` (`HH:mm`, the response is
  `HH:mm:ss`, trimmed on read). They decide which day owns a punch; the old hardcoded ±3 hours is gone.
  Shown as a "Punch Window" `InfoCardDetailed` and a "Punch Window" section of
  `AttendanceSettingsFormModal`, built from the private `_PunchWindowFields` / `_PunchLimitField`
  (an "Any time" switch or a minutes field, validated by the surrounding `Form`).
- **Per-location overrides** — a second endpoint set, `attendance-location-settings/`
  (`list/?company_id=`, `create/`, `{id}/update/`, `{id}/delete/`), under the **same
  `attendance-settings` permission** (create / update / delete gate the Override / Edit / Remove
  buttons). `list/` returns *every* location the user can see as `{location, location_name, override}`
  with `override: null` when the location follows the company — so "create vs update" is decided by
  `row.override`, and Remove (a delete) is what reverts to the company window. A location override
  replaces **all three** values together: a `null` limit there means "any time", not "inherit". The
  rows live on `AttendanceSettingsProvider` (`locationRows` / `locationsStatus`), are fetched after the
  company's settings load (never when they are `empty`), and are refetched after each save/remove.
  Saving or removing makes the backend recalculate that location's attendance.
- `tracking_methods` and `day_choices` are label maps from the utils response
  (`Map<String, String>`), used to render both the multi-select checkboxes in the form and the
  human-readable values in the Details view — a good model for any feature with a small fixed set of
  labeled choices that isn't worth a full paginated-entity dropdown.
- Migrated (see [§5](#5-the-utils--filter-convention)/[§6](#6-reusable-global-widgets)) to
  `FeatureFilterDrawer` + `CompanyFilterDropdown` for its single company filter.

### Manual Attendance (`lib/screens/attendance/manual_attendance_screen.dart`)

- **A list of employees, not of records.** Each row is an employee for the selected date; the actual
  attendance record is an embedded `attendance_record` object that arrives as an *empty map* when the
  employee has no record for that date yet. One `ManualAttendanceFormModal` covers both: an empty
  record → the `create/` endpoint, a populated one → the `update/` endpoint (which is keyed by
  `employee_id` + `date`, **not** a record id). Row tap and the popup-menu item both open it; opened
  from a row, the employee and date are shown read-only (already determined) — only the FAB "Add"
  entry offers the employee/date pickers.
- Filters: company, location, department, employee, status, date (date is **mandatory**, defaults to
  today). Department *and* employee are **both** scoped to the selected location; `selectLocation`
  clears both selections and re-fetches both lists in one utils call — see the
  [§5](#5-the-utils--filter-convention) batch-fetch note (`_fetchScopedFilterOptions`).
- `status` is sent to create/update as the raw key from the utils `status` map (e.g. `on_leave`) —
  the same key the list endpoint's `status` filter takes. The update doc's prose spells the values
  with spaces ("on leave"); the utils keys won.
- `new_leave_id` is sent when the chosen status is "on leave"; `old_leave_id` is *additionally* sent
  when editing away from a record that was already on leave. Leave-policy options come from the utils
  `leave=true` flag.
- Permissions: `view`, `create`, `update`, `audit-view-model`, `bulk_upload`. Per-item audit history
  (`audit-view` + a history-by-id endpoint) is planned but not built.
- These permissions also gate editing days from the Attendance Records weekly / monthly report — see
  [Attendance report editing](#attendance-report-editing-libscreensattendance).
- **One "Bulk Operations" FAB entry**, not one per flow — it opens a small `AlertDialog` chooser with
  "Bulk Update" (gated on `update`) and "Bulk Upload" (gated on `bulk_upload`); the FAB entry itself
  shows if the user has *either*. `_openBulkOperationsChooser` in the screen.
- **Bulk update** (`ManualAttendanceBulkUpdateModal`, `update` permission) — `bulk-update/` PATCH over
  an employee set × date range. The employee picker is a `MultiSelectSearchableDropdown` (see
  [§6](#6-reusable-global-widgets)); its own company/location/department selection is modal-local
  state, the paginated option lists live on the provider (`loadBulkForm` / `reloadBulkFormForLocation`
  / `reloadBulkFormEmployees` / `submitBulkUpdate`). Same cascade as the list filters: initial load is
  one utils call with `location`+`department`+`employee` all true; picking a location re-fetches
  department+employee (one call) scoped to it and clears their selection. **The employee list is
  also date-dependent** — every employee fetch (initial, location/department change, start-date
  change, search, load-more) passes the chosen start date as the utils `date` param. `department_id`
  is passed to scope employees too, even though it isn't in the doc's param list — it's the natural
  analog of the documented `location_id` (and `list-employees` takes it); harmless if ignored. On a
  run with row errors the modal stays open and lists them.
- **Bulk upload** (`ManualAttendanceBulkUploadModal`, `bulk_upload` permission) follows the
  employee-bulk-operations pattern (template download via `DownloadManager`; `FilePicker` →
  `MultipartFile` → `_apiService.dio.post` with `FormData` — `ApiService` has no multipart helper, so
  hit `dio` directly, as `EmployeeListRepository` does), except the company scope comes from the list
  filter, not a picker in the modal.

### My Regularization Request (`lib/screens/attendance/my_regularization_request_screen.dart`, `my_regularization_request_details_screen.dart`)

- Self-service counterpart of Employee Regularization (HR review) — same underlying backend record,
  different endpoint set (create/update/delete/submit belong to the requesting employee). The API
  doc's list/detail JSON shapes are byte-identical to Employee Regularization's (confirmed further by
  both features' detail responses sharing the same signatory `task_type`,
  `attendance_regularization_request`), so this feature **reuses** Employee Regularization's models
  (`EmployeeRegularizationListItemModel`, `EmployeeRegularizationDetailModel`,
  `EmployeeRegularizationCompanyModel`, etc. from `employee_regularization_models.dart`) and its
  `EmployeeRegularizationCard` list-card widget verbatim, rather than duplicating them — only the
  utils-static-data shape, the paginated leave-policy options, and the `fetch-attendance` response get
  their own models (`my_regularization_request_models.dart`). Deviate from this reuse if the two
  features' backend responses ever diverge.
- The API doc lists both audit-model-history and audit-history-by-id under the same `{id}/history/`
  path — treated as a copy-paste artifact (see [§11](#11-known-gotchas--lessons-learned)) and
  implemented following the convention every other feature uses: `model-history/` (unscoped) +
  `{pk}/history/` (per record).
- List page has no `search` query param (confirmed by the doc's param list) — no search box, unlike
  Employee Regularization's list. List-page delete is intentionally absent too: the doc scopes
  `delete` permission to the details page only, which is also why the reused
  `EmployeeRegularizationCard`'s popup menu (View Details / View History only) needed no changes.
- **Requested Status excludes *On Leave* and *Half Day*** in the create and edit forms
  (`myRegularizationRequestableChoices`, web `30dbf889f`): they are produced by an approved leave application, not requested by
  regularization. The list's Requested Status filter and every label keep the full `attendance_choices` map. (The form's
  `on_leave` Leave Type branch is therefore only reachable when editing an older request that already holds it.)
- **Create form** (`MyRegularizationCreateModal`, `create` permission): two-step reveal per the doc —
  only Company + Date show first; picking a date (once a company is set) calls
  `MyRegularizationRequestProvider.fetchCreateAttendance`, and the rest of the form (Current
  Attendance banner, Requested Status, Requested Check-in/out or Leave Type, Reason) only appears once
  that succeeds. **The requested times start from the day's own; Requested Status starts empty** and the user picks it
  (2026-11-30 — don't prefill it with the existing status). The prefill is applied once per fetched record
  (`_prefilledFrom`), so a rebuild never overwrites the user's edits. Also blocks (as an error state, same banner) when the fetched attendance is locked,
  already regularized, or already has a pending regularization request — cheap client-side guards
  against a guaranteed-fail submission, mirroring the create endpoint's own validation. Reason is
  required in the UI though the backend defaults it to `''`, because both reference screenshots show
  it with a required asterisk.
- **Edit modal** (`MyRegularizationEditModal`, details page, `update` permission): Requested
  Status/Check-in/Check-out/Leave-Type/Reason only — date and attendance are fixed by the original
  request. Leave-policy id is a **plain numeric text field**, not a searchable dropdown, because the
  details response carries no company id to scope a leave-options lookup by — same constraint, same
  fix as `EmployeeRegularizationUpdateModal`'s "Company Leave Policy ID" field. (The create modal
  doesn't have this problem: it has its own company selector, so its leave-type field is a proper
  searchable/paginated dropdown.)
- Submit (`submit` permission, `details.canSubmit`) and Delete (`delete` permission,
  `details.canDelete`) are details-page-only FAB actions, alongside Edit and Audit History — up to 4
  actions, so `ExpandableFab`.
- Signatories open as a modal from an app-bar icon (the [signatory modal](#signatory-approval-modal)). This page
  uses `SignatoryDetailsSection.viewOnly` where Employee Regularization Details uses `.hrm` — a requester
  reviewing their own request's signatory layers shouldn't get approve/reject actions on it.

### Profile picture preview (`lib/screens/profile_picture_preview_screen.dart`)

Used by My Profile and by the Basic Info header of Employee Details.

- Tapping the avatar on My Profile (only when there is a picture; the camera badge still picks a new one) pushes
  `profilePicturePreviewRoute`: black page, pinch to zoom (`InteractiveViewer`, 1–5×), close at the top right,
  **Change Photo** at the bottom. The route knows no provider: it takes a `source` (`Listenable`) with `pictureUrl` /
  `isUploading` getters, so the button shows the upload and the new picture appears in place. `onChangePhoto: null`
  hides the button. Picking is shared too (`pickProfilePicture`: any image, up to 5MB).
- **Employee Details:** same gesture on the header avatar (only with a photo). Change Photo needs `employee` `update`;
  `EmployeeDetailsProvider.uploadPhoto` sends a PATCH of `employee_photo` alone to `employee/{id}/update/` (the web
  resends every basic field; the backend's PATCH is partial, so it isn't needed) and re-reads the employee **without**
  `load(force: true)`, which would swap the page for a skeleton and lose the hero's avatar. An employee without a photo
  gets one through Edit Employee.
- **Hero, circle to picture:** both ends share a tag (`profilePictureHeroTag`, or `employeePictureHeroTag(id)`) and `profilePictureFlight`, which draws the
  image `cover` while the corner radius goes from circle to square. The preview first reads the image's aspect ratio
  so the hero lands on exactly the area the picture fills — without that it flies to the whole screen and jumps.
- Tests inject `imageProviderOf` (a `MemoryImage`); the default is `CachedNetworkImageProvider`.

### Requisition Management (`lib/screens/requisitionManagement/`)

Rebuilt 2026-12-10 against ERP-API `sakib2186_utils_refactor` (contract) and the web's
`requisition-management/` pages (behaviour). The first ERP module on the current patterns.

- **Both list pages are one widget.** `RequisitionListView<P>` is generic over its provider;
  `ApprovedRequisitionListProvider` only overrides `viewFeature` and `fixedStatus`.
- **There is no company filter.** The ERP always lists the signed-in user's own company, whatever
  the query says, so the provider picks that company (matched on `User.companyId` against the
  utils' `reference_id`) to scope the pickers and new records.
- **Permissions are all under `requisition-list`** (line items and details included); the approved
  list also accepts `approved-requisitions`, and raising for a purchase order needs
  `raised-requisitions-for-purchase` create. Signatory and quantity-adjustment buttons follow the
  server's `can_*` answers, not a permission.
- **Line items:** a budgeted item is reached by project work → BOQ → BOQ line → item
  (`RequisitionLineFormProvider`); the item cannot be changed once added. A unit price of zero is
  refused on create but accepted on update. Each line can be raised for a purchase order only once.
- **Budget figures on a line:** adding reads them from the picked item (`items-by-type/` sends
  `budget_stats`). Editing shows the figures the line itself holds (planned, committed and remaining
  as of the last status change) and fetches nothing: a line does not say which BOQ line it came from,
  and `budget-stats-for-item/` has been removed from the API. Only drafts are edited, and their lines
  are not counted as committed, so the over-budget warning is simply quantity > remaining.
- `RequisitionDetailsProvider` is created by its route, so sheets are handed the instance.
- **Both lists and the item history scroll.** `RequisitionListProvider` (and `ApprovedRequisitionListProvider`, which only
  fixes the status) and `RequisitionItemHistoryProvider` each hold a `PagedList`. The list's KPI `statistics` arrive
  with every page and describe the whole filtered set. The API gives no total, so `count` is the loaded length.
  `refreshList()` after a change on the details page is silent: the list keeps its rows and place, with no step back a page.
- **The details page is five tabs** (Overview, Line Items, Purchase Orders, Material Issues, Stock
  Transfers) under `PermissionTabsView`. Each linked list is its own `RequisitionSection<T>`, so one
  failing stays in its tab. Tabs are not kept alive (two would put two FABs with one hero tag on
  screen), so anything that must survive a tab switch, like the line search, lives in the provider.
- **Bulk line actions** are selection mode on the Line Items tab. "Add to Summary" needs
  `daily-site-requisitions` create and skips lines whose `can_add_to_summary` is false; "Raise for PO"
  sends `raise_entire` when every line is ticked. The list pages have no lines loaded, so their
  "Raise for PO" fetches them into `RequisitionLinePickerModal` first.
- **Item history** (`RequisitionItemHistoryScreen`) is opened from a line's menu; its filter choices
  come from the summary endpoint's `facets`.
- List cards (`RequisitionCard`, `TopSheetCard`) are on `StandardListCard`; `RequisitionCardText` (`cardTitle` / `cardValue` / `cardDetail`) remains for the line cards and daily-site blocks.
- Tests: `test/widgets/requisition_*_test.dart` over `test/helpers/requisition_fixtures.dart` (fake
  ERP; `failures[endpoint]` makes one call fail) and `requisition_test_app.dart`.
- **Daily Site Requisitions** (`DailySiteRequisitionScreen`) is one day's sheet, not a paged list:
  the server groups it by project, then header type, and the totals are summed from the lines. New
  lines always land on *today's* sheet whatever day is on screen, so adding one switches to today.
  Its utils are `summary-lines/informations/utils/` and its permissions `daily-site-requisitions`.
  An edit re-prices the line (`DailySiteLine.amountFor` mirrors the server's rule), and bulk delete is
  all or nothing, at most 500 lines. The export covers the day and project, not the header type or
  search. Tests: `test/widgets/daily_site_requisition_test.dart` over `daily_site_fixtures.dart`.
- **Requisition Summarizer** (`RequisitionSummarizerScreen`) is the day's *top sheet*: one written
  summary per project. The drawer entry is `requisition-summarizer`; everything on the page is
  `top-sheet` (`create` generates, and is also what the run's status endpoint asks for). Projects not
  yet summarized are only counted (`unsummarized_count`), never listed.
- **Generating is a background run that is polled** (`summarize/`, then `summarize-status/`): 1.5s
  while it moves, backing off to 5s, paused while the app is in the background, dropped when the page
  closes or the day changes. Read `state` and `is_running`; `status` only says PENDING or SUCCESS.
  A hand-edited summary survives every date-wide run, so replacing one means naming it in
  `header_ids` (the app asks first).
- Insights are a sheet behind an app-bar icon (`SummarizerInsightsModal`). The two pages link to each
  other with the day as the route argument (`openOn`). `SheetExportModal` and `RequisitionDayBar` are
  shared by both. Tests: `test/widgets/requisition_summarizer_test.dart` over
  `summarizer_fixtures.dart`; a running progress bar never settles, so those pump by hand.
- **Linked documents:** the Purchase Orders tab's order cards open the order (`purchase-order:view`) and its
  "Raised for Purchase" cards the raised requisition (`raised-requisitions-for-purchase:view`); raising for a PO (list
  card or lines tab) goes on to the raised requisition when the server answers its `id`, as the web does
  (`lastRaisedId` on the providers; the repository's `raiseForPo` answers that id).
- **Requisition Reports** is the shared catalogue flow on the ERP (`requisition_reports_screen.dart`,
  see "Reports catalogue and report screens").
- Not exercised against a live backend.

### Asset setup (`lib/screens/assetManagement/`: Categories, Sub Categories, Signatories)

- Categories and sub categories are one list view and one details page; `AssetClassKind` (in
  `asset_setup_repository.dart`) holds what differs. Providers are owned by their screens.
- Field rules come back with the field's **label**, not its key, and the level as either
  "Required" or `REQUIRED`.
- The two create calls name the company differently: `company` for a category, `company_id` for a
  sub category. A sub category never changes category.
- An approval chain cannot skip a level, so a new level takes the next number and only the last
  one can be deleted. The permission is `asset-subcategory-signatory`.
- Utils follow the ERP flag contract and tolerate the old bare arrays.
- Details: each tab is its own `Scaffold`; Overview has the edit / history / delete FAB, Field Rules
  and Sub Categories a create FAB. Empty states are centred. Signatories picks the sub category in
  the filter drawer and names it in the app bar subtitle.
- Tests: `test/widgets/asset_setup_test.dart` with `test/helpers/asset_setup_fixtures.dart`.
- Not exercised against a live backend.

### Shared ERP kit (`lib/widgets/erp/`, `providers/common/`, `repositories/common/`, `models/common/`)

What every ERP-microservice module (assets, procurement, and the ones still to come) builds its pages from. **Nothing
here is named for, or lives in, a module**: a class used by more than one feature belongs here under a generic name,
and a module's own folder keeps only what is about that module.

| Piece | Where | What it is |
|---|---|---|
| `ErpApiRepository`, `ErpPage<T>` | `repositories/common/erp_api_repository.dart` | The base of every ERP repository: `getJson` / `postJson` / `putJson` / `patchJson` / `deleteAt`, `fetchStatic`, `fetchUtilsPage` (reads the bare array of an ERP without the utils refactor too) and `fetchHistory`. `ErpPage.raw` is the whole list response, for totals and `statistics`. |
| `ErpFeatureProvider`, `ErpCompanyProvider`, `erpErrorText` | `providers/common/erp_feature_provider.dart` | Permission check, `can(...)`, `save(...)` and the user's company from the utils' `companies`. |
| `ErpPagedListProvider<T>` | `providers/common/erp_paged_list_provider.dart` | A company's paged list with search and filters over a `PagedList`; a subclass gives `fetchPage`, `idOf`, `loadOptions`, and may use `onPageLoaded` for totals. |
| `ErpPicker<T>`, `ErpOptionSource`, `erpLocationOption`, `erpEmployeeOption` | `providers/common/erp_pickers.dart` | A server-paged, server-searched dropdown over a utils list. A module's option set extends `ErpOptionSource` (assets: `AssetOptions`; procurement: `RaisedRequisitionOptions`). |
| `ErpStatic`, `ErpOption`, `ErpEmployee` | `models/common/erp_utils_models.dart` | The `static=true` answer: companies and **every** `key -> label` map under its own key (`choice(key)`, `statuses` = `status` or the first `*_status`). A module names the lists it reads with an extension (`AssetChoices` in `asset_choices.dart`). |
| `erpText`, `erpInt`, `erpRowsOf`, ... | `models/common/erp_json.dart` | Tolerant JSON reads for the ERP's habits (ids as numbers or text, decimals as strings, bare or `results` lists). |
| `ErpPagedListView<T, P>` | `widgets/erp/erp_paged_list_view.dart` | The list page: app bar with search and `appBarActions` (`searchHint: null` for a list the server cannot search: no box, and the filters button moves to the app bar), filter drawer, cards on an `InfiniteScroll`, FAB `actions`, an optional `header`. `appBarActions` are `DetailsBarAction`s (more than three fold into one menu); `selection` returns an `ErpListSelection` while rows are ticked, and the shell then shows the count as the title, the `SelectionModeBar` under the search and a `BulkActionBar`. Cards go in a `SelectableListItem` with a vertical-only `margin`. |
| `ErpRecordPage`, `ErpTabbedRecordPage`, `erpRecordGuard` | `widgets/erp/erp_record_page.dart`, `erp_tabbed_record_page.dart` | A details page of cards, or of tabs (`ErpRecordTab`: title, icon, sliver, **its own FAB**, and optionally a `header` that stays above the scroll, such as a search field, and a `paged` list to read further; laid out by `CollapsingTabsView`); both wait for the permission check and the record. `ErpTextCard`, `erpCardMargin`, `erpChipValue`, `erpOrDash` build its cards. |
| `ErpFormSheet`, `showErpSheet`, `ErpPickerField`, `ErpChoiceField`, `ErpSegmentedField` (always one of a few), `ErpDateField` | `widgets/erp/erp_widgets.dart`, `erp_date_field.dart` | Bottom-sheet forms and their fields. |
| `ErpTabbedFormSheet`, `ErpFormTab` | `widgets/erp/erp_tabbed_form_sheet.dart` | A large form over tabs, as tall as the window allows from the first frame; the caller owns the `TabController` (to jump to the tab a refusal is about), tab bodies are kept alive, a `summary` sits above the submit button. |
| `RichTextEditor`, `RichTextController`, `RichTextView`, `RichDocument` | `widgets/rich_text/` | HTML text fields (terms, remarks, descriptions): editing with bold / italic / underline / strike / headings / quote / lists / links, and read-only display. `htmlForSaving` keeps the original HTML until edited. |
| `ErpCard`, `ErpAction`, `ErpMessage`, `ErpDetailTab`, `erpFab`, `showErpHistory`, `showAllErpHistory`, `confirmErpDelete`, `confirmErpAction` | `widgets/erp/erp_widgets.dart` | A `StandardListCard` with a popup menu, the empty / error message, a tab with its own FAB, one-or-expandable FAB, audit history sheets and confirmations. |
| `erpPagedRecordTab<T>` | `widgets/erp/erp_paged_record_tab.dart` | A details tab of rows read on scroll under its own pinned search box, with loading / empty / error states and an optional create button. |
| `erpActiveStatus`, `erpLinkValue`, `erpPageNotInApp`, `erpNameAndCodeOption` | `widgets/erp/erp_widgets.dart`, `erp_record_page.dart`, `providers/common/erp_pickers.dart` | The Active / Inactive chip, an `InfoRow` value that opens the record it names, the toast for a web page the app lacks, and a "Name (code)" utils option. |
| `InventoryItemCard`; `showCatalogueAnalytics`, `CatalogueAnalyticsReader` | `widgets/cards/inventory_item_card.dart`; `widgets/charts/catalogue_analytics_sheet.dart`, `repositories/common/catalogue_analytics_reader.dart` | An item's card, and the catalogue figures sheet with the repository mixin that reads them. |
| `ErpNoOptions` | `providers/common/erp_pickers.dart` | The option set of a list whose only filter is the company. |
| `ErpReportExport`, `ReportFileRepository`, `ReportFileFormat` | `providers/common/erp_report_export.dart`, `repositories/common/report_file_repository.dart` | Saving a module's `reports/{slug}/{pdf\|excel}/?company_id=` file to Downloads, with the toast either way. A refusal shows the server's words; a file the device cannot save says "Failed to export the report". |
| `erpExportAction`, `erpBulkAction` | `widgets/erp/erp_list_tools.dart` | The "Export" (PDF / Excel) and "Bulk" (Bulk Upload / Upload History) app-bar actions of an ERP master's list; put them in `appBarActions`. |
| `BulkUploadRepository`, `BulkUploadEndpoints`, `BulkUploadProvider`, `BulkUploadModal`, `BulkUploadHistoryModal` | `repositories/common/bulk_upload_repository.dart`, `providers/common/bulk_upload_providers.dart`, `widgets/bulk_upload/` | The job-based bulk upload of **both** backends (not ERP-only). An ERP feature subclasses the repository with its own endpoints, a `filePrefix` (what the template and error report are named) and `backend: BackendSource.erp`; `companyId` is an `Object` (HRM int, ERP UUID). |
| `HttpRepositoryBase`, `RepositoryDownloads` | `repositories/common/http_repository_base.dart` | The HTTP plumbing under the employee, bulk and report repositories: JSON and multipart calls that throw the server's message, and `download(...)`. |
| `erpDate`, `erpDateTime`, `erpMoney`, `erpQuantity`, `erpAmount`, `erpApiDate`, `erpCount`, `erpChoiceLabel` | `widgets/erp/erp_widgets.dart` | The ERP formatters. |

**A details page with tabs collapses its app bar**: scrolling a tab down leaves only the tab headers, as on Salary
Advance details. Use `CollapsingTabsView` (`widgets/general/collapsing_tabs_view.dart`, a `NestedScrollView`) or, for an
ERP record, `ErpTabbedRecordPage`. Not `PermissionTabsView`, which keeps its header fixed on purpose for the permission
editors. Each tab scrolls without a controller of its own, or the header will not move with it, and the wrapping
`SafeArea` has `top: false`. Test it with `expectAppBarCollapsesOnEveryTab` (`test/helpers/collapsing_header.dart`).

A summary of a list goes in a **modal opened by an app-bar icon** (`appBarActions`), built from `AnalyticsKpiTile`s in a
`KpiGrid`, not above the list.

### Assets (`lib/screens/assetManagement/asset_screen.dart`, `asset_details_screen.dart`)

- Every asset repository extends `ErpApiRepository`, the shared ERP kit (see "Shared ERP kit" below). `AssetOptions`
  (`asset_options.dart`) is the asset pages' set of `ErpPicker` dropdowns; reuse it for other asset pages.
- Which fields a form or details page shows comes from field rules: the sub category's own plus the
  ones inherited from the category (the category's win). Rules name fields by label;
  `assetFieldLabels` maps them to the keys the API takes.
- Edit sends only changed fields. `assetStatusMoves` mirrors the server's allowed status changes.
- The server decides `can_edit` / `can_delete`; the buttons need that and the permission.
- Backend bug (not fixed in the app): ERP `update_asset` checks the class's `status` instead of the
  asset's, so every edit is refused until it is fixed there.
- Tests: `test/widgets/asset_test.dart` with `test/helpers/asset_fixtures.dart`.
- Meter readings, fuel logs, work logs and maintenance plans are rebuilt too: see "Asset Logs" below.
  Not exercised against a live backend.

### Asset Requests (`asset_request_screens.dart`, `asset_request_details_screen.dart`)

- My and All are one list and one details page; `AssetRequestScope` (in
  `asset_request_repository.dart`) holds what differs: permission, routes, utils endpoint.
- A new paged list with search and a filter drawer: extend `ErpPagedListProvider` and build it with
  `ErpPagedListView`. The provider holds a `PagedList` (`list`); a subclass implements `fetchPage(…, required CancelToken cancel)`
  (pass it to the repository) and `idOf(row)`, and the view is an `InfiniteScroll` over the cards with no page bar. A details page that is one column of cards: `ErpRecordPage`.
- The requester writes, submits and resubmits (the server's `can_*` flags plus the permission), and
  sees the signatories read-only. Approving happens on the All page (`SignatoryTaskType.assetrequest`).
- An approved request is "Waiting for Stock" until an asset is assigned. Removing an assignment posts
  the **assignment's** id to the `asset-request` route.
- The backend ignores a requester filter on the All list, so the app does not offer one.
- Backend bug: submit and resubmit look up a hard-coded line manager (`TCL10095`).
- Tests: `test/widgets/asset_request_test.dart`. Not exercised against a live backend.

### Asset Assignments (`asset_assignment_screen.dart`, `asset_assignment_details_screen.dart`)

- List, details, create, edit and remove, on `ErpPagedListView` and `ErpRecordPage`. Remove is a
  `PATCH` that ends the assignment today and frees the asset.
- An edit can change dates, location, project, condition and notes, not the asset or the operator
  (the server ignores them).
- The record names its location without an id, so the edit form shows the name as the placeholder and
  sends `location` only when another is picked. It also does not name its company: the edit form takes
  the asset's company, else the user's own.
- No asset filter: the utils' asset list holds only unassigned assets. Search covers asset name/code.
- Backend bug: the history of an assignment made without a request fails (it reads the requester
  unchecked).
- Tests: `test/widgets/asset_assignment_test.dart`. Not exercised against a live backend.

### Asset Return Requests (`asset_return_screens.dart`, `asset_return_details_screen.dart`)

- Same shape as Asset Requests: `AssetReturnScope` splits My and All.
- The requester sends one for an asset they hold, either from the My list (category, then sub
  category, then asset: the utils needs both ids) or with "Return Asset" on their asset request,
  which has the asset already chosen. Edit and delete only while pending.
- Approval is on the All page (`SignatoryTaskType.assetreturnrequest`); the server then removes the
  assignment and frees the asset.
- The All page's permission is `asset-return-request` while the web calls the page
  `all-asset-return-requests`; the catalog entry lists both as web segments.
- Backend bugs: a single record's history always fails (it filters on a `company` field the model
  does not have), and the approve/reject notification links to the asset request page.
- Tests: `test/widgets/asset_return_test.dart`. Not exercised against a live backend.

### Asset Logs: Meter Readings, Fuel Logs, Work Logs, Maintenance Plans (`asset_{meter_reading,fuel_log,work_log,maintenance_plan}_screen.dart` and `_details_screen.dart`)

- Four company-scoped record pages on one small kit. `asset_log_providers.dart` has `AssetLogListProvider<T>` /
  `AssetLogDetailsProvider<T>` (permissions, delete, update, load) and `AssetLogOptions` (the `assets` picker, whose rows
  key the asset as `id`, unlike the Assets page); `utils/asset_log_details_view.dart` is the whole details page
  (`ErpRecordPage` plus an `ExpandableFab` of history / edit / delete) and takes only the cards, the history endpoint
  and the form; `utils/asset_log_form.dart` has the refuse toast, number and time fields and `showAssetLogCreate`;
  `utils/asset_log_totals.dart` is the totals card above the Fuel and Work lists.
- Lists use `ErpCard` (`StandardListCard`): asset code as the tag, asset name as the title, meter / fuel type or
  Active-Inactive as the status chip, the rest as details. No created/updated footer: none of the four web tables has
  that column. `ErpPagedListView` gained a `header` slot and `ErpPagedListProvider` an `onPageLoaded` hook
  (`ErpPage.raw` is the whole response) for the totals the Fuel (`grand_total_cost` / `filtered_total_cost`) and
  Work (`grand_total_run_hours` / `filtered_total_run_hours`) lists send; the filtered figure shows only while filters
  are set.
- Create sends the asset and the fields; edit sends only what changed and never the asset. A meter reading or fuel log
  a work log uses cannot be deleted (`can_delete`); work logs and plans carry no such flag.
- Work log: the form first needs the asset, then offers that asset's meter readings and fuel logs
  (`fetchReadings`: the work log utils with `asset_id`, `asset_meter_reading=true`, `asset_fuel_log=true`, which come back
  as bare lists, not pages). Both are required, as on the web. Run hours are computed by the server (past midnight when
  the end is not after the start); the form previews them. The details page needs `companyId` to list readings on edit
  (the record does not carry it), so the list passes `{id, companyId}` as the route argument; opened by id alone
  (deep link), edit keeps the readings and hides the project / cost centre / operator pickers.
- Maintenance plan: exactly one of interval days or hours (a `CupertinoSlidingSegmentedControl` picks which; switching on
  edit sends both keys, the unused one as null). The list has no `status`, so its chip is Active / Inactive and the
  filters offer status and active state; the details page shows the computed status (On Track / Due / Overdue /
  Inactive). The status choices come from `asset_maintainance_plan_status` (the server's typo).
- Fuel log: supplier and slip number are required (web parity; the API treats the supplier as optional); the form shows
  quantity x rate as the total, which the server recomputes.
- Backend: the create endpoints save before checking the company permission (rolled back by the transaction, so
  harmless); the maintenance-plan and meter routes spell "maintainance" / "meter-log".
- Tests: `test/widgets/asset_log_test.dart` with `test/helpers/asset_log_fixtures.dart` (`FakeAssetLogApi`). Not
  exercised against a live backend.

### Procurement Management (`lib/screens/procurementManagement/`)

Started 2026-12-20 against ERP-API `sakib2186_utils_refactor` (contract) and the web's
`procurement-management/` pages on HRM-SITE's branch of the same name (behaviour, and the ERP repo's
`.documentation/procurement/frontend/` notes). **Raised Requisitions For Purchase**, **Request For
Quotation**, **Supplier Quotation**, **Comparative Statement**, **Purchase Order**, **Terms & Conditions**, **Procurement Accounting Config**, **Vendor Bill**, **Vendor Adjustment** and **Procurement Reports** are
built. The inventory pages are a module of their own: see "Inventory Management" below.

#### Raised Requisitions For Purchase

- Group key `procurement-management`; routes `/procurement-management/<feature>` (constants
  `AppRoutes.raisedRequisitions` / `raisedRequisitionDetails`). Permission feature
  `raised-requisitions-for-purchase` (`PermissionFeature.raisedRequisitionsForPurchase`).
- Built on the shared ERP kit (above): `RaisedRequisitionRepository` is an `ErpApiRepository`, the list an
  `ErpPagedListProvider` / `ErpPagedListView`, the details an `ErpTabbedRecordPage`, the sheets `ErpFormSheet`. Only
  `raisedStatusColor`, the raise / remarks / summary modals and the models are procurement's own.
- Utils: `procurement/utils/requisition-raised-for-po/utils/` (`static`, `requisitions`, `requisitions_search`,
  `requisition_lines` + `requisition_id`). The status choices come as `raised_for_po_status`, which
  `ErpStatic.statuses` reads. The utils are gated by the raise pages **and** `requisition-list` view.
- The list's `statistics` (`total_count`, `status_breakdown`) arrive with every page and describe the filtered set. They
  are **not** above the list: an app-bar icon (`Raised Requisition Summary`) opens `RaisedSummarySheet`, one
  `AnalyticsKpiTile` for the total and one per status. Tapping a status closes the sheet and sets the `status` filter
  (the web's stats card does the same); the chosen tile is `isSelected`, and tapping it again lifts the filter. The list
  serializer has no `can_*` flags: only a `PENDING` row offers Delete.
- The details page has two tabs: **Overview** (overview, requisition and remarks cards; the history / edit-remarks /
  delete FAB) and **Raised Line Items** (one `ErpCard` per item as in any list, the total in a card after the last one;
  the history FAB only).
- **Raising** (`RaiseRequisitionModal`): approved requisition, entire or selected items (lines come from the utils'
  `requisition_lines`, zero-quantity ones are dropped as the server skips them), remarks. The server **merges** into the
  requisition's open raise when there is one (a line can be raised once), so the app opens whatever record comes back
  and says "Raised as RFP-0009" with the server's skipped-lines note in the same toast.
- Only a `PENDING` raise can be edited or deleted (`can_edit` / `can_delete` plus the permission). The app edits the
  **remarks only**, as the web does; the API also takes `line_item_ids` to change the selection (non-empty), unbuilt.
- No signatory chain and no cancel endpoint: it is a master record, not an approval document.
- History: the record's is `status-history/` (the usual `history` list plus a `status_timeline`, which the app does not
  show separately), the model's `get-requisition-raised-for-po-model-history/`.
- **Raise RFQ** is on a `PENDING` raise's page (`request-for-quotation:create`), with the raise fixed; it opens the new
  RFQ. Purchase Order's *From Raised PO* create mode picks a raise; the raise's page has no shortcut to it.
- A page another page opens takes `ErpRecordArgs` (`lib/routes/erp_record_args.dart`): the record's id and, when the
  opener knows it, the company. A bare id still works (deep links).
- Tests, at the level of the other features: `test/widgets/raised_requisition_test.dart` with
  `test/helpers/raised_requisition_fixtures.dart` (`FakeRaisedApi`, `openRaisedPage`);
  `test/repositories/procurement/raised_requisition_repository_test.dart` (every endpoint's request and answer);
  `test/providers/world/raised_requisition_providers_test.dart` (sample data and a failing server); the models in
  `server_answers_with_missing_fields_test.dart`; the two pages in `pages_golden_test.dart`; the routes in
  `route_arguments.dart`; and the endpoints in `test/fixtures/sample_backend.json` and `test/contract/app_endpoints.json`
  (merged by hand: a full rebuild of those files rewrites every other feature's entries). Not exercised against a live
  backend.

#### Request For Quotation

- Route `/procurement-management/request-for-quotation`; permission feature `request-for-quotation` (`view`, `create`,
  `update`, `publish`, `cancel`, `audit-view`, `audit-view-model`). Statuses `DRAFT` → `PUBLISHED` / `CANCELLED`.
- Endpoints `procurement/rfq/rfqs/…` and `procurement/rfq/rfq-line-items/…`; utils `procurement/utils/rfq/utils/`
  (`suppliers`, `raised_requisitions_for_po`, `purchase_orders`, `terms_and_conditions`; static `companies`, `status`)
  and `procurement/utils/rfq/capable-vendors/` (`raised_for_po_id`, `po_id` or `rfq_id`). A supplier is a vendor: the
  ids are the same. The detail answer is wrapped in `data`.
- **The flow is the web's** (HRM-SITE `sakib2186_utils_refactor` at `1cdc5702b`, ERP-API same branch at `eefbde91`),
  including the parts the server currently fails on; see "Waiting on fixes" below.
- **Creating:** a creation mode first ("Request from Raised Requisitions for PO" / "Request from Purchase Orders"),
  nothing else until one is chosen, and changing it starts the form again. A purchase order also needs a terms template
  and the date the items are required. "Auto-populate line items from source" is on by default. From a raise's page
  the mode and the raise are fixed.
- **Suppliers** (`RfqSupplierField`): the capable-vendors ranking, each with the items it covers. A new RFQ has the
  switch that leaves out those covering none, and warns when ranking fails; editing has neither, as on the web. Either
  way the utils' plain list stands in.
- A draft edits its suppliers, deadline, delivery location and notes (and, for a purchase order, the terms and item
  date), and each line's quantity and description. Saving asks first (`ErpFormSheet.confirmSaveOf`, before the form is
  checked, the web's order), as does the raise's remarks edit. Publish and Cancel are confirmed.
- Each supplier with a quotation leads to it (`supplier_quotation_pk`, `supplier-quotation:view`), and the page
  counts those submitted ("1 of 2"). The web's purchase order page also has Raise RFQ (`can_raise_for_rfq`) and
  links to quotations: add both with that page.

##### Waiting on fixes (review the ERP and web commits, then sync)

None of these has handling on the web beyond showing what the server says, and the app does the same unless noted.

- **RFQs for a purchase order:** the list filters by the raise's company, so they never appear in it (nor under the
  Purchase Order filter), and the details endpoint fails on them (`requisition_no` reads the missing raise). Creating
  one succeeds, then its page shows the server's error with Retry.
- **`po_no` is not sent** by the RFQ serializers, so an RFQ for a purchase order shows "—" for it.
- **Pending raises are missing from the raise picker** (`raised_requisitions_for_po` lists `RFQ`, `PO_CREATED`,
  `PO_APPROVED`), though raising accepts them; the picker also offers ones it refuses. *Temporary, app only:* a note
  under the picker saying a pending raise gets its first RFQ from its own page (`RaiseRfqModal._source`, with the
  comment on `RfqOptions.raisedRequisitions`). Remove both once the list has pending raises.
- **Unticking auto-populate** makes an RFQ without lines that cannot be published from the web or the app: neither
  offers adding a line, though the server has `rfq-line-items/create/`. Publish shows the server's refusal.

- Tests: `test/widgets/rfq_test.dart` with `test/helpers/rfq_fixtures.dart` (`FakeRfqApi`, opened through
  `openRaisedPage`), `test/repositories/procurement/rfq_repository_test.dart`,
  `test/providers/world/rfq_providers_test.dart`, `integration_test/flows/rfq_flow.dart`, and the shared lists as
  above. Not exercised against a live backend.

#### Supplier Quotation

- Route `/procurement-management/supplier-quotation`; permission feature `supplier-quotation` (`view`, `update`,
  `submit`, `cancel`, `audit-view`, `audit-view-model`). Statuses `PENDING` → `VIEWED` → `SUBMITTED` / `CANCELLED`.
- **None is created here:** the server makes one for each supplier of an RFQ. Reading a `PENDING` one marks it
  `VIEWED`, so the list is read again on coming back.
- Endpoints `procurement/rfq/supplier-quotations/…` and `procurement/rfq/supplier-quotation-line-items/…`; utils
  `procurement/utils/supplier-quotation/utils/` (`suppliers`, `rfqs`; static `companies`, `status`) and
  `procurement/utils/supplier-quotation-line-item/utils/` (`rfq_lines` + `rfq_id` + `supplier_quotation_id`: the items
  with no price yet). The detail answer is wrapped in `data`.
- **The flow is the web's** (same commits as the RFQ above). List filters: status, RFQ, supplier, created from / until.
- The details page has **Overview** (overview, taxes & discount, record and notes cards; history / edit / submit /
  cancel FAB) and **Line Items** (one `ErpCard` per item, totals in a card after them; history / add FAB).
- While `PENDING` or `VIEWED`: VAT %, AIT % and discount on the whole quotation (asks before saving), and each item's
  unit price, VAT %, AIT %, discount and notes (add, edit, delete). As on the web, `update` shows all of these.
- **Submit** shows on the server's `can_submit`; it refuses until the RFQ is published and every item is priced, and
  its message is what the user sees. **Cancel** shows on `can_cancel`.
- A line's total is quantity × price + VAT − AIT − discount, both rates on quantity × price, which is what the server
  stores. The web's two previews differ from it (one adds AIT, the other takes it on price + VAT); the app's preview
  (`QuotationPrices.total`) does not copy them.
- `ErpRecordCompany` (`providers/common/`) finds the company a record's forms pick from; the raise and RFQ pages use
  it too.

##### Waiting on fixes (review the ERP and web commits, then sync)

The web shows what the server says and nothing more, and so does the app. Checked 2026-12-21: the server faults,
here and under the RFQ, are also in ERP-API `production` (`03eef56e`), which the refactor branch contains. The web's
`staging` (`11fbf684d`) has rebuilt these pages, with the same buttons and the same two previews; review it at the
next sync.

- **`can_cancel` is backwards:** it is true only for a quotation already cancelled. So an open one offers no Cancel,
  and a cancelled one offers it and is refused ("Quotation is already cancelled.").
- **The header discount is not saved:** `update/` takes `discount` into `grand_total` but leaves `discount_amount`, so
  the page goes on showing the old figure. Changing any item afterwards recomputes the totals from the items, dropping
  the header's VAT, AIT and discount from them.
- **Quotations for a purchase order's RFQ** are filtered out with their RFQ (see above): not listed, and their items
  cannot be priced.
- **Permissions differ:** adding and deleting an item need `create` and `delete` on the server, while both web and app
  show them on `update`.
- **No company check** on `update/`, `submit/`, `cancel/` and the line item `update/` and `delete/`: they fetch by id
  alone, so a user with the permission can change another company's quotation. A backend matter; nothing to do here.

- Tests: `test/widgets/supplier_quotation_test.dart` with `test/helpers/supplier_quotation_fixtures.dart`
  (`FakeQuotationApi`), `test/repositories/procurement/supplier_quotation_repository_test.dart`,
  `test/providers/world/supplier_quotation_providers_test.dart`,
  `integration_test/flows/supplier_quotation_flow.dart`, and the shared lists as above. Not exercised against a live
  backend.

#### Comparative Statement

Built 2026-12-22 against ERP-API `sakib2186_utils_refactor` (`eefbde91`) and HRM-SITE's `1cdc5702b` (`refact:
procurement`); nothing newer upstream then. The server calls it a *comparison* (`SupplierQuotationComparison`).

- Route `/procurement-management/comparative-statement` (`AppRoutes.comparativeStatements` / `comparativeStatementDetails`);
  permission feature `comparative-statement` (`view`, `create`, `update`, `submit`, `cancel`, `export`, `audit-view`,
  `audit-view-model`; `approve` and `reject` exist but belong to the signatories). Statuses `DRAFT` →
  `PENDING_APPROVAL` → `APPROVED`, or `REJECTED` / `CANCELLED`.
- Endpoints `procurement/rfq/comparisons/…` (`fetch`, `{id}/detail`, `create`, `{id}/award-line`,
  `{id}/award-all-to-supplier`, `{id}/submit`, `{id}/re-draft`, `{id}/cancel`, `{id}/get-comparision-history`,
  `get-comparision-model-history`); utils `procurement/utils/comparision-cs/utils/` (static `companies`, `status`;
  paged `request_for_quotations` = the published RFQs; paged `supplier_quotations` with `rfq_id` = that RFQ's *submitted*
  quotations); PDF `procurement/reports/comparative-statement-export/pdf/?comparison_id=` (permission `export`).
  The detail answer is wrapped in `data`.
- **List** (`ComparativeStatementScreen`): filters status, RFQ, created from / until; search on number, RFQ number and
  status. **Create** (app-bar `+`, `create`) is a sheet: the RFQ, the quotations to compare (a multi-select over that RFQ's
  submitted quotations, empty until the RFQ is chosen, restarted when it changes), recommendation notes. Its refusals are
  the web's words ("RFQ selection is required", "Please select at least one supplier quotation to compare."). Creating
  opens the new statement, as on the web. `ComparativeStatementOptions.rfqId` is what the quotations picker asks for.
- **Details** (`ComparativeStatementDetailsScreen`, three tabs, app bar folds away): **Overview** (overview with links to
  the RFQ and requisition, awards and each supplier's total, record, notes, rejection reason; history / submit /
  return-to-draft / cancel FAB), **Comparison** (one `ErpCard` per RFQ item: a row per supplier with unit price and total,
  marked *Lowest* and *Awarded*; the status chip says who has it or *Unawarded*; the card's menu gives *Award to
  <supplier>* for every supplier that priced it and *Remove Award*; *Award All Items* FAB) and **Quotations** (grand
  total of each). The web draws a table with a supplier column each; the app has cards, since a phone cannot hold that
  table. *Lowest* is the web's rule: the smallest unit price above zero, the first of equal ones
  (`ComparisonLine.lowestSupplierId`).
- **Awarding** needs `update` and a `DRAFT`. Each award asks for notes in a sheet; removing one asks to confirm. The
  body is `{rfq_line_item_id, supplier_quotation_line_id, award_notes}` (ids sent as numbers; `null` takes the award back)
  and `{supplier_quotation_id, award_notes}` for all. The backend view's docstring says `awarded_quotation_line_id`;
  the code, and the web, use `supplier_quotation_line_id`.
- **Submit** shows on `submit` and the server's `can_submit`. The server only needs one item awarded; **approval** needs
  all, so the confirm says how many items have no award. **Approving and rejecting is the signatories'**: the Signatories
  icon opens the shared modal (`SignatoryDetailsSection.erp`, `SignatoryTaskType.supplierquotationcomparison`, the ERP
  content-type model name the web uses), and the buttons are the server's call. A decision refetches the details.
  Approval makes the purchase orders; their numbers show under *Purchase Orders* on the overview.
- **Return To Draft** (`create` + `can_re_draft`, a rejected statement) and **Cancel** (`cancel`, a draft or one awaiting
  approval) are in the app but **not on the web**, whose header never offers them (it reads `can_resubmit`, which the
  server does not send; the field is `can_re_submit`), leaving a rejected statement with no way back. The ERP's frontend
  notes ask for both buttons. Remove them if the web's flow is meant to be final.
- **Export PDF** is an app-bar icon (`export`), through `DownloadManager`.
- `ErpApiRepository.absoluteUrl` (shared kit) builds a download URL; `erpSignatoryLayers` (`signatory_details_model.dart`)
  reads an ERP record's layer map.

##### Waiting on fixes (review the ERP and web commits, then sync)

Checked 2026-12-22: each fault below is in ERP-API `production` (`03eef56e`) as well as the refactor branch.

- **A second statement for an RFQ answers with a server error, not a message:** `create/` looks at the latest PO of the
  RFQ to see whether the active statement may be replaced, and with an active statement and no PO yet it reads
  `.status` of `None`, outside its `try`. The user sees the failure toast.
- **Award notes are dropped:** both award calls accept `award_notes` (the web sends it, so does the app) and neither
  stores it; `award_notes` on the award serializer is always empty.
- **A partly awarded statement can be submitted**, and the last signatory's approval then fails: `post_approval_logic` →
  `_generate_pos_from_cs` reads the quotation of an award that has none. Only the direct `approve/` endpoint (not used)
  checks first. The app warns before submitting; it does not block, as the web does not.
- **No signatory engine for the company:** `submit/` does `ERPSignatoryEngine.objects.get(...)` and so fails with a server
  error when the company has none configured.
- **The signatory rejection** (`post_rejection_logic`) saves no `rejection_reason` and no `rejected_by`, so the overview's
  *Rejection Reason* is empty for a statement a signatory rejected.
- **PO links:** each generated order's number in *View Purchase Orders* opens the order's page (`purchase-order:view`;
  without it the numbers are plain text).

- Tests: `test/widgets/comparative_statement_test.dart` with `test/helpers/comparative_statement_fixtures.dart`
  (`FakeComparisonApi`), `test/repositories/procurement/comparative_statement_repository_test.dart`,
  `test/providers/world/comparative_statement_providers_test.dart` (the PDF export is left to the widget tests: the real
  `DownloadManager` would download), `integration_test/flows/comparative_statement_flow.dart`, and the shared lists as
  above. Not exercised against a live backend.

#### Purchase Order

Built 2026-12-22 against ERP-API `sakib2186_utils_refactor` (`eefbde91`, production `03eef56e`) and HRM-SITE's
`1cdc5702b`, with the features the staging branch (`11fbf684d`) added (assign supplier). It is the page the other
four feed: a statement's approval makes orders, a raised requisition or an RFQ can start one, and an order can start an
RFQ.

- Route `/procurement-management/purchase-order` (`AppRoutes.purchaseOrders` / `purchaseOrderDetails`, `ErpRecordArgs`);
  permission feature `purchase-order` (`view`, `create`, `update`, `submit`, `resubmit`, `cancel`, `export`,
  `excel_export`, `audit-view`, `audit-view-model`; approval belongs to the signatories). Statuses `DRAFT` →
  `PENDING_APPROVAL` → `APPROVED`, or `REJECTED` / `CANCELLED`, plus the receiving statuses the server moves on.
- Endpoints `procurement/purchase-order/purchase-orders/…` (`fetch`, `{id}/detail` wrapped in `data`, `create`,
  `{id}/update` PATCH, `{id}/submit`, `{id}/assign-supplier`, `{id}/cancel`, `{id}/status-history`,
  `{id}/get-po-history`, `get-po-model-history`), lines `procurement/purchase-order/line-items/…` (`create`,
  `bulk-create`, `{id}/update`, `{id}/delete`, and their histories); utils `procurement/utils/po/utils/` (static
  `purchase_order_status`, `po_creation_type`; paged `suppliers`, `rfq`, `raised_for_po`, `requisitions`, `currencies`,
  `employees`, `terms_and_conditions`, `items` (search param `item_search`, hence `searchParam` on `ErpOptionSource`),
  `uom`; `requisition_lines=true` answers the source lines); PDF / Excel
  `procurement/reports/purchase-order-export/{pdf,excel}/?po_id=` (permissions `export` / `excel_export`).
- **List** (`PurchaseOrderScreen`): filters status, supplier, RFQ, raised requisition, creation mode, created from /
  until; the card's tag is the PO number, the title the supplier ("Paid by …" for an employee-paid order, "No supplier
  yet" for an order waiting for one). **Create** (app-bar `+`) is a full-height tabbed sheet
  (`ErpTabbedFormSheet`, `widgets/erp/erp_tabbed_form_sheet.dart`: it takes the height the window allows from the first
  frame, so it never jumps; the caller owns the `TabController` and a refused form moves to the tab that holds the
  problem) in three modes - *Direct Purchase*, *From Requisition*, *From Raised PO* - the web's. Tabs: **Details**
  (mode, source, *Who pays the shops?*, supplier or buyer, delivery, currencies, default VAT / AIT, recovery, remarks),
  **Terms & Conditions** (template + the rich text editor), **Shop Bills** (only for employee-paid), **Line Items**,
  **Adjustments**, **Summary** (the waterfall); "How the total is built" is a dialog from a header button, and the
  bottom bar always shows the net payable (or "Settle with X"). A mode that starts from a source fills the lines from it
  (`requisition_lines=true`) and each line can be dropped or have its quantity changed; a direct purchase starts empty.
  The supplier is required in every mode but employee-paid (the server insists; see below).
- **Employee-paid purchases** (direct mode, *Employee paid cash at local shops*): no supplier, no advance recovery, AIT
  fixed at 0 (switching back to a supplier does not restore it, as on the web); the buyer defaults to the signed-in
  employee (the server also defaults it); one or more **shop bills** (shop from the `suppliers` picker, challan / invoice
  number, date; *Shop not listed? Add it* posts `vendor-management/vendors/quick-create-local-shop/`), every line
  names the bill it was bought on (`shop_bill_ref`; on an existing order `challan_id`). The web has no UI to add, change
  or delete a bill on an existing order, so neither has the app (the endpoints are defined, `purchaseOrderShopBill*`).
  Text sizes of these screens come from `purchase_order_text.dart` (one step under the theme's scale).
- **Money is worked in whole thousandths** (`poRound`, `PoLineFigures.of`, `PoTotals.of`), half up, as the server does,
  so a line, a total and the preview agree to the last digit. Adjustments (freight, handling, insurance, additional
  discount, rebate, custom: *Add* or *Deduct*, with an *in item cost* switch) are `PoAdjustment`; `poAdjustmentProblems`
  is the web's refusals (a name, an amount above zero, deductions that would make the grand total or the stock cost
  negative). A line's own refusals are `PoLineDraft.problem`, in the web's words.
- **Details** (`PurchaseOrderDetailsScreen`, four tabs, app bar folds away): **Overview** (status, mode, supplier or
  who pays, the inter-company twin, links to the requisition and RFQ, dates, delivery, rates, shop bills, terms,
  remarks), **Line Items** (one card per line with its stock cost and stock unit cost, tax codes, the shop bill; tap a
  line for the receipt of its total and cost; a *Price History* action; a Totals card; a draft's cards have Edit /
  Delete / History, a draft from a requisition also lists *Not On This Order (N)*), **Financial Summary** (mismatch
  warning, stat tiles, *Where the money goes*, *Rates used on lines*, the waterfall) and **Analytics** (fulfilment once
  the order cannot be edited; budget variance, price intelligence with a Compare sheet, accounting - GRNs, vendor bills,
  payment progress -, employee settlement, material issues, stock transfers). The analytics panels load once, when the
  tab is first shown (`openAnalytics`), each on its own so one failing shows a Retry and leaves the others; they reload
  with the order afterwards. In the accounting panel a vendor bill opens its page (`vendor-bill:view`) and a voucher chip
opens the accounting voucher page (`voucher-management:view`, `openVoucher`); GRN numbers stay text (no inventory pages).
  FABs: Audit History, Status History (the server's status log), Edit, Assign Supplier, Raise RFQ, Submit / Resubmit,
  Cancel, *How Totals Work*; on Line Items *Include Requisition Lines* and *Add Line Item*.
  App bar: Signatories, Export PDF, Export Excel. "Open RFQ" needs `request-for-quotation:view` (`canOpenRfq`), "Open
  Requisition" the requisition list's `view`.
- **Editing the header** (`EditPurchaseOrderModal`, a draft or rejected order): terms, delivery, contact, currency and
  rate, default VAT / AIT, advance recovery, adjustments. Two switches apply the new default VAT / AIT to the lines
  already on the order (one request per line, `updateLineRates`; a failure is named in the toast, the header is already
  saved). **Lines** are added (one), included from the requisition (many, `bulk-create`), edited and deleted while the
  order is editable.
- **Including requisition lines** defaults each quantity to what is *left* (requisition quantity less what other orders
  took). The web defaults to the full quantity, which over-orders a requisition that is part way through; the user can
  still raise it.
- **Terms and conditions are HTML** on the server, shown and edited as such with the app's own rich text kit
  (`lib/widgets/rich_text/`, no package: the app uses `material_ui`, which third-party editors do not build against):
  `RichDocument` (reads and writes the Quill-style HTML - paragraphs, two heading levels, quotes, bullet / numbered
  lists, bold / italic / underline / strike, links; anything else is kept as its text), `RichTextController` (a
  `TextEditingController` that keeps the formats per character; `htmlForSaving` returns the **original HTML untouched**
  until the text is edited), `RichTextEditor` (toolbar + field, `label` / `isRequired` / `errorText`) and `RichTextView`
  (read-only). Reuse these for any HTML field (the Terms & Conditions feature, remarks...). `poTerms*` in the model are
  the old plain-text helpers, kept for their tests.
- **Assign Supplier** (`needsSupplier`: an order with no supplier that is not employee-paid) picks a supplier from the
  paged `suppliers` and posts `{supplier}`; it shows on `update`. **Submit / Resubmit / Cancel** are the status
  transitions, each confirmed; the server's `can_submit` / `can_resubmit` / `can_cancel` decide, with the permission.
  **Raise RFQ** opens the shared `showRaiseRfq` with the order fixed (`purchaseOrderId` / `purchaseOrderNo`: the mode picker
  hidden, the terms picker loaded at once) and opens the new RFQ.
- **Approving and rejecting is the signatories'** (`SignatoryDetailsSection.erp`, `SignatoryTaskType.purchaseorder`, the
  content-type model name `purchaseorder`); a decision refetches the details.
- **Not built:** the `violations[]` list a refused submit can answer (the web ignores it too; the app shows the
  message), and adding / changing / deleting a shop bill of an existing order (the web has no UI for it either).
- Shared kit changes: `ErpApiRepository.fetchUtilsPage(searchParam:)` and `erpPicker(searchParam:)`;
  `ErpFeatureProvider.save(done:)` is optional; `PermissionFeature.purchaseOrder`; `ComparisonOrdersModal.onOpen`.

##### Waiting on fixes (review the ERP and web commits, then sync)

Checked 2026-12-22 against the production API (`03eef56e`).

- **The raised-requisition filter** (`raised_for_po` on the list) compares against `raise_no`, while the picker hands
  out the primary key, so choosing a raise filters to nothing. The app sends what the web sends.
- **Supplier is required on create in every mode but employee-paid**, even where the RFQ or the statement already names
  one; the web's form looks as though it were optional in *From Requisition*.
- **A line's server permission** is checked against a different feature from the order's own `update`, so a user who may
  edit the order can still be refused on a line. The app shows the toast the server sends.
- **Submitting needs a signatory engine** for the company, and so does assigning a supplier; with none the server
  answers 500.
- **`violations[]`** on a refused submit is never shown by the web; the app shows the message only.
- **Excluded lines** on the web start at the quantity *already ordered* where the app starts at the quantity *left*
  (see above): if the web is meant to be the rule, the default is `PoSourceLine.suggestedQuantity`.

- Tests: `test/widgets/purchase_order_test.dart` with `test/helpers/purchase_order_fixtures.dart`
  (`FakePurchaseOrderApi`), `test/repositories/procurement/purchase_order_repository_test.dart`,
  `test/models/purchase_order_models_test.dart` (the money, the adjustments, the terms),
  `test/models/purchase_order_analytics_models_test.dart` (budget, price history, accounting, stock, settlement, shop
  bills, cost allocation, inter-company), `test/widgets/rich_text_test.dart`,
  `test/widgets/erp_tabbed_form_sheet_test.dart`,
  `test/providers/world/purchase_order_providers_test.dart` (the exports are left to the widget tests: the real
  `DownloadManager` would download), `integration_test/flows/purchase_order_flow.dart`, and the shared lists as
  above. Not exercised against a live backend.

#### Terms & Conditions

Built 2026-12-23 against ERP-API `sakib2186_utils_refactor` (`eefbde91`) and HRM-SITE `1cdc5702b`
(`procurement-management/terms-and-conditions/`).

- Route `/procurement-management/terms-and-conditions` (`AppRoutes.termsAndConditions` / `termsAndConditionsDetails`,
  `ErpRecordArgs`); permission feature `terms-and-conditions` (`view`, `create`, `update`, `delete`, `audit-view`,
  `audit-view-model`). A plain master record: no status machine, no signatories.
- Endpoints `procurement/terms-and-conditions/…`: `utility-informations/` (`static=true` companies, `suppliers=true`
  paged and searched by `suppliers_search`, both need `company_id`), `list/` (`company_id`, `search` on title and text,
  `is_active`), `{id}/details/`, `create/` (POST, body takes `company`, not the doc's `company_id`), `{id}/update/`
  (PATCH), `{id}/delete/`, `{id}/history/`, `model-history/`.
- **List** (`TermsAndConditionsScreen`): company chosen as on every ERP list, search, a Status filter (Active /
  Inactive); a card is the title, an Active / Inactive chip, the company and the created line; menu: history, delete. FAB:
  all history, create. **Create** is `TermsFormModal` (title, the rich text editor, suppliers, active switch) and, as on
  the web, opens the new template afterwards.
- **Details** (`TermsAndConditionsDetailsScreen`, one column of cards: specifications, the text through `RichTextView`,
  assigned suppliers; FAB history / edit / delete). Edit is the same `TermsFormModal`, confirmed before saving, with a
  note that orders already made keep their own copy (a purchase order snapshots the text).
- The text is HTML, written and read with the shared rich text kit (`lib/widgets/rich_text/`); an unedited text goes
  back byte for byte (`htmlForSaving`). Both web forms refuse an empty title or an empty text (tags stripped): the app
  uses the web's words. `for_supplier` ids go as numbers when they look like numbers, as the web sends them.
- **Server behaviour to know:** an **inactive** template and a template's **supplier scoping** are not enforced: the PO
  form's `terms_and_conditions` list shows every template of the company, active or not, for any supplier (the ERP's own
  doc calls scoping advisory). Delete is refused by the server when a purchase order used the template (the message is
  shown); the doc suggests "set inactive" instead. The web's edit sends `company` too, which the update serializer
  ignores, so the app leaves it out.
- Kit: `TermsOptions` (suppliers picker), the form builds its own so the details page needs no company hint.
- Tests: `test/widgets/terms_and_conditions_test.dart` with `test/helpers/terms_fixtures.dart` (`FakeTermsApi`,
  `openTermsPage`), `test/repositories/procurement/terms_and_conditions_repository_test.dart`,
  `test/models/terms_and_conditions_models_test.dart` (and the missing-fields list),
  `test/providers/world/terms_and_conditions_providers_test.dart`, `integration_test/flows/terms_and_conditions_flow.dart`,
  the page goldens (12 images) and the sample backend / endpoint contract entries. Flow trap: an open expandable FAB
  puts a full-screen backdrop over the page (also over the app bar's back button), so close it with a tap beside it
  before tapping anything else. Not exercised against a live backend.

#### Procurement Accounting Config

- Permission feature `procurement-accounting-config`; route `AppRoutes.procurementAccountingConfig`; a sidebar page (no
  details route), built after Asset Signatory: `AppShell`, company in the end drawer's filter, `ErpCompanyProvider`.
- Tests: `test/widgets/procurement_accounting_config_test.dart` (45) with `test/helpers/procurement_config_fixtures.dart`
  (`FakeConfigApi`, `openConfigPage`, `withoutConfig()`, `noAccounting`, `configBroken`),
  `test/repositories/procurement/procurement_accounting_config_repository_test.dart`,
  `test/models/procurement_accounting_config_models_test.dart` (and the missing-fields list),
  `test/providers/world/procurement_accounting_config_providers_test.dart`,
  `integration_test/flows/procurement_accounting_config_flow.dart`, 6 page goldens, sample backend / endpoint contract.
  Not exercised against a live backend.
- **One record per company**, read by `get-config/?company_id=` and written by `set-config/` (creates or updates, always
  sends `company`). The grouped `set-procurement-config` / `-inventory-` / `-tax-` routes are not used, as the web.
- An unconfigured company answers **400** (the utils raise a validation error before the view's 404), so
  `fetchConfig` maps 400 and 404 to "not configured", as the web's `treat400AsEmpty`. The cost: a real 400 (no company
  access) reads as "not set up" too.
- Page: Configuration card (status, company, last update), AP & Purchase Accounts, Tax & VAT, Journals, Controls &
  Tolerances. Empty state has an Initialize button; FAB: View All History, Audit History, Edit / Initialize.
- **Sentinel:** a company with no base Accounting Configuration gets one fake account row `{id: '-1'}`. The options class
  strips it and sets `noAccountingConfig`; the page shows the warning card (link to Accounting Configuration) and the
  form refuses to save with the web's message.
- Sub-ledger card from `employee_purchase_account_subledger_ready` (true green / false red / null nothing).
- Form: 13 server-searched pickers, **one `ErpPicker` per field** (a search narrows the list it is made on), each loaded
  when its menu opens (`ErpPickerField.onOpen`, added for this). Ten required, three optional (cleared = `null`). Tolerance
  0 to 100, sent rounded **up** to three decimals on whole thousandths (`0.057` stays `0.057`).
- Form look (the user's brief): each section header is a full-width translucent blue-grey band, smaller text with a little
  letter spacing; the first section's note is a translucent teal box with an info icon and the web's bold / italic parts
  (`_marked` reads `**bold**` and `__italic__`, also used for the Employee Purchase help). The FAB's all-history action is
  labelled **Feature Audit History**.
- **Traps found by the tests:** a form that owns `ErpPicker`s must listen to the options source and `setState` when a list
  arrives, or an opened dropdown stays empty (T&C wraps its supplier field in a `ListenableBuilder` for the same reason).
  `ErpPicker.search` now invalidates a first page still in flight, which could otherwise land over the search results. In
  tests the dropdown menu builds only the rows in view, so narrow it by typing the code first; in a phone-sized flow the
  menu of a field that already has a value has no room for a second row, so the flow changes that field through
  `ErpPickerField.onChanged`.
- Judgement calls: no auto-opening form for an empty company (the web does; the app shows the Initialize button).

#### Vendor Bill

Built 2026-12-23 against ERP-API `sakib2186_utils_refactor` (`bee86553`) and HRM-SITE `staging` (`11fbf684d`,
`procurement-management/vendor-bill/`; the older refactor branch lacks bill types, PO adjustments, payment hold and
settlement). Tests: `test/widgets/vendor_bill_test.dart` (list, details, Run Match, actions, create, edit; fake API in
`test/helpers/vendor_bill_fixtures.dart`), `test/repositories/procurement/vendor_bill_repository_test.dart`,
`test/models/vendor_bill_models_test.dart` (and the models in the missing-fields registry),
`test/providers/world/vendor_bill_providers_test.dart`, the flow `integration_test/flows/vendor_bill_flow.dart`, and page
goldens for both routes. The number fields take only digits and a dot, so a negative cannot be typed: the "negative"
refusals are reached by a malformed number such as `1.2.3`.

- Route `/procurement-management/vendor-bill` (`AppRoutes.vendorBills` / `vendorBillDetails`); permission feature
  `vendor-bill` (`view`, `create`, `update`, `submit`, `reject`, `reverse`, `hold`, `audit-view`, `audit-view-model`).
  Statuses `DRAFT` -> `PENDING_APPROVAL` -> `POSTED` (by the signatories' approval), or `REJECTED` / `REVERSED`; match
  results `MATCHED` / `VARIANCE` / `EXCEPTION`. The server sends no status lists, so `vendorBillStatuses`,
  `vendorBillMatchStatuses` and `vendorBillTypes` in the model are the web's.
- Endpoints `procurement/vendor-bill/…`: `fetch/`, `{id}/detail/` (wrapped in `data`), `create/`, `{id}/update/` (PUT),
  `{id}/match/`, `billable-grns/?supplier=`, `{id}/submit-approval/`, `{id}/reject/` (`rejection_reason`),
  `{id}/reverse/` (`reason`; the web also sends `reversal_date`, which the server ignores), `{id}/payment-hold/`
  (`hold`, `reason`), `{id}/get-history/`, `get-model-history/`, and the module's own lookups
  `lookups/companies/` and `lookups/suppliers/?company_id=&search=` (both `{results: [{id, label}]}`, not paged).
  There is **no `utils/` endpoint**: `VendorBillRepository.fetchStatic` stands in for it (companies from the lookup, the
  three fixed lists), so the list provider's `utilsEndpoint` is the companies lookup. The lookup does not say which
  company is the user's own, so the page starts on the first one (alphabetically); the user changes it in the drawer.
- **The list is not company-scoped**: `fetch/` ignores `company_id` and answers the bills of every company the user has
  (the web does the same). The drawer's company only scopes the supplier filter and the new-bill form.
- **List** (`VendorBillScreen`): filters status, match status, supplier, invoice from / until; search on bill no,
  invoice no and PO no. The card's tag is the bill number, the title the supplier; menu: Edit Draft Bill, Submit for
  Approval (confirmed), View History. FAB: **Feature Audit History** (all history), Create.
- **Create** (`CreateVendorBillModal`, `ErpTabbedFormSheet`: *Details*, *GRN Lines*, *Adjustments*): supplier (lookup),
  then the PO (only those with something left to bill: derived from `billable-grns` of the supplier, which is all the
  web loads too), type, invoice no / date / received date, exchange rate, unplanned charges, remarks. Lines: tick the
  GRN lines to bill; each takes quantity (defaults to what is available), invoice price (defaults to the PO's),
  discount (blank follows the PO's share for the quantity), VAT % and AIT % (blank follows the PO line). Adjustments:
  the PO's charges and deductions for the billed quantity, the invoiced amount typed only when it differs. The bottom bar
  shows the estimate before tax (goods - discount +/- adjustments + unplanned charges); VAT and AIT are the server's.
  The web's refusals are its words, in its order (header, then "Select at least one GRN line to bill.", quantity,
  adjustments). Creating opens the new bill. `FREIGHT` can be chosen as on the web, though the lines still come from
  `billable-grns` (the web never uses `billable-landed-grns` either).
- **Edit** (`EditVendorBillModal`, a draft, confirmed before saving): invoice details, each line's quantity / price /
  discount / VAT / AIT, and each PO charge's invoiced amount. `vendorBillEditBody` sends only what changed (a blank
  line field is left alone, a blank adjustment goes back to following the PO with `reset: true`); no change is
  refused with "Nothing has changed.". The lines themselves are fixed: to bill another receipt, reject the draft.
- **Details** (`VendorBillDetailsScreen`, three tabs): **Overview** (details, the amounts,
  remarks, record), **Lines** (one card per line with its match chip, the charges'
  shares, taxes and net payable; then PO charges & deductions and the tax breakdown) and **Settlement** (the bill's
  events with the running balance, payments awaiting posting, the hold). *Run Match* shows the three-way result at once in
  a sheet of its own (rows only, no card: the sheet has the title; the card at the end of the Overview was below the fold
  with nothing to say it had arrived). `InfoRow` has an optional `verticalPadding` for such a list. FABs: Audit History, Run Match, Edit Draft
  Bill, Submit for Approval, **Reject Bill**, Reverse Bill; Hold Payment / Release Payment Hold on the settlement tab.
  App bar: Signatories (`SignatoryTaskType.vendorbill`; approving posts the bill, and is the signatories' to do).
- **Reject Bill is not in the web's staging page** (the server has `reject/` and the web's edit note tells the user to
  reject a draft, but no button calls it); the app offers it on a draft or pending bill with `reject`. **Reverse**
  needs `reverse` (the web accepts `update` too, which the server refuses). **Submit** needs `submit` (the web's list
  also shows it for `update`). **Hold** needs `hold` and a reason.
- An *Open Purchase Order* button (`purchase-order:view`) and an *Open Voucher* button under the Accounting Voucher row
  (`voucher-management:view`, `openVoucher` in `procurement_links.dart`). In Settlement, an `ADJUSTMENT` event (or a
  `REVERSAL` whose description starts "Adjustment") opens the vendor adjustment (`vendor-adjustment:view`, as the web's
  `docLink`); a payment stays unlinked, the app has no payment pages.
- Not built: the *Accounting Trace* card, the freight bill flow.

#### Procurement Reports

- Route `/procurement-management/procurement-reports` (+ `.../report`, the catalogue item as argument); permission
  feature `procurement-reports` (`view`, `export`). ERP backend `procurement/reports/`
  (`ApiEndpoints.procurementReports*`), built on the same `report_engine` as Requisition Reports, so the screens are
  the shared kit (see "Reports catalogue and report screens"): `procurement_reports_screen.dart` only supplies the
  endpoints and `PermissionFeature.procurementReports` (company = the user's own, by `reference_id`, as for
  requisitions).
- 20 reports in four groups (Purchase Orders & Pipeline, Vendors & Payables, Receiving & Invoicing, Spend &
  Analysis). Four of them (vendor statement, bill payment history, delivery & bill statement, vendor advance
  register) filter by **several** vendors / projects / categories: the catalogue sends those as `type: multiselect`,
  which the kit gained for this (comma-separated ids; see the filter paragraph there). The cost center narrows by the
  project through `dependsOn`, the sub-category by the category (`dependsOnParam: category`), as for requisitions;
  `vendor_required` / `item_required` selects hold the report back until chosen.
- Tests: `test/widgets/procurement_reports_test.dart` over `test/helpers/procurement_report_fixtures.dart`
  (`FakeProcurementReportApi`): catalogue, run, the multi-select (picks, chips, search, reset, export URLs), required
  filter, permissions. `routeArguments` covers the report route. Not exercised against a live backend; the web's
  Excel/PDF for the multi-select filters was not compared byte for byte.

#### Vendor Adjustment

Built and tested 2026-12-24 against ERP-API `sakib2186_utils_refactor` (`bee86553`, module
`procurement/vendor_advance/`) and HRM-SITE `staging` (`procurement-management/vendor-adjustment/`). Tests:
`test/widgets/vendor_adjustment_test.dart` (list, details, every action, create, edit; fake API in
`test/helpers/vendor_adjustment_fixtures.dart`), `test/repositories/procurement/vendor_adjustment_repository_test.dart`,
`test/models/vendor_adjustment_models_test.dart` (and the models in the missing-fields registry),
`test/providers/world/vendor_adjustment_providers_test.dart`, the flow `integration_test/flows/vendor_adjustment_flow.dart`
(registered in both flow runners), and page goldens for both routes. The amount fields take only digits and a dot, so
the "not a number" refusal is reached with `1.2.3`.

- Route `/procurement-management/vendor-adjustment` (`AppRoutes.vendorAdjustments` / `vendorAdjustmentDetails`);
  permission feature `vendor-adjustment` (`view`, `create`, `submit`, `approve`, `reject`, `cancel`, `post`, `reverse`,
  `audit-view`; `PermissionAction.post` was added). Statuses `DRAFT` -> `SUBMITTED` -> `APPROVED` -> `POSTED`, or `REJECTED` /
  `CANCELLED` / `REVERSED`; the server sends no list, so `vendorAdjustmentStatuses` is the web's. Credit kinds `ADVANCE` /
  `AP_CREDIT`.
- Endpoints `procurement/vendor-adjustment/…`: `fetch/` (paged; filters `company`, `supplier`, `status`, `date_from`,
  `date_to`; the server ignores `search`), `{id}/detail/` (**not** wrapped in `data`), `create/`, `{id}/update/` (**POST**,
  not PUT; draft only; the lines are written afresh), `{id}/submit|approve|reject|cancel|post|reverse/` (all POST),
  `{id}/get-history/`, and the lookups `lookups/companies|suppliers|open-bills|open-credits/` (`{results: [{id, label}]}`)
  and `suggest/?bill=`. There is no `utils/` endpoint (`fetchStatic` stands in: companies from the lookup, the fixed
  status list) and **no model-history endpoint**, so the list has no *Feature Audit History* action, only the per-record
  history (`audit-view`).
- **List** (`VendorAdjustmentScreen`): filters status, supplier, from / to date. Card tag = adjustment no, title = supplier,
  "Suggested by system" for system-made ones; menu: Edit Draft (the `create` permission, as on the web), View History.
- **Form** (`VendorAdjustmentFormModal`, tabs *Details*, *Open Bills*, *Lines*): supplier (only those holding an open
  advance or credit; fixed when editing), date, narration. *Open Bills* lists the supplier's posted bills with something
  left to settle, each with **Suggest** (replaces that bill's lines with the server's proposal; "No advance or credit can
  be used on that bill." when none). *Lines*: credit, bill, amount, per line. The bar shows the total used. The web's
  client check for a credit over-used is kept (`<advance no> only has N available.`).
- **Details** (three tabs): *Overview* (adjustment, amounts, narration, rejection reason, record), *Lines* (a card per
  line, opens the bill; totals) and *Status History*. FABs: Audit History, Edit Draft, Submit, Approve, Post to Ledger,
  Reject, Cancel, Reverse. While `signatory_details` is present the checker buttons (submit/approve/reject) are hidden:
  the signatories decide (app bar *Signatories*, `SignatoryTaskType.vendoradjustment`).
- **Differences from the web**: the web's Reject confirm says "Send this adjustment back to draft?" but the server sets
  `REJECTED` (final), so the app says so. **Reverse** asks for a reason as well as the date, as the server requires.
  An *Open Voucher* button under the Voucher row opens the accounting voucher page (`voucher-management:view`).
- `procurement_form_widgets.dart` holds `FormNote` / `FormLineCard`, shared with the Vendor Bill form.

### Inventory Management (`lib/screens/inventoryManagement/`)

Started 2026-12-30 against ERP-API `sakib2186_utils_refactor` (contract) and the web's `inventory-management/` pages on
HRM-SITE's branch of the same name (behaviour). Built: **Unit of Measurement**, **UoM Conversion**, **Item Category**,
**Item Sub Category**, **Item**. Still to come, in the web menu's order: Serial, Batch, Warehouse Management, Material
Received, QC Inspection, Opening Stock, Stock Management, Stock Adjustment, Material Issue, Stock Transfer, Adjustment Reason Accounts, Inventory
Reports and GL Reconciliation. The catalog group `inventory-management` lists only built pages.

#### Unit of Measurement (`uom_screen.dart`, `uom_details_screen.dart`, `modals/uom_modals.dart`)

The pattern for the other inventory masters: the smallest list + details + create / edit + delete + history + bulk upload
+ export page on the shared ERP kit.

- **Routes** `uom/utils/` (static), `fetch-uoms/` (`company_id`, `search` over name and symbol, `page`), `create-uom/`
  (`company`, `name`, `symbol`), `{id}/details/` (with the two conversion counts, not wrapped), `{id}/update-uom/`
  (`name`, `symbol`; PATCH), `{id}/delete-uom/`, `{id}/get-uom-history/`, `get-uom-model-history/`, `bulk/…`, and the
  report engine's `inventory-management/reports/uom/{pdf,excel}/`.
- **Permissions** `unit-of-measurement`: view, create, update, delete, audit-view, audit-view-model,
  `bulk-upload-{excel,csv,json}`. Export is `inventory-reports:export`, not a UoM action. "Upload History" shows to anyone
  who sees the list, "Bulk Upload" only with a format permission (both as on the web).
- **List** card: symbol chip, name; menu history / delete. FAB: model history, create (the new unit then opens, as on the
  web). App bar: Export, Bulk.
- **Details**: "UOM Specifications" and "Conversion Rules" cards; FAB history / edit / delete. Edit is confirmed before
  saving (the app's convention; the web's page does not ask).
- **Server behaviour to know:** name and symbol are each unique per company, ignoring case. A duplicate comes back as a
  printed `ErrorDetail` quoted with `"` (the text holds a `'`), which `ApiService.extractMessage` now unwraps. A unit an
  item uses cannot be deleted; the server says which case it is. The bulk router has no `fix/` route although the web's
  client calls one, so the app has no "fix a row" step.
- Tests: `test/widgets/uom_screens_test.dart` with `test/helpers/uom_fixtures.dart` (`FakeUomApi`, `openUomPage`),
  `test/repositories/inventory/uom_repository_test.dart`, `test/models/uom_models_test.dart` (and the missing-fields
  list), `test/providers/world/uom_providers_test.dart`, `integration_test/flows/unit_of_measurement_flow.dart`, the page
  goldens and the sample backend / endpoint contract entries. Flow traps: an open expandable FAB covers the page after
  the sheet it opened closes, and a real upload reads the file outside the test's clock (`tester.runAsync`). Not
  exercised against a live backend.

#### UoM Conversion (`uom_conversion_screen.dart`, `uom_conversion_details_screen.dart`, `modals/uom_conversion_modals.dart`, `utils/uom_formula_editor.dart`)

A company's rules for turning a quantity in one unit into another, by a factor or by a formula each way.

- **Routes** `uom-conversion/utils/` (static: types, variables, operators, functions, companies; `uom=true` +
  `uom_search` for the units), `fetch-conversions/` (`company_id`, `from_uom`, `to_uom`, `page`; **no text search**),
  `create-conversion/` (returns the new rule), `{id}/details/` (not wrapped), `{id}/update-conversion/` (PATCH),
  `{id}/delete-conversion/`, `{id}/get-conversion-history/`, `get-conversion-model-history/`. No bulk upload and no export
  of its own; the UoM report includes a conversions section.
- **Permissions** `uom-conversion`: view, create, update, delete, audit-view, audit-view-model.
- **List** filters by From and To unit (the units stay pickable after a search moves them off the page: the screen keeps
  the chosen `UomOption`). Card: type chip, "From → To", factor or both formulas, active chip; menu history / delete.
- **Create** starts from the list's filters, and the new rule opens. **Edit** (details page, confirmed) changes type,
  factor or formulas and the active switch; units and company are fixed, as the server has it. Only the fields of the
  chosen type are sent.
- **Toolbox.** Keycaps (not chips) faintly coloured by kind: variables teal, operators amber, functions violet; brackets and
  the comma stay grey. `FormulaTextController` colours the text in the two fields the same way (splitting it with
  `Formula.token`). Tests find a key by `ValueKey('formula-key:<label>')`, e.g. `formula-key:min()`.
- **Formulas.** `lib/utils/formula_evaluator.dart` (`Formula.parse` / `evaluate`) mirrors the ERP's `uom_formula.py`, so
  the form can say what is wrong and try both directions with sample values without a server call: `x` and `qty` are the
  quantity, `item_*` the item's measurements; `+ - * / // % **` (exponent a plain number up to 100), `min`, `max`, `abs`,
  `round`; `//` and `%` round towards zero and `round` goes to the even neighbour, as Python decimals do. `round(x, 2)` is
  refused, because the server cannot do it. The form blocks a formula it cannot **read**; one that only fails for the
  sample values (a division by zero) is left to the server, which checks with every variable at 1.
  The web previews in JavaScript and differs from its own server on `qty` and rounding; the app follows the server.
- **Connected:** a unit's page counts the rules from and to it, and a unit with rules cannot be deleted.
- Tests: `test/widgets/uom_conversion_screens_test.dart` with `test/helpers/uom_conversion_fixtures.dart`
  (`FakeUomConversionApi`; pages open with `openUomPage`), `test/utils/formula_evaluator_test.dart`,
  `test/repositories/inventory/uom_conversion_repository_test.dart`, `test/models/uom_conversion_models_test.dart`,
  `test/providers/world/uom_conversion_providers_test.dart`, `integration_test/flows/uom_conversion_flow.dart`. Flow trap:
  the create sheet is taller than the window, so scroll it (`scrollUntilVisible`) before tapping its submit button. Not
  exercised against a live backend.

#### Item Category (`item_category_screen.dart`, `item_category_details_screen.dart`, `modals/item_category_modals.dart`)

A company's tree of item categories, each with a costing method and ledger accounts.

- **Routes** `item-category/utils/` (static: `valuation_method`, companies; `item_categories=true` +
  `item_categories_search`; `accounts=true` + **`account_search`**), `fetch-categories/` (`company_id`, `search` over name
  and code, `parent_id`, `valuation_method`, `is_active`, `page`), `create-category/` (returns the new one),
  `{id}/details/` (not wrapped), `{id}/update-category/` (PATCH), `{id}/delete-category/`,
  `fetch-sub-categories/` and `fetch-items/` (`company_id`, `category_id`, `search`, `page`),
  `{id}/get-item-category-history/`, `get-item-category-model-history/`, `bulk/…`,
  `inventory-management/reports/item-category/{pdf,excel}/`, and for the analytics
  `item-analytics/analytics/{category-summary,item-type-distribution}/` (a bare list and a bare map).
- **Permissions** `item-category`: view, create, update, delete, audit-view, audit-view-model,
  `bulk-upload-{excel,csv,json}`. Export is `inventory-reports:export`. The analytics endpoints ask for **`item:view`**;
  when refused, the sheet shows zeros, as the web's strip does.
- **List** card: code chip, name, active chip; method, inventory / COGS / adjustment accounts, priority. Menu history /
  delete. FAB: model history, create (starts from the filters, priority 10; the new category then opens). App bar:
  Category Analytics, Export, Bulk.
- **Details** tabs: *Overview* (specifications and ledger accounts; FAB history / edit / delete), *Subcategories* and
  *Items* (server-searched, read on scroll; the web searches only its first page). Edit is not confirmed, as on the web.
  The parent picker leaves the category itself out; the server refuses deeper cycles.
- **As on the web**, the form has five of the model's eight accounts (no sales, sales return or sales discount), and there
  is no activate / deactivate action although `{id}/toggle-status/` exists: the form's switch does it. The code is the
  server's (`IC-001`, a child `IC-001-001`).
- **Subcategories tab:** a row opens the sub-category; *Create Subcategory* opens its form here with this category
  chosen, then the new record (the web redirects to the sub-category list to do the same).
- **Items:** tapping one opens the item; *Create Item* opens the item form with this category chosen.
- Tests: `test/widgets/item_category_screens_test.dart` with `test/helpers/item_category_fixtures.dart`
  (`FakeItemCategoryApi`), `test/repositories/inventory/item_category_repository_test.dart`,
  `test/models/item_category_models_test.dart`, `test/providers/world/item_category_providers_test.dart`,
  `integration_test/flows/item_category_flow.dart`. Flow trap: in a tall form, unfocus before scrolling, or the focused
  field pulls the sheet back. Not exercised against a live backend. Synced to ERP-API `23490abc`, HRM-SITE `1cdc5702b`.

#### Item Sub Category (`item_sub_category_screen.dart`, `item_sub_category_details_screen.dart`, `modals/item_sub_category_modals.dart`)

The finer groups inside a category.

- **Routes** `item-subcategory/utils/` (static: companies; `item_categories=true` + `item_categories_search`),
  `fetch-subcategories/` (`company_id`, `search` over name and code, `category_id`, `page`), `create-subcategory/`
  (`category`, `name`; returns the new one), `{id}/details/` (not wrapped; counts items as `items_count`, the list as
  `item_count`), `{id}/update-subcategory/` (PATCH `name` only), `{id}/delete-subcategory/` (refused while it has items),
  `fetch-items/` (`company_id`, **`sub_category_id`**, `search`, `page`), `{id}/get-item-subcategory-history/`,
  `get-item-subcategory-model-history/`, `bulk/…` and `inventory-management/reports/item-subcategory/{pdf,excel}/`
  (takes the list's `category_id`).
- **Permissions** `item-sub-category`: view, create, update, delete, audit-view, audit-view-model,
  `bulk-upload-{excel,csv,json}`; `item:create` for the *Create Item* button; `inventory-reports:export`.
- **List** filters by category. Card: code chip, name, category and item count; menu history / delete. FAB: model
  history, create (the category filter is chosen in the form; the new record opens). App bar: Catalogue Analytics (the
  category page's sheet), Export, Bulk.
- **Details** tabs: *Overview* (the category code opens the category) and *Items*. Renaming is not confirmed, as on the
  web; the category and code cannot change.
- **Differences from the web:** its list's Delete action never shows (it tests `is_active`, which the list does not
  send), so deleting is only on its details page; the app offers both. Its *View All History* calls
  `item-sub-category/…`, a path the server does not have; the app calls `item-subcategory/…`. The items tab is searched
  by the server over name and SKU, where the web searches its first page (brand and manufacturer too).
- **Items:** tapping one opens the item; *Create Item* opens the item form with this category and sub-category chosen.
- Tests: `test/widgets/item_sub_category_screens_test.dart` with `test/helpers/item_sub_category_fixtures.dart`
  (`FakeItemSubCategoryApi`), `test/repositories/inventory/item_sub_category_repository_test.dart`,
  `test/models/item_sub_category_models_test.dart`, `test/providers/world/item_sub_category_providers_test.dart`,
  `integration_test/flows/item_sub_category_flow.dart` (the flows' shared steps are in `flows/erp_flow_steps.dart`).
  Not exercised against a live backend. Synced to ERP-API `23490abc`, HRM-SITE `1cdc5702b`.

#### Item (`item_screen.dart`, `item_details_screen.dart`, `modals/item_modals.dart`, `modals/item_summary_sheet.dart`)

What a company buys, keeps, makes and sells.

- **Routes** `item/utils/` (static: `valuation_method`, companies; searched lists `categories`, `sub_categories` with
  `category_id`, `uom`, `tax_codes`, `warehouse`, `supplier`, each with `<name>_search`), `fetch-items/` (`company_id`,
  `search` over name and SKU, `category_id`, `sub_category_id`, `is_active`, `is_stock_item`, `is_service`,
  `is_producible`, `is_tool`, `page`), `create-item/` (returns the record), `{id}/fetch-item-detail/`,
  `{id}/update-item/` (PATCH), `{id}/delete-item/`, `{id}/clone-item/` (`new_name`, optional), `bulk-activate/` and
  `bulk-deactivate/` (`item_ids`), `{id}/suppliers/`, `add-supplier/`, `update-supplier/` (PATCH, `link_id`),
  `set-preferred-supplier/`, `remove-supplier/?link_id=`, `{id}/get-item-history/`, `get-item-model-history/`, `bulk/…`,
  `inventory-management/stock/balance/fetch/` (`company_id`, `item`),
  `item-analytics/analytics/{category-summary,item-type-distribution,low-stock,reorder-suggestions}/` and
  `inventory-management/reports/item-master/{pdf,excel}/` (takes `category_id`).
- **Permissions** `item`: view, create, update, delete, audit-view, audit-view-model, `bulk-upload-{excel,csv,json}`;
  `inventory-reports:export`. The server asks for `update` to clone, to activate or deactivate many and for every
  supplier change. The record's tabs also need `unit-of-measurement:view`, `uom-conversion:view`, `serial:view` and
  `batch:view`; the stock read needs `warehouse-stock-balance:view` and says so when refused.
- **List** filters: category, then its sub-category; status; stock item, service, producible, tool. Card: SKU chip,
  active chip, name, "Category › Sub category", unit, type, stock levels, tracking, brand and manufacturer. Menu history
  / clone / view sub-category / delete (active ones). Long press, or *Select Items*, ticks rows to activate or deactivate
  together (`ErpListSelection`). FAB: model history, create (starts from the filters; the new item opens). App bar:
  Item Summary, Select Items, Export, Bulk; when all four are allowed the summary keeps its icon and the rest share one
  menu. A category in the summary narrows the list to it.
- **Form** (`showCreateItem` / `showEditItem`, also opened from the category and sub-category pages): tabs *Basics*,
  *Type & Stock*, *Details*. Category, sub-category, name and the three units are required (purchase and sale follow the
  base unit until chosen), and at least one of stock / service / producible / tool; stock and service exclude each
  other. *New category* and *New subcategory* make one without leaving (create only). Edit is confirmed and has the
  active switch. The record names the weight unit, warehouse and tax code by id only, so those show as "Current …" until
  their lists load.
- **Details** tabs: *Overview* (FAB history / edit / delete), *Stock* (stock items: position, value by status, balances),
  *Suppliers* (link, edit terms, prefer, remove; server-searched), *Units* and *Conversions* (the company's, with the
  same cards and providers as those pages: `widgets/cards/unit_cards.dart`), *Serial Numbers* and *Batches* (only when
  the item is tracked so).
- **Differences from the web:** its *Consumable* switch is left out, because the server's create and update serializers
  do not accept `is_consumable`, so it is never saved. Delete says the item is kept, marked inactive, which is what the
  server does. Removing a supplier is offered with `delete`, as on the web, although the server asks for `update`.
- **Waiting on other pages:** the Serial and Batches tabs, a stock balance and the ledger accounts only say the page is
  not in the app yet.
- Tests: `test/widgets/item_screens_test.dart` with `test/helpers/item_fixtures.dart` (`FakeItemApi`; pages open with
  `openUomPage`), `test/repositories/inventory/item_repository_test.dart`, `test/models/item_models_test.dart`,
  `test/providers/world/item_providers_test.dart`, `integration_test/flows/item_flow.dart`, the page goldens and the
  sample backend / endpoint contract entries. Not exercised against a live backend. Synced to ERP-API `23490abc`,
  HRM-SITE `1cdc5702b`.

### Overtime (`lib/screens/attendance/overtime_screen.dart`, `overtime_record_tab.dart`, `overtime_record_details_screen.dart`)

- A single sidebar-reachable screen (`overtime` feature/permission) whose two tabs — Overtime Type and
  Overtime Record — are each a fully independent standalone list (own permissions, own company filter,
  own search, own utils/list/CRUD/audit state), per the API doc's explicit instruction. Modeled as: an
  outer `OvertimeScreen` (`OvertimeProvider`, checking only the `overtime`/`view` gate) wrapping a
  `NestedScrollView` (outer `CustomSliverAppBar` + `TabBar`) whose `TabBarView` children are each their
  **own** `Scaffold` — same "each tab is its own Scaffold" rule as a tabbed details screen, just applied
  to a top-level list screen instead. Since both tabs' `TabBarView` children build eagerly, there's no
  real distinction between the doc's "initially" (screen-level `view` checks) and "on mount" (per-tab
  CRUD/audit checks) — both happen the moment the screen opens.
- This is the reference example for the [§7 → List tab](#list-tab-a-paginated-list-hosted-inside-a-screens-tab)
  pattern: both tabs use a search field with a filter icon in its `suffix` opening
  `FeatureFilterBottomSheet`, not an end drawer. Overtime Type's `fetch-all` also takes a `search` query
  param (confirmed directly, not in the original doc text) — added after the fact, so its provider's
  `handleSearch`/`clearSearch`/`_searchQuery` mirror Overtime Record's from the start rather than being
  bolted on inconsistently.
- Overtime Type's create/edit/view modal is one widget (`OvertimeTypeFormModal`) with a
  `create | edit | view` mode enum — `view` renders every field read-only and, if
  `hasUpdatePermission`, shows an in-place "Edit" button that flips a local `_isEditing` flag rather than
  closing and reopening in edit mode.
- Added an optional `enabled` field to `CompanyFilterDropdown` (default `true`, combined as
  `enabled && items.length > 1`) — needed to force it read-only in the Type modal's `view` mode, which
  the widget couldn't do before (it only auto-disabled itself for a single-company list). Backward
  compatible; reuse this instead of dropping to a raw `EntityFilterDropdown` when a **company** dropdown
  specifically needs to be forced disabled.
- Overtime Record's `employee` field is the string `employee_id` (e.g. `"TCL10126"`), not a numeric id —
  the utils `employee=true` list has no numeric `id` at all, and the detail response's `employee` value
  matches the string form exactly. The create-request sample's `"employee": 1` is treated as a
  documentation placeholder, same judgment call as Workshifts' UUID-placeholder case.
- Overtime Record's create/update payload and detail response both omit `company` entirely, even though
  the utils endpoint needs `company_id` to scope Employee/Overtime Type/Pay Period searches. The
  create/edit form therefore has its own Company field used **only** to scope those three searches
  (never submitted). On create it defaults to the record tab's currently-filtered company; on edit
  (opened from the Details screen, which has no company context at all) it starts unselected — the
  already-assigned Employee/Overtime Type/Pay Period are still shown correctly via injected "ref" items
  (same technique as Workshift form's `_editLocationRef`/`_editDepartmentRef`), and only need a company
  pick if the user wants to search for *different* options.
- Employee/Overtime Type/Pay Period are independent of each other (confirmed by the doc) but all scoped
  by the same Company, so the form batches all three into one utils call per §5 whenever the company
  changes, while the filter drawer (which only needs Employee + Overtime Type, no Pay Period) batches its
  own two in a separate call — both patterns mirror `ManualAttendanceProvider`'s
  `_fetchScopedFilterOptions`, just against two different flag subsets for the same company id.
- Approve/Reject on the Overtime Record Details screen call a dedicated `{pk}/approve/` endpoint
  directly (not the signatory system) — both actions are gated by the single `approve` permission per
  the doc, exposed as `hasApprovePermission`/`hasRejectPermission` (both reading the same underlying
  flag) on `OvertimeRecordDetailsProvider`. Per explicit instruction, Approve/Reject are `CustomSliverAppBar`
  `actions` (plain `IconButton`s, colored green/danger), not part of the `ExpandableFab` — only
  Edit/Delete/Audit History are FAB actions here. The confirmation dialogs still reuse the plain
  `ActionConfirmationDialog` + `CustomTextFormField` shape from `SignatoryDetailsSection`'s
  approve/reject dialogs, just without a signatory layer id.
- `PermissionFeature.overtimeTypes`/`overtimeRecords` (hyphenated, plural, unused anywhere) were
  replaced with `overtime`/`overtimeType`/`overtimeRecord` to exactly match the API doc's feature keys —
  the old constants were pre-existing but never referenced, and didn't match the backend's actual
  feature names (`overtime_type`/`overtime_record`, underscored singular).
- Every `SolidColorChip` in these screens passes an explicit `labelStyle` using `labelSmall` (not the
  widget's own `bodySmall` default) — e.g.
  `labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)`.
  A per-feature style choice, not a change to `SolidColorChip`'s default.

### Salary Advance Management (`lib/screens/salaryAdvance/`)

> **2026-11-24 update:** an advance whose pay period already has an **approved payroll** is converted to a salary payment instead of disbursed
> (`conversion` on the list and details, `CONVERTED` status, *Convert to Salary Payment*, batch disbursement refuses it) — see *Web / backend changes of
> 2026-11-22 (midday) → 11-23* under Payroll Disbursement.

Built in four passes. Pass 1 was the plain list screen (filters/search/pagination/create/delete/
audit history), with Update, the details/tabbed screen, Selection Mode, Bulk Disburse, and Export
Reports all explicitly deferred per the task. Pass 2 added Selection Mode + Bulk Disburse and an
"Advance Overview" analytics modal, once the API doc was updated with the delete endpoint and the
overview endpoint. Pass 3 followed a backend change and a re-read of the web screens: it corrected
the list screen against the updated doc (see [Pass 3 list fixes](#pass-3-list-fixes)) and built the
details screen, with Update / Submit / Disburse / Void / the two PDFs (see
[Details screen](#details-screen)). Pass 4 followed the system's move to single-period advances: the
create/edit form lost its emergency-record import and installment count and gained the advance
headroom (see [Pass 4](#pass-4-single-period-advances-and-the-advance-headroom)). Pass 5 followed the web and
backend of 2026-11-09 → 11-12: advances are disbursed in parts (`PARTIALLY_DISBURSED`), HR can leave
carried-forward deductions out of the limit, and a void needs a reason and names the others on a shared voucher
(see [Pass 5](#pass-5-part-payment-skippable-outstandings-and-the-structured-void)).

**File split** (done proactively per [§8](#8-screen-file-organization-splitting-large-screens),
since bulk disburse + overview pushed this past three modals):

| File | Contents |
|---|---|
| `salary_advance_management.dart` | List screen + `SalaryAdvanceListCard` (selection-mode-aware) + `_openXModal` handlers |
| `salary_advance_details_screen.dart` | `SalaryAdvanceDetailsScreen` (route-scoped provider wrapper) + its view, the Details tab and the void / submit / delete dialogs |
| `modals/salary_advance_form_modal.dart` | `SalaryAdvanceFormModal` (create **and** edit): employee → pay period → advance headroom card, HR's loan installment choices and the limit-aware amount field |
| `utils/salary_advance_headroom_widgets.dart` | `SalaryAdvanceHeadroomPanel` (loading / error / the card; remembers whether the projected payslip is open across re-projections), `AdvanceAmountField` (slider + 25/50/75/Max picks; shared with the Emergency Advance forms via `label` / `capMessage`), `SalaryAdvanceLoanAdjustmentsEditor` + `LoanInstallmentChoice` / `loanAdjustmentsPayload` / `loanChoicesFromSaved` |
| `modals/salary_advance_disburse_modal.dart` | `SalaryAdvanceBulkDisburseModal` (list, and Emergency Advances' bulk disburse) and `SalaryAdvanceDisburseModal` (details, one advance) — both thin shells over `SalaryAdvancePaymentSection`, taking `pickers` and `onSubmit` |
| `modals/salary_advance_pay_period_modal.dart` | `SalaryAdvancePayPeriodModal` ("Pay Period Detail", `company-statistics`) |
| `modals/salary_advance_overview_modal.dart` | `SalaryAdvanceOverviewModal` + its private KPI tile/section-card/list-row widgets |
| `utils/salary_advance_utils.dart` | `formatDate`/`formatDateTime`/`formatAmount`/`salaryAdvanceStatusColor`/`salaryAdvanceStatusLabel`/`overviewVariantColor`/`employeeOptionDisplay`/`payPeriodOptionDisplay` + `SalaryAdvanceDetailsArgs` (route arguments) |
| `utils/salary_advance_payment_section.dart` | `SalaryAdvancePaymentController` + `SalaryAdvancePaymentSection`: date, reference, method chips, ERP pickers, cheque fields, remarks — the payment half of both disburse modals |
| `utils/salary_advance_details_tabs.dart` | The details screen's Recovery / Disbursements / History tab bodies and `SalaryAdvanceVoucherLink` (presentational: the screen passes status, data and callbacks) |
| `utils/salary_advance_details_cards.dart` | `SalaryAdvanceDetailsCards`: the Details tab's read-only cards (advance, employee, recovery, reason, remarks, audit), shared with My Advance — `showEmployee` / `showAudit` switch the management-only ones off |

Models are split the same way: `salary_advance_management_models.dart` (utils, list, Pay Period
Detail, ERP pickers, bulk disburse, overview) and `salary_advance_details_models.dart` (details
incl. the saved `loan_adjustments`, employee statistics, disbursements, void result, application
templates). The advance headroom response has no model of its own: it is the Emergency Advance
feature's `EmergencyAdvanceHeadroomEvaluation` (`emergency_advance_payout_models.dart`), the same
shape `creation-state/` embeds, and its card is that feature's `EmergencyAdvanceHeadroomCard`. The evaluation
keeps the projection's `assumptions` and `warnings` as separate lists of `EmergencyAdvanceProjectionNote`
(`code` + `message`; there is no merged `notes` any more) and parses `projection.breakdown` — the projected
payslip — into a `PayrollBreakdownModel`. Provider
state shared by both disburse flows lives in `SalaryAdvanceErpPickersMixin`
(`lib/providers/salaryAdvanceProviders/`).

- The delete endpoint (`{pk}/delete/`, documented as `{"message": ...}` or `{"error": ...}` — it
  actually answers 204 with an empty body on success, see Pass 3) was initially undocumented; the doc was updated mid-build to add it, confirming the `{base}/{pk}/delete/`
  shape already assumed from every other endpoint's convention (see [§11](#11-known-gotchas--lessons-learned)
  on that kind of judgment call) — no code change was needed once confirmed.
- Employee is the string `employee_id` (e.g. `"TCL10126"`), not a numeric id — same shape/precedent
  as Overtime Record's employee field. `recovery_start_period` is sent as an int (the pay period id)
  despite the create sample showing it as a string `"37"` — every other place (utils, detail
  response) uses an int, so the sample is treated as a documentation placeholder.
- The create payload has no `company` field (confirmed by the doc's sample). Same pattern as
  Overtime Record's form: the create modal has its own Company selector, defaulting to the list
  filter's currently-selected company, used only to scope the Employee/Pay Period utils lookups —
  never submitted.
- Endpoints live under `/service_payroll/salary-advances/` (`.hrm` backend), a distinct base URL
  from the pre-existing `salary_advances/*` block in `api_endpoints.dart` — that older block belongs
  to the removed settings/signatory/approval placeholder screens (the `salary-advance` sidebar entries
  "Salary Advance Settings" etc. that aren't built yet) and was left untouched. My Advances is built and
  has its own block, `myAdvanceBaseUrl` — see its [case study](#my-advances-libscreenssalaryadvancemy_advances_screendart-my_advance_details_screendart).
- List card shows a `LinearProgressIndicator` for `total_recovered / advance_amount` (clamped
  `0..1`, `0` when the advance amount is `0`) — a new per-item visual not used by any other feature's
  list card so far.
- Status colors (`salaryAdvanceStatusColor`) are a fresh judgment-call palette (no design reference
  given): DRAFT=blueGrey, PENDING=orange, APPROVED=teal, PARTIALLY_DISBURSED=orange (`salaryAdvanceStatusLabel`: "Partially Disbursed"), DISBURSED=blue, PAID=green,
  RECOVERED=`AppTheme.primaryColor`, REJECTED=`AppTheme.dangerColor`, CANCELLED=grey.

#### Cheque pages (loan and advance disbursements)

A cheque disbursement names the page(s) it is written on (2026-12-14; web `65965cec1`, API `ce0976d8`). It applies to every sheet built on
`SalaryAdvancePaymentSection`: advance single and bulk, loan single and bulk, and Emergency Advances' disburse.

- Once a book is chosen the section shows `PayrollChequeLeafPicker` (from `erp-cheque-leaves/?company_id=&cheque_book_id=` on the feature's own
  base), multiple when a batch writes more than one cheque. It seeds the book's next free pages.
- **One cheque per item, lowest page to the first item.** `SalaryAdvancePaymentController.chequePageFields(index)` gives each item's
  `{cheque_number, cheque_leaf_id}`; the batch's own `cheque` object names the book only. `validate(cheques: n)` refuses fewer than `n` pages.
- `SalaryAdvanceChequeRecipients` lists "name • page N" under the picker. Changing method, bank or book drops the picks.
- **Loan disbursements open on Cash** (web `defaultMethod="CASH"`); advances still open on Bank.

#### Selection mode + Bulk Disburse

This is the reference implementation for the generalized
[Selection mode (bulk actions)](#list-screen-with-selection-mode-bulk-actions) pattern in
[§7](#7-screen-patterns) — read that section for the reusable pieces
(`SelectionModeMixin`/`SelectionModeBar`/`SelectableListItem`/`BulkActionBar`); this is just the
feature-specific wiring on top of them. `SalaryAdvanceListCard` itself has no selection-mode
awareness at all — `_buildListView` wraps it in `SelectableListItem`, passing
`isSelectable: provider.isItemSelectable(item)` and suppressing the card's own
`onDelete`/`onViewHistory` (→ `null`) while `provider.isSelectionMode` is true instead of the card
taking an `isSelectionMode` flag.

- Only rows with something left to pay are selectable — `APPROVED` or `PARTIALLY_DISBURSED`
  (`SalaryAdvanceListItemModel.isDisbursable`), via `isItemSelectable(item)`. The provider's own
  `selectableIds` getter (those ids on the currently-loaded page) is what "Select All" selects.
  `toggleItemSelection` toasts ("Only an approved or partially disbursed salary advance can be selected for disbursement")
  rather than silently no-opping for a non-`APPROVED` row — a silent no-op on a long-press with no
  visible affordance reads as a bug, not as "this row isn't eligible".
- Selection mode is entered two ways per the doc: long-press a row, or "Bulk Disburse" in the
  AppBar's `PopupMenuButton`. Both ultimately call `startSelectionMode`/require
  `hasDisbursePermission` (`salary-advance-management -> disburse`) — long-press silently no-ops
  without that permission (no visible affordance to explain, same convention as hiding a gated
  button elsewhere), while the *menu* entry is omitted outright when `!hasDisbursePermission`, and
  additionally toasts + refuses to enter an empty selection mode when there are zero selectable rows
  on the page. "Export Reports" (gated on `export`, and hidden along with the whole menu when the user
  has neither it nor `disburse`) makes no API call: it pushes `AppRoutes.salaryAdvanceReports`, the
  separate Advance Reports feature.
- Selection persists across pagination/search/filter changes (still valid ids even off-screen) but
  is cleared on company change (`selectCompany` calls `resetSelectionMode()`), since disbursement
  is single-company per the doc ("All selected advances must belong to the same company").
- The bulk disburse modal (`SalaryAdvanceBulkDisburseModal`) pays each row its own `disbursed_amount` (a
  "Pay now" field per advance, defaulting to everything left; see [Pass 5](#pass-5-part-payment-skippable-outstandings-and-the-structured-void))
  and sends batch-wide values for
  everything except a CHEQUE batch's per-item payee — `payee_name` comes straight from
  `item.employeeName` (never user-entered), `cheque_number` stays empty so the backend consumes the
  next available leaf, and `cheque_date` is omitted so it defaults to the disbursement date. This
  means the modal needs no per-item date/payee editing UI at all, just a read-only confirmation
  chip list of the selected employees.
- `SalaryAdvanceManagementProvider.disburseSelected` exits selection mode and refetches the list on
  success, per the doc's documented list-screen behavior.

#### Advance Overview modal

- Required permission is `salary-structures -> analysis` — a **different** `PermissionFeature` than
  every other permission this provider checks (`salary-advance-management`). Both live in the same
  `bulkCheckPermissions` call and are told apart purely by switching on `result.action` (`analysis`
  doesn't collide with this feature's own action names) — see [§9](#9-provider-patterns) if adding a
  second cross-feature permission ever risks a collision; at that point switch on `(result.feature,
  result.action)` instead.
- Built entirely from the shared chart wrappers (`lib/widgets/charts/app_charts.dart`) rather than
  raw `fl_chart`, using `AppDonutChart`/`AppBarChart`/`AppTrendChart` plus a **new** wrapper,
  `AppMultiTrendChart` (+ `ChartSeries`), added to that shared file for the "Disbursed vs Recovered"
  panel — the existing `AppTrendChart` is single-series only, and this is the first place the app
  needed two named lines sharing one category axis and a legend. Reuse it for the next
  two-series-over-time chart rather than reaching for `fl_chart` directly or duplicating it.
- The reference web screenshots' donut center ("Total Raised" / a fundraising-style "94.9%") and
  the bar charts' abbreviated "893.3K"-style value labels read as leftovers from a fundraising-
  dashboard template that was never fully re-labeled for salary advances. Treated as inconsistent
  reference detail (per [§11](#11-known-gotchas--lessons-learned)) rather than replicated: the
  donut uses `AppDonutChart`'s own default center (label + plain total), and every value label uses
  plain comma-grouped numbers (`NumberFormat.decimalPattern()`), not K/M abbreviation.
- KPI tiles and the section-card/chart-panel shell are a local, private re-derivation of the
  Attendance Analytics modal's `AnalyticsKpiTile`/`_AnalyticsSectionCard` look
  (see the [Attendance Records case study](#attendance-records-file-split) context) rather than a
  cross-domain import — feature-owned widgets stay feature-owned per [§8](#8-screen-file-organization-splitting-large-screens)'s
  folder scoping, even when the look is deliberately consistent.

#### Pass 3 list fixes

What changed on the list screen when the API doc was re-checked against the backend and the web
page (the web page is a better spec than a stale doc — read it first):

- **Create used to import an Emergency Advance record — removed in
  [Pass 4](#pass-4-single-period-advances-and-the-advance-headroom).** The switch listed the company's
  `NOT_MIGRATED` placeholders (`importable-emergency-records/`) and sent `source_emergency_record`; the
  backend dropped both when emergency requests became record-then-resolve, so don't look for them. What
  still applies from it: a form fixed to one employee / period (now the edit form) must insert them into the
  dropdowns' `items` by hand — they may not be in the loaded page.
- **Pay periods are judged per employee.** `utils?pay_period=true&employee_id=` returns only valid
  recovery starts, each tagged `approved_payroll_run_id` when that employee's payroll for it is already
  approved. The form re-fetches the periods when the employee changes (`reloadFormPayPeriods`), shows
  a warning card and disables submit for a flagged period (the API would 400 with "request an early
  payout instead"). The advance date picker stops at today for the same reason (the backend refuses
  future dates), and amounts are limited to 2 decimals.
- **The list ignores `pay_period_id`.** `fetch-all` only filters on `start_date`/`end_date` (against
  the *advance* date), so choosing a pay period also fills those two dates — in the provider
  (`selectPayPeriod`), with the screen mirroring them into the drawer's date fields via
  `_syncDateFields`. Company changes clear them again. The pay period list itself only contains valid
  *recovery starts* (a backend quirk), so past periods can't be filtered on.
- **Pay Period Detail.** A new app-bar action, shown only while a pay period is selected, opens
  `SalaryAdvancePayPeriodModal` (`company-statistics?pay_period_id=`; only its `pay_period` object is
  used). Its entries are *per advance*, and which two amounts they carry depends on `is_processed`
  (expected / remaining vs recovered / balance-after) — `SalaryAdvancePayPeriodStatEntry` normalises
  that into `amount` / `balance`. The location filter and employee search run client-side over the
  returned entries; the panel is refetched after a create/delete while it's open.
- **Cards open the details screen** (`SelectableListItem.onTap`, passing the selected company), and a
  successful create opens the new advance (`lastCreatedAdvanceId`) like the web does.
- **Delete answers 204 with an empty body** — the toast falls back to a fixed message.
- Status chips show `salaryAdvanceStatusLabel` ("Pending Approval") instead of the raw key.
- Smaller: the default page size now comes from `PaginationUtils.defaultPageSize`, and the repository
  gained a `DownloadManager` (the PDFs).

#### Pass 4: single-period advances and the advance headroom

Triggered by a backend + web change; read from the backend's `service_payroll/urls.py` and
`salary_advance_viewset.py`, the web's `salary-advance-management/page.jsx`, `CreateSalaryAdvanceModal.jsx`,
`EditSalaryAdvanceModal.jsx` and its shared `components/payroll/advance/*` (the web is again the better spec —
`AdvanceHeadroomPanel.jsx`, `AdvanceAmountField.jsx`, `LoanAdjustmentsEditor.jsx` say what the form shows).

**What changed in the system**

- **An advance is repaid in full from one pay period's salary.** The serializer forces
  `recovery_installments = 1` on every write and rejects any other value, so the form has no installment
  field. Advances raised earlier keep their installments, so both wordings survive (`recoveryPlanLabel`).
- **`importable-emergency-records/` and `source_emergency_record` are gone.** Emergency requests are
  recorded first and *resolved* from their own page (the Emergency Advance feature raises the advance
  itself, `resolve/advance/`), so the details response's `emergency_source` now reads "Raised For:
  Emergency request #n" rather than "Imported From".
- **New `GET salary-advances/advance-headroom/`** (`salary-advance-management → create` or `update`;
  `employee/advance-headroom/` is the self-service twin). Query: `employee=<employee_id>`,
  `recovery_start_period=<pay period id>`, optional `exclude_advance=<advance id>` (the draft being
  edited, so it doesn't count against itself) and optional `loan_adjustments=<JSON [{loan, amount}]>`
  (HR endpoint only; omitted = "as saved on the excluded advance", `[]` = none). Response:
  `{scenario, reason, pay_period, headroom, projection}`. `scenario` `NORMAL`/`HOURLY` carry a
  `headroom`; `INVALID_PERIOD`, `BLOCKED`, `EARLY_PAYOUT`… carry `headroom: null` and a `reason`.
  `headroom` = `basic_cap`, `same_period_advances`, `basic_headroom`, `projected_net`,
  `pending_same_period_advances`, `carried_forward`, `net_cap`, `max_requestable` (floored to a whole
  unit), `binding_constraint` (`BASIC`/`NET`) and `loans[]` (`{id, name, scheduled_amount,
  remaining_balance, adjusted_amount|null, other_adjustment|null}`). The limit is the smaller of *basic
  salary − other advances repaid from the same period* and *projected net pay − advances already
  committed against it* (`0` when the salary can't cover its own deductions).
- **Create/update enforce it:** an amount above `max_requestable`, or a period with no headroom, is a 400
  with the reason. Submit re-checks, because a draft saved days ago is measured against a moving salary.
  The basic cap used to count *everything owed on advances*; it now counts only advances repaid from the
  chosen period — the field is `same_period_advances` (it was `outstanding_advances`), which the shared
  headroom model reads with a fallback to the old key.
- **HR can skip or reduce the employee's loan installments for that period** so the advance fits. Sent
  as the write-only `loan_adjustments: [{loan, amount}]` (`0` = skip), accepted only from Salary Advance
  Management (My Advances gets "Loan adjustments can only be set by HR."), only on a DRAFT/PENDING
  advance. **A list — even an empty one — replaces what is saved; omitting the key leaves it alone**, which
  is why the form always sends it. Read back on the details response as `loan_adjustments[{loan,
  loan_name, scheduled_amount, amount}]`. Payroll applies it once the advance is approved.

**What the app does**

- `SalaryAdvanceManagementRepository.fetchAdvanceHeadroom` → `SalaryAdvanceManagementProvider.fetchAdvanceHeadroom`
  / `clearAdvanceHeadroom` (form state, independent of the list, with a request token). The answer is
  `null` while loading, so figures from the previous pick are never shown under the new one;
  `clearAdvanceHeadroom` doesn't notify, so the modal calls it from `dispose` (through a provider
  reference captured in `initState`).
- `SalaryAdvanceFormModal` order: company (create) → employee → pay period ("Repaid From") → date →
  loan installments (when the period recovers any) → limit card → amount → reason → remarks. It asks for
  the headroom when the period is picked, and again — debounced 400 ms, and not at all if the choices
  came back to what was last projected — when an installment choice changes. A period whose payroll is
  already approved for the employee **is** projected too, as on the web: the "already approved" card with
  Request Early Payout is shown only while the answer isn't `BLOCKED`; a `BLOCKED` answer (the salary is
  already paid, or nothing is left to pay) shows the headroom panel's "No advance is possible for this
  period" with the server's reason instead, since an early payout can't be raised either (the web's
  `AdvanceLimitAside` rule). Skipping the call hid `BLOCKED` and offered a button that would fail. The
  loans stay listed while a re-projection is
  in flight (`_loans`, a memo refreshed in `build`), and an employee or period change starts over.
- **Submit is blocked** while the payroll is approved, the period can't take an advance, the amount is
  over `max_requestable`, the headroom is loading, or an installment choice hasn't been projected yet. It
  is **not** blocked when the projection *fails* — the card shows the error with Retry and the server
  enforces the caps anyway; locking the form on a transient error would be worse than letting the
  server refuse.
- The payload is `{employee, advance_amount, advance_date, recovery_installments: 1,
  recovery_start_period, reason, remarks, loan_adjustments}`. Edit seeds the choices from
  `SalaryAdvanceDetailModel.loanAdjustments`, asks with `exclude_advance`, and says so when the draft
  was raised over installments ("saving switches it to a single period").
- The card is the Emergency Advance feature's `EmergencyAdvanceHeadroomCard`, updated rather than
  forked: the basic meter now measures `samePeriodAdvances`, adjusted loans appear in the ledger
  ("Car Loan: installment adjusted by HR ৳3,000.00 → ৳0.00") and an `EARLY_PAYOUT` answer gets its own
  title. The card now lists the projection's assumptions as teal and its warnings as amber
  `OutlinedInfoCard`s (amber is `shade800` in light mode only, plain amber text is unreadable there), and
  "See the projected payslip" opens the projection's breakdown under the card — `PayrollBreakdownView(projected: true)`,
  headed "Estimate" instead of Paid/Unpaid — and scrolls it into view (`Scrollable.ensureVisible` after the
  frame). The card owns that toggle; `initiallyShowPayslip` / `onShowPayslipChanged` let a parent that
  swaps the card for a spinner while re-projecting (`SalaryAdvanceHeadroomPanel`) keep it open. The amount
  field (`AdvanceAmountField`, formerly `SalaryAdvanceAmountField`) adds a slider and 25/50/75/Max quick
  picks once the limit is known; its slider snaps to ৳1 / ৳10 / ৳100 steps by limit size and always reaches
  the exact limit at the far end (a limit with cents is written with two decimals, never rounded up past
  it). `label` and `capMessage` let the emergency forms reuse it. `ChoiceChip`s stand in for the web's button group on the loan rows
  (`SegmentedButton` isn't used anywhere in the app).
- **Single-period wording** (`isSinglePeriodAdvance`, `recoveryPlanLabel` in `salary_advance_utils.dart`)
  replaces "Installment: ৳x × 1" on the list card and the Details tab's Recovery card
  ("Recovery Plan: Repaid in full from one salary", "Recovery Status: Awaiting payroll / Recovered") and
  in the Recovery and History tabs — all shared with My Advance, so it follows there too.
- Tests: `test/widgets/salary_advance_form_modal_test.dart` (a fake repository whose headroom answer
  depends on the installment choices it was sent: the limit, over-cap, Max, skip → re-projection → payload,
  approved / blocked / failed periods, edit seeding and Reset) and the headroom / `loan_adjustments`
  parsing in `test/models/salary_advance_models_test.dart`. The card's caption is upper-cased and the
  dropdown labels are rich text (`find.text('YOU CAN REQUEST')`, `find.textContaining(…,
  findRichText: true)`).

**Carried over to the other screens**

- **My Advances** got the same change (without HR's loan installment choices, which the employee endpoint
  refuses) — see its [case study](#my-advances-libscreenssalaryadvancemy_advances_screendart-my_advance_details_screendart).
  Until it did, a My Advance request with 2+ installments failed with a 400.
- **The early payout deep link.** When the period's payroll is approved, both advance forms offer
  "Request Early Payout", which opens the early payout create form pre-filled — the web's
  `early_payout_run` / `_employee` / `_reason` / `_remarks` query params, as a typed route argument
  instead. See [Early payout prefill](#early-payout-prefill-the-hook-for-other-screens) under My Early
  Payouts; it is also the hook the payroll feature will use.

#### Details screen

`salary_advance_details_screen.dart`, with its own `SalaryAdvanceDetailsProvider`. Three endpoints load
together and fail independently, each with its own `DataUiStatus`: `fetch-advance` (Details tab),
`employee-statistics?advance_id=` (Recovery and History tabs) and `{pk}/disbursements/` (Disbursements
tab). Signatories are not a tab: when the advance has approval layers, a Signatories icon in the app bar opens the
[signatory modal](#signatory-approval-modal) (`SignatoryDetailsSection.hrm`), where an approver can approve, reject or
override from the response's own `can_*` flags. The app bar is Signatories + Disburse + the PDF menu, so the three are
compact icon buttons.

- **The provider is scoped to the route**, not registered in `main.dart`: `SalaryAdvanceDetailsScreen`
  is a thin widget that creates a `ChangeNotifierProvider` and builds the real view under it. The
  History tab opens *another* advance's details page on top of this one, and one app-wide provider
  would have the pages overwrite each other's state. The cost: a bottom sheet is built under the
  navigator, not under the page, so it **can't `context.read` this provider** — the Disburse modal is
  handed the instance (`pickers: provider`), and the audit-history sheet listens with a
  `ListenableBuilder`. Route arguments are `SalaryAdvanceDetailsArgs(advanceId, companyId)` because
  the details response has no company id and the ERP account pickers need one (the statistics'
  `employee.company_id` is the fallback).
- **Edit reuses `SalaryAdvanceFormModal`** with `initialDetails` (employee read-only, no company field;
  its headroom is asked with `exclude_advance` and the draft's saved loan choices — see
  [Pass 4](#pass-4-single-period-advances-and-the-advance-headroom)). The modal still reads the *list*
  provider for its option lists and headroom, which is app-wide.
  Update is `PUT` (partial); a refusal comes back as a 404 with `{"error"}`.
- **Disburse** is an app-bar action gated on `disburse` **and** the response's `can_mark_as_paid`
  **and** the disbursements having loaded (the outstanding amount is unknown otherwise, and a button
  that silently disappears on a failed load is how that bug hid on the web). The single payout sends
  its cheque fields in a nested `cheque` object, exactly like the batch (the server has always read
  `data['cheque']`; the app used to send them flat, so a single cheque payout lost its book and payee);
  the modal stays open on a failure so ERP's message can be read and the form corrected.
- **Void** takes the *disbursement* id. A disbursement paid in a bulk batch shares its voucher, and a
  voucher can't be partly reversed: the first call is refused (400, nothing changed) with
  `code: SHARED_VOUCHER`, `voucher_no` and `siblings[]` (see
  [Pass 5](#pass-5-part-payment-skippable-outstandings-and-the-structured-void) — the message no longer names
  `void_siblings`, which the app used to rely on). The provider returns
  `SalaryAdvanceVoidStatus.needsSiblingConfirmation` carrying them; the screen lists everyone who goes down
  with it in a confirm dialog and repeats with `void_siblings: true`. On success the toast is
  `SalaryAdvanceVoidResult.summary`, and any `needs_attention` lines (e.g. a cheque already presented
  at the bank) go in a dialog, not a toast — the void worked, but a person still has to act. The four
  result lists are plain strings; `voided_with_it` holds *disbursement* ids. (The web's
  `voidOutcomeMessage` reads `voucher_no`, which this endpoint doesn't send — it's
  `reversed_by_voucher_no` — so the web never names the reversing voucher; don't copy that.)
- **PDFs.** The application is `salary-advances/{pk}/application/pdf/` (view permission suffices);
  the `.../employee/{pk}/...` path in the first API doc is the employee self-service route and 403s
  for management users. `application/templates/` decides whether the menu offers a template choice
  (only when the company doesn't enforce its default *and* more than one is active); a failed call
  just means no choice. The Advance Statement needs `export`. Both go through `DownloadManager`.
- **Vouchers** open the Accounting voucher screen by `journal_entry_id`
  (`AppRoutes.accountingVoucherDetails`). `SUBMITTED` reads "Awaiting posting", not "Posted" — it
  isn't in the ledger until Accounting posts it. A legacy back-filled disbursement has no voucher by
  design and can't be voided; it says so rather than looking like a failed posting.
- **Shared disbursement form.** `SalaryAdvancePaymentController` (state) + `SalaryAdvancePaymentSection`
  (UI) are the payment half of both disburse modals; each modal adds only what differs (batch items and
  per-employee cheque payees, or an amount and a payee name) and builds its own request from
  `baseFields()`. The ERP picker lists live in `SalaryAdvanceErpPickersMixin`, mixed into both
  providers, so the section takes either as `pickers`.
- Tests: `test/models/salary_advance_models_test.dart`, `test/providers/salary_advance_details_provider_test.dart`
  (the void flow), `test/widgets/salary_advance_form_modal_test.dart` and
  `test/widgets/salary_advance_details_screen_test.dart` (a fake `PermissionsProvider` subclass +
  fake repository is enough to render the whole screen), and for [Pass 5](#pass-5-part-payment-skippable-outstandings-and-the-structured-void)
  `test/widgets/salary_advance_disburse_modal_test.dart` and `test/widgets/disbursement_void_flow_test.dart`.

#### Pass 5: part-payment, skippable outstandings and the structured void

Triggered by web `d2dbd804a`, `565fc1c46`, `3bfad91e9` (+ `e1018fb66`, `c75db40fa`, `67062571a`, `36fce703f`) and backend
`d3f9a8b5`, `5a3247e4`, `e02b1cc2`, `1bccd353`, `7c2d93f7` of 2026-11-09 → 11-10. Read from the diffs; **not run against a
live server**.

**Part-payment (`PARTIALLY_DISBURSED`).** An approved advance can be paid out in several disbursements. The status sits between
`APPROVED` and `DISBURSED` (the latter now means *fully* paid; a void falls back to `PARTIALLY_DISBURSED` or `APPROVED`).
Payroll recovers a part-paid advance only up to what has been paid out (`remaining_balance` is capped at the model's
`disbursed_amount`). List and detail responses gain `disbursed_total` and `outstanding_to_disburse` (the emergency payout's
`resolution.advance` gains `outstanding_to_disburse` too). `can_mark_as_paid` is now true for both statuses, so the Disburse action
and the row selection follow the server.

- *Models:* `SalaryAdvanceListItemModel` (`disbursedTotal`, `outstandingToDisburse` — falls back to the whole `advance_amount`
  on a server that sends neither — `isPartiallyDisbursed`, `isDisbursable`), `SalaryAdvanceDetailModel` (the same two strings,
  `hasDisbursement`), `EmergencyAdvanceLinkedAdvance.toDisburse`.
- *List:* a part-paid card adds "Disbursed … • Left to disburse …"; both statuses can be long-pressed / selected.
- *Details card:* "Disbursed Amount" (`৳2,000.00 (৳3,000.00 left to disburse)`), shown once money has gone out or the advance is
  approved. Remaining Balance stays the plain `remaining_balance` (the web briefly showed `outstanding_to_disburse` there and
  reverted it in `36fce703f`).
- *Bulk disburse:* a "Pay now" field per selected advance (`disbursementAmountError`: up to 2 decimals, > 0, ≤ what is left —
  the server's checks), "Left after", a total in the header, `items[].disbursed_amount` per row, and one voucher for the batch.
  Advances open on **cash** (`SalaryAdvancePaymentController(initialMethod:)`), as the web's advance pages do; loans stay on bank.
- *Single disburse:* hint "Lower it to pay part now and the rest later"; the recovery note is a parameter
  (`recoveryNote`, "Payroll recovers what has been disbursed so far, from the recovery period on"); the toast is just "Disbursement
  recorded." (a disbursement no longer resolves the emergency record by itself). The emergency payout page now offers
  `advance.toDisburse`, not the whole `advance_amount`.

**Skippable outstandings (HR only).** `advance-headroom/` takes `outstanding_skips=<JSON [{run, key, source}]>` (omitted = as
saved on the excluded advance; `[]` = none) and the `headroom` carries `outstandings[]` (`{run, key, source, family, amount,
period_name, skipped}`; `source` is `ADVANCE:<id>`, `LOAN:<id>` or blank). A skip names one item, because a category can hold
several debts. **It only raises the limit**: payroll still collects the arrear, and any shortfall becomes a new outstanding.
The advance saves them (`outstanding_skips` on create/update, write-only; the details response returns them), the server drops
skips that are no longer owed instead of refusing, and refuses them outright once the advance is approved or from My Advances.

- `EmergencyAdvanceHeadroomOutstanding` (+ `figures.outstandings`, `skippedOutstanding`) and `SalaryAdvanceOutstandingSkip`
  (the saved triple; `id` is `run|source|key`); `SalaryAdvanceOutstandingSkipsEditor` + `outstandingSkipsPayload` in
  `salary_advance_headroom_widgets.dart` (grouped by category, Include / Skip per item, Reset).
- The form re-projects like the loan installments: one 400 ms debounce (`_scheduleReprojection`) compares *both* payloads with
  what the headroom was last asked, submit is held back while either is pending, and both are always sent (so a stale choice
  can never be priced in). A new employee / period clears them; an edit seeds them from the draft. The headroom card's ledger gains
  "Outstanding not counted in this limit". The editor is hidden when the period's payroll is approved (an early payout is the
  way), as the web does.

**The structured void refusal.** Backend `1bccd353`: a void **requires a reason** ("Give a reason for voiding this
disbursement"), and a voucher shared with other disbursements is refused with a body the UI can use —
`{error, code: 'SHARED_VOUCHER', voucher_no, siblings: [{disbursement_id, parent_id, employee_id, employee_name, amount,
disbursement_date}]}` — instead of a sentence naming `void_siblings`. Advances and loans share it.

- `SalaryAdvanceVoidAttempt.fromRefusal(ApiException)` recognises `details['code'] == 'SHARED_VOUCHER'` (and, for an older
  server, the old wording) and carries `voucherNo` + `siblings` (`SharedVoucherSibling`). **Both providers use it** — the old
  text match would have stopped working the moment this backend shipped, turning a recoverable refusal into a dead-end toast.
- The flow itself moved out of the two details screens into **`runDisbursementVoidFlow`**
  (`screens/salaryAdvance/utils/disbursement_void_flow.dart`, formerly the loan-only `runLoanVoidFlow`): reason (required — the
  dialog does not close on an empty one) → on a shared voucher, "Void All N Disbursements?" listing this one and each sibling with
  its amount → "Needs Attention" dialog. A refusal with no siblings listed falls back to the backend's own message.

**Attendance.** My Regularization Request no longer offers *On Leave* or *Half Day* as the requested status in its create and
edit forms (web `30dbf889f`; they come from a leave application): `myRegularizationRequestableChoices`. Only the two forms are
filtered — the list filter and every label still use the full map, so an existing request holding one of them reads correctly.
Backend `8e876542` (exit dates follow the last working day) is server-side — **but it is not what production does, and the app does not follow
it**: see *Exit dates* under [Employee Offboarding](#employee-offboarding-libscreensoffboarding) (corrected 2026-11-22).

**Not carried over:** the web's `StatusBadge` and shared `ActionConfirmModal.confirmDisabled` have no app counterpart (the
status chip is `salaryAdvanceStatusColor`; the void dialog validates on confirm instead).

### My Advances (`lib/screens/salaryAdvance/my_advances_screen.dart`, `my_advance_details_screen.dart`)

The employee's own view of [Salary Advance Management](#salary-advance-management-libscreenssalaryadvance) (feature
key `my-advances` = `PermissionFeature.myAdvances`, sidebar entry already under `salary-advance`, priority 2). The API is in
`my_advances_api_doc.txt` — written from the backend viewset and the web pages, because no doc was supplied; the web's
`my-advances/page.jsx` and `[id]/page.jsx` were the spec. Files: `models/salaryAdvance/my_advance_models.dart`,
`MyAdvanceRepository` (over `SalaryAdvanceRepositoryBase`), `MyAdvancesProvider` (app-wide), `MyAdvanceDetailsProvider`
(route-scoped), `MyAdvanceFormProvider` (owned by the form modal), `MyAdvanceActionsMixin`, `modals/my_advance_form_modal.dart`,
`utils/my_advance_widgets.dart`. Tests: `test/models/my_advance_models_test.dart`, `test/providers/my_advance_providers_test.dart`,
`test/widgets/my_advance_form_modal_test.dart`, `my_advances_screen_test.dart`, `my_advance_details_screen_test.dart`, with the
shared fakes in `test/helpers/my_advance_fixtures.dart`.

- **It is not the management screen with a filter.** An employee does not hold `salary-advance-management`, so none of its routes
  answer them: `employee-statistics` (the recovery schedule), `fetch-advance` and the application PDF without `/employee/` all 403.
  The self-service routes are `salary-advances/employee/…` (`myAdvance*` in `api_endpoints.dart`), and the **schedule comes from
  the portfolio** (`my-portfolio/`), the one call the whole list screen is built from: totals, next deduction and the
  advances split into active / pending / history. Check which feature a backend route is guarded by before reusing an endpoint
  from the HR twin.
- **Reuse is the point** (the same lesson as [My Leave Requests](#my-leave-requests-libscreensleavemanagementmy_leave_requests_screendart-my_leave_requests_list_tabdart-my_leave_request_details_screendart)):
  the response shapes are the management ones, so the details page is `SalaryAdvanceDetailsCards` (extracted from the management
  Details tab and now used by both) and its Recovery tab is `SalaryAdvanceScheduleTab` fed by `MyAdvanceEntry.toScheduleStats()`. A
  nullable `onOpenVoucher` was added to the shared schedule tab: with none, `SalaryAdvanceVoucherLink` renders the same chip but not
  tappable, because an employee has no business in Accounting.
- **Every tab is a plain list of `MyAdvanceCard`s** — the app's list-card convention: chips + the amount on the left, the card's
  actions in a `PopupMenuButton` at the top right, the whole card tapping through to the details page. An action whose callback is
  null isn't in the menu, and with none the button is absent (a Pending request, or a Draft the employee has no permission on). The
  card shows everything relevant without opening it: status, amount, date taken, installment plan, the **next recovery** (the first
  current/future period with something due — `MyAdvanceEntry.nextDue`), recovery progress, recovered and outstanding. Progress is
  only shown once money has been paid out (DISBURSED / PAID / RECOVERED). **Don't port the web's "pick one advance, then see its
  schedule below" strip** (`ActiveLoanSelector`): on a phone it turns a list into a master/detail pair and hides the other
  advances; a tile grid and a chip row were both tried and dropped. The schedule lives on the details page.
- **Repository base.** The three HTTP helpers every salary-advance repository needs (`getJson`, `decodeOrThrow`, `download`) moved
  out of `SalaryAdvanceManagementRepository` into `SalaryAdvanceRepositoryBase`, the way the early-payout repositories already
  share `EarlyPayoutRepositoryBase`.
- **Create produces a Draft** and opens its page, where it is submitted (as in My Encashment / My Early Payouts); the form's button
  says plainly *Submit Request* (*Save Changes* when editing) and the form carries **no explanatory note** about drafts under
  it — the user knows the flow. That is a deliberate difference from My Encashment, whose create button is *Create Request* so
  it isn't read as sent-for-approval; follow the product's call per feature rather than assuming one label. A Draft in the Awaiting Approval tab can also be edited, submitted or
  deleted in place; each action needs the permission **and** the row's `can_*` flag. Submit and delete confirm first (an employee
  can't withdraw a submitted request). The portfolio row is a summary shape, so Edit fetches the full record first
  (`fetchForEdit`) — same as the web.
- **The form** (`MyAdvanceFormModal`) is the management form minus company, employee and HR's loan installment choices. Its pay
  periods come from `employee/fetch-employee-utils/?pay_period=true&company_id=` (the company is required, and is the portfolio's),
  judged against the caller's own payroll: a period whose payroll is already approved carries `approved_payroll_run_id`, and the
  form shows the amber warning, disables submit and offers **Request Early Payout**, which opens My Early Payouts *on top of* the
  sheet (so the typed form survives) with the request pre-filled (`EarlyPayoutPrefill`: the run, the company, the period name, the
  reason and remarks typed so far). `MyAdvanceFormProvider` owns the lookup and — like the management form's — the **advance
  headroom** (`employee/advance-headroom/?recovery_start_period=&exclude_advance=`; no `employee`, no `loan_adjustments`), and is
  created *by the modal*, so the same form opens from the list and from the details page without either provider carrying it — a
  modal can't read a route-scoped provider (see [§7](#details-screen-with-tabs)). The rules are the management form's
  ([Pass 4](#pass-4-single-period-advances-and-the-advance-headroom)): no installment count (the payload always says
  `recovery_installments: 1`, and a draft raised with installments says saving switches it), the limit card and
  `AdvanceAmountField` once a period is picked, submit held back while the amount is over the limit / the period can't take
  an advance / the projection is loading but **not** when it merely failed, and an approved period is projected too — its early payout notice gives way to the headroom panel's "No advance is possible" when the answer is `BLOCKED` (salary already paid), as on the web. A headroom
  answer of `EARLY_PAYOUT` (the period wasn't flagged but the engine says the payroll is approved) offers the same early payout
  button, with the run from `projection.payroll_run.id`. The payload has no `loan_adjustments` key — the server refuses it here.
  The cards say "Repaid in full from one salary" for a single-period advance and keep "Installment: ৳x × n" for the older ones.
- **Details page.** Route-scoped `MyAdvanceDetailsProvider`, route args `MyAdvanceDetailsArgs(advanceId, companyId)`. Two
  independent slices (the advance; the portfolio for the schedule) so a failed schedule leaves the advance readable. Tabs: Details,
  Recovery, plus a view-only Signatories icon in the app bar (opens the [signatory modal](#signatory-approval-modal), `.viewOnly`)
  once approval layers exist — the requester can see who still has to sign. Edit /
  submit / delete are FAB actions; the application PDF is an app-bar icon needing only `view`, with a template menu when the
  company allows a choice. No audit history (its endpoints are management-only). The list refetches when the page pops, instead of
  the two providers knowing about each other.
- **Judgment calls / gotchas.**
  - *Active* means DISBURSED or PAID. An **APPROVED** advance still waiting to be paid out lands in **History** (the web does the
    same), so that tab's caption says so rather than copying the web's "recovered, rejected or cancelled".
  - No `purpose` field in the form, matching the web.
  - The tab bar scrolls sideways on a phone, so tests `ensureVisible` before tapping later tabs (a card's menu is opened by tapping its `PopupMenuButton<void>`; only a Draft has one on the Awaiting Approval tab); the `ExpandableFab` is
    tapped through its inner `FloatingActionButton` (the widget spans the whole menu, so its centre is empty space).
  - `AppShell` can be rendered in a test with a `FakeAuthProvider` and a `FakePermissionsProvider` whose `featureDataUiStatus` is
    `loaded` — the drawer isn't built until opened.
  - Re-pumping a second provider tree in the same test reuses the first tree's `State` (same widget types, same position), so a
    scenario that needs different permissions is its own test.
  - Not exercised against a live backend: the response shapes are read from the backend code and the web, not from a running server.

### Loan Management & My Loans (`lib/screens/loan/`)

The lending twin of [Salary Advance Management](#salary-advance-management-libscreenssalaryadvance) and
[My Advances](#my-advances-libscreenssalaryadvancemy_advances_screendart-my_advance_details_screendart): same
screens, same actions, same disbursement contract. Built in one pass from the backend's `service_payroll/urls.py`,
`loan_viewset.py` / `loan_employee_viewset.py` / `utils_loan_statistics.py` and the web's
`loan/loan-management/page.jsx`, `[id]/page.jsx`, `loan/my-loans/page.jsx`, `[id]/page.jsx` (feature keys
`loan-management` = `PermissionFeature.loanManagement`, `my-loans` = `PermissionFeature.myLoans`; the sidebar
entries already existed, `resolveRoute` maps them). The API is in `loan_management_api_doc.txt` and
`my_loans_api_doc.txt`, written from the code. **Read the two Salary Advance case studies first** — this one only
records what differs and what is shared.

**Files**

| Layer | Files |
|---|---|
| Models (`lib/models/loan/`) | `loan_management_models.dart` (utils incl. `LoanTypeOptionModel`, list, Pay Period Detail, `LoanSuggestedStart`), `loan_details_models.dart` (`LoanDetailModel`, `LoanScheduleStats`, `LoanHistoryEntry`, `LoanEmployeeStatistics`, `LoanAmortization`), `my_loan_models.dart` (`MyLoanPortfolio`, `MyLoanEntry`) |
| Repositories (`lib/repositories/loanRepositories/`) | `LoanManagementRepository`, `MyLoanRepository` — both over `SalaryAdvanceRepositoryBase` |
| Providers (`lib/providers/loanProviders/`) | `LoanManagementProvider` (app-wide), `LoanDetailsProvider` (route-scoped), `MyLoansProvider`, `MyLoanDetailsProvider`, `MyLoanFormProvider` (owned by the form modal), `MyLoanActionsMixin` |
| Screens | `loan_management_screen.dart`, `loan_details_screen.dart`, `my_loans_screen.dart`, `my_loan_details_screen.dart` |
| Modals | `loan_form_modal.dart` (create + edit, HR), `my_loan_form_modal.dart`, `loan_disburse_modal.dart` (bulk), `loan_pay_period_modal.dart`, `loan_overview_modal.dart` |
| Utils | `loan_utils.dart` (route args, status wording, `checkLoanTerms`, `estimatedInstallment`), `loan_form_widgets.dart` (`LoanTypeReferenceCard`, `LoanTermsFields`), `loan_details_cards.dart`, `loan_details_tabs.dart`, `my_loan_widgets.dart` |
| Tests | `test/helpers/loan_fixtures.dart` (JSON builders + both fake repositories), `test/models/loan_models_test.dart`, `test/utils/loan_utils_test.dart`, `test/providers/loan_providers_test.dart`, `test/widgets/loan_management_screen_test.dart`, `loan_details_screen_test.dart`, `loan_form_modal_test.dart`, `loan_modals_test.dart`, `my_loans_screen_test.dart`, `my_loan_details_screen_test.dart`, `my_loan_form_modal_test.dart` |

**What is reused, not forked** (the two backends share a base, so the shapes are identical):
company / employee / pay-period option models, the ERP account models and `SalaryAdvanceErpPickersMixin`
(now typed over a small `ErpDisbursementLookups` interface that both repositories implement), the disbursement,
voucher, void-result, batch-result and application-template models, `SalaryAdvancePaymentSection` /
`SalaryAdvanceDisburseModal` (a new `title` parameter: single loan payout is the same form), the
`SalaryAdvanceDisbursementsTab` (new `noun` parameter), `SalaryAdvanceVoucherLink`, `SalaryAdvanceVoidAttempt`, and the
tab chrome — `detailsTabStateSlivers`, `DetailsTabScroll`, `DetailsSummaryTile`, `DetailsFigure` were private helpers
of `salary_advance_details_tabs.dart` and are now public for exactly this reason. The **Overview** is the advance
overview made generic: `BorrowingOverviewModal` (in `salary_advance_overview_modal.dart`) takes the provider's
status/error/data as callbacks and a `showByType` flag; `SalaryAdvanceOverviewResponse` gained `byType`. Do the same
for the next lending-shaped module rather than copying the 650-line modal.

**Where loans differ from advances**

- **Real terms, not a headroom.** A loan has a type (with an interest rate, a tenure ceiling and an amount ceiling),
  an amount, installments and a repayment start date — there is no `advance-headroom`. The form instead warns, live,
  against the *selected type's* ceilings (`checkLoanTerms`) and previews the monthly installment (flat interest, as the
  web does). `max_loan_amount` is `null` for a percentage-of-salary type: say "Based on salary" and check nothing
  client-side; the server works it out.
- **The rate is never typed.** Picking a type sets it (shown read-only; sent on create only — the web's edit payload
  omits it).
- **A reason is mandatory** (since 2026-12-09, API `c3f75204`, web `f5c286bef`). `EmployeeLoanSerializer` refuses a
  create without a non-blank `reason` (*Reason is required.*) and an update that sends a blank one; an update that
  leaves the key out still passes. Both forms send it trimmed, so a draft saved before the rule has to be given a
  reason when it is next edited. As on the web, HR's form has **Reason and Remarks**, while the employee's has
  **Reason only**: it sends no `remarks` key, so the PATCH keeps whatever is saved. `LoanTermsFields` takes the hint
  (`reasonHint`) and leaves Remarks out when `remarksController` is null.
- **Suggested repayment start.** Picking an employee **and** a type asks `suggestive-recovery/` and fills the date. The
  web calls a helper that doesn't exist in its API file, so it silently never fills it; the app does. Only on create
  (an edit keeps the saved date); a token drops an answer for a pick since changed. My Loan's twin has no employee
  param.
- **The list filters on a pay period server-side**, and the pay period *overrides* `start_date`/`end_date`. So
  (unlike advances, where the period fills the dates) a pay period and a date range are **alternatives**: picking
  one clears the other, in the provider, and the screen mirrors that into the drawer's date fields.
- **Disbursing opens on Cash**, and a cheque names its pages — see [Cheque pages](#cheque-pages-loan-and-advance-disbursements).
- **PATCH, not PUT**, for update. Update failures come back as 404 `{"error"}` (the message is shown, not "not found").
- **Disbursable = APPROVED, DISBURSED or ACTIVE** (a part-paid loan is ACTIVE). Compared upper-cased: two serializers
  disagree on casing. The details page also needs `outstanding_to_disburse > 0`, and — like advances — shows Disburse
  disabled with the reason while that amount is unknown rather than hiding it.
- **Statuses** are DRAFT/PENDING/APPROVED/DISBURSED/ACTIVE/COMPLETED/REJECTED/CANCELLED (`loanStatusLabel/Color`).
  Payroll recovers only from DISBURSED/ACTIVE: approval authorises paying, it does not pay.
- **Repayment schedule rows can be `skipped`** (payroll suspended that period's deduction — neither paid nor missed);
  the Pay Period Detail also lists `skipped_entries` ("would have paid"). The pay-period figure of a processed period
  is `amount_paid` (the web reads `amount_recovered`, which a loan never carries — don't copy that).
- **Amortization tab** (`installment-schedule/`) exists only when the loan has rows — with interest off, the default,
  none do, so offering the tab would be an empty table on every loan. The tab count of the details screens is therefore
  dynamic (`DefaultTabController` re-creates its controller when `length` changes). `interest_enabled == false` with
  rows means the company switched interest off since: the tab warns payroll isn't recovering against it.
- **Details page** has Details / Repayment / [Amortization] / Disbursements / History. The company for the ERP
  pickers is the response's own `company_id` (advances had to take it from the route), with the route argument as a head
  start. The void flow (reason → batch-sibling confirm → needs-attention dialog) is `runDisbursementVoidFlow`
  (`salaryAdvance/utils/disbursement_void_flow.dart`), shared with the advance details screen — see
  [Pass 5](#pass-5-part-payment-skippable-outstandings-and-the-structured-void).
- **Create button wording.** My Loans says *Create Loan Request* (it saves a Draft, which the web form says too), unlike
  My Advances' *Submit Request*. The web's confirm-before-save dialog on the employee form was not ported (the Draft is
  reversible), same as My Advances.
- **My Loans** is the My Advances screen with loans: one portfolio call drives everything; active = DISBURSED/ACTIVE,
  an APPROVED loan awaiting payout is in History; cards (not the web's "pick one loan" strip); the schedule comes from the
  portfolio (an employee can't call `employee-statistics`); the form owns `MyLoanFormProvider` (loan types, searchable /
  paged, scoped to the portfolio's company). Cards note a skipped deduction.

**Gotchas**

- A failing `dart format lib/screens/loan` reformatted `loan_reports_screen.dart`, which wasn't part of this work —
  format only the files you touched (and `git checkout` anything else it changed).
- Test dates: the loan date defaults to *today*, so a fixed suggested repayment date goes stale and trips "cannot be
  before the loan date" once the calendar passes it. `soonAfterToday` in `loan_fixtures.dart` is always 45 days ahead.
- The test font is wider than the real one: `SelectionModeBar` and the KPI grid overflow in tests that enter selection
  mode or open the summary sheet — those tests ignore only `overflowed` errors (`_ignoreOverflow`).
- A tab that starts off-screen on a 420px window needs `drag(find.byType(TabBar), …)` before tapping.
- Not exercised against a live backend: shapes are read from the serializers and the web, not from a running server.
- Deferred: nothing from the web's two pages is missing apart from the confirm dialog above; the
  [loan calculator](#loan-calculator-libscreensloanloan_calculator_screendart) is its own case study, and loan types /
  repayments are separate features.

### Loan Calculator (`lib/screens/loan/loan_calculator_screen.dart`)

Four what-if tools — **Installment**, **Schedule**, **Eligibility**, **Early Settlement** — that compute and save
nothing. Built from `service_payroll/urls.py` (`calculator/…`), `views/loan/loan_calculator.py`,
`utils/utils_loan.py` and the web's `loan/loan-calculator/page.jsx` (feature `loan-calculator` =
`PermissionFeature.loanCalculator`, actions `view` + `calculate`; the sidebar entry already existed, `resolveRoute`
maps it). The API is in `loan_calculator_api_doc.txt`. It is the first screen here with **no list and no details
page**: a tab bar of four independent forms, each with its result under it.

**Files:** `lib/models/loan/loan_calculator_models.dart` (`LoanCalculationMethod`, one result model per tool),
`lib/repositories/loanRepositories/loan_calculator_repository.dart` (the four POSTs + `fetchUtils` over `calculator/utils/`),
`lib/providers/loanProviders/loan_calculator_provider.dart`, `lib/screens/loan/loan_calculator_screen.dart` (shell,
permission gate, `TabBar`), `utils/loan_calculator_tabs.dart` (Installment, Schedule),
`utils/loan_calculator_lookup_tabs.dart` (Eligibility, Early Settlement), `utils/loan_calculator_widgets.dart`
(form card, Calculate/Clear row, result card, figure grid, shared inputs). Tests: `test/helpers/loan_calculator_fixtures.dart`,
`test/models/loan_calculator_models_test.dart`, `test/providers/loan_calculator_provider_test.dart`,
`test/widgets/loan_calculator_screen_test.dart` (+ a seeded-form group in `loan_form_modal_test.dart`).

- **A calculator is a result, not an error.** `CalculationState<T>` (idle / running / done + result) per tool, with
  **no error string**: a failed run is a toast (the web's message) and the card falls back to its empty state. A token
  per tool drops an answer that lands after Clear or a newer run; picking another employee / type / loan drops the
  verdict that was about the old one.
- **Inputs live in the tab, results and picks live in the provider.** Each tab is `AutomaticKeepAliveClientMixin` so
  what was typed survives a tab switch (the web keeps all four forms' state); the provider holds what must outlive the
  tab or be cleared by something else — the results, and the picked employee / loan type / loan, which belong to the
  company and are cleared with it. Test consequence: kept-alive tabs stay in the tree, so a label alone (`Loan Amount`)
  is ambiguous — scope finders `find.descendant(of: find.byType(LoanScheduleTab), …)`.
- **Lookups are the calculator's own, flag-based and paged.** `calculator/utils/` (permission `loan-calculator → view`,
  so a calculator-only user never meets a 403) follows the new utils convention: `static=true` → companies (and the
  calculation methods); `employee=true` → paged `employees` (+ `employee_search`, `employees_page`); `loan_type=true` →
  `loan_types` (active only, up to 200, with `max_loan_calculation_type`, `max_loan_percentage`, `interest_method`;
  `loan_type_search`); `loan=true` → `loans` (DISBURSED / ACTIVE only; `loan_search`, `loans_page`). The provider fetches
  the companies, then **one batched call** (`fetchLookups`) for employee + loan type + loan; the settlement dropdown is a
  server-searched, paged `LoanSettlementOption` list (`searchLoans` / `loadMoreLoans`), and the picked loan is kept apart
  from the list so a new search doesn't lose it. The repository drops the other lists' flags from a carried `next` page
  query. `LoanManagementRepository` is now only the second dependency (`loanRepository`) used to post **Apply for This
  Loan**. The old design borrowed Loan Management's routes (`loan-management → view`) and so 403'd calculator-only users.
- **Early settlement lists what payroll can recover.** The backend's `loan=true` flag returns DISBURSED *and* ACTIVE loans
  in one list (a loan paid out but not yet deducted from is still settleable), so there is no longer a two-call merge.
- **A PERCENTAGE loan type has no fixed ceiling.** `LoanTypeOptionModel.maxLoanAmount` is forced to null for those types
  (the web ignores it too); the eligibility check validates against `maxLoanPercentage` of salary on the server.
- **Eligibility validates against the type's ceilings before asking**, through the same `checkLoanTerms` and
  `LoanTypeReferenceCard` as the loan form — the check route itself ignores the repayment-period ceiling, and the
  web's calculator mirrors the form so it "cannot propose a tenure the application would reject". The tenure is always
  sent (it prices the debt-to-income check; without it the estimate uses the type's *maximum* tenure and flatters it).
  An unknown employee/type is a 200 with only a `reason`: `LoanEligibilityResult.hasAssessment` is false and the card
  shows the verdict and reason with no empty figure tiles.
- **Apply for This Loan is the loan form, seeded** — not a second creation path. `LoanFormModal(seed: LoanFormSeed(…))`
  opens the create form pre-filled (employee, type, recommended amount, tenure), without the company dropdown (the
  calculator's company is decided), then fills the type's rate and asks for the suggested repayment start like a
  hand-picked create. The mandatory reason is the one thing the user still has to type. The calculator provider posts the popped payload to `LoanManagementRepository.createLoan` itself
  (not via `LoanManagementProvider.createLoan`, which re-fetches a list that may never have been opened) and toasts; it
  needs `loan-management → create`, checked in the same permission call — without it the eligible result says so.
- **Money arrives as strings.** The calculator returns raw `Decimal`s through the plain JSON encoder (the serializer-backed
  loan routes send numbers), so every model reads figures through `_asDouble`. Rates show without trailing zeros
  (`calculatorPercent`: 18.2%, not 18.20%).
- **Schedule rows are cards, built lazily** (`SliverList.builder`; up to 600 rows) under a `SliverList.list` that holds
  the form and the summary — a table with six columns does not fit a phone, and the loan details' installment cards
  already set the look.
- **Known backend difference** (documented, not "fixed"): the calculator's Flat Rate treats the rate as *annual*
  (12% over 6 installments = 6% of the principal); loan creation and the form's preview charge the rate once over the
  whole loan and round the installment to whole units. They agree at 12 installments and differ otherwise.
- Not exercised against a live backend: shapes are read from the serializers and the web.

### Loan Types (`lib/screens/loan/loan_types_screen.dart`)

The catalogue Loan Management and the calculator read their types from. Feature `loan-types` (`PermissionFeature.loanTypes`, route
`AppRoutes.loanTypes` = `/loan/loan-types`; the sidebar entry already existed). It was left out while the backend was the old
`fetch-loan-type` / `fetch-by-company` style; the viewset now follows the new conventions (`/api/service_payroll/loan-types/`: `utils`,
`fetch-all`, `{pk}/details|update|delete|history`, `create`, `model-history`). A copy of [Bonus Types](#bonus-types--bonus-records-libscreenssalary)
in shape: company-scoped list with filters → details page → one create / edit modal, with audit history.

**Files:** `models/loan/loan_type_models.dart` (`LoanTypeModel`, `LoanTypeDetailModel`, `LoanTypesListResponseModel`, `LoanTypeUtilsResponse`, the built-in
choice lists), `repositories/loanRepositories/loan_type_repository.dart`, `providers/loanProviders/loan_type_provider.dart` (app-wide list) and
`loan_type_details_provider.dart` (route-scoped), `screens/loan/loan_types_screen.dart` (+ `LoanTypeListCard`), `loan_type_details_screen.dart`,
`modals/loan_type_modals.dart` (`LoanTypeFormModal`), `utils/loan_type_utils.dart` (labels, limits, `validateLoanTypeForm`). Company, history and choice
models are the salary types' (`SalaryTypeCompanyModel`, `SalaryTypeChoice`, `SalaryTypeHistoryByIdData`). Tests: `test/helpers/loan_type_fixtures.dart`,
`test/models/loan_type_models_test.dart`, `test/providers/loan_type_providers_test.dart`, `test/widgets/loan_type_screens_test.dart`.

- **Choices come from `utils/?static=true`** — companies plus `repayment_types`, `max_loan_calculation_types`, `interest_methods` as `{VALUE: label}` maps.
  The app has built-in lists (`defaultLoanRepaymentTypes` …) that a missing key leaves in place, so the details page's edit form, which loads utils
  best-effort, still has its dropdowns when that call fails.
- **The code is the server's.** `loan_code` is generated on create (sending one is refused), and neither it nor the company can change afterwards, so the
  edit payload carries neither; the company dropdown exists on create only.
- **Fixed vs percentage.** A FIXED type sends `max_loan_amount` and a null percentage; a PERCENTAGE type sends `max_loan_percentage` and a null amount (the
  form clears whichever the type does not use). The percentage is capped at **999.99** in the form: the serializer's message says 1000 but the column is
  `max_digits=5, decimal_places=2`. Name ≤ 100 chars, repayment period ≥ 1 month, interest rate 0–100 (annual). The same limit-type / interest-method
  fields now also reach `LoanTypeOptionModel` for the loan forms and the calculator.
- **Delete is refused once a loan exists** ("Deactivate it instead"); the page shows the backend's message and stays. Filters: `is_active`, `allow_multiple`,
  `repayment_type`, `max_loan_calculation_type` (sent as the app's `limitType`), `interest_method`, `search`. Reading the list also works with
  `loan-calculator` / `loan-reports` view, but the screen itself is gated on `loan-types → view`.
- **The details route takes an `int` argument** (`AppRoutes.loanTypeDetails` = `/loan/loan-types/details`).
- Not exercised against a live backend: shapes are read from the serializers and the web page.

### Employee Leave Management (`lib/screens/leaveManagement/`)

Built in two passes: list screen first (filters/search/pagination/bulk approve-reject/export/audit
history), details screen + create/edit form modal added second, once the detail/create/update API
shapes were confirmed.

- **Leave runs its own approval chain — not ERP's, not HRM's bridge.** The detail response's `approvals[].all_signatories[]`
  (line manager → department head → signatory layers, each with `approval_id` and per-signatory `can_*` flags) is parsed
  by `SignatoryDetailModel.leaveLayersFromJson` into the shared entry, and `EmployeeLeaveRequestDetailModel.approvals`
  keeps it. Approve / reject / override-approve / override-reject are `POST leave-management/{approval_id}/…` — the id is the
  **approval row's**, never the request's — and unlike ERP/HRM they enforce the feature's `approve` / `reject` /
  `override` permissions, so `EmployeeLeaveManagementDetailsProvider.approvals` narrows the server's flags by them. A blank
  approval comment is sent as `Approved` (the backend only defaults a *missing* one). The page opens the chain with
  `SignatoryDetailsSection.custom(decisions: provider.approvalDecisions, …)` from an app-bar icon; leave has no overall
  status of its chain, so the request's own `status` stands in as the header chip. Leave has no `signatory_history`, so no
  history button. See the [signatory modal](#signatory-approval-modal).
- **Update endpoint pk placement is a judgment call.** The doc gives `.../leave-management/update/`
  with no `{pk}` segment and no id in the sample body, unlike every other per-record endpoint in the
  same doc (`{pk}/detail/`, `{pk}/cancel/`, `{pk}/history/`, `{pk}/download_leave_request_pdf/`).
  Treated as a documentation omission (see [§11](#11-known-gotchas--lessons-learned)) — implemented as
  `{pk}/update/` to match the rest. Revisit if the backend actually expects the pk elsewhere (e.g. body
  or query param).
- **Document upload/removal is built by hand with `FormData()`**, not `FormData.fromMap` —
  `sendLeaveMultipart` (`lib/repositories/leaveManagementRepositories/leave_multipart_request.dart`,
  shared with My Leave Requests; the repository's `_postMultipart` just delegates to it) appends `fields` and repeated `documents`
  file parts, plus one `removed_docs` field per removed id, giving exact control over the multipart
  shape the doc's raw sample shows. Falls back to a plain JSON body (matching the doc's non-file
  samples exactly) whenever no *new* files are attached — `removed_docs` alone (edit, no new uploads)
  still goes over JSON. This is the first feature in the app to need document attach **and** remove in
  one form; reuse this shape (not `ManualAttendanceRepository.bulkUpload`'s single-file
  `FormData.fromMap`) for the next feature that needs multi-file attach/remove.
- **Create and edit are two different modals in practice**, exposed as named constructors
  (`EmployeeLeaveFormModal.create` / `.edit`) on one widget rather than one constructor with an
  `isEdit` bool + a pile of optional params — the two modes need different required data
  (`defaultCompanyId` vs. `leaveRequestId` + `initialDetails`) and show almost entirely different
  fields (per the doc's explicit instruction, employee/leave-policy are fixed and hidden in edit mode).
  Create is a list-screen FAB action (`EmployeeLeaveManagementProvider.createLeaveRequest`); edit is a
  details-screen-only FAB action (`EmployeeLeaveManagementDetailsProvider.updateLeaveRequest`) gated on
  `can_update` from the detail response — there is no edit entry point from the list card.
- **Balance breakdown** (`leave-policy-breakdown`) and **duration/eligibility preview**
  (`leave-request-preview`) map directly to the reference screenshots' "Balance year …" strip and
  "Requested duration (working days)" banner. Both fetches live on `EmployeeLeaveManagementProvider`
  (used by the create modal, which needs company/employee/policy cascading dropdowns too) and are
  duplicated as thin GET wrappers on `EmployeeLeaveManagementDetailsProvider` (used by the edit modal,
  which only needs the preview call when dates change) — same small-duplication tradeoff as Workshift's
  double detail-fetch, kept so each provider stays self-sufficient rather than reaching across screens.
- **Details screen has no tabs.** Unlike the default [tabbed details screen](#details-screen-with-tabs)
  shape, signatories are a modal (an app-bar icon, see above) and there's no other paginated related list, so it's
  a single-section `Scaffold` (status/employee/leave-policy/reason/documents/audit `InfoCardDetailed`
  sections) — closer to the [singular-record](#attendance-settings-libscreensattendanceattendance_settings_screendart)
  shape than to Workshift's two-tab pattern.
- Cancel (`{pk}/cancel/`, PATCH) is the feature's "delete" — gated on the standard `delete` permission
  plus `can_cancel` from the detail response, surfaced as a FAB action using `ActionConfirmationDialog`
  (not `DeleteDialog`) since it isn't a destructive record delete.
- Download PDF (`{pk}/download_leave_request_pdf/`) is gated on `export` permission and lives as an
  app-bar icon action on the details screen (not the FAB), since it's non-mutating — same placement
  precedent as other export actions elsewhere in the app.

### My Leave Requests (`lib/screens/leaveManagement/my_leave_requests_screen.dart`, `my_leave_requests_list_tab.dart`, `my_leave_request_details_screen.dart`)

Self-service counterpart of Employee Leave Management (`employee-leave-request/` endpoints, feature key
`my-leave-requests`). Two tabs — **My Requests** and **Leave Balance** — in the [Overtime](#overtime) shape:
a thin `MyLeaveRequestsScreen` shell (`TabBar` + `TabBarView`) whose tabs are each their own nested
`Scaffold` with their own permissions/state, so the list tab's filters are a bottom sheet
([List tab](#list-tab-a-paginated-list-hosted-inside-a-screens-tab)).

- **Reuse is the point of this feature.** The list/detail/preview/breakdown responses are the same shapes as
  Employee Leave Management's (`employee` / `created_by` just lack `employee_working_location`, which
  `EmployeeLeavePersonModel` already defaults to `''`), so **no new list/detail models** —
  `my_leave_request_models.dart` only adds the utils response. Shared pieces, all in
  `lib/screens/leaveManagement/utils/` unless noted:
  `EmployeeLeaveRequestListCard` (moved out of the Employee screen; `onViewHistory: null` = no history menu),
  `LeaveRequestDetailsSections` (the whole read-only details body incl. document open/download),
  `LeaveFilterDateField`, and `leave_request_form_widgets.dart` — `LeaveBalanceBreakdownCard`,
  `LeavePolicyTermsToggle` (give it `ValueKey(policyId)` so it re-collapses), `LeaveDateRangeFields`,
  `LeaveDurationBanner`, `LeaveDocumentsSection` (parent owns the lists, the widget renders/opens/reports),
  `LeaveFixedSummaryCard`, `pickLeaveDocuments()`. `EmployeeLeaveFormModal` and the details screen were
  refactored onto them. Repository-side, `sendLeaveMultipart` is the shared multipart sender.
  **Reach for these before writing another leave-request form/details widget.**
- **Providers are split three ways:** `MyLeaveRequestsProvider` (list tab: permissions `view`/`create`, filters,
  pagination, create), `MyLeaveRequestDetailsProvider` (`view`/`update`/`cancel`/`export`, detail, update,
  cancel, PDF) and `MyLeaveRequestFormProvider` (policy options, balance breakdown, duration preview) — the last
  one so the same `MyLeaveRequestFormModal` (`.create` / `.edit`) works from the list *and* the details screen,
  as with `SignatoryLayerFormProvider`. Policy dropdowns use `PagedOptionList`.
- **The company is not a list scope** (`fetch/` has no `company_id`); it only scopes the leave-policy options in
  the filter sheet and the create form, so changing it clears the policy filter and it is never submitted. The
  list loads even when the account has no company.
- **Judgment calls / deviations from Employee Leave Management:** no audit history, no export summary, no bulk
  approve/reject (per the doc), and a **view-only** approval-chain modal (`SignatoryDetailsSection.viewOnly`, opened from
  an app-bar icon): the requester's `approvals` carry no `can_*` flags. Edit fixes the leave policy (the doc's update
  sample includes `leave_policy`, but Employee's edit fixes it too; revisit if the web lets it change). Update
  always sends `documents: []` and `removed_docs` like the doc's sample. The preview endpoint is written
  `$baseUrlapi/...` in the doc — treated as a missing slash. Create's `leave` utils list is the same rich shape
  as Employee's eligible-policies list, so `EmployeeLeaveEligiblePolicyModel` serves both the filter and the form.
- **Leave Balance tab** (`my_leave_balance_tab.dart` + `MyLeaveBalanceProvider` + `utils/my_leave_balance_widgets.dart`):
  a read-only dashboard — header card, four KPI tiles (usable / utilized / pending / policy count), one quota
  card per policy, and a horizontally scrollable "Comprehensive Leave Balance Matrix". The response is a bare
  JSON **array** of per-policy rows (`MyLeaveBalanceModel.listFromJson`; day counts are doubles). **No search
  and no pagination**, so the Company + Year filters open as a bottom sheet from an icon in the header card
  (there is no search field to host the filter icon) next to a Refresh button. The taken/pending/usable bars
  use `AppStackedBarChart`. KPI totals are derived in the provider: utilized % = total taken / combined
  entitlement. Year options are the same 6-year window as the Leave Balance management screen and default to the
  current year. Judgment call: the doc lists only `year` as a query param but the tab is "filtered by
  company", so `company_id` is sent as well — drop it from `fetchLeaveBalances` if the backend rejects it.
  Bookable % = usable ÷ entitlement; the bar's three labels sit in equal-width `FittedBox` slots because they
  overflowed a 360px phone otherwise (caught by `test/widgets/my_leave_balance_widgets_test.dart`).
- Tests: `test/models/my_leave_request_models_test.dart`, `test/providers/my_leave_requests_provider_test.dart`
  (fake repository via `implements` + `noSuchMethod`), `test/providers/my_leave_balance_provider_test.dart`, `test/widgets/my_leave_request_form_modal_test.dart`
  (wrap the host in `ToastificationWrapper` or any validation toast throws; required-field labels are
  `RichText`, so find them with `find.text('Label *', findRichText: true)`).

### My Encashment Requests (`lib/screens/leaveManagement/my_encashment_requests_screen.dart`, `my_encashment_request_details_screen.dart`)

Self-service earned-leave encashment (`leave-encashment-requests/` endpoints, HRM backend). The name of the feature is `My Encashment Requests` but the
sidebar key and the **permission feature are `employee-encashment`** (`PermissionFeature.myEncashmentRequests`) for both
screens. The HR counterpart, [Employee Encashment Management](#employee-encashment-management-libscreensleavemanagementemployee_encashment_management_screendart-employee_encashment_details_screendart),
uses its own `hr-encashment` key and reuses most of this feature's code.
Files: `models/leaveManagement/my_encashment_request_models.dart`, `MyEncashmentRequestRepository`
(extends `EncashmentRequestRepositoryBase`), `MyEncashmentRequestsProvider` (list: `view`/`create`) and
`MyEncashmentRequestDetailsProvider` (extends `EncashmentRequestDetailsProviderBase`; `view`/`update`/`cancel`/`submit`),
`modals/my_encashment_request_form_modal.dart`, `utils/my_encashment_widgets.dart`,
`utils/encashment_request_form_widgets.dart`, `utils/encashment_request_details_view.dart`. Tests:
`test/models/my_encashment_request_models_test.dart`, `test/providers/my_encashment_requests_provider_test.dart`,
`test/widgets/my_encashment_request_form_modal_test.dart`.

- **A year summary above the list, not a separate dialog.** `utils/?encashable=true` returns the employee's
  position for a year (usable balance, max encashable days, daily rate, requests remaining, an in-progress
  `open_request_id`, `can_encash` + `reasons`). `EncashmentSummaryCard` renders it as the first sliver of the list
  (the web shows the same content as a dialog-like panel) and reuses `LeaveBalanceKpiTile` from the Leave Balance
  dashboard. Summary and list **share the Year filter**; with no year selected the list shows all years and the
  summary omits `year` (backend default = current year). The summary has its own status/error/retry
  (`summaryStatus`) so a failure there never blocks the list; only the static status choices can put the whole screen
  into the utils-error state.
- **Create only produces a Draft.** Submit / update / cancel exist on the details page only (per the doc), so after a
  successful create `createRequest` returns the new **id** (not a bool — a deliberate deviation from the usual
  `Future<bool>`) and the screen pushes the details route, where the user submits. The web's "Submit Request" button is
  labelled **Create Request** here (**Save Changes** when editing) so it doesn't read as sent-for-approval.
- **The form always loads its own summary** (`loadEncashable` callback → spinner/retry inside the modal) instead of
  reusing the list's: the list's summary follows the year filter, but a new request always counts against the current
  year (`fetchEncashableForCreate`), and editing must pass `encashment_id` (+ the year the request was created in,
  `MyEncashmentDetailModel.year` — the details response carries no year, so `created_at`'s year is a judgment call)
  so the backend doesn't count the request against itself. In create mode an ineligible employee sees the
  conditions and a disabled button; in edit mode only the day limit gates submission.
- Days are whole numbers (digits-only field, int payload); models keep them as `double` so a fractional value from
  the backend wouldn't be truncated in display. An over-limit entry shows the web's "Limit exceeded! …" message and
  prices the payout at ৳0.00 rather than showing a total for an invalid request.
- **No search box** — the doc's list filters are Status and Year only (`fetch/` does list a `search` param; add a
  search field per [§7](#search-bar--filters-top-level-list-screens) if it's wanted), so the filter icon lives in the
  app-bar `actions`.
- **Signatories are an HRM-bridge modal** (unlike My Leave Requests, whose chain is leave's own): the
  `signatory_details` wrapper is the shared `HrmSignatoryDetails` and the details view opens it with
  `SignatoryDetailsSection.hrm` from an app-bar icon, so an approver on Employee Encashment Management can decide
  from the response's `can_*` flags (a requester's own response has them all off). `refreshData` refetches the details
  only (re-running the permission check would flip the page to its spinner).
- `signatory_history` is parsed into the detail model and shown from the modal's history button — no endpoint. There is no
  other audit-history modal: the doc lists no audit endpoints or permissions for this feature.
- **Submit is a POST, not the PATCH the doc lists.** Commit `bb8e04c` switched it deliberately ("fixes the encashment
  submit request flow"); `EncashmentRequestRepositoryBase.submitRequest` keeps that for both encashment features.

### Employee Encashment Management (`lib/screens/leaveManagement/employee_encashment_management_screen.dart`, `employee_encashment_details_screen.dart`)

HR raising and managing **other employees'** encashment requests (`leave-encashment-management/` endpoints, HRM backend,
permission feature `hr-encashment` = `PermissionFeature.hrEncashment`, sidebar entry `hr-encashment`, priority 7). The API
is My Encashment Requests' with a company/employee scope, so the feature is mostly reuse — read this alongside the
[My Encashment Requests case study](#my-encashment-requests-libscreensleavemanagementmy_encashment_requests_screendart-my_encashment_request_details_screendart).

- **What is shared** (change these and both features move): the list / detail / encashable models
  (`my_encashment_request_models.dart` — responses are byte-identical), `EncashmentRequestRepositoryBase`
  (`fetchDetail` / `updateRequest` / `cancelRequest` / `submitRequest` + the HTTP helpers, parameterised by an
  `EncashmentEndpoints` set — `.self` / `.management`), `EncashmentRequestDetailsProviderBase` (permissions, record,
  mutations; a subclass names the permission feature, adds actions and says how the edit form loads its summary),
  `EncashmentRequestDetailsView` (the whole details page — cards, tabs, FAB, signatories, confirm dialogs),
  `EncashmentRequestFormFields` / `EncashmentSummaryLoadView` / `encashmentDaysError` (the form body and its day
  validation), and from `utils/my_encashment_widgets.dart` `MyEncashmentListCard` (`showEmployee` + `onViewHistory`
  opt-ins), `EncashmentMessageSliver`, `EncashmentEmptySliver` and `encashmentStatusYearFilters`. Companies and employee
  options reuse `EmployeeLeaveCompanyModel` / `EmployeeLeaveEmployeeOptionModel` (same utils JSON as Employee Leave).
- **What is HR-only:** `EmployeeEncashmentManagementRepository` (company/employee-scoped list, `create` with `employee`,
  paginated `employee=true` lookup, `encashable` for a given employee, audit history), `EmployeeEncashmentManagementProvider`
  (list: `view`/`create`/`audit-view`/`audit-view-model`; Company → Employee filter chain, search, `PagedOptionList`s for the
  filter and the form's employees, per-record history) and `EmployeeEncashmentDetailsProvider`
  (`view`/`update`/`cancel`/`submit`/`audit-view` + history), `modals/employee_encashment_form_modal.dart`.
  Tests: `test/models/employee_encashment_management_models_test.dart`,
  `test/providers/employee_encashment_management_provider_test.dart`, `test/widgets/employee_encashment_form_modal_test.dart`.
- **Company is mandatory:** `fetchUtils` is the §5 two-step (static → first company → that company's employees → list), and
  `company_id` is always sent. Changing company clears the Employee filter and reloads its employees; status / year / search
  persist. There is no year summary card (the summary belongs to one employee) — it only appears in the create / update form.
- **`encashable` takes `employee_id`** — the doc lists no param that names the employee (`employee=true` already means
  "list employees"), so `?encashable=true&employee_id=…&company_id=…` was confirmed with the product owner. Editing also
  passes `year` (from `created_at`) and `encashment_id`, as My Encashment does. If the backend ever disagrees, it is one
  line in `EmployeeEncashmentManagementRepository.fetchEncashable`.
- **Create form:** Company → Employee (independent of the filter drawer's, so it has its own `PagedOptionList`) with the
  summary loaded when an employee is picked; **Number of Days Requested stays disabled until then**
  (`EncashmentRequestFormFields(encashable: null)`). Creating only produces a Draft and opens the details page, as in My
  Encashment. **Update** can't change the employee (the payload is days + remarks only), so it shows them read-only
  (`LeaveFixedSummaryCard`) and has no company field — the details response carries no company and nothing in the form
  depends on one. Titles are "Create / Update Employee Encashment Request".
- **List:** search ("Search by Name, Employee id...") + filter icon in its suffix per [§7](#search-bar--filters-top-level-list-screens);
  FAB = create (`create`) and model audit history (`audit-view-model`); each card's popup offers "View History" (`audit-view`).
  Update / submit / cancel exist on the details page only. Signatories are read-only for HR too — the doc grants no
  approve / reject / override.
- **Audit module data** (`EmployeeEncashmentHistoryByIdData`) is parsed defensively from `model_name` and the employee's
  name (flat or nested) — the doc only says "same structure as all audit history by id responses".

### Early payouts closed by payroll (synced 2026-12-01, API `5f61fb06`, web `534026891`)

Paying a salary in full elsewhere (disbursement, emergency record) now closes an open early payout request for it:
approved becomes `PAID`, draft / pending becomes `CANCELLED` (new status). `auto_closed_from` / `auto_closed_at` come on
the list and details, and are cleared if payroll reverses. Both features mark it "via payroll" and the details page
explains (`EarlyPayoutAutoClosedNotice`); `CANCELLED` is grey, not red. In the same sync the Salary Advance list's pay
period **filter** sends `all_pay_periods=true`; the forms must not (they get only the periods an advance can recover from).

**2026-12-03 (API `647fe62e`, web `cc355196c`): closed by an emergency record.** List and detail now carry
`closed_by_emergency_record` (the emergency record's id, cleared with `auto_closed_from` on a reversal) when the salary was paid from an
emergency record's page. Both models read it (`closedByEmergencyRecord`); the card and the details Status say **"via emergency record"**
instead of "via payroll" (`earlyPayoutClosedVia`), and `EarlyPayoutAutoClosedNotice` switches to "Paid from emergency record #N" /
"Closed: salary paid from emergency record #N" ("that one payment (and its one voucher) settled both"). Only **Employee Early Payouts**
passes `onOpenEmergencyRecord` (an *Open emergency record #N* button → `AppRoutes.emergencyAdvancePayoutDetails`); My Early Payouts names
the record without a link, because an employee cannot open HR's emergency page. Server-side in the same window (`d6f66311`), nothing to
build: a request paid through its **own** mark-as-paid now goes back to `APPROVED` when the run's payments are reversed.

### My Early Payouts (`lib/screens/salaryAdvance/my_early_payouts_screen.dart`, `my_early_payout_details_screen.dart`)

Self-service early payout against an approved payroll run (`my-payroll-payment-collection/` endpoints, HRM backend, permission
feature `my-payroll-payment-collection` = `PermissionFeature.myEarlyPayouts`, sidebar entry already under `salary-advance`,
priority 6). The shape is My Encashment's — a Draft is created from the list, then updated / submitted / deleted from the
details page — read [My Encashment Requests](#my-encashment-requests-libscreensleavemanagementmy_encashment_requests_screendart-my_encashment_request_details_screendart)
alongside. It is built on pieces shared with [Employee Early Payouts](#employee-early-payouts-libscreenssalaryadvanceemployee_early_payouts_screendart-employee_early_payout_details_screendart)
(see that case study for the sharing): `models/salaryAdvance/my_early_payout_models.dart`, `MyEarlyPayoutRepository` over
`EarlyPayoutRepositoryBase`, `MyEarlyPayoutsProvider` (list: `view`/`create`) over `EarlyPayoutsProviderBase`,
`MyEarlyPayoutDetailsProvider` (`view`/`update`/`delete`/`submit`/`export`) over `EarlyPayoutDetailsProviderBase`, the thin
`my_early_payouts_screen.dart` / `my_early_payout_details_screen.dart` wrappers around `EarlyPayoutsListScreen` /
`EarlyPayoutDetailsScreen`, `modals/early_payout_form_modal.dart`, `utils/my_early_payout_widgets.dart`, and the shared
`PayrollBreakdownView`. Tests: `test/models/my_early_payout_models_test.dart`, `test/providers/my_early_payouts_provider_test.dart`,
`test/widgets/payroll_breakdown_view_test.dart`, `test/widgets/early_payout_form_modal_test.dart`.

- **Judgment calls (the API doc is silent or inconsistent) — revisit if the backend disagrees:**
  - The doc gives the details page the slug `-payroll-payment-collection` (a leading-dash typo); the web uses
    `my-payroll-payment-collection` for both pages, so both screens check that one key.
  - The doc lists `audit-view` / `audit-view-model` but no audit endpoints, so no audit history is built and neither permission is
    requested. `can_mark_as_paid` in the detail response is ignored (no endpoint documented).
  - The delete URL is written `$baseUrlapi/...` — treated as a missing slash. Delete answers with an empty body.
  - `fetch-all/` takes `search` although "List page filters" names only Company / Payroll Run / Status, so the list has a search
    field with the filter icon in its suffix per [§7](#search-bar--filters-top-level-list-screens).
  - Company follows the [§5](#5-the-utils--filter-convention) convention (auto-select the first, `company_id` always sent once set)
    but an account with **no** company still gets its list, unscoped. The company never goes into a payload; it only scopes the
    payroll-run lookup, in the filter drawer *and* in the create form (each has its own `PagedOptionList`, so picking a different
    company in the form doesn't disturb the filter).
- **Create / edit:** (the form is `EarlyPayoutFormModal`, shared) create takes company → payroll run (server-searched, paginated via `payroll_run_search` + the `next`
  params) + reason (required) + remarks; it only produces a Draft and opens the details page, like encashment, so `createRequest`
  returns the new id. Edit changes reason and remarks only (a request's run can't change), so the run is shown read-only. Update
  always sends `remarks` so it can be cleared.
- <a id="early-payout-prefill-the-hook-for-other-screens"></a>**Early payout prefill — the hook for other screens.** Any screen that finds a payroll
  approved can send the user straight to the create form with it filled in, and `openEarlyPayoutRequest(EarlyPayoutPrefill(…),
  onBehalfOfEmployee: …)` (`utils/early_payout_prefill.dart`) is the whole API: it pushes `AppRoutes.myEarlyPayouts` (the caller's
  own) or `AppRoutes.employeeEarlyPayouts` (HR, who also names the employee) with the prefill as the **route argument**. Both route
  builders pass it to the screen (`MyEarlyPayoutsScreen(prefill:)` / `EmployeeEarlyPayoutsScreen(prefill:)`), which hands it to the
  shared `EarlyPayoutsListScreen`; once permissions and filters have loaded it opens the create form **once** with the prefill —
  nothing is submitted until the user presses *Create Request*. Without `create` it toasts "You do not have permission to request an
  early payout." instead. It replaces the web's query params (`early_payout_run`, `_employee`, `_reason`, `_remarks`), which the web
  pages read, open the pre-filled modal for and then strip from the URL. Today the two salary advance forms use it; **the payroll
  feature is meant to be the next caller** — build an `EarlyPayoutPrefill(payrollRunId: run.id, companyId: …, employeeId: …)` (for
  the HR route; `periodName` / `employeeName` are display fallbacks only) and call `openEarlyPayoutRequest`, nothing else is needed.
  - `payrollRunId` is the only required field. The form lists runs and employees a page at a time, so a run or employee that is not on the
    loaded page is *inserted into the dropdown's items from the prefill* (`periodName` / `employeeName`, else "Run #id" / the bare
    id) — the same rule as the other pre-selected dropdowns in [§11](#11-known-gotchas--lessons-learned). The company is
    `prefill.companyId ?? the list's`; a self-service form ignores `employeeId`.
  - Tests: `test/widgets/early_payout_form_modal_test.dart` ("create with a prefill"), `early_payouts_prefill_screen_test.dart` (opens once /
    not without a prefill / no `create` permission) and, for the callers, the "Request Early Payout" tests in
    `my_advance_form_modal_test.dart` and `salary_advance_form_modal_test.dart`. A toast can't be asserted after `pumpAndSettle` (its
    progress bar animates until it closes), so that test pumps a few frames by hand.
- **Details page:** a single page (the Details content; shared with Employee Early Payouts) with a Signatories icon in the app bar
  once the backend returns layers, which opens the [signatory modal](#signatory-approval-modal) via `SignatoryDetailsSection.hrm`
  — the wrapper is the shared `HrmSignatoryDetails`; decisions are offered only when the response says the employee may take them
  (never on the requester's own page). Delete / Submit / Edit are FAB actions, each gated on its permission *and*
  the `can_*` flag. Submit stays a FAB action: web `6f709ce83` moved its button out of the Actions dropdown, and a
  full-width button mirroring that was **rejected by the user** (2026-11-30) — don't add one. The application PDF is an app-bar icon gated on `export` + `can_export` (non-mutating, same precedent as the
  leave-request PDF). After a delete the screen reads **both** providers before awaiting, because popping disposes its `State`.
- **The breakdown is a shared widget**, not feature code: the Employee Early Payouts screen reuses it. The web's four-column
  table would be unreadable on a phone, so the two ledgers stack below 640px (footers pinned to the bottom only in the
  side-by-side layout — a `Spacer` in the stacked, unbounded-height column throws).
- Status colours reuse `salaryAdvanceStatusColor` (same DRAFT / PENDING / APPROVED / REJECTED / PAID keys); labels come from the
  utils map on the list and from a built-in fallback (`earlyPayoutStatusLabel`) on the details page, which has no utils call.
- Not exercised against a live backend: the API sample is the only evidence for response shapes.

### Employee Early Payouts (`lib/screens/salaryAdvance/employee_early_payouts_screen.dart`, `employee_early_payout_details_screen.dart`)

HR managing early payouts for **every** employee (`payroll-payment-collection/` endpoints, HRM backend, permission feature
`employee-payroll-payment-collection-request` = `PermissionFeature.employeeEarlyPayouts`, sidebar entry already under `salary-advance`,
priority 7). The doc is a delta on [My Early Payouts](#my-early-payouts-libscreenssalaryadvancemy_early_payouts_screendart-my_early_payout_details_screendart):
an Employee filter and create-form field (both scoped on the payroll run), audit history (model + by id) and a Mark as Paid action. So
the feature is **mostly reuse** — unlike the encashment pair, which shares a repository base, a details-provider base and a details view
but keeps two list screens, the early-payout pair shares the list screen and the form modal as well, because the differences are small
and can be passed in.

- **What is shared** (change these and both features move): `EarlyPayoutRepositoryBase` + `EarlyPayoutEndpoints` (`.self` /
  `.management`: static utils, a company's payroll runs, list, detail, update, submit, delete, PDF); `EarlyPayoutsProviderBase`
  (permissions, Company / Payroll Run / Status filters, search, pagination, the create form's run lookup, `runCreate`);
  `EarlyPayoutDetailsProviderBase` (permissions, record, update / submit / delete / PDF, a protected `runMutation`);
  `EarlyPayoutsListScreen` and `EarlyPayoutDetailsScreen` (each takes the provider plus per-feature configuration, and the host
  rebuilds it by watching the provider); `EarlyPayoutFormModal`; the models (`my_early_payout_models.dart`, `PayrollBreakdownModel`),
  `MyEarlyPayoutListCard` (`showEmployee` + `onViewHistory` opt-ins) and `PayrollBreakdownView`. The `My…` names stayed on the shared
  models/card, as the encashment pair did.
- **What is HR-only:** `EmployeeEarlyPayoutRepository` (`employee=true` lookup, create with `company_id` + `employee`, mark-as-paid,
  audit by id), `EmployeeEarlyPayoutsProvider` (list: `view`/`create`/`audit-view`/`audit-view-model`; the Employee filter and
  `PagedOptionList`s for it and for the form) and `EmployeeEarlyPayoutDetailsProvider` (`view`/`update`/`delete`/`submit`/`export`/
  `audit-view`, mark-as-paid, history), `early_payout_employee_source.dart`, `models/salaryAdvance/employee_early_payout_models.dart`.
  Tests: `test/providers/employee_early_payouts_provider_test.dart`, `test/models/employee_early_payout_models_test.dart`, plus the
  employee cases in `test/widgets/early_payout_form_modal_test.dart`.
- **How the differences are plugged in, without `if (isEmployee)` in the shared code:**
  - *Run-scoped filter hooks.* `EarlyPayoutsProviderBase` calls `clearRunScopedFilters()` whenever the run (or company, or everything)
    changes and `loadRunScopedFilterOptions()` after a run is picked; `employeeFilterId` feeds `employee_id` into the list call. The
    employee provider overrides those (and `hasActiveFilters`), so a new run-dependent filter needs no change to the base.
  - *Capability interface for the form.* `EarlyPayoutEmployeeSource` is what the create form needs to show an Employee field (run-scoped
    options with search / Load More). Hand the modal an `employeeSource` and the field appears — disabled until a run is picked, cleared
    whenever the run or company changes; leave it out and you get the self-service form. The employee provider `implements` it.
  - *Configuration on the list screen.* `extraRunFilters` (the Employee dropdown, placed after Payroll Run), `onRunScopeChanged` (clear
    the host's search controllers — they live in the host's `State`, per the dropdown-controller rule in §11), `extraFabActions` (model
    audit history next to create), `showEmployee` / `onViewHistory` (card). *On the details screen:* `extraFabActions` (audit by id),
    `extraAppBarActions` (Mark as Paid), `showEmployeeInForm`, and `refreshList` (the list provider's `refreshAfterChange`, handed in
    because the two providers share no state — read before awaiting a delete, since popping disposes the `State`).
- **Judgment calls (the API doc is silent or inconsistent) — revisit if the backend disagrees:**
  - **Mark as Paid is gated on `can_mark_as_paid` alone.** The doc lists no permission for it (the details permissions are `view`,
    `update`, `delete`, `submit`, `audit-view`, `export`), so none is requested; the backend flag and endpoint enforce it. It sits in
    the app bar next to the PDF icon, behind a confirm dialog, and refreshes the list on success.
  - The create sample sends `"company_id": "1"` and `"payroll_run": "334"` as strings; every other endpoint of the feature uses
    integers, so they are sent as integers (the employee is the string employee id). `company_id` *is* part of this payload, unlike the
    self-service one.
  - The employee lookup needs `company_id` + `payroll_run_id` (`employee=true`, `employee_search`); the filter and the form field are
    therefore disabled until a run is selected, and the form's company / run / employee are its own state, independent of the filter's.
  - The audit-by-id module data (`EarlyPayoutHistoryByIdData`) is parsed defensively from `model_name` and the employee's name — the
    doc only says "same structure as all other audit history by id responses". The list's `search` is wired, but nothing says which
    fields it matches, so the search hint stays generic.
  - The delete URL is again written `$baseUrlapi/...` (a missing slash). Both audit endpoints are `model-history/` and `{id}/history/`.
- Not exercised against a live backend: the API samples are the only evidence for response shapes.

### Emergency Advance & Early Payouts (`lib/screens/salaryAdvance/emergency_advance_payouts_screen.dart`, `emergency_advance_payout_details_screen.dart`)

> **2026-11-24 update — the maximum is a prediction, not a ceiling.** Above it the sheets ask for a confirmation (`acknowledge_over_cap`), a raised
> advance is approved on the spot (no *Submit for approval now*), paying from payroll can leave an excess advance, and `CONVERT_ADVANCE` is a new next
> action. The bullets below that describe an amount "held to the maximum" or "Raise & Submit" are superseded; see *Web / backend changes of
> 2026-11-22 (midday) → 11-23* under Payroll Disbursement.

> **2026-12-03 update (API `647fe62e` / `980d620b`, web `80172de57` / `cc355196c` / `5e33aac81`):**
> - **Next-step chips are shortcuts.** On a list card, a next step in `EmergencyAdvanceNextAction.shortcuts` (`PAY_FROM_PAYROLL`,
>   `START_ADVANCE`, `DISBURSE_ADVANCE`) is tappable (underlined, chevron, own ink so the card's tap doesn't fire) and pushes the details route
>   with `EmergencyAdvancePayoutDetailsArgs(recordId, openStep)` (the route still takes a bare id too). After its first load the details page
>   opens that step's sheet once — only if it is **still** `resolution.next_action.key` (otherwise an info toast: "*X* is no longer the next step
>   for this request.") and only if `canTake` (otherwise nothing; the page already explains who has to). This replaces the web's `?open=` flag,
>   which it strips from the URL; detail pushes aren't in `NavigationHistory`, so the step can't reopen on back.
> - **Disbursement date** (`disbursement_date` on list and detail: the posted payroll payment's date, else the latest posted disbursement of the
>   record's advance; null until money went out). The card shows *Disbursed:* only once set; the Record card's **Disbursement Date** row stays
>   blank (not a dash) until then, as on the web.
> - **Early payouts settled by the same payment** (`early_payout_requests` on the detail: `{id, status, status_display, amount,
>   closed_by_this_record}`) are listed in the **Resolved** panel as links to Employee Early Payouts (`EmergencyAdvanceLinkedEarlyPayout`), with a
>   tooltip saying which side's payment did it. The other direction is in *Early payouts closed by payroll*.
> - **Disburse sheet opens on Cash** here (`SalaryAdvanceDisburseModal.initialMethod`); Salary Advance Management keeps Bank.
> - Server-only, nothing to build: an approval granted for an emergency is now **recorded against the ERP chain's final signatory** (new ERP
>   `final-signatories/` bridge, ERP-API `bbd6083f`), falling back to whoever raised it; a disbursed advance for the period **no longer blocks**
>   creating a record (it becomes a `warnings` entry, which the create sheet already shows); an open early payout request **no longer blocks**
>   `PAY_FROM_PAYROLL` (its hint says paying here closes the request too); a payroll reversal now reopens a fully-paid record at once.

> **2026-12-07 update (API `abb01fd5`, web `ac2aab311`) — an edit can move the record to another pay period.**
> - `PATCH {id}/update/` takes `pay_period`. A changed one is checked **as a new record there**: blocked periods are refused, an amount above
>   the prediction needs `acknowledge_over_cap`, an open salary advance of that period is taken over, and payroll run, suggested amount, basis
>   and the over-cap flag are reset. **Always send `amount` with it** — without one the server takes that period's suggested amount.
> - `creation-state/` takes `record_id` so the edited record doesn't block a period itself.
> - The edit sheet shows the employee read-only and a **Pay Period** dropdown (the record's own period is put first if the lookup lacks it). On
>   its own period nothing changed (limit from `resolution`, no `creation-state/` call, so a reason-only edit is never blocked). Another period
>   shows *Moving from …*, the same route chips / payable or headroom card / amount / warnings as the create sheet, starts the amount from
>   `suggested_amount`, and disables Save while loading, on an error or when blocked. The two sheets share these through
>   `_periodDropdown` / `_periodStateSection` and `EmergencyAdvancePayoutFormProvider.edit`.
> - Both sheets now refuse an amount below what a taken-over advance has already paid out (`adopt_advance.disbursed_amount`).

> **2026-12-14 update (API `224de289`, web `2687ceb27`, both labelled "refact" but new behaviour) — several requests can be resolved from the
> list.**
> - **The Next Step filter is the action.** Bulk exists only while the filter is `PAY_FROM_PAYROLL`, `START_ADVANCE` or `DISBURSE_ADVANCE`
>   *and* the user has `resolve` plus that flow's permission (`mark-as-pay` / `create` / `disburse`). Then the app bar shows **Select to Pay /
>   Raise / Disburse** and a long press selects; only rows whose `next_action.key` equals the filter can be ticked.
>   `EmergencyAdvanceBulkResolveMixin` (on the list provider, with `SelectionModeMixin<int>`) holds the rules and the three runs.
> - **The selection is never stale or hidden.** Changing the step or company (or resetting the filters) ends selection mode, and every list fetch prunes ticks
>   that are no longer on screen (`pruneSelection`), so a page or search change can't leave invisible rows to be paid.
> - **Live state first.** The button calls `GET bulk-resolution/?company_id&ids=` (max 100) and drops records that moved on or are gone, with a
>   toast naming them; with none left it just refetches.
> - **Pay** — one payroll run per batch (one voucher): ticks spanning runs (`payroll.run_id`, now on the list item) disable the button with a
>   warning. It opens `PayrollLockedBatchPayModal` (the run pay form without the Employees step) and posts `POST bulk-resolve/payroll/`
>   `{ids, payment_date, amounts, disbursement}` — all or nothing; a refusal's `rows: [{id, error}]` are named in the toast and the window
>   stays.
> - **Send an amount for every employee.** The server pays anyone missing from `amounts` that record's `resolution.pay_amount`, not the balance
>   owed. The run's pay form sends only part-payments; doing that here would pay less than the Review step shows after *Pay everyone in full*
>   (the web has this bug). The window starts on `pay_amount` where it is below what is owed.
> - For a record confirmed above the balance, paying the balance also raises an advance for the rest, as on a single payment.
> - **Raise** — `EmergencyAdvanceBulkRaiseModal`, `POST bulk-resolve/advance/` `{items: [{id, amount}], remarks}`. Each opens on the smaller of
>   requested and `headroom.max_requestable` (no limit when `over_cap_acknowledged`). **Each record stands alone**, so a 200 can hold
>   refusals: the sheet stays open and shows each row's outcome.
> - **Disburse** — the records' advances through the existing `salary-advances/disburse-batch/`, in `SalaryAdvanceBulkDisburseModal` (now takes
>   rows, pickers and `onSubmit`, so it no longer depends on the Salary Advance Management provider).
> - **Not mirrored (user's choice, 2026-12-14):** attaching a bank advice in the bulk pay window. The server pays the ticked requests whatever the form says, so the
>   form's advice mode (which swaps the people and amounts for the letter's lines) would show a review the server ignores, and it refuses a
>   payment where a ticked person is missing from the letter. The reference can still be typed (`bank_advice_ref`, narration only); an existing
>   advice is paid from the run's page. That resolves a request only once the salary is **fully** paid (a part-payment letter leaves it open),
>   and it raises no advance for an amount confirmed above the balance. An attach limited to letters listing every ticked person, at the
>   amounts their requests pay, would work.
> - The bulk disbursement picks cheque pages like every other disburse sheet ([Cheque pages](#cheque-pages-loan-and-advance-disbursements)).
> - Tests: `test/widgets/emergency_advance_bulk_resolve_test.dart`.

Requests for money an employee needs before payday (`emergency-advance-payouts/` endpoints, HRM backend, permission feature
`emergency-advance-payout` = `PermissionFeature.emergencyAdvancePayout`, sidebar entry under `salary-advance`, priority 8). **Record first,
resolve after.** Creating a request moves no money; it starts `UNRESOLVED`. It is resolved from its own page by one of the two real payment
flows — **payroll disbursement** when the employee's payroll for the period is APPROVED and unpaid, a **salary advance** when it isn't — and
its status (`UNRESOLVED` / `IN_PROGRESS` / `RESOLVED`) is *derived by the server* from those flows, which also keep an event trail. The route
is never the client's choice: `creation-state/` (create form) and `resolution` (details) say which is open. Files:
`models/salaryAdvance/emergency_advance_payout_models.dart`, `EmergencyAdvancePayoutRepository`, `EmergencyAdvancePayoutsProvider` (list +
KPI summary), `EmergencyAdvancePayoutDetailsProvider` (resolving steps), `EmergencyAdvancePayoutFormProvider` (owned by the create and edit sheets),
`EmergencyAdvanceHistoryMixin`, `modals/emergency_advance_payout_form_modal.dart` (create, edit **and** raise-advance sheets),
`modals/emergency_advance_summary_modal.dart` (KPI tiles), `utils/emergency_advance_payout_widgets.dart`. Tests: `test/models/…_models_test`,
`test/providers/emergency_advance_payouts_provider_test` (list, summary and details providers), `…_form_provider_test`,
`test/widgets/emergency_advance_payout_form_modal_test`, `…_payouts_screen_test`; the fake and the JSON builders (one per
`EmergencyScenario`) are in `test/helpers/fake_emergency_advance_repository.dart`.

- **The backend was redesigned after the first implementation** (it used to be "disburse now" vs "save a Not Migrated placeholder" with
  `kind`, `period-state/`, `disburse/`). Gone: `kind`, `NOT_MIGRATED/MIGRATED/DISBURSED`, `period-state/`, `disburse/`, sync issues,
  migration. New: `creation-state/`, `summary/`, `{id}/resolve/payroll/`, `{id}/resolve/advance/`, `resolution`, `events`, the `resolve`
  permission, filters `route` and `next_action`. `emergency_advance_early_payouts_doc.txt` was rewritten from the backend
  (`utils_emergency_advance_payout/{emergency_advance_payout,state,resolution}.py`) and the web page.
- **Numbers come two ways.** Serializer `DecimalField`s (`amount`, `suggested_amount`, the payment's `amount`) are **strings**; the plain
  dicts (`creation-state`, `resolution`, `employee-context`, headroom) are JSON **numbers**. `_asDouble` takes both.
- **List vs detail `payroll` differ** — the list's is `{run_id, run_name, status, is_paid}` (from query annotations), the detail's is the
  fuller snapshot (`run: {id, run_name}`, `outstanding`, `on_hold`, …). `EmergencyAdvancePayoutListItem` reads the three fields both carry
  (`payrollStatus`, `payrollRunName`, `payrollIsPaid`); the detail keeps the full `resolution.payroll` as `EmergencyAdvancePayrollSnapshot`.
  The detail extends the list item through named `fromJson` constructors (a strict superset; the one deliberate exception to §10).
- **Utils**: `status` / `route` / `next_action` are `{key: label}` maps. **`BLOCKED` is not offered as a Next Step filter** — the server only
  filters by keys in its query map, so it would silently show everything (`nextActionFilterOptions`). Employees are under `employees` with
  plain `employee_*` keys; pay periods under `payperiods`; the create form asks with `employee_id` + `scope=create`, which narrows the list and
  adds `payroll_run_id` / `payroll_run_status` / `payroll_is_paid`.
- **KPI tiles are a bottom sheet** opened from an app-bar action (not a strip). `summary/` takes the list's filters **except status and next
  step**, so counts don't move when a tile is applied; it is fetched each time the sheet opens, and cleared when the filter set changed
  (`_summaryKey`) so another company's numbers never show. A tile applies a status **or** a next step (`applyKpiFilter`), tapping the applied
  one clears it. The tiles are `AnalyticsKpiTile` in a `KpiGrid`; the grid's proportions scale with the device pixel ratio, so widget tests that
  open the sheet set `devicePixelRatio` to a phone's (2.875) or the tiles overflow.
- **The create sheet owns its provider *and* makes the API call** (§7's exception): a refusal must stay next to the form that can fix it.
  Chain Company → Employee → Pay Period → creation state; each pick discards what hangs off it and stale responses are dropped by token. The
  state decides the aside card — `EmergencyAdvancePayableCard` (payroll route; outstanding salary is the cap) or
  `EmergencyAdvanceHeadroomCard` (advance route; basic-salary and projected-net caps drawn as meters that fill as the amount is typed, the
  projection's assumptions / warnings, and the projected payslip on demand) — or a
  blocked card with the reason, plus an **Open record #N** button when `existing_record_id` is set (the sheet pops
  `EmergencyAdvanceCreateResult.openExisting`). The amount ("Amount Needed") is prefilled with `suggested_amount` and held to `max_amount`;
  it is the shared `AdvanceAmountField`, so it has the slider and quick picks, with a payroll-specific `capMessage` ("what is left of the
  approved salary") on the payroll route. The edit sheet uses the same field, limited to what the server will accept today — the
  `resolution.headroom` cap for an advance-route record (which also shows the headroom card), the outstanding salary when payroll can pay
  it — and blocks saving above it; the web's edit modal has neither (a deliberate addition). On success the list
  toasts, refetches page one and **opens the new record** (resolving it is the next thing anyone does).
- **Edit sends only what changed.** The server re-checks a sent `amount` against what the route can pay today, so an unchanged amount could
  refuse an edit to the reason alone. The screen diffs against the loaded record and does nothing if nothing changed (a moved pay period is
  the exception that always sends the amount, see the 2026-12-07 update). Edit and delete stay
  details-page-only, gated by their permission **and** `can_edit` / `can_delete` (true only while unresolved with no live advance).
- **Resolving steps live on the details page** and follow `resolution.next_action.key`: `PAY_FROM_PAYROLL` → the **single pay window**
  (`PayrollSinglePayModal`, see *The single pay window* under Payroll Disbursement), then `resolve/payroll/` with its `{payment_date,
  disbursement}` — no amount is sent, so the server pays `resolution.pay_amount`; `START_ADVANCE` → sheet
  (`EmergencyAdvanceStartAdvanceModal`: amount reduced to the headroom, remarks, "submit now" switch; the sheet calls `onSubmit`, which returns
  the refusal text, so errors stay in it) → `resolve/advance/`; `SUBMIT_ADVANCE` / `DISBURSE_ADVANCE` → the **Salary Advance Management**
  calls (`submitSalaryAdvance`, and `disburseSalaryAdvance` through the shared `SalaryAdvanceDisburseModal`, so the details provider mixes in
  `SalaryAdvanceErpPickersMixin` and takes that repository too); `AWAIT_APPROVAL` / `BLOCKED` / `NONE` have no button. A start-advance answer can
  carry `submit_error`: the advance exists as a linked draft, so it is a warning toast, not a failure.
- **Permissions per step** (checked together in one bulk call, keyed `feature:action` because the actions repeat across features): `resolve`
  **plus** the flow's own — payroll: `mark-as-pay` on `payroll-disbursement` *or* `payroll-run-management`; advance: `create` / `submit` /
  `disburse` on `salary-advance-management`. A user who can't take the step still sees it with a "someone with the resolve permission has to"
  note. Page permissions: list — view, create, audit-view, audit-view-model, plus `resolve` and the three flows' own for the bulk steps (see
  the 2026-12-14 update); details — view, update, delete, resolve, audit-view (model-wide history is list-only).
- **Details layout**: Resolution card (vertical `EmergencyAdvanceStepper` from `resolution.steps`, then the next-step or resolved panel),
  Request, Payroll for the Period, Reason, Remarks, Activity (`EmergencyAdvanceTimeline` from `events`, newest first), Record. `InfoRow`
  places a `valueWidget` unwrapped — wrap long ones in `Flexible` or they overflow.
- **Judgment calls — revisit if the backend or product disagrees:** payroll payment uses the default date and settings (above); `company_id`
  is part of the create payload (an int, with `pay_period`); amounts go out as 2-decimal strings; the UI requires a reason (so does the backend).
- **Gotchas found here:** `OutlinedInfoCard` ignores `title` / `message` when given a `child`. `CustomTextFormField` with `isRequired`
  renders its label as `RichText`, and so does `TitleValueText` — use `find.textContaining(…, findRichText: true)`. Toasts started in one
  `testWidgets` leave a timer the next test's first pump can trip over: end toast tests with two pumps (10 s, then 1 s). A `switch`
  statement can't fall through in Dart 3 — use `if`s.
- Not exercised against a live backend: the response shapes are read from the backend code, its tests and the web client.

### My Investment Requests & Employee Investment Management (`lib/screens/investmentManagement/`)

Investment declarations (type, fiscal year, amount, dates, description, one supporting document): the employee declares their own
(`employee-investment-requests/`, permission `employee-investment-request` = `PermissionFeature.myInvestmentRequests`) and HR manages
everyone's (`employee-investment-management/`, `employee-investment-management` = `PermissionFeature.employeeInvestmentManagement`). Both
are HRM-backend, sidebar-reachable, and live under the `investment` group. A declaration's life is Draft → (details page) Submit → Pending →
Approved / Rejected, with Cancel available while it is editable. Same shape as the Early Payout pair, so read
[Employee Early Payouts](#employee-early-payouts-libscreenssalaryadvanceemployee_early_payouts_screendart-employee_early_payout_details_screendart)
alongside; unlike it, **this pair shares everything below the permission key** — nothing is duplicated between the two features.

- **What is shared** (change these and both features move): `models/investmentManagement/investment_models.dart` (one set of models,
  including the HR-only employee option / audit-history data, plus `InvestmentFormData` — the form's output and the multipart field map);
  `InvestmentRepositoryBase` + `InvestmentEndpoints` (`.self` / `.management`: static utils, list, detail, create, update, cancel, submit);
  `InvestmentsProviderBase` (permissions, Investment Type / Fiscal Year / Status filters, search, pagination, `runCreate`);
  `InvestmentDetailsProviderBase` (permissions, record, update / cancel / submit, a protected `runMutation`, a lazy
  `loadInvestmentTypes()` for the edit form); `InvestmentsListScreen`, `InvestmentDetailsScreen`, `InvestmentFormModal`,
  `InvestmentListCard`. The four screens that routes point at are thin wrappers.
- **What is HR-only:** `EmployeeInvestmentRepository` (`employee=true` lookup, audit by id), `EmployeeInvestmentsProvider` (list:
  `view`/`create`/`audit-view`/`audit-view-model`; Company + Employee filters and the form's own employee `PagedOptionList`; implements
  `InvestmentEmployeeSource`) and `EmployeeInvestmentDetailsProvider` (+ `audit-view`, history). The self-service side has no audit.
  Tests: `test/models/investment_models_test.dart`, `test/providers/{employee,my}_investments_provider_test.dart`,
  `test/widgets/investment_form_modal_test.dart`.
- **How the differences are plugged in, without `if (isEmployee)` in the shared code:**
  - *Scope hooks on the list provider base.* `companyFilterId` / `employeeFilterId` feed `company_id` / `employee_id` into the list call;
    `onStaticUtilsLoaded()` (HR auto-selects the first company), `loadScopeFilterOptions()` and `clearScopeFilters()` (reset returns HR to the
    first company with no employee). The base knows nothing about companies or employees.
  - *`leadingFilters` on the list screen.* The doc gives each feature a different filter set, so the screen always renders Fiscal Year and
    Status and takes the rest as widgets placed before them: self-service passes Investment Type; HR passes Company and Employee (its search
    controllers live in `EmployeeInvestmentManagementScreen`'s `State`, per the dropdown-controller rule in §11; `onFiltersReset` clears them).
  - *Capability interface for the form.* `InvestmentEmployeeSource` (a `Listenable`) is what the create form needs to show Company + Employee
    fields; hand the modal an `employeeSource` and they appear, leave it out for the self-service form. `extraFabActions` / `onViewHistory`
    carry the audit entries.
- **Create / edit form** (`InvestmentFormModal`): fiscal year (a dropdown of current year ±3, plus the record's own year when editing),
  investment type (from the utils map), amount, investment date (never in the future), optional maturity date (always after the investment
  date; cleared if the investment date moves past it), description and **one** document (pdf/doc/docx/jpg/jpeg/png ≤ 10MB). It validates
  locally — the amount is > 0 and ≤ 99,999,999.99, and the investment date must fall in the fiscal year or the next — and pops an
  `InvestmentFormData`. The company in the HR form only scopes the employee lookup and is never submitted. Editing changes every field
  except the employee.
- **Multipart:** create and update go out as `multipart/form-data` (one `investment_document` file part when a file was picked), built in
  `InvestmentRepositoryBase.sendMultipart` with the leave module's now-public `toMultipartFile`. On update an emptied optional field is sent
  as `''` (the backend should read it as null) so clearing it really clears it; on create it is simply left out. Cancel is a body-less
  `PATCH`, submit a body-less `POST`.
- **Details page:** a single page with a Signatories icon in the app bar once the backend returns layers, opening the
  [signatory modal](#signatory-approval-modal) via `SignatoryDetailsSection.hrm` (decisions only when the response flags them for the
  employee; never on the requester's own page). Cancel / Submit / Edit are FAB actions, each gated on its
  permission *and* the `can_cancel` / `can_submit` / `can_edit` flag; the document opens through `DownloadManager.openRemoteFile` using the
  leave module's `EmployeeLeaveDocumentTile`. A created declaration is a Draft, so creating opens straight into the details page.
- **Judgment calls (the API doc is silent or inconsistent) — revisit if the backend disagrees:**
  - The doc names the HR list filters Company / Employee / Fiscal Year / Status (no Investment Type, though `fetch/` accepts
    `investment_type`) and the self-service ones Investment Type / Fiscal Year / Status; both were built exactly as listed.
  - The employee lookup documents `employees_page` but no search param; `employee_search` is assumed by analogy with every sibling
    feature's employee lookup (harmless if ignored — Load More still works).
  - The doc gives no group for the two slugs; they sit under the existing `investment` sidebar group as priorities 1 and 2, with
    Investment Approval / Signatory moved to 3 and 4. If the backend files them elsewhere, only `featurePriorities` and `resolveRoute()`
    need to move.
  - `signatory_history` in the details response is parsed (`SignatoryHistory`) and shown from the signatory modal's history button.
  - Statuses are title-case (`Draft`, `Pending`, …), unlike Salary Advance's upper-case keys, so `investmentStatusColor` is its own map.
  - The doc offers no way to remove a document without replacing it, so the edit form only shows the existing one and lets the user
    replace it.
- Not exercised against a live backend: the API samples are the only evidence for response shapes.

### Signatory Layers (`lib/screens/leaveManagement/signatory_layers_screen.dart`, `signatory_layer_details_screen.dart`)

Reference for the [step-by-step list screen](#step-by-step-list-screen-a-chain-of-dependent-selections):
Company → Location → Leave Type → Signatory Layers, because `fetch/` needs `company_id`, `location_id` and
`policy_id`. Three providers: `SignatoryLayersProvider` (steps, layer list, department filter, create /
bulk-create / update / delete, audit), `SignatoryLayerDetailsProvider` (own permissions + record), and
`SignatoryLayerFormProvider` (option lists for the create / bulk-create / edit modals only — separate so the
modals work identically from the list screen and the details screen without disturbing either one's state).
Files: `modals/signatory_layer_form_modals.dart` (create, bulk create, edit + a private `_FormScope` that holds
the company → location → department cascade and their server-side search wiring, shared by all three, each
modal keeping its own layout), `modals/signatory_layer_signatories_sheet.dart` (the "`+N more`" viewer),
`utils/signatory_employee_picker.dart`, `utils/signatory_layer_step_breadcrumb.dart`,
`utils/signatory_layer_utils.dart`.

- **Judgment calls (the API doc is silent) — revisit if the backend disagrees:**
  - The doc lists plain `view` as the permission for **both** audit endpoints (by-id and model history),
    unlike Leave Policy / Leave Balance which say `audit-view` / `audit-view-model`. Treated as a shorthand and
    gated on `auditView` / `auditViewModel` like every other feature (fail-closed; the shared audit modals
    don't check permissions themselves, so the caller decides). If the backend really only wants `view`,
    change the two `PermissionAction` gates in `SignatoryLayersProvider` / `SignatoryLayerDetailsProvider`.
  - The layer list's department filter is sent as `department_id`; `fetch/`'s documented params don't list
    one, so it's assumed by analogy with `company_id`/`location_id`/`policy_id`.
  - Update (PUT) **always includes** `signatory_department` (`null` = all departments). A PUT that merely
    omits it may leave the old department in place. Create/bulk-create omit it when unset, per the doc.
  - Bulk create ignores the response body (the doc says "same as detail", which can't hold for many layers)
    and only checks the status.
  - The bulk form lists layers newest-first like the web form but **sends them oldest-first** — the API
    treats array position as the layer number.
- **The company is never submitted.** As with Overtime Record / Salary Advance, the modals' Company field only
  scopes the policy / location / department / employee lookups. Company, leave policy and location default
  to the list screen's step selections and can be changed; a selected value that isn't on the loaded first
  page is kept displayable by prepending it (`_withExtra`).
- **Edit modal input is a `SignatoryLayerEditSeed`**, built from a list item (needs the company id supplied by
  the step selection, since the list response has none) or from the detail response (`company_id`). The list
  item already carries every assigned signatory, so editing from the list needs no extra fetch.
- The signatory picker is `MultiSelectSearchableDropdown` (chips + search + select-all + load more) rather than
  the web's inline checkbox grid. Employee lists come from `employee=true` with `employee_search`.
- **Testing notes:** `CustomToast` does not render under `flutter test`, so widget tests can only assert the
  *effect* of a failed validation (modal still open, nothing popped), not the toast text.
  `test/helpers/fake_signatory_layer_repository.dart` is a fake repository (`implements` + `noSuchMethod`,
  swap the per-list closures to delay or fail a response) reusable for provider and modal tests.

### Application Template Settings — Loan / Salary Advance / Early Payout (`lib/screens/applicationTemplates/`)

Three sidebar features — **Loan Settings** (`loan` / `loan-settings`), **Salary Advance Settings**
(`salary-advance` / `salary-advance-settings`) and **Early Payout Settings** (`salary-advance` /
`payroll-payment-collection-settings`) — that are the same screen bound to a different module, exactly as on the
web (`ModuleSettingsPage` + `MODULE_CONFIG`). They are built once and configured, in the shape of
`ReportCatalogueScreen`:

- `ApplicationTemplateModuleConfig` (`lib/models/applicationTemplates/application_template_models.dart`) is the
  per-module data: the backend `module` string, the permission feature, title / noun, the settings base URL, which
  history block belongs to it (the other module's is refused on save), whether it carries the payroll slip, and its
  extra switches (`enable_interest` on Loan only, with a warning while on). The three screens
  (`salary_advance_settings_screen.dart`, `early_payout_settings_screen.dart`, `lib/screens/loan/loan_settings_screen.dart`)
  are ten lines each handing `ModuleSettingsScreen` its config and route.
- **One repository** (`ApplicationTemplateRepository`, root-registered) takes the module config on each settings
  call and builds the URL from it. **Two providers, both scoped to a screen**: `ModuleSettingsProvider` (page —
  permissions, companies, the General settings form, the template list, the editor catalogue, template actions,
  audit) and `TemplateEditorProvider` (route — the draft, the preview, save). Nothing is registered in `main.dart`
  except the repository.
- **Screen:** `AppShell` + `NestedScrollView` with two tabs — **General** (switch cards, an in-card Save that is
  enabled only while dirty, an `ExpandableFab` for Reset to Defaults / model Audit History) and **Application Templates** (a card
  per template with Default / Active chips and a menu: Sample PDF, Make default, Duplicate, Delete; New Template FAB
  only while the list is non-empty — the empty state has its own button). The company is the shared filter, so it
  lives in an end drawer opened from the app bar. Editing / creating pushes
  `AppRoutes.applicationTemplateEditor`; the editor is the [split-view editor](#split-view-editor-live-preview-above-draggable-tool-sheet-below).
- **Permissions:** the module's own feature for everything — view / create / update / delete / audit-view-model (the
  model-wide audit browser; there is no per-record history). The General tab
  saves through **create** when the company has no row yet and **update** after, so either permission lets it be
  edited. A template is edited with update, created / duplicated with create.
- **API:** the web page and `service_payroll/urls.py` are the spec (`application_templates_api_doc.txt` records it).
  Settings are one row per company, absent until saved; `GET …/settings/?company_id=` always answers, with
  `id: null, configured: false` and the model defaults for a company never configured. The settings payload is only
  booleans, parsed generically (every boolean the backend sends), so a new switch needs a `ModuleSettingToggle`
  and nothing else.
- **Editor facts worth knowing:**
  - Block types and their fields mirror `blocks.py` (`kBlockDefaults`). A new block is seeded from those defaults —
    the web editor does not, so a fresh letterhead shows its logo switch "off" while the backend prints it.
  - The preview is the server's: `POST application-templates/preview/` with the unsaved draft, validated by the same
    rules as a save, returns each block resolved. Rendering `**bold**` and the early payout's `payroll_breakdown`
    (`groups` arrive as `[label, rows]` *pairs*) goes beyond the web preview, which draws the first as literal text and
    the second not at all. An empty block list prints the built-in layout, so it is not previewed.
  - The picker hides the other module's history block, and `payroll_breakdown` everywhere but Early Payout (the
    renderer fills it only for payment collection). A block already on the page that the picker would hide still shows.
  - Text fields are plain (the PDF escapes its input); placeholders are inserted at the caret from a grouped sheet,
    and only the ones the catalogue marks `available` for the module are offered.
  - A template that has never been saved has no Sample PDF (the endpoint is per saved template, so it prints the last
    *saved* version even when the draft has changes — the tooltip says so).
- **Testing notes:** `test/helpers/fake_application_template_repository.dart` (`implements` + `noSuchMethod`, a
  `previewHandler` to delay or fail a render). The editor is tested end to end in
  `test/widgets/application_template_editor_screen_test.dart` (sheet snapping and dragging, expand / collapse, Move
  down, handle-drag reorder, typing → preview, save / discard), the viewport (pinch, double-tap, limits) in
  `template_preview_paper_test.dart`, and the screens through the real route name in `module_settings_screen_test.dart`.

### Salary Grades (`lib/screens/salary/`)

Feature key `salary-grade` = `PermissionFeature.salaryGrades`, group `salary`. Built from `service_payroll/urls.py`
(`salary-grades/…`), `views/salary/salary_grade.py`, `utils/utils_salary_grade/utils_salary_grade.py` and the web's
`salary/salary-grades/page.jsx` (+ its `salaryGradeApi.js`, modals and table config). A plain list: company /
status / salary-range filters, search, pagination, create, and per-card edit / clone / delete / history — **no details
page, because there is no details endpoint** (`fetch-all/` returns everything a grade has).

**Files:** `models/salary/salary_grade_models.dart`, `repositories/salaryRepositories/salary_grade_repository.dart`,
`providers/salaryProviders/salary_grade_provider.dart`, `screens/salary/salary_grades_screen.dart` (screen +
`SalaryGradeListCard`), `modals/salary_grade_modals.dart` (`SalaryGradeFormModal` create/edit,
`SalaryGradeDetailsModal`), `utils/salary_grade_utils.dart`. Tests: `test/helpers/salary_grade_fixtures.dart`
(`FakeSalaryGradeRepository` records every list query and mutation), `test/models/salary_grade_models_test.dart`,
`test/providers/salary_grade_provider_test.dart`, `test/widgets/salary_grades_screen_test.dart`.

- **The permission key is singular.** The backend decorator is `permission_name = "salary-grade"` and the web checks
  `'salary-grade'`; the registry and the sidebar map (`featurePriorities`) used to say `salary-grades`, which can never
  match a feature the backend returns, so the sidebar entry could not have resolved. Both were corrected, and
  `resolveRoute` gained a `salary` group case mapping `salary-grade` → `AppRoutes.salaryGrades` (without it the
  fallback `featureRoute()` composes `/salary/salary-grade`, which is not the route). A route name and the permission
  key are different things: the route stays `/salary/salary-grades` like the web's.
- **Tapping a card opens a read-only sheet**, not a page: name, code, status, the range, company (with short name),
  created / last updated and the description ("No description provided." when empty). It is a `shrinkWrap`
  `CustomScrollView` so the sheet is as tall as its content rather than full height. Edit / Clone / Delete / View History
  are the card's `PopupMenuButton`, each gated on its permission — Clone on `create`, which is what the backend guards
  it with.
- **Clone is a confirm, then a bare `POST`.** The backend lets the body override any field (including the company), the
  web sends none, and so does the app; the copy is the newest record, so the list goes back to page 1 to show it. The
  confirm and delete dialogs ignore a second tap while their request is in flight — a repeated clone would make two
  copies.
- **Delete answers `{"detail": …}`**, which `ApiService.extractMessage` does not read (it knows `error` / `message`), so
  the success toast is a fixed string. Deleting a page's only row steps the list back one page (the backend answers 404 for
  a page past the end).
- **Filter semantics are the backend's, not "range overlaps":** `min_salary` keeps grades whose *minimum is at least* the
  value, `max_salary` those whose *maximum is at most* it — the drawer labels say so. Both fields share one 600 ms debounce
  (`setSalaryRange`), and status is the leave-policy-style `bool?` option list. Changing company keeps the other filters
  (none of them is company-scoped); Reset clears them all and returns to the first company.
- **Latest list request wins** (`_listToken`) instead of the `if (loading) return` re-entrancy guard the older list
  providers use: with filters changing while a request is in flight, that guard silently drops the newer request and
  leaves stale results on screen. The provider also tracks `permissionStatus`, so the screen shows a skeleton until the
  forced permission check answers instead of flashing the no-permission view.
- **Money arrives as strings** (`"40000.00"`); `_asDouble` reads either. The form sends `min_salary` / `max_salary` as
  two-decimal strings, as the web does, and refuses a maximum below the minimum before asking (the serializer would 400).
  The grade code is generated server-side and read-only; edit shows the company read-only and omits it from the PATCH body
  (the web does the same).
- **History:** `{pk}/history/`'s module data is only `model_name` / `record_id` (no name), so the sheet header shows the
  grade's own name and code, taken from the list row.
- Not exercised against a live backend: shapes are read from the serializers and the web page.

### Salary Allowance Types & Salary Deduction Types (`lib/screens/salary/`)

Feature keys `salary-allowance-type` / `salary-deduction-type` (`PermissionFeature.salaryAllowanceType` /
`salaryDeductionType`, group `salary`). The backend calls the routes `allowance-types/…` and `deduction-types/…`
(`service_payroll/urls.py`, `views/allowance/allowance_type.py`, `views/deduction/deduction_type.py`,
`utils/utils_benefits_and_deduuction_type/`), so the endpoint constants are `salaryAllowanceType*` /
`salaryDeductionType*` but the paths say `allowance-types` / `deduction-types`. The plain "list + details page" shape — the
complement of Salary Grades: **here there *is* a details endpoint**, so a card opens a page and edit / delete / history
live there; the card's own menu holds only the record's audit history.

**Files (per feature):** `models/salary/salary_<x>_type_models.dart` (list row + a separate, richer detail model +
paged response), `repositories/salaryRepositories/salary_<x>_type_repository.dart`, two providers —
`SalaryXTypeProvider` (list: permissions view / create / audit-view / audit-view-model, filters, paging, create, history)
and `SalaryXTypeDetailsProvider` (own permissions view / update / delete / audit-view, record, update, delete, history),
`screens/salary/salary_<x>_types_screen.dart` (+ `SalaryXTypeListCard`),
`salary_<x>_type_details_screen.dart`, `modals/salary_<x>_type_modals.dart` (one create/edit form).
**Shared by both:** `models/salary/salary_type_common_models.dart` (company, choice list, yes/no filter option, utils
response, history module data) and `screens/salary/utils/salary_type_utils.dart` (money / percentage formatting, status and
category colours, default-amount validation). Tests: `test/helpers/salary_type_fixtures.dart` (a fake repository for each),
`test/models/salary_type_models_test.dart`, `test/providers/salary_type_providers_test.dart`,
`test/widgets/salary_{allowance,deduction}_type_screens_test.dart`.

- **Choice lists come from utils as `{VALUE: "Label"}` maps** (`builder.add_choices` is `dict(choices)`), not lists of
  `{value, label}` — `parseSalaryTypeChoices` reads either. The lists are fetched with `?static=true` along with the
  companies and replace the built-in defaults (`defaultAllowanceCalculationTypes`, `defaultDeductionCalculationTypes`,
  `defaultDeductionCategories`); the defaults are what a form uses until (or if) utils answers. The two types label
  `PERCENTAGE` differently ("of Base Salary" vs "of Gross Salary"), which is why the label is the server's, not ours.
- **Details provider fetches the choices itself, best effort** (`fetchCalculationTypes` / `fetchChoices`, errors
  swallowed): the edit form needs them and the page is fully usable on the defaults, so a failed utils call must not blank
  or error the page.
- **A percentage is strictly between 0 and 100.** The serializer's `validate_type_amounts` rejects 0 and 100; the web
  form only checks `> 100`. The app's form refuses both (`validateSalaryTypeDefaultAmount`) rather than letting the API
  be the validator. A fixed amount only has to be non-negative.
- **The deduction cap only bounds a fixed deduction.** `max_deduction_amount` is optional; the serializer refuses
  `cap < default_amount` only when the type is `FIXED` (a percentage default is a rate, not an amount), and the form does
  the same. An empty cap is sent as `null` (create and update): on update that is how a cap is cleared.
- **Company and code are fixed after creation.** The code is generated server-side and is read-only; the update serializer
  makes `company` read-only too, so the edit form shows the company as a disabled `CompanyFilterDropdown` and the PATCH
  body omits it. Create sends `company` only (the web also sends a redundant `company_id`).
- **The new record is not opened after create.** The web redirects to the details page; the app follows the app-wide
  convention instead (toast, list back to page 1, which is where the newest record is). `createXType` returns `bool`.
- **The details provider is app-wide, not route-scoped** — a details page here can never open another record of the same
  kind (see [Details screen](#details-screen-with-tabs)). The list and details providers share no state, so after an
  edit or delete the screen calls `SalaryXTypeProvider.refreshList()`; `afterDelete: true` steps the list back one page
  when the deleted row was the only one on it (the backend answers 404 for a page past the end).
- **Delete answers `{"detail": …}`**, which `ApiService.extractMessage` does not read, so the success toast is a fixed
  string; the dialog ignores a second tap while its request is in flight.
- **Two route constants per feature:** `/salary/salary-allowance-type` (what the web uses, and what `resolveRoute`'s
  fallback would compose) and `/salary/salary-allowance-type/details`, which takes the id as a bare `int` argument.
  `resolveRoute` still gets an explicit `salary` case per feature.
- **Test traps met here:** `TitleValueText` is rich text, so assert it with `find.textContaining(…, findRichText: true)`;
  a fixture name that equals a chip label ("Loan Repayment" is both a deduction name and the `LOAN` category's label)
  makes `find.text` match twice; and a details page is pushed over a blank page in tests so its back button and the pop
  after a delete have somewhere to go.
- Not exercised against a live backend: shapes are read from the serializers and the web pages.

### Bonus Types & Bonus Records (`lib/screens/salary/`)

Feature keys `bonus-types` / `bonus-records` (`PermissionFeature.bonusTypes` / `bonusRecords`, group `salary`).
Built from `service_payroll/urls.py`, `views/bonus/bonus_{type,record}.py`, `utils/utils_bonuses/` and the web's
`salary/bonus-{types,records}/page.jsx` (+ `[id]/page.jsx`, modals, `bonusRecordsApi.js`). **Bonus Types** is the
[allowance / deduction types](#salary-allowance-types--salary-deduction-types-libscreenssalary) shape again (list, details
page, one create/edit form, reusing `salary_type_common_models.dart` and `salary_type_utils.dart`). **Bonus Records** adds a
selection-mode list, an approval workflow on the details page and a form that looks things up. The backend's bulk *upload*
(`bulk/…`) is not in the app.

**Files:** `models/salary/bonus_type_models.dart`, `bonus_record_models.dart`; `repositories/salaryRepositories/bonus_type_repository.dart`,
`bonus_record_repository.dart`; providers `BonusTypeProvider` / `BonusTypeDetailsProvider`, `BonusRecordProvider` (list,
`with SelectionModeMixin<int>`), `BonusRecordDetailsProvider`, and `BonusRecordFormProvider` (owned by the form modal);
screens `bonus_types_screen.dart`, `bonus_type_details_screen.dart`, `bonus_records_screen.dart`,
`bonus_record_details_screen.dart`; modals `bonus_type_modals.dart`, `bonus_record_form_modal.dart`,
`bonus_record_decision_modals.dart`; `utils/bonus_utils.dart` (formatting, status colours, `BonusBreakdownCard`). Tests:
`test/helpers/bonus_fixtures.dart` (a fake for each repository), `test/models/bonus_models_test.dart`,
`test/providers/bonus_providers_test.dart`, `test/widgets/bonus_type_screens_test.dart`, `bonus_record_screens_test.dart`.

- **Selection mode follows the Salary Advance pattern, with two decisions instead of one.** Only `PENDING` rows are
  selectable (`selectableIds` / `isItemSelectable`); entry is the app-bar menu's "Multi-Select" or a long press, both
  silently doing nothing without `approve` or `reject` (the bar shows Approve / Reject buttons only for the permission held).
  The card drops its horizontal margin because `SelectableListItem` pads the row. Selection is **per page**: every list
  load prunes selected ids that left the screen (`_pruneSelection`), a company change leaves selection mode, and a failed
  bulk call keeps the selection so it can be retried.
- **A bulk call is one request that can half-succeed.** `bulk-action/` decides each record in its own savepoint and answers
  `{total, succeeded, failed, results[]}` with HTTP 200 even when some were skipped. `BonusRecordProvider.bulkDecide`
  returns the result (`null` only when the call itself failed): a clean run toasts and the sheet closes, a partial one swaps
  the sheet to a per-record result list. The records are captured when the sheet opens, because deciding clears the selection
  and reloads the list under it. Reject asks for a reason in both the single and bulk dialogs — the backend does not insist,
  the web does.
- **The details page trusts the record's `can_*` flags** (`can_edit`, `can_delete`, `can_approve`, `can_reject`,
  `can_mark_as_paid`): each already folds in status and the caller's permission, so approve / reject / mark-as-paid are shown from
  the flag alone (no `approve` permission request on that provider), while edit / delete also need the `update` / `delete`
  permission checked there. The workflow actions are **app bar actions** (`buildDetailsAppBarActions`; at most two at a time —
  approve + reject while pending, mark as paid once approved), while edit / delete / history stay in the FAB.
  `BonusRecordDetailsProvider.actionInFlight` disables them while one runs, and a refusal still reloads the record because
  someone has probably decided it first. Mark as Paid is in the app although only approve / reject were asked for: without it an
  approved record is a dead end.
- **The detail response has no company id** (only names), but the edit form needs one to scope its lookups, so the details
  route takes a `BonusRecordDetailsArgs(id, companyId)` — the company the list was open on. Bonus types' details need only the id.
- **Form lookups: a modal-owned provider with paged, server-searched lists.** `BonusRecordFormProvider` holds three
  `PagedOptionList`s (employees, bonus types, pay periods) loaded in **one** utils call
  (`?company_id=…&employee=true&bonus_type=true&pay_period=true`), plus the amount preview. The utils keys are
  `employees`, `bonus_type` and `payperiods`, and only *active* bonus types are listed, so an edited record's own type is
  prepended when the page lacks it. Edit skips the employee list (the employee is fixed and shown as a card). The list screen's
  filter drawer batches the same call and re-searches per list through `_ServerSearch` (a debounced controller listener whose
  `reset()` empties the box without searching, for Reset and company changes).
- **The amount is always the user's.** `calculate-amount/` is a reference: the form shows the salary, the rule and the result
  (`BonusBreakdownCard`) and, on **create only**, fills the amount from it (or the type's default amount when it can't be
  worked out); the user can overwrite it, and "Use calculated" puts it back. A token discards a preview for a pair the user has
  left. A failed preview shows its message and never blocks the form.
- **Validation differs from the allowance / deduction types.** A percentage bonus may be exactly 100 (`0 < p <= 100`; those
  types exclude 100); a fixed bonus needs an amount above zero; a performance bonus's baseline is optional. Whichever of
  `default_amount` / `percentage` a type doesn't use is sent as `null`, which is how switching type on edit clears the old
  one. The bonus name must be at least 3 characters. A bonus record's amount must be above zero (the web allows zero; the
  serializer does not).
- **A bonus type used by any record can't be deleted** (the backend says "Deactivate it instead"); the toast carries that.
- **No header block on the details pages.** The record's name, code chip, company and status chip are the first
  `InfoCardDetailed` ("… Information", using `InfoRow.valueWidget` for the chips), followed by the specifications, the description and
  a separate "Audit Information" card (created / last updated); the body is wrapped in a `SafeArea`. The salary allowance and deduction
  type details pages are built the same way.
- **Test traps met here:** `SelectionModeBar` overflows 420px in the test font, so selection-mode tests install the
  overflow-only `FlutterError.onError` filter *inside* the test (a `setUp` is overridden by the binding); the app bar's "More"
  menu and the cards' menus are all `PopupMenuButton`s, so address the card's with `find.descendant(of: find.byType(BonusRecordListCard)…)`.
- Not exercised against a live backend: shapes are read from the serializers and the web pages.

### Salary Structures (`lib/screens/salary/`)

Feature key `salary-structures` = `PermissionFeature.salaryStructures`, group `salary`. Built from `service_payroll/urls.py`,
`views/salary/salary_structure.py`, `utils/utils_salary_structures/utils_salary_structures.py` (+ the serializers) and the web's
`salary/salary-structures/page.jsx`, `[id]/page.jsx`, modals and `salaryStructureApi.js`. The biggest salary feature: a list
(with analytics and compare), and a **three-tab details page** — Details, Components & Structure Adjustments, Assigned Employees.

**Files:** `models/salary/salary_structure_models.dart`; `repositories/salaryRepositories/salary_structure_repository.dart`; providers
`SalaryStructureProvider` (list), `SalaryStructureDetailsProvider` (record + components + assigned employees, app-wide),
`SalaryStructureFormProvider` / `SalaryStructurePickerProvider` (`salary_structure_form_provider.dart`) and
`SalaryStructureAnalysisProvider` — the last three are **owned by the sheet that uses them**; screens `salary_structures_screen.dart`
(+ `SalaryStructureListCard`), `salary_structure_details_screen.dart`, `salary_structure_components_tab.dart`,
`salary_structure_employees_tab.dart` (+ `AssignedEmployeeCard`); `modals/salary_structure_{form,action,employee,analysis,compare,analytics}_modal(s).dart`;
`utils/salary_structure_utils.dart`. Tests: `test/helpers/salary_structure_fixtures.dart`, `test/models/salary_structure_models_test.dart`,
`test/providers/salary_structure_providers_test.dart`, `test/widgets/salary_structure_screens_test.dart`.

- **Permissions go beyond the usual six.** `analysis` guards breakdown-or-view, validate, compare and summary (breakdown also opens to
  `view`); `assign` guards assign-employees; **`delete` guards remove-employees**. The list needs `analysis` for its Compare and Analytics
  app bar icons; the details page shows Validate/Compare only with `analysis`, Clone with `create`, Assign with `assign`, and "Remove" /
  "Remove All" with `delete`. The web checks none of these.
- **Salary type is `BASE_SALARY` / `HOURLY_RATE`** (backend property and the `salary_type` filter); the web compares against `HOURLY`.
  `isHourlySalaryType` accepts both. A structure has exactly one of `base_salary` / `hourly_rate`, so the form sends the other as `null`.
  A base salary must lie in the grade's range (checked in the form); an hourly rate can only be checked server-side (the month depends on
  the company's working hours).
- **The list has a search** (`structure_name` / grade name); the web's page says there is none but the backend implements it.
- **Utils lists are paged and server-searched per flag:** `salary_grade`, `allowance_type`, `deduction_type`, `employee` (response key
  `employees`), searched with `salary_grade_search`, `allowance_type_search`, `deduction_type_search`, `employee_search`. They come back
  as id/name/code only and include **inactive** types, which the serializer then refuses ("is inactive") — the toast carries that.
- **Components are edited through a partial PATCH.** `update` replaces a whole `allowances` / `deductions` list, so Add / Remove send only
  that key with the new full id list (`SalaryStructureDetailsProvider._setComponents`); the edit form sends neither and leaves them alone.
  The detail response nests full allowance / deduction types, so no lookup is needed (the web fetches one).
- **Assigned Employees tab:** own `Scaffold` with an `ExpandableFab` (Assign — `assign`; Remove All — `delete`, only when the structure
  has employees; one action → plain FAB). The status filter is an **`Expansible` body under the search field**, opened by the filter
  `IconButton` in the field's `suffixIcon` (a `Badge` dot shows an active filter; "Clear filters" resets search + status). Per-card
  menu removes one employee.
  **Remove All is a selection mode** (`SelectionModeMixin<String>` on the details provider, ids = employee codes), entered by the FAB's
  Remove All action or a long press on a card: `startRemovalSelection` fetches **every** assigned employee (the web only removes the
  loaded page; 100 a time, the backend's max, behind a blocking progress dialog) and selects them all. The FAB becomes a `BulkActionBar`
  button — "Remove All" while everyone is selected, "Remove Selected (n)" once any is unticked — which opens the Remove Employees sheet
  (cancelling the sheet keeps the selection; a successful removal or Cancel ends the mode). Selection spans pages, so `SelectionModeBar`
  counts against all assigned employees, not the page.
- **Assign / remove semantics (backend):** both are all-or-nothing. An employee holds one assignment, so assigning someone who already
  has a structure **moves** them (the sheet says so; the list can't tell who). Remove with `effective_to` ends the assignment and keeps it
  as inactive history; without it the assignment is deleted. The web's extra remove fields (`effective_from`, custom salary, remarks) are
  ignored by the serializer, so the app sends `employees` + `effective_to` only. A structure with assigned employees can't be deleted —
  the page refuses before asking.
- **Analysis sheets own their provider** (`SalaryStructureAnalysisProvider`, one per sheet) because the list and the details page both
  open them. Analytics = `summary/` in a `KpiGrid` of `AnalyticsKpiTile`s + a ranked `AppBarChart` + the structure list. Compare picks from
  the same `summary/` (unpaged, searched locally), 2–4 structures, optional single base salary, result as a horizontally scrolling
  `Table`. Breakdown has a simulator that sends **either** `base_salary` **or** `hourly_rate` (the backend refuses both).
- **KpiGrid + `AnalyticsKpiTile`:** don't use `detail:` on tiles in a `KpiGrid` — its aspect ratio leaves no room for a third line and it
  overflows; put the sentence in a caption under the grid. Widget tests showing a `KpiGrid` need `devicePixelRatio = 3` (the ratio is
  derived from it; at 1 the tiles are ~20px tall).
- **Clone** sends only `structure_name` (the backend lets the body override anything). From the list the copy shows on page 1; from the
  details page the app `pushReplacementNamed`s to the copy, as the web does.
- **Routes:** `/salary/salary-structures` and `/salary/salary-structures/details` (bare `int` argument).
- **Test traps met here:** a scrollable `TabBar` leaves the third tab off-screen — drag the bar before tapping it, and tap the tab text
  `descendant` of the `TabBar` (the same words are an info row on the Details tab); a status label ("Inactive") is also a card chip, so
  disambiguate when picking it in a dropdown; sheets sit over the tab behind them, so scope finders to the sheet's type.
- Not exercised against a live backend: shapes are read from the serializers and the web pages.

### Company Salary Appraisal Settings (`lib/screens/salaryAppraisal/`)

Feature key `company-salary-appraisal-settings` = `PermissionFeature.companySalaryAppraisalSettings`, group `salary-appraisal`
(sidebar priority 2). Built from `salary_appraisal/urls.py`, `views/company_salary_appraisal_settings_viewset.py`,
`utils/utils_company_salary_appraisal_settings.py` + its serializers and the web's `company-salary-appraisal-settings/` pages.
One row **per company** (`OneToOneField`): the yearly policy %, the day and month the auto-increment runs, and the employees exempted.

**Files:** `models/salaryAppraisal/salary_appraisal_models.dart`; `repositories/salaryAppraisalRepositories/salary_appraisal_setting_repository.dart`;
providers (`providers/salaryAppraisalProviders/`) `SalaryAppraisalSettingProvider` (list), `SalaryAppraisalSettingDetailsProvider` (record + exempted list + selection mode,
app-wide), `SalaryAppraisalEmployeePickerProvider` (owned by the sheet); screens `salary_appraisal_settings_screen.dart`
(+ `SalaryAppraisalSettingCard`), `salary_appraisal_setting_details_screen.dart`, `salary_appraisal_setting_exempted_tab.dart`
(+ `ExemptedEmployeeCard`); `modals/salary_appraisal_setting_modals.dart` (form, add-exempted sheet, remove confirmation);
`utils/salary_appraisal_utils.dart`. Tests: `test/helpers/salary_appraisal_fixtures.dart`,
`test/providers/salary_appraisal_setting_providers_test.dart`, `test/widgets/salary_appraisal_setting_screens_test.dart`.

- **The list has no search** (the backend `fetch/` only takes `company_id`), so the filter icon sits in the app bar's `actions`
  (`FeatureFilterDrawer`, company only). The list is one card per company, paged anyway.
- **Exempted employees are the details response's `skip_employees_details`: whole, never paginated.** The Exempted Employees tab
  therefore searches **locally** (`setExemptSearch`, no request) and the details page has two tabs (Details, Exempted Employees).
- **The backend only knows the exemptions as a list on the setting.** Add and remove are both `PATCH update/` with the **whole new
  `skip_employees` list** (so both need `update`, not `delete`; `canChangeExempted`). Adding merges the old and new codes into a set —
  the serializer refuses a repeated employee. Update is partial, so editing the policy sends no `skip_employees` and vice versa.
- **Removing is a selection mode, as on Assigned Employees** (`SelectionModeMixin<String>`, ids = employee codes), entered by the FAB's
  "Remove Exempted Employees" action or a long press on a card. There is nothing to fetch (the list is local), so
  `startRemovalSelection` is synchronous and selects **every** exempted employee, not just the ones the search shows. The bulk button
  reads "Remove All" while all are selected, "Remove Selected (n)" otherwise, and opens an `ActionConfirmationDialog` (the web's
  confirm; no extra fields to ask for, so no sheet). Cancelling keeps the selection; success or Cancel ends the mode.
- **Add Exempted Employees** picks from the company's active employees (`utils/?employee=true&company_id=` → `employees`, 20 a page,
  `employee_search`) in `MultiSelectSearchableDropdown`; those already exempted are filtered out of the options. The create form uses
  the same picker (it also picks the company, which empties the chosen employees and restarts the list); edit sends neither.
- **Validation mirrors the serializer:** policy ≥ 0 (the form also caps it at 100, the web's input `max`); month 1–12; day within the
  month — **February counts as 28** (`salaryAppraisalDaysInMonth`); skip employees must belong to the company. A second setting for a
  company is refused ("Settings already exist…"); creating returns the new id and the list follows the company it was made for.
- **Delete** is no longer refused when increment requests exist (API `4dd17874`, 2026-12-07; increments no longer need settings at all).
  A refusal's message is still toasted.
- **Test traps met here:** a non-scrollable two-tab `TabBar` overflows in the test font — the details screen uses a scrollable bar like
  Salary Structures; `DeleteDialog` has **two** `ElevatedButton`s (tap its `Delete` text), `ActionConfirmationDialog` has one
  (`Cancel` is an `OutlinedButton`); a `MultiSelectSearchableDropdown` panel stays open after a pick and covers the submit button —
  tap outside it first; the picker's option row overflows by a fraction in the test font (`_ignoreRenderOverflow()`).
- Not exercised against a live backend: shapes are read from the serializers and the web pages.

### Employee Salary Increment Management & My Salary Increment Requests (`lib/screens/salaryAppraisal/`)

HR raising and managing **other employees'** salary increment requests (`salary_appraisal/salary-increment-management/`, permission
feature `employee-salary-increment-management` = `PermissionFeature.employeeSalaryIncrementManagement`, sidebar priority 4) and the
employee's own (`salary_appraisal/salary-appraisal/`, feature `employee-salary-increment-request` =
`PermissionFeature.employeeSalaryIncrementRequest`, priority 3). Same responses, so the two share everything below the permission key —
the pattern of the [Encashment pair](#employee-encashment-management-libscreensleavemanagementemployee_encashment_management_screendart-employee_encashment_details_screendart).
Built from the two viewsets, `utils/utils_salary_increment_request.py`, `serializers/salary_increment_request_serializer.py` and the web's
`employee-salary-increment-management/` and `employee-salary-increment-request/` pages.

**Files:** `models/salaryAppraisal/salary_increment_models.dart` (list item, detail, current salary, option, utils — shared);
`repositories/salaryAppraisalRepositories/salary_increment_repository.dart` (`SalaryIncrementRepositoryBase` + `SalaryIncrementEndpoints`
`.management` / `.self`, `SalaryIncrementManagementRepository`, `MySalaryIncrementRepository`); providers
(`providers/salaryAppraisalProviders/`) `SalaryIncrementManagementProvider` / `MySalaryIncrementsProvider` (lists), `SalaryIncrementDetailsProviderBase` →
`SalaryIncrementManagementDetailsProvider` (+ history) / `MySalaryIncrementDetailsProvider` (`salary_increment_details_providers.dart`),
`SalaryIncrementFormProvider` (owned by the form); screens `salary_increment_management_screen.dart`,
`salary_increment_management_details_screen.dart`, `my_salary_increments_screen.dart`, `my_salary_increment_details_screen.dart`;
shared `modals/salary_increment_form_modal.dart`, `utils/salary_increment_details_view.dart` (`SalaryIncrementDetailsView`),
`utils/salary_increment_widgets.dart` (`SalaryIncrementListCard`), `utils/salary_increment_utils.dart`. Tests:
`test/helpers/salary_increment_fixtures.dart` (a `FakeIncrementApi` mixin behind both fake repositories),
`test/providers/salary_increment_providers_test.dart`, `test/widgets/salary_increment_screens_test.dart`.

- **A request carries every final value while it is a draft** — percentage and the final designation, salary structure, working
  location and department, plus effective dates and remarks. Create only produces a **draft**; update, submit and cancel are on the
  details page, each gated on its permission *and* the response's `can_edit` / `can_submit` / `can_cancel`. After a create the screen
  pushes the details route (`createRequest` returns the id, not a bool). The four finals are **required in the form, as on the web**,
  although the backend allows null (null means "unchanged" when the increment is applied) — loosen `_submit` if that is wanted.
- **`can_cancel` is hard-coded `False` by the backend today** (the real check is commented out in `get_can_cancel`), so the Cancel action
  never appears even though `PATCH cancel/` exists (self: draft; HR: draft or pending). The web shows the same. Nothing to change in the
  app once the backend returns the flag.
- **The company travels in the route arguments** (`SalaryIncrementDetailsArgs(requestId, companyId)`): no response carries it, and the
  edit form needs it to list the designations/structures/locations/departments that may be chosen. HR passes the list's selected
  company; the employee's list passes the first of their companies (a self list never sends a company — the backend ignores it).
- **The form owns its option lists** (`SalaryIncrementFormProvider`, one utils call: `designation`, `salary_structure`, `location`,
  `department`, + `employee` for HR). Keys are inconsistent and the parser copes: `designations`, **`salary_structure`** (singular),
  `locations`, `departments` (with `location__name` — a department name alone repeats), `employees`. The edit form adds the record's own
  final refs to the options (they may be inactive or on a later page). HR picks company → employee; the employee's own form only the
  company (`CompanyFilterDropdown` disables itself with one) and loads their salary on open.
- **`current-salary/` nests the employee** (`employee: {employee_id, full_name, …}` — the assignment's detail serializer, on all three
  appraisal / increment endpoints); only HR's increment management adds `employee_department` / `employee_designation` names. A test fixture
  with a string `employee` hid a raw-map-in-the-UI bug until 2026-11-25 — keep fixtures in the server's shape.
- **`current-salary/` is the salary the request starts from**: HR passes `employee_id`; the employee's own takes nothing. A custom
  figure on the assignment wins over the structure's. An hourly employee has `hourly_rate` and no `base_salary`, so the card and the
  live preview speak in rates ("৳250.00 / hr"); the percentage is the same either way. An employee with no active structure is an error
  in the card and the form's submit is disabled (the backend refuses it).
- **Validation mirrors the serializer, not the web:** percentage must be **> 0** and ≤ 1000 (the web allows 0); effective-from can't be
  in the past — **unless an edit leaves the saved date untouched**; effective-to not before it; one open (draft/pending) request per
  employee (the toast carries the refusal).
- **Details are one page, no tabs:** request, salary breakdown, a current-vs-proposed comparison (changed rows flagged — the current
  values are live, so after the increment applies they equal the finals), employee (HR only), timeline, remarks. Signatories open from an
  app-bar icon as an HRM modal: `SignatoryDetailsSection.hrm` for HR (an approver decides when the server's `can_*` flags say so),
  `.viewOnly` on the employee's page. Decisions refetch the details **silently**.
- **Only HR has audit routes.** The employee viewset has no `history/` or `model-history/` (the web calls them and would 404), so My
  Salary Increment Requests has no history anywhere; HR has the per-card "View History", the details FAB's history and the model history.
- **Filters:** HR — Company → Employee (paged, server-searched) → Status in the drawer, search in the field (`search` matches name or
  code); self — Status only, so the filter icon is in the app bar (no search field). Statuses come from `utils/?static=true` (`status`
  map) with built-in names until it answers.
- **Test traps met here:** a card label ("Employee") also appears as the "Raised By" value — assert on a label unique to the card
  ("Employee ID"); the form's four dropdowns are picked by their `Select …` default text; the date field is read-only, so tap it and the
  dialog's `OK` (today); an `EntityFilterDropdown` panel overflows by a fraction in the test font (`_ignoreRenderOverflow()`).
- Not exercised against a live backend: shapes are read from the serializers and the web pages.

### Employee Promotion and Appraisals & Automated Salary Appraisals (`lib/screens/salaryAppraisal/`)

> **2026-11-24 update:** appraisals carry an `action_type` (salary change / promotion / demotion) and a salary-neutral `no_change` type — see *Web /
> backend changes of 2026-11-22 (midday) → 11-23* under Payroll Disbursement.

HR's own appraisals (`salary_appraisal/hr-salary-appraisal/`, permission feature `hr-salary-appraisal` =
`PermissionFeature.hrSalaryAppraisal`, sidebar priority 4) and the ones the yearly policy creates
(`salary_appraisal/company-salary-appraisal/`, feature **`auto-created-appraisals`** =
`PermissionFeature.automatedSalaryAppraisals`, priority 5 — the web route is `automated-salary-appraisal` and the URL is
`company-salary-appraisal`, but the permission and the sidebar key are `auto-created-appraisals`). Sidebar labels are the web titles
("Employee Promotion and Appraisals", "Automated Salary Appraisals"). Built from `salary_appraisal/urls.py`,
`views/hr_salary_appraisal_viewset.py`, `views/company_salary_appraisal_viewset.py`, `utils/utils_salary_appraisal.py`,
`serializers/salary_appraisal_serializer.py`, the report viewset and the web's two pages. The responses are one shape, so the two
share everything below the permission key — the [Encashment](#employee-encashment-management-libscreensleavemanagementemployee_encashment_management_screendart-employee_encashment_details_screendart) /
[Increment](#employee-salary-increment-management--my-salary-increment-requests-libscreenssalaryappraisal) pattern again.

**Files:** `models/salaryAppraisal/salary_appraisal_record_models.dart` (list item, detail, preview, static utils; employee / ref / option /
current-salary / options-utils models are the **increment** models', imported); `repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart`
(`SalaryAppraisalRecordRepositoryBase` + `SalaryAppraisalRecordEndpoints.hr` / `.automated`, `HrSalaryAppraisalRepository`,
`AutoSalaryAppraisalRepository`); providers (`providers/salaryAppraisalProviders/`) `salary_appraisal_records_provider_base.dart` (list base) →
`HrSalaryAppraisalProvider` / `AutoSalaryAppraisalProvider` (`salary_appraisal_list_providers.dart`), and
`SalaryAppraisalDetailsProviderBase` → `HrSalaryAppraisalDetailsProvider` / `AutoSalaryAppraisalDetailsProvider`
(`salary_appraisal_details_providers.dart`); screens `salary_appraisal_records_screen.dart` (the **one** list screen) with thin
`hr_salary_appraisal_screen.dart` / `auto_salary_appraisal_screen.dart`, and `hr_salary_appraisal_details_screen.dart` /
`auto_salary_appraisal_details_screen.dart` over `utils/salary_appraisal_record_details_view.dart`; `utils/salary_appraisal_record_utils.dart`
(`SalaryAppraisalListCard`, colours, formatters); `modals/salary_appraisal_record_modals.dart` (HR create / edit and the approve form).
Tests: `test/helpers/salary_appraisal_record_fixtures.dart` (a `FakeAppraisalApi` mixin behind both fake repositories),
`test/providers/salary_appraisal_record_providers_test.dart`, `test/widgets/salary_appraisal_record_screens_test.dart`.

- **An HR appraisal is a draft, then goes through the ERP signatory chain** (API `4dd17874`, web `3876b15a4`, ERP `b77aa6e3`;
  2026-12-07). `create/` saves a **draft** and schedules nothing; only a draft can be updated; `POST {pk}/submit/` (permission `submit`,
  task type `salary_appraisal`) sends it for approval; after approval it applies on its effective date. Two server fields say where it is:
  `approval_status` (`draft` / `pending` / `approved` / `rejected`; **null** for automated appraisals and those older than the step) and
  `workflow_status` (`applied` / `scheduled`; null until approved). The model calls them `signatoryStatus` / `workflowStatus`, because
  `approvalStatus` already holds `auto_created_approval_status`. `can_edit` = draft, `can_submit` = draft, `can_delete` = not applied and
  approval status null or draft. Details add `signatory_details` / `signatory_history` (null for a draft): the app-bar **Signatories** icon
  opens `SignatoryDetailsSection.hrm`, and a decision refetches the record and the list (`onSignatoryChange`). The record is a deep link
  (`salary-appraisal/hr-salary-appraisal/{id}`). The server also refuses rejecting an appraisal or increment that is already applied.
- **Automated appraisals have no draft and no chain.** One is `Pending` until HR `PATCH approve/` (which applies it **at once**, optionally
  with a new `change_by` and final placement) or `PATCH reject/`. `can_delete` = not applied and pending; `can_approve` / `can_reject` =
  pending. Every action is gated on its permission *and* its flag.
- **One list screen, config + hooks** (`SalaryAppraisalRecordsScreen<P extends SalaryAppraisalRecordsProviderBase>`): the config names the
  title, routes, model-history endpoint and what the status filter means; the hooks add what only HR has (`appBarActions` = the report
  menu, `extraFabActions` / `emptyAction` = create). The status filter is `status` for HR (`draft` / `pending` / `approved` / `rejected` /
  `applied` / `scheduled`; the server answers 400 to anything else) and `approval_status` (`Pending` / `Approved` / `Rejected`, from utils)
  for the automated list — one `status` in the provider, `SalaryAppraisalRecordEndpoints.statusParam` picks the query name. The card shows
  the approval chip for automated rows (plus an "Applied" chip once applied). HR's shows the approval status (or, without one, the workflow
  status) on top and the workflow status below when both exist.
- **The record carries its company** (`company_details.id`), so the details route argument is a **bare record id** — unlike the increment
  details, which need `SalaryIncrementDetailsArgs`. The edit and approve forms read the company from the loaded record.
- **The form provider is reused through two small interfaces** (`SalaryIncrementOptionsSource`, `SalaryIncrementCurrentSalarySource` in
  `salary_increment_repository.dart`): `SalaryIncrementFormProvider` only needs `fetchOptions`, and `loadCurrentSalary` is a no-op for a
  repository that can't answer it. HR's repository serves both; the automated one has no `current-salary/`, so its approve form starts from
  the salary on the record instead. The utils keys are the increment ones (`designations`, `salary_structure`, `locations`, `departments`,
  `employees`).
- **Two forms, one placement block** (`_PlacementState` mixin: the four final dropdowns, their debounced searches, the payload and the
  "all four required" check). HR **create** picks company → employee (salary is then loaded, with a live ± preview); **edit** fixes both and
  shows the salary the appraisal was raised on. **Approve** starts from the record's final values (else the current ones), so approving
  untouched accepts the policy's proposal. The four finals are required in the forms as on the web, although the backend defaults a missing
  one to the current value.
- **HR create defaults the four finals to where the employee sits today** (web `f109b55ce`, backend `ea019460`, 2026-11-15; built 2026-11-19).
  HR's `current-salary/` now also answers `current_placement` — `{designation{id,title}, salary_structure{id,structure_name},
  working_location{id,name}, department{id,name}}`, any of them `null` — so a pay-only appraisal needs just the final salary and a date.
  `SalaryIncrementCurrentSalary.placement` (`SalaryIncrementCurrentPlacement`, refs reuse `SalaryIncrementRef`; the assignment's own
  `salary_structure` stands in when the placement names none, as the web does) feeds `_PlacementState.takeCurrentPlacement`, which sets the four
  ids **and keeps the refs as `prefilled`** so each dropdown can show its pick through `_withOwn` before the option list (a paged, searched page)
  holds it. `_AppraisalFormState._loadSalaryAndPlacement` awaits `loadCurrentSalary` and **drops the answer unless that employee is still the
  picked one** (a slow response for the last employee must not fill the next one's form); picking another employee, clearing, changing company or a
  failed load all `clearPlacement()` first. The picks stay editable. Only the HR create form: edit and the automated *approve* form start from the
  record, and the increment endpoints send no `current_placement` (the model then has `placement == null`).
- **HR's create / edit form takes an *Action Type* and a *Final Salary*** — there is **no Appraisal Type field** (web `d47a60f61`; the app
  caught up 2026-11-25). The server derives `change_by` and `appraisal_type` (`increment` / `decrement` / `no_change`) from `final_salary`
  and **ignores both if sent**, so the payload carries neither: `action_type`, `final_salary`, the four finals, the dates, `exclude`.
  Create prefills the final salary with the current one (changing employee or company clears it); edit starts from the record's. A line
  under *Action Type* says what the action changes. The card shows `+৳4,000.00 (10.00%)` or *No salary change*.
  The **approve** form is unchanged: it still sends `change_by` (`Adjustment Rate (%)`).
- **Validation:** create / edit — final salary ≥ 0, current salary > 0; a **salary change** must differ from the current salary, a
  **promotion / demotion** may keep it but must pick a **different designation** (both shown inline under their fields). Approve —
  `change_by` **> 0** (the web's approve form allows 0; the backend refuses it) and ≤ 1000 (the web's `max`), a decrement ≤ 100. Always:
  effective-to not before effective-from. Unlike increments, **a past effective date is allowed**.
- **Labels follow the web per page:** `appraisal_type` (increment / decrement / no change) is **Salary Change** on HR's list filter and
  details, and **Appraisal Type** on the automated pages (`config.automated` / the details view's `automated`). `action_type` is **Action
  Type** (HR only in the filter).
- **`exclude` is the company's skip list**, not an eligibility check (the web's helper text says otherwise): `true` (a 400 if the company has
  no settings) takes effect **when the appraisal is approved**, not when it is saved. Create and update both send it; edit starts from the
  detail's `is_skipped_from_policy`, which reports the recorded choice until then.
- **The PDF / Excel report is HR's only** (`generate-report/export-pdf|excel/`, permissions `export` / `excel_export` **of `hr-salary-appraisal`**).
  It lists `SalaryChangeHistory` (the *applied* changes), reads `company_id` and — of the list's filters — only `employee_id` (it also takes
  `location`, `department`, `start_date`, `end_date`, `fiscal_year`, which the app doesn't offer), ignores search / type / status, and answers 400
  "No salary change history found…" for an empty result. The web also puts an export menu on the automated page, gated on
  `auto-created-appraisals`, but the endpoint checks `hr-salary-appraisal`, so the app leaves it off there.
- **Audit:** both have `history/` and `model-history/` (the automated one's web client spells it `model-histroy` in a comment only; the
  route is `model-history/`). Per-record history is the card menu and the details FAB; model history is the list FAB.
- **Test traps met here:** the create form's "Increment" type text is ambiguous once a preview shows (its label is also "Increment") — scope
  the finder to `EntityFilterDropdown<SalaryTypeChoice>` (`_pickDecrement`); the final-salary field is found by its label
  `Final Salary (৳)` (the fixtures' salary is 40,000, so 44,000 is the 10 % increment); an untyped `find.byType(PopupMenuButton)` counts only the card menus (the export menu is a
  `PopupMenuButton<bool>`); `DeleteDialog` is confirmed by its `Delete` text, `ActionConfirmationDialog` by its only `ElevatedButton`;
  asserting a toast's text in a provider test finds nothing — assert the outcome instead; a `showModalBottomSheet` survives
  `pumpWidget` of a new home, so close it before rendering the next screen in a visual check.
- Not exercised against a live backend: shapes are read from the serializers and the web pages.

### Mess Fooding Config & Management (`lib/screens/messFooding/`)

Feature keys `mess-fooding-config` / `mess-fooding-management`, plus the two that live on a header's page,
`mess-fooding-disbursement` and `mess-fooding-collection` (`PermissionFeature.messFoodingConfig` / `messFoodingManagement` /
`messFoodingDisbursement` / `messFoodingCollection`); sidebar group `mess-fooding` (priority 8 since Employee Offboarding took 7).
Built from `mess_fooding/urls.py`, the four viewsets, `util/` and `serializer/`, and the web's `mess-fooding/` pages. The backend app
mounts four routers under `/api/mess-fooding/` — `mess-fooding` (Config), `mess-fooding-header` (Management), `mess-fooding-credited`
(Disbursements) and `mess-fooding-debited` (Collections) — and one `mess-fooding-util/` router with a utils route for each
(`util/`, `mess-fooding-header-util/`, `mess-fooding-credited-util/`, `mess-fooding-debited-util/`).

**Files:** `models/messFooding/mess_fooding_{common,config,header,entry}_models.dart`; `repositories/messFoodingRepositories/`
(`mess_fooding_repository_base.dart` — JSON helpers + history — then one repository per router; collection bulk upload goes through
`BulkUploadRepository`'s `MessFoodingCollectionBulkRepository`);
`providers/messFoodingProviders/` (`MessFoodingConfigProvider`, `MessFoodingHeaderProvider`, `MessFoodingHeaderDetailsProvider`, the two
tab providers over `MessFoodingEntryProviderBase<T>`, three form-owned option providers, and the `MessFoodingPermissionsMixin` /
`MessFoodingHistoryMixin`); screens `mess_fooding_config_screen.dart`, `mess_fooding_management_screen.dart`,
`mess_fooding_management_details_screen.dart`, `mess_fooding_entry_tab.dart` (+ the thin `…_collections_tab.dart` /
`…_disbursements_tab.dart`), `modals/` and `utils/`. Tests: `test/helpers/mess_fooding_fixtures.dart` (a fake per repository),
`test/models/mess_fooding_models_test.dart`, `test/providers/mess_fooding_providers_test.dart`, `test/widgets/mess_fooding_screens_test.dart`.

- **Config has no edit.** The web's edit modal disables the company *and* the location dropdown, so "Update" can only resubmit what was
  there; the backend's PATCH exists but moving a config to another location would silently re-home every header under it. The app offers
  create and delete only (and the repository has no update call). Tapping a card opens a read-only sheet of the list row.
- **A header's page has three tabs** — Details, Collection Records, Disbursements — and each tab past the first needs its own feature's
  `view` (the web checks the same two), so the tab list is built from the permission check (`TabController` created once it answers, with a
  `TickerProviderStateMixin`); with neither, the page is the details alone and drops the `TabBar`. Submit / Finalize / Export PDF are app
  bar actions (`buildDetailsAppBarActions`), Edit / Delete / History the Details tab's FAB. Submit and finalize ask first; a refusal still
  reloads the header, since someone has usually got there first.
- **Create a header, then open it** (as the web does) — unlike the salary types, where the list just goes back to page 1: a header is a
  container whose next step is entering its disbursements and collections.
- **Whether rows can change is the header's `can_edit`, not the list's `can_update`.** The collection / disbursement list answers carry a
  `can_update`, but it is computed from the first row and is `false` for an empty list — exactly when the first entry is added. The tabs take
  `canEditHeader` from the header detail instead, and the detail's `can_delete` gates Delete.
- **`MessFoodingEntryTab<T, P>` is the shared tab.** Disbursements and collections are the same shape of tab (search + date-range sheet,
  summary above the list, pagination, add / edit / delete / history, model history scoped by `company_id` + `mess_fooding_header_id`), so one
  generic widget drives an app-wide `MessFoodingEntryProviderBase<T>` and the two thin files only supply the card, the form and the labels.
  The provider is app-wide, so the tab calls `resetState()` then `attach(headerId:, companyId:)` when it opens.
- **The summary figures come from the collection list.** `grand_total_credited` / `grand_total_debited` / `grand_total_collected_by_payroll`
  arrive with every page of `mess-fooding-debited/list/`, so the details provider asks for a page of one (`fetchTotals`) and a tab calls it
  again after any change. "Collectable" (charged) and "collected" (withheld by payroll, what the accrual voucher credits) are different
  numbers; the collected line turns to a warning while there is a gap.
- **Collection bulk upload is the shared, job-based bulk framework.** The old `bulk-upload/` / `bulk-download-template/` routes are gone (they
  404); the collections router now mounts `mess-fooding-debited/bulk/…` (`options`, `template/{excel,csv,json}`, `upload/{excel,csv,json}`,
  `history`, `{uuid}/status|rows|error-report|commit|cancel`), the same engine Employee Benefits & Deductions use, so the tab reuses
  `BulkUploadModal` / `BulkUploadHistoryModal` with `MessFoodingCollectionBulkRepository` (`BulkUploadEndpoints.messFoodingCollections`).
  Excel, CSV and JSON are all supported for template and upload; which ones are offered comes from the user's permissions (umbrella `bulk_upload`
  grants all three, or `bulk-upload-excel|csv|json` one each — `MessFoodingCollectionProvider.bulkFormats`). The header scope travels as `params`:
  the template takes `mess_fooding_header_id` as a query param, the upload sends `params` as a JSON-string multipart field
  (`BulkUploadModal(params: …)` → `BulkUploadProvider.params`). The tab has one FAB entry, "Bulk Operations", that opens a chooser
  (Bulk Upload / Upload History); a finished job refreshes the list and the header's totals.
- **The header list carries totals and per-row flags.** `mess-fooding-header/list/` returns `total_disbursed`, `total_collectable`,
  `total_collected`, `net_balance`, `can_submit` (DRAFT) and `can_finalize` (SUBMITTED); the card shows the figures and has no tap target of its own
  (the card menu / selection mode drive it).
- **Pay period summary PDF** (2026-12-14; web `3c608a41f`, API `9c8bb855`): app-bar "More" → Export Summary PDF, offered once a pay period is
  filtered and with `export` on `mess-fooding-management`. `MessFoodingSummaryExportModal` lists every header of the period (whatever the other
  filters, up to 500) ticked; `GET mess-fooding-header/export-summary-pdf/?company_id=&pay_period_id=&mess_fooding_header_ids=` downloads it.
  **With everything ticked no ids are sent**, so a header added since the list loaded is included.
- **Multi-select and bulk submit / finalize** (`MessFoodingHeaderProvider` mixes in `SelectionModeMixin<int>`): app-bar "More" → Multi-Select,
  long press also starts it. As on the web it needs a **pay period filter** (else a toast asks for one) and works per page; only headers whose
  `can_submit` / `can_finalize` allows the action are selectable. `POST bulk-submit/` / `bulk-finalize/` (`{company_id, ids}`, max 500) is never
  all-or-nothing: the answer lists each header's outcome, shown in `MessFoodingBulkActionResultsDialog`. Selection mode exits and the page reloads
  after any answer (headers move state); a failed call keeps the selection. Permissions are `submit` / `finalize` on `mess-fooding-management`.
- **Forms don't let the API be the validator for a closed pay period.** Entries can only be written to an `OPEN` period, so the entry forms show
  a warning and disable the button when the header's pay period isn't open; dates are picked inside the period. The collection form shows the
  remaining disbursement budget (`credited - debited`, plus the record's own amount when editing) because the backend refuses a collection that
  would exceed it.
- **Utils keys to remember:** the header utils list is `payperiods` (one word) and its `mess_fooding` rows are `{id, company__name,
  location__name}`; the web's header modal reads `pay_periods` and `pk` / `location_name`, which never match, so read the backend.
  `CompanyLocationListSerializer` has no `location_code`, so the web's "Location Code" row never shows; the app doesn't offer one.
- **Test traps met here:** `TitleValueText` is rich text, so assert it with `find.textContaining(…, findRichText: true)`; tapping an
  `ExpandableFab` by type hits the middle of its (expanded-size) box, so tap its `FloatingActionButton`; the third tab starts off-screen on a
  phone (`ensureVisible` before tapping it); a dropdown hint that the page behind repeats ("July 2026") needs `.last`.
- Not exercised against a live backend: shapes are read from the serializers and the web pages.

### Employee Offboarding (`lib/screens/offboarding/`)

Five features, feature keys `employee-resignation-request` / `employee-resignation-management` / `company-resignation-policy-settings` /
`company-termination-policy-settings` / `employee-termination-management` (`PermissionFeature.myResignationRequests` /
`employeeResignationManagement` / `resignationPolicy` / `terminationPolicy` / `employeeTerminationManagement`); sidebar group `offboarding`
("Employee Offboarding", priority 7 — every group after it moved down one, `permissions` is now 20), children in the web's order. Built from
the web's `(admin)/offboarding/` pages and the backend. **The routes are not in `service_payroll/urls.py`**: they live in the `employee` app
(`HRM-API/employee/urls.py`, a `DefaultRouter`), all under `/api/employee/employee/` — `employee-resignation-requests` (self),
`employee-resignation-management` (HR), `company-resignation-policy-settings`, `company-termination-policy-settings` and
`employee-termination-management` (HR only), each with `utils/`, `fetch/`, `{pk}/details/`, `create/`, `{pk}/update/` (PATCH) and, for the two
requests, `cancel/` (PATCH) and `submit/` (POST). History (`{pk}/history/`, `model-history/`) exists on every router **except the self-service
one**. The legacy `employees` sidebar group still lists `company-termination`, `employee-resignation`, `termination-approval` and
`termination-signatory`; they have no route and are left alone (dead links, not part of this work).

**Files:** `models/offboarding/offboarding_{common,policy}_models.dart`, `resignation_models.dart`, `termination_models.dart`;
`repositories/offboardingRepositories/` (`offboarding_repository_base.dart` — JSON + multipart + history helpers and the two narrow source
interfaces, `resignation_repository_base.dart` with `ResignationEndpoints.self` / `.management`, `offboarding_policy_repository_base.dart` with
`OffboardingPolicyEndpoints.resignation` / `.termination`, the three leaf repositories and the standalone termination one);
`providers/offboardingProviders/` (four mixins — permissions, history, pagination, messages — then `ResignationsProviderBase` /
`ResignationDetailsProviderBase` and their self / HR subclasses, `EmployeeTerminationsProvider` / `EmployeeTerminationDetailsProvider`,
`OffboardingPoliciesProviderBase` / `OffboardingPolicyDetailsProviderBase` and their resignation / termination subclasses, and the form-owned
`OffboardingFormProvider`); screens `resignations_list_screen.dart` + `resignation_details_screen.dart` (shared), the two thin screens each
side, `offboarding_policies_screen.dart` + `offboarding_policy_details_screen.dart` (shared) and four thin policy files,
`employee_termination_management_screen.dart` + `employee_termination_details_screen.dart`, `modals/` (resignation, termination, policy forms)
and `utils/`. Tests: `test/helpers/offboarding_{fixtures,app}.dart`, `test/models/offboarding_models_test.dart`,
`test/providers/offboarding_providers_test.dart`, `test/widgets/offboarding_{resignation,policy,termination}_screens_test.dart`.

- **Three shapes, built from what the data says.** The two resignation features are an Investment-style pair: same rows, details and form, so
  one repository base, one list screen (`searchHint` null = no search field and the filter icon moves to the app bar), one details screen
  (`forHr` picks `SignatoryDetailsSection.hrm` vs `.viewOnly`) and one form (HR passes an `employeeSource` and `forHr`). The two policies are
  the same record under two names (only `resignation_count` / `termination_count` differs), so *everything* is shared and the thin files only
  name the provider, titles, routes and history endpoint. Termination is HR-only and has no twin, so it stands alone and borrows the form
  provider and the widgets.
- **The self-service list can't search or filter beyond status** — that is all the endpoint reads — so it sends nothing else; HR gets
  Company, Employee, Notice Period Type, Reason (resignation) / Type, Reason, Initiated By (termination) and Status. The Reason filter on HR
  resignations and the Initiated By filter on terminations go beyond the web (the backend supports them).
- **`company_id` is required on every HR utils / list call**, so the HR lists auto-select the first company and a company switch drops the
  employee and policy picks (they are the company's). An account with no company still gets the self-service list (unscoped); the HR
  termination list has nothing to ask for and shows the empty state.
- **A termination's details answer carries no company**, and the edit form needs one to list the notice policies (the web's edit modal never
  loads them for that reason). The route takes `TerminationDetailsArgs(terminationId, companyId)` from the list. Resignation details do carry
  `company_id`. A self-service create files under the employee's first company, with no UI for it.
- **Create, then open it** (a Draft is submitted from the details page), as in the encashment / early-payout features. A policy create instead
  goes back to page 1 and stays on the list. Update / cancel / submit live on the details page only, each gated on its permission *and* the
  response's `can_*` flag (`can_cancel` is draft *or* pending for a termination, draft only for a resignation). Every mutation re-reads the
  record quietly afterwards, refusal included.
- **Clearing a field must send `''`.** The update is a partial PATCH, so an omitted optional field is kept; DRF reads `''` as none. `toFields(
  isUpdate: true)` therefore sends empty strings for reason details, comments, payment, settlement and (termination) actual days. The web
  can't clear them. A notice length of `0` is a real answer (leaves at once), never "empty". The employee is only ever sent on create.
- **Business rules the form mirrors** (so the API isn't the validator): notice 0–365 days; amounts ≤ 99999999.99; letters pdf / doc / docx /
  jpg / jpeg / png up to 10MB; the self-service start date can't be in the past (an edit keeps the date it has), HR's can; a reason of
  `other` needs details; a policy whose name contains "lieu" asks for the payment in lieu (the web's own test); the mutual termination types
  (`mutual_agreement`, `early_retirement`, `voluntary_redundancy`) need a settlement and the acknowledged agreement. The backend also refuses a
  second open resignation, a resignation while a termination is open (and the reverse), an inactive employee and a policy of another
  company — all arrive as toasts. The last working day is `start + days`; a termination's effective date is the day after (same day with 0).
- **Exit dates (2026-11-22, web `7dbe25f2a`).** The date stored as the employee's exit date (`employee_resigned_date`, `…_termination_date`,
  `…_retired_date`, `…_inactive_date`) is the **first day the employee is gone** — the **last working day + 1** — and the last working day is the
  day before it. Production's `employee/tasks.py::_exit_date_after` writes it that way when the resignation / termination task runs, and
  `authentication/employee_access.py` locks the employee out *from* that date. The web now shows both ends: **Becomes Resigned On /
  Becomes Terminated On** (create and edit forms, details pages, the self-service resignation page) and, on the employee page, a **Last Working
  Day** beside the exit date. The app mirrors it with `lib/utils/exit_date_utils.dart` (`exitDateForLastWorkingDay`, `lastWorkingDayForExitDate`,
  calendar-day arithmetic so a DST change cannot shift it): *Becomes Resigned On* on the resignation details page (employee-facing and HR share
  `ResignationDetailsScreen`) and a "Becomes Resigned on:" line under the form's "Last working day"; *Becomes Terminated On* the same way on the
  termination details page and form; a **Last Working Day** fact on Employee Details (the Employment card and the header card) and, in the Edit
  Employee Basic step, a helper line under the exit-date field that reads "Last working day: … (the day before the …)". The two dates are never
  both stored: the app still sends and reads only the exit date. **Do not "fix" this to the backend's other variant:** HRM-API commit
  `8e876542` (2026-11-10, `_exit_date_for`, migration `employee/0051_exit_dates_to_last_working_day`) stores the last working day itself and shifts
  every stored date back a day, but it sits on a feature branch only — it is **not** in `origin/production` and the web's 11-19 commit documents
  the production rule. If it is ever merged, the web and this app flip together (the helpers are one line each).
- **Policies:** name ≤ 30 chars and unique per company, days 0–365, a policy's company can't change (edit shows it read-only), and delete is
  refused while records use it (the card shows "N Resignations / Terminations"). Deleting the last row of a later page steps back a page.
- **Web quirks not copied:** the web's details page tests `notice_period_type === 'payment_in_lieu'` against an integer id, so it never shows
  Payment In Lieu; the app shows it whenever the amount is non-null. The web has the resignation policy as a modal and the termination
  policy as a page; both get a list screen and a details page here.
- **Forms that are lazy lists.** The create / edit forms are `SliverList`s in a bottom sheet, so anything below the fold is not built; a
  widget test needs a tall view (`sizeForOffboarding` is 420×4000) or it cannot find the submit button.
- **Test traps met here:** a harness that denies by `feature|action` (`OffboardingPermissions`) is what tells the five features apart;
  `ExpandableFab` stays open after an action is tapped, so don't expand it twice; a confirm dialog whose title and button read the same
  ("Cancel Termination") needs `.last`; a details page opened without its list loaded makes "refresh the list" a no-op (no company), so
  assert the list refresh in the provider test; the policy cases are one `for` over a `_Kind` config so both features run every case.
- Not exercised against a live backend: shapes are read from the serializers, `employee/urls.py` and the web pages. Nothing is committed.

### Employee List, Add Employee, Details & Edit (`lib/screens/employees/`)

Four screens (`employees` sidebar group, routes `employeesEmployeeList` / `employeesAddEmployee` / `employeesEmployeeDetails` /
`employeesEditEmployee`; the last two are reached from the list and take arguments, so they are not in the sidebar), rebuilt from the web's
`(admin)/employees/employee-list` and `add-employee` pages and the `employee` app (`HRM-API/employee/urls.py`, `DefaultRouter` `employee`,
viewset `EmployeeBasicInformationViewSet_`, `permission_name = "employee"`), all under `/api/employee/employee/`: `employee-basic-utils/`
(`?static=true` → companies + statuses; `?company_id=&location|department|designation=true` → paged lookups; `?export_type=true`),
`fetch-employees/` (needs `company_id`; `status`, `location_id`, `department_id`, `designation_id`, `search`, `page`, `page_size`),
`{id}/detail/`, `{id}/delete/`, `{id}/history/`, `model-history/`, `export-report/`, `auto-generate-id/`, `create-employee/` (multipart, one
transaction), `emergency-contact-information/create/`, the per-section `…/utils/?static=true` routes and the job-based `bulk/` routes
(`options`, `template/excel`, `upload/excel`, `{id}/status|rows|error-report|commit|cancel`, `history`).

**Permissions.** The list and its actions use the `employee` feature (`PermissionFeature.employee`: view / create / delete / audit-view /
audit-view-model / export / excel_export / `bulk-upload-excel`). The list card's attendance reports now go through the employee router
(`employee` `view`), like the details page's. Add Employee gates on `add-employee` view / create, as the web does. One
`EmployeePermissionsMixin` keeps grants as `feature|action` pairs because the list spans two features.

**Files:** `models/employee/employee_{common,list,export,bulk}_models.dart`, `add_employee_models.dart` (the `AddEmployeeDraft`, every step's
validation, the payload and `parseEmployeeCreateFailure`); `repositories/employeeRepositories/` (`employee_repository_base.dart` with the
JSON / multipart / history / download helpers, then `employee_repository.dart`, `employee_form_repository.dart`,
`bulk_upload_repository.dart`); `providers/employeeProviders/` (`employee_provider_mixins.dart`,
`employees_provider.dart`, `employee_export_provider.dart`, `bulk_upload_providers.dart`,
`add_employee_provider.dart`); screens `employee_list_screen.dart`, `add_employee_screen.dart`, `modals/` (export report,
bulk upload + history in `bulk_upload_modals.dart`) and `utils/` (`employee_widgets.dart` for the card, avatar and slivers;
`add_employee_fields.dart` for the draft-backed fields; `add_employee_{required,optional}_steps.dart` for the eleven step bodies).
Tests: `test/helpers/employee_{fixtures,app}.dart`, `test/models/employee_models_test.dart`,
`test/providers/employee_providers_test.dart`, `test/widgets/employee_screens_test.dart`.

- **Replaced, not adapted:** the old list loaded everything and filtered on the device; the old bulk-add (employees / personal / contact /
  bank) and export-data endpoints no longer exist, so `EmployeeProvider`, `EmployeeExportDataProvider`, `EmployeeBulkOperationsProvider`,
  `EmployeeListRepository`, `EmployeeCard`, `EmployeeModel` and the four `BulkAdd…` modals are gone. The old attendance reports dialog
  (`AttendanceReportTarget`) and the profile sheet / `EmployeeProfileProvider` were later replaced by the details page (below). The
  newcomer / termination analytics (`employee-newcomer/count/`) was dropped from
  the list: the web's rewrite dropped it too, and it is meant for a separate dashboard (the backend route still exists).
- **List:** per company (no company → nothing to list), status defaults to Active as the web's, "All Statuses" clears it. A tap opens the
  details page and the list reloads its page on return (the page may have edited or deleted the employee). Departments are scoped on the
  picked location. Filter lookups are `PagedOptionList`s searched on the server.
- **Card and app bar:** the card's header column (between photo and menu) is ID + status chips in a `spaceBetween` wrap, the name, then
  `designation · department · location` (`employeePlacement`); phone and joining date follow as `TitleValueText`s (wrap, spacing 24) on the
  blueGrey panel. The app bar's `actions` hold Export (its own icon button) and a **Bulk** `PopupMenuButton` shown as the
  `layers_outlined` icon (upload, upload history; tooltip `Bulk`); the FAB keeps only model history and Add. The app bar's menu is also a
  `PopupMenuButton<void>`, so tests tap the card's through `EmployeeListCard`.
- **Export report:** report type, a custom-column picker (ordered chips, `max_columns`, fixed columns), location / department /
  status / hiring-date scope, PDF and Excel each behind its own permission. Starts on the list's current filters.
- **Bulk upload:** job-based and Excel only (all the employee spec offers). Upload → poll `status/` (fast, then backing off) → review
  invalid rows → import valid ones (or all, in strict mode) → poll again. `BulkUploadProvider` derives its stage from the job, never
  from its own flag. The history sheet re-reads a page while a job on it is running and can import a checked job. No "fix rows" panel: the
  employee spec has no `fix` routes.
- **Add Employee:** eleven steps, seven required. The employee ID is generated (company + appointment-or-working location + department) and
  read-only. Each step validates the way the serializers do, so the API is not the validator. Create unlocks once every required step is in
  order, from any step; a refusal jumps to the step the backend names. Optional steps are all-or-nothing once started; Skip empties them.
  The bottom bar is two rows: `n/7 required steps done` (left) with Skip (right, optional steps only), then Back · Create Employee
  (takes the width, label scales down) · Next.
- **Identity documents (2026-11-30, HRM-API `511606ab`, web `eed074da2`).** Nationality has a fourth number,
  `employee_birth_certificate_number` (≤ 30 characters, no scanned copy), and **any one** of National ID, Passport, SSN or
  birth certificate satisfies the "identify the employee" rule. It is on the Add / Edit Nationality step and the Employee Details
  card; `create-employee/` saves it (it goes through the same write serializer). The bulk-upload templates and exports do not
  carry it yet.
- **Web / backend mismatches found (and how they are handled):**
  - `create-employee/` reads **one** emergency contact (the flat `employee_emergency_contact_*` fields) and ignores the web's
    `emergency_contacts` array. The first contact travels with the create; the rest are filed afterwards through
    `emergency-contact-information/create/`, and a failure is reported in the success dialog without undoing the employee.
  - Salary structure and work schedule both read the same `effective_from` / `effective_to`. The web sends `schedule_effective_from`,
    `schedule_is_current`, `employee_workshift` and `salary_remarks`, none of which the backend reads. The app sends `workshift`,
    `is_current` and `remarks`, and the schedule step shows the shared period instead of asking for its own dates.
  - A failed create arrives flattened as `message: … | section: … | errors.field: …`; the app turns it into words and a step.
  - Blood group has no default here (the web defaults to `A+`); religion defaults to Islam.
- **Test traps met here:** the labels of `CustomTextFormField`, `EntityFilterDropdown` and `EmployeeFileField` are rich text (a " *" suffix
  when required), so find them by `widget.label` or `find.textContaining(…, findRichText: true)`; a toast cannot be asserted after
  `pumpAndSettle` (pump 100 ms × 6, assert, then expire it); a polling provider under `testWidgets` runs on the fake clock, so
  `pump(duration)` — not `runAsync` — fires its timer; `PlatformFile` in file_picker 13 is an abstract base class, so tests subclass it
  (`TestEmployeeFile`); a long hint next to a label overflowed the file field on a phone — stack them.
- Not exercised against a live backend: shapes are read from the serializers, `employee/urls.py` and the web pages. Nothing is committed.

#### Employee Details & Edit Employee

`EmployeeDetailsScreen(employeeId)` (route arg: the employee ID string) is a `NestedScrollView` with a scrollable `TabBar` of the web's tabs
(`EmployeeSection`: Basic Info, Nationality & ID, Contact & Address, Education & Career, Bank Details, Salary Structure, Work Schedule,
Compliance & Health). A section reads its records the first time it is opened (`EmployeeDetailsProvider.openSection`); pull-to-refresh
re-reads the employee and every section opened so far. The **Reporting** tab (the employee's org chart, `employee-hierarchy` `view`) is
offered only to those who hold that grant — see [Employee Hierarchy](#employee-hierarchy-libscreensemployees).

- **Records.** The employee is twelve `EmployeeSubsection`s, each behind `…/{slug}/{id}/detail|update|delete|history/`, `{slug}/create/`
  and `{slug}/model-history/` (`ApiEndpoints.employeeSection*`). One repository (`EmployeeDetailsRepository`) serves all of them.
  Quirks: the emergency contacts list by *employee* id but read / change / delete / history by *contact* id; the work schedule reads by
  employee id but updates / deletes / histories by *schedule* id; salary structure has no delete route; an optional record the employee
  lacks answers 400/404 "No … matches the given query", which `employeeRecordIsMissing` turns into "not on file" (not an error).
- **Exit date and last working day (2026-11-22).** For a Resigned / Terminated / Retired / Inactive employee the Employment card and the header
  card show the exit date and, under it, **Last Working Day** (= the day before; web `7dbe25f2a`). The Basic step of Edit Employee shows the
  same under the exit-date field. Only the exit date is stored — see *Exit dates* in [Employee Offboarding](#employee-offboarding-libscreensoffboarding).
- **History menu.** Every record's `EmployeeSectionHeading` carries `EmployeeHistoryMenu` in `trailing` (a history-icon `PopupMenuButton`):
  **History** (`{id}/history/`, `audit-view`, via `AuditHistoryByIdModal` and `provider.fetchSectionHistory`) and **Audit History**
  (`model-history/`, `audit-view-model`, via `AuditHistoryModal`). Each entry shows only if permitted; no entry, no button. Each
  emergency contact has its own menu (Edit / History / Remove). `showEmployeeRecordHistory` / `showEmployeeModelHistory` are the
  reusable entry points.
- **Action button** (`ExpandableFab`, a plain FAB when one action remains): Edit (`update`), Delete (`delete`, asks first, pops the page),
  Export Payroll (`export` / `excel_export`, `EmployeePayrollExportModal`: month, year, PDF/Excel → `export-payroll-doc/`), Attendance
  Reports (`view`; the web gates it on export, but the backend only needs `view` and the exports are gated inside the sheet).
- **Attendance reports are shared with Attendance Records.** The sheets in `attendance/modals/employee_report_modals.dart` now take an
  `EmployeeReportSubject` and an `EmployeeReportSource` (`providers/attendanceProviders/employee_report_source.dart`) instead of the
  attendance provider. `AttendanceRecordProvider` implements the source for Attendance Records; `EmployeeAttendanceReportController` implements
  it for the details page and the list card, through `EmployeeReportsRepository` (an `AttendanceRecordRepository` whose
  `employeeReportsBaseUrl` swaps `/attendance/…` for `/employee/employee/` — the employee router mounts the same
  `employee-daily|weekly|monthly-report/`, `…-pdf/`, `…-excel/` and `…-custom-range-…/` routes). `showEmployeeAttendanceReports` opens it;
  `allowDateChange: true` adds a date field to the first sheet, because the details page has no attendance day to start from.
- **Edit Employee** reuses the Add Employee form rather than adding a second one: `EditEmployeeProvider extends AddEmployeeProvider`
  (`isEditing`, `loadEmployee`), `AddEmployeeDraftEdit` (`employee_edit_models.dart`: `apply…` from a record, `editFields`, `editFiles`,
  `editSignature`) and the same step widgets, which adapt through `provider.isEditing` / the draft's `separateSchedulePeriod`,
  `validatesEmergencyContacts` and `existingDocuments`. Each step is saved on its own (`saveStep`: `PATCH` its record, or `POST` when the
  employee lacks it); a step whose fields are all emptied offers **removal** (`wantsRemoval` → confirm → `removeStep`) instead of saving
  blank; `isModified` compares the draft with the loaded baseline, and Discard / leaving with unsaved steps are confirmed.
  The step strip, chip and header are shared (`employee_step_widgets.dart`). A card's edit button, and "Add …" on a record the employee
  lacks, open the form on that step (`EmployeeEditArgs`).
- **Judgment calls:** the company and the employee ID are read-only when editing (the web lets the company change, but the generated ID
  would no longer match); emergency contacts are kept one by one on the details page, not in the stepper (the update serializer takes one
  contact per call); the salary structure has no remove (no route); files travel multipart only when one was picked, and a cleared value
  is `null` in JSON / `''` in multipart.
- **Tests:** `test/models/employee_details_models_test.dart`, `test/providers/employee_details_providers_test.dart` (details + edit
  providers), `test/widgets/employee_details_screen_test.dart`, `test/widgets/edit_employee_screen_test.dart`,
  `test/repositories/employee_reports_repository_test.dart`; `FakeEmployeeDetailsRepository` / `FakeEmployeeReportsRepository` in
  `test/helpers`. A scrollable `TabBar` under the wide test font puts later tabs off-screen — `ensureVisible` the tab before tapping; the
  report tiles (`ExportTypeButton`) are fixed-ratio cells that overflow at phone width in the test font, so that test widens the view.
- Not exercised against a live backend.

### Employee Hierarchy (`lib/screens/employees/`)

Feature key `employee-hierarchy` = `PermissionFeature.employeeHierarchy` (view / create / update / delete / `analysis` / audit-view /
audit-view-model); sidebar entry existed. Backend: `HRM-API/employee/` (`employee-hierarchy/` routes, `views/employee_hierarchy_viewset.py`,
`utils/utils_employee_hierarchy/`), web `(admin)/employees/employee-hierarchy` and the `[employeeId]` **ReportingTab**. Routes
`employeeHierarchy` (landing, in the sidebar), `employeeHierarchyOrgChart`, `employeeHierarchyLines`, `employeeHierarchyInsights`.

- **Not one tabbed page.** The web's three tabs would put the actions in a FAB / app bar that changes per tab, and Analytics & Integrity are
  several paginated tables that cannot be stacked. The landing (`EmployeeHierarchyScreen`) is three tiles; each opens an
  `AppShell` screen pushed with `pushNamed` (it pops normally; the reports catalogue's shape) with a back arrow and a provider of its own
  (`HierarchyLinesProvider`, `HierarchyOrgChartProvider`, `HierarchyInsightsProvider`; the landing's only checks permissions). The
  Analytics tile needs `analysis`.
- **Reporting Lines** is a plain paginated list (`HierarchyLineCard`): filter icon in the search bar, **Bulk Assign** and **Reassign
  Manager** in the app bar (`update`), FAB = Add + model history. A tap opens the employee on their Reporting tab
  (`EmployeeDetailsArgs(id, section: reporting)`); the card menu has View Chart (full-screen chart of that employee), Edit, Deactivate,
  Delete, History. `utils/` has **no per-list flag**: it answers locations, departments, designations and employees together, each
  searched by its own `<list>_search`, so one `fetchScopedUtils` call fills the drawer. A department's label carries its location.
- **Org Chart** does not scroll: `NestedScrollView` with a non-scrollable body, because an `InteractiveViewer` inside a scroll view loses
  the drag to the scroll. Filter icon in the app bar (location → department, the focused employee, direction / depth, people who have
  left); a focused chart ignores location and department (the managers above someone are not in their department). The canvas has Fit and
  **Full screen** (`OrgChartFullScreenPage`: zoom in / out, fit, orientation, expand all). The page, the Reporting tab and the full screen
  all draw from `HierarchyGraphMixin` (graph, focus, direction, depth, orientation, collapsed branches).
- **Analytics & Integrity**: the only thing either depends on is the company, so the app-bar filter is company only.
  `CupertinoSlidingSegmentedControl` in `appBarBottomWidget` (Analytics / Integrity); with Integrity a `TabBar` is added under it and the
  body is a `TabBarView` of one scrolling `PagedList` per problem (each tab its own `Scaffold` + `InfiniteScroll`) plus Loops. The
  endpoint answers **every** section in each response, each at its own `<key>_page` and all `issue_page_size` long, so reading on in one section
  re-asks with every section's current page, and a refresh puts all back on page 1.
- **The chart's layout** (`utils/org_chart_layout.dart`, pure Dart, no package): longest-path layering, dummy cards for lines that skip a
  row, barycentre ordering, least-squares placement with minimum gaps. The web's lines overlap because each is a "smooth step" whose
  horizontal run is half way between the rows, so lines of different managers lie on one another. Here the lines of one manager share a
  trunk (a *bus*; primary and secondary are separate buses, secondary dashed); every other pair of stretches in a gap gets its own lane
  (interval colouring, lanes ordered to cross least); a card with several managers gets one entry point per line; and a repair pass
  moves a stem aside when two lie within a stroke's width whatever the lane order. `test/utils/org_chart_layout_test.dart` checks 150
  random graphs in both orientations for: no line through a card, no two lines of different buses running along each other, every line
  from the manager's border to the report's. `OrgChartEdgePainter` draws one path per bus on a halo of the page colour (a gap where a
  line crosses an earlier one).
- **Reporting tab** (`EmployeeReportingTab`, `EmployeeReportingProvider` created by the tab, kept alive): chart + Reports To (nearest
  first, the order approvals run in) + Direct Reports. It is inside a `ListView`, so a finger on the chart reports `onTouchChanged` and the
  list stops scrolling meanwhile. `EmployeeDetailsProvider` also checks `employee-hierarchy|view`; the screen adds the tab only then
  (`_syncTabs` replaces the `TabController` while the page is still a skeleton) and opens on `initialSection`. Opening another employee
  from a card pushes a second details page that shares the app-wide `EmployeeDetailsProvider`, so the page beneath reloads on return.
- **Judgment calls:** the filter of Reporting Lines is in the search bar (the guide's top-level list shape), of the other two in the app
  bar (no search field). Cards are fixed-size and ignore the phone's text scale. A test that renders `AnalyticsKpiTile`s needs
  `devicePixelRatio` 2.875 and tolerates the overflow the test font causes.
- Not exercised against a live backend: shapes read from the viewset, serializers and web.

### Employee Salary Structures (`lib/screens/employees/`)

Feature key `employee-salary-structures` = `PermissionFeature.employeeSalaryStructures`, group `employees` (sidebar entry already
existed). Routes `/employees/employee-salary-structures` and `/employees/employee-salary-structures/details` (args class
`EmployeeSalaryStructureDetailsArgs(id, companyId, companyName)` — the details response has no company id and the edit form needs one).
List + details built from the web's `employees/employee-salary-structures/page.jsx`, `[id]/page.jsx` and modals.

**Which backend.** `HRM-API/employee/urls.py` registers `employee/salary-structure` (`EmployeeSalaryStructureViewSet_`): the *profile block*
keyed by employee id (utils, detail, create, update, history; no list, no delete) that Add/Edit Employee uses
(`ApiEndpoints.employeeSalaryStructureUtils`). The list/details/delete the web page calls are in **`service_payroll/urls.py`**
(`employee-salary-structures/`: `utils/`, `fetch-all/`, `{pk}/details/`, `create/`, `{pk}/update/` PATCH, `{pk}/delete/`, `{pk}/history/`,
`model-history/`) — endpoints are `ApiEndpoints.employeeSalaryStructureAssignment*`. The README in `_README_DOCS/service_payroll/…/
employee_salary_structure.md` is stale (old route names, deactivate, assignment-history); read `urls.py` and `utils_employee_salary_structure.py`.

**Files:** `models/employee/employee_salary_structure_models.dart`; `repositories/employeeRepositories/employee_salary_structure_repository.dart`
(extends `EmployeeRepositoryBase`); providers `EmployeeSalaryStructuresProvider` (list), `EmployeeSalaryStructureDetailsProvider` (app-wide),
`EmployeeSalaryStructureFormProvider` (owned by the sheet) — all built on the employee mixins (`EmployeePermissionsMixin` etc.); screens
`employee_salary_structures_screen.dart` (+ `EmployeeSalaryStructureListCard`), `employee_salary_structure_details_screen.dart`,
`modals/employee_salary_structure_form_modal.dart`, `utils/employee_salary_structure_utils.dart`. Tests: `test/helpers/employee_salary_structure_fixtures.dart`,
`test/models/…_models_test.dart`, `test/providers/…_providers_test.dart`, `test/widgets/…_screens_test.dart`.

- **Permissions are the feature's own key**, not `employee`: the mixin's `hasPermission` is overridden to read `employee-salary-structures`.
  List: view / create / audit-view / audit-view-model; details: view / update / delete / audit-view.
- **One assignment per employee** (backend refuses a second, and utils lists every active employee, so the picker can't hide those who
  have one — the refusal is toasted). Create sends `employee` (code), `salary_structure`, `effective_from/to`, `custom_base_salary`,
  `custom_hourly_rate`, `is_active`, `remarks` (no company key). Assign has a `CompanyFilterDropdown` that starts on the list's company;
  changing it drops the employee/structure picks and `EmployeeSalaryStructureFormProvider.selectCompany` reloads both lists (stale answers
  for the old company are discarded). Edit has no company field — the employee is fixed.
- **Pay is effective, not raw:** top-level `salary_type` / `base_salary` / `hourly_rate` already fold in the override (a custom base salary
  > 0 wins over a custom hourly rate > 0, either wins over the structure's own). A zero custom value is "no override". The backend refuses
  both customs set, so the form does too before the round trip.
- **Edit leaves an unchanged `salary_structure` out of the PATCH:** the serializer rejects an *inactive* structure whenever the key is
  sent, which would otherwise block editing dates or remarks of an assignment whose structure was since switched off. The structure
  picker still resolves the current structure when it isn't on the first utils page.
- **`InfoRow.valueWidget` goes straight into a `Row`** with no `Expanded`: a `Wrap` of chips there overflowed the card on a phone. Wrap it
  in `Expanded` + `Align(centerRight)` (the breakdown lines do).
- The details page shows the breakdown for today (`?date=` exists but neither the web UI nor the app exposes it); employee-specific lines
  are marked "Employee" / "Employee · Custom".
- Judgment calls: after create the list returns to page 1 rather than navigating to the new record (the web redirects); the card menu holds
  history only (edit/delete live on the details page, as the web's table).
- Not exercised against a live backend: shapes are read from the serializers and the web pages.

### Employee Working Location Transfer Management & My Working Location Transfer Requests (`lib/screens/employees/`)

HR moving **other employees'** working location (`employee/employee-working-location-transfer-management/`, permission feature
`employee-working-location-transfer-management` = `PermissionFeature.employeeWorkingLocationTransferManagement`) and the employee's own request
(`employee/employee-working-location-transfer-requests/` — note the plural — feature `employee-working-location-transfer-request` =
`PermissionFeature.myWorkingLocationTransferRequests`). Both sit in the sidebar's `employees` group (priorities 6 and 7, already in
`featurePriorities`); the routes are in the `employee` app (`HRM-API/employee/urls.py`, `DefaultRouter`), not `service_payroll`. The same
Investment/Resignation-style pair: same rows, details and form, so everything below the permission key is shared. Built from the two viewsets,
`utils_employee_working_location_transfer/`, the serializers and the web's `employee-working-location-transfer-management/` and
`working-location-transfer-requests/` pages.

**Files:** `models/employee/working_location_transfer_models.dart`; `repositories/employeeRepositories/working_location_transfer_repository.dart`
(`WorkingLocationTransferRepositoryBase` + `WorkingLocationTransferEndpoints.self` / `.management`, `MyWorkingLocationTransferRepository`,
`EmployeeWorkingLocationTransferRepository`, and the two narrow `…LocationSource` / `…EmployeeSource` interfaces a form takes); providers
(`providers/employeeProviders/`) `working_location_transfers_provider_base.dart` → `MyWorkingLocationTransfersProvider` /
`EmployeeWorkingLocationTransfersProvider` (lists), `working_location_transfer_details_providers.dart` (base + `My…DetailsProvider` /
`Employee…DetailsProvider`), `working_location_transfer_form_provider.dart` (owned by the form); screens `working_location_transfers_list_screen.dart`
and `working_location_transfer_details_screen.dart` (shared) with four thin hosts, `modals/working_location_transfer_form_modal.dart`,
`utils/working_location_transfer_widgets.dart`. They build on the employees domain's own `EmployeeRepositoryBase`, `EmployeePermissionsMixin`
(grants are `feature|action` pairs — read them with `isGranted(feature, action)`), `EmployeePaginationMixin` and `EmployeeHistoryMixin`, not
the offboarding ones. Tests: `test/helpers/working_location_transfer_fixtures.dart` (a `FakeTransferApi` mixin behind both fake repositories, a
`TransferPermissions` that denies by `feature|action`), `test/models/…_models_test.dart`, `test/providers/…_providers_test.dart`,
`test/widgets/working_location_transfer_screens_test.dart`.

- **Statuses are capitalised** (`Draft`, `Pending`, `Approved`, `Rejected`, `Cancelled`), unlike the offboarding requests' lowercase keys — so
  the `status` filter value, the colours (`transferStatusColor`) and the comparisons are all capitalised; the offboarding status helpers
  cannot be reused.
- **A create only produces a Draft** and opens its details page; update, submit and cancel live there, each gated on its permission *and* the
  response's `can_edit` / `can_submit` / `can_cancel` (`can_cancel` is Draft *or* Pending for HR, Draft only for the employee). Every mutation
  re-reads the record quietly afterwards, refusal included. A past Draft the employee made stays private to them: the HR list never shows it.
- **There is no delete.** The web's API wrapper calls `{id}/delete/` (with a fallback), but neither viewset has the route and the list's
  `can_delete` is only a flag — so neither feature offers delete.
- **Only HR has audit routes** (`{pk}/history/`, `model-history/`); the self-service router has none. Model history is a FAB action (so HR's
  create sits behind an `ExpandableFab` when `audit-view-model` is granted — widget tests must expand it); per-record history is the card menu
  and a details FAB action.
- **The company travels in the route arguments** (`WorkingLocationTransferDetailsArgs(transferId, companyId)`) for HR: no details response
  carries one and the edit form needs it to list locations. The employee's route takes the bare id; the details page falls back to the first
  company of `utils/?static=true` (`loadFallbackCompanyId`, fetched once) when their list was never loaded. The self-service form has no
  company field (the web shows one only for several companies; a transfer must stay in the employee's own company anyway).
- **Locations come from `utils/?company_id=…&location=true`** (`locations_page`, search `location_search`) for both. The self-service one
  excludes the employee's current location and is not narrowed to their location access; HR's `add_location` is narrowed to HR's own
  locations, so a destination outside them is not offered. HR's employee lookup (`employee=true`, `employee_search`) lists active employees
  only. `company_id` is required on every HR utils / list call, so the HR list auto-selects the first company and a company switch drops the
  employee and both location picks.
- **Validation mirrors the serializer:** a destination is required, must not be the employee's current location (an edit checks the record's
  `current_location`; a create leaves it to the server, since HR's picker doesn't know the employee's location), the reason is required and
  ≤ 2000 characters, and the employee's date can't be in the past **unless an edit leaves the saved date untouched** (HR's can: the
  backend passes `allow_previous_dates`). One open (Draft/Pending) transfer per employee — the refusal arrives as a toast.
- **Filters:** HR — Company → Employee, Current Location, Transferred Location (each paged and server-searched, one controller each) and
  Status in the drawer, search in the field (`search` matches name or code); self — Status only, so the filter icon is in the app bar. The
  backend's `transfer_applied` filter is not in the web UI and not offered.
- **Details are one page, no tabs:** the transfer (status, applied, effective date, both locations, initiated by, requested / updated), the
  employee (HR only) and the reason. Signatories open from an app-bar icon as an HRM modal — `SignatoryDetailsSection.hrm` for HR,
  `.viewOnly` on the employee's page; decisions refetch the details **silently** and then the list.
- **Test traps met here:** HR create is behind the FAB (expand it first); a toast raised by a client-side check can't be asserted after
  `pumpAndSettle` (pump 6×100ms); pumping a second app into the same test reuses the first one's widget state (use one test per permission set).
- Not exercised against a live backend: shapes are read from the serializers, `employee/urls.py` and the web pages. Not checked visually.

### Employee Benefits & Employee Deductions (`lib/screens/employees/`)

The allowances and deductions each employee carries. Feature keys `employee-allowances` (the web's page and the app's route are
`employee-benefits`; `PermissionFeature.employeeAllowances`) and `employee-deductions` (`PermissionFeature.employeeDeductions`), both in the
`employees` sidebar group (priorities 9 and 10, already in `featurePriorities`; `resolveRoute` got explicit cases because the fallback would compose
`/employees/employee-allowances`). Routes `/employees/employee-benefits[/details]` and `/employees/employee-deductions[/details]` (args class
`EmployeePayItemDetailsArgs(id, companyId)`). Built from `service_payroll/urls.py` (`employee-allowances/`, `employee-deductions/`),
`views/employee_related/employee_{allowance,deduction}.py`, `utils/utils_employee_benefits_and_deductions/`, the serializers in `serializers.py`,
`bulk_upload/specs/employee_{allowance,deduction}.py` and the web's `employees/employee-{benefits,deductions}/` pages.

**Files.** The two features are the same record under two names, so — the [Salary Appraisal](#employee-salary-appraisal-management--automated-salary-appraisals-libscreenssalaryappraisal)
shape — everything is shared and the thin per-feature files only name the provider, repository, words and routes:
`models/employee/employee_pay_item_models.dart` (`EmployeePayItemKind.benefit|deduction` holds the JSON keys that differ — `allowance_type` /
`deduction_type`, `…_name`, `…_code`, `…_type_details`, the bulk list key; list row, detail, type info, utils response);
`repositories/employeeRepositories/employee_pay_item_repository.dart` (`EmployeePayItemEndpoints` built from two base URLs in `ApiEndpoints`,
`EmployeePayItemRepository`, and the one-line `EmployeeBenefitRepository` / `EmployeeDeductionRepository`);
providers `employee_pay_items_provider.dart` (list; `EmployeeBenefitsProvider` / `EmployeeDeductionsProvider`), `employee_pay_item_details_provider.dart`
(app-wide, `…DetailsProvider`s) and `employee_pay_item_form_provider.dart` (owned by the two sheets); screens `employee_pay_items_screen.dart`
(`EmployeePayItemsScreen<P>` + `EmployeePayItemListCard`), `employee_pay_item_details_screen.dart` (`<P, L>`: details provider, list provider),
`modals/employee_pay_item_form_modal.dart` (create + edit), `modals/employee_pay_item_bulk_assign_modal.dart`, `utils/employee_pay_item_utils.dart`
(`EmployeePayItemConfig` — words, icons, routes, feature key — plus formatting and the details args); hosts `employee_benefits_screen.dart` and
`employee_deductions_screen.dart` own the two `const` configs. A modal takes the repository as a parameter (one widget, two repositories). Tests:
`test/helpers/employee_pay_item_fixtures.dart` (a `FakePayItemApi` mixin behind both fakes), `test/models/employee_pay_item_models_test.dart`,
`test/providers/employee_pay_item_providers_test.dart`, `test/widgets/employee_pay_item_screens_test.dart` (every group runs for both features).

- **App bar: Bulk Assign + Bulk.** `Bulk Assign` is its own icon button (`create`, needs a company); `Bulk` is the `layers_outlined` `PopupMenuButton`
  (Bulk Upload, Upload History) shown when the user holds *any* bulk permission, as in [Employee List](#employee-list-add-employee-details--edit-libscreensemployees).
  The FAB keeps model history and Create; the card menu holds the record's history; edit and delete live on the details page.
- **Bulk upload is the employee one, generalised.** `bulk_upload_modals.dart` / `bulk_upload_providers.dart` / `BulkUploadRepository` take what
  differs as parameters instead of being copied: `BulkUploadEndpoints` (the `…/bulk/` route set, `employees` / `benefits` / `deductions`), an
  `BulkUploadFormat` (`xlsx` / `csv` / `json`: route segment, picker extensions, template extension, permission action), and on the sheets `repository`,
  `formats`, `title`, `intro`, `rowNoun`. `BulkUploadModal(repository:)` re-provides the repository to its subtree, so the rows list needs no change.
  Employees pass nothing and behave as before (Excel only). The benefit / deduction repositories are `EmployeeBenefitBulkRepository` /
  `EmployeeDeductionBulkRepository` (subclasses, so both register next to the employee one); Mess Fooding collections add
  `MessFoodingCollectionBulkRepository` and the sheets' `params` (a feature scoped to a parent record: query params on the template download, a JSON
  `params` field on the upload). **Formats come from permissions, not from the server:** this
  backend's `options/` has no per-format `allowed` list; the umbrella `bulk_upload` grants all three, otherwise `bulk-upload-excel|csv|json` each grant
  their own, and the sheet shows a chooser only when more than one is held. The CSV template is a **zip** (a file per sheet; a lone `.csv` also uploads);
  the error report is always asked for as `?format=xlsx` so its name is true.
- **Bulk Assign has two modes, as on the web:** *Batch* (one type, date and amount for every employee ticked in a `MultiSelectSearchableDropdown`) and
  *Line items* (a card per row, each with its own employee, type, date, amount; a new row starts from the previous one's). One all-or-nothing
  `bulk-create/` call (`{allowances|deductions: […]}`): a refusal names the row (`details: [{index, errors}]`) and nothing is created. A half-filled row is
  named instead of being skipped silently (the web drops it). Each row's employee dropdown searches on its own (`_RowEmployeePicker` keeps its results in
  its own `PagedOptionList`), because the sheet's employee list is shared. The summary banner and the button count only complete rows.
- **Edit fixes the employee and the type.** The web's edit form lets the type be picked, but both update serializers make `employee` and the type
  read-only (a different one is a new record), so the app shows them as a read-only card and sends only `amount`, `effective_from`, `effective_to`,
  `is_active`, `remarks`. Create sends `employee` (code), the type id, `amount`, the dates, `is_active`, `remarks`; the company is the list's, shown
  disabled (`CompanyFilterDropdown(enabled: false)`), like the web's.
- **Amount.** The model allows it blank (the type's default is used) but the web requires it, so the form requires an amount above zero. The detail
  carries both the effective `amount` and the stored `override_amount` (zero / null = none): the page shows both, and a percentage type with no override
  shows its default as a rate. The list card shows the effective figure as money, as the web's table does.
- **Deductions only:** a category chip (`deduction_category`), the effective cap (`max_deduction_amount`) and on the details page the override cap. The
  serializer refuses `amount > effective cap`; edit checks it before the round trip (the details response has the cap), create leaves it to the backend
  (the type picker does not know the cap). The web never sends `max_deduction_amount`, so the form has no field for it. **Benefits only:** the
  taxable chip and the type's `is_taxable` / `is_mandatory` on the details page.
- **Filters:** Company → Type (paged, server-searched, one controller) and Status in the drawer; search in the field (matches the employee's name and
  code and the type's name and code). The web has no employee filter, so the app has none. The type list is fetched with the company (`?company_id=…&<kind>_type=true`;
  the utils flag and the list key are both `allowance_type` / `deduction_type`, its search `allowance_type_search`, its page `allowance_type_page`).
  The form and the Bulk Assign sheet load employees and types in **one** utils call (`employee=true&<kind>_type=true`; `employees`, search `employee_search`,
  page `employees_page`).
- **Web / backend notes:** the backend's `fetch-all/` path is what `urls.py` maps (the viewset's own `url_path="fetch"` is not used); the web's
  `getUtils` accepts `employeeId` / `allowanceTypeId` aliases the app has no use for; a deleted record answers `{success: …}`; the unique-together rule
  does not exist for these models (an employee can hold the same type twice; only the bulk *upload* spec refuses a repeat of the same type and
  start date).
- **After create the list returns to page 1** instead of opening the new record (the web redirects), as in the other list + details features.
- **Test traps met here:** `MultiSelectSearchableDropdown`'s label is rich text (find it with `findRichText: true`); `tester.widget<IconButton>` on a
  tooltip finder fails (a `RawTooltip`) — use `find.widgetWithIcon`; a modal's `ChoiceChip` with an `avatar` draws its checkmark over it, so pass
  `showCheckmark: false`; a fake that `implements` a feature repository needs a mixin on `Fake` *without* `@override` on its members (the lint
  rejects it), and the benefit / deduction fakes are separate classes because the providers are typed on the subclasses.
- Not exercised against a live backend: shapes are read from the serializers, `urls.py`, the bulk spec and the web pages. The upload formats other than
  Excel have only been checked against the framework's `FORMAT_EXTENSIONS`. Looked at as rendered images (list, Bulk Assign, upload sheet, details).

### Industry (`lib/screens/businessAndCompany/`)

Feature key `industry` = `PermissionFeature.industry`, group `business-company` (the sidebar entry and permission
constant already existed). The smallest list shape: search, one filter (industry type), pagination, create, and
per-card edit / delete / history. **No company scope and no details page** — a row is `id`, `name`, `industry_type`,
`description`. Like [Salary Grades](#salary-grades-libscreenssalary), tapping a card opens a read-only sheet
(`IndustryDetailsModal`) because the description can be long: the card clips it to 3 lines (`maxLines: 3`, ellipsis) and
the sheet shows it in full ("No description provided." when empty). Built from `business_company/views/industry_viewset.py` and
`utils/utils_industry.py`.

**Files:** `models/businessCompany/industry_models.dart`, `repositories/businessCompanyRepositories/industry_repository.dart`
(a new repository — the existing `BusinessCompanyRepository` is a read-only "fetch all companies/locations/…" client for
other screens' pickers), `providers/businessCompanyProviders/industry_provider.dart`,
`screens/businessAndCompany/industry_screen.dart` (screen + `IndustryListCard`), `modals/industry_modals.dart`
(`IndustryFormModal`). Tests: `test/helpers/industry_fixtures.dart`, `test/models/industry_models_test.dart`,
`test/providers/industry_provider_test.dart`, `test/widgets/industry_screen_test.dart`.

- **The API doc had its two history entries swapped.** It labels `{id}/history/` "model history" and `model-history/`
  "history by id"; the viewset (and the app-wide convention) is the reverse — `{pk}/history/` is one record's trail
  (`get_instance_history`, `audit-view`), `model-history/` the whole model's (`audit-view-model`).
- **Utils is `?static=true` → `{"industry_type": {VALUE: "Label"}}`** (a choices map, not a list), parsed into
  `IndustryTypeOption`. The stored value ("IT") is what the filter and the form send; the label ("Information
  Technology") is what the card chip, the filter and the form show — `IndustryProvider.industryTypeLabel` falls back to
  the raw value when utils hasn't answered.
- **The list does not wait for utils.** Nothing in the list is scoped by a utils value (no company step), so the screen
  loads utils and the first page together (`Future.wait`). A failed utils call costs the filter and the form's type
  picker (Create is hidden until types exist), not the list.
- **`search` matches the name *or* the type** (`name__icontains` / `industry_type__icontains`), which the search hint says.
- **Name is unique and at most 100 characters** (the form caps it; a duplicate comes back as a 400 whose message is toasted).
  `industry_type` is required in the form even though the model defaults to `Other`; the description is optional.
- **Delete is refused (400, `error` text) while companies use the industry**; the provider toasts the backend's message and
  keeps the row. A successful delete answers an empty body, so the success toast is a fixed string.

### Company Group (`lib/screens/businessAndCompany/`)

Feature key `company-group` = `PermissionFeature.companyGroup`, group `business-company` (permission constant and sidebar
entry already existed). A list + details pair like [Salary Allowance Types](#salary-allowance-types--salary-deduction-types-libscreenssalary),
but with **no filters and no utils endpoint** (the viewset has none; the web's `getUtils` swallows its own 404), a
**multipart** create / update (four optional images) and **offline country / city pickers**. Built from
`business_company/views/company_group_viewset.py`, `utils/utils_company_group.py` and `serializer/company_group_serializer.py`.

**Files:** `models/businessCompany/company_group_models.dart` (list row, a richer detail model, `CompanyGroupAsset` enum,
`CompanyGroupFormData`), `repositories/businessCompanyRepositories/company_group_repository.dart`, two providers
(`CompanyGroupProvider` list / create / delete / history; `CompanyGroupDetailsProvider` record / update / delete / history),
`screens/businessAndCompany/company_group_screen.dart` (+ `CompanyGroupListCard`), `company_group_details_screen.dart`,
`modals/company_group_modals.dart` (`CompanyGroupFormModal`), `utils/company_group_utils.dart` (website helpers,
`CompanyGroupLogo`), and the reusable **`lib/utils/geo_data.dart`**. Tests: `test/helpers/company_group_fixtures.dart`,
`test/utils/geo_data_test.dart`, `test/models/company_group_models_test.dart`,
`test/providers/company_group_provider_test.dart`, `test/widgets/company_group_screens_test.dart`.

- **Country / state / city: `GeoData` (`lib/utils/geo_data.dart`), use it for any future selector.** The backend has no lists
  for these: `headquarters_country` is an ISO-2 code (django-countries), `headquarters_city` free text. The web ships the
  `country-state-city` npm package (built from the Countries States Cities Database); the app ships that database as assets, so
  the ISO-2 codes match what the web stores (city lists are a newer snapshot than the web's, which is harmless: the city is
  free text, and a stored city the list lacks is kept).
  `GeoData.instance.countries()`, `.statesOf(iso)`, `.citiesOf(iso, stateCode:)` / `.cityNamesOf(...)`, and the synchronous
  `.countryName(code)` for cards (the code itself until `countries()` has loaded, so a stored value is never hidden). Countries
  load once; states + cities load **per country** from `assets/geo/regions/<ISO>.json` on first use and are cached; a failed
  load is not cached; a cached answer comes back as a `SynchronousFuture` (no loading flash on a second open, and it keeps
  widget tests off the fake clock). Country-wide city lists are de-duplicated by name (the same name exists in several
  states); with a `stateCode` they are that state's. Inject a `GeoData(bundle: …)` in tests, and hand the **provider's**
  instance to the form (`provider.geo`) rather than letting the form reach for the singleton.
- **Regenerating the data:** `node tool/generate_geo_data.mjs [commit-sha]` fetches the pinned commit of
  `dr5hn/countries-states-cities-database` (the data is **ODbL 1.0**; the generator does not use the GPL-3.0 npm package) and
  rewrites `assets/geo/` (declared in `pubspec.yaml`, three folders). ~3.7 MB, one file per country (empty ones included, so a
  missing file is a real failure, never "no cities"). Bump `PINNED_COMMIT` deliberately and re-run `test/utils/`.
- **Licence obligations (ODbL), and where each is met:** *attribution + licence text + third-party credits* — written by the
  generator to `assets/geo/licenses/` and registered with Flutter's `LicenseRegistry` by `registerGeoDataLicenses()`
  (`lib/utils/geo_data_licenses.dart`, called in `main()`), so they show on the standard licence page, opened by the **Licences**
  button in the About dialog (`app_shell.dart`). *Offer the alterations* (ODbL 4.6, because the assets are an adapted database) —
  the generator copies itself into `assets/geo/licenses/`, so the script that makes the alterations ships inside the app.
  `test/utils/geo_data_licenses_test.dart` fails if a notice goes missing, the bundled script drifts from `tool/`, or the notice
  names a different commit. **If you change what the generator keeps or drops, update its NOTICE text (CHANGES).** Not legal advice.
- **Flag emoji are not shown** (Windows renders them as two letters); `GeoCountry.flag` is there if a platform check is added.
- **The form's city field mirrors the web:** a searchable picker over the chosen country's cities, with "Type manually" /
  "Select from list" to switch; a country with no cities (Antarctica) or a failed load falls back to typing. Changing the
  country clears the city. A stored city the list lacks, and a stored country the dataset lacks, are inserted into the picker
  instead of being dropped. Country codes are normalised to upper case.
- **Search matches name or website only** (`name__icontains` / `website__icontains`) — the web's placeholder also says "city",
  which is wrong; the app's hint does not.
- **`website` is a Django `URLField`**, which refuses an address without a scheme, while the web form accepts `example.com` and
  sends it as typed (a 400). The app validates (`isValidWebsite`) and prefixes `https://` (`normalizeWebsite`).
- **Images:** `ImageField` is read by Pillow, which cannot decode SVG, so the picker offers png / jpg / jpeg / webp (+ ico for the
  favicon) although the web lists `image/svg+xml`. **The API can replace but not remove a stored image**, so edit sends an image
  only when a new one was picked, and the tile's close button only drops a *new* pick. No size limit exists server-side, so none
  is enforced.
- **Create sends only non-empty fields; update sends every text field** (an empty `''` clears it — `founded_date` and
  `headquarters_country` come back as `null`). `CompanyGroupFormData.toFields(forUpdate:)`. `ApiService` has no multipart helper, so
  the repository builds `FormData` itself and reuses `toMultipartFile` from `leave_multipart_request.dart`.
- **Delete is refused (400) while the group has companies**; the provider toasts the backend's message and keeps the row.
- **The new record is not opened after create** (the web does): app convention — toast, list back to page 1. Details has two route
  constants: `/business-company/company-group` and `…/details` (bare `int` argument). `refreshList(afterDelete:)` steps back a
  page when the deleted row was alone on it.
- **Affiliated companies** each open that company's page (`AppRoutes.companyDetails`, bare company id; the Company page
  checks its own permission).
- Not exercised against a live backend: shapes come from the serializers and the web pages (checkout verified identical to
  `origin/production` for these files).

### Company (`lib/screens/businessAndCompany/`)

Feature key `company` = `PermissionFeature.company`, group `business-company` (permission constant and `featurePriorities`
entry already existed; the route did not). A list + details pair like Company Group, with Industry's two filters and utils
(`company_type`, `status`), and **no delete** (the viewset's route is commented out; the web passes `canDelete={false}`).
Built from `business_company/views/company_viewset.py`, `utils/utils_company.py` and `serializer/company_serializer.py`, and the
web's `business-company/company/` pages (`origin/production` verified identical for the backend files).

**Files:** `models/businessCompany/company_models.dart` (list row, detail model, `CompanyAsset` enum of five images,
`CompanyFormData`, utils types), `repositories/businessCompanyRepositories/company_repository.dart` (`CompanyRepository`; the
older `BusinessCompanyRepository` is a different, read-only picker client), three providers (`CompanyProvider` list / filters /
create / history, `CompanyDetailsProvider`, `CompanyFormProvider`), `screens/businessAndCompany/company_screen.dart`
(+ `CompanyListCard`), `company_details_screen.dart`, `modals/company_modals.dart` (`CompanyFormModal`),
`utils/company_utils.dart`, and the shared **`lib/widgets/forms/country_city_fields.dart`**. Tests:
`test/helpers/company_fixtures.dart`, `test/models/company_models_test.dart`, `test/providers/company_provider_test.dart`,
`test/widgets/company_screens_test.dart`.

- **`CountryCityFields` is the one country + city picker (use it for any new form).** It was extracted from the Company Group
  form (which now uses it too, labels passed in: "Headquarters Country / City" vs "Country / City"); the Company Group widget
  tests prove the behaviour is unchanged. The widget owns the pickers' state (offline `GeoData`, "Type manually" / "Select from
  list", city cleared on a country change, stored values the lists lack are kept); the host owns the value through
  `onChanged(countryCode, city)` and seeds it through `initialCountry` / `initialCity` (read once). State/province stays a plain
  text field, as on the web.
- **The details provider is route-scoped, not in `main.dart`.** A company's sister companies open as further details pages, so
  `CompanyDetailsScreen` is a thin shell creating its own `CompanyDetailsProvider` (reference: `SalaryAdvanceDetailsScreen`);
  back restores the previous company with no refetch (tested). Consequence: the history sheet is built above the page, so it
  gets the provider passed in (`ListenableBuilder`), not `Consumer`. The list provider *is* app-wide, and the page refreshes it
  after an edit only if the list was ever opened.
- **The form owns its option lists** (`CompanyFormProvider`, created by the sheet from the app-wide `CompanyRepository`, so it
  opens from the list *and* from the details page). One utils call loads `static` + `company_group` + `industry`
  (`?static=true&company_group=true&industry=true`). The group and industry lists are **paged and server-searched**
  (`{count,next,results}`, 20 a page; `company_group_search` / `industry_search`) — the web only ever shows the first 20 with
  no search, the app pages (`PagedOptionList`). `CompanyRepository.fetchUtils` forwards only the `company_group*` /
  `industry*` keys of `nextPageQueryParams`, so "Load More" on one list never re-requests the other or the static data.
  Group = `EntityFilterDropdown` with a debounced listener on its own search controller; industries =
  `MultiSelectSearchableDropdown`. The edited company's own group is inserted into the picker's items (it may not be on page
  one), and its industries are seeded as full objects.
- **Industries cannot be emptied by an update — verified in DRF's source.** A multipart PATCH without an `industries` key means
  "unchanged" (`ManyRelatedField.get_value` returns `empty` when partial), and an empty value is a 400 (the child field
  rejects `''`). So the web can never remove the last industry either. The form refuses that case with a message instead of
  sending a request that silently does nothing. (JSON would allow `[]`, but images force multipart; not tried.)
- **`industries` and `industries_names` are two reads of one relation** with no ordering, so the app pairs them by index only
  when the lengths match (`details/` prefetches once) and otherwise names the ids "Industry #n" rather than guessing.
- **Create sends only non-empty text fields; update sends all of them** (`CompanyFormData.toFields`, a list of entries because
  each industry is its own `industries` part). `is_parent_company` is always sent. An empty `company_group` / `founded_date` /
  `country` clears to `null`. Images: replace-only, as on Company Group.
- **Validation mirrors the serializer:** name + type required; a parent company needs a group (the backend's own rule, so the
  user hears it in the form, not as a 400); `website` normalised to `https://` and capped at 200 (`URLField`), email at 254;
  per-field `maxLength`s are the model's.
- **The form is four tabs** (General, Contact, Statements, Brand Assets), as the web's: `ModalHeaderSliverAppBar` (a sliver) in a
  one-toolbar-high `CustomScrollView`, a scrollable `TabBar` of `TabHeader`s, a `TabBarView` whose pages are each a scrolling
  `ListView` wrapped in `AutomaticKeepAliveClientMixin` (`_TabPage`), and the submit button **below** the tabs so every tab has
  it. Keep-alive is what lets a tab keep its state (the country/city pickers, typed searches) when another tab is in front —
  without it leaving Contact disposes `CountryCityFields` (the test `what a tab holds survives leaving it` fails). A failed
  validation calls `_warn(message, tab:)`, which animates to the tab holding the problem. Tests: a tab's page is built only
  when first shown, so a field on another tab needs `_goToTab` (tap the title inside the `TabBar`, after `ensureVisible`)
  first; the tall test view is no longer needed for the form.
- **List card** (`CompanyListCard`, same shape as the Employee Benefits / Deductions card): a header row of the logo, then
  name + a `SolidColorChip` status at the top right (name `bodySmall` in `bodyMedium`'s colour, bold), a `Wrap` of short name +
  company type under it, and the history menu; the rest (group, location, role "Parent company", created) sits in a
  translucent `blueGrey` panel of `TitleValueText` pairs, everything `labelLarge`. The panel's right margin is the menu's
  width only when there is a menu, so it lines up with the chip without one. (The details page keeps `CompanyStatusChip`.)
- **Search matches** `name`, `short_name`, `city`, and the *stored codes* for type / country / status
  (`company_type__icontains`, `country__icontains`, `status__icontains`) — so "Bangladesh" finds nothing but "BD" does; the hint
  says "name, short name, city, type or status".
- **`InfoRow.valueWidget` goes straight into a `Row` with no `Expanded`**: a wide chip or link squeezes the label to nothing
  (and overflows under the test font). Give it a flexible slot (`_valueSlot` in `company_details_screen.dart`). The Company
  Group website link is not wrapped and could overflow with a long address.
- **Test notes:** the 21-character label "Associated Industries" next to the multi-select's "Selected: N" badge overflowed in the
  test font, so the form's label is "Industries" (the details card keeps the long one). With part of the options selected the
  multi-select panel shows "SELECT ALL" and "DESELECT ALL", which overflow 0.3px in the test font: that test ignores
  `overflowed` errors only. A validation toast cannot be asserted after `pumpAndSettle` (it waits the toast out), so
  `_expectWarning` taps submit and steps frames by hand.
- Not exercised against a live backend (shapes from serializers and the web).

### Company Location (`lib/screens/businessAndCompany/`)

Feature key `company-location` = `PermissionFeature.companyLocation`, group `business-company` (permission constant and
`featurePriorities` entry already existed; the route did not). A list + details pair like Company, but **scoped to one
company** (the list needs a `company_id`) and **with delete** (the viewset has it; the web shows it on the details page).
Built from `business_company/views/company_location_viewset.py`, `utils/utils_company_location.py`,
`serializer/company_location_serializer.py` and the web's `business-company/company-location/` pages.

**Files:** `models/businessCompany/company_location_models.dart` (list row `CompanyLocationListItem`, detail model,
`CompanyLocationFormData`, utils types), `repositories/businessCompanyRepositories/company_location_repository.dart`
(`CompanyLocationRepository`; the older `BusinessCompanyRepository` is a different, read-only picker client), two providers
(`CompanyLocationProvider` list / company / filter / create / history, `CompanyLocationDetailsProvider` record / update /
delete / history / form options), `screens/businessAndCompany/company_location_screen.dart` (+ `CompanyLocationListCard`),
`company_location_details_screen.dart`, `modals/company_location_modals.dart` (`CompanyLocationFormModal`),
`utils/company_location_utils.dart`. Tests: `test/helpers/company_location_fixtures.dart`,
`test/models/company_location_models_test.dart`, `test/providers/company_location_provider_test.dart`,
`test/widgets/company_location_screens_test.dart`.

- **Name clash:** `lib/models/company_location_model.dart` already holds a `CompanyLocationModel` (a different shape, for other
  screens' pickers), so the list row here is `CompanyLocationListItem`.
- **The company is the scope, not a filter.** Utils is `?static=true` → `companies` (a plain list of `{id, name, short_name}`)
  + `location_type` (a choices map). The provider selects the first company after utils, the screen then fetches the list
  (`fetchUtils` → `fetchLocations`; the list needs the company, so utils cannot run beside it). With no company the screen says
  so and asks for nothing. The drawer has `CompanyFilterDropdown` (no "all") + a type filter; **Reset clears the type and the
  search but keeps the company** (the web's Reset does the same). Changing the company starts at page 1; a `_listToken` drops
  a slow answer for the company the user has left (tested). The API also takes several companies at once
  (`company_id=1,2`); the app lists one, as the web does.
- **Create / edit send JSON, every field** (`CompanyLocationFormData.toJson`), as the web does: no multipart, no images. An
  emptied optional field is sent `''` and clears (`opening_date` → `null`). Create goes back to page 1 of the list's company
  and does not open the new record (app convention; the web does).
- **The form takes its option lists from its host** (`companies`, `locationTypes`, `preselectedCompanyId`) rather than owning a
  provider: the list passes what it loaded, the details provider loads them with `fetchOptions()` — **only when the user may
  update**. A failed options call costs nothing: the edit form inserts the record's own company and type, so it still opens
  and saves. The type starts as `HQ` (the model's default) — the web starts on the first choice (`SITE`).
- **Two tabs, as the web's** (General, Address & Contact), built like the Company form (keep-alive tab pages, submit below the
  tabs, `_warn(message, tab:)` jumps to the tab holding the problem, `CountryCityFields` for country + city). The `TabBar` is
  `isScrollable`: two fixed halves overflowed by 66px in the test font ("Address & Contact" + an icon).
- **Validation mirrors the backend, not just the web.** Name 2–255, short name ≤ 10, **ID prefix a positive whole number**
  (the API stores it as text, digits only; the web also refuses 0), country / city / address line 1 required, email shape.
  **Phone needs its country code** (`+880 1700-000000`): `phone` is a `PhoneNumberField` and no `PHONENUMBER_DEFAULT_REGION`
  is set in the backend, so a national number is a 400. The web's looser pattern lets one through to that 400; the app says it
  in the form (`isValidLocationPhone`). Not exercised against a live backend — if a default region is ever configured,
  relax that check.
- **Search matches** name, location code, short name, city and the *stored codes* for type / country (so "Bangladesh" finds
  nothing but "BD" does); the hint says "name, code, short name, city".
- **Delete is on the details page only** (FAB: history, edit, delete), like Company Group; the list card's menu is history
  only. The confirmation warns that dependent records may go with it: the model is a `CASCADE` target for some tables (holidays,
  leave signatory layers), `PROTECT` for mess fooding and `DO_NOTHING` for others (employee transfers, salary appraisals), so
  a refused delete comes back as a 400 whose message is toasted and the page stays. After a delete the list steps back a page when the row was alone on it
  (`refreshList(afterDelete: true)`).
- **Both providers are app-wide** (a location links to no other location, so no route-scoped provider is needed); the details
  screen calls `resetState()` on open and refreshes the list after a change only if the list was ever opened (without a company
  it has nothing to ask for).
- **Country in `full_address` is the English name** from the server; the page prefers it and falls back to building the line
  from the parts with the offline country name.
- Not exercised against a live backend (shapes from the serializers and the web).

### Company Department Type (`lib/screens/businessAndCompany/`)

Feature key `company-department-type` = `PermissionFeature.companyDepartmentType`, group `business-company` (permission constant and
`featurePriorities` entry already existed; the route did not). The simplest company-scoped shape: **one list page, no details page**
(the API has no details endpoint), with edit / delete / history in the card's own menu — [Industry](#industry-libscreensbusinessandcompany)
plus the company scope of [Company Location](#company-location-libscreensbusinessandcompany). Built from
`business_company/views/department_type_viewset.py`, `utils/utils_department_type.py` and the web's `company-department-type/page.jsx`
(backend verified identical to `origin/production`).

**Files:** `models/businessCompany/company_department_type_models.dart` (`DepartmentTypeModel`, `DepartmentTypeFormData`, utils),
`repositories/businessCompanyRepositories/company_department_type_repository.dart`, `providers/businessCompanyProviders/company_department_type_provider.dart`
(one provider), `screens/businessAndCompany/company_department_type_screen.dart` (+ `DepartmentTypeListCard`),
`modals/company_department_type_modals.dart` (`DepartmentTypeFormModal`, `DepartmentTypeDetailsModal`). Tests:
`test/helpers/company_department_type_fixtures.dart`, `test/models/company_department_type_models_test.dart`,
`test/providers/company_department_type_provider_test.dart`, `test/widgets/company_department_type_screen_test.dart`.

- **The company is the scope, not a filter** (utils is `?static=true` → `companies`; the list needs `company_id`). The drawer has only the
  company dropdown; its Reset clears the search and keeps the company. A `_listToken` drops a slow answer for a company the user left.
- **Tap opens a read-only sheet** (the description is a `TextField` and can be long; the card clips it to three lines), as Industry does.
- **Edit sends only `department_type` + `description`** (a type never moves company; the form shows the company read-only). Name ≤ 50 (the
  model's `max_length`), ≥ 2 as on the web. A duplicate name in the company is refused by the model's `clean()` as a 400 whose message is toasted.
- **Delete** is allowed by the backend (the M2M link to departments is simply dropped); the confirmation says so. Not exercised against a live backend.

### Company Department (`lib/screens/businessAndCompany/`)

Feature key `company-department` = `PermissionFeature.companyDepartment` (actions beyond the standard six: **`assign`**, and
`bulk-upload` + `bulk-upload-excel|csv|json`). A list + details pair scoped to one company like Company Location, with **a Bulk menu**, a
details page of **two tabs** (Primary Details, Assigned Employees) and **removal as a selection mode**. Built from
`business_company/views/company_department_viewset.py`, `utils/utils_company_department.py`, `serializer/company_department_serializer.py`,
`bulk_upload/specs/company_department.py` and the web's `company-department/` pages (backend identical to `origin/production`).

**Files:** `models/businessCompany/company_department_models.dart` (list row, detail model with its employees, `DepartmentOptionList`, the five
option types, `CompanyDepartmentFormData`, `DepartmentEmployeeActionResult`), `repositories/businessCompanyRepositories/company_department_repository.dart`
(+ `CompanyDepartmentBulkRepository` / `BulkUploadEndpoints.companyDepartments` in `bulk_upload_repository.dart`), providers
`CompanyDepartmentProvider` (list, filters, create, bulk create, assign, bulk permissions), `CompanyDepartmentDetailsProvider` (record, update, delete,
employees + `SelectionModeMixin<String>`), `company_department_options.dart` (`CompanyDepartmentOptions`); screens `company_department_screen.dart`
(+ `CompanyDepartmentListCard`), `company_department_details_screen.dart`, `company_department_employees_tab.dart` (+ `DepartmentEmployeeCard`);
`modals/company_department_modals.dart` (`DepartmentDraft`, `DepartmentFieldsEditor`, `CompanyDepartmentFormModal`, `CompanyDepartmentBulkCreateModal`),
`modals/company_department_assign_modals.dart` (assign sheet, remove confirmation, skipped-employees dialog), `utils/company_department_utils.dart`.
Tests: `test/helpers/company_department_fixtures.dart` (a fake repository that pages and searches the option lists like the server),
`test/models/company_department_models_test.dart`, `test/providers/company_department_providers_test.dart`, `test/widgets/company_department_screens_test.dart`.

- **One Bulk menu in the app bar** (`layers_outlined` `PopupMenuButton`, tooltip `Bulk`): Bulk Create (`create`), Bulk Assign Employees (`assign`),
  Bulk Upload and Upload History (any bulk-upload action). Each entry only for who may use it; the whole button is absent when none is held and
  while there is no company. The FAB keeps model history and Create.
- **Bulk upload is the shared job framework**, not new code: `BulkUploadModal` / `BulkUploadHistoryModal` over
  `CompanyDepartmentBulkRepository`. The routes hang **directly under** `company-department/` (`options/`, `template/…`, `upload/…`, `history/`,
  `{job}/status/`) — no `bulk/` segment — so the endpoints' base URL is `ApiEndpoints.companyDepartmentBaseUrl`. `history/` there is the upload history;
  `{pk}/history/` is a department's audit trail. Formats come from permissions: the umbrella **`bulk-upload`** (hyphen — not the employee features'
  `bulk_upload`) grants all three, else `bulk-upload-excel|csv|json` each.
- **Company-scoped option lists come from `utils` (`?company_id=…&location=true&department=true&department_type=true&employee=true&designation=true`)**
  and are paged (20) and server-searched. Response keys differ from flags: `department` → **`parent_departments`**, `location` → `locations`; page params
  are `<key>_page`, searches `location_search` / `department_search` / `department_type_search` / `employee_search` / `designation_search`.
  `CompanyDepartmentOptions` (not a notifier — its owner passes `notifyListeners`) holds one `PagedOptionList` per list, **loads the requested ones in one
  request**, and a search / "Load More" asks for that one list and forwards only its own page param (a `next` URL repeats every flag). The list provider
  owns one for its filters (locations, types); the form editor and the assign sheet own theirs in widget state, so they work from the list *and* the
  details page.
- **The department form is `DepartmentFieldsEditor` over a `DepartmentDraft`** (controllers + whole picked objects), shared by the create/edit form and
  **each row of Bulk Create**. A row owns its own option lists (one request per row), so one row's search never changes another's choices. Changing the
  company clears what was picked and reloads. Edit builds the picked location / parent / types from the record's ids and names (`department_type` and
  `department_type_names` are two reads of one relation: paired by index only when the lengths match, else "Department type #id") and leaves the department
  itself out of the parent choices. Bulk Create skips an untouched row, names a half-filled one ("Department #2: …") and is all-or-nothing on the server.
- **Update sends everything but `company`**, so an emptied location / parent goes as `null` and clears; create sends all. `department_id_prefix` is text
  but digits only (`0` is valid, the model default); name 2–100; at least one type (as the web).
- **Details: `{pk}/details/` carries every assigned employee, unpaginated**, so the Assigned Employees tab searches **on the device** (code, name,
  designation, working location) like the [Salary Appraisal exempted tab](#company-salary-appraisal-settings-libscreenssalaryappraisal). Both tab-level
  actions need `assign`. **Assign** is `bulk-assign/` (the single `assign-employee/` is the same with one employee, so the app has no separate flow):
  a sheet with the department fixed (from the details page) or chosen (from the Bulk menu), a multi-select of the company's active employees whose rows say
  where each person is now, and an optional designation. **Remove** is `remove-employees/` through a selection mode: the FAB action starts it with **nobody**
  ticked (removal is the destructive direction, unlike the exempted tab's all-ticked start), a long press starts it with that card ticked, Select All ticks
  everyone including the ones a search hides, the bulk button reads "Remove All" / "Remove Selected (n)" and opens a confirmation, and a card's own menu
  removes just that employee. A refusal keeps the mode and the selection.
- **Both calls work employee by employee and can succeed while skipping some** (another company's employee; someone not in the department). The result is
  handed back and `showDepartmentSkippedEmployees` lists them with the server's reason after the toast.
- **Delete is on the details page only** and is refused (400, toasted) while employees are assigned; the confirmation says so and shows the head-count.
  After a change the details screen refreshes the list provider only if the list was ever opened (no company otherwise).
- **After create the list returns to page 1** (in the company the form was for, which the list follows if it differs) instead of opening the new record.
- **Tapping an employee card opens their profile** (`AppRoutes.employeesEmployeeDetails`, the bare code); in selection mode a tap toggles instead.
- **Test notes:** the shared `SelectionModeBar` overflows a few px in the test font — call `_ignoreRenderOverflow()` *inside* the test (a `setUp` is overridden by
  the binding); a scrollable `TabBar`'s second label can sit off-screen in the test font, so drive the tab through its controller when a tap would miss; the
  tab label "Assigned Employees" also appears as an `InfoRow` label, so find it inside the `TabBar`; the first `PopupMenuButton` on the list is the app bar's Bulk
  menu, not a card's. Looked at as rendered images (list, details, employees tab and selection mode, forms, bulk create, assign sheet).
- Not exercised against a live backend: shapes come from the serializers, `MetadataBuilder` and the web pages.

### Company Designation (`lib/screens/businessAndCompany/`)

Feature key `designation` = `PermissionFeature.designation` (actions beyond the standard six: **`assign`**, and `bulk-upload` +
`bulk-upload-excel|csv|json`). The same shape as Company Department (company-scoped list + two-tab details, one **Bulk** menu, selection-mode
removal), built from `business_company/views/company_designation_viewset.py`, `utils/utils_company_designation.py`,
`serializer/company_designation_serializer.py` and the web's `designation/` pages. Differences worth knowing:

- **No bulk removal route.** `remove-employee-designation/` takes one employee, so `CompanyDesignationRepository.removeEmployees` sends one
  request per employee, in order. A refusal is reported per employee and the rest carry on; a lost connection stops the run and lists whoever was
  not reached. The provider always ends selection mode afterwards and refreshes only when someone was removed. The route does not check the
  employee still holds *this* designation, so it clears whatever they hold; the list comes from the details response, so the window is small.
- **`bulk-assign/` answers `updated_employees` + `skipped_employees` and no count**, so `DesignationEmployeeActionResult.fromAssignJson` takes
  `totalRequested` from what was sent. It reads only `designation_id` and `employee_ids`: the web's optional "department" in the assign modal is
  ignored by the backend, so it is not offered.
- **`utils` has no designation flag** (only `department` → `departments` and `employee` → `employees`). The Bulk Assign picker of designations
  therefore pages `fetch-all/` through `CompanyDesignationOptions.designations`, with the page number carried in a synthetic `next`
  (`?page=2`) so the shared `PagedOptionList` works unchanged. `load(..., withDesignations: true)` fetches it beside the one `utils` call.
- **`department_id` on `fetch-all/` keeps designations that employees of that department hold**; `is_management` / `is_executive` are tri-state
  filters (`EntityFilterDropdown<bool>`, null = all).
- **`employee_count` counts employees of any status, the details `employees` list only the active ones**, and delete is refused while any exist.
- Form fields are only title (max 100), hierarchy weight (digits), two switches and a description; `designation_code` is generated server-side.
- A `SwitchListTile` is a `ListTile`: inside the bulk-create row's coloured box it needs its own `Material(type: transparency)` (done in
  `DesignationFieldsEditor`), or debug builds assert "ListTile background color or ink splashes may be invisible".

**Files:** `models/businessCompany/company_designation_models.dart`, `repositories/businessCompanyRepositories/company_designation_repository.dart`
(+ `CompanyDesignationBulkRepository` in `bulk_upload_repository.dart`), `providers/businessCompanyProviders/company_designation_{provider,
details_provider,options}.dart`, `screens/businessAndCompany/company_designation_{screen,details_screen,employees_tab}.dart`,
`modals/company_designation_{modals,assign_modals}.dart`, `utils/company_designation_utils.dart`. Tests: `test/{models,repositories,providers,widgets}/company_designation_*`.

### Employee ID Settings (`lib/screens/businessAndCompany/`)

Feature key `employee-id-settings` = `PermissionFeature.employeeIdSettings`, group `business-company` (permission constant and
`featurePriorities` entry already existed; the route did not). A list + details pair **scoped to one company** like Company Location,
but the company has **one record** (`OneToOneField`), so the list shows at most one card. Built from
`business_company/views/employee_id_settings_viewset.py`, `utils/utils_employee_id_settings.py`,
`serializer/employee_id_settings_serializer.py`, the model's `EmployeeIDCreationSettings`, and the web's
`business-company/employee-id-settings/` pages. The router mounts it as `company-employee-id-settings`.

**Files:** `models/businessCompany/employee_id_settings_models.dart` (list row, detail model *extending* the row, form data, utils,
picker options, six tool results), `repositories/businessCompanyRepositories/employee_id_settings_repository.dart`, three providers
(`EmployeeIdSettingsProvider` list, `EmployeeIdSettingsDetailsProvider` record / validate / sync, and `EmployeeIdToolsProvider`, which is
**not** in `main.dart`), `employee_id_settings_screen.dart` (+ `EmployeeIdSettingsListCard`), `employee_id_settings_details_screen.dart`,
`modals/employee_id_settings_modals.dart` (form), `modals/employee_id_settings_tool_modals.dart` (preview / generate sheet and the
analysis sheet), `utils/employee_id_settings_utils.dart` (chips, `simulateEmployeeId`, `idFormatProblems`),
`utils/employee_id_tools_widgets.dart` (`EmployeeIdScopePickers`, `EmployeeIdSandboxPanel`, `EmployeeIdBanner`). Tests:
`test/helpers/employee_id_settings_fixtures.dart`, `test/models/…`, `test/providers/…`, `test/widgets/employee_id_settings_screens_test.dart`.

- **List card:** per the user's brief, *few* chips: the case style (`GenericChip`) and the status (`SolidColorChip`, top right) in the
  header, and under the name a `Prefixes:` `TitleValueText` whose `widgetValue` is a wrap of one outlined chip per prefix in use
  (`EmployeePrefixChips`; a single "None" chip for a number-only ID; the details page uses the same wrap). The company name carries
  its short name inline via the shared **`NameWithShortName`** (`text_item_display_widgets.dart`: `Name [SHORT]`, the bracket smaller and muted). The
  Company list card uses it too now (it used to print the short name on its own line); the Company Location card still has its own
  copy of the same markup. `fetch-all/` sends no company short name (only `company_name` and `company_prefix`), so the screen looks it
  up in the `utils` `companies` (`CompanyListSerializer`: `id`, `name`, `short_name`) by `company`; it is the real short name, not the
  prefix. The buttons of the details page, the sandbox and the analysis sheet use `employeeIdDenseButtonStyle` (smaller padding and
  label); the analysis list shows the location in bold with the department muted, and the expected prefix as a chip in a
  `TitleValueText` under it.
  The translucent panel: format, sample ID (monospace), company prefix, "4 digits, Zero Padding, from #1", created.
- **The ID tools** (preview, generate, analyze) are reachable from the card's menu *and* the details page, so they live in widgets
  that own their state: `EmployeeIdToolsProvider` is created by whatever shows it (`EmployeeIdSandboxModal`,
  `EmployeeIdAnalysisModal`, the details page's `_SandboxCard`) from the app-wide repository, like `CompanyFormProvider`. It owns the
  location + department `PagedOptionList`s (one utils call loads both, then each pages and server-searches on its own through
  `location_search` / `department_search`; only the `locations_page` / `departments_page` cursor is forwarded), the selection (first
  location auto-selected, as the web does) and the results. A selection change drops the results. The details card is keyed on the
  record's `updated_at`, so an edit gives it a fresh provider.
- **Permissions as the server enforces them** (`require_permission` takes a *list* and passes if the user holds **any** feature ×
  action pair): preview, generate, analyze and validate all accept `view`, sync accepts `update` or `analysis`. The web still hides
  Generate behind `generate` and validate/sync behind `update`, and the app does the same; Preview and Analyze need only `view`.
- **The web's "custom format template" is not offered.** `id_format` is a model field with `choices`, so the serializer would refuse
  any template outside the twelve; the form lists the server's own (`utils?static=true`) and picking one switches the three prefix
  switches to match it (the web does too). A template whose prefix is switched off is the serializer's other 400, so the form shows
  a warning card and **disables submit** instead of letting the API say it. The record's own format / padding / case stay
  selectable if the options failed to load; the company is read-only on edit.
- **Live sample ID** (`simulateEmployeeId`) copies the server's *generate* rule, not the web's: a `separator` that the template does
  not already contain **replaces** the template and joins the non-empty parts (`generate_employee_id`), whereas `preview_format`
  ignores the separator — so "Test Preview" and "Generate" can disagree on a record with a separator. Server bug, not the app's.
  "Title Case" is Python's `str.title()`. The sample's company prefix is the name's first three letters (utils companies lack
  `employee_id_prefix`); the location and department prefixes are `LOC` / `DEP`.
- **Web bugs not copied:** the preview modal reads `company_prefix` / `location_prefix` off the top level, but the API nests them in
  `prefixes`; the deep-dive "next sequence" falls back to `1` because `analyze-specific-combination/` sends no next number — the
  app derives it (`EmployeeIdSpecificAnalysis.nextNumber`: the higher of highest + 1 and the starting number).
- **Create** goes back to page 1 of the company the settings were made *for* (the form may pick another company than the list's), and
  does not open the record (the web does). Update / delete / history and the list refresh follow Company Location. Generating
  reserves nothing, so nothing refreshes afterwards; sync reloads the record so its sample IDs show the numbers found.
- `usage-statistics/` and `validate-employee-id/` exist on the viewset but the web page uses neither, so neither is wired.
- Not exercised against a live backend (shapes from the serializers, model and the web).

### Company Relationship (`lib/screens/businessAndCompany/`)

Feature key `company-relationship` = `PermissionFeature.companyRelationship`, group `business-company` (permission constant and
`featurePriorities` entry already existed; the route did not). A list + details pair like Company Location, but each record joins
**two** companies (`from_company` → `to_company`, a type, an optional stake and period), and the list has a second view, the
corporate **hierarchy** tree. Built from `business_company/views/company_relationship_viewset.py`,
`utils/utils_company_relationship.py`, `serializer/company_relationship_serializer.py` and the web's
`business-company/company-relationship/` pages.

**Files:** `models/businessCompany/company_relationship_models.dart` (list row, detail model *extending* the row, `CompanyHierarchy` +
`CompanyHierarchyLink`, form data, utils), `repositories/businessCompanyRepositories/company_relationship_repository.dart`, two providers
(`CompanyRelationshipProvider` list / company / filters / view mode / hierarchy / create / history, `CompanyRelationshipDetailsProvider`
record / network / update / delete / history), `company_relationship_screen.dart` (+ `CompanyRelationshipListCard`),
`company_relationship_details_screen.dart`, `modals/company_relationship_modals.dart` (form), `utils/company_relationship_utils.dart`
(type style, chips, `CompanyRelationshipFlow`, stake rules), `utils/company_hierarchy_canvas.dart` (layout, canvas, panel, full-screen page), `utils/company_relationship_hierarchy_widgets.dart` (`CompanyNetworkPanel`). Tests: `test/helpers/company_relationship_fixtures.dart`, `test/{models,providers,widgets}/company_relationship_*`, `test/utils/company_hierarchy_layout_test.dart`.

- **The company is the scope, not a filter** (as Company Location): utils `?static=true` → `companies` (**all** companies, the user's own
  first; `user_companies` is the user's) + `relationship_types` (a choices map). The first company is selected; `company_id` matches a
  relationship on **either** end. Drawer: company, type, validity (`is_active=true|false`, "Active" / "Expired"); Reset keeps the company.
  The web's `by-company/`, `subsidiaries/`, `sisters/`, `partners/` routes do **not** exist on the viewset, so they are not used.
- **Two tabs, search in the app bar.** `TabBar` in `appBarBottomWidget` over a `TabBarView` in a `NestedScrollView`: **Inter-Company
  Relationships** (the cards) and **Corporate Hierarchy & Network**. The list tab's **search field sits in the app bar under the tab bar**
  (an experiment: it stays put when the list scrolls, unlike the other tabbed screens where it is inside the tab); the hierarchy tab has
  none, so the bottom's `PreferredSize` height is `tabBar + search * f`, where `f = 1 - _tabs.animation.value`: an `AnimatedBuilder` on the
  tab animation rebuilds the `NestedScrollView` header every frame (the pages are built once, outside it) and the field sits in
  `ClipRect(Align(heightFactor: f, Opacity(f)))`, so **the search field grows into view and shrinks away with the swipe** instead of
  snapping (an `Expansible` would need a discrete trigger; the tab animation tracks the finger). The discrete `_tab` (the half-way point)
  still drives the app bar action, the end drawer, pagination and `setViewMode`. The list tab's
  filter is the search field's suffix icon (company / type / validity drawer); the hierarchy tab has a **filter icon button in the app bar**
  whose end drawer holds only the **Root Company** dropdown. Scrolling (`InfiniteScroll`) is the list tab's.
  The provider's `viewMode` is "the tab showing": only that tab's data is fetched, the other is marked stale (`_listStale` /
  `_hierarchyStale`) and fetched when its tab opens. States before the feature can be used (permission, utils, no company) have no tabs.
- **Refresh is one `RefreshIndicator` around the whole `NestedScrollView`** — *not* one per tab: a pull-down on a tab is taken by the header's
  scroller first, so a tab's own indicator never hears it. The notifications of a tab body arrive at **depth 2** (the `TabBarView`'s
  `PageView` is depth 1), hence `notificationPredicate: depth <= 2` (the indicator ignores sideways overscroll). The hierarchy tab has no
  header or refresh button; its strip of counts above the canvas is where a pull starts (a finger on the canvas pans it).
  **The predicate must also check the app bar was fully out when the drag began** (`_pullAllowed`): scrolling back up from a collapsed
  bar leaves the list at its own top while the bar expands, and the indicator takes that for a pull. The indicator can start a pull from
  an update/overscroll notification as well as from the drag's start, so the check is made once at `ScrollStartNotification` and held
  for the whole drag.
- **Freezing the header on the canvas tab (a drag on the app bar itself):** `NeverScrollableScrollPhysics` on the `NestedScrollView` does not
  stop a drag on the bar (the outer position's `canDrag` comes from extents, not physics), and `expandedHeight` alone changes nothing
  (it already defaults to title row + bottom). What works: `CustomSliverAppBar(isTitleCollapsible: false)` (passes
  `collapsedHeight: toolbarHeight`, so a pinned + floating bar with a bottom has no collapse range; default `true` keeps every other
  screen as it was) **and** the standard overlap recipe — the bar wrapped in `SliverOverlapAbsorber`, each tab's first sliver a
  `SliverOverlapInjector` — because without the absorber the header's whole height counts as outer scroll extent and the body slides up
  under the bar however small its collapse range is. The flag is switched on only after the header has animated back to offset 0 (changing
  the bar's size while collapsed would jump it) and off as soon as the list tab is the shown one. The injector asserts without an absorber,
  so both are always present.
- **The hierarchy is a canvas** (`utils/company_hierarchy_canvas.dart`), after the Employee Hierarchy's: `layoutCompanyHierarchy` (pure
  Dart, tested) puts holders in a row above the root, the root with its sister concerns on both sides (alternating, a dashed line behind
  the row) and the held companies below, every row centred on the root; ownership lines are solid with arrowheads, in one path so a shared
  trunk is one stroke. `CompanyHierarchyCanvas` is an `InteractiveViewer` (pan, pinch, double-tap zoom) with its own
  `CompanyHierarchyViewportController` (zoom in / out, fit); it reuses `OrgChartGridPainter` and `OrgChartOverlayButtons`. A fit never goes
  below 50 % (a wider drawing opens at 50 %, over the root; the fit button shows all of it). `CompanyHierarchyPanel` adds the zoom / fit /
  full-screen buttons, the legend and the states (building, failed + Retry, "no associated relationships"); `CompanyHierarchyFullScreenPage`
  shows the same panel from the app-wide provider (zoom readout, refresh, tapping a company re-roots it in place). Tapping a card makes
  that company the root (and the list's company, as the web does) after the double-tap window (~300 ms). Cards ignore the text scale and
  have a fixed size; the caption chip scales down to one line.
- **A canvas tab must not scroll, and must not collapse the app bar** (a list's collapsing app bar is wanted; a canvas that grows and
  pushes its strip under the bar is not). What did *not* work, in this order: locking the `NestedScrollView`'s `physics` (its "can drag"
  answer is worked out only when a scroller attaches or the sizes change, so the header's drag recogniser outlived the change — and
  `ScrollableState.setCanDrag` may only be called during layout), and putting the canvas in a scroll view with its own controller
  (`primary: false`) — that kept *that* scroller from moving the header but left the canvas competing with it. What works:
  (1) **the canvas is not inside any scroll view**: the tab is a `Column` of a shrink-wrapped, `primary: false` strip of counts (its own
  controller, so it is not coordinated with the header; it is the pull-down handle the single `RefreshIndicator` hears) and the canvas
  card; (2) **the viewer's pan recogniser claims a drag after 8 px instead of 36** — `InteractiveViewer` wrapped in a `MediaQuery` whose
  `gestureSettings` is `DeviceGestureSettings(touchSlop: 4)` — so it wins before the header's vertical drag (18 px) or the tab swipe
  (18 px) can, in either direction; (3) the `TabBarView`'s physics still go `NeverScrollableScrollPhysics` while a finger is on the canvas
  (`onTouchChanged`, a `ValueNotifier`) as a second guard, and opening the tab animates the outer controller back to 0 so a header
  collapsed by the list expands again (its filter button lives there). `hierarchy/{company_id}/` is `{company, parent_companies,
  subsidiaries, sister_concerns}`; `selectCompany` ignores an id outside `companies`.
- **List card:** header row (type chip, validity chip, history menu); then **the two companies in two translucent blue-grey boxes side by
  side with an arrow between them** (`IntrinsicHeight` row of `_CompanyBox` + a type-coloured `arrow_forward_rounded`; keys
  `card-from` / `card-to`); then the stake, period, notes and created date as plain wrapped `TitleValueText`s, no box.
- **Test notes:** the scrollable `TabBar`'s second tab is off screen at phone width — drag the `TabBar`, don't `ensureVisible` it (that
  scrolls the app bar away); a card on the canvas is tapped through the double-tap window (`pump(400ms)`); a pan needs several small
  moves after a frame (the move that wins the gesture is lost); `tester.getSize` ignores the canvas transform (use corner differences); the
  indicator needs a pull of a quarter of the page, so the tall test window needs ~160 steps of 12 px.
- **Stake is a `DecimalField`** (`"51.00"`), read from a string or a number; typed with at most 3 digits + 2 decimals and 0–100
  (`ownershipPercentageFormatter`), shown `51%` / `51.5%`. "Majority" is above 50.
- **Edit does not move a relationship.** Create picks both companies (each dropdown leaves out the other's pick; the target starts on the
  first other company, the type on Subsidiary, as the web does); edit shows them in the banner, read-only, and sends everything *but* the
  companies (`toJson(includeCompanies: false)`), so an emptied stake / date / note clears. Rules mirror the server: from ≠ to, end ≥ start,
  stake 0–100; a duplicate (same two companies and type) comes back as a 400 whose message is toasted.
- **`CompanyRelationshipFlow`** (source box → type chip + stake → target box) is the details hero *and* the form's live preview. The two
  company boxes / rows link to `AppRoutes.companyDetails` **only when the user may view companies** (`company` / `view`, checked by the
  details provider with the others).
- **Details** = flow card, specifications, the network of **both** companies (two `hierarchy/` calls after the record is on screen; a
  failure only says "unavailable"), audit. Delete is on the details page only (the card's menu is history only); it removes just the link.
- **Create** goes back to page 1; when the list's company is neither end of the new record the list moves to the `from` company. The create
  action is hidden with fewer than two companies.
- Not exercised against a live backend (shapes from the serializers and the web). The splash destination was switched to this route, as
  the previous features' commits did.

### Payroll Settings, Attendance Pay Rules & Disbursement Defaults (`lib/screens/payroll/`)

Feature key `payroll-settings` = `PermissionFeature.payrollSettings`, group `payroll` (sidebar priority 1; the registry and
`featurePriorities` entries existed, the route did not — `resolveRoute` gained a `payroll-settings` case). Built from
`service_payroll/views/payroll/payroll_settings.py`, `attendance_payroll_rule.py`, `module_settings_viewset.py` (disbursement),
`serializers.py` and the web's `payroll/payroll-settings/` (two tabs + a disbursement card). **One permission feature gates all
three**: the rules (`payroll-settings/attendance-rules/`) and the disbursement defaults (`payroll/disbursement-settings/`) are nested
under it on purpose, so there is no new menu entry or permission.

**Layout (the user's brief, not the web's):** no tabs. The General tab is the screen — four `InfoCardDetailed` cards like Attendance
Settings (General & Pay Period, Overtime, Tax & Statutory, Rules & Late Penalty; rows that do not apply are left out). Above them a
`PayrollSettingsNavTile` opens **Attendance Pay Rules** as a routed list page (`AppRoutes.attendancePayRules`, company passed as the
route argument, as the web's `?company=`); below them a tile opens **Disbursement Defaults** as a bottom-sheet form. Both tiles also
show for a company whose settings were never initialised (the web does too — disbursement has defaults in effect). The rules page's
web banner became an **info icon in the app bar** that opens a sheet (`AttendancePayRulesInfoSheet`).

**Files:** `models/payroll/{payroll_settings,payroll_disbursement_settings,attendance_pay_rule}_models.dart`;
`repositories/payrollRepositories/` (3); providers `PayrollSettingsProvider`, `PayrollDisbursementSettingsProvider`,
`AttendancePayRuleProvider` (app-wide) and `AttendancePayPreviewProvider` (**not** in `main.dart`, created by its sheet);
`screens/payroll/payroll_settings_screen.dart`, `attendance_pay_rules_screen.dart` (+ `AttendancePayRuleListCard`),
`modals/{payroll_settings,payroll_disbursement,attendance_pay_rule,attendance_pay_preview}_modals.dart`, `utils/payroll_settings_utils.dart`.
Tests: `test/helpers/payroll_settings_fixtures.dart` (three fake repositories), `test/{models,repositories,providers,widgets}/payroll_settings_*`.

- **Unconfigured company = a 500 from the backend.** `fetch_company_payroll_settings` does a bare `PayrollSettings.objects.get(...)`
  with no `DoesNotExist` handler (and no project exception handler), so the answer is an HTML 500, not a 404; the web treats every
  failure as "not configured". `PayrollSettingsRepository.fetchSettings` maps a 404, and a 5xx **without** a JSON `error`, to `null`
  (empty state); a failure that carries a message is thrown. Worth fixing server-side (return 404) — the mapping can then go.
- **Update sends the whole record** (the view's serializer is not `partial=True`, as Attendance Settings), always with `company`.
  Conditional fields follow the web: tax details (`fiscal_*`, `exemption_*`, `company_tax_percentage`, `rebate_percentage`) only go
  while tax **and** auto tax are on, the late penalty's three numbers only while it is on, so switching a toggle off never overwrites
  what was configured. `round_tax` is sent explicitly as `false` when auto tax is off — the serializer refuses "round tax without auto
  tax" and checks an omitted field against the stored value (the web omits it and can hit that on edit). Create / update 400s are the
  serializer's own `{field: [msg]}` map, which `extractMessage` does not read, so the repository flattens it.
- **Client checks mirror serializer + `clean()`:** days 1–31, start ≤ end, hours 0–24, multiplier > 0, percentage exemption 1–99
  (`exemption_amount` is a `BigIntegerField`), tax % in (0, 100], late days ≥ 1 (the model's `MinValueValidator(1)`), threshold ≥ 1.
  Defaults are the web's (BDT, pay day 5, round tax on, July–June fiscal year from today) except the late penalty: the web seeds
  `late_days_amount` with `500`, but the column is **days of wage** (the web's card even prints it as money); the app uses the model
  default `1` and labels it "No. of days' salary to deduct".
- **The late rule and `PayrollSettings.late_*` are one thing, written from two places** (`_mirror_to_payroll_settings` and the
  `payroll_settings_saved` signal keep them in step both ways). Both forms say so; only the company-wide late rule mirrors.
- **Disbursement defaults:** the read never 404s — an unconfigured company returns the model defaults with `configured: false` and
  **no `id`**, so create-vs-update is `settings.id == null`. `PER_EMPLOYEE` is not a payment method but the absence of a batch-wide one.
  Save needs `create` for an unconfigured company and `update` for a configured one (two backend routes), so the sheet takes both flags.
  Save stays disabled until something changes (as the web). A blank bank/cash account is **not** "unset" (ERP's payroll config decides).
- **Bank advice follows approval** (`bank_advice_follows_approval`, API `23429531` / web `9c763a320`, 2026-12-30): off by
  default. On, an advice covers only people approved as bank-paid with the run; the server flags the rest `APPROVED_AS_CASH`.
  Raising a letter therefore blocks rows on the server's `eligible`, never on a local list of flag codes
  (`BankAdviceCandidate.isBlocked`), so new rules need no app change.
- **The bank / cash lists are gated on a different permission** than the settings: the app uses the payroll run's proxies
  (`payroll-runs/erp-bank-accounts/`, like the web) which need `mark-as-pay`, so a settings-only user gets a 403 — shown under the field
  with a Retry, and the form stays usable. A saved account / layout the list did not return is inserted as a "Saved account" item,
  because an unresolved `EntityFilterDropdown` selection would show an empty field while the form kept re-posting the id (§11).
  Bank layouts come from `payroll/bank-advice-templates/?company_id=` (`payroll-settings`); the account models are the salary-advance
  ones, reused.
- **Rules are not paginated** (a company's whole set comes back, because a narrower rule only reads beside the one it overrides) and
  have **no details endpoint**, so: no pagination widget, tapping a card opens a read-only sheet, actions are the card's menu. Search is
  the server's `search=` (status, scope, rule type). Filters: company, status, location, department, active. Location and department are
  independent (the department list is deliberately not narrowed by the location) and server-searched, 20 a page — the form and the
  filter drawer share the provider's two `PagedOptionList`s but have separate search controllers; the form re-loads page one when it opens.
- **Rule form:** both modes' numbers are always sent (switching mode later must not read a blank); edit omits `company`; the form reads
  the numbers back in plain English as they are typed and warns when an **Unrecorded** status goes below full pay (it can deduct a whole
  month for a period with no attendance imported). Delete's dialog says a company-wide delete makes the status paid in full again.
- **Rule card / sheet / form layout:** the card's header carries the scope as an `OutlinedChip` (where a status chip would be) and the
  active chip at the right; under it the API's `summary` in bold, then `Attendance Status:` as a `TitleValueText` whose `widgetValue` is the
  status chip — **outside** the translucent panel, which holds Rule Type, Paid / Penalty (the penalty in `dangerColor`) and Effective. The
  tap-sheet lists the row's details as `InfoRow`s. The preview's three result tiles are two numbers side by side with the scope tile under
  them (stacked and centred they took a third of the sheet). The settings form's four sections are **tabs** (General, Overtime, Tax, Late
  Penalty) under a *dense* company field, like the Company form; pages are kept alive, so a validation message jumps to the offending tab
  (`_warn(message, tab:)`) — and a test can't tell the shown tab by `find`, it reads the `TabBar`'s controller index.
- **Preview Deductions** (the web tab's dry-run button) is the app bar's calculator icon: employee + pay period (both server-searched
  pickers; `utils?employee=true`, `?pay_period=true` → `payperiods`) → daily wage, scope the rules resolved against, day counts, line
  items with explanation and formula. A change of selection drops the old result; latest run wins.
- **Test traps met here:** `SearchableDropdown` and `CustomTextFormField` labels are rich text (`find.text` misses them — use
  `findRichText: true` or a `CustomTextFormField.label` predicate); `TitleValueText` is one rich string (`'Paid: 50%'`);
  `ElevatedButton.icon` is a private subclass (`find.bySubtype<ElevatedButton>()`); the rules FAB is an `ExpandableFab` while history is
  permitted, so the create action is behind it; a selected dropdown value can be found twice — open it with `.hitTestable().first`; a
  form sheet's Cancel + submit row overflows 420px in the test font (excused in `_tallPhone`).
- Not exercised against a live backend (shapes from the serializers, the model and the web). The splash destination was switched to
  this route, as the previous features' commits did.

### Payroll Disbursement (`lib/screens/payroll/`)

> **2026-11-24 update:** the To Pay and Paid filters gained a *Payroll Group* dropdown, and Salary Advance / Emergency changes landed with it — see the
> block *Web / backend changes of 2026-11-22 (midday) → 11-23* at the end of this section.

Feature key `payroll-disbursement` = `PermissionFeature.payrollDisbursement`, group `payroll` (sidebar priority 4; the registry and
`featurePriorities` entries existed, the route did not — `resolveRoute` gained a case). Built from
`service_payroll/views/payroll/payroll_disbursement.py`, `utils_payroll_disbursement_workspace.py`, `PayrollUtils.mark_as_paid` and the web's
`payroll/payroll-disbursement/` (queue + run page) with `PayrollDisbursementModal`. **No API doc `.txt` existed** — the backend was the spec.

**Permissions are an OR across two features.** View and `mark-as-pay` are accepted from `payroll-disbursement` *or* `payroll-run-management`
(where paying lived before this page), so `PayrollDisbursementPermissions` (`payroll_disbursement_provider.dart`, shared by the queue and the
run page) checks both in one `bulkCheckPermissions` call and ORs them. `hold` and `release-hold` are **new actions on `payroll-disbursement`
only** (`PermissionAction.hold` / `.releaseHold`) — deliberately separate, so whoever stops a salary need not be who restarts it. The
constructor takes the permission object so tests can grant without a `BuildContext`.

**Layout (the user's brief, not the web's):**
- **Queue** (`PayrollDisbursementScreen`): a plain paginated list (search + filter icon → end drawer: company, location, pay period; location
  and pay period are server-searched `PagedOptionList`s batched into one utils call). The web's **KPI strip is a bottom sheet** behind an
  app-bar icon (`PayrollDisbursementSummarySheet`, five `AnalyticsKpiTile`s + the stacked progress bar; the On Hold tile opens the register),
  and the web's **Salary Holds** modal is a second app-bar icon (badge = held count) opening `PayrollHoldRegisterSheet`.
- **Run page** (`PayrollDisbursementDetailsScreen`): seven tabs — **Overview** (everything the web shows *above* its tabs: run card, ERP /
  not-approved notes, four KPI tiles that jump to To Pay / On Hold, progress bar), **To Pay**, **On Hold**, **Paid**, **Payments**, **Bank
  Advices**, **Vouchers**. The web's "Payroll Run" button is an app-bar icon that opens the run's page
  ([Payroll Run](#payroll-run-libscreenspayroll)); opening a bank advice opens its page ([Bank Advice](#bank-advice--bank-advice-templates-libscreenspayroll)).
- **Every paginated tab** follows the [List tab](#list-tab-a-paginated-list-hosted-inside-a-screens-tab) pattern: own nested `Scaffold`,
  `PayrollSearchBar` (debounced search, filter icon with a count badge) → `FeatureFilterBottomSheet`, `PayrollPageBar`. **To Pay** and **On
  Hold** add the selection mode described there (hold / disburse; release), **Paid** filters by payment-date range + location and ends with a *Disbursed Amount* card (`PayrollPaidTotalCard`, the web's footer under its Paid column added 2026-11-12: `payrollPaidTotal` sums `amount_paid` of the rows **on the current page only**, so the card says "this page" rather than claiming a run total), **Payments**
  is search-only (no filter icon: it has nothing to filter by).

**Files:** `models/payroll/payroll_disbursement_models.dart`; `repositories/payrollRepositories/payroll_disbursement_repository.dart`
(also `implements ErpDisbursementLookups` — the payroll run's own `erp-bank-accounts` / `erp-cash-accounts` / `erp-cheque-books` proxies, gated
on `mark-as-pay`); providers `PayrollDisbursementProvider` (queue), `PayrollDisbursementDetailsProvider` (run; mixes in
`SelectionModeMixin<String>` + `SalaryAdvanceErpPickersMixin`) — both app-wide — and `PayrollHoldsProvider` (`SelectionModeMixin<int>`, **not**
app-wide) plus `payroll_paged_list.dart`; screens `payroll_disbursement_screen.dart`, `payroll_disbursement_details_screen.dart` and its tabs
`payroll_disbursement_{overview,records,ledger}_tab.dart` + `payroll_holds_panel.dart`; `modals/payroll_disbursement_{summary_modal,
hold_modals,pay_modal,pay_steps}.dart` (the existing `payroll_disbursement_modals.dart` is the *defaults* sheet from Payroll Settings);
`utils/payroll_{disbursement_utils,disbursement_widgets,disbursement_cards,batch_controller,cheque_leaves,cheque_leaf_picker}.dart`
(`payroll_cheque_leaves.dart` = the pure page rules; `payroll_cheque_leaf_picker.dart` = `PayrollChequeLeafPicker`, 2026-11-19). Tests: `test/helpers/payroll_disbursement_fixtures.dart`
(a fake repository holding a run of people that pages, filters and pays), `test/{models,providers,widgets}/payroll_disbursement_*` and
`payroll_batch_controller_test.dart`.

- **`PagedList<T>`** (`lib/providers/common/paged_list.dart`; see [Main-list pagination](#main-list-pagination)) is the state of one
  server-paginated list (rows, status, total, the next-page read, stale-answer and cancel handling) that a provider holds
  one of per list and drives with its own `notifyListeners`. It replaced the payroll-only `PayrollPagedList`. It is the
  paged counterpart of `PagedOptionList`; reuse it before hand-rolling `_page` / `_totalPages` / `_pageSize` again.
- **One shared run-page provider, so guard it.** `PayrollDisbursementDetailsProvider` is app-wide, so what it holds belongs to the *previous* run
  until the new page resets it. The screen calls `resetDataAndState()` then `startRun(id)` (which sets the id before the permission check, so a
  tab built early already knows its run) and renders a spinner while `provider.runId != widget.runId`. It then loads the run, the advices and
  **the first page of To Pay** together: that last one is what brings the whole-run `counts` per state for the Overview tile and the tab titles.
- **The On Hold list is its own provider, owned by the run screen's `State`** (created in `initState`, provided with `.value`, disposed with
  the screen), because holding from the To Pay tab — a details-provider action — must reload it (`onHoldsChanged`) and releasing must refresh the
  run (`onChanged`). The company register creates the same provider in the sheet's state. `canRelease` is settable because the permission check
  finishes after the provider exists.
- **Holds and releases refuse nobody client-side beyond "can this row be ticked"**: only a still-active hold can be ticked to release; only a
  payable (not paid, not held) record can be ticked to pay or hold. A refused hold / release / disbursement keeps the selection and the form.
- **The pay form is a five-step sheet whose logic lives in `PayrollBatchController`** (a plain `ChangeNotifier`, unit-tested without widgets):
  Employees (batch source: choose people or a bank advice; search, location, selected / not selected / everyone) → Amounts (all or part; % or
  fixed bulk-apply) → Payment (date, advice reference, method, account, cheque book / mode / payee / post-dated) → Exceptions (people paid
  differently, own method + account; cheque exceptions share one exception book) → Review (by method, by location, who, total, what blocks it).
  Exceptions disappears when the company turned overrides off; Amounts when paying an advice (the letter's lines are the amounts). The body is
  `buildPayload()`: `employee_ids`, `payment_date`, `amounts` **only for part-payments** (a full batch sends none, exactly as before), and
  `disbursement{method, erp_bank_account_id, erp_cash_account_id, bank_advice_id, bank_advice_ref, cheque?, exception_cheque?, overrides[]}`.
  Facts worth keeping: `PER_EMPLOYEE` (the shipped default) is not a method the picker shows, so the form opens on **Bank** (as the web); an
  override only carries the account that belongs to its method; a cheque book decides the account it is drawn on; `bank_advice_id` is sent only
  in advice mode; an advice line asking for more than is now owed blocks the batch (the server would refuse it). A refusal keeps the form open
  (`disburse` answers `null`) because ERP's message names the account to set and nothing was changed.
  **Since 2026-11-19 the batch can be re-sourced from the Payment step too** (letters, drafts and cheque pages: see the dated bullet at the
  end of this section): `attachAdvice` / `detachAdvice` / `enterAdviceMode` on the controller swap the batch for a letter's schedule and **put it
  back exactly** (a private snapshot of the ticks, the part-payments and the free-text reference, taken only on the way *into* advice mode so a
  second letter cannot overwrite it; opened straight on a letter there is nothing to go back to, so detaching ticks everyone payable). Steps are
  computed, so attaching (which drops *Amounts*) calls `_stayOn(step)` — an index would otherwise land on the next step along.
- **Reuse:** the form's pickers are `SalaryAdvanceErpPickersMixin` + the salary-advance `SalaryAdvancePaymentMethod` / models, loaded on open,
  so a payment looks and behaves like a loan or advance disbursement. **Left out on purpose** (not in the brief): the cost-centre picker for a
  consolidated cheque (blank derives it from the first employee, as the web's default), the emergency-request banner on records, and the
  voucher links into accounting. (Generating a bank advice was on this list until 2026-11-19; it is now the Payment step's *Create bank advice*.)
- **A trap that cost a test:** `SalaryAdvanceErpPickersMixin.clearErpChequeBooks()` *notifies*. Calling it from the pay sheet's `initState`
  threw "setState() during build" — use `resetErpPickers()` (silent) there.
- **Test traps met here:** `EntityFilterDropdown` / `CustomTextFormField` labels and `TitleValueText` values are rich text (`find.text(..,
  findRichText: true)`, or the `_field(label)` helper); a scrollable `TabBar`'s later tabs sit off-screen in the test font — **swipe the bar**
  rather than `ensureVisible` (which also scrolls the collapsing header and puts the page under it); `SelectionModeBar`'s Cancel is pushed off
  a 420px screen by the test font, so assert via Select All / Deselect All instead.
- The splash destination now opens this route, as the previous features' commits did for theirs.
- Not exercised against a live backend (shapes from the serializers, `run_progress`, the workspace utils and the web page). Looked at as
  rendered images (queue, overview sheet, hold register, run overview, To Pay and its selection mode, filter sheet, hold sheet, advices, every
  pay-form step).
- **Web / backend changes of 2026-11-11 → 11-12 and where they landed** (HRM-SITE `f7139c041`, `7ebfa19e1`, `852525fa1`, `1d7b8dd94`,
  `ad91717b0`; HRM-API `34314b1c`, `370c8342`). Of the payroll-folder commits only `1d7b8dd94` touches a screen the app has: the Paid list's *Disbursed Amount* footer
  (carried over, above). The same window's Salary Advance, loan-void and Attendance commits are in
  [Pass 5](#pass-5-part-payment-skippable-outstandings-and-the-structured-void) and
  [My Regularization Request](#my-regularization-request-libscreensattendancemy_regularization_request_screendart-my_regularization_request_details_screendart).
  The rest is **Payroll Record** — not in the app (Payroll Run now is) — so nothing was built, but this is what to carry when
  that feature lands:
  - *Record sheet (`payroll-record/`):* the sheet's **Salary Location is editable** per row. `update_payroll_record_calculation` now reads
    `employee_payroll_location_id` from each posted row (missing, null, or the id the record already has = an echo, ignored; an id outside the
    company → validation error; a location outside the run's own is refused by `change_record_payroll_location`). It moves the record, its "as
    calculated" mirror, an audit row, an ERP reclass if the run was accrued, **and the employee's `employee_salary_location`** — and runs
    *before* the working-days recompute so the calendar is the new location's. The run serializer's `locations[]` gained **`short_name`**
    (`{id, name, short_name}`) for the sheet's dropdown.
  - *Performance only, no contract change:* the record list prefetches `line_items` and `outstandingdeductions_set`, so the sheet no longer costs
    queries per employee. The web's spreadsheet got a matching load-time fix and a **freeze-columns** control (UI only).
  - *Run page:* the skipped-employees banner is no longer client state set from the calculate response. `PayrollCalculationSkipsBanner`
    (`payrollRunId`, refreshed whenever the run's status / `updated_at` / `calculation_completed_at` change) reads them **from the server**, so
    they survive a reload and each row can be snoozed or dismissed. Calculation *notices* (`calculation_warnings`, run-level conditions that
    cost money without skipping anyone) stay client-side and separate. Endpoints (web only, backend not read): `GET
    service_payroll/payroll-calculation-skips/for-run/?payroll_run_id=` (returns the skips plus `dismissed_count`) and `POST
    payroll-calculation-skips/{id}/dismiss/` with a `mode` of `snooze` (24 hours) or `dismiss` (until the next calculation).
- **Web / backend changes of 2026-11-15 → 11-18 and where they landed** (checked 2026-11-19 across **both whole repos**, every commit of the
  window mapped to an app feature before anything was ruled out — see the sync-scope note in `memory`). HRM-SITE `66d9b81fa`, `b254c57ac`,
  `e3be75e0c`, `1aacad327`, `3c83346c2` (bank advice creation + cheque pages), `f109b55ce` (salary appraisal), `8fa4e5d47` (voucher Excel);
  HRM-API `0a2b10d9`, `f4c70f41`, `ea019460`, `b9512283`, `5f048ec6`, `9858f641`. **Built:**
  - **Bank advice creation from the disburse window** (`0a2b10d9` + `66d9b81fa`). *Contract:* `bank-advice/generate/` takes an optional
    `amounts` (`{employeeCode: '12500.00'}`) so a letter advises a **part** of what somebody is owed — each amount is checked server-side
    (two decimals, > 0, ≤ what is still owed; a code not on the letter is refused) and anyone not named is advised in full. A letter's
    `lines[]` gained `amount_paid`, `remaining`, `settled`: paid is what **posted ledger rows naming this letter** total, so a part-payment
    line is settled once *that part* has gone out although the record is still owed the rest. The letter flips to DISBURSED only when every
    line is settled (it used to wait for every *record* to be paid, so a half-salary letter never settled and the next batch paid the same
    half again). Paying against a letter now pays each line's **remaining**, and refuses (400, "take them out of the batch") anybody whose
    line is already settled. A **DRAFT can be paid against**: the batch sends `disbursement.issue_bank_advice: true` and the server issues it in
    the same transaction *after* the voucher posts, so a refused batch leaves it a draft; without the flag a draft is refused. *App:*
    `PayrollBankAdvice.isAttachable` / `optionLabel` (draft marked), `PayrollBankAdviceLine.amountPaid / remaining / settled / payableAmount /
    isSettled` (all three optional: an older server reports none and the line is its whole `amount`), `PayrollDisbursementDetailsProvider.
    attachableAdvices` (`issuedAdvices` stays for the advice tab's own *Disburse* button, which still means issued only) and a **newest-first**
    sort of the advice list (`created_at`, id as the tie-break — the web's `loadAdvices`). In advice mode the controller's rows come from the
    lines: `adviceAmountOf` = remaining, a settled line is listed but `isPaid` (unticked), `partLineCount` drives the "pays part of what is owed"
    note, `buildPayload` adds `issue_bank_advice` for an attached draft. **The Payment step's Bank Advice block** (`_adviceSection`) replaced the
    free-text reference: an attached letter shows as a card (reference, Draft / status chip, people · total, a × unless the tab pinned it) with
    the draft / part-line / "your part-payments are kept" notes; unattached it is a picker ("Pay against a bank advice…", drafts included), a
    **Create bank advice** button and, underneath, the old free-text reference (narration only, for a letter written elsewhere).
    **Create bank advice** opens `PayrollRunBankAdviceModal` over the pay form (a second bottom sheet — the form's state, and so the batch, survives)
    with `initialSelection` = the batch, `amounts` = `controller.partAmountsForAdvice` (only people paid less than owed; empty in advice mode)
    and `offerIssue`. `BankAdviceGenerateProvider(initialSelection, amounts, offerIssue)`: ticks exactly the batch minus anybody the generator
    refuses outright (`isBlocked`), shows `amountFor` / "Part-payment" on those rows, sends `amounts` for the **ticked** people only, and with
    *Issue now* (on by default) calls `issue/` after generating — a failed issue is a warning, the letter stays a usable draft. The modal now **pops
    the `BankAdviceGenerated`** (was `true`; the run page's caller was updated); the pay form then re-reads the advices
    (`fetchAdvices(silent: true)`), hands them to `controller.setPayableAdvices` and attaches the new letter. The generate sheet also now opens
    with **flagged people shown and every location expanded** (web `1aacad327` / `3c83346c2`). *Permission:* the web does not gate the button, the
    app does — `PayrollDisbursementPermissions.adviceCreate` = `create` on `bank-advice` **or** `payroll-run-management` (the server's `generate`
    accepts either); a user who can create but not `update` gets the "raised but could not be issued" warning and the draft is issued when paid.
  - **Cheque pages** (`f4c70f41` + `e3be75e0c`). *Contract:* `GET payroll-runs/erp-cheque-leaves/?company_id&cheque_book_id` (`mark-as-pay`)
    → `{leaves: [{id, cheque_page_number, numeric_number}]}`, free pages in page order. `disbursement.cheque` may now carry **either**
    `cheque_leaf_id` (consolidated mode only) **or** `leaf_assignments` (`{employeeCode: leafId}`, per-employee mode only) — the server refuses a
    single page for a per-employee run and the reverse, refuses one page given to two people, refuses pages for somebody the book does not write
    a cheque for, and refuses a page shared between the batch book and `exception_cheque.leaf_assignments`. Absent = the book's next free page, as
    before. *App:* `PayrollChequeLeaf`, `fetchErpChequeLeaves` → `PayrollDisbursementDetailsProvider.loadChequeLeaves` (**throws**, so the picker
    can show the server's words under its own field instead of a toast over the form), the pure rules in `payroll_cheque_leaves.dart`
    (`payrollDefaultLeafIds`, `payrollAssignLeaves` — handed out in batch order, **lowest page first by the book's order**, an unknown page sorts
    first as on the web — `payrollLeafSelectionError`, `payrollToggleLeaf`) and `PayrollChequeLeafPicker`. The picker loads on a book change, opens
    on the next free page(s) and **re-seeds only when the book, the mode or the number of cheques changes — never when the user edits the
    choice**, or a page could not be taken off (the web's effect deps, kept on purpose); a stale answer for a book already swapped out is ignored
    (token). It is a single `EntityFilterDropdown` for one cheque and a `MultiSelectSearchableDropdown` capped at the cheque count for one each.
    The controller keeps `chequeLeafId` / `chequeLeafIds` / `chequeLeafLabels` (`{pageId: pageNumber}` in page order — it is the order source)
    and the exception book's own `leafIds` / `leafLabels`, clears them whenever the book, bank account or method changes, and **blocks** the
    batch (`leafProblem`, each message naming its step) on a missing page, a wrong count, or a page shared by batch and exception cheques. The
    Review step lists who is on which page (`chequePageRows`). The payload sends only the shape that fits the mode, so a stale single page never
    rides along on a per-employee run.
  - **Salary appraisal create form** (`ea019460` + `f109b55ce`; see its case study). **Voucher Excel export** (`8fa4e5d47`; below).
  - **A debug-only trap fixed on the way:** the exceptions panel's *Post-dated cheques* `SwitchListTile` sat inside a tinted container with no
    `Material` in between, so a debug build threw "ListTile background color or ink splashes may be invisible" the moment the panel — and so the
    new page picker — was shown. Wrapped in `Material(type: MaterialType.transparency)`. Any `ListTile` inside a `DecoratedBox` needs the same.
  - **Voucher details:** a second app-bar action, *Export Excel* (`GET accounting/journal-entry/{id}/excel-export-journal-entry/`, permission
    `voucher-management` → `excel_export`, `PermissionAction.excelExport`), beside *Export* (PDF). `AccountingVoucherDetailsProvider.
    exportVoucherExcel` / `hasExcelExportPermission`; `setPermissions` takes the new flag as an optional parameter. **While there:** the app's PDF
    export route was `/accounting/journal-entry{id}/export-journal-entry/` (no slash before the id, so it would not have resolved — read from the
    constants and the web's route, never hit on a live server); `accountingJournalEntriesExport` now matches the web. `accountingJournalEntryLinesCreate` (`${accountingJournalEntriesBaseUrl}add-journal-line/`) has
    **the same missing slash** (the web posts to `journal-entry/add-journal-line/`) — left alone, not part of this window, but worth a look when that
    screen is next touched.

  **Seen, nothing to build (and why):**
  - `b9512283` — the emergency-advance-payout form's `employee` utils now list **every active employee of the company** (`add_employee(all=True)`
    in `system_manager/utils/metadata_builder.py`) instead of only those at the user's working locations. Server-side; the app's picker simply gets more
    people. Worth knowing when "why can I see someone from another site" comes up.
  - `5f048ec6` (`service_payroll/admin.py`) — Django admin only. The `0138_payroll_run_calculation_skip` migration, `calculation_skips.py` and
    `payroll_calculation_skip.py` that arrive in the same merge are the 2026-11-11/12 skips work, **already built** in Payroll Run.
  - `9858f641` + `dbf8fd88e` / `d90f8fcdc` — a **Production** tab on the dashboard manifest (ERP plant analytics); the app's dashboard screens do not
    read the manifest. HRM-SITE `15e09bb15`, `67e0417cb`, `9b5c8c175`, `d65ec2bcf` (inter-company relations, receipt approval chain, server PDFs for
    sales / production documents) are **ERP sales / production / inventory / accounting** pages — no such module exists in the app, so nothing mapped.
  - Web-only navigation tweaks: the letter page's back button returns to wherever the user came from, and generating from the web's *Disbursement* run
    page opens the new letter. The app's navigator stack already does the first. ~~Its Disbursement run page has no generate button~~ — **it
    gained one on 2026-11-22** (see *Web / backend changes of 2026-11-19 → 11-22* below), which opens the new letter like the web's.

  Tests: 511 across the touched files, all passing; the pay form's widget tests cover attaching a draft / issued letter, the ×, a pinned letter, who
  may create, raising a letter from the batch with part-payments, and every cheque-page shape (one cheque, one each, none free, refused list,
  exception book). Not exercised against a live backend — shapes from the serializers and the web components.

- **Web / backend changes of 2026-11-19 → 11-22 and where they landed** (checked 2026-11-22 across both whole repos plus ERP-API; this window
  also re-verified the late 11-18 commits `1aacad327` / `3c83346c2` / `b254c57ac` against the code — they were already in). HRM-SITE
  `7dbe25f2a` (resignation / exit dates), `535b27911`, `0e01f3536`, `a3e098169`; HRM-API `57f82ff7`, `cf246be3`, `429f6208`, `4d511f3e`;
  ERP-API `b1d6d636`, `5b8f327e`. **Built:**
  - **The Disbursement run page's Bank Advices tab can raise a letter** (the web's `BankAdvicesCard onGenerate`, `run.can_disburse &&
    can.generateAdvice`). `PayrollAdvicesTab` is now a transparent `Scaffold` with a **Generate** extended FAB, shown when `run.canDisburse` and
    `PayrollDisbursementDetailsProvider.canCreateAdvice` (the same `adviceCreate` permission as the pay form's *Create bank advice*). It opens
    `PayrollRunBankAdviceModal(runId, companyId: run.company)` (no `initialSelection`, no `offerIssue` — the letter is a draft, as from the Payroll
    Run page), then re-reads the advices and **pushes `AppRoutes.bankAdviceDetails` with the new id** (web `b254c57ac`; skipped when the server
    answered no id), and re-reads once more on return because the letter may have been issued or cancelled there.
  - **Exit dates:** *Becomes Resigned / Terminated On* and *Last Working Day* — see *Exit dates* under Employee Offboarding.
  **Seen, nothing to build (and why):**
  - **Permissions by WebSocket** (`4d511f3e` HRM-API, `a3e098169` / `0e01f3536` web, `429f6208`): `manage_permissions.cache.bump_version` now also
    pushes `{"type": "permission_version", "version": N}` to the `perm_version` group of the notifications socket, and the socket sends the
    current version on every (re)connect and answers a client `{"action": "ping"}` with `{"type": "pong"}` (a heartbeat so Cloudflare does not
    close an idle socket and every tab re-fetch a `ws-ticket`). It replaces the web tabs' polling of `permission-check/version/`, which the
    host's abuse filter flagged from one office address. *Superseded the same week: the app now listens too — §3, Live permission sync.*
    At the time it had no notifications socket and did not poll that endpoint — it read
    permissions through `permission-check/feature-permissions/` (`PermissionsProvider`, `forceRefresh` after a change) — so there is nothing to
    swap. If a notification socket is ever added: connect with a `ws-ticket`, ping on an interval well under ~100 s, and treat a pushed
    `version` different from the cached one as "drop the permission cache".
  - `535b27911` (web) + `b1d6d636` (ERP-API): the receipt **details** now carry `is_submitter` and the web hides *Approve* from the submitter
    (maker–checker). ERP receipts are not in the app. `0e01f3536` also adds a shared `useDashboardQuery` and an `ApprovalCenterPanel` tweak in
    the web dashboard — the app's dashboards do not use them.
  - `57f82ff7` (payroll-record Django admin) and `cf246be3` (`0139_fix_tcl6012_august_2026_tax_first`, a one-off data migration for one employee's
    August 2026 tax) — server-side only. ERP-API `0cfb996d` (`sync_consumer/hrm_payroll_views.py`, the cheque-leaf lookup the HRM payroll
    proxy calls) was already covered by the 11-15 → 11-18 block's cheque pages.
  Tests: `test/utils/exit_date_utils_test.dart` (new). Not exercised against a live backend.

- **Web / backend changes of 2026-11-22 (midday) → 11-23 and where they landed** (checked 2026-11-24; nothing was committed on 11-24 itself —
  these were the newest commits, all in `origin/production`, and the 11-22 block above had stopped just before them). HRM-SITE `8ba143bc1`,
  `8c138593b`, `83e3ff6b8`, `2aa517f03`, `c26ad4ea8`, `d47a60f61`; HRM-API `1b693e4a`, `970659b1`, `8ab15d94`, `f4722e73`, `882e8fa6`,
  `bcb92e62`; ERP-API `ce71c61a`, `ba3525be`. **Built:**
  - **Emergency records no longer have a ceiling** (`1b693e4a`, `970659b1`; *Emergency Advance & Early Payouts* section). `creation-state/` now
    answers `cap` (`max_amount` kept as its older name — the app reads `cap ?? max_amount`) as a **prediction**, not a limit: an amount above it is
    refused with `{amount, code: 'over_cap'}` unless the body carries `acknowledge_over_cap: true`. The create and edit sheets therefore stop marking
    an amount over the cap as an error (`AdvanceAmountField(allowOver: true)`) and show an orange `_OverCapConfirmation` ("N above the M the system
    predicts…") with a **Record this amount anyway** checkbox; submit needs it, and sends `acknowledge_over_cap` only when the amount really is
    over. A record already confirmed (`over_cap_acknowledged`) keeps its confirmation on edit and the *Raise Salary Advance* sheet drops its own cap
    (the server skips the headroom check for it). `creation-state/` also carries `adopt_advance` (an advance already open for the period is **taken
    over** — linked, approved on the spot, set to the recorded amount; the create sheet says so), `suggested_from: 'ADVANCE'` (the amount starts from
    what the employee applied for, with the predicted maximum named) and `recovery_period` (an advance may recover from a later period than the
    record's own).
  - **Emergency advances are approved as they are raised** (no approval workflow): the *Raise Salary Advance* sheet lost its *Submit for approval now*
    switch and its button reads **Raise Advance**; the toast says "raised and approved — disburse it to finish the record". `submit_now` is still
    sent (as `false`) for the call's shape — the server ignores it and answers `submit_error: null`.
  - **Paying from payroll can leave an excess advance.** When the record was confirmed above the salary owed, `resolve/payroll/` pays the salary
    and raises the rest as an **approved advance** recovered from the next period (`excess_advance`), and the record stays *In progress* until that
    advance is disbursed. `resolution.advance` is that excess advance in that state (and next to the payment once resolved), so the existing
    *Disburse* step works unchanged; the toast after paying says "Salary paid. Disburse the advance for the rest (#N)" instead of "resolved".
    The list rows carry `over_cap_acknowledged`, `excess_advance_id`, `excess_advance_status` (parsed, not yet shown).
  - **New next action `CONVERT_ADVANCE`** (the record's advance has an approved payroll for its own period). It is not a step taken from the record:
    the panel's button opens the advance's page (where *Convert* lives), with the same `disburse` permission check.
  - **Salary advance → salary payment** (`convert-to-salary-payment/`; *Salary Advance Management* section). Once an advance's period has an
    **approved payroll** it can no longer be disbursed and recovered from that salary, so the serializers answer `conversion {available, reason,
    amount, outstanding, undisbursed, run {id, name, period, net_salary, amount_paid}}` and `can_mark_as_paid` is `false` for it. The details page
    shows an info banner and a **Convert to Salary Payment** app-bar action (gated on `disburse`), which opens the **single pay window** (below;
    until 2026-11-25 it confirmed and POSTed an empty body) and sends its `{payment_date, disbursement}`, then re-reads. The list shows a
    **Convert to salary** chip and such a row is **not selectable** for batch disbursement (the server refuses it in a batch); the batch sheet's rows now show the recovery period
    (web `bulkRows.js`). New status `CONVERTED` ("Converted to Salary", blue): *Recovery Status* reads "Paid as salary (N) — nothing to recover"
    with a full progress bar. A note in the answer (the remainder that stayed on the advance) is toasted as a warning.
  - **Salary appraisal action type** (`bcb92e62`; *Employee Promotion and Appraisals*). `action_type` = `salary_change` (default) / `promotion` /
    `demotion` says what is applied; a promotion or demotion must **change the designation** but may keep the salary, a salary change must change the
    salary. A final salary equal to the current one is now `appraisal_type: 'no_change'` (`change_by` 0) instead of a refusal. The create / edit form
    gained an **Action Type** dropdown (constants, not the utils `action_types`), a designation-must-change check, the "may keep the salary" rule, and
    sends `action_type`; the list row shows an indigo chip for a promotion or demotion, the details card an *Action Type* row. `appraisal_types` gained
    `No Change`. Built 2026-11-25: HR's list has an **Action Type** drawer filter (`action_type`; not on the automated list — a policy only
    raises salaries) and a card names the move (*Designation: Engineer → Senior Engineer*) when the two titles differ.
    `SalaryChangeHistory.change_type` is only a column and filter of the server's report; no web or app screen lists the history.
  - **Payroll group filter** (`8ba143bc1`, `1b693e4a`). The Disbursement run page's *To Pay* and *Paid* filters gained a **Payroll Group** dropdown
    (`payroll-groups/options/?company_id=` → `{id, name, employee_ids}`, shown only when the company has an active group; `records/` takes
    `payroll_group_id`, comma-separated — the app sends one). A screen filter only: the tab counts stay the whole run's. Loaded once per visit and
    non-fatal (a failure just leaves the filter out).
  - **Payroll Groups** — its own screen, built in a second pass on 2026-11-24 (*Payroll Groups* section below), and the group filter on the **Payroll
    Run records sheet** (client-side on the member ids of `options/`, a **Filter** sheet that now holds the location *and* the groups).
  - **Emergency bulk create** (*Record Several Requests*), the **open-records banner** on Salary Advance Management and the **Emergency Payout
    Reports** page — see *Emergency bulk create, banner and reports* below.
  **Third pass (2026-11-25) — the rest that applies to the app:**
  - **Emergency banners on payroll pages:** the Disbursement **run page** shows the run-scoped banner (`for-run/`, the same
    `PayrollEmergencyBanner` as the Payroll Run pages) on its Overview and To Pay tabs and badges the people with an open request
    (*Emergency request*; `PayrollDisbursementDetailsProvider.emergency` / `hasEmergencyRequest`, re-read with every run fetch, silent on a
    refusal); the Disbursement **list** shows `EmergencyOpenRecordsBanner(focus: payroll)`.
  - **Pay window** for emergency records paid from payroll and for conversions — *The single pay window* below.
  - **Mess fooding collections** (`83e3ff6b8`, `8ab15d94`): the collection form's employee lookup sends the header's `pay_period_id`, so people
    who left during it are offered. The bulk template's reference sheet (`f4722e73`) is server-side.
  - **R2 media storage** (`aade21ef`, `2aa517f03`): in production a file URL is a **signed link** (expires in an hour). Such a link
    (`BackendConfig.isPresignedUrl`, `X-Amz-Signature`) gets **no `Authorization` header** — the auth interceptor skips it, which matters for
    `DownloadManager` opening documents — and **no cache-buster** (`ProfileProvider.freshPictureUrl`). Never add a query parameter or header
    to a media URL.
  **Seen, nothing to build:** the **payroll top-sheet lock** (`1b693e4a`, migration `0140` — the cash / bank split is frozen at approval, server
  side); **cheques no longer send a cost centre** and ERP-API `ce71c61a` splits the bank side per cost centre (the app only ever sent null);
  the **same-period advances** rule (the form shows the server's message); ERP-API's own R2 move (`ba3525be` / `dc390316`) and HRM's
  `e36023d3`; the leave request **notification text** (`882e8fa6`).
  Tests (first pass; the second pass's are under *Payroll Groups* and *Emergency bulk create, banner and reports*): model tests for the creation state (`cap`, `adopt_advance`, `suggested_from`, `overCapBy`), the record's over-cap fields and the
  conversion (list `isDisbursable`, `SalaryAdvanceConvertResult`); widget tests for the over-cap confirmation (create sends
  `acknowledge_over_cap`, edit returns it), the Convert action and banner (and its permission), a promotion that keeps the salary / must change the
  designation, and the Payroll Group filter (`payroll_group_id` sent, no filter without groups). Existing tests that asserted the old behaviour
  (amount held to the maximum, *Raise & Submit*, an advance "awaiting approval" after raising) were rewritten. The fakes
  (`FakeEmergencyAdvanceRepository.create/update`, `FakePayrollDisbursementRepository.fetchRecords/fetchPayrollGroups`) take the new parameters.
  Pre-existing failures unchanged (`emergency_advance_headroom_card_test` "projected payslip", `employee_id_settings` sample ID). Not exercised
  against a live backend — shapes from the serializers, the state module and the web components.

- **Web / backend changes of 2026-11-24 and where they landed** (HRM-SITE `626fda240`, HRM-API `5d7142b1`, both *fix: disbursement page*;
  built 2026-11-25):
  - **Vouchers on the Paid tab:** `records/` rows carry `vouchers` (one per payment batch, oldest first, reversed payments left out; `[]`
    while unpaid). `PayrollDisbursementRecord.vouchers` reuses `SalaryAdvanceVoucher`; `PayrollRecordCard(showVouchers:, onOpenVoucher:)`
    draws a `SalaryAdvanceVoucherLink` per voucher, which opens `AppRoutes.accountingVoucherDetails` by journal entry id. The Payments and
    Vouchers tabs still show numbers as plain text.
  - **No future payment date:** the pay form's date picker stops at today and `PayrollBatchController.blockingReason` refuses a later date
    (a cheque's own date may still be later — post-dated). It covers the batch form and the single pay window, as the web's one modal does.
    The server checks only `payroll/disbursement/<run>/disburse/`; `resolve/payroll/` and `convert-to-salary-payment/` do not.

### The single pay window (`lib/screens/payroll/modals/payroll_single_pay_modal.dart`)

`PayrollSinglePayModal` pays **one** salary a fixed amount: an emergency record paid from payroll and an advance converted to a salary
payment (the web opens its disbursement window with the one employee locked). It reuses `PayrollBatchController` (roster of one,
`allowPartial: false`) and `PayrollPaymentStep(singlePayee: true)` — no bank advice and no cheque scope — seeded from the company's
disbursement settings, with its own ERP pickers over **`PayrollDisbursementRepository`** (so the sheet needs only that repository provided).
`onSubmit` gets `buildPayload()` **without `employee_ids` / `amounts`** — who and how much are the server's — and returns whether it went
through; a refusal keeps the sheet open. Not offered: attaching a bank advice (the run's pay form does that). A widget test of a page that
opens it must provide a `FakePayrollDisbursementRepository`.

**The locked batch** (`payroll_locked_batch_pay_modal.dart`, `PayrollLockedBatchPayModal`, 2026-12-14) is the same idea for **several** salaries
of one run chosen elsewhere: `PayrollBatchController(lockSelection: true, initialSelection:, initialAmounts:)` drops the Employees step, leaving
Amounts → Payment → Exceptions → Review. It shares `PayrollBatchStepRail` and `payrollAmountsSlivers` (`payroll_disbursement_amounts_step.dart`)
with the run's pay window, the pickers (`PayrollPayPickers`) with the single one, and passes `PayrollPaymentStep(hideAdvice: true)` (no advice
to attach, only the typed Bank Advice Reference). Its
`onSubmit` payload has an amount for **every** employee, unlike `buildPayload()`; see the Emergency Advance 2026-12-14 update for why.

### Payroll Groups (`lib/screens/payroll/payroll_group_screen.dart`)

Feature key `payroll-group` = `PermissionFeature.payrollGroup`, group `payroll` (sidebar priority 9, route `AppRoutes.payrollGroup`
`/payroll/payroll-groups`, `resolveRoute` case added). Built 2026-11-24 from `service_payroll/views/salary/payroll_group.py`,
`utils/utils_payroll_group/utils_payroll_group.py` and the web's `payroll/payroll-groups/` page, form modal and API. A **group** is a named set of
employees ("Operators", "Drivers") that the Payroll Run records sheet and the Disbursement To Pay / Paid lists can be **filtered** by — a working aid;
nothing in calculation, accounting, reports or exports reads it. **One group per employee.**

**Files:** `models/payroll/payroll_group_models.dart` (`PayrollGroupCompany`, `PayrollGroupModel` + `PayrollGroupMember`, the list response,
`PayrollGroupEmployeeOption`, `PayrollGroupConflict`, `PayrollGroupFormData`, the history data), `repositories/payrollRepositories/payroll_group_repository.dart`
(+ `PayrollGroupConflictException`), `providers/payrollProviders/payroll_group_provider.dart` (list) and `payroll_group_form_provider.dart` (the form
sheet's own), `screens/payroll/payroll_group_screen.dart` (+ `PayrollGroupListCard`), `screens/payroll/modals/payroll_group_modals.dart`
(`PayrollGroupDetailsModal`, `PayrollGroupFormModal`). Modelled on **Company Department Type** (company-scoped list, no details page): same
company-as-scope drawer, search, pagination, restorable state; plus a **Status** filter (`is_active`).

- **Tap = the members.** The list row carries only `member_count` (`members` is null there), so the read-only sheet fetches `{pk}/` for the people.
  Edit / Delete / History are the card's menu; the FAB holds model history and Create. Search matches the name, the description *and members'
  employee ids*.
- **Create / edit is the sheet's own provider *and* call** (§7's exception — a refusal has to stay next to the form that can answer it).
  `PayrollGroupFormProvider` loads `employees/?company_id=` (a plain, unpaged list: `{id, employee_id, name, location, department, group}`),
  and on an edit `{pk}/` for the members; the picker is the shared **`MultiSelectSearchableDropdown`** (chips; the sheet filters the loaded list by
  name, id, location and department; disabled until an edit's members arrive; a member the list no longer offers stays as a chip).
  The picked ids are **employee primary keys as text** (`id`, not `employee_id`). Create takes `company`; an update never does (a group cannot move).
- **The 409.** A save that would take someone from another group answers **HTTP 409** `{error, code: 'members_in_other_groups', conflicts: [{id,
  employee_id, name, group_id, group}]}` — *not* a 400. The repository turns it into `PayrollGroupConflictException`; the provider keeps the list
  in `conflicts`, the sheet shows an orange card ("N employees are already in another group …"), the button becomes **Move N & Save** and the next
  `save` sends `move_existing: true`. Changing who is picked forgets the conflicts (the list of who moves would be stale). Options already in
  another group carry an *In <group>* chip, and a line under the field counts the picked ones.
- **Permissions.** `view` for the list and `{pk}/`, `create` / `update` for `employees/`, `delete`, `audit-view`, `audit-view-model`. The **`options/`**
  endpoint (the filters' source) is readable with `payroll-group`, `payroll-run-management` *or* `payroll-disbursement`, so the filters work for
  people who cannot manage groups.
- **The filters** (the second half of this feature): *Disbursement* To Pay / Paid send `payroll_group_id` (one id); the *Payroll Run records sheet*
  filters its loaded rows by the group's `employee_ids` against the row's `employeeId` (the `employee_id_display`, else `employee` — what the web
  uses). `PayrollGroupOption` therefore keeps `employeeIds`. Both are loaded once per visit, **non-fatal** (a failure leaves the filter out), and shown
  only when the company has an active group. On the sheet the filter button now reads **Filter** with a badge counting the location and each picked group;
  `canFilter` = more than one location *or* any group. Groups combine as "any of".
- **Tests:** `test/models/payroll_group_models_test.dart`, `test/providers/payroll_group_providers_test.dart` (the form provider: loads, picks,
  conflict then move, company change drops the picks, edit starts from the members), `test/widgets/payroll_group_screen_test.dart`
  (list, permissions, members sheet, delete, create, search, the conflict flow, a refusal, edit), `test/helpers/payroll_group_fixtures.dart`
  (`FakePayrollGroupRepository`), plus the sheet-filter group in `payroll_run_records_screens_test.dart` and the Disbursement group-filter tests.
  A widget test must `pump()` after `enterText` before tapping a button that the typed text enables, and the FAB is an `ExpandableFab` (expand it first).

### Emergency bulk create, banner and reports (`lib/screens/salaryAdvance/`)

Built 2026-11-24 with the payroll groups, from `bulk_create` / `for_run` in `utils_emergency_advance_payout/emergency_advance_payout.py`, the web's
`BulkEmergencyForm.jsx`, `EmergencyOpenRecordsBanner.jsx` and `emergency-advance-payouts/reports/page.jsx`.

- **Record Several Requests** (FAB item on the emergency list, with `create`, tooltip `Record Several Requests`). `EmergencyAdvanceBulkModal` owns an
  `EmergencyAdvanceBulkProvider`: one **company** (the list's), one shared **reason**, and up to 200 **lines** (employee, pay period, optional amount and
  remarks). The employee list is the company's, shared by every line (paged, server-searched); each line owns the employee's **pay-period list**
  (`scope=create`, so only periods a record can still be raised against). **Two steps:** *Check Requests* calls `bulk-create/?preview=true` and shows,
  per line, the route, the predicted maximum, the takeover of an open advance, the recovery period, warnings — or *Cannot be recorded* with the reason;
  *Record N Requests* then saves **all lines or none**. Any edit of who / which period / how much makes the check stale (remarks and the over-cap
  confirmation do not — they answer the check). Recording needs: a check, no blocked line, **every over-cap line confirmed** (the same
  `EmergencyAdvanceOverCapConfirmation` as the single form, now public) and a reason. One employee + period twice is refused in the sheet before the
  server sees it. Lines are named to the server by **position in the sent list**; a refusal is `400 {error, rows: [{index, employee, pay_period,
  error}]}`, kept in `ApiException.details` and mapped back to the lines (`EmergencyAdvanceBulkRowError.byIndexFrom`).
- **Open-records banner** (`EmergencyOpenRecordsBanner`, `utils/emergency_open_records_banner.dart`): the company's `summary/` counts — *to pay from
  payroll* (`payable_now`), *advances to disburse* (`to_disburse`, parsed since this pass), *waiting for an advance* (`needs_advance`) — as an orange card
  above the **Salary Advance Management** list (focus `advance`: leaves the payroll one out) and the **Payroll Disbursement** list (focus
  `payroll`). **Silent**
  without the emergency permission (the summary is refused), while loading, on any failure, or when nothing is open. A chip opens the emergency list
  **on that next step**: `EmergencyAdvancePayoutsArgs(companyId, nextAction)` is the route argument, and the list calls
  `EmergencyAdvancePayoutsProvider.preselect` before its first load (a back-navigation restore wins over it). Run pages use the run-scoped
  `PayrollEmergencyBanner` (`for-run/`) instead.
- **Emergency Payout Reports** (`EmergencyPayoutReportsScreen`, route `/salary-advance/emergency-advance-payout-reports`; app-bar **Reports** icon on
  the emergency list): the Emergency Payout Register (`slug emergency-payout-register`) out of the **salary advance report catalogue**, behind the
  emergency module's own permission (the backend lets either module's permission open the catalogue, the utils and that report). It is the generic
  `ReportCatalogueScreen` with a new **`reportFilter`** (kept on `ReportCatalogueProvider`; groups left empty are dropped) and the generic
  `ReportScreen` — the register's filters (`emergency_statuses`, `emergency_routes`, `emergency_date_bases`, employee, pay period) come from the
  catalogue's utils, so no report-specific UI exists. PDF / Excel use the advance report endpoints.
- **Files:** `providers/salaryAdvanceProviders/emergency_advance_bulk_provider.dart`, `screens/salaryAdvance/modals/emergency_advance_bulk_modal.dart`,
  `screens/salaryAdvance/utils/emergency_open_records_banner.dart`; models `EmergencyAdvanceBulkRow` / `…PreviewRow` / `…Preview` / `…Result` /
  `…RowError`; repository `previewBulkCreate` / `bulkCreate`; `EmergencyPayoutReportsScreen` / `EmergencyPayoutReportScreen` in
  `salary_advance_reports_screen.dart`.
- **Tests:** `test/providers/emergency_advance_bulk_provider_test.dart` (lines, periods per employee, stale check, blocked, over-cap, refusal by row, a
  failed check), `test/widgets/emergency_advance_bulk_screens_test.dart` (the sheet end to end, the banner's counts / focus / link / silence),
  `test/providers/report_catalogue_provider_test.dart` (the filter), list-screen tests (bulk / reports entries, the banner's args start the list on
  its company and next step), bulk models in `emergency_advance_payout_models_test.dart`; `FakeEmergencyAdvanceRepository` gained
  `previewBulkCreate` / `bulkCreate` (`bulkBlockedEmployees`, `bulkCreateError`).

### Bank Advice & Bank Advice Templates (`lib/screens/payroll/`)

Feature key `bank-advice` = `PermissionFeature.bankAdvice`, group `payroll` (sidebar priority 6; the `featurePriorities` entry existed,
the registry constant and the route did not — `resolveRoute` gained a case). Built from `service_payroll/views/payroll/bank_advice.py`,
`utils/bank_advice_templates/*` and the web's `payroll/bank-advice/` (register + `[id]` page) with `components/bank-advice/*`. The spec is
written down in `lib/screens/payroll/bank_advice_api_doc.txt` (there was none).

A **bank advice** is a salary letter to the company's bank ("debit our account, credit these employees"). Its schedule is stored as data and
the PDF is rendered from it on demand, so it is evidence of what payroll calculated. It is *raised from a payroll run*: this page lists, opens,
issues, cancels and deletes, and the **raising** lives elsewhere — the Payroll Run page's *Generate Bank Advice* sheet
(`PayrollRunBankAdviceModal`, see [Payroll Run](#payroll-run-libscreenspayroll)) and, since 2026-11-19, the pay form's **Create bank advice**
(see [Payroll Disbursement](#payroll-disbursement-libscreenspayroll)). A letter may now advise **part** of what somebody is owed, and each
schedule line reports how much of it has been paid under the letter — see *Web / backend changes of 2026-11-15 → 11-18* in the Disbursement
section. (This page's own schedule cards do not show that progress yet; the web's letter page does not either.)

**Permissions are not one feature.** View = `bank-advice` **or** `payroll-run-management` **or** `payroll-disbursement` (a disburser pays
against the letter); update / delete = `bank-advice` or `payroll-run-management`. **Layouts are gated on `payroll-settings`** (they are
configured beside the payroll settings), so the register's Templates icon needs *that* view permission. `BankAdvicePermissions`
(`bank_advice_provider.dart`) checks the lot in one `bulkCheckPermissions` call and is shared by the register and a letter's page. The
company list comes from `payroll/disbursement-settings/utils/` (the web's borrowed source, `payroll-settings`), so a `bank-advice`-only user
gets a 403 — the register then lists without a company rather than locking them out of their own register.

**Layout:**
- **Register** (`BankAdviceScreen`): a plain list (not paginated — the endpoint returns an array): search by reference (debounced, server-side)
  + filter icon with a count badge → end drawer with company, status and a date range; a Templates icon in the app bar when permitted; a
  footnote that letters are raised from the run. A card shows reference, status chip, date, people, amount, bank, locations, period · run.
- **Letter** (`BankAdviceDetailsScreen`, own route-scoped `BankAdviceDetailsProvider`): two tabs — **Details** (the Advice card, the Payroll
  card with *Open Payroll Run* and *Open in Disbursement*, the Total card with the amount in words, notes) and **Schedule** (one
  card per employee; a row with no account number is marked in red, the page warns above the tabs). App-bar actions: Open letter (PDF),
  Mark as issued (draft), Cancel (not yet paid), Delete (draft only) — each of the last three asks first; issuing toasts the server's warnings.
  The schedule is read-only on purpose. Payroll Disbursement's Bank Advices tab now opens this page (its placeholder was replaced).
- **Layouts** (`BankAdviceTemplatesScreen`): the application-template card list (`TemplateListCard`), company in an end drawer, New FAB, menu
  (Sample PDF, Make default, Duplicate, Delete). Delete is refused by the server while issued letters are printed from the layout — the
  message is shown as it comes; the dialog says "deactivate it instead".

**The editor is shared with the application templates — this is the reference for reusing a document editor.** What was extracted from
the Loan / Salary Advance / Early Payout editor, none of it changing what those screens do:
- `TemplateEditorBase` (`providers/applicationTemplateProviders/`) — the draft (name, description, active, accent, font size, ordered
  blocks, one expanded), the server-resolved preview (debounced, token-guarded, kept by block id), dirty tracking and save. A document
  subclasses it and supplies only: `isNew`, `noun`, `savedName`, `defaultAccentHex`, `blockDefaults`, `isBlockAddable`,
  `buildPreviewPayload` / `buildSavePayload`, `requestPreview`, `persist`, `openSamplePdf`, and seeds itself in its constructor body with
  `seedMeta` then `seedBlocks`. `TemplateEditorProvider` (application) and `BankAdviceTemplateEditorProvider` are the two subclasses.
- `TemplateEditorView` (`screens/applicationTemplates/template_editor_view.dart`) — the split view, sheet snapping, keyboard lift,
  discard guard, app bar. It reads the draft from a `ChangeNotifierProvider<TemplateEditorBase>` (declare the provider with that type) and
  draws the document through a **`TemplateEditorSpec`**: block label / icon / collapsed summary, the block option form, the preview paper,
  the Template-tab switches and a few strings. Each document's route widget (`ApplicationTemplateEditorScreen`,
  `BankAdviceTemplateEditorScreen`) builds its provider and spec — the only per-document code a new document needs.
- Shared pieces made public for the purpose: `TemplateTextField` (text with the placeholder menu), `TemplateNumberStepper`,
  `TemplatePaperFrame` + `PaperProse` / `PaperSectionHeading` / `PaperCell` / `PaperPendingBlock` (the A4 sheet and its building blocks,
  `template_paper_widgets.dart`), `TemplateListCard`, `TemplateCatalogue` (gained `scheduleColumns` and `blockSchema`), `DraftBlock`
  (takes the defaults to seed from).
- What bank advice supplies: `BankAdviceBlockForm` (mirrors `blocks.py`; the schedule's columns are an **ordered** list with Move / Remove /
  Add, placeholders offered only on the fields the backend accepts), `BankAdvicePreviewPaper` (schedule tables with the server's column
  weights, per-location sub-tables, totals under the amount column, the signature block), and the Template tab's *Draw a letterhead*
  switch (off by default) and *Number format* control.
- Facts worth knowing: `subject`, `ref_date`, `recipient`… exist in both documents **with different fields**, which is why the defaults are
  a per-document map and a new block is seeded from the catalogue's own `block_schema`. There is no letterhead *block* and no logo switch —
  only the whole-document `show_letterhead`, and the preview never draws it (the header band is PDF chrome). Changing the number format
  asks the server again (it changes every figure); the letterhead, accent and font size do not. An empty block list previews the built-in
  letter, so the editor does not call the server for it.

**Files:** `models/payroll/bank_advice_models.dart`; `repositories/payrollRepositories/bank_advice_repository.dart` (registered in `main.dart`
with the `DownloadManager`; one repository for letters *and* layouts, as the web's `bankAdviceApi`); providers `BankAdviceProvider` (register,
app-wide), `BankAdviceDetailsProvider`, `BankAdviceTemplatesProvider` and `BankAdviceTemplateEditorProvider` (all scoped to their screen);
screens `bank_advice_screen.dart`, `bank_advice_details_screen.dart`, `bank_advice_templates_screen.dart`,
`bank_advice_template_editor_screen.dart`, `utils/bank_advice_{widgets,block_meta,block_form,preview_paper}.dart`. Routes: `bankAdvice`,
`bankAdviceDetails` (letter id), `bankAdviceTemplates`, `bankAdviceTemplateEditor` (`BankAdviceTemplateEditorArgs`).
Tests: `test/helpers/bank_advice_fixtures.dart` (a fake repository that filters and records, `FeatureGatedPermissions` — the stock fake can
only deny by *action*, this one by *feature*), `test/models/bank_advice_models_test.dart`, `test/providers/bank_advice_providers_test.dart`,
`test/widgets/bank_advice_{screens,template_editor,preview_paper}_test.dart`.

- **Test traps met here:** a toast is on screen only after ~600 ms of frames (`for 6: pump(100ms)`), a single `pump()` finds nothing;
  `TitleValueText` is one rich string (`'Amount: 120,000.00'`, so `textContaining(findRichText: true)`); the letter's Details tab is a lazy
  `ListView`, so the Total card at its foot needs `scrollUntilVisible`; "S/L" appears in both the column list and the paper's header, so
  `findsWidgets`.
- Not exercised against a live backend (shapes from the serializers, the renderer and the web). Looked at as rendered images (register,
  letter, schedule, layouts, editor blocks / schedule form / Template tab).

### Tax Management — Tax Summary, Tax Brackets & Manual Tax (`lib/screens/payroll/`)

Feature keys `tax-management` (the hub; `PermissionFeature.taxManagement`, sidebar priority 8, both already registered — `resolveRoute` gained a
`tax-management` case) plus one per list: `tax-summary` (`taxSummary`), `tax-brackets` (`taxBrackets`), `manual-tax` (`manualTax`) — the last two
registry entries are new. Built from `service_payroll/urls.py` (`tax/`, `tax-brackets/`, `manual-tax/`), `views/tax/tax_viewset.py`,
`views/tax_bracket/`, `views/tax_manual/`, `utils/_utils_tax/` and the web's `payroll/tax-management/` (three tabs). Spec written to
`lib/screens/payroll/tax_management_api_doc.txt` (none existed).

**Layout (the user's brief, not the web's):** no tabs. `TaxManagementScreen` is a hub of three `PayrollSettingsNavTile`s, each opening its own
routed list (`/payroll/tax-management/tax-summary|tax-brackets|manual-tax`, back arrow returns to the hub, `AppShell(currentRoute:
AppRoutes.taxManagement)` so the sidebar keeps the hub lit). The hub is gated on `tax-management`; **each tile on its own list's `view`**, as the web's
tabs are (`TaxManagementProvider` reads all four in one bulk check). A user with the hub but no list gets "Nothing to Open", not the no-permission view.

**Files:** `models/payroll/{tax_common,tax_summary,tax_bracket,manual_tax}_models.dart`; `repositories/payrollRepositories/{tax_summary,tax_bracket,manual_tax}_repository.dart`;
providers `TaxManagementProvider` (permissions only), `TaxSummaryProvider`, `TaxBracketProvider`, `ManualTaxProvider` (all app-wide); `screens/payroll/{tax_management,tax_summary,tax_brackets,manual_tax}_screen.dart`
(+ `TaxPayrollRunCard`, `TaxBracketListCard`, `ManualTaxListCard`), `modals/{tax_summary,tax_bracket,manual_tax}_modals.dart`, `utils/tax_utils.dart`
(formatters, `TaxDateField`, `TaxTotalTile`, `TaxExportButton`). Tests: `test/helpers/tax_management_fixtures.dart` (three fake repositories),
`test/{models,repositories,providers,widgets}/tax_management_*`.

- **Brackets and Manual Tax are the [Salary Grades](#salary-grades-libscreenssalary) shape:** the details endpoint answers the very same serializer as
  `fetch-all/`, so there is no details page — tap opens a read-only sheet, edit / delete / history are the card's menu, newest first, so create and
  update both go back to page 1 / stay put as there. `PATCH tax-brackets/{pk}/update/` is **not partial** (the view's serializer wants every field) and
  skips its overlap check without `company`, so the form sends the whole record, company included, as the web does. Manual Tax's update takes only
  `amount` (a different employee is a new record; the form shows company and employee read-only) and its create refuses a second record for the same
  employee — the backend's message is toasted. Gender is `male` / `female` only, as the web (the model also accepts `other` / `prefer_not_to_say`; a bracket
  already holding one keeps it in the form).
- **Manual Tax's four pickers** (location, department, designation, employee) are server-searched `PagedOptionList`s loaded together in **one** utils call;
  a location empties and reloads the department and employee lists, a department only the employee list (the backend's own narrowing — designation is never
  narrowed). The create form has a fifth list of its own (`formEmployeeOptions`, the company's employees, not narrowed by the filters), loaded as the sheet
  opens. The employee's **code** is the id the API takes and returns (`employee: "EMP-001"`).
- **Tax Summary is read-only plus downloads.** The list is the company's payroll runs (`tax/fetch-all/`: location, fiscal start / end, search). A card (or its
  menu) opens the run's summary sheet → "View Employees with Tax" → tap an employee → their calculation, each sheet on top of the last so Back is free. Three
  report slices (`runSummary`, `employeesWithTax`, `employeeDetails`, plus `fiscalSummary`) live in the one provider with a token each, so a slow answer for a
  sheet that was left or reopened is dropped. The app-bar insights icon opens the fiscal-year summary for the drawer's date range (it asks for both dates first).
  **Not carried over from the web:** its Payroll Run and Employee *filters*, which only exist there to show a run / employee's detail inline instead of the
  table — the app reaches the same views by tapping.
- **The progressive-tax bracket table is parsed out of a Python `repr`.** The PROGRESSIVE TAX line's `description` is `…\nTotal breakdown : [{'bracket_name': …,
  'min_amount': Decimal('0.00'), 'max_amount': None, …}]`; `parseTaxBracketBreakdown` rewrites `Decimal('…')` / `None` / `True` / single quotes to JSON and
  answers `null` (table left out, the step itself still shows) when it cannot — e.g. a bracket name containing a quote.
- **Backend defects found while reading (none fixed here — the backend is read-only for this project):**
  1. `TaxSummaryUtils.fiscal_year_summary` has `return data` **inside** its `for payroll_run` loop: `payroll_runs` carries at most the first run (the
     totals above it are right), and the whole body is `null` when no run falls in the range. The model reads the list as sent and `payroll_runs_count` as the
     truth; the sheet says "showing 1 of N"; an empty body is an all-zero summary.
  2. `export_payroll_run_summary` calls `self.payroll_run_summary(self.request, pk)` and `export_employee_tax_details` calls `self.employee_tax_details(self.request)`
     — both methods take no request, so **those two exports raise a `TypeError` (500) for everyone, web included**. Only the fiscal-year export can work today.
     The app builds all three against what the code *intends* and will work once those calls are fixed.
  3. All three exports require **`company_id`** (the web never sends it, so they fail there too); the run export reads `include_employees` (the web sends
     `with_employees`, which is ignored). The app sends `company_id` and `include_employees`.
- **Exports:** `export` = PDF, `excel_export` = Excel (each format offered only when held; the button is absent when neither is). A run's menu adds "with employees"
  variants. Downloads go through `DownloadManager.downloadToDownloads` (`TaxExportFormat`: `pdf` / `excel`, `.pdf` / `.xlsx`); one export runs at a time
  (`exportingKey` drives the spinner).
- **Test traps met here:** `TitleValueText` is one rich string (`'Range: ৳0.00 – ৳350,000.00'`, `findRichText: true`); the hub needs a
  *feature*-gated permissions fake (`FeatureGatedPermissions` from the bank-advice fixtures); an empty history is `empty`, not `loaded`, so it is not cached
  by `fetchHistoryById`; the permission-dependent provider tests (exports) run the real `checkActionPermissions` through a `Builder` context instead of a test hook.
- Not exercised against a live backend (shapes from the serializers, the views and the web). Looked at as rendered images (hub, three lists, bracket form,
  manual-tax filters, run summary, employee list, employee calculation with the bracket table). The splash destination was **not** switched.

### Pay Period (`lib/screens/payroll/`)

Feature key `pay-period` = `PermissionFeature.payPeriod`, group `payroll` (sidebar priority 2; the registry and `featurePriorities` entries existed, the
route did not — `resolveRoute` gained a case). Built from `service_payroll/views/payroll/pay_period.py`, `utils/utils_payroll/utils_payperiod.py`,
`reports/dashboard/{views,pay_period}.py` and the web's `payroll/pay-period/` (the list `page.jsx` and the `[id]/page.jsx` dashboard). **No API doc `.txt`
existed.** The `dashboard/` route is not on the viewset: the reports package registers it (`pay_period_dashboard_routes`) under the same `pay-periods/`
prefix, and the local `HRM-API` checkout was a feature branch — read it from `git show origin/production:…`.

**Layout (the user's brief, not the web's):**
- **Details page** (`PayPeriodDetailsScreen`): three tabs named **Overview**, **Runs**, **Disbursements** (the web says "Runs (n)" and "Disbursement"). The
  web's **KPI strip is inside the Overview**, above every chart and list: period card → six `AnalyticsKpiTile`s (Employees, Gross Pay, Deductions, Net Pay,
  Disbursed, Arrears Raised) → net pay by run status (donut) → Needs Attention → net pay by location / department (bars) → Earnings → Deductions → the two
  recovery tiles. The tab bar scrolls (`isScrollable`): "Disbursements" does not fit a third of a narrow phone.
- The web's **Create Payroll Run** button is an app-bar icon (shown with `create`, as the web does) that opens `PayrollRunFormModal` preset to the period and then
  the new run's page; tapping a run on the Runs tab opens it ([Payroll Run](#payroll-run-libscreenspayroll)).
- **List** (`PayPeriodScreen`): a card **opens the period's page** (the web's row click). The card menu holds **View** (a quick-look sheet — the web's View
  modal — fed by `fetch-pay-period/`, so it alone shows the processed / finalized dates), Edit, Delete (only while the row's `can_delete` is true *and* `delete`
  is held) and History. A long-press, or the app bar's "Bulk Status Update", starts selection mode ([§7](#list-screen-with-selection-mode-bulk-actions));
  the FAB offers model history, **Generate Pay Periods** and Create.

**Files:** `models/payroll/pay_period_models.dart`; `repositories/payrollRepositories/pay_period_repository.dart`; providers `PayPeriodProvider`
(`SelectionModeMixin<int>`, app-wide) and `PayPeriodDetailsProvider` (**route-scoped** — the screen creates it); `screens/payroll/pay_period_screen.dart`
(+ `PayPeriodListCard`), `pay_period_details_screen.dart`, `pay_period_overview_tab.dart`, `pay_period_dashboard_tabs.dart` (Runs + Disbursements),
`modals/pay_period_modals.dart` (form, generate, bulk status, quick view), `utils/pay_period_utils.dart`. Tests: `test/helpers/pay_period_fixtures.dart` (a fake
repository + dashboard JSON builder), `test/{models,providers,widgets}/pay_period_*`.

- **Selection is per page and every row is selectable.** The server decides which status changes it accepts, so there is no eligibility rule; a page change drops
  ticks that are no longer on screen (`_pruneSelection`, as Bonus Records), a company change ends selection mode. `PATCH bulk-status-update/` is one transaction,
  so a refusal changes nothing and the selection is kept for a retry.
- **The details endpoint has no `days_count`** (only the list serializer does), so the web's View modal prints "—" for it forever; the app computes it from the dates
  (`PayPeriodDetail.daysCount`, both ends included). `payroll_processed_date` / `payroll_finalized_date` are timestamps: `payPeriodDate` shows them on the viewer's
  calendar day.
- **Generate Periods** (`POST generate-periods/ {company_id, start_date, periods_count}`) builds consecutive periods whose **length follows the company's payroll
  frequency** (weekly, bi-weekly, monthly…; the web's "monthly" helper text is wrong) and needs the company's Payroll Settings. It **silently skips** any period that
  would overlap an existing one and still answers 201, so creating none is a *warning* toast, not an error. The 1 – 60 limit is the web's, not the server's.
- **Forms validate what the server will refuse:** end ≥ start and payment ≥ end (the web checks only the first); a **finalized** period's status is locked with a note
  (the server refuses any other value); the update is a full `PUT`, company included. Overlap with another period can only be judged by the server.
- **Dashboard figures** arrive as strings; `gross_pay` is the server's `x and _money(x)`, so it can be a bare `0`, and `disbursement_rate` is `null` until something is
  calculated ("—"). A **cancelled run's records are left out of every total** but the run still shows in the Runs list and the donut (a slice of its own), as the web.
  A failed *refresh* keeps the page on screen and toasts; only a failed first load is the error view.
- **Reused, not rebuilt:** `TaxDateField` (named for its origin, it is the app's date-picker field; it lives in `tax_utils.dart`), `PayrollListMessage`
  (`payroll_disbursement_widgets.dart`) and `showPayrollNavigationPlaceholder` (`payroll_disbursement_actions.dart`).
- **Test traps met here:** the test font makes the shared `SelectionModeBar` and chart legend overflow at 420px, so `_pump` ignores overflow reports (and only those, the
  idiom of the Bonus and Disbursement tests); a date picker is driven by tapping the field, the day number and `OK` (it opens on today's month, so assert against
  `DateTime.now()`); "Pay Period" is on the details page twice (app bar title and the period card's caption).
- Not exercised against a live backend (shapes from the serializers, the dashboard builder and the web). Looked at as rendered images (list, selection mode, card menu,
  the Overview from top to bottom, Runs, Disbursements, the edit form of a finalized period). The splash destination was **not** switched.

### Payroll Run (`lib/screens/payroll/`)

Feature key `payroll-run-management`, group `payroll`; `resolveRoute` gained the `payroll-run-management` case, routes `AppRoutes.payrollRun` and
`AppRoutes.payrollRunDetails` (argument: the run id). Built from the web's `payroll/payroll-run-management/` and the backend read from
`git show origin/production:…` (the local checkout lags). Scope of the first pass: the **list, the details page and every modal under them**.
**Payroll Records** is its own section below ([Payroll Run Records](#payroll-run-records)); the app-bar "Payroll Record" action opens it.

**Layout (the user's brief, not the web's):**
- **Details page** (`PayrollRunDetailsScreen`): four scrollable tabs **Overview**, **Accounting**, **Bank Advices**, **Employees & Exceptions**. Everything the web
  shows *above* its tabs lives in the Overview (warnings, lifecycle stepper, pay flow, disbursement, KPI tiles, run profile, money insights). **Edit, Delete and
  Audit History are the Overview's `ExpandableFab`**; every other action is an app-bar action (Signatories, Payroll Record, Calculate / Recalculate, Finalize,
  Disburse, Export PDF / Excel — over three they fold into "More actions").
- **List** (`PayrollRunScreen`): search + a filter drawer (company, status, date range), a pipeline strip and a cost-centre icon in the app bar, a menu with
  **Simulate** and **Export by Pay Period**, FAB = model history + Create. A card's menu: View, Disburse, Delete, History.

**Files:** `models/payroll/payroll_run_models.dart`, `payroll_run_simulation_models.dart`, `payroll_cost_center_models.dart`; repositories
`payroll_run_repository.dart` and `payroll_cost_center_repository.dart` (`BackendSource.erp`); providers `PayrollRunProvider` (app-wide),
`PayrollRunDetailsProvider` (**route-scoped**; polls every 3 s while the run is PROCESSING, `pollInterval` is injectable), `payroll_run_form_providers.dart`
(the include / exclude employee scope shared by create and Calculate), `PayrollCostCenterProvider`, `BankAdviceGenerateProvider`; screens
`payroll_run_screen.dart`, `payroll_run_details_screen.dart`, `payroll_run_overview_tab.dart`, `payroll_run_detail_tabs.dart`; `modals/payroll_run_*.dart`
(form, employee picker, calculate + recovery preview, simulation + result, export, bank-advice generate) and `payroll_cost_center_modal.dart`;
`utils/payroll_run_utils.dart`, `payroll_run_widgets.dart`. Tests: `test/helpers/payroll_run_fixtures.dart`, `test/{models,providers,widgets}/payroll_run_*`.

- **Permissions are not one feature.** Paying is `payroll-run-management` **or** `payroll-disbursement` (OR across both); raising a letter needs `bank-advice` create;
  Calculate needs `calculate`, Finalize and *retry vouchers* need `finalize`, simulations need `simulate` (`PermissionAction.simulate` was added), the recovery
  preview needs `create`. `payroll-employees/` is gated on `mark-as-pay`.
- **Calculate options are sent only when they apply:** `PayrollRunCalculationOptions.toJson` sends the loan skips only when loans are included, and the rebate
  list only when the override is on. The server **refuses Finalize** when cost-centre coverage fails, so the page shows the coverage alert first.
- **ERP readiness fails open** (`erp-accounting-status/`): an unreachable ERP shows a note, it does not lock the run. Cost-centre endpoints read with
  `company_reference_id` but write with the ERP uuid.
- **Simulations are rolled back server-side**, so the result sheet says nothing was saved; `buildPayrollComponentBreakdown` and `payrollOrderWithinFamily` order the
  earning / deduction rows as the web does.
- **Other features' placeholders were replaced:** Payroll Disbursement's run link, the Pay Period Runs tab and its Create button, and Bank Advice's *Open Payroll
  Run* now navigate; `PayrollLinkedDocumentsCard` and `PayrollLedgerVouchersCard` (retry) were made public for the Accounting tab.
- **Test traps met here:** a real `Future.delayed` inside a widget test's fake clock hangs the provider tests (use a microtask `_flush()`); dialogs hold a second
  `ElevatedButton` (take `.last`); amounts inside rich text need `find.textContaining(…, findRichText: true)`; the KPI tiles overflow at 420 px with the test font.
- **The generate-advice sheet is also opened from the pay form** (2026-11-19): `PayrollRunBankAdviceModal` takes `initialSelection`, `amounts` and `offerIssue`,
  and pops the `BankAdviceGenerated` it raised (the run page treats any non-null result as "raised" and re-reads its advices). It now opens with flagged
  people shown and every location expanded. Details in the Disbursement section's *Web / backend changes of 2026-11-15 → 11-18*.
- Not exercised against a live backend. The splash destination was **not** switched.
- **Export sheet: designations and payroll groups pre-tick the Payroll Report's employees** (synced 2026-12-03, web `b123f3ba7` /
  `aab00970b`). `PayrollRunExportModal` (basic Payroll Report only) now has, between Locations and Employees, a **Designations** multi-select
  (the ticked locations' designations, sorted, with head counts; "No Designation" for blanks; all ticked by default, the sheet remembers the
  *un*ticked) and, only when the company has any, a **Payroll Groups** multi-select (`payroll-groups/options/`, via
  `PayrollRunRepository.fetchPayrollGroups`; none picked = everyone, picked = only their members; disabled until a location is picked). A hand
  tick in Employees is an **override** that wins over both filters and is cleared when either filter changes. The rules are pure functions in
  `screens/payroll/utils/payroll_export_selection.dart` (tests: `test/models/payroll_export_selection_test.dart`). Nothing new goes to the
  server: the report still receives only `employee_ids` / `exclude_employee_ids` (the shorter list), now computed as "listed minus ticked".
  A groups load failure just hides that field.

### Payroll Run Records

`AppRoutes.payrollRunRecords` (argument: the run id), opened from the run page's "Payroll Record" app-bar action. Web: `payroll-run-management/[id]/records`
(tabs **Summary** and **Payroll Spreadsheet View**). Backend: `payroll-records/` (`fetch-all/?payroll_run_id=` whole run, `update/` PATCH whole rows,
`{id}/delete/`, `recalculate/`, job-based `bulk/…`) and `payroll-runs/{id}/run-summary|addable-employees|add-employees/`.

**Layout (the user's brief):**
- **Records page** (`PayrollRunRecordsScreen`): two `PayrollSettingsNavTile`s — *Summary* and *Payroll Spreadsheet View* — with the Sync Issues banner underneath
  (`PayrollSyncIssuesBanner`, shared with the Overview tab). It owns a route-scoped `PayrollRunDetailsProvider` and hands it to the sheet through
  `ChangeNotifierProvider.value` (the sheet is a plain `MaterialPageRoute`, so it can see it).
- **Summary** (`PayrollRunSummaryScreen`): the run export's page one — per table a pinned label column beside location columns that scroll sideways.
- **Sheet** (`PayrollRunSheetScreen`): a `NestedScrollView` with a floating, snapping `CustomSliverAppBar` (collapses on swipe up, back on swipe down), **undo / redo**
  as icon buttons, **search** as the bar's bottom, and **Columns, Add Employees, Bulk Update, Upload History, Export, Disbursement** in the more menu. The
  **breakdown** is a `DraggableScrollableSheet` bar at the bottom (title + chevron) that pulls up to the five headline tiles, *Component Breakdown* (the
  simulation's `PayrollComponentBreakdownSheet`, fed `PayrollSheetRecord.toSimulation()`) and the where-the-money-went sections.

**The canvas (`utils/payroll_sheet_grid.dart`):** a hand-built, two-way virtualized grid, not a table widget. One vertical `ListView.builder(primary: true)` (so the
page's `NestedScrollView` drives the app bar) inside one horizontal `SingleChildScrollView`; each row is a `Stack` that builds only the cells in the viewport.
**Frozen columns are not a second list:** a frozen cell is `Positioned(left: horizontalOffset + its own left)`, painted after the scrolling cells. The **S/N is always
frozen** (the Excel row header); other columns can be pinned only above 900 px wide. **Pinch zoom** is a raw `Listener` (two pointers → a scale factor 0.5–2.5 applied to
every size, scroll offsets re-aimed at the focal point) because a `ScaleGestureRecognizer` would fight the scrollables; physics are `NeverScrollable` while two fingers
are down. Tapping an editable cell outlines it (2 px) and opens a `TextField` in it; **leaving the field commits** (`onTapOutside` / Done / focus loss).
Focusing a cell scrolls the outer view, which slides the app bar away — swipe down to bring undo / redo back.

**Edits are server-authoritative.** The web replays the deduction waterfall in the browser; the app does not. `update/` recomputes gross, tax, the waterfall and net and
answers with the row, so the sheet sends the **whole row** (`PayrollSheetRecord.savePayload`: day counts as ints, the stored loan / advance / attendance dicts with
only the typed keys on top, **no gross / net**) and replaces the row with the answer. Rules that fall out of the server:
- the server reads a loan / advance / attendance figure that **equals the stored one as an echo and drops it** — only a changed figure is an instruction;
- so those dicts are built from the row **as the server last answered it** (`savePayload(stored:, typed:)`), never from the row on screen, which still holds
  older figures when an edit is made during a save. A typed unpaid amount followed by a day count or salary edit is dropped (the days re-price it), except
  *Unpaid Days (Not Employed)*;
- an **earned-pay** row edits the penalties and three unpaid amounts (`payrollEditableUnpaid`: *Unpaid Days (Not Employed)*, *Absent Deduction*,
  *Unrecorded Deduction*, in `unpaid_attendance`); a full-salary row copies a typed one into `attendance_deductions`. The server keeps a typed figure
  (its line item's formula ends `(manual)`) until the salary or a day count changes;
- `remaining_amount_after_company_tax_policy` is not read back, so those columns are read-only here (the web lets you type them);
- a changed **Monthly Salary** needs `edit-monthly-salary` on top of `update`; the run must not be APPROVED / PAID.
`PayrollRunSheetProvider` saves **one row at a time**: an edit made while its row is saving goes out right after, a refused save puts the row back (and drops the
edit from undo), undo / redo are cell edits re-sent. Day counts are checked before sending (whole, 0..days in month, present+late+half+leave+absent ≤ working days).

**Disbursement:** a *Disbursed* column (approved runs only) ticks rows — the row's background is tinted. *Disburse Selected* opens the Payroll Disbursement page with
the ticked employees handed over once (`PayrollDisbursementHandoff`, the web's `sessionStorage` key) and `PayrollDisbursementDetailsProvider.preselect` ticks them.

**Location filter:** a filter icon in the search bar (shown only when the rows span more than one location) opens `PayrollRunLocationFilterModal`; the choice narrows
the rows, totals, breakdown and *Select All Unpaid*. **Emergency banner** (`PayrollEmergencyBanner`, shared with the Overview tab) sits on the Records page beside the
Sync Issues banner — both are about the run, not about the figures, so they are not in the breakdown panel.

**The breakdown panel** reaches the screen's bottom edge: the sheet's `SafeArea` is `bottom: false` and the panel takes the inset itself (a `SafeArea` around it left a
gap that showed the sheet's elevation shadow). Its title is a pinned `SliverPersistentHeader` on the sheet's own scroll controller, so dragging and scrolling stay one gesture.

**Export** is two menu items (PDF / Excel, each on its own permission) that open the existing export modal. The run page's app bar passes `overflowThreshold: 0` to
`buildDetailsAppBarActions`, so its actions are always in the menu (Signatories stays an icon).

**Not carried over / judgment calls:** columns hidden or pinned are not remembered between visits (no storage package); no keyboard navigation between cells; the web's
client-side Excel export is replaced by the server's.

### Attendance Records file split

`lib/screens/attendance/` — reference example of the
[§8](#8-screen-file-organization-splitting-large-screens) split. The screen grew to ~4600 lines in
one file, then was broken up into:

| File | Contents | ~lines |
|---|---|---|
| `attendance_records_screen.dart` | `AttendanceRecordsScreen` + `AttendanceRecordCard` + `_CheckColumn` | 1080 |
| `modals/export_report_modals.dart` | generic scaffolding: `ExportReportGenericModal`, `ExportMainModal`, `ExportModalHeader`, `ExportTypeButton`, `IconTitleSubtitleObject`, `ModalNote` + `ModalNoteCard` + `selectedRangeNote()`, `DateSelectionField` | 515 |
| `modals/company_export_modals.dart` | `CompanyExportReportModal` + the 4 company export modals + private `_companyExportActions()` | 577 |
| `modals/employee_report_modals.dart` | `EmployeeReportTypeModal` + daily/period/custom-range employee modals + `_EmployeeReportSheet` + `_PeriodReportBody` + all their private report sub-widgets + `ReadMoreText` | 1454 |
| `modals/attendance_action_modals.dart` | `LockUnlockAttendanceModal` + `SyncBiotimeModal` | 671 |
| `modals/attendance_analytics_modal.dart` | Responsive Attendance Analytics dashboard: KPI tiles, composition/status/trend/ranked charts, coverage, and attention lists | 1080 |
| `utils/attendance_records_utils.dart` | `_attendanceStatusIcons` (private map), `attendanceStatusOrder`, `statusIcon()`, `statusCounts()`, `nameWithCode()` | 58 |
| `widgets/analytics_kpi_tile.dart` | `AnalyticsKpiTile` — shared by the analytics modal and the employee period report | 100 |

- Privates promoted to public **only** for cross-file use: `statusIcon`/`statusCounts`,
  `attendanceStatusOrder`, `nameWithCode`, `AnalyticsKpiTile`, `ModalNoteCard`, `selectedRangeNote`,
  `DateSelectionField`. Everything used within a single new file (`_companyExportActions`,
  `_EmployeeReportSheet`, the analytics section widgets, the report sub-widgets, `_downloadEmployeeReport`, the
  raw status maps, …) kept its `_` prefix.
- Company- and employee-axis modal files both import `export_report_modals.dart` and `utils/*`; they
  do not import each other.
- `app_routes.dart` was untouched — it only ever imported `AttendanceRecordsScreen`, which stayed put.

---

### Role Management (`lib/screens/permissions/`)

Feature key `role-management` for the record; **what a role grants is `role-permissions`** (web: one page, two keys). Built
from the web's `permissions/role-management/` pages and `permissions/components/`, and `HRM-API/manage_permissions/`.

- **Two permission keys, split per action.** List, create, edit, delete: `role-management`. The role page is gated on
  `role-permissions:view`; its tabs on `role-permissions` (`create|update` for the grid, `location-permission` to *add*
  scope, `delete` to *remove* it, `grant-all` / `revoke-all`), members on `employee-role-assign:create`, and the access
  log on `role-permissions|employee-permissions:audit-view-model`. The web gates two of these more loosely and gets 403s.
- **No `role-permissions` sidebar entry** (commented out in `featurePriorities`); `resolveRoute` still maps it to the
  role list, as the web's redirect page does.
- **No details route a role manager may call** (`fetch-role` is restricted): the page reads
  `role/fetch-all/?include_inactive=true` and finds its id. With `page`, the same route answers one page plus `summary`
  totals that ignore the filters (the KPI tiles, which double as filters).
- **Staged edits, applied together** (grid, members, scope): a tab holds a diff, shows `RoleStagedChangesBar`, confirms, then
  writes; `PopScope` on the page asks before discarding. Its back button must call `maybePop()`, since `pop()` skips
  `PopScope`. `PermissionDraft` keeps each cell's starting state, so a search that hides a feature keeps its change.
- **A grid on a phone**: module headings that open onto feature cards with one toggle per available action; the web's column
  toggles are a menu sheet. `permission/matrix/?compact=1` omits unavailable cells. The summary tab reads the same answer.
- **Role page:** tabs Overview, Summary, Permissions, Members, Data Scope. Overview holds the role card, how much of
  the grid it covers and Edit Permissions; Summary lists only what is granted, under a fixed search field, and its FAB
  has history (the usual `AuditHistoryByIdModal`), edit and delete. No refresh button: each tab pulls to refresh. Grant
  all is green, revoke all red.
- **Bulk Operations and Access Change Log are screens**, pushed from the list's app bar menu and shaped like list screens
  (`AppShell`, back arrow, `InfiniteScroll`, own permission check). The log has search, and its action
  dropdown and "Changed By" field are in the end drawer. The operations endpoint has no search or filters.
- **Field changes outside audit history** use `AuditHistoryChangesTable` (`widgets/general/audit_history_timeline_list.dart`).
- **Route-scoped providers** (details, matrix, members, scope) are created by the screen; the repository and the three
  list providers (roles, operations, access log) are in `main.dart`. Sheets are handed the repository.
- **Bulk grant / revoke** always dry-runs first; "every role" needs the server's phrase typed; revoke needs a reason. Each
  run is a restore point; undo answers 409 with `conflicts` when later runs touched the same roles, and `force` overrides.
- **Delete** reads `delete-impact/` first and asks for the role's name when someone would lose access. System roles offer
  neither edit nor delete; system and inactive roles refuse scope changes.
- **`bulk-assign` succeeds with `failures`** (an employee with no login, say) — report them.
- **Backend gap (2026-11-25):** `role/get-model-history/` passes `request` to `audit.utils.get_model_class_history`, whose
  signature no longer takes it (commit `b234988a`), so the model history sheet will show an error until fixed server-side.

**Files:** `models/permissions/`, `repositories/permissionRepositories/role_management_repository.dart`,
`providers/permissionProviders/`, `screens/permissions/`. Tests: `test/{models,providers,widgets}/role_management_*`,
`test/helpers/role_management_fixtures.dart`.

### Employee Permissions (`lib/screens/permissions/employee_*`)

Feature key `employee-permissions`; built from the web's `permissions/employee-permissions/` pages, shaped like Role
Management.

- **Shared with Role Management** (change them there for both): `shared/permission_grid_tab.dart` +
  `PermissionGridProvider`, `shared/permission_scope_tab.dart` + `PermissionScopeProvider`,
  `shared/bulk_access_sheet.dart` + `BulkAccessController`, `shared/bulk_operations_view.dart` +
  `BulkOperationsProvider`, `shared/permission_details_scaffold.dart`, `shared/list_widgets.dart`,
  `PermissionRepository` (base of both repositories) and `utils/role_utils.dart`. Role classes are thin subclasses.
- **The list is client-side:** `permission/directory/` returns everyone with filter options, so search, company /
  location / department filters and pages happen in the provider. Selection does not survive leaving the page of rows.
- **The row id is the username**, which every user endpoint takes. Someone without a login has no access to read or
  change.
- **Permissions per action:** view / create|update (overrides) / `location-permission` (add scope) / grant-all /
  revoke-all on `employee-permissions`; roles on `employee-role-assign:create`. **Removing** a user's scope is guarded
  by the `restricted` sentinel (superusers only), so the app checks `restricted:view`. The working company and location
  are never removed.
- **A user's cell** is none, granted (direct), inherited (from a role) or denied; each opens a menu. Bulk edits (row,
  column, standard set) only add or remove direct grants: they never lift a deny. Apply sends `grants`, `revokes`,
  `denies`, `undenies` and an optional reason.
- **Summary** reads `permission-check/effective/<user>/` (each permission with its source); the overview's progress
  divides its total by the grid's cell count.
- **Not on this page** (nor on the web's): the access change log. Model history has the same backend fault as roles'.

Tests: `test/{providers,widgets}/employee_permission*`, `test/helpers/employee_permission_fixtures.dart`.

### Default Permissions (`lib/screens/permissions/default_*`)

Feature key `default-permissions`; built from the web's `permissions/default-permissions/page.jsx`. The "defaults"
are one protected system role, so this is a **sidebar destination laid out as a details page**
(`shared/PermissionTabsView` inside `AppShell`): tabs Overview, Summary, Permissions, Coverage.

- Reuses the grid tab, `shared/access_summary_view.dart` (`AccessCoverage`, `AccessSummaryView`, also the role
  page's) and `shared/bulk_operations_view.dart`. The web's History tab is the **Operations** screen.
- Every call is `default-permission/…`, pinned server-side to the role; none takes an id. View = `view`; editing the
  grid, applying and undoing = `update`.
- `summary/` may answer `role: null` (not seeded): show the notice and do not read the grid (it answers 409).
  `missing_employees` stops at 500 while `missing` is the real count.
- Applying sends `missing_only` and an optional reason. Operations include role syncs (`target_type: ROLE`), so the
  list is not filtered by target type and a card names its own noun.
- Providers are created with the screen; only `DefaultBulkOperationsProvider` is app-wide.

Tests: `test/{providers,widgets}/default_permission*`, `test/helpers/default_permission_fixtures.dart`.

---

### Attendance report editing (`lib/screens/attendance/`)

Built 2026-11-30 (HRM-API `83b85ae0`, web `e88471aa0` + `6f709ce83`). The weekly and monthly employee report opened from **Attendance
Records** has an **Edit Attendance** button on *Daily Attendance Details*; it pushes `employee_attendance_edit_screen.dart`, and a save
reloads the report and the records list behind it.

- **Save:** `PATCH manual-attendance/employee-bulk-save/` (`ManualAttendanceRepository.employeeBulkSave`) with `employee_id`,
  `company_id`, `remarks` (shared) and `rows: [{date, status, check_in_time, check_out_time, leave_id, remarks}]` — times `HH:MM:SS`
  or null. **Changed days only, all or nothing.** A refusal is `{errors: [{date, error}]}` (shown on each day, nothing saved) or a
  plain `{error}`. The server creates or updates each day as the single-row manual endpoints do, and works out `old_leave_id` itself.
- **What the report now sends** (weekly and monthly): per day `has_record`, `attendance_record_id`, `raw_status`, `is_locked`,
  `leave_id`, `leave_type_name`, `manually_attendance_notes`, `clock_in_hm`, `clock_out_hm`; and at the top
  `employee_eligible_leave_policies`. Edit from these — `status` / `clock_in` are display text (`Half Day`, `--:--:--`) and can't be
  sent back. The Edit button needs at least one day with `has_record`.
- **Who:** `manual-attendance` `update`, **not** `attendance-records`' own rights (`EmployeeReportAttendanceEditor`,
  implemented by `AttendanceRecordProvider` only). The Employee Details reports stay read-only, as on the web. A provider that checks
  two features in one bulk call must split the answers by `result.feature` — the action names collide.
- **A day is locked** when: `is_locked`; it has no record; or there is no `update`. **Deliberately unlike the web** (user,
  2026-12-01), which lets a "No Record" day be created from the report; Manual Attendance is where those are entered.
- **Draft rules** (`models/attendance/attendance_report_edit_models.dart`, pure): absent / holiday / on leave carry no times; picking
  any other status fills the day's own times, else 09:00–18:00; identical in/out gets check-out +1 min (not at 23:59); on leave needs a
  leave type (the day's current one stays offered even when no longer eligible); every changed day needs a remark, its own or the shared one.
- **Layout:** the web edits inline in its table. On a phone it is its own screen: shared remarks first, one collapsed card per day that
  opens to edit (`Expansible`, controllers held by the screen — see [§11](#11-known-gotchas--lessons-learned)), a footer with the changed count and Save, and a discard confirmation on back (`PopScope`).
- The web's weekly-report refresh bug (it re-asked with `week_start`, sliding the window back six days — the weekly API takes the
  **last** day of `date-6 … date`) did not exist here: the sheet re-asks with the date it was opened on.
- The Weekly / Monthly report's **Holidays** section is `_CollapsibleReportSection`: closed at first, with a taller
  header than `_ReportSection`, and kept alive so that scrolling doesn't close it again.

Tests: `test/models/attendance_report_edit_models_test.dart`, `test/widgets/employee_attendance_edit_screen_test.dart`. Not run
against a live backend.

### Attendance record detail and pending requests (`lib/screens/attendance/`)

Added 2026-12-01.

- **Record detail:** tapping an Attendance Records card opens `AttendanceRecordDetailModal`, from
  `GET attendance-records/{id}/detail/` (`punches`, `shift`, `first_check_in`, `last_check_out`, notes under `diplay_notes` /
  `display_notes`, `manually_attendance_notes`). A bare `Punches:` heading counts as no notes.
- **Pending requests:** list rows and report days (daily too) carry `leave_details` / `regularization_details`
  `{applied_for_*, link}`. `PendingRequestChips` reads the id from the web link through `workspaceLink`.
- The daily report also lists `punch_details`; a list row with `data_confidence: provisional` is marked as such.
- A card with nothing to put in its menu has no menu button.

### Employee Workspace (`lib/screens/dashboards/`)

The landing page (`dashboards/analytics`; `AppNavigation.launch` lands here). Web: `components/dashboard/workspace/`.
Gated by `analytics:view`; actions by their own permission.

**Data.** HRM `/dashboard/me/*` wraps each payload in `{data, computed_at}` and always answers about the caller.
**ERP is used only for the Approval Center**: `/analytics/approvals/summary|queue/` merged with HRM
`/dashboard/approvals/summary|queue/`. A queue row says where to POST `{comments}` (`actions`); use that, never build the path.
The web's widget manifest is not read: every workspace widget needs only `analytics:view`. The queue's `deep_link` is a web path,
mapped by `AppLinks` (`lib/routes/app_links.dart`, shared with push notifications; `utils/workspace_deep_links.dart`
wraps it; a page the app lacks stays unlinked, never guessed).

**Layout.** A fixed gradient bar, a hero that scrolls away (`NestedScrollView`) and five tabs (Overview, Attendance, Pay,
Leave, Team). Each tab is a `WorkspaceTabView` (pull to refresh, optional pinned strip) and loads only when first opened.
The FAB carries the tab's actions and hides while scrolling down; it returns on any scroll up, and on Overview waits only while the
tab sits at its very top (a depth threshold would hide it again on the way back up through the quick actions). Fanned-out
`ActionButton`s each take their own `color` (leave teal, regularize orange, attendance report blue).
No `SliverOverlapAbsorber`: the tab bar heads the `NestedScrollView` body instead of being a sliver.

**Patterns worth reusing.**
- `WorkspaceSlice<T>`: one notifier per section, so each draws when its own answer lands; a refresh keeps what is on screen,
  a failure offers a retry for that section only, and a stale response is dropped.
- `WorkspaceCard`, `StatTileGrid`, `SliceView`, `ChoiceStrip`, `EnterFade` in `utils/workspace_widgets.dart`;
  motion is `kWorkspaceMotion` / `kWorkspaceCurve`.
- The org chart is the shared one: `WorkspaceOrgChartProvider` points `HierarchyGraphMixin` at `me/org-graph/` by overriding
  the repository's `fetchGraph`. While a finger is on the chart the page and the tabs stop scrolling.
- The leave and regularization forms are the modules' own, opened with `initialDate` from the calendar or a day row.

---

### Web / backend sync of 2026-11-25 → 11-30

Checked 2026-11-30 across HRM-API, HRM-SITE and ERP-API, all branches. The previous sync ended at HRM-SITE `626fda240` / HRM-API
`5d7142b1` / ERP-API `dc390316`.

| `origin/production` change | In the app |
|---|---|
| Pagination up to 2000 (HRM-API `96dd0f7e`, web `2459f60f1`) | [Main-list pagination](#main-list-pagination) |
| Birth certificate number (`511606ab`, `eed074da2`) | [Employee case study](#employee-list-add-employee-details--edit-libscreensemployees) |
| Attendance editing from the weekly / monthly report (`83b85ae0`, `e88471aa0`, `6f709ce83`) | [Attendance report editing](#attendance-report-editing-libscreensattendance) |
| Early payout Submit for Approval out of the dropdown (`6f709ce83`) | Not mirrored (user's choice): it stays in the FAB |

HRM-API production head `83b85ae0`, HRM-SITE `6f709ce83`; ERP-API production had nothing new (`ba3525be`, 11-22).

**Not in production, so not mirrored — re-check at the next sync:**

- HRM-SITE `refactor/core-architecture` (~200 commits to `651dcde09`, 11-29): the web's attendance and loan modules being rebuilt on a
  declarative CRUD core.
- `sakib2186_utils_refactor` on HRM-SITE (`1cdc5702b`) and ERP-API (`077c8bcb`): a utils / procurement refactor.
- ERP-API `sifat_erp` (`37537537`): a settings file change.

These were identified by commit title and size, not reviewed for contract changes.

### Web / backend sync of 2026-12-01 → 12-03

Checked 2026-12-03 across HRM-API, HRM-SITE and ERP-API, all branches. The previous sync ended at HRM-API `5d79ef71`, HRM-SITE `cbe71dda1`
and ERP-API `18f48e66` (the followed branches `sakib2186_refactor_dashboard` / `sakib2186_dashboard`). By 12-03 those branches and
`origin/production` point at the same commits in both repos, so this window is production.

| Change | In the app |
|---|---|
| Emergency next-step shortcuts, Cash default, disbursement date, linked early payouts (web `80172de57`, `cc355196c`, `5e33aac81`; API `647fe62e`, `980d620b`) | [Emergency Advance & Early Payouts](#emergency-advance--early-payouts-libscreenssalaryadvanceemergency_advance_payouts_screendart-emergency_advance_payout_details_screendart) (2026-12-03 update) |
| Early payout closed by an emergency record (API `647fe62e`, web `cc355196c`) | [Early payouts closed by payroll](#early-payouts-closed-by-payroll-synced-2026-12-01-api-5f61fb06-web-534026891) |
| Payroll Report export: designations + payroll groups pre-tick employees (web `b123f3ba7`, `aab00970b`) | [Payroll Run](#payroll-run-libscreenspayroll) (last bullet) |
| Emergency approvals in the final signatory's name, disbursed advance no longer blocks a record, early payout no longer blocks paying from payroll, reversal ordering, own-paid early payouts reopen on reversal (API `647fe62e`, `d6f66311`; ERP-API `bbd6083f`) | Server-only; the app already shows the server's warnings / hints / events |
| FCM device purge and the `token` → `fid` rename (API `fc21348f`, `faa7e4ba`) | Already built with the notifications work (see [Push notifications](#push-notifications-and-the-notifications-screen)) |
| Web push service worker (`2b3171c91`, `2bf2c6ab0`), sidebar logo (`f57923dc5`) | Web-only |
| Bengali translation for generated documents now runs googletrans 4's async API (`faa7e4ba`, `core_hr/…/document_generation_viewset.py`) | Server-only |

Heads after this sync: HRM-API `980d620b`, HRM-SITE `aab00970b`, ERP-API `bbd6083f`.

**Not in production, so not mirrored — re-check at the next sync:** HRM-SITE `refactor/core-architecture` (still moving: employee
profile, business-company, leave, investment, attendance-settings, accounting and salary modules rebuilt with tests, up to `2f6ac375a` on
12-03); HRM-API `sifat_hrm` (a merge of the dashboard branch); ERP-API `sifat_erp`. Identified by title, not reviewed for contract changes.

### Web / backend sync of 2026-12-06 → 12-07

Checked 2026-12-07 across `origin/production` of HRM-API, HRM-SITE and ERP-API (nine commits since the heads above).

| Change | In the app |
|---|---|
| Emergency record edit can move the pay period (API `abb01fd5`, web `ac2aab311`) | [Emergency Advance & Early Payouts](#emergency-advance--early-payouts-libscreenssalaryadvanceemergency_advance_payouts_screendart-emergency_advance_payout_details_screendart) (2026-12-07 update) |
| HR appraisals: draft → submit → signatory chain; settings delete no longer refused (API `4dd17874`, web `3876b15a4`) | [Employee Promotion and Appraisals](#employee-promotion-and-appraisals--automated-salary-appraisals-libscreenssalaryappraisal) |
| ERP task type `salary_appraisal`, Approval Center links and dashboard fix (ERP-API `b77aa6e3`) | Server-only; the links open through the feature catalog |
| Leave carry forward is a percentage (API `b5a1d75a`, `78cbb8ab`; web `6fce9bdb1`, `645c540c6`) | Below |
| Leave preview adds `expected_carry_forward` and a `next_year_commitment` reason | Nothing: the app shows the server's `blocking_reason` |

**Leave carry forward.** `max_carry_forward_days` is now **`max_carry_forward_percentage`** (0-100) on the policy and in a balance's
`leave_policy`: the share of the unused days (available less pending), rounded half up. Only **special** leave is forced to 0; earned leave may
now carry (the server caps it at the maximum balance), so ticking *Include Earned Leave* no longer clears the field. The server runs the carry
forward itself at 23:59 on 31 December, and a balance edit refuses a carry above 0 only for a policy that carries nothing. The same pass fixed
the single carry-forward confirmation, which named the same year twice ("from 2026 to 2026").

Heads after this sync: HRM-API `78cbb8ab`, HRM-SITE `645c540c6`, ERP-API `b77aa6e3`. Not exercised against a live backend.

### Web / backend sync of 2026-12-07 → 12-08

Checked 2026-12-08 across `origin/production` of HRM-API, HRM-SITE, ERP-API and TCL-AGENTIC-AI. Most of the window is CI, staging and deploy
tooling (and a migration / test fix), none of which the app sees.

| Change | In the app |
|---|---|
| *Unpaid Days (Not Employed)* and *Unrecorded Deduction* are typeable like *Absent Deduction*, and a typed figure is kept across saves (API `9138750c`, web `e208f66c7`) | [Payroll Run Records](#payroll-run-records). The same pass fixed an edit made during a save sending old figures back as typed ones |
| Accounting configuration: a slow answer for the previous company is dropped (web `67a64cc51`; its URL-loop fix is web-only) | `AccountingConfigurationProvider` drops such answers for the configuration, currencies, fiscal years and fiscal periods. A load keyed by a selected company should do the same |
| Emergency advances now get an ERP signatory chain: one layer, already approved, with no actor or time, which the final signatory can still reject. Rejecting is refused once money has moved; a replaced or edited record's rejected advance cannot be re-approved (API `9138750c`) | Nothing: the shared signatory modal shows the layer (time reads *N/A*) and the server's refusals. Older advances get a chain only if `backfill_emergency_signatories` is run on the server |
| Payroll statement export covers `APPROVED` and `PAID` runs (API `f337db83`) | Server-only; `export-payroll-doc/` benefits as it is |
| ERP account create / update / delete follow the selected company (ERP-API `37f9fdce`) | Nothing: the app has no chart-of-accounts editing |
| Asset sub-category approval levels accept `search` (ERP-API `3744777f`) | Nothing: the app has no screen for them |
| Guidance book chapter list (web), AI service Redis config | Web / server only |

Heads after this sync: HRM-API `9138750c`, HRM-SITE `67a64cc51`, ERP-API `554bc348`, TCL-AGENTIC-AI `274667c`. Not exercised against a live
backend.

### Web / backend sync of 2026-12-08 → 12-10

Checked 2026-12-10 across `origin/production` of HRM-API, HRM-SITE, ERP-API and TCL-AGENTIC-AI. One commit each in HRM-API and HRM-SITE;
ERP-API and TCL-AGENTIC-AI had nothing new.

| Change | In the app |
|---|---|
| A loan needs a reason, on create and on any edit that sends one (API `c3f75204`, web `f5c286bef`) | [Loan Management & My Loans](#loan-management--my-loans-libscreensloan): a required *Reason* field on both loan forms, including the one the Loan Calculator opens |

Heads after this sync: HRM-API `c3f75204`, HRM-SITE `f5c286bef`, ERP-API `554bc348`, TCL-AGENTIC-AI `274667c`. Not exercised against a live
backend.

### Web / backend sync of 2026-12-10 → 12-14

Checked 2026-12-14 across `origin/production` of HRM-API, HRM-SITE and ERP-API (TCL-AGENTIC-AI was not checked). Most commits are CI/CD.

| Change | In the app |
|---|---|
| Emergency requests resolved in bulk: pay from payroll, raise advances, disburse (API `224de289`, web `2687ceb27`) | [Emergency Advance & Early Payouts](#emergency-advance--early-payouts-libscreenssalaryadvanceemergency_advance_payouts_screendart-emergency_advance_payout_details_screendart) |
| Mess fooding pay-period summary PDF, `mess-fooding-header/export-summary-pdf/` (API `9c8bb855`, web `3c608a41f`) | [Mess Fooding Config & Management](#mess-fooding-config--management-libscreensmessfooding) |
| Cheque-page choice on loan and salary advance disbursement, and loans opening on Cash (API `ce0976d8`, web `65965cec1`, ERP `0e90bff8`) | [Cheque pages](#cheque-pages-loan-and-advance-disbursements) |
| Company scoping / project visibility fixes (ERP `b3d0cbb8`, `9ac00acb`; web `a0abf0b81`) | Server and web routing; no app change made |

Heads after this sync: HRM-API `bbb14a34`, HRM-SITE `745295934`, ERP-API `03eef56e`. Not exercised against a live backend.

### Web / backend sync of 2026-12-14 → 12-24

Checked 2026-12-24 across `origin/production` of HRM-API and HRM-SITE (ERP-API had no new commits; TCL-AGENTIC-AI was not checked).

| Change | In the app |
|---|---|
| Payroll export: a **Payment Status** filter (Paid / Unpaid, both by default, part-paid counts as unpaid) and, with several locations ticked, a question whether to print a table per location or everyone in one (`group_by=none`, with a Location column; web `e4f8a1010`, `26e1398e6`, API `e9d143a6`) | `PayrollRunExportModal`: payment-status checkboxes narrow the Employees list, and the export is sent against *everyone in the ticked locations* so hidden employees are left out; an `AlertDialog` (`_LayoutChoiceDialog`, sliding segmented control) asks the layout and `buildRunExportUrl(singleTable:)` sends `group_by=none` only for the single table. The roster's `is_paid` is read into `PayrollRunRosterEmployee.isPaid`. The app checks the blockers first, then asks the layout (the web asks first). |
| Payment collection and early-payout application PDFs reworked, new placeholders `pay_period_month`, `pay_period_year`, `bank_details` (API `e7a1493e`, `35237277`) | Server-rendered; the template editor's placeholder list comes from the API, so nothing to change |
| Attendance updates now re-sync payroll records (API `f7fef913`); payroll PDF signatories on one page (`890d91c6`); Bengali text handler loop (`25f77a2d`) | Server only |
| Eligible leave policies carry `available_leave_days` (API `70652b60`) | Not used by the web yet; no app change made |
| Company detail answers `can_edit` / `can_delete` (always true) and the group serializer takes `""` as a null `founded_date` (API `04a4cc62`, `c8fa5f7a`) | No app change made (permissions decide; the app already omits a blank date) |

Heads after this sync: HRM-API `f7fef913`, HRM-SITE `26e1398e6`, ERP-API `03eef56e`. Tests: `payroll_run_screens_test.dart` (group *Export Payroll Data*), `payroll_run_export_url_test.dart`, roster model test. Not exercised against a live backend.

### Web / backend sync of 2026-12-24 → 12-30

Checked 2026-12-30 across `origin/production` of HRM-API, HRM-SITE, ERP-API and TCL-AGENTIC-AI.

| Change | In the app |
|---|---|
| Chart of Accounts **export**: PDF, Excel, JSON (ERP-API `0de65392`, web `029238627`). `GET accounting/account/export/{pdf,excel,json}/?company_id=&account_type=&show_inactive=&search=`; permission `export`, JSON also `export-json` | An app bar menu on the Chart of Accounts page. The PDF opens in the device's viewer (the web opens a tab); Excel and JSON are saved to Downloads |
| The export follows the page's **Account Type** and **Show Inactive Accounts** filters, which the app did not have | Added to the filter drawer with *Reset Filters*. They go to the lazy tree as `account_type` and `is_active=true`, so inactive accounts are now **hidden by default**, as on the web. A search ignores both, as the web's does |
| Leave: special leave is checked against every year the range charges, never-used policies count at full entitlement, and year-end opens next year's balances (API `8d40af3f`) | Server only: the request preview's `blocking_reason` is already shown |
| AI service: CI and deploy workflows (`b8c7690`, `3d82328`) | Nothing |

A failed download shows the app's own message, not the server's: `DownloadManager` streams to a file, so the error body is not
read. This is so for every export in the app.

Heads after this sync: HRM-API `8d40af3f`, HRM-SITE `029238627`, ERP-API `0de65392`, TCL-AGENTIC-AI `3d82328`. Tests: the
`chart_of_accounts_*` tests and the `ChartOfAccountsRepository` group in `erp_repositories_test.dart`. `erp_routes.json` had the
six export routes added by hand. Not exercised against a live backend.

### Nexora AI (`lib/screens/nexoraAi/`, built 2026-12-03)

A chat with the assistant. The backend is its own microservice, **TCL-AGENTIC-AI** (Django + Celery, beside HRM and ERP). The
contract is `Nexora_AI_Guide.txt` (repo root, from the backend devs), which matches web `src/components/nexora-ai/` +
`context/NexoraAIContext.jsx` and the service's `conversations/` app.

- **Backend:** `BackendSource.ai`. Port 8100 in debug, `https://ai-api.tclinformatix.com` in release (the service's
  `PROD_ALLOWED_HOSTS`). It takes the **HRM access token**, so `ApiService`'s interceptor (and its refresh on 401) covers it.
  Endpoints are under `/nexora-ai/` in `ApiEndpoints`. On a physical device the service has to listen on the LAN address, not only
  on 127.0.0.1.
- **Access:** feature `nexora-ai`, action `view` (`PermissionFeature.nexoraAi`), declared by the AI service and not part of the
  sidebar. The drawer's quick-action row shows the ✨ button only when it is allowed (`nexora_ai_access.dart`, through
  `bulk-check/`, not `check-permission/`: see §3). HRM keeps `nexora-ai` under a parent feature `nexora_ai`, and the parent needs a
  registered `view` permission, though the check itself only looks at the exact `nexora-ai:view` pair. That was missing on 2026-12-03 and was added through the Django admin.
  **Deleting** the `nexora_ai` Feature row would cascade (`parent_feature` is `on_delete=CASCADE`) and remove `nexora-ai` with every
  grant of it. Re-parent the child first. Grants and revokes show live: the drawer reads the permission cache on every build,
  and the chat route is wrapped in `PermissionReload`.
  `PermissionsProvider.cachedPermission` answers from the cache, so the button doesn't pop in after a request. The AI service checks
  again on every request.
- **Navigation:** the drawer **pushes** `AppRoutes.nexoraAi` over the current page (not `switchTo`), so back returns to where the user
  was. Links in replies are also pushed over the chat, so back returns to the conversation.
- **Streaming:** `POST conversations/{id}/stream/` and `…/interactions/{id}/respond/` answer with Server-Sent Events. They are read
  with Dio `ResponseType.stream` and parsed by `nexoraAiSseEvents`, which buffers a frame split across chunks and a UTF-8
  character split across chunks. A replayed idempotency key on `respond/` answers with plain JSON instead, which becomes an
  `interaction_resolved`. Stop cancels the `CancelToken`; the server keeps the partial reply.
- **What a reply can carry (there are no charts):**
  - text: plain only, never Markdown or HTML;
  - `findings`: a table when `display.rows` is non-empty, otherwise a text box; `show: false` is skipped. Tables collapse after 8
    rows and text after 6 lines, and a wide table scrolls sideways with a faded edge;
  - `facts`: chips;
  - `references`: link chips;
  - `assumed`: a note;
  - `boq_ingest`: only a note saying to review it on the web;
  - interaction cards.
- **Cards:**
  - Kinds: `confirm`, `input`, `form`, `choice` (each row answers), `multi_choice` (ticks, then a button).
  - Field types: text, textarea, number, date (`YYYY-MM-DD`), select. A select sends option ids.
  - A card closes the moment it is tapped (`sending`) and reopens if the request never landed.
  - The closed label reads **`outcome` before `status`**: a write HRM refused still ends `answered`.
- **State:** `NexoraAiProvider` is registered in `main.dart`, so leaving the chat and coming back resumes the thread. Sign-out starts a
  new chat, as the web does after sign-in.
  - "New chat" creates nothing on the server until the first message or file.
  - Text deltas are gathered for 40 ms before a repaint.
  - A rate limit (`retry_after` in the body or header, or in an `error` frame) disables the composer and counts down in the banner.
- **UI:** the transcript is a **reversed** `ListView`, so a growing reply and the opening keyboard stay in view with no scroll code.
  - `findChildIndexCallback` keeps each turn's state (a half-filled card, an opened table) when a new turn arrives.
  - Live turns fade and slide in; a reopened thread doesn't animate.
  - A jump-to-latest button appears once the user scrolls up.
  - Conversations (open, rename, remove) are in the end drawer.
  - A card body needs its own transparent `Material`: the card's background is a `DecoratedBox`, and `CheckboxListTile` ink would
    otherwise be hidden (an assertion in tests).
- **`AppLinks`** gained the AI's list paths: leave balance and policy, the three report catalogues (a `?report=` link opens the
  catalogue), project, project works, BOQ, budget, requisition list. Anything else gives a "not in the app yet" toast.
- **Not built:** BOQ review and import (an ERP desk job; the guide marks it optional), and an in-app viewer for attachments (they
  open through `DownloadManager.openRemoteFile`).

Tests: `test/models/nexora_ai_models_test.dart` (SSE framing, errors, findings, labels, history parsing) and
`test/widgets/nexora_ai_screen_test.dart` (stream → table, chips and card; required fields; multi-choice; refused write; stop; error
frame; rate limit; history). Rendered to PNG and checked by eye, but not yet run against the live service.

## 13. Exemplar File Map

For a grouped, API-driven reports landing page shared across features, use
`ReportCatalogueScreen` + `ReportCatalogueProvider`; `LeaveReportsScreen` is the reference
configuration. See [Reports catalogue and report screens](#reports-catalogue-and-report-screens).

| Building... | Look at |
|---|---|
| A new list screen from scratch | `lib/screens/attendance/workshifts_screen.dart` |
| A new details screen with fixed tabs | `lib/screens/attendance/workshift_details_screen.dart` |
| Editing many rows on a phone and saving them all-or-nothing, with an error per row | `lib/screens/attendance/employee_attendance_edit_screen.dart` — see [Attendance report editing](#attendance-report-editing-libscreensattendance) |
| A new details screen with dynamic/conditional tabs | `lib/screens/employees/employee_details_screen.dart` (`_syncTabs`) |
| A create/update form modal | `WorkshiftFormModal` in `workshifts_screen.dart`, or `AttendanceSettingsFormModal` in `attendance_settings_screen.dart` |
| A provider with many action permissions + file export | `lib/providers/requisitionManagementProviders/requisition_details_provider.dart` |
| A singular-record-per-company (not list) feature | `lib/providers/attendanceProviders/attendance_settings_provider.dart` + its screen |
| Paginated utils sub-lists + cascading filters | `lib/providers/attendanceProviders/workshifts_provider.dart` |
| Several dependent filters fetched in **one** utils call | `_fetchScopedFilterOptions` in `lib/providers/attendanceProviders/manual_attendance_provider.dart` or `attendance_record_provider.dart` |
| A list where each row may or may not have a sub-record (one modal = create *or* update) | `lib/screens/attendance/manual_attendance_screen.dart` + `modals/manual_attendance_form_modal.dart` |
| Bulk spreadsheet upload (template download + multipart upload + row-error report) | `ManualAttendanceBulkUploadModal`, or (job-based: upload → poll → review → commit) `bulk_upload_modals.dart` + `bulk_upload_providers.dart`; the same sheets for another feature (its own routes, several file formats chosen by permission) — `BulkUploadEndpoints` / `BulkUploadFormat`, see the [Employee Benefits & Deductions case study](#employee-benefits--employee-deductions-libscreensemployees) |
| Reusable stacked/bar/donut/trend charts | `lib/widgets/charts/app_charts.dart`; see all four together in `attendance_analytics_modal.dart` |
| An inline multi-select dropdown (chips + search + select-all + paginated, custom row design) | `MultiSelectSearchableDropdown` / `MultiSelectOptionTile` — used in `ManualAttendanceBulkUpdateModal` |
| A bulk mutation over an entity set × date range | `ManualAttendanceBulkUpdateModal` + `submitBulkUpdate` in `manual_attendance_provider.dart` |
| Read-only detail display sections | `InfoCard`/`InfoRow` usage in `workshift_details_screen.dart` or `attendance_settings_screen.dart` |
| Splitting a modal-heavy screen into `modals/` + `utils/` sub-folders | `lib/screens/attendance/` (screen + `modals/` + `utils/`) — see the [case study](#attendance-records-file-split) |
| A top-level screen whose tabs are each independent standalone lists (own permissions/filters/CRUD) | `lib/screens/attendance/overtime_screen.dart` + `overtime_record_tab.dart` — see the [Overtime case study](#overtime) |
| A plain paginated list with **no details endpoint**: tap opens a read-only sheet, every action (edit / clone / delete / history) is in the card menu, filters include a debounced numeric range, and the provider keeps only the latest list answer | `SalaryGradesScreen` + `SalaryGradeListCard` + `modals/salary_grade_modals.dart` + `SalaryGradeProvider` — see the [Salary Grades case study](#salary-grades-libscreenssalary) |
| A plain paginated list **with** a details endpoint: a card opens a single-page details screen (FAB: edit / delete / history), the list card's menu only has history, two providers (list, details), one create/edit form, and a utils-driven choice list | `SalaryAllowanceTypesScreen` + `SalaryAllowanceTypeDetailsScreen` + `modals/salary_allowance_type_modals.dart` + `SalaryAllowanceTypeProvider` / `SalaryAllowanceTypeDetailsProvider` (the deduction pair adds a category and an optional cap) — see the [Salary Allowance & Deduction Types case study](#salary-allowance-types--salary-deduction-types-libscreenssalary) |
| A list + details feature with **no filters / utils**, a multipart form with optional images, and **country / state / city pickers** from bundled offline data | `CompanyGroupScreen` + `CompanyGroupDetailsScreen` + `modals/company_group_modals.dart` + `lib/utils/geo_data.dart` (`GeoData`) — see the [Company Group case study](#company-group-libscreensbusinessandcompany) |
| A **country + city** form field pair (offline lists, type-manually fallback, stored values kept) | `CountryCityFields` (`lib/widgets/forms/country_city_fields.dart`), used by `CompanyGroupFormModal` and `CompanyFormModal` |
| A list + details feature with two filters from utils, a big multipart form (four sections) whose **option lists are paged and server-searched** (a single-select group, a multi-select of industries) and are owned by the sheet, and a **route-scoped details provider** because the page links to other records of its own kind | `CompanyScreen` + `CompanyDetailsScreen` + `modals/company_modals.dart` + `CompanyFormProvider` / `CompanyDetailsProvider` — see the [Company case study](#company-libscreensbusinessandcompany) |
| A list + details feature **scoped to one company** (company dropdown with no "all", type filter that Reset leaves the company alone on), JSON create / edit / **delete**, a two-tab form whose option lists come from its host, and `CountryCityFields` | `CompanyLocationScreen` + `CompanyLocationDetailsScreen` + `modals/company_location_modals.dart` + `CompanyLocationProvider` / `CompanyLocationDetailsProvider` — see the [Company Location case study](#company-location-libscreensbusinessandcompany) |
| A company-scoped list with **no details page** (tap = read-only sheet, edit / delete / history in the card menu, company dropdown as the only drawer filter) | `CompanyDepartmentTypeScreen` + `modals/company_department_type_modals.dart` + `CompanyDepartmentTypeProvider` — see the [Company Department Type case study](#company-department-type-libscreensbusinessandcompany) |
| A list + details feature whose app bar has **one Bulk menu** (create several, assign, upload, upload history), a two-tab details page with a **selection-mode removal tab** over a whole (unpaginated) related list, and company-scoped paged, server-searched option lists loaded in one `utils` call | `CompanyDepartmentScreen` + `CompanyDepartmentDetailsScreen` + `company_department_employees_tab.dart` + `CompanyDepartmentOptions` + `DepartmentFieldsEditor` — see the [Company Department case study](#company-department-libscreensbusinessandcompany) |
| A Bulk-menu list + details feature whose related list can only be changed **one record per request** (selection-mode removal that loops, reports per record, and stops on a lost connection), and whose picker needs a list `utils` does not offer | `CompanyDesignationRepository.removeEmployees` + `CompanyDesignationOptions` — see the [Company Designation case study](#company-designation-libscreensbusinessandcompany) |
| An ERP master page: paged company list, details, create / edit / delete, history, bulk upload, PDF / Excel export | `UomScreen` / `UomDetailsScreen` with `UomListProvider` ([Inventory Management](#inventory-management-libscreensinventorymanagement)) |
| Job-based bulk upload for a feature whose routes sit directly under its base URL (no `bulk/` segment) | `BulkUploadEndpoints.companyDepartments` + `CompanyDepartmentBulkRepository` |
| A selection-mode list with **two** bulk decisions (approve / reject) over only the pending rows, a sheet that confirms with remarks and then lists the records the server skipped, and a details page whose workflow buttons come from the record's `can_*` flags | `BonusRecordsScreen` + `BonusRecordProvider` + `modals/bonus_record_decision_modals.dart` + `BonusRecordDetailsScreen` — see the [Bonus Types & Bonus Records case study](#bonus-types--bonus-records-libscreenssalary) |
| A details page with three tabs (record, an editable sub-collection, a paginated related list whose filter is an `Expansible` body under the search field with an `ExpandableFab`), plus analysis sheets that each own their provider (breakdown / validate / compare / analytics in a `KpiGrid`) | `SalaryStructureDetailsScreen` + `salary_structure_components_tab.dart` + `salary_structure_employees_tab.dart` + `modals/salary_structure_*` — see the [Salary Structures case study](#salary-structures-libscreenssalary) |
| A details page whose exempted/related list arrives whole with the record (no pagination): local search, selection-mode removal over the whole list that rewrites the parent through a partial PATCH, and a picker that filters out what is already in | `SalaryAppraisalSettingDetailsScreen` + `salary_appraisal_setting_exempted_tab.dart` + `SalaryAppraisalSettingDetailsProvider` + `modals/salary_appraisal_setting_modals.dart` — see the [Company Salary Appraisal Settings case study](#company-salary-appraisal-settings-libscreenssalaryappraisal) |
| A self-service / HR pair over a request that is a draft until submitted, sharing a repository base (endpoint sets), a details-provider base, a details view, a list card and one form with the employee/company picks passed in; the form previews the effect of a percentage on a salary loaded for the picked employee | `SalaryIncrementRepositoryBase`, `SalaryIncrementDetailsProviderBase`, `SalaryIncrementDetailsView`, `SalaryIncrementListCard`, `SalaryIncrementFormModal` + `SalaryIncrementFormProvider` — see the [Salary Increment case study](#employee-salary-increment-management--my-salary-increment-requests-libscreenssalaryappraisal) |
| Two features whose lists, details and records are the same shape and differ only in permission key, status filter and a few actions: **one** generic list screen driven by a config object plus hooks (extra FAB / app-bar actions, empty-state button), one details view that takes its floating actions from the thin per-feature screens, a list-provider base and a details-provider base | `SalaryAppraisalRecordsScreen<P>` + `SalaryAppraisalRecordsConfig`, `SalaryAppraisalRecordsProviderBase`, `SalaryAppraisalDetailsProviderBase`, `SalaryAppraisalRecordDetailsView`, thin `HrSalaryAppraisalScreen` / `AutoSalaryAppraisalScreen` and their details screens — see the [Salary Appraisal case study](#employee-salary-appraisal-management--automated-salary-appraisals-libscreenssalaryappraisal) |
| A form provider borrowed by a feature whose repository can serve only part of it (options lists yes, current salary no), through narrow interfaces instead of a shared base class | `SalaryIncrementOptionsSource` / `SalaryIncrementCurrentSalarySource` (`salary_increment_repository.dart`) used by `SalaryIncrementFormProvider`; the automated appraisal approve form (`SalaryAppraisalApproveModal`) and the `_PlacementState` mixin that two forms share |
| A create/edit form with several company-scoped paged, server-searched lookups loaded in one utils call and a reference-amount preview that fills (but never fixes) the amount | `BonusRecordFormModal` + `BonusRecordFormProvider` + `BonusBreakdownCard` (`utils/bonus_utils.dart`) |
| A company-scoped list whose card opens a **dashboard-style details page** (one `dashboard/` call, a route-scoped provider, tabs of an Overview with the KPI tiles first, then charts and lists, plus two list tabs), a quick-view sheet fed by the plain details endpoint, a selection-mode bulk status update and a "generate" form | `PayPeriodScreen` + `PayPeriodDetailsScreen` + `pay_period_overview_tab.dart` + `pay_period_dashboard_tabs.dart` + `PayPeriodProvider` / `PayPeriodDetailsProvider` — see the [Pay Period case study](#pay-period-libscreenspayroll) |
| A list screen with selection mode for bulk actions | `SelectionModeMixin` (`lib/providers/selection_mode_mixin.dart`) + `SelectionModeBar`/`SelectableListItem`/`BulkActionBar` (`lib/widgets/general/selection_mode_widgets.dart`), wired up in `lib/screens/salaryAdvance/salary_advance_management.dart` — see [§7](#list-screen-with-selection-mode-bulk-actions) and the Salary Advance Management case study |
| A details page with several independent endpoints (one status each), a route-scoped provider and money actions (disburse / void with a confirm-then-retry step), plus a shared payment form | `SalaryAdvanceDetailsScreen` + `SalaryAdvanceDetailsProvider` + `utils/salary_advance_details_tabs.dart` + `utils/salary_advance_payment_section.dart` — see the [Details screen](#details-screen) notes in the Salary Advance Management case study |
| State shared by two providers (a mixin over `ChangeNotifier`) | `SalaryAdvanceErpPickersMixin` (`lib/providers/salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart`) |
| A create/edit form whose limit comes from the server (a card + meters, a limit-aware amount field with slider and quick picks, per-item choices that re-project, option lists judged per selected employee, a blocking warning) | `SalaryAdvanceFormModal` + `utils/salary_advance_headroom_widgets.dart` — see [Pass 4](#pass-4-single-period-advances-and-the-advance-headroom) |
| Sending the user to another feature's create form with it already filled in (a typed route argument the target list screen opens its form from, once) | `EarlyPayoutPrefill` + `openEarlyPayoutRequest` (`utils/early_payout_prefill.dart`), consumed by `EarlyPayoutsListScreen` — see [Early payout prefill](#early-payout-prefill-the-hook-for-other-screens) |
| A screen of independent what-if tools (tab bar of forms, result under each, nothing saved), with its own flag-based, paged `calculator/utils/` lookups and a hand-off into that feature's create form | `lib/screens/loan/loan_calculator_screen.dart` — see the [Loan Calculator case study](#loan-calculator-libscreensloanloan_calculator_screendart) |
| A lending-shaped feature (terms form with per-type ceilings, schedule, disbursement) built mostly from another's parts: a shared repository base, ERP-picker interface, generic overview modal and public tab chrome | `lib/screens/loan/` — see the [Loan Management & My Loans case study](#loan-management--my-loans-libscreensloan) |
| A fake repository + fake `PermissionsProvider` rendering a whole details screen in a widget test | `test/widgets/salary_advance_details_screen_test.dart` |
| A multi-series (2+ named lines) trend chart | `AppMultiTrendChart` + `ChartSeries` in `lib/widgets/charts/app_charts.dart`, used by `modals/salary_advance_overview_modal.dart`'s "Disbursed vs Recovered" panel |
| A form that attaches **and** removes multiple files (existing + new) | `EmployeeLeaveFormModal` (`lib/screens/leaveManagement/modals/employee_leave_form_modal.dart`) + `sendLeaveMultipart` (`lib/repositories/leaveManagementRepositories/leave_multipart_request.dart`) — see the [Employee Leave Management case study](#employee-leave-management-libscreensleavemanagement) |
| A second feature that shares another feature's list/detail/form UI (self-service vs. HR view of the same record) | My Leave Requests: `MyLeaveRequestFormModal` + `LeaveRequestDetailsSections` + `leave_request_form_widgets.dart` — see the [My Leave Requests case study](#my-leave-requests-libscreensleavemanagementmy_leave_requests_screendart-my_leave_requests_list_tabdart-my_leave_request_details_screendart) |
| A list headed by a year summary card, with a create flow that produces a Draft submitted from the details page (+ read-only signatories modal) | `MyEncashmentRequestsProvider` + `my_encashment_requests_screen.dart` + `my_encashment_request_details_screen.dart` — see the [My Encashment Requests case study](#my-encashment-requests-libscreensleavemanagementmy_encashment_requests_screendart-my_encashment_request_details_screendart) |
| An HR twin of a self-service feature (same rows / details / form, plus Company + Employee scope, search and audit) built by sharing a repository base, a details-provider base, a details view and form fields | `EmployeeEncashmentManagementProvider` + `employee_encashment_management_screen.dart` + `employee_encashment_details_screen.dart` over `EncashmentRequestRepositoryBase` / `EncashmentRequestDetailsProviderBase` / `EncashmentRequestDetailsView` — see the [Employee Encashment Management case study](#employee-encashment-management-libscreensleavemanagementemployee_encashment_management_screendart-employee_encashment_details_screendart) |
| A landing page of tiles that each open a screen (no tab bar), a pannable / zoomable canvas with routed edges and a full-screen mode, and an app-bar segmented control over a `TabBarView` of paginated lists | `EmployeeHierarchyScreen`, `HierarchyOrgChartScreen` + `utils/org_chart_layout.dart` / `org_chart_canvas.dart` / `org_chart_panel.dart`, `HierarchyInsightsScreen` — see the [Employee Hierarchy case study](#employee-hierarchy-libscreensemployees) |
| A list that needs several mandatory scope params → a chain of paginated step lists with a breadcrumb | `SignatoryLayersProvider` + `signatory_layers_screen.dart` + `utils/signatory_layer_step_breadcrumb.dart` — see [§7](#step-by-step-list-screen-a-chain-of-dependent-selections) and the [Signatory Layers case study](#signatory-layers-libscreensleavemanagementsignatory_layers_screendart-signatory_layer_details_screendart) |
| A paginated utils dropdown with server-side search + Load More (several per provider) | `PagedOptionList` (`lib/providers/leaveManagementProviders/paged_option_list.dart`) — see [§9](#9-provider-patterns) |
| Several independent multi-select pickers (one per row/layer) with their own search/pagination | `SignatoryEmployeePicker` (`lib/screens/leaveManagement/utils/signatory_employee_picker.dart`) used by `SignatoryLayerBulkCreateModal` |
| A fake repository for provider / modal widget tests | `test/helpers/fake_signatory_layer_repository.dart` |
| An HR twin of a self-service feature where the list screen and form modal can be shared too (extra run-scoped filter, capability interface for an extra form field, per-feature actions passed in) | `EmployeeEarlyPayoutsProvider` over `EarlyPayoutsProviderBase`, `EarlyPayoutsListScreen`, `EarlyPayoutFormModal` + `EarlyPayoutEmployeeSource` — see the [Employee Early Payouts case study](#employee-early-payouts-libscreenssalaryadvanceemployee_early_payouts_screendart-employee_early_payout_details_screendart) |
| A shared payroll-snapshot (earnings vs deductions, carried forward) display — `projected: true` for a forecast ("Estimate", no payment status), and an earned-basis layout (`salary_basis: EARNED`: Earned Salary plus unpaid days in brackets) — and a self-service create-a-Draft → details-page-actions feature with a company-scoped paginated lookup | `PayrollBreakdownView` (`lib/widgets/sections/payroll_breakdown_view.dart`) + `MyEarlyPayoutsProvider` / `MyEarlyPayoutDetailsProvider` + `my_early_payouts_screen.dart` — see the [My Early Payouts case study](#my-early-payouts-libscreenssalaryadvancemy_early_payouts_screendart-my_early_payout_details_screendart) |
| A self-service twin of a management feature whose HR routes the employee can't call (own `…/employee/…` endpoints, one portfolio call feeding totals and tabs of cards with a top-right action menu), reusing the management details cards / schedule tab | `MyAdvancesProvider` + `my_advances_screen.dart` + `my_advance_details_screen.dart` + `utils/salary_advance_details_cards.dart` — see the [My Advances case study](#my-advances-libscreenssalaryadvancemy_advances_screendart-my_advance_details_screendart) |
| A form modal that owns its option-list provider (created with the sheet, so it works from a list *and* a route-scoped details page) | `MyAdvanceFormModal` + `MyAdvanceFormProvider` |
| A create form whose outcome the **server** decides from a chain of picks (route, maximum amount, or blocked), with employee side panels, stale-response guards per step and a refusal that stays in the sheet | `EmergencyAdvancePayoutCreateModal` + `EmergencyAdvancePayoutFormProvider` — see the [Emergency Advance case study](#emergency-advance--early-payouts-libscreenssalaryadvanceemergency_advance_payouts_screendart-emergency_advance_payout_details_screendart) |
| A per-record audit history (status + error + payload) shared by a list provider and a details provider | `EmergencyAdvanceHistoryMixin` (`lib/providers/salaryAdvanceProviders/emergency_advance_history_mixin.dart`) |
| Permissions + update / submit / delete shared by a list provider and a details provider | `MyAdvanceActionsMixin` (`lib/providers/salaryAdvanceProviders/my_advance_actions_mixin.dart`) |
| HTTP helpers shared by several repositories of one domain | `SalaryAdvanceRepositoryBase` (`lib/repositories/salaryAdvanceRepositories/salary_advance_repository_base.dart`) |
| Rendering a top-level (`AppShell`) screen in a widget test | `test/widgets/my_advances_screen_test.dart` + `test/helpers/my_advance_fixtures.dart` (`FakeAuthProvider`, `FakePermissionsProvider`) |

| A self-service / HR pair that shares **everything** below the permission key (repository base, both provider bases, list screen, details screen, form modal, models), with the list filters and the HR-only form fields passed in; a form with a single optional file sent as multipart | `InvestmentsProviderBase` / `InvestmentDetailsProviderBase` / `InvestmentRepositoryBase`, `InvestmentsListScreen` (`leadingFilters`), `InvestmentDetailsScreen`, `InvestmentFormModal` + `InvestmentEmployeeSource` in `lib/screens/investmentManagement/` — see the [Investment case study](#my-investment-requests--employee-investment-management-libscreensinvestmentmanagement) |
| A screen that is the same for several features and differs only by a config object (module string, permission feature, URLs, extra switches), with page-scoped providers and one shared repository | `ModuleSettingsScreen` + `ApplicationTemplateModuleConfig` + `ModuleSettingsProvider` + `ApplicationTemplateRepository` — see the [Application Template Settings case study](#application-template-settings-loan--salary-advance--early-payout-libscreensapplicationtemplates) |
| A full-screen editor with a live preview that stays on screen: zoomable page above, draggable multi-snap tool sheet below, re-orderable expandable block list | `ApplicationTemplateEditorScreen` + `utils/template_editor_sheet.dart` + `utils/template_preview_viewport.dart` + `utils/template_block_tile.dart` — see [§7](#split-view-editor-live-preview-above-draggable-tool-sheet-below) |
| A list whose rows open a details page with a **permission-driven tab list** (a tab per related feature the user may view, a single-tab fallback with no `TabBar`), a summary fed by another feature's list, workflow actions (confirm → submit / finalize) in the app bar and a PDF export | `MessFoodingManagementDetailsScreen` + `MessFoodingHeaderDetailsProvider` — see the [Mess Fooding case study](#mess-fooding-config--management-libscreensmessfooding) |
| A tab that is the same list for two features (search + date-range sheet, summary slot, add / edit / delete / history, extra FAB actions) over one provider base | `MessFoodingEntryTab<T, P>` + `MessFoodingEntryProviderBase<T>` (`lib/providers/messFoodingProviders/`), configured by `MessFoodingDisbursementsTab` / `MessFoodingCollectionsTab` |
| Job-based bulk upload scoped to a parent record (template query param + `params` field), offered from a FAB chooser with upload history | `MessFoodingCollectionsTab` + `BulkUploadModal(params:)` + `MessFoodingCollectionBulkRepository` |
| Multi-select on a list with per-row eligibility flags, a confirm step and a per-record results dialog | `MessFoodingManagementScreen` + `MessFoodingHeaderProvider` (`SelectionModeMixin`) + `mess_fooding_bulk_action_modals.dart` |
| Two features that are the same record under two names (a company's named setting, list + details page + create/edit form), where one screen, two providers and one form are shared and the thin files only name the provider, titles, routes and endpoints | `OffboardingPoliciesScreen` + `OffboardingPolicyDetailsScreen` + `OffboardingPoliciesProviderBase` + `OffboardingPolicyFormModal`, configured by `ResignationPolicyScreen` / `TerminationPolicyScreen` — see the [Employee Offboarding case study](#employee-offboarding-libscreensoffboarding) |
| A create/edit form whose option lists (a company's paged notice policies, optionally its employees) come from narrow source interfaces, so a self-service and an HR repository can both feed it | `OffboardingFormProvider` + `OffboardingNoticePolicySource` / `OffboardingEmployeeSource` (`offboarding_repository_base.dart`), used by `ResignationFormModal` and `TerminationFormModal` |
| An update that must be able to **clear** optional fields on a partial PATCH (send `''`, keep `0` distinct from empty) with a multipart file | `ResignationFormData.toFields` / `TerminationFormData.toFields` + `OffboardingRepositoryBase.sendMultipart` |
| A details route whose answer lacks a scope the edit form needs, so the list hands it over as a typed argument | `TerminationDetailsArgs` + `EmployeeTerminationDetailsScreen` |
| One widget-test harness for several features (all providers and fakes wired, permissions denied by `feature\|action`, a stub route page that records what was opened) and a parameterised test over twin features | `test/helpers/offboarding_app.dart` + `test/widgets/offboarding_policy_screens_test.dart` |
| Two features that are the same record under two names (list + filters + details + create/edit form + **Bulk Assign** and **Bulk** app-bar actions), where one generic list screen `<P>`, one details screen `<P, L>`, one form and one bulk-assign sheet take a config object (words, routes, feature key) and a repository; the thin per-feature files only name the providers | `EmployeePayItemsScreen<P>` + `EmployeePayItemDetailsScreen<P, L>` + `EmployeePayItemConfig` + `EmployeePayItemFormModal` + `EmployeePayItemBulkAssignModal` (batch multi-select and line items, one all-or-nothing call), configured by `EmployeeBenefitsScreen` / `EmployeeDeductionsScreen` — see the [Employee Benefits & Deductions case study](#employee-benefits--employee-deductions-libscreensemployees) |
| A list + details feature whose details page folds the web's above-the-tabs block into its Overview tab (FAB = edit / delete / history, everything else in the app bar), polls while the record is processing, and reuses one include / exclude employee scope for several forms | `PayrollRunScreen` + `PayrollRunDetailsScreen` + `payroll_run_overview_tab.dart` + `PayrollRunDetailsProvider` + `payroll_run_form_providers.dart` — see the [Payroll Run case study](#payroll-run-libscreenspayroll) |
| A spreadsheet-style editor: a virtualized two-way grid inside a `NestedScrollView` (frozen first column by painting it at the scroll offset, pinch zoom from a raw `Listener`, inline cell editor that commits on blur), whole-row saves the server recalculates, undo / redo, and a draggable summary sheet | `payroll_sheet_grid.dart` + `PayrollRunSheetProvider` + `payroll_sheet_breakdown_panel.dart` — see [Payroll Run Records](#payroll-run-records) |
| A multi-step form whose batch can be **swapped for another document's contents and put back exactly** (snapshot taken only on the way in, current step kept when a step drops out), and that can raise that document from the very selection it is building and attach it | `PayrollBatchController.attachAdvice` / `detachAdvice` + `PayrollPaymentStep._adviceSection` + `PayrollDisbursementPayModal._createAdvice` — see the [Payroll Disbursement case study](#payroll-disbursement-libscreenspayroll) |
| Bulk actions where **the list's filter picks the action** (only rows on that step can be ticked, the live state is re-read before acting, ticks are pruned on every fetch) and a shared multi-step pay form is reused with the batch **locked** | `EmergencyAdvanceBulkResolveMixin` + `PayrollLockedBatchPayModal` (`PayrollBatchController.lockSelection`, `payrollAmountsSlivers`, `PayrollBatchStepRail`) — see [Emergency Advance & Early Payouts](#emergency-advance--early-payouts-libscreenssalaryadvanceemergency_advance_payouts_screendart-emergency_advance_payout_details_screendart) |
| A picker whose options belong to a parent choice (a cheque book's free pages): loads on the parent, **seeds a default only when the parent / mode / count changes, never on the user's own edit**, ignores a stale answer, shows the server's refusal beside the field, one widget for one-or-many | `PayrollChequeLeafPicker` + the pure rules in `payroll_cheque_leaves.dart`, tested in `payroll_cheque_leaf_picker_test.dart` |
