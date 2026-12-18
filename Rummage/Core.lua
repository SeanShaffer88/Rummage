-- Rummage: list-view bag & bank replacement for WoW Forever.
-- Copyright (C) 2026 Malikor. Licensed under the GNU GPL v3 or later (see LICENSE).

local ADDON, ns = ...

-- Upvalue frequently used globals (faster than _G hash lookups in hot paths).
local pairs, ipairs, type, tonumber, tostring, next = pairs, ipairs, type, tonumber, tostring, next
local pcall, wipe = pcall, wipe
local floor, max, min = math.floor, math.max, math.min
local format, concat = string.format, table.concat
local GetTime = GetTime
local debugprofilestop = debugprofilestop

local R = {}
ns.R = R
_G.Rummage = R

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
R.name = ADDON
R.title = "Rummage"
R.version = (GetMeta and GetMeta(ADDON, "Version")) or "dev"
R.media = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
-- One frame dispatches every event to per-event handler lists. Handler lists are
-- copy-on-write, so (un)registering from inside a handler never corrupts iteration.
local eventFrame = CreateFrame("Frame")
local eventHandlers = {}

-- Diagnostics (see Debug.lua). All counters are no-ops unless debug mode is on.
local debugOn = false
R.stats = { events = {}, timings = {}, messages = {} }
local statEvents, statTimings = R.stats.events, R.stats.timings

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = eventHandlers[event]
	if not list then return end
	if debugOn then statEvents[event] = (statEvents[event] or 0) + 1 end
	for i = 1, #list do
		list[i](event, ...)
	end
end)

-- Registers fn for event. Unknown events (not present in this client) are ignored.
function R:RegisterEvent(event, fn)
	local list = eventHandlers[event]
	local new = {}
	if list then
		for i = 1, #list do new[i] = list[i] end
	else
		local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
		if not ok then return false end
	end
	new[#new + 1] = fn
	eventHandlers[event] = new
	return true
end

-- Removes fn from event; unregisters the event from the client when no handlers remain.
function R:UnregisterEvent(event, fn)
	local list = eventHandlers[event]
	if not list then return end
	local new = {}
	for i = 1, #list do
		if list[i] ~= fn then new[#new + 1] = list[i] end
	end
	if #new == 0 then
		eventHandlers[event] = nil
		pcall(eventFrame.UnregisterEvent, eventFrame, event)
	else
		eventHandlers[event] = new
	end
end

-- Registers a handler that runs once and then unregisters itself (startup events).
function R:RegisterEventOnce(event, fn)
	local wrapper
	wrapper = function(...)
		R:UnregisterEvent(event, wrapper)
		fn(...)
	end
	return R:RegisterEvent(event, wrapper)
end

function R:IsDebug() return debugOn end
function R:SetDebug(on)
	debugOn = on and true or false
	if debugOn then
		wipe(statEvents); wipe(statTimings); wipe(R.stats.messages)
	end
end

-- Profiling: t0 = R:ProfileStart() ... R:ProfileEnd("name", t0). Free when debug is off.
function R:ProfileStart()
	if debugOn and debugprofilestop then return debugprofilestop() end
end
function R:ProfileEnd(name, t0)
	if not t0 then return end
	local ms = debugprofilestop() - t0
	local t = statTimings[name]
	if not t then t = { n = 0, total = 0, max = 0 }; statTimings[name] = t end
	t.n = t.n + 1
	t.total = t.total + ms
	if ms > t.max then t.max = ms end
end

---------------------------------------------------------------------------
-- Internal messages
---------------------------------------------------------------------------
local listeners = {}

function R:Listen(msg, fn)
	listeners[msg] = listeners[msg] or {}
	table.insert(listeners[msg], fn)
end

function R:Fire(msg, ...)
	local list = listeners[msg]
	if not list then return end
	if debugOn then local m = R.stats.messages; m[msg] = (m[msg] or 0) + 1 end
	for i = 1, #list do
		list[i](msg, ...)
	end
end

---------------------------------------------------------------------------
-- Next-frame job scheduler (coalesces repeated requests by key)
---------------------------------------------------------------------------
local pending = {}
local scheduler = CreateFrame("Frame")
scheduler:Hide()
scheduler:SetScript("OnUpdate", function(self)
	self:Hide()
	local jobs = pending
	pending = {}
	for _, fn in pairs(jobs) do
		local ok, err = pcall(fn)
		if not ok then geterrorhandler()(err) end
	end
end)

function R:Defer(key, fn)
	pending[key] = fn
	scheduler:Show()
end

-- Coalesced, rate-limited window refresh (max ~12/s even during loot/bag-update storms).
local lastRefresh, refreshQueued = 0, false
local function DoRefresh()
	refreshQueued = false
	lastRefresh = GetTime()
	if R.UI and R.UI.Refresh then
		local t0 = R:ProfileStart()
		R:EachUI(function(w) w:Refresh() end)
		R:ProfileEnd("UI:Refresh", t0)
	end
end
function R:RequestRefresh()
	R:Fire("PLANNING_INVALIDATED")
	if refreshQueued then return end
	refreshQueued = true
	local wait = 0.08 - (GetTime() - lastRefresh)
	if wait > 0 and C_Timer then
		C_Timer.After(wait, function() R:Defer("refresh", DoRefresh) end)
	else
		R:Defer("refresh", DoRefresh)
	end
end

BINDING_HEADER_RUMMAGE = "Rummage"
BINDING_NAME_RUMMAGE_TOGGLE = "Toggle bags"
BINDING_NAME_RUMMAGE_TOGGLE_BANK = "Toggle bank (cached or live)"
BINDING_NAME_RUMMAGE_TOGGLE_GUILD = "Toggle guild bank (cached or live)"
BINDING_NAME_RUMMAGE_SEARCH = "Open bags and focus search"

---------------------------------------------------------------------------
-- Localization scaffolding: enUS strings live here; a translation file can set
-- RummageLocales["deDE"] = { key = "...", ... } before this file loads. Chrome
-- strings (tabs, buttons, footer, minimap, options tabs) route through R.L;
-- longer option labels migrate incrementally.
---------------------------------------------------------------------------
R.L = {
	bags = "Bags", bank = "Bank", guild = "Guild Bank", guildShort = "Guild", allTabs = "All tabs", toGrid = "Grid", toList = "List",
	transfer = "Transfer", toBags = "To Bags", toBank = "To Bank",
	sort = "Sort", restack = "Restack", sellJunk = "Sell Junk", reagents = "Reagents", buyback = "Buyback",
	freeFmt = "%d/%d free", cachedBank = "Cached bank",
	viewTotal = "View", junkTotal = "junk",
	searchHint = "Search  (e.g. ilvl>20 #boe | q:epic)",
	emptyBank = "No bank data yet. Visit a banker on this character.",
	emptyGuild = "No guild bank data yet. Visit your guild bank on this character.",
	cachedDropBank = "Cached bank: visit a banker to move items into it.",
	cachedDropGuild = "Cached guild bank: open the guild vault to move items into it.",
	dropOnCustom = "Drop items on one of your own categories, or on + to make one.",
	catAdded = "Added %s to %s.", catAlready = "%s is already in %s.", catFull = "%s holds the maximum of %d added items.",
	noGuild = "No guild", notInGuild = "You're not in a guild.", cachedGuild = "Cached guild bank",
	nothingMatches = "Nothing matches.", empty = "Empty.",
	mmFree = "%d / %d bag slots free",
	mmBags = "Left-click: bags", mmBank = "Shift/middle-click: bank", mmGuild = "Ctrl-click: guild bank", mmSettings = "Right-click: settings",
	tabGeneral = "General", tabAppearance = "Appearance", tabItems = "Items & Junk",
	tabColumns = "Columns", tabCategories = "Categories", tabAbout = "About",
	preset = "Preset",
	slashUsage = "/rum [bank | guild | search <text> | pet [favorite] | mount | config | restack | sell | reagents | conflicts | keys | reset | upgrade (preview popup) | export | import <string> | apicheck [export] | gold | mail | perf | inventory [csv|text] | autoprofile | savesearch | junklog [chat] | buyback [n|all] | debug [report|reset]]",
}
do
	local loc = (GetLocale and GetLocale()) or "enUS"
	local pack = _G.RummageLocales and _G.RummageLocales[loc]
	if type(pack) == "table" then
		for k, v in pairs(pack) do if type(v) == "string" then R.L[k] = v end end
	end
end

local function DeepCopy(src)
	if type(src) ~= "table" then return src end
	local t = {}
	for k, v in pairs(src) do t[k] = DeepCopy(v) end
	return t
end
R.DeepCopy = DeepCopy

---------------------------------------------------------------------------
-- Utilities
---------------------------------------------------------------------------
function R:Print(...)
	local msg = string.join(" ", tostringall(...))
	DEFAULT_CHAT_FRAME:AddMessage("|cffd9a441Rummage|r: " .. msg)
end

-- Secret values ("addon disarmament"): tooltip/aura-like data can be unreadable inside
-- restricted contexts. Both helpers exist on every client; they are no-ops where the
-- globals are absent.
function R.IsSecret(v)
	local f = _G.issecretvalue
	if f then
		local ok, res = pcall(f, v)
		return ok and res and true or false
	end
	return false
end
function R.CanAccess(v)
	local f = _G.canaccessvalue
	if f then
		local ok, res = pcall(f, v)
		return ok and res and true or false
	end
	return true
end

function R.ItemID(link)
	if type(link) == "number" then return link end
	return link and tonumber(link:match("item:(%-?%d+)"))
end

local GOLD, SILVER, COPPER = "|cffffd700g|r", "|cffc7c7cfs|r", "|cffeda55fc|r"

-- Formats copper as "12g 34s 5c". short=true drops copper once gold is present.
-- Allocation-light: builds the string directly instead of via a temporary table;
-- results for the (very common) short form are memoized.
local moneyCache, moneyCacheSize = {}, 0
function R.FormatMoney(copper, short)
	copper = floor(tonumber(copper) or 0)
	if copper <= 0 then return "" end
	if short then
		local hit = moneyCache[copper]
		if hit then return hit end
	end
	local g = floor(copper / 10000)
	local s = floor((copper % 10000) / 100)
	local c = copper % 100
	local out = ""
	if g > 0 then out = (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or g) .. GOLD end
	if s > 0 and not (short and g >= 1000) then out = (out ~= "" and (out .. " ") or out) .. s .. SILVER end
	if c > 0 and not (short and g > 0) then out = (out ~= "" and (out .. " ") or out) .. c .. COPPER end
	if short then
		if moneyCacheSize > 2000 then wipe(moneyCache); moneyCacheSize = 0 end
		moneyCache[copper] = out
		moneyCacheSize = moneyCacheSize + 1
	end
	return out
end

-- Parses "1g20s5c", "50s", "3" (plain number = gold) into copper.
function R.ParseMoney(str)
	if not str or str == "" then return nil end
	str = str:lower():gsub("%s", "")
	local plain = tonumber(str)
	if plain then return plain * 10000 end
	local total, found = 0, false
	for num, unit in str:gmatch("([%d%.]+)([gsc])") do
		num = tonumber(num)
		if num then
			found = true
			if unit == "g" then total = total + num * 10000
			elseif unit == "s" then total = total + num * 100
			else total = total + num end
		end
	end
	return found and floor(total) or nil
end

-- "3m", "5h", "2d" style age.
function R.FormatAge(ts)
	if not ts or ts <= 0 then return "" end
	local d = time() - ts
	if d < 60 then return "now" end
	if d < 3600 then return floor(d / 60) .. "m" end
	if d < 86400 then return floor(d / 3600) .. "h" end
	if d < 86400 * 60 then return floor(d / 86400) .. "d" end
	return floor(d / (86400 * 30)) .. "mo"
end

-- A cached character is stale when it has not been seen for settings.staleDays days.
function R.IsStale(c)
	local days = R.settings and R.settings.staleDays or 0
	if days <= 0 or type(c) ~= "table" or type(c.lastSeen) ~= "number" then return false end
	return (time() - c.lastSeen) > days * 86400
end

-- Short text tag shown next to the item name when colourblind cues are on, so
-- quality never depends on colour alone.
local QUALITY_TAG = { [0] = "[Poor]", [2] = "[Unc]", [3] = "[Rare]", [4] = "[Epic]", [5] = "[Leg]", [6] = "[Art]", [7] = "[Her]" }
function R.QualityTag(q)
	if not (R.settings and R.settings.colorblindCues) then return "" end
	return QUALITY_TAG[q] or ""
end

function R.ClassColor(class)
	local c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
	if c then return c.r, c.g, c.b end
	return 0.9, 0.9, 0.9
end

function R.ClassColorText(class, text)
	local r, g, b = R.ClassColor(class)
	return format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, text)
end

function R.QualityColor(q)
	q = q or 1
	local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c then return c.r, c.g, c.b, c.hex or "|cffffffff" end
	return 1, 1, 1, "|cffffffff"
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
R.defaults = {
	scale = 1,
	alpha = 0.97,
	fontSize = 12,
	font = "",              -- "" = theme font; otherwise a LibSharedMedia/built-in font name
	rowHeight = 22,
	skin = "Auto",          -- Auto picks the theme of a detected UI suite, else Midnight Bronze
	classAccent = false,
	locked = false,
	takeoverKeybinds = true,
	takeoverBagKeys = true,
	warnConflicts = true,
	ignoredConflicts = "",
	autoOpen = { merchant = true, mail = true, auction = true, trade = true, bank = true, guild = true, other = true },
	rememberCategory = true, -- restore the last selected category (also across sessions)
	lastCategory = "all",
	searchAllChars = false,  -- while searching, look through every character's cached bags
	profilePerChar = false,  -- re-apply each character's own profile at login
	upgradePopup = true,
	upgradeDuration = 20,   -- seconds; 0 = stay until dismissed
	upgradeSound = true,
	upgradeIlvlFallback = true, -- without Pawn, judge upgrades by item level
	resetSearchOnOpen = true,
	lowSpaceWarn = 3,
	mailWarnDays = 3,       -- warn at login when cached mail expires within this many days (0 = off)
	goldHistory = true,     -- keep a daily gold snapshot per character for /rum gold
	sellHint = true,        -- tooltip hint: vendor or auction house (needs Auctionator)
	tintUnusable = true,
	gridItemLevel = true,
	questBadges = true,
	gridBadges = { fav = true, junk = true, upgrade = true, newItem = true, count = true }, -- 1.16.0: which grid corner badges show
	hideEmptyCategories = false,
	protectFavorites = true,
	buybackSafe = false,
	autoRepair = false,
	autoRepairGuild = true,
	minimap = { show = true, angle = 200 },
	width = 680,
	height = 520,
	point = nil,
	viewMode = "list",      -- list | grid
	gridSize = 38,
	combineStacks = true,
	groupBy = "none",       -- none | category | type | quality | bag
	sortKey = "quality",
	sortAsc = false,
	favoritesFirst = true,
	newFirst = false,
	unequippedFirst = false, -- 1.17.0: pin items in the Unequipped category on top
	unequippedCycles = 3,    -- 1.17.0: how many Bags open/close cycles an "unequipped" mark survives (0 = off)
	qualityEdgeBar = true,   -- 1.28.0: rarity-colored edge bar on the left of list rows (uncommon and better)
	qualityIconBorder = true,-- 1.28.0: rarity-colored border around item icons (list and grid)
	showBagBar = true,       -- 1.18.0: footer strip of bag icons with free-slot counts ("xx/yy free" text stays)
	hideKeysUnlessSelected = false, -- 1.18.0: hide keyring items unless the Keys category or keyring bag is selected
	showSidebar = true,
	compactSidebar = true,  -- 1.9.1: categories as an icon rail (names in tooltips)
	categoryColumns = 1,    -- 1.11.0: category bars in the sidebar
	sidebarSide = "auto",   -- auto | left | right
	replaceBags = true,
	replaceBank = true,
	tooltipCounts = true,
	tooltipWithSyndicator = false,
	tooltipRealmOnly = false,
	newCycles = 0,          -- 1.18.0: how many window closes a "new" mark survives (0 = cleared when a window closes)
	autoSellJunk = false,
	useScrap = true,
	stackValue = true,
	tsmSource = "DBMarket",
	columns = { order = {}, hidden = {}, widths = {}, align = {} },
	collapsed = {},
	-- 1.5.0
	perViewSize = false,    -- remember window size + scale separately for Bags / Bank / All characters
	viewSizes = {},         -- [bags|bank|all] = { w, h, scale }
	keyboardNav = true,     -- arrows / Enter / Space in the list while the search box is not focused
	gamepadNav = true,      -- 1.14.0: controller D-pad / A / B / X / Y / shoulders in the list
	gamepadHints = true,    -- 1.17.0: show the controller "B: Back" hints and the Focus button
	syncWindows = true,     -- 1.17.0: category and search follow across the open Bags / Bank / Guild windows
	colorblindCues = false, -- quality shown with a text tag as well as colour
	staleDays = 14,         -- cached characters not seen for this long are dimmed; 0 = off
	sellConfirmValue = 0,   -- copper; selling junk worth more than this asks first (0 = off)
	sellConfirmQuality = true, -- ask first when a sale includes Uncommon or better
	autoProfile = false,    -- switch profile by spec / zone type (see /rum autoprofile)
	upgradeStatDiff = true, -- list stat changes in the upgrade popup
	-- 1.9.0
	showCurrencies = true,  -- footer shows the currencies marked "Show on backpack"
	transferTargets = true, -- Transfer button also sends listed items to an open mail or trade window
	-- 1.9.0: guild bank window
	replaceGuildBank = true,  -- hide Blizzard's guild bank and use the Guild Bank window
	dockBeside = true,        -- Bank / Guild Bank open beside Bags with its height and scale
	guildOpenBags = true,     -- opening the guild bank also opens Bags beside it
	guildDefaultTab = "current", -- current (the vault's selected tab) | all
	guildRightClick = "bags", -- bags (withdraw into the bags) | cursor (pick up) | none
	guildFooterLimits = true, -- footer shows the withdrawals left for the selected tab
	tooltipGuildCounts = true, -- tooltips list counts in cached guild banks
}

---------------------------------------------------------------------------
-- SavedVariables sanitizing. The WTF file is user-editable and may come from an
-- older or corrupted version, so every value is type-checked, clamped or dropped.
---------------------------------------------------------------------------
function R:GridCellSize()
 return self.settings.colorblindCues and math.max(48 + math.max(0, self.settings.fontSize - 12) * 7, self.settings.gridSize) or self.settings.gridSize
end
function R:GridCueText(e)
 local names = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Artifact", "Heirloom" }
 local quality = math.max(0, math.min(7, e.quality or 1))
 return (e.fav and ("Favorite " .. e.fav) or "Not Favorite") .. " · " .. (e.junk and "Junk" or "Not Junk") .. " · Q" .. quality .. " " .. names[quality]
end

R.defaults.categoryPins = {}
local DB_VERSION = 7

-- Fills missing keys and replaces values whose type differs from the default.
local function CopyDefaults(src, dst)
	for k, v in pairs(src) do
		local cur = dst[k]
		if type(v) == "table" then
			if type(cur) ~= "table" then cur = {}; dst[k] = cur end
			CopyDefaults(v, cur)
		elseif cur == nil or type(cur) ~= type(v) then
			dst[k] = v
		end
	end
end

local CLAMP = {
	scale = { 0.5, 2 }, alpha = { 0.1, 1 }, fontSize = { 6, 24 }, rowHeight = { 14, 40 },
	gridSize = { 20, 64 }, width = { 400, 4000 }, height = { 300, 2400 }, lowSpaceWarn = { 0, 40 }, mailWarnDays = { 0, 28 },
	upgradeDuration = { 0, 120 }, staleDays = { 0, 365 }, sellConfirmValue = { 0, 100000000 }, categoryColumns = { 1, 3 },
	unequippedCycles = { 0, 10 },
	newCycles = { 0, 10 },
}
local ENUMS = {
	viewMode = { list = true, grid = true },
	groupBy = { none = true, category = true, type = true, quality = true, bag = true },
	sidebarSide = { auto = true, left = true, right = true },
	guildDefaultTab = { current = true, all = true },
	guildRightClick = { bags = true, cursor = true, none = true },
}

local ANCHORS = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
	RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }
local function ValidPoint(p)
	return type(p) == "table" and ANCHORS[p[1]] and ANCHORS[p[2]]
		and type(p[3]) == "number" and p[3] == p[3] and math.abs(p[3]) < math.huge
		and type(p[4]) == "number" and p[4] == p[4] and math.abs(p[4]) < math.huge
end

R.ValidPoint = ValidPoint

local function SanitizeSettings(st)
	-- migration (1.1 -> 1.2): "reset category on open" became "remember category"
	if st.resetCategoryOnOpen ~= nil then
		if st.rememberCategory == nil then st.rememberCategory = not st.resetCategoryOnOpen end
		st.resetCategoryOnOpen = nil
	end
	-- migration (1.17.0 -> 1.18.0): "Clear \"new\" marks when closed" checkbox became the
	-- "Keep \"new\" marks for" slider; false (never clear on close) maps to the maximum.
	if st.clearNewOnClose ~= nil then
		if st.newCycles == nil and st.clearNewOnClose == false then st.newCycles = 10 end
		st.clearNewOnClose = nil
	end
	CopyDefaults(R.defaults, st)
	st.categoryPins = R.CategoryTools:SanitizePins(st.categoryPins)
	if st.upgradePoint ~= nil and not ValidPoint(st.upgradePoint) then st.upgradePoint = nil end
	if st.toolsPoint ~= nil and not ValidPoint(st.toolsPoint) then st.toolsPoint = nil end
	if st.planningPoint ~= nil and not ValidPoint(st.planningPoint) then st.planningPoint = nil end
	for k, r in pairs(CLAMP) do st[k] = min(r[2], max(r[1], st[k])) end
	st.categoryColumns = floor(st.categoryColumns)
	for k, set in pairs(ENUMS) do
		if not set[st[k]] then st[k] = R.defaults[k] end
	end
	local p = st.point
	if p ~= nil and not ValidPoint(p) then st.point = nil end
	local cols = st.columns
	local seen, order = {}, {}
	for _, key in ipairs(cols.order) do
		if type(key) == "string" and not seen[key] then seen[key] = true; order[#order + 1] = key end
	end
	cols.order = order
	for k, v in pairs(cols.hidden) do if type(k) ~= "string" or v ~= true then cols.hidden[k] = nil end end
	for k, v in pairs(cols.widths) do
		if type(k) ~= "string" or type(v) ~= "number" then cols.widths[k] = nil
		else cols.widths[k] = min(1200, max(16, v)) end
	end
	if type(cols.align) ~= "table" then cols.align = {} end
	for k, v in pairs(cols.align) do
		if type(k) ~= "string" or (v ~= "LEFT" and v ~= "CENTER" and v ~= "RIGHT") then cols.align[k] = nil end
	end
	for k, v in pairs(st.collapsed) do if v ~= true then st.collapsed[k] = nil end end
	-- 1.16.0: grid corner badges; unknown keys dropped, missing default to on
	local gb = {}
	local src = type(st.gridBadges) == "table" and st.gridBadges or nil
	for _, k in ipairs({ "fav", "junk", "upgrade", "newItem", "count" }) do gb[k] = not (src and src[k] == false) end
	st.gridBadges = gb
	-- 1.5.0: per-view layouts. Only the three known views, each { w, h, scale } within bounds.
	local vs = {}
	for _, key in ipairs({ "bags", "bank", "guild", "all" }) do
		local v = st.viewSizes[key]
		if type(v) == "table" and type(v.w) == "number" and type(v.h) == "number" and type(v.scale) == "number" then
			vs[key] = { w = min(4000, max(400, v.w)), h = min(2400, max(300, v.h)), scale = min(2, max(0.5, v.scale)) }
		end
	end
	st.viewSizes = vs
end

local function FiniteNonnegative(v)
	return type(v) == "number" and v == v and v >= 0 and v < math.huge
end

local function PositiveInteger(v)
	return FiniteNonnegative(v) and v > 0 and v == floor(v)
end

local function ValidSlot(s)
	if type(s) ~= "table" or type(s.l) ~= "string" or not PositiveInteger(s.c) then return false end
	if not PositiveInteger(s.i) or s.i > 2147483647 then s.i = R.ItemID(s.l) end
	return true
end

local function SanitizeChar(c)
	if type(c) ~= "table" then return false end
	for _, key in ipairs({ "name", "realm", "class", "faction" }) do
		if type(c[key]) ~= "string" then c[key] = nil end
	end
	for _, key in ipairs({ "level", "lastSeen" }) do
		if not FiniteNonnegative(c[key]) then c[key] = nil end
	end
	if type(c.containers) ~= "table" then c.containers = {} end
	for bag, rec in pairs(c.containers) do
		if type(bag) ~= "number" or type(rec) ~= "table" or type(rec.slots) ~= "table" then
			c.containers[bag] = nil
		else
			local validSize = FiniteNonnegative(rec.size) and rec.size == floor(rec.size)
			local lastSlot = 0
			for slot, sl in pairs(rec.slots) do
				if not PositiveInteger(slot) or not ValidSlot(sl) then rec.slots[slot] = nil
				else lastSlot = max(lastSlot, slot) end
			end
			if not validSize then rec.size = lastSlot end
		end
	end
	if type(c.equipped) ~= "table" then c.equipped = {} end
	for k, sl in pairs(c.equipped) do if not ValidSlot(sl) then c.equipped[k] = nil end end
	if type(c.mail) ~= "table" then c.mail = {} end
	local mail = {}
	for _, sl in ipairs(c.mail) do if ValidSlot(sl) then mail[#mail + 1] = sl end end
	c.mail = mail
	if type(c.acquired) ~= "table" then c.acquired = {} end
	for id, timestamp in pairs(c.acquired) do
		if not FiniteNonnegative(timestamp) then c.acquired[id] = nil end
	end
	if type(c.money) ~= "number" then c.money = 0 end
	if c.guildKey ~= nil and type(c.guildKey) ~= "string" then c.guildKey = nil end
	if c.currencies ~= nil then
		local cur = {}
		if type(c.currencies) == "table" then
			for _, v in ipairs(c.currencies) do
				if type(v) == "table" and type(v.n) == "string" and type(v.q) == "number" and #cur < 3 then
					if v.t ~= nil and type(v.t) ~= "number" and type(v.t) ~= "string" then v.t = nil end
					cur[#cur + 1] = v
				end
			end
		end
		c.currencies = cur
	end
	-- 1.30.4: goldLog entries are read with numeric compares in Extras, so a
	-- hand-edited or corrupted log must be repaired here like every other field:
	-- keep only { d = day, m = copper } entries with finite numbers, newest last,
	-- capped at the same 90 entries the recorder keeps.
	if c.goldLog ~= nil then
		local log = {}
		if type(c.goldLog) == "table" then
			for _, e in ipairs(c.goldLog) do
				if type(e) == "table" and FiniteNonnegative(e.d) and FiniteNonnegative(e.m) then
					log[#log + 1] = { d = floor(e.d), m = e.m }
				end
			end
		end
		while #log > 90 do table.remove(log, 1) end
		c.goldLog = log
	end
	return true
end

-- 1.9.0: cached guild banks, ["Guild-Realm"] = { name, realm, money, numTabs, lastSeen,
-- containers[GUILD_BASE + tab] = { name, icon, size, slots } }. Only guild-tab IDs survive.
local function SanitizeGuild(g)
	if type(g) ~= "table" then return false end
	if type(g.name) ~= "string" then return false end
	if type(g.realm) ~= "string" then g.realm = nil end
	if type(g.money) ~= "number" then g.money = 0 end
	if type(g.lastSeen) ~= "number" then g.lastSeen = nil end
	g.numTabs = type(g.numTabs) == "number" and min(R.API.MAX_GUILD_TABS, max(0, floor(g.numTabs))) or 0
	if type(g.containers) ~= "table" then g.containers = {} end
	for bag, rec in pairs(g.containers) do
		if not R.API.IsGuildBag(bag) or type(rec) ~= "table" or type(rec.slots) ~= "table" then
			g.containers[bag] = nil
		else
			rec.size = type(rec.size) == "number" and min(R.API.GUILD_SLOTS, max(0, rec.size)) or 0
			if type(rec.name) ~= "string" then rec.name = "Tab " .. (bag - R.API.GUILD_BASE) end
			if rec.icon ~= nil and type(rec.icon) ~= "number" and type(rec.icon) ~= "string" then rec.icon = nil end
			for slot, sl in pairs(rec.slots) do
				if not PositiveInteger(slot) or slot > R.API.GUILD_SLOTS or not ValidSlot(sl) then rec.slots[slot] = nil end
			end
		end
	end
	g.faction = type(g.faction) == "string" and g.faction or nil
	return true
end

function R:InitDB()
	if type(RummageDB) ~= "table" then RummageDB = {} end
	local db = RummageDB
	db.kits = R.Kits:Sanitize(db.kits)
	if type(db.settings) ~= "table" then db.settings = {} end
	SanitizeSettings(db.settings)
	if type(db.chars) ~= "table" then db.chars = {} end
	for key, c in pairs(db.chars) do
		if type(key) ~= "string" or not SanitizeChar(c) then db.chars[key] = nil end
	end
	if type(db.guilds) ~= "table" then db.guilds = {} end
	for key, g in pairs(db.guilds) do
		if type(key) ~= "string" or not SanitizeGuild(g) then db.guilds[key] = nil end
	end
	if type(db.favorites) ~= "table" then db.favorites = {} end   -- [itemID] = marker 1-8
	for id, v in pairs(db.favorites) do
		if type(id) ~= "number" or type(v) ~= "number" or v < 1 or v > 8 then db.favorites[id] = nil
		else db.favorites[id] = floor(v) end
	end
	if type(db.upgradeIgnore) ~= "table" then db.upgradeIgnore = {} end -- [itemID] = true
	for id, v in pairs(db.upgradeIgnore) do
		if type(id) ~= "number" or v ~= true then db.upgradeIgnore[id] = nil end
	end
	if type(db.junk) ~= "table" then db.junk = {} end             -- [itemID] = true/false override
	for id, v in pairs(db.junk) do
		if type(id) ~= "number" or type(v) ~= "boolean" then db.junk[id] = nil end
	end
	if type(db.categories) ~= "table" then db.categories = {} end -- { name=, query=, icon=, section= }
	local cats = {}
	for _, c in ipairs(db.categories) do
		if type(c) == "table" and type(c.name) == "string" then
			if type(c.query) ~= "string" then c.query = "" end
			if c.icon ~= nil and type(c.icon) ~= "string" and type(c.icon) ~= "number" then c.icon = nil end
			local section = type(c.section) == "string" and c.section:match("^%s*(.-)%s*$") or ""
			if section == "" then section = "Custom" end
			c.section = section:sub(1, 32)
			-- 1.10.0: items added by dragging, { [itemID] = true }
			if type(c.items) == "table" then
				local items, n = {}, 0
				for id, v in pairs(c.items) do
					if type(id) == "number" and id > 0 and id == math.floor(id) and v == true and n < 500 then
						items[id] = true; n = n + 1
					end
				end
				c.items = n > 0 and items or nil
			else
				c.items = nil
			end
			cats[#cats + 1] = c
		end
	end
	db.categories = cats
	-- 1.3.0 additions: profiles, per-character profiles, search history,
	-- auto-junk rules (search queries) and sort presets.
	if type(db.profiles) ~= "table" then db.profiles = {} end
	for k, v in pairs(db.profiles) do
		if type(k) ~= "string" or type(v) ~= "table" then db.profiles[k] = nil end
	end
	R.CategoryTools:EnsureUIDs(db)
	if type(db.charProfiles) ~= "table" then db.charProfiles = {} end
	for k, v in pairs(db.charProfiles) do
		if type(k) ~= "string" or type(v) ~= "string" then db.charProfiles[k] = nil end
	end
	if type(db.profileName) ~= "string" then db.profileName = nil end
	if type(db.searchHistory) ~= "table" then db.searchHistory = {} end
	local hist = {}
	for _, q in ipairs(db.searchHistory) do
		if type(q) == "string" and q ~= "" and #hist < 10 then hist[#hist + 1] = q end
	end
	db.searchHistory = hist
	if type(db.junkRules) ~= "table" then db.junkRules = {} end
	local rules = {}
	for _, q in ipairs(db.junkRules) do
		if type(q) == "string" and q ~= "" and #rules < 8 then rules[#rules + 1] = q end
	end
	db.junkRules = rules
	if type(db.sortPresets) ~= "table" then db.sortPresets = {} end
	local presets = {}
	for _, pr in ipairs(db.sortPresets) do
		if type(pr) == "table" and type(pr.name) == "string" and type(pr.sortKey) == "string" then
			pr.sortAsc = pr.sortAsc and true or false
			if pr.groupBy ~= "category" and pr.groupBy ~= "type" and pr.groupBy ~= "quality" and pr.groupBy ~= "bag" then pr.groupBy = "none" end
			if pr.viewMode ~= "grid" then pr.viewMode = "list" end
			pr.favoritesFirst = pr.favoritesFirst and true or false
			pr.newFirst = pr.newFirst and true or false
			pr.unequippedFirst = pr.unequippedFirst and true or false
			presets[#presets + 1] = pr
		end
	end
	db.sortPresets = presets
	-- 1.5.0 additions: saved searches, junk-sale log, auto-profile map.
	if type(db.savedSearches) ~= "table" then db.savedSearches = {} end
	local saved = {}
	for _, q in ipairs(db.savedSearches) do
		if type(q) == "string" and q ~= "" and #saved < 8 then saved[#saved + 1] = q end
	end
	db.savedSearches = saved
	if type(db.junkLog) ~= "table" then db.junkLog = {} end
	local jl = {}
	for _, e in ipairs(db.junkLog) do
		if type(e) == "table" and type(e.t) == "number" and type(e.link) == "string"
			and type(e.value) == "number" and #jl < 30 then
			e.count = type(e.count) == "number" and e.count or 1
			jl[#jl + 1] = e
		end
	end
	db.junkLog = jl
	if type(db.contextProfiles) ~= "table" then db.contextProfiles = {} end
	local validContexts = {}; for _, key in ipairs(R.Extras.CONTEXT_KEYS) do validContexts[key] = true end
	for k, v in pairs(db.contextProfiles) do
		if not validContexts[k] or type(v) ~= "string" or v == "" or #v > 128 then db.contextProfiles[k] = nil end
	end
	local keep = {}
	local count = 0
	for id, quantity in pairs(type(db.keepQuantities) == "table" and db.keepQuantities or {}) do
		if FiniteNonnegative(id) and id > 0 and id <= 2147483647 and id == floor(id) and FiniteNonnegative(quantity)
			and quantity > 0 and quantity <= 1000000 and quantity == floor(quantity) and count < 500 then
			keep[id] = quantity; count = count + 1
		end
	end
	db.keepQuantities = keep
	local targets, targetCount = {}, 0
	for id, quantity in pairs(type(db.restockTargets) == "table" and db.restockTargets or {}) do
		if FiniteNonnegative(id) and id > 0 and id <= 2147483647 and id == floor(id) and FiniteNonnegative(quantity)
			and quantity > 0 and quantity <= 1000000 and quantity == floor(quantity) and targetCount < 500 then
			targets[id] = quantity; targetCount = targetCount + 1
		end
	end
	db.restockTargets = targets
	R.Buyback:SanitizeLedger(db)
	R.ActionHistory:Sanitize(db)
	-- v5 (1.9.1): categories become an icon rail for everyone once; the setting stays.
	if (tonumber(db.version) or 0) < 5 then db.settings.compactSidebar = true end
	db.version = DB_VERSION
	R.db = db
	R.settings = db.settings
	R.charKey = UnitName("player") .. "-" .. GetRealmName()
	-- Per-character profile: re-apply this character's profile (silent; the UI
	-- doesn't exist yet at ADDON_LOADED time, so ApplyProfile just sets state).
	if db.settings.profilePerChar then
		local pn = db.charProfiles[R.charKey]
		if pn and db.profiles[pn] and pn ~= db.profileName then
			R:ApplyProfile(pn, true)
		end
	end
end

function R:ResetSettings()
	wipe(R.db.settings)
	SanitizeSettings(R.db.settings)
end

---------------------------------------------------------------------------
-- Profiles: named snapshots of the whole settings table.
---------------------------------------------------------------------------
function R:SaveProfile(name)
	if type(name) ~= "string" or name == "" then return false end
	R.db.profiles[name] = DeepCopy(R.settings)
	R.db.profileName = name
	return true
end

function R:DeleteProfile(name)
	if not R.db.profiles[name] then return end
	R.db.profiles[name] = nil
	for k, v in pairs(R.db.charProfiles) do
		if v == name then R.db.charProfiles[k] = nil end
	end
	for key, target in pairs(R.db.contextProfiles) do if target == name then R.db.contextProfiles[key] = nil end end
	if R.db.profileName == name then R.db.profileName = nil end
end

function R:ApplyProfile(name, silent)
	local snap = R.db.profiles[name]
	if not snap then return false end
	local copy = DeepCopy(snap)
	wipe(R.settings)
	for k, v in pairs(copy) do R.settings[k] = v end
	SanitizeSettings(R.settings)
	R.db.profileName = name
	if R.settings.profilePerChar and R.charKey then
		R.db.charProfiles[R.charKey] = name
	end
	if not silent then R:Print("Profile '" .. name .. "' applied.") end
	-- Refresh any surfaces that already exist (none do at ADDON_LOADED time).
	if R.Minimap and R.Minimap.Update then pcall(R.Minimap.Update, R.Minimap) end
	if R.Options and R.Options.Rebuild then pcall(R.Options.Rebuild, R.Options) end
	if R.UI and R.UI.frame then R:EachUI(function(w) w:ApplyPosition(); w:ApplySkin() end) end
	R:RequestRefresh()
	return true
end

---------------------------------------------------------------------------
-- Settings export / import: flat "RUM1;path=value;..." text, no code.
-- Covers settings (incl. column order/widths/hidden), custom categories and
-- auto-junk rules. Favorites, junk marks and character caches stay local.
---------------------------------------------------------------------------
local function Esc(s)
	return (tostring(s):gsub("%%", "%%25"):gsub(";", "%%3B"):gsub("=", "%%3D")
		:gsub("\n", "%%0A"):gsub("\r", "%%0D"))
end
local function Unesc(s)
	return (s:gsub("%%3B", ";"):gsub("%%3D", "="):gsub("%%0A", "\n")
		:gsub("%%0D", "\r"):gsub("%%25", "%%"))
end

local function FlattenInto(out, prefix, defaultsNode, settingsNode)
	for k, dv in pairs(defaultsNode) do
		if not (prefix == "" and k == "lastCategory") then
			local sv = settingsNode and settingsNode[k]
			local path = prefix == "" and k or (prefix .. "." .. k)
			if type(dv) == "table" then
				-- columns.order/hidden/widths and other open maps are emitted by the caller
				if prefix ~= "columns" then FlattenInto(out, path, dv, sv) end
			elseif sv ~= nil and type(sv) == type(dv) then
				if type(dv) == "boolean" then out[#out + 1] = path .. "=" .. (sv and "1" or "0")
				elseif type(dv) == "number" then out[#out + 1] = path .. "=" .. tostring(sv)
				elseif type(dv) == "string" then out[#out + 1] = path .. "=" .. Esc(sv) end
			end
		end
	end
end

function R:ExportSettings()
	R.CategoryTools:EnsureUIDs(R.db)
	local out = { "RUM1", "categories.present=1", "junkRules.present=1", "keepQuantities.present=1", "contextProfiles.present=1", "restockTargets.present=1", "categoryPins.present=1" }
	FlattenInto(out, "", R.defaults, R.settings)
	local cols = R.settings.columns
	if cols then
		out[#out + 1] = "columns.order=" .. concat(cols.order or {}, ",")
		for k, v in pairs(cols.hidden or {}) do
			if v then out[#out + 1] = "columns.hidden." .. k .. "=1" end
		end
		for k, v in pairs(cols.widths or {}) do
			out[#out + 1] = "columns.widths." .. k .. "=" .. tostring(v)
		end
		for k, v in pairs(cols.align or {}) do
			out[#out + 1] = "columns.align." .. k .. "=" .. tostring(v)
		end
	end
	for i, def in ipairs(R.db.categories) do
		out[#out + 1] = "cat" .. i .. ".uid=" .. tostring(def.uid)
		out[#out + 1] = "cat" .. i .. ".name=" .. Esc(def.name or "")
		out[#out + 1] = "cat" .. i .. ".query=" .. Esc(def.query or "")
		out[#out + 1] = "cat" .. i .. ".section=" .. Esc(def.section or "Custom")
		if def.icon ~= nil then out[#out + 1] = "cat" .. i .. ".icon=" .. Esc(def.icon) end
		if def.items and next(def.items) then
			local ids = {}
			for id in pairs(def.items) do ids[#ids + 1] = id end
			table.sort(ids)
			out[#out + 1] = "cat" .. i .. ".items=" .. concat(ids, ",")
		end
	end
	local pinKeys = {}; for key in pairs(R.settings.categoryPins) do pinKeys[#pinKeys + 1] = key end; table.sort(pinKeys)
	for _, key in ipairs(pinKeys) do out[#out + 1] = "pin." .. Esc(key) .. "=" .. concat(R.settings.categoryPins[key], ",") end
	for i, q in ipairs(R.db.junkRules) do
		out[#out + 1] = "rule" .. i .. "=" .. Esc(q)
	end
	for id, quantity in pairs(R.db.restockTargets) do out[#out + 1] = "restock." .. id .. "=" .. quantity end
	for id, quantity in pairs(R.db.keepQuantities) do out[#out + 1] = "keep." .. id .. "=" .. quantity end
	for key, name in pairs(R.db.contextProfiles) do out[#out + 1] = "context." .. key .. "=" .. Esc(name) end
	R.Kits:ExportFields(out, Esc)
	return concat(out, ";")
end

-- Resolves a dotted path against the defaults shape; returns the leaf's
-- default value (whose type drives coercion) or nil for unknown paths.
local function DefaultsLeaf(path)
	local node = R.defaults
	for seg in path:gmatch("[^%.]+") do
		if type(node) ~= "table" then return nil end
		node = node[seg]
		if node == nil then return nil end
	end
	return node
end

local function SetPath(tbl, path, value)
	local parts = {}
	for seg in path:gmatch("[^%.]+") do parts[#parts + 1] = seg end
	local node = tbl
	for i = 1, #parts - 1 do
		if type(node[parts[i]]) ~= "table" then node[parts[i]] = {} end
		node = node[parts[i]]
	end
	node[parts[#parts]] = value
end

function R:ImportSettings(str)
	if type(str) ~= "string" then return false, "not text" end
	str = str:match("^%s*(.-)%s*$")
	if str:sub(1, 5) ~= "RUM1;" then return false, "not a Rummage settings string" end
	local vals = {}
	for pair in str:gmatch("[^;]+") do
		local k, v = pair:match("^([^=]+)=(.*)$")
		if k then vals[k] = v end
	end

	local newSettings = DeepCopy(R.settings)
	local importedKits, kitError = R.Kits:ImportFields(vals, Unesc)
	if not importedKits then return false, kitError end
	local importedPins = vals["categoryPins.present"] == "1" and {} or nil
	local catFields, ruleVals = {}, {}
	local keep = vals["keepQuantities.present"] == "1" and {} or DeepCopy(R.db.keepQuantities)
	local targets = vals["restockTargets.present"] == "1" and {} or DeepCopy(R.db.restockTargets)
	local contexts = vals["contextProfiles.present"] == "1" and {} or DeepCopy(R.db.contextProfiles)
	local contextKeys = {}; for _, key in ipairs(R.Extras.CONTEXT_KEYS) do contextKeys[key] = true end
	for path, raw in pairs(vals) do
		local catIdx, catKey = path:match("^cat(%d+)%.(%a+)$")
		local ruleIdx = path:match("^rule(%d+)$")
		if path:match("^pin%.") then
			importedPins = importedPins or {}
			local key, list, seen = Unesc(path:sub(5)), {}, {}
			if not R.CategoryTools:ValidPinKey(key) then return false, "Invalid Pin Category" end
			if raw ~= "" and (not raw:match("^%d[%d,]*$") or raw:find(",,") or raw:sub(-1) == ",") then return false, "Invalid Pin List" end
			for value in raw:gmatch("[^,]+") do
				local id = tonumber(value)
				if not PositiveInteger(id) or id > 2147483647 or seen[id] or #list >= 100 then return false, "Invalid Pin Item" end
				list[#list + 1] = id; seen[id] = true
			end
			importedPins[key] = list
		elseif path:match("^restock%.") then
			local id, quantity = tonumber(path:match("^restock%.(%d+)$")), tonumber(raw)
			if not FiniteNonnegative(id) or id <= 0 or id > 2147483647 or id ~= floor(id) or not FiniteNonnegative(quantity)
				or quantity <= 0 or quantity > 1000000 or quantity ~= floor(quantity) then return false, "Invalid Restock Target" end
			targets[id] = quantity
		elseif path:match("^keep%.") then
			local id, quantity = tonumber(path:match("^keep%.(%d+)$")), tonumber(raw)
			if not FiniteNonnegative(id) or id <= 0 or id > 2147483647 or id ~= floor(id) or not FiniteNonnegative(quantity)
				or quantity <= 0 or quantity > 1000000 or quantity ~= floor(quantity) then return false, "Invalid Keep Quantity" end
			keep[id] = quantity
		elseif path:match("^context%.") then
			local key, name = path:match("^context%.(.+)$"), Unesc(raw)
			if contextKeys[key] then
				if name == "" or #name > 128 then return false, "Invalid Context Mapping" end
				contexts[key] = name
			end
		elseif catIdx then
			catIdx = tonumber(catIdx)
			if catKey == "name" or catKey == "query" or catKey == "icon" or catKey == "items" or catKey == "section" or catKey == "uid" then
				catFields[catIdx] = catFields[catIdx] or {}
				catFields[catIdx][catKey] = Unesc(raw)
			end
		elseif ruleIdx then
			ruleVals[tonumber(ruleIdx)] = Unesc(raw)
		elseif path == "columns.order" then
			local order = {}
			for key in raw:gmatch("[^,]+") do order[#order + 1] = key end
			SetPath(newSettings, path, order)
		elseif path:match("^columns%.hidden%.") then
			SetPath(newSettings, path, raw == "1")
		elseif path:match("^columns%.align%.") then
			if raw == "LEFT" or raw == "CENTER" or raw == "RIGHT" then SetPath(newSettings, path, raw) end
		elseif path:match("^columns%.widths%.") then
			local n = tonumber(raw)
			if n then SetPath(newSettings, path, n) end
		else
			local leaf = DefaultsLeaf(path)
			if type(leaf) == "boolean" then
				if raw ~= "0" and raw ~= "1" then return false, "bad value for " .. path end
				SetPath(newSettings, path, raw == "1")
			elseif type(leaf) == "number" then
				local n = tonumber(raw)
				if not n then return false, "bad value for " .. path end
				SetPath(newSettings, path, n)
			elseif type(leaf) == "string" then
				SetPath(newSettings, path, Unesc(raw))
			end
			-- unknown paths are ignored (forward compatibility)
		end
	end
	local keepCount = 0; for _ in pairs(keep) do keepCount = keepCount + 1 end
	if keepCount > 500 then return false, "Too Many Keep Quantities" end
	local targetCount = 0; for _ in pairs(targets) do targetCount = targetCount + 1 end
	if targetCount > 500 then return false, "Too Many Restock Targets" end
	if importedPins then
		local n = 0; for _ in pairs(importedPins) do n = n + 1 end
		if n > 100 then return false, "Too Many Pin Categories" end
		newSettings.categoryPins = importedPins
	end
	SanitizeSettings(newSettings)

	-- Walk the indices that are present, in order: a gap (a hand-edited string
	-- missing cat2) must not drop every category after it.
	local newCats, idxs, importedUIDs = {}, {}, {}
	for i in pairs(catFields) do if i >= 1 and i <= 50 then idxs[#idxs + 1] = i end end
	table.sort(idxs)
	for _, i in ipairs(idxs) do
		local f = catFields[i]
		if f.name and f.name ~= "" then
			local uid = f.uid and tonumber(f.uid)
			if f.uid and (not PositiveInteger(uid) or uid > 2147483646 or importedUIDs[uid]) then return false, "Invalid Or Duplicate Category Identity" end
			if uid then importedUIDs[uid] = true end
			local icon = f.icon
			if icon and tonumber(icon) then icon = tonumber(icon) end
			local items
			local n = 0
			for id in (f.items or ""):gmatch("%d+") do
				id = tonumber(id)
				if id and id > 0 and n < 500 then items = items or {}; items[id] = true; n = n + 1 end
			end
			local section = (f.section or ""):match("^%s*(.-)%s*$")
			if section == "" then section = "Custom" end
			newCats[#newCats + 1] = { uid = uid, name = f.name, query = f.query or "", icon = icon, items = items, section = section:sub(1, 32) }
		end
	end
	local hasCats = next(catFields) ~= nil
	local identityDB = { categories = newCats, settings = newSettings, profiles = R.db.profiles, categorySequence = R.db.categorySequence }
	local allocated, allocationError = R.CategoryTools:EnsureUIDs(identityDB)
	if not allocated then return false, allocationError end
	for _, def in ipairs(newCats) do
		if def.uid then
			local conflict, same = false, false
			for _, old in ipairs(R.db.categories) do if old.uid == def.uid then same = old.name == def.name and old.query == def.query; if not same then conflict = true end end end
			if not same and def.uid <= (R.db.categorySequence or 0) then conflict = true end
			if conflict then
				local oldKey = "custom:" .. def.uid
				identityDB.categorySequence = math.max(identityDB.categorySequence or 0, def.uid)
				if identityDB.categorySequence >= 2147483646 then return false, "Category Identity Capacity Exhausted" end
				identityDB.categorySequence = identityDB.categorySequence + 1; def.uid = identityDB.categorySequence
				if importedPins and newSettings.categoryPins[oldKey] then newSettings.categoryPins["custom:" .. def.uid] = newSettings.categoryPins[oldKey]; newSettings.categoryPins[oldKey] = nil end
			end
		end
	end
	local identityOK, identityError = R.CategoryTools:EnsureUIDs(identityDB)
	if not identityOK then return false, identityError end
	local newRules = {}
	for i = 1, 8 do
		if ruleVals[i] and ruleVals[i] ~= "" then newRules[#newRules + 1] = ruleVals[i] end
	end

	-- A settings string can replace sale rules; it cannot authorize automatic sales.
	newSettings.autoSellJunk = false
	if R.Junk then R.Junk:StopForSettingsImport() end
	wipe(R.settings)
	for k, v in pairs(newSettings) do R.settings[k] = v end
	if hasCats or vals["categories.present"] == "1" then R.db.categories = newCats end
	R.db.categorySequence = identityDB.categorySequence
	if next(ruleVals) or vals["junkRules.present"] == "1" then R.db.junkRules = newRules end
	R.db.keepQuantities, R.db.contextProfiles, R.db.restockTargets = keep, contexts, targets
	R.db.kits = importedKits
	if R.Restock then R.Restock.latest = nil end
	R:Fire("RESTOCK_CHANGED")
	R.db.profileName = nil
	if R.Minimap and R.Minimap.Update then pcall(R.Minimap.Update, R.Minimap) end
	if R.Options and R.Options.Rebuild then pcall(R.Options.Rebuild, R.Options) end
	if R.UI and R.UI.frame then R:EachUI(function(w) w:ApplyPosition(); w:ApplySkin() end) end
	R:RequestRefresh()
	return true
end
