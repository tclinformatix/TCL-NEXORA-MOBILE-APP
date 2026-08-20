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
8. [Provider Patterns](#8-provider-patterns)
9. [Model Conventions](#9-model-conventions)
10. [Known Gotchas & Lessons Learned](#10-known-gotchas--lessons-learned)
11. [Case Studies](#case-studies)
12. [Exemplar File Map](#12-exemplar-file-map)

---

## 1. Architecture Overview

Every feature is layered the same way:

```
Model  →  Repository  →  Provider  →  Screen / Widgets
```

- **Model** (`lib/models/<domain>/<feature>_models.dart`) — plain Dart classes with a
  `factory X.fromJson(Map<String, dynamic> json)` and, if the model is ever sent back to the API, a
  `Map<String, dynamic> toJson()`. See [Model Conventions](#9-model-conventions).
- **Repository** (`lib/repositories/<domain>Repositories/<feature>_repository.dart`) — one public
  method per API endpoint. Wraps `ApiService`, decodes the response with `_apiService.safeDecode`,
  and on a non-2xx status throws `ApiException(statusCode:, message: _apiService.extractMessage(decoded), details:)`.
  No UI-facing state lives here — it's a pure HTTP client for the feature.
- **Provider** (`lib/providers/<domain>Providers/<feature>_provider.dart`) — a `ChangeNotifier` that
  owns *all* UI state: `DataUiStatus` + error string per independent data slice, permission booleans,
  loaded data. Calls the repository, calls `notifyListeners()` after every state change. See
  [Provider Patterns](#8-provider-patterns).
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
`/api/service_attendance/...` etc. is `.hrm`, most other prefixes are `.erp`.

**Folder/naming conventions** — follow these exactly, they're what let you find things by pattern-matching:

| What | Where | Naming |
|---|---|---|
| Models | `lib/models/<domain>/` | `<feature>_models.dart` |
| Repository | `lib/repositories/<domain>Repositories/` | `<feature>_repository.dart` |
| Provider | `lib/providers/<domain>Providers/` | `<feature>_provider.dart` |
| List screen | `lib/screens/<domain>/` | `<feature>_screen.dart` |
| Details screen | `lib/screens/<domain>/` | `<feature>_details_screen.dart` |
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
3. **Write the models** — see [§9](#9-model-conventions).
4. **Write the repository** — one method per endpoint, matching the model conventions above.
5. **Write the provider** — see [§8](#8-provider-patterns).
6. **Write the screen(s)** — see [§7](#7-screen-patterns).
7. **Permissions:** check `lib/utils/permission_registry.dart` for an existing `PermissionFeature`
   constant; add one if missing. Also check `lib/models/feature_models.dart` for the sidebar nav
   entry — it's usually already there if the feature is visible in the sidebar. **You don't need to
   touch `app_shell.dart`** — the sidebar is driven entirely by `PermissionsProvider.features`
   (fetched from the backend), so adding a `PermissionFeature` + routing is all that's needed for a
   feature to become reachable.
8. **Routing:** add a route constant + `routes` map entry in `lib/routes/app_routes.dart`. If the
   feature is reachable from the sidebar, also add a case to `resolveRoute()` for its
   group/feature-name pair. A details screen reached only by pushing from a list card (never from
   the sidebar) only needs the routes-map entry, not a `resolveRoute` case — see how
   `requisitionDetails` / `attendanceWorkshiftDetails` are wired.
9. **Register** the Repository (`Provider`) and Provider (`ChangeNotifierProvider`) in `lib/main.dart`.
10. **Verify:** run `flutter analyze --no-pub` and `dart format` on every touched file. Compare the
    issue count to the current baseline (see the note at the top of your session, or just re-run
    analyze before your changes to get a fresh baseline) rather than expecting exactly 0 — there are
    pre-existing unrelated warnings across the app. The bar is: introduce 0 *new* issues.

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
- Screens call this in `initState`'s post-frame callback, `await`ed, before fetching any data — and
  again in pull-to-refresh. Always pass `forceRefresh: true` from screens (permissions can change
  server-side between visits).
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
  older list screens (`WorkshiftsScreen`, `AttendanceSettingsScreen`, `RequisitionListScreen`) still
  have the un-gated version and *may* exhibit the same flash; fix it if you touch one of them, don't
  go out of your way to fix others proactively.

---

## 4. Routing & Navigation

- `lib/routes/app_routes.dart`: one `static const String` route constant per screen, a
  `Map<String, WidgetBuilder> routes` with one entry per route, and a `resolveRoute(groupKey, featureName)`
  function that maps a backend `(group, feature)` pair to a route constant (falls back to a generic
  `featureRoute()` composed path if no explicit case exists).
- The sidebar (built inside `AppShell`, driven by `PermissionsProvider.features`) calls
  `AppRoutes.resolveRoute(groupKey, featureName)` to get the route for each nav item and pushes it
  with `Navigator.pushReplacementNamed`. You only need to add a `resolveRoute` case for
  sidebar-reachable screens.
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
  see [§10](#10-known-gotchas--lessons-learned) on why), but the *widget* side is fully shared: use
  `CompanyFilterDropdown` (see [§6](#6-reusable-global-widgets)), which also auto-disables itself when
  there's only one company — required behavior for **every** company selector app-wide.
- **Cascading filters:** when one filter depends on another (department depends on location, if a
  location is selected), the *filter drawer* re-fetches the dependent list scoped by the parent's
  current selection, and clears the dependent selection when the parent changes. If a create/update
  *form* has the same fields but as independent selections (not literally "filter by"), decide per
  feature whether cascading still makes sense there — see the Workshifts case study for a worked
  example of doing it in both places consistently.

---

## 6. Reusable Global Widgets

All under `lib/widgets/`. **Check this list before writing a new filter/dropdown/card/dialog widget
— there's a good chance it already exists.**

### Filters — `lib/widgets/filters/`

| Widget | Use for |
|---|---|
| `SearchableDropdown` | Base single-select dropdown w/ optional search box and pagination (`hasMore`/`isLoadingMore`/`onLoadMore` → appends a "Load More" row). Read the gotcha in [§10](#10-known-gotchas--lessons-learned) before using its search box for anything server-side. |
| `EntityFilterDropdown<T>` | Generic single-select filter field bound to a `List<T>` — wraps `SearchableDropdown` and does the "match picked display string back to the model, extract its id" work via `displayText`/`idOf`/`onChanged(Object? id)`. Use for location/department/project/employee/etc. filters. |
| `CompanyFilterDropdown<T>` | Specialized `EntityFilterDropdown<T>` for company selectors specifically — **use this, not a raw `EntityFilterDropdown`, for every company dropdown** (filter drawer *and* forms). Auto-disables when `items.length <= 1`; defaults `label`/`icon`/`defaultValue` to `'Company'`/`Icons.apartment_rounded`/`'Select Company'`. |
| `FeatureFilterDrawer` | The `Scaffold.endDrawer` chrome every filter drawer needs — header/close button, skeleton while utils load, error card on failure, optional "Reset Filters" button. Pass your dropdowns as `children`. |
| `MultiSelectField` + `MultiSelectPickerSheet<T>` + `showMultiSelectPickerSheet()` | For a field whose payload is genuinely an array of **multiple** selected ids (rare — most "array in the API" fields still only ever hold one id in practice, see the Workshifts case study). The picker sheet is a bottom sheet with search/checkboxes/"Load More" that — unlike `SearchableDropdown` — updates *live* while open, if the caller wraps its `builder` in a `Consumer<YourProvider>`. |

### Cards — `lib/widgets/cards/`

| Widget | Use for |
|---|---|
| `InfoCard` + `InfoRow` | Read-only "detail" display sections (icon+title header, divider, list of label/value rows). `InfoRow` auto-distributes label/value column width based on relative text length (clamped 30/70) when both are plain text; pass `valueWidget` instead of `value` for a custom widget (badge, chip, etc.) in the value slot. `InfoCard.margin` is optional — omit it if you're spacing cards via an outer `Row`/`Column`, set it if cards stack in a plain vertical list. |
| `OutlinedInfoCard` / `OutlinedErrorCard` | Bordered info/error banners — used inside `FeatureFilterDrawer` for the utils-error state, and standalone elsewhere. |

### General — `lib/widgets/general/`

| Widget | Use for |
|---|---|
| `CustomSliverAppBar` | The app bar for every list/details screen — `title`, `subtitle`, `appBarBottomWidget` (search field, or a `TabBar` for details screens), `actions`. |
| `ModalHeaderSliverAppBar` | The header inside every `showModalBottomSheet` form/modal — icon, title (or `titleWidget`), close button. |
| `PaginationNavigationWidget` | The `bottomNavigationBar` for every paginated list — first/prev/next/last + jump-to-page field. Needs a `TextEditingController` (`jumpController`) and the provider's current/total page + nav callbacks. |
| `ExpandableFab` + `ActionButton` | Multi-action FAB (edit/delete/history/etc.) — pass 2+ `ActionButton`s as `children`. For exactly one available action, use a plain `FloatingActionButton` instead (see any `_buildFab` in the codebase for the "1 action → plain FAB, 2+ → ExpandableFab" branch). |
| `NoPermissionDialog` | See [§3](#3-permissions). |
| `GenericSkeletonLoader` / `SkeletonLoaderCard` | List/card loading placeholders. |
| `chips.dart` (`GenericChip`, `SolidColorChip`, `OutlinedChip`, `DualLabelChip`) | Status/label pills throughout cards and headers. |
| `text_item_display_widgets.dart` (`TitleValueText`, `LabelValueText`, `IconLeadingRow`, `TabHeader`) | Inline label/value text and `TabBar` tab labels (`TabHeader(title:, icon:)`). |
| `show_toast_message.dart` (`CustomToast`) | Every success/error/warning toast — `CustomToast.showToast(message, type: ToastType.success/error/warning/info)`. |

### Forms & Dialogs

| Widget | Use for |
|---|---|
| `CustomTextFormField` (`lib/widgets/forms/`) | Every text field — search boxes, form inputs, date/time picker triggers (`isReadOnly: true` + `onTap:`). |
| `DeleteDialog` / `ActionConfirmationDialog` (`lib/widgets/dialogs/confirmation_dialogs.dart`) | Delete confirmation and generic confirm-with-optional-form dialogs. |

### Audit History — `lib/modals/`

| Widget | Use for |
|---|---|
| `AuditHistoryModal` | The feature-wide "model history" browser (year → month → date → entries drill-down) driven purely by a `baseEndpoint` — it manages its own fetching. Requires `PermissionAction.auditViewModel`. |
| `AuditHistoryByIdModal` | Single-record audit trail — the *caller* owns fetching (pass `fetchAuditHistory`, `data`, `status`, `error` from the provider) since it needs a specific record id. Requires `PermissionAction.auditView`. |

---

## 7. Screen Patterns

### List screen

Shape (see `workshifts_screen.dart` / `attendance_settings_screen.dart` / `requisition_list_screen.dart`):

- `StatefulWidget` with a search `TextEditingController` (+ debounce `Timer`, ~800ms) and one
  `TextEditingController` per filter that has a search box.
- `initState`'s post-frame callback: `provider.resetDataAndState()` → `checkActionPermissions(forceRefresh: true)`
  → bail if `!hasViewPermission` → `fetchUtils()`.
- `build()`: `AppShell(currentRoute:, endDrawer: _buildFilters(), bottomNavBar: <PaginationNavigationWidget if non-empty>, floatingActionButton: _buildFab(), child: RefreshIndicator(child: CustomScrollView(slivers: [CustomSliverAppBar(...), ...status-driven sliver...])))`.
- The status-driven sliver is an `if/else if` chain over provider status fields, roughly in this
  order: `!hasViewPermission` → `NoPermissionDialog`; `utilsStatus == loading` → skeleton;
  `utilsStatus == error` → error text; (feature-specific: `selectedCompany == null` → prompt);
  `listStatus == error` → error text; `listStatus == empty` → empty state (+ create button if
  `hasCreatePermission`); `listStatus == initial` → blank; else → the list itself.
- FAB: gate each action on its own permission; 1 available action → plain `FloatingActionButton`,
  2+ → `ExpandableFab`.
- List cards: wrap in `InkWell` with `onTap` pushing the details route if the feature has one (see
  [§4](#4-routing--navigation)); `PopupMenuButton` for Edit/Delete/View History, each item gated on
  its permission.

### Details screen (with tabs)

Shape (see `workshift_details_screen.dart`, or `asset_details_screen.dart` for a version with
permission/data-driven *dynamic* tabs instead of a fixed set):

- Own `StatefulWidget` + own `ChangeNotifier` provider (separate from the list provider — even if it
  checks the exact same permission requests, this keeps "opening a details page" from mutating
  whatever the list screen is currently filtered to, and lets the details screen check permissions
  fresh and manage its own paginated sub-lists independently).
- Outer screen: `TabController` (`with SingleTickerProviderStateMixin`, `with TickerProviderStateMixin`
  if tabs are dynamic), permission-status gate (see [§3](#3-permissions)), then
  `Scaffold(body: NestedScrollView(headerSliverBuilder: [CustomSliverAppBar(..., appBarBottomWidget: TabBar(...))], body: TabBarView(children: [...])))`.
- Each tab is its **own** `Scaffold` (its own `floatingActionButton`/`bottomNavigationBar`) nested
  inside the `TabBarView` — this is the standard, working pattern for per-tab FABs/pagination bars in
  this codebase, not a hack.
- "Details" tab: read-only `InfoCard`/`InfoRow` sections + a FAB for Edit/Delete/Audit History (each
  gated on its own permission). Edit reuses the list screen's create/update form modal.
- A paginated related-list tab (e.g. "Assigned Employees"): identical shape to a list screen's body —
  search field, `PaginationNavigationWidget`, skeleton/error/empty states, `SliverList.builder`.
- After a mutating action (edit/delete) on the details screen, also refresh the **list** provider
  (`context.read<XProvider>().fetchX()`) so the list isn't stale if the user navigates back — the two
  providers don't share state, so this has to be explicit.

### Form modal

Shape (see `WorkshiftFormModal` in `workshifts_screen.dart`, `AttendanceSettingsFormModal`,
`RequisitionFormModal`):

- `showModalBottomSheet<Map<String, dynamic>>(useSafeArea: true, isScrollControlled: true, requestFocus: false, builder: ...)`.
  The modal itself does **not** call the create/update API — it validates locally and
  `Navigator.pop(context, payloadMap)`; the *caller* awaits the result and calls
  `provider.createX(result)` / `provider.updateX(id, result)`.
- `isEdit` + optional `xId`/`initialData` constructor params select create vs. edit mode. Edit mode
  fetches its own full detail on open if the list/caller only has summary data (see the Workshifts
  case study for the tradeoff here).
- `SafeArea(child: Padding(bottom: MediaQuery.of(context).viewInsets.bottom + 8, child: CustomScrollView(slivers: [ModalHeaderSliverAppBar(...), ...form fields...])))`.
- Submit button calls a local `_submit()` that does field-by-field validation via
  `CustomToast.showToast(msg, type: ToastType.warning)` + early return (not a `Form`/`FormState`
  validator chain, for these multi-section modals — though `Form`+`GlobalKey<FormState>` is used
  where per-field validators pull their weight, e.g. `AttendanceSettingsFormModal`), then
  `Navigator.pop(context, payload)`.

---

## 8. Provider Patterns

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
- **`resetDataAndState()` / `resetState()`:** every provider has one, called from the screen's
  `initState` before the first fetch — resets every field to its `initial` value. Keeps re-entering a
  screen (e.g. via bottom nav) from showing stale data from a previous visit while the fresh fetch is
  in flight.

---

## 9. Model Conventions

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

## 10. Known Gotchas & Lessons Learned

- **`SearchableDropdown`'s search box has no `onChanged`/`onSearchChanged` hook.** The
  `TextEditingController` you pass is only used internally by `dropdown_button2` to client-side-filter
  whatever page is *already loaded*. If you need the search text to actually hit a server-side
  `?xxx_search=` param (which is the whole point once a list is paginated), attach your own
  `controller.addListener(...)` in `initState` and debounce a provider call from there — see
  `_onFilterLocationSearchChanged` / `_onLocationSearchChanged` in `workshifts_screen.dart`. This was
  a real shipped bug in the first version of the Workshifts filters (the debounce `Timer` fields
  existed, nothing ever triggered them) — don't repeat it.
- **`SearchableDropdown`'s "Load More" pagination closes the menu on tap**, same as selecting any
  other item — `dropdown_button2`'s menu is a `Navigator` route that snapshots its items when it
  opens, so newly-appended items only show up the *next* time the dropdown is reopened, not live.
  Accepted limitation for single-select filter/form dropdowns. If you need a picker that appends live
  while staying open, use `MultiSelectPickerSheet` instead (a bottom sheet, not a dropdown route) —
  wrap its `builder` in a `Consumer<YourProvider>`.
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
- **Compare analyzer output to a baseline, not to zero.** This app has ~53 pre-existing
  warnings/infos unrelated to any given feature (unused imports in unrelated files, a few
  `curly_braces_in_flow_control_structures` infos, etc.). Get a baseline count before your changes;
  your bar is 0 *new* issues, not 0 total.

---

## Case Studies

Feature-specific context that doesn't generalize, kept here in case it's useful when touching these
features again — not required reading for unrelated feature work.

### Workshifts (`lib/screens/attendance/workshifts_screen.dart`, `workshift_details_screen.dart`)

- All ids (`company`/`department`/`location`/`repeat_late_schedule`) are integers, parsed and sent as
  such — the create-request sample's UUID-looking placeholders were treated as a documentation
  inconsistency (see [§10](#10-known-gotchas--lessons-learned)).
- `repeat_late_schedule` is a plain digits-only text field labeled "Repeat Late Schedule (Count)",
  defaulting to `'0'` — no label mapping exists for its values because the API doc never gave one
  (`// 1,2,3,` with no further explanation).
- `is_24_hour_shift` is **not shown in the create/update form** (explicit instruction) but is still
  sent in the payload — `false` by default for new workshifts, preserved as-is (not forced false) when
  editing an existing record that already has it set, so editing unrelated fields can't silently flip
  it. It's still shown read-only in the Details tab.
- Company/Location/Department are single-select (`EntityFilterDropdown`/`CompanyFilterDropdown`) in
  **both** the filter drawer and the create/update form — not `MultiSelectField`, despite the API
  fields being arrays (see [§10](#10-known-gotchas--lessons-learned)). Department is scoped by the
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
  `AttendanceSettingsRepository.fetchSettings`'s doc comment.
- `tracking_methods` and `day_choices` are label maps from the utils response
  (`Map<String, String>`), used to render both the multi-select checkboxes in the form and the
  human-readable values in the Details view — a good model for any feature with a small fixed set of
  labeled choices that isn't worth a full paginated-entity dropdown.
- Migrated (see [§5](#5-the-utils--filter-convention)/[§6](#6-reusable-global-widgets)) to
  `FeatureFilterDrawer` + `CompanyFilterDropdown` for its single company filter.

### Requisition Management (`lib/screens/requisitionManagement/`)

- Predates the `FeatureFilterDrawer`/`EntityFilterDropdown`/`CompanyFilterDropdown` widgets — still
  uses its own hand-rolled filter drawer (more filters than most features: project/status/priority/
  createdBy/date-range), and its own hand-rolled company-match logic. Worth migrating if you touch
  this file, but it's a bigger lift than the single-company-filter migrations already done.
- Has a genuinely separate `requisitionList` vs `requisitionDetails` `PermissionFeature` (most
  features, including Workshifts, use one feature key for both list and details) — check the actual
  permission registry rather than assuming one pattern.
- `RequisitionDetailsProvider` is the reference example for a details provider with *many* more
  action permissions than the standard six (approve/reject/override/submit/export/excelExport) and
  for PDF/Excel export via a `DownloadManager`.

### Asset Management (`lib/screens/assetManagement/asset_details_screen.dart`)

- Reference example for a details screen with **dynamic** tabs (only shows the Meter/Fuel/Work Log
  tabs the asset's category actually requires, plus Maintenance Plans if the user has that
  permission) instead of the fixed-tab-count approach Workshifts uses — needs
  `TickerProviderStateMixin` (not `SingleTickerProviderStateMixin`) and a `_rebuildTabs()` that
  recreates the `TabController` when the tab count changes.

---

## 12. Exemplar File Map

| Building... | Look at |
|---|---|
| A new list screen from scratch | `lib/screens/attendance/workshifts_screen.dart` |
| A new details screen with fixed tabs | `lib/screens/attendance/workshift_details_screen.dart` |
| A new details screen with dynamic/conditional tabs | `lib/screens/assetManagement/asset_details_screen.dart` |
| A create/update form modal | `WorkshiftFormModal` in `workshifts_screen.dart`, or `AttendanceSettingsFormModal` in `attendance_settings_screen.dart` |
| A provider with many action permissions + file export | `lib/providers/requisitionManagementProviders/requisition_details_provider.dart` |
| A singular-record-per-company (not list) feature | `lib/providers/attendanceProviders/attendance_settings_provider.dart` + its screen |
| Paginated utils sub-lists + cascading filters | `lib/providers/attendanceProviders/workshifts_provider.dart` |
| Read-only detail display sections | `InfoCard`/`InfoRow` usage in `workshift_details_screen.dart` or `attendance_settings_screen.dart` |
