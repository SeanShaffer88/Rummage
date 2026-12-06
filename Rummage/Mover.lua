-- Rummage: sequential item mover (restack, transfer bags<->bank, empty a bag).
-- Each step re-reads live bag state, so it never works from stale data.
-- Copyright (C) 2026 Malikor. GPLv3 or later.

local _, ns = ...
local R = ns.R
local API = R.API

local Mover = CreateFrame("Frame")
Mover:Hide()
R.Mover = Mover

local MAX_STEPS = 400
local LOCK_TIMEOUT = 3
local plannerContexts = setmetatable({}, { __mode = "k" })
Mover.bankSession = 0
R:RegisterEvent("BANKFRAME_OPENED", function() Mover.bankSession = Mover.bankSession + 1 end)
R:RegisterEvent("BANKFRAME_CLOSED", function() Mover.bankSession = Mover.bankSession + 1 end)

local function BankCheck(bags, sources)
	local needsBank = false
	for _, bag in ipairs(bags) do if API.IsBankBag(bag) then needsBank = true end end
	for _, src in ipairs(sources or {}) do if API.IsBankBag(src[1]) then needsBank = true end end
	local session = Mover.bankSession
	-- 1.17.0: BankReady also requires the Bank window to be open when Rummage replaces
	-- the Blizzard bank, so a closed bank window can never receive items
	return function() return not needsBank or (R.Data:BankReady() and session == Mover.bankSession) end
end

local function IsLocked(bag, slot)
	local _, _, _, _, locked = API.GetSlotInfo(bag, slot)
	return locked
end

function Mover:Busy() return self:IsShown() or self.sendTicker ~= nil or (R.Junk and R.Junk.ticker ~= nil) or (R.Buyback and R.Buyback.operation ~= nil) end

function Mover:Start(planner, label, onDone, contextValid, onStopped)
	if InCombatLockdown() then
		R:Print("Can't move items in combat.")
		return
	end
	if self:Busy() then
		R:Print("Already moving items; please wait.")
		return
	end
	if GetCursorInfo() then return R:Print("Put down the cursor item before moving items.") end
	self.planner = planner
	self.contextValid = contextValid or plannerContexts[planner]
	self.onStopped = onStopped
	self.runID = (self.runID or 0) + 1
	self.movePhase, self.ownedCursor = nil, nil
	self.label = label
	self.onDone = onDone
	self.steps = 0
	self.wait = 0
	self.last = nil
	self.lockTime = 0
	self:Show()
	R:Fire("MOVER_CHANGED", true)
	return true
end

local function cursorMatches(move)
 local kind, id, link = GetCursorInfo()
 return kind == "item" and id == R.ItemID(move.link) and (not link or link == move.link)
end
function Mover:Stop(msg, completed)
 local move, owned, done, stopped = self.last, self.ownedCursor, self.onDone, self.onStopped
 self:Hide(); self.planner, self.last, self.onDone, self.onStopped, self.ownedCursor, self.movePhase = nil, nil, nil, nil, nil, nil
 if owned and move and cursorMatches(move) then ClearCursor() end
 if stopped then stopped(msg, completed) end
 if msg then R.ActionHistory:Record("Transfer", "Stopped", { reason = msg }); R:Print(msg) end
 if completed and done then done() end
 R:Fire("MOVER_CHANGED", self:Busy()); R:RequestRefresh()
end
local function destinationMatches(move)
 local link, count, _, _, locked = API.GetSlotInfo(move.to[1], move.to[2])
 return link == move.targetLink and (count or 0) == move.targetCount and not locked
end
Mover:SetScript("OnUpdate", function(self, elapsed)
 self.wait = self.wait - elapsed; if self.wait > 0 then return end
 local run = self.runID
 if InCombatLockdown() then return self:Stop("Stopped: entered combat.") end
 if self.contextValid and not self.contextValid() then return self:Stop("Stopped: operation session changed.") end
 local last = self.last
 if last then
  local source, count, _, _, sourceLocked = API.GetSlotInfo(last.from[1], last.from[2])
  if self.movePhase == "Cursor" then
   if GetCursorInfo() and not cursorMatches(last) then return self:Stop("Stopped: cursor identity changed.") end
   local expected = (last.remaining == 0 and not source) or (source == last.link and count == last.remaining)
    or (source == last.link and count == last.sourceCount and sourceLocked)
   if cursorMatches(last) and expected then
    self.ownedCursor = true
    if not destinationMatches(last) or (last.validate and not last.validate()) then return self:Stop("Stopped: destination or approved quantity changed.") end
    API.PickupContainerItem(last.to[1], last.to[2])
    self.movePhase, self.lockTime = "Ack", 0
    if not GetCursorInfo() then self.ownedCursor = nil end
   else self.lockTime = self.lockTime + elapsed; if self.lockTime > LOCK_TIMEOUT then return self:Stop("Stopped: pickup remains unconfirmed.") end end
   return
  end
  local target, quantity, _, _, targetLocked = API.GetSlotInfo(last.to[1], last.to[2])
  local fromMatches = (last.remaining == 0 and not source) or (source == last.link and count == last.remaining)
  if fromMatches and target == last.link and quantity == last.expected and not sourceLocked and not targetLocked then
   self.last, self.movePhase, self.ownedCursor = nil, nil, nil
   if last.onObserved then last.onObserved() end
   R.ActionHistory:Record("Transfer", "Observed", { itemID = R.ItemID(last.link), link = last.link, count = last.amountMoved,
    from = last.from[1] .. ":" .. last.from[2], to = last.to[1] .. ":" .. last.to[2], reason = (last.reason or "Transfer") .. ": Source And Destination Quantities Verified" })
   if self.runID ~= run or not self:IsShown() then return end
  else
   if GetCursorInfo() and not (self.ownedCursor and cursorMatches(last)) then return self:Stop("Stopped: cursor is occupied.") end
   self.lockTime = self.lockTime + elapsed; if self.lockTime > LOCK_TIMEOUT then return self:Stop("Stopped: transfer remains unconfirmed.") end
   return
  end
 elseif GetCursorInfo() then return self:Stop("Stopped: cursor is occupied.") end
 self.lockTime = 0
 self.steps = self.steps + 1; if self.steps > MAX_STEPS then return self:Stop("Stopped: move limit reached.") end
 local move, err = self.planner()
 if not move then return self:Stop(err, err == nil) end
 local link, count, _, _, locked = API.GetSlotInfo(move.from[1], move.from[2])
 local targetLink, targetCount, _, _, targetLocked = API.GetSlotInfo(move.to[1], move.to[2])
 if not link or locked or targetLocked then return self:Stop("Stopped: source or destination is locked or unavailable.") end
 move.link, move.sourceCount, move.targetLink, move.targetCount = link, count or 1, targetLink, targetCount or 0
 move.amountMoved = move.amount or move.sourceCount
 move.remaining, move.expected = move.sourceCount - move.amountMoved, move.targetCount + move.amountMoved
 R.ActionHistory:Record("Transfer", "Requested", { itemID = R.ItemID(link), link = link, count = move.amountMoved,
  from = move.from[1] .. ":" .. move.from[2], to = move.to[1] .. ":" .. move.to[2], reason = (move.reason or "Transfer") .. ": Awaiting Inventory Placement" })
 if self.runID ~= run or not self:IsShown() then return end
 local fresh, freshCount, _, _, freshLocked = API.GetSlotInfo(move.from[1], move.from[2])
 if GetCursorInfo() or fresh ~= link or freshCount ~= move.sourceCount or freshLocked or not destinationMatches(move)
  or (self.contextValid and not self.contextValid()) or (move.validate and not move.validate()) then return self:Stop("Stopped: approved movement changed before request.") end
 if move.amount and not API.SplitContainerItem then return self:Stop("Stopped: exact split unsupported.") end
 self.last, self.movePhase = move, "Cursor"
 if move.amount then API.SplitContainerItem(move.from[1], move.from[2], move.amount) else API.PickupContainerItem(move.from[1], move.from[2]) end
 self.ownedCursor = cursorMatches(move) or nil
 self.wait = 0.05
end)

---------------------------------------------------------------------------
-- Planners
---------------------------------------------------------------------------
local function maxStack(link)
	local inf = R.Items:Info(link)
	return inf and inf.stack or 1
end

-- Merge partial stacks of the same item within the given bags.
function Mover:PlanRestack(bags)
	local bankValid = BankCheck(bags)
	local function plan()
		if not bankValid() then return nil, "Stopped: bank session ended." end
		local partial = {}
		for _, bag in ipairs(bags) do
			for slot = 1, API.GetNumSlots(bag) or 0 do
				local link, count = API.GetSlotInfo(bag, slot)
				if link then
					local max = maxStack(link)
					count = count or 1
					if max > 1 and count < max then
						local list = partial[link]
						if not list then list = {}; partial[link] = list end
						list[#list + 1] = { bag, slot, count, max }
					end
				end
			end
		end
		for _, list in pairs(partial) do
			if #list > 1 then
				table.sort(list, function(a, b) return a[3] > b[3] end)
				local dst, src = list[1], list[#list]
				local room = dst[4] - dst[3]
				local amount = math.min(room, src[3])
				return { from = { src[1], src[2] }, to = { dst[1], dst[2] }, amount = (amount < src[3]) and amount or nil }
			end
		end
		return nil
	end
	plannerContexts[plan] = bankValid
	return plan
end

-- Finds a destination for link/id/count among target bags: a partial stack with room, else a free slot.
function Mover:FindTarget(targets, link, id, count)
	local max = maxStack(link)
	if max > 1 then
		for _, bag in ipairs(targets) do
			for slot = 1, API.GetNumSlots(bag) or 0 do
				local l, c, _, _, locked = API.GetSlotInfo(bag, slot)
				if l == link and not locked and (c or 1) + count <= max then return { bag, slot } end
			end
		end
	end
	-- prefer special bags the item fits in, then normal bags
	local normal
	for _, bag in ipairs(targets) do
		local size = API.GetNumSlots(bag) or 0
		if size > 0 and not (API.KEYRING and bag == API.KEYRING) then
			local family = 0
			if bag ~= API.BACKPACK and bag ~= API.BANK and API.GetNumFreeSlots then
				local _, f = API.GetNumFreeSlots(bag)
				family = f or 0
			end
			if API.FitsBag(id, family) then
				for slot = 1, size do
					if not API.GetSlotInfo(bag, slot) then
						if family ~= 0 then return { bag, slot } end
						normal = normal or { bag, slot }
						break
					end
				end
			end
		end
	end
	return normal
end

-- Moves every given source slot into the target bags.
function Mover:PlanTransfer(sources, targets)
	local snapshot = {}
	for _, src in ipairs(sources) do
		local link, count = API.GetSlotInfo(src[1], src[2])
		snapshot[#snapshot + 1] = { src[1], src[2], src[3] or link, src[4] or count or 1 }
	end
	local bankValid = BankCheck(targets, snapshot)
	local i = 0
	local function plan()
		if not bankValid() then return nil, "Stopped: bank session ended." end
		while true do
			i = i + 1
			local src = snapshot[i]
			if not src then return nil end
			local link, count, _, _, locked, id = API.GetSlotInfo(src[1], src[2])
			if link and link == src[3] and (count or 1) == src[4] and not locked then
				id = id or R.ItemID(link)
				local dst = Mover:FindTarget(targets, link, id, count or 1)
				if not dst then return nil, "Not enough free space." end
				return { from = { src[1], src[2] }, to = dst }
			else
				R.ActionHistory:Record("Transfer", "Skipped", { link = src[3], count = src[4], from = src[1] .. ":" .. src[2], reason = "Source Changed, Missing Or Locked" })
			end
		end
	end
	plannerContexts[plan] = bankValid
	return plan
end

local function others(list, except)
	local out = {}
	for _, b in ipairs(list) do
		if b ~= except and not (API.KEYRING and b == API.KEYRING) and not API.IsVoidBag(b) then out[#out + 1] = b end
	end
	return out
end

function Mover:Restack(view)
	local bags = (view == "bank") and API.BankBagList or API.InvBagList
	if view == "bank" and not R.Data:BankReady() then return R:Print("Visit a banker first.") end
	self:Start(self:PlanRestack(others(bags)), "restack", function() R:Print("Stacks combined.") end)
end

-- Empties one bag: at the bank, into the other side; otherwise into the other bags of the same side.
function Mover:EmptyBag(bag)
	local sources = {}
	for slot = 1, API.GetNumSlots(bag) or 0 do sources[#sources + 1] = { bag, slot } end
	local targets
	local isBank = API.IsBankBag(bag)
	if R.Data:BankReady() then
		targets = isBank and others(API.InvBagList) or others(API.BankBagList)
	else
		if isBank then return R:Print("Visit a banker first.") end
		targets = others(API.InvBagList, bag)
	end
	self:Start(self:PlanTransfer(sources, targets), "empty")
end

---------------------------------------------------------------------------
-- Transfer targets other than the bank (1.9.0): an open Send Mail tab or trade
-- window. Items are placed with PickupContainerItem + the window's own slot
-- button, one per tick, so the server can lock each one. Bound items are skipped.
---------------------------------------------------------------------------
local TARGETS = {
	mail = {
		label = "To Mail",
		open = function() return SendMailFrame and SendMailFrame:IsShown() and MailFrame and MailFrame:IsShown() end,
		max = function() return ATTACHMENTS_MAX_SEND or 12 end,
		used = function(i) return GetSendMailItem and GetSendMailItem(i) ~= nil end,
		matches = function(i, link, count)
			local target = GetSendMailItemLink and GetSendMailItemLink(i)
			local quantity = GetSendMailItem and select(4, GetSendMailItem(i))
			return target == link and quantity == count
		end,
		place = function(i) if ClickSendMailItemButton then ClickSendMailItemButton(i); return true end end,
	},
	trade = {
		label = "To Trade",
		open = function() return TradeFrame and TradeFrame:IsShown() end,
		-- the last trade slot is "will not be traded"; only the first six change hands
		max = function() return math.min(6, MAX_TRADABLE_ITEMS or 6) end,
		used = function(i) return GetTradePlayerItemLink and GetTradePlayerItemLink(i) ~= nil end,
		matches = function(i, link, count)
			local target = GetTradePlayerItemLink and GetTradePlayerItemLink(i)
			local quantity = GetTradePlayerItemInfo and select(3, GetTradePlayerItemInfo(i))
			return target == link and quantity == count
		end,
		place = function(i) if ClickTradeButton then ClickTradeButton(i); return true end end,
	},
}
Mover.targets = TARGETS

-- Footers re-check the target when these windows open/close (and when the mail
-- window switches between Inbox and Send, which fires no event).
local targetSession = 0
local function TargetsChanged() targetSession = targetSession + 1; R:Fire("MOVER_CHANGED", Mover:Busy()) end
local function HookShowHide(frame)
	if frame and not frame.rummageTargetHook and frame.HookScript then
		frame.rummageTargetHook = true
		frame:HookScript("OnShow", TargetsChanged)
		frame:HookScript("OnHide", TargetsChanged)
	end
end
for _, ev in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED" }) do
	R:RegisterEvent(ev, function()
		HookShowHide(_G.SendMailFrame); HookShowHide(_G.MailFrame); HookShowHide(_G.TradeFrame)
		TargetsChanged()
	end)
end

-- "mail", "trade" or nil: which non-bank transfer target is open right now.
function Mover:OpenTarget()
	if not R.settings.transferTargets then return nil end
	if TARGETS.mail.open() then return "mail" end
	if TARGETS.trade.open() then return "trade" end
end

local function FreeTargetSlot(t)
	for i = 1, t.max() do
		if not t.used(i) then return i end
	end
end

function Mover:SendTo(kind, entries)
	local t = TARGETS[kind]
	if not t or not t.open() then return end
	if InCombatLockdown() then return R:Print("Can't move items in combat.") end
	if self:Busy() then return R:Print("Already moving items; please wait.") end
	if GetCursorInfo() then return R:Print("Put down the cursor item before moving items.") end
	HookShowHide(_G.SendMailFrame); HookShowHide(_G.MailFrame); HookShowHide(_G.TradeFrame)
	local session = targetSession
	local sources = {}
	for _, e in ipairs(entries) do
		if not e.bound and not e.foreign then
			for _, s in ipairs(e.slots) do
				local _, count = API.GetSlotInfo(s[1], s[2])
				sources[#sources + 1] = { s[1], s[2], e.link, count or 1 }
			end
		end
	end
	if #sources == 0 then return R:Print("Nothing listed can be sent (bound items are skipped).") end
	local i, placed, observed, full = 0, 0, 0, false
	local pending
	local function finish()
		if self.sendTicker then self.sendTicker:Cancel(); self.sendTicker = nil end
		local msg = format("Requested %d placement(s) in the %s; observed %d.", placed, kind == "mail" and "mail" or "trade", observed)
		if full then msg = msg .. " It is full; the rest stayed in your bags." end
		R:Print(msg)
		R:Fire("MOVER_CHANGED", false)
	end
	local function step()
		local action = kind == "mail" and "Mail" or "Trade"
		if targetSession ~= session or not t.open() or InCombatLockdown() or GetCursorInfo() then
			R.ActionHistory:Record(action, "Stopped", { reason = "Target Session Ended, Combat Or Cursor Occupied" }); return finish()
		end
		if pending then
			local link = API.GetSlotInfo(pending.src[1], pending.src[2])
			if not link and t.matches(pending.index, pending.src[3], pending.src[4]) then
				observed = observed + 1
				R.ActionHistory:Record(action, "Observed", { link = pending.src[3], reason = "Bag Source Removed And Attachment Occupied; Not Sent Or Accepted" })
				pending = nil
			else
				pending.waits = pending.waits + 1
				if pending.waits > 20 then R.ActionHistory:Record(action, "Stopped", { link = pending.src[3], reason = "Placement Remains Unconfirmed" }); return finish() end
				if t.open() and not InCombatLockdown() and not GetCursorInfo() then return end
			end
		end
		if not t.open() or InCombatLockdown() or GetCursorInfo() then R.ActionHistory:Record(action, "Stopped", { reason = "Target Closed, Combat Or Cursor Occupied" }); return finish() end
		i = i + 1
		local src = sources[i]
		if not src then return finish() end
		local link, count, _, _, locked, _, bound = API.GetSlotInfo(src[1], src[2])
		if link ~= src[3] or count ~= src[4] or locked or bound then R.ActionHistory:Record(action, "Skipped", { link = src[3], reason = "Source Changed Or Locked" }); return end
		local idx = FreeTargetSlot(t)
		if not idx then full = true; R.ActionHistory:Record(action, "Skipped", { link = src[3], reason = "Target Is Full; Item Stayed In Bags" }); return finish() end
		R.ActionHistory:Record(action, "Requested", { link = src[3], from = src[1] .. ":" .. src[2], to = tostring(idx), reason = "Awaiting Attachment Placement; Not Sent Or Accepted" })
		API.PickupContainerItem(src[1], src[2])
		if t.place(idx) then placed = placed + 1; pending = { src = src, index = idx, waits = 0 } end
		if GetCursorInfo() then ClearCursor() end
	end
	R:Fire("MOVER_CHANGED", true)
	self.sendTicker = C_Timer.NewTicker(0.15, step)
	step()
end

-- Copy coordinates and expected source identity before an asynchronous confirmation/move.
function Mover:SnapshotEntries(entries)
	local copies = {}
	for _, e in ipairs(entries) do
		local copy = { link = e.link, bound = e.bound, foreign = e.foreign, slots = {} }
		for _, src in ipairs(e.slots) do
			local _, count = API.GetSlotInfo(src[1], src[2])
			copy.slots[#copy.slots + 1] = { src[1], src[2], src[3] or e.link, src[4] or count or 1 }
		end
		copies[#copies + 1] = copy
	end
	return copies
end

-- Moves the given entries (all their slots) to the other side (bags <-> bank).
function Mover:TransferEntries(entries, toBank, session)
	if not R.Data:BankReady() or (session and session ~= self.bankSession) then return R:Print("Open the bank window to move items to the bank.") end
	local sources = {}
	for _, e in ipairs(self:SnapshotEntries(entries)) do
		for _, src in ipairs(e.slots) do sources[#sources + 1] = src end
	end
	local targets = toBank and others(API.BankBagList) or others(API.InvBagList)
	self:Start(self:PlanTransfer(sources, targets), "transfer")
end

---------------------------------------------------------------------------
-- Reagent bank deposit (1.16.0). One action at a banker moves every reagent
-- from the bags into the reagent bank. Uses the client's own DepositReagentBank
-- when it exists; otherwise the generic mover walks each fitting item into the
-- reagent bank container, re-checking every slot before each move.
---------------------------------------------------------------------------
local REAGENT_CLASS = { [5] = true, [7] = true } -- 5 = legacy Reagent, 7 = Trade Goods

-- Bag family the reagent bank accepts, when the client reports one (0 = any).
function Mover.ReagentFamily()
	if not API.REAGENTBANK or not API.GetNumFreeSlots then return 0 end
	local ok, _, family = pcall(API.GetNumFreeSlots, API.REAGENTBANK)
	if ok and type(family) == "number" and family == family and family >= 0 and family < math.huge then return family end
	return 0
end

-- Is this link a reagent-bank candidate? Trade-goods class (or legacy reagent
-- class), additionally filtered by the reagent bank family when one is known.
function Mover:IsReagent(link, id)
	if not link then return false end
	local inf = R.Items:Info(link)
	if not inf then return false end
	if not REAGENT_CLASS[inf.class] then return false end
	local family = Mover.ReagentFamily()
	if family ~= 0 then
		id = id or R.ItemID(link)
		if not id or not API.FitsBag(id, family) then return false end
	end
	return true
end

-- Live slots in the bags holding reagents: { bag, slot } list, plus the count.
function Mover:ReagentSources()
	local sources, n = {}, 0
	for _, bag in ipairs(API.InvBagList) do
		if bag ~= API.KEYRING and bag ~= API.REAGENTBANK then
			for slot = 1, API.GetNumSlots(bag) or 0 do
				local link, _, _, _, locked, id = API.GetSlotInfo(bag, slot)
				if link and not locked and self:IsReagent(link, id) then
					n = n + 1
					sources[n] = { bag, slot }
				end
			end
		end
	end
	return sources, n
end

function Mover:HasReagents()
	if not API.REAGENTBANK then return false end
	local _, n = self:ReagentSources()
	return n > 0
end

-- Planner for the fallback path: move every reagent source into the reagent bank.
function Mover:PlanReagentDeposit()
	if not API.REAGENTBANK then return nil end
	local sources = self:ReagentSources()
	if #sources == 0 then return nil end
	return self:PlanTransfer(sources, { API.REAGENTBANK })
end

function Mover:DepositReagents()
	if not API.REAGENTBANK then return R:Print("This client has no reagent bank.") end
	if not R.Data:BankReady() then return R:Print("Open the bank window to deposit reagents.") end
	if InCombatLockdown() then return R:Print("Can't move items in combat.") end
	if self:Busy() then return R:Print("Already moving items; please wait.") end
	if GetCursorInfo() then return R:Print("Put down the cursor item before moving items.") end
	-- Fast path: the client's own one-call deposit (same action as the bank UI button).
	local depositAll = _G.DepositReagentBank
	if type(depositAll) == "function" then
		local ok, err = pcall(depositAll)
		if not ok then return R:Print("Reagent deposit failed: " .. tostring(err)) end
		R.ActionHistory:Record("Transfer", "Observed", { reason = "Reagent Bank Deposit All" })
		R:Print("Reagents deposited into the reagent bank.")
		R:RequestRefresh()
		return true
	end
	local plan = self:PlanReagentDeposit()
	if not plan then return R:Print("No reagents in your bags.") end
	return self:Start(plan, "reagents", function() R:Print("Reagents deposited into the reagent bank.") end,
		function() return R.Data:BankReady() end)
end
