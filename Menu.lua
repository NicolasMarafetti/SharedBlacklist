-- Shared Blacklist : choix ajoutés au menu du clic droit sur un joueur
-- (cadres d'unité, cible, groupe, raid, noms dans le chat, guilde…), via
-- l'API de menus moderne (Menu.ModifyMenu).

local _, ns = ...
local L = ns.L
local P = ns.Plain

-- Menus de joueurs (jamais MENU_UNIT_SELF : on ne se signale pas soi-même).
local MENU_TAGS = {
    "MENU_UNIT_PLAYER",
    "MENU_UNIT_PARTY",
    "MENU_UNIT_RAID_PLAYER",
    "MENU_UNIT_RAID",
    "MENU_UNIT_TARGET",
    "MENU_UNIT_FOCUS",
    "MENU_UNIT_ENEMY_PLAYER",
    "MENU_UNIT_FRIEND",
    "MENU_UNIT_FRIEND_OFFLINE",
    "MENU_UNIT_CHAT_ROSTER",
    "MENU_UNIT_GUILD",
    "MENU_UNIT_GUILD_OFFLINE",
    "MENU_UNIT_COMMUNITIES_GUILD_MEMBER",
    "MENU_UNIT_COMMUNITIES_WOW_MEMBER",
}

local function IsMe(name, surname)
    local myName, mySurname = ns.UnitNames("player")
    return name == myName and (surname or "") == (mySurname or "")
end

-- Infos sur un joueur à partir d'une unité. nil = pas un joueur lisible,
-- false = soi-même.
local function FromUnit(unit)
    if not P(UnitExists(unit)) or not P(UnitIsPlayer(unit)) then
        return nil
    end
    if P(UnitIsUnit(unit, "player")) then
        return false
    end
    local name, surname = ns.UnitNames(unit)
    if not name or name == UNKNOWNOBJECT then
        return nil
    end
    local _, class = UnitClass(unit)
    local level = P(UnitLevel(unit))
    return {
        name = name,
        surname = surname,
        -- Sur Forever, on ne croise que des joueurs de son propre royaume
        -- (un royaume par ensemble de règles).
        ruleset = ns.MyRuleset(),
        class = P(class),
        level = (type(level) == "number" and level > 0) and level or nil,
        faction = P(UnitFactionGroup(unit)),
        guild = P(GetGuildInfo(unit)),
    }
end

ns.PlayerFromUnit = function(unit)
    local ok, info = pcall(FromUnit, unit)
    if ok then
        return info
    end
end

local function FromContext(contextData)
    local unit = contextData.unit
    if unit then
        local info = ns.PlayerFromUnit(unit)
        if info ~= nil then
            return info
        end
        -- Une créature (PNJ) : pas de choix dans son menu.
        local okExists, exists = pcall(UnitExists, unit)
        local okPlayer, isPlayer = pcall(UnitIsPlayer, unit)
        if okExists and okPlayer and P(exists) and P(isPlayer) == false then
            return nil
        end
    end

    -- Menus sans unité (nom dans le chat, liste d'amis, guilde).
    local name, surname = ns.SplitName(P(contextData.name))
    if not name then
        return nil
    end
    surname = surname or ns.SurnameOrNil(P(contextData.server))
    local info = { name = name, surname = surname, ruleset = ns.MyRuleset() }

    -- Classe via le GUID quand le menu le fournit.
    local guid
    local location = contextData.playerLocation
    if location and location.GetGUID then
        local ok, g = pcall(location.GetGUID, location)
        guid = ok and P(g) or nil
    end
    guid = guid or P(contextData.guid)
    if type(guid) == "string" and GetPlayerInfoByGUID then
        local ok, _, class = pcall(GetPlayerInfoByGUID, guid)
        if ok then
            info.class = P(class)
        end
    end

    if IsMe(info.name, info.surname) then
        return false
    end
    return info
end

---------------------------------------------------------------------------
-- Confirmation de retrait (utilisée aussi par la fenêtre de liste)
---------------------------------------------------------------------------

StaticPopupDialogs["SHAREDBLACKLIST_REMOVE"] = {
    text = L["Remove %s from the Shared Blacklist?"],
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data)
        ns.RemoveEntry(data)
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function ns.ConfirmRemove(v)
    StaticPopup_Show("SHAREDBLACKLIST_REMOVE", ns.DisplayName(v.name, v.surname, v.ruleset), nil, v)
end

---------------------------------------------------------------------------
-- Le menu
---------------------------------------------------------------------------

local MAX_LINES = 3

-- Trace des derniers menus ouverts sur un joueur : ce que le jeu donne
-- (nom, serveur, unité), pour vérifier d'où vient le nom de famille.
-- Gardée dans les SavedVariables (SharedBlacklistDB.menuTrace), 5 au plus.
local function Show(v)
    if ns.IsSecret(v) then
        return "SECRET"
    elseif v == nil then
        return "nil"
    end
    return tostring(v)
end

local function Trace(tag, contextData, player)
    local t = {
        at = time(),
        tag = tag,
        name = Show(contextData.name),
        server = Show(contextData.server),
        unit = Show(contextData.unit),
        realm = Show(GetNormalizedRealmName and GetNormalizedRealmName()),
        result = player and ns.DisplayName(player.name, player.surname) or tostring(player),
        class = player and Show(player.class) or nil,
    }
    local unit = P(contextData.unit)
    if type(unit) == "string" then
        local ok, a, b = pcall(UnitName, unit)
        t.unitName = ok and (Show(a) .. " / " .. Show(b)) or "error"
        local okFull, full = pcall(GetUnitName, unit, true)
        t.fullName = okFull and Show(full) or "error"
        if UnitFullName then
            local okUF, c, d = pcall(UnitFullName, unit)
            t.unitFullName = okUF and (Show(c) .. " / " .. Show(d)) or "error"
        end
    end
    local db = ns.DB()
    db.menuTrace = db.menuTrace or {}
    table.insert(db.menuTrace, 1, t)
    while #db.menuTrace > 5 do
        table.remove(db.menuTrace)
    end
end

local function AddMenuItems(_, root, contextData, tag)
    if type(contextData) ~= "table" then
        return
    end
    local player = FromContext(contextData)
    pcall(Trace, tag, contextData, player)
    if not player then
        return
    end

    root:CreateDivider()
    root:CreateTitle("Shared Blacklist")

    local entries, partial = ns.Lookup(player.name, player.surname, player.ruleset)
    if entries then
        for i, v in ipairs(entries) do
            if i > MAX_LINES then
                root:CreateTitle(string.format(L["… and %d more"], #entries - MAX_LINES))
                break
            end
            local who = partial and (" " .. ns.DisplayName(v.name, v.surname, v.ruleset) .. " ?") or ""
            root:CreateTitle(string.format("|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:14|t %s — %s%s",
                ns.CategoryColored(v.category), ns.AuthorText(v), who))
        end
    end

    local mine = ns.MyEntryFor(player.name, player.surname, player.ruleset)
    if mine then
        root:CreateButton(L["Edit my report…"], function()
            ns.OpenEntryDialog(player)
        end)
        root:CreateButton(L["Remove my report"], function()
            ns.ConfirmRemove(mine)
        end)
    else
        local add = root:CreateButton(L["Add to the blacklist"])
        for _, cat in ipairs(ns.CATEGORIES) do
            add:CreateButton(ns.CategoryColored(cat), function()
                ns.OpenEntryDialog(player, { category = cat })
            end)
        end
    end
end

ns.menuTags = 0

ns.Listen("LOADED", function()
    if not (Menu and Menu.ModifyMenu) then
        return
    end
    for _, tag in ipairs(MENU_TAGS) do
        local ok = pcall(Menu.ModifyMenu, tag, function(owner, root, contextData)
            local okItems, err = pcall(AddMenuItems, owner, root, contextData, tag)
            if not okItems then
                geterrorhandler()(err)
            end
        end)
        if ok then
            ns.menuTags = ns.menuTags + 1
        end
    end
end)
