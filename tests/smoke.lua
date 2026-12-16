-- Tests du modèle prénom + nom + règles du serveur, migration, détection.
local now = 1797294395
time = function() return now end
date = function(fmt, t) return os.date(fmt, t) end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
geterrorhandler = function() return function(e) error(e, 0) end end
GetLocale = function() return "frFR" end
C_AddOns = { GetAddOnMetadata = function() return "0.1.0" end }
GetRealmName = function() return "CAMWOW EU5 Realm 4 PvP" end
GetCurrentRegionName = function() return "EU" end
UnitName = function(unit)
  if unit == "player" then return "Agouha", "Naincroyable" end
  if unit == "party1" then return "Harald", "Köttgrotta" end
  return nil
end
GetUnitName = function(unit) local a, b = UnitName(unit) return a and (a .. " " .. (b or "")) end
UnitFactionGroup = function() return "Alliance" end
Enum = { GameRule = { PvPRuleset = 1, RPRuleset = 2, HardcoreRuleset = 3 },
         EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 },
         ItemClass = { Armor = 4, Tradegoods = 7 }, ItemArmorSubclass = { Cloth = 1, Leather = 2 } }
local rules = { [1] = true }
C_GameRules = { IsGameRuleActive = function(r) return rules[r] or false end }
printed = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) printed[#printed + 1] = m end }
local onEvent
-- Cadre factice : toute méthode marche.
local Stub
local special = {
  GetStringHeight = function() return 12 end,
  GetText = function() return "" end,
  IsShown = function() return false end,
  GetChecked = function() return false end,
  GetWidth = function() return 140 end, GetHeight = function() return 140 end,
  GetEffectiveScale = function() return 1 end, GetCenter = function() return 0, 0 end,
  GetVerticalScroll = function() return 0 end, GetStringWidth = function() return 50 end,
  GetNumPoints = function() return 0 end, IsMouseOver = function() return false end,
  SetScript = function(self, what, fn) if what == "OnEvent" then onEvent = fn end end,
}
Stub = function()
  return setmetatable({}, {
    __index = function(t, k) if special[k] then return special[k] end if type(k) ~= "string" or not k:match("^%u") then return nil end local c = Stub() rawset(t, k, c) return c end,
    __call = function() return Stub() end,
  })
end
CreateFrame = function() return Stub() end
UIParent = Stub()
SOUNDKIT = {}
PlaySound = function() end
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "Les Mortemines", nil, 1, nil, nil, nil, nil, 36 end
-- Objets : 2 = robe en tissu, 3 = cape en tissu, 4 = étoffe, 5 = cuir
local items = { [2] = { 4, 1, "INVTYPE_ROBE" }, [3] = { 4, 1, "INVTYPE_CLOAK" }, [4] = { 7, 5, "" }, [5] = { 4, 2, "INVTYPE_CHEST" } }
C_Item = { GetItemInfoInstant = function(link)
  local id = tonumber(link:match("item:(%d+)"))
  local i = items[id]
  return id, nil, nil, i[3], nil, i[1], i[2]
end }
local drops = {}
C_LootHistory = {
  GetAllEncounterInfos = function() return { { encounterID = 10, encounterName = "Edwin VanCleef" } } end,
  GetSortedDropsForEncounter = function() return drops end,
  GetSortedInfoForDrop = function(_, id) for _, d in ipairs(drops) do if d.lootListID == id then return d end end end,
}
local function Drop(id, itemID, rolls)
  local d = { lootListID = id, itemHyperlink = "|cffffffff|Hitem:" .. itemID .. "::|h[Objet " .. itemID .. "]|h|r", rollInfos = rolls }
  drops[#drops + 1] = d
  return d
end
C_Timer = { After = function(_, fn) fn() end }
tinsert = table.insert
UISpecialFrames = {}
LOCALIZED_CLASS_NAMES_MALE = { PALADIN = "Paladin", ROGUE = "Voleur", WARRIOR = "Guerrier" }
RAID_CLASS_COLORS = {}
strlenutf8 = function(s) return #s end


local menuCallbacks = {}
Menu = { ModifyMenu = function(tag, fn) menuCallbacks[tag] = fn end }
Minimap = Stub()
GameTooltip = Stub()
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) tooltipFn = fn end }
Enum.TooltipDataType = { Unit = 2 }
StaticPopupDialogs = {}
StaticPopup_Show = function() end
SlashCmdList = {}
RaidNotice_AddMessage = function() end
ChatTypeInfo = { RAID_WARNING = {} }
IsInRaid = function() return false end
IsInGroup = function() return true end
GetNumGroupMembers = function() return 2 end
UnitExists = function(u) return u == "party1" or u == "player" end
UnitIsPlayer = function() return true end
UnitIsUnit = function(a, b) return a == b end
UnitClass = function(u) if u == "party1" then return "Paladin", "PALADIN" end return "Guerrier", "WARRIOR" end
UnitLevel = function() return 20 end
GetGuildInfo = function() return nil end
GetBuildInfo = function() return "1.0", "1", "", 16001 end
GetCursorPosition = function() return 0, 0 end
Screenshot = function() end
OKAY, YES, NO, CANCEL = "OK", "Oui", "Non", "Annuler"
-- Formats des messages de butin (client français ; un format positionnel).
LOOT_ROLL_NEED = "%s a choisi Besoin pour : %s"
LOOT_ROLL_GREED = "%s a choisi Cupidité pour : %s"
LOOT_ROLL_PASSED = "%s a passé pour : %s"
LOOT_ROLL_PASSED_AUTO = "%s a passé automatiquement pour : %s car il ne peut pas ramasser cet objet."
LOOT_ROLL_NEED_SELF = "Vous avez choisi Besoin pour : %s"
LOOT_ROLL_ROLLED_NEED = "Jet de Besoin - %d pour %s par %s"
LOOT_ROLL_ROLLED_GREED = "%3$s : jet de Cupidité de %1$d pour %2$s"
LOOT_ROLL_WON = "%s a gagné : %s"
LOOT_ROLL_ALL_PASSED = "Tout le monde a passé pour : %s"
-- Cadres de groupe factices : un cadre classique (portrait) et un cadre de raid.
local hooks = {}
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then hooks[a] = b else hooks[b] = c end
end
CompactUnitFrame_UpdateAll = function() end
local function UnitFrame(unit, withPortrait)
  local f = { unit = unit }
  function f:GetFrameLevel() return 3 end
  function f:GetHeight() return 36 end
  function f:IsForbidden() return false end
  if withPortrait then f.Portrait = { GetObjectType = function() return "Texture" end } end
  return f
end
PartyFrame = { MemberFrame1 = UnitFrame("party1", true), UpdatePartyFrames = function() end }
CompactRaidFrame1 = UnitFrame("party1")
CompactRaidFrame2 = UnitFrame("raidpet1")
local markerParents = {}
local createFrame = CreateFrame
CreateFrame = function(kind, name, parent, ...)
  if type(parent) == "table" and rawget(parent, "unit") then markerParents[parent] = (markerParents[parent] or 0) + 1 end
  return createFrame(kind, name, parent, ...)
end

local ns = {}
for _, f in ipairs({ "Locales.lua", "Core.lua", "Dialog.lua", "Menu.lua", "Alerts.lua", "Markers.lua", "RollLog.lua", "MainWindow.lua", "Commands.lua" }) do
  local chunk = assert(load(FILES[f], f))
  chunk("SharedBlacklist", ns)
end
local function fire(e, ...) onEvent(nil, e, ...) end
local fails = 0
local function try(label, fn, ...)
  local ok, err = pcall(fn, ...)
  if ok then print("ok   " .. label) else fails = fails + 1 print("FAIL " .. label .. " : " .. tostring(err)) end
end
try("ADDON_LOADED", fire, "ADDON_LOADED", "SharedBlacklist")
try("PLAYER_LOGIN", fire, "PLAYER_LOGIN")
try("PLAYER_ENTERING_WORLD", fire, "PLAYER_ENTERING_WORLD")
try("ajout Harald", ns.AddEntry, { name = "Harald", surname = "Köttgrotta", class = "PALADIN" }, "NINJA", "tissu")
try("scan du groupe", fire, "GROUP_ROSTER_UPDATE")
try("repères sur les portraits", function()
  ns.UpdateMarkers()
  assert(markerParents[PartyFrame.MemberFrame1] == 1, "pas de repère sur le cadre de groupe")
  assert(markerParents[CompactRaidFrame1] == 1, "pas de repère sur le cadre de raid")
  assert(markerParents[CompactRaidFrame2] == nil, "repère sur un familier")
  ns.UpdateMarkers()
  assert(markerParents[CompactRaidFrame1] == 1, "repère créé deux fois")
  hooks.CompactUnitFrame_UpdateAll(CompactRaidFrame1)
  assert(markerParents[CompactRaidFrame1] == 1, "repère recréé par la mise à jour du cadre")
end)
try("clic sur le repère : fiche du joueur", ns.ShowPlayer, { name = "Harald", surname = "Köttgrotta" })
try("repères désactivés", function()
  ns.DB().settings.markers = false
  ns.Fire("SETTING_CHANGED", "markers")
  ns.DB().settings.markers = true
end)
try("fenêtre liste", ns.OpenWindow, "list")
try("fenêtre journal", ns.OpenWindow, "rolls")
try("alerte de test", ns.TestAlert)
try("jet anormal de test", ns.TestAnomaly)
try("fenêtre ajout par nom", ns.OpenEntryDialog, nil, { name = "Harald" })
try("fenêtre avec captures à retirer", ns.OpenEntryDialog, nil, { name = "Harald", evidence = { { kind = "screenshot", at = now - 10 }, { kind = "screenshot", at = now - 5 } } })
try("fenêtre modification", ns.OpenEntryDialog, { name = "Harald", surname = "Köttgrotta" })
local root = Stub()
try("menu clic droit (unité)", menuCallbacks.MENU_UNIT_PARTY, nil, root, { unit = "party1" })
try("menu clic droit (chat)", menuCallbacks.MENU_UNIT_CHAT_ROSTER, nil, root, { name = "Mira-Lune" })
try("dernière capture retrouvée après un /reload", function()
  local db = ns.DB()
  db.lastScreenshotAt = nil
  db.outbox["test:shot"] = { op = "add", evidence = { { kind = "screenshot", at = now - 600 } } }
  ns.Fire("LOGIN")
  db.outbox["test:shot"] = nil
  assert(db.lastScreenshotAt == now - 600, "lastScreenshotAt = " .. tostring(db.lastScreenshotAt))
end)
try("trace du menu", function()
  local t = ns.DB().menuTrace
  assert(t and #t == 2, "2 menus tracés")
  assert(t[1].name == "Mira-Lune" and t[1].result == "Mira Lune", "menu du chat : " .. tostring(t[1].result))
  assert(t[2].unit == "party1" and t[2].unitName == "Harald / Köttgrotta", "menu de groupe : " .. tostring(t[2].unitName))
end)
try("fenêtre d'un nouveau joueur (nom modifiable)", ns.OpenEntryDialog, { name = "Zetsu", surname = "Forever", class = "ROGUE" })
try("formats du jeu → motifs", function()
  local pattern, order = ns.FormatToPattern("Jet de Cupidité - %2$d pour %3$s par %1$s (100%%)")
  assert(pattern == "^Jet de Cupidité %- (%d+) pour (.-) par (.-) %(100%%%)$", pattern)
  assert(order[1] == 2 and order[2] == 3 and order[3] == 1)
end)
try("jets lus dans le chat (Besoin anormal, jet, gagnant)", function()
  local db = ns.DB()
  db.lootTrace = nil
  fire("PLAYER_ENTERING_WORLD")
  local robe = "|cff1eff00|Hitem:2::|h[Robe]|h|r"
  local cuir = "|cff1eff00|Hitem:5::|h[Plastron]|h|r"
  fire("CHAT_MSG_LOOT", "Harald a choisi Besoin pour : " .. robe)
  fire("CHAT_MSG_LOOT", "Vous avez choisi Besoin pour : " .. robe)
  fire("CHAT_MSG_LOOT", "Jet de Besoin - 87 pour " .. robe .. " par Harald")
  fire("CHAT_MSG_LOOT", "Harald a gagné : " .. robe)
  fire("CHAT_MSG_LOOT", "Vous recevez le butin : " .. robe)
  fire("CHAT_MSG_LOOT", "Agouha a passé automatiquement pour : " .. cuir .. " car il ne peut pas ramasser cet objet.")
  -- Format positionnel : le joueur (3e argument) est écrit en premier.
  fire("CHAT_MSG_LOOT", "|Hplayer:Harald-Köttgrotta|h[Harald]|h : jet de Cupidité de 12 pour " .. cuir)
  local run = ns.CurrentRun()
  local d1, d2
  for _, d in ipairs(run.drops) do
    if d.item == robe then d1 = d elseif d.item == cuir then d2 = d end
  end
  assert(d1 and d2, "objets non notés")
  local h, me
  for _, r in ipairs(d1.rolls) do if r.name == "Harald" then h = r elseif r.self then me = r end end
  assert(h and h.choice == "NEED" and h.roll == 87 and h.winner and h.class == "PALADIN" and h.surname == "Köttgrotta", "jet de Harald")
  assert(h.anomaly == "CLOTH_NOT_CLASS", "Besoin du paladin sur le tissu non repéré")
  assert(me and me.choice == "NEED" and not me.anomaly, "mon propre Besoin")
  assert(#d1.rolls == 2, #d1.rolls .. " jets sur la robe")
  local g
  for _, r in ipairs(d2.rolls) do if r.name == "Harald" then g = r end end
  assert(g and g.choice == "GREED" and g.roll == 12, "format positionnel")
  assert(#db.lootTrace == 7 and db.lootTrace[3].kind == nil and db.lootTrace[1].kind == "LOOT_ROLL_ROLLED_GREED", "trace")
  -- Le même objet relu ensuite dans l'historique du jeu : pas de doublon.
  local n = #run.drops
  Drop(77, 2, { { playerName = "Harald-Köttgrotta", playerClass = "PALADIN", state = 0, roll = 87, isWinner = true } })
  fire("LOOT_HISTORY_UPDATE_DROP", 10, 77)
  assert(#run.drops == n, "objet en double")
end)
for _, cmd in ipairs({ "", "add Harald Köttgrotta", "add", "log", "test", "testroll", "probe", "aide" }) do
  try("/sbl " .. cmd, SlashCmdList.SHAREDBLACKLIST, cmd)
end
if fails > 0 then error(fails .. " ÉCHEC(S)", 0) end
print("TOUS LES TESTS PASSENT")
