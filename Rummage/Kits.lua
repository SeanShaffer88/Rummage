-- Rummage: named account-wide Keep and Restock configuration kits, never inventory actions.
-- Copyright (C) 2026 Malikor. GPLv3 or later.
local _, ns = ...
local R, K = ns.R, {}
R.Kits = K
local tokens = setmetatable({}, { __mode = "k" })
local kinds = { Role = true, Profession = true, Custom = true }
local function integer(v, high) return type(v) == "number" and v == v and v >= 1 and v <= high and v == math.floor(v) end
local function nameOf(value)
 if type(value) ~= "string" then return end
 local name = value:match("^%s*(.-)%s*$"); if name ~= "" and #name <= 64 and not name:find("[%z\1-\31]") then return name end
end
function K:ValidateMap(values)
 if type(values) ~= "table" then return nil, "Kit Quantities Must Be A Map" end
 local out, n = {}, 0
 for id, amount in pairs(values) do
  if not integer(id, 2147483647) or not integer(amount, 1000000) then return nil, "Invalid Kit Item Or Quantity" end
  n = n + 1; if n > 500 then return nil, "Kit Map Is Full (500 Items)" end; out[id] = amount
 end
 return out
end
local function definition(name, kind, keep, targets, description)
 name = nameOf(name)
 if not name or not kinds[kind] then return nil, "Choose A Kit Name And Kind" end
 if description ~= nil and (type(description) ~= "string" or #description > 256) then return nil, "Kit Description Is Too Long" end
 local a, why = K:ValidateMap(keep); if not a then return nil, why end
 local b; b, why = K:ValidateMap(targets); if not b then return nil, why end
 return { name = name, kind = kind, keep = a, targets = b, description = description or "" }
end
function K:Sanitize(value)
 local out, names = {}, {}
 for name in pairs(type(value) == "table" and value or {}) do if nameOf(name) then names[#names + 1] = name end end
 table.sort(names)
 for _, name in ipairs(names) do
  local d = value[name]
  local valid = type(d) == "table" and definition(name, d.kind, d.keep, d.targets, d.description)
  if valid and not out[valid.name] then out[valid.name] = valid end
  local n = 0; for _ in pairs(out) do n = n + 1 end; if n >= 32 then break end
 end
 return out
end
function K:Save(name, kind, keep, targets, overwrite, description)
 if overwrite ~= nil and type(overwrite) ~= "boolean" then return false, "Overwrite Must Be Explicitly True Or False" end
 local d, why = definition(name, kind, keep, targets, description); if not d then return false, why end
 if R.db.kits[d.name] and overwrite ~= true then return false, "Kit Exists — Explicit Overwrite Required" end
 local n = 0; for _ in pairs(R.db.kits) do n = n + 1 end
 if not R.db.kits[d.name] and n >= 32 then return false, "Kits Are Full (32)" end
 R.db.kits[d.name] = d; R:Fire("KITS_CHANGED"); return true
end
function K:SaveCurrent(name, kind, overwrite)
 return self:Save(name, kind, R.db.keepQuantities, R.db.restockTargets, overwrite)
end
function K:Delete(name)
 if not R.db.kits[name] then return false, "Kit Missing" end
 R.db.kits[name] = nil; R:Fire("KITS_CHANGED"); return true
end
local function equal(a, b)
 if type(a) ~= type(b) then return false end
 if type(a) ~= "table" then return a == b end
 for key, value in pairs(a) do if not equal(value, b[key]) then return false end end
 for key in pairs(b) do if a[key] == nil then return false end end
 return true
end
function K:Preview(name, replace)
 if replace ~= nil and type(replace) ~= "boolean" then return nil, "Replace Conflicts Must Be True Or False" end
 local kit = R.db.kits[name]; if not kit then return nil, "Choose A Kit" end
 local result = { name = name, replace = replace == true, rows = {}, keep = R.DeepCopy(R.db.keepQuantities), targets = R.DeepCopy(R.db.restockTargets) }
 for _, pair in ipairs({ { "Keep", "keep", R.db.keepQuantities }, { "Restock", "targets", R.db.restockTargets } }) do
  local ids = {}; for id in pairs(kit[pair[2]]) do ids[#ids + 1] = id end; table.sort(ids)
  for _, id in ipairs(ids) do
   local old, wanted = pair[3][id], kit[pair[2]][id]
   local proposed = (old == nil or result.replace) and wanted or old
   result[pair[2]][id] = proposed
   local state = old == nil and "Added" or (old == wanted and "Unchanged" or (result.replace and "Replace Conflict" or "Preserved Override"))
   result.rows[#result.rows + 1] = { itemID = id, label = pair[1] .. " | Item " .. id, detail = tostring(old or "Unset") .. " -> " .. proposed .. " | Kit " .. wanted .. " | " .. state }
  end
 end
 local valid, why = self:ValidateMap(result.keep); if not valid then return nil, why end
 valid, why = self:ValidateMap(result.targets); if not valid then return nil, why end
 for _, row in ipairs(result.rows) do
  if result.keep[row.itemID] and result.targets[row.itemID] and result.keep[row.itemID] > result.targets[row.itemID] then row.detail = row.detail .. " | Keep Exceeds Restock Target" end
 end
 local token = {}; tokens[token] = { name = name, kit = R.DeepCopy(kit), beforeKeep = R.DeepCopy(R.db.keepQuantities), beforeTargets = R.DeepCopy(R.db.restockTargets), result = R.DeepCopy(result), public = result }
 result.token = token; return result
end
function K:Apply(token)
 local consent = tokens[token]; if not consent then return false, "Preview Kit Again" end
 tokens[token] = nil
 if next(token) or R.Mover:Busy() or R.Restock.operation then return false, "Operation Busy Or Consent Changed" end
 local public = {}; for key, value in pairs(consent.public) do if key ~= "token" then public[key] = value end end
 if consent.public.token ~= token or not equal(public, consent.result) or not equal(R.db.kits[consent.name], consent.kit)
  or not equal(R.db.keepQuantities, consent.beforeKeep) or not equal(R.db.restockTargets, consent.beforeTargets) then return false, "Kit Or Quantities Changed — Preview Again" end
 local keep, why = self:ValidateMap(consent.result.keep); if not keep then return false, why end
 local targets; targets, why = self:ValidateMap(consent.result.targets); if not targets then return false, why end
 R.db.keepQuantities, R.db.restockTargets = keep, targets; R.Restock.latest = nil
 R.Junk:InvalidatePreviews()
 R:Fire("QUANTITIES_CHANGED")
 R:Fire("RESTOCK_CHANGED"); R:Fire("PLANNING_CHANGED"); R:Fire("KITS_CHANGED"); R:RequestRefresh(); return true
end
function K:ExportFields(out, escape)
 out[#out + 1] = "kits.present=1"
 local names = {}; for name in pairs(R.db.kits) do names[#names + 1] = name end; table.sort(names)
 for i, name in ipairs(names) do
  local d, prefix = R.db.kits[name], "kit" .. i .. "."
  for _, key in ipairs({ "name", "kind", "description" }) do out[#out + 1] = prefix .. key .. "=" .. escape(d[key]) end
  for _, key in ipairs({ "keep", "targets" }) do
   local ids, values = {}, {}; for id in pairs(d[key]) do ids[#ids + 1] = id end; table.sort(ids)
   for _, id in ipairs(ids) do values[#values + 1] = id .. ":" .. d[key][id] end
   out[#out + 1] = prefix .. key .. "=" .. table.concat(values, ",")
  end
 end
end
function K:ImportFields(values, unescape)
 local fields, present = {}, values["kits.present"] == "1"
 for path, value in pairs(values) do
  local index, key = path:match("^kit(%d+)%.(%a+)$")
  if index then
   index = tonumber(index); if not integer(index, 32) then return nil, "Too Many Kits" end
   fields[index] = fields[index] or {}; fields[index][key] = unescape(value); present = true
  end
 end
 if not present then return R.DeepCopy(R.db.kits) end
 local out = {}
 for _, d in pairs(fields) do
  for _, key in ipairs({ "keep", "targets" }) do
   local map = {}
   local raw = d[key] or ""
   if raw ~= "" and (raw:sub(1, 1) == "," or raw:sub(-1) == "," or raw:find(",,")) then return nil, "Invalid Kit Quantities" end
   for part in (raw .. ","):gmatch("(.-),") do
    if part ~= "" then
     local id, count = part:match("^(%d+):(%d+)$"); id, count = tonumber(id), tonumber(count)
     if not id or map[id] or not integer(id, 2147483647) or not integer(count, 1000000) then return nil, "Invalid Kit Quantities" end
     map[id] = count
    end
   end
   d[key] = map
  end
  local valid, why = definition(d.name, d.kind, d.keep, d.targets, d.description)
  if not valid or out[valid.name] then return nil, why or "Duplicate Kit Name" end
  out[valid.name] = valid
 end
 return out
end
