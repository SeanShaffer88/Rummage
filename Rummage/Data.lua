-- Rummage: inventory scanning and per-character cache (bags, bank, equipped, mail, money).
-- Copyright (C) 2026 Malikor. GPLv3 or later.

local _, ns = ...
local R = ns.R
local API = R.API

local pairs, ipairs, next, type, wipe, time = pairs, ipairs, next, type, wipe, time
local GetTime, GetInventoryItemLink = GetTime, GetInventoryItemLink

local Data = {}
R.Data = Data

Data.atBank = false
Data.newItems = {}
Data.unequipped = {}   -- 1.17.0: [itemID] = remaining Bags open/close cycles the "unequipped" mark survives
Data.dirty = {}

---------------------------------------------------------------------------
-- Soulbound detection via a hidden tooltip (only when the API doesn't say)
---------------------------------------------------------------------------
local scanTip
local boundStrings

local function IsBoundLine(t)
	if not boundStrings then
		boundStrings = {}
		for _, k in ipairs({ "ITEM_SOULBOUND", "ITEM_BIND_QUEST", "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND",
			"ITEM_ACCOUNTBOUND_UNTIL_EQUIP" }) do
			if _G[k] then boundStrings[_G[k]] = true end
		end
	end
	return boundStrings[t]
end

local function BoundFromTooltip(bag, slot)
	if not scanTip then
		scanTip = CreateFrame("GameTooltip", "RummageScanTooltip", nil, "GameTooltipTemplate")
	end
	scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanTip:ClearLines()
	local ok
	if bag == API.BANK and not API.BankTabs and BankButtonIDToInvSlotID then
		ok = pcall(scanTip.SetInventoryItem, scanTip, "player", BankButtonIDToInvSlotID(slot))
	else
		ok = pcall(scanTip.SetBagItem, scanTip, bag, slot)
	end
	if not ok then return false end
	for i = 2, math.min(scanTip:NumLines(), 6) do
		local fs = _G["RummageScanTooltipTextLeft" .. i]
		local t = fs and fs:GetText()
		if t and IsBoundLine(t) then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Character record
---------------------------------------------------------------------------
function Data:Init()
	local chars = R.db.chars
	local c = chars[R.charKey] or {}
	chars[R.charKey] = c
	c.name = UnitName("player")
	c.realm = GetRealmName()
	c.class = select(2, UnitClass("player"))
	c.faction = UnitFactionGroup("player")
	c.level = UnitLevel("player")
	c.containers = c.containers or {}
	c.equipped = c.equipped or {}
	c.mail = c.mail or {}
	c.acquired = c.acquired or {}
	c.money = GetMoney()
	c.lastSeen = time()
	self.me = c
	self.baselineUntil = GetTime() + 5

	R:RegisterEvent("BAG_UPDATE", function(_, bag) if bag then Data:MarkDirty(bag) end end)
	R:RegisterEvent("BAG_UPDATE_DELAYED", function() Data:Flush() end)
	R:RegisterEvent("PLAYERBANKSLOTS_CHANGED", function() Data:MarkDirty(API.BANK) end)
	R:RegisterEvent("PLAYERBANKBAGSLOTS_CHANGED", function() Data:ScanBank() end)
	R:RegisterEvent("PLAYERREAGENTBANKSLOTS_CHANGED", function()
		if API.REAGENTBANK then Data:MarkDirty(API.REAGENTBANK) end
	end)
	R:RegisterEvent("BAG_CONTAINER_UPDATE", function() Data:ScanInventory() end)
	R:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function() Data:ScanEquipped(); Data:MarkDirty("equip"); R:RequestRefresh() end)
	R:RegisterEvent("PLAYER_MONEY", function() Data.me.money = GetMoney(); R:Fire("MONEY_CHANGED") end)
	R:RegisterEvent("PLAYER_LEVEL_UP", function(_, lvl) Data.me.level = lvl or UnitLevel("player") end)
	R:RegisterEvent("MAIL_INBOX_UPDATE", function() Data:ScanMail() end)
	R:RegisterEvent("ITEM_LOCK_CHANGED", function() R:Fire("LOCKS_CHANGED") end)
	R:RegisterEvent("BAG_UPDATE_COOLDOWN", function() R:Fire("COOLDOWNS_CHANGED") end)
	R:RegisterEvent("PLAYER_LOGOUT", function() Data.me.lastSeen = time() end)
	R:RegisterEvent("CURRENCY_DISPLAY_UPDATE", function() Data:ScanCurrencies() end)
	self:ScanCurrencies()
end

---------------------------------------------------------------------------
-- Tracked currencies (1.9.0): the ones the player marked "Show on backpack".
-- Mainline C_CurrencyInfo.GetBackpackCurrencyInfo(i) -> table; classic global
-- GetBackpackCurrencyInfo(i) -> name, count, icon, id. Stored per character so
-- alts' footers and the gold tooltip can show them.
---------------------------------------------------------------------------
local MAX_TRACKED = 3

local function BackpackCurrency(i)
	local C = _G.C_CurrencyInfo
	if C and C.GetBackpackCurrencyInfo then
		local ok, t = pcall(C.GetBackpackCurrencyInfo, i)
		if ok and type(t) == "table" and t.name then
			return t.name, t.quantity, t.iconFileID, t.currencyTypesID
		end
		return nil
	end
	if _G.GetBackpackCurrencyInfo then
		local ok, name, count, icon, id = pcall(_G.GetBackpackCurrencyInfo, i)
		if ok and name then return name, count, icon, id end
	end
end

function Data:ScanCurrencies()
	local me = self.me
	if not me then return end
	local list = {}
	for i = 1, MAX_TRACKED do
		local name, qty, icon, id = BackpackCurrency(i)
		if not name then break end
		if R.IsSecret(qty) then qty = nil end
		list[#list + 1] = { n = name, q = tonumber(qty) or 0, t = icon, i = id }
	end
	me.currencies = list
	R:Fire("MONEY_CHANGED")
end

-- "|T..|t 12  |T..|t 340" for a character record, or "".
function Data:CurrencyText(c)
	local list = c and c.currencies
	if type(list) ~= "table" or #list == 0 then return "" end
	local parts = {}
	for i = 1, #list do
		local cur = list[i]
		local icon = cur.t and ("|T" .. cur.t .. ":0|t ") or ""
		parts[#parts + 1] = icon .. (BreakUpLargeNumbers and BreakUpLargeNumbers(cur.q or 0) or tostring(cur.q or 0))
	end
	return table.concat(parts, "  ")
end

---------------------------------------------------------------------------
-- Scanning
---------------------------------------------------------------------------
function Data:ScanBag(bag)
	local me = self.me
	if not me then return end
	if API.IsBankBag(bag) and not self.atBank then return end

	local t0 = R:ProfileStart()
	local size = API.GetNumSlots(bag) or 0
	-- Reuse the container record and every unchanged slot table: a BAG_UPDATE usually
	-- changes one or two slots, so this keeps scans nearly allocation-free.
	local rec = me.containers[bag]
	if not rec then rec = { slots = {} }; me.containers[bag] = rec end
	local slots = rec.slots
	rec.size = size
	rec.link, rec.icon = API.GetBagItem(bag)

	local free = 0
	for slot = 1, size do
		local link, count, icon, quality, _, itemID, isBound = API.GetSlotInfo(bag, slot)
		if link then
			local s = slots[slot]
			local same = s and s.l == link
			if not s then s = {}; slots[slot] = s end
			s.c = count or 1
			s.t = icon
			s.q = quality
			if not same then
				s.l = link
				s.i = itemID or R.ItemID(link)
				s.b = nil
			end
			if isBound ~= nil then
				s.b = isBound and true or false
			elseif s.b == nil then
				-- tooltip scan only for items new to this slot (expensive; never per refresh)
				s.b = BoundFromTooltip(bag, slot)
			end
		else
			slots[slot] = nil
			free = free + 1
		end
	end
	for slot in pairs(slots) do
		if slot > size then slots[slot] = nil end
	end
	rec.free = free
	if bag ~= API.BACKPACK and bag ~= API.BANK and API.GetNumFreeSlots then
		local _, family = API.GetNumFreeSlots(bag)
		rec.family = family
	end
	R:ProfileEnd("Data:ScanBag", t0)
end

function Data:ScanInventory()
	for _, bag in ipairs(API.InvBagList) do self:ScanBag(bag) end
	self:UpdateTotals()
	R:Fire("DATA_CHANGED")
end

function Data:ScanBank()
	if not self.atBank then return end
	for _, bag in ipairs(API.BankBagList) do self:ScanBag(bag) end
	if not API.BankTabs and GetNumBankSlots then
		self.me.bankBags = GetNumBankSlots()
	end
	self:UpdateTotals()
	R:Fire("DATA_CHANGED")
end

function Data:ScanEquipped()
	local old = self.me and self.me.equipped
	local eq = {}
	for slot = 1, 19 do
		local link = GetInventoryItemLink("player", slot)
		if link then eq[slot] = { l = link, c = 1, i = R.ItemID(link) } end
	end
	-- 1.17.0: gear that just left an equipment slot joins the Unequipped category and
	-- stays there for unequippedCycles Bags open/close cycles (0 = until re-equipped only
	-- is not tracked). Re-equipping an item clears its mark immediately.
	local now = {}
	for _, s in pairs(eq) do if s.i then now[s.i] = true end end
	local cycles = R.settings.unequippedCycles or 0
	if cycles > 0 then
		for _, s in pairs(old or {}) do
			if s.i and not now[s.i] then self.unequipped[s.i] = cycles end
		end
	end
	for id in pairs(now) do self.unequipped[id] = nil end
	self.me.equipped = eq
end

-- One Bags open/close cycle burns one "unequipped" mark (called from the Bags window's OnHide).
function Data:TickUnequipped()
	local changed = false
	for id, n in pairs(self.unequipped) do
		if n <= 1 then self.unequipped[id] = nil; changed = true
		else self.unequipped[id] = n - 1; changed = true end
	end
	if changed then R:RequestRefresh() end
	return changed
end

function Data:ClearUnequipped(itemID)
	if itemID then self.unequipped[itemID] = nil
	else wipe(self.unequipped) end
end

-- 1.17.0: the bank is a valid transfer target only while its window is actually open.
-- With replaceBank on, closing the Bank window ends the session anyway, but a session
-- can also be live with the window never shown (auto-open off); in that case Rummage
-- must not move items to the bank. With replaceBank off the Blizzard bank window is the
-- bank window and session visibility already agrees, so atBank alone decides.
function Data:BankReady()
	if not self.atBank then return false end
	if R.settings.replaceBank and R.BankUI and R.BankUI.frame then return R.BankUI.frame:IsShown() end
	return true
end

function Data:ScanMail()
	if not GetInboxNumItems then return end
	local mail = {}
	local maxAttach = ATTACHMENTS_MAX_RECEIVE or 16
	local now = time()
	for i = 1, GetInboxNumItems() do
		local daysLeft
		if _G.GetInboxHeaderInfo then
			local ok, _, _, _, _, _, _, d = pcall(_G.GetInboxHeaderInfo, i)
			if ok and type(d) == "number" then daysLeft = d end
		end
		for a = 1, maxAttach do
			local link = GetInboxItemLink(i, a)
			if link then
				local _, _, _, count = GetInboxItem(i, a)
				mail[#mail + 1] = { l = link, c = count or 1, i = R.ItemID(link), d = daysLeft }
			end
		end
	end
	self.me.mail = mail
	self.me.mailT = now
	R:Fire("DATA_CHANGED")
end

function Data:MarkDirty(bag)
	self.dirty[bag] = true
	R:Defer("dataflush", function() Data:Flush() end)
end

function Data:Flush()
	if not next(self.dirty) then return end
	for bag in pairs(self.dirty) do
		if type(bag) == "number" then self:ScanBag(bag) end
	end
	wipe(self.dirty)
	self:UpdateTotals()
	R:Fire("DATA_CHANGED")
end

---------------------------------------------------------------------------
-- New items / acquisition time
---------------------------------------------------------------------------
-- Two tables are swapped between calls instead of allocating a new one per bag update.
local totalsA, totalsB = {}, {}
function Data:CountAll()
	local t = (self.totals == totalsA) and totalsB or totalsA
	wipe(t)
	for _, rec in pairs(self.me.containers) do
		for _, s in pairs(rec.slots) do
			if s.i then t[s.i] = (t[s.i] or 0) + s.c end
		end
	end
	for _, s in pairs(self.me.equipped) do
		if s.i then t[s.i] = (t[s.i] or 0) + 1 end
	end
	return t
end

function Data:UpdateTotals()
	local now = self:CountAll()
	local prev = self.totals
	local flag = prev and GetTime() > (self.baselineUntil or 0)
	if flag then
		local acquired = self.me.acquired
		for id, n in pairs(now) do
			if n > (prev[id] or 0) then
				-- 1.18.0: with newCycles > 0 the mark carries the remaining closes
				local nc = R.settings.newCycles or 0
				self.newItems[id] = nc > 0 and nc or true
				acquired[id] = time()
				R:Fire("ITEM_ACQUIRED", id) -- listeners must only queue work (see Upgrade.lua)
			end
		end
	end
	for id in pairs(self.me.acquired) do
		if not now[id] then self.me.acquired[id] = nil end
	end
	self.totals = now
end

function Data:ClearNew(itemID)
	if itemID then
		self.newItems[itemID] = nil
	else
		wipe(self.newItems)
	end
end

-- 1.18.0: one window close burns one "new" mark when newCycles > 0 (0 clears all at once).
function Data:TickNew()
	local changed = false
	for id, n in pairs(self.newItems) do
		if type(n) ~= "number" or n <= 1 then self.newItems[id] = nil; changed = true
		else self.newItems[id] = n - 1; changed = true end
	end
	if changed then R:RequestRefresh() end
	return changed
end

---------------------------------------------------------------------------
-- Counting across characters (tooltips)
---------------------------------------------------------------------------
local countCache = {}
local sortedChars
R:Listen("DATA_CHANGED", function() wipe(countCache); sortedChars = nil end)

-- returns bags, bank, equipped, mail counts of itemID for character record c
function Data:CountFor(c, itemID)
	local key = (c.name or "?") .. (c.realm or "") .. ":" .. itemID
	local hit = countCache[key]
	if hit then return hit[1], hit[2], hit[3], hit[4] end
	local bags, bank, eq, mail = 0, 0, 0, 0
	for bag, rec in pairs(c.containers or {}) do
		local isBank = API.IsBankBag(bag)
		for _, s in pairs(rec.slots) do
			if s.i == itemID then
				if isBank then bank = bank + s.c else bags = bags + s.c end
			end
		end
	end
	for _, s in pairs(c.equipped or {}) do
		if s.i == itemID then eq = eq + 1 end
	end
	for _, s in ipairs(c.mail or {}) do
		if s.i == itemID then mail = mail + s.c end
	end
	countCache[key] = { bags, bank, eq, mail }
	return bags, bank, eq, mail
end

-- Cached until DATA_CHANGED (character list rarely changes; tooltips call this often).
function Data:SortedChars()
	if sortedChars then return sortedChars end
	local list = {}
	for key, c in pairs(R.db.chars) do
		list[#list + 1] = { key = key, c = c }
	end
	local myRealm = GetRealmName()
	table.sort(list, function(a, b)
		if a.key == R.charKey then return true end
		if b.key == R.charKey then return false end
		local ar, br = a.c.realm == myRealm, b.c.realm == myRealm
		if ar ~= br then return ar end
		return a.key < b.key
	end)
	sortedChars = list
	return list
end

function Data:FreeSlots(c, bags)
	local free, total = 0, 0
	for _, bag in ipairs(bags) do
		local rec = c.containers[bag]
		if rec and not (API.KEYRING and bag == API.KEYRING) then
			total = total + (rec.size or 0)
			local used = 0
			for _ in pairs(rec.slots) do used = used + 1 end
			free = free + (rec.size or 0) - used
		end
	end
	return free, total
end
