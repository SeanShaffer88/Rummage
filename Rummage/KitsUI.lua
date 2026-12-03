-- Rummage: native kit configuration editor and explicit merge confirmation.
-- Copyright (C) 2026 Malikor. GPLv3 or later.
local _, ns = ...
local R, U = ns.R, { rows = {}, page = 1, kind = "Custom", replace = false, overwrite = false }
R.KitsUI = U
local function place(f, x, y, w, h) f:ClearAllPoints(); f:SetPoint("TOPLEFT", x, -y); f:SetSize(w, h) end
local function text(parent, value) local f = R.Widgets:Text(parent, "normal"); f:SetText(value or ""); f:SetWordWrap(false); f:SetJustifyH("LEFT"); return f end
local function button(parent, label, fn) local b = R.Widgets:Button(parent, label, 100, 24, fn); R.Widgets:SetTooltip(b, label); return b end
function U:Load(name)
 local kit = R.db.kits[name]; if not kit then return end
 self.name:SetText(name); self.kind = kit.kind; self.selected = name; self.preview, self.message, self.page = nil, nil, 1; self:Refresh()
end
function U:Choose(anchor)
 local items, names = {}, {}; for name in pairs(R.db.kits) do names[#names + 1] = name end; table.sort(names)
 for _, name in ipairs(names) do items[#items + 1] = { text = name, checked = self.selected == name, func = function() U:Load(name) end } end
 if #items == 0 then items[1] = { text = "No Kits — Save Current To Create One", disabled = true } end
 R.Widgets:Menu(anchor, items)
end
function U:SaveCurrent()
 local ok, why = R.Kits:SaveCurrent(self.name:GetText(), self.kind, self.overwrite)
 self.message = ok and "Current Account-Wide Quantities Saved" or why
 if ok then self.selected = self.name:GetText():match("^%s*(.-)%s*$") end; self.preview = nil; self:Refresh(); return ok
end
function U:EditEntry()
 local kit = self.selected and R.db.kits[self.selected]; if not kit then self.message = "Choose A Saved Kit First"; self:Refresh(); return false end
 local id, keep, target = tonumber(self.itemID:GetText()), tonumber(self.keep:GetText()), tonumber(self.target:GetText())
 if not id or id ~= math.floor(id) or id < 1 or id > 2147483647 or not keep or not target or keep ~= keep or target ~= target
  or keep < 0 or target < 0 or keep > 1000000 or target > 1000000 or keep ~= math.floor(keep) or target ~= math.floor(target) then self.message = "Use Whole ID / Keep / Target Quantities (0 Removes)"; self:Refresh(); return false end
 local a, b = R.DeepCopy(kit.keep), R.DeepCopy(kit.targets); a[id], b[id] = keep > 0 and keep or nil, target > 0 and target or nil
 local ok, why = R.Kits:Save(kit.name, kit.kind, a, b, true, kit.description)
 self.preview = nil; self.message = ok and "Saved Kit Entry; Current Quantities Unchanged" or why; self:Refresh(); return ok
end
function U:RunPreview()
 self.preview, self.message = R.Kits:Preview(self.selected, self.replace); self.page = 1; self:Refresh()
end
function U:ConfirmApply()
 if self.preview then StaticPopup_Show("RUMMAGE_APPLY_KIT", self.preview.name, nil, self.preview.token) end
end
function U:ConfirmDelete()
 local kit = self.selected and R.db.kits[self.selected]
 if kit then StaticPopup_Show("RUMMAGE_DELETE_KIT", kit.name, nil, { name = kit.name, identity = kit }) end
end
function U:Create()
 if self.frame then return end
 local f = CreateFrame("Frame", "RummageKitsFrame", UIParent, R.API.Backdrop); self.frame = f; f:Hide(); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true)
 table.insert(UISpecialFrames, "RummageKitsFrame")
 R:WatchGamepadSurface(f)
 self.title, self.status = text(f, "Account-Wide Kits"), text(f, ""); self.status:SetWordWrap(true)
 self.close = button(f, "Close", function() f:Hide() end)
 local function edit(label)
  local e = R.Widgets:EditBox(f, 100, 24); R.Widgets:SetTooltip(e, label); e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end); return e
 end
 self.name, self.itemID, self.keep, self.target = edit("Kit Name"), edit("Item ID"), edit("Keep Quantity (0 Removes)"), edit("Restock Target (0 Removes)")
 self.itemID.label, self.keep.label, self.target.label = text(f, "Item ID"), text(f, "Keep"), text(f, "Target")
 self.name:SetScript("OnTextChanged", function() U.preview = nil; if U.selected ~= U.name:GetText():match("^%s*(.-)%s*$") then U.selected = nil end; if f:IsShown() then U:Refresh() end end)
 self.name:SetMaxLetters(64); self.itemID:SetText(""); self.keep:SetText("0"); self.target:SetText("0")
 self.kindButton = button(f, "Kind: Custom", function(b)
  local menu = {}; for _, kind in ipairs({ "Role", "Profession", "Custom" }) do menu[#menu + 1] = { text = kind, func = function() U.kind = kind; U.preview = nil; U:Refresh() end } end; R.Widgets:Menu(b, menu)
 end)
 self.choose = button(f, "Choose Kit", function(b) U:Choose(b) end)
 self.save = button(f, "Save Current", function() U:SaveCurrent() end)
 self.overwriteButton = button(f, "Overwrite: Off", function() U.overwrite = not U.overwrite; U:Refresh() end)
 self.previewButton = button(f, "Preview Merge", function() U:RunPreview() end)
 self.replaceButton = button(f, "Replace: Off", function() U.replace = not U.replace; U.preview = nil; U:Refresh() end)
 self.apply = button(f, "Apply Kit", function() U:ConfirmApply() end)
 self.edit = button(f, "Save Entry", function() U:EditEntry() end)
 self.delete = button(f, "Delete Kit", function() U:ConfirmDelete() end)
 self.previous = button(f, "Previous", function() U.page = math.max(1, U.page - 1); U:Refresh() end)
 self.next = button(f, "Next", function() U.page = U.page + 1; U:Refresh() end)
 for i = 1, 6 do local row = CreateFrame("Button", nil, f); row.text, row.detail = text(row, ""), text(row, "")
  R.Widgets:SetTooltip(row, function(self) return self.text:GetText() end, function(self) return self.detail:GetText() end)
  row:SetScript("OnClick", function(self)
   if self.record then local kit = U.selected and R.db.kits[U.selected]; U.itemID:SetText(tostring(self.record.itemID)); U.keep:SetText(tostring(kit and kit.keep[self.record.itemID] or 0)); U.target:SetText(tostring(kit and kit.targets[self.record.itemID] or 0)) end
  end); self.rows[i] = row
 end
 StaticPopupDialogs.RUMMAGE_APPLY_KIT = { text = "Apply kit %s to account-wide Keep and Restock configuration? Bank withdrawals require a separate preview.", button1 = "Apply", button2 = CANCEL,
  OnAccept = function(_, token) local ok, why = R.Kits:Apply(token); U.preview = nil; U.message = ok and "Configuration Applied — Preview Restock Separately" or why; U:Refresh() end, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
 StaticPopupDialogs.RUMMAGE_DELETE_KIT = { text = "Delete kit %s? Current quantities stay unchanged.", button1 = "Delete", button2 = CANCEL,
  OnAccept = function(_, data) if data and R.db.kits[data.name] == data.identity then R.Kits:Delete(data.name); U.selected, U.preview = nil, nil; U.message = "Kit Deleted"; U:Refresh() end end, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
 R:Listen("KITS_CHANGED", function() U.preview = nil; if f:IsShown() then U:Refresh() end end)
 R:Listen("FONT_SIZE_CHANGED", function() if f:IsShown() then U:Refresh() end end)
end
function U:Refresh()
 if not self.frame then return end
 local font = R.settings.fontSize or 12; local line, control, gap = math.ceil(font * 1.25) + 2, math.max(24, font + 12), 6
 local width, height = math.min(UIParent:GetWidth() - 16, math.max(600, font * 26)), math.min(UIParent:GetHeight() - 16, 650)
 local rowY, rowH = 24 + line + control * 4 + gap * 4 + line * 3, line * 2 + 8
 self.pageSize = math.max(1, math.min(6, math.floor((height - rowY - control - 18) / rowH)))
 self.frame:SetSize(width, height); R.Widgets:Backdrop(self.frame, "main")
 local third = (width - 24 - gap * 2) / 3
 local function size(b, x, y, w) place(b, x, y, w, control); if b.text then b.text:SetSize(math.max(1, w - 10), line) end end
 place(self.title, 12, 12, width - 130, line); size(self.close, width - 108, 10, 96)
 local y = 20 + line
 for i, fields in ipairs({ { self.name, self.kindButton, self.choose }, { self.save, self.overwriteButton, self.previewButton }, { self.replaceButton, self.apply, self.edit }, { self.itemID, self.keep, self.target } }) do
  for j, field in ipairs(fields) do
   local top = y + (i - 1) * (control + gap)
   if i == 4 then place(field.label, 12 + (j - 1) * (third + gap), top, third, line); top = top + line + 4 end
   size(field, 12 + (j - 1) * (third + gap), top, third)
  end
 end
 place(self.status, 12, y + control * 4 + gap * 4 + line + 4, width - 24, line * 2)
 self.kindButton:SetLabel("Kind: " .. self.kind); self.overwriteButton:SetLabel("Overwrite: " .. (self.overwrite and "On" or "Off")); self.replaceButton:SetLabel("Replace: " .. (self.replace and "On" or "Off"))
 self.apply:SetDisabledLook(not self.preview)
 local records = self.preview and self.preview.rows or {}
 if not self.preview and self.selected and R.db.kits[self.selected] then
  local kit, ids = R.db.kits[self.selected], {}; for id in pairs(kit.keep) do ids[id] = true end; for id in pairs(kit.targets) do ids[id] = true end
  local sorted = {}; for id in pairs(ids) do sorted[#sorted + 1] = id end; table.sort(sorted)
  for _, id in ipairs(sorted) do records[#records + 1] = { itemID = id, label = "Item " .. id, detail = "Keep " .. (kit.keep[id] or 0) .. " | Restock " .. (kit.targets[id] or 0) } end
 end
 self.status:SetText(self.message or ((self.selected or "Save Current To Create A Kit") .. " | Account-Wide Configuration Only; No Withdrawals"))
 local pages = math.max(1, math.ceil(#records / self.pageSize)); self.page = math.max(1, math.min(pages, self.page))
 for i, row in ipairs(self.rows) do local record = i <= self.pageSize and records[(self.page - 1) * self.pageSize + i]; row.record = record; row:SetShown(record ~= nil)
  place(row, 12, rowY + (i - 1) * rowH, width - 24, rowH); place(row.text, 0, 0, width - 24, line); place(row.detail, 0, line + 4, width - 24, line)
  row.text:SetText(record and record.label or ""); row.detail:SetText(record and record.detail or "")
 end
 size(self.previous, 12, height - control - 8, third); size(self.delete, 12 + third + gap, height - control - 8, third); size(self.next, 12 + (third + gap) * 2, height - control - 8, third)
 self.previous:SetDisabledLook(self.page <= 1); self.next:SetDisabledLook(self.page >= pages)
end
function U:Show() self:Create(); self.frame:ClearAllPoints(); self.frame:SetPoint("CENTER"); self.frame:Show(); self:Refresh() end
