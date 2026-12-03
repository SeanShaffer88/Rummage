-- Rummage: category membership explanations, private edit consent and ordered pins.
-- Copyright (C) 2026 Malikor. GPLv3 or later.
local _, ns = ...
local R, C = ns.R, {}
R.CategoryTools = C
C.revision = 0
R:Listen("DATA_CHANGED", function() C.revision = C.revision + 1 end)
local tokens = setmetatable({}, { __mode = "k" })
local function integer(v, high) return type(v) == "number" and v == v and v >= 1 and v <= high and v == math.floor(v) end
local function keyValid(key)
 if type(key) ~= "string" or #key > 128 or key:find("[%z\1-\31]") then return false end
 if key:match("^plugin:.+") then return true end
 local uid = tonumber(key:match("^custom:(%d+)$")); if integer(uid, 2147483646) then return true end
 for _, category in ipairs(R.Categories.builtin) do if category.id == key then return true end end
 return false
end
C.ValidPinKey = function(_, key) return keyValid(key) end
function C:SanitizePins(value)
 local out, keys = {}, {}
 for key in pairs(type(value) == "table" and value or {}) do if keyValid(key) then keys[#keys + 1] = key end end
 table.sort(keys)
 for i = 1, math.min(100, #keys) do
  local key, list, seen = keys[i], {}, {}
  if type(value[key]) == "table" then
   for _, id in ipairs(value[key]) do if integer(id, 2147483647) and not seen[id] and #list < 100 then list[#list + 1] = id; seen[id] = true end end
  end
  if #list > 0 then out[key] = list end
 end
 return out
end
function C:EnsureUIDs(db)
 local used, highest = {}, integer(db.categorySequence, 2147483646) and db.categorySequence or 0
 local function scanPins(settings)
  for key in pairs(type(settings) == "table" and type(settings.categoryPins) == "table" and settings.categoryPins or {}) do
   local n = type(key) == "string" and tonumber(key:match("^custom:(%d+)$"))
   if integer(n, 2147483646) then highest = math.max(highest, n) end
  end
 end
 scanPins(db.settings)
 for _, settings in pairs(db.profiles or {}) do scanPins(settings) end
 for _, def in ipairs(db.categories) do if integer(def.uid, 2147483646) then highest = math.max(highest, def.uid) end end
 for _, def in ipairs(db.categories) do
  if not integer(def.uid, 2147483646) or used[def.uid] then
   if highest >= 2147483646 then return false, "Category Identity Capacity Exhausted" end
   highest = highest + 1; def.uid = highest
  end
  used[def.uid] = true
 end
 db.categorySequence = highest
 return true
end
function C:Key(categoryID)
 local category = R.Categories:Get(categoryID)
 if not category then return nil end
 if category.custom then
  local def = R.db.categories[category.custom]
  return def and def.uid and ("custom:" .. def.uid)
 end
 return category.id
end
function C:ResolveKey(key)
 for _, category in ipairs(R.Categories:List()) do if self:Key(category.id) == key then return category.id end end
end
function C:PinRanks(categoryID)
 local key, ranks = self:Key(categoryID), {}
 for i, id in ipairs(key and R.settings.categoryPins[key] or {}) do ranks[id] = i end
 return ranks
end
function C:PinRank(categoryID, id) return self:PinRanks(categoryID)[id] end
local function changed() R:Fire("CATEGORY_TOOLS_CHANGED"); R:RequestRefresh() end
function C:Pin(categoryID, id)
 local key = self:Key(categoryID)
 if not key or not integer(id, 2147483647) then return false, "Invalid Category Or Item" end
 local list = R.settings.categoryPins[key]
 if not list then
  local n = 0; for _ in pairs(R.settings.categoryPins) do n = n + 1 end
  if n >= 100 then return false, "Pin Categories Are Full" end
  list = {}; R.settings.categoryPins[key] = list
 end
 for _, old in ipairs(list) do if old == id then return true end end
 if #list >= 100 then return false, "Category Pins Are Full" end
 list[#list + 1] = id; changed(); return true
end
function C:Unpin(categoryID, id)
 local key = self:Key(categoryID); local list = key and R.settings.categoryPins[key]
 if not integer(id, 2147483647) or not list then return false, "Item Is Not Pinned" end
 for i, old in ipairs(list) do if old == id then table.remove(list, i); if #list == 0 then R.settings.categoryPins[key] = nil end; changed(); return true end end
 return false, "Item Is Not Pinned"
end
function C:MovePin(categoryID, id, delta)
 if delta ~= -1 and delta ~= 1 then return false, "Move One Position" end
 local key = self:Key(categoryID); local list = key and R.settings.categoryPins[key]
 local rank = list and self:PinRank(categoryID, id)
 if not rank or not list[rank + delta] then return false, "Pin Is At The Edge Or Missing" end
 list[rank], list[rank + delta] = list[rank + delta], list[rank]; changed(); return true
end
function C:Comparator(categoryID, fallback)
 local ranks = self:PinRanks(categoryID)
 return function(a, b)
  local ar, br = ranks[a.id] or math.huge, ranks[b.id] or math.huge
  if ar ~= br then return ar < br end
  return fallback(a, b)
 end
end
local function customMatch(def, query, entry)
 if def.items and entry.id and def.items[entry.id] then return true end
 if query == "" and def.items and next(def.items) then return false end
 return R.Search:Matches(query, entry)
end
function C:Explain(categoryID, entry)
 local category = R.Categories:Get(categoryID)
 if not category or type(entry) ~= "table" then return nil, "Choose A Category And Item" end
 local ok, matched = pcall(category.filter, R.DeepCopy(entry))
 local def = category.custom and R.db.categories[category.custom]
 local rank = self:PinRank(categoryID, entry.id)
 local result = { matched = ok and matched and true or false, pinned = rank ~= nil, pinRank = rank,
  unknown = not ok or (entry.info == nil and categoryID ~= "all" and categoryID ~= "fav" and categoryID ~= "new" and categoryID ~= "junk"), source = category.plugin and "Plugin Predicate" or "Built-In Rule" }
 if def then
  result.query = def.query; result.explicit = def.items and def.items[entry.id] == true or false
  if result.explicit or def.query == "" then result.unknown = not ok end
  result.source = result.explicit and "Explicit Assignment" or (def.query == "" and (def.items and next(def.items) and "Manual Assignments Only" or "Empty Filter Matches All") or "Search Query")
 end
 result.reason = not ok and "Predicate Unavailable" or (result.unknown and "Item Metadata Unknown" or (result.matched and "Matches This Category" or "Does Not Match This Category"))
 return result
end
local function validQuery(query)
 if type(query) ~= "string" or #query > 512 then return false, "Query Must Be At Most 512 Bytes" end
 if query:match("^%s*$") then return true end
 local depth, quote, unary = 0, nil, 0
 for c in query:gmatch(".") do
  if c == '"' then quote = not quote
  elseif not quote then
   if c == "(" then depth = depth + 1; unary = 0 elseif c == ")" then depth = depth - 1; unary = 0
   elseif c == "!" then unary = unary + 1 elseif c:match("%S") then unary = 0 end
   if depth > 16 or unary > 16 then return false, "Query Nesting Limit Is 16" end
   if depth < 0 then return false, "Unbalanced Query Group" end
  end
 end
 if quote or depth ~= 0 then return false, "Unclosed Query Quote Or Group" end
 return R.Search:ValidateQuery(query)
end
C.ValidateQuery = function(_, query) return validQuery(query) end
local function equal(a, b)
 if type(a) ~= type(b) then return false end
 if type(a) ~= "table" then return a == b end
 for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
 for k in pairs(b) do if a[k] == nil then return false end end
 return true
end
local function summary(e) return { id = e.id, link = e.link, name = e.name, count = e.count, bag = e.bag, slot = e.slot, owner = e.owner } end
local previewOwner = {}
local function captureHost(host)
 if host.searchAllActive then return host:BuildAllChars(host.view) end
 local char = host:Char()
 local entries = R.Items:Build(char, host.view, previewOwner)
 for _, entry in ipairs(entries) do R.Items:Prepare(entry, char, char == R.Data.me, host:Interactive()) end
 return entries
end
function C:Preview(categoryID, draft, entries, scope, host)
 local category = R.Categories:Get(categoryID); local def = category and category.custom and R.db.categories[category.custom]
 if not def then return nil, "Only Custom Categories Have Editable Queries" end
 local valid, why = validQuery(draft); if not valid then return nil, why or "Invalid Query" end
 if host then entries = captureHost(host) end
 local result = { added = {}, removed = {}, kept = {}, scope = scope or "Provided Inventory", query = draft, categoryID = categoryID }
 for _, e in ipairs(entries or {}) do
  local ok, before = pcall(category.filter, R.DeepCopy(e))
  local nextOK, after = pcall(customMatch, def, draft, R.DeepCopy(e))
  if not ok or not nextOK then return nil, "Category Predicate Unavailable" end
  local target = before and (after and result.kept or result.removed) or (after and result.added)
  if target then target[#target + 1] = summary(e) end
 end
 local token = {}
 tokens[token] = { def = def, snapshot = R.DeepCopy(def), index = category.custom, query = draft, host = host, revision = C.revision,
  hostChar = host and host:Char(), hostView = host and host.view, hostAll = host and host.searchAllActive, result = R.DeepCopy(result) }
 result.token = token
 return result
end
function C:ApplyPreview(token, draft)
 local consent = tokens[token]
 if not consent then return false, "Preview Again" end
 tokens[token] = nil
 if consent.revision ~= self.revision then return false, "Inventory Changed; Preview Again" end
 if R.db.categories[consent.index] ~= consent.def or not equal(consent.snapshot, consent.def) or (draft ~= nil and draft ~= consent.query) then return false, "Category Or Draft Changed; Preview Again" end
 local host = consent.host
 if host then
  if host:Char() ~= consent.hostChar or host.view ~= consent.hostView or host.searchAllActive ~= consent.hostAll then return false, "Inventory Scope Changed; Preview Again" end
  host:Refresh()
  local current, why = self:Preview(consent.result.categoryID, consent.query, host.allEntries, consent.result.scope, host)
  if not current then return false, why end
  tokens[current.token] = nil
  for _, key in ipairs({ "added", "removed", "kept" }) do if not equal(current[key], consent.result[key]) then return false, "Inventory Changed; Preview Again" end end
 end
 consent.def.query = consent.query; R.Search:ClearCache(); changed(); return true
end
function C:DiscardPreview(token) tokens[token] = nil end
