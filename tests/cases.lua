-- Rummage test cases. Each test builds a fresh fake client and loads every addon file.
local function test(name, fn) T.tests[#T.tests + 1] = { name = name, fn = fn } end

local function boot(setup)
  local env, ns = T.new_env()
  if setup then setup(env) end
  local ev
  for _, f in ipairs(env.__frames) do if f.events and f.events.ADDON_LOADED then ev = f end end
  assert(ev, "no event frame registered ADDON_LOADED")
  env.__ev = function(name, ...) ev.scripts.OnEvent(ev, name, ...) end
  env.__ev("ADDON_LOADED", "Rummage")
  env.__ev("PLAYER_LOGIN")
  env.__ev("PLAYER_ENTERING_WORLD")
  env.__settle(3)
  return env, ns.R
end

test("visual query serializer uses canonical AND fields and preserves literal operators without injection", function()
 local env, R = boot()
 local clauses = { { field = "name", value = "Linen Cloth" }, { field = "quality", operator = ">=", value = 2 }, { field = "type", value = "Trade Goods" }, { field = "ilvl", operator = ">", value = 40 }, { field = "set", value = "Tank" } }
 local query = assert(R.Search:BuildQuery(clauses)); assert(query == 'name:"Linen Cloth" q>=2 type:"Trade Goods" ilvl>40 set:"Tank"')
 R.Items.SetNames = function() return "tank" end
 local e = { id = 700, count = 1, lname = "linen cloth", quality = 3, info = { ilvl = 45, ltype = "trade goods", lsub = "cloth", lslot = "" } }
 assert(R.Search:Matches(query, e)); e.quality = 1; assert(not R.Search:Matches(query, e)); e.quality = 3
 local literal = '| ! (#junk) & q>=2'
 query = assert(R.Search:BuildQuery({ { field = "name", value = literal } })); e.lname = literal
 assert(R.Search:Matches(query, e)); e.lname = "anything"; assert(not R.Search:Matches(query, e), "literal syntax never becomes OR NOT or keyword")
 assert(not R.Search:Matches(assert(R.Search:BuildQuery({ { field = "ilvl", operator = ">=", value = 1 } })), { id = 1, lname = "unknown" }))
 local bad = {
  {}, { [1] = { field = "name", value = "x" }, [3] = { field = "name", value = "y" } },
  { { field = "name", value = 'bad"quote' } }, { { field = "name", value = "" } }, { { field = "name", operator = "!", value = "x" } },
  { { field = "quality", operator = "=", value = 8 } }, { { field = "quality", operator = ">", value = 2 } },
  { { field = "ilvl", operator = "=", value = math.huge } }, { { field = "ilvl", operator = "=", value = 1.5 } },
  { { field = "unknown", value = "x" } }, { { field = "name", value = "x", extra = true } },
 }
 for _, value in ipairs(bad) do assert(not R.Search:BuildQuery(value), "invalid clause accepted") end
 local long = {}; for i = 1, 8 do long[i] = { field = "name", value = string.rep("x", 128) } end; assert(not R.Search:BuildQuery(long))
 long[9] = { field = "name", value = "x" }; assert(not R.Search:BuildQuery(long))
end)

test("native visual query controls preserve arbitrary text until Generate then require fresh canonical preview", function()
 local env, R = boot(); R.Categories:AddCustom("Visual", '("Copper" | #trade) !#junk')
 env.__addItem(0, 1, 700, 1, { name = "Copper", quality = 2 }); R.Data:ScanInventory(); R.UI:Open(); env.__settle(2)
 R.CategoryUI:Show(R.UI, "custom1"); local U, original = R.CategoryUI, R.db.categories[1].query
 U.builder.scripts.OnClick(U.builder); assert(U.query:GetText() == original, "entering visual mode never guesses or replaces clauses")
 U.builderValue:SetText("Copper"); U.clauseSave.scripts.OnClick(U.clauseSave); assert(#U.builderClauses == 1 and U.query:GetText() == original)
 local menu; R.Widgets.Menu = function(_, _, items) menu = items end; U.fieldButton.scripts.OnClick(U.fieldButton); menu[2].func()
 U.pin.scripts.OnClick(U.pin); U.fieldButton.scripts.OnClick(U.fieldButton); menu[2].func()
 U.builderValue:SetText("2"); U.operatorButton.scripts.OnClick(U.operatorButton); menu[2].func(); U.clauseSave.scripts.OnClick(U.clauseSave)
 assert(#U.builderClauses == 2)
 U:RunPreview(); local old = U.preview.token; U.mode = "builder"; U.generate.scripts.OnClick(U.generate)
 assert(U.query:GetText() == 'name:"Copper" q>=2' and not U.preview and R.db.categories[1].query == original, U.query:GetText() .. " | " .. tostring(U.message) .. " | preview " .. tostring(U.preview ~= nil))
 assert(not R.CategoryTools:ApplyPreview(old, U.query:GetText()), "generation invalidates old draft consent")
 U:RunPreview(); old = U.preview.token; U.mode = "builder"; U.builderValue:SetText("3"); U.builderValue.scripts.OnTextChanged(U.builderValue)
 assert(not U.preview and not R.CategoryTools:ApplyPreview(old), "visual value edit revokes private consent without changing text draft")
 assert(U.query:GetText() == 'name:"Copper" q>=2')
 for _, font in ipairs({ 6, 12, 24 }) do R.settings.fontSize = font; R.Widgets:UpdateFonts(); env.UIParent:SetSize(640, 480); U:Refresh()
  assert(U.frame:GetWidth() <= 624 and U.frame:GetHeight() <= 464 and U.pageSize >= 1)
  local _, _, _, _, y = U.rows[1]:GetPoint(); local _, _, _, _, footerY = U.previous:GetPoint(); assert(-y + U.rows[1]:GetHeight() <= -footerY, "builder row never covers primary footer")
 end
 U.rows[1].scripts.OnClick(U.rows[1]); assert(U.builderSelection == 1); U.clauseRemove.scripts.OnClick(U.clauseRemove); assert(#U.builderClauses == 1)
 U:RunPreview(); assert(U.preview); U.save.scripts.OnClick(U.save); assert(R.db.categories[1].query == 'name:"Copper" q>=2')
 assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

local function padBoot()
 return boot(function(e) e.__pad = true; e.C_GamePad = { IsEnabled = function() return e.__pad end }; e.GetCurrentKeyBoardFocus = function() return e.__focus end end)
end
test("controller has one visible window owner and explicit native region category and action focus", function()
 local env, R = padBoot(); env.__addItem(0, 1, 700, 1, { name = "Copper" }); R.Data:ScanInventory(); R.UI:Open(); R.BankUI:Open(); R.GuildUI:Open(); env.__settle(3)
 local enabled = {}; for _, window in ipairs(R.UIList) do if window.frame.gamepad then enabled[#enabled + 1] = window end end
 assert(#enabled == 1 and enabled[1] == R.GuildUI, "only newest owner captures")
 enabled[1].frame.scripts.OnGamePadButtonDown(enabled[1].frame, "PADBACK"); assert(R.gamepadUI == R.UI, "one event advances exactly one owner")
 R.UI.btnPadFocus.scripts.OnClick(R.UI.btnPadFocus, "LeftButton"); assert(R.UI.padRegion == "Categories")
 assert(R.UI:HandlePadButton("PADDDOWN")); local chosen = R.UI:PadCategories()[R.UI.padIndex]; assert(R.UI:HandlePadButton("PAD1") and R.UI.category == chosen.id)
 assert(R.UI.btnPadFocus.text:GetText():find(chosen.name, 1, true), "visible active category label")
 R.settings.fontSize = 24; env.UIParent:SetSize(640, 480); R.UI:UpdatePadFocus()
 assert(env.GameTooltip:IsShown() and env.GameTooltip:GetText():find(chosen.name, 1, true), "controller exposes full category context automatically without mouse hover")
 R.UI.btnPadFocus.scripts.OnClick(R.UI.btnPadFocus, "LeftButton"); assert(R.UI.padRegion == "Actions")
 assert(R.UI:HandlePadButton("PAD1") and R.CategoryUI.frame:IsShown(), "first safe action opens Category Tools")
 R.CategoryUI.frame.scripts.OnGamePadButtonDown(R.CategoryUI.frame, "PAD2"); assert(not R.CategoryUI.frame:IsShown() and R.UI.frame.gamepad)
 R.settings.syncWindows = false -- keep the other windows open so the owner handoff is observable
 R.UI:Close(); assert(R.gamepadUI ~= R.UI and R.gamepadUI.frame:IsShown(), "closing owner selects another visible owner")
 local owner = R.gamepadUI; owner.frame.IsVisible = function() return false end; assert(not owner:HandlePadButton("PAD1"), "hidden ancestor cannot consume")
end)

test("controller helper and typing boundaries preserve native popup priority keyboard input and cached inventory", function()
 local env, R = padBoot(); env.__addItem(0, 1, 700, 1, { name = "Copper" }); R.Data:ScanInventory(); R.UI:Open(); env.__settle(2); R.UI:HandlePadButton("PADDDOWN")
 local used, favorites, junk = 0, R.DeepCopy(R.db.favorites), R.DeepCopy(R.db.junk); R.API.UseContainerItem = function() used = used + 1 end
 for _, show in ipairs({ function() R.CategoryUI:Show(R.UI, "all") end, function() R.KitsUI:Show() end, function() R.Planning:Show("restock") end, function() R.Tools:Show("keep") end, function() R.Options:Show("general") end }) do
  show(); local helper = R:GamepadForeground(); assert(helper and not R.UI.frame.gamepad)
  for _, key in ipairs({ "PAD1", "PAD3", "PAD4" }) do assert(not R.UI:HandlePadButton(key)) end
  helper.scripts.OnGamePadButtonDown(helper, "PAD2"); assert(not helper:IsShown(), "helper Back closes foreground only")
 end
 R.KitsUI:Show(); R.KitsUI.name:SetFocus(); env.__focus = R.KitsUI.name
 assert(not R.UI:HandlePadButton("PAD1") and not R.UI:HandleNavKey("ENTER") and not R.UI:HandleNavKey("SPACE")); assert(R.KitsUI.frame:IsShown())
 R.KitsUI.frame.scripts.OnGamePadButtonDown(R.KitsUI.frame, "PAD2"); assert(R.KitsUI.frame:IsShown(), "Back never steals typing")
 R.KitsUI.name:ClearFocus(); env.__focus = nil; R:Fire("GAMEPAD_CONTEXT_CHANGED")
 env.StaticPopup1 = env.CreateFrame("Frame", "StaticPopup1"); env.StaticPopup1:Hide(); R:WatchGamepadPopups(); env.StaticPopup1:Show()
 R.KitsUI.frame.scripts.OnGamePadButtonDown(R.KitsUI.frame, "PAD2"); assert(R.KitsUI.frame:IsShown() and env.StaticPopup1:IsShown(), "native confirmation takes priority")
 env.StaticPopup1:Hide(); assert(R.KitsUI.frame.gamepad); R.KitsUI.frame.scripts.OnGamePadButtonDown(R.KitsUI.frame, "PAD2"); assert(R.UI.frame.gamepad)
 R.UI.charKey = "Alt-Test"; R.db.chars["Alt-Test"] = { name = "Alt", realm = "Test", containers = { [0] = { size = 1, slots = { [1] = { l = "item:700", i = 700, c = 1 } } } }, equipped = {}, mail = {} }; R.UI:Refresh(); R.UI:HandlePadButton("PADDDOWN")
 for _, key in ipairs({ "PAD1", "PAD3", "PAD4" }) do assert(not R.UI:HandlePadButton(key), "cached item mutation blocked") end
 assert(used == 0 and next(R.db.favorites) == next(favorites) and next(R.db.junk) == next(junk))
end)

test("controller selection cannot follow recycled entries and optional failures yield without mutations", function()
 local env, R = padBoot(); env.__addItem(0, 1, 700, 1, { name = "Copper" }); R.Data:ScanInventory(); R.UI:Open(); env.__settle(2); R.UI:HandlePadButton("PADDDOWN"); assert(R.UI.selected.id == 700)
 env.__addItem(0, 1, 701, 1, { name = "Replacement" }); local uses = 0; R.API.UseContainerItem = function() uses = uses + 1 end
 assert(not R.UI:HandlePadButton("PAD1") and uses == 0, "fresh source identity blocks replacement before deferred refresh")
 R.Data:ScanInventory(); R.UI:Refresh(); assert(R.UI.selected == nil)
 R.KitsUI:Show(); env.__pad = false; env.__ev("GAME_PAD_DISCONNECTED"); assert(not R.KitsUI.frame.gamepad); R.KitsUI.frame.scripts.OnGamePadButtonDown(R.KitsUI.frame, "PAD2"); assert(R.KitsUI.frame:IsShown())
 env.__pad = true; R.settings.gamepadNav = false; R:Fire("GAMEPAD_CONTEXT_CHANGED"); assert(not R.KitsUI.frame.gamepad); R.settings.gamepadNav = true
 env.GetCurrentKeyBoardFocus = function() error("unavailable") end; assert(not R.UI:HandlePadButton("PAD1")); env.GetCurrentKeyBoardFocus = false
 R.KitsUI.frame:Hide(); R.UI:HandlePadButton("PADDDOWN"); assert(not R.UI:HandlePadButton("PAD1"), "unknown focus capability remains browsing-safe")
 env.GetCurrentKeyBoardFocus = function() return nil end; env.__combat = true; assert(not R.UI:HandlePadButton("PAD1") and not R.UI:CyclePadRegion()); env.__combat = false
 env.C_GamePad.IsEnabled = function() error("unavailable") end; assert(not R.UI:HandlePadButton("PADDDOWN"))
 assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("kits save named role and profession snapshots and apply only reviewed atomic configuration merges", function()
 local env, R = boot(); local K = R.Kits
 local nativeCalls = 0
 R.API.PickupContainerItem = function() nativeCalls = nativeCalls + 1 end; R.API.UseContainerItem = function() nativeCalls = nativeCalls + 1 end
 assert(K:Save("Tank", "Role", { [700] = 3 }, { [700] = 5, [701] = 10 }))
 assert(K:Save("Alchemy", "Profession", { [702] = 10 }, { [702] = 20 }))
 assert(not K:Save("Tank", "Role", {}, {})); assert(not K:Save("Tank", "Role", {}, {}, "yes")); assert(not K:Preview("Tank", 1))
 R.db.keepQuantities = { [700] = 8, [799] = 2 }; R.db.restockTargets = { [700] = 4, [799] = 7 }
 local preview = assert(K:Preview("Tank")); assert(preview.keep[700] == 8 and preview.targets[700] == 4 and preview.targets[701] == 10 and preview.keep[799] == 2)
 assert(preview.rows[1].detail:find("Keep Exceeds Restock Target", 1, true))
 local oldRestock = R.Restock:Preview(); R.Tools:Show("preview"); R.Tools.queryBox:SetText("copper"); R.Tools:RunPreview(); local oldRule = R.Tools.preview
 assert(K:Apply(preview.token)); assert(R.Restock.latest == nil and not R.Tools.preview and not R.Junk:EnableRule(oldRule))
 assert(not R.Restock:Execute(oldRestock)); assert(not K:Apply(preview.token))
 preview = assert(K:Preview("Tank", true)); assert(K:Apply(preview.token)); assert(R.db.keepQuantities[700] == 3 and R.db.restockTargets[700] == 5 and R.db.keepQuantities[799] == 2 and R.db.restockTargets[799] == 7)
 for _, mode in ipairs({ "keep", "target", "kit", "public", "token", "busy" }) do
  local p = assert(K:Preview("Alchemy")); local beforeKeep, beforeTargets = R.DeepCopy(R.db.keepQuantities), R.DeepCopy(R.db.restockTargets)
  if mode == "keep" then R.db.keepQuantities[800] = 1
  elseif mode == "target" then R.db.restockTargets[800] = 1
  elseif mode == "kit" then R.db.kits.Alchemy.description = "Changed"
  elseif mode == "public" then p.keep[702] = 999
  elseif mode == "token" then p.token.extra = true
  elseif mode == "busy" then R.Mover:Show() end
  assert(not K:Apply(p.token), "accepted stale kit " .. mode); assert(not R.db.keepQuantities[702] and not R.db.restockTargets[702])
  R.db.keepQuantities, R.db.restockTargets = beforeKeep, beforeTargets; R.Mover:Hide()
 end
 assert(K:Delete("Tank")); assert(R.db.keepQuantities[700] == 3 and R.db.restockTargets[700] == 5)
 assert(nativeCalls == 0, "kits never request inventory actions")
end)

test("kits enforce bounded maps and round-trip literal names empty markers and legacy settings atomically", function()
 local env, R = boot(); local K = R.Kits
 assert(not K:Save("Bad", "Role", { [700] = math.huge }, {})); assert(not K:Save("Bad", "Other", {}, {}))
 local map = {}; for id = 1, 501 do map[id] = 1 end; assert(not K:Save("Bad", "Role", map, {}))
 assert(K:Save("Alchemy;=%", "Profession", { [700] = 10 }, { [701] = 20 }))
 local exported = R:ExportSettings(); R.db.kits = {}; assert(R:ImportSettings(exported)); assert(R.db.kits["Alchemy;=%"].keep[700] == 10)
 local before = R:ExportSettings(); assert(not R:ImportSettings("RUM1;scale=1.8;kits.present=1;kit1.name=Bad;kit1.kind=Role;kit1.keep=1:2,1:3")); assert(R:ExportSettings() == before)
 assert(R:ImportSettings("RUM1;scale=1")); assert(R.db.kits["Alchemy;=%"])
 assert(R:ImportSettings("RUM1;kits.present=1")); assert(next(R.db.kits) == nil)
 for i = 1, 32 do assert(K:Save("Kit " .. i, "Custom", {}, {})) end
 assert(not K:Save("Too Many", "Custom", {}, {})); assert(K:Save("Kit 1", "Custom", {}, {}, true))
 R:SaveProfile("Settings Only"); K:Delete("Kit 1"); assert(R:ApplyProfile("Settings Only") and not R.db.kits["Kit 1"])
end)

test("native kit chooser editing merge and confirmations preserve quantities until explicit apply", function()
 local env, R = boot(); R.Junk:SetKeep(700, 2); R.Restock:SetTarget(700, 5); R.KitsUI:Show()
 local U = R.KitsUI; U.name:SetText("Tank"); U.kind = "Role"; U.save.scripts.OnClick(U.save); assert(R.db.kits.Tank.keep[700] == 2)
 U.itemID:SetText("701"); U.keep:SetText("3"); U.target:SetText("6"); U.edit.scripts.OnClick(U.edit); assert(R.db.kits.Tank.targets[701] == 6 and not R.db.restockTargets[701])
 local menu; R.Widgets.Menu = function(_, _, items) menu = items end; U.choose.scripts.OnClick(U.choose); menu[1].func(); assert(U.selected == "Tank")
 U.previewButton.scripts.OnClick(U.previewButton); assert(U.preview and not R.db.restockTargets[701]); U.apply.scripts.OnClick(U.apply)
 assert(not R.db.restockTargets[701]); local token = U.preview.token; env.StaticPopupDialogs.RUMMAGE_APPLY_KIT.OnAccept(nil, token); assert(R.db.restockTargets[701] == 6)
 for _, font in ipairs({ 6, 12, 24 }) do R.settings.fontSize = font; R.Widgets:UpdateFonts(); env.UIParent:SetSize(640, 480); U:Refresh(); assert(U.frame:GetWidth() <= 624 and U.frame:GetHeight() <= 464 and U.pageSize >= 1); local _, _, _, _, y = U.rows[1]:GetPoint(); assert(-y + U.rows[1]:GetHeight() <= U.frame:GetHeight() - U.next:GetHeight() - 8) end
 U.delete.scripts.OnClick(U.delete); assert(R.db.kits.Tank); local identity = R.db.kits.Tank; env.StaticPopupDialogs.RUMMAGE_DELETE_KIT.OnAccept(nil, { name = "Tank", identity = identity }); assert(not R.db.kits.Tank and R.db.restockTargets[701] == 6)
 assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("capacity explanations share destination rules preserve snapshots and distinguish exact links unknown locks and families", function()
 local env, R = boot(); local P = R.InventoryPlan
 local source = { bag = 0, slot = 1, id = 700, link = "item:700:variantA", count = 20, meta = { stack = 20, stackKnown = true, family = 32, familyKnown = true } }
 local destinations = { known = true, unknownReasons = {}, slots = {
  { bag = 0, slot = 1, family = 0, familyKnown = true },
  { bag = 1, slot = 1, family = 32, familyKnown = true }, { bag = 1, slot = 2, family = 0, familyKnown = true },
  { bag = 1, slot = 3, family = 1, familyKnown = true }, { bag = 1, slot = 4, family = 32, familyKnown = true, locked = true },
  { bag = 1, slot = 5, family = 32, familyKnown = true, link = source.link, count = 12 },
  { bag = 1, slot = 6, family = 32, familyKnown = true, link = "item:700:variantB", count = 1 },
  { bag = 1, slot = 7, family = 32, familyKnown = true, link = source.link, count = 20 },
 } }
 local before = R.DeepCopy(destinations); local result = P:ExplainCapacity(source, destinations)
 assert(result.known and result.compatibleEmptySlots == 2 and result.emptyUnits == 40 and result.mergeUnits == 8 and result.incompatibleEmptySlots == 1 and result.lockedDestinations == 1 and result.fullStacks == 1)
 local d, room = P:Destination(source, destinations.slots); assert(d.slot == 5 and room == 8)
 assert(destinations.slots[6].count == before.slots[6].count and destinations.slots[1].link == nil, "explanation does not mutate snapshots")
 source.meta.stackKnown = false; result = P:ExplainCapacity(source, destinations); assert(not result.known and result.mergeUnits == nil and result.emptyUnits == nil)
 source.meta.stackKnown = true; source.locked = true; destinations.known = false; destinations.unknownReasons = { "Visit A Banker" }
 result = P:ExplainCapacity(source, destinations); assert(not result.known and result.detail:find("Visit A Banker", 1, true) and result.detail:find("Source Is Locked", 1, true))
 source.locked = false; source.meta.family = 1; result = P:ExplainCapacity(source, { known = true, slots = { destinations.slots[2] } }); assert(result.compatibleEmptySlots == 0 and result.incompatibleEmptySlots == 1)
 R.API.SplitContainerItem = false
 local partial = { known = true, slots = { { bag = 1, slot = 10, link = source.link, count = 8 }, { bag = 1, slot = 11, link = source.link, count = 8 } } }
 result = P:ExplainCapacity(source, partial); assert(result.mergeUnits == 24 and result.detail:find("Exact Split Unsupported", 1, true), "first canonical placement needs split despite total room")
 source.count = nil; result = P:ExplainCapacity(source, partial); assert(not result.known and result.detail:find("Source Quantity Unknown", 1, true))
end)

test("category explanations preserve canonical manual empty builtin and plugin semantics without caller mutation", function()
 local env, R = boot(); local C = R.CategoryTools
 local e = { id = 700, link = "item:700", name = "Copper", lname = "copper", count = 1, info = { class = 7, ltype = "trade goods", lsub = "metal", lslot = "" } }
 local idx = R.Categories:AddCustom("Manual", "", nil, 700)
 local id = "custom" .. idx
 local result = assert(C:Explain(id, e)); assert(result.matched and result.explicit and result.source == "Explicit Assignment")
 e.id = 701; result = assert(C:Explain(id, e)); assert(not result.matched and result.source == "Manual Assignments Only")
 R.Categories:ClearItems(idx); result = assert(C:Explain(id, e)); assert(result.matched and result.source == "Empty Filter Matches All")
 result = assert(C:Explain("all", { id = 1 })); assert(result.matched and not result.unknown)
 R.Categories:RegisterPlugin("hostile;=%", "Plugin", nil, function(entry) entry.name = "Corrupted"; return true end)
 result = assert(C:Explain("plugin:hostile;=%", e)); assert(result.matched and result.source == "Plugin Predicate" and e.name == "Copper")
 R.Search:RegisterKeyword("hostile", function(entry) entry.name = "Corrupted"; return true end)
 local preview = assert(C:Preview(id, "#hostile", { e })); assert(#preview.kept == 1 and e.name == "Copper")
 for _, q in ipairs({ 'name:"Copper', "(copper", "copper)", string.rep("!", 17) .. "copper", string.rep("(", 17) .. "copper" .. string.rep(")", 17), string.rep("x", 513) }) do
  assert(not C:Preview(id, q, { e }), "invalid query accepted " .. q)
 end
end)

test("category pins retain stable identities profiles imports and strict existing secondary sorting", function()
 local env, R = boot(); local C = R.CategoryTools
 local a = R.Categories:AddCustom("A", ""); R.Categories:AddCustom("B", "")
 local key = C:Key("custom1"); assert(C:Pin("custom1", 700)); assert(C:Pin("custom1", 701)); assert(C:Pin("custom1", 700))
 assert(#R.settings.categoryPins[key] == 2); assert(C:MovePin("custom1", 701, -1)); assert(C:PinRank("custom1", 701) == 1)
 assert(not C:Pin("custom1", math.huge)); assert(not C:MovePin("custom1", 701, -1)); assert(not C:MovePin("custom1", 701, 0))
 R:SaveProfile("Pins"); assert(C:Unpin("custom1", 701)); assert(R:ApplyProfile("Pins")); assert(C:PinRank("custom1", 701) == 1)
 R.Categories:MoveCustom(a, 1); assert(C:Key("custom2") == key and C:PinRank("custom2", 701) == 1 and not C:PinRank("custom1", 701))
 local order = { { id = 702, slot = 1 }, { id = 700, slot = 3 }, { id = 701, slot = 4 }, { id = 701, slot = 2 } }
 table.sort(order, C:Comparator("custom2", function(x, y) return x.slot < y.slot end))
 assert(order[1].id == 701 and order[1].slot == 2 and order[2].slot == 4 and order[3].id == 700 and order[4].id == 702)
 R.Categories:RegisterPlugin("odd;=%", "Odd", nil, function() return true end); assert(C:Pin("plugin:odd;=%", 703))
 local exported = R:ExportSettings(); R.settings.categoryPins = {}; assert(R:ImportSettings(exported)); assert(C:PinRank("custom2", 701) == 1 and C:PinRank("plugin:odd;=%", 703) == 1)
 local saved = R:ExportSettings(); assert(not R:ImportSettings("RUM1;scale=1.8;categoryPins.present=1;pin.all=1,1")); assert(R:ExportSettings() == saved, "invalid pins reject atomically")
 assert(R:ImportSettings("RUM1;scale=1")); assert(C:PinRank("custom2", 701) == 1, "legacy strings preserve pins")
 R.Categories:RemoveCustom(2); R.Categories:AddCustom("New", ""); assert(C:Key("custom2") ~= key, "deleted identity never reused")
 assert(R:ApplyProfile("Pins")); assert(not C:PinRank("custom2", 701), "dormant profile pins never attach to new category")
 assert(R:ImportSettings("RUM1;categoryPins.present=1")); assert(next(R.settings.categoryPins) == nil)
end)

test("category preview consent rejects public mutation stale scopes definitions reordering and hidden-host inventory changes", function()
 local env, R = boot(); local C = R.CategoryTools
 R.Categories:AddCustom("Cloth", "copper"); R.Categories:AddCustom("Other", "")
 R.UI:Open(); env.__addItem(0, 1, 700, 1, { name = "Copper" }); R.Data:ScanInventory(); R.UI:Refresh()
 local preview = assert(C:Preview("custom1", "", R.UI.allEntries, "Bags", R.UI))
 assert(R.db.categories[1].query == "copper"); assert(C:ApplyPreview(preview.token, "")); assert(R.db.categories[1].query == "")
 assert(not C:ApplyPreview(preview.token, ""), "tokens single use")
 preview = assert(C:Preview("custom1", "copper", R.UI.allEntries, "Bags", R.UI)); R.Categories:MoveCustom(1, 1)
 assert(not C:ApplyPreview(preview.token, "copper"), "reorder invalidates consent")
 preview = assert(C:Preview("custom2", "copper", R.UI.allEntries, "Bags", R.UI)); R.db.categories[2].name = "Renamed"
 assert(not C:ApplyPreview(preview.token, "copper"))
 preview = assert(C:Preview("custom2", "copper", R.UI.allEntries, "Bags", R.UI)); assert(not C:ApplyPreview(preview.token, "other"))
 preview = assert(C:Preview("custom2", "copper", R.UI.allEntries, "Bags", R.UI)); R.UI:Close()
 env.__addItem(0, 2, 701, 1, { name = "Other" }); R.Data:ScanInventory(); R:Fire("DATA_CHANGED")
 preview.added, preview.removed, preview.kept = {}, {}, {}; assert(not C:ApplyPreview(preview.token, "copper"), "public mutation cannot rewrite inventory consent")
 preview = assert(C:Preview("custom2", "copper", R.UI.allEntries, "Bags", R.UI))
 assert(#preview.kept == 1 and #preview.removed == 1, "fresh hidden-host preview rebuilds canonical inventory rather than old UI entries")
 assert(C:ApplyPreview(preview.token, "copper"))
 preview = assert(C:Preview("custom2", "", {}, "Provided Inventory")); R:Fire("DATA_CHANGED"); assert(not C:ApplyPreview(preview.token, ""), "hostless scope invalidates on data change")
end)

test("category native controls callbacks and paged large typography stay within the minimum viewport", function()
 local env, R = boot(); local idx = R.Categories:AddCustom("Tools", "")
 R.UI:Open(); env.__addItem(0, 1, 700, 1, { name = "Copper" }); R.Data:ScanInventory(); R.UI:Refresh()
 local entry = R.UI.allEntries[1]; local menu
 R.Widgets.Menu = function(_, _, items) menu = items end
 for _, mode in ipairs({ "list", "grid" }) do
  R.settings.viewMode = mode; R.UI:Refresh(); R.UI.toolsEntry = R.DeepCopy(entry)
  R.UI.histBtn.scripts.OnClick(R.UI.histBtn); assert(menu[2].text == "Item Tools"); menu[2].func()
  assert(R.CategoryUI.frame:IsShown() and R.CategoryUI.selected.id == entry.id, "native header action reaches item tools in " .. mode)
 end
 R.UI:ShowCategoryMenu(R.UI.frame, R.Categories:Get("all")); assert(menu[2].text == "Category Tools"); menu[2].func(); assert(R.CategoryUI.frame:IsShown())
 R.UI:ShowItemToolsMenu(R.UI.frame, entry); menu[3].func(); assert(R.CategoryTools:PinRank("all", entry.id) == 1)
 menu[2].func(); assert(R.CategoryUI.selected.id == entry.id)
 R.CategoryUI:Show(R.UI, "custom" .. idx, entry)
 for _, font in ipairs({ 6, 12, 24 }) do
  R.settings.fontSize = font; R.Widgets:UpdateFonts(); env.UIParent:SetSize(640, 480); R.CategoryUI:Refresh()
  local U = R.CategoryUI; assert(U.frame:GetWidth() <= 624 and U.frame:GetHeight() <= 464 and U.pageSize >= 1)
  assert(U.close:GetHeight() >= math.max(24, font + 12) and U.save:GetHeight() >= math.max(24, font + 12))
  local _, _, _, _, y = U.next:GetPoint(); assert(-y + U.next:GetHeight() <= U.frame:GetHeight())
 end
 R.CategoryUI.query:SetText("copper"); R.CategoryUI.previewButton.scripts.OnClick(R.CategoryUI.previewButton)
 assert(R.CategoryUI.preview); R.CategoryUI.save.scripts.OnClick(R.CategoryUI.save); assert(R.db.categories[idx].query == "copper")
 assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("open category tools and item menus never pin a replacement after category reorder or deletion", function()
 local env, R = boot(); R.Categories:AddCustom("First", ""); R.Categories:AddCustom("Second", "")
 R.UI:Open(); local entry = { id = 700, name = "Copper", link = "item:700" }
 R.CategoryUI:Show(R.UI, "custom1", entry); local key = R.CategoryTools:Key("custom1")
 R.Categories:MoveCustom(1, 1); R.CategoryUI.pin.scripts.OnClick(R.CategoryUI.pin)
 assert(R.CategoryTools:PinRank("custom2", 700) == 1 and not R.CategoryTools:PinRank("custom1", 700))
 assert(R.CategoryUI.status:GetText():find("Pin Preferences Saved", 1, true))
 R.CategoryUI:Show(R.UI, "custom2", entry); R.Categories:MoveCustom(2, -1)
 R.CategoryUI.query:SetText("copper"); R.CategoryUI.previewButton.scripts.OnClick(R.CategoryUI.previewButton)
 R.CategoryUI.save.scripts.OnClick(R.CategoryUI.save)
 assert(R.db.categories[1].name == "First" and R.db.categories[1].query == "copper" and R.db.categories[2].query == "", "preview resolves original stable category before dispatch")
 R.Categories:MoveCustom(1, 1)
 R.Categories:RemoveCustom(2); R.CategoryUI.pin.scripts.OnClick(R.CategoryUI.pin); assert(not R.settings.categoryPins[key])
 R.UI:SetCategory("custom1"); local menu; R.Widgets.Menu = function(_, _, items) menu = items end
 R.UI:ShowItemToolsMenu(R.UI.frame, entry); R.Categories:RemoveCustom(1); R.Categories:AddCustom("Replacement", "")
 menu[3].func(); assert(not R.CategoryTools:PinRank("custom1", 700), "old menu never pins replacement")
end)

test("category pins sort the same filtered list and grid while reload sanitization preserves stable profile identities", function()
 local env, R = boot(); R.UI:Open(); R.settings.groupBy = "none"
 env.__addItem(0, 1, 700, 1, { name = "Alpha" }); env.__addItem(0, 2, 701, 1, { name = "Zulu" }); R.Data:ScanInventory()
 assert(R.CategoryTools:Pin("all", 701)); assert(R.CategoryTools:Pin("all", 999))
 for _, mode in ipairs({ "list", "grid" }) do
  R.settings.viewMode = mode; R.UI.search = ""; R.UI:Refresh(); assert(R.UI.entries[1].id == 701)
  R.UI.search = "Alpha"; R.UI:Refresh(); assert(#R.UI.entries == 1 and R.UI.entries[1].id == 700, "pins never bypass search")
 end
 R.Categories:AddCustom("Stable", ""); assert(R.CategoryTools:Pin("custom1", 700)); R:SaveProfile("Saved")
 local before = R.CategoryTools:Key("custom1"); local saved = R.DeepCopy(R.db)
 local _, R2 = boot(function(e) e.RummageDB = saved end)
 assert(R2.CategoryTools:Key("custom1") == before and R2.CategoryTools:PinRank("custom1", 700) == 1)
 local _, R3 = boot(function(e) e.RummageDB = { categorySequence = 5, categories = { { uid = 3, name = "First" }, { uid = 3, name = "Duplicate" } },
  settings = { categoryPins = { all = { 1, 1, -1, math.huge, 2 }, ["custom:3"] = { 700 } } }, profiles = { Dormant = { categoryPins = { ["custom:50"] = { 701 } } } } } end)
 assert(R3.db.categories[1].uid == 3 and R3.db.categories[2].uid > 50)
 assert(#R3.settings.categoryPins.all == 2 and R3.settings.categoryPins.all[2] == 2)
 assert(not R3:ImportSettings("RUM1;cat1.name=A;cat1.uid=1;cat2.name=B;cat2.uid=1"))
 R3.db.categorySequence = 2147483646; assert(not R3.Categories:AddCustom("Exhausted", ""), "bounded identity exhaustion rejects")
end)

test("addon loads, logs in and opens the window", function()
  local env, R = boot()
  assert(R.UI and R.UI.frame, "no main frame")
  R.UI:Open("bags")
  env.__settle(4)
  assert(R.UI.frame:IsShown())
  assert(not env.__errors, "scheduler errors: " .. tostring(env.__errors and env.__errors[1]))
end)

local function near(a, b, eps) return math.abs(a - b) <= (eps or 0.001) end
local function chatHas(env, needle)
  for _, m in ipairs(env.__chat) do if tostring(m):find(needle, 1, true) then return true end end
  return false
end
local function open(env, R)
  R.UI:Open("bags"); env.__settle(4)
end

---------------------------------------------------------------------------
-- Scale grips
---------------------------------------------------------------------------
test("pure scale helpers: clamp, ratio, snap", function()
  local env, R = boot()
  local UI = R.UI
  assert(near(UI.ScaleFromCursor("RIGHT", 1160 + 1020, 1160, 680), 1.5))
  assert(near(UI.ScaleFromCursor("LEFT", 1000, 1500, 500), 1))
  assert(UI.ScaleFromCursor("RIGHT", 99999, 0, 680) == 2, "upper clamp")
  assert(UI.ScaleFromCursor("RIGHT", -99999, 0, 680) == 0.5, "lower clamp")
  assert(UI.ScaleFromCursor("RIGHT", 10, 0, 0) == nil, "zero width")
  assert(UI.SnapScale(0.8) == 0.75 and UI.SnapScale(1.1) == 1 and UI.SnapScale(1.2) == 1.25 and UI.SnapScale(1.9) == 1.5)
end)

test("right grip keeps the left edge and top fixed", function()
  local env, R = boot()
  open(env, R)
  local UI, f = R.UI, R.UI.frame
  local l0, t0 = f:GetLeft() * f:GetScale(), f:GetTop() * f:GetScale()
  local g = UI.gripR
  g.scripts.OnMouseDown(g, "LeftButton")
  assert(g.sizing and UI.scaleReadout.shown, "readout shown while dragging")
  env.__cursor = l0 + 1.5 * f:GetWidth()
  g.scripts.OnUpdate(g)
  assert(near(f:GetScale(), 1.5, 0.002), "scale " .. f:GetScale())
  assert(near(f:GetLeft() * f:GetScale(), l0, 0.01) and near(f:GetTop() * f:GetScale(), t0, 0.01))
  assert(UI.scaleReadout:GetText() == "150%", UI.scaleReadout:GetText())
  g.scripts.OnMouseUp(g)
  assert(not g.sizing and not UI.scaleReadout.shown and not g.scripts.OnUpdate, "OnUpdate removed")
  assert(R.settings.scale == 1.5 and R.settings.point, "saved")
end)

test("left grip keeps the right edge fixed; Shift snaps", function()
  local env, R = boot()
  open(env, R)
  local UI, f = R.UI, R.UI.frame
  local w = f:GetWidth()
  local r0 = f:GetRight() * f:GetScale()
  local g = UI.gripL
  g.scripts.OnMouseDown(g, "LeftButton")
  env.__shift = true
  env.__cursor = r0 - 1.18 * w   -- raw 1.18 -> snaps to 1.25
  g.scripts.OnUpdate(g)
  assert(near(f:GetScale(), 1.25, 0.002), "scale " .. f:GetScale())
  assert(near(f:GetRight() * f:GetScale(), r0, 0.05), "right edge moved")
  g.scripts.OnMouseUp(g)
  env.__shift = false
end)

test("grips respect lock, and combat blocks/queues", function()
  local env, R = boot()
  open(env, R)
  local UI, f = R.UI, R.UI.frame
  R.settings.locked = true
  UI:BeginScale(UI.gripR)
  assert(not UI.gripR.sizing, "locked must not start")
  R.settings.locked = false
  env.__combat = true
  UI:BeginScale(UI.gripR)
  assert(not UI.gripR.sizing, "combat must not start")
  env.__combat = false
  UI:BeginScale(UI.gripR)
  assert(UI.gripR.sizing)
  env.__combat = true      -- combat begins mid-drag
  UI.gripR.scripts.OnUpdate(UI.gripR)
  assert(not UI.gripR.sizing and UI.pendingCombat, "ended and flagged pending")
  assert(UI.pendingBadge and UI.pendingBadge.shown, "badge visible")
  env.__combat = false
  env.__ev("PLAYER_REGEN_ENABLED")
  assert(not UI.pendingCombat and not UI.pendingBadge.shown, "badge cleared after combat")
end)

test("per-view layouts are remembered when enabled", function()
  local env, R = boot()
  open(env, R)
  local UI, f = R.UI, R.UI.frame
  local s = R.settings
  s.perViewSize = true
  -- bags layout
  s.width, s.height, s.scale = 800, 600, 1.2
  UI:SaveViewLayout(UI:ViewKey())
  assert(s.viewSizes.bags and s.viewSizes.bags.w == 800, "bags layout stored under bags")
  -- another character's cache uses the shared "all" layout (first visit keeps the current one)
  UI.charKey = "Old-TestRealm"
  assert(UI:ViewKey() == "all")
  UI:ApplyViewLayout("all")
  s.width, s.height, s.scale = 500, 350, 0.8
  UI:SaveViewLayout("all")
  UI.charKey = nil
  UI:ApplyViewLayout(UI:ViewKey())
  assert(near(f:GetWidth(), 800) and near(f:GetScale(), 1.2), "bags layout restored: " .. f:GetWidth() .. " x" .. f:GetScale())
  UI.charKey = "Old-TestRealm"
  UI:ApplyViewLayout(UI:ViewKey())
  assert(near(f:GetWidth(), 500) and near(f:GetScale(), 0.8), "all layout restored")
  UI.charKey = nil
  s.perViewSize = false
end)

test("bank is its own window with its own geometry; opening it does not hide Bags", function()
  local env, R = boot()
  local Bags, Bank = R.UI, R.BankUI
  assert(Bags ~= Bank and Bags.frame and Bank.frame and Bags.frame ~= Bank.frame, "two separate windows")
  assert(Bags.view == "bags" and Bank.view == "bank", "each window is fixed to its own view")
  Bags:Open(); Bank:Open(); env.__settle(2)
  assert(Bags.frame:IsShown() and Bank.frame:IsShown(), "both open together")
  Bank:SetView("bags")
  assert(Bank.view == "bank", "Bank window cannot switch to the bags view")
  -- independent geometry
  Bank.frame:SetSize(640, 480); Bank.frame:SetScale(1.4)
  Bank:SavePosition()
  assert(R.settings.bank and R.settings.bank.width == 640 and R.settings.bank.height == 480, "bank geometry stored apart")
  assert(R.settings.width ~= 640, "bags geometry untouched")
  Bank:ResetPosition()
  assert(R.settings.bank.width == R.defaults.width, "bank reset leaves bags alone")
  -- hiding Bags must not close the banker; hiding Bank must
  local closed = 0
  env.CloseBankFrame = function() closed = closed + 1 end
  R.Data.atBank = true
  R.settings.replaceBank = true
  R.settings.syncWindows = false -- legacy behaviour: closing Bags leaves the Bank window (and banker) alone
  Bags:Close()
  assert(closed == 0, "closing Bags must not close the bank")
  Bank:Close()
  assert(closed == 1, "closing the Bank window closes the banker")
  -- 1.18.0: with syncWindows on, closing Bags closes the Bank window (and the banker) too
  R.settings.syncWindows = true
  Bags:Open(); Bank:Open(); env.__settle(2)
  closed = 0
  Bags:Close()
  assert(closed == 1 and not Bank.frame:IsShown(), "syncWindows on: closing Bags closes the Bank window and banker")
  R.Data.atBank = false
  -- banker events open both windows, and close the ones they opened
  Bags:Close(); Bank:Close()
  env.__ev("BANKFRAME_OPENED"); env.__settle(2)
  assert(Bank.frame:IsShown() and Bags.frame:IsShown(), "banker opens Bank and Bags")
  env.__ev("BANKFRAME_CLOSED"); env.__settle(2)
  assert(not Bank.frame:IsShown() and not Bags.frame:IsShown(), "closing the banker closes both")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
test("sanitizer repairs garbage and migrates a v3 database", function()
  local env, R = boot(function(e)
    e.RummageDB = {
      version = 3,
      settings = { scale = 99, staleDays = -5, sellConfirmValue = "x", viewSizes = { bags = { w = 1, h = 99999, scale = 9 }, evil = 5 },
        keyboardNav = "yes", columns = { order = { "name", "name", 5 } } },
      savedSearches = { "a", 5, "", "b" },
      junkLog = { { t = 1, link = "x", value = 5 }, "junk" },
      contextProfiles = { spec1 = "P", [3] = "x", raid = 7 },
    }
  end)
  local s, db = R.settings, R.db
  assert(s.scale == 2 and s.staleDays == 0 and s.sellConfirmValue == 0, "clamped / defaulted")
  assert(s.keyboardNav == true, "type repaired")
  assert(s.viewSizes.evil == nil and s.viewSizes.bags.w == 400 and s.viewSizes.bags.h == 2400 and s.viewSizes.bags.scale == 2)
  assert(#db.savedSearches == 2 and #db.junkLog == 1 and db.contextProfiles.spec1 == "P" and db.contextProfiles.raid == nil)
  assert(db.version == 7, "version bumped")
  local n = 0
  for _, k in ipairs(s.columns.order) do if k == "name" then n = n + 1 end; assert(type(k) == "string") end
  assert(n <= 1, "column order deduped")
end)

test("settings export/import round-trips the 1.5.0 keys", function()
  local env, R = boot()
  R.settings.colorblindCues = true
  R.settings.staleDays = 30
  R.settings.sellConfirmValue = 50000
  R.settings.autoProfile = true
  local str = R:ExportSettings()
  assert(str:find("colorblindCues=1", 1, true) and str:find("staleDays=30", 1, true))
  R.settings.colorblindCues = false; R.settings.staleDays = 14; R.settings.sellConfirmValue = 0; R.settings.autoProfile = false
  local ok, err = R:ImportSettings(str)
  assert(ok, tostring(err))
  assert(R.settings.colorblindCues == true and R.settings.staleDays == 30 and R.settings.sellConfirmValue == 50000 and R.settings.autoProfile == true)
  local bad = R:ImportSettings("RUM1;staleDays=abc")
  assert(not bad, "bad number rejected")
end)

test("profiles carry the new settings; auto-profile keeps itself on", function()
  local env, R = boot()
  R.settings.colorblindCues = true
  R:SaveProfile("Alt")
  R.settings.colorblindCues = false
  R.settings.autoProfile = true
  R.db.profileName = nil
  R.db.contextProfiles.world = "Alt"
  assert(R.Extras:ApplyContext(), "context applied")
  assert(R.settings.colorblindCues == true and R.settings.autoProfile == true)
  env.__combat = true
  R.db.profileName = "other"
  assert(R.Extras:ApplyContext() == false and R.Extras.waiting, "deferred in combat")
  env.__combat = false
  env.__instanceType = "raid"; env.__inInstance = true
  R.db.contextProfiles.raid = "Alt"
  assert(R.Extras:ContextKeys()[1] == "raid")
end)

---------------------------------------------------------------------------
-- Junk safeguards, log, buyback
---------------------------------------------------------------------------
test("junk sale: plain greys sell without a prompt and are logged", function()
  local env, R = boot()
  env.__addItem(0, 1, 100, 1, { name = "Rag", quality = 0, sell = 50 })
  env.__addItem(0, 2, 101, 3, { name = "Rock", quality = 0, sell = 10 })
  env.MerchantFrame.shown = true
  env.__ev("BAG_UPDATE_DELAYED"); env.__settle(3)
  R.Data:ScanInventory()
  local list, total = R.Junk:Collect()
  assert(#list == 2 and total == 80, "collected " .. #list .. " total " .. total)
  R.Junk:SellAll()
  env.__tick(3)
  assert(#env.__used == 2, "sold " .. tostring(env.__used and #env.__used))
  assert(not env.__popup, "no prompt for greys")
  assert(#R.db.junkLog == 2 and R.db.junkLog[1].value > 0)
end)

test("junk sale: Uncommon item or high value asks first", function()
  local env, R = boot()
  env.__addItem(0, 1, 100, 1, { name = "Green", quality = 2, sell = 500 })
  env.MerchantFrame.shown = true
  R.Data:ScanInventory()
  R.db.junk[100] = true
  R.Junk:SellAll()
  assert(env.__popup and env.__popup.which == "RUMMAGE_SELL_CONFIRM", "prompt for quality")
  assert(not env.__used, "nothing sold yet")
  R.settings.sellConfirmQuality = false
  env.__popup = nil
  R.Junk:SellAll()
  assert(not env.__popup, "quality prompt off")
  env.__tick(3)   -- finish that sale
  env.__addItem(0, 1, 100, 1, { name = "Green", quality = 2, sell = 500 })
  R.Data:ScanInventory()
  R.settings.sellConfirmValue = 100
  R.Junk:SellAll()
  assert(env.__popup, "value prompt")
  assert(R.Junk:NeedsConfirm({ { 0, 0, 5, 0 } }, 100) == false and R.Junk:NeedsConfirm({ { 0, 0, 5, 0 } }, 101) == true)
  local before = env.__used and #env.__used or 0
  R.Junk:SellAll(true)   -- confirmed path
  env.__tick(2)
  assert(#env.__used == before + 1, "confirmed sale went through")
end)

test("buyback matches by link, guards a missing API", function()
  local env, R = boot()
  env.MerchantFrame.shown = true
  table.insert(R.db.junkLog, 1, { t = env.__now, link = "[Rag]", count = 1, value = 50 })
  env.__buyback = { { link = "[Other]", price = 1, count = 1 }, { link = "[Rag]", price = 50, count = 1 } }
  R.Junk:Buyback(1); env.__tick(2)
  assert(env.__bought and env.__bought[1].link == "[Rag]" and #R.db.junkLog == 0)
  local saved = env.BuybackItem
  env.BuybackItem = nil
  R.Junk:Buyback(1)
  assert(chatHas(env, "not available"), "reports missing API")
  env.BuybackItem = saved
end)

---------------------------------------------------------------------------
-- UI features
---------------------------------------------------------------------------
test("stale characters are detected and dimmed", function()
  local env, R = boot()
  open(env, R)
  assert(R.IsStale({ lastSeen = env.__now - 20 * 86400 }) == true)
  assert(R.IsStale({ lastSeen = env.__now - 2 * 86400 }) == false)
  R.settings.staleDays = 0
  assert(R.IsStale({ lastSeen = 1 }) == false, "0 disables")
  R.settings.staleDays = 14
  R.db.chars["Old-TestRealm"] = { name = "Old", realm = "TestRealm", class = "MAGE", lastSeen = env.__now - 40 * 86400,
    containers = {}, equipped = {}, mail = {}, acquired = {}, money = 0 }
  R.UI.charKey = "Old-TestRealm"
  R.UI:UpdateFooter()
  assert(R.UI.cachedText:GetText():find("stale", 1, true), R.UI.cachedText:GetText())
  assert(R.UI.list:GetAlpha() < 1)
end)

test("colourblind cue adds a text tag", function()
  local env, R = boot()
  assert(R.QualityTag(4) == "")
  R.settings.colorblindCues = true
  assert(R.QualityTag(4) == "[Epic]" and R.QualityTag(1) == "")
end)

test("saved searches: save, dedupe, cap, chip click, remove", function()
  local env, R = boot()
  open(env, R)
  local UI = R.UI
  UI.search = ""
  assert(UI:SaveCurrentSearch() == false, "empty search not saved")
  UI.search = "potion"
  assert(UI:SaveCurrentSearch() == true and UI:SaveCurrentSearch() == false)
  env.__settle(2)
  local b = UI.savedButtons[1]
  assert(b and b.shown, "chip shown")
  for i = 1, 10 do UI.search = "q" .. i; UI:SaveCurrentSearch() end
  assert(#R.db.savedSearches == 8, "capped at 8")
  UI.savedButtons[1].scripts.OnClick(UI.savedButtons[1], "RightButton")
  assert(#R.db.savedSearches == 7)
end)

test("keyboard navigation selects, wraps ends, uses items, yields to search and combat", function()
  local env, R = boot()
  env.__addItem(0, 1, 200, 1, { name = "A", quality = 1 })
  env.__addItem(0, 2, 201, 1, { name = "B", quality = 1 })
  env.__addItem(0, 3, 202, 1, { name = "C", quality = 1 })
  R.Data:ScanInventory()
  open(env, R)
  local UI = R.UI
  assert(#UI:NavEntries() == 3, "entries " .. #UI:NavEntries())
  assert(UI:HandleNavKey("DOWN") == true and UI.selected == UI:NavEntries()[1])
  UI:HandleNavKey("DOWN"); UI:HandleNavKey("DOWN"); UI:HandleNavKey("DOWN")
  assert(UI.selected == UI:NavEntries()[3], "clamped at the end")
  UI:HandleNavKey("HOME")
  assert(UI.selected == UI:NavEntries()[1])
  assert(UI:HandleNavKey("ENTER") == true and env.__used and #env.__used == 1, "enter uses the item")
  local favBefore = R.db.favorites[UI.selected.id]
  assert(UI:HandleNavKey("SPACE") == true and R.db.favorites[UI.selected.id] ~= favBefore, "space cycles favorite")
  assert(UI:HandleNavKey("A") == false, "unrelated key passes through")
  UI.searchBox:SetFocus()
  assert(UI:HandleNavKey("DOWN") == false, "search box focused")
  UI.searchBox:ClearFocus()
  env.__combat = true
  assert(UI:HandleNavKey("DOWN") == false, "combat")
  env.__combat = false
  R.settings.keyboardNav = false
  assert(UI:HandleNavKey("DOWN") == false, "setting off")
  R.settings.keyboardNav = true
  local f = UI.frame
  env.__ev("PLAYER_REGEN_DISABLED")
  assert(f.keyboard == false, "keyboard released in combat")
  env.__ev("PLAYER_REGEN_ENABLED")
  assert(f.keyboard == true, "keyboard restored")
end)

---------------------------------------------------------------------------
-- Extras, tooltip, upgrade
---------------------------------------------------------------------------
test("apicheck reports required and optional APIs", function()
  local env, R = boot()
  local res, missing = R.Extras:ApiCheck()
  assert(#res > 8 and missing == 0, "missing " .. missing)
  env.C_Timer = nil
  local _, m2 = R.Extras:ApiCheck()
  assert(m2 >= 1, "a removed required API is flagged")
  env.SlashCmdList.RUMMAGE("apicheck")
  assert(chatHas(env, "API check"))
end)

test("inventory export: CSV is escaped and covers every character", function()
  local env, R = boot()
  env.__addItem(0, 1, 300, 5, { name = 'Odd, "Name"', quality = 1 })
  R.Data:ScanInventory()
  R.db.chars["Alt-TestRealm"] = { name = "Alt", realm = "TestRealm", class = "MAGE", lastSeen = 1,
    containers = { [0] = { size = 4, slots = { [2] = { l = "|Hitem:7::|h[Silk]|h", c = 20, i = 7 } } } },
    equipped = {}, mail = { { l = "|Hitem:8::|h[Cloth]|h", c = 2, i = 8 } }, acquired = {}, money = 0 }
  local csv = R.Extras:InventoryCSV()
  assert(csv:find("character,realm,location", 1, true))
  assert(csv:find('"Odd, ""Name"""', 1, true), "quoted field")
  assert(csv:find("Alt,TestRealm,bags,0,2,Silk,20,7", 1, true), csv)
  assert(csv:find("mail", 1, true))
  assert(R.Extras:InventoryText():find("20x Silk", 1, true))
  R.UI:Open("bags")
  env.SlashCmdList.RUMMAGE("inventory")
  assert(R.UI.textWindow and R.UI.textWindow.shown, "copy window opened")
end)

test("tooltip counts skip secret values and survive API errors", function()
  local env, R = boot()
  env.__addItem(0, 1, 400, 2, { name = "Thing", quality = 1 })
  R.Data:ScanInventory()
  local tt = env.__newObject("GameTooltip")
  local link = "|Hitem:400::|h[Thing]|h"
  env.issecretvalue = function(v) return v == "SECRET" end
  R.Tooltip:Add(tt, "SECRET")
  assert(not tt.__lines, "secret link ignored")
  env.issecretvalue = nil
  R.Tooltip:Add(tt, link)
end)

test("upgrade stat diff lists changes, tolerates missing API", function()
  local env, R = boot()
  env.C_Item.GetItemStats = function(link)
    if link == "new" then return { ITEM_MOD_STRENGTH_SHORT = 20, ITEM_MOD_STAMINA_SHORT = 5 } end
    return { ITEM_MOD_STRENGTH_SHORT = 8, ITEM_MOD_AGILITY_SHORT = 4 }
  end
  env.ITEM_MOD_STRENGTH_SHORT = "Strength"
  local s = R.Upgrade.StatDiff("new", "old")
  assert(s:find("+12", 1, true) and s:find("Strength", 1, true) and s:find("-4", 1, true), s)
  env.C_Item.GetItemStats = nil
  assert(R.Upgrade.StatDiff("new", "old") == "")
end)

test("every documented slash command runs without errors", function()
  local env, R = boot()
  for _, cmd in ipairs({ "", "bank", "guild", "config", "search foo", "restack", "conflicts", "reset", "keys", "export", "apicheck",
    "inventory text", "autoprofile", "autoprofile on", "autoprofile off", "savesearch", "junklog", "buyback", "buyback all", "gold", "mail", "perf", "apicheck export", "debug report", "bogus" }) do
    env.SlashCmdList.RUMMAGE(cmd)
    env.__settle(2)
  end
  env.SlashCmdList.RUMMAGEDEBUG("report")
  assert(chatHas(env, "bank path:"), "bank path in /fdebug report")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("mail expiry: stored days-left ages and warns inside the window", function()
  local env, R = boot()
  local me = R.Data.me
  me.mailT = env.time() - 2 * 86400
  me.mail = { { l = "a", c = 1, d = 3.5 }, { l = "b", c = 1, d = 20 }, { l = "c", c = 1 } }
  local list = R.Extras:ExpiringMail(3)
  assert(#list == 1 and list[1].items == 1, "expected one expiring item, got " .. #list)
  assert(math.abs(list[1].days - 1.5) < 0.05, "days left should age to 1.5, got " .. tostring(list[1].days))
  assert(#R.Extras:ExpiringMail(0.5) == 0, "nothing should expire within half a day")
  R.settings.mailWarnDays = 3
  assert(R.Extras:MailWarnings(false) == 1)
  R.settings.mailWarnDays = 0
  assert(R.Extras:MailWarnings(false) == 0, "warning off must stay silent")
  assert(chatHas(env, "Mail on"), "warning text missing")
end)

test("gold history: one snapshot per day, deltas over 7 and 30 days", function()
  local env, R = boot()
  local me = R.Data.me
  local today = math.floor(env.time() / 86400)
  me.money = 500000
  me.goldLog = { { d = today - 40, m = 100000 }, { d = today - 8, m = 300000 } }
  env.GetMoney = function() return 500000 end
  R.Extras:RecordGold()
  R.Extras:RecordGold()
  assert(#me.goldLog == 3 and me.goldLog[3].d == today, "same-day snapshots must merge")
  local rows = R.Extras:GoldReport()
  assert(#rows >= 2 and rows[#rows]:find("All characters", 1, true), "total row missing")
  assert(rows[1]:find("+", 1, true), "positive delta expected: " .. rows[1])
  for i = 1, 100 do me.goldLog[#me.goldLog + 1] = { d = today + i, m = i } end
  R.Extras:RecordGold()
  assert(#me.goldLog <= 90, "history must be capped at 90")
  R.settings.goldHistory = false
  local n = #me.goldLog
  R.Extras:RecordGold()
  assert(#me.goldLog == n, "off must not record")
end)

test("sanitizer repairs a corrupted gold history and caps it on load", function()
  local fat = {}
  for i = 1, 120 do fat[#fat + 1] = { d = i, m = i } end
  local env, R = boot(function(e)
    e.RummageDB = {
      chars = {
        ["Bad-Realm"] = { goldLog = { { d = 10, m = 500 }, "junk", { d = "x", m = 1 }, { d = 11 }, 42, { d = 12.7, m = 900 } } },
        ["Fat-Realm"] = { goldLog = fat },
      },
    }
  end)
  local bad = R.db.chars["Bad-Realm"]
  assert(bad and #bad.goldLog == 2, "only well-formed entries survive")
  assert(bad.goldLog[1].d == 10 and bad.goldLog[1].m == 500 and bad.goldLog[2].d == 12 and bad.goldLog[2].m == 900,
    "days are floored, values kept")
  local capped = R.db.chars["Fat-Realm"].goldLog
  assert(#capped == 90 and capped[1].d == 31, "history is capped at 90 on load, oldest dropped first")
  local rows = R.Extras:GoldReport()
  assert(type(rows) == "table", "gold report must tolerate repaired histories")
end)

test("tooltip search does not cache a miss while item data is loading", function()
  local env, R = boot()
  local link = env.__addItem(0, 1, 801, 1, { name = "Late Relic", class = 2 })
  R.Data:ScanInventory()
  local id = R.ItemID(link)
  local e = { id = id, link = link, count = 1, lname = "late relic", quality = 1, info = R.Items:Info(link) }
  assert(R.Tooltip:SearchText(e) == "", "no tooltip data yet")
  env.__items[id].tooltip = "Soulbound"
  local text = R.Tooltip:SearchText(e)
  assert(text and text:find("soulbound", 1, true), "loaded tooltip text must be found after an early miss")
  assert(R.Search:Matches('tooltip:"soulbound"', e))
end)

test("sell hint: needs Auctionator, picks the better venue, tolerates junk", function()
  local env, R = boot()
  assert(R.Extras:SellHint("x") == nil, "no hint without Auctionator")
  env.Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() return 9000 end } } }
  R.Integrations.active.Auctionator = true
  R.API.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 4000 end
  local h = R.Extras:SellHint("x")
  assert(h and h:find("Auction House", 1, true), "AH should win: " .. tostring(h))
  R.API.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 12000 end
  assert(R.Extras:SellHint("x"):find("Vendor", 1, true), "vendor should win")
  R.API.GetItemInfo = function() return nil end
  assert(R.Extras:SellHint("x") == nil, "no vendor price, no hint")
  env.Auctionator.API.v1.GetAuctionPriceByItemLink = function() error("boom") end
  R.API.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 4000 end
  assert(R.Extras:SellHint("x") == nil, "erroring price source must be tolerated")
  R.settings.sellHint = false
  assert(R.Extras:SellHint("x") == nil, "off must give no hint")
end)

test("apicheck export opens a plain-text window; perf runs", function()
  local env, R = boot()
  local shown
  R.UI.ShowTextWindow = function(_, title, text) shown = text end
  R.Extras:PrintApiCheck(true)
  assert(shown and shown:find("API check", 1, true) and not shown:find("|c", 1, true), "export text wrong")
  R.Extras:PrintPerf()
  assert(chatHas(env, "Perf:"), "perf output missing")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("columns: a dragged Name width stops flexing; reset restores flex; limits allow wide windows", function()
  local env, R = boot()
  R.UI:Toggle()
  R.UI:ComputeColumns()
  local function nameW() for _, L in ipairs(R.UI.colLayout) do if L.col.key == "name" then return L.w end end end
  local flexW = nameW()
  assert(flexW and flexW >= 80, "name should flex")
  local handle = R.UI.headerButtons.name.handle
  assert(handle:IsShown(), "Name column resize handle should be visible")
  env.__cursor = 100
  handle.scripts.OnMouseDown(handle, "LeftButton")
  env.__leftMouseDown = true
  env.__cursor = 170
  R.UI.colhead.scripts.OnUpdate(R.UI.colhead)
  env.__leftMouseDown = false
  handle.scripts.OnMouseUp(handle)
  assert(R.settings.columns.widths.name == flexW + 70, "dragging Name edge should save the width")
  R.UI:ComputeColumns()
  assert(nameW() == flexW + 70, "explicit name width must hold, got " .. tostring(nameW()))
  handle.scripts.OnMouseDown(handle, "LeftButton")
  assert(R.settings.columns.widths.name == nil, "double-click should restore flex")
  R.UI:ComputeColumns()
  assert(nameW() == flexW, "reset must restore flex")
  local _, R2 = boot(function(e)
    e.RummageDB = { version = 4, settings = { width = 3900, height = 2300, columns = { order = {}, hidden = {}, widths = { name = 5000, ilvl = 90 } } } }
  end)
  assert(R2.settings.width == 3900 and R2.settings.height == 2300, "wide window must be allowed")
  assert(R2.settings.columns.widths.name == 1200 and R2.settings.columns.widths.ilvl == 90, "column width cap is 1200")
end)

test("columns: each text column can be aligned left, center or right; choice survives export and bad saves", function()
  local env, R = boot()
  local C = R.Columns
  local name, ilvl = C.byKey.name, C.byKey.ilvl
  assert(C:Align(name) == "LEFT" and C:Align(ilvl) == "RIGHT", "defaults come from the column")
  C:CycleAlign("name"); assert(C:Align(name) == "CENTER" and R.settings.columns.align.name == "CENTER")
  C:CycleAlign("name"); assert(C:Align(name) == "RIGHT")
  C:CycleAlign("name"); assert(C:Align(name) == "LEFT" and R.settings.columns.align.name == nil, "back to default clears the override")
  C:CycleAlign("ilvl"); assert(C:Align(ilvl) == "LEFT")
  R.UI:Toggle(); R.UI:Layout()
  R.Options:Show("columns")
  local exported = R:ExportSettings()
  assert(exported:find("columns.align.ilvl=LEFT", 1, true), "export carries alignment")
  R.settings.columns.align = {}
  assert(R:ImportSettings(exported)); assert(C:Align(ilvl) == "LEFT", "import restores alignment")
  local _, R2 = boot(function(e)
    e.RummageDB = { version = 4, settings = { columns = { order = {}, hidden = {}, widths = {}, align = { name = "MIDDLE", ilvl = "CENTER", [3] = "LEFT" } } } }
  end)
  assert(R2.settings.columns.align.name == nil and R2.settings.columns.align[3] == nil, "bad values dropped")
  assert(R2.Columns:Align(R2.Columns.byKey.ilvl) == "CENTER", "valid value kept")
  local _, R3 = boot(function(e)
    e.RummageDB = { version = 4, settings = { columns = { order = {}, hidden = {}, widths = {} } } }
  end)
  assert(type(R3.settings.columns.align) == "table", "older saves get an empty alignment map")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("footer Buyback: right-click shows the sale list, Shift+right-click buys back everything", function()
  local env, R = boot()
  R.UI:Toggle()
  local seen = {}
  R.Junk.Buyback = function(_, n) seen[#seen + 1] = n end
  local b = R.UI.btnBuyback
  b.scripts.OnClick(b, "LeftButton"); assert(seen[1] == "1", "left-click buys back the last sale")
  b.scripts.OnClick(b, "RightButton")
  assert(#seen == 1, "plain right-click must not buy anything")
  assert(R.Tools.frame:IsShown() and R.Tools.current == "history" and R.Tools.filter == "Sales", "right-click opens the sale list")
  env.__shift = true
  b.scripts.OnClick(b, "RightButton"); env.__shift = false
  assert(seen[2] == "all", "Shift+right-click buys back all")
  R.Tools.frame:Hide(); R.Tools.filter = "All"
  env.SlashCmdList.RUMMAGE("junklog")
  assert(R.Tools.frame:IsShown() and R.Tools.filter == "Sales", "/rum junklog opens the sale list")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("right-clicking a bag item uses it when the addon falls back from Blizzard templates", function()
  local env, R = boot()
  env.__failItemTemplates = true
  env.__addItem(0, 1, 777, 1, { name = "Test Potion", quality = 1 })
  R.Data:ScanInventory()
  open(env, R)
  local button = R.UI.holders[0] and R.UI.holders[0].buttons[1]
  assert(button and button.registeredClicks[2] == "RightButtonUp", "right-click is registered")
  button.scripts.OnClick(button, "RightButton")
  assert(env.__used and env.__used[1][1] == 0 and env.__used[1][2] == 1, "right-click uses the bag slot")
end)

test("auto-opened bags close after leaving merchant or auction interactions", function()
  for _, event in ipairs({ "MERCHANT_CLOSED", "AUCTION_HOUSE_CLOSED" }) do
    local env, R = boot()
    R.UI:Open()
    R.UI.autoOpened = true
    env.__ev(event)
    env.__settle(2)
    assert(not R.UI.frame:IsShown(), event .. " should close auto-opened bags")
  end
  local env, R = boot()
  R.UI:Open()
  env.__ev("MERCHANT_CLOSED")
  env.__settle(2)
  assert(R.UI.frame:IsShown(), "manually opened bags should remain open")

  env, R = boot(function(e)
    e.Enum.PlayerInteractionType = { Merchant = 1, Auctioneer = 2 }
  end)
  R.UI:Open()
  R.UI.autoOpened = true
  env.__ev("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 2)
  env.__settle(2)
  assert(not R.UI.frame:IsShown(), "leaving an auctioneer interaction should close auto-opened bags")
end)

test("settings window: every tab builds inside a scroll frame without errors", function()
  local env, R = boot()
  for _, tab in ipairs({ "general", "appearance", "items", "columns", "categories", "about" }) do
    R.Options:Show(tab)
    local page = R.Options.pages[tab]
    assert(page and page.content and page.stacker, tab .. " page not built")
    assert(page.content:GetHeight() >= 10, tab .. " content height")
  end
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("settings window has one fixed size fitted to the tallest tab; switching tabs never resizes it", function()
  local env, R = boot()
  R.Options:Show("general")
  env.__settle(3)
  local f = R.Options.frame
  local maxH = 0
  for _, tab in ipairs({ "general", "appearance", "items", "columns", "categories", "about" }) do
    local page = R.Options.pages[tab]
    assert(page and page.content, tab .. " page not built")
    maxH = math.max(maxH, page.content:GetHeight())
  end
  local expected = math.max(300, math.min(math.min(1000, 1080 - 60), maxH + 80))
  assert(f:GetHeight() == expected, "window height " .. tostring(f:GetHeight()) .. " != " .. expected)
  for _, tab in ipairs({ "appearance", "items", "columns", "categories", "about", "general" }) do
    R.Options:Show(tab)
    assert(f:GetHeight() == expected, "switching to " .. tab .. " changed the window height")
    assert(R.Options.pages[tab]:IsShown(), tab .. " page shown")
  end
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("settings window has a left vertical icon tab rail, centered title, and content right of the rail", function()
  local env, R = boot()
  R.Options:Show("general")
  env.__settle(3)
  local f = R.Options.frame
  assert(select(1, f.title:GetPoint()) == "TOP", "title is centered in the title bar")
  local prev
  for _, t in ipairs({ "general", "appearance", "items", "columns", "categories", "about" }) do
    local b = R.Options.tabButtons[t]
    assert(b and b.icon, t .. " tab has an icon")
    local p, rel, _, x, y = b:GetPoint()
    if prev then
      assert(p == "TOPLEFT" and rel == prev and x == 0 and y == -6, t .. " tab stacked below the previous one")
    else
      assert(p == "TOPLEFT" and x == 10 and y == -44, "first tab at the top of the rail")
    end
    prev = b
  end
  local _, _, _, px = R.Options.pages.general:GetPoint()
  assert(px == 178, "content page starts right of the 170px rail, got " .. tostring(px))
  assert(R.Options.hint and R.Options.hint:GetText() ~= "", "footer hint text present")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("settings titles and notes are children of their cards, and Midnight Bronze is the Auto theme", function()
  local env, R = boot()
  R.Options:Show("about")
  env.__settle(3)
  local st = R.Options.pages.about.stacker
  assert(st.headers[1]:GetParent() == st.cards[1], "section title is a child of its card (frames cover parent font strings)")
  assert(st.cards[1]:GetWidth() > 600, "about cards span the full content width")
  local W = R.Widgets
  assert(W.themes.Midnight and W.themes.Midnight.label == "Midnight Bronze", "Midnight Bronze theme exists")
  assert(W:AutoTheme() == "Midnight", "Auto falls back to Midnight Bronze so the main window matches Settings")
  local b = R.Options.tabButtons.general
  assert(b.fillColor, "tab buttons fill with the active theme accent")
  R.settings.skin = "ElvUI"
  R.Options:Rebuild()
  assert(math.abs((b.fillColor[2] or 0) - 0.52) < 0.01, "switching theme recolors the tab fill (Settings follows themes fully)")
  R.settings.skin = "Auto"
  R.Options:Rebuild()
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("tooltip title functions returning nil or numbers never reach SetText raw", function()
  local env, R = boot()
  local gt = env.GameTooltip
  local seen = {}
  local origSet = gt.SetText
  gt.SetText = function(_, t) seen[#seen + 1] = t; assert(type(t) == "string", "SetText got a " .. type(t)) end
  local host = env.CreateFrame("Frame", nil, env.UIParent)
  R.Widgets:SetTooltip(host, function() return nil end)
  host.scripts.OnEnter(host)
  assert(#seen == 0, "nil title shows no tooltip")
  local host2 = env.CreateFrame("Frame", nil, env.UIParent)
  R.Widgets:SetTooltip(host2, function() return "" end)
  host2.scripts.OnEnter(host2)
  assert(#seen == 0, "empty title shows no tooltip")
  local host3 = env.CreateFrame("Frame", nil, env.UIParent)
  R.Widgets:SetTooltip(host3, function() return 42 end)
  host3.scripts.OnEnter(host3)
  assert(seen[1] == "42", "numeric title is coerced to a string")
  gt.SetText = origSet
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("settings window sections sit on cards and the window is polished with panels, rules and a logo", function()
  local env, R = boot()
  R.Options:Show("general")
  env.__settle(3)
  local f = R.Options.frame
  assert(f.logo, "title bar shows the addon icon")
  assert(f.titleRule and f.footerRule, "title and footer rules present")
  assert(f.railBG and f.contentBG, "rail and content panels present")
  assert(f.innerFrame, "window has the inner bronze frame line")
  assert(f.titleDiamondL and f.titleDiamondR and f.footerDiamond, "title and footer diamond ornaments present")
  assert(R.Options.doneButton, "gold Done button in the footer")
  local colH = R.Options.pages.columns.content:GetHeight()
  assert(colH > 400, "columns page height covers every row, got " .. tostring(colH))
  for _, tab in ipairs({ "general", "appearance", "items", "about" }) do
    R.Options:Show(tab)
    local st = R.Options.pages[tab].stacker
    assert(st.cards and #st.cards >= 1, tab .. " page has section cards")
    for _, card in ipairs(st.cards) do
      assert(card.bar and card.rule and card.diamond, tab .. " card has an accent bar, a header rule and a diamond")
      assert(card:GetHeight() >= 30, tab .. " card grew to fit its section")
    end
  end
  R.Options:Show("appearance")
  local active = R.Options.tabButtons.appearance
  assert(active.railBar and active.railBar:IsShown(), "active tab shows its accent bar")
  assert(not R.Options.tabButtons.general.railBar:IsShown(), "inactive tabs hide their accent bar")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

---------------------------------------------------------------------------
-- 1.9.0: audit fixes
---------------------------------------------------------------------------
test("junk sale re-checks each slot: an item swapped in mid-sale is not sold", function()
  local env, R = boot()
  env.__bags[0].size = 16
  for s = 1, 12 do env.__addItem(0, s, 100 + s, 1, { name = "Grey" .. s, quality = 0, sell = 10 }) end
  env.MerchantFrame.shown = true
  R.Data:ScanInventory()
  R.Junk:SellAll()                 -- first step sells 10
  assert(#env.__used == 10, "first step " .. #env.__used)
  env.__addItem(0, 11, 900, 1, { name = "Precious", quality = 4, sell = 99999 })
  env.__tick(2)
  for _, u in ipairs(env.__used) do assert(not (u[1] == 0 and u[2] == 11), "sold the swapped-in item") end
  assert(#env.__used == 11, "slot 12 still sold, got " .. #env.__used)
  assert(chatHas(env, "Sold 11 junk"), "reports what was really sold")
end)

test("buyback all claims each buyback slot once and buys highest index first", function()
  local env, R = boot()
  env.MerchantFrame.shown = true
  R.db.junkLog = {
    { t = 1, link = "[Rag]", count = 1, value = 5 },
    { t = 1, link = "[Rag]", count = 1, value = 5 },
    { t = 1, link = "[Rock]", count = 1, value = 5 },
  }
  env.__buyback = { { link = "[Rag]", count = 1, price = 5 }, { link = "[Other]", count = 1, price = 5 }, { link = "[Rock]", count = 1, price = 5 } }
  local calls = {}
  env.BuybackItem = function(i) calls[#calls + 1] = i end   -- server answers later: list unchanged
  R.Junk:Buyback("all")
  assert(#calls == 1 and calls[1] == 1, "only one request before acknowledgement")
  env.__tick(30); assert(#calls == 1 and not R.Buyback.operation, "no unconfirmed followup request")
  assert(#R.db.junkLog == 3, "unconfirmed requests must retain sale history")
end)

test("auto-repair uses guild funds only when the withdraw limit covers the cost", function()
  local env, R = boot()
  R.settings.autoRepair, R.settings.autoRepairGuild = true, true
  local paidByGuild
  env.CanMerchantRepair = function() return true end
  env.GetRepairAllCost = function() return 5000, true end
  env.CanGuildBankRepair = function() return true end
  env.GetMoney = function() return 100000 end
  env.RepairAllItems = function(guild) paidByGuild = guild and true or false end
  env.GetGuildBankWithdrawMoney = function() return 1000 end
  R.Junk:AutoRepair()
  assert(paidByGuild == false, "limit too low: own gold")
  env.GetGuildBankWithdrawMoney = function() return -1 end
  R.Junk:AutoRepair()
  assert(paidByGuild == true, "unlimited: guild")
end)

test("settings import keeps categories after a missing index", function()
  local env, R = boot()
  assert(R:ImportSettings("RUM1;cat1.name=A;cat1.query=linen;cat3.name=C;cat3.query=#boe"))
  assert(#R.db.categories == 2 and R.db.categories[2].name == "C", "got " .. #R.db.categories)
end)

test("Can I Mog It? gets slot coordinates only for live views", function()
  local seen = {}
  local env, R = boot(function(e)
    e.CanIMogIt = { GetTooltipText = function(_, link, bag, slot) seen[#seen + 1] = { bag, slot }; return "ok" end }
  end)
  env.__addItem(0, 1, 300, 1, { name = "Helm", equip = "INVTYPE_HEAD", class = 4 })
  R.Data:ScanInventory()
  local e = { link = env.__bags[0][1].link, id = 300, count = 1, bag = 0, slot = 1, slots = { { 0, 1 } }, vals = {} }
  R.Items:Prepare(e, R.Data.me, true, true)
  R.Columns.byKey.cimi.value(e)
  R.Items:Prepare(e, R.Data.me, false, false)
  R.Columns.byKey.cimi.value(e)
  assert(seen[1][1] == 0 and seen[1][2] == 1, "live gets bag/slot")
  assert(seen[2][1] == nil and seen[2][2] == nil, "cached gets none")
end)

---------------------------------------------------------------------------
-- 1.9.0: features adapted from other bag addons
---------------------------------------------------------------------------
local function setsEnv(e)
  e.C_EquipmentSet = {
    GetEquipmentSetIDs = function() return { 1, 2 } end,
    GetEquipmentSetInfo = function(id) return id == 1 and "Tank" or "Fishing" end,
    GetItemIDs = function(id) return id == 1 and { [1] = 400, [5] = 401 } or { [16] = 402, [1] = 400 } end,
  }
end

test("equipment sets: #set and set:name search; set items are never sold", function()
  local env, R = boot(setsEnv)
  env.__addItem(0, 1, 400, 1, { name = "Helm", quality = 0, sell = 100 })
  env.__addItem(0, 2, 402, 1, { name = "Pole", quality = 1, sell = 100 })
  env.__addItem(0, 3, 403, 1, { name = "Rag", quality = 0, sell = 100 })
  R.Data:ScanInventory()
  local function e(id) return { link = "x", id = id, count = 1, lname = "x" } end
  assert(R.Search:Matches("#set", e(400)) and not R.Search:Matches("#set", e(403)))
  assert(R.Search:Matches("set:tank", e(400)) and R.Search:Matches("set:fish", e(400)), "item in two sets")
  assert(not R.Search:Matches("set:tank", e(402)) and R.Search:Matches("set:fishing", e(402)))
  env.MerchantFrame.shown = true
  local list = R.Junk:Collect()
  assert(#list == 1 and list[1][2] == 3, "only the non-set grey sells, got " .. #list)
  assert(#R.Items:SetList() == 2)
end)

test("plugin API: keyword, category and column; plugin errors are contained", function()
  local env, R = boot()
  open(env, R)
  assert(R:GetAPIVersion() == 1)
  assert(R:RegisterSearchKeyword("cheap", function(e) return (e.info and e.info.sell or 0) < 20 end))
  assert(not R:RegisterSearchKeyword("junk", function() return true end), "built-ins are protected")
  assert(R:RegisterSearchKeyword("boom", function() error("plugin bug") end))
  env.__addItem(0, 1, 500, 1, { name = "Pebble", sell = 5 })
  env.__addItem(0, 2, 501, 1, { name = "Gem", sell = 5000 })
  env.__ev("BAG_UPDATE", 0); env.__ev("BAG_UPDATE_DELAYED"); env.__settle(4)
  local id = R:RegisterCategory("cheap", "Cheap stuff", nil, function(e) return R.Search:Matches("#cheap", e) end)
  assert(id == "plugin:cheap" and R.Categories:Get(id))
  R:RegisterColumn({ key = "plug", title = "Plug", value = function(e) return e.count * 2 end })
  assert(not R:RegisterColumn({ key = "plug", title = "Dup", value = function() end }), "duplicate key")
  env.__settle(4)
  assert(R.UI.catCounts[id] == 1, "plugin category count " .. tostring(R.UI.catCounts[id]))
  assert(R.Columns.byKey.plug and R.Columns:ValueOf("plug", R.UI.entries[1]) == 2)
  R.UI.search = "#boom"; R:RequestRefresh(); env.__settle(4)
  assert(#R.UI.entries == 0 and not env.__errors, "erroring keyword matches nothing, no error")
  R:UnregisterCategory("cheap")
  assert(not R.Categories:Get(id))
end)

test("currencies: backpack-tracked currencies are stored and shown in the footer", function()
  local env, R = boot(function(e)
    e.C_CurrencyInfo = { GetBackpackCurrencyInfo = function(i)
      if i == 1 then return { name = "Honor", quantity = 1234, iconFileID = 111, currencyTypesID = 1 } end
      if i == 2 then return { name = "Marks", quantity = 7, iconFileID = 222, currencyTypesID = 2 } end
    end }
  end)
  open(env, R)
  local cur = R.Data.me.currencies
  assert(#cur == 2 and cur[1].q == 1234 and cur[2].n == "Marks")
  local txt = R.UI.currencyText:GetText()
  assert(txt:find("1234", 1, true) and txt:find("|T222:0|t 7", 1, true), txt)
  R.settings.showCurrencies = false; R.UI:UpdateFooter()
  assert(R.UI.currencyText:GetText() == "")
  local _, R2 = boot(function(e)
    e.RummageDB = { version = 4, settings = {}, chars = { ["Alt-R"] = { containers = {}, currencies = { "bad", { n = "Ok", q = 3 }, { n = 5 } } } } }
  end)
  local c2 = R2.db.chars["Alt-R"].currencies
  assert(#c2 == 1 and c2[1].n == "Ok", "sanitizer keeps only valid entries")
end)

test("transfer to mail: Send tab open adds listed unbound items, stops when full", function()
  local env, R = boot()
  open(env, R)
  env.MailFrame = env.CreateFrame("Frame", "MailFrame"); env.MailFrame.shown = true
  env.SendMailFrame = env.CreateFrame("Frame", "SendMailFrame"); env.SendMailFrame.shown = true
  env.ATTACHMENTS_MAX_SEND = 1
  local attached = {}
  env.GetSendMailItem = function(i) if attached[i] then return "Item", 1, 1, attached[i].count end end
  env.GetSendMailItemLink = function(i) return attached[i] and attached[i].link end
  env.ClickSendMailItemButton = function(i)
    local p = env.__picked; local item = env.__bags[p[1]][p[2]]
    attached[i] = { p[1], p[2], link = item.link, count = item.count }; env.__bags[p[1]][p[2]] = nil
  end
  env.__addItem(0, 1, 600, 1, { name = "Ore" })
  env.__addItem(0, 2, 601, 1, { name = "Bar" })
  env.__addItem(0, 3, 602, 1, { name = "Gem" })
  env.__ev("BAG_UPDATE", 0); env.__ev("BAG_UPDATE_DELAYED"); env.__settle(4)
  assert(R.Mover:OpenTarget() == "mail")
  R.UI:UpdateFooter()
  assert(R.UI.btnTransfer:IsShown() and R.UI.transferTarget == "mail", "To Mail button")
  local boundE = R.UI.entries[1]
  boundE.bound = true               -- the first listed item is bound: skipped
  R.UI:DoTransfer()
  env.__tick(5)
  assert(attached[1] and not attached[2], "one attached")
  assert(not (attached[1][1] == boundE.bag and attached[1][2] == boundE.slot), "bound item skipped")
  assert(chatHas(env, "Requested 1 placement(s) in the mail; observed 1") and chatHas(env, "full"), "reports full")
  assert(not R.Mover:Busy())
  R.settings.transferTargets = false
  assert(R.Mover:OpenTarget() == nil, "setting off")
end)

---------------------------------------------------------------------------
-- 1.9.0: Guild Bank window
---------------------------------------------------------------------------
-- Fake guild vault: two tabs ("Mats": deposit, 2 withdrawals left; "Officer": no deposit).
local function guildEnv(e)
  local gb = { current = 1, queried = {}, closed = 0, cursor = false, items = { {}, {} },
    tabs = { { name = "Mats", icon = 111, view = true, dep = true, rem = 2 },
             { name = "Officer", icon = 222, view = true, dep = false, rem = 0 } } }
  e.__gb = gb
  e.GetGuildInfo = function() return "Lions", "Member", 3, nil end
  e.GetNumGuildBankTabs = function() return #gb.tabs end
  e.GetGuildBankTabInfo = function(t) local x = gb.tabs[t]; if x then return x.name, x.icon, x.view, x.dep, 5, x.rem end end
  e.GetGuildBankItemLink = function(t, s) local it = gb.items[t] and gb.items[t][s]; return it and it.link end
  e.GetGuildBankItemInfo = function(t, s)
    local it = gb.items[t] and gb.items[t][s]
    if it then return 134400, it.count, false, false, 1 end
  end
  e.QueryGuildBankTab = function(t) gb.queried[#gb.queried + 1] = t end
  e.GetCurrentGuildBankTab = function() return gb.current end
  e.SetCurrentGuildBankTab = function(t) gb.current = t end
  e.PickupGuildBankItem = function(t, s) gb.picked = { t, s } end
  e.AutoStoreGuildBankItem = function(t, s) gb.stored = { t, s } end
  e.GetGuildBankMoney = function() return 5000 end
  e.CloseGuildBankFrame = function() gb.closed = gb.closed + 1 end
  e.CursorHasItem = function() return gb.cursor end
  e.GuildBankFrame = e.CreateFrame("Frame", "GuildBankFrame")
  e.GuildBankFrame.SetParent = function(frame, parent)
    frame.parent = parent
    local hide = frame:GetScript("OnHide")
    if hide and frame:IsShown() and parent and not parent:IsShown() then hide(frame) end
  end
  e.GuildBankFrame.shown = false
  gb.add = function(tab, slot, id, count, name)
    e.__items[id] = { name = name or ("Item" .. id), quality = 1 }
    gb.items[tab][slot] = { link = "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. (name or ("Item" .. id)) .. "]|h|r", count = count or 1 }
  end
  gb.add(1, 1, 700, 20, "Copper Ore")
  gb.add(1, 2, 701, 1, "Lion Banner")
  gb.add(2, 1, 700, 5, "Copper Ore")
end

-- Opens the vault and answers every tab query.
local function openVault(env)
  env.__ev("GUILDBANKFRAME_OPENED"); env.__settle(2)
  for _ = 1, 3 do env.__ev("GUILDBANKBAGSLOTS_CHANGED"); env.__settle(2) end
end

test("guild bank: opens in its own window beside Bags, each with its own geometry", function()
  local env, R = boot(guildEnv)
  local Bags, Bank, Guild = R.UI, R.BankUI, R.GuildUI
  assert(Guild and Guild.frame and Guild.frame ~= Bags.frame and Guild.frame ~= Bank.frame, "third window")
  assert(Guild.view == "guild" and not env.GuildBankFrame.rummageHidden, "native vault stays available before live data")
  assert(not Bags.frame:IsShown())
  openVault(env)
  assert(Guild.frame:IsShown() and Bags.frame:IsShown(), "vault opens Guild Bank and Bags")
  assert(env.GuildBankFrame.rummageHidden, "Blizzard hides only when Rummage can show live items")
  assert(Guild.frame:GetRight() <= Bags.frame:GetLeft(), "Guild Bank sits left of Bags")
  -- independent geometry
  Guild.frame:SetSize(700, 450)
  Guild:SavePosition()
  assert(R.settings.guild.width == 700 and R.settings.guild.height == 450, "guild geometry stored apart")
  assert(R.settings.width ~= 700 and (not R.settings.bank or R.settings.bank.width ~= 700), "bags/bank untouched")
  Bags.frame:SetSize(820, 500); Bags:SavePosition()
  assert(R.settings.guild.width == 700 and R.settings.width == 820)
  Guild:ResetPosition()
  assert(R.settings.guild.width == R.defaults.width and R.settings.width == 820, "guild reset leaves bags alone")
  -- Bank and Guild Bank can be open together with Bags
  Bank:Open(); env.__settle(2)
  assert(Bank.frame:IsShown() and Guild.frame:IsShown() and Bags.frame:IsShown())
  Bank:Close()
  -- closing Bags keeps the vault open when sync is off; leaving the vault closes what it opened
  R.settings.syncWindows = false
  Bags:Close()
  assert(env.__gb.closed == 0, "closing Bags must not close the vault")
  env.__ev("GUILDBANKFRAME_CLOSED"); env.__settle(2)
  assert(not Guild.frame:IsShown(), "leaving closes the Guild Bank window")
  openVault(env)
  assert(Bags.frame:IsShown(), "Bags reopened beside it")
  env.__ev("GUILDBANKFRAME_CLOSED"); env.__settle(2)
  assert(not Bags.frame:IsShown(), "Bags closes again when the visit opened it")
  openVault(env)
  Guild:Close()
  assert(env.__gb.closed == 1, "closing the Guild Bank window closes the vault")
  -- setting: don't open Bags beside it
  env.__ev("GUILDBANKFRAME_CLOSED"); env.__settle(2)
  Bags:Close()
  R.settings.guildOpenBags = false
  openVault(env)
  assert(Guild.frame:IsShown() and not Bags.frame:IsShown(), "guildOpenBags off")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("guild bank: late tab data keeps the default vault until a live scan", function()
  local env, R = boot(guildEnv)
  local gb, native = env.__gb, env.GuildBankFrame
  local parent, onHide = env.UIParent, function() gb.closed = gb.closed + 1 end
  native:SetParent(parent)
  native:SetScript("OnHide", onHide)
  native:Show()
  local canRead = false
  env.GetNumGuildBankTabs = function() return canRead and #gb.tabs or 0 end
  env.__ev("ADDON_LOADED", "Blizzard_GuildBankUI"); env.__settle(2)
  env.__ev("GUILDBANKFRAME_OPENED"); env.__settle(2)
  assert(#gb.queried == 0 and native:GetParent() == parent and native:IsShown(), "default vault not hidden early")
  assert(not R.GuildUI.frame:IsShown(), "no empty replacement window")
  canRead = true
  env.__ev("GUILDBANK_UPDATE_TABS"); env.__settle(2)
  assert(#gb.queried == 1 and gb.queried[1] == 1, "late metadata starts the tab query")
  assert(not native.rummageHidden, "a query alone does not hide the vault")
  env.__ev("GUILDBANKBAGSLOTS_CHANGED"); env.__settle(4)
  assert(R.GuildUI.frame:IsShown() and native.rummageHidden, "live items permit the replacement")
  assert(native:GetScript("OnHide") == onHide and gb.closed == 0, "handoff preserves OnHide without closing the vault")
  env.__ev("GUILDBANKFRAME_CLOSED"); env.__settle(4)
  assert(not native.rummageHidden and native:GetParent() == parent, "close returns the native parent")
  assert(native:GetScript("OnHide") == onHide and gb.closed == 0, "close never calls the native handler a second time")
end)

test("guild bank: missing item reads, auto-open off, and empty tabs preserve the default vault", function()
  local env, R = boot(guildEnv)
  local native = env.GuildBankFrame
  native:SetParent(env.UIParent)
  native:Show()
  env.__gb.items[1] = {}
  openVault(env)
  assert(not native.rummageHidden and native:GetParent() == env.UIParent, "empty selected tab leaves native visible")
  assert(not R.GuildUI.frame:IsShown(), "an item on another tab does not take over the current one")
  R.GuildUI:Open(); env.__settle(3)
  R.GuildUI:Close(); env.__settle(3)
  assert(env.__gb.closed == 0, "closing additive window leaves native vault open")
  env.__ev("GUILDBANKFRAME_CLOSED"); env.__settle(3)
  env.__gb.add(1, 1, 700, 2, "Copper Ore")
  R.settings.autoOpen.guild = false
  openVault(env)
  assert(not native.rummageHidden and not R.GuildUI.frame:IsShown(), "no handoff with auto-open off")
  env.__ev("GUILDBANKFRAME_CLOSED"); env.__settle(3)
  R.settings.autoOpen.guild = true
  env.GetGuildBankItemLink = function() error("Unavailable item read") end
  openVault(env)
  assert(not native.rummageHidden, "failed API reads do not hide the default vault")
end)


test("guild bank: switching to an empty tab restores Blizzard without closing the vault", function()
  local env, R = boot(guildEnv)
  local native, gb = env.GuildBankFrame, env.__gb
  native:SetParent(env.UIParent)
  native:SetScript("OnHide", function() gb.closed = gb.closed + 1 end)
  native:Show()
  gb.items[2] = {}
  openVault(env)
  assert(native.rummageHidden and gb.closed == 0, "populated tab takes over safely")
  R.GuildUI:SetGuildTab(2); env.__settle(4)
  assert(not native.rummageHidden and native:GetParent() == env.UIParent and gb.closed == 0,
    "empty tab restores the default frame without closing the session")
  R.GuildUI:SetGuildTab(1); env.__settle(4)
  assert(native.rummageHidden and gb.closed == 0, "return to populated tab takes over again")
end)


test("guild bank: tabs are queried one by one, scanned and cached per guild", function()
  local env, R = boot(guildEnv)
  env.__ev("GUILDBANKFRAME_OPENED"); env.__settle(2)
  assert(#env.__gb.queried == 1 and env.__gb.queried[1] == 1, "current tab queried first")
  env.__ev("GUILDBANKBAGSLOTS_CHANGED"); env.__settle(2)
  assert(env.__gb.queried[2] == 2 and R.GuildBank:IsLoaded(1) and not R.GuildBank:IsLoaded(2), "then the next")
  env.__ev("GUILDBANKBAGSLOTS_CHANGED"); env.__settle(2)
  local g = R.db.guilds["Lions-TestRealm"]
  assert(g and g.name == "Lions" and g.money == 5000 and g.numTabs == 2, "record")
  assert(g.containers[1001].name == "Mats" and g.containers[1001].slots[1].c == 20, "tab 1 scanned")
  assert(g.containers[1002].slots[1].i == 700, "tab 2 scanned")
  local Guild = R.GuildUI
  assert(Guild.bagFilter == 1001, "opens on the vault's current tab")
  R.settings.rememberCategory = false
  Guild:Close(); env.__gb.closed = 0
  env.__ev("GUILDBANKFRAME_CLOSED"); env.__settle(2)
  env.__gb.current = 2
  env.__ev("GUILDBANKFRAME_OPENED"); env.__settle(2)
  env.__ev("GUILDBANKBAGSLOTS_CHANGED"); env.__settle(2)
  env.__ev("GUILDBANKBAGSLOTS_CHANGED"); env.__settle(2)
  assert(Guild.frame:IsShown() and Guild.bagFilter == 1002, "current tab kept with rememberCategory off")
  R.settings.rememberCategory = true
  env.__gb.current = 1
  Guild:SetGuildTab(nil); env.__settle(4)
  assert(#Guild.entries == 2, "all tabs, ore combined: " .. #Guild.entries)
  -- tab selector
  Guild:SetGuildTab(2); env.__settle(4)
  assert(env.__gb.current == 2 and #Guild.entries == 1 and Guild.tabGuild.text:GetText() == "Officer", "tab 2 selected")
  -- tooltip lists the guild bank count
  local tt = env.GameTooltip
  tt.__lines = nil; tt.rummageID = nil
  R.Tooltip:Add(tt, "|cffffffff|Hitem:700::::::::60:::::|h[Copper Ore]|h|r")
  local found = false
  for _, l in ipairs(tt.__lines or {}) do if l:find("Lions", 1, true) and l:find("25", 1, true) then found = true end end
  assert(found, "guild count in tooltip")
  R.settings.tooltipGuildCounts = false; R:Fire("DATA_CHANGED")
  tt.__lines = nil; tt.rummageID = nil
  R.Tooltip:Add(tt, "|cffffffff|Hitem:700::::::::60:::::|h[Copper Ore]|h|r")
  assert(not tt.__lines, "setting off")
  -- sanitizer keeps valid records and drops garbage
  local _, R2 = boot(function(e)
    e.RummageDB = { version = 4, settings = {}, chars = {}, guilds = {
      ["Ok-R"] = { name = "Ok", containers = { [1001] = { size = 98, slots = { [1] = { l = "x", c = 1 }, [500] = { l = "y", c = 1 }, [2] = "bad" } }, [5] = { slots = {} } } },
      ["Bad-R"] = { containers = {} }, [7] = { name = "n" } } }
  end)
  local ok = R2.db.guilds["Ok-R"]
  assert(ok and not R2.db.guilds["Bad-R"] and not R2.db.guilds[7], "garbage records dropped")
  assert(ok.containers[1001].slots[1] and not ok.containers[1001].slots[500] and not ok.containers[1001].slots[2] and not ok.containers[5])
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("guild bank: dropping a cursor item from Bags deposits into a free slot of the tab", function()
  local env, R = boot(guildEnv)
  openVault(env)
  local Guild = R.GuildUI
  env.__gb.cursor = true
  Guild:SetGuildTab(1); env.__settle(2)
  Guild.list.scripts.OnReceiveDrag(Guild.list)
  assert(env.__gb.picked and env.__gb.picked[1] == 1 and env.__gb.picked[2] == 3, "first free slot of tab 1")
  -- the tab icons in the footer accept drops too
  env.__gb.picked = nil
  Guild:UpdateFooter()
  local btn = Guild.bagButtons[1]
  assert(btn and btn.bag == 1001)
  btn.scripts.OnReceiveDrag(btn)
  assert(env.__gb.picked and env.__gb.picked[2] == 3, "deposit via tab icon")
  -- no deposit rights on tab 2
  env.__gb.picked = nil
  Guild:SetGuildTab(2); env.__settle(2)
  Guild:DropCursorItem()
  assert(not env.__gb.picked and chatHas(env, "can't deposit"), "deposit refused")
  -- a full tab is reported
  Guild:SetGuildTab(1)
  for s = 1, 98 do if not env.__gb.items[1][s] then env.__gb.add(1, s, 800 + s) end end
  Guild:DropCursorItem()
  assert(not env.__gb.picked and chatHas(env, "full"), "full tab")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("guild bank: right-click and drag withdraw to the bags within the limits", function()
  local env, R = boot(guildEnv)
  openVault(env)
  local Guild = R.GuildUI
  Guild:SetGuildTab(1); env.__settle(4)
  local banner
  for _, e in ipairs(Guild.entries) do if e.id == 701 then banner = e end end
  assert(banner and banner.bag == 1001 and banner.slot == 2)
  Guild:GuildClick(banner, "RightButton")
  assert(env.__gb.stored and env.__gb.stored[1] == 1 and env.__gb.stored[2] == 2, "auto-stored into bags")
  assert(R.GuildBank:Limits(1).remaining == 1, "local withdrawal count")
  -- drag picks the item up (drop it on Bags to finish)
  Guild:GuildDrag(banner)
  assert(env.__gb.picked and env.__gb.picked[2] == 2, "drag picks up")
  -- setting: right-click picks up / does nothing
  env.__gb.stored, env.__gb.picked = nil, nil
  R.settings.guildRightClick = "cursor"
  Guild:GuildClick(banner, "RightButton")
  assert(env.__gb.picked and not env.__gb.stored)
  R.settings.guildRightClick = "none"; env.__gb.picked = nil
  Guild:GuildClick(banner, "RightButton")
  assert(not env.__gb.picked and not env.__gb.stored)
  R.settings.guildRightClick = "bags"
  -- no withdrawals left
  R.GuildBank:Limits(1).remaining = 0
  Guild:GuildClick(banner, "RightButton")
  assert(not env.__gb.stored and chatHas(env, "No withdrawals left"), "limit enforced")
  -- footer shows the limit
  R.GuildBank:Limits(1).remaining = 3
  Guild:UpdateFooter()
  assert(Guild.cachedText:GetText():find("3 withdrawals left", 1, true), Guild.cachedText:GetText())
  -- full bags
  R.GuildBank:Limits(1).remaining = 5
  for s = 1, 8 do env.__addItem(0, s, 900 + s, 1) end
  R.Data:ScanInventory()
  Guild:GuildClick(banner, "RightButton")
  assert(not env.__gb.stored and chatHas(env, "bags are full"), "full bags")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("guild bank: away from the vault the cached view is view-only", function()
  local env, R = boot(guildEnv)
  openVault(env)
  env.__ev("GUILDBANKFRAME_CLOSED"); env.__settle(2)
  local Guild = R.GuildUI
  env.SlashCmdList.RUMMAGE("guild"); env.__settle(4)
  assert(Guild.frame:IsShown() and not Guild:GuildLive(), "opened from cache")
  Guild:SetGuildTab(nil); env.__settle(4)
  assert(#Guild.entries == 2, "cached items listed")
  env.__gb.cursor = true
  Guild:GuildClick(Guild.entries[1], "RightButton")
  Guild:GuildDrag(Guild.entries[1])
  Guild:DropCursorItem()
  assert(not env.__gb.stored and not env.__gb.picked, "no item actions while away")
  Guild:UpdateFooter()
  assert(Guild.cachedText:GetText():find("Cached guild bank", 1, true), Guild.cachedText:GetText())
  assert(not Guild.btnTransfer:IsShown() and not Guild.btnRestack:IsShown(), "no footer actions")
  -- a character outside any guild still sees the cache, and the guild menu lists it
  env.GetGuildInfo = function() return nil end
  R:RequestRefresh(); env.__settle(4)
  Guild:ShowGuildMenu(Guild.charBtn)
  Guild.guildKey = "Lions-TestRealm"; R:RequestRefresh(); env.__settle(4)
  assert(#Guild.entries == 2 and Guild:Char().name == "Lions", "cached guild selectable")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("guild bank: stale combined rows cannot withdraw a replacement or changed stack", function()
  for _, change in ipairs({ "link", "count" }) do
    local env, R = boot(guildEnv); openVault(env)
    R.settings.combineStacks = true
    R.GuildUI:SetGuildTab(nil); env.__settle(3)
    local ore
    for _, e in ipairs(R.GuildUI.entries) do if e.id == 700 then ore = e end end
    assert(ore and ore.count == 25, "combined row contains both physical stacks")
    if change == "link" then env.__gb.add(1, 1, 799, 20)
    else env.__gb.items[1][1].count = 19 end
    R.GuildUI:GuildClick(ore, "RightButton")
    R.GuildUI:GuildDrag(ore)
    assert(not env.__gb.stored and not env.__gb.picked, "stale row dispatched " .. change)
    assert(R.GuildBank:Limits(1).remaining == 2)
  end
  local env, R = boot(guildEnv); openVault(env)
  R.settings.combineStacks = true; R.GuildUI:SetGuildTab(nil); env.__settle(3)
  local ore
  for _, e in ipairs(R.GuildUI.entries) do if e.id == 700 then ore = e end end
  R.GuildUI:GuildClick(ore, "RightButton")
  assert(env.__gb.stored and env.__gb.stored[2] == 1, "unchanged combined row dispatches its first physical stack")
end)

test("cached characters sanitize malformed slots and traverse sparse future capacity within a fixed instruction budget", function()
  for _, size in ipairs({ math.huge, 0/0, 1000000000000, 2.5, -1 }) do
    local env, R = boot(function(e)
      e.RummageDB = { chars = { ["Cached-Elsewhere"] = { name = "Cached", realm = "Elsewhere", containers = {
        [0] = { size = size, slots = {
          [1] = { l = "item:700", i = math.huge, c = 2 }, [1000] = { l = "item:701", i = 0/0, c = 3 },
          [2] = { l = "item:702", i = 702, c = math.huge }, [3] = { l = "item:703", c = 0/0 },
          [4] = { l = "item:704", c = -1 }, [5] = { l = "item:705", c = 1.5 }, [6] = { l = "item:706", c = 0 },
          [0] = { l = "item:707", c = 1 }, [-1] = { l = "item:708", c = 1 },
          [1.5] = { l = "item:709", c = 1 }, [math.huge] = { l = "item:710", c = 1 },
        } },
      } } } }
    end)
    local c = assert(R.db.chars["Cached-Elsewhere"])
    local rec = c.containers[0]
    assert(rec.size == (size == 1000000000000 and size or 1000), "invalid size recovered from retained records")
    local count = 0; for _ in pairs(rec.slots) do count = count + 1 end
    assert(count == 2 and rec.slots[1].i == 700 and rec.slots[1000].i == 701, "invalid records removed and IDs recovered")
    local function exhausted() error("cached traversal exceeded instruction budget") end
    debug.sethook(exhausted, "", 100000)
    local ok, entries = pcall(R.Items.Build, R.Items, c, "bags", {})
    debug.sethook()
    assert(ok, tostring(entries))
    assert(#entries == 2 and entries[1].slot == 1 and entries[2].slot == 1000, "sparse records retain physical ordering")
    assert(entries[1].count == 2 and entries[2].count == 3)
  end
end)

test("tooltip count cache follows profile import and realm changes without inventory events", function()
  local env, R = boot(guildEnv); openVault(env)
  R.db.chars["Remote-Other"] = { name = "Remote", realm = "Other", containers = {
    [0] = { size = 1, slots = { [1] = { l = "item:700", i = 700, c = 7 } } },
  }, equipped = {}, mail = {} }
  R:Fire("DATA_CHANGED")
  local tt, link = env.GameTooltip, "item:700"
  local function lines()
    tt.__lines, tt.rummageID = nil, nil
    R.Tooltip:Add(tt, link)
    local before = #(tt.__lines or {})
    R.Tooltip:Add(tt, link)
    assert(#(tt.__lines or {}) == before, "same tooltip is never duplicated")
    return table.concat(tt.__lines or {}, "\n")
  end
  R.settings.tooltipRealmOnly, R.settings.tooltipGuildCounts = false, true
  R:SaveProfile("All Counts")
  local text = lines(); assert(text:find("Remote", 1, true) and text:find("Lions", 1, true))
  assert(R:ImportSettings("RUM1;tooltipRealmOnly=1;tooltipGuildCounts=0"))
  text = lines(); assert(not text:find("Remote", 1, true) and not text:find("Lions", 1, true), "import updates cached counts")
  assert(R:ApplyProfile("All Counts"))
  text = lines(); assert(text:find("Remote", 1, true) and text:find("Lions", 1, true), "profile updates cached counts")
  R.settings.tooltipRealmOnly = true
  lines()
  env.GetRealmName = function() return "Other" end
  text = lines(); assert(text:find("Remote", 1, true) and not text:find("Lions", 1, true), "realm updates cached counts")
end)

test("guild bank: mutation boundaries reject combat busy cursor locks and unavailable APIs", function()
  for _, mode in ipairs({ "combat", "mover", "sale", "buyback", "restock", "cursor", "locked", "info", "link", "pickup", "store", "throwPickup", "throwStore", "badTab", "badSlot" }) do
    local env, R = boot(guildEnv); openVault(env)
    local GB, tab, slot = R.GuildBank, 1, 1
    local link = env.__gb.items[1][1].link
    if mode == "combat" then env.__combat = true
    elseif mode == "mover" then R.Mover:Show()
    elseif mode == "sale" then R.Junk.ticker = {}
    elseif mode == "buyback" then R.Buyback.operation = {}
    elseif mode == "restock" then R.Restock.operation = {}
    elseif mode == "cursor" then env.__gb.cursor = true
    elseif mode == "locked" then env.GetGuildBankItemInfo = function() return 134400, 20, true end
    elseif mode == "info" then env.GetGuildBankItemInfo = false
    elseif mode == "link" then env.GetGuildBankItemLink = false
    elseif mode == "pickup" then env.PickupGuildBankItem = false; env.AutoStoreGuildBankItem = false
    elseif mode == "store" then env.AutoStoreGuildBankItem = false; env.PickupGuildBankItem = false
    elseif mode == "throwPickup" then env.AutoStoreGuildBankItem = false; env.PickupGuildBankItem = function() error("unavailable") end
    elseif mode == "throwStore" then env.AutoStoreGuildBankItem = function() error("unavailable") end
    elseif mode == "badTab" then tab = 1.5
    elseif mode == "badSlot" then slot = 0 end
    assert(not GB:Withdraw(tab, slot, "bags", link, 20), "withdraw accepted " .. mode)
    assert(not env.__gb.stored and not env.__gb.picked, "withdraw dispatched " .. mode)
    assert(GB:Limits(1).remaining == 2, "withdraw allowance changed " .. mode)
  end
  for _, mode in ipairs({ "combat", "mover", "sale", "buyback", "restock", "pickup", "throwPickup", "info", "throwInfo", "link", "throwLink", "badTab" }) do
    local env, R = boot(guildEnv); openVault(env); env.__gb.cursor = true
    if mode == "combat" then env.__combat = true
    elseif mode == "mover" then R.Mover:Show()
    elseif mode == "sale" then R.Junk.ticker = {}
    elseif mode == "buyback" then R.Buyback.operation = {}
    elseif mode == "restock" then R.Restock.operation = {}
    elseif mode == "pickup" then env.PickupGuildBankItem = false
    elseif mode == "throwPickup" then env.PickupGuildBankItem = function() error("unavailable") end
    elseif mode == "info" then env.GetGuildBankItemInfo = false
    elseif mode == "throwInfo" then env.GetGuildBankItemInfo = function() error("unavailable") end
    elseif mode == "link" then env.GetGuildBankItemLink = false
    elseif mode == "throwLink" then env.GetGuildBankItemLink = function() error("unavailable") end end
    assert(not R.GuildBank:Deposit(mode == "badTab" and 1.5 or 1), "deposit accepted " .. mode)
    assert(not env.__gb.picked, "deposit dispatched " .. mode)
  end
end)

-- Cached bank (this character) and cached guild banks (own guild and an alt's guild).
local function cachedEnv(e)
  guildEnv(e)
  e.__items[710] = { name = "Bank Gem", quality = 2 }
  e.__items[720] = { name = "Wolf Pelt", quality = 1 }
  local function link(id, n) return "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. n .. "]|h|r" end
  e.RummageDB = { version = 4, settings = {}, chars = {
      ["Tester-TestRealm"] = { name = "Tester", realm = "TestRealm", containers = {
        [-1] = { size = 4, slots = { [1] = { l = link(700, "Copper Ore"), c = 3, i = 700 }, [2] = { l = link(710, "Bank Gem"), c = 1, i = 710 } } } } },
      ["Alt-TestRealm"] = { name = "Alt", realm = "TestRealm", guildKey = "Wolves-TestRealm", containers = {} } },
    guilds = {
      ["Lions-TestRealm"] = { name = "Lions", realm = "TestRealm", lastSeen = 900, numTabs = 1, containers = {
        [1001] = { name = "Mats", size = 98, slots = { [1] = { l = link(700, "Copper Ore"), c = 20, i = 700 } } } } },
      ["Wolves-TestRealm"] = { name = "Wolves", realm = "TestRealm", numTabs = 1, containers = {
        [1001] = { name = "Pelts", size = 98, slots = { [4] = { l = link(720, "Wolf Pelt"), c = 7, i = 720 } } } } } } }
end

test("away from the bank: Bags header buttons open the cached Bank and Guild Bank, view-only", function()
  local env, R = boot(cachedEnv)
  local Bags, Bank, Guild = R.UI, R.BankUI, R.GuildUI
  open(env, R)
  assert(Bags.tabBank:IsShown() and Bags.tabGuildToggle:IsShown(), "header buttons in Bags")
  Bags.tabBank:Click(); env.__settle(4)
  assert(Bank.frame:IsShown() and Bags.frame:IsShown() and Bags.tabBank.active, "Bank opened beside Bags")
  assert(Bank.frame:GetRight() <= Bags.frame:GetLeft(), "Bank left of Bags")
  assert(#Bank.entries == 2 and not Bank:Interactive(), "cached, non-interactive bank")
  assert(Bank.cachedText:GetText() == R.L.cachedBank, Bank.cachedText:GetText())
  Bags.tabGuildToggle:Click(); env.__settle(4)
  assert(Guild.frame:IsShown() and Bags.tabGuildToggle.active, "Guild Bank opened")
  assert(#Guild.entries == 1 and Guild:Char().name == "Lions" and not Guild:GuildLive(), "cached, non-interactive guild bank")
  assert(Guild.cachedText:GetText():find("Cached guild bank", 1, true), Guild.cachedText:GetText())
  -- drops and clicks do nothing but explain; no live API is touched
  env.__gb.cursor = true
  env.__picked = nil
  Bank.list.scripts.OnReceiveDrag(Bank.list)
  Guild.list.scripts.OnReceiveDrag(Guild.list)
  Guild:GuildClick(Guild.entries[1], "RightButton")
  Guild:SetGuildTab(1); env.__settle(4)
  assert(not env.__picked and not env.__gb.picked and not env.__gb.stored, "no moves")
  assert(#env.__gb.queried == 0 and env.__gb.current == 1, "no QueryGuildBankTab / SetCurrentGuildBankTab away")
  assert(chatHas(env, "visit a banker") and chatHas(env, "open the guild vault"), "drop hints")
  -- the alt's guild follows the character chosen in Bags
  Bags.charKey = "Alt-TestRealm"; R:RequestRefresh(); env.__settle(4)
  assert(Guild:Char().name == "Wolves" and #Guild.entries == 1 and Guild.entries[1].id == 720, "alt's guild cache")
  Bags.charKey = nil; R:RequestRefresh(); env.__settle(4)
  -- toggling again closes them
  Bags.tabGuildToggle:Click(); Bags.tabBank:Click(); env.__settle(2)
  assert(not Guild.frame:IsShown() and not Bank.frame:IsShown() and not Bags.tabBank.active and not Bags.tabGuildToggle.active)
  assert(env.__gb.closed == 0, "closing cached windows never calls CloseGuildBankFrame")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("away from the bank: no cache shows the empty state; /rum guild and /rum bank open anywhere", function()
  local env, R = boot()
  env.SlashCmdList.RUMMAGE("guild"); env.__settle(4)
  local Guild, Bank = R.GuildUI, R.BankUI
  assert(Guild.frame:IsShown() and #Guild.entries == 0, "guild window opens without a cache")
  assert(Guild.emptyText:GetText() == R.L.notInGuild and Guild:Char().name == R.L.noGuild, Guild.emptyText:GetText())
  -- guild info arriving after login: the window names the guild even with nothing cached
  env.GetGuildInfo = function() return "Bears", "Member", 3, nil end
  env.__ev("PLAYER_GUILD_UPDATE"); env.__settle(4)
  assert(Guild:Char().name == "Bears" and Guild.charBtn.text:GetText():find("Bears", 1, true), "guild name shown")
  assert(R.Data.me.guildKey == "Bears-TestRealm" and Guild.emptyText:GetText() == R.L.emptyGuild)
  env.SlashCmdList.RUMMAGE("bank"); env.__settle(4)
  assert(Bank.frame:IsShown() and Bank.emptyText:GetText() == R.L.emptyBank, Bank.emptyText:GetText())
  -- an alt without a known guild shows the empty state too
  local env2, R2 = boot(cachedEnv)
  R2.UI.charKey = "Alt-TestRealm"
  R2.db.chars["Alt-TestRealm"].guildKey = nil
  R2.GuildUI:Open(); env2.__settle(4)
  assert(#R2.GuildUI.entries == 0 and R2.GuildUI.emptyText:GetText() == R2.L.emptyGuild)
  assert(R.L.slashUsage:find("guild", 1, true), "/rum guild documented")
  assert(not env.__errors and not env2.__errors, "errors")
end)

test("key bindings toggle the right window (Bindings.xml)", function()
  local env, R = boot()
  local f = io.open("Rummage/Bindings.xml", "r") or io.open("../Rummage/Bindings.xml", "r")
  assert(f, "Bindings.xml not found")
  local xml = f:read("*a"); f:close()
  local bodies = {}
  for name, body in xml:gmatch('<Binding name="([%w_]+)"[^>]*>(.-)</Binding>') do bodies[name] = body end
  local function run(name)
    local chunk = assert(loadstring(bodies[name], name))
    setfenv(chunk, env)
    chunk()
    env.__settle(2)
  end
  local Bags, Bank, Guild = R.UI, R.BankUI, R.GuildUI
  run("RUMMAGE_TOGGLE_BANK")
  assert(Bank.frame:IsShown() and not Bags.frame:IsShown(), "Toggle bank opens the Bank window, not Bags")
  run("RUMMAGE_TOGGLE_BANK")
  assert(not Bank.frame:IsShown(), "and closes it again")
  run("RUMMAGE_TOGGLE_GUILD")
  assert(Guild.frame:IsShown() and not Bags.frame:IsShown(), "Toggle guild bank")
  run("RUMMAGE_TOGGLE")
  assert(Bags.frame:IsShown(), "Toggle bags")
  for name in pairs(bodies) do
    assert(env["BINDING_NAME_" .. name], "label for " .. name)
  end
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

---------------------------------------------------------------------------
-- 1.9.1: Bank / Guild Bank dock beside Bags; columns never overflow
---------------------------------------------------------------------------
local function placeBags(R, x, top, scale)
  local f = R.UI.frame
  R.settings.scale = scale or 1
  f:SetScale(scale or 1)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", f.parent, "BOTTOMLEFT", x / (scale or 1), top / (scale or 1))
end

test("bank and guild bank open beside Bags with its height and scale", function()
  local env, R = boot(guildEnv)
  local Bags, Bank, Guild = R.UI, R.BankUI, R.GuildUI
  local rect = Bags.ScreenRect
  -- odd saved geometry, like a window scaled down and parked elsewhere
  R.settings.bank = { width = 900, height = 300, scale = 0.7, point = { "CENTER", "CENTER", 0, 0 } }
  R.settings.guild = { width = 460, height = 300, scale = 0.75, point = { "TOP", "TOP", 0, -20 } }
  Bank:ApplyPosition(); Guild:ApplyPosition()
  open(env, R)
  placeBags(R, 1230, 900, 1.05)
  Bank:Open(); env.__settle(2)
  local bl, bt, bw, bh = rect(Bags.frame)
  local kl, kt, kw, kh = rect(Bank.frame)
  assert(near(Bank.frame:GetScale(), 1.05) and near(kh, bh, 0.5) and near(kt, bt, 0.5), "same scale, height and top")
  assert(near(Bank.frame:GetWidth(), 680), "no wider than Bags: " .. Bank.frame:GetWidth())
  assert(near(kl + kw, bl - 6, 0.5), "directly left of Bags")
  -- guild bank goes beside them without covering either
  Guild:Open(); env.__settle(2)
  local gl, gt, gw = rect(Guild.frame)
  assert(gl + gw <= kl or gl >= bl + bw, "guild doesn't cover the bank or bags")
  assert(gl >= 0 and gl + gw <= 1920 and near(gt, bt, 0.5), "on screen, aligned: " .. gl)
  Guild:Close(); Bank:Close()
  -- Bags at the left edge: they open on its right
  placeBags(R, 20, 900, 1)
  Bank:Open(); env.__settle(2)
  bl, bt, bw = rect(Bags.frame)
  kl = rect(Bank.frame)
  assert(near(kl, bl + bw + 6, 0.5), "right of Bags when the left has no room")
  -- opening Bags pulls an open Bank beside it (sync off so closing Bags leaves Bank open)
  R.settings.syncWindows = false
  Bags:Close(); Bank.frame:ClearAllPoints(); Bank.frame:SetPoint("CENTER", Bank.frame.parent, "CENTER", 0, 0)
  placeBags(R, 1200, 900, 1)
  Bags:Open(); env.__settle(2)
  bl, bt = rect(Bags.frame)
  kl, kt, kw = rect(Bank.frame)
  assert(near(kl + kw, bl - 6, 0.5) and near(kt, bt, 0.5), "Bank re-docked when Bags opens")
  -- setting off: saved position is used
  Bank:Close()
  R.settings.dockBeside = false
  R.settings.bank.point = { "CENTER", "CENTER", 0, 0 }
  Bank:ApplyPosition()
  Bank:Open(); env.__settle(2)
  assert(Bank.frame:GetPoint() == "CENTER", "dockBeside off keeps the saved spot")
  -- vault opening docks too
  R.settings.dockBeside = true
  Bags:Close(); Bank:Close()
  openVault(env)
  bl = rect(Bags.frame)
  gl, gt, gw = rect(Guild.frame)
  assert(near(gl + gw, bl - 6, 0.5), "guild vault: Guild Bank beside Bags")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("columns that don't fit a narrow window are left out, never drawn past the edge", function()
  local env, R = boot()
  open(env, R)
  local UI = R.UI
  UI.frame:SetSize(460, 400); UI:Layout()
  local width = UI:ListWidth()
  local names = {}
  for _, L in ipairs(UI.colLayout) do
    names[#names + 1] = L.col.key
    if L.col.key ~= "name" then assert(L.x + L.w <= width + 2, L.col.key .. " overflows: " .. (L.x + L.w) .. " > " .. width) end
  end
  local hasName = false
  for _, k in ipairs(names) do if k == "name" then hasName = true end end
  assert(hasName, "name column kept")
  local wide = #UI.colLayout
  UI.frame:SetSize(1400, 400); UI:Layout()
  assert(#UI.colLayout >= wide, "wider window shows more columns")
  assert(UI.colhead.SetClipsChildren, "header clipped")
end)

test("categories are an icon rail; Bank and Guild Bank keep it on the edge away from Bags", function()
  local env, R = boot(guildEnv)
  local Bags, Bank, Guild = R.UI, R.BankUI, R.GuildUI
  assert(R.settings.compactSidebar == true, "icon rail by default")
  open(env, R)
  local b = Bags.catButtons[1]
  assert(b and not b.text.shown and b.count.shown and b.icon.width == 24, "icon only, count badge")
  assert(b.count:GetText() ~= nil, "count text")
  b.scripts.OnEnter(b)
  assert(env.GameTooltip:GetText() == b.cat.name, "name in the tooltip")
  assert(Bags.sidebar:GetPoint() == "TOPLEFT" and Bags:RailSide() == "LEFT", "Bags: rail on the left (layout A)")
  -- Bank docked left of Bags: rail on its left (outer) edge
  placeBags(R, 1230, 900, 1)
  Bank:Open(); env.__settle(4)
  assert(Bank:RailSide() == "LEFT" and Bank.sidebar:GetPoint() == "TOPLEFT", "bank left of Bags: rail left")
  Bank:Close()
  -- Bags at the left edge: Bank docks right, rail moves to its right edge, list on the Bags side
  placeBags(R, 20, 900, 1)
  Guild:Open(); env.__settle(4)
  assert(Guild:RailSide() == "RIGHT" and Guild.sidebar:GetPoint() == "TOPRIGHT", "guild right of Bags: rail right")
  local p, rel, rp = Guild.content:GetPoint(2)
  assert(p == "BOTTOMRIGHT" and rel == Guild.sidebar and rp == "BOTTOMLEFT", "list sits left of the rail")
  local gb = Guild.catButtons[1]
  assert(gb.bar:GetPoint() == "TOPRIGHT", "active bar on the outer edge")
  -- labelled sidebar still available
  R.settings.compactSidebar = false
  Bags:Layout(); Bags:UpdateSidebar()
  assert(Bags.catButtons[1].text.shown and Bags.addCatBtn.text:GetText() == "+ New category", "labels back")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("upgrading to DB v5 turns the icon rail on once", function()
  local _, R = boot(function(e)
    e.RummageDB = { version = 4, settings = { compactSidebar = false }, chars = {} }
  end)
  assert(R.settings.compactSidebar == true and R.db.version == 7, "migrated")
  local _, R2 = boot(function(e)
    e.RummageDB = { version = 5, settings = { compactSidebar = false }, chars = {} }
  end)
  assert(R2.settings.compactSidebar == false, "a later choice is kept")
end)

test("name column fills the window once the list's real width is known", function()
  local env, R = boot()
  open(env, R)
  local UI = R.UI
  local function nameW() for _, L in ipairs(UI.colLayout) do if L.col.key == "name" then return L.w end end end
  -- Layout ran before the list had a size: the name column falls back to its minimum
  UI.list:SetWidth(0); UI:ComputeColumns()
  local early = nameW()
  -- the list's anchors resolve to its real width: columns are recomputed, name fills it
  UI.list:SetWidth(900); env.__settle(2)
  local fixed = 0
  for _, L in ipairs(UI.colLayout) do if L.col.key ~= "name" then fixed = fixed + L.w + 4 end end
  assert(nameW() > early and nameW() >= 900 - 14 - fixed - 10, "name " .. nameW() .. " (was " .. early .. ")")
  -- the same width again does not recompute
  local v = UI.colVersion
  UI.list:SetWidth(900); env.__settle(2)
  assert(UI.colVersion == v, "no recompute for an unchanged width")
end)

---------------------------------------------------------------------------
-- 1.10.0: drag items onto categories, search grouping and quotes, #usable, #upgrade
---------------------------------------------------------------------------
local function entryFor(env, R, bag, slot, id, def)
  local link = env.__addItem(bag, slot, id, 1, def)
  local e = { link = link, id = id, count = 1, bag = bag, slot = slot, slots = {}, vals = {} }
  R.Items:Prepare(e, R.Data.me, true, true)
  return e
end

test("search: parentheses, ! on groups, quoted phrases; old syntax unchanged", function()
  local env, R = boot()
  local S = R.Search
  local cloth = entryFor(env, R, 0, 1, 501, { name = "Bolt of Linen Cloth", quality = 1, ilvl = 5, type = "Trade Goods", sub = "Cloth" })
  local band = entryFor(env, R, 0, 2, 502, { name = "Linen Bandage", quality = 1, ilvl = 8, type = "Consumable", sub = "Bandage" })
  local helm = entryFor(env, R, 0, 3, 503, { name = "Helm of the Bear", quality = 3, ilvl = 25, type = "Armor", sub = "Mail", equip = "INVTYPE_HEAD", class = 4, subclass = 3 })
  local blade = entryFor(env, R, 0, 4, 504, { name = "Epic Blade", quality = 4, ilvl = 15, type = "Weapon", sub = "Swords", equip = "INVTYPE_WEAPON", class = 2 })
  local rag = entryFor(env, R, 0, 5, 505, { name = "q:rare rag", quality = 0, ilvl = 1 })
  local function only(q, ...)
    local want = {}
    for _, e in ipairs({ ... }) do want[e] = true end
    for _, e in ipairs({ cloth, band, helm, blade, rag }) do
      local got = S:Matches(q, e)
      assert(got == (want[e] or false), q .. ": " .. e.name .. " gave " .. tostring(got))
    end
  end
  only('"linen cloth"', cloth)
  only('name:"of the bear"', helm)
  only("(q:rare | q:epic) ilvl>20", helm)
  only("(q:rare | q:epic) ilvl>10", helm, blade)
  only("!(linen | q:poor)", helm, blade)
  only('!"linen cloth" linen', band)
  only('"q:rare"', rag)                       -- quoted: literal text, not a field
  only("q:rare ilvl>20 | #junk", helm, rag)   -- unchanged OR-of-ANDs
  only("linen & cloth", cloth)
  only("(q:epic", blade)                      -- unclosed group closes at the end
  only("q:epic )", blade)                     -- stray ")" ignored
  only("((linen))", cloth, band)
end)

local function tipEnv(e)
  local orig = e.CreateFrame
  e.__red = {}
  e.CreateFrame = function(kind, name, ...)
    local f = orig(kind, name, ...)
    if name == "RummageUsableScanTooltip" then
      e.__tipScans = 0
      f.SetHyperlink = function(self, link) self.__id = tonumber(tostring(link):match("item:(%d+)")); e.__tipScans = e.__tipScans + 1 end
      f.NumLines = function() return 2 end
      e.RummageUsableScanTooltipTextLeft2 = {
        IsShown = function() return true end,
        GetText = function() return "Mail" end,
        GetTextColor = function() if e.__red[f.__id] then return 1, 0.12, 0.12 end return 1, 1, 1 end,
      }
    end
    return f
  end
end

test("#usable checks proficiency through the tooltip, cached per link", function()
  local env, R = boot(tipEnv)
  local mail = entryFor(env, R, 0, 1, 601, { name = "Mail Helm", ilvl = 20, req = 10, equip = "INVTYPE_HEAD", class = 4, subclass = 3 })
  local cloth = entryFor(env, R, 0, 2, 602, { name = "Cloth Cap", ilvl = 20, req = 10, equip = "INVTYPE_HEAD", class = 4, subclass = 1 })
  local high = entryFor(env, R, 0, 3, 603, { name = "Big Helm", ilvl = 60, req = 70, equip = "INVTYPE_HEAD", class = 4, subclass = 1 })
  env.__red[601] = true   -- "Mail" in red: can't wear mail
  assert(not R.Search:Matches("#usable", mail), "mail is not usable")
  assert(R.Search:Matches("#usable", cloth), "cloth is usable")
  assert(not R.Search:Matches("#usable", high), "level 70 item above level 60")
  local scans = env.__tipScans
  R.Search:Matches("#usable", mail); R.Search:Matches("#usable", cloth)
  assert(env.__tipScans == scans, "cached per link")
  env.__red[601] = nil
  env.__ev("SKILL_LINES_CHANGED")   -- learned mail
  assert(R.Search:Matches("#usable", mail) and env.__tipScans > scans, "re-checked after a skill change")
end)

test("#upgrade without Pawn uses the item-level rules against equipped gear", function()
  local env, R = boot(tipEnv)
  env.__items[700] = { name = "Old Helm", quality = 1, ilvl = 10, equip = "INVTYPE_HEAD", class = 4, subclass = 1 }
  env.__equipped = { [1] = "|cffffffff|Hitem:700::::::::60:::::|h[Old Helm]|h|r" }
  local better = entryFor(env, R, 0, 1, 701, { name = "New Helm", ilvl = 20, equip = "INVTYPE_HEAD", class = 4, subclass = 1 })
  local worse = entryFor(env, R, 0, 2, 702, { name = "Worse Helm", ilvl = 5, equip = "INVTYPE_HEAD", class = 4, subclass = 1 })
  local mail = entryFor(env, R, 0, 3, 703, { name = "Mail Helm", ilvl = 30, equip = "INVTYPE_HEAD", class = 4, subclass = 3 })
  local boots = entryFor(env, R, 0, 4, 704, { name = "Boots", ilvl = 3, equip = "INVTYPE_FEET", class = 4, subclass = 1 })
  local rag = entryFor(env, R, 0, 5, 705, { name = "Rag", ilvl = 30 })
  env.__red[703] = true
  assert(R.Search:Matches("#upgrade", better), "higher item level")
  assert(not R.Search:Matches("#upgrade", worse), "lower item level")
  assert(not R.Search:Matches("#upgrade", mail), "can't wear it")
  assert(R.Search:Matches("#upgrade", boots), "empty slot")
  assert(not R.Search:Matches("#upgrade", rag), "not gear")
  -- equipping something better re-evaluates
  env.__items[706] = { name = "Great Helm", quality = 1, ilvl = 50, equip = "INVTYPE_HEAD", class = 4, subclass = 1 }
  env.__equipped[1] = "|cffffffff|Hitem:706::::::::60:::::|h[Great Helm]|h|r"
  env.__ev("PLAYER_EQUIPMENT_CHANGED", 1)
  assert(not R.Search:Matches("#upgrade", better), "no longer an upgrade")
  R.settings.upgradeIlvlFallback = false
  assert(not R.Search:Matches("#upgrade", boots), "fallback off: Pawn only")
end)

test("drag an item onto a custom category adds it; built-ins refuse; + starts a category", function()
  local env, R = boot()
  open(env, R)
  local UI = R.UI
  local herb = entryFor(env, R, 0, 1, 801, { name = "Peacebloom", type = "Trade Goods" })
  local ore = entryFor(env, R, 0, 2, 802, { name = "Copper Ore", type = "Trade Goods" })
  local idx = R.Categories:AddCustom("Herbs", "")
  local cat = R.Categories:Get("custom" .. idx)
  assert(cat.filter(herb) and cat.filter(ore), "empty filter, no items: matches everything as before")
  local cleared = 0
  env.ClearCursor = function() cleared = cleared + 1 end
  env.CursorHasItem = function() return true end
  env.GetCursorInfo = function() return "item", 801, herb.link end
  assert(UI:DropOnCategory(cat))
  assert(R.db.categories[idx].items[801] and cleared == 1, "added, item returned to its slot")
  assert(cat.filter(herb) and not cat.filter(ore), "only the added item now")
  assert(chatHas(env, "Added"))
  UI:DropOnCategory(cat)
  assert(chatHas(env, "already in"))
  -- a filter and added items together: either matches
  R.db.categories[idx].query = "ore"
  assert(cat.filter(herb) and cat.filter(ore))
  -- built-in categories don't take items
  assert(UI:DropOnCategory(R.Categories:Get("trade")))
  assert(chatHas(env, "your own categories"))
  -- the sidebar button reacts to a drop
  R.Data:ScanInventory(); R:RequestRefresh(); env.__settle(4); UI.catOffset = 99; UI:UpdateSidebar()
  local btn
  for _, b in pairs(UI.catButtons) do if b.cat and b.cat.id == "custom" .. idx then btn = b end end
  assert(btn, "custom category button shown")
  R.Categories:RemoveItem(idx, 801)
  btn.scripts.OnReceiveDrag(btn)
  assert(R.db.categories[idx].items[801], "OnReceiveDrag adds")
  -- removing from the menu
  assert(R.Categories:RemoveItem(idx, 801) and R.db.categories[idx].items == nil)
  -- drop on "+": prompt, then a category holding just that item
  env.GetCursorInfo = function() return "item", 802, ore.link end
  UI.addCatBtn.scripts.OnReceiveDrag(UI.addCatBtn)
  assert(env.__popup and env.__popup.which == "RUMMAGE_NEW_CATEGORY" and tostring(env.__popup.args[1]):find("Copper Ore", 1, true))
  local dlg = { editBox = { GetText = function() return "Ores" end } }
  env.StaticPopupDialogs.RUMMAGE_NEW_CATEGORY.OnAccept(dlg)
  local n = #R.db.categories
  assert(R.db.categories[n].name == "Ores" and R.db.categories[n].query == "" and R.db.categories[n].items[802])
  assert(UI.category == "custom" .. n)
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("custom categories group into sections across configurable sidebar columns", function()
  local env, R = boot()
  open(env, R)
  R.Categories:AddCustom("Ores", "", nil, nil, "Materials")
  R.Categories:AddCustom("Herbs", "", nil, nil, "Materials")
  R.Categories:AddCustom("Potions", "", nil, nil, "Consumables")
  R:RequestRefresh()
  env.__settle(4)
  R.settings.categoryColumns = 2
  R.settings.sidebarSide = "right"
  R.UI.sidebar:SetHeight(520)
  R.UI:Layout()
  R.UI:UpdateSidebar()
  assert(R.UI:RailSide() == "RIGHT", "explicit rail side")
  assert(R.UI.sidebar:GetWidth() == 88, "two compact category bars")
  local sections, secondColumn = {}, false
  for _, b in pairs(R.UI.catHeaderButtons) do
    if b:IsShown() and b.section then sections[b.section] = true end
  end
  for _, b in pairs(R.UI.catButtons) do
    if b:IsShown() and b.cat and b.cat.custom then
      local _, _, _, x = b:GetPoint(1)
      if x and x >= 44 then secondColumn = true end
    end
  end
  assert(sections.Materials and sections.Consumables,
    "named section headers rendered")
  assert(secondColumn, "categories flow into the next bar")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("random pet and mount commands use supported collection APIs", function()
  local env, R = boot()
  local favoriteOnly, mount
  env.C_PetJournal = {
    SummonRandomPet = function(favorites) favoriteOnly = favorites end,
  }
  env.C_MountJournal = {
    SummonByID = function(id) mount = id end,
  }
  env.SlashCmdList.RUMMAGE("pet favorite")
  assert(favoriteOnly == true, "favorite pet mode")
  env.SlashCmdList.RUMMAGE("pet")
  assert(favoriteOnly == false, "all-pet mode")
  env.SlashCmdList.RUMMAGE("mount")
  assert(mount == 0, "uses the client random-mount entry")
  assert(R.L.slashUsage:find("pet", 1, true) and R.L.slashUsage:find("mount", 1, true), "commands documented")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("added category items survive sanitize and export/import", function()
  local env, R = boot(function(e)
    e.RummageDB = { version = 5, settings = {}, chars = {}, categories = {
      { name = "Mine", query = "", items = { [10] = true, [11] = true, bad = true, [12] = "x", [-3] = true } },
      { name = "Other", query = "q:rare", items = "nope" },
    } }
  end)
  local c1, c2 = R.db.categories[1], R.db.categories[2]
  assert(c1.items[10] and c1.items[11] and not c1.items.bad and not c1.items[12] and not c1.items[-3])
  assert(c2.items == nil)
  local str = R:ExportSettings()
  assert(str:find("cat1.items=10,11", 1, true), str)
  R.db.categories = {}
  assert(R:ImportSettings(str) ~= false)
  assert(R.db.categories[1].items[10] and R.db.categories[1].items[11] and R.db.categories[2].items == nil)
end)


-- 1.11.1 audit regressions.
test("window-owned entries survive another window and cross-character snapshots", function()
  local env, R = boot()
  local link = env.__addItem(0, 1, 1500, 2)
  R.Data:ScanInventory()
  local owner = R.UI
  local entries = R.Items:Build(R.Data.me, "bags", owner)
  local e, pair = entries[1], entries[1].slots[1]
  e.vals.probe = 42
  local other = { containers = { [0] = { size = 1, slots = { [1] = { l = "item:1501", i = 1501, c = 9 } } } } }
  R.Items:Build(other, "bags", R.BankUI)
  R.Items:Build(other, "bags", R.GuildUI)
  R.UI:BuildAllChars("bags")
  assert(entries[1] == e and e.link == link and e.count == 2 and e.vals.probe == 42)
  assert(e.slots[1] == pair and pair[1] == 0 and pair[2] == 1)
end)

test("sale confirmation sells only the original unchanged snapshot", function()
  local env, R = boot()
  env.MerchantFrame.shown = true
  env.__addItem(0, 1, 1510, 1, { quality = 2, sell = 10 }); R.db.junk[1510] = true
  R.Junk:SellAll()
  local sale = env.__popup.args[3]
  env.__addItem(0, 2, 1511, 1, { quality = 2, sell = 20 }); R.db.junk[1511] = true
  env.StaticPopupDialogs.RUMMAGE_SELL_CONFIRM.OnAccept(nil, sale)
  assert(#env.__used == 1 and env.__used[1][2] == 1, "new item was not confirmed")
end)

test("sale ticks recheck count favorites sets junk and vendor value", function()
  for _, kind in ipairs({ "count", "favorite", "set", "junk", "value", "combat", "session" }) do
    local env, R = boot()
    env.__bags[0].size = 12; env.MerchantFrame.shown = true
    for i = 1, 11 do env.__addItem(0, i, 1520 + i, 1, { quality = 0, sell = 10 }) end
    R.Junk:SellAll()
    assert(#env.__used == 10)
    if kind == "count" then env.__bags[0][11].count = 4
    elseif kind == "favorite" then R.db.favorites[1531] = 1
    elseif kind == "set" then R.Items.InSet = function(_, e) return e.id == 1531 end
    elseif kind == "junk" then R.db.junk[1531] = false
    elseif kind == "value" then
      local get = R.API.GetSlotInfo
      R.API.GetSlotInfo = function(b, slot)
        local l, c, t, q, lock, id, bound = get(b, slot)
        return l, c, t, q, lock, id, bound, slot == 11
      end
    elseif kind == "combat" then env.__combat = true
    elseif kind == "session" then env.__ev("MERCHANT_CLOSED"); env.__ev("MERCHANT_SHOW") end
    env.__tick(2)
    assert(#env.__used == 10 and #R.db.junkLog == 10, kind .. " sold a changed item")
  end
end)

test("sale prompt expires when the merchant session changes", function()
  local env, R = boot(); env.MerchantFrame.shown = true
  env.__addItem(0, 1, 1540, 1, { quality = 2, sell = 10 }); R.db.junk[1540] = true
  R.Junk:SellAll(); local sale = env.__popup.args[3]
  env.__ev("MERCHANT_CLOSED"); env.__ev("MERCHANT_SHOW")
  env.StaticPopupDialogs.RUMMAGE_SELL_CONFIRM.OnAccept(nil, sale)
  assert(not env.__used)
end)

local function mailTarget(env)
  env.MailFrame = env.CreateFrame("Frame", "MailFrame"); env.MailFrame:Show()
  env.SendMailFrame = env.CreateFrame("Frame", "SendMailFrame"); env.SendMailFrame:Show()
  env.GetSendMailItem = function() return nil end
  env.ClickSendMailItemButton = function() end
end

test("movers share busy state and preserve a user-owned cursor", function()
  local env, R = boot(); mailTarget(env)
  local link = env.__addItem(0, 1, 1550, 1)
  local entries = { { link = link, slots = { { 0, 1 } } } }
  local cleared = 0
  env.GetCursorInfo = function() return "item", 999 end
  env.ClearCursor = function() cleared = cleared + 1 end
  R.Mover:Start(function() end, "test"); R.Mover:SendTo("mail", entries)
  assert(not R.Mover:Busy() and cleared == 0 and not env.__picked)
  env.GetCursorInfo = function() return nil end
  R.Mover:Start(function() end, "test"); R.Mover:SendTo("mail", entries)
  assert(R.Mover:IsShown() and not R.Mover.sendTicker)
  R.Mover:Stop()
  R.Mover:SendTo("mail", entries); R.Mover:Start(function() end, "test")
  assert(R.Mover.sendTicker and not R.Mover:IsShown())
  env.GetCursorInfo = function() return "item", 999 end
  env.__tick(1)
  assert(not R.Mover:Busy() and cleared == 0)
end)

test("transfer plans reject replacement and changed stacks and bank session loss", function()
  local env, R = boot()
  local link = env.__addItem(0, 1, 1560, 2)
  env.__bags[1] = { size = 4 }
  local planner = R.Mover:PlanTransfer({ { 0, 1 } }, { 1 })
  env.__addItem(0, 1, 1561, 2)
  assert(planner() == nil, "replacement moved")
  env.__addItem(0, 1, 1560, 2)
  planner = R.Mover:PlanTransfer({ { 0, 1 } }, { 1 })
  env.__bags[0][1].count = 3
  assert(planner() == nil, "changed stack moved")
  env.__bags[-1] = { size = 4 }; R.Data.atBank = true
  planner = R.Mover:PlanTransfer({ { 0, 1 } }, { -1 })
  env.__ev("BANKFRAME_CLOSED"); R.Data.atBank = true
  local move, err = planner()
  assert(move == nil and err:find("session"))
  local done = false
  R.Mover:Start(planner, "test", function() done = true end)
  env.__update(0.1)
  assert(not R.Mover:Busy() and not done and not env.__picked)
end)

test("bank confirmation owns direction and source snapshot across window changes", function()
  local env, R = boot()
  local link = env.__addItem(0, 1, 1570, 2)
  R.Data.atBank = true; R.UI:Open(); R.BankUI:Open(); env.__settle(2)
  R.UI.entries = { { link = link, bag = 0, slots = { { 0, 1 } } } }
  R.UI:DoTransfer()
  local transfer = env.__popup.args[3]
  assert(transfer.toBank and transfer.window == R.UI)
  R.popupUI = R.BankUI; R.UI.entries = {}; R.UI.view = "bank"
  local captured
  R.Mover.TransferEntries = function(_, entries, toBank, session) captured = { entries, toBank, session } end
  env.StaticPopupDialogs.RUMMAGE_CONFIRM_TRANSFER.OnAccept(nil, transfer)
  assert(captured[2] == true and captured[1][1].link == link and captured[1][1].slots[1][4] == 2)
end)

test("settings preserve section delimiters Unicode and explicit empty lists", function()
  local env, R = boot()
  R.db.categories = { { name = "One", query = "", section = " Équipement;=% " } }
  R.db.junkRules = { "q:poor" }
  local exported = R:ExportSettings()
  R.db.categories = {}; assert(R:ImportSettings(exported))
  assert(R.db.categories[1].section == "Équipement;=%")
  R.db.categories = {}; R.db.junkRules = {}; exported = R:ExportSettings()
  R.db.categories = { { name = "Old" } }; R.db.junkRules = { "old" }
  assert(R:ImportSettings(exported) and #R.db.categories == 0 and #R.db.junkRules == 0)
  R.db.categories = { { name = "Keep" } }; R.db.junkRules = { "keep" }
  assert(R:ImportSettings("RUM1;scale=1"))
  assert(R.db.categories[1].name == "Keep" and R.db.junkRules[1] == "keep")
  assert(R:ImportSettings("RUM1;cat1.name=Legacy;cat1.query="))
  assert(R.db.categories[1].section == "Custom")
end)

test("cached alt metadata and invalid saved anchors are repaired", function()
  local env, R = boot(function(e)
    e.RummageDB = { settings = { point = { "BAD", "CENTER", 0, 0 }, upgradePoint = { "TOP", "TOP", math.huge, 0 },
      bank = { point = { "BAD", "CENTER", 0, 0 } }, guild = { point = { "CENTER", "CENTER", 0/0, 0 } } },
      chars = { ["Broken-Realm"] = { name = {}, realm = false, class = {}, faction = {}, level = {}, lastSeen = "bad", acquired = { [1] = "bad", [2] = math.huge, [3] = 42 } } } }
  end)
  local c = R.db.chars["Broken-Realm"]
  assert(c and not c.name and not c.realm and not c.class and not c.faction and not c.level and not c.lastSeen)
  assert(c.acquired[1] == nil and c.acquired[2] == nil and c.acquired[3] == 42)
  R.Data:SortedChars(); R.Data:CountFor(c, 1); R.UI:ShowCharMenu(R.UI.frame); R.UI:BuildAllChars("bags")
  assert(not R.settings.point and not R.settings.upgradePoint)
  assert(not R.BankUI:Geo().point and not R.GuildUI:Geo().point)
  assert(R.ValidPoint({ "TOPLEFT", "BOTTOMRIGHT", -42, 99 }))
end)

test("deferred live and layout work coalesces independently for every window", function()
  local env, R = boot()
  local windows = { R.UI, R.BankUI, R.GuildUI }
  local live, layouts = {}, {}
  for i, w in ipairs(windows) do
    w.frame:Show()
    w.UpdateLiveNow = function() live[i] = (live[i] or 0) + 1 end
    w.Layout = function() layouts[i] = (layouts[i] or 0) + 1 end
    w:UpdateLive(); w:UpdateLive()
    w.frame.scripts.OnSizeChanged(w.frame)
    w.frame.scripts.OnSizeChanged(w.frame)
  end
  env.__update(0.1)
  for i = 1, 3 do assert(live[i] == 1 and layouts[i] == 1, "window " .. i .. " lost/coalesced another's job") end
end)

test("failed or unaffordable buyback preserves history", function()
  local env, R = boot(); env.MerchantFrame:Show()
  R.db.junkLog = { { t = 1, link = "[Rag]", count = 1, value = 5 } }
  env.__buyback = { { link = "[Rag]", count = 1, price = 5 } }
  local calls = 0
  env.BuybackItem = function() calls = calls + 1 end
  R.Junk:Buyback(1)
  assert(calls == 1 and #R.db.junkLog == 1)
  env.__tick(30)
  env.GetBuybackItemInfo = function() return "Rag", nil, 100, 1 end
  env.GetMoney = function() return 5 end
  R.Junk:Buyback(1); R.Junk:Buyback("all")
  assert(calls == 1 and #R.db.junkLog == 1)
end)


test("a fresh sale invalidates an older pending confirmation", function()
  local env, R = boot(); env.MerchantFrame:Show()
  env.__addItem(0, 1, 1590, 1, { quality = 2, sell = 10 }); R.db.junk[1590] = true
  R.Junk:SellAll(); local oldSale = env.__popup.args[3]
  R.settings.sellConfirmQuality = false
  R.Junk:SellAll(); env.__tick(2)
  assert(#env.__used == 1)
  env.__addItem(0, 1, 1590, 1, { quality = 2, sell = 10 })
  env.StaticPopupDialogs.RUMMAGE_SELL_CONFIRM.OnAccept(nil, oldSale)
  env.__tick(2)
  assert(#env.__used == 1, "superseded confirmation sold a new item")
end)


-- Stateful inventory adapter: real source/cursor/destination deltas, including delayed/rejected requests.
local function inventoryModel(env, R, options)
 options = options or {}
 local model = { calls = { split = 0, pickup = 0, sale = 0, clear = 0 }, queue = {} }
 local function request(fn)
  if options.delay then model.queue[#model.queue + 1] = { left = options.delay, fn = fn } else fn() end
 end
 env.GetCursorInfo = function() local h = model.held; if h then return "item", h.id, h.link end end
 env.ClearCursor = function()
  model.calls.clear = model.calls.clear + 1
  local h = model.held
  if h and h.source then
   local bag, slot = h.source[1], h.source[2]
   local s = env.__bags[bag][slot]
   if h.deferred and s and s.link == h.link then s.locked = nil; model.held = nil
   elseif s and s.link == h.link then s.count = s.count + h.count; model.held = nil
   elseif not s then env.__bags[bag][slot] = { link = h.link, id = h.id, count = h.count, quality = h.quality }; model.held = nil end
  end
 end
 R.API.SplitContainerItem = function(bag, slot, count)
  model.calls.split = model.calls.split + 1
  if options.rejectSplit then return end
  request(function()
   local s = env.__bags[bag][slot]
   if not model.held and s and s.count > count then
    if options.deferredSourceCount then s.locked = true else s.count = s.count - count end
    model.held = { link = s.link, id = s.id, count = count, quality = s.quality, source = { bag, slot }, deferred = options.deferredSourceCount }
   end
  end)
 end
 R.API.PickupContainerItem = function(bag, slot)
  model.calls.pickup = model.calls.pickup + 1
  if options.rejectPlace then return end
  request(function()
   local s = env.__bags[bag][slot]
   if model.held and not s then
    local h = model.held
    if h.deferred then
     local source = env.__bags[h.source[1]][h.source[2]]
     source.count, source.locked = source.count - h.count, nil
    end
    env.__bags[bag][slot] = { link = h.link, id = h.id, count = h.count, quality = h.quality }
    model.held = nil
   elseif model.held and s and model.held.link == s.link then
    local h = model.held
    if h.deferred then local source = env.__bags[h.source[1]][h.source[2]]; source.count, source.locked = source.count - h.count, nil end
    s.count = s.count + h.count; model.held = nil
   elseif not model.held and s then
    model.held = { link = s.link, id = s.id, count = s.count, quality = s.quality, source = { bag, slot } }
    env.__bags[bag][slot] = nil
   end
  end)
 end
 R.API.UseContainerItem = function(bag, slot)
  model.calls.sale = model.calls.sale + 1
  if not options.rejectSale then request(function()
   local item = env.__bags[bag][slot]
   if item then env.__money = env.GetMoney() + (env.__items[item.id].sell or 0) * item.count; env.__bags[bag][slot] = nil end
  end) end
 end
 function model:tick(n)
  for _ = 1, n or 1 do
   for i = #self.queue, 1, -1 do
    local q = self.queue[i]; q.left = q.left - 1
    if q.left <= 0 then table.remove(self.queue, i); q.fn() end
   end
   env.__tick(1)
  end
 end
 return model
end
local function historyHas(R, action, status, reason)
 for _, e in ipairs(R.db.actionHistory) do
  if e.action == action and e.status == status and (not reason or (e.reason or ""):find(reason, 1, true)) then return true end
 end
 return false
end
local function reserveFixture(options, size)
 local env, R = boot()
 env.__bags[0].size = size or 8
 env.__addItem(0, 1, 1700, 20, { quality = 0, sell = 3, stack = 20 })
 env.MerchantFrame:Show(); assert(R.Junk:SetKeep(1700, 7))
 return env, R, inventoryModel(env, R, options)
end

test("rule preview is read-only, search-compatible and requires exact explicit enable", function()
 local env, R = boot()
 env.__addItem(0, 1, 1710, 4, { name = "Linen Cloth", quality = 0, sell = 2 })
 env.__addItem(0, 2, 1711, 3, { name = "Linen Favorite", quality = 1, sell = 10 })
 R.db.favorites[1711] = 2; R.Data.newItems[1710] = true
 local preview = assert(R.Junk:PreviewRule("linen"))
 assert(preview.matchedStacks == 2 and preview.matchedUnits == 7 and preview.sellUnits == 4 and preview.value == 8)
 assert(#R.db.junkRules == 0 and not env.__used and env.__bags[0][1].count == 4)
 assert(R.Junk:PreviewRule("#fav").matchedUnits == 3)
 assert(R.Junk:PreviewRule("#new").matchedUnits == 4)
 assert(R.Junk:PreviewRule("#junk").matchedUnits == 4)
 assert(R.Junk:PreviewRule("#unknownkeyword").matchedUnits == 0)
 assert(not R.Junk:EnableRule({ query = "linen" }))
 preview.query = "other"; assert(not R.Junk:EnableRule(preview))
 preview = assert(R.Junk:PreviewRule("linen")); assert(R.Junk:EnableRule(preview) and R.db.junkRules[1] == "linen")
 assert(not R.Junk:EnableRule(preview), "consent is single-use")
end)

test("destructive rule drafts reject empty operands and excessive complexity", function()
 local env, R = boot()
 for _, q in ipairs({ "", "()", "(|) | linen", "(!) | linen", "linen |", "| linen", 'linen | ""', "(linen", string.rep("(", 17) .. "linen" .. string.rep(")", 17), string.rep("a", 513) }) do
  local p, err = R.Junk:PreviewRule(q); assert(not p and err and #R.db.junkRules == 0, q)
 end
 assert(R.Junk:PreviewRule('(linen | wool) !"bad cloth"'))
 R.Search.Matches = function() error("parser/plugin failure") end
 env.__addItem(0, 1, 1710, 1, { sell = 1 })
 assert(not R.Junk:PreviewRule("linen"))
end)

test("preview uses reserves protections unknown data and final buyback batch cap", function()
 local env, R = boot(); env.__bags[0].size = 20; R.settings.buybackSafe = true
 for i = 1, 15 do env.__addItem(0, i, 1720 + i, 1, { name = "Linen" .. i, quality = 0, sell = i }) end
 local preview = assert(R.Junk:PreviewRule("linen"))
 local list, total = R.Junk:Collect()
 assert(#list == 12 and preview.sellUnits == 12 and preview.value == total)
 local sum = 0; for _, row in ipairs(preview.rows) do sum = sum + row.sellCount end; assert(sum == 12)
 R.db.junk[1721] = false; env.__bags[0][2].locked = true; env.__bags[0][3].noValue = true
 R.Items.InSet = function(_, e) return e.id == 1724 end
 env.__items[1725] = nil; R.Items.Info = function(self, link) if R.ItemID(link) == 1725 then return nil end; return nil end
 preview = assert(R.Junk:PreviewRule("linen"))
 assert(preview.sellUnits == 0 and preview.excludedUnits == 15)
end)

test("keep quantities validate strictly and aggregate same-ID variants across live bags only", function()
 local env, R = boot()
 env.__addItem(0, 1, 1730, 8, { quality = 0, sell = 1 })
 env.__addItem(1, 1, 1730, 6, { quality = 0, sell = 1 })
 env.__bags[1][1].link = env.__bags[1][1].link .. "variant"
 env.__addItem(-1, 1, 1730, 100, { quality = 0, sell = 1 })
 for _, bad in ipairs({ -1, 1.5, math.huge, 1000001 }) do assert(not R.Junk:SetKeep(1730, bad)) end
 assert(not R.Junk:SetKeep(0, 1) and not R.Junk:SetKeep(1730.5, 1))
 assert(R.Junk:SetKeep(1730, 10)); local list = R.Junk:Collect()
 local count = 0; for _, it in ipairs(list) do count = count + it.sellCount end
 assert(count == 4 and #list == 1 and list[1].sellCount == 4)
 assert(R.Junk:SetKeep(1730, 0) and R.db.keepQuantities[1730] == nil)
end)

test("partial sale splits exact excess and only logs observed inventory changes", function()
 local env, R, model = reserveFixture()
 R.Junk:SellAll()
 assert(model.calls.split == 1 and model.calls.sale == 0 and env.__bags[0][1].count == 7)
 assert(historyHas(R, "Split", "Requested") and not historyHas(R, "Sale", "Observed"))
 model:tick(6)
 assert(env.__bags[0][1].count == 7 and model.calls.sale == 1 and model.held == nil and not R.Junk.ticker)
 assert(#R.db.junkLog == 1 and R.db.junkLog[1].count == 13 and R.db.junkLog[1].value == 39)
 assert(historyHas(R, "Split", "Observed") and historyHas(R, "Sale", "Observed"))
end)

test("delayed split placement and sale requests wait for actual acknowledgements", function()
 local env, R, model = reserveFixture({ delay = 2 })
 R.Junk:SellAll(); assert(model.calls.sale == 0 and #R.db.junkLog == 0 and not historyHas(R, "Split", "Observed"))
 model:tick(3); assert(#R.db.junkLog == 0)
 model:tick(12)
 assert(env.__bags[0][1].count == 7 and #R.db.junkLog == 1 and not R.Junk.ticker)
end)

test("partial sale skips unavailable space or APIs and stops on missing acknowledgements", function()
 for _, mode in ipairs({ "space", "api", "split", "place", "sale" }) do
  local opts = {}; opts[mode == "split" and "rejectSplit" or mode == "place" and "rejectPlace" or "rejectSale"] = mode ~= "space" and mode ~= "api"
  local env, R, model = reserveFixture(opts, mode == "space" and 1 or 8)
  if mode == "api" then R.API.SplitContainerItem = nil end
  R.Junk:SellAll(); model:tick(40)
  assert(not R.Junk.ticker and #R.db.junkLog == 0 and not historyHas(R, "Sale", "Observed"), mode)
  if mode == "space" or mode == "api" then assert(model.calls.split == 0 and model.calls.sale == 0 and historyHas(R, "Sale", "Skipped"))
  else assert(historyHas(R, "Sale", "Stopped"), mode) end
 end
end)

test("reserve changes and disappearing stock shrink consent without ever selling retained units", function()
 local env, R, model = reserveFixture()
 R.Junk:SellAll(); model:tick(2) -- split stack is in the bag and verified
 assert(R.Junk:SetKeep(1700, 15)); model:tick(8)
 assert(model.calls.sale == 0 and historyHas(R, "Sale", "Skipped", "Reserve Changed"))
 local e2, R2, m2 = reserveFixture()
 e2.__addItem(0, 3, 1700, 10, { quality = 0, sell = 3 })
 R2.Junk:SetKeep(1700, 27); R2.Junk:SellAll(); m2:tick(2)
 e2.__bags[0][3] = nil; R2.Junk:SetKeep(1700, 18); m2:tick(8)
 assert((e2.__bags[0][1] and e2.__bags[0][1].count or 0) + (e2.__bags[0][2] and e2.__bags[0][2].count or 0) >= 18)
end)

test("sale cursor ownership combat session and mover mutual exclusion are enforced", function()
 local env, R, model = reserveFixture()
 R.Junk:SellAll(); R.Mover:Start(function() end, "blocked")
 assert(not R.Mover:IsShown())
 env.__combat = true; model:tick(1)
 assert(model.calls.sale == 0 and model.calls.clear == 1 and env.__bags[0][1].count == 20)
 local env2, R2, model2 = reserveFixture()
 R2.Junk:SellAll(); model2.held = { id = 9999, link = "item:9999", count = 1 }
 model2:tick(1); assert(model2.calls.clear == 0 and model2.held.id == 9999 and not R2.Junk.ticker)
 local env3, R3, model3 = reserveFixture()
 R3.Junk:SellAll(); env3.__ev("MERCHANT_CLOSED"); model3:tick(1)
 assert(not R3.Junk.ticker and model3.calls.sale == 0)
end)

test("unconfirmed whole-stack sale is Requested not Observed or successful sale log", function()
 local env, R, model = reserveFixture({ rejectSale = true })
 R.Junk:SetKeep(1700, 0); R.Junk:SellAll(); model:tick(20)
 assert(model.calls.sale == 1 and #R.db.junkLog == 0 and historyHas(R, "Sale", "Requested") and not historyHas(R, "Sale", "Observed"))
 assert(historyHas(R, "Sale", "Stopped", "Unconfirmed"))
end)

test("history sanitizes bounds IDs enums and pages without exporting local records", function()
 local env, R = boot(function(e)
  e.RummageDB = { version = 5, actionHistoryNextID = 1e100, actionHistory = {
   { id = 1e100, t = 1, action = "Sale", status = "Requested", reason = string.rep("x", 500) },
   { id = 1e100, t = 2, action = "Sale", status = "Observed", native = function() end },
   { id = 1, t = math.huge, action = "Sale", status = "Observed" }, { t = 2, action = "Evil", status = "Observed" } } }
 end)
 assert(R.db.version == 7 and #R.db.actionHistory == 2)
 local ids = {}; for _, e in ipairs(R.db.actionHistory) do assert(not ids[e.id]); ids[e.id] = true; assert(not e.native and #(e.reason or "") <= 180) end
 for i = 1, 110 do R.ActionHistory:Record(i % 2 == 0 and "Sale" or "Transfer", i % 3 == 0 and "Skipped" or "Requested", { count = i, reason = "Example" }) end
 assert(#R.db.actionHistory == 100)
 local page, total, pages = R.ActionHistory:Page("All", 2, 8); assert(#page == 8 and total == 100 and pages == 13)
 page = R.ActionHistory:Page("Skipped", 1, 8); for _, e in ipairs(page) do assert(e.status == "Skipped" or e.status == "Stopped") end
 assert(not R:ExportSettings():find("actionHistory", 1, true))
 R.ActionHistory:Clear(); assert(#R.db.actionHistory == 0)
end)

test("keep and context maps round-trip atomically with legacy and future compatibility", function()
 local env, R = boot()
 R.Junk:SetKeep(1700, 12); R.db.profiles["Équipement ;=%"] = {}; assert(R.Extras:SetContextMapping("raid", "Équipement ;=%"))
 local out = R:ExportSettings(); R.db.keepQuantities = {}; R.db.contextProfiles = {}; assert(R:ImportSettings(out))
 assert(R.db.keepQuantities[1700] == 12 and R.db.contextProfiles.raid == "Équipement ;=%")
 assert(not R:ImportSettings("RUM1;scale=1.7;keep.1700=1.5")); assert(R.settings.scale ~= 1.7 and R.db.keepQuantities[1700] == 12)
 assert(R:ImportSettings("RUM1;scale=1;context.future=Future")); assert(R.db.keepQuantities[1700] == 12 and not R.db.contextProfiles.future)
 assert(R:ImportSettings("RUM1;keepQuantities.present=1;contextProfiles.present=1"))
 assert(next(R.db.keepQuantities) == nil and next(R.db.contextProfiles) == nil)
 R.db.contextProfiles.raid = "Missing Profile"; out = R:ExportSettings(); assert(R:ImportSettings(out)); assert(R.db.contextProfiles.raid == "Missing Profile")
 R.Junk:SetKeep(1700, 9); R:SaveProfile("One"); R.Junk:SetKeep(1700, 10); R:ApplyProfile("One"); assert(R.db.keepQuantities[1700] == 10)
end)

test("context mapping editor preserves precedence Unicode unavailable and combat deferral", function()
 local env, R = boot()
 R:SaveProfile("Raid Équipement"); R:SaveProfile("Spec Two")
 assert(R.Extras:SetContextMapping("raid", "Raid Équipement") and R.Extras:SetContextMapping("spec2", "Spec Two"))
 assert(not R.Extras:SetContextMapping("unknown", "Spec Two") and not R.Extras:SetContextMapping("world", "Missing"))
 env.GetSpecialization = function() return 2 end; env.IsInInstance = function() return true, "raid" end
 R.settings.autoProfile = true; env.__combat = true; assert(not R.Extras:ApplyContext())
 assert(R.db.profileName == "Spec Two")
 env.__combat = false; env.__ev("PLAYER_REGEN_ENABLED"); env.__settle(2)
 assert(R.db.profileName == "Raid Équipement" and R.settings.autoProfile)
 R:DeleteProfile("Raid Équipement"); assert(not R.db.contextProfiles.raid)
end)

test("Tools workflow invalidates drafts pages clears history and captures all nine profile callbacks", function()
 local env, R = boot()
 env.__addItem(0, 1, 1750, 2, { name = "Linen", quality = 0, sell = 1 })
 R.Tools:Show("preview"); local count = #env.__frames
 R.Tools.queryBox:SetText("linen"); R.Tools:RunPreview(); assert(R.Tools.preview)
 R.Tools.queryBox:SetText("wool"); R.Tools.queryBox.scripts.OnTextChanged(R.Tools.queryBox); assert(not R.Tools.preview)
 R.Tools:EnablePreview(); assert(#R.db.junkRules == 0)
 R.Tools.queryBox:SetText("linen"); R.Tools:RunPreview(); R.Tools:EnablePreview(); assert(#R.db.junkRules == 1)
 R.Tools:Show("keep"); R.Tools.keepID:SetText("1750"); R.Tools.keepCount:SetText("1.5"); R.Tools:SaveKeep(false); assert(not R.db.keepQuantities[1750])
 R.Tools.keepCount:SetText("1"); R.Tools:SaveKeep(false); assert(R.db.keepQuantities[1750] == 1)
 R:SaveProfile("With Spaces É"); R.Tools:Show("profiles")
 local menu
 R.Widgets.Menu = function(_, _, entries) menu = entries end
 for _, row in ipairs(R.Tools.profileRows) do
  row.button.scripts.OnClick(row.button, "LeftButton")
  local picked; for _, item in ipairs(menu) do if item.text == "With Spaces É" then picked = item end end
  assert(picked); picked.func(); assert(R.db.contextProfiles[row.key] == "With Spaces É")
 end
 for i = 1, 25 do R.ActionHistory:Record("Sale", "Requested", { reason = "History Example" }) end
 R.Tools:Show("history"); R.Tools.page = 2; R.Tools:Refresh(); assert(R.Tools.rows[1].record)
 local selected = R.Tools.rows[1].record.id; R.Tools.selectedID = selected; R.ActionHistory:Record("Transfer", "Skipped", { reason = "Changed" }); assert(R.Tools.selectedID == selected)
 for _, tab in ipairs({ "keep", "preview", "profiles", "history" }) do R.Tools:Show(tab); R.Tools.frame:Hide() end
 assert(#env.__frames == count, "reopening allocated duplicate frames")
end)

test("grid cues retain shapes and separate F J Q quantity item-level through recycling", function()
 local env, R = boot(); open(env, R)
 local link = env.__addItem(0, 1, 1760, 99, { quality = 4, sell = 1, ilvl = 60, equip = "INVTYPE_HEAD" })
 local e = { id = 1760, link = link, bag = 0, slot = 1, count = 99, icon = 1, quality = 4, fav = 2, junk = true, slots = { { 0, 1 } }, info = { equippable = true, ilvl = 60 } }
 R.settings.colorblindCues = true; R.settings.gridSize = 20
 assert(R:GridCellSize() == 48 and R.settings.gridSize == 20)
 local row = R.UI:GetGridRow(1); R.UI:SetupGridRow(row, { items = { e } }, false)
 local c = row.cells[1]
 assert(c.cues.favorite.text:GetText() == "F2" and c.cues.junk.text:GetText() == "J" and c.cues.quality.text:GetText() == "Q4")
 assert(c.fav:IsShown() and c.junk:IsShown() and c.count:GetText() == 99 and c:GetWidth() == 48)
 assert(R:GridCueText(e):find("Favorite 2", 1, true) and R:GridCueText(e):find("Epic", 1, true))
 e.fav, e.junk, e.quality = nil, false, 0; R.UI:SetupGridRow(row, { items = { e } }, false)
 assert(not c.cues.favorite:IsShown() and not c.cues.junk:IsShown() and c.cues.quality.text:GetText() == "Q0")
 R.settings.colorblindCues = false; R.UI:SetupGridRow(row, { items = { e } }, false)
 assert(R:GridCellSize() == 20 and not c.cues.quality:IsShown() and c.cues.quality.text:GetText() == "")
 R.settings.colorblindCues = true; R.settings.gridSize = 64; assert(R:GridCellSize() == 64)
end)

test("Categories help follows Add and content extent grows and shrinks", function()
 local env, R = boot(); R.Options:Show("categories")
 local p = R.Options.pages.categories.content
 assert(p.categoryHelp.points[1][2] == p.categoryAdd and p.categoryHelp.points[1][3] == "BOTTOMLEFT")
 local initial = p.categoryExtent
 for i = 1, 30 do R.db.categories[i] = { name = "Category " .. i, query = "q:poor", section = "Custom" } end
 p.categoryRebuild(); assert(p.categoryExtent > initial and p:GetHeight() >= p.categoryExtent)
 R.db.categories = {}; p.categoryRebuild(); assert(p.categoryExtent == initial)
end)

-- Append within tests/cases.lua, where test() and boot() are already local.
test("Tools typography uses separate bounded regions at fonts 6 through 24", function()
  local env, R = boot()
  env.UIParent:SetSize(1280, 720)
  for i = 1, 22 do R.db.keepQuantities[20000 + i] = i end
  for _, font in ipairs({ 6, 12, 24 }) do
    R.settings.fontSize = font; R.Widgets:UpdateFonts()
    R.Tools:Show("keep")
    local tools, layout = R.Tools, R.Tools.layout
    assert(layout.line >= font and layout.control >= font + 8, "text/control height at " .. font)
    assert(tools.status:GetHeight() >= layout.line * 3, "three status lines fit")
    assert(layout.rowTop >= layout.statusTop + layout.statusHeight + 10, "status does not overlap rows")
    assert(layout.rowTop + tools.pageSize * (layout.rowHeight + 2) + layout.control + 20 <= tools.frame:GetHeight(), "last row stays above footer")
    assert(tools.frame:GetWidth() <= 1280 and tools.frame:GetHeight() <= 720, "panel fits viewport")
    for i, row in ipairs(tools.rows) do
      local _, _, _, _, detailY = row.detail:GetPoint()
      assert(-detailY >= row.text:GetHeight() + 4, "row title/detail separated")
      assert(row.detail:GetHeight() >= font and row.text:GetWidth() < row:GetWidth(), "explicit clipping bounds")
      assert(type(row.tipTitle) == "function" and type(row.tipBody) == "function", "full row text available on hover")
      if i > tools.pageSize then assert(not row:IsShown(), "unused rows hidden") end
    end
    if font == 24 then assert(tools.pageSize == 4, "large type uses readable shorter pages") end
    local before = tools.page
    tools.next:Click()
    assert(tools.page == before + 1 and tools.rows[1].record.id == 20000 + tools.pageSize + 1, "paging uses effective page size")
    tools.previous:Click()
  end
end)

test("Tools profile paging preserves all context callbacks and clamps after viewport growth", function()
  local env, R = boot()
  R.settings.fontSize = 24; R.Widgets:UpdateFonts(); env.UIParent:SetSize(1280, 720)
  local name = string.rep("Équipement ", 8)
  R.db.profiles[name] = {}; R.db.contextProfiles.battleground = name
  R.Tools:Show("profiles")
  local tools = R.Tools
  assert(#tools.profileRows == 9 and tools.profilePageSize < 9, "nine identities, bounded visible page")
  local shown = 0
  for _, row in ipairs(tools.profileRows) do
    if row.button:IsShown() then shown = shown + 1 end
    assert(row.button.text:GetHeight() >= 24 and row.button.text:GetWidth() < row.button:GetWidth(), "profile text bounded")
    assert(type(row.button.tipTitle) == "function", "full profile name on hover")
  end
  assert(shown == tools.profilePageSize)
  tools.next:Click(); assert(tools.page == 2 and not tools.profileRows[1].button:IsShown())
  local oldFrames = #env.__frames
  env.UIParent:SetSize(1920, 1080); R.settings.fontSize = 12; R.Widgets:UpdateFonts()
  tools:Refresh(); tools:ApplyPosition()
  assert(tools.page == 1 and tools.profileRows[1].button:IsShown(), "shrunk page count clamps immediately")
  shown = 0; for _, row in ipairs(tools.profileRows) do if row.button:IsShown() then shown = shown + 1 end end
  assert(shown == 9 and #env.__frames == oldFrames, "resize reuses all nine mapping controls")
  tools:Show("keep"); assert(tools.pageSize == 8, "normal fonts retain eight rows")
end)


test("Tools tiny viewport scales a nonoverlapping logical panel", function()
  local env, R = boot()
  R.settings.fontSize = 24; R.Widgets:UpdateFonts(); env.UIParent:SetSize(600, 400)
  R.db.keepQuantities[24000] = 1
  R.Tools:Show("keep")
  local tools, l = R.Tools, R.Tools.layout
  assert(tools.pageSize >= 1)
  assert(l.rowTop + tools.pageSize * (l.rowHeight + 2) + l.control + 20 <= tools.frame:GetHeight(), "logical row/footer separation survives tiny viewport")
  assert(tools.frame:GetWidth() * tools.frame:GetScale() <= 600 and tools.frame:GetHeight() * tools.frame:GetScale() <= 400, "whole panel fits via safe scale")
  assert(tools.rows[1]:IsShown() and tools.rows[1].record.id == 24000)
end)


test("reserve oracle counts protected stock and sells exactly eighteen of thirty units", function()
 local env, R = boot(); env.MerchantFrame:Show()
 for i = 1, 3 do env.__addItem(0, i, 1770, 10, { quality = 0, sell = 2, stack = 20 }) end
 local model = inventoryModel(env, R)
 R.Junk:SetKeep(1770, 12); R.Junk:SellAll(); model:tick(15)
 local _, totals = R.Junk:Inventory(); assert(totals[1770] == 12)
 local sold = 0; for _, row in ipairs(R.db.junkLog) do sold = sold + row.count end; assert(sold == 18)
 local e2, R2 = boot(); e2.MerchantFrame:Show()
 local link = e2.__addItem(0, 1, 1771, 20, { quality = 0, sell = 2 })
 e2.__addItem(0, 2, 1771, 5, { quality = 0, sell = 2 })
 e2.__bags[0][1].link = link .. "protectedvariant"
 R2.Items.InSet = function(_, item) return item.link:find("protectedvariant", 1, true) ~= nil end
 R2.Junk:SetKeep(1771, 22); local list = R2.Junk:Collect()
 assert(#list == 1 and list[1][2] == 2 and list[1].sellCount == 3, "protected stock counts toward retained total")
end)

test("lowering a reserve never enlarges an already confirmed sale", function()
 local env, R, model = reserveFixture()
 env.__bags[0][1].quality = 2; env.__items[1700].quality = 2; R.db.junk[1700] = true
 R.Junk:SetKeep(1700, 15); R.Junk:SellAll()
 local sale = env.__popup.args[3]; assert(sale.list[1].sellCount == 5)
 R.Junk:SetKeep(1700, 0); env.StaticPopupDialogs.RUMMAGE_SELL_CONFIRM.OnAccept(nil, sale); model:tick(10)
 assert(env.__bags[0][1].count == 15 and R.db.junkLog[1].count == 5)
end)

test("partial splits stop on unexpected destinations locked acknowledgement or incompatible free slots", function()
 for _, mode in ipairs({ "destination", "locked", "family" }) do
  local env, R, model = reserveFixture()
  if mode == "family" then
   R.API.FitsBag = function() return false end
  end
  R.Junk:SellAll()
  if mode == "destination" then env.__addItem(0, 2, 9990, 1, { sell = 1 })
  elseif mode == "locked" then env.__bags[0][1].locked = true end
  model:tick(20)
  assert(model.calls.sale == 0 and #R.db.junkLog == 0 and not R.Junk.ticker, mode)
 end
end)

test("manual source moves and missing vendor money are never observed sales", function()
 for _, mode in ipairs({ "moved", "money" }) do
  local env, R, model = reserveFixture({ rejectSale = true })
  R.Junk:SetKeep(1700, 0); R.Junk:SellAll()
  if mode == "moved" then env.__bags[0][2] = env.__bags[0][1] end
  env.__bags[0][1] = nil
  model:tick(20)
  assert(#R.db.junkLog == 0 and not historyHas(R, "Sale", "Observed") and not chatHas(env, "Sold 1"), mode)
 end
end)

test("mail observation requires exact target identity and quantity", function()
 for _, mode in ipairs({ "wrong", "unknown", "right" }) do
  local env, R = boot(); mailTarget(env)
  local link = env.__addItem(0, 1, 1780, 3, { sell = 1 })
  local target
  env.GetSendMailItem = function() if target then return "Item", 1780, 1, target.count end end
  if mode ~= "unknown" then env.GetSendMailItemLink = function() return target and target.link end end
  env.ClickSendMailItemButton = function()
   env.__bags[0][1] = nil; target = { link = mode == "wrong" and "item:999" or link, count = 3 }
  end
  R.Mover:SendTo("mail", { { link = link, slots = { { 0, 1 } } } }); env.__tick(25)
  assert(historyHas(R, "Mail", "Requested"))
  assert(historyHas(R, "Mail", "Observed") == (mode == "right"), mode)
 end
end)

test("huge keep IDs reject atomically and startup drops unsafe IDs and context fields", function()
 local env, R = boot(function(e)
  e.RummageDB = { version = 5, keepQuantities = { [1e100] = 2, [2147483647] = 3 }, contextProfiles = { future = "X", raid = string.rep("x", 129), world = "Missing" } }
 end)
 assert(R.db.keepQuantities[1e100] == nil and R.db.keepQuantities[2147483647] == 3)
 assert(not R.db.contextProfiles.future and not R.db.contextProfiles.raid and R.db.contextProfiles.world == "Missing")
 local before = R.settings.scale
 assert(not R:ImportSettings("RUM1;scale=1.7;keep." .. string.rep("9", 400) .. "=2"))
 assert(R.settings.scale == before and R.db.keepQuantities[2147483647] == 3)
 R.db.profiles[string.rep("x", 129)] = {}; assert(not R.Extras:SetContextMapping("raid", string.rep("x", 129)))
 assert(R:ImportSettings(R:ExportSettings()))
end)

test("Tools history filter paging confirmed Clear and reserve Remove callbacks work", function()
 local env, R = boot()
 for i = 1, 20 do R.ActionHistory:Record("Sale", i % 2 == 0 and "Skipped" or "Requested", { reason = "Example" }) end
 R.Tools:Show("history")
 R.Tools.next.scripts.OnClick(R.Tools.next, "LeftButton"); assert(R.Tools.page == 2)
 R.Tools.previous.scripts.OnClick(R.Tools.previous, "LeftButton"); assert(R.Tools.page == 1)
 local menu; R.Widgets.Menu = function(_, _, items) menu = items end
 R.Tools.filterButton.scripts.OnClick(R.Tools.filterButton, "LeftButton")
 for _, item in ipairs(menu) do if item.text == "Skipped" then item.func() end end
 assert(R.Tools.filter == "Skipped")
 for _, row in ipairs(R.Tools.rows) do if row.record then assert(row.record.status == "Skipped") end end
 R.Tools.clearHistory.scripts.OnClick(R.Tools.clearHistory, "LeftButton")
 assert(env.__popup.which == "RUMMAGE_CLEAR_HISTORY" and #R.db.actionHistory == 20)
 env.StaticPopupDialogs.RUMMAGE_CLEAR_HISTORY.OnAccept(); assert(#R.db.actionHistory == 0)
 R.Junk:SetKeep(1780, 3); R.Tools:Show("keep"); R.Tools.keepID:SetText("1780"); R.Tools:SaveKeep(true); assert(not R.db.keepQuantities[1780])
 R.Tools:Show("profiles"); assert(R.Tools.status:GetText():find("No Profiles", 1, true))
 R.db.contextProfiles.raid = "Missing"; R.Tools:Refresh()
 for _, row in ipairs(R.Tools.profileRows) do if row.key == "raid" then assert(row.button.text:GetText():find("Unavailable", 1, true)) end end
end)

test("grid and menus remain bounded at font24 with full text preserved", function()
 local env, R = boot(); open(env, R)
 R.settings.fontSize = 24; R.Widgets:UpdateFonts(); R.settings.colorblindCues = true; R.settings.gridSize = 20
 local e = { id = 1790, link = "item:1790", bag = 0, slot = 1, count = 1000000, icon = 1, quality = 7, fav = 8, junk = true, slots = { { 0, 1 } }, info = { equippable = true, ilvl = 999 } }
 local row = R.UI:GetGridRow(1); R.UI:SetupGridRow(row, { items = { e } }, false)
 local c = row.cells[1]
 assert(c:GetWidth() >= 120 and c.cues.quality:GetHeight() >= 24 and c.cues.quality:GetWidth() >= 33)
 local _, _, _, _, ilvlY = c.ilvl:GetPoint(); assert(ilvlY > c.cues.quality:GetHeight())
 local text = string.rep("Long Profile Name ", 15); local clicked = false
 R.Widgets:Menu(R.UI.frame, { { text = text, func = function() clicked = true end } })
 local menu = env.RummageMenu; assert(menu:GetWidth() <= env.UIParent:GetWidth() - 24)
 local button
 for _, child in ipairs(menu.children) do if child.text and child.text:GetText() == text then button = child end end
 assert(button and button:GetHeight() >= 30 and button.text:GetHeight() >= 30)
 button.scripts.OnClick(button, "LeftButton"); assert(clicked and not menu:IsShown())
end)


test("Keep Save and Remove invalidate preview consent while preserving draft query", function()
 local env, R = boot()
 env.__addItem(0, 1, 2589, 20, { name = "Linen Cloth", quality = 0, sell = 13 })
 env.__addItem(0, 2, 2589, 16, { name = "Linen Cloth", quality = 0, sell = 13 })
 R.Tools:Show("preview"); R.Tools.queryBox:SetText("linen cloth"); R.Tools:RunPreview()
 assert(R.Tools.preview.sellUnits == 36)
 R.Tools:Show("keep"); R.Tools.keepID:SetText("2589"); R.Tools.keepCount:SetText("35"); R.Tools:SaveKeep(false)
 assert(not R.Tools.preview and R.Tools.queryBox:GetText() == "linen cloth" and R.Tools.enableButton.disabled)
 R.Tools:Show("preview"); R.Tools:EnablePreview(); assert(#R.db.junkRules == 0)
 R.Tools:RunPreview(); assert(R.Tools.preview.sellUnits == 1 and R.Tools.preview.retainedUnits == 35)
 R.Tools:Show("keep"); R.Tools:SaveKeep(true)
 assert(not R.Tools.preview and R.Tools.queryBox:GetText() == "linen cloth" and R.Tools.enableButton.disabled)
 R.Tools:Show("preview"); R.Tools:RunPreview(); assert(R.Tools.preview.sellUnits == 36)
end)


test("Forever locked original source count commits on split placement before selling one excess unit", function()
 local env, R = boot(); env.MerchantFrame:Show()
 env.__addItem(0, 1, 2589, 16, { name = "Linen Cloth", quality = 0, sell = 13, stack = 20 })
 env.__addItem(0, 2, 2589, 20, { name = "Linen Cloth", quality = 0, sell = 13, stack = 20 })
 local model = inventoryModel(env, R, { deferredSourceCount = true })
 R.Junk:SetKeep(2589, 35); local before = env.GetMoney(); R.Junk:SellAll()
 assert(env.__bags[0][1].count == 16 and env.__bags[0][1].locked and model.held.count == 1 and model.calls.sale == 0)
 model:tick(10)
 local _, totals = R.Junk:Inventory()
 assert(totals[2589] == 35 and env.__bags[0][1].count == 15 and not env.__bags[0][1].locked)
 assert(env.GetMoney() == before + 13 and model.calls.sale == 1 and #R.db.junkLog == 1 and R.db.junkLog[1].count == 1)
 assert(historyHas(R, "Sale", "Observed") and not R.Junk.ticker)
end)

test("Forever deferred source counts never sell on rejected placement or changed cursor", function()
 for _, mode in ipairs({ "reject", "cursor" }) do
  local env, R, model = reserveFixture({ deferredSourceCount = true, rejectPlace = mode == "reject" })
  local before = env.GetMoney(); R.Junk:SellAll()
  if mode == "cursor" then model.held = { id = 9999, link = "item:9999", count = 1 } end
  model:tick(20)
  assert(model.calls.sale == 0 and #R.db.junkLog == 0 and env.GetMoney() == before and not R.Junk.ticker)
  assert(env.__bags[0][1].count == 20)
  if mode == "reject" then assert(model.calls.clear == 1 and not model.held and not env.__bags[0][1].locked)
  else assert(model.calls.clear == 0 and model.held.id == 9999) end
 end
end)


test("large-text window chrome wraps measured controls without changing saved outer geometry", function()
 local env, R = boot(); env.MerchantFrame:Show(); R.Data.atBank = true
 local windows = { R.UI, R.BankUI, R.GuildUI }
 for _, ui in ipairs(windows) do
  ui:Open(); ui.frame:SetSize(680, 500)
  local buttons = { ui.tabBags, ui.tabBank, ui.allBtn, ui.viewBtn, ui.presetBtn, ui.btnSell, ui.btnSort, ui.btnRestack, ui.btnTransfer }
  if ui.tabGuild then buttons[#buttons + 1] = ui.tabGuild end
  if ui.tabGuildToggle then buttons[#buttons + 1] = ui.tabGuildToggle end
  for _, button in ipairs(buttons) do button.text.GetStringWidth = function(text) return #text:GetText() * R.settings.fontSize * 0.6 end end
  R.settings.fontSize = 24; R.Widgets:UpdateFonts(); ui:Layout()
  local header, footer = ui.chromeHeaderGeometry, ui.chromeFooterGeometry
  assert(header.rows == 2 and header.controlHeight >= 32 and header.searchWidth > 80)
  assert(ui:HeaderHeight() > 34 and ui:FooterHeight() >= 34 and ui.frame:GetWidth() == 680 and ui.frame:GetHeight() == 500)
  local _, relative, _, _, contentTop = ui.content:GetPoint()
  if relative == ui.sidebar then _, _, _, _, contentTop = ui.sidebar:GetPoint() end
  assert(-contentTop >= ui:HeaderHeight(), "content starts below wrapped header")
  for i, b in ipairs(footer.buttons) do
   assert(b.left >= 0 and b.right <= footer.available)
   for j, c in ipairs(footer.buttons) do if i ~= j and b.row == c.row then assert(b.right <= c.left or c.right <= b.left) end end
  end
  assert(footer.metadataY > footer.actionsHeight, "metadata is separate from actions")
  assert(ui.btnRestack.text:GetWidth() <= ui.btnRestack:GetWidth() - 12)
  ui.frame:SetWidth(400); ui:Layout()
  assert(ui.chromeHeaderGeometry.rows >= 2 and ui.chromeHeaderGeometry.searchWidth > 80)
  assert(ui.frame:GetWidth() == 400)
  R.settings.fontSize = 12; ui.frame:SetWidth(680); R.Widgets:UpdateFonts(); ui:Layout()
  assert(ui.chromeHeaderGeometry.rows == 1 and ui:HeaderHeight() == 34 and ui:FooterHeight() == 34)
  assert(ui.viewBtn:GetWidth() == 44 and ui.presetBtn:GetWidth() == 52 and ui.btnSort:GetWidth() == 46)
 end
end)

test("responsive chrome preserves view and cross-character toggle callbacks and metadata tooltips", function()
 local env, R = boot(); open(env, R)
 R.settings.fontSize = 24; R.UI:Layout()
 local before = R.settings.viewMode
 R.UI.viewBtn.scripts.OnClick(R.UI.viewBtn, "LeftButton")
 assert(R.settings.viewMode ~= before)
 before = R.settings.searchAllChars
 R.UI.allBtn.scripts.OnClick(R.UI.allBtn, "LeftButton")
 assert(R.settings.searchAllChars ~= before)
 for _, field in ipairs({ R.UI.freeText, R.UI.cachedText, R.UI.totalText, R.UI.currencyText }) do
  assert(field.tipFrame and field.tipFrame.scripts.OnEnter and field:GetHeight() >= 28)
 end
end)


test("chrome sizing measures intrinsic labels instead of feedback from clipped regions", function()
 local env, R = boot(); open(env, R); env.MerchantFrame:Show(); R.Data.atBank = true; R.BankUI:Open(); env.__settle(2)
 R.settings.fontSize = 24; R.Widgets:UpdateFonts()
 local buttons = { R.UI.tabBags, R.UI.tabBank, R.UI.tabGuildToggle, R.UI.allBtn, R.UI.viewBtn, R.UI.presetBtn, R.UI.btnSell, R.UI.btnRestack, R.UI.btnSort, R.UI.btnTransfer }
 for _, b in ipairs(buttons) do
  b.text.GetUnboundedStringWidth = false -- exercise legacy client fallback
  b.text.GetStringWidth = function(text) return math.min(text:GetWidth(), #text:GetText() * 23 * 0.6) end
 end
 -- The one unconstrained probe follows the real font's intrinsic glyph widths.
 local probe = R.Widgets.measureText
 assert(probe)
 probe.GetStringWidth = function(text) return #text:GetText() * 23 * 0.6 end
 R.UI:Layout()
 for _, b in ipairs(buttons) do assert(b:GetWidth() >= #b.text:GetText() * 23 * 0.6 + 16, b.text:GetText() .. " remains clipped") end
 assert(R.UI.chromeHeaderGeometry.rows == 2 and R.UI.chromeHeaderGeometry.searchWidth > 80)
 local source = R.UI.tabBank.text
 source.GetUnboundedStringWidth = function() return 75 end
 assert(R.Widgets:MeasureText(source) == 75)
 source.GetUnboundedStringWidth = function() error("unsupported runtime call") end
 assert(R.Widgets:MeasureText(source) == #source:GetText() * 23 * 0.6)
end)


-- Confirmed buyback fixture: three independent server evidence channels.
local function buybackFixture(options)
 options = options or {}
 local env, R = boot(); env.MerchantFrame:Show(); env.__money = 1000
 local link = env.__addItem(0, 1, 1900, 2, { name = "Recovered Cloth", sell = 5, stack = 20 }); env.__bags[0][1] = nil
 local id = R.Buyback:AddSale(link, 2, 10)
 local record = R.ActionHistory:Record("Sale", "Observed", { link = link, count = 2, value = 10, saleLedgerID = id })
 env.__buyback = { { link = link, count = 2, price = 10 } }
 local model = { requests = {}, link = link, id = id, historyID = record.id }
 function model:channel(request, kind)
  if request[kind] then return end; request[kind] = true
  local item = request.item
  if kind == "list" then for i, candidate in ipairs(env.__buyback) do if candidate == item then table.remove(env.__buyback, i); break end end
  elseif kind == "bag" then
   local count = options.wrongCount and 1 or item.count
   local recovered = options.wrongItem and "item:9999" or item.link
   for slot = 1, env.__bags[0].size do if not env.__bags[0][slot] then env.__bags[0][slot] = { link = recovered, count = count, id = 1900, quality = 1 }; break end end
  else env.__money = env.__money - (options.wrongMoney and item.price + 1 or item.price) end
 end
 function model:ack(order)
  local request = self.requests[#self.requests]
  for _, channel in ipairs(order or { "list", "bag", "money" }) do self:channel(request, channel); env.__ev("MERCHANT_UPDATE") end
 end
 env.BuybackItem = function(index)
  local request = { index = index, item = env.__buyback[index] }; model.requests[#model.requests + 1] = request
  if options.sync then model:ack() end
 end
 return env, R, model
end

test("buyback observes synchronous and every asynchronous evidence ordering exactly once", function()
 for _, order in ipairs({ { "list", "bag", "money" }, { "money", "bag", "list" }, { "bag", "list", "money" } }) do
  local env, R, m = buybackFixture()
  assert(R.Buyback:FromHistory(m.historyID)); assert(#m.requests == 1 and #R.db.junkLog == 1)
  m:channel(m.requests[1], order[1]); env.__ev("PLAYER_MONEY"); assert(#R.db.junkLog == 1)
  m:channel(m.requests[1], order[2]); env.__ev("BAG_UPDATE_DELAYED"); assert(#R.db.junkLog == 1)
  m:channel(m.requests[1], order[3]); env.__ev("MERCHANT_UPDATE")
  assert(#R.db.junkLog == 0 and not R.Buyback.operation and historyHas(R, "Buyback", "Observed"))
  env.__tick(30); assert(#m.requests == 1 and env.__money == 990)
 end
 local env, R, m = buybackFixture({ sync = true }); R.Junk:Buyback(1)
 assert(#m.requests == 1 and #R.db.junkLog == 0 and not R.Buyback.operation)
end)

test("buyback requires exact signature inventory quantity and money without burst-event timeout", function()
 for _, mode in ipairs({ "wrongCount", "wrongItem", "wrongMoney", "noop", "unrelated" }) do
  local options = {}; options[mode] = true
  local env, R, m = buybackFixture(options)
  env.__buyback[2] = { link = "item:888", count = 1, price = 2 }
  R.Junk:Buyback(1)
  if mode == "unrelated" then table.remove(env.__buyback, 2)
  elseif mode ~= "noop" then m:ack() end
  for i = 1, 40 do env.__ev("MERCHANT_UPDATE"); env.__ev("BAG_UPDATE_DELAYED"); env.__ev("PLAYER_MONEY") end
  assert(R.Buyback.operation and #R.db.junkLog == 1 and not historyHas(R, "Buyback", "Observed"), mode)
  env.__tick(26)
  assert(not R.Buyback.operation and #R.db.junkLog == 1 and historyHas(R, "Buyback", "Stopped"), mode)
 end
end)

test("buyback rejects missing signature APIs unknown price count insufficient funds and occupied cursor", function()
 for _, mode in ipairs({ "price", "count", "api", "funds", "cursor", "combat" }) do
  local env, R, m = buybackFixture()
  if mode == "price" then env.GetBuybackItemInfo = function() return "Cloth", 1, nil, 2 end
  elseif mode == "count" then env.GetBuybackItemInfo = function() return "Cloth", 1, 10, nil end
  elseif mode == "api" then env.GetBuybackItemInfo = nil
  elseif mode == "funds" then env.__money = 1
  elseif mode == "cursor" then env.GetCursorInfo = function() return "item", 9999 end
  else env.__combat = true end
  assert(not R.Buyback:Availability(m.historyID)); R.Buyback:FromHistory(m.historyID)
  assert(#m.requests == 0 and #R.db.junkLog == 1 and not R.Buyback.operation, mode)
 end
end)

test("buyback duplicate signatures serialize all and re-resolve shifting indices", function()
 local env, R, m = buybackFixture({ sync = true })
 local other = env.__addItem(0, 1, 1901, 1, { name = "Other", sell = 9 }); env.__bags[0][1] = nil
 R.Buyback:AddSale(other, 1, 9); R.Buyback:AddSale(m.link, 2, 10)
 env.__buyback = { { link = m.link, count = 1, price = 5 }, { link = m.link, count = 2, price = 10 }, { link = other, count = 1, price = 9 }, { link = m.link, count = 2, price = 10 } }
 R.Junk:Buyback("all")
 assert(#m.requests == 3 and m.requests[1].index == 4 and #R.db.junkLog == 0 and #env.__buyback == 1)
 assert(env.__buyback[1].count == 1 and env.__money == 971)
end)

test("buyback pending rejects repeat clicks and stops on session combat cursor API or ledger loss", function()
 for _, mode in ipairs({ "session", "combat", "cursor", "api", "ledger" }) do
  local env, R, m = buybackFixture(); R.Buyback:FromHistory(m.historyID)
  local op = R.Buyback.operation
  assert(not R.Buyback:FromHistory(m.historyID)); R.Junk:Buyback("all"); assert(#m.requests == 1)
  if mode == "session" then env.__ev("MERCHANT_CLOSED"); env.__ev("MERCHANT_SHOW")
  elseif mode == "combat" then env.__combat = true
  elseif mode == "cursor" then env.GetCursorInfo = function() return "item", 9999 end
  elseif mode == "api" then env.GetBuybackItemInfo = nil
  else R.db.junkLog = { { id = "sale:1:999", link = "item:123", count = 1, value = 1 } }; m:ack() end
  env.__tick(2); R.Buyback:Check(op, true)
  assert(not R.Buyback.operation and op.ticker.cancelled and #m.requests == 1 and not historyHas(R, "Buyback", "Observed"), mode)
  if mode == "ledger" then assert(R.db.junkLog[1].id == "sale:1:999") end
 end
end)

test("buyback removes stable ledger identity despite reorder and history clear", function()
 local env, R, m = buybackFixture()
 R.Buyback:FromHistory(m.historyID)
 local extra = R.Buyback:AddSale("item:777", 1, 3)
 R.ActionHistory:Clear(); m:ack()
 assert(#R.db.junkLog == 1 and R.db.junkLog[1].id == extra and historyHas(R, "Buyback", "Observed"))
end)

test("ledger and history sanitizer retains stable links but disables corrupt or duplicate claims", function()
 for _, corrupt in ipairs({ "bad", { false, 123, "bad" } }) do
  local env, R = boot(function(e) e.RummageDB = { junkLog = { { id = "sale:1:1", t = 1, link = "item:1", count = 1, value = 2 } }, actionHistory = corrupt } end)
  assert(#R.db.junkLog == 1 and #R.db.actionHistory == 0)
 end
 local env, R = boot(function(e)
  e.RummageDB = { junkLog = { { id = "sale:1:1", t = 1, link = "item:1", count = 1, value = 2 }, { id = "sale:1:1", t = 2, link = "item:2", count = 1, value = 3 } },
   actionHistory = { { id = 1, t = 1, action = "Sale", status = "Observed", link = "item:1", count = 1, value = 2, saleLedgerID = "sale:1:1" } } }
 end)
 assert(R.db.junkLog[1].id ~= R.db.junkLog[2].id and R.db.actionHistory[1].ledgerInvalid and not R.Buyback:Availability(R.db.actionHistory[1].id))
 local e2, R2, m = buybackFixture()
 R2.ActionHistory:Record("Sale", "Observed", { link = m.link, count = 2, value = 10 })
 R2.ActionHistory:Record("Sale", "Observed", { link = m.link, count = 2, value = 10 })
 assert(not R2.Buyback:Availability(R2.db.actionHistory[1].id))
 assert(R2.Buyback:Availability(m.historyID)) -- the new linked sale remains unique
end)

test("history Buy Back captures record identity Pending and large-font trailing width", function()
 local env, R, m = buybackFixture(); R.settings.fontSize = 24; R.Widgets:UpdateFonts(); env.UIParent:SetSize(1280, 720)
 R.Tools:Show("history"); local row
 for _, r in ipairs(R.Tools.rows) do if r.record and r.record.id == m.historyID then row = r end end
 assert(row and row.buyBack:IsShown() and not row.buyBack.disabled)
 assert(row.text:GetWidth() + row.buyBack:GetWidth() + 10 < row:GetWidth() and row.buyBack:GetHeight() >= 36)
 local click = row.buyBack.scripts.OnClick
 R.ActionHistory:Record("Transfer", "Skipped", { reason = "New Row" }); click()
 assert(#m.requests == 1 and R.Buyback.operation.current.id == m.id)
 R.Tools:Refresh(); local pending
 for _, r in ipairs(R.Tools.rows) do if r.record and r.record.id == m.historyID then pending = r end end
 assert(pending.buyBack.disabled and pending.buyBack.text:GetText() == "Pending")
 click(); assert(#m.requests == 1); m:ack(); R.Tools:Refresh()
 assert(not R.Buyback.operation)
 for _, r in ipairs(R.Tools.rows) do if r.record and r.record.id == m.historyID then assert(r.buyBack.disabled and r.buyBack.tipBody:find("Already Bought", 1, true)) end end
end)


test("buyback notification reentrancy cannot issue a cancelled or superseded request", function()
 local env, R, m = buybackFixture()
 R:Listen("ACTION_HISTORY_CHANGED", function()
  local row = R.db.actionHistory[1]
  if row and row.action == "Buyback" and row.status == "Requested" then R.Buyback:Stop("Cancelled By Listener") end
 end)
 R.Buyback:FromHistory(m.historyID)
 assert(#m.requests == 0 and not R.Buyback.operation and #R.db.junkLog == 1)
 local e2, R2, m2 = buybackFixture()
 local newSale = R2.Buyback:AddSale(m2.link, 2, 10)
 e2.__buyback[2] = { link = m2.link, count = 2, price = 10 }
 local replaced = false
 R2:Listen("ACTION_HISTORY_CHANGED", function()
  local row = R2.db.actionHistory[1]
  if not replaced and row and row.action == "Buyback" and row.status == "Observed" then
   replaced = true; R2.Buyback:Stop("Replaced"); R2.Buyback:Start({ newSale })
  end
 end)
 R2.Buyback:Start({ m2.id, newSale }); local old = R2.Buyback.operation
 m2:ack(); assert(replaced and #m2.requests == 2)
 R2.Buyback:Check(old, true); assert(#m2.requests == 2)
end)

test("history buyback availability updates immediately on combat and cursor boundaries", function()
 local env, R, m = buybackFixture(); R.Tools:Show("history")
 local function button()
  for _, row in ipairs(R.Tools.rows) do if row.record and row.record.id == m.historyID then return row.buyBack end end
 end
 assert(not button().disabled)
 env.__combat = true; env.__ev("PLAYER_REGEN_DISABLED"); assert(button().disabled and button().tipBody:find("Combat", 1, true))
 env.__combat = false; env.__ev("PLAYER_REGEN_ENABLED"); assert(not button().disabled)
 env.GetCursorInfo = function() return "item", 9999 end; env.__ev("CURSOR_CHANGED"); assert(button().disabled)
 env.GetCursorInfo = function() return nil end; env.__ev("CURSOR_CHANGED"); assert(not button().disabled)
end)

local function bankModel(options, merge)
 local env, R = boot(); env.__bags[-1] = { size = 4 }
 local link = env.__addItem(0, 1, 1910, 5, { name = "Bank Ore", stack = 20, sell = 1 })
 if merge then env.__addItem(-1, 1, 1910, 3, { name = "Bank Ore", stack = 20, sell = 1 }) end
 env.__ev("BANKFRAME_OPENED")
 local model = inventoryModel(env, R, options)
 function model:frames(n) for i = 1, n do self:tick(1); env.__update(0.2) end end
 return env, R, model, link
end

test("bank transfers verify empty placement and exact partial-stack merge after acknowledgement", function()
 for _, merge in ipairs({ false, true }) do
  local env, R, model, link = bankModel(nil, merge)
  local done = false
  R.Mover:Start(R.Mover:PlanTransfer({ { 0, 1 } }, { -1 }), "bank", function() done = true end)
  model:frames(4)
  assert(done and not R.Mover:Busy() and not env.__bags[0][1] and env.__bags[-1][1].link == link)
  assert(env.__bags[-1][1].count == (merge and 8 or 5) and historyHas(R, "Transfer", "Observed"))
 end
end)

test("bank session and combat interruption precede queued acknowledgement and never resume old work", function()
 for _, mode in ipairs({ "close", "combat", "cursor", "noack", "replaced", "count", "locked" }) do
  local env, R, model = bankModel({ rejectPlace = mode == "noack" })
  local done = false
  local planner = R.Mover:PlanTransfer({ { 0, 1 } }, { -1 })
  if mode == "replaced" then env.__addItem(0, 1, 9999, 5)
  elseif mode == "count" then env.__bags[0][1].count = 6
  elseif mode == "locked" then env.__bags[0][1].locked = true end
  R.Mover:Start(planner, "bank", function() done = true end)
  model:frames(1)
  if mode == "close" then env.__ev("BANKFRAME_CLOSED"); env.__ev("BANKFRAME_OPENED")
  elseif mode == "combat" then env.__combat = true
  elseif mode == "cursor" then model.held = { link = "item:9999", id = 9999, count = 1 } end
  model:frames(25)
  assert(not R.Mover:Busy() and not historyHas(R, "Transfer", "Observed"), mode)
  if mode == "close" or mode == "combat" or mode == "cursor" or mode == "noack" then assert(not done, mode) end
 end
end)

local function targetModel(kind, options)
 options = options or {}
 local env, R = boot(); env.__bags[0].size = 8
 local links = {}
 for slot = 1, 3 do links[slot] = env.__addItem(0, slot, 1920 + slot, 2, { name = "Target" .. slot }) end
 local target, pending, calls = {}, {}, {}
 if kind == "mail" then
  mailTarget(env); env.ATTACHMENTS_MAX_SEND = options.full and 1 or 12
  env.GetSendMailItem = function(i) local e = target[i]; if e then return "Item", 1, 1, e.count end end
  env.GetSendMailItemLink = function(i) return target[i] and target[i].link end
  if options.missing then env.GetSendMailItemLink = nil end
 else
  env.TradeFrame = env.CreateFrame("Frame", "TradeFrame"); env.TradeFrame:Show(); env.MAX_TRADABLE_ITEMS = 7
  env.GetTradePlayerItemLink = function(i) return target[i] and target[i].link end
  env.GetTradePlayerItemInfo = function(i) local e = target[i]; if e then return "Item", 1, e.count end end
  if options.missing then env.GetTradePlayerItemInfo = nil end
 end
 if options.full then for i = 1, kind == "mail" and 1 or 6 do target[i] = { link = "item:888", count = 1 } end end
 local function place(i)
  calls[#calls + 1] = i
  local source = env.__picked; local item = env.__bags[source[1]][source[2]]
  pending[#pending + 1] = function()
   env.__bags[source[1]][source[2]] = nil
   target[i] = { link = options.wrong and "item:999" or item.link, count = item.count }
  end
  if not options.delay and not options.noack then table.remove(pending, 1)() end
 end
 if kind == "mail" then env.ClickSendMailItemButton = place else env.ClickTradeButton = place end
 local entries = {}; for i = 1, 3 do entries[i] = { link = links[i], slots = { { 0, i } } } end
 return env, R, entries, target, pending, calls
end

test("mail and trade serialize exact attachment observation and trade excludes the seventh slot", function()
 for _, kind in ipairs({ "mail", "trade" }) do
  local env, R, entries, target, pending, calls = targetModel(kind, { delay = true })
  R.Mover:SendTo(kind, entries); assert(#calls == 1)
  for step = 1, 3 do table.remove(pending, 1)(); env.__tick(1) end
  env.__tick(2)
  assert(#calls == 3 and not R.Mover:Busy() and historyHas(R, kind == "mail" and "Mail" or "Trade", "Observed"))
  for _, i in ipairs(calls) do assert(i <= (kind == "mail" and 12 or 6)) end
  local e2, R2, list, _, _, attempts = targetModel(kind, { full = true })
  R2.Mover:SendTo(kind, list); assert(#attempts == 0 and not R2.Mover:Busy())
 end
end)

test("mail and trade session target and source changes stop before old acknowledgement", function()
 for _, kind in ipairs({ "mail", "trade" }) do
  for _, mode in ipairs({ "close", "combat", "cursor", "wrong", "missing", "noack", "bound", "count" }) do
   local opts = { delay = true }; opts[mode] = true
   local env, R, entries, target, pending, calls = targetModel(kind, opts)
   R.Mover:SendTo(kind, entries)
   if mode == "close" then
    if kind == "mail" then env.SendMailFrame:Hide(); env.SendMailFrame:Show() else env.TradeFrame:Hide(); env.TradeFrame:Show() end
   elseif mode == "combat" then env.__combat = true
   elseif mode == "cursor" then env.GetCursorInfo = function() return "item", 9999 end
   elseif mode == "bound" then env.__bags[0][2].bound = true
   elseif mode == "count" then env.__bags[0][2].count = 3 end
   if mode ~= "noack" then table.remove(pending, 1)() end
   env.__tick(30)
   assert(not R.Mover:Busy(), kind .. mode)
   if mode == "close" or mode == "combat" or mode == "cursor" or mode == "wrong" or mode == "missing" or mode == "noack" then
    assert(#calls == 1 and not historyHas(R, kind == "mail" and "Mail" or "Trade", "Observed"), kind .. mode)
   else assert(#calls <= 2, kind .. mode) end
  end
 end
end)


test("bank delayed acknowledgement does not complete or advance while source remains locked", function()
 local env, R, model, link = bankModel()
 local held, waiting
 env.GetCursorInfo = function() if held then return "item", held.item.id, held.item.link end end
 R.API.PickupContainerItem = function(bag, slot)
  if not held then
   held = { bag = bag, slot = slot, item = env.__bags[bag][slot] }; held.item.locked = true
  else waiting = { source = held, bag = bag, slot = slot }; held = nil end
 end
 local done = false
 R.Mover:Start(R.Mover:PlanTransfer({ { 0, 1 } }, { -1 }), "bank", function() done = true end)
 model:frames(2)
 assert(waiting and not done and not historyHas(R, "Transfer", "Observed") and R.Mover:Busy())
 local request = waiting; request.source.item.locked = nil
 env.__bags[request.bag][request.slot] = request.source.item; env.__bags[request.source.bag][request.source.slot] = nil
 model:frames(3)
 assert(done and not R.Mover:Busy() and env.__bags[-1][1].link == link and historyHas(R, "Transfer", "Observed"))
end)

test("buyback ledger linkage survives startup without legacy ambiguity", function()
 local env, R = boot(function(e)
  e.RummageDB = { junkLog = { { id = "sale:1:99", t = 1, link = "item:1900", count = 2, value = 10 } },
   actionHistory = { { id = 999, t = 1, action = "Sale", status = "Observed", link = "item:1900", count = 2, value = 10, saleLedgerID = "sale:1:99" } } }
 end)
 env.MerchantFrame:Show(); env.__buyback = { { link = "item:1900", count = 2, price = 10 } }
 local id = R.db.actionHistory[1].id
 assert(R.db.actionHistory[1].saleLedgerID == "sale:1:99" and R.Buyback:Availability(id))
 R.Buyback:FromHistory(id); env.__tick(2)
 assert(#R.db.junkLog == 0 and historyHas(R, "Buyback", "Observed"))
end)

test("buyback re-resolves merchant candidate after Requested listeners shift or replace its index", function()
 for _, replace in ipairs({ false, true }) do
  local env, R, m = buybackFixture()
  R:Listen("ACTION_HISTORY_CHANGED", function()
   local row = R.db.actionHistory[1]
   if row and row.action == "Buyback" and row.status == "Requested" then
    if replace then env.__buyback[1] = { link = "item:999", count = 1, price = 1 }
    else table.insert(env.__buyback, 1, { link = "item:999", count = 1, price = 1 }) end
   end
  end)
  R.Buyback:FromHistory(m.historyID)
  if replace then assert(#m.requests == 0 and not R.Buyback.operation)
  else assert(#m.requests == 1 and m.requests[1].index == 2 and m.requests[1].item.link == m.link) end
 end
end)


test("unknown merchant list size cannot confirm buyback despite inventory and money deltas", function()
 for _, size in ipairs({ false, -1, 0.5, math.huge, 101 }) do
  local env, R, m = buybackFixture(); R.Buyback:FromHistory(m.historyID)
  env.GetNumBuybackItems = function() return size ~= false and size or nil end
  m:ack(); env.__tick(2)
  assert(#R.db.junkLog == 1 and not historyHas(R, "Buyback", "Observed") and not R.Buyback.operation, tostring(size))
 end
end)


-- Append once to tests/cases.lua; uses its existing test/boot helpers.

-- Append once to tests/cases.lua; uses its existing test/boot helpers.
test("rule diagnostics reports every OR overlap once and keeps manual classification separate from protection", function()
 local env, R = boot()
 env.__addItem(0, 1, 2100, 5, { name = "Linen Cloth", quality = 0, sell = 2 })
 R.db.junkRules = { "linen", "type:miscellaneous | linen" }
 local before = #R.db.junkRules
 local result = assert(R.RuleDiagnostics:AnalyzeRules())
 assert(result.matchedUnits == 5 and result.overlapUnits == 5 and result.overlapPairs["1:2"] == 5 and result.sellUnits == 5)
 assert(#result.rows[1].matches == 2 and result.rows[1].detail:find("No Priority Winner", 1, true))
 R.db.junk[2100] = false
 result = assert(R.RuleDiagnostics:AnalyzeRules()); assert(result.rows[1].source == "Manual Keep" and not result.rows[1].junk and result.sellUnits == 0)
 R.db.junk[2100] = true; R.db.favorites[2100] = 2
 result = assert(R.RuleDiagnostics:AnalyzeRules()); assert(result.rows[1].junk and result.rows[1].source == "Manual Junk" and result.sellUnits == 0)
 R.settings.protectFavorites = false
 result = assert(R.RuleDiagnostics:AnalyzeRules("linen")); assert(result.sellUnits == 5 and result.draft.sellUnits == 0)
 assert(result.rows[1].detail:find("Draft Preview Excludes Favorites", 1, true) and #R.db.junkRules == before and not env.__used)
 R.Items.InSet = function() return true end
 result = assert(R.RuleDiagnostics:AnalyzeRules()); assert(result.sellUnits == 0 and result.rows[1].detail:find("Equipment", 1, true))
end)

test("rule diagnostics uses one canonical Scrap decision and exposes fallback errors unknown data and cap effects", function()
 local env, R = boot()
 env.__addItem(0, 1, 2101, 3, { name = "Stone", quality = 0, sell = 1 })
 R.settings.useScrap = true
 local calls = 0
 env.Scrap = { IsJunk = function() calls = calls + 1; return false end }
 local result = assert(R.RuleDiagnostics:AnalyzeRules()); assert(result.rows[1].source == "Scrap" and not result.rows[1].junk and result.sellUnits == 0)
 env.Scrap.IsJunk = function() error("unavailable") end
 result = assert(R.RuleDiagnostics:AnalyzeRules()); assert(result.rows[1].junk and result.rows[1].detail:find("Plugin Error", 1, true))
 R.Items.Info = function() return nil end
 result = assert(R.RuleDiagnostics:AnalyzeRules()); assert(result.sellUnits == 0 and result.rows[1].detail:find("Unknown Item Data", 1, true))
 assert(not R.RuleDiagnostics:AnalyzeRules("(|) | stone"))
 local e2, R2 = boot(); e2.__bags[0].size = 15; R2.settings.buybackSafe = true; R2.db.junkRules = { "cloth", "cloth" }
 for i = 1, 15 do e2.__addItem(0, i, 2110 + i, 1, { name = "Cloth" .. i, quality = 0, sell = i }) end
 result = assert(R2.RuleDiagnostics:AnalyzeRules()); assert(result.overlapUnits == 15 and result.sellUnits == 12)
 local capped = 0; for _, row in ipairs(result.rows) do if row.detail:find("Batch Limit", 1, true) then capped = capped + 1 end end
 assert(capped == 3)
end)

test("vendor summary uses private deduplicated facts independent of history and raw wallet changes", function()
 local env, R = boot(); env.MerchantFrame:Show(); env.__ev("MERCHANT_SHOW")
 env.__addItem(0, 1, 2120, 5, { quality = 0, sell = 5 }); env.__addItem(0, 2, 2120, 4, { quality = 0, sell = 5 }); R.Junk:SetKeep(2120, 3)
 local V, token = R.VendorSession, R.VendorSession:Token()
 V:Record("Sale", "Candidate", { session = token, itemID = 2120 })
 V:Record("Sale", "Requested", { session = token, operationID = "one", itemID = 2120 })
 local full = { session = token, operationID = "one", saleLedgerID = "sale:2:1", itemID = 2120, count = 2, value = 10, slotsFreed = 1 }
 assert(V:Record("Sale", "Observed", full)); assert(not V:Record("Sale", "Observed", full))
 local partial = { session = token, operationID = "two", saleLedgerID = "sale:2:2", itemID = 2120, count = 1, value = 5, slotsFreed = 0 }
 V:Record("Split", "Observed", { session = token, operationID = "two", itemID = 2120, slotsConsumed = 1 })
 V:Record("Sale", "Observed", partial)
 R.ActionHistory:Clear(); for i = 1, 110 do R.ActionHistory:Record("Sale", "Requested", { count = 999, value = 999, reason = "Not A Private Fact" }) end
 env.__money = env.GetMoney() + 9999
 local result = V:Summary(); assert(result.observedStacks == 2 and result.observedUnits == 3 and result.gross == 15 and result.retained == 3 and result.slotsFreed == 1 and result.stagingSlots == 0)
 assert(V:Record("Buyback", "Observed", { session = token, operationID = "back", saleLedgerID = "sale:2:1", itemID = 2120, count = 2, value = 10 }))
 assert(not V:Record("Buyback", "Observed", { session = token, operationID = "duplicate", saleLedgerID = "sale:2:1", itemID = 2120, count = 2, value = 10 }))
 result = V:Summary(); assert(result.gross == 15 and result.buybackCost == 10 and result.net == 5)
end)

test("vendor close seals epochs and fully retained candidates remain counted once", function()
 local env, R = boot(); env.MerchantFrame:Show(); env.__ev("MERCHANT_SHOW")
 env.__addItem(0, 1, 2130, 5, { quality = 0, sell = 1 }); R.Junk:SetKeep(2130, 10)
 local V, old = R.VendorSession, R.VendorSession:Token()
 V:Record("Sale", "Candidate", { session = old, itemID = 2130 }); V:Record("Sale", "Candidate", { session = old, itemID = 2130 })
 assert(V:Summary().retained == 5 and V:Summary().gross == 0 and V:Summary().summary:find("No Observed Sales", 1, true))
 V:Record("Split", "Observed", { session = old, operationID = "stage", itemID = 2130, slotsConsumed = 1 })
 V:Record("Sale", "Stopped", { session = old, operationID = "stage", itemID = 2130 })
 assert(V:Summary().stagingSlots == 1 and V:Summary().stopped == 1)
 env.__ev("MERCHANT_CLOSED"); assert(not V:Summary().active and V:Summary().retained == 5)
 env.__ev("MERCHANT_SHOW"); assert(V:Token() ~= old)
 assert(not V:Record("Sale", "Observed", { session = old, operationID = "late", saleLedgerID = "sale:2:3", itemID = 2130, count = 1, value = 1, slotsFreed = 1 }))
 assert(V:Summary().observedStacks == 0)
 V:Record("Buyback", "Observed", { session = V:Token(), operationID = "oldBuyback", saleLedgerID = "sale:1:99", itemID = 2130, count = 1, value = 20 })
 local result = V:Summary(); assert(result.net == -20 and result.rows[4].detail:sub(1, 1) == "-")
end)

test("vendor retained quantity is Unknown when live quantity capture is unavailable", function()
 local env, R = boot(); env.MerchantFrame:Show(); env.__ev("MERCHANT_SHOW")
 R.VendorSession:Record("Sale", "Candidate", { session = R.VendorSession:Token(), itemID = 2140 })
 local original = R.API.GetNumSlots
 R.API.GetNumSlots = function(bag) if bag == 0 then return nil end; return original(bag) end
 local result = R.VendorSession:Summary(); assert(result.retained == nil and result.rows[5].detail == "Unknown")
end)

test("Planning has four paged native views with bounded typography and no reopening allocations", function()
 local env, R = boot(); env.UIParent:SetSize(1280, 720)
 for i = 1, 20 do R.Restock:SetTarget(2200 + i, i) end
 R.Planning:Show("restock"); local count = #env.__frames
 for _, font in ipairs({ 6, 12, 24 }) do
  R.settings.fontSize = font; R.Widgets:UpdateFonts()
  for _, tab in ipairs({ "restock", "rules", "vendor", "forecast" }) do
   R.Planning:Show(tab); local P, g = R.Planning, R.Planning.layout
   assert(P.status:GetHeight() >= g.line * 3 and g.rowTop >= g.statusTop + g.statusHeight + 10)
   assert(g.rowTop + P.pageSize * (g.rowHeight + 2) + g.control + 18 <= P.frame:GetHeight())
   for _, row in ipairs(P.rows) do local _, _, _, _, y = row.detail:GetPoint(); assert(-y >= row.text:GetHeight() + 4) end
   assert(P.frame:GetWidth() <= 1280 and P.frame:GetHeight() <= 720 and P.frame:GetScale() <= 1)
  end
 end
 assert(#env.__frames == count)
 R.Planning:Show("restock"); assert(R.Planning.pageSize < 8)
 R.Planning.next:Click(); assert(R.Planning.page == 2); R.Planning.previous:Click(); assert(R.Planning.page == 1)
end)

test("Planning restock executes only captured confirmation and draft/query changes invalidate views", function()
 local env, R = boot(); R.Planning:Show("restock")
 local P = R.Planning
 P.restockID:SetText("2300"); P.restockCount:SetText("1.5"); P:SaveTarget(false); assert(not R.db.restockTargets[2300])
 P.restockCount:SetText("5"); P:SaveTarget(false); assert(R.db.restockTargets[2300] == 5 and not P.preview)
 local token = { executable = true, moves = { {} }, rows = {}, forecast = { known = true, netCarriedSlots = -1 } }
 local oldPreview, oldExecute = R.Restock.Preview, R.Restock.Execute
 R.Restock.Preview = function() return token end
 local executed
 R.Restock.Execute = function(_, preview) executed = preview; return true end
 P:Run(); P:ConfirmExecute(); assert(not executed and env.__popup.which == "RUMMAGE_CONFIRM_RESTOCK")
 env.StaticPopupDialogs.RUMMAGE_CONFIRM_RESTOCK.OnAccept(nil, env.__popup.args[3]); assert(executed == token and not P.preview)
 R.Restock.Preview, R.Restock.Execute = oldPreview, oldExecute
 P:SaveTarget(true); assert(not R.db.restockTargets[2300])
 P:Show("rules"); P.queryBox:SetText("(|) | cloth"); P:Run(); assert(not P.result and P.status:GetText() ~= "")
 P:Show("forecast"); P.queryBox:SetText(""); P:Run(); assert(P.result)
 P.queryBox:SetText("cloth"); P.queryBox.scripts.OnTextChanged(P.queryBox); assert(not P.result)
 local menu; R.Widgets.Menu = function(_, _, entries) menu = entries end
 P:ChooseForecast(P.kindButton)
 for _, entry in ipairs(menu) do if entry.text == "From Bank" then entry.func() end end
 assert(P.forecastKind == "fromBank" and not P.result)
end)


test("vendor summary consumes real observed sale and buyback facts before history notification side effects", function()
 local env, R = boot(); env.MerchantFrame:Show(); env.__ev("MERCHANT_SHOW")
 local link = env.__addItem(0, 1, 2400, 20, { name = "Session Cloth", quality = 0, sell = 3, stack = 20 })
 R.Junk:SetKeep(2400, 7)
 local model = inventoryModel(env, R, { deferredSourceCount = true })
 local cleared = false
 R:Listen("ACTION_HISTORY_CHANGED", function()
  local row = R.db.actionHistory[1]
  if not cleared and row and row.action == "Sale" and row.status == "Observed" then cleared = true; R.ActionHistory:Clear() end
 end)
 R.Junk:SellAll(); model:tick(12)
 local result = R.VendorSession:Summary()
 assert(cleared and result.observedStacks == 1 and result.observedUnits == 13 and result.gross == 39 and result.slotsFreed == 0 and result.stagingSlots == 0 and result.retained == 7)
 env.__buyback = { { link = link, count = 13, price = 39 } }
 R.Junk:Buyback(1); env.__tick(3)
 result = R.VendorSession:Summary(); assert(result.gross == 39 and result.buybackCost == 39 and result.net == 0)
 local token = result.session
 env.__ev("MERCHANT_CLOSED"); env.__ev("MERCHANT_SHOW")
 assert(R.VendorSession:Summary().gross == 0 and not R.VendorSession:Record("Sale", "Observed", { session = token, operationID = "stale", saleLedgerID = "sale:2:999", itemID = 2400, count = 1, value = 3, slotsFreed = 1 }))
end)


local function restockFixture(options)
 local env, R = boot()
 R.API.BankBagList = { -1 }; env.__bags[-1] = { size = 4 }
 env.__addItem(0, 1, 2000, 7, { name = "Restock Cloth", stack = 15, sell = 2 })
 env.__addItem(-1, 1, 2000, 50, { name = "Restock Cloth", stack = 15, sell = 2 })
 env.__ev("BANKFRAME_OPENED"); R.Restock:SetTarget(2000, 20)
 local model = inventoryModel(env, R, options)
 function model:frames(n) for i = 1, n do self:tick(1); env.__update(0.25) end end
 return env, R, model
end

test("restock oracle withdraws exact thirteen using existing capacity eight and one new slot five", function()
 for _, deferred in ipairs({ false, true }) do
  local env, R, model = restockFixture({ deferredSourceCount = deferred })
  local preview = R.Restock:Preview()
  assert(preview.executable and preview.rows[1].plannedWithdraw == 13 and #preview.moves == 2)
  assert(preview.moves[1].count == 8 and preview.moves[2].count == 5 and preview.forecast.netCarriedSlots == -1)
  assert(R.Restock:Execute(preview)); model:frames(12)
  local totals = R.InventoryPlan:Totals(R.InventoryPlan:Capture(R.API.InvBagList, false))
  assert(totals[2000] == 20 and env.__bags[-1][1].count == 37 and not R.Restock.operation and not R.Mover:Busy())
  assert(historyHas(R, "Transfer", "Observed", "Restock") and env.__bags[0][1].count == 15 and env.__bags[0][2].count == 5)
 end
end)

test("restock consent rejects modified superseded configuration session and source snapshots", function()
 for _, mode in ipairs({ "modified", "latest", "target", "session", "source", "count", "locked", "destination" }) do
  local env, R, model = restockFixture()
  local preview = R.Restock:Preview()
  if mode == "modified" then preview.moves[1].count = 99
  elseif mode == "latest" then R.Restock:Preview()
  elseif mode == "target" then R.Restock:SetTarget(2000, 30)
  elseif mode == "session" then env.__ev("BANKFRAME_CLOSED"); env.__ev("BANKFRAME_OPENED")
  elseif mode == "source" then env.__addItem(-1, 1, 9999, 50)
  elseif mode == "count" then env.__bags[-1][1].count = 49
  elseif mode == "locked" then env.__bags[-1][1].locked = true
  else env.__bags[0][1].count = 8 end
  assert(not R.Restock:Execute(preview), mode); model:frames(3)
  assert(model.calls.pickup == 0 and model.calls.split == 0)
 end
end)

test("restock shrinks current deficit but never expands original consent after outside changes", function()
 local env, R, model = restockFixture()
 local preview = R.Restock:Preview(); local added = false
 R:Listen("ACTION_HISTORY_CHANGED", function()
  local e = R.db.actionHistory[1]
  if not added and e and e.action == "Transfer" and e.status == "Observed" then added = true; env.__addItem(0, 3, 2000, 2, { stack = 15 }) end
 end)
 assert(R.Restock:Execute(preview)); model:frames(15)
 local totals = R.InventoryPlan:Totals(R.InventoryPlan:Capture(R.API.InvBagList, false))
 assert(added and totals[2000] == 20 and env.__bags[-1][1].count == 39, "only eleven were still needed")
 local e2, R2, m2 = restockFixture(); local p2 = R2.Restock:Preview(); assert(R2.Restock:Execute(p2)); R2.Restock:SetTarget(2000, 30); m2:frames(3)
 assert(m2.calls.split == 0 and not R2.Restock.operation)
end)

test("restock blocks unknown carried stack family bank capacity unsupported splits and met targets", function()
 for _, mode in ipairs({ "carried", "stack", "family", "bank", "split", "met", "closed", "full" }) do
  local env, R, model = restockFixture()
  if mode == "carried" then local get = R.API.GetSlotInfo; R.API.GetSlotInfo = function(bag, slot) if bag == 0 and slot == 2 then error("Unknown Slot") end; return get(bag, slot) end
  elseif mode == "stack" then local info = R.API.GetItemInfo; R.API.GetItemInfo = function(link) local a,b,c,d,e,f,g,_,i,j,k,l,m,n = info(link); return a,b,c,d,e,f,g,nil,i,j,k,l,m,n end
   env.__addItem(0, 1, 2001, 7, { stack = 15 }); env.__addItem(-1, 1, 2001, 50, { stack = 15 }); R.Restock:SetTarget(2000, 0); R.Restock:SetTarget(2001, 20)
  elseif mode == "family" then R.API.GetItemFamily = function() return nil end
  elseif mode == "bank" then env.__bags[-1].size = 0
  elseif mode == "split" then R.API.SplitContainerItem = nil
  elseif mode == "met" then R.Restock:SetTarget(2000, 7)
  elseif mode == "closed" then env.__ev("BANKFRAME_CLOSED")
  else env.__bags[0].size = 1; env.__bags[0][1].count = 15; R.Restock:SetTarget(2000, 30) end
  local p = R.Restock:Preview(); assert(not p.executable, mode)
  assert(not R.Restock:Execute(p) and model.calls.pickup == 0 and model.calls.split == 0)
  if mode == "carried" then assert(not p.rows[1].carriedKnown and p.rows[1].reason:find("Unknown", 1, true)) end
 end
end)

test("restock exact link variants prefer compatible special slots and reserve each destination once", function()
 local env, R, model = restockFixture()
 env.__bags[0].size = 1; env.__bags[1] = { size = 2 }
 env.__addItem(-1, 2, 2000, 6, { stack = 15 }); env.__bags[-1][2].link = env.__bags[-1][2].link .. "variant"
 R.API.GetNumFreeSlots = function(bag) return 2, bag == 1 and 8 or 0 end
 R.API.GetItemFamily = function() return 8 end
 R.Restock:SetTarget(2000, 25)
 local p = R.Restock:Preview(); assert(#p.moves >= 2)
 assert(p.moves[1].to[1] == 0 and p.moves[1].count == 8)
 local occupied = {}; for _, m in ipairs(p.moves) do if not m.destLink then local key = m.to[1] .. ":" .. m.to[2]; assert(not occupied[key]); occupied[key] = true end end
 assert(R.Restock:Execute(p)); model:frames(20)
 assert(R.InventoryPlan:Totals(R.InventoryPlan:Capture(R.API.InvBagList, false))[2000] == 25)
end)

test("restock metadata replacement interruption and rejected acknowledgement release singleton ownership", function()
 for _, mode in ipairs({ "familyBefore", "familyDuring", "combat", "close", "cursor", "cancel", "reject" }) do
  local env, R, model = restockFixture({ rejectPlace = mode == "reject" })
  local preview = R.Restock:Preview()
  if mode == "familyBefore" then R.API.GetNumFreeSlots = function() return 0, 64 end; assert(not R.Restock:Execute(preview))
  else
   assert(R.Restock:Execute(preview)); model:frames(1)
   if mode == "familyDuring" then R.API.GetNumFreeSlots = function() return 0, 64 end
   elseif mode == "combat" then env.__combat = true
   elseif mode == "close" then env.__ev("BANKFRAME_CLOSED"); env.__ev("BANKFRAME_OPENED")
   elseif mode == "cursor" then model.held = { id = 9999, link = "item:9999", count = 1 }
   elseif mode == "cancel" then R.Restock:Cancel() end
  end
  model:frames(25)
  assert(not R.Restock.operation and not R.Mover:Busy() and not historyHas(R, "Transfer", "Observed"), mode)
  if mode == "cursor" then assert(model.held.id == 9999 and model.calls.clear == 0) end
 end
end)

test("restock request listeners cannot replace source or approved deficit before native pickup", function()
 local env, R, model = restockFixture(); local p = R.Restock:Preview()
 R:Listen("ACTION_HISTORY_CHANGED", function()
  local e = R.db.actionHistory[1]
  if e and e.action == "Transfer" and e.status == "Requested" then env.__bags[-1][1].count = 49 end
 end)
 assert(R.Restock:Execute(p)); model:frames(3)
 assert(model.calls.split == 0 and model.calls.pickup == 0 and not R.Restock.operation)
end)

test("restock targets migrate sanitize round-trip explicit empties atomically and stay outside profiles", function()
 local env, R = boot(function(e) e.RummageDB = { version = 6, restockTargets = { [1] = 7, [2] = 0, [3] = -1, [4] = 1.5, [1e100] = 9 } } end)
 assert(R.db.version == 7 and R.db.restockTargets[1] == 7 and R.db.restockTargets[2] == nil and R.db.restockTargets[1e100] == nil)
 assert(not R.Restock:SetTarget(1, 1.5) and not R.Restock:SetTarget(0, 1))
 R.Restock:SetTarget(2589, 35); local out = R:ExportSettings(); R.db.restockTargets = {}; assert(R:ImportSettings(out)); assert(R.db.restockTargets[2589] == 35)
 assert(R:ImportSettings("RUM1;scale=1") and R.db.restockTargets[2589] == 35)
 assert(not R:ImportSettings("RUM1;scale=1.8;restock.2589=1.5") and R.settings.scale == 1 and R.db.restockTargets[2589] == 35)
 assert(R:ImportSettings("RUM1;restockTargets.present=1") and next(R.db.restockTargets) == nil)
 R.Restock:SetTarget(1, 2); R:SaveProfile("Targets"); R.Restock:SetTarget(1, 3); R:ApplyProfile("Targets"); assert(R.db.restockTargets[1] == 3)
end)

test("forecast uses enabled junk plan not a hypothetical query rule and handles full partial blocked sales", function()
 local env, R = boot(); env.__addItem(0, 1, 2010, 10, { name = "Cloth", quality = 1, sell = 1, stack = 20 })
 local no = assert(R.InventoryPlan:Forecast("sale", "cloth")); assert(no.netCarriedSlots == 0 and #no.rows == 0)
 R.db.junk[2010] = true; local full = R.InventoryPlan:Forecast("sale", "cloth"); assert(full.netCarriedSlots == 1)
 R.Junk:SetKeep(2010, 7); local partial = R.InventoryPlan:Forecast("sale", "cloth"); assert(partial.netCarriedSlots == 0 and partial.temporarySlotsNeeded == 1 and partial.blockedMoves == 0)
 env.__bags[0].size = 1; local blocked = R.InventoryPlan:Forecast("sale", "cloth"); assert(blocked.netCarriedSlots == 0 and blocked.blockedMoves == 1)
 assert(env.__bags[0][1].count == 10 and not env.__picked and not env.__split and not env.__used)
end)

test("slot allocator forecasts signed carried effects for disjoint bags and marks overlaps unsupported", function()
 local env, R = boot(); env.__addItem(0, 1, 2020, 5, { stack = 20, sell = 1 }); env.__bags[0].size = 1; env.__bags[1] = { size = 1 }
 local from = R.InventoryPlan:Capture({ 0 }, false); local to = R.InventoryPlan:Capture({ 1 }, false)
 local empty = R.InventoryPlan:Allocate(from, to, { [2020] = 5 }); assert(empty.netCarriedSlots == 0)
 env.__addItem(1, 1, 2020, 3, { stack = 20, sell = 1 }); to = R.InventoryPlan:Capture({ 1 }, false)
 local merge = R.InventoryPlan:Allocate(from, to, { [2020] = 5 }); assert(merge.netCarriedSlots == 1 and #merge.moves == 1)
 local overlap = R.InventoryPlan:Allocate(from, from, { [2020] = 5 }); assert(not overlap.known and #overlap.moves == 0)
 local own = R.InventoryPlan:Destination(from.slots[1], from.slots); assert(own == nil)
 local partial = R.InventoryPlan:Allocate(from, to, { [2020] = 2 }); assert(partial.netCarriedSlots == 0)
end)

test("forecast bank signed slots and unknown quantities are conditional with no inventory mutation", function()
 local env, R, model = restockFixture()
 local bank = assert(R.InventoryPlan:Forecast("fromBank", "restock")); assert(bank.netCarriedSlots < 0)
 local bags = assert(R.InventoryPlan:Forecast("toBank", "restock")); assert(bags.netCarriedSlots == 1)
 assert(model.calls.pickup == 0 and model.calls.split == 0 and env.__bags[-1][1].count == 50)
 env.__ev("BANKFRAME_CLOSED"); assert(not R.InventoryPlan:Forecast("fromBank", "").known)
 local original = R.API.GetSlotInfo; R.API.GetSlotInfo = function(bag, slot) if bag == 0 and slot == 2 then error("Unknown") end; return original(bag, slot) end
 assert(not R.InventoryPlan:Forecast("sale", "").known)
end)

test("vendor private summary listener closing and reopening cannot issue old-batch followups", function()
 local env, R = boot(); env.__bags[0].size = 4
 env.__addItem(0, 1, 2030, 1, { quality = 0, sell = 3 }); env.__addItem(0, 2, 2031, 1, { quality = 0, sell = 4 })
 env.MerchantFrame:Show(); env.__ev("MERCHANT_SHOW")
 local interrupted = false
 R:Listen("VENDOR_SUMMARY_CHANGED", function()
  if not interrupted and R.VendorSession:Summary().observedStacks == 1 then
   interrupted = true; env.__ev("MERCHANT_CLOSED"); env.__ev("MERCHANT_SHOW")
  end
 end)
 R.Junk:SellAll(); env.__tick(5)
 assert(interrupted and #env.__used == 1 and R.VendorSession:Summary().observedStacks == 0 and env.__bags[0][2])
end)

test("Planning shows numeric bank lower bounds and unavailable bank quantities as Unknown", function()
 local env, R = boot(); R.Planning:Show("restock")
 local row = { itemID = 2420, target = 10, carried = 0, carriedKnown = false, remainingDeficit = 10, deficitKnown = false, availableBank = 3, bankKnown = false, availableBankLowerBound = true, plannedWithdraw = 0, reason = "Unknown Container" }
 R.Planning.preview = { rows = { row }, moves = {}, executable = false, forecast = { known = false } }
 R.Planning:Refresh()
 assert(R.Planning.rows[1].text:GetText():find("Carried Unknown", 1, true))
 assert(R.Planning.rows[1].detail:GetText():find("At Least 3 (Unknown Total)", 1, true) and not R.Planning.rows[1].detail:GetText():find("true", 1, true))
 row.availableBank = nil; R.Planning:Refresh()
 assert(R.Planning.rows[1].detail:GetText():find("Bank Unknown", 1, true) and not R.Planning.rows[1].detail:GetText():find("At Least", 1, true))
end)


test("requested vendor notifications revalidate whole sale and split eligibility before native APIs", function()
 for _, partial in ipairs({ false, true }) do
  local env, R = boot(); env.__addItem(0, 1, 2040, 20, { quality = 0, sell = 2, stack = 20 })
  env.MerchantFrame:Show(); env.__ev("MERCHANT_SHOW")
  if partial then R.Junk:SetKeep(2040, 7) end
  local model = inventoryModel(env, R)
  local changed = false
  R:Listen("VENDOR_SUMMARY_CHANGED", function()
   if not changed and R.Junk.saleState then changed = true; R.Junk:SetKeep(2040, 20) end
  end)
  R:Listen("ACTION_HISTORY_CHANGED", function()
   local e = R.db.actionHistory[1]
   if partial and e and e.action == "Split" and e.status == "Requested" then R.Junk:SetKeep(2040, 20) end
  end)
  R.Junk:SellAll(); model:tick(5)
  assert(model.calls.sale == 0 and model.calls.split == 0 and env.__bags[0][1].count == 20)
 end
 local env, R, model = reserveFixture()
 R:Listen("ACTION_HISTORY_CHANGED", function()
  local e = R.db.actionHistory[1]
  if e and e.action == "Split" and e.status == "Requested" and e.reason == "Place Split Stack In Empty Bag Slot" then env.__bags[0][1].count = 30 end
 end)
 R.Junk:SellAll(); model:tick(5)
 assert(model.calls.pickup == 0 and model.calls.sale == 0, "changed source must be rejected before placement")
end)

test("restock before-placement carried growth kills exact deficit validation without over-target withdrawal", function()
 local env, R, model = restockFixture(); local preview = R.Restock:Preview()
 assert(R.Restock:Execute(preview)); model:frames(1)
 env.__addItem(0, 3, 2000, 10, { stack = 15 })
 model:frames(5)
 local totals = R.InventoryPlan:Totals(R.InventoryPlan:Capture(R.API.InvBagList, false))
 assert(totals[2000] == 17 and env.__bags[-1][1].count == 50 and not R.Restock.operation)
end)

test("forecast visible snapshots invalidate on keep rule protection or selection refresh", function()
 local env, R = boot(); env.__addItem(0, 1, 2050, 10, { quality = 0, sell = 1, stack = 20 })
 R.Planning:Show("forecast"); R.Planning:Run(); assert(R.Planning.result)
 R.Junk:SetKeep(2050, 7); assert(not R.Planning.result)
 R.Planning:Run(); assert(R.Planning.result)
 R.settings.protectFavorites = not R.settings.protectFavorites; R:RequestRefresh(); assert(not R.Planning.result)
end)

test("controller navigation: D-pad, A/B/X/Y and shoulders; off without a controller, in search or combat", function()
  local env, R = boot(function(e)
    e.__pad = true
    e.C_GamePad = { IsEnabled = function() return e.__pad end }
  end)
  env.__addItem(0, 1, 210, 1, { name = "A", quality = 1 })
  env.__addItem(0, 2, 211, 1, { name = "B", quality = 1 })
  env.__addItem(0, 3, 212, 1, { name = "C", quality = 1 })
  R.Data:ScanInventory()
  open(env, R)
  local UI, f = R.UI, R.UI.frame
  assert(f.gamepad == true, "controller buttons captured while shown")
  local press = f.scripts.OnGamePadButtonDown
  assert(press, "OnGamePadButtonDown set")
  press(f, "PADDDOWN")
  assert(UI.selected == UI:NavEntries()[1], "D-pad down selects")
  assert(f.propagate == false, "consumed")
  assert(env.GameTooltip:IsShown(), "tooltip follows the selection")
  UI.list:SetHeight(400)  -- the stub doesn't resolve anchors: give the list a height
  press(f, "PADRSHOULDER")
  assert(UI.selected == UI:NavEntries()[3], "shoulder pages (clamped at the end)")
  press(f, "PADLSHOULDER")
  assert(UI.selected == UI:NavEntries()[1], "left shoulder pages back")
  press(f, "PADDDOWN"); press(f, "PADDDOWN")
  press(f, "PAD1")
  assert(env.__used and #env.__used == 1, "A uses the item")
  local favBefore = R.db.favorites[UI.selected.id]
  press(f, "PAD3")
  assert(R.db.favorites[UI.selected.id] ~= favBefore, "X cycles favorite")
  local junkBefore = R.Junk:IsJunk(UI.selected)
  press(f, "PAD4")
  assert(R.Junk:IsJunk(UI.selected) ~= junkBefore, "Y toggles junk")
  -- left/right change category in the list view
  local cat = UI.category
  press(f, "PADDRIGHT"); env.__settle(2)
  assert(UI.category ~= cat, "right goes to the next category")
  press(f, "PADDLEFT"); env.__settle(2)
  assert(UI.category == cat, "left comes back")
  -- unhandled buttons pass through to the game
  press(f, "PADLSTICK")
  assert(f.propagate == true, "unmapped button propagates")
  -- search focus, combat and no controller all yield
  UI.searchBox:SetFocus()
  assert(UI:HandlePadButton("PADDDOWN") == false); UI.searchBox:ClearFocus()
  env.__combat = true; assert(UI:HandlePadButton("PADDDOWN") == false); env.__combat = false
  env.__pad = false; assert(UI:HandlePadButton("PADDDOWN") == false); env.__pad = true
  R.settings.gamepadNav = false; assert(UI:HandlePadButton("PADDDOWN") == false); R.settings.gamepadNav = true
  -- B clears the selection, then closes
  UI:HandlePadButton("PADDDOWN")
  press(f, "PAD2")
  assert(UI.selected == nil and f:IsShown(), "B clears first")
  press(f, "PAD2")
  assert(not f:IsShown() and f.gamepad == false, "B closes and releases the controller")
  -- combat releases capture
  open(env, R)
  env.__ev("PLAYER_REGEN_DISABLED")
  assert(f.gamepad == false, "released in combat")
  assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("controller input goes to the window used last; grid D-pad moves by one", function()
  local env, R = boot(function(e) e.C_GamePad = { IsEnabled = function() return true end } end)
  env.__addItem(0, 1, 220, 1, { name = "A" }); env.__addItem(0, 2, 221, 1, { name = "B" })
  R.Data:ScanInventory()
  open(env, R)
  env.SlashCmdList.RUMMAGE("bank"); env.__settle(4)
  assert(R.gamepadUI == R.BankUI, "last shown window")
  assert(R.UI:HandlePadButton("PADDDOWN") == false, "Bags yields to the Bank window")
  R.UI.frame.scripts.OnMouseDown(R.UI.frame)
  assert(R.gamepadUI == R.UI, "click marks Bags")
  assert(R.UI:HandlePadButton("PADDDOWN") == true, "clicking Bags takes the controller")
  R.settings.viewMode = "grid"; R:RequestRefresh(); env.__settle(4)
  local list = R.UI:NavEntries()
  R.UI:SelectEntry(list[1])
  R.UI:HandlePadButton("PADDRIGHT")
  assert(R.UI.selected == list[2], "grid right moves by one")
end)

test("expansion, tooltip-text and battle-pet search fields and the Exp column work off cached item data", function()
 local env, R = boot()
 local link1 = env.__addItem(0, 1, 701, 1, { name = "Wrath Relic", class = 2, expansion = 2, tooltip = "Unique\nSoulbound" })
 local link2 = env.__addItem(0, 2, 702, 1, { name = "Cat Figurine", class = 15, expansion = 0, tooltip = "Battle Pet\nBinds when picked up" })
 R.Data:ScanInventory()
 local function entryFor(link)
  local id = R.ItemID(link)
  return { id = id, link = link, count = 1, lname = env.__items[id].name:lower(), quality = env.__items[id].quality,
    info = R.Items:Info(link) }
 end
 local e1, e2 = entryFor(link1), entryFor(link2)
 assert(R.Search:Matches("exp:wrath", e1) and not R.Search:Matches("exp:wrath", e2))
 assert(R.Search:Matches("exp:classic", e2) and not R.Search:Matches("exp:classic", e1))
 assert(R.Search:Matches('tooltip:"soulbound"', e1) and not R.Search:Matches('tooltip:"soulbound"', e2))
 assert(R.Search:Matches("tooltip:battle", e2) and not R.Search:Matches("tooltip:battle", e1))
 assert(R.Search:Matches("#pet", e2) and not R.Search:Matches("#pet", e1))
 assert(R.Search:Matches("!#pet exp:wrath", e1))
 assert(R.Columns:ValueOf("exp", e1) == "Wrath of the Lich King")
 assert(not env.__errors, "errors: " .. tostring(env.__errors and env.__errors[1]))
end)

test("reagent deposit classifies trade goods only, skips locked stacks, and prefers the client deposit-all", function()
  local env, R = boot()
  R.API.REAGENTBANK = -3; env.__bags[-3] = { size = 98 }
  local herb = env.__addItem(0, 1, 710, 20, { name = "Fadeleaf", class = 7, stack = 20 })
  local dust = env.__addItem(0, 2, 711, 5, { name = "Dust", class = 5, stack = 20 })
  local gear = env.__addItem(0, 3, 712, 1, { name = "Sword", class = 2, equip = "INVTYPE_MAINHAND" })
  env.__addItem(0, 4, 713, 5, { name = "Sungrass", class = 7, stack = 20 })
  env.__bags[0][4].locked = true
  assert(R.API.REAGENTBANK == -3)
  assert(R.Mover:IsReagent(herb) and R.Mover:IsReagent(dust) and not R.Mover:IsReagent(gear) and not R.Mover:IsReagent(nil))
  local sources, n = R.Mover:ReagentSources()
  assert(n == 2 and sources[1][1] == 0 and sources[1][2] == 1 and sources[2][2] == 2, "locked stacks and gear are not sources")
  assert(R.Mover:HasReagents())
  assert(not R.Mover:DepositReagents(), "refused away from a banker")
  R.Data.atBank = true; R.BankUI:Open(); env.__settle(2)
  local calls = 0; env.DepositReagentBank = function() calls = calls + 1 end
  assert(R.Mover:DepositReagents() == true and calls == 1, "client deposit-all preferred")
  env.DepositReagentBank = nil
  assert(R.Mover:DepositReagents() == true and R.Mover:IsShown(), "fallback starts the sequential mover")
  R.Mover:Stop()
  env.__bags[0][1], env.__bags[0][2] = nil, nil
  assert(not R.Mover:HasReagents() and not R.Mover:DepositReagents(), "no reagents left")
  R.API.REAGENTBANK = nil
  assert(not R.Mover:HasReagents() and not R.Mover:DepositReagents(), "client without a reagent bank")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("footer shows Buyback only with a merchant and sale log, Reagents only at a banker with reagents, clicks route correctly", function()
  local env, R = boot()
  R.API.REAGENTBANK = -3; env.__bags[-3] = { size = 98 }
  env.__addItem(0, 1, 720, 20, { name = "Fadeleaf", class = 7 })
  R.Data:ScanInventory()
  R.UI:Open(); env.__settle(2)
  assert(not R.UI.btnBuyback:IsShown() and not R.UI.btnReagents:IsShown(), "no merchant and not at a banker")
  env.MerchantFrame.shown = true
  R.db.junkLog = { { id = "sale:1:1", t = 1, link = "[Fadeleaf]", count = 20, value = 400 } }
  R.Data.atBank = true; R.BankUI:Open()
  R.UI:Refresh(); env.__settle(2)
  assert(R.UI.btnBuyback:IsShown(), "merchant plus sale log shows Buyback")
  assert(R.UI.btnReagents:IsShown(), "banker plus reagents shows Reagents")
  local args = {}
  local origBuyback = R.Junk.Buyback
  R.Junk.Buyback = function(_, n) args[#args + 1] = n end
  R.UI.btnBuyback.scripts.OnClick(R.UI.btnBuyback, "LeftButton")
  env.__shift = true
  R.UI.btnBuyback.scripts.OnClick(R.UI.btnBuyback, "RightButton")
  env.__shift = false
  R.Junk.Buyback = origBuyback
  assert(args[1] == "1" and args[2] == "all", "left-click buys the latest sale, Shift+right-click buys all")
  env.MerchantFrame.shown = false
  R.UI:Refresh(); env.__settle(2)
  assert(not R.UI.btnBuyback:IsShown(), "merchant closed hides Buyback")
  env.MerchantFrame.shown = true; R.db.junkLog = {}
  R.UI:Refresh(); env.__settle(2)
  assert(not R.UI.btnBuyback:IsShown(), "empty sale log hides Buyback")
  R.Data.atBank = false
  R.UI:Refresh(); env.__settle(2)
  assert(not R.UI.btnReagents:IsShown(), "away from a banker hides Reagents")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("pillar guard: idle runtime has no visible OnUpdate loop and timers are C_Timer based", function()
  local env, R = boot()
  env.__addItem(0, 1, 730, 1, { name = "Thing", class = 2, equip = "INVTYPE_MAINHAND" })
  R.Data:ScanInventory()
  R.UI:Open(); env.__settle(4)
  R.UI:Refresh(); env.__settle(2)
  for _, f in ipairs(env.__frames) do
    if f:IsShown() and f.scripts.OnUpdate then
      error("visible frame runs OnUpdate while idle: " .. tostring(f.name or f.kind))
    end
  end
  assert(not R.Mover:IsShown() and not R.Mover.scripts.OnUpdate or not R.Mover:IsShown(), "mover loop only runs during an active move")
  assert(R.Debug and not R:IsDebug(), "debug overlay off by default")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("pillar guard: combat refuses protected mutations and PLAYER_REGEN_ENABLED applies pending work", function()
  local env, R = boot()
  R.API.REAGENTBANK = -3; env.__bags[-3] = { size = 98 }
  env.__addItem(0, 1, 731, 20, { name = "Fadeleaf", class = 7 })
  env.__addItem(0, 2, 732, 1, { quality = 0, sell = 10 }); R.db.junk[732] = true
  env.MerchantFrame.shown = true
  R.Data.atBank = true
  R.Data:ScanInventory(); R.UI:Open(); env.__settle(2)
  env.__combat = true; env.__ev("PLAYER_REGEN_DISABLED")
  assert(not R.Mover:DepositReagents(), "reagent deposit refused in combat")
  R.Junk:SellAll(); env.__tick(3)
  assert(not env.__used or #env.__used == 0, "no sale ticks in combat")
  R.UI.protectedButtons = true
  R.UI:Refresh()
  assert(R.UI.pendingCombat == true, "refresh defers protected layout in combat")
  env.__combat = false; env.__ev("PLAYER_REGEN_ENABLED"); env.__settle(3)
  assert(not R.UI.pendingCombat, "pending layout applied on regen")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("pillar guard: functional modules toggle independently without touching core state", function()
  local env, R = boot()
  env.__addItem(0, 1, 740, 1, { name = "Gear", class = 2, equip = "INVTYPE_MAINHAND", ilvl = 10 })
  R.Data:ScanInventory(); R.UI:Open(); env.__settle(2)
  -- minimap module off: button hidden, no error; back on: shown
  R.settings.minimap.show = false
  R.Minimap:Update()
  assert(not R.Minimap.button:IsShown(), "minimap module disabled")
  R.settings.minimap.show = true
  R.Minimap:Update()
  assert(R.Minimap.button:IsShown(), "minimap module re-enabled")
  -- currency footer module off: footer text cleared
  R.settings.showCurrencies = false
  R.UI:UpdateFooter()
  assert(R.UI.currencyText:GetText() == "", "currency footer module disabled")
  R.settings.showCurrencies = true
  R.UI:UpdateFooter()
  -- search-all-chars module off: cross-character search stays inactive
  R.settings.searchAllChars = false
  R.UI.search = "gear"
  R.UI:Refresh(); env.__settle(2)
  assert(not R.UI.searchAllActive, "all-characters search module disabled")
  R.settings.searchAllChars = true
  R.UI:Refresh(); env.__settle(2)
  assert(R.UI.searchAllActive, "all-characters search module re-enabled")
  R.UI.search = ""
  -- core pipeline and schema unaffected
  R.UI:Refresh(); env.__settle(2)
  assert(#R.UI.entries >= 1, "list still renders with modules toggled")
  assert(R.db.version == 7, "schema version intact")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("grid corner badges are individually toggleable and sanitized on load", function()
  local env, R = boot()
  env.__addItem(0, 1, 750, 5, { name = "Cloth", class = 7, stack = 20 })
  R.db.favorites[750] = 3
  R.db.junk[750] = true
  R.Data:ScanInventory()
  R.UI:Open()
  R.settings.viewMode = "grid"
  R.UI:Refresh(); env.__settle(3)
  local cell
  for _, row in ipairs(R.UI.gridRows or {}) do
    for _, c in ipairs(row.cells or {}) do
      if c.entry and c.entry.id == 750 and c:IsShown() then cell = c end
    end
  end
  assert(cell, "grid cell rendered")
  assert(cell.fav:IsShown() and cell.junk:IsShown() and tostring(cell.count:GetText()) == "5", "badges on by default")
  R.settings.gridBadges.fav = false
  R.settings.gridBadges.junk = false
  R.settings.gridBadges.count = false
  R.UI:Refresh(); env.__settle(2)
  assert(not cell.fav:IsShown() and not cell.junk:IsShown() and tostring(cell.count:GetText()) == "", "badges hidden when disabled")
  R.settings.gridBadges.fav = true; R.settings.gridBadges.junk = true; R.settings.gridBadges.count = true
  R.UI:Refresh(); env.__settle(2)
  assert(cell.fav:IsShown() and cell.junk:IsShown() and tostring(cell.count:GetText()) == "5", "badges restored")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("grid badge settings survive garbage in SavedVariables and export/import round-trips", function()
  local env, R = boot(function(e)
    e.RummageDB = { version = 7, settings = { gridBadges = { fav = "yes", bogus = 1, junk = false } } }
  end)
  assert(R.settings.gridBadges.fav == true and R.settings.gridBadges.junk == false and R.settings.gridBadges.bogus == nil
    and R.settings.gridBadges.upgrade == true and R.settings.gridBadges.count == true, "badges sanitized to booleans, unknown keys dropped")
  R.settings.gridBadges.junk = false
  local str = R:ExportSettings()
  R.settings.gridBadges.junk = true
  assert(R:ImportSettings(str))
  assert(R.settings.gridBadges.junk == false, "grid badge toggles round-trip through export/import")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("fallback item buttons split half on shift-click and block item actions in combat", function()
  local env, R = boot()
  env.__failItemTemplates = true
  env.__addItem(0, 1, 780, 10, { name = "Bandage", stack = 20 })
  R.Data:ScanInventory()
  open(env, R)
  local button = R.UI.holders[0] and R.UI.holders[0].buttons[1]
  assert(button, "fallback button created")
  button.scripts.OnClick(button, "LeftButton")
  assert(env.__picked and env.__picked[1] == 0 and env.__picked[2] == 1 and not env.__split, "plain click picks up the whole stack")
  env.__picked = nil
  env.__shift = true
  button.scripts.OnClick(button, "LeftButton")
  assert(env.__split and env.__split[1] == 0 and env.__split[2] == 1 and env.__split[3] == 5 and not env.__picked, "shift-click splits half onto the cursor")
  env.__split = nil
  env.__combat = true
  button.scripts.OnClick(button, "LeftButton")
  assert(not env.__split and not env.__picked, "in combat the fallback does not act on the slot")
  env.__shift = false; env.__combat = false
  env.__addItem(0, 1, 780, 1, { name = "Bandage", stack = 20 })
  R.Data:ScanInventory(); R.UI:Refresh(); env.__settle(2)
  env.__shift = true
  button.scripts.OnClick(button, "LeftButton")
  assert(not env.__split and env.__picked and env.__picked[2] == 1, "shift-click on a single item picks up without splitting")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

---------------------------------------------------------------------------
-- 1.17.0: player feedback (tcurse) — favorite marks, Unequipped, bank window,
--         window sync, locked grips, controller prompts
---------------------------------------------------------------------------

test("favorite marks: left sets star, middle/ctrl clears, right opens an 8-mark menu", function()
  local env, R = boot()
  local e = entryFor(env, R, 0, 1, 901, { name = "Heirloom Sword" })
  R.UI:Open(); env.__settle(2)
  -- direct API used by the star column
  R.UI:SetFavorite(e, 1); assert(R.db.favorites[901] == 1)
  R.UI:SetFavorite(e, 1); assert(R.db.favorites[901] == 1, "left-click is idempotent on the star")
  R.UI:SetFavorite(e, 5); assert(R.db.favorites[901] == 5)
  R.UI:SetFavorite(e, nil); assert(R.db.favorites[901] == nil, "clear")
  R.UI:SetFavorite(e, 99); assert(R.db.favorites[901] == nil, "out-of-range clears")
  R.UI:CycleFavorite(e); assert(R.db.favorites[901] == 1, "alt-click still cycles from 1")
  R.UI:CycleFavorite(e); assert(R.db.favorites[901] == 2)
  -- 1.18.0: the picker is a grid popup — item name on top, 8 marker icons, Clear at the bottom
  R.UI:SetFavorite(e, 3)
  R.UI:ShowFavoriteMenu(R.UI.frame, e)
  local menu = env.RummageFavMenu
  assert(menu and menu:IsShown(), "grid picker opens")
  assert(menu.title:GetText() == "Heirloom Sword", "item name on top")
  assert(#menu.buttons == 8, "eight marker buttons")
  assert(menu.buttons[3].check:IsShown() and not menu.buttons[1].check:IsShown(), "current mark checked in the grid")
  menu.buttons[6].scripts.OnClick(menu.buttons[6])
  assert(R.db.favorites[901] == 6, "grid picks the exact mark")
  assert(not menu:IsShown(), "picker closes after picking")
  R.UI:ShowFavoriteMenu(R.UI.frame, e)
  menu.clear.scripts.OnClick(menu.clear)
  assert(R.db.favorites[901] == nil, "clear mark line at the bottom")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("unequipped: gear leaving a slot joins the category, ticks down on close, clears on re-equip", function()
  local env, R = boot()
  open(env, R)
  R.settings.unequippedCycles = 3
  local link = env.__addItem(0, 1, 910, 1, { name = "Old Helm", class = 4, equip = "INVTYPE_HEAD", ilvl = 10 })
  env.__equipped = env.__equipped or {}
  env.__equipped[1] = link
  env.__ev("PLAYER_EQUIPMENT_CHANGED", 1); env.__settle(2)
  assert(R.Data.unequipped[910] == nil, "equipped gear is not unequipped")
  -- unequip it
  env.__equipped[1] = nil
  env.__ev("PLAYER_EQUIPMENT_CHANGED", 1); env.__settle(2)
  assert(R.Data.unequipped[910] == 3, "unequipped gear is marked for 3 closes")
  -- category, keyword and entry flag
  assert(R.Categories:Get("unequipped").filter({ unequipped = true }), "category filter")
  assert(not R.Categories:Get("unequipped").filter({}), "category excludes equipped")
  assert(R.Search:Matches("#unequipped", { id = 910, lname = "old helm", unequipped = true }))
  assert(not R.Search:Matches("#unequipped", { id = 910, lname = "old helm" }))
  R.Data:ScanInventory()
  local es = R.Items:Build(R.Data.me, "bags", {})
  R.Items:Prepare(es[1], R.Data.me, true)
  assert(es[1].unequipped == true, "entry carries the flag for the current character")
  -- sort pin
  R.settings.unequippedFirst = true
  local cmp = R.Columns:Comparator("name", true)
  assert(cmp({ id = 1, lname = "a", quality = 1, unequipped = true }, { id = 2, lname = "b", quality = 7 }), "unequipped pinned on top")
  R.settings.unequippedFirst = false
  -- open/close cycles burn the mark
  R.UI:Close(); assert(R.Data.unequipped[910] == 2, "one close burned")
  R.UI:Open(); R.UI:Close(); assert(R.Data.unequipped[910] == 1)
  R.UI:Open(); R.UI:Close(); assert(R.Data.unequipped[910] == nil, "mark expired after 3 closes")
  -- re-equipping clears immediately; cycles=0 disables tracking
  env.__equipped[1] = link; env.__ev("PLAYER_EQUIPMENT_CHANGED", 1); env.__settle(2)
  env.__equipped[1] = nil; env.__ev("PLAYER_EQUIPMENT_CHANGED", 1); env.__settle(2)
  assert(R.Data.unequipped[910] == 3)
  env.__equipped[1] = link; env.__ev("PLAYER_EQUIPMENT_CHANGED", 1); env.__settle(2)
  assert(R.Data.unequipped[910] == nil, "re-equipped clears the mark")
  R.settings.unequippedCycles = 0
  env.__equipped[1] = nil; env.__ev("PLAYER_EQUIPMENT_CHANGED", 1); env.__settle(2)
  assert(R.Data.unequipped[910] == nil, "0 cycles = off")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("new marks: newCycles slider burns marks on close, 0 clears all, single-item clear still works", function()
  local env, R = boot()
  open(env, R)
  R.Data.newItems[930] = true
  R.UI:Close()
  assert(R.Data.newItems[930] == nil, "0 = cleared when a window closes (old default)")
  R.settings.newCycles = 2
  R.Data.newItems[931] = 2
  R.UI:Open(); R.UI:Close()
  assert(R.Data.newItems[931] == 1, "one close burned")
  R.UI:Open(); R.UI:Close()
  assert(R.Data.newItems[931] == nil, "mark expired after 2 closes")
  R.Data.newItems[932] = true
  R.UI:Open(); R.UI:Close()
  assert(R.Data.newItems[932] == nil, "plain boolean mark expires on the next close")
  R.settings.newCycles = 3
  R.Data.baselineUntil = 0
  env.__addItem(0, 1, 933, 1, { name = "Fresh Drop" })
  R.Data:ScanInventory()
  assert(R.Data.newItems[933] == 3, "new acquisition stores the configured cycle count")
  R.Data:ClearNew(933)
  assert(R.Data.newItems[933] == nil, "hover-style clear removes a single mark")
  R.settings.newCycles = 0
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("settings migration: clearNewOnClose checkbox maps onto the newCycles slider", function()
  local env, R = boot(function(e) e.RummageDB = { settings = { clearNewOnClose = false } } end)
  assert(R.settings.newCycles == 10, "old 'never clear on close' maps to the maximum")
  assert(R.settings.clearNewOnClose == nil, "old key dropped")
  local env2, R2 = boot(function(e) e.RummageDB = { settings = { clearNewOnClose = true } } end)
  assert(R2.settings.newCycles == 0, "old default maps to 0 (clear when closed)")
  local env3, R3 = boot()
  assert(R3.settings.newCycles == 0 and R3.settings.clearNewOnClose == nil, "fresh install defaults")
  assert(not env.__errors and not env2.__errors and not env3.__errors)
end)

test("unequipped: swap-arrow sidebar icon and amber edge bar on the item row", function()
  local env, R = boot()
  open(env, R)
  assert(R.Categories:Get("unequipped").icon == "Interface\\AddOns\\Rummage\\Media\\UnequippedArrow", "custom swap-arrow icon shipped with the addon")
  env.__addItem(0, 1, 940, 1, { name = "Swap Helm", class = 4 })
  R.Data.unequipped[940] = 3
  R.Data:ScanInventory()
  R.UI:Refresh(); env.__settle(2)
  local row
  for _, r in pairs(R.UI.rows or {}) do if r.entry and r.entry.id == 940 then row = r end end
  assert(row, "row for the unequipped item rendered")
  assert(row.unqBar and row.unqBar:IsShown(), "amber bar shown for unequipped items")
  assert(not row.newBar:IsShown(), "no green bar without a new mark")
  R.Data:ClearUnequipped(940)
  R.Data:ScanInventory()
  R.UI:Refresh(); env.__settle(2)
  for _, r in pairs(R.UI.rows or {}) do if r.entry and r.entry.id == 940 then row = r end end
  assert(row and not row.unqBar:IsShown(), "bar hidden once the mark is gone")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("window drags from empty list space, but not when locked or carrying an item", function()
  local env, R = boot()
  open(env, R)
  local list = R.UI.list
  assert(list.scripts.OnDragStart and list.scripts.OnDragStop, "empty list area is drag-registered")
  list.scripts.OnDragStart(list)
  assert(R.UI.frame.moving == true, "empty-area drag starts moving the window")
  list.scripts.OnDragStop(list)
  assert(R.UI.frame.moving == nil, "drag stop ends the move")
  R.settings.locked = true
  list.scripts.OnDragStart(list)
  assert(R.UI.frame.moving == nil, "locked window does not move")
  R.settings.locked = false
  env.CursorHasItem = function() return true end
  list.scripts.OnDragStart(list)
  assert(R.UI.frame.moving == nil, "carrying an item is an item drag, not a window drag")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("ctrl+scroll over the window changes the font size instead of scrolling", function()
  local env, R = boot()
  open(env, R)
  local list = R.UI.list
  local fs = R.settings.fontSize
  env.IsControlKeyDown = function() return true end
  local off = R.UI.offset
  list.scripts.OnMouseWheel(list, 1)
  assert(R.settings.fontSize == fs + 1, "ctrl+scroll up grows the text")
  assert(R.UI.offset == off, "ctrl held: the list does not scroll")
  list.scripts.OnMouseWheel(list, -1)
  assert(R.settings.fontSize == fs, "ctrl+scroll down shrinks it back")
  R.settings.fontSize = 18
  list.scripts.OnMouseWheel(list, 1)
  assert(R.settings.fontSize == 18, "clamped at the slider maximum")
  R.settings.fontSize = 8
  list.scripts.OnMouseWheel(list, -1)
  assert(R.settings.fontSize == 8, "clamped at the slider minimum")
  R.UI.frame.scripts.OnMouseWheel(R.UI.frame, 1)
  assert(R.settings.fontSize == 9, "ctrl+scroll on the window chrome works too")
  env.IsControlKeyDown = function() return false end
  list.scripts.OnMouseWheel(list, 1)
  assert(R.settings.fontSize == 9, "plain scroll does not change the font")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("bank window closed blocks bank transfers; open bank window allows them", function()
  local env, R = boot()
  open(env, R)
  env.__addItem(0, 1, 920, 1, { name = "Copper" })
  R.Data:ScanInventory()
  R.Data.atBank = true
  assert(not R.Data:BankReady(), "session live but Bank window closed: not ready")
  assert(not R.UI.btnTransfer:IsShown(), "transfer button hidden")
  R.UI.entries = { { link = "x", bag = 0, slots = { { 0, 1 } } } }
  R.UI:DoTransfer()
  assert(not env.__popup, "no transfer prompt without the bank window")
  R.BankUI:Open(); env.__settle(2)
  assert(R.Data:BankReady(), "bank window open: ready")
  R.UI:Refresh(); env.__settle(2)
  assert(R.UI.btnTransfer:IsShown(), "transfer button shown with the bank window open")
  R.Data.atBank = false
  assert(not R.Data:BankReady())
  R.BankUI:Close()
  R.settings.replaceBank = false
  R.Data.atBank = true
  assert(R.Data:BankReady(), "without replaceBank the session alone decides")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("category and search sync across open windows when syncWindows is on", function()
  local env, R = boot()
  open(env, R)
  R.BankUI:Open(); R.GuildUI:Open(); env.__settle(2)
  R.UI:SetCategory("fav"); R:RequestRefresh(); env.__settle(2)
  assert(R.BankUI.category == "fav" and R.GuildUI.category == "fav", "category follows to open windows")
  R.UI.searchBox:SetText("copper"); R.UI.searchBox.scripts.OnTextChanged(R.UI.searchBox); env.__settle(2)
  assert(R.BankUI.search == "copper" and R.GuildUI.search == "copper", "search text follows")
  assert(R.BankUI.searchBox:GetText() == "copper", "other search boxes updated")
  R.settings.syncWindows = false
  R.UI:SetCategory("junk"); env.__settle(2)
  assert(R.BankUI.category == "fav", "sync off: bank window keeps its category")
  R.UI.searchBox:SetText("ore"); R.UI.searchBox.scripts.OnTextChanged(R.UI.searchBox); env.__settle(2)
  assert(R.BankUI.search == "copper", "sync off: bank window keeps its search")
  R.settings.syncWindows = true
  R.UI:SetCategory("all"); R.UI.searchBox:SetText(""); R.UI.searchBox.scripts.OnTextChanged(R.UI.searchBox); env.__settle(2)
  assert(R.BankUI.category == "all" and R.BankUI.search == "")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("lock window position hides the scale grips and edge handles", function()
  local env, R = boot()
  open(env, R)
  assert(R.UI.gripR:IsShown() and R.UI.gripL:IsShown(), "grips visible by default")
  assert(#R.UI.edgeHandles == 3 and R.UI.edgeHandles[1]:IsShown())
  R.settings.locked = true
  R.UI:UpdateGrips(); R.BankUI:UpdateGrips(); env.__settle(2)
  assert(not R.UI.gripR:IsShown() and not R.UI.gripL:IsShown(), "grips hidden when locked")
  for _, e in ipairs(R.UI.edgeHandles) do assert(not e:IsShown(), "edge handles hidden when locked") end
  assert(not R.BankUI.gripR:IsShown())
  R.settings.locked = false
  R.UI:UpdateGrips(); env.__settle(2)
  assert(R.UI.gripR:IsShown() and R.UI.edgeHandles[1]:IsShown(), "grips back when unlocked")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("gamepadHints off hides the B: Back prompts and the Focus footer button", function()
  local env, R = padBoot()
  open(env, R); env.__settle(2)
  R.settings.gamepadHints = true
  R.UI:UpdateFooter(); env.__settle(2)
  assert(R.UI.btnPadFocus:IsShown(), "focus button shown with hints on and pad enabled")
  R.settings.gamepadHints = false
  R.UI:UpdateFooter(); env.__settle(2)
  assert(not R.UI.btnPadFocus:IsShown(), "focus button hidden with hints off")
  R.settings.gamepadHints = true
  R.UI:UpdateFooter(); env.__settle(2)
  assert(R.UI.btnPadFocus:IsShown(), "focus button back with hints on")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

---------------------------------------------------------------------------
-- 1.18.0: second player-feedback round (tcurse @Malikor)
---------------------------------------------------------------------------

test("middle-click on a column header cycles Group by", function()
  local env, R = boot()
  open(env, R)
  assert(R.settings.groupBy == "none")
  local header = nil
  for _, b in pairs(R.UI.headerButtons) do header = b; break end
  assert(header)
  header.scripts.OnClick(header, "MiddleButton")
  assert(R.settings.groupBy == "category", "middle-click cycles to the next grouping")
  header.scripts.OnClick(header, "MiddleButton")
  assert(R.settings.groupBy == "type")
  for _ = 1, 3 do header.scripts.OnClick(header, "MiddleButton") end
  assert(R.settings.groupBy == "none", "wraps back to none")
  -- left/right still sort / open the column menu
  R.settings.groupBy = "none"
  header.scripts.OnClick(header, "LeftButton")
  assert(R.settings.sortKey == header.colKey, "left-click still sorts")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("rarity borders on list and grid icons are individually toggleable", function()
  local env, R = boot()
  open(env, R)
  local e = entryFor(env, R, 0, 1, 930, { name = "Rare Sword", quality = 3, ilvl = 20, equip = "INVTYPE_MAINHAND", class = 2 })
  R.Data:ScanInventory(); R.UI:Refresh(); env.__settle(2)
  local row = R.UI.rows[1]
  local iconCell
  for key, cell in pairs(row.cells) do if key == "icon" then iconCell = cell end end
  assert(iconCell, "list row has an icon cell")
  local r, g, b = R.QualityColor(3)
  iconCell.border.SetColorTexture = function(self, cr, cg, cb, ca) self.__color = { cr, cg, cb, ca } end
  R.settings.qualityIconBorder = false; R.UI:Render()
  local colOff = iconCell.border.__color
  R.settings.qualityIconBorder = true; R.UI:Render()
  local colOn = iconCell.border.__color
  assert(colOn and colOn[1] == r and colOn[2] == g and colOn[3] == b, "list icon border tinted with rarity when on")
  assert(colOff and colOff[1] == 0 and colOff[2] == 0 and colOff[3] == 0, "neutral border when off")
  row.qBar.SetColorTexture = function(self, cr, cg, cb, ca) self.__color = { cr, cg, cb, ca } end
  R.settings.qualityEdgeBar = true; R.UI:Render()
  local barOn = row.qBar.__color
  assert(row.qBar:IsShown() and barOn and barOn[1] == r and barOn[2] == g and barOn[3] == b, "edge bar tinted when on")
  R.settings.qualityEdgeBar = false; R.UI:Render()
  assert(not row.qBar:IsShown(), "edge bar hidden when off")
  -- grid
  R.settings.viewMode = "grid"; R.UI:Layout(); env.__settle(2)
  local cell = R.UI.gridRows[1] and R.UI.gridRows[1].cells[1]
  assert(cell, "grid cell exists")
  cell.border.SetColorTexture = function(self, cr, cg, cb, ca) self.__color = { cr, cg, cb, ca } end
  R.settings.qualityIconBorder = false; R.UI:Render()
  local gOff = cell.border.__color
  R.settings.qualityIconBorder = true; R.UI:Render()
  local gOn = cell.border.__color
  assert(gOn and gOn[1] == r and gOn[2] == g and gOn[3] == b, "grid border tinted when on")
  assert(gOff and gOff[1] == 0.2 and gOff[2] == 0.2 and gOff[3] == 0.2, "grid border neutral when off")
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("footer bag icon strip is toggleable; keyring button says Keyring with the key icon", function()
  local env, R = boot()
  open(env, R)
  env.__addItem(0, 1, 940, 1, { name = "Copper" })
  R.Data:ScanInventory(); R.UI:Refresh(); env.__settle(2)
  assert(R.UI.bagBar:IsShown(), "bag bar shown by default")
  R.settings.showBagBar = false; R.UI:UpdateFooter(); R.UI:LayoutFooter(R.UI.footerButtons or {}, false); env.__settle(2)
  assert(not R.UI.bagBar:IsShown() and R.UI.bagBar:GetWidth() <= 1, "bag bar hidden, free text remains")
  assert(R.UI.freeText:GetText():find("/", 1, true), "xx/yy free text still shown")
  R.settings.showBagBar = true; R.UI:UpdateFooter(); env.__settle(2)
  assert(R.UI.bagBar:IsShown(), "bag bar back")
  -- keyring button (bag -2 when the stub has KEYRING_CONTAINER)
  if R.API.KEYRING then
    env.__bags[R.API.KEYRING] = { size = 4 }
    env.__addItem(R.API.KEYRING, 1, 941, 1, { name = "Key", class = 13 })
    R.Data:ScanInventory(); R.UI:UpdateBagBar(); env.__settle(2)
    local keyBtn
    for _, b in ipairs(R.UI.bagButtons) do if b.bag == R.API.KEYRING then keyBtn = b end end
    assert(keyBtn, "keyring button exists")
    assert(keyBtn.icon.__texture == "Interface\\Icons\\INV_Misc_Key_03", "keyring uses the Keys category icon")
    env.GameTooltip.scripts = env.GameTooltip.scripts or {}
    keyBtn.scripts.OnEnter(keyBtn)
    assert(env.GameTooltip:GetText() == "Keyring", "keyring tooltip says Keyring, not Bank")
  end
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("hideKeysUnlessSelected keeps keyring items out unless Keys category or keyring bag selected", function()
  local env, R = boot()
  open(env, R)
  if not R.API.KEYRING then return end -- stub without a keyring container
  env.__addItem(0, 1, 950, 1, { name = "Copper" })
  env.__bags[R.API.KEYRING] = { size = 4 }
  env.__addItem(R.API.KEYRING, 1, 951, 1, { name = "Old Key", class = 13 })
  R.Data:ScanInventory()
  R.settings.hideKeysUnlessSelected = false
  R.UI:Refresh(); env.__settle(2)
  local nAll = #R.UI.entries
  R.settings.hideKeysUnlessSelected = true
  R.UI:Refresh(); env.__settle(2)
  assert(#R.UI.entries == nAll - 1, "keyring item hidden by default")
  R.UI:SetCategory("keys"); R:RequestRefresh(); env.__settle(2)
  assert(#R.UI.entries == 1 and R.UI.entries[1].bag == R.API.KEYRING, "Keys category shows the key")
  R.UI:SetCategory("all"); R.UI.bagFilter = R.API.KEYRING; R:RequestRefresh(); env.__settle(2)
  assert(#R.UI.entries == 1 and R.UI.entries[1].bag == R.API.KEYRING, "keyring bag filter shows the key")
  R.UI.bagFilter = nil
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

test("options pickers are dropdowns and the Unequipped rail icon is grayed out", function()
  local env, R = boot()
  R.Options:Show("appearance")
  local menu
  R.Widgets.Menu = function(_, _, items) menu = items end
  -- find the Group by drop button among the appearance tab widgets and click it
  local found = false
  local st = nil
  -- the appearance builder places widgets on the panel; click any button whose label starts with "Group by:"
  for _, w in ipairs(R.Options.frame and {} or {}) do end
  local panel = R.Options.scrollChild or R.Options.frame
  -- walk all children of the options frame looking for the button label
  local function walk(f)
    if not f then return end
    for _, c in ipairs({ f:GetChildren() }) do
      if c.text and type(c.text.GetText) == "function" and (c.text:GetText() or ""):find("^Group by:", 1) then
        c.scripts.OnClick(c, "LeftButton"); found = true
      end
      walk(c)
    end
  end
  walk(R.Options.frame)
  assert(found and menu and #menu > 1, "Group by opens a dropdown with all options")
  local labels = {}
  for _, it in ipairs(menu) do labels[#labels + 1] = it.text end
  assert(table.concat(labels, ","):find("Category", 1, true) and table.concat(labels, ","):find("Quality", 1, true), "all groupings listed")
  local qualityItem
  for _, it in ipairs(menu) do if it.text == "Quality" then qualityItem = it end end
  assert(qualityItem and not qualityItem.checked, "current grouping (none) not the checked one")
  qualityItem.func()
  assert(R.settings.groupBy == "quality", "dropdown selection applies")
  R.Widgets.Menu = nil
  -- unequipped icon desaturated in the rail
  open(env, R)
  R.Data.unequipped[951] = 3
  env.__addItem(0, 1, 951, 1, { name = "Old Key", class = 13 })
  env.__bags[0][1] = env.__bags[0][1]
  R.Data:ScanInventory()
  R.UI:Refresh(); env.__settle(2)
  assert(not env.__errors, tostring(env.__errors and env.__errors[1]))
end)

local function fallbackSafetyFixture()
  local env, R = boot()
  env.__failItemTemplates = true
  env.__addItem(0, 1, 94001, 6, { name = "Synthetic stack", stack = 20 })
  R.Data:ScanInventory()
  open(env, R)
  local btn = assert(R.UI.holders[0].buttons[1])
  assert(btn.rummageEntry and btn.rummageEntry.slotCount == 6)
  local calls = {}
  for _, name in ipairs({ "UseContainerItem", "PickupContainerItem", "SplitContainerItem" }) do
    R.API[name] = function() calls[#calls + 1] = name end
  end
  return env, R, btn, calls
end

for _, state in ipairs({ "replacement", "changed count", "locked", "missing", "unknown lock", "read error", "hidden row", "combat" }) do
  test("fallback item actions stop for " .. state, function()
    local env, R, btn, calls = fallbackSafetyFixture()
    local getSlot = R.API.GetSlotInfo
    if state == "replacement" then env.__addItem(0, 1, 94002, 6, { name = "Replacement" })
    elseif state == "changed count" then env.__bags[0][1].count = 5
    elseif state == "locked" then env.__bags[0][1].locked = true
    elseif state == "missing" then env.__bags[0][1] = nil
    elseif state == "unknown lock" then
      R.API.GetSlotInfo = function(...)
        local link, count, icon, quality = getSlot(...)
        return link, count, icon, quality
      end
    elseif state == "read error" then R.API.GetSlotInfo = function() error("unavailable slot") end
    elseif state == "hidden row" then btn.rummageRow:Hide()
    elseif state == "combat" then env.__combat = true end

    btn.scripts.OnClick(btn, "RightButton")
    btn.scripts.OnClick(btn, "LeftButton")
    env.__shift = true
    btn.scripts.OnClick(btn, "LeftButton")
    btn.scripts.OnDragStart(btn)
    env.GetCursorInfo = function() return "item", 12345 end
    btn.scripts.OnReceiveDrag(btn)
    assert(#calls == 0, "unexpected action: " .. tostring(calls[1]))
  end)
end

test("a valid fallback row accepts an item drop and preserves Alt item marks", function()
  local env, R, btn, calls = fallbackSafetyFixture()
  env.GetCursorInfo = function() return "item", 12345 end
  btn.scripts.OnReceiveDrag(btn)
  btn.scripts.OnClick(btn, "LeftButton")
  btn.scripts.OnClick(btn, "RightButton")
  assert(#calls == 2 and calls[1] == "PickupContainerItem" and calls[2] == "PickupContainerItem")
  env.IsAltKeyDown = function() return true end
  env.ClearCursor = function() error("do not clear the held item") end
  btn.scripts.OnClick(btn, "RightButton")
  btn.scripts.OnClick(btn, "LeftButton")
  assert(#calls == 2 and R.db.junk[94001] and R.db.favorites[94001], "Alt clicks only mark the item")
end)

test("combined fallback rows verify the physical stack, not the displayed total", function()
  local env, R, btn, calls = fallbackSafetyFixture()
  R.settings.combineStacks = true
  env.__addItem(0, 2, 94001, 6, { name = "Synthetic stack", stack = 20 })
  R.Data:ScanInventory()
  R.UI:Refresh()
  assert(btn.rummageEntry.count == 12 and btn.rummageEntry.slotCount == 6)
  btn.scripts.OnClick(btn, "RightButton")
  assert(#calls == 1 and calls[1] == "UseContainerItem", "the original physical stack is still valid")
end)

test("a fallback button rejects an entry recycled before redraw", function()
  local env, R, btn, calls = fallbackSafetyFixture()
  local link = env.__addItem(0, 1, 94002, 6, { name = "Replacement" })
  btn.rummageEntry.link = link
  btn.rummageEntry.id = 94002
  env.IsAltKeyDown = function() return true end
  btn.scripts.OnClick(btn, "RightButton")
  assert(#calls == 0 and not R.db.junk[94002], "redraw must happen before acting on the new item")
end)

test("delayed automatic sale belongs only to its original merchant visit", function()
  local env, R = boot()
  local calls, timerStart = 0, #env.__timers
  R.Junk.SellAll = function() calls = calls + 1 end
  local function show()
    env.MerchantFrame:Show()
    env.__ev("MERCHANT_SHOW")
  end
  local function close()
    env.MerchantFrame:Hide()
    env.__ev("MERCHANT_CLOSED")
  end
  R.settings.autoSellJunk = true
  show()
  close()
  show()
  assert(#env.__timers > timerStart)
  env.__runTimers()
  assert(calls == 1, "only the new visit can sell")
  close()
  show()
  R.settings.autoSellJunk = false
  env.__runTimers()
  assert(calls == 1, "turning the setting off cancels a pending start")
  close()
  R.settings.autoSellJunk = true
  show()
  env.MerchantFrame:Hide()
  env.__runTimers()
  assert(calls == 1, "no sale when the merchant is no longer visible")
end)


test("settings import keeps rules but turns off automatic selling and drops old approvals", function()
  local env, R = boot()
  R.settings.autoSellJunk = true
  assert(R.Junk:EnableRule(assert(R.Junk:PreviewRule("audit cloth"))))
  local exported = R:ExportSettings()
  local starts, stops = 0, 0
  R.Junk.SellAll = function() starts = starts + 1 end
  R.Junk.CancelSale = function(_, reason) assert(reason == "Settings Imported"); stops = stops + 1 end
  env.MerchantFrame:Show()
  env.__ev("MERCHANT_SHOW")
  local confirmation = {}
  R.Junk.pendingSale = confirmation
  assert(not R:ImportSettings("bad"))
  assert(R.settings.autoSellJunk and R.Junk.pendingSale == confirmation and stops == 0)
  env.SlashCmdList.RUMMAGE("import " .. exported)
  assert(not R.settings.autoSellJunk and #R.db.junkRules == 1 and R.db.junkRules[1] == "audit cloth")
  assert(R.Junk.pendingSale == nil and stops == 1)
  assert(chatHas(env, "Automatic selling is off"))
  R.settings.autoSellJunk = true
  env.__runTimers()
  assert(starts == 0, "an import clears the earlier timer even if the player re-enables the setting")
  R:ImportSettings("RUM1;scale=1")
  assert(not R.settings.autoSellJunk, "an older settings string also leaves automatic selling off")
end)

test("guild tab timeout advances the queue, keeps the cache, and ignores an ambiguous late answer", function()
  local env, R = boot(guildEnv)
  openVault(env)
  local gb, native = env.__gb, env.GuildBankFrame
  local first = R.GuildBank:Record().containers[R.API.GUILD_BASE + 1]
  local cached = first.slots[1].l
  env.__ev("GUILDBANKFRAME_CLOSED")
  gb.queried, gb.items[1] = {}, {}
  native:Show()
  env.__ev("GUILDBANKFRAME_OPENED")
  env.__settle(2)
  assert(#gb.queried == 1 and gb.queried[1] == 1)
  R.GuildBank:SelectTab(2)
  env.__now = env.__now + 1
  env.__tick(1)
  assert(#gb.queried == 1)
  env.__now = env.__now + 2
  env.__tick(1)
  assert(#gb.queried == 2 and gb.queried[2] == 2, "a lost callback cannot stall the queue")
  env.__ev("GUILDBANKBAGSLOTS_CHANGED")
  env.__settle(2)
  assert(not R.GuildBank:IsLoaded(2) and first.slots[1].l == cached, "late answer neither confirms tab two nor clears the cache")
  assert(native:IsShown() and not native.rummageHidden, "default vault remains available")
  env.__now = env.__now + 3
  env.__tick(2)
  assert(R.GuildBank.pending == nil and #gb.queried == 2)
  env.__ev("GUILDBANKFRAME_CLOSED")
  openVault(env)
  assert(R.GuildBank:IsLoaded(2), "a fresh visit can load tabs normally")
end)

test("if a later guild tab stalls, Rummage restores the default vault", function()
  local env, R = boot(guildEnv)
  env.GuildBankFrame:Show()
  env.__ev("GUILDBANKFRAME_OPENED")
  env.__ev("GUILDBANKBAGSLOTS_CHANGED")
  env.__settle(3)
  assert(env.GuildBankFrame.rummageHidden and R.GuildBank:IsLoaded(1))
  env.__now = env.__now + 3
  env.__tick(1); env.__settle(3)
  assert(not env.GuildBankFrame.rummageHidden and env.GuildBankFrame:IsShown())
  assert(not R.GuildBank:IsLoaded(1))
end)

test("support report is opt-in and only contains reviewed values", function()
  local env, R = boot(guildEnv)
  R.version = "1.30.2"
  env.GetBuildInfo = function() return "1.60.1", "71427" end
  local gb = R.GuildBank
  gb.atBank, gb.useDefault, gb.key = true, true, "PRIVATE_GUILD"
  R.settings.guildDefaultTab = "all"
  local output = R.Debug:SupportText()
  assert(output:find("1.30.2", 1, true) and output:find("71427", 1, true))
  assert(output:find("All tabs", 1, true) and output:find("A tab timed out", 1, true))
  assert(not output:find("PRIVATE_GUILD", 1, true) and not R.UI.textWindow)
  R.Debug:RememberGuildReport()
  gb.atBank = false
  assert(R.Debug:SupportText():find("A tab timed out", 1, true))
  R.version = "PRIVATE_PLAYER"
  env.GetBuildInfo = function() return "PRIVATE_PATH", "12\nPRIVATE_CHAT" end
  assert(not R.Debug:SupportText():find("PRIVATE", 1, true))
  env.SlashCmdList.RUMMAGE("report")
  assert(R.UI.textWindow and R.UI.textWindow.edit:GetText() == R.Debug:SupportText())
  local url = R.UI.textWindow.formLink:GetText()
  assert(url:find("^https://docs%.google%.com/forms/d/e/") and not url:find("?", 1, true))
end)

test("copy window keeps an opaque background and isolates the form footer", function()
  local env, R = boot()
  local create = env.CreateFrame
  local backing, covering, creates = nil, false, 0
  env.CreateFrame = function(kind, name, ...)
    local frame = create(kind, name, ...)
    if name == "RummageTextWindow" .. R.UI.suffix then
      local texture = frame.CreateTexture
      frame.CreateTexture = function(self, region, layer)
        creates = creates + 1
        assert(layer == "BACKGROUND")
        local tex = texture(self, region, layer)
        tex.SetAllPoints = function(_, target) covering = target == frame end
        tex.SetColorTexture = function(_, r, g, b, a) backing = { r, g, b, a } end
        return tex
      end
    end
    return frame
  end
  env.SlashCmdList.RUMMAGE("report")
  assert(backing and covering and backing[4] == 1)
  assert(backing[1] < 0.1 and backing[2] < 0.1 and backing[3] < 0.1)
  local f = R.UI.textWindow
  assert(f.formLink:IsShown() and f.formLabel:IsShown())
  local url = f.formLink:GetText()
  assert(url:find("^https://docs%.google%.com/forms/"))
  assert(not f.edit:GetText():find("https://", 1, true))
  f.formLink:SetText("not the form")
  f.formLink.scripts.OnTextChanged(f.formLink, true)
  assert(f.formLink:GetText() == url)
  env.SlashCmdList.RUMMAGE("apicheck export")
  assert(R.UI.textWindow == f and creates == 1)
  assert(not f.formLink:IsShown() and not f.formLabel:IsShown() and f.formLink:GetText() == "")
  env.SlashCmdList.RUMMAGE("report")
  assert(f.formLink:IsShown() and f.formLink:GetText() == url)
end)

local function equipAuditFixture()
  local env, R = boot()
  R.settings.upgradeDuration = 0
  local link = env.__addItem(0, 1, 95001, 1, { name = "Synthetic Helm", ilvl = 20, equip = "INVTYPE_HEAD", class = 4 })
  R.Upgrade:Test()
  local popup = assert(env.RummageUpgradePopup)
  assert(popup:IsShown())
  env.ClearCursor = function() error("must not clear the cursor") end
  R.API.PickupContainerItem = function() error("must not pick up the item") end
  return env, R, link, popup
end

test("upgrade popup waits for the exact item in the selected equipment slot", function()
  local env, R, link, popup = equipAuditFixture()
  local requests = 0
  env.C_Item.EquipItemByName = function(wanted, target)
    assert(wanted == link and target == 1)
    requests = requests + 1
  end
  R.Upgrade:EquipCurrent()
  R.Upgrade:EquipCurrent()
  assert(requests == 1 and popup:IsShown() and not chatHas(env, "Equipped "))
  env.__equipped = { [2] = link, [1] = "different gear" }
  env.__ev("PLAYER_EQUIPMENT_CHANGED", 2)
  assert(popup:IsShown() and not chatHas(env, "Equipped "))
  env.__equipped[1] = link
  env.__bags[0][1] = nil
  env.__ev("PLAYER_EQUIPMENT_CHANGED", 1)
  assert(not popup:IsShown() and chatHas(env, "Equipped "), "readback confirms success")
end)

test("upgrade popup rejects a held item, locked stack, or slot that changed", function()
  local env, R, link, popup = equipAuditFixture()
  local requests = 0
  env.C_Item.EquipItemByName = function() requests = requests + 1 end
  env.GetCursorInfo = function() return "item", 123, link end
  R.Upgrade:EquipCurrent()
  assert(requests == 0 and popup:IsShown())
  env.GetCursorInfo = function() end
  env.__bags[0][1].locked = true
  R.Upgrade:EquipCurrent()
  assert(requests == 0 and popup:IsShown())
  env.__bags[0][1].locked = false
  local read, found = R.API.GetSlotInfo, false
  R.API.GetSlotInfo = function(bag, slot)
    if bag == 0 and slot == 1 then
      if found then env.__addItem(0, 1, 95002, 1, { name = "Replacement" }) end
      found = true
    end
    return read(bag, slot)
  end
  R.Upgrade:EquipCurrent()
  assert(requests == 0 and popup:IsShown())
end)

test("upgrade popup cannot claim success when the client never confirms equip", function()
  local env, R, _, popup = equipAuditFixture()
  local requests = 0
  env.C_Item.EquipItemByName = function() requests = requests + 1 end
  R.Upgrade:EquipCurrent()
  env.__now = env.__now + 9
  env.__tick(1)
  assert(requests == 1 and popup:IsShown())
  assert(chatHas(env, "Equip not confirmed") and not chatHas(env, "Equipped "))
end)

local function sharedInputFixture()
  local env, R = padBoot()
  env.__failItemTemplates = true
  R.settings.keyboardNav = true
  R.settings.combineStacks = true
  env.__addItem(0, 1, 96001, 6, { name = "Synthetic Cloth", stack = 20 })
  env.__addItem(0, 2, 96001, 4, { name = "Synthetic Cloth", stack = 20 })
  R.Data:ScanInventory()
  open(env, R)
  local ui = R.UI
  assert(ui:HandlePadButton("PADDDOWN"))
  local item = assert(ui.selected)
  assert(item.slot == 1 and item.slotCount == 6 and item.count == 10)
  local button = assert(ui.holders[0].buttons[1])
  local calls = {}
  R.API.UseContainerItem = function(bag, slot) calls[#calls + 1] = { bag, slot } end
  local actions = function()
    button.scripts.OnClick(button, "RightButton")
    ui.frame.scripts.OnKeyDown(ui.frame, "ENTER")
    ui:HandlePadButton("PAD1")
  end
  return env, R, actions, calls, item
end

test("fallback mouse, keyboard, and controller use the same verified physical stack", function()
  local env, _, actions, calls = sharedInputFixture()
  actions()
  assert(#calls == 3)
  for _, target in ipairs(calls) do assert(target[1] == 0 and target[2] == 1) end
  env.GetCursorInfo = function() return "item", 96002 end
  actions()
  assert(#calls == 3, "none uses the selected gear while an item is held")
end)

for _, state in ipairs({ "replacement", "count changed", "unknown lock", "missing count", "hidden window" }) do
  test("all addon input paths refuse " .. state, function()
    local env, R, actions, calls, item = sharedInputFixture()
    local read = R.API.GetSlotInfo
    if state == "replacement" then env.__addItem(0, 1, 96002, 6, { name = "Replacement" })
    elseif state == "count changed" then env.__bags[0][1].count = 4
    elseif state == "unknown lock" then
      R.API.GetSlotInfo = function(...)
        local link, count, icon, quality = read(...)
        return link, count, icon, quality
      end
    elseif state == "missing count" then item.slotCount = nil
    elseif state == "hidden window" then R.UI.frame.IsVisible = function() return false end
    end
    actions()
    assert(#calls == 0, "unexpected item use")
  end)
end
