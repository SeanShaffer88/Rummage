-- luacheck 1.x. CI installs it and the gate fails on any warning; locally,
-- tools/check.py runs it when luacheck is on PATH.
std = "lua51"
max_line_length = false
codes = true
exclude_files = { "tests/*" }

-- Globals Rummage assigns.
globals = {
  "RummageDB", "RummageLocales", "SlashCmdList", "StaticPopupDialogs", "UISpecialFrames",
  "Rummage_OnAddonCompartmentClick", "SLASH_RUMMAGE1", "SLASH_RUMMAGE2", "SLASH_RUMMAGEDEBUG1",
  "BINDING_HEADER_RUMMAGE", "BINDING_NAME_RUMMAGE_TOGGLE", "BINDING_NAME_RUMMAGE_TOGGLE_BANK",
  "BINDING_NAME_RUMMAGE_TOGGLE_GUILD", "BINDING_NAME_RUMMAGE_SEARCH",
}

-- WoW API surface Rummage reads. Names are those used in the source; keep sorted when adding.
read_globals = {
  "AUCTION_CATEGORY_ARMOR", "BACKPACK_CONTAINER", "BANK_CONTAINER", "BackdropTemplateMixin", "BreakUpLargeNumbers",
  "BuybackItem", "C_AddOns", "C_Container", "C_Item", "C_SpecializationInfo", "C_Timer", "CLOSE", "CanGuildBankRepair",
  "CanMerchantRepair", "ChatFontNormal", "ClearCursor", "ClearOverrideBindings", "CreateFont", "CreateFrame",
  "CursorHasItem", "DEFAULT_CHAT_FRAME", "Enum", "GameFontHighlight", "GameTooltip", "GetBindingKey", "GetBuildInfo",
  "GetBuybackItemInfo", "GetBuybackItemLink", "GetCursorInfo", "GetCursorPosition", "GetInventoryItemLink", "GetItemStats",
  "GetLocale", "GetMoney", "GetNumAddOns", "GetNumBuybackItems", "GetRealmName", "GetRepairAllCost", "GetSpecialization",
  "GetTime", "HandleModifiedItemClick", "InCombatLockdown", "IsAltKeyDown", "IsControlKeyDown", "IsInInstance",
  "IsShiftKeyDown", "ItemRefTooltip", "MerchantFrame", "NO", "PlaySound", "RAID_CLASS_COLORS", "RepairAllItems",
  "SOUNDKIT", "StaticPopup_Show", "TooltipDataProcessor", "TooltipUtil", "UIParent", "UnitClass", "UnitName",
  "WorldFrame", "YES", "bit", "canaccessvalue", "date", "debugprofilestop", "format", "hooksecurefunc", "issecretvalue",
  "strsplit", "time", "tinsert", "tremove", "wipe",
  -- found by the first real luacheck run (CI, 1.30.0)
  "ACCEPT", "ATTACHMENTS_MAX_RECEIVE", "ATTACHMENTS_MAX_SEND", "AuctionFrame", "AuctionHouseFrame",
  "BankButtonIDToInvSlotID", "BankFrame", "CANCEL", "CUSTOM_CLASS_COLORS", "C_CurrencyInfo", "C_EquipmentSet",
  "C_GamePad", "C_MountJournal", "C_PetJournal", "C_TooltipInfo", "CanDualWield", "ClickSendMailItemButton",
  "ClickTradeButton", "CloseBankFrame", "ContainerFrameCombinedBags", "CooldownFrame_Set", "DisableAddOn",
  "EquipCursorItem", "EquipItemByName", "GameTooltip_ShowCompareItem", "GetAddOnCPUUsage", "GetAddOnInfo",
  "GetBankSlotCost", "GetCVar", "GetFramerate", "GetGuildBankWithdrawMoney", "GetInboxItem", "GetInboxItemLink",
  "GetInboxNumItems", "GetInventoryItemTexture", "GetNumBankSlots", "GetSendMailItem", "GetSendMailItemLink",
  "GetTradePlayerItemInfo", "GetTradePlayerItemLink", "HideUIPanel", "ITEM_QUALITY_COLORS", "InterfaceOptionsFrame",
  "InterfaceOptions_AddCategory", "IsModifiedClick", "IsMouseButtonDown", "LibStub", "MAX_TRADABLE_ITEMS", "MailFrame",
  "Minimap", "Mixin", "NUM_CONTAINER_FRAMES", "NineSliceUtil", "OKAY", "PurchaseSlot", "ReloadUI", "STANDARD_TEXT_FONT",
  "SendMailFrame", "SetOverrideBinding", "Settings", "SettingsPanel", "TradeFrame", "UnitFactionGroup", "UnitLevel",
  "UpdateAddOnCPUUsage", "geterrorhandler", "tostringall",
  -- WoW adds string.join to the standard string library
  string = { fields = { "join" } },
}

-- Unused arguments (self, event names, callback parameters) and shadowed upvalues are
-- normal in WoW handler code; everything else stays on.
ignore = { "212", "431", "432" }
