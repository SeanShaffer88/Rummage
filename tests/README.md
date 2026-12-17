# Rummage tests

The 1.15.0 suite totals 167 offline Lua cases. Added groups cover category explanations and canonical previews, stable per-category profile pins, named kit merges and atomic settings imports, specialty-slot capacity diagnostics, controller ownership/foreground/typing/identity guards, and the native visual query editor. UI fixtures exercise fonts 6, 12 and 24 at a 640×480 viewport. Guard mutations must fail the relevant regression before restoration. Live verification was deferred; these mocks do not qualify real input propagation, taint or server timing.

Offline tests: every addon file is loaded under **Lua 5.1** (via `lupa.lua51`) against a
small fake WoW client (`wowstub.lua`) — a stub, not a game emulator.
An installed Lua 5.1 executable can run the same suite without lupa: set `LUA51`
to its full path, then run the commands below. An explicitly selected interpreter
is required to report Lua 5.1 and failures do not fall back to another runtime.
`tests/harness.lua` is shared by both runner paths.

    pip install lupa
    python3 -I tests/run.py        # compile all files + run tests/cases.lua
    python3 -I tools/check.py      # full gate: TOC lint, headers, luacheck (if installed), tests

What is covered: compile of every file and TOC membership; addon boot and window open;
scale-grip math (both corners, fixed edges, clamp, Shift snap, readout, lock/combat);
pending-layout badge; per-view layouts; SavedVariables sanitizing and v3→v4 migration;
settings export/import and profile round-trips; junk sale safeguards, log and buyback;
stale data; saved searches; keyboard navigation (including search focus and combat);
`/rum apicheck`, inventory CSV, auto-profile, tooltip secret-value guard, upgrade stat diff,
Guild Bank window (opens beside Bags, own geometry, tab queries and cache, deposit, withdraw
within limits, view-only away from the vault, sanitizing, tooltip counts); cached Bank and Guild Bank
opened away from the bank from the Bags header buttons (view-only, empty states, alt's guild),
and every slash command running without a Lua error.

What is **not** covered: real client behaviour. The stub fakes geometry for UIParent-anchored
frames only, has no taint, no real combat lockdown on protected buttons, and no real secret
values (tests simulate `issecretvalue`). Items marked *Unverified* in `Rummage/CHANGELOG.md`
need separate live checks on the declared Forever target (currently 1.60.1.71037).

Adding a test: append `test("name", function() local env, R = boot() ... end)` to
`cases.lua`. `env.__combat`, `env.__cursor`, `env.__shift`, `env.__now`, `env.__bags`,
`env.__addItem(bag, slot, id, count, def)` and `env.__settle(n)` drive the fake client.


The 1.12.0 suite adds a stateful inventory adapter for reserve sales: splits transfer
exact counts through a simulated cursor, placement and vendor acknowledgement,
including delayed/rejected requests. Native Tools cases exercise preview consent,
reserve removal, history filtering/paging/confirmed clearing, nine context callbacks,
font sizes 6..24 and bounded responsive geometry. This remains a mock client;
observed fixture acknowledgements are not claims about live server behavior.


The 1.12.1 followup suite has 122 cases. Buyback fixtures independently deliver
merchant-list, bag-quantity and money changes in different orders; they also model
wrong/no acknowledgements, stale identifiers, listener reentrancy, interruption and
UI Pending/Unavailable states. Expanded bank/mail/trade cases cover exact placement,
stack merging, delayed and rejected acknowledgements, lifecycle/session changes,
full targets, bound/changed source stacks, combat and cursor recovery. Publication
helper tests run separately: `python3 -I tools/tests/test_publish_release.py`.
All new scenarios are offline evidence; consult `docs/FOREVER-MANUAL-CHECKLIST.md`
for explicitly unperformed real-client checks.


The 1.13.0 planning suite totals 146 Lua cases, retaining all 122 earlier cases.
New stateful tests compare Restock's consent/capacity simulation with observed
source/cursor/destination execution, eager/deferred split timing, live deficit and
metadata changes. Rule/Vendor/Forecast and all four native Planning views are
covered, including font sizes 6..24 and explicit Unknown quantities. Publisher
checks remain the separate 19-case offline suite. No 1.13.0 live checks were run.

For a local tool, run `python -I tools/check.py --json` from the repository
root. The report includes the addon version, expected game build, any problems,
and the test exit code. Check logs go to standard error, so tools can parse the
single report on standard output. This checks the source against a simulated
client; it does not interact with a running game or its saved settings.

Run `python -I tools/check.py --metadata` to inspect the addon's build, file load order, and saved-setting names without running Lua or reading player settings. This prints one JSON report.


### Rummage audit refinements

The mock client covers settings import with automatic selling enabled, a missing
Guild Bank reply, and an equipment request with and without a matching result.
It does not prove live game behavior.

For an in-game check on the declared WoW Forever build:

1. Import a test settings string away from a merchant. Make sure the rules
   appear and the automatic selling box is clear. Review the rules before you
   turn automatic selling on.
2. Open the Guild Bank and switch between tabs you can view. Make sure the
   default window stays available if Rummage cannot confirm the tab contents.
   Do not move guild items for this check.
3. Use disposable equipment. Try Equip while you hold an item. The held item
   must stay on the cursor. Then try Equip with an empty cursor. Check that
   confirmation appears only for the item in the correct equipment slot.
   If a bind prompt appears, cancel it once and check that there is no
   success message.
