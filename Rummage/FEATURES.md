# Rummage — Features

The feature list for Rummage 1.18.0 for WoW Forever
(Interface 16001). For the short version see `README.md`; for
store-listing copy see `DESCRIPTION.md`.

Version and verification notes reviewed 2026-12-07 against the 1.17.0 source.
Rummage is by Malikor, GPLv3 or later.

## Category Tools, Kits And Controller Focus

- Explain built-in, custom and plugin category membership; preview custom query changes with explicit Added, Removed and Unchanged counts before saving.
- Pin and order item IDs per category. Pins follow stable category identity, settings profiles and reload without changing membership or inventory.
- Save named Role, Profession and Custom kits of Keep and Restock quantities; edit entries, preview preserved overrides or explicit conflict replacement and confirm configuration changes. Kits do not execute transfers.
- Read independent compatible-slot and full-link merge capacity details in Forecast, including bag-family, lock, split and Unknown states.
- Browse Items, Categories and safe Actions with an explicit controller owner, native focus/window controls, focus border and full context hints. Foreground helpers, typing, combat and native confirmations guard bag actions.
- Build up to eight literal AND clauses for name, quality, type, item level and equipment set. Arbitrary text stays unchanged until Generate; preview and query saving remain separate.

Usage and limitations: [Roadmap User Guide](https://github.com/SeanShaffer88/Rummage/blob/main/docs/ROADMAP-USER-GUIDE.md).

## The window

- **Bags and Bank in two windows** (bags + keyring in one, bank in its own), each with its own position, size and scale.
- **List view** (a configurable table) or **grid view** (icons with
  item level, count, favorite, junk, upgrade and quest badges — each
  badge individually toggleable, 1.16.0).
- Sort by any column (middle-click a header to cycle the grouping, 1.18.0); favorites, new and/or unequipped items pinned on top (1.17.0).
- Rarity-tinted icon borders in list and grid are each toggleable (1.18.0); the item name keeps its rarity color either way.
- Show, hide, reorder and resize columns (drag a header edge;
  right-click a header to toggle). Columns include Name, Qty, iLvl, Req,
  Type, Subtype, Slot, Bind, **Exp** (expansion), Vendor, Age, Location and
  Owner — sortable by any of them.
- Group by category, type, quality or bag, with collapsible group
  headers. Identical stacks can combine into one row.
- Movable, lockable; opacity control. Drag the header or the empty space under the item list to move the window (1.19.0). Drag either bottom corner to scale the whole window (1.4.0); drag the right or bottom edge to resize it. Shift-drag a grip to snap to 75/100/125/150%; a live percent shows while dragging; optional per-view size and scale (1.5.0). While "Lock window position" is on, the grips and edge handles are hidden (1.17.0).

## Finding things

- **Category sidebar** — All, Favorites, New, **Unequipped** (1.17.0),
  Equipment, Consumables, Trade Goods, Recipes, Quest Items,
  Bags & Ammo, Keys, Miscellaneous, Junk — with live counts, plus
  sub-filter chips per category (e.g. Cloth / Leather / Herb).
- **Custom categories** built from search queries, or by **dragging items
  onto them** (1.10.0); drop an item on **+** to start one. Give
  categories the same section name to group them.
- Set the category rail to one, two or three columns and place it left,
  right or automatically on the outer edge of docked windows.
- Click a bag icon to show only that bag. The last selected
  category is remembered, even across sessions.
- **Sync across windows** (1.17.0): with the setting on, the selected
  category and the search text follow across the open Bags, Bank,
  Guild Bank and all-characters views — and closing the main Bags window
  closes the other windows too (1.18.0). Footer bag icon strip optional (1.18.0).
- The search box remembers your **last 10 searches** (1.3.0).
- **Search all characters** (1.3.0): the "All" button beside the
  tabs makes searches run across every character's cached bags and
  bank, with an optional Owner column. Results are view-only in
  this mode.
- **Sort presets** (1.3.0): named combinations of sort, grouping
  and view settings, saved from the Preset button.
- The footer shows the **vendor value of the current view**
  (1.3.0), with the junk portion broken out.

### Search syntax (combine freely)

| Example | Meaning |
|---|---|
| `linen` | name, type, subtype or slot contains "linen" |
| `ilvl>20`, `ilvl:10-20`, `lvl<=30` | item level / required level |
| `q:rare`, `q>=uncommon` | quality (poor, common, uncommon, rare, epic, legendary) |
| `type:armor`, `sub:cloth`, `slot:head` | item type / subtype / equip slot |
| `exp:wrath` | expansion (name contains) |
| `tooltip:"soulbound"`, `tooltip:battle` | tooltip text contains (secret-safe, cached per item) |
| `count>5`, `bag:2` | stack size / bag number |
| `value>1g`, `ah>50s`, `tsm>2g`, `pawn>5` | vendor, Auctionator, TSM value; Pawn upgrade % |
| `#fav #new #unequipped #junk #upgrade #boe #bop #bound #gear #consumable #quest #trade #recipe #key #usable #set #pet` | keywords (plus any a plugin adds) |
| `a b` / `a & b` | AND |
| `a \| b` | OR |
| `!term`, `!(a \| b)` | NOT |
| `(a \| b) c` | grouping (1.10.0) |
| `"linen cloth"`, `name:"of the bear"` | quoted text keeps its spaces (1.10.0) |

## Items

- **Favorites** with 8 raid-marker icons. Star column: left-click sets
  the star, middle-click or Ctrl+click clears, right-click opens a grid
  picker with the 8 marks and a Clear line (1.17.0/1.18.0); Alt+click an item still cycles.
  `#pet` finds battle pets. Shift-click (or Shift-drag on fallback buttons)
  splits a stack in half, 1.16.0.
- **Unequipped** category (1.17.0): gear that leaves an equipment slot is
  listed automatically, like New, and its mark survives a configurable
  number of Bags open/close cycles (default 3; setting "Keep unequipped
  marks for"). Re-equipping clears it instantly; `#unequipped` searches it.
  Sidebar icon is a swap arrow; list rows get an amber edge bar (1.18.0).
- New-item highlighting (green edge bar) and a "time since acquired"
  column. How long "new" marks survive window closes is configurable
  (setting "Keep \"new\" marks for", 0 = when closed; 1.18.0).
- Tint for items you can't use (level, class, proficiency; 1.10.0); quest-starter
  badges; cooldown swipes and locked-item dimming.

## Upgrade popup

- When you loot or receive gear that's an upgrade, a small movable
  popup offers one-click **Equip**. Pawn decides when installed;
  otherwise item level for your armor type (dual-wield and
  two-handers handled).
- Gear you can't use is skipped; rings and trinkets go into your
  weaker slot. Clicking during combat equips as soon as combat
  ends. Auto-hides after a configurable time (pauses while
  hovered); right-click the X to never suggest that item again.

## Characters & bank

- Cached bags, bank, equipped items, mailbox and gold for every
  character. Browse any character from the name button; forget old
  characters from there.
- Reagent bank and void storage appear in the bank view where the client
  provides them (view-only; never transfer targets). Tracked currencies
  show in the footer.
- Gold tooltip with every character and the account total.
- Item tooltips show counts on all characters (bags / bank /
  equipped / mail).
- Supports both classic bank bags (with slot purchase) and modern
  bank tabs.

## Junk, merchants, moving items

- Grey items are junk by default; mark or unmark anything (coin
  column or Alt+right-click).
- **Auto-junk rules** (1.3.0): up to 8 search queries — anything
  matching counts as junk. Favorites are never junk by rule;
  manual marks always win.
- One-click **Sell Junk** or auto-sell; favorites are never sold;
  optional buyback-safe mode (max 12).
- Auto-repair (guild funds first, if available).
- **Restack** partial stacks; Blizzard sort when the client
  provides it.
- **Transfer**: moves everything currently listed (after search
  and filters) between bags and bank — only while the Bank window is
  open (1.17.0). **Empty a bag** by right-clicking its icon. Drop the
  cursor item onto empty list space to put it in a free slot.
  Low-bag-space warning.
- **Deposit Reagents** (1.16.0): a footer **Reagents** button (or
  `/rum reagents`) moves every reagent in your bags into the reagent
  bank at a banker — the client's own deposit-all when available,
  otherwise one verified move per stack. Locked stacks and gear are
  never moved.
- **Footer Buyback** (1.16.0): with a merchant open, left-click
  **Buyback** to buy back the last sold stack, right-click for the
  whole sale log. Same safety checks as `/rum buyback`.

## Extra utilities

- `/rum pet` summons a random battle pet; `/rum pet favorite` limits the
  choice to favorites.
- `/rum mount` uses the client's random favorite mount.

## Blizzard integration

- Replaces the Blizzard bags (including one-bag mode) and bank
  window. Your **Open All Bags** keybind (and optionally Backpack /
  Bag 1–5 keys) opens Rummage via override bindings, so your saved
  keybinds are never changed.
- Dedicated keybinds: toggle bags, toggle bank, focus search.
- Per-context auto-open: merchant, mailbox, auction house, trade,
  bank.
- Minimap button (LibDBIcon if present), LibDataBroker launcher,
  and an addon-compartment entry (1.3.0).

## Profiles & sharing (1.3.0)

- Save your whole setup as named **profiles**; optionally
  per-character, so each character re-applies its profile at login.
- **Export / import** the whole setup (settings, columns, custom
  categories, auto-junk rules) as one text string — About tab in
  settings, or `/rum export` / `/rum import`.

## Conflict protection

- On login Rummage detects other bag addons and the ElvUI / NDui
  bag modules, warns in chat, and offers **Disable & Reload**.
  Syndicator and BagSync are not bag replacements and are left
  alone.

## Themes

Forever (Blizzard) by default; ElvUI, EllesmereUI, GW2 UI, Tukui
and NDui themes read the installed suite's live colors and fonts;
Minimal Dark, Parchment and Classic Tooltip extras. **Auto** picks
the matching theme when a suite is installed. Fonts: theme
default, built-in WoW fonts, or any LibSharedMedia font, with an
optional class-colored accent. Text size: *Font size* slider, or
Ctrl + scroll wheel over the window (1.19.0).

## Integrations (all optional, auto-detected)

Auctionator (price columns, `ah>` search), TradeSkillMaster (any
custom price source, `tsm>` search), Pawn (upgrade arrow and %,
`pawn>` search), Can I Mog It? (transmog status), Scrap (junk
list), Syndicator (tooltip counts step aside).

## New in 1.14.0

**Controller navigation**: with a gamepad enabled, the D-pad moves through the list
(left/right change category, or move in the grid), shoulders page, A uses the item,
X cycles the favorite marker, Y marks junk, B clears the selection or closes the window.
The selected item's tooltip follows. Setting: *Controller navigation in the list*.
The "B: Back" surface hints and the "Focus: Items" footer button can be hidden while
keeping navigation working (setting: *Show controller prompts and focus button*, 1.17.0).
Not yet checked in game.

## New in 1.9.1

Bank and Guild Bank open right beside Bags with its height and scale (setting:
*Open Bank and Guild Bank beside Bags*). No overlapping text in a narrow Bags
window: the search hint is clipped and columns that don't fit are hidden.
Categories are an icon rail (names and counts on hover, counts as badges); Bank
and Guild Bank keep their rail on the edge away from Bags.

## New in 1.9.0

Features adapted from other bag addons (see `docs/COMPARISON.md`):
**Transfer to mail or trade** (Baganator), **tracked currencies** in the footer
(Sorted, Bagnon, Baganator), **equipment sets** in search (`#set`, `set:name`) and
never sold as junk (Sorted, AdiBags, ArkInventory), and a **plugin API** for other
addons: search keywords, sidebar categories and columns (BetterBags, AdiBags,
Baganator). Plus safety fixes to junk selling, buyback and guild repair.

**Guild Bank window** (Baganator, Bagnon, Sorted, ArkInventory): the guild vault
opens in its own window beside Bags, with its own position, size and scale. Drag
items between Bags, Guild Bank and Bank; drop on the window to deposit into the
selected tab, click/drag to pick up, right-click to withdraw into the bags. Daily
withdrawal limits and deposit rights are respected. Tab selector in the header
and tab icons in the footer. Cached per guild and viewable anywhere (view-only),
with counts in item tooltips. Everything is configurable under *Guild bank* in
the General settings tab. `/rum guild` toggles it.

**Bank and Guild Bank anywhere:** the Bags header's **Bank** and **Guild** buttons
open those windows beside Bags with their cached contents (view-only) when you're
away. Browsing an alt shows that alt's guild bank.

## New in 1.8.0

Bank in its own window beside Bags: drag items between them. Each window has its
own position, size and scale.

## New in 1.7.1

Settings tabs scroll (mouse wheel + scroll bar); About lists all commands.

## New in 1.7.0

Window up to 4000 x 2400 with left, right and bottom edge handles. Every column,
Name included, resizes from its header edge; double-click the edge to reset it.

## New in 1.6.0

Mail expiry warning (`/rum mail`), daily gold history (`/rum gold`), Auctionator
vendor-or-AH tooltip hint, `/rum buyback all`, `/rum perf`, `/rum apicheck export`.

## New in 1.5.0

Keyboard navigation in the list (arrows, Enter, Space), colourblind quality tags,
stale-data dimming, saved-search chips, junk-sale log with buyback, sell
confirmations, inventory CSV/text export, auto-profile by spec or zone type,
upgrade popup stat diff, secret-value-safe tooltip reads, `/rum apicheck`.

## Commands

`/rum` toggle bags · `/rum bank` · `/rum guild` · `/rum search <text>` ·
`/rum config` · `/rum restack` · `/rum sell` · `/rum reagents` · `/rum conflicts` ·
`/rum keys` · `/rum upgrade` · `/rum export` · `/rum import` ·
`/rum apicheck` · `/rum inventory [csv|text]` · `/rum autoprofile` ·
`/rum savesearch` · `/rum junklog` · `/rum buyback [n]` · `/rum reset`. Diagnostics: `/fdebug` overlay and `/fdebug report`.

**Status note:** The 1.15.0 gate passes 167 offline Lua cases. Detailed
verification results and limits belong in
[the roadmap verification record](https://github.com/SeanShaffer88/Rummage/blob/main/docs/ROADMAP-VERIFICATION.md). Controller navigation and the
current fixes still require real-client verification; historical checks do not
qualify every feature on the current build.
