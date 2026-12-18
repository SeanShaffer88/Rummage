-- Rummage: item counts on other characters (and cached guild banks) in item tooltips.
-- Copyright (C) 2026 Malikor. GPLv3 or later.

local _, ns = ...
local R = ns.R

local Tooltip = {}
R.Tooltip = Tooltip

local function Enabled()
	if not R.settings or not R.settings.tooltipCounts then return false end
	if _G.Syndicator and not R.settings.tooltipWithSyndicator then return false end
	return true
end

local function detail(bags, bank, eq, mail)
	local parts = {}
	if bags > 0 then parts[#parts + 1] = "Bags " .. bags end
	if bank > 0 then parts[#parts + 1] = "Bank " .. bank end
	if eq > 0 then parts[#parts + 1] = "Equipped " .. eq end
	if mail > 0 then parts[#parts + 1] = "Mail " .. mail end
	return table.concat(parts, ", ")
end

-- Computed lines are cached per itemID until inventory data changes. Bag tooltips are
-- re-set several times per second while hovered, so this keeps hovering allocation-free.
local lineCache = {}
local cachedRealm, cachedRealmOnly, cachedGuildCounts
local NONE = {}
R:Listen("DATA_CHANGED", function() wipe(lineCache) end)

local function BuildLines(id)
	local myRealm = GetRealmName()
	local total, shown = 0, 0
	local lines = {}
	for _, entry in ipairs(R.Data:SortedChars()) do
		local c = entry.c
		if not R.settings.tooltipRealmOnly or c.realm == myRealm then
			local bags, bank, eq, mail = R.Data:CountFor(c, id)
			local sum = bags + bank + eq + mail
			if sum > 0 then
				total = total + sum
				shown = shown + 1
				local name = c.name or entry.key
				if c.realm ~= myRealm then name = name .. "-" .. (c.realm or "?") end
				lines[#lines + 1] = { R.ClassColorText(c.class, name) .. ": |cffffffff" .. sum .. "|r", detail(bags, bank, eq, mail) }
			end
		end
	end
	if shown > 1 then lines[#lines + 1] = { "|cffd9a441Total|r", "|cffffffff" .. total .. "|r" } end
	-- 1.9.0: cached guild banks (listed after the characters, not part of their total)
	if R.settings.tooltipGuildCounts and R.GuildBank then
		for _, entry in ipairs(R.GuildBank:SortedGuilds()) do
			local g = entry.g
			if not R.settings.tooltipRealmOnly or g.realm == nil or g.realm == myRealm then
				local n = R.GuildBank:CountFor(g, id)
				if n > 0 then
					shown = shown + 1
					lines[#lines + 1] = { "|cff40c040" .. (g.name or entry.key) .. "|r: |cffffffff" .. n .. "|r", "Guild bank" }
				end
			end
		end
	end
	if shown == 0 then return NONE end
	return lines
end

function Tooltip:Add(tt, link)
	if not Enabled() or not link then return end
	-- Secret values (restricted contexts) can't be parsed or compared: skip quietly.
	if R.IsSecret(link) or R.IsSecret(tt) or not R.CanAccess(link) then return end
	local id = R.ItemID(link)
	if not id then return end
	local realm = GetRealmName()
	if realm ~= cachedRealm or R.settings.tooltipRealmOnly ~= cachedRealmOnly or R.settings.tooltipGuildCounts ~= cachedGuildCounts then
		wipe(lineCache)
		cachedRealm, cachedRealmOnly, cachedGuildCounts = realm, R.settings.tooltipRealmOnly, R.settings.tooltipGuildCounts
	end
	if tt.rummageID == id then return end
	tt.rummageID = id
	local lines = lineCache[id]
	if not lines then
		lines = BuildLines(id)
		lineCache[id] = lines
	end
	local hint = R.Extras and R.Extras:SellHint(link)
	if lines == NONE and not hint then return end
	tt:AddLine(" ")
	if lines ~= NONE then
		for i = 1, #lines do
			local l = lines[i]
			tt:AddDoubleLine(l[1], l[2], 1, 1, 1, 0.65, 0.65, 0.65)
		end
	end
	if hint then tt:AddLine(hint, 0.65, 0.85, 0.65) end
	tt:Show()
end

local function OnCleared(tt) tt.rummageID = nil end

-- Lower-cased tooltip text per item ID, for the tooltip: search field. Cached and
-- bounded; secret values are never read. Returns "" when the client has no data.
local searchCache, searchCount = {}, 0
function Tooltip:SearchText(e)
	if not e or type(e.link) ~= "string" or R.IsSecret(e.link) then return nil end
	local id = R.ItemID and R.ItemID(e.link)
	if not id then return nil end
	local hit = searchCache[id]
	if hit ~= nil then return hit end
	local text = ""
	local found = false
	if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
		local ok, data = pcall(C_TooltipInfo.GetHyperlink, e.link)
		if ok and type(data) == "table" and type(data.lines) == "table" then
			local parts = {}
			for _, line in ipairs(data.lines) do
				if type(line) == "table" then
					if type(line.leftText) == "string" and not R.IsSecret(line.leftText) then parts[#parts + 1] = line.leftText end
					if type(line.rightText) == "string" and not R.IsSecret(line.rightText) then parts[#parts + 1] = line.rightText end
				end
			end
			text = table.concat(parts, " "):lower()
			found = #parts > 0
		end
	end
	-- 1.30.4: a miss means the client had no tooltip data for this item yet.
	-- Caching it would hide the item from tooltip: searches for the whole
	-- session, so only cache text that was actually read.
	if not found then return "" end
	if searchCount >= 2000 then wipe(searchCache); searchCount = 0 end
	searchCache[id] = text
	searchCount = searchCount + 1
	return text
end

function Tooltip:Init()
	local tips = { GameTooltip, ItemRefTooltip }
	for _, tt in ipairs(tips) do
		if tt and tt.HasScript and tt:HasScript("OnTooltipCleared") then
			tt:HookScript("OnTooltipCleared", OnCleared)
		end
	end
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt)
			if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end
			local link
			if TooltipUtil and TooltipUtil.GetDisplayedItem then
				local ok, _, l = pcall(TooltipUtil.GetDisplayedItem, tt)
				if ok then link = l end
			elseif tt.GetItem then
				local ok, _, l = pcall(tt.GetItem, tt)
				if ok then link = l end
			end
			if type(link) == "string" and not R.IsSecret(link) then Tooltip:Add(tt, link) end
		end)
	else
		for _, tt in ipairs(tips) do
			if tt and tt.HasScript and tt:HasScript("OnTooltipSetItem") then
				tt:HookScript("OnTooltipSetItem", function(self)
					local ok, _, link = pcall(self.GetItem, self)
					if ok and type(link) == "string" then Tooltip:Add(self, link) end
				end)
			end
		end
	end
end
