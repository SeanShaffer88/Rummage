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
function U:InvalidateDraft()
 if self.preview then R.CategoryTools:DiscardPreview(self.preview.token) end
 self.preview = nil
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
local builderFields = { { "name", "Name Contains" }, { "quality", "Quality" }, { "type", "Type Contains" }, { "ilvl", "Item Level" }, { "set", "Equipment Set Contains" } }
function U:ChooseBuilderField(anchor)
 local menu = {}
 for _, definition in ipairs(builderFields) do local key, label = definition[1], definition[2]
  menu[#menu + 1] = { text = label, checked = U.builderField == key, func = function() U:InvalidateDraft(); U.builderField, U.builderOperator = key, (key == "quality" or key == "ilvl") and "=" or ":"; U:Refresh() end }
 end
 R.Widgets:Menu(anchor, menu)
end
function U:ChooseBuilderOperator(anchor)
 local menu = {}
 local operators = (self.builderField == "quality" or self.builderField == "ilvl") and { "=", ">=", "<=" } or { ":" }
 if self.builderField == "ilvl" then operators[#operators + 1], operators[#operators + 2] = ">", "<" end
 for _, op in ipairs(operators) do menu[#menu + 1] = { text = op == ":" and "Contains" or op, func = function() U:InvalidateDraft(); U.builderOperator = op; U:Refresh() end } end
 R.Widgets:Menu(anchor, menu)
end
function U:SaveClause()
 self:InvalidateDraft()
 local clauses = R.DeepCopy(self.builderClauses or {})
 local index = self.builderSelection or #clauses + 1
 clauses[index] = { field = self.builderField or "name", operator = self.builderOperator or ":", value = self.builderValue:GetText() }
 local query, why = R.Search:BuildQuery(clauses)
 if not query then self.message = why; self:Refresh(); return false end
 self.builderClauses, self.builderSelection, self.message = clauses, index, "Clause Saved — Text Draft Unchanged Until Generate"
 self:Refresh(); return true
end
function U:RemoveClause()
 self:InvalidateDraft()
 if not self.builderSelection then return false end
 table.remove(self.builderClauses, self.builderSelection); self.builderSelection = nil
 self.message = "Clause Removed — Text Draft Unchanged Until Generate"; self:Refresh(); return true
end
function U:GenerateQuery()
 self:InvalidateDraft()
 local query, why = R.Search:BuildQuery(self.builderClauses or {})
 if not query then self.message = why; self:Refresh(); return false end
 self.query:SetText(query); self.message = "Generated Draft — Preview Before Saving"; self:Refresh(); return true
end
function U:NewClause()
 self:InvalidateDraft(); self.builderSelection, self.builderField, self.builderOperator = nil, "name", ":"
 self.builderValue:SetText(""); self.message = "New Clause — Add Without Replacing Existing Clauses"; self:Refresh()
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
 self.builder = button(f, "Query Builder", function() U:InvalidateDraft(); U.mode, U.page, U.message = "builder", 1, "Text Mode Retained — Generate Explicitly Replaces The Draft"; U:Refresh() end)
 self.query = R.Widgets:EditBox(f, 200, 24); self.query:SetMaxLetters(512)
 self.query:SetScript("OnTextChanged", function() U:InvalidateDraft(); U.message = "Draft Changed — Preview Again"; if f:IsShown() then U:Refresh() end end)
 self.query:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
 self.query:SetScript("OnEnterPressed", function() U:RunPreview() end)
 R.Widgets:SetTooltip(self.query, "Category Query", function(self) return self:GetText() end)
 self.status = text(f, ""); self.status:SetWordWrap(true)
 self.pin = button(f, "Pin / Unpin", function() if U.mode == "builder" then U:NewClause() else U:PinAction("toggle") end end)
 self.up = button(f, "Move Up", function() U:PinAction(-1) end)
 self.down = button(f, "Move Down", function() U:PinAction(1) end)
 self.previous = button(f, "Previous", function() U.page = math.max(1, U.page - 1); U:Refresh() end)
 self.next = button(f, "Next", function() U.page = U.page + 1; U:Refresh() end)
 self.pageLabel = text(f, "")
 self.builderField, self.builderOperator, self.builderClauses = "name", ":", {}
 self.fieldButton = button(f, "Name Contains", function(b) U:ChooseBuilderField(b) end)
 self.operatorButton = button(f, "Contains", function(b) U:ChooseBuilderOperator(b) end)
 self.builderValue = R.Widgets:EditBox(f, 100, 24); self.builderValue:SetMaxLetters(128)
 self.builderValue:SetScript("OnTextChanged", function() U:InvalidateDraft(); if f:IsShown() then U:Refresh() end end)
 R.Widgets:SetTooltip(self.builderValue, "Clause Value", "Literal text; embedded quotes are not supported. Changes do not replace the text draft until Generate.")
 self.clauseSave = button(f, "Add / Update", function() U:SaveClause() end)
 self.clauseRemove = button(f, "Remove Clause", function() U:RemoveClause() end)
 self.generate = button(f, "Generate Query", function() U:GenerateQuery() end)
 for i = 1, 8 do
  local row = CreateFrame("Button", nil, f); row.text, row.detail = text(row, ""), text(row, "")
  R.Widgets:SetTooltip(row, function(self) return self.text:GetText() end, function(self) return self.detail:GetText() end)
  row:SetScript("OnClick", function(self)
   if U.mode == "builder" and self.clauseIndex then
    U.builderSelection = self.clauseIndex; local clause = U.builderClauses[self.clauseIndex]
    U.builderField, U.builderOperator = clause.field, clause.operator; U.builderValue:SetText(tostring(clause.value))
   else U.selected = self.entry end
   U:Refresh()
  end); self.rows[i] = row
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
 local builderY = rowY
 if self.mode == "builder" then rowY = rowY + 2 * (control + gap) end
 local rowH, footerH = line * 2 + 8, control * 2 + gap * 3
 self.pageSize = math.max(1, math.min(8, math.floor((height - rowY - footerH) / rowH)))
 height = math.min(UIParent:GetHeight() - 16, math.max(rowY + rowH + footerH, height))
 self.frame:SetSize(width, height); R.Widgets:Backdrop(self.frame, "main")
 local function size(b, x, y, w) place(b, x, y, w, control); b.text:SetSize(math.max(1, w - 10), line) end
 place(self.title, 12, 12, width - 130, line); size(self.close, width - 108, 10, 96)
 local y, third = 20 + line, (width - 24 - gap * 2) / 3
 local quarter = (width - 24 - gap * 3) / 4
 for i, b in ipairs({ self.explain, self.previewButton, self.save, self.builder }) do size(b, 12 + (i - 1) * (quarter + gap), y, quarter) end
 place(self.query, 12, y + control + gap, width - 24, control)
 place(self.status, 12, y + control * 2 + gap * 2, width - 24, line * 2 + 6)
 local records, scope = {}, select(2, self:Scope())
 local category = R.Categories:Get(self.categoryID); local custom = category and category.custom ~= nil
 self.title:SetText("Category Tools: " .. (category and category.name or "Unavailable"))
 self.query:SetEnabled(custom); self.save:SetDisabledLook(not self.preview or not custom)
 self.previewButton:SetDisabledLook(not custom)
 self.builder:SetDisabledLook(not custom)
 for i, controls in ipairs({ { self.fieldButton, self.operatorButton, self.builderValue }, { self.clauseSave, self.clauseRemove, self.generate } }) do
  for j, b in ipairs(controls) do b:SetShown(self.mode == "builder"); if b.text then size(b, 12 + (j - 1) * (third + gap), builderY + (i - 1) * (control + gap), third) else place(b, 12 + (j - 1) * (third + gap), builderY, third, control) end end
 end
 if self.mode == "builder" then
  self.clauseSave:SetLabel(self.builderSelection and "Update Clause" or "Add Clause")
  local fieldName = self.builderField; for _, field in ipairs(builderFields) do if field[1] == self.builderField then fieldName = field[2] end end
  self.fieldButton:SetLabel(fieldName); self.operatorButton:SetLabel(self.builderOperator == ":" and "Contains" or self.builderOperator)
  for i, clause in ipairs(self.builderClauses) do records[#records + 1] = { entry = { name = "Clause " .. i }, clauseIndex = i,
   label = (self.builderSelection == i and "> " or "") .. "Clause " .. i .. ": " .. clause.field,
   detail = clause.operator .. " " .. tostring(clause.value) } end
  self.status:SetText(self.message or "Text Draft Is Preserved Until Generate; Evaluation Uses Canonical Search")
 elseif self.mode == "preview" and self.preview then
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
  row.clauseIndex = record and record.clauseIndex
  place(row, 12, rowY + (i - 1) * rowH, width - 24, rowH)
  place(row.text, 0, 0, width - 24, line); place(row.detail, 0, line + 4, width - 24, line)
  row.text:SetText(record and ((self.selected and self.selected.id == record.entry.id and "> " or "") .. record.label) or ""); row.detail:SetText(record and record.detail or "")
 end
 local bottom = height - control * 2 - gap * 2
 self.pin:Show(); self.pin:SetLabel(self.mode == "builder" and "New Clause" or "Pin / Unpin"); self.up:SetShown(self.mode ~= "builder"); self.down:SetShown(self.mode ~= "builder")
 size(self.pin, 12, bottom, third); size(self.up, 12 + third + gap, bottom, third); size(self.down, 12 + (third + gap) * 2, bottom, third)
 size(self.previous, 12, height - control - gap, 110); size(self.next, width - 122, height - control - gap, 110)
 place(self.pageLabel, 128, height - control - gap, width - 256, line); self.pageLabel:SetText("Page " .. self.page .. " / " .. pages)
 self.previous:SetDisabledLook(self.page <= 1); self.next:SetDisabledLook(self.page >= pages)
end
function U:Show(host, categoryID, entry)
 self:Create(); self.host, self.categoryID, self.selected = host, categoryID or host.category, entry and { id = entry.id, link = entry.link, name = entry.name }
 self.categoryKey = R.CategoryTools:Key(self.categoryID)
 self.builderClauses, self.builderSelection = {}, nil
 self.mode, self.page, self.preview, self.message = "explain", 1, nil, nil
 local category = R.Categories:Get(self.categoryID); local def = category and category.custom and R.db.categories[category.custom]
 self.query:SetText(def and def.query or ""); self.frame:ClearAllPoints(); self.frame:SetPoint("CENTER"); self.frame:Show(); self:Refresh()
end
