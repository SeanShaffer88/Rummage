-- Rummage: native paged category explanations and consented query previews.
-- Copyright (C) 2026 Malikor. GPLv3 or later.
local _, ns = ...
local R, U = ns.R, { page = 1, rows = {}, mode = "explain" }
R.CategoryUI = U
local function place(f, x, y, w, h) f:ClearAllPoints(); f:SetPoint("TOPLEFT", x, -y); f:SetSize(w, h) end
local function text(parent, value)
 local f = R.Widgets:Text(parent, "normal"); f:SetText(value or ""); f:SetJustifyH("LEFT"); f:SetWordWrap(false); return f
end
local function button(parent, label, fn)
 local b = R.Widgets:Button(parent, label, 100, 24, fn)
 R.Widgets:SetTooltip(b, function(self) return self.text:GetText() end); return b
end
function U:Scope()
 local host = self.host
 if not host then return {}, "No Inventory Scope" end
 local label = host.searchAllActive and "All Characters (Cached)" or (({ bags = "Bags", bank = "Bank", guild = "Guild" })[host.kind] or "Inventory")
 if not host:Interactive() and not host:GuildLive() then label = label .. " (Cached / View Only)" end
 return host.allEntries or {}, label
end
function U:RunPreview()
 self.categoryID = R.CategoryTools:ResolveKey(self.categoryKey)
 if not self.categoryID then self.preview, self.message = nil, "Category Removed — Open Tools Again"; self:Refresh(); return end
 self.query:ClearFocus(); self.mode, self.page = "preview", 1
 local entries, scope = self:Scope()
 self.preview, self.message = R.CategoryTools:Preview(self.categoryID, self.query:GetText(), entries, scope, self.host)
 self.previewKey = self.preview and self.categoryKey
 self:Refresh()
end
function U:SaveQuery()
 if not self.preview then return false end
 if self.previewKey ~= self.categoryKey or not R.CategoryTools:ResolveKey(self.categoryKey) then self.preview = nil; self.message = "Category Changed — Preview Again"; self:Refresh(); return false end
 local ok, why = R.CategoryTools:ApplyPreview(self.preview.token, self.query:GetText())
 self.preview = nil; self.message = ok and "Query Saved" or why; self:Refresh(); return ok
end
function U:PinAction(action)
	self.categoryID = R.CategoryTools:ResolveKey(self.categoryKey)
	if not self.categoryID then self.message = "Category Removed — Open Tools Again"; self:Refresh(); return false end
 if not self.selected then self.message = "Select An Item First"; self:Refresh(); return false end
 local C, id = R.CategoryTools, self.selected.id
 local ok, why
 if action == "toggle" then
  if C:PinRank(self.categoryID, id) then ok, why = C:Unpin(self.categoryID, id) else ok, why = C:Pin(self.categoryID, id) end
 else ok, why = C:MovePin(self.categoryID, id, action) end
 self.message = ok and "Pin Preferences Saved" or why; self:Refresh(); return ok
end
function U:Create()
 if self.frame then return end
 local f = CreateFrame("Frame", "RummageCategoryToolsFrame", UIParent, R.API.Backdrop)
 self.frame = f; f:Hide(); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true)
 R:WatchGamepadSurface(f)
 f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", function() f:StartMoving() end); f:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
 table.insert(UISpecialFrames, "RummageCategoryToolsFrame")
 self.title = text(f, "Category Tools")
 self.close = button(f, "Close", function() f:Hide() end)
 self.explain = button(f, "Explain", function() U.mode, U.page, U.message = "explain", 1, nil; U:Refresh() end)
 self.previewButton = button(f, "Preview", function() U:RunPreview() end)
 self.save = button(f, "Save Query", function() U:SaveQuery() end)
 self.query = R.Widgets:EditBox(f, 200, 24); self.query:SetMaxLetters(512)
 self.query:SetScript("OnTextChanged", function() U.preview, U.message = nil, "Draft Changed — Preview Again"; if f:IsShown() then U:Refresh() end end)
 self.query:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
 self.query:SetScript("OnEnterPressed", function() U:RunPreview() end)
 R.Widgets:SetTooltip(self.query, "Category Query", function(self) return self:GetText() end)
 self.status = text(f, ""); self.status:SetWordWrap(true)
 self.pin = button(f, "Pin / Unpin", function() U:PinAction("toggle") end)
 self.up = button(f, "Move Up", function() U:PinAction(-1) end)
 self.down = button(f, "Move Down", function() U:PinAction(1) end)
 self.previous = button(f, "Previous", function() U.page = math.max(1, U.page - 1); U:Refresh() end)
 self.next = button(f, "Next", function() U.page = U.page + 1; U:Refresh() end)
 self.pageLabel = text(f, "")
 for i = 1, 8 do
  local row = CreateFrame("Button", nil, f); row.text, row.detail = text(row, ""), text(row, "")
  R.Widgets:SetTooltip(row, function(self) return self.text:GetText() end, function(self) return self.detail:GetText() end)
  row:SetScript("OnClick", function(self) U.selected = self.entry; U:Refresh() end); self.rows[i] = row
 end
 R:Listen("FONT_SIZE_CHANGED", function() if f:IsShown() then U:Refresh() end end)
 R:Listen("DATA_CHANGED", function() U.preview = nil; U.message = "Inventory Changed — Preview Again"; if f:IsShown() then U:Refresh() end end)
end
function U:Refresh()
 if not self.frame then return end
 self.categoryID = R.CategoryTools:ResolveKey(self.categoryKey)
 local font = R.settings.fontSize or 12
 local line, control, gap = math.ceil(font * 1.25) + 2, math.max(24, font + 12), 6
 local width, height = math.min(UIParent:GetWidth() - 16, math.max(600, font * 26)), math.min(UIParent:GetHeight() - 16, 650)
 local rowY = 20 + line + control * 2 + line * 2 + gap * 3 + 8
 local rowH, footerH = line * 2 + 8, control * 2 + gap * 3
 self.pageSize = math.max(1, math.min(8, math.floor((height - rowY - footerH) / rowH)))
 height = math.min(UIParent:GetHeight() - 16, math.max(rowY + rowH + footerH, height))
 self.frame:SetSize(width, height); R.Widgets:Backdrop(self.frame, "main")
 local function size(b, x, y, w) place(b, x, y, w, control); b.text:SetSize(math.max(1, w - 10), line) end
 place(self.title, 12, 12, width - 130, line); size(self.close, width - 108, 10, 96)
 local y, third = 20 + line, (width - 24 - gap * 2) / 3
 size(self.explain, 12, y, third); size(self.previewButton, 12 + third + gap, y, third); size(self.save, 12 + (third + gap) * 2, y, third)
 place(self.query, 12, y + control + gap, width - 24, control)
 place(self.status, 12, y + control * 2 + gap * 2, width - 24, line * 2 + 6)
 local records, scope = {}, select(2, self:Scope())
 local category = R.Categories:Get(self.categoryID); local custom = category and category.custom ~= nil
 self.title:SetText("Category Tools: " .. (category and category.name or "Unavailable"))
 self.query:SetEnabled(custom); self.save:SetDisabledLook(not self.preview or not custom)
 self.previewButton:SetDisabledLook(not custom)
 if self.mode == "preview" and self.preview then
  for _, kind in ipairs({ "added", "removed", "kept" }) do for _, e in ipairs(self.preview[kind]) do records[#records + 1] = { entry = e, label = e.name or e.link or tostring(e.id), detail = ({ added = "Added", removed = "Removed", kept = "Unchanged" })[kind] } end end
  self.status:SetText(self.preview.scope .. " | Added " .. #self.preview.added .. " / Removed " .. #self.preview.removed .. " / Unchanged " .. #self.preview.kept)
 else
  for _, e in ipairs(self:Scope()) do
   local result, why = R.CategoryTools:Explain(self.categoryID, e)
   local copy = { id = e.id, link = e.link, name = e.name, count = e.count }
   records[#records + 1] = { entry = copy, label = e.name or e.link or tostring(e.id), detail = result and (result.source .. " | " .. result.reason .. (result.pinRank and (" | Pin " .. result.pinRank) or "")) or why }
  end
  self.status:SetText(self.message or (scope .. (self.selected and (" | Selected: " .. (self.selected.name or self.selected.link or tostring(self.selected.id)) .. " | Pin " .. tostring(R.CategoryTools:PinRank(self.categoryID, self.selected.id) or "None")) or " | Select An Item To Explain Or Set Pin Order")))
 end
 local pages = math.max(1, math.ceil(#records / self.pageSize)); self.page = math.max(1, math.min(pages, self.page))
 for i, row in ipairs(self.rows) do
  local record = i <= self.pageSize and records[(self.page - 1) * self.pageSize + i]
  row.entry = record and record.entry; row:SetShown(record ~= nil)
  place(row, 12, rowY + (i - 1) * rowH, width - 24, rowH)
  place(row.text, 0, 0, width - 24, line); place(row.detail, 0, line + 4, width - 24, line)
  row.text:SetText(record and ((self.selected and self.selected.id == record.entry.id and "> " or "") .. record.label) or ""); row.detail:SetText(record and record.detail or "")
 end
 local bottom = height - control * 2 - gap * 2
 size(self.pin, 12, bottom, third); size(self.up, 12 + third + gap, bottom, third); size(self.down, 12 + (third + gap) * 2, bottom, third)
 size(self.previous, 12, height - control - gap, 110); size(self.next, width - 122, height - control - gap, 110)
 place(self.pageLabel, 128, height - control - gap, width - 256, line); self.pageLabel:SetText("Page " .. self.page .. " / " .. pages)
 self.previous:SetDisabledLook(self.page <= 1); self.next:SetDisabledLook(self.page >= pages)
end
function U:Show(host, categoryID, entry)
 self:Create(); self.host, self.categoryID, self.selected = host, categoryID or host.category, entry and { id = entry.id, link = entry.link, name = entry.name }
 self.categoryKey = R.CategoryTools:Key(self.categoryID)
 self.mode, self.page, self.preview, self.message = "explain", 1, nil, nil
 local category = R.Categories:Get(self.categoryID); local def = category and category.custom and R.db.categories[category.custom]
 self.query:SetText(def and def.query or ""); self.frame:ClearAllPoints(); self.frame:SetPoint("CENTER"); self.frame:Show(); self:Refresh()
end
