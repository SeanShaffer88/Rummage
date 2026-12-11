# Rummage — Features

Everything Rummage 1.30.0 can do, for WoW Forever. For the short version see
`README.md`; for what changed in each version see `CHANGELOG.md`.

Rummage is by Malikor, GPLv3 or later.

## Windows and layout

- **Three windows**: Bags (with the keyring), Bank and Guild Bank. Each keeps its own
  position, size and scale. Bank and Guild Bank can open right beside Bags.
- **List or grid**: a sortable table, or a grid of icons. The grid badges (favorite, junk,
  upgrade, new, stack count) can each be turned off.
- **Columns**: show, hide, reorder and resize any column. Drag a header edge to resize;
  double-click it to reset. Columns include Name, Qty, iLvl, Req, Type, Subtype, Slot,
  Bind, Exp (expansion), Vendor, Age, Location and Owner.
- **Column alignment** (1.29.0): each text column can be lined up left, center or right
  in Settings → Columns.
- **Sorting and grouping**: sort by any column; middle-click a header to change the
  grouping. Group by category, type, quality or bag, with sections you can collapse.
  Identical stacks can merge into one row. Favorites, new and unequipped items can be kept
  at the top.
- **Moving and sizing**: drag the header or the empty space under the list to move the
  window. Drag a bottom corner to scale it (hold Shift to snap to 75/100/125/150%); drag the
  right or bottom edge to resize it, up to 4000 × 2400. Size and scale can be remembered
  separately for each view. "Lock window position" keeps it in place and hides the handles.
- **Text size**: the *Font size* slider, or Ctrl + mouse wheel over the window.
- **Themes**: Midnight Bronze (default), Forever, ElvUI, EllesmereUI, GW2 UI, Tukui, NDui,
  Minimal Dark, Parchment and Classic Tooltip. Auto picks the theme of the UI suite you
  have installed. Any font from LibSharedMedia, and an optional class-colored accent.
- **Rarity colors**: a colored bar on list rows and a colored border on icons, each with
  its own on/off setting. Item names always keep their rarity color.
- **Footer**: gold with coin icons, free bag space (red when nearly full), tracked
  currencies, the vendor value of what's listed, and a bag-icon strip you can hide.
- **Settings window** with tabs down the left, dropdown menus for every choice, and one
  fixed size so nothing needs scrolling. It follows the theme you pick.

## Finding things

- **Category sidebar**: All, Favorites, New, Unequipped, Equipment, Consumables, Trade
  Goods, Recipes, Quest Items, Bags & Ammo, Keys, Miscellaneous and Junk, with live counts
  and filter chips (for example Cloth / Leather / Herb). Show it as text or as icons in
  1–3 columns, on the left or right.
- **Custom categories**: build one from a search, or drag items onto it (drop on **+** to
  start a new one). Give several the same section name to group them.
- **Pins**: put chosen items first within a category without moving them in your bags.
- **Category Tools**: see why each item is in a category, preview what a changed search
  would add or remove before saving, and build a search by pointing and clicking.
- **Search all characters**: the "All" button searches every character's saved bags and
  bank, with an optional Owner column (view only).
- Last 10 searches remembered; saved searches as clickable chips; named sort presets.
- Click a bag icon to show only that bag. The last category you picked is remembered.
- **Sync across windows**: the chosen category and search follow across the open windows.
- "Hide keys unless Keys category or keyring bag is selected".

### Search language (mix and match)

| Example | Meaning |
|---|---|
| `linen` | name, type, subtype or slot contains "linen" |
| `ilvl>20`, `ilvl:10-20`, `lvl<=30` | item level / required level |
| `q:rare`, `q>=uncommon` | quality (poor, common, uncommon, rare, epic, legendary) |
| `type:armor`, `sub:cloth`, `slot:head` | item type / subtype / equip slot |
| `exp:wrath` | expansion (name contains) |
| `tooltip:"soulbound"`, `tooltip:battle` | tooltip text contains |
| `count>5`, `bag:2` | stack size / bag number |
| `value>1g`, `ah>50s`, `tsm>2g`, `pawn>5` | vendor, Auctionator, TSM value; Pawn upgrade % |
| `#fav #new #unequipped #junk #upgrade #boe #bop #bound #gear #consumable #quest #trade #recipe #key #usable #set #pet` | keywords (plus any another addon adds) |
| `a b` / `a & b` | AND |
| `a \| b` | OR |
| `!term`, `!(a \| b)` | NOT |
| `(a \| b) c` | grouping (1.10.0) |
| `"linen cloth"`, `name:"of the bear"` | quoted text keeps its spaces (1.10.0) |

## Items

- **Favorites** with 8 raid icons: left-click the star column to set it, middle-click or
  Ctrl+click to clear, right-click to pick from a grid. Alt+click an item cycles them.
- **New items** get a green bar; **gear you just took off** goes to Unequipped with an
  orange bar. You choose how many bag closes these marks last.
- Items you can't use are tinted; quest starters get a badge; cooldowns are shown.
- Shift-click (or Shift-drag) splits a stack in half.
- Optional colourblind helpers: `[Rare]`-style text before names, and text badges on grid
  icons.
- **Upgrade popup**: when you get better gear, a small popup offers one-click Equip and
  shows the stat changes. It uses Pawn if installed, otherwise item level for your armor
  type. Rings and trinkets replace your weaker one; in combat the swap waits until combat
  ends.

## Characters and banks

- Bags, bank, equipped items, mail and gold are remembered for every character. Browse
  any character from the name button; forget old ones from there.
- Item tooltips show how many each character has. The gold tooltip shows everyone's gold
  and the total; `/rum gold` shows daily gold history.
- Bank and Guild Bank can be opened anywhere to see what's in them (view only when you're
  away).
- Reagent bank and void storage are shown where the game has them (view only).
- Works with both the old bank bags (including buying slots) and the newer bank tabs.
- **Guild Bank**: switch tabs, drag items in to deposit, click, drag or right-click to
  withdraw. Your daily withdrawal limits are respected.
- Old saved data from other characters is dimmed and marked "(stale)".

## Junk, selling and moving items

- Grey items are junk. Mark or unmark anything (coin column, or Alt+right-click). Up to 8
  search rules can count as junk too; you can preview a rule before turning it on.
- **Keep quantities**: always keep a set number of an item; only the extra is sold.
- **Sell Junk** in one click, or sell automatically. Favorites and equipment set items are
  never sold. Optional confirmations for Uncommon-or-better items or anything worth more
  than an amount you set.
- **Buyback**: the footer Buyback button (left-click buys back the last sale, right-click
  shows the sale list with a Buy Back button on each sale, Shift+right-click buys back
  everything), `/rum junklog` for the same list, and `/rum buyback`.
- Auto-repair, using guild funds first.
- **Restack** partial stacks, plus Blizzard's own sort.
- **Transfer** everything listed to the bank (while the Bank window is open), to an open
  mail or to a trade. Right-click a bag icon to empty it. Drop an item on empty list space
  to put it in a free slot.
- **Deposit Reagents** at a banker in one click.
- **Planning** (`/rum plan`): Restock targets from your bank with a preview before anything
  moves, rule checks, a summary of what you sold and bought, and a forecast of the bag
  space each action frees or uses.
- **Kits** (`/rum kits`): save named Keep and Restock setups for roles or professions and
  apply them later. Applying a kit never moves or sells anything by itself.
- **Action history** (`/rum history`): the last 100 moves and sales, and why any stopped.
- Warnings when bags are nearly full and when mail is about to expire.

## Controls

- **Keyboard**: arrow keys, Page Up/Down, Home/End to move; Enter uses the item; Space
  cycles its favorite mark.
- **Controller**: the D-pad moves, the shoulder buttons page, A uses an item, X sets the
  favorite mark, Y marks junk, B goes back. Jump between the Items, Categories and Actions
  areas. The on-screen button hints can be hidden.
- Replaces Blizzard's bags and bank and uses your existing bag keys without changing them.
  Extra key bindings to toggle bags or bank and to jump to the search box.
- Opens by itself at the merchant, mailbox, auction house, trade window or bank (each can
  be turned off). Bags opened this way close again when you walk away.
- Minimap button, a data-broker launcher, and an entry in the game's addon menu.

## Setup and sharing

- **Profiles**: save your whole setup under a name, optionally one per character, and
  switch automatically by specialization or zone type.
- **Export / import** your whole setup as one line of text (About tab, `/rum export`,
  `/rum import`).
- `/rum inventory csv` or `text` copies every character's items for a spreadsheet.
- Rummage warns you if another bag addon is running and offers to turn it off and reload.

## Works with other addons (all optional)

Auctionator (price columns, `ah>` search, vendor-or-auction tooltip hint),
TradeSkillMaster (any price source, `tsm>` search), Pawn (upgrade arrow and %), Can I Mog
It? (transmog status), Scrap (junk list), Syndicator (its tooltip counts take over).
Other addons can add their own search keywords, categories and columns.

## Commands

`/rum` toggle bags · `/rum bank` · `/rum guild` · `/rum search <text>` · `/rum config` ·
`/rum restack` · `/rum sell` · `/rum reagents` · `/rum buyback [n|all]` · `/rum junklog` ·
`/rum plan` · `/rum tools` · `/rum kits` · `/rum history` · `/rum keys` · `/rum upgrade` ·
`/rum savesearch` · `/rum export` · `/rum import` · `/rum inventory [csv|text]` ·
`/rum autoprofile` · `/rum gold` · `/rum mail` · `/rum pet [favorite]` · `/rum mount` ·
`/rum conflicts` · `/rum apicheck [export]` · `/rum perf` · `/rum reset`.
Troubleshooting: `/fdebug` and `/fdebug report`.

## Testing status

Every release passes an automated offline test suite. Most features from 1.9.0 onward
have not yet been tried in the real game; see `docs/IN-GAME-CHECKLIST.md` in the project.
