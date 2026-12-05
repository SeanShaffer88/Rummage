# Engineering pillars — enforcement map (1.16.0)

How the four runtime pillars are enforced in this codebase, and which offline
tests lock them in. All tests run under Lua 5.1 via `tests/run.py` (173 cases).

## 1. Zero-GC & event-driven runtime

- No idle polling: every `OnUpdate` exists only for an active drag, an active
  item move, or the debug overlay (`/fdebug`). The core scheduler frame hides
  itself when its job map is empty (`Core.lua`); sale/buyback/mail-transfer
  tickers are `C_Timer.NewTicker`, not `OnUpdate`.
- The list refresh pipeline (`UI:Refresh`) reuses module-level scratch arrays
  and pooled entries/pairs (`Items.lua`); the per-refresh selection snapshot is
  a reused scratch table (1.16.0); `Search:Compile` and `Columns:Comparator`
  memoize by query string / sort key with bounded caches.
- **Guard test:** "pillar guard: idle runtime has no visible OnUpdate loop"
  fails if any visible frame keeps an `OnUpdate` script while idle.

## 2. Strict 16001 API & taint immunity

- Container/item APIs go through `Compat.lua`, which prefers `C_Container` /
  `C_Item` and falls back to legacy globals only where the client still has
  them; `/rum apicheck` reports what the live client actually provides.
- Async item data is event-driven (`GET_ITEM_INFO_RECEIVED` /
  `ITEM_DATA_LOAD_RESULT` + explicit `C_Item.RequestLoadItemDataByID`);
  tooltip reads are `pcall`-wrapped and secret-value-guarded
  (`issecretvalue` / `canaccessvalue`).
- Pet/mount summoning uses `C_PetJournal` / `C_MountJournal` under `pcall`.
- Every protected mutation (moves, sales, buyback, bindings, sizing, equip)
  checks `InCombatLockdown()` first; layout changes that must wait are queued
  behind `PLAYER_REGEN_ENABLED` via the pending-layout badge.
  Blizzard-function observation uses `hooksecurefunc` only (never insecure
  hooks), so `ADDON_ACTION_BLOCKED` cannot originate from this addon.
- **Guard test:** "pillar guard: combat refuses protected mutations and
  PLAYER_REGEN_ENABLED applies pending work".

## 3. Mega-suite coexistence / modular toggles

- Every functional module has an independent setting: upgrade popup, minimap
  (LibDBIcon + LibDataBroker), tooltip counts, all-characters search, guild
  bank window, mail/trade transfer, auto-sell, auto-repair, currency footer,
  keyboard/gamepad navigation, conflict warnings. Blizzard bag/bank/guild-bank
  replacement can be disabled individually for players who keep native frames
  or run OneForAll / Leatrix Plus / EllesmereUI bag modules.
- Access points: `/rum config`, addon compartment (left-click bags,
  right-click settings), minimap button, LDB launcher.
- **Guard test:** "pillar guard: functional modules toggle independently
  without touching core state".

## 4. Resilient state & multi-scale UI

- `RummageDB` is versioned (`DB_VERSION = 7`) with sanitizing migrations on
  load; every value is type-checked, clamped or dropped, so hand-edited or
  cross-version WTF files cannot corrupt state. Covered by the
  "sanitizer repairs garbage and migrates a v3 database" test.
- Per-character profiles (`profilePerChar` / `charProfiles`) and context
  auto-profiles (spec / zone) re-apply out of combat only.
- Window geometry clamps to the screen at every scale; resize/scale grips
  snap (Shift) and the footer/header reflow at narrow widths and large fonts.
- Colorblind-safe quality tags (`[Rare]`-style text) are an optional setting;
  grid cells expose a full text description for controllers.
