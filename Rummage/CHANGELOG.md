What changed in each version of Rummage, newest first, written in plain language.
Setting names are quoted exactly as they appear in the addon's settings window.
Every release is checked with an automated test suite before publishing.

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

Second player feedback round (tcurse), rebased on 1.27.0.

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
- 187 offline Lua 5.1 cases pass, including new cases for middle-click grouping, the marker
  grid popup, rarity visual toggles, the bag-strip toggle, keyring label/icon, hide-keys
  filtering, dropdown pickers and sync close-all.

## 1.27.0 — 2026-12-07

**Fixed**
- **The list watermark never appeared**: it pointed at a texture path that does not exist (`Textures/Icon` instead of `Media/Icon`), and its show condition was almost never met. It now uses the real icon, appears centred in the empty space under the rows, and only when there is a real gap.
- The footer's **View total** now uses coin icons too, matching the money display.
- Category count badges on the icon rail are a little larger and darker, so the numbers are easier to read.

**Docs**
- README gallery refreshed with 1.26.0 screenshots: the main window in Midnight Bronze, a blue theme and Minimal Dark, plus Settings (General, Appearance, Items & Junk, Columns).

## 1.26.0 — 2026-12-07

**Fixed**
- Hovering an empty footer field (money/free-space/cached/total) no longer throws `Widgets.lua: bad argument to 'SetText'`: the tooltip helper treated a nil title from its function as the function itself. Titles are now resolved and coerced safely, and empty titles simply show no tooltip.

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
- **Section titles are back in Settings**: the card backgrounds were covering the title text (frames draw above their parent's text), so titles and notes are now drawn on the cards themselves. The **About tab** was hit hardest — most of its text was hidden — and its cards now span the full width.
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
- The Settings **tab icons never rendered**: their texture paths had doubled backslashes, so every icon was blank and the rail showed text only.
- On the **Columns tab**, the *Reset widths* button and its tip overlapped the last column rows; the page now reports its full height.
- On the **Appearance tab**, the colourblind legend note could overlap the *Dim characters* slider; note heights are now estimated from the wrapped text as well.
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
- The **Unequipped icon in the left sidebar** now actually renders — the texture used in 1.18.0 does not exist in this client, so the entry appeared blank. Rummage now ships its own swap-arrow icon (`Media/UnequippedArrow.tga`).

## 1.18.0 — 2026-12-06

Follow-up from player feedback (tcurse).

**New**
- Items in the **Unequipped** category now get an **orange bar on the left edge** of their row in the list — the same idea as the green "new item" bar — so you can see at a glance why an item is pinned to the top.
- The **Unequipped icon in the sidebar is now a swap arrow**, so it no longer looks like the Equipment (armor) icon next to it.

**Changed**
- The old checkbox *Clear "new" marks when closed* is now a slider: **Keep "new" marks for** (General settings, 0–10). `0` means "when the window closes", which matches the old default. Higher values keep the green "new" bar for that many window closes. Hovering an item still clears its mark right away. (The old checkbox cleared marks when the window was closed — not when you switched categories in the sidebar.)
