# Rummage Roadmap User Guide

Rummage 1.15.0 implements these workflows and passed the combined offline
checks. Entry points and labels were checked against source. GitHub CI is
tracked separately; this guide does not claim a published release or live verification.

## Understand and Edit a Category

Right-click a category and choose **Category Tools**. Select an item to see why it
belongs: a built-in rule, your query, an explicit assignment or a plugin's
predicate. An empty custom query with assigned items means only those items;
an empty query without assignments currently includes everything.

For a particular item, use **Item Tools** in the header's search-history
dropdown. This works in list and grid views and uses the selected item or the
last item you hovered. Check the **Selected:** status text and row marker before
editing its pins. Normal item clicks continue to use the native item buttons.

Use **Explain** to return to the explanation list. For a custom category,
enter a draft query and choose **Preview**. Review
**Added**, **Removed** and **Unchanged** members before **Save Query**. The
preview uses the invoking window's inventory scope before its search, chip
and bag filters. Its label identifies that scope and cached/live data.
Explicit assignments stay assigned when a query changes. Built-in and plugin
categories can be explained but their queries cannot be edited here.

Previews do not enable junk rules or move items. A changed category, query or
inventory snapshot requires a fresh preview before saving.

## Keep Important Items First

Use **Pin / Unpin** for an item in the current category. **Move Up** and
**Move Down** edit its preferred order. Pins lead before ordinary favorites,
new-item preference and column sorting. With grouping enabled, pins lead
inside their existing group; group order stays the same.

Pins do not add items to a category or reveal items hidden by search or other
filters. Missing items retain their place for when they return. List and grid
use the same order; separate stacks retain ordinary tie-breaking.

Pin preferences are part of settings profiles. Category definitions remain
shared across profiles. A custom category keeps its own stable identity when
renamed or reordered, so its pins stay attached to it. Deleting that category
does not give its pins to a newly created category. Export/import carries
category identity and pin preferences together; older settings strings without
pin fields preserve existing pin preferences.

## Save a Role or Profession Kit

Open `/rum kits` or choose **Role And Profession Kits** in the header's
search-history dropdown. Configure the Keep quantities and Restock targets
you want, enter a Kit Name, choose **Kind: Role**, **Profession** or **Custom**,
then use **Save Current**. Enable **Overwrite: On** only when replacing an
existing named kit.

Use **Choose Kit** to load a saved kit. Enter **Item ID**, **Keep** and
**Target**, then **Save Entry** to edit that kit; zero removes a quantity.
Clicking a saved row fills those fields. These are user-defined presets such
as Tank, Raid Supplies or Alchemy, not a verified catalog of recommended
Forever items or quantities. **Save Entry** changes the saved kit, not current
account-wide quantities.

Choose a kit and **Preview Merge**. The default preserves existing quantities
and unrelated overrides. Set **Replace: On** to change only overlapping IDs
contained in the kit; review old and proposed values before **Apply Kit**.
A confirmation asks whether to apply the account-wide configuration.
A changed kit or current configuration requires another preview.

Kits, Keep quantities and Restock targets are account-wide. Applying a kit
changes configuration only. It does not withdraw, sell, transfer or repair
anything. Visit a banker and create a separate Restock preview and confirmation
when you want inventory movements. **Delete Kit** opens a confirmation and
leaves current Keep and Restock values intact.

## Read Compatible Space

Open `/rum plan forecast`, choose **To Bank** or **From Bank**, optionally
enter a search query, then run **Forecast**. The paged results include
**Capacity Details** rows for selected source stacks. Use those rows and
their full-text tooltips to distinguish compatible empty slots from room in
matching partial stacks. A free herb-bag slot cannot hold every item. A
different full item link is not automatically mergeable merely because its
item ID matches.

Details identify wrong bag families, locked slots, full stacks, unavailable
metadata, closed bank access and unsupported exact splits. **Unknown** means
the addon cannot establish the required fact; it does not mean zero capacity.

Per-item capacity is an independent explanation. Several items may compete
for the same empty slots, so do not add their capacity numbers together.
The combined forecast remains the authoritative simulated plan. Its carried
slot change and temporary split-slot requirement answer different questions.

## Browse With a Controller

Enable controller navigation and use the gold focus border to identify the
active window and target. Its footer button starts as **Focus: Items** and
changes to identify the selected category or action. The three regions are
**Items**, **Categories** and **Actions**.

Left-click the focus button to cycle regions; right-click it to cycle visible
inventory windows. Optional controller mappings are **PADSTART** for region
cycling and **PADBACK** for window cycling. Hover the focus button for its
mapping hints. Categories and Actions also show an automatic selection tooltip.

- **Items:** D-pad moves selection; shoulders page; A activates; X cycles the
  favorite marker; Y toggles junk. B clears a selection, then closes the
  inventory window when no item is selected. In list view, left/right changes
  category; in grid view it moves between items.
- **Categories:** select a category with the D-pad, then A to apply it.
- **Actions:** select a visible action such as Category Tools, Planning,
  Search, View Mode or Close, then A to activate it.

In Categories or Actions, B returns to Items. When a helper window or native
dropdown is in front, its **B: Back** hint closes that surface; other buttons
pass through. Helper windows do not gain a second controller editing system.

Item-changing shortcuts are unavailable in cached and cross-character views.
Typing in an edit box or showing a confirmation popup suspends inventory
navigation. Combat handlers return input unhandled, and missing keyboard-focus
support disables item-changing controller shortcuts. Controller browsing does
not bypass inventory confirmations. Actual controller feel, propagation and
taint remain unverified in game.

## Build a Query With Controls

Open a custom category's **Category Tools**, then **Query Builder**. Choose
**Name Contains**, **Quality**, **Type Contains**, **Item Level** or
**Equipment Set Contains**, an operator and a value. **Add Clause** appends
the first clause. Use **New Clause** before adding another; clicking an
existing clause selects it and changes the button to **Update Clause**.
**Remove Clause** removes the selected clause. Up to eight clauses combine
with AND: all must match.

Text fields use **Contains**. Quality supports `=`, `>=` and `<=` with numeric
values 0–7 (Poor, Common, Uncommon, Rare, Epic, Legendary, Artifact, Heirloom).
Item Level also supports `>` and `<`, with whole numbers 0–1000000. Text values
are limited to 128 bytes; embedded quotes and control characters are rejected.
The complete generated query is limited to 512 bytes.

**Generate Query** writes the exact canonical expression into the draft.
Adding, updating, removing or starting a clause leaves that text unchanged
until Generate. **Preview** then shows membership changes; **Save Query**
remains a separate step. Every visual edit revokes the old save preview.

Direct text editing stays available in the query field. Complex text queries
are not guessed back into visual clauses. Switching modes preserves text
until you explicitly generate a replacement. Unsupported literals or invalid
numbers produce an error instead of quietly changing the query's meaning.

## Verification Status

The user explicitly deferred live verification. Offline results and exact
remaining limits belong in [Roadmap Verification](ROADMAP-VERIFICATION.md).
The UI illustrations are proposals, not screenshots from the Forever client.
