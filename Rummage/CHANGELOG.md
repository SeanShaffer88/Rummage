What changed in each version of Rummage, newest first, written in plain language.
Setting names are quoted exactly as they appear in the addon's settings window.
Every release is checked with an automated test suite before publishing.

## 1.30.4 - 2026-12-17

- Checked against the current WoW: Forever build, 1.60.1.71427.
  The interface number did not change, so no game update was needed.
- Repair a damaged daily gold history when settings load. Entries that
  are not a day and an amount are dropped, and the history is trimmed
  to the newest 90 days, the same limit used when recording. Before,
  a damaged history could stop the gold report from working.
- Fix `tooltip:` searches missing items whose tooltip text had not
  loaded yet. The empty result was remembered for the whole session;
  now the search waits until the text is really there.
- The offline test suite was re-run in full against this version and
  the audit report (AUDIT.md) now says which of its results are new
  and which were measured at 1.1.0.


## 1.30.3 - 2026-12-17

- Report a problem from Settings > About, or type /rum report.
- Copy the short report from the game. Open the shared report form from
  the project README and paste the report there. No account is required.
- Reports include addon and game versions and a short Guild Bank status.
  They do not include character names, chat, or item lists.
- Nothing is sent unless you submit the form. Responses are private.
- Verified the report window and form submission in WoW: Forever.


## 1.30.2 - 2026-12-17

- Check the item and stack before a bag action starts. If the slot changed,
  is locked, or the cursor holds an item, do not act.
- Cancel a pending automatic sale when the merchant window closes.
- Keep junk rules when you import settings, but turn automatic selling off.
  Review the rules before you turn it back on.
- Keep the default Guild Bank available if a tab does not respond.
- Report an upgrade as complete only when the item is in the correct slot.
- Mouse and keyboard tests passed in WoW: Forever. Controller input passed
  offline tests only. A physical controller was not tested.


## 1.30.1 - 2026-12-17

- Keep the default Guild Bank open when Rummage has no live items to show.
  Wait for tab details if they arrive after the vault opens.

## 1.30.0 — 2026-12-11

**Changed**
- **Right-clicking the footer Buyback button now shows your sale list** instead of buying
  everything back at once. Each sale has its own Buy Back button, so you pick exactly what
  comes back. Hold Shift while right-clicking to buy back everything, as before.
- `/rum junklog` opens the same sale list. Type `/rum junklog chat` for the old chat printout.

**Behind the scenes**
- An extra automatic code check now runs on every change, and the small problems it
  found are cleaned up.

**Verification**
- Offline tests pass, including a new one for the Buyback button. Not yet tried in the game.

## 1.29.0 — 2026-12-11

Player request (Rocko_Diablo).

**New**
- **Column alignment**: each text column can now be lined up left, center or right.
  Open Settings, go to the Columns tab and click the Left / Center / Right button next to a
  column to change it. The column header follows the same alignment.
- **"Reset alignment"** button on the Columns tab puts every column back to its usual
  alignment. Right-clicking a column header also offers "Reset column alignment" once you
  have changed one.
- Your alignment choices are saved with your settings and included when you export or
  import them.

**Verification**
- 198 offline tests pass, including a new one for column alignment. Not yet tried in the game.

## 1.28.0 — 2026-12-07

Second round of player feedback (tcurse).

**New**
- **Dropdown option pickers** in Settings: Theme, Font, Group by, View, Category columns,
  Category rail and the guild-bank pickers open a full list on click (current option checked)
  instead of left-click next / right-click previous.
- **Middle-click a column header** in the main window cycles the Group by mode.
- **Favorite marker picker as a grid**: right-click the star column shows the item name, the 8
  raid icons in a 4x2 grid and a "Clear mark" line at the bottom.
- **Toggleable rarity visuals** (Appearance): "Rarity-colored edge bar on list rows" and
  "Rarity-colored border on item icons" — the item name keeps its rarity color either way.
- **Footer bag strip is toggleable** (General): "Show the bag icons and xx/yy free in the
  footer"; the "xx/yy free" text stays and turns red when bags are nearly full.
- **"Hide keys unless Keys category or keyring bag is selected"** (Appearance).
- The keyring bag button always uses the Keys category icon and its tooltip says "Keyring".

**Changed**
- With "Sync category and search across open windows" on, closing the main Bags window now
  closes the Bank and Guild Bank windows too.

**Verification**
- 187 offline tests pass, including new ones for each change above. Not yet tried in the game.

## 1.27.0 — 2026-12-07

**Fixed**
- **The faint Rummage icon under a short list never appeared.** It now shows, centred in the empty space under the rows, whenever there is room for it.
- The footer's **View total** now uses coin icons too, matching the money display.
- Category count badges on the icon rail are a little larger and darker, so the numbers are easier to read.

**Behind the scenes**
- New screenshots on the project page.

## 1.26.0 — 2026-12-07

**Fixed**
- Hovering an empty part of the footer (money, free space, cached, total) no longer causes a Lua error. Empty fields simply show no tooltip.

**Changed — main window design bundle (follows the active theme)**
- **List panel**: the item list sits on a theme panel with a visible border, like the Settings content area; the sidebar and column-header strips get matching borders.
- **Rows**: alternating row shading is stronger, and items of uncommon quality or better get a thin **quality-colored edge bar** alongside the new/unequipped bars.
- **Category rail**: the active category fills with the theme accent in both rail modes, and icon-rail counts sit on a **dark badge pill** in accent text.
- **Header tabs** (Bags/Bank/Guild/All) and the footer **Sort** button now fill with the theme accent when active, matching the Settings rail.
- **Footer extras**: money shows **coin icons** instead of g/s/c letters, a thin **capacity strip** along the list's bottom edge fills with the theme accent as space is used (red when nearly full), and a faint Rummage icon **watermark** shows in the empty space under a short list.

## 1.25.0 — 2026-12-07

**Changed**
- **The Settings window now follows the active theme fully**: themes are a color-swap, so the window frame, panels, section cards, tab fill, Done button and ornaments all recolor with the theme you pick in Appearance — no fixed palette of its own. The navy-and-bronze look is unchanged under *Midnight Bronze* (the Auto default).

## 1.24.0 — 2026-12-07

**New**
- **The main Rummage windows now wear the same navy-and-bronze look as Settings**: a new theme, **Midnight Bronze**, joins the theme list, and *Theme: Auto* now falls back to it when no other UI suite is detected (pick any other theme in Appearance if you prefer the old look).

**Fixed**
- **Section titles are back in Settings**: the card backgrounds were covering the titles and notes. They now show on top. The **About tab** was hit hardest — most of its text was hidden — and its cards now span the full width.
- The **active tab and the Done button** now fill with the bronze palette color instead of bright yellow, and the active tab's icon keeps its real colors.
- The **Columns tab icon** is now a gear instead of a bare arrow.
- Settings is a little more compact, so the tallest tab fits the window again without scrolling, and the **Done button** no longer overlaps the options area.

## 1.23.0 — 2026-12-07

**Improved**
- **The Settings window got a full restyle in a dark navy and bronze look**: a flat deep-navy window with a double bronze frame line and diamond ornaments, the Rummage icon in the title bar, and a centered footer hint with a gold **Done** button (settings still apply as you change them).
- The **tab rail** now has a panel behind it, taller buttons, and the **active tab is filled gold with dark text** — and the **tab icons are back** (see Fixed).
- Every section sits on its own **slightly lighter card** with a bronze border, a gold bar on the left, a diamond beside the title and a line under it, so groups of options are easy to tell apart.
- **Checkboxes are filled gold with a dark check** when on, and **sliders show a gold fill** up to a gold knob.

**Fixed**
- The Settings **tab icons never rendered**: every icon was blank and the rail showed text only.
- On the **Columns tab**, the *Reset widths* button and its tip overlapped the last column rows; they no longer overlap.
- On the **Appearance tab**, the colourblind legend note could overlap the *Dim characters* slider; fixed.
- Long notes on the **About tab** now span the full width instead of wrapping mid-phrase in a narrow column.

## 1.22.0 — 2026-12-07

**Improved**
- **The Settings window got a redesign**: the tabs are now a vertical list with icons on the **left side** of the window (the active tab is highlighted in the theme's accent color), the title is centered in the title bar, and the options sit in the wide area on the right with a hint line at the bottom. The window still keeps one fixed size that fits the tallest tab, so nothing scrolls or gets cut off.

## 1.21.0 — 2026-12-07

**Improved**
- **The Settings window no longer changes size when you switch tabs.** All tabs are measured once when the window opens, and the window is given one fixed size that fits the tallest tab — every option on every page is visible without scrolling. The window is also wider now, so long option labels are no longer cut off with "...".

## 1.20.0 — 2026-12-07

**Improved**
- **The Settings window now fits everything on one page**: opening a tab grows or shrinks the window so every option on that page is visible at once — no more scrolling. (A page taller than the screen still scrolls, as before.)

## 1.19.0 — 2026-12-07

**New**
- **Drag the window by its empty space**: click and drag anywhere in the empty area under the item list (or grid) to move the window — no need to grab the header. Locked windows stay put, and dragging while holding an item still moves the item, not the window.
- **Ctrl + scroll wheel** anywhere over the window changes the text size (same range as the *Font size* setting in Appearance); plain scroll still scrolls the list.

**Fixed**
- The **Unequipped icon in the left sidebar** now actually renders — in 1.18.0 it appeared blank. Rummage now comes with its own swap-arrow icon.

## 1.18.0 — 2026-12-06

Follow-up from player feedback (tcurse).

**New**
- Items in the **Unequipped** category now get an **orange bar on the left edge** of their row in the list — the same idea as the green "new item" bar — so you can see at a glance why an item is pinned to the top.
- The **Unequipped icon in the sidebar is now a swap arrow**, so it no longer looks like the Equipment (armor) icon next to it.

**Changed**
- The old checkbox *Clear "new" marks when closed* is now a slider: **Keep "new" marks for** (General settings, 0–10). `0` means "when the window closes", which matches the old default. Higher values keep the green "new" bar for that many window closes. Hovering an item still clears its mark right away. (The old checkbox cleared marks when the window was closed — not when you switched categories in the sidebar.)

## 1.17.0 — 2026-12-06

Player feedback round (tcurse).

**New**
- **Favorite markers with the mouse**: in the star column, left-click sets the star, middle-click or Ctrl+click clears it, and right-click opens a picker with all 8 raid markers. Alt+click on the item still cycles through them.
- **Unequipped category**: gear that just left an equipment slot is listed automatically in a new sidebar category (searchable with `#unequipped`). The mark lasts a configurable number of times you open and close your bags (General → "Keep unequipped marks for", default 3, 0 = off). Re-equipping clears it instantly. The Appearance setting **Unequipped items on top** pins these items at the top of the sorted list.
- **Sync across open windows**: clicking a category or typing a search in one Rummage window (Bags, Bank, Guild Bank, another character) now applies to the others too (General → "Sync category and search across open windows", on by default).
- **Controller prompts**: a new General setting hides all "B: Back" hints and the Focus button if you don't want them; gamepad navigation keeps working either way.

**Fixed**
- With *Replace Blizzard bank* on, items only move into the bank (Transfer, emptying a bag, restack, reagent deposit) while the Bank window is actually open.
- *Lock window position* now also hides the corner and edge handles used for resizing.

## 1.16.0 — 2026-12-05

**New**
- **Deposit Reagents button** in the footer (or `/rum reagents`): at a banker, moves all your reagents from your bags into the reagent bank in one click. Locked items, your keyring and gear are never touched.
- **Buyback button** in the footer: with a merchant open and a non-empty sale log, it appears next to Sell Junk — left-click buys back the last sold stack, right-click buys back everything.
- **Grid icon badges** (favorite star, junk coin, upgrade arrow, "new" glow, stack count) can now each be turned on or off individually in Appearance settings.
- **Shift-click splits a stack in half** in every view, the same as the game's own bag buttons.

## 1.15.0 — 2026-12-03

**New**
- **Category Tools**: see exactly which items a category contains, which you added manually, and change their pin order — with an Added / Removed / Unchanged preview before saving.
- **Per-category pins**: put chosen items first in a category without moving them in your bags.
- **Kits** (`/rum kits`): save and re-apply named Keep and Restock setups across your account. Applying a kit never withdraws or sells anything by itself.
- **Capacity details** in the Forecast show exactly which empty slots each item can go into, including conflicts with specialty bags and locked slots.
- **Controller focus**: controller users can jump between Items, Categories and Actions areas, with a visible border showing what's focused.
- **Query Builder** in Category Tools: build a search visually from up to eight simple conditions (name, quality, type, item level, equipment set) instead of typing.

## 1.14.1 — 2026-12-03

**Fixed**
- Guild bank clicks and drags double-check the real item in the slot before withdrawing; combat, a busy cursor or locked items block the request safely.
- Failed guild bank actions now say so in chat instead of failing silently.
- Browsing another character's saved bags no longer miscounts when saved bag sizes are invalid — broken entries are repaired or dropped without losing valid ones.
- Tooltip item counts now follow your realm/guild settings immediately on the next hover.

## 1.14.0 — 2026-11-27

**New**
- **Controller (gamepad) navigation in the list**: D-pad up/down moves the selection, left/right switches category, **A** uses the item, **X** cycles the favorite marker, **Y** toggles junk, **B** clears the selection and then closes. Active only while a controller is connected; pauses while typing or in combat.

## 1.13.0 — 2026-11-21

**New**
- **Planning** (`/rum plan`): Restock, Rules, Vendor and Forecast pages in one place.
- **Bank restock targets**: set how much of each item you want to carry; preview the exact plan using your bank, then confirm before anything moves.
- **Rule diagnostics**: see every junk-rule match and overlap, plus what is protected or reserved, without changing your rules.
- **Vendor session summary**: what you actually sold and bought at a merchant, with the gold gained or spent.
- **Bag-space forecasts**: Sale, To Bank and From Bank now show how many bag slots each action will free or use.

## 1.12.1 — 2026-11-21

**New**
- **Buy back from the sale history**: each logged sale row has a button to buy that exact stack back.

**Fixed**
- Buybacks now happen one at a time and are only counted as done once the item is really back in your bags, so the wrong item can't be bought back.
- Moving items to the bank checks the bank session first; mail and trade drops stop safely if the window closes, combat starts or the cursor changes.

## 1.12.0 — 2026-11-21

**New**
- **Auto-junk rule preview** (`/rum tools`): try a junk rule against your current bags and see quantities, value and exclusions before turning it on.
- **Keep quantities**: choose how many of an item to always keep; only the excess above that is sold.
- **Action history** (`/rum history`): a log of the last 100 item moves and sales, showing what was requested, done, skipped or stopped, and why.
- **Context profiles**: save a settings profile per situation (specialization, dungeon, raid, ...) and switch automatically.
- **Grid text badges for colourblind players**: F1–F8 favorite, J junk and Q0–Q7 quality shown as text on grid icons.

**Fixed**
- Split stacks held on the cursor are handled correctly when selling; safeguards re-check the exact item right before each sale.
- Large-text mode now lays out headers, footers, lists and menus properly instead of overlapping.

## 1.11.1 — 2026-11-21

**Fixed**
- The Bags, Bank and Guild Bank windows keep independent item lists.
- Confirmations for sales and bank moves now check the exact items and direction; changed or protected items, combat and closed windows stop unsafe actions.
- You can no longer accidentally move the same item twice while it's on your cursor.
- Settings export keeps your custom categories even when some are empty; damaged saved data is repaired safely on load.

## 1.11.0 — 2026-11-18

**New**
- **Custom category sections**: name a section per custom category; same-named categories group together, with 1–3 columns and the icon rail on either side.
- **Random pet / mount**: `/rum pet [favorite]` summons a random battle pet; `/rum mount` summons a random favorite mount.

## 1.10.1 — 2026-11-18

**Fixed**
- The Name column can be resized by dragging its header (double-click resets it).
- Right-click now uses bag items as well as left-click.
- Auto-opened bags now close when you leave a vendor or the auction house; manually opened bags stay open.

## 1.10.0 — 2026-11-16

**New**
- **Drag an item onto a category** in the sidebar to add it to that category permanently (right-click the category to remove items). Drop on **+** to create a category holding just that item.
- **Smarter search**: `( )` groups terms, `!` negates, `"quoted text"` keeps its spaces — e.g. `(q:rare | q:epic) ilvl>20`.

**Changed**
- **`#upgrade` works without Pawn** installed (compares item level against what you currently wear).
- **`#usable` now checks class, armor/weapon proficiency and professions too**, not just level.

## 1.9.2 — 2026-11-16

**Fixed**
- The Name column fills the window width again instead of staying narrow.
- Long settings labels stay inside their column.
- The Guild Bank window says "You're not in a guild." instead of asking you to visit a guild bank.

## 1.9.1 — 2026-11-16

**New look**
- **Categories as an icon rail**: the sidebar shows larger icons with item counts; names appear on hover (an Appearance setting brings the text labels back).
- **Bank and Guild Bank windows open right beside Bags** with matching size; their icon rail sits on the outer edge, so the item lists face each other for dragging.
- Several text-overlap fixes in the Bags window; the Guild Bank window shows your guild's name once it's known.

## 1.9.0 — 2026-11-15

**New**
- **Guild Bank window**: its own window with tabs, deposit by dragging items in, withdraw by click/drag or right-click (respecting each tab's daily limit), cached per guild for view-only browsing away from the vault, and counts in tooltips.
- **Bank and Guild Bank from anywhere**: header buttons open those windows beside Bags; away from a banker or the vault they show saved contents, view-only.
- **Transfer to mail or trade**: the footer Transfer button sends the listed items to an open mail or trade window.
- **Tracked currencies** in the Bags footer (up to three you mark "Show on backpack").
- **Equipment sets**: `#set` and `set:name` search for items in equipment sets; those items are never sold as junk.
- **Other addons can add to Rummage**: their own search keywords, categories and columns.

**Fixed**
- Junk selling re-checks each slot right before selling; `/rum buyback all` buys each item exactly once; guild repair falls back to your own gold when the guild's daily limit is too low; several search, import and keybind fixes.

## 1.8.1 — 2026-11-10

**Fixed**
- Opening a window during combat no longer triggers a blocked-action error.

## 1.8.0 — 2026-11-09

**New**
- **The Bank is now its own window**: it opens when you visit a banker (or with `/rum bank`), and you can drag items between Bags and Bank or right-click to move them. Each window remembers its own position and size.

## 1.7.1 — 2026-11-08

**Fixed**
- Settings tabs now scroll instead of running off the bottom of the window.
- The About tab lists all slash commands.

## 1.7.0 — 2026-11-08

**Improved**
- Windows can be much larger (up to 4000 × 2400 pixels).
- The Name column can be resized by dragging its header; double-click resets it. Column resize handles are bigger, glow on hover and can be double-clicked to reset a column.

## 1.6.0 — 2026-11-08

**New**
- **`/rum apicheck export`**: copy a report of which game features your client provides, ready to paste into a bug report.
- **Mail expiry warning**: a chat reminder at login when any character's mail expires soon (Settings → Safety, default 3 days, 0 = off); `/rum mail` checks on demand.
- **Gold history** (`/rum gold`): a daily gold snapshot per character with 7-day and 30-day change.
- **Vendor vs auction hint in tooltips** (needs Auctionator): shows which price is higher per item.
- **`/rum buyback all`** buys back everything still in the merchant's buyback list; **`/rum perf`** shows how much time and memory Rummage uses.

## 1.5.0 — 2026-11-08

**New**
- **`/rum apicheck`**: see which game features your client provides.
- **Scale grips snap** to 75 / 100 / 125 / 150% with a live percentage shown; changes that must wait for combat show "Layout pending" and apply when combat ends.
- **Per-view window sizes**: the Bags, Bank and other-character views each remember their own size and scale.
- **Keyboard navigation**: arrows, Page Up/Down, Home/End select a row; Enter uses the item; Space cycles its favorite marker (pauses while typing or in combat).
- **Colourblind quality tags**: optional `[Rare]` / `[Epic]` text in front of item names.
- **Stale-data cues**: other characters' entries show when they were last seen; old data is dimmed and marked "(stale)".
- **Junk-sale log and buyback**: `/rum junklog`, `/rum buyback [n]`.
- **Sell safeguards**: ask first before selling anything Uncommon or better, or anything worth more than a gold amount you set.
- **Saved searches**: up to 8 searches saved as clickable chips.
- **Inventory export**: `/rum inventory [csv|text]` copies every character's bags, bank, equipped items and mail.
- **Auto-profile by context**: `/rum autoprofile` switches saved profiles when your specialization or zone changes (out of combat only).
- **Upgrade popup stat diff**: "+12 Strength, -3 Stamina" compared to the item you would replace.
- **Shift-drag splits a stack** in half.
- Fewer errors: item details are read more carefully, and damaged saved data is repaired automatically when you log in.

## 1.4.0 — 2026-11-08

**New**
- **Scale grips in both bottom corners**: drag a corner to scale the whole window together (50–200%); resizing by the edges still works as before.

## 1.3.0 — 2026-10-20

**New**
- **Profiles**: save your whole setup under a name and re-apply it anywhere (optionally per character at login).
- **Settings export / import**: one text string carries your settings, column layout, custom categories and junk rules (`/rum export` / `/rum import`).
- **Auto-junk rules**: up to 8 searches; anything matching counts as junk (favorites and manual marks always win).
- **Cross-character search**: the "All" button searches every character's saved bags and bank; an Owner column shows whose item it is (view-only).
- Also new: search history (last 10 searches), sort presets, footer totals (vendor value of the listed items), and an entry in the game's addon compartment menu.

## 1.2.1 — 2026-10-20

- Works with the latest game update; nothing else changed.

## 1.2.0 — 2026-10-15

**New**
- **Upgrade popup**: when you loot or receive gear better than what you're wearing, a small popup offers one-click **Equip** (uses Pawn if installed, otherwise compares item level; queues the swap if you're in combat; auto-hides after a while).
- **Remember last selected category** (on by default).

## 1.1.0 — 2026-10-15

- Faster and lighter: much less memory used while browsing, quicker clicks, and fewer problems with saved data.
- New: **`/rum debug`** shows a small panel with how much memory and time Rummage uses.

## 1.0.0 — 2026-10-15

First release.

- One window with list and grid views for your bags, keyring and bank.
- Sortable, resizable columns (name, item level, vendor value, bag, junk, ...).
- Powerful search: keywords and comparisons such as `ilvl>20`, `q>=rare`, `#fav`, with AND / OR / NOT.
- Category sidebar with live counts and custom categories built from searches.
- Favorites (8 markers), new-item tracking, one-click junk selling with buyback, restack, and moving items between bags and bank.
- All your characters' bags, bank, mail and gold are cached and searchable, with counts shown in tooltips.
- Replaces the default bags and bank windows; themes and integrations (Auctionator, TSM, Pawn, and more) supported.
