-- Shared Blacklist : journal des jets de butin et détection des jets
-- anormaux.
--
-- Pendant un donjon ou un raid, on note pour chaque objet tiré au sort qui a
-- choisi Besoin, Cupidité, Transmo ou Passer, à partir de l'historique du
-- butin du jeu (C_LootHistory, celui de la fenêtre /loot, classé par
-- combat). On ne lit ni le journal de combat ni le chat.
--
-- Un Besoin anormal (armure en tissu pour une classe qui n'en porte pas,
-- composant d'artisanat…) est signalé tout de suite dans une petite fenêtre
-- avec un bouton « Signaler » : le signalement porte alors la mention
-- « Détecté par l'add-on », avec les jets de l'objet en preuve.
--
-- En instance, le jeu peut rendre certaines valeurs secrètes : elles sont
-- comptées (drop.hidden) et non enregistrées. À la sortie, on relit tout
-- l'historique, au cas où ces valeurs seraient redevenues lisibles.

local _, ns = ...
local L = ns.L
local P = ns.Plain

local MAX_RUNS = 20
local MAX_DROPS = 300
local RESUME_WINDOW = 30 * 60      -- sortie puis retour (mort, /reload) : même sortie
local MAX_RUN_AGE = 6 * 60 * 60

---------------------------------------------------------------------------
-- Choix
---------------------------------------------------------------------------

local CHOICE_TEXT = {
    NEED = "Need",
    GREED = "Greed",
    TRANSMOG = "Transmog",
    PASS = "Pass",
    WAITING = "No choice yet",
    HIDDEN = "Hidden by the game",
}
local CHOICE_COLOR = {
    NEED = "ff5050",
    GREED = "50c8ff",
    TRANSMOG = "c080ff",
    PASS = "a0a0a0",
    WAITING = "707070",
    HIDDEN = "707070",
}

function ns.ChoiceLabel(choice)
    local text = CHOICE_TEXT[choice]
    return text and L[text] or "?"
end

function ns.ChoiceColored(choice)
    return "|cff" .. (CHOICE_COLOR[choice] or "a0a0a0") .. ns.ChoiceLabel(choice) .. "|r"
end

local function ChoiceFromState(state)
    if ns.IsSecret(state) then
        return "HIDDEN"
    end
    if state == nil then
        return "WAITING"
    end
    local S = Enum and Enum.EncounterLootDropRollState
    if type(S) ~= "table" then
        return nil
    end
    if state == S.NeedMainSpec or state == S.NeedOffSpec then
        return "NEED"
    elseif state == S.Greed then
        return "GREED"
    elseif state == S.Transmog then
        return "TRANSMOG"
    elseif state == S.Pass then
        return "PASS"
    elseif state == S.NoRoll then
        return nil -- pas concerné par ce jet
    end
    return "WAITING"
end

---------------------------------------------------------------------------
-- Jets anormaux
---------------------------------------------------------------------------

local ITEM_CLASS_ARMOR = (Enum and Enum.ItemClass and Enum.ItemClass.Armor) or 4
local ITEM_CLASS_TRADEGOODS = (Enum and Enum.ItemClass and Enum.ItemClass.Tradegoods) or 7
local ARMOR_CLOTH = (Enum and Enum.ItemArmorSubclass and Enum.ItemArmorSubclass.Cloth) or 1
local ARMOR_LEATHER = (Enum and Enum.ItemArmorSubclass and Enum.ItemArmorSubclass.Leather) or 2

-- Classes qui portent du tissu ; classes qui portent de la maille dès le
-- niveau 1 (donc jamais de cuir).
local CLOTH_WEARERS = { MAGE = true, PRIEST = true, WARLOCK = true }
local MAIL_FROM_START = { WARRIOR = true, PALADIN = true }

local ANOMALY_TEXT = {
    CLOTH_NOT_CLASS = "Need on cloth armor: a %s does not wear cloth",
    LEATHER_NOT_CLASS = "Need on leather armor: a %s wears mail",
    NEED_TRADE_GOODS = "Need on a crafting material",
}

function ns.AnomalyText(rule, class)
    local text = ANOMALY_TEXT[rule]
    if not text then
        return nil
    end
    return string.format(L[text], ns.ClassName(class))
end

local getItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local function ItemKind(link)
    if type(link) ~= "string" or not getItemInfoInstant then
        return nil
    end
    local ok, _, _, _, equipLoc, _, classID, subClassID = pcall(getItemInfoInstant, link)
    if ok then
        return classID, subClassID, equipLoc
    end
end

-- Règle enfreinte par ce choix, ou nil.
local function DetectAnomaly(drop, roll)
    if roll.choice ~= "NEED" or roll.self then
        return nil
    end
    local classID, subClassID, equipLoc = drop.classID, drop.subClassID, drop.equipLoc
    if classID == ITEM_CLASS_ARMOR and equipLoc ~= "INVTYPE_CLOAK" and roll.class then
        if subClassID == ARMOR_CLOTH and not CLOTH_WEARERS[roll.class] then
            return "CLOTH_NOT_CLASS"
        elseif subClassID == ARMOR_LEATHER and MAIL_FROM_START[roll.class] then
            return "LEATHER_NOT_CLASS"
        end
    elseif classID == ITEM_CLASS_TRADEGOODS then
        return "NEED_TRADE_GOODS"
    end
end

---------------------------------------------------------------------------
-- Statistiques pour /sbl probe
---------------------------------------------------------------------------

ns.probeStats = {
    historyDrops = 0,       -- objets lus dans l'historique
    historyRolls = 0,       -- choix de joueurs lisibles
    historyHidden = 0,      -- noms ou choix secrets
    lootChat = 0,           -- messages CHAT_MSG_LOOT reçus
    lootChatSecret = 0,     -- dont messages secrets
}

ns.RegisterEvent("CHAT_MSG_LOOT", function(message)
    local stats = ns.probeStats
    stats.lootChat = stats.lootChat + 1
    if ns.IsSecret(message) then
        stats.lootChatSecret = stats.lootChatSecret + 1
    end
end)

---------------------------------------------------------------------------
-- Fenêtre « jet anormal repéré »
---------------------------------------------------------------------------

local toast
local queue = {}        -- { run, drop, roll } en attente d'affichage
local notified = {}     -- déjà montré (clé run:drop:joueur)

local function ShowNextToast()
    local item = queue[1]
    if not item then
        if toast then
            toast:Hide()
        end
        return
    end
    if not toast then
        local f = CreateFrame("Frame", "SharedBlacklistToast", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        f:SetSize(380, 150)
        f:SetPoint("RIGHT", UIParent, "RIGHT", -40, 80)
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        ns.ApplyBackdrop(f)

        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.title:SetPoint("TOPLEFT", 20, -18)
        f.title:SetText("|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:16|t " .. L["Unusual roll spotted"])

        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)
        f.text:SetWidth(340)
        f.text:SetJustifyH("LEFT")
        f.text:SetSpacing(2)

        f.report = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.report:SetSize(130, 24)
        f.report:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 16)
        f.report:SetText(L["Report"])

        f.later = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.later:SetSize(130, 24)
        f.later:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 16)
        f.later:SetText(L["Later"])
        toast = f
    end

    local run, drop, roll = item.run, item.drop, item.roll
    local more = #queue > 1 and ("\n|cff999999" .. string.format(L["%d more waiting"], #queue - 1) .. "|r") or ""
    toast.text:SetText(string.format("%s\n%s %s\n|cffffa040%s|r%s",
        ns.ClassColored(ns.DisplayName(roll.name, roll.surname), roll.class),
        ns.ChoiceColored(roll.choice), drop.item or "?",
        ns.AnomalyText(roll.anomaly, roll.class) or "", more))
    toast:SetHeight(110 + toast.text:GetStringHeight())
    toast.report:SetScript("OnClick", function()
        table.remove(queue, 1)
        ShowNextToast()
        ns.ReportFromRoll(run, drop, roll)
    end)
    toast.later:SetScript("OnClick", function()
        table.remove(queue, 1)
        ShowNextToast()
    end)
    toast:Show()
end

local function Notify(run, drop, roll)
    local key = (run.key or "?") .. ":" .. drop.id .. ":" .. ns.Key(roll.name, roll.surname)
    if notified[key] or not ns.Setting("detect") then
        return
    end
    notified[key] = true
    -- Déjà signalé par soi-même : pas besoin de le proposer.
    if ns.MyEntryFor(roll.name, roll.surname) then
        return
    end
    table.insert(queue, { run = run, drop = drop, roll = roll })
    if ns.Setting("sound") and PlaySound and SOUNDKIT then
        pcall(PlaySound, SOUNDKIT.TELL_MESSAGE or 3081, "Master")
    end
    ShowNextToast()
end

---------------------------------------------------------------------------
-- Sorties en instance
---------------------------------------------------------------------------

local current

function ns.GetRuns()
    return ns.DB().rollLog
end

function ns.CurrentRun()
    return current
end

local function InGroupInstance()
    local inInstance, instanceType = IsInInstance()
    inInstance, instanceType = P(inInstance), P(instanceType)
    return inInstance and (instanceType == "party" or instanceType == "raid")
end

local function ItemName(link)
    return type(link) == "string" and link:match("%[(.-)%]") or nil
end

local function ItemID(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

local function FindDrop(encounterID, lootListID)
    local id = tostring(encounterID) .. ":" .. tostring(lootListID)
    for _, drop in ipairs(current.drops) do
        if drop.id == id then
            return drop
        end
    end
    if #current.drops >= MAX_DROPS then
        return nil
    end
    local drop = { id = id, at = time(), rolls = {} }
    table.insert(current.drops, drop)
    return drop
end

local function RecordDrop(encounterID, encounterName, info)
    info = P(info)
    if not current or type(info) ~= "table" then
        return
    end
    local lootListID = P(info.lootListID)
    if encounterID == nil or lootListID == nil then
        return
    end
    local drop = FindDrop(encounterID, lootListID)
    if not drop then
        return
    end
    local link = P(info.itemHyperlink)
    if type(link) == "string" then
        drop.item = link
        if drop.classID == nil then
            drop.classID, drop.subClassID, drop.equipLoc = ItemKind(link)
        end
    end
    drop.boss = encounterName or drop.boss

    local rollInfos = P(info.rollInfos)
    if type(rollInfos) ~= "table" then
        return
    end
    local stats = ns.probeStats
    local rolls, hidden = {}, 0
    for _, r in ipairs(rollInfos) do
        r = P(r)
        if type(r) == "table" then
            local isSelf = P(r.isSelf)
            local name, surname
            if isSelf then
                name, surname = ns.UnitNames("player")
            else
                name, surname = ns.SplitName(P(r.playerName))
            end
            local choice = ChoiceFromState(r.state)
            if name then
                if choice then
                    local roll = P(r.roll)
                    rolls[#rolls + 1] = {
                        name = name,
                        surname = surname,
                        class = P(r.playerClass),
                        choice = choice,
                        roll = type(roll) == "number" and roll or nil,
                        winner = P(r.isWinner) and true or nil,
                        self = isSelf and true or nil,
                    }
                    if choice == "HIDDEN" then
                        hidden = hidden + 1
                    end
                end
            else
                hidden = hidden + 1
            end
        else
            hidden = hidden + 1
        end
    end
    -- Une relecture qui voit moins que la précédente ne l'écrase pas.
    if #rolls >= #(drop.rolls or {}) then
        drop.rolls = rolls
        drop.hidden = hidden > 0 and hidden or nil
    end
    for _, roll in ipairs(drop.rolls) do
        roll.anomaly = DetectAnomaly(drop, roll)
        if roll.anomaly then
            Notify(current, drop, roll)
        end
    end
    stats.historyDrops = stats.historyDrops + 1
    stats.historyRolls = stats.historyRolls + #rolls
    stats.historyHidden = stats.historyHidden + hidden
    ns.Fire("ROLLS_CHANGED")
end

local function EncounterNames()
    local names = {}
    local getAll = C_LootHistory and C_LootHistory.GetAllEncounterInfos
    if getAll then
        local ok, infos = pcall(getAll)
        infos = ok and P(infos) or nil
        if type(infos) == "table" then
            for _, e in ipairs(infos) do
                local id = P(e.encounterID)
                if id ~= nil then
                    names[id] = P(e.encounterName) or true
                end
            end
        end
    end
    return names
end

local function ReadEncounter(encounterID, encounterName)
    local get = C_LootHistory and C_LootHistory.GetSortedDropsForEncounter
    if not get or encounterID == nil then
        return
    end
    local ok, drops = pcall(get, encounterID)
    drops = ok and P(drops) or nil
    if type(drops) ~= "table" then
        return
    end
    if encounterName == nil then
        local name = EncounterNames()[encounterID]
        encounterName = type(name) == "string" and name or nil
    end
    for _, info in ipairs(drops) do
        RecordDrop(encounterID, encounterName, info)
    end
end

local function ReadAll()
    for id, name in pairs(EncounterNames()) do
        ReadEncounter(id, type(name) == "string" and name or nil)
    end
end
ns.ReadLootHistory = ReadAll

function ns.CountAnomalies(run)
    local n = 0
    for _, drop in ipairs(run.drops) do
        for _, r in ipairs(drop.rolls or {}) do
            if r.anomaly then
                n = n + 1
            end
        end
    end
    return n
end

local function CloseRun()
    if not current then
        return
    end
    pcall(ReadAll)
    local run = current
    current = nil
    run.leftAt = time()
    if #run.drops == 0 then
        local runs = ns.GetRuns()
        for i, r in ipairs(runs) do
            if r == run then
                table.remove(runs, i)
                break
            end
        end
    else
        ns.Print(string.format(L["Loot log: %d item(s) recorded in %s, %d unusual roll(s). Right-click the minimap icon to review them."],
            #run.drops, run.instance or "?", ns.CountAnomalies(run)))
    end
    ns.Fire("ROLLS_CHANGED")
end

local function OpenRun()
    local name, _, difficultyID, _, _, _, _, instanceID = GetInstanceInfo()
    name, difficultyID, instanceID = P(name), P(difficultyID), P(instanceID)
    local runs = ns.GetRuns()
    local last = runs[1]
    local now = time()
    if last and last.instanceID ~= nil and last.instanceID == instanceID
        and now - (last.startedAt or 0) < MAX_RUN_AGE
        and (not last.leftAt or now - last.leftAt < RESUME_WINDOW) then
        current = last
        current.leftAt = nil
    else
        current = {
            key = "r" .. now,
            instance = name or "?",
            instanceID = instanceID,
            difficulty = difficultyID,
            startedAt = now,
            drops = {},
        }
        table.insert(runs, 1, current)
        while #runs > MAX_RUNS do
            table.remove(runs)
        end
    end
    ns.Fire("ROLLS_CHANGED")
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if not ns.Setting("rollLog") then
        return
    end
    if InGroupInstance() then
        if not current then
            OpenRun()
        end
    else
        CloseRun()
    end
end)

ns.RegisterEvent("LOOT_HISTORY_UPDATE_DROP", function(encounterID, lootListID)
    if not current then
        return
    end
    encounterID, lootListID = P(encounterID), P(lootListID)
    local get = C_LootHistory and C_LootHistory.GetSortedInfoForDrop
    if not get or encounterID == nil or lootListID == nil then
        return
    end
    local ok, info = pcall(get, encounterID, lootListID)
    if ok then
        local name = EncounterNames()[encounterID]
        RecordDrop(encounterID, type(name) == "string" and name or nil, info)
    end
end)

ns.RegisterEvent("LOOT_HISTORY_UPDATE_ENCOUNTER", function(encounterID)
    if current then
        ReadEncounter(P(encounterID))
    end
end)

---------------------------------------------------------------------------
-- Signaler depuis le journal (preuve jointe)
---------------------------------------------------------------------------

function ns.ReportFromRoll(run, drop, roll)
    local rolls = {}
    for _, r in ipairs(drop.rolls or {}) do
        rolls[#rolls + 1] = {
            name = r.name, surname = r.surname, class = r.class,
            choice = r.choice, roll = r.roll, winner = r.winner,
        }
    end
    local itemName = ItemName(drop.item) or "?"
    local evidence = {
        kind = "roll_log",
        instance = run.instance,
        boss = drop.boss,
        at = drop.at,
        itemID = ItemID(drop.item),
        itemName = itemName,
        player = ns.DisplayName(roll.name, roll.surname),
        class = roll.class,
        choice = roll.choice,
        roll = roll.roll,
        detected = roll.anomaly,       -- règle repérée par l'add-on, ou nil
        rolls = rolls,
    }
    local note
    if roll.anomaly then
        note = string.format("%s %s (%s)", ns.ChoiceLabel(roll.choice), itemName, ns.AnomalyText(roll.anomaly, roll.class))
    else
        note = string.format(L["%s on %s (%s)"], ns.ChoiceLabel(roll.choice), itemName, run.instance or "?")
    end
    ns.OpenEntryDialog(
        { name = roll.name, surname = roll.surname, class = roll.class, ruleset = ns.MyRuleset() },
        { category = (roll.choice == "NEED") and "NINJA" or nil, note = note, evidence = evidence }
    )
end

function ns.ClearRollLog()
    wipe(ns.GetRuns())
    wipe(queue)
    current = nil
    if InGroupInstance() then
        OpenRun()
    end
    ShowNextToast()
    ns.Fire("ROLLS_CHANGED")
end

-- Pour /sbl test : un jet anormal factice (fenêtre « Signaler »).
function ns.TestAnomaly()
    local run = { key = "test", instance = L["Test"], drops = {} }
    local drop = { id = "test:1", at = time(), item = "|cff1eff00|Hitem:6795::::::::1:::::::|h[Robe]|h|r", boss = L["Test"] }
    local roll = { name = "Harald", surname = "Exemple", class = "PALADIN", choice = "NEED", roll = 87, anomaly = "CLOTH_NOT_CLASS" }
    drop.rolls = { roll }
    notified["test:test:1:" .. ns.Key(roll.name, roll.surname)] = nil
    Notify(run, drop, roll)
end
