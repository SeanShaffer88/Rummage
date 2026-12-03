# Rummage Roadmap Implementation Contract

Baseline `dd44159`; target Forever `1.60.1.71037`, Interface `16001`, Lua `5.1`.
All roadmap capabilities are authorized. Architect specifications require the
controller's approval before affected implementation. Mockups must be shown
before visual coding. The user explicitly deferred live verification for now.
No client launch, live inventory manipulation or live claim is authorized.

## Capability Map and Build Order

| Stable Module ID | Responsibility | Existing Providers |
| --- | --- | --- |
| category-tools | Membership explanations, category edit previews, ordered pins | Categories, Search, Items, RuleDiagnostics |
| kits | Named Keep/Restock configuration sets with reviewable merge | Junk, Restock, Core persistence |
| capacity-explanations | Compatible empty slots, merge capacity, blockers | InventoryPlan snapshots and metadata |
| controller-navigation | Explicit window/region focus and accessible actions | UI_Gamepad, UI_Input, existing UI host actions |
| query-editor | Visual clauses generating canonical Search queries | Search, category-tools preview |

Build order: category-tools; kits and capacity-explanations; controller-navigation;
query-editor after category explanation/preview tests pass. Dependencies remain
one-way: reusable logic does not call UI. Native Lua and existing WoW APIs only;
no dependency, telemetry, polling or import-time background work is added.

Assumptions: keep existing category semantics, settings-only named profiles and
shared category definitions. Pin preferences belong to settings and therefore
profiles; category definitions do not silently become profile-local. Kits edit
configuration only. Existing Mover/Restock remain the only movement engines.

## Phase 1: Category Tools — Controller Approved

### Membership and Preview APIs

Extend `Categories` or add one cohesive `CategoryTools` module composed from it.
Do not duplicate Search parsing or category predicates.

- `Explain(categoryID, entry)` returns `{ matched, source, query, explicit,
  pinned, pinRank, unknown, reason }`, or `nil, errorText`. Resolve current
  category through `Categories:Get`. Use its actual canonical filter inside
  protected calls. For custom definitions, independently report explicit item
  membership and canonical query match; preserve the existing rule that an
  empty query plus a nonempty manual item list matches only manual assignments.
  An empty query without manual items currently matches all; explain that fact.
  Built-ins explain their actual category rule. Plugin predicates may report
  `Plugin Predicate` and matched/unmatched; never invent their internal reason.
  Item metadata failures are Unknown, not a fabricated category decision.
- `Preview(categoryID, draftQuery, entries)` is read-only. Validate text using
  canonical `Search:ValidateQuery`, maximum 512 bytes and 16 nesting levels.
  Empty query remains supported for existing manual-only semantics. Compare
  current and proposed canonical membership, preserving explicit item
  assignments, and return copied item summaries in `added`, `removed`, `kept`
  plus counts and scope label. Never keep pooled UI entry references beyond
  the call. No category edit, junk rule or inventory action occurs.
- `ApplyPreview(token)` validates an opaque transient token against a private
  copied category identity/definition and draft. An edited/removed/reordered
  category or changed draft invalidates stale consent. Rebuild current preview
  scope before accepting if inventory changed. Commit only the query of the
  same stable category; invalidate Search and preview caches, then refresh.
  Other category fields and explicit assignments remain unchanged.

Explanations operate on the invoking window's category and inventory scope.
The preview labels its scope (Bags/Bank/Guild/All Characters; cached/live).
Search and chip filters do not silently hide potential category membership:
use the window's pre-search `allEntries` snapshot for category edit comparison.
If no inventory scope exists, show an explicit empty preview. Cached views
remain read-only for inventory but allow configuration editing.

### Stable Identity and Ordered Pins

Keep public sidebar IDs (`all`, `custom1`, `plugin:...`) compatible. Each
custom definition gains a stable persistent `uid`, unique within the account.
Allocate monotonically using a sanitized saved counter; reorder/rename keeps
the UID. Migrate definitions missing/duplicating IDs once without losing items.
Canonical preference keys are built-in/plugin IDs or `custom:<uid>`; never
key custom pins solely by their mutable numeric list position or display name.

Add `settings.categoryPins = { [stableCategoryKey] = { itemID, ... } }`.
Lists contain unique integral IDs `1..2147483647`, max 100 per category and
100 category lists. Reject invalid public mutations; sanitize malformed saved
lists deterministically. Missing items remain pinned for their return. Pinning
does not add category membership, change favorites or physically move items.

- `Pin(categoryID,itemID)` appends if absent, otherwise leaves order unchanged.
- `Unpin(categoryID,itemID)` removes only that ID.
- `MovePin(categoryID,itemID,delta)` moves one position (`-1` or `1`) within
  bounds. Return `true` on success; `false,errorText` for invalid input/state.
- `PinRank(categoryID,itemID)` returns rank or nil. Build one rank map per sort
  operation/revision; avoid scanning every pin list inside every comparator.

Within the currently selected category, pinned items precede unpinned items;
rank precedes favorites/new/column sort. Equal IDs (multiple stacks) fall back
to the existing strict comparator, preserving full-link/slot distinctions.
No pins means identical existing ordering. Grouped views preserve existing
group order; pins lead within each group. List and grid consume the same final
entry order. Search/bag/chip filters remain authoritative: pins reveal nothing
filtered out. Cross-character results remain view-only for item actions.

Persist pins with profile settings via existing SaveProfile/ApplyProfile.
Export/import adds explicit dynamic pin-list fields and custom UIDs to RUM1,
including a presence marker so exporting no pins clears them on round-trip.
Older strings lacking the marker preserve existing pins. Parse/validate all
new fields into private tables before atomic commit; malformed pins reject the
entire import without partial changes. Preserve unrelated settings and legacy
category semantics. Imported UID collisions must not attach another
category's pins: remap category UID and its imported pin key together or reject
ambiguous input. Deleting a custom category removes its current pin list;
profile snapshots may retain its UID as dormant data, never attach it to a
new category. New UID allocation must account for live and saved-profile keys.

### Native UI Contract

Use one lazy native Category Tools window with Explain and Preview views, not
another sale-rule window. Entry points: category context menu (built-ins,
customs and plugins), plus **Item Tools** in the header's search-history
dropdown for the selected or last-hovered copied item, reachable in list and
grid. Preserve native secure item-button use/click behavior; do not replace
ordinary item right-clicks. Show the selected item's name, pin rank and row
highlight before pin/explain actions.
Explain shows item, membership source, query/assignment and pin rank. Preview
shows draft query, Added/Removed/Unchanged counts and paged member changes.
Only custom categories enable Save Query; button requires current preview.
Pin controls are Pin/Unpin, Move Up and Move Down with explicit selected item.
Keyboard focus and full-text tooltips make clipped text discoverable. No item
dragging/mutation is required for configuration edits.

Follow `docs/mockups/roadmap-implementation.svg`. Match existing native theme.
Minimum viewport 640×480; reduce paged row count rather than fonts. Fonts 6..24;
control height at least `max(24,fontSize+12)`, measure full unbounded text.
Keep Close, Preview and Save visible. Reflow toolbars into additional rows when
needed; paging footer stays reachable. At insufficient viewport height, allow
bounded content scrolling instead of hiding actions. Clamp window on restore;
do not change global client scale or display settings.

### Phase 1 Acceptance Gates

Add stateful cases in `tests/cases.lua` using existing harness:

1. Manual-only, empty-all, query-only, combined assignment/query, built-in and
   throwing plugin explanations agree with the canonical category filter.
2. Query edits preview additions/removals without mutating categories, junk,
   inventory or retained UI pools. Invalid/mutated/stale token cannot save.
3. Pins sort correctly in list/grid, grouped/ungrouped, ascending/descending,
   combined/uncombined stacks and cross-character searches. Hidden/nonmember
   items stay hidden; equal entry comparator remains strict.
4. Rename/reorder/delete/add category never transfers pins to another category.
   Save/reload, two profiles, export/import, empty marker and older RUM1 all
   retain specified behavior. Duplicate/invalid/oversized IDs reject or sanitize
   as defined; failed import leaves previous state byte-for-byte equivalent.
5. Native callbacks open correct invoking window/category, select correct item,
   page rows, toggle/reorder pins, preview and save only current drafts. Exercise
   640×480, 1024×768 and font sizes 6,12,24 with primary controls reachable.

## Phase 2: Named Kits — Controller Approved

Add a cohesive `Kits` provider; UI composes it in Planning's Restock surface or
an adjacent Kits view. Existing `Restock`, `Junk`, `InventoryPlan` and `Mover`
remain canonical for quantities, reserves, preview and execution.

Persist `db.kits` as named configuration snapshots, maximum 32 kits, each with
name (trimmed 1..64 bytes), kind (`Role`, `Profession` or `Custom`), optional
description (maximum 256 bytes), `keep` and `targets` maps. IDs and quantities
follow current `1..2147483647`, `1..1000000`, 500-per-map contracts. Names are
unique; reject duplicate Save unless explicit overwrite. Definitions are
account-wide and outside settings-only profiles, like existing Keep and
Restock quantities. Import/export includes kits with a presence marker,
preserves legacy strings without that marker, and validates before commit.
Consent tokens and inventory snapshots are never persisted or exported.

- `Save(name,kind,keep,targets,overwrite)` validates/copies the whole input,
  then commits one definition. `SaveCurrent` copies current account values.
  Enable practical named role/profession presets by saving configured lists
  such as Tank, Raid or Alchemy; do not invent supported Forever item IDs,
  recommend quantities as verified facts, or ship empty presets as complete
  usable content. Users can create/edit kit entries using existing item-ID
  and quantity editors. Provide a clear Save Current shortcut.
- `Preview(name,replaceExisting)` returns an immutable review token plus
  added/unchanged/conflicting rows for Keep and Restock separately. Default
  merge preserves every existing nonnil quantity and unrelated ID. Optional
  Replace Conflicts overwrites only IDs contained in the kit, never removes
  unrelated overrides. If a retained Keep exceeds a selected Restock target,
  explain that reserve/target relationship; do not silently lower either.
- `Apply(token)` compares a private kit definition and both current maps to
  their reviewed snapshots, validates final merged maps/caps atomically,
  and rejects stale or mutated consent. Success replaces both maps together,
  invalidates Restock.latest and all related Planning previews, emits existing
  refresh/change signals. It never calls Execute, starts Mover, sells, repairs
  or requests guild/mail/trade operations. Busy operations reject kit apply;
  do not change their live plan underneath them.
- `Delete(name)` removes only that definition after explicit UI confirmation;
  it does not clear current Keep/Restock values.

UI: named kit chooser, Kind, Save Current, Edit/Delete, Preview Merge and
Replace Conflicts toggle. Show exact old/proposed values and preserved
overrides. Apply Kit opens explicit configuration confirmation and applies only
the current preview. Label account-wide configuration and state that bank
withdrawals require a separate Restock preview/confirmation.

Acceptance: save Tank/Alchemy examples with actual test-fixture item IDs;
duplicate save rejection/explicit overwrite; default merge preserves both
existing and unrelated values; reviewed replacement changes only overlaps;
invalid/capped input and stale maps/kit/token produce zero changes; fresh
apply updates both maps and invalidates old Restock consent; definition
deletion preserves live quantities; export/import, empty marker and legacy
string paths; native chooser/edit/review/confirmation at fonts6..24. Assert no
inventory mutation APIs are called by any kit method or UI callback.

## Phase 3: Capacity Explanations — Controller Approved

Extend existing InventoryPlan, not a second simulator. A pure
`ExplainCapacity(source,destinationSnapshot)` reports compatible unlocked
empty-slot count, full-link merge-room units, compatible empty-slot unit
capacity, incompatible empty slots, locked destinations and Unknown metadata
reasons. `source` is one captured full-link entry with stack/family metadata.
Only count destinations accepted under the same predicates as `Destination`;
factor those predicates into shared private helpers if needed. Exclude source
coordinates for overlapping snapshots. Never interpret raw free-slot count as
capacity for every item. Do not aggregate distinct variants into one merge
capacity or multiply a total item quantity by an unrelated stack limit.

`Forecast` rows and Restock preview diagnostics may attach these summaries for
representative selected full links, explicitly labelled independent capacity,
not a promise every source can consume the same slots simultaneously. The
existing Allocate result remains the authoritative combined forecast.
For blocked moves list concrete reasons: locked, wrong family, full stack,
unknown stack/family/quantity, closed bank, no compatible slot or exact split
unsupported. Unknown remains explicit; never fill it with zero known capacity.

UI: Forecast exposes selected-item compatible slots, merge units and blocker
detail through current paged rows/full-text tooltips or a native details panel.
Preserve net carried-slot sign and temporary split-slot reporting. The summary
can be larger than a compact footer; do not cram explanatory text into it.

Acceptance: normal/herb/quiver-family fixtures, full and partial stacks,
same-ID/different-full-link variants, locked sources/destinations, missing
stack/family data, bank closed, overlapping source coordinate and exact split
unsupported. Compare counted compatible capacity to canonical Destination/
Allocate oracles. Snapshot remains deeply equivalent before/after explain.
Multiple sources competing for one slot never produce a summed executable
claim. Existing forecast and Restock execution tests remain unchanged/passing.

## Phase 4: Controller Navigation — Controller Approved

Extend UI_Gamepad/UI_Input and existing native host callbacks. Keep one active
visible owner (`R.gamepadUI`) and explicit focus region: Items, Categories,
Actions. Add an on-screen focus label and selected-control border, showing
button hints for the active region. Switching windows changes ownership
explicitly, not according to a stale hidden frame. Hide/close selects another
visible owner or releases ownership; reconnect/settings toggles resynchronize.

Retain current basic mappings for D-pad movement, shoulders paging, PAD1
activation, PAD2 back, PAD3 favorite and PAD4 junk in Items. Add explicit
window cycling and region cycling via supported additional gamepad buttons
(for example PADBACK and PADSTART); expose their hints and provide a native
focus-region action so the workflow does not depend on an undocumented button
code. Unsupported buttons propagate. In Categories, D-pad selects category and
PAD1 applies it; Items can retain existing list left/right category shortcuts.
In Actions, D-pad selects an available visible action and PAD1 invokes its
existing callback. Scope the initial action list to Open Category Tools,
Planning, Search, View Mode and Close: no new one-press sale/transfer/kit/apply
consent bypass. Existing actions keep their own availability guards.

Search focus or any other focused edit box must prevent controller navigation
and mutation. Check available global keyboard-focus API and owned edit fields;
if capability cannot be established, fail to browsing-safe behavior rather
than stealing typing. Combat causes button handlers to return unhandled with
no item mutations; preserve protected-call restrictions on enable/propagation.
Do not claim propagation is certified from mocks. Clear invalid pooled item
selection after refresh, or remap by a stable source identity; never use a
recycled entry that now points at another item. Cached/all-character views
allow navigation/explanations but no inventory use, junk or favorite mutation
through controller. Visible focus must remain reachable after page/filter
change and both list/grid layout changes.

Acceptance: two and three visible windows, owner hide/close, explicit cycling,
Items/Categories/Actions activation, list/grid/page edges, empty and missing
selection, refresh after item movement, search/other edit focus, combat
entry/exit, disconnected/disabled gamepad, absent APIs and throwing optional
methods. Unhandled input returns false and no mutation/blocked protected API
calls occur. Native focus border/label/hints match logical owner and region
at fonts6..24. Real controller feel/taint remains explicitly unperformed.

## Phase 5: Canonical Query Editor — Approved; Follows Phase 1 Acceptance

Add a small native clause editor within Category Tools Preview; retain direct
query editing. Use one shared pure serializer (`Search:BuildQuery(clauses)` or
cohesive QueryBuilder module) returning `query` or `nil,errorText`; evaluation
always goes through existing canonical Search. No new query parser.

Support an ordered AND list of at most 8 clauses: Name Contains, Quality
(`=`, `>=`, `<=`), Type Contains, Item Level comparison and Equipment Set
Contains. Use exactly the canonical tokens currently accepted by Search;
verify numeric quality token grammar before coding. Each clause has explicit
type/value/operator validation; numbers finite bounded nonnegative integers,
text trimmed maximum128 bytes, final query maximum512. Quote spaces and
syntax-sensitive text correctly. If canonical parser cannot represent a
literal containing quote characters, reject it with clear guidance rather
than emitting a changed query. Never silently interpret a user literal as OR,
NOT, a grouping expression or a keyword. Existing custom query plugins remain
available in text mode without invented visual controls.

Generate Query writes only the draft text, invalidates prior preview consent
and shows the exact expression. Preview uses Phase1's same membership delta;
Save Query remains separate consent. Complex arbitrary text is not parsed
back into guessed clauses: show Text Mode and retain original expression
unless the user explicitly replaces it with generated clauses.

Acceptance: generated query equals canonical evaluation for ordinary and
quoted terms, empty values and unsupported characters reject, numeric limits
and malformed operators reject, final bounds enforced, text→visual switch
preserves text until explicit generation, clauses never enable junk rules or
alter inventory. Native add/remove/edit clause callbacks, preview and save
exercise fonts6..24 and minimum viewport with paging/scroll as necessary.

## Shared Verification and Boundaries

Canonical commands from repository root: `python -I tools/check.py`,
`python -I tools/tests/test_publish_release.py`, and `sh tools/package.sh`
(dry run). Select the already verified Python 3.14 interpreter with
`lupa.lua51`; Python 3.15 lacked the binding in the earlier audit. Use toolkit
`Invoke-DevBuild.ps1` with that verified executable/argument array for logs.
Read selected helper help before first use. Pin actual exit codes and exact
artifact paths; do not claim a test ran based on its presence.

Always preserve existing tests, unrelated work, stable API fallbacks and
consent/session guards. Never execute imported Lua/settings, add hidden network
operations, launch the client or bypass combat restrictions. New modules have
GPL-3.0-or-later headers, TOC entries and consumption through the actual addon
boot. No external package extraction is warranted for this cohesive addon.

Final completion requires independent final diff review, passing offline
checks, packaged source verification and passing PR/main CI. The user deferred
live verification; record it as unperformed rather than blocking the authorized
offline delivery or claiming real-client qualification.
