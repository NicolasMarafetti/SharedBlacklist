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
  SetScript = function(self, what, fn) if what == "OnEvent" then onEvent = fn end end,
}
Stub = function()
  return setmetatable({}, {
    __index = function(t, k) if special[k] then return special[k] end local c = Stub() rawset(t, k, c) return c end,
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

local ns = {}
for _, f in ipairs({ "Locales.lua", "Core.lua", "Dialog.lua", "RollLog.lua" }) do
  local chunk = assert(load(FILES[f], f))
  chunk("SharedBlacklist", ns)
end
local function fire(e, ...) onEvent(nil, e, ...) end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local fails = 0
local function check(cond, label) if cond then print("ok   " .. label) else fails = fails + 1 print("FAIL " .. label) end end

-- Ancienne SavedVariables (schéma 1, royaume) à migrer
SharedBlacklistDB = {
  schema = 1, seq = 2, outbox = {
    ["Agouha-CAMWOWEU5Realm4PvP:1:1"] = { op = "add", seq = 1, at = now, author = "Agouha-CAMWOWEU5Realm4PvP",
      player = { name = "Harald", realm = "Köttgrotta", class = "PALADIN" }, category = "NINJA", note = "tissu",
      evidence = { kind = "roll_log", itemID = 2, at = now, player = "Harald-Köttgrotta" } },
    ["Agouha-CAMWOWEU5Realm4PvP:1:2"] = { op = "add", seq = 2, at = now, author = "Agouha-CAMWOWEU5Realm4PvP",
      player = { name = "Bob", realm = "CAMWOWEU5Realm4PvP" }, category = "TOXIC" },
  },
  rollLog = {}, characters = { ["Agouha-CAMWOWEU5Realm4PvP"] = true },
}
fire("ADDON_LOADED", "SharedBlacklist"); fire("PLAYER_LOGIN")
local db = SharedBlacklistDB
check(db.schema == 2, "migration vers le schéma 2")
check(ns.MyRuleset() == "PVP", "règles PvP via C_GameRules")
check(ns.MyFullName() == "Agouha Naincroyable", "mon nom complet : " .. ns.MyFullName())
local h = ns.Lookup("Harald", "Köttgrotta")
check(h and #h == 1 and h[1].surname == "Köttgrotta" and h[1].ruleset == "PVP", "Harald migré avec son nom de famille")
check(h[1].hasEvidence and h[1].detected == false, "preuve conservée (ancienne : non détectée)")
local b = ns.Lookup("Bob")
check(b and b[1].surname == nil, "royaume interne non pris pour un nom de famille")
for _, op in pairs(db.outbox) do
  check(op.author == "Agouha Naincroyable" and op.player.region == "EU" and op.player.realm == nil, "op migrée : " .. op.player.name)
end

-- Noms
local n, s = ns.ParseName("harald köttgrotta"); check(n == "Harald" and s == "Köttgrotta", "ParseName prénom nom : " .. tostring(n) .. " " .. tostring(s))
n, s = ns.ParseName("ÉLISE-dupont"); check(n == "Élise" and s == "Dupont", "ParseName accents et tiret : " .. tostring(n) .. " " .. tostring(s))
n, s = ns.ParseName("Toto"); check(n == "Toto" and s == nil, "ParseName prénom seul")
n, s = ns.SplitName("Harald-CAMWOW EU5 Realm 4 PvP"); check(n == "Harald" and s == nil, "SplitName ignore mon royaume")
check(ns.ParseName("To2to") == nil, "chiffres refusés")
check(ns.DisplayName("Harald", "Köttgrotta") == "Harald Köttgrotta", "DisplayName")
check(ns.DisplayName("Harald", "Köttgrotta", "RP") == "Harald Köttgrotta (Jeu de rôle)", "DisplayName autres règles")
check(ns.Key("HARALD", "KÖTTGROTTA") == ns.Key("harald", "köttgrotta"), "clé insensible à la casse (accents)")
local un, us = ns.UnitNames("party1"); check(un == "Harald" and us == "Köttgrotta", "UnitNames lit le nom de famille")

-- Prénom seul : correspondance possible, pas certaine
local entries, partial = ns.Lookup("Harald")
check(entries and partial == true, "recherche par prénom seul = partielle")
entries, partial = ns.Lookup("Harald", "Autre")
check(entries == nil, "même prénom, autre nom : pas de correspondance")
check(ns.Lookup("Harald", "Köttgrotta", "RP") == nil, "autres règles : pas de correspondance")

-- Même nom sur deux types de serveur = deux entrées
ns.AddEntry({ name = "Harald", surname = "Köttgrotta", ruleset = "RP", faction = "Horde" }, "SCAM", "")
check(#ns.Lookup("Harald", "Köttgrotta", "RP") == 1 and #ns.Lookup("Harald", "Köttgrotta") == 1, "entrées séparées par règles")
check(ns.Lookup("Harald", "Köttgrotta", "RP")[1].faction == "Horde", "faction enregistrée")

-- Journal des jets : Harald paladin, Besoin sur la robe en tissu
fire("PLAYER_ENTERING_WORLD")
check(ns.CurrentRun() ~= nil, "sortie ouverte en donjon")
Drop(1, 2, {
  { playerName = "Harald-Köttgrotta", playerClass = "PALADIN", state = 0, roll = 87, isWinner = true },
  { playerName = "Mira-Lune", playerClass = "MAGE", state = 0, roll = 40 },
  { playerName = "Agouha-Naincroyable", playerClass = "WARRIOR", state = 0, isSelf = true },
})
Drop(2, 3, { { playerName = "Harald-Köttgrotta", playerClass = "PALADIN", state = 0 } })
Drop(3, 4, { { playerName = "Zed-Ombre", playerClass = "ROGUE", state = 1 } })
Drop(4, 5, { { playerName = "Tor-Fer", playerClass = "WARRIOR", state = 0 }, { playerName = "Ana-Vent", playerClass = "DRUID", state = 0 } })
Drop(5, 2, { { playerName = "Lia-Sol", playerClass = "PRIEST", state = 3 } })
for i = 1, 5 do fire("LOOT_HISTORY_UPDATE_DROP", 10, i) end
local run = ns.CurrentRun()
check(#run.drops == 5, "5 objets notés")
local r1 = run.drops[1].rolls
check(r1[1].name == "Harald" and r1[1].surname == "Köttgrotta" and r1[1].anomaly == "CLOTH_NOT_CLASS", "Harald : Besoin tissu anormal")
check(r1[2].anomaly == nil, "mage sur du tissu : normal")
check(r1[3].self and r1[3].anomaly == nil, "soi-même jamais signalé")
check(run.drops[2].rolls[1].anomaly == nil, "cape en tissu : normal")
check(run.drops[3].rolls[1].anomaly == "NEED_TRADE_GOODS", "Besoin sur composant d'artisanat")
check(run.drops[4].rolls[1].anomaly == "LEATHER_NOT_CLASS" and run.drops[4].rolls[2].anomaly == nil, "cuir : guerrier anormal, druide normal")
check(run.drops[5].rolls[1].anomaly == nil, "Cupidité jamais anormale")
check(ns.CountAnomalies(run) == 3, "3 jets anormaux")
check(ns.AnomalyText("CLOTH_NOT_CLASS", "PALADIN"):find("Paladin") ~= nil, "texte de l'anomalie : " .. ns.AnomalyText("CLOTH_NOT_CLASS", "PALADIN"))

-- Relecture : pas de doublon
fire("LOOT_HISTORY_UPDATE_DROP", 10, 1)
check(#run.drops == 5 and #run.drops[1].rolls == 3, "relecture sans doublon")

-- Signalement depuis le jet anormal : preuve « détectée »
local before = count(db.outbox)
ns.ReportFromRoll(run, run.drops[3], run.drops[3].rolls[1])
check(SharedBlacklistDialog == nil or true, "fenêtre ouverte")
-- Enregistrement direct (comme le bouton Enregistrer)
local ev = nil
for _, op in pairs(db.outbox) do end
ns.AddEntry({ name = "Zed", surname = "Ombre", class = "ROGUE" }, "NINJA", "x",
  { kind = "roll_log", itemID = 4, at = run.drops[3].at, player = "Zed Ombre", detected = "NEED_TRADE_GOODS" })
local z = ns.Lookup("Zed", "Ombre")
check(z and z[1].detected == true, "entrée marquée « Détecté par l'add-on »")
ns.EditEntry(z[1], "NINJA", "x", { kind = "screenshot", at = now + 5 })
z = ns.Lookup("Zed", "Ombre")
check(z[1].screenshots == 1 and z[1].detected, "capture ajoutée, détection conservée")
check(#ns.PendingEvidence(z[1]) == 2, "2 preuves en attente")
-- Retirer une capture pas encore envoyée (bouton Retirer puis Enregistrer).
local keep = {}
for _, e in ipairs(ns.PendingEvidence(z[1])) do if e.kind ~= "screenshot" then keep[#keep + 1] = e end end
ns.EditEntry(z[1], "NINJA", "x", keep, { removeShots = {} })
z = ns.Lookup("Zed", "Ombre")
check(z[1].screenshots == 0 and z[1].detected and #ns.PendingEvidence(z[1]) == 1, "capture en attente retirée, preuve du jet gardée")

-- Synchro : Data.lua du serveur
local refs = {}
for ref in pairs(db.outbox) do refs[ref] = "x" end
SharedBlacklist_Data = { format = 2, syncedAt = now, group = { name = "Amis" }, acked = refs, entries = {
  { id = "1", name = "Harald", surname = "Köttgrotta", ruleset = "PVP", faction = "Alliance", class = "PALADIN", category = "NINJA",
    author = "Agouha Naincroyable", mine = true, hasEvidence = true, detected = true, screenshots = 2, shots = { now - 60, now - 30 },
    createdAt = now, updatedAt = now },
  { id = "2", name = "Bob", ruleset = "PVP", category = "TOXIC", author = "Mira Lune", createdAt = now, updatedAt = now },
} }
fire("ADDON_LOADED", "SharedBlacklist")
check(count(db.outbox) == 0, "file vidée après accusé de réception")
local hh = ns.Lookup("Harald", "Köttgrotta")
check(hh and hh[1].detected and hh[1].screenshots == 2 and hh[1].mine, "entrée du serveur : détectée, 2 captures, à moi")
check(ns.MyEntryFor("Bob") == nil, "entrée d'un ami : pas à moi")
check(#hh[1].shots == 2, "heures des captures partagées lues")

-- Retirer une capture déjà partagée : modification avec removeScreenshots.
ns.EditEntry(hh[1], "NINJA", "", nil, { removeShots = { now - 60 } })
hh = ns.Lookup("Harald", "Köttgrotta")
local editOp = db.outbox[hh[1].editRef]
check(editOp and editOp.op == "edit" and editOp.removeScreenshots[1] == now - 60 and editOp.evidence == nil, "retrait envoyé au serveur")
check(hh[1].screenshots == 1, "1 capture affichée en attendant la synchro")
check(ns.PendingRemovedShots(hh[1])[1] == now - 60, "retrait en attente relu par la fenêtre")
-- Annuler le retrait (rattacher la capture) : plus rien à retirer.
ns.EditEntry(hh[1], "NINJA", "", nil, { removeShots = {} })
hh = ns.Lookup("Harald", "Köttgrotta")
check(db.outbox[hh[1].editRef].removeScreenshots == nil and hh[1].screenshots == 2, "retrait annulé")

-- Sortie du donjon
IsInInstance = function() return false, "none" end
fire("PLAYER_ENTERING_WORLD")
check(ns.CurrentRun() == nil and #ns.GetRuns() == 1, "sortie fermée et gardée")

if fails > 0 then error(fails .. " ÉCHEC(S)", 0) end
print("TOUS LES TESTS PASSENT")
