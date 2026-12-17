-- Rummage: settings window (tabs: General, Appearance, Items, Columns, Categories, About).
-- Copyright (C) 2026 Malikor. GPLv3 or later.

local _, ns = ...
local R = ns.R
local API = R.API

local O = {}
R.Options = O

local W
local WIDTH, HEIGHT = 900, 600
local COL2 = 340
local RAIL_W = 170         -- 1.22.0: left vertical tab rail width
-- 1.21.0: the window has ONE fixed size, measured once from the tallest tab so every
-- tab fits on one page (CHROME_H = tab row 66 + bottom margin 28); the scrollbar only
-- appears if even the tallest tab exceeds the screen cap.
local CHROME_H = 80
local MIN_H, MAX_H = 300, 1000

local function S() return R.settings end
-- Sliders fire OnValueChanged continuously while dragged; re-skinning the main window on
-- every tick was the most expensive thing the options panel did. Coalesce to once per frame.
local function DoRelayout()
	R:EachUI(function(w) w:ApplySkin() end)
	if R.Tools and R.Tools.frame and R.Tools.frame:IsShown() then R.Tools:Refresh(); R.Tools:ApplyPosition() end
	if R.Planning and R.Planning.frame and R.Planning.frame:IsShown() then R.Planning:Refresh(); R.Planning:ApplyPosition() end
	R:RequestRefresh()
end
local function Relayout() R:Defer("optionsRelayout", DoRelayout) end

---------------------------------------------------------------------------
-- Layout helper: places widgets top-down in two columns
---------------------------------------------------------------------------
local WHITE = "Interface\\Buttons\\WHITE8x8"
-- 1.25.0 (SEAN): themes are a color-swap, so the Settings window follows the active
-- theme fully — PAL is refreshed from the current skin whenever the window is built,
-- shown or rebuilt. (In 1.23/1.24 it was a fixed Midnight Bronze palette; that look
-- now lives in the Midnight Bronze theme itself, which Auto selects by default.)
local PAL = {
	bg = { 0.045, 0.06, 0.085, 0.98 }, panel = { 0.075, 0.095, 0.135, 1 },
	card = { 0.10, 0.125, 0.175, 1 }, border = { 0.52, 0.42, 0.24, 1 },
	accent = { 0.88, 0.70, 0.40, 1 },
}
local function RefreshPAL()
	local sk = W:Skin()
	PAL.bg, PAL.panel, PAL.card = sk.bg, sk.panel, sk.panel
	PAL.border, PAL.accent = sk.buttonBorder, sk.accent
end
local function Diamond(parent, size)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetTexture(WHITE)
	t:SetVertexColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 1)
	t:SetSize(size, size)
	if t.SetRotation then t:SetRotation(math.pi / 4) end
	return t
end

local function Stacker(parent)
	local st = { y = { [0] = -8, [1] = -8 }, col = 0, widgets = {}, headers = {}, cards = {}, card = {} }
	function st:Col(c) self.col = c end
	-- 1.23.0: every section sits on its own card (solid panel + thin border + accent
	-- bar on the left). The card is created by Header() BEFORE the section's widgets,
	-- so the widgets draw above it, and Place() grows it as widgets are added.
	function st:ExtendCard(bottomY)
		local card = self.card[self.col]
		if card then card:SetHeight(math.max(30, card.topY - bottomY + 8)) end
	end
	function st:Place(w, h, gap)
		w:SetPoint("TOPLEFT", parent, "TOPLEFT", 12 + self.col * COL2, self.y[self.col])
		self.y[self.col] = self.y[self.col] - (h or 22) - (gap or 4)
		self.widgets[#self.widgets + 1] = w
		self:ExtendCard(self.y[self.col] + (gap or 4))
		return w
	end
	function st:Header(text)
		RefreshPAL()
		self.y[self.col] = self.y[self.col] - 3
		local card = CreateFrame("Frame", nil, parent, API.Backdrop)
		card.topY = self.y[self.col]
		card:SetPoint("TOPLEFT", parent, "TOPLEFT", 6 + self.col * COL2, card.topY)
		card:SetWidth(self.wideCards and (2 * COL2 - 12) or (COL2 - 12))
		card:SetHeight(30)
		W:Backdrop(card, "flat", PAL.card, { PAL.border[1], PAL.border[2], PAL.border[3], 0.55 })
		card.bar = card:CreateTexture(nil, "ARTWORK")
		card.bar:SetTexture(WHITE)
		card.bar:SetVertexColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 1)
		card.bar:SetPoint("TOPLEFT", 0, 0)
		card.bar:SetPoint("BOTTOMLEFT", 0, 0)
		card.bar:SetWidth(3)
		card.rule = card:CreateTexture(nil, "ARTWORK")
		card.rule:SetTexture(WHITE)
		card.rule:SetVertexColor(PAL.border[1], PAL.border[2], PAL.border[3], 0.55)
		card.rule:SetPoint("TOPLEFT", 12, -24)
		card.rule:SetPoint("TOPRIGHT", -10, -24)
		card.rule:SetHeight(1)
		card.diamond = Diamond(card, 7)
		card.diamond:SetPoint("TOPLEFT", 13, -10)
		self.cards[#self.cards + 1] = card
		self.card[self.col] = card
		-- The title MUST be a child of the card: frames draw above their parent's
		-- font strings, so a content-parented title is hidden behind the card.
		local fs = W:Text(card, "title")
		fs:SetText(text)
		fs:SetTextColor(PAL.accent[1], PAL.accent[2], PAL.accent[3])
		self.headers[#self.headers + 1] = fs
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", 26, -6)
		self.y[self.col] = card.topY - 31
		return fs
	end
	function st:Check(label, key, tip, onChange, tbl)
		local t = tbl or S()
		local c = W:Check(parent, label, function() return t[key] end, function(v)
			t[key] = v
			if onChange then onChange(v) else R:RequestRefresh() end
		end, tip)
		c:SetWidth(COL2 - 16)
		return self:Place(c, 20, 2)
	end
	function st:Slider(label, key, a, b, step, fmt, onChange)
		local s = W:Slider(parent, label, a, b, step, function() return S()[key] end, function(v)
			S()[key] = v
			if onChange then onChange(v) end
		end, fmt, COL2 - 16)
		return self:Place(s, 34, 6)
	end
	-- 1.18.0: option pickers are dropdowns (click opens the full list, current checked)
	-- instead of left-click next / right-click previous.
	function st:DropButton(labelFn, itemsFn, get, set, tip)
		local b
		b = W:Button(parent, "", COL2 - 30, 20, function(btn)
			local items = { { text = tip or labelFn(), isTitle = true } }
			for _, it in ipairs(itemsFn()) do
				items[#items + 1] = {
					text = it.label, checked = it.v == get(),
					func = function() set(it.v); b:SetLabel(labelFn()) end,
				}
			end
			W:Menu(btn, items)
		end)
		b:SetLabel(labelFn())
		b.Update = function(self) self:SetLabel(labelFn()) end
		if tip then W:SetTooltip(b, tip, "Click: choose from the list") end
		return self:Place(b, 20, 6)
	end
	function st:Note(text, wide)
		-- Notes are font strings too: parent them to the current card (when there is
		-- one) or the card background covers them — the 1.23.0 About tab lost most
		-- of its text this way. Anchoring stays in content coordinates.
		local fs = W:Text(self.card[self.col] or parent, "small")
		local w = wide and (2 * COL2 - 24) or (COL2 - 24)
		fs:SetWidth(w)
		fs:SetWordWrap(true)
		fs:SetJustifyH("LEFT")
		fs:SetText(text)
		fs:SetTextColor(0.65, 0.65, 0.65)
		-- GetStringHeight() can under-report before the frame is first shown (the
		-- Appearance legend note overlapped the next slider in game), so also estimate
		-- the wrapped line count from the measured text width and take the larger.
		local est = math.ceil((W:MeasureText(fs) or 0) / math.max(w, 1)) * ((R.settings.fontSize or 12) + 3)
		return self:Place(fs, math.max(fs:GetStringHeight() + 2, est), 6)
	end
	return st
end

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------
local builders = {}

builders.general = function(p)
	local st = Stacker(p)
	st:Place(W:Button(p, "Planning And Diagnostics", COL2 - 30, 22, function() R.Planning:Show("restock") end), 22, 6)
	st:Header("Window")
	st:Check("Replace Blizzard bags", "replaceBags", "Requires /reload to take full effect.", function() O:NeedReload() end)
	st:Check("Replace Blizzard bank", "replaceBank", "Requires /reload to take full effect.", function() O:NeedReload() end)
	st:Check("Replace Blizzard guild bank", "replaceGuildBank",
		"Rummage takes over after it reads live items in the selected view. Until then the default vault stays open. Requires /reload to take full effect.", function() O:NeedReload() end)
	st:Check("Open Bank and Guild Bank beside Bags", "dockBeside",
		"They open next to the Bags window (left if there's room, else right) with the same height and scale, no wider than Bags. Off: they open where you last left them.")
	st:Check("Lock window position", "locked", "Prevents moving and resizing; the corner scale grips and edge handles are hidden too.",
		function() R:EachUI(function(w) w:UpdateGrips() end) end)
	st:Check("Clear search when opened", "resetSearchOnOpen")
	st:Check("Remember last selected category", "rememberCategory",
		"On: the bag reopens on the category you used last, even after logging out. Off: it always opens on All Items.",
		function(v) if v then S().lastCategory = R.UI.category or "all" end end)
	st:Slider("Keep \"new\" marks for", "newCycles", 0, 10, 1,
		function(v) return v == 0 and "when closed" or (v == 1 and "1 close" or (v .. " closes")) end,
		nil)
	st:Note("New items keep their green edge bar for that many window closes, or until you hover them. 0 clears all marks when a Rummage window closes.")
	st:Slider("Keep \"unequipped\" marks for", "unequippedCycles", 0, 10, 1,
		function(v) return v == 0 and "off" or (v == 1 and "1 close" or (v .. " closes")) end,
		nil)
	st:Note("Gear you unequip joins the Unequipped category for that many Bags open/close cycles, so swapping equipment is easy to find.")
	st:Check("Sync category and search across open windows", "syncWindows",
		"Clicking a category or typing a search in one window applies it to the other open windows (Bank, Guild Bank, other characters) too.")
	st:Check("Minimap button", "show", nil, function() R.Minimap:Update() end, S().minimap)
	st:Check("Show the bag icons and \"xx/yy free\" in the footer", "showBagBar",
		"The footer strip of bag icons. Off: only the \"xx/yy free\" text remains, and it turns red when bags are nearly full (Low bag space warning).", function() R:RequestRefresh() end)
	local reset = W:Button(p, "Reset window position", COL2 - 30, 20, function() R:EachUI(function(w) w:ResetPosition() end) end)
	st:Place(reset, 20, 8)

	st:Header("Keybinds")
	st:Check("Open All Bags key opens Rummage", "takeoverKeybinds",
		"Your \"Open All Bags\" keybind opens this window instead. Uses override bindings: your saved keybinds are untouched.",
		function() R.Hooks:ApplyBindings(true) end)
	st:Check("Also backpack / single-bag keys", "takeoverBagKeys",
		"Routes Toggle Backpack and Toggle Bag 1-5 keys (e.g. B, F8-F12) here too.",
		function() R.Hooks:ApplyBindings(true) end)
	st:Note("Dedicated bindings: Esc > Options > Keybindings > AddOns > Rummage.")

	-- 1.18.0: Safety moved to the left column to balance the two General columns
	st:Header("Safety")
	st:Check("Warn about conflicting bag addons", "warnConflicts")
	local chk = W:Button(p, "Check for conflicts now", COL2 - 30, 20, function() R.Hooks:CheckConflicts(true) end)
	st:Place(chk, 20, 6)
	st:Slider("Low bag space warning at", "lowSpaceWarn", 0, 20, 1, function(v) return v == 0 and "off" or (v .. " free") end)
	st:Slider("Mail expiry warning within", "mailWarnDays", 0, 28, 1, function(v) return v == 0 and "off" or (v .. " days") end)
	st:Check("Keep daily gold history (/rum gold)", "goldHistory")
	st:Check("Tooltip hint: vendor or auction house", "sellHint",
		"Needs Auctionator. Shows whether a stack is worth more at the vendor or on the auction house.")
	st:Check("Search all characters while searching", "searchAllChars",
		"While the search box has text, results come from every character's cached bags (the 'All' button in the window header does the same). Results are view-only in this mode.")
	st:Check("Show tracked currencies in the footer", "showCurrencies",
		"Shows up to three currencies you marked \"Show on backpack\" in the currency window.", function() R:RequestRefresh() end)
	st:Check("Transfer to an open mail or trade window", "transferTargets",
		"With the Send Mail tab or a trade open, the Transfer button adds the listed items to it. Bound items are skipped.", function() R:RequestRefresh() end)

	st:Col(1)
	st:Header("Open automatically at")
	local ao = S().autoOpen
	st:Check("Merchant", "merchant", nil, nil, ao)
	st:Check("Mailbox", "mail", nil, nil, ao)
	st:Check("Auction House", "auction", nil, nil, ao)
	st:Check("Trade window", "trade", nil, nil, ao)
	st:Check("Banker", "bank", "Opens the Bank window when you talk to a banker.", nil, ao)
	st:Check("Guild vault", "guild", "Opens the Guild Bank window when you open the guild vault.", nil, ao)
	st:Check("Other Blizzard \"open bags\" calls", "other", nil, nil, ao)

	st:Header("Guild bank")
	st:Check("Also open Bags beside the guild bank", "guildOpenBags",
		"Opening the guild vault opens the Bags window too (if it was closed), so items can be dragged across. Bags closes again when you leave.")
	local TABMODES = { current = "Open on: the vault's current tab", all = "Open on: all tabs" }
	st:DropButton(function() return TABMODES[S().guildDefaultTab] or TABMODES.current end,
		function() return { { v = "current", label = TABMODES.current }, { v = "all", label = TABMODES.all } } end,
		function() return S().guildDefaultTab or "current" end,
		function(v) S().guildDefaultTab = v end,
		"Which tab the Guild Bank window lists when the vault opens")
	local RC = { "bags", "cursor", "none" }
	local RCLABEL = { bags = "Right-click: withdraw to bags", cursor = "Right-click: pick up", none = "Right-click: nothing" }
	st:DropButton(function() return RCLABEL[S().guildRightClick] or RCLABEL.bags end,
		function()
			local out = {}
			for _, v in ipairs(RC) do out[#out + 1] = { v = v, label = RCLABEL[v] } end
			return out
		end,
		function() return S().guildRightClick or "bags" end,
		function(v) S().guildRightClick = v end,
		"What right-clicking a guild bank item does (withdrawal limits always apply)")
	st:Check("Footer shows withdrawals left", "guildFooterLimits", nil, function() R:RequestRefresh() end)
	st:Check("Tooltips: counts in guild banks", "tooltipGuildCounts", nil, function() R:Fire("DATA_CHANGED") end)
	local resetG = W:Button(p, "Reset Guild Bank window position", COL2 - 30, 20, function() R.GuildUI:ResetPosition() end)
	st:Place(resetG, 20, 6)

	st:Header("Profiles")
	local profName = W:EditBox(p, COL2 - 30, 20)
	profName:SetText(R.db.profileName or "")
	st:Place(profName, 20, 4)
	local profSave = W:Button(p, "Save current settings as profile", COL2 - 30, 20, function()
		local n = profName:GetText() or ""
		if n ~= "" and R:SaveProfile(n) then R:Print("Profile '" .. n .. "' saved.") end
	end)
	st:Place(profSave, 20, 4)
	local profPick = W:Button(p, "Apply / delete profile...", COL2 - 30, 20, function(btn)
		local items = { { text = "Profiles", isTitle = true } }
		local names = {}
		for n in pairs(R.db.profiles) do names[#names + 1] = n end
		table.sort(names)
		if #names == 0 then items[#items + 1] = { text = "(none saved)", disabled = true } end
		for _, n in ipairs(names) do
			items[#items + 1] = {
				text = n, checked = R.db.profileName == n,
				func = function() R:ApplyProfile(n); profName:SetText(n) end,
				onDelete = function() R:DeleteProfile(n) end,
			}
		end
		R.Widgets:Menu(btn, items)
	end)
	st:Place(profPick, 20, 4)
	st:Check("Per-character profiles", "profilePerChar",
		"On: each character automatically re-applies the profile last used on it at login.")
	st:Check("Auto-switch profile by spec / zone", "autoProfile",
		"Use Context Profiles to select saved profiles for spec and instance types.")
	st:Place(W:Button(p, "Context Profiles...", COL2 - 30, 20, function() R.Tools:Show("profiles") end), 20, 6)
	st:Check("Remember window size and scale per view", "perViewSize",
		"Bags, Bank and other characters each keep their own size and scale.")
	st:Check("Keyboard navigation in the list", "keyboardNav",
		"Arrows / Page / Home / End select, Enter uses, Space cycles the favorite marker. Off while typing in search or in combat.")
	st:Check("Controller navigation in the list", "gamepadNav",
		"With a controller enabled: D-pad up/down select (left/right change category, or move in the grid), shoulders page, A uses, X cycles the favorite marker, Y marks junk, B clears the selection or closes. Off while typing in search or in combat.",
		function() R:EachUI(function(w) if w.SyncGamepad then w.SyncGamepad() end end); R:RequestRefresh() end)
	st:Check("Show controller prompts and focus button", "gamepadHints",
		"Shows the \"B: Back\" hints on tool surfaces and the \"Focus: Items\" footer button while controller navigation is active. Off: navigation still works, the prompts are hidden.",
		function() R:EachUI(function(w) if w.SyncGamepad then w.SyncGamepad() end end); R:RequestRefresh(); R:Fire("GAMEPAD_CONTEXT_CHANGED") end)
	return st
end

builders.appearance = function(p)
	local st = Stacker(p)
	st:Header("Theme")
	st:DropButton(function()
		local n = S().skin
		local t = W.themes[n]
		if n == "Auto" then return "Theme: Auto (" .. W:AutoTheme() .. ")" end
		return "Theme: " .. (t and t.label or n)
	end, function()
		local out = {}
		for _, n in ipairs(W.themeOrder) do
			local t = W.themes[n]
			out[#out + 1] = { v = n, label = (n == "Auto") and ("Auto (" .. W:AutoTheme() .. ")") or (t and t.label or n) }
		end
		return out
	end, function() return S().skin end, function(v) S().skin = v; O:Rebuild(); Relayout() end, "Theme")
	st:Check("Class-colored accent", "classAccent", nil, function() O:Rebuild(); Relayout() end)
	st:DropButton(function()
		local f = S().font
		return "Font: " .. ((f == nil or f == "") and "Theme default" or f)
	end, function()
		local out = {}
		for _, f in ipairs(W:FontList()) do out[#out + 1] = { v = f, label = (f == nil or f == "") and "Theme default" or f } end
		return out
	end, function() return S().font or "" end, function(v) S().font = v; Relayout() end, "Font (includes LibSharedMedia fonts)")
	st:Slider("Font size", "fontSize", 8, 18, 1, nil, Relayout)
	st:Slider("Scale", "scale", 0.6, 1.6, 0.05, function(v) return format("%.2f", v) end, Relayout)
	st:Slider("Background opacity", "alpha", 0.2, 1, 0.05, function(v) return format("%d%%", v * 100) end, Relayout)

	st:Header("Layout")
	st:Check("Show category sidebar", "showSidebar", nil, Relayout)
	st:Check("Categories as icons only (names on hover)", "compactSidebar",
		"Icon rail with item counts as badges. Bank and Guild Bank keep it on the edge away from Bags. Off: icons with names.", Relayout)
	st:DropButton(function() return "Category columns: " .. (S().categoryColumns or 1) end,
		function()
			local out = {}
			for _, n in ipairs({ 1, 2, 3 }) do out[#out + 1] = { v = n, label = n .. (n == 1 and " column" or " columns") } end
			return out
		end,
		function() return S().categoryColumns or 1 end,
		function(v)
			S().categoryColumns = v
			R:EachUI(function(w) w.catOffset = 0 end)
			Relayout()
		end, "Show one, two or three category bars.")
	st:DropButton(function()
		local side = S().sidebarSide or "auto"
		return "Category rail: " .. (side == "auto" and "Auto" or side == "left" and "Left" or "Right")
	end, function()
		return { { v = "auto", label = "Auto" }, { v = "left", label = "Left" }, { v = "right", label = "Right" } }
	end,
		function() return S().sidebarSide or "auto" end,
		function(v) S().sidebarSide = v; Relayout() end,
		"Auto keeps bank rails on the outside when windows dock.")
	st:Check("Hide empty categories", "hideEmptyCategories")
	st:Check("Rarity-colored edge bar on list rows", "qualityEdgeBar",
		"The thin bar on the left edge of each list row is tinted with the item's rarity (uncommon and better). Off: no bar.", function() R:RequestRefresh() end)
	st:Check("Rarity-colored border on item icons", "qualityIconBorder",
		"Item icons in the list and the grid get a rarity-colored outline. Off: a neutral border. The item name keeps its rarity color either way.", function() R:RequestRefresh() end)

	st:Col(1)
	st:Header("Items")
	st:DropButton(function() return "View: " .. (S().viewMode == "grid" and "Grid" or "List") end,
		function() return { { v = "list", label = "List" }, { v = "grid", label = "Grid" } } end,
		function() return S().viewMode end,
		function(v) S().viewMode = v; Relayout() end, "View mode")
	local groups = { "none", "category", "type", "quality", "bag" }
	local GROUPLABEL = { none = "None", category = "Category", type = "Type", quality = "Quality", bag = "Bag" }
	st:DropButton(function() return "Group by: " .. (GROUPLABEL[S().groupBy] or S().groupBy) end,
		function()
			local out = {}
			for _, g in ipairs(groups) do out[#out + 1] = { v = g, label = GROUPLABEL[g] or g } end
			return out
		end,
		function() return S().groupBy end,
		function(v) S().groupBy = v; R:RequestRefresh() end, "Grouping. Middle-click a column header in the main window cycles this too.")
	st:Slider("Row height (list)", "rowHeight", 16, 34, 1, nil, Relayout)
	st:Slider("Icon size (grid)", "gridSize", 26, 56, 2, nil, Relayout)
	st:Check("Combine identical stacks", "combineStacks")
	st:Check("Hide keys unless Keys category or keyring bag is selected", "hideKeysUnlessSelected",
		"Keyring items stay out of the main list unless you pick the Keys category or click the keyring bag icon.", function() R:RequestRefresh() end)
	st:Check("Favorites always on top", "favoritesFirst")
	st:Check("New items on top", "newFirst")
	st:Check("Unequipped items on top", "unequippedFirst", "Items in the automatic Unequipped category are pinned above everything else when sorting.")
	st:Check("Tint items you can't use", "tintUnusable",
		"Level, class, armor and weapon proficiency and profession requirements (red text in the item's tooltip).")
	st:Check("Quest-starter badges", "questBadges")
	st:Check("Item level on grid icons", "gridItemLevel")
	st:Check("Favorite marker on grid icons", "fav", nil, nil, S().gridBadges)
	st:Check("Junk coin on grid icons", "junk", nil, nil, S().gridBadges)
	st:Check("Upgrade arrow on grid icons", "upgrade", nil, nil, S().gridBadges)
	st:Check("New-item glow on grid icons", "newItem", nil, nil, S().gridBadges)
	st:Check("Stack count on grid icons", "count", nil, nil, S().gridBadges)
	st:Check("Colourblind-safe quality tags", "colorblindCues", "List Quality Tags And Grid F1–F8 Favorite, J Junk, Q0–Q7 Quality. Grid Icons Are At Least 40px When Enabled.", Relayout)
	st:Note("Grid Legend: F1–F8 Favorite; J Junk; Q0 Poor, Q1 Common, Q2 Uncommon, Q3 Rare, Q4 Epic, Q5 Legendary, Q6 Artifact, Q7 Heirloom.")
	st:Slider("Dim characters not seen for", "staleDays", 0, 90, 1, function(v) return v == 0 and "never" or (v .. " days") end)
	return st
end

builders.items = function(p)
	local st = Stacker(p)
	st:Header("Junk & merchants")
	st:Check("Sell junk automatically at merchants", "autoSellJunk")
	st:Check("Use Scrap's junk list (if installed)", "useScrap")
	st:Check("Never sell favorites", "protectFavorites")
	st:Check("Buyback-safe (sell max 12 per visit)", "buybackSafe", "Sells only the 12 most valuable junk items so every sale can still be bought back.")
	st:Check("Confirm sales with Uncommon+ items", "sellConfirmQuality", "Asks before selling junk when the batch includes a green or better item.")
	st:Place(W:Slider(p, "Confirm sales worth over", 0, 1000, 10,
		function() return math.floor((S().sellConfirmValue or 0) / 10000) end,
		function(v) S().sellConfirmValue = v * 10000 end,
		function(v) return v == 0 and "off" or (v .. "g") end), 34, 6)
	st:Check("Auto-repair at merchants", "autoRepair")
	st:Check("Prefer guild funds for repairs", "autoRepairGuild")
	st:Note("Mark junk: click the coin column, or Alt+right-click an item. Grey items are junk by default.")
	local rulesBtn = W:Button(p, "Auto-junk rules...", COL2 - 30, 20, function(btn)
		local items = { { text = "Auto-junk rules (search syntax)", isTitle = true } }
		local rules = R.db.junkRules
		if #rules == 0 then items[#items + 1] = { text = "(none)", disabled = true } end
		for i, q in ipairs(rules) do
			items[#items + 1] = {
				text = q,
				onDelete = function()
					table.remove(R.db.junkRules, i)
					R:RequestRefresh()
				end,
			}
		end
		if #rules < 8 then
			items[#items + 1] = { text = "Add rule...", func = function() R.Tools:Show("preview") end }
		end
		R.Widgets:Menu(btn, items)
	end)
	st:Place(rulesBtn, 20, 6)
	st:Place(W:Button(p, "Preview A Junk Rule...", COL2 - 30, 20, function() R.Tools:Show("preview") end), 20, 4)
	st:Place(W:Button(p, "Keep Quantities...", COL2 - 30, 20, function() R.Tools:Show("keep") end), 20, 4)
	st:Place(W:Button(p, "Action History...", COL2 - 30, 20, function() R.Tools:Show("history") end), 20, 6)
	st:Note("Items matching a rule count as junk. Favorites are never junk by rule; manual marks win. Example: q:poor ilvl<5")

	st:Header("Values")
	st:Check("Price columns show whole stack", "stackValue")
	local lbl = W:Text(p, "normal")
	lbl:SetText("TSM price source:")
	st:Place(lbl, 16, 2)
	local eb = W:EditBox(p, COL2 - 30, 20)
	eb:SetText(S().tsmSource or "DBMarket")
	eb:SetScript("OnEnterPressed", function(self)
		local v = self:GetText()
		if v and v ~= "" then S().tsmSource = v end
		self:ClearFocus()
		R:RequestRefresh()
	end)
	st:Place(eb, 20, 6)

	st:Col(1)
	st:Header("Tooltips")
	local function tipChanged() R:Fire("DATA_CHANGED") end
	st:Check("Item counts from all characters", "tooltipCounts", nil, tipChanged)
	st:Check("...even when Syndicator is installed", "tooltipWithSyndicator", nil, tipChanged)
	st:Check("Only characters on this realm", "tooltipRealmOnly", nil, tipChanged)

	st:Header("Upgrade popup")
	st:Check("Show when I loot an upgrade", "upgradePopup",
		"A small popup appears when new gear is better than what you're wearing, with a one-click Equip button.")
	st:Check("Show stat changes in the popup", "upgradeStatDiff")
	st:Check("Judge by item level without Pawn", "upgradeIlvlFallback",
		"With Pawn installed, Pawn decides. Without it, higher item level for your armor type counts as an upgrade.")
	st:Check("Play a sound", "upgradeSound")
	st:Slider("Hide after", "upgradeDuration", 0, 60, 5, function(v) return v == 0 and "never" or (v .. "s") end)
	local prev = W:Button(p, "Preview / move popup", COL2 - 30, 20, function() R.Upgrade:Test() end)
	st:Place(prev, 20, 4)
	local rpos = W:Button(p, "Reset popup position", COL2 - 30, 20, function() R.Upgrade:ResetPosition() end)
	st:Place(rpos, 20, 4)
	local unign = W:Button(p, "Clear ignored upgrades", COL2 - 30, 20, function()
		wipe(R.db.upgradeIgnore); R:Print("Ignored upgrades cleared.")
	end)
	st:Place(unign, 20, 8)

	st:Header("Data")
	local forget = W:Button(p, "Forget a character...", COL2 - 30, 20, function(btn) R.UI:ShowCharMenu(btn) end)
	st:Place(forget, 20, 6)
	local unfav = W:Button(p, "Clear all favorites", COL2 - 30, 20, function()
		wipe(R.db.favorites); R:RequestRefresh(); R:Print("Favorites cleared.")
	end)
	st:Place(unfav, 20, 6)
	local unjunk = W:Button(p, "Clear junk overrides", COL2 - 30, 20, function()
		wipe(R.db.junk); R:RequestRefresh(); R:Print("Junk overrides cleared.")
	end)
	st:Place(unjunk, 20, 6)
	local resetAll = W:Button(p, "|cffff6060Reset all settings|r", COL2 - 30, 20, function()
		R:ResetSettings(); R:EachUI(function(w) w:ApplyPosition() end); O:Rebuild(); Relayout()
	end)
	st:Place(resetAll, 20, 6)
	return st
end

builders.columns = function(p)
	local st = Stacker(p)
	st.wideCards = true
	st:Header("Columns (order top to bottom = left to right)")
	local cfg = S().columns
	local rows = {}
	local function build()
		for _, r in ipairs(rows) do r:Hide() end
		local i = 0
		for _, key in ipairs(cfg.order) do
			local col = R.Columns.byKey[key]
			if col and (not col.available or col.available()) then
				i = i + 1
				local r = rows[i]
				if not r then
					r = CreateFrame("Frame", nil, p)
					r:SetSize(WIDTH - 40, 22)
					r:SetPoint("TOPLEFT", 12, -56 - (i - 1) * 24)
					r.check = W:Check(r, "", function() return not cfg.hidden[r.key] end, function(v)
						cfg.hidden[r.key] = (not v) or nil
						R:EachUI(function(w) w:Layout() end)
					end)
					r.check:SetPoint("LEFT")
					r.up = W:Button(r, "Up", 36, 18, function() R.Columns:Move(r.key, -1); build(); R:EachUI(function(w) w:Layout() end) end)
					r.up:SetPoint("LEFT", 300, 0)
					r.down = W:Button(r, "Down", 44, 18, function() R.Columns:Move(r.key, 1); build(); R:EachUI(function(w) w:Layout() end) end)
					r.down:SetPoint("LEFT", r.up, "RIGHT", 4, 0)
					r.width = W:Text(r, "small")
					r.width:SetPoint("LEFT", r.down, "RIGHT", 10, 0)
					-- Text alignment (Left / Center / Right); click to cycle
					r.align = W:Button(r, "", 60, 18, function()
						R.Columns:CycleAlign(r.key); build(); R:EachUI(function(w) w:Layout() end)
					end)
					r.align:SetPoint("LEFT", 460, 0)
					rows[i] = r
				end
				r.key = key
				local label = col.label or col.title or key
				r.label = r.label or W:Text(r, "normal")
				r.label:SetPoint("LEFT", 26, 0)
				r.label:SetText(label)
				r.check:Update()
				r.check:SetEnabled(not col.fixed)
r.width:SetText(col.flex and not cfg.widths[key] and "fills" or (R.Columns:Width(col) .. "px"))
				local textCol = col.kind == "text"
				r.align:SetShown(textCol)
				if textCol then
					local ALIGN_LABEL = { LEFT = "Left", CENTER = "Center", RIGHT = "Right" }
					r.align.text:SetText(ALIGN_LABEL[R.Columns:Align(col)] or "Left")
				end
				r:Show()
			end
		end
	end
	build()
	-- The rows are placed outside the stacker, so publish the page height explicitly:
	-- without it the Reset button anchored to the (short) content bottom and overlapped
	-- the last column rows in game.
	do
		local n = 0
		for _, key in ipairs(cfg.order) do
			local col = R.Columns.byKey[key]
			if col and (not col.available or col.available()) then n = n + 1 end
		end
		st.contentHeight = 56 + n * 24 + 44
		p:SetHeight(st.contentHeight)
	end
	local reset = W:Button(p, "Reset widths", 100, 20, function() wipe(cfg.widths); build(); R:EachUI(function(w) w:Layout() end) end)
	reset:SetPoint("BOTTOMLEFT", 12, 12)
	local resetAlign = W:Button(p, "Reset alignment", 110, 20, function() wipe(cfg.align); build(); R:EachUI(function(w) w:Layout() end) end)
	resetAlign:SetPoint("LEFT", reset, "RIGHT", 6, 0)
	local note = W:Text(p, "small")
	note:SetPoint("LEFT", resetAlign, "RIGHT", 10, 0)
	note:SetText("Tip: click Left/Center/Right to change a column's alignment. Right-click a header to toggle, drag its edge to resize.")
	note:SetTextColor(0.65, 0.65, 0.65)
	return st
end

builders.categories = function(p)
	local st = Stacker(p)
	st.wideCards = true
	st:Header("Custom categories")
	local rows = {}
	local add, help
	local function build()
		for _, r in ipairs(rows) do r:Hide() end
		for i, def in ipairs(R.db.categories) do
			local r = rows[i]
			if not r then
				r = CreateFrame("Frame", nil, p)
				r:SetSize(WIDTH - 30, 24)
				r:SetPoint("TOPLEFT", 12, -56 - (i - 1) * 26)
				r.name = W:EditBox(r, 130, 20)
				r.name:SetPoint("LEFT")
				r.query = W:EditBox(r, 170, 20)
				r.query:SetPoint("LEFT", r.name, "RIGHT", 4, 0)
				r.section = W:EditBox(r, 85, 20)
				r.section:SetPoint("LEFT", r.query, "RIGHT", 4, 0)
				W:SetTooltip(r.section, "Category section", "Use the same section name to group categories together.")
				local function save()
					local d = R.db.categories[r.idx]
					if d then
						d.name = r.name:GetText() ~= "" and r.name:GetText() or d.name
						d.query = r.query:GetText() or ""
						local section = (r.section:GetText() or ""):match("^%s*(.-)%s*$")
						d.section = section ~= "" and section:sub(1, 32) or "Custom"
						R:RequestRefresh()
					end
				end
				r.name:SetScript("OnEnterPressed", function(self) save(); self:ClearFocus() end)
				r.query:SetScript("OnEnterPressed", function(self) save(); self:ClearFocus() end)
				r.section:SetScript("OnEnterPressed", function(self) save(); self:ClearFocus() end)
				r.name:SetScript("OnEditFocusLost", save)
				r.query:SetScript("OnEditFocusLost", save)
				r.section:SetScript("OnEditFocusLost", save)
				r.up = W:Button(r, "Up", 30, 20, function() R.Categories:MoveCustom(r.idx, -1); build(); R:RequestRefresh() end)
				r.up:SetPoint("LEFT", r.section, "RIGHT", 4, 0)
				r.down = W:Button(r, "Dn", 30, 20, function() R.Categories:MoveCustom(r.idx, 1); build(); R:RequestRefresh() end)
				r.down:SetPoint("LEFT", r.up, "RIGHT", 2, 0)
				r.del = W:Button(r, "|cffff6060X|r", 22, 20, function()
					R.Categories:RemoveCustom(r.idx); build(); R:RequestRefresh()
				end)
				r.del:SetPoint("LEFT", r.down, "RIGHT", 2, 0)
				rows[i] = r
			end
			r.idx = i
			r.name:SetText(def.name or "")
			r.query:SetText(def.query or "")
			r.section:SetText(def.section or "Custom")
			r:Show()
		end
		add:ClearAllPoints()
		add:SetPoint("TOPLEFT", 12, -60 - #R.db.categories * 26)
		help:ClearAllPoints()
		help:SetPoint("TOPLEFT", add, "BOTTOMLEFT", 0, -10)
		-- Help is a FontString, so GetChildren() cannot discover its lower edge.
		local extent = 60 + #R.db.categories * 26 + 20 + 10 + help:GetStringHeight() + 16
		st.contentHeight = extent
		p.categoryExtent = extent
		p:SetHeight(extent)
	end
	add = W:Button(p, "+ Add category", 120, 20, function()
		R.Categories:AddCustom("New category", "")
		build()
		R:RequestRefresh()
	end)
	help = W:Text(p, "small")
	help:SetWidth(WIDTH - 40)
	help:SetWordWrap(true)
	help:SetJustifyH("LEFT")
	help:SetTextColor(0.65, 0.65, 0.65)
	help:SetText("Group categories by entering the same section name. Filters use search syntax. Examples:\n" ..
		"  #boe q>=uncommon      bind-on-equip greens and better\n" ..
		"  type:consumable | #quest     consumables or quest items\n" ..
		"  ilvl>=40 !#bound      unbound gear, item level 40+\n" ..
		"  value>5g              anything worth over 5 gold at a vendor")
	p.categoryHelp, p.categoryAdd, p.categoryRows, p.categoryRebuild = help, add, rows, build
	build()
	return st
end

builders.about = function(p)
	local st = Stacker(p)
	st.wideCards = true
	st:Header("Rummage " .. R.version)
	st:Note("A list-view bag and bank replacement for WoW Forever by Malikor. Licensed GPLv3.")
	st:Header("Integrations detected")
	st:Note(R.Integrations:Summary())
	st:Note("Supported: Auctionator, TradeSkillMaster, Pawn, Can I Mog It?, Scrap, Syndicator, LibSharedMedia, LibDataBroker/LibDBIcon. Themes adapt to ElvUI, EllesmereUI, GW2 UI, Tukui and NDui.", true)
	st:Header("Keybinds")
	st:Note("Routed to Rummage: " .. (R.Hooks:BoundKeys() or "none"))
	st:Header("Slash commands")
	st:Note("/rum  toggle bags\n/rum bank  toggle bank\n/rum guild  toggle guild bank\n/rum search <text>\n/rum config\n/rum restack\n/rum sell\n/rum buyback [n|all]\n/rum junklog · /rum history\n/rum gold  ·  /rum mail  ·  /rum perf\n/rum inventory  ·  /rum apicheck [export]\n/rum conflicts\n/rum reset  (window position)\n/rum export · /rum import <string>")
	st:Header("Report a problem")
	st:Place(W:Button(p, "Report a Problem", COL2 - 30, 20,
		function() R.Debug:OpenSupportReport(false) end), 20, 4)
	st:Place(W:Button(p, "Copy Report Form Link", COL2 - 30, 20,
		function() R.Debug:OpenSupportReport(true) end), 20, 4)
	st:Note("Review and copy the short report. Paste it into the optional field on the form. Nothing is sent from the game.", true)
	st:Header("Settings sharing")
	local expB = W:Button(p, "Export settings...", COL2 - 30, 20, function() StaticPopup_Show("RUMMAGE_EXPORT_SETTINGS") end)
	st:Place(expB, 20, 4)
	local impB = W:Button(p, "Import settings...", COL2 - 30, 20, function() StaticPopup_Show("RUMMAGE_IMPORT_SETTINGS") end)
	st:Place(impB, 20, 4)
	st:Note("The string covers settings, columns, custom categories, auto-junk rules, keep quantities and context profile mappings. Action history stays local; favorites, junk marks and character caches are not included.", true)
	st:Header("Mouse")
	st:Note("Star column: left-click sets the star mark, middle-click or Ctrl+click clears, right-click picks one of the 8 markers\nAlt+click item: cycle favorite marker\nAlt+right-click item: toggle junk\nClick a bag icon: show only that bag  ·  right-click: empty it\nDrag items onto empty list space to drop them in a free slot", true)
	return st
end

local TABS = {
	{ "general", R.L.tabGeneral, "Interface\\Icons\\INV_Misc_Note_02" },
	{ "appearance", R.L.tabAppearance, "Interface\\Icons\\INV_Potion_51" },
	{ "items", R.L.tabItems, "Interface\\Icons\\INV_Misc_Coin_02" },
	{ "columns", R.L.tabColumns, "Interface\\Icons\\INV_Misc_Gear_01" },
	{ "categories", R.L.tabCategories, "Interface\\Icons\\INV_Misc_Bag_07" },
	{ "about", R.L.tabAbout, "Interface\\Icons\\INV_Misc_QuestionMark" },
}

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
function O:Create()
	W = R.Widgets
	local f = CreateFrame("Frame", "RummageOptions", UIParent, API.Backdrop)
	R:WatchGamepadSurface(f)
	f:SetSize(WIDTH, HEIGHT)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:Hide()
	table.insert(UISpecialFrames, "RummageOptions")
	self.frame = f

	-- 1.22.0: title centered like a dialog title bar; tabs are a vertical icon rail on
	-- the left (selected tab highlighted in the accent color), content on the right.
	f.title = W:Text(f, "title")
	f.title:SetPoint("TOP", 0, -13)
	f.title:SetText("|cffd9a441Rummage|r Settings")
	local close = W:Button(f, "X", 22, 22, function() f:Hide() end)
	close:SetPoint("TOPRIGHT", -8, -8)

	-- 1.23.0 polish: addon icon in the title bar, an accent rule under the title, solid
	-- panels behind the tab rail and the content area, and rules above the footer.
	f.logo = f:CreateTexture(nil, "ARTWORK")
	f.logo:SetSize(22, 22)
	f.logo:SetPoint("TOPLEFT", 10, -7)
	f.logo:SetTexture("Interface\\AddOns\\Rummage\\Media\\Icon")
	f.logo:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local function Rule(vertical)
		local t = f:CreateTexture(nil, "ARTWORK")
		t:SetTexture(WHITE)
		t:SetVertexColor(PAL.border[1], PAL.border[2], PAL.border[3], 0.8)
		return t
	end
	f.titleRule = Rule()
	f.titleRule:SetPoint("TOPLEFT", 8, -34)
	f.titleRule:SetPoint("TOPRIGHT", -8, -34)
	f.titleRule:SetHeight(1)
	f.titleRule:SetVertexColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 0.55)
	f.titleDiamondL = Diamond(f, 7)
	f.titleDiamondL:SetPoint("TOP", -104, -10)
	f.titleDiamondR = Diamond(f, 7)
	f.titleDiamondR:SetPoint("TOP", 104, -10)
	f.footerDiamond = Diamond(f, 7)
	f.footerDiamond:SetPoint("BOTTOM", 0, 23)
	f.footerRule = Rule()
	f.footerRule:SetPoint("BOTTOMLEFT", 8, 26)
	f.footerRule:SetPoint("BOTTOMRIGHT", -8, 26)
	f.footerRule:SetHeight(1)
	f.railBG = CreateFrame("Frame", nil, f, API.Backdrop)
	f.railBG:SetPoint("TOPLEFT", 6, -38)
	f.railBG:SetPoint("BOTTOMLEFT", 6, 30)
	f.railBG:SetWidth(RAIL_W - 2)
	W:Backdrop(f.railBG, "flat", PAL.panel, { PAL.border[1], PAL.border[2], PAL.border[3], 0.5 })
	f.contentBG = CreateFrame("Frame", nil, f, API.Backdrop)
	f.contentBG:SetPoint("TOPLEFT", RAIL_W + 4, -38)
	f.contentBG:SetPoint("BOTTOMRIGHT", -6, 30)
	W:Backdrop(f.contentBG, "flat", PAL.panel, { PAL.border[1], PAL.border[2], PAL.border[3], 0.5 })

	self.tabButtons = {}
	local prev
	for _, t in ipairs(TABS) do
		local b = W:Button(f, t[2], RAIL_W - 20, 30, function() O:Show(t[1]) end)
		b.fillActive = true
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(18, 18)
		b.icon:SetPoint("LEFT", 10, 0)
		b.icon:SetTexture(t[3])
		-- 1.23.0: accent bar on the left edge of the active tab (SetActive already
		-- recolors the border and label; the bar makes the selection unmissable).
		b.railBar = b:CreateTexture(nil, "ARTWORK")
		b.railBar:SetTexture(WHITE)
		b.railBar:SetVertexColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 1)
		b.railBar:SetPoint("TOPLEFT", 0, 0)
		b.railBar:SetPoint("BOTTOMLEFT", 0, 0)
		b.railBar:SetWidth(3)
		b.railBar:Hide()
		if b.text then b.text:ClearAllPoints(); b.text:SetPoint("LEFT", b.icon, "RIGHT", 8, 0) end
		if prev then b:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -6) else b:SetPoint("TOPLEFT", 10, -44) end
		prev = b
		self.tabButtons[t[1]] = b
	end
	self.reloadNote = W:Text(f, "small")
	self.reloadNote:SetPoint("BOTTOMRIGHT", -14, 10)
	self.reloadNote:SetTextColor(1, 0.4, 0.4)
	self.hint = W:Text(f, "small")
	self.hint:SetPoint("BOTTOM", 0, 10)
	self.hint:SetJustifyH("CENTER")
	self.hint:SetTextColor(0.6, 0.6, 0.6)
	self.hint:SetText("Customize how Rummage works and looks in game.")
	-- Settings apply as you change them, so the footer action is a gold Done button
	-- (reference layout) rather than an Apply button.
	local done = W:Button(f, "Done", 92, 20, function() f:Hide() end)
	done.fillActive = true
	done:SetActive(true)
	done:SetPoint("BOTTOMRIGHT", -12, 4)
	self.doneButton = done
	self.pages = {}
	self:ApplyChrome()
end

-- 1.23.0: the Settings window always wears the reference chrome (flat navy + bronze),
-- not the active suite theme's frame style. Cards/rail/panels use the same palette.
function O:ApplyChrome()
	local f = self.frame
	if not f then return end
	RefreshPAL()
	-- Same backdrop route as the main windows, so the frame style follows the theme.
	W:Backdrop(f, "main")
	if not f.innerFrame then
		f.innerFrame = CreateFrame("Frame", nil, f, API.Backdrop)
		f.innerFrame:SetPoint("TOPLEFT", 5, -5)
		f.innerFrame:SetPoint("BOTTOMRIGHT", -5, 5)
		f.innerFrame:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
	end
	W:Backdrop(f.innerFrame, "flat", { 0, 0, 0, 0 }, { PAL.border[1], PAL.border[2], PAL.border[3], 0.45 })
	if f.railBG then W:Backdrop(f.railBG, "flat", PAL.panel, { PAL.border[1], PAL.border[2], PAL.border[3], 0.5 }) end
	if f.contentBG then W:Backdrop(f.contentBG, "flat", PAL.panel, { PAL.border[1], PAL.border[2], PAL.border[3], 0.5 }) end
	if f.titleRule then f.titleRule:SetVertexColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 0.55) end
	if f.footerRule then f.footerRule:SetVertexColor(PAL.border[1], PAL.border[2], PAL.border[3], 0.8) end
	for _, d in ipairs({ f.titleDiamondL, f.titleDiamondR, f.footerDiamond }) do
		if d then d:SetVertexColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 1) end
	end
	-- Filled buttons (tab rail + Done) take the theme accent as their fill.
	for _, b in pairs(self.tabButtons or {}) do b.fillColor = PAL.accent end
	if self.doneButton then self.doneButton.fillColor = PAL.accent end
end

function O:NeedReload()
	if self.reloadNote then self.reloadNote:SetText("Some changes need /reload") end
end

-- 1.21.0: size the window ONCE to the tallest tab, so switching tabs never changes the
-- window's size and no tab needs scrolling (unless it exceeds the screen cap).
function O:FitOnce()
	local f = self.frame
	if not f then return end
	local maxH = 0
	for _, page in pairs(self.pages) do
		local c = page.content
		if c then
			-- grow for widgets placed outside the stacker (the column list)
			local top, low = c:GetTop(), nil
			if top then
				for _, child in ipairs({ c:GetChildren() }) do
					local b = child.IsShown and child:IsShown() and child:GetBottom()
					if b and (not low or b < low) then low = b end
				end
				if low and top - low + 16 > c:GetHeight() then c:SetHeight(top - low + 16) end
			end
			maxH = math.max(maxH, c:GetHeight() or 0)
		end
	end
	local screenH = (UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 1080
	local cap = math.min(MAX_H, screenH - 60)
	f:SetHeight(math.max(MIN_H, math.min(cap, maxH + CHROME_H)))
end

-- Refreshes every built page in place (theme colors, labels, values). Pages are never
-- rebuilt: WoW frames can't be destroyed, so rebuilding leaked every widget each time.
function O:Rebuild()
	if not self.frame then return end
	W:InvalidateTheme()
	self:ApplyChrome()
	W:RefreshButtons()
	for _, b in pairs(self.tabButtons or {}) do
		if b.railBar then b.railBar:SetVertexColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 1) end
	end
	for _, page in pairs(self.pages) do
		local st = page.stacker
		if st then
			for _, card in ipairs(st.cards or {}) do
				W:Backdrop(card, "flat", PAL.card, { PAL.border[1], PAL.border[2], PAL.border[3], 0.55 })
				if card.bar then card.bar:SetVertexColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 1) end
				if card.rule then card.rule:SetVertexColor(PAL.border[1], PAL.border[2], PAL.border[3], 0.55) end
				if card.diamond then card.diamond:SetVertexColor(PAL.accent[1], PAL.accent[2], PAL.accent[3], 1) end
			end
			for _, fs in ipairs(st.headers) do fs:SetTextColor(PAL.accent[1], PAL.accent[2], PAL.accent[3]) end
			for _, w in ipairs(st.widgets) do
				if w.Update then w:Update() end
			end
		end
	end
end

function O:BuildPage(tab)
	-- Each tab is a scroll frame: the window is sized once to the tallest tab (1.21.0),
	-- so normally nothing scrolls; the scrollbar only appears past the screen cap.
	local page = CreateFrame("ScrollFrame", nil, self.frame)
	page:SetPoint("TOPLEFT", RAIL_W + 8, -56)
	page:SetPoint("BOTTOMRIGHT", -4, 24)
	local content = CreateFrame("Frame", nil, page)
	content:SetSize(WIDTH - RAIL_W - 24, 10)
	page:SetScrollChild(content)
	page:EnableMouseWheel(true)
	page:SetScript("OnMouseWheel", function(sf, delta)
		local top = sf:GetVerticalScrollRange() or 0
		sf:SetVerticalScroll(math.min(top, math.max(0, (sf:GetVerticalScroll() or 0) - delta * 40)))
	end)
	local sb = CreateFrame("Slider", nil, page)
	sb:SetOrientation("VERTICAL")
	sb:SetWidth(8)
	sb:SetPoint("TOPRIGHT", page, "TOPRIGHT", -2, -2)
	sb:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -2, 2)
	local thumb = sb:CreateTexture(nil, "OVERLAY")
	thumb:SetColorTexture(1, 1, 1, 0.25)
	thumb:SetSize(8, 36)
	sb:SetThumbTexture(thumb)
	sb:SetMinMaxValues(0, 0)
	sb:SetValueStep(1)
	sb:Hide()
	sb:SetScript("OnValueChanged", function(_, v) page:SetVerticalScroll(v) end)
	page:SetScript("OnScrollRangeChanged", function(_, _, yrange)
		yrange = yrange or 0
		sb:SetMinMaxValues(0, yrange)
		sb:SetShown(yrange > 0)
	end)
	page:SetScript("OnVerticalScroll", function(_, off) sb:SetValue(off or 0) end)
	page.stacker = builders[tab](content)
	page.content = content
	local st = page.stacker
	content:SetHeight(math.max(10, math.max(-(st.y[0] or 0), -(st.y[1] or 0)) + 16, st.contentHeight or 0))
	self.pages[tab] = page
	return page
end

function O:Show(tab)
	if not self.frame then self:Create() end
	W:Backdrop(self.frame, "main")
	self:ApplyChrome()
	tab = tab or self.current or "general"
	-- 1.21.0: build every tab once up front, then fix the window size to the tallest
	-- page. Switching tabs afterwards never resizes the window.
	if not self.builtAll then
		self.builtAll = true
		for _, t in ipairs(TABS) do self:BuildPage(t[1]) end
		self:FitOnce()
		if C_Timer and C_Timer.After then
			-- re-measure after layout so out-of-flow widgets (Columns list) are included
			C_Timer.After(0.2, function() O:FitOnce() end)
		end
	end
	for key, page in pairs(self.pages) do page:SetShown(key == tab) end
	for key, b in pairs(self.tabButtons) do
		b:SetActive(key == tab)
		if b.railBar then b.railBar:SetShown(key == tab) end
	end
	self.current = tab
	self.frame:Show()
end

function O:Toggle()
	if self.frame and self.frame:IsShown() then self.frame:Hide() else self:Show() end
end

-- Entry in Blizzard's AddOns settings list
function O:Init()

	local panel = CreateFrame("Frame")
	panel.name = "Rummage"
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Rummage")
	local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	btn:SetSize(200, 26)
	btn:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
	btn:SetText("Open Rummage settings")
	btn:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
		if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
		O:Show()
	end)
	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		local cat = Settings.RegisterCanvasLayoutCategory(panel, "Rummage")
		Settings.RegisterAddOnCategory(cat)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end
