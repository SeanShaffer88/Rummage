-- Rummage: controller (gamepad) navigation for the item list (1.14.0).
-- D-pad moves the selection (left/right switch category in the list view, move by one in
-- the grid), shoulders page, A uses the item, X cycles the favorite marker, Y marks or
-- unmarks junk, B clears the selection or closes the window. The selected item's tooltip
-- follows the selection. Active only while the controller is enabled, the window is
-- shown, the search box isn't focused and you're out of combat; other buttons go to the game.
-- Builds on the 1.5.0 keyboard navigation (UI_Input.lua).
-- UNVERIFIED in game: Frame:EnableGamePadButton and C_GamePad.IsEnabled are in the Forever
-- 1.60.1 API documentation; the OnGamePadButtonDown script and button propagation are
-- taken from Blizzard's own UI (Blizzard_Keybindings, FlyoutRadial) and guarded.
-- Copyright (C) 2026 Malikor. GPLv3 or later.

local _, ns = ...
local R = ns.R
local edits, surfaces = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local surfaceSerial = 0
local function shown(frame)
 if not frame then return false end
 local fn = type(frame.IsVisible) == "function" and frame.IsVisible or frame.IsShown
 if type(fn) ~= "function" then return false end
 local ok, visible = pcall(fn, frame); return ok and visible and true or false
end
local function padEnabled()
 local g = _G.C_GamePad; if not g or type(g.IsEnabled) ~= "function" then return false end
 local ok, enabled = pcall(g.IsEnabled); return ok and enabled and true or false
end
function R:CloseGamepadSurface(frame)
 if frame == _G.RummageMenu and R.Widgets.HideMenu then R.Widgets.HideMenu() else frame:Hide() end
end
function R:GamepadTyping()
 local get = _G.GetCurrentKeyBoardFocus
 if type(get) == "function" then local ok, focus = pcall(get); if not ok or focus then return true end end
 for edit in pairs(edits) do local ok, focus = pcall(edit.HasFocus, edit); if not ok or focus then return true end end
 return false
end
function R:RegisterGamepadEdit(edit)
 edits[edit] = true
 for _, event in ipairs({ "OnEditFocusGained", "OnEditFocusLost" }) do edit:HookScript(event, function() R:Fire("GAMEPAD_CONTEXT_CHANGED") end) end
end
function R:GamepadPopup()
 for i = 1, 4 do if shown(_G["StaticPopup" .. i]) then return true end end
 return false
end
local popups = setmetatable({}, { __mode = "k" })
function R:WatchGamepadPopups()
 for i = 1, 4 do
  local frame = _G["StaticPopup" .. i]
  if frame and type(frame.HookScript) == "function" and not popups[frame] then
   popups[frame] = true
   frame:HookScript("OnShow", function() R:Fire("GAMEPAD_CONTEXT_CHANGED") end)
   frame:HookScript("OnHide", function() R:Fire("GAMEPAD_CONTEXT_CHANGED") end)
  end
 end
end
if type(hooksecurefunc) == "function" and type(StaticPopup_Show) == "function" then
 pcall(hooksecurefunc, "StaticPopup_Show", function() R:WatchGamepadPopups(); R:Fire("GAMEPAD_CONTEXT_CHANGED") end)
end
function R:GamepadForeground()
 local latest, order
 for frame, serial in pairs(surfaces) do if shown(frame) and (not order or serial > order) then latest, order = frame, serial end end
 return latest
end
function R:WatchGamepadSurface(frame)
 if surfaces[frame] then return end
 surfaces[frame] = 0
 local hint = R.Widgets:Text(frame, "small"); hint:SetPoint("TOPRIGHT", -112, -12); hint:SetText("B: Back"); hint:SetWidth(90); hint:SetWordWrap(false)
 local function sync()
  if InCombatLockdown() then return end
  local active = shown(frame) and padEnabled() and R:GamepadForeground() == frame and not R:GamepadPopup() and not R:GamepadTyping() and R.settings and R.settings.gamepadNav
  if frame.EnableGamePadButton then pcall(frame.EnableGamePadButton, frame, active and true or false) end
  if frame.SetPropagateKeyboardInput then pcall(frame.SetPropagateKeyboardInput, frame, true) end
  -- 1.17.0: gamepadHints off hides every "B: Back" prompt while keeping navigation working
  hint:SetShown(active and R.settings.gamepadHints and true or false)
 end
 frame:HookScript("OnShow", function() surfaceSerial = surfaceSerial + 1; surfaces[frame] = surfaceSerial; R:Fire("GAMEPAD_CONTEXT_CHANGED") end)
 frame:HookScript("OnHide", function() R:Fire("GAMEPAD_CONTEXT_CHANGED") end)
 if frame.HasScript and frame:HasScript("OnGamePadButtonDown") ~= false then
  pcall(frame.SetScript, frame, "OnGamePadButtonDown", function(_, button)
   local handled = button == "PAD2" and R.settings.gamepadNav and padEnabled() and R:GamepadForeground() == frame and not R:GamepadPopup() and not InCombatLockdown() and not R:GamepadTyping()
   if handled then R:CloseGamepadSurface(frame) end
   if not InCombatLockdown() and frame.SetPropagateKeyboardInput then pcall(frame.SetPropagateKeyboardInput, frame, not handled) end
  end)
 end
 self:Listen("GAMEPAD_CONTEXT_CHANGED", sync)
 for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED" }) do self:RegisterEvent(event, sync) end
end
R.UIParts[#R.UIParts + 1] = function(UI)

local InCombatLockdown = InCombatLockdown

-- Controller button -> keyboard-navigation key (handled by UI:HandleNavKey).
local PAD_TO_KEY = {
	PADDUP = "UP", PADDDOWN = "DOWN",
	PADLSHOULDER = "PAGEUP", PADRSHOULDER = "PAGEDOWN",
	PAD1 = "ENTER", PAD3 = "SPACE",
}

local function GamePadOn()
	local G = _G.C_GamePad
	if not (G and type(G.IsEnabled) == "function") then return false end
	local ok, on = pcall(G.IsEnabled)
	return ok and on and true or false
end
UI.GamePadOn = GamePadOn

-- The window controller input goes to: the one shown or clicked most recently.
local function Active()
	local a = R.gamepadUI
	if a and shown(a.frame) then return a end
	for _, w in ipairs(R.UIList) do
		if shown(w.frame) then R.gamepadUI = w; return w end
	end
end
function UI:CyclePadWindow()
 local visible = {}; for _, window in ipairs(R.UIList) do if shown(window.frame) then visible[#visible + 1] = window end end
 if #visible == 0 then R.gamepadUI = nil; return false end
 local index = 0; for i, window in ipairs(visible) do if window == Active() then index = i end end
 R.gamepadUI = visible[index % #visible + 1]; R:Fire("GAMEPAD_CONTEXT_CHANGED"); R.gamepadUI:UpdatePadFocus(); return true
end
function UI:CyclePadRegion()
 if InCombatLockdown() or R:GamepadTyping() or R:GamepadPopup() or R:GamepadForeground() then return false end
 R.gamepadUI = self
 self.padRegion = ({ Items = "Categories", Categories = "Actions", Actions = "Items" })[self.padRegion or "Items"]
 self.padIndex = 1; self:UpdatePadFocus(); R:Fire("GAMEPAD_CONTEXT_CHANGED"); return true
end
function UI:PadActions()
 return {
  { name = "Category Tools", run = function() R.CategoryUI:Show(UI, UI.category, UI.selected) end },
  { name = "Planning", run = function() R.Planning:Show("restock") end },
  { name = "Search", run = function() UI.searchBox:SetFocus() end },
  { name = "View Mode", run = function() R.settings.viewMode = R.settings.viewMode == "grid" and "list" or "grid"; UI:Layout() end },
  { name = "Close", run = function() UI:Close() end },
 }
end
function UI:PadCategories()
 local out = {}
 for _, category in ipairs(self.catList or R.Categories:List()) do
  if not R.settings.hideEmptyCategories or category.id == "all" or category.id == self.category or (self.catCounts and (self.catCounts[category.id] or 0) > 0) then out[#out + 1] = category end
 end
 return out
end
function UI:UpdatePadFocus()
 if not self.btnPadFocus then return end
 local region, target, label = self.padRegion or "Items", self.btnPadFocus, ""
 if region == "Categories" then
  local cats = self:PadCategories(); self.padIndex = math.max(1, math.min(#cats, self.padIndex or 1))
  local category = cats[self.padIndex]; label = category and category.name or "Empty"
  for _, b in pairs(self.catButtons or {}) do if b.cat == category and shown(b) then target = b end end
  if category and target == self.btnPadFocus and R.settings.showSidebar then
   self.catOffset = 0; self:UpdateSidebar()
   for offset = 0, #cats * 2 do
    local found
    for _, b in pairs(self.catButtons or {}) do if b.cat == category and shown(b) then target, found = b, true; break end end
    if found then break end
    self.catOffset = offset + 1; self:UpdateSidebar()
   end
  end
 elseif region == "Actions" then local action = self:PadActions()[self.padIndex or 1]; label = action and action.name or "Category Tools"
 elseif self.selected then
  label = self.selected.name or self.selected.link or ""
  for _, row in ipairs(self.rows or {}) do if row.entry == self.selected and shown(row) then target = row end end
  if R.settings.viewMode == "grid" then for _, row in ipairs(self.gridRows or {}) do for _, cell in ipairs(row.cells or {}) do if cell.entry == self.selected and shown(cell) then target = cell end end end end
 end
 self.btnPadFocus:SetLabel(region ~= "Items" and (label .. " | " .. region) or "Focus: Items")
 R.Widgets:SetTooltip(self.btnPadFocus, "Controller: " .. region .. (label ~= "" and (" — " .. label) or ""), "Click: Cycle Focus | Right-Click: Cycle Window\nD-pad: Select | A: Activate | B: Back\nOptional PADSTART: Focus | PADBACK: Window\nTool Windows: B Closes; Other Buttons Pass Through")
 if InCombatLockdown() then return end
 if not self.padBorder then self.padBorder = CreateFrame("Frame", nil, self.frame, R.API.Backdrop); self.padBorder:EnableMouse(false); R.Widgets:Backdrop(self.padBorder, "flat", { 0, 0, 0, 0 }, { 1, 0.75, 0.15, 1 }) end
 self.padBorder:SetShown(R.gamepadUI == self and shown(self.frame) and R.settings.gamepadNav and GamePadOn() and not R:GamepadForeground() and not R:GamepadPopup())
 self.padBorder:ClearAllPoints(); self.padBorder:SetAllPoints(target); self.padBorder:SetFrameLevel(target:GetFrameLevel() + 15)
 if region ~= "Items" and R.gamepadUI == self and shown(self.frame) and GamePadOn() and not R:GamepadForeground() and not R:GamepadPopup() and not R:GamepadTyping() then
  GameTooltip:SetOwner(target, "ANCHOR_TOP"); GameTooltip:SetText(region .. ": " .. label)
  GameTooltip:AddLine("D-pad: Select | A: Activate | B: Back", 1, 1, 1); GameTooltip:Show()
 end
end

-- Next/previous sidebar category, wrapping at the ends.
function UI:StepCategory(dir)
	local cats = self.catList or R.Categories:List()
	if #cats == 0 then return false end
	local idx = 1
	for i, c in ipairs(cats) do if c.id == self.category then idx = i; break end end
	local n = ((idx - 1 + dir) % #cats) + 1
	self:SetCategory(cats[n].id)
	self.subfilter = nil
	self.offset = 0
	self.selected = nil
	R:RequestRefresh()
	return true
end

-- Tooltip for the selected entry, anchored to the row (or grid cell) showing it.
function UI:ShowSelectionTooltip()
	local e = self.selected
	if not (e and e.link and GameTooltip) then return end
	local owner
	for _, row in ipairs(self.rows or {}) do
		if row:IsShown() and row.entry == e then owner = row; break end
	end
	if not owner then
		for _, row in ipairs(self.gridRows or {}) do
			for _, c in ipairs(row.cells or {}) do
				if c:IsShown() and c.entry == e then owner = c; break end
			end
			if owner then break end
		end
	end
	GameTooltip:SetOwner(owner or self.frame, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink(e.link)
	if (e.count or 1) > 1 then GameTooltip:AddLine("Count: " .. e.count, 1, 1, 1) end
	GameTooltip:Show()
end

-- Returns true when the button was consumed.
function UI:HandlePadButton(button)
	local s = R.settings
	if not s.gamepadNav or InCombatLockdown() or not GamePadOn() then return false end
	if not shown(self.frame) or Active() ~= self then return false end
	if R:GamepadTyping() or R:GamepadPopup() then return false end
	local foreground = R:GamepadForeground()
	if foreground then if button == "PAD2" then R:CloseGamepadSurface(foreground); return true end; return false end
	if button == "PADBACK" then return self:CyclePadWindow() end
	if button == "PADSTART" then return self:CyclePadRegion() end
	local region = self.padRegion or "Items"
	if region ~= "Items" then
		local list = region == "Categories" and self:PadCategories() or self:PadActions()
		if button == "PAD2" then self.padRegion, self.padIndex = "Items", 1; self:UpdatePadFocus(); return true end
		if button == "PADDUP" or button == "PADDDOWN" or button == "PADDLEFT" or button == "PADDRIGHT" then
			if #list == 0 then return false end
			local delta = (button == "PADDUP" or button == "PADDLEFT") and -1 or 1
			self.padIndex = ((self.padIndex or 1) - 1 + delta) % #list + 1; self:UpdatePadFocus(); return true
		elseif button == "PAD1" then
			local selected = list[self.padIndex or 1]; if not selected then return false end
			if region == "Categories" then self:SetCategory(selected.id); self.subfilter, self.offset, self.selected = nil, 0, nil; R:RequestRefresh()
			else selected.run() end
			self:UpdatePadFocus(); return true
		end
		return false
	end
	if (button == "PAD1" or button == "PAD3" or button == "PAD4") and (not self:Interactive() or self.searchAllActive or type(_G.GetCurrentKeyBoardFocus) ~= "function") then return false end
	local handled = false
	if button == "PAD2" then
		if self.selected then
			self.selected = nil
			if GameTooltip then GameTooltip:Hide() end
			self:Render()
		else
			self:Close()
		end
		return true
	elseif button == "PAD4" then
		local e = self.selected
		if e and e.id and not self.searchAllActive then
			R.Junk:Toggle(e)
			R:RequestRefresh()
			handled = true
		end
	elseif button == "PADDLEFT" or button == "PADDRIGHT" then
		local dir = button == "PADDRIGHT" and 1 or -1
		if s.viewMode == "grid" then
			local list = self:NavEntries()
			if #list > 0 then
				local idx
				for i, e in ipairs(list) do if e == self.selected then idx = i; break end end
				idx = math.max(1, math.min(#list, (idx or (dir > 0 and 0 or #list + 1)) + dir))
				self:SelectEntry(list[idx])
				handled = true
			end
		else
			handled = self:StepCategory(dir)
		end
	elseif PAD_TO_KEY[button] then
		-- reuse the keyboard path, but under the controller setting rather than keyboardNav
		local kb = s.keyboardNav
		s.keyboardNav, self.padInput = true, true
		local ok, res = pcall(self.HandleNavKey, self, PAD_TO_KEY[button])
		s.keyboardNav, self.padInput = kb, nil
		handled = ok and res or false
	end
	if handled then self:UpdatePadFocus(); if self.selected and (self.padRegion or "Items") == "Items" then self:ShowSelectionTooltip() end end
	return handled
end

function UI:SetupGamepad()
	local f = self.frame
	if not f or self.gamepadReady then return end
	self.gamepadReady = true
	R:WatchGamepadPopups()
	local function enable(v)
		if InCombatLockdown() or not f.EnableGamePadButton then return end
		pcall(f.EnableGamePadButton, f, v and true or false)
	end
	-- Unhandled buttons must reach the game (jump, abilities). Forever has no separate
	-- controller propagation flag; controller buttons follow SetPropagateKeyboardInput.
	local function propagate(v)
		if InCombatLockdown() or not f.SetPropagateKeyboardInput then return end
		pcall(f.SetPropagateKeyboardInput, f, v)
	end
	local function sync()
		local on = R.settings.gamepadNav and shown(f) and GamePadOn() and Active() == UI and not R:GamepadTyping() and not R:GamepadForeground() and not R:GamepadPopup()
		enable(on)
		propagate(true)
		UI:UpdatePadFocus()
	end
	f:HookScript("OnShow", function() R.gamepadUI = UI; R:Fire("GAMEPAD_CONTEXT_CHANGED") end)
	f:HookScript("OnHide", function()
		enable(false)
		if R.gamepadUI == UI then R.gamepadUI = nil end
		R:Fire("GAMEPAD_CONTEXT_CHANGED")
	end)
	f:HookScript("OnMouseDown", function() R.gamepadUI = UI; R:Fire("GAMEPAD_CONTEXT_CHANGED") end)
	R:Listen("GAMEPAD_CONTEXT_CHANGED", sync)
	if f.HasScript and f:HasScript("OnGamePadButtonDown") ~= false then
		pcall(f.SetScript, f, "OnGamePadButtonDown", function(_, button)
			local handled = UI:HandlePadButton(button)
			propagate(not handled)
		end)
	end
	R:RegisterEvent("PLAYER_REGEN_DISABLED", function() pcall(f.EnableGamePadButton or function() end, f, false) end)
	R:RegisterEvent("PLAYER_REGEN_ENABLED", sync)
	R:RegisterEvent("GAME_PAD_ACTIVE_CHANGED", sync)
	R:RegisterEvent("GAME_PAD_CONNECTED", sync)
	R:RegisterEvent("GAME_PAD_DISCONNECTED", sync)
	self.SyncGamepad = sync
end
end
