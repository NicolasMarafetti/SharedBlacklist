-- Shared Blacklist : commandes. L'usage normal passe par le clic droit sur
-- un joueur et par l'icône de la minimap ; /sbl reste en secours.

local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- /sbl probe : ce que le jeu laisse lire ici (pour vérifier les
-- restrictions du client en donjon). Le résultat est aussi gardé dans les
-- SavedVariables (SharedBlacklistDB.probes) pour pouvoir l'analyser.
---------------------------------------------------------------------------

local function Describe(v)
    if ns.IsSecret(v) then
        return "SECRET"
    elseif v == nil then
        return "nil"
    end
    return tostring(v)
end

local function Probe()
    local lines = {}
    local function Add(label, value)
        lines[#lines + 1] = label .. " = " .. value
        ns.Print("|cffffd100" .. label .. "|r : " .. value)
    end

    local version, build, _, interface = GetBuildInfo()
    Add("client", string.format("%s (%s), interface %s, project %s", tostring(version), tostring(build), tostring(interface), tostring(WOW_PROJECT_ID)))
    Add("addon", ns.VERSION)

    local inInstance, instanceType = IsInInstance()
    Add("instance", Describe(inInstance) .. " / " .. Describe(instanceType))
    local instanceName = GetInstanceInfo()
    Add("instance name", Describe(instanceName))

    Add("realm", Describe(GetRealmName and GetRealmName()) .. " / normalized " .. Describe(GetNormalizedRealmName and GetNormalizedRealmName()))
    Add("region", Describe(ns.MyRegion()))
    Add("C_GameRules", tostring(C_GameRules ~= nil and type(C_GameRules.IsGameRuleActive) == "function"))
    Add("ruleset", ns.MyRuleset() .. " (" .. ns.RulesetLabel(ns.MyRuleset()) .. ")")
    Add("faction", Describe(ns.MyFaction()))
    local okMe, first, second = pcall(UnitName, "player")
    Add("UnitName(player)", okMe and (Describe(first) .. " / " .. Describe(second)) or "error")
    local okFull, full = pcall(GetUnitName, "player", true)
    Add("GetUnitName(player, true)", okFull and Describe(full) or "error")
    Add("my name", ns.MyFullName())
    Add("Screenshot", tostring(type(Screenshot) == "function"))
    Add("C_Item.GetItemInfoInstant", tostring(C_Item ~= nil and type(C_Item.GetItemInfoInstant) == "function"))
    Add("issecretvalue", tostring(type(issecretvalue) == "function"))
    Add("Menu.ModifyMenu", tostring(Menu ~= nil and type(Menu.ModifyMenu) == "function") .. " (" .. ns.menuTags .. " menus)")
    Add("tooltip hook", tostring(ns.tooltipHooked))

    for _, fn in ipairs({ "GetAllEncounterInfos", "GetSortedDropsForEncounter", "GetSortedInfoForDrop" }) do
        Add("C_LootHistory." .. fn, tostring(C_LootHistory ~= nil and type(C_LootHistory[fn]) == "function"))
    end
    local S = Enum and Enum.EncounterLootDropRollState
    if type(S) == "table" then
        local parts = {}
        for k, v in pairs(S) do
            parts[#parts + 1] = k .. "=" .. tostring(v)
        end
        table.sort(parts)
        Add("EncounterLootDropRollState", table.concat(parts, ", "))
    else
        Add("EncounterLootDropRollState", "nil")
    end

    -- Groupe
    local units = {}
    if IsInRaid() then
        for i = 1, 40 do
            units[#units + 1] = "raid" .. i
        end
    else
        for i = 1, 4 do
            units[#units + 1] = "party" .. i
        end
    end
    local members = 0
    for _, unit in ipairs(units) do
        local okExists, exists = pcall(UnitExists, unit)
        if okExists and (ns.IsSecret(exists) or exists) then
            members = members + 1
            local okName, name, second = pcall(UnitName, unit)
            local okClass, _, class = pcall(UnitClass, unit)
            local okFull2, full2 = pcall(GetUnitName, unit, true)
            local okUF, ufName, ufRealm = pcall(UnitFullName or UnitName, unit)
            Add(unit, (okName and (Describe(name) .. " / " .. Describe(second)) or "error")
                .. " | " .. (okFull2 and Describe(full2) or "error")
                .. " | full " .. (okUF and (Describe(ufName) .. " / " .. Describe(ufRealm)) or "error"))
            local okFaction, faction = pcall(UnitFactionGroup, unit)
            if okFaction then
                Add(unit .. " faction", Describe(faction))
            end
            if okClass then
                Add(unit .. " class", Describe(class))
            end
        end
    end
    if members == 0 then
        Add("group", "no other member")
    end

    if UnitExists("target") then
        local okName, name, second = pcall(UnitName, "target")
        Add("target name", okName and (Describe(name) .. " / " .. Describe(second)) or "error")
        local okFull3, full3 = pcall(GetUnitName, "target", true)
        Add("target full name", okFull3 and Describe(full3) or "error")
    end

    -- Historique du butin, lu maintenant
    local ok, err = pcall(function()
        local infos = C_LootHistory and C_LootHistory.GetAllEncounterInfos and C_LootHistory.GetAllEncounterInfos()
        if ns.IsSecret(infos) then
            Add("history encounters", "SECRET")
            return
        end
        Add("history encounters", tostring(type(infos) == "table" and #infos or "nil"))
        if type(infos) ~= "table" or not infos[1] then
            return
        end
        local last = infos[#infos]
        Add("encounter", Describe(last.encounterID) .. " " .. Describe(last.encounterName))
        local drops = C_LootHistory.GetSortedDropsForEncounter(last.encounterID)
        if ns.IsSecret(drops) then
            Add("drops", "SECRET")
            return
        end
        Add("drops", tostring(type(drops) == "table" and #drops or "nil"))
        local drop = type(drops) == "table" and drops[1]
        if type(drop) == "table" then
            Add("drop item", Describe(drop.itemHyperlink))
            local roll = type(drop.rollInfos) == "table" and drop.rollInfos[1]
            if type(roll) == "table" then
                Add("roll player", Describe(roll.playerName) .. " / class " .. Describe(roll.playerClass))
                Add("roll state", Describe(roll.state) .. " / roll " .. Describe(roll.roll))
            else
                Add("roll", "none")
            end
        end
    end)
    if not ok then
        Add("history error", tostring(err))
    end

    if ns.MarkerStats then
        Add("group frames", ns.MarkerStats())
    end

    local stats = ns.probeStats
    Add("history since login", string.format("%d drops, %d choices read, %d hidden", stats.historyDrops, stats.historyRolls, stats.historyHidden))
    Add("CHAT_MSG_LOOT since login", string.format("%d received, %d secret, %d rolls", stats.lootChat, stats.lootChatSecret, stats.lootChatRolls or 0))
    Add("LOOT_ROLL_NEED", tostring(LOOT_ROLL_NEED))

    local db = ns.DB()
    db.probes = db.probes or {}
    table.insert(db.probes, 1, { at = time(), lines = lines })
    while #db.probes > 10 do
        table.remove(db.probes)
    end
    ns.Print(L["Probe saved. Type /reload to write it to the SavedVariables."])
end

---------------------------------------------------------------------------
-- /sbl
---------------------------------------------------------------------------

local function Help()
    ns.Print(L["Right-click a player and choose “Add to the blacklist”. Other commands:"])
    print("  /sbl — " .. L["open or close the list"])
    print("  /sbl add " .. L["First Last"] .. " — " .. L["add a player (without a name: your target)"])
    print("  /sbl log — " .. L["open the loot log"])
    print("  /sbl minimap — " .. L["show or hide the minimap icon"])
    print("  /sbl test — " .. L["show a test alert"])
    print("  /sbl testroll — " .. L["show a test unusual roll"])
    print("  /sbl probe — " .. L["check what the game lets the add-on read here"])
end

local function AddCommand(arg)
    local player
    if arg == "" then
        player = ns.PlayerFromUnit("target")
        if player == false then
            ns.Print(L["You cannot add yourself."])
            return
        elseif not player then
            -- Pas de cible : fenêtre où l'on tape le nom.
            ns.OpenEntryDialog(nil)
            return
        end
        ns.OpenEntryDialog(player)
        return
    end
    local name, surname = ns.ParseName(arg)
    if not name then
        ns.Print(string.format(L["“%s” is not a valid character name."], arg))
        return
    end
    ns.OpenEntryDialog(nil, { name = name, surname = surname })
end

SLASH_SHAREDBLACKLIST1 = "/sbl"
SLASH_SHAREDBLACKLIST2 = "/sharedblacklist"
SlashCmdList.SHAREDBLACKLIST = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local command, arg = msg:match("^(%S+)%s*(.-)$")
    command = (command or ""):lower()
    if command == "" then
        ns.ToggleWindow("list")
    elseif command == "add" or command == "ajouter" then
        AddCommand(arg or "")
    elseif command == "log" or command == "journal" then
        ns.OpenWindow("rolls")
    elseif command == "minimap" then
        local db = ns.DB()
        db.minimap.hide = not db.minimap.hide
        ns.UpdateMinimapButton()
    elseif command == "test" then
        ns.TestAlert()
    elseif command == "testroll" then
        ns.TestAnomaly()
    elseif command == "probe" then
        Probe()
    else
        Help()
    end
end
