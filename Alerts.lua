-- Shared Blacklist : alerte quand un joueur de la liste est dans le groupe
-- ou le raid, et ligne dans l'infobulle des joueurs de la liste.
-- L'add-on prévient seulement : il n'expulse personne et n'écrit rien dans
-- le chat à la place du joueur.

local _, ns = ...
local L = ns.L
local P = ns.Plain

local alerted = {}        -- clé du joueur -> true, pour le groupe en cours
local hiddenNoticeShown = false

---------------------------------------------------------------------------
-- Fenêtre d'alerte (reste affichée jusqu'au clic sur OK)
---------------------------------------------------------------------------

local popup

local function BuildPopup()
    local f = CreateFrame("Frame", "SharedBlacklistAlert", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(460, 140)
    f:SetPoint("TOP", 0, -140)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ns.ApplyBackdrop(f)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", 20, -18)

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -2)
    f.title:SetPoint("RIGHT", -20, 0)
    f.title:SetJustifyH("LEFT")
    f.title:SetText(L["Blacklisted player in your group"])

    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -8)
    f.text:SetWidth(420)
    f.text:SetJustifyH("LEFT")
    f.text:SetSpacing(3)

    f.ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.ok:SetSize(100, 24)
    f.ok:SetPoint("BOTTOM", 0, 16)
    f.ok:SetText(OKAY or "OK")
    f.ok:SetScript("OnClick", function()
        f.lines = nil
        f:Hide()
    end)

    f:Hide()
    popup = f
end

local function EntryLine(info, v, partial)
    local who = ns.ClassColored(ns.DisplayName(info.name, info.surname), info.class or v.class)
    if partial then
        -- Nom de famille illisible : seul le prénom correspond.
        who = who .. " |cffffd100(" .. string.format(L["same first name as %s?"], ns.DisplayName(v.name, v.surname, v.ruleset)) .. ")|r"
    end
    local line = string.format("%s — %s", who, ns.CategoryColored(v.category))
    if v.note and v.note ~= "" then
        line = line .. " — |cffffffff« " .. v.note .. " »|r"
    end
    return line .. " |cff999999(" .. string.format(L["by %s, %s"], ns.AuthorText(v), ns.FormatDate(v.createdAt)) .. ")|r"
end

local function ShowPopup(lines)
    if not popup then
        BuildPopup()
    end
    popup.lines = popup.lines or {}
    for _, line in ipairs(lines) do
        table.insert(popup.lines, line)
    end
    popup.text:SetText(table.concat(popup.lines, "\n"))
    popup:SetHeight(math.max(140, popup.text:GetStringHeight() + 120))
    popup:Show()
    popup:Raise()
end

-- found = { { info = joueur, entries = { ... } }, ... }
function ns.ShowAlert(found)
    local lines = {}
    for _, item in ipairs(found) do
        for _, v in ipairs(item.entries) do
            lines[#lines + 1] = EntryLine(item.info, v, item.partial)
        end
    end
    if #lines == 0 then
        return
    end

    ShowPopup(lines)
    for _, line in ipairs(lines) do
        ns.Print("|cffff4040" .. L["In your group:"] .. "|r " .. line)
    end

    local first = found[1]
    if RaidNotice_AddMessage and RaidWarningFrame then
        local text = string.format(L["Shared Blacklist: %s is in your group (%s)"],
            ns.DisplayName(first.info.name, first.info.surname), ns.CategoryLabel(first.entries[1].category))
        pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.3, b = 0.1 })
    end
    if ns.Setting("sound") and PlaySound and SOUNDKIT then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING or 8959, "Master")
    end
end

---------------------------------------------------------------------------
-- Surveillance du groupe
---------------------------------------------------------------------------

local function GroupUnits()
    local units = {}
    if IsInRaid() then
        local count = tonumber(P(GetNumGroupMembers())) or 0
        for i = 1, math.min(count, 40) do
            units[#units + 1] = "raid" .. i
        end
    elseif IsInGroup() then
        for i = 1, 4 do
            units[#units + 1] = "party" .. i
        end
    end
    return units
end

local function NameIsHidden(unit)
    local okExists, exists = pcall(UnitExists, unit)
    if not okExists or not P(exists) then
        return false
    end
    local ok, name = pcall(UnitName, unit)
    return ok and ns.IsSecret(name)
end

-- Joueurs du groupe présents dans la liste. hidden = nombre de membres dont
-- le jeu cache le nom (valeur secrète).
local function MatchGroup()
    local found, hidden = {}, 0
    for _, unit in ipairs(GroupUnits()) do
        local info = ns.PlayerFromUnit(unit)
        if info then
            local entries, partial = ns.Lookup(info.name, info.surname, info.ruleset)
            if entries then
                found[#found + 1] = { info = info, entries = entries, partial = partial, key = ns.Key(info.name, info.surname, info.ruleset) }
            end
        elseif NameIsHidden(unit) then
            hidden = hidden + 1
        end
    end
    return found, hidden
end

local function Scan()
    if not IsInGroup() then
        wipe(alerted)
        return
    end
    if not ns.Setting("alert") then
        return
    end
    local found, hidden = MatchGroup()
    local fresh = {}
    for _, item in ipairs(found) do
        if not alerted[item.key] then
            alerted[item.key] = true
            fresh[#fresh + 1] = item
        end
    end
    if #fresh > 0 then
        ns.ShowAlert(fresh)
    end
    if hidden > 0 and not hiddenNoticeShown then
        hiddenNoticeShown = true
        ns.Print(string.format(L["The game hides the name of %d group member(s) here: they cannot be checked until you leave the instance."], hidden))
    end
end

local scanPending = false
local function ScheduleScan()
    if scanPending then
        return
    end
    scanPending = true
    C_Timer.After(1, function()
        scanPending = false
        Scan()
    end)
end

ns.RegisterEvent("GROUP_ROSTER_UPDATE", ScheduleScan)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    hiddenNoticeShown = false
    C_Timer.After(3, Scan)
end)

-- Un joueur qu'on vient d'ajouter alors qu'il est dans le groupe : pas
-- d'alerte à son sujet (on le sait déjà).
ns.Listen("LIST_CHANGED", function()
    if not IsInGroup() then
        return
    end
    local found = MatchGroup()
    for _, item in ipairs(found) do
        alerted[item.key] = true
    end
end)

-- Pour /sbl test : montre une alerte factice.
function ns.TestAlert()
    ns.ShowAlert({ {
        info = { name = "Harald", surname = "Exemple", class = "PALADIN" },
        entries = { {
            category = "NINJA",
            note = L["Need on Linen Cloth"],
            author = ns.MyFullName(),
            createdAt = time(),
        } },
    } })
end

---------------------------------------------------------------------------
-- Infobulle
---------------------------------------------------------------------------

local function OnUnitTooltip(tooltip)
    if not ns.Setting("tooltip") or not tooltip or not tooltip.GetUnit then
        return
    end
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    unit = ok and P(unit) or nil
    if not unit then
        return
    end
    local info = ns.PlayerFromUnit(unit)
    if not info then
        return
    end
    local entries, partial = ns.Lookup(info.name, info.surname, info.ruleset)
    if not entries then
        return
    end
    for _, v in ipairs(entries) do
        local who = partial and (" " .. ns.DisplayName(v.name, v.surname, v.ruleset) .. " ?") or ""
        tooltip:AddLine(string.format("%s : %s |cff999999(%s)|r%s", ns.PREFIX, ns.CategoryColored(v.category), ns.AuthorText(v), who))
        if v.note and v.note ~= "" then
            tooltip:AddLine("« " .. v.note .. " »", 1, 1, 1, true)
        end
    end
    tooltip:Show()
end

ns.Listen("LOADED", function()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
            local ok, err = pcall(OnUnitTooltip, tooltip)
            if not ok then
                geterrorhandler()(err)
            end
        end)
        ns.tooltipHooked = true
    elseif GameTooltip and GameTooltip.HookScript then
        ns.tooltipHooked = pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", OnUnitTooltip)
    end
end)
