# Rummage Roadmap Verification

Target declaration: Forever `1.60.1.71037`, Interface `16001`, Lua `5.1`.
Implementation baseline: `dd44159`. Version `1.15.0` implements the complete
roadmap below and passed its offline gates. The user explicitly deferred live
verification. A source version and a local package do not imply publication.

## Evidence Record

| Field | Value |
| --- | --- |
| Final Runtime Source Revision | `6a8b55a2ed62fc9a967b6010a31d6cf43cc41577` |
| Full Offline Gate | Pass: 167 Lua Groups, 41 Lua Files, Exit 0 |
| Publisher Helper Suite | Pass: 19 Cases, Exit 0 |
| Metadata Helper Suite | Pass: 1 Case, Exit 0 |
| Static TOC/Load Graph | Valid: 41 Modules, Interface 16001; Runtime Not Performed |
| Package Script | Pass: Actual `tools/package.sh`, Exit 0 |
| Packaged Source/Hash Verification | Pass: All 52 Member Bytes Match Source, Paths/TOC Checked, Exit 0 |
| Independent Final Source Review | Approved: All Five Capabilities; 169 Literal Pairs Examined |
| Independent Final Package Review | Approved; Exit 0, 52 Members, CRC/Paths/TOC/Source Correspondence |
| PR CI / Merged Main CI | Tracked separately by [GitHub CI](https://github.com/SeanShaffer88/Rummage/actions/workflows/ci.yml); controller verifies PR and merged-main checks before delivery |
| Live Forever Checks | Deferred By User; Unperformed |

For each executed gate, replace its status with the actual command, exit code,
source revision and absolute evidence/artifact path. Do not substitute earlier
baseline tests for final changed-source verification. Record missing optional
tools and use explicit Unknown/Unsupported/Unperformed states where applicable.

### Final Commands and Logs

All Python commands used the existing
`C:\Users\Sean Shaffer\AppData\Local\Programs\Python\Python314\python.exe`
with `lupa.lua51` for addon execution. `luacheck` was not installed and was
reported skipped. No dependency was installed.

| Command / Check | Result | Exact Absolute Evidence Directory |
| --- | --- | --- |
| `python -I tools/check.py` | Exit 0; 167 Groups / 41 Lua Files | `C:\Users\Sean Shaffer\Repo\DevTools\runs\20261203T222344958Z-f39f2db157ae4194a06dd344ceb9b45e` |
| `python -I tools/tests/test_publish_release.py` | Exit 0; 19 Cases | `C:\Users\Sean Shaffer\Repo\DevTools\runs\20261203T222344970Z-196a4ab8588d41c783da4d5ccb941307` |
| `python -I tools/tests/test_check_metadata.py` | Exit 0; 1 Case | `C:\Users\Sean Shaffer\Repo\DevTools\runs\20261203T222344980Z-fd5b8bc7848049e6992f9f3ee0ccd5f9` |
| Actual Git Bash `tools/package.sh`, Repeated After Runtime Commit | Exit 0; Identical ZIP Hash | `C:\Users\Sean Shaffer\Repo\DevTools\runs\20261203T222520795Z-51b6cfd46f32448a9267d40e1c328c98` |
| ZIP Member Byte Equality, Safe Paths, TOC and Hash Check | Exit 0; 52 Files | `C:\Users\Sean Shaffer\Repo\DevTools\runs\20261203T222442166Z-e338a49886eb453f9ff22851602224c6` |
| Supplemental 1024×768 Mock Layouts, Fonts 6/12/24 | Exit 0; 3 Contexts / 0 Failures; Separate From 167 Groups | `C:\Users\Sean Shaffer\Repo\DevTools\runs\20261203T223128048Z-a2b183daa2e5483aaf8e84664c6a297e` |

The packaging executable was `C:\Program Files\Git\usr\bin\bash.exe`, with
local `PATH=/usr/bin:/bin:$PATH`, an exported `python3` function selecting the
same verified Python 3.14 interpreter, and explicit `/usr/bin/bash
tools/package.sh`. Earlier attempts selected the WSL `bash` alias (exit 1;
no installed distro), then lacked Unix tools on PATH (exit 127). The scoped
Git Bash PATH correction succeeded; no distro or dependency was installed.
The first corrected package run is also preserved at
`C:\Users\Sean Shaffer\Repo\DevTools\runs\20261203T222426798Z-effe3cc8e51f456a82c0a996adb4946d`.

Artifact:
`C:\Users\Sean Shaffer\Repo\Rummage-roadmap-20261203\dist\Rummage-1.15.0.zip`
contains 52 files and is 332908 bytes. SHA-256:
`D607B0B113BD84203D819FC23DC30C75744CAF491280E568DA69D5DA737FADA0`.
Checksum file:
`C:\Users\Sean Shaffer\Repo\Rummage-roadmap-20261203\dist\SHA256SUMS.txt`.

Static reports:
`C:\Users\Sean Shaffer\Repo\Rummage-roadmap-20261203\dist\final-static-addon.json`
and
`C:\Users\Sean Shaffer\Repo\Rummage-roadmap-20261203\dist\final-static-package.json`.
Both report valid structure. They do not establish installation, runtime,
upgrade or signature results. The member comparison predates the runtime
commit; the identical post-commit ZIP hash preserves its validity. Later
repository-documentation commits do not change the frozen addon/test tree.

Independent artifact review confirmed exact ZIP-to-working-checkout bytes.
Raw Git text blobs differ because the Windows checkout uses CRLF while Git
stores LF. Text content matched the runtime commit after newline normalization;
binary members matched exactly. Do not describe this as raw ZIP-to-Git-blob
byte equality.

Supplemental script:
`C:\Users\Sean Shaffer\Repo\Rummage-roadmap-20261203\dist\supplemental-layout-1024.py`
was created with command exit 0, then executed under the trusted harness.
Its three font contexts cover Category Explain/Builder controls and
generate/preview callbacks, Kits Save Current/Merge, Planning Forecast
capacity rows, contained primary controls/paged rows, and full controller
category hints/footer lanes. Independent review approved the script/results.
This measures mock geometry, not font pixels, game rendering or a controller
device. Source, canonical tests and ZIP remained unchanged.

PR body artifact (outside the addon):
`C:\Users\Sean Shaffer\Documents\Codex\2026-12-03\i-made-an-addon-called-rummage\rummage-roadmap-pr-body.md`,
created/updated by the controller with PowerShell `WriteAllText`, exit 0.

Mutation evidence deliberately removed a quality safety guard: the targeted
check exited 1 as expected at
`C:\Users\Sean Shaffer\Repo\DevTools\runs\20261203T222136356Z-918f8ebd1a204f2aadac9147882ddb01`.
Original bytes were restored before the final passing 167-group gate.

## Mockup Evidence

The controller rendered and displayed these review images using the existing
Chrome headless CLI, an isolated `dist/mockup-chrome-profile`, and no added
dependencies. Each render command exited `0`; the images were emitted with
the image-viewing tool. File presence was independently checked afterward.

| Review Image | Exact Absolute Artifact Path |
| --- | --- |
| Original Category Tools Proposal | `C:\Users\Sean Shaffer\Repo\Rummage-roadmap-20261203\dist\roadmap-implementation.png` |
| Kits, Capacity, Controller and Query Editor | `C:\Users\Sean Shaffer\Repo\Rummage-roadmap-20261203\dist\roadmap-next-phases.png` |
| Revised Reachable Item Tools and Selection | `C:\Users\Sean Shaffer\Repo\Rummage-roadmap-20261203\dist\roadmap-implementation-revised.png` |
| Final Query Builder New Clause Controls | `C:\Users\Sean Shaffer\Repo\Rummage-roadmap-20261203\dist\roadmap-next-phases-final.png` |

The revised Category Tools image supersedes the original for the phase-one
entry-point design. The final remaining-surfaces sheet supersedes its first
version for Query Builder controls. These are SVG design renders, not game screenshots,
implemented-UI evidence or real-client verification.

Category Tools source reconciliation: `UI_Menus:ShowHistoryMenu` exposes
**Item Tools**; `ShowCategoryMenu` exposes **Category Tools**. `CategoryUI`
provides **Explain**, **Preview**, **Save Query**, **Pin / Unpin**, **Move Up**,
**Move Down**, **Previous**, **Next**, and a Selected status label. This is
source evidence; callback/layout mock acceptance is recorded below, without a
claim about in-game rendering.

Kits/Capacity source reconciliation: `/rum kits` and **Role And Profession
Kits** in the header dropdown call `KitsUI:Show`. Actual controls include
**Choose Kit**, **Save Current**, **Overwrite: Off/On**, **Replace: Off/On**,
**Save Entry**, **Preview Merge**, **Apply Kit** and **Delete Kit**.
`/rum plan forecast` opens the existing Planning Forecast view; To Bank and
From Bank results append **Capacity Details** rows from
`InventoryPlan:ExplainCapacity`.

Earlier phase-two/three review approved Kits and capacity explanations, with
162 passing groups and a targeted kit-consent mutation that failed as expected.
The restored implementation is included in the final 167-group gate above.

Controller source reconciliation: the footer's **Focus: Items** button cycles
regions on left-click and inventory windows on right-click. `PADSTART` and
`PADBACK` provide optional region/window cycling. Categories/Actions use
D-pad selection, A activation and B return to Items. Their action list is
Category Tools, Planning, Search, View Mode and Close. Helper surfaces provide
**B: Back** only; typing and confirmation popups suspend inventory navigation.

Earlier phase-four review approved controller navigation, with 165 passing
groups and a guard mutation that failed as expected. The automatic non-item
focus tooltip correction is included in the final combined source and gate.

Query-editor source reconciliation: custom Category Tools exposes **Query
Builder** with Name Contains, Quality, Type Contains, Item Level and Equipment
Set Contains. The editor uses **New Clause**, **Add Clause**/**Update Clause**,
**Remove Clause** and **Generate Query**; Preview and Save Query remain
separate. `Search:BuildQuery` validates 1..8 dense clauses, 128-byte text values,
512-byte generated expressions, quality integers0..7 and item-level integers
0..1000000. Quality allows `=`, `>=`, `<=`; Item Level adds `>` and `<`.
Quotes/control characters are rejected instead of being interpreted as syntax.
Independent phase-five review approved the complete candidate; final combined
offline and local packaging results are recorded above. GitHub CI is tracked
separately; this local evidence record does not claim a CI pass.

## Offline Acceptance Checklist

### Category Explanations and Query Preview

- [x] Manual-only, query-only, combined and empty-all membership match the
  actual category predicate; built-in/plugin explanations state their limits.
- [x] Scope labels agree with invoking Bags/Bank/Guild/All Characters context;
  current search/chip/bag filters do not hide the edit preview's membership.
- [x] Preview does not mutate category definitions, junk rules, inventory or
  pooled window entries. Invalid and stale consent cannot save a query.
- [x] Actual menus, item selection, paging and Save callbacks match the guide.

### Ordered Pins and Persistence

- [x] List/grid and grouped/ungrouped ordering retain filtering and strict
  comparator behavior for combined/uncombined stacks and duplicate item IDs.
- [x] Rename, reorder, delete and recreate never transfer pins between custom
  category identities. Missing-item pins remain dormant for their return.
- [x] Reload and profile switching preserve profile-specific preferences while
  category definitions remain shared. Dormant profile identities are not reused.
- [x] Export/import round-trip, empty marker, legacy strings, malformed IDs,
  collisions and caps preserve the specified atomic behavior.

### Kits

- [x] Role and Profession kits save/edit/delete through real native callbacks.
  Duplicate replacement requires explicit overwrite.
- [x] Default merge preserves current and unrelated quantities; reviewed
  replacement changes only kit overlaps. Old/new values are visible.
- [x] Stale, mutated or oversized kit previews leave both maps unchanged.
  Successful apply updates both atomically and invalidates Restock consent.
- [x] Applying/deleting/exporting/importing kits makes no inventory API calls;
  definition deletion leaves current quantities intact.

### Compatible Capacity

- [x] Normal and specialty bags, full-link variants, partial/full stacks and
  locked slots agree with canonical Destination/Allocate behavior.
- [x] Unknown stack/family/quantity and unavailable bank access remain explicit.
  Snapshots remain unchanged after explanations.
- [x] Per-item independent capacity is not summed into a shared executable
  promise. Signed carried-slot effects and temporary split-slot needs remain.

### Controller Navigation

- [x] Active window and Items/Categories/Actions focus match visible labels,
  borders and actual callback routing across multiple windows.
- [x] Window close/hide, list/grid/page changes and refresh cannot reuse a
  stale pooled item selection for a different item.
- [x] Search and other edit focus, combat, disconnect/disable, absent APIs and
  throwing optional calls produce safe unhandled input without mutations.
- [x] Cached and cross-character views stay read-only for controller item
  actions; no action bypasses existing inventory confirmation.

### Visual Query Editor and Layout

- [x] Generated clauses match canonical Search evaluation. Unsupported literals,
  malformed operators, numeric errors and query limits fail clearly.
- [x] Text mode preserves complex queries until explicit generation; generated
  text changes only the draft and invalidates old preview consent.
- [x] Canonical Category Tools/Kits/Query Builder cases cover fonts 6, 12 and
  24 at 640×480; the full controller-focus context specifically covers font24
  at 640×480. Separate supplemental 1024×768 contexts cover fonts 6/12/24 and
  the controls/callbacks listed above. These are mock-geometry checks only.
- [x] Full text remains available through tooltips; final source labels and
  entry points are reconciled with the user guide.

## Live Checklist — Deferred, Not Required for This Offline Delivery

No live operation is authorized by this checklist. A later explicitly
authorized session must select the client and test character and record their
actual build, enabled integrations, display scale, controller and inventory
context before execution.

- [ ] Real category/pin menus, fonts, docking and resolution recovery.
- [ ] Real input propagation, controller ownership/focus and combat/taint.
- [ ] Real bank/server acknowledgements and failure recovery using owned test
  items; kits still require separate Restock consent.
- [ ] Representative idle CPU/memory and inventory-event load measurements.
- [ ] Actual packaged addon installation/loading on the selected client.

Mock callbacks and structural checks cannot establish these live outcomes.
