-- Rummage: window geometry — corner scale grips, edge resizing, per-view layouts,
-- the pending-layout badge. Split out of UI.lua in 1.5.0; shares the UI table via R.UI.
-- Copyright (C) 2026 Malikor. GPLv3 or later.

local _, ns = ...
local R = ns.R
R.UIParts[#R.UIParts + 1] = function(UI)

local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local ipairs = ipairs
local InCombatLockdown = InCombatLockdown

local SNAPS = { 0.75, 1, 1.25, 1.5 }   -- Shift-drag snaps to these scale values
UI.SCALE_SNAPS = SNAPS

-- Pure helpers (also exercised by tests/cases.lua).
function UI.SnapScale(ns_)
	local best, bd = SNAPS[1], abs(ns_ - SNAPS[1])
	for i = 2, #SNAPS do
		local d = abs(ns_ - SNAPS[i])
		if d < bd then best, bd = SNAPS[i], d end
	end
	return best
end

-- Scale for a cursor x (UIParent units) given the fixed corner x and unscaled width.
function UI.ScaleFromCursor(side, cx, fixedX, w)
	if not w or w <= 0 then return nil end
	local v = (side == "RIGHT") and (cx - fixedX) / w or (fixedX - cx) / w
	return max(0.5, min(2, v))
end

---------------------------------------------------------------------------
-- Pending-layout badge: a change that needs out-of-combat time (scale, size,
-- re-anchoring, refresh of protected item buttons) is flagged instead of lost.
---------------------------------------------------------------------------
function UI:SetPending(on)
	on = on and true or false
	self.pendingCombat = on
	local f = self.frame
	if not f then return end
	if on and not self.pendingBadge then
		local b = f:CreateFontString(nil, "OVERLAY")
		local W = R.Widgets
		if W and W.Text then b = W:Text(f, "small") end
		b:SetPoint("BOTTOM", f, "BOTTOM", 0, 8)
		b:SetTextColor(1, 0.65, 0.2)
		b:SetText("Layout pending: waiting for combat to end")
		self.pendingBadge = b
	end
	if self.pendingBadge then self.pendingBadge:SetShown(on) end
end

---------------------------------------------------------------------------
-- Scale grips
---------------------------------------------------------------------------
function UI:CreateGrips()
	local f = self.frame
	-- Drag either bottom corner to scale the whole window (frame, rows, icons,
	-- text). The opposite bottom corner and the top edge stay put on screen.
	-- Hold Shift to snap to 75 / 100 / 125 / 150 %. Width/height come from the edges.
	local function MakeGrip(side)
		local g = CreateFrame("Button", nil, f)
		local right = side == "RIGHT"
		g.side = side
		g:SetSize(14, 14)
		g:SetPoint(right and "BOTTOMRIGHT" or "BOTTOMLEFT", right and -3 or 3, 3)
		g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
		g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
		g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
		if not right then  -- mirror the art for the left corner
			for _, tex in ipairs({ g:GetNormalTexture(), g:GetPushedTexture(), g:GetHighlightTexture() }) do
				if tex and tex.SetTexCoord then tex:SetTexCoord(1, 0, 0, 1) end
			end
		end
		g:SetScript("OnMouseDown", function(self, button)
			if button == "LeftButton" then UI:BeginScale(self) end
		end)
		g:SetScript("OnMouseUp", function(self) UI:EndScale(self) end)
		g:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, right and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
			GameTooltip:AddLine("Drag to scale the window")
			GameTooltip:AddLine("Hold Shift to snap to 75 / 100 / 125 / 150%", 0.7, 0.7, 0.7)
			GameTooltip:Show()
		end)
		g:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return g
	end
	self.gripR, self.gripL = MakeGrip("RIGHT"), MakeGrip("LEFT")

	-- Live readout shown only while a grip is held.
	local W = R.Widgets
	local ro = W and W.Text and W:Text(f, "normal") or f:CreateFontString(nil, "OVERLAY")
	ro:SetPoint("BOTTOM", f, "BOTTOM", 0, 22)
	ro:SetTextColor(1, 0.82, 0.2)
	ro:Hide()
	self.scaleReadout = ro

	-- Edge handles: right edge = width, bottom edge = height. Kept clear of the
	-- corners so they never fight the grips.
	local function MakeEdge(dir)
		local e = CreateFrame("Button", nil, f)
		if dir == "RIGHT" then
			e:SetWidth(8)
			e:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -40)
			e:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 20)
		elseif dir == "LEFT" then
			e:SetWidth(8)
			e:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -40)
			e:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 20)
		else
			e:SetHeight(5)
			e:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 0)
			e:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 0)
		end
		e:SetScript("OnMouseDown", function(_, button)
			if button == "LeftButton" and not R.settings.locked and not InCombatLockdown() then f:StartSizing(dir) end
		end)
		e:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); UI:SavePosition(); UI:Layout() end)
		e:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
			GameTooltip:AddLine((dir == "RIGHT" or dir == "LEFT") and "Drag to change the width" or "Drag to change the height")
			GameTooltip:Show()
		end)
		e:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return e
	end
	-- 1.17.0: kept on self so UpdateGrips can hide every drag handle while locked
	self.edgeHandles = { MakeEdge("RIGHT"), MakeEdge("LEFT"), MakeEdge("BOTTOM") }
	self:UpdateGrips()
end

-- 1.17.0: "Lock window position" also hides the corner scale grips and edge handles.
function UI:UpdateGrips()
	local locked = R.settings.locked and true or false
	if self.gripR then self.gripR:SetShown(not locked) end
	if self.gripL then self.gripL:SetShown(not locked) end
	for _, e in ipairs(self.edgeHandles or {}) do e:SetShown(not locked) end
end

-- Cursor-driven; the OnUpdate exists only while a grip is held.
-- ns = horizontal cursor distance from the fixed bottom corner / unscaled width.
-- The window is re-anchored TOPLEFT so the fixed corner and top edge hold still.
function UI:BeginScale(g)
	local f, s = self.frame, R.settings
	if s.locked then return end
	if InCombatLockdown() then
		R:Print("Scaling is blocked in combat.")
		return
	end
	local sc = f:GetScale() or 1
	local l, r, t = f:GetLeft(), f:GetRight(), f:GetTop()
	if not (l and r and t) then return end
	g.baseW = f:GetWidth()
	g.fixedX = (g.side == "RIGHT") and l * sc or r * sc
	g.fixedY = t * sc
	g.sizing = true
	if self.scaleReadout then self.scaleReadout:Show() end
	g:SetScript("OnUpdate", function(self)
		if InCombatLockdown() then return UI:EndScale(self) end
		UI:ScaleStep(self)
	end)
end

function UI:ScaleStep(g)
	local f = self.frame
	local cx = GetCursorPosition() / UIParent:GetEffectiveScale()
	local w = g.baseW
	local ns_ = UI.ScaleFromCursor(g.side, cx, g.fixedX, w)
	if not ns_ then return end
	if IsShiftKeyDown and IsShiftKeyDown() then ns_ = UI.SnapScale(ns_) end
	local left = (g.side == "RIGHT") and g.fixedX or (g.fixedX - w * ns_)
	self:Geo().scale = ns_
	f:SetScale(ns_)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / ns_, g.fixedY / ns_)
	if self.scaleReadout then self.scaleReadout:SetText(floor(ns_ * 100 + 0.5) .. "%") end
end

function UI:EndScale(g)
	if not g or not g.sizing then return end
	g.sizing = false
	g:SetScript("OnUpdate", nil)
	if self.scaleReadout then self.scaleReadout:Hide() end
	local s = self:Geo()
	s.scale = floor((s.scale or 1) * 100 + 0.5) / 100
	if not InCombatLockdown() then
		self.frame:SetScale(s.scale)
		self:SavePosition()
	else
		self:SetPending(true)
	end
	if R.Options and R.Options.Rebuild then R.Options:Rebuild() end
end

---------------------------------------------------------------------------
-- Position, size and per-view layouts
---------------------------------------------------------------------------
-- Window "view key": Bags, Bank and Guild Bank have their own, any other character's
-- cache (and cross-character search) shares "all".
function UI:ViewKey()
	if self.kind == "guild" then return "guild" end
	if self.charKey or self.searchAllActive then return "all" end
	return self.view == "bank" and "bank" or "bags"
end

-- Per-window geometry table: the Bags window uses the main settings (as before 1.8.0),
-- the Bank and Guild Bank windows keep their own size, scale, position and per-view
-- layouts (settings.bank / settings.guild).
function UI:Geo()
	if self.kind == "bags" then return R.settings end
	local b = R.settings[self.kind]
	if type(b) ~= "table" then b = {}; R.settings[self.kind] = b end
	local d = R.defaults
	b.width = min(4000, max(400, tonumber(b.width) or d.width))
	b.height = min(2400, max(300, tonumber(b.height) or d.height))
	b.scale = min(2, max(0.5, tonumber(b.scale) or R.settings.scale or 1))
	if type(b.viewSizes) ~= "table" then b.viewSizes = {} end
	local p = b.point
	if p ~= nil and not R.ValidPoint(p) then b.point = nil end
	return b
end

function UI:SaveViewLayout(key)
	local s = self:Geo()
	if not R.settings.perViewSize or not key then return end
	s.viewSizes[key] = { w = s.width, h = s.height, scale = s.scale }
end

-- Loads the stored layout for `key` (or keeps the current one when none is stored).
function UI:ApplyViewLayout(key)
	local s = self:Geo()
	if not R.settings.perViewSize or not self.frame then return end
	local v = s.viewSizes[key]
	if not v then
		s.viewSizes[key] = { w = s.width, h = s.height, scale = s.scale }
		return
	end
	if InCombatLockdown() then self:SetPending(true); return end
	s.width, s.height, s.scale = v.w, v.h, v.scale
	local f = self.frame
	f:SetSize(v.w, v.h)
	f:SetScale(v.scale)
	self:Layout()
end

function UI:ApplyPosition()
	local f, s = self.frame, self:Geo()
	f:ClearAllPoints()
	f:SetSize(s.width, s.height)
	f:SetScale(s.scale)
	if s.point then
		f:SetPoint(s.point[1], UIParent, s.point[2], s.point[3], s.point[4])
	elseif self.kind == "bank" or self.kind == "guild" then
		-- default: just left of the Bags window, so items can be dragged across
		local bw = (R.settings.width or 560) * (R.settings.scale or 1)
		f:SetPoint("RIGHT", UIParent, "RIGHT", -(80 + bw + 16) / (s.scale or 1), 0)
	else
		f:SetPoint("RIGHT", UIParent, "RIGHT", -80, 0)
	end
end

function UI:SavePosition()
	local f, s = self.frame, self:Geo()
	local p, _, rp, x, y = f:GetPoint()
	s.point = { p, rp, x, y }
	s.width, s.height = floor(f:GetWidth() + 0.5), floor(f:GetHeight() + 0.5)
	self:SaveViewLayout(self:ViewKey())
end

---------------------------------------------------------------------------
-- Docking (1.9.1): Bank and Guild Bank open beside Bags with the same height and
-- scale, on whichever side has room, without covering each other. Setting: dockBeside.
---------------------------------------------------------------------------
local DOCK_GAP = 6

-- Screen rectangle in UIParent units: left, top, width, height.
local function ScreenRect(f)
	local s = f:GetScale() or 1
	local l, t = f:GetLeft(), f:GetTop()
	if not (l and t) then return nil end
	return l * s, t * s, f:GetWidth() * s, f:GetHeight() * s
end
UI.ScreenRect = ScreenRect

-- avoid: list of frames to keep clear of (default: the other open docked windows).
function UI:DockBesideBags(avoid)
	if self.kind == "bags" or not R.settings.dockBeside or not self.frame then return false end
	local Bags = R.UI
	if not (Bags and Bags.frame and Bags.frame:IsShown()) or InCombatLockdown() then return false end
	local bl, bt, bw = ScreenRect(Bags.frame)
	if not bl then return false end
	local f, g = self.frame, self:Geo()
	local scale = Bags.frame:GetScale() or 1
	local h = Bags.frame:GetHeight()
	-- own width, but never wider than Bags (and not below the window minimum)
	local w = max(460, min(g.width or 600, Bags.frame:GetWidth()))
	local sw, sh = w * scale, h * scale
	local screenW = UIParent:GetWidth() or 1920
	if not avoid then
		avoid = {}
		for _, o in ipairs(R.UIList) do
			if o ~= self and o ~= Bags and o.frame and o.frame:IsShown() then avoid[#avoid + 1] = o.frame end
		end
	end
	local rects = { { bl, bt, bw, select(4, ScreenRect(Bags.frame)) } }
	for _, fr in ipairs(avoid) do
		local l, t, ww, hh = ScreenRect(fr)
		if l then rects[#rects + 1] = { l, t, ww, hh } end
	end
	local function fits(x)
		if x < 0 or x + sw > screenW then return false end
		for _, r in ipairs(rects) do
			if x < r[1] + r[3] and x + sw > r[1] and bt > r[2] - r[4] and bt - sh < r[2] then return false end
		end
		return true
	end
	-- left of Bags, right of Bags, then beside whichever docked window is already there
	local cands = { bl - DOCK_GAP - sw, bl + bw + DOCK_GAP }
	for _, r in ipairs(rects) do
		cands[#cands + 1] = r[1] - DOCK_GAP - sw
		cands[#cands + 1] = r[1] + r[3] + DOCK_GAP
	end
	local x
	for _, c in ipairs(cands) do if fits(c) then x = c; break end end
	if not x then x = max(0, min(screenW - sw, cands[1])) end
	g.scale, g.width, g.height = scale, floor(w + 0.5), floor(h + 0.5)
	-- category rail on the side away from Bags, so the two item lists face each other
	self.railSide = (x + sw <= bl + 1) and "LEFT" or "RIGHT"
	f:SetScale(scale)
	f:SetSize(g.width, g.height)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, bt / scale)
	return true
end

-- Bags just opened: dock every open Bank / Guild Bank window beside it, one after another.
function UI:DockAll()
	if self.kind ~= "bags" then return end
	local placed = {}
	for _, o in ipairs(R.UIList) do
		if o ~= self and o.frame and o.frame:IsShown() and o:DockBesideBags(placed) then placed[#placed + 1] = o.frame end
	end
end

function UI:ResetPosition()
	local s = self:Geo()
	s.point = nil
	s.width, s.height = R.defaults.width, R.defaults.height
	s.viewSizes = {}
	self:ApplyPosition()
	self:Layout()
end
end
