-- Shared Blacklist : cœur de l'add-on.
--
-- Deux sources d'entrées :
--   * SharedBlacklist_Data (add-on séparé, Data.lua écrit par l'application
--     compagnon) : la liste commune à tous les joueurs, lue à la connexion et
--     au /reload ;
--   * SharedBlacklistDB.outbox (SavedVariables) : les ajouts, modifications
--     et retraits faits en jeu, en attente d'envoi. L'application les lit
--     quand le jeu écrit les SavedVariables (/reload, déconnexion), les
--     envoie, puis indique dans Data.lua (acked) ceux que le serveur a
--     acceptés ; on les retire alors de la file au chargement suivant.
--
-- Sans l'application, la file d'envoi sert de liste locale : l'add-on
-- fonctionne seul.
--
-- Client WoW Forever (16001) : certaines valeurs (unités, chat, butin)
-- peuvent être « secrètes » en instance. Tout ce qui vient du jeu passe par
-- ns.Plain() avant d'être lu.

local ADDON_NAME, ns = ...
local L = ns.L

local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.VERSION = (getMetadata and getMetadata(ADDON_NAME, "Version")) or "?"
ns.NOTE_MAX = 120

---------------------------------------------------------------------------
-- Valeurs secrètes
---------------------------------------------------------------------------

local issecret = _G.issecretvalue

-- Renvoie v, ou nil si le jeu l'a rendue secrète (illisible pour un add-on).
function ns.Plain(v)
    if issecret and issecret(v) then
        return nil
    end
    return v
end

function ns.IsSecret(v)
    return (issecret and issecret(v)) and true or false
end

---------------------------------------------------------------------------
-- Messages
---------------------------------------------------------------------------

ns.PREFIX = "|cffff6060Shared Blacklist|r"

function ns.Print(text)
    DEFAULT_CHAT_FRAME:AddMessage(ns.PREFIX .. " : " .. text)
end

---------------------------------------------------------------------------
-- Catégories
---------------------------------------------------------------------------

ns.CATEGORIES = { "NINJA", "TOXIC", "SCAM", "ABANDON", "OTHER" }

local CATEGORY_TEXT = {
    NINJA = "Ninja loot",
    TOXIC = "Toxic",
    SCAM = "Scam",
    ABANDON = "Left the group",
    OTHER = "Other",
}

local CATEGORY_COLOR = {
    NINJA = "ff9040",
    TOXIC = "ff4848",
    SCAM = "e060ff",
    ABANDON = "ffd040",
    OTHER = "c8c8c8",
}

function ns.IsCategory(cat)
    return CATEGORY_TEXT[cat] ~= nil
end

function ns.CategoryLabel(cat)
    local text = CATEGORY_TEXT[cat]
    return text and L[text] or tostring(cat)
end

function ns.CategoryColored(cat)
    return "|cff" .. (CATEGORY_COLOR[cat] or "c8c8c8") .. ns.CategoryLabel(cat) .. "|r"
end

---------------------------------------------------------------------------
-- Noms et serveurs
--
-- Sur WoW Forever, un personnage a un prénom et un nom de famille
-- (« Harald Köttgrotta ») : UnitName() renvoie les deux. Il n'y a pas de
-- royaumes nommés : un seul royaume par ensemble de règles (Normal, PvP,
-- Roleplay, Roleplay PvP, Hardcore) et par région. Un joueur est donc
-- identifié par prénom + nom de famille + règles du serveur.
---------------------------------------------------------------------------

ns.RULESETS = { "NORMAL", "PVP", "RP", "RPPVP", "HARDCORE" }

local RULESET_TEXT = {
    NORMAL = "Normal (PvE)",
    PVP = "PvP",
    RP = "Roleplay",
    RPPVP = "Roleplay PvP",
    HARDCORE = "Hardcore",
}

function ns.IsRuleset(ruleset)
    return RULESET_TEXT[ruleset] ~= nil
end

function ns.RulesetLabel(ruleset)
    local text = RULESET_TEXT[ruleset]
    return text and L[text] or "?"
end

local function GameRule(rule)
    if not (C_GameRules and C_GameRules.IsGameRuleActive and Enum and Enum.GameRule and Enum.GameRule[rule] ~= nil) then
        return nil
    end
    local ok, active = pcall(C_GameRules.IsGameRuleActive, Enum.GameRule[rule])
    if ok then
        return ns.Plain(active) and true or false
    end
end

-- Repli : le nom interne du royaume finit par ses règles
-- (« CAMWOW EU5 Realm 4 PvP »).
local function RulesetFromRealmName()
    local words = {}
    for word in ((GetRealmName and GetRealmName()) or ""):lower():gmatch("%a+") do
        words[word] = true
    end
    if words.hardcore then
        return "HARDCORE"
    elseif (words.rp or words.roleplay or words.rppvp) and (words.pvp or words.rppvp) then
        return "RPPVP"
    elseif words.rp or words.roleplay then
        return "RP"
    elseif words.pvp then
        return "PVP"
    end
    return "NORMAL"
end

local myRuleset
function ns.MyRuleset()
    if myRuleset then
        return myRuleset
    end
    local hardcore, rp, pvp = GameRule("HardcoreRuleset"), GameRule("RPRuleset"), GameRule("PvPRuleset")
    if hardcore == nil and rp == nil and pvp == nil then
        return RulesetFromRealmName()
    end
    if hardcore then
        myRuleset = "HARDCORE"
    elseif rp and pvp then
        myRuleset = "RPPVP"
    elseif rp then
        myRuleset = "RP"
    elseif pvp then
        myRuleset = "PVP"
    else
        myRuleset = "NORMAL"
    end
    return myRuleset
end

function ns.MyFaction()
    return ns.Plain((UnitFactionGroup("player")))
end

function ns.MyRegion()
    local ok, region = pcall(GetCurrentRegionName)
    region = ok and ns.Plain(region) or nil
    return type(region) == "string" and region ~= "" and region or nil
end

-- Un mot de nom : lettres seulement (accents compris), pas de chiffres.
local function IsNameWord(word)
    return type(word) == "string" and word ~= "" and #word <= 48 and not word:find("[%s%d%p]")
end

-- Nom de famille plausible : un seul mot de lettres. Écarte un nom de
-- royaume (« CAMWOW EU5 Realm 4 PvP », « CAMWOWEU5Realm4PvP »).
function ns.SurnameOrNil(text)
    text = ns.Plain(text)
    if IsNameWord(text) then
        return text
    end
end

-- « Harald Köttgrotta », « Harald-Köttgrotta », « Harald Köttgrotta-Royaume »
-- ou « Harald » -> "Harald", "Köttgrotta" (ou nil).
function ns.SplitName(full)
    full = ns.Plain(full)
    if type(full) ~= "string" then
        return nil
    end
    local name, rest = full:match("^%s*([^%s%-]+)[%s%-]*(.-)%s*$")
    if not IsNameWord(name) then
        return nil
    end
    local realm = GetRealmName and GetRealmName() or ""
    if rest == "" or (realm ~= "" and rest:sub(1, #realm) == realm) then
        return name, nil
    end
    return name, ns.SurnameOrNil(rest:match("^([^%s%-]+)"))
end

-- Minuscules, y compris les majuscules accentuées courantes (À à Þ).
local function Lower(text)
    text = tostring(text or ""):lower()
    return (text:gsub("\195([\128-\158])", function(c)
        if c == "\151" then -- ×
            return "\195\151"
        end
        return "\195" .. string.char(c:byte() + 32)
    end))
end
ns.Lower = Lower

-- Majuscule à la première lettre (le reste en minuscules).
local function Capitalize(word)
    word = Lower(word)
    local first, rest = word:match("^(.)(.*)$")
    if first and first:match("%a") then
        return first:upper() .. rest
    end
    local accent, after = word:match("^\195([\160-\190])(.*)$")
    if accent and accent ~= "\183" then -- ÷
        return "\195" .. string.char(accent:byte() - 32) .. after
    end
    return word
end

-- Texte tapé par le joueur -> prénom, nom de famille (mis en forme), ou nil.
function ns.ParseName(text)
    local name, surname = ns.SplitName(text)
    if not name then
        return nil
    end
    return Capitalize(name), surname and Capitalize(surname) or nil
end

-- Clé de recherche : "prénom nom@RÈGLES" en minuscules.
function ns.Key(name, surname, ruleset)
    return Lower(name) .. " " .. Lower(surname or "") .. "@" .. (ruleset or ns.MyRuleset())
end

-- « Harald Köttgrotta », suivi des règles si ce ne sont pas les nôtres.
function ns.DisplayName(name, surname, ruleset)
    local text = tostring(name or "?")
    if surname and surname ~= "" then
        text = text .. " " .. surname
    end
    if ruleset and ruleset ~= ns.MyRuleset() then
        text = text .. " (" .. ns.RulesetLabel(ruleset) .. ")"
    end
    return text
end

-- Prénom et nom de famille d'une unité. Sur Forever, la 2e valeur de
-- UnitName est le nom de famille ; sinon on le lit dans GetUnitName(unit, true).
function ns.UnitNames(unit)
    local okName, name, second = pcall(UnitName, unit)
    if not okName then
        return nil
    end
    name, second = ns.Plain(name), ns.Plain(second)
    if not IsNameWord(name) then
        return nil
    end
    local surname = ns.SurnameOrNil(second)
    if not surname and GetUnitName then
        local okFull, full = pcall(GetUnitName, unit, true)
        local n2, s2 = ns.SplitName(okFull and full or nil)
        if n2 == name then
            surname = s2
        end
    end
    return name, surname
end

function ns.MyName()
    return (ns.UnitNames("player")) or (UnitName("player"))
end

function ns.MyFullName()
    local name, surname = ns.UnitNames("player")
    return ns.DisplayName(name or UnitName("player"), surname)
end

---------------------------------------------------------------------------
-- Classes, dates
---------------------------------------------------------------------------

function ns.ClassColored(text, class)
    local color
    if class and C_ClassColor and C_ClassColor.GetClassColor then
        color = C_ClassColor.GetClassColor(class)
    end
    color = color or (class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if color and color.WrapTextInColorCode then
        return color:WrapTextInColorCode(text)
    elseif color and color.r then
        return string.format("|cff%02x%02x%02x%s|r", color.r * 255, color.g * 255, color.b * 255, text)
    end
    return text
end

function ns.ClassName(class)
    return (class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class or ""
end

function ns.FormatDate(t)
    if type(t) ~= "number" then
        return "?"
    end
    return date(ns.IsFrench() and "%d/%m/%Y %H:%M" or "%Y-%m-%d %H:%M", t)
end

---------------------------------------------------------------------------
-- Cadres : fond commun
---------------------------------------------------------------------------

function ns.ApplyBackdrop(frame)
    if not frame.SetBackdrop and Mixin and BackdropTemplateMixin then
        Mixin(frame, BackdropTemplateMixin)
    end
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true,
            tileSize = 32,
            edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end
end

---------------------------------------------------------------------------
-- Réglages (SavedVariables)
---------------------------------------------------------------------------

local DEFAULTS = {
    alert = true,      -- alerte quand un joueur de la liste est dans le groupe
    sound = true,      -- son avec l'alerte
    tooltip = true,    -- ligne dans l'infobulle
    markers = true,    -- repère sur les cadres du groupe et du raid
    rollLog = true,    -- journal des jets de butin en donjon
    detect = true,     -- signaler tout de suite un jet anormal
}

function ns.DB()
    local db = SharedBlacklistDB
    if type(db) ~= "table" then
        db = {}
        SharedBlacklistDB = db
    end
    db.schema = db.schema or 1
    db.settings = db.settings or {}
    for key, value in pairs(DEFAULTS) do
        if db.settings[key] == nil then
            db.settings[key] = value
        end
    end
    db.outbox = db.outbox or {}
    db.rollLog = db.rollLog or {}
    db.characters = db.characters or {}
    db.minimap = db.minimap or {}
    if db.minimap.angle == nil then
        db.minimap.angle = 200
    end
    db.seq = db.seq or 0
    return db
end

function ns.Setting(key)
    return ns.DB().settings[key]
end

---------------------------------------------------------------------------
-- Messages internes entre fichiers
---------------------------------------------------------------------------

local listeners = {}

function ns.Listen(message, fn)
    listeners[message] = listeners[message] or {}
    table.insert(listeners[message], fn)
end

function ns.Fire(message, ...)
    for _, fn in ipairs(listeners[message] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then
            geterrorhandler()(err)
        end
    end
end

---------------------------------------------------------------------------
-- Événements du jeu
---------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
local handlers = {}

-- pcall : un événement absent de ce client ne doit pas bloquer le chargement.
function ns.RegisterEvent(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
        handlers[event].registered = ok
    end
    table.insert(handlers[event], fn)
    return handlers[event].registered
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then
            geterrorhandler()(err)
        end
    end
end)


---------------------------------------------------------------------------
-- La liste
---------------------------------------------------------------------------

local list = {}
local byKey = {}
local byFirstName = {}

local function SharedData()
    local data = _G.SharedBlacklist_Data
    if type(data) == "table" and type(data.entries) == "table" then
        return data
    end
end
ns.SharedData = SharedData

-- Date de la dernière synchronisation et groupe, ou nil sans application.
function ns.SyncInfo()
    local data = SharedData()
    if data then
        return data.syncedAt, data.group
    end
end

local function SortedOutbox()
    local ops = {}
    for ref, op in pairs(ns.DB().outbox) do
        if type(op) == "table" then
            op.ref = ref
            ops[#ops + 1] = op
        end
    end
    table.sort(ops, function(a, b)
        return (a.seq or 0) < (b.seq or 0)
    end)
    return ops
end

-- Une preuve vient-elle d'une anomalie repérée par l'add-on ?
local function HasDetection(evidence)
    if type(evidence) ~= "table" then
        return false
    end
    for _, e in ipairs(evidence) do
        if type(e) == "table" and e.detected then
            return true
        end
    end
    return false
end

local function CountScreenshots(evidence)
    local n = 0
    for _, e in ipairs(type(evidence) == "table" and evidence or {}) do
        if type(e) == "table" and e.kind == "screenshot" then
            n = n + 1
        end
    end
    return n
end

-- Heures des captures déjà partagées d'une de mes entrées (pour les retirer).
local function ShotTimes(list)
    if type(list) ~= "table" then
        return nil
    end
    local out = {}
    for _, at in ipairs(list) do
        if type(at) == "number" then
            out[#out + 1] = at
        end
    end
    return #out > 0 and out or nil
end

local function CountRemovedShots(v, op)
    local count = 0
    for _, at in ipairs(type(op.removeScreenshots) == "table" and op.removeScreenshots or {}) do
        for _, shared in ipairs(v.shots or {}) do
            if shared == at then
                count = count + 1
            end
        end
    end
    return count
end

function ns.Rebuild()
    local all = {}
    local byId = {}

    local data = SharedData()
    if data then
        local myRegion = ns.MyRegion()
        for _, e in ipairs(data.entries) do
            -- Un même nom peut exister dans une autre région (EU, US…) : on ne garde que la nôtre.
            local sameRegion = type(e) == "table" and (e.region == nil or e.region == "XX" or myRegion == nil or e.region == myRegion)
            if sameRegion and type(e.name) == "string" and ns.IsCategory(e.category) then
                local v = {
                    id = e.id,
                    name = e.name,
                    surname = e.surname,
                    ruleset = ns.IsRuleset(e.ruleset) and e.ruleset or ns.MyRuleset(),
                    faction = e.faction,
                    class = e.class,
                    level = e.level,
                    guild = e.guild,
                    category = e.category,
                    note = e.note,
                    author = e.author,
                    createdAt = e.createdAt,
                    updatedAt = e.updatedAt,
                    disputed = e.disputed and true or false,
                    hasEvidence = e.hasEvidence and true or false,
                    screenshots = tonumber(e.screenshots) or 0,
                    reporters = tonumber(e.reporters) or 1,
                    shots = ShotTimes(e.shots),
                    detected = e.detected and true or false,
                    mine = e.mine and true or false,
                    shared = true,
                }
                all[#all + 1] = v
                if v.id then
                    byId[v.id] = v
                end
            end
        end
    end

    for _, op in ipairs(SortedOutbox()) do
        if op.op == "add" and type(op.player) == "table" and type(op.player.name) == "string" then
            local p = op.player
            all[#all + 1] = {
                ref = op.ref,
                name = p.name,
                surname = p.surname,
                ruleset = ns.IsRuleset(p.ruleset) and p.ruleset or ns.MyRuleset(),
                faction = p.faction,
                class = p.class,
                level = p.level,
                guild = p.guild,
                category = op.category,
                note = op.note,
                author = op.author,
                createdAt = op.at,
                updatedAt = op.at,
                hasEvidence = op.evidence ~= nil,
                screenshots = CountScreenshots(op.evidence),
                detected = HasDetection(op.evidence),
                mine = true,
                pending = true,
            }
        elseif op.op == "edit" then
            local v = byId[op.id]
            if v then
                v.category = ns.IsCategory(op.category) and op.category or v.category
                v.note = op.note
                v.updatedAt = op.at
                v.pending = true
                v.editRef = op.ref
                v.hasEvidence = v.hasEvidence or op.evidence ~= nil
                v.screenshots = v.screenshots + CountScreenshots(op.evidence) - CountRemovedShots(v, op)
                v.detected = v.detected or HasDetection(op.evidence)
            end
        elseif op.op == "remove" then
            local v = byId[op.id]
            if v then
                v.removed = true
            end
        end
    end

    wipe(list)
    wipe(byKey)
    wipe(byFirstName)
    for _, v in ipairs(all) do
        if not v.removed then
            v.key = ns.Key(v.name, v.surname, v.ruleset)
            list[#list + 1] = v
            byKey[v.key] = byKey[v.key] or {}
            table.insert(byKey[v.key], v)
            local first = ns.Lower(v.name) .. "@" .. v.ruleset
            byFirstName[first] = byFirstName[first] or {}
            table.insert(byFirstName[first], v)
        end
    end
    ns.Fire("LIST_CHANGED")
end

function ns.GetList()
    return list
end

-- Entrées pour ce joueur (plusieurs joueurs peuvent l'avoir signalé), ou nil.
-- Si le nom de famille est inconnu (nil), on cherche par prénom seul et la
-- 2e valeur vaut true : correspondance seulement possible.
function ns.Lookup(name, surname, ruleset)
    name = ns.Plain(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    ruleset = ruleset or ns.MyRuleset()
    local exact = byKey[ns.Key(name, surname, ruleset)]
    if exact or (surname and surname ~= "") then
        return exact, false
    end
    local partial = byFirstName[ns.Lower(name) .. "@" .. ruleset]
    if partial then
        return partial, true
    end
end

function ns.MyEntryFor(name, surname, ruleset)
    local entries, partial = ns.Lookup(name, surname, ruleset)
    if partial then
        return nil
    end
    for _, v in ipairs(entries or {}) do
        if v.mine then
            return v
        end
    end
end

function ns.AuthorText(v)
    return v.author or "?"
end

function ns.PendingCount()
    local n = 0
    for _ in pairs(ns.DB().outbox) do
        n = n + 1
    end
    return n
end

---------------------------------------------------------------------------
-- Ajout, modification, retrait (passent par la file d'envoi)
---------------------------------------------------------------------------

local function NewRef()
    local db = ns.DB()
    db.seq = db.seq + 1
    return string.format("%s:%d:%d", ns.MyFullName(), time(), db.seq), db.seq
end

local function CleanNote(note)
    note = type(note) == "string" and note or ""
    -- Pas de codes couleur ni de liens dans une note.
    note = note:gsub("|", "/"):gsub("[\r\n\t]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if #note > ns.NOTE_MAX * 4 then
        note = note:sub(1, ns.NOTE_MAX * 4)
    end
    return note
end

-- Preuves : une liste (jets du journal, captures d'écran). Un nouveau
-- signalement du même joueur ajoute ses preuves aux précédentes au lieu de
-- les remplacer (même preuve = une fois).
local function MergeEvidence(old, new)
    local merged, seen = {}, {}
    local function Add(e)
        if type(e) ~= "table" then
            return
        end
        if e.kind then
            local id = table.concat({ tostring(e.kind), tostring(e.itemID), tostring(e.at), tostring(e.player) }, ":")
            if not seen[id] then
                seen[id] = true
                merged[#merged + 1] = e
            end
        else
            for _, item in ipairs(e) do
                Add(item)
            end
        end
    end
    Add(old)
    Add(new)
    return #merged > 0 and merged or nil
end
ns.MergeEvidence = MergeEvidence

-- Preuves déjà jointes à une entrée et pas encore envoyées.
function ns.PendingEvidence(v)
    local outbox = ns.DB().outbox
    local op = v and ((v.ref and outbox[v.ref]) or (v.editRef and outbox[v.editRef]))
    return op and op.evidence or nil
end

-- Captures partagées que je retire, pas encore envoyées.
function ns.PendingRemovedShots(v)
    local op = v and v.editRef and ns.DB().outbox[v.editRef]
    return op and op.removeScreenshots or nil
end

-- player = { name, surname, ruleset, faction, class, level, guild }
function ns.AddEntry(player, category, note, evidence)
    if type(player) ~= "table" or type(player.name) ~= "string" or not ns.IsCategory(category) then
        return false
    end
    local ruleset = ns.IsRuleset(player.ruleset) and player.ruleset or ns.MyRuleset()
    local existing = ns.MyEntryFor(player.name, player.surname, ruleset)
    if existing then
        return ns.EditEntry(existing, category, note, evidence)
    end
    local ref, seq = NewRef()
    ns.DB().outbox[ref] = {
        op = "add",
        seq = seq,
        at = time(),
        author = ns.MyFullName(),
        player = {
            name = player.name,
            surname = player.surname,
            ruleset = ruleset,
            region = ns.MyRegion(),
            faction = player.faction,
            class = player.class,
            level = player.level,
            guild = player.guild,
        },
        category = category,
        note = CleanNote(note),
        evidence = MergeEvidence(nil, evidence),
    }
    ns.Rebuild()
    ns.Print(string.format(L["%s added (%s)."], ns.DisplayName(player.name, player.surname, ruleset), ns.CategoryColored(category)))
    return true
end

-- changes : depuis la fenêtre, { removeShots = { heures } } ; evidence est
-- alors la liste complète des preuves à envoyer (pas un ajout).
function ns.EditEntry(v, category, note, evidence, changes)
    if not v or not v.mine or not ns.IsCategory(category) then
        return false
    end
    local function NewEvidence(old)
        if changes then
            return MergeEvidence(nil, evidence)
        end
        return MergeEvidence(old, evidence)
    end
    local outbox = ns.DB().outbox
    note = CleanNote(note)
    if v.ref and outbox[v.ref] then
        -- Pas encore envoyé : on modifie directement l'ajout en attente.
        local op = outbox[v.ref]
        op.category = category
        op.note = note
        op.evidence = NewEvidence(op.evidence)
    elseif v.id then
        local op = v.editRef and outbox[v.editRef]
        if not op then
            local ref, seq = NewRef()
            op = { op = "edit", seq = seq, id = v.id, author = ns.MyFullName() }
            outbox[ref] = op
        end
        op.at = time()
        op.category = category
        op.note = note
        op.evidence = NewEvidence(op.evidence)
        if changes then
            local removed = changes.removeShots
            op.removeScreenshots = (type(removed) == "table" and #removed > 0) and removed or nil
        end
    else
        return false
    end
    ns.Rebuild()
    ns.Print(string.format(L["%s updated."], ns.DisplayName(v.name, v.surname, v.ruleset)))
    return true
end

function ns.RemoveEntry(v)
    if not v or not v.mine then
        return false
    end
    local outbox = ns.DB().outbox
    if v.ref and outbox[v.ref] then
        outbox[v.ref] = nil
    elseif v.id then
        if v.editRef then
            outbox[v.editRef] = nil
        end
        local ref, seq = NewRef()
        outbox[ref] = { op = "remove", seq = seq, at = time(), id = v.id, author = ns.MyFullName() }
    else
        return false
    end
    ns.Rebuild()
    ns.Print(string.format(L["%s removed from the list."], ns.DisplayName(v.name, v.surname, v.ruleset)))
    return true
end

---------------------------------------------------------------------------
-- Chargement
---------------------------------------------------------------------------

-- Retire de la file ce que le serveur a accepté ou refusé (d'après Data.lua).
local function ProcessAcks()
    local data = _G.SharedBlacklist_Data
    local refused = {}
    if type(data) ~= "table" then
        return refused
    end
    local acked = type(data.acked) == "table" and data.acked or {}
    local rejected = type(data.rejected) == "table" and data.rejected or {}
    local outbox = ns.DB().outbox
    for ref in pairs(outbox) do
        if acked[ref] then
            outbox[ref] = nil
        elseif rejected[ref] then
            refused[#refused + 1] = tostring(rejected[ref])
            outbox[ref] = nil
        end
    end
    return refused
end

-- Version 0.1.0 (schéma 1) : un « royaume » à la place du nom de famille.
-- Pour un ajout par nom, ce « royaume » était en fait le nom de famille.
local function OldSurname(realm)
    if type(realm) ~= "string" or realm == "" or realm:find("%d") then
        return nil
    end
    local myRealm = ((GetRealmName and GetRealmName()) or ""):gsub("[%s%-]", "")
    if realm == myRealm then
        return nil
    end
    return ns.SurnameOrNil(realm)
end

local function Migrate()
    local db = ns.DB()
    if db.schema >= 2 then
        return
    end
    for _, op in pairs(db.outbox) do
        if type(op) == "table" then
            local p = op.player
            if type(p) == "table" then
                if p.surname == nil then
                    p.surname = OldSurname(p.realm)
                end
                p.realm = nil
                p.ruleset = p.ruleset or ns.MyRuleset()
                p.region = p.region or ns.MyRegion()
            end
            if type(op.author) == "string" and op.author:find("-", 1, true) then
                op.author = ns.MyFullName()
            end
            if type(op.evidence) == "table" and op.evidence.kind then
                op.evidence = { op.evidence }
            end
        end
    end
    for _, run in ipairs(db.rollLog) do
        for _, drop in ipairs(type(run) == "table" and run.drops or {}) do
            for _, r in ipairs(drop.rolls or {}) do
                if r.realm then
                    r.surname = OldSurname(r.realm)
                    r.realm = nil
                end
            end
        end
    end
    db.characters = {}
    db.schema = 2
end

local refusedOnLoad = {}

ns.RegisterEvent("ADDON_LOADED", function(name)
    if name ~= ADDON_NAME then
        return
    end
    local db = ns.DB()
    if db.schema >= 2 then
        refusedOnLoad = ProcessAcks()
    end
    ns.Rebuild()
    ns.Fire("LOADED")
end)

ns.RegisterEvent("PLAYER_LOGIN", function()
    if ns.DB().schema < 2 then
        Migrate()
        refusedOnLoad = ProcessAcks()
    end
    ns.DB().characters[ns.MyFullName()] = true
    ns.Rebuild() -- règles du serveur et nom de famille connus avec certitude ici
    if #refusedOnLoad > 0 then
        ns.Print(string.format(L["%d change(s) refused by the server: %s"], #refusedOnLoad, table.concat(refusedOnLoad, ", ")))
    end
    ns.Fire("LOGIN")
end)
