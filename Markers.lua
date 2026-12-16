-- Shared Blacklist : repère sur les cadres du groupe et du raid (portraits)
-- des joueurs de la liste : un contour rouge qui pulse et une icône d'alerte.
-- Survol de l'icône : le signalement ; clic : la fiche dans la fenêtre.
-- Le repère est un simple cadre posé par-dessus : il ne change rien aux
-- cadres du jeu, et le reste du cadre se clique comme avant (cibler, menu).

local _, ns = ...
local L = ns.L
local P = ns.Plain

local ICON = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"

local markers = setmetatable({}, { __mode = "k" }) -- cadre du jeu -> repère
local seen = setmetatable({}, { __mode = "k" })    -- cadres de groupe rencontrés

---------------------------------------------------------------------------
-- Le repère
---------------------------------------------------------------------------

local function Edge(parent, a1, a2, width, height)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(1, 0.15, 0.1, 0.95)
    t:SetPoint(a1)
    t:SetPoint(a2)
    if width then
        t:SetWidth(width)
    else
        t:SetHeight(height)
    end
    return t
end

local function ShowTooltip(icon)
    local m = icon:GetParent()
    if not m.entries then
        return
    end
    GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.PREFIX)
    for _, v in ipairs(m.entries) do
        local who = ns.ClassColored(ns.DisplayName(v.name, v.surname, v.ruleset), v.class)
        if m.partial then
            who = who .. " ?"
        end
        GameTooltip:AddLine(string.format("%s — %s", who, ns.CategoryColored(v.category)))
        if v.note and v.note ~= "" then
            GameTooltip:AddLine("« " .. v.note .. " »", 1, 1, 1, true)
        end
        GameTooltip:AddLine(string.format(L["by %s, %s"], ns.AuthorText(v), ns.FormatDate(v.createdAt)), 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine(L["Click to open their record."], 0.4, 0.8, 1)
    GameTooltip:Show()
end

local function CreateMarker(unitFrame)
    local m = CreateFrame("Frame", nil, unitFrame)
    m:SetAllPoints(unitFrame)
    m:SetFrameLevel((tonumber(P(unitFrame:GetFrameLevel())) or 1) + 8)
    m:EnableMouse(false)

    -- Contour qui pulse : sur un cadre à part pour que l'icône reste nette.
    m.glow = CreateFrame("Frame", nil, m)
    m.glow:SetAllPoints(m)
    Edge(m.glow, "TOPLEFT", "TOPRIGHT", nil, 2)
    Edge(m.glow, "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
    Edge(m.glow, "TOPLEFT", "BOTTOMLEFT", 2, nil)
    Edge(m.glow, "TOPRIGHT", "BOTTOMRIGHT", 2, nil)
    local pulse = m.glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.3)
    fade:SetDuration(0.8)
    m.pulse = pulse

    local icon = CreateFrame("Button", nil, m)
    local height = tonumber(P(unitFrame:GetHeight())) or 40
    local size = math.max(14, math.min(22, math.floor(height * 0.45)))
    icon:SetSize(size, size)
    local portrait = unitFrame.Portrait
    if type(portrait) == "table" and portrait.GetObjectType then
        -- Cadres de groupe classiques : sur le bas du portrait.
        icon:SetPoint("CENTER", portrait, "BOTTOMLEFT", 4, 4)
    else
        -- Cadres de raid (et de groupe façon raid) : coin haut droit.
        icon:SetPoint("TOPRIGHT", m, "TOPRIGHT", -2, -2)
    end
    local tex = icon:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(icon)
    tex:SetTexture(ICON)
    icon:SetHighlightTexture(ICON, "ADD")
    icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    icon:SetScript("OnEnter", ShowTooltip)
    icon:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    icon:SetScript("OnClick", function(self)
        local entries = self:GetParent().entries
        if entries and entries[1] then
            GameTooltip:Hide()
            ns.ShowPlayer(entries[1])
        end
    end)
    m.icon = icon

    m:SetScript("OnShow", function(self)
        self.pulse:Play()
    end)
    m:SetScript("OnHide", function(self)
        self.pulse:Stop()
    end)
    m:Hide()
    return m
end

---------------------------------------------------------------------------
-- Les cadres du jeu
---------------------------------------------------------------------------

-- Unité d'un cadre de groupe ou de raid (pas les familiers ni les barres
-- d'info des noms au-dessus des têtes).
local function GroupUnit(unitFrame)
    local unit = P(unitFrame.unit)
    if type(unit) ~= "string" then
        return nil
    end
    if unit:match("^party%d$") or unit:match("^raid%d+$") then
        return unit
    end
end

local function UpdateFrame(unitFrame)
    if type(unitFrame) ~= "table" then
        return
    end
    if unitFrame.IsForbidden and P(unitFrame:IsForbidden()) then
        return
    end
    local unit = GroupUnit(unitFrame)
    local entries, partial
    if unit and ns.Setting("markers") then
        seen[unitFrame] = true
        local info = ns.PlayerFromUnit(unit)
        if info then
            entries, partial = ns.Lookup(info.name, info.surname, info.ruleset)
        end
    end

    local m = markers[unitFrame]
    if not entries then
        if m then
            m.entries = nil
            m:Hide()
        end
        return
    end
    if not m then
        local ok, created = pcall(CreateMarker, unitFrame)
        if not ok then
            geterrorhandler()(created)
            return
        end
        m = created
        markers[unitFrame] = m
    end
    m.entries, m.partial = entries, partial
    m:Show()
end
ns.UpdateMarkerFrame = UpdateFrame

-- Tous les cadres de groupe et de raid du jeu, plus ceux déjà rencontrés.
local function GroupFrames()
    local frames = {}
    local function Add(f)
        if type(f) == "table" then
            frames[f] = true
        end
    end
    if PartyFrame then
        for i = 1, 4 do
            Add(PartyFrame["MemberFrame" .. i])
        end
    end
    for i = 1, 5 do
        Add(_G["CompactPartyFrameMember" .. i])
    end
    for i = 1, 40 do
        Add(_G["CompactRaidFrame" .. i])
    end
    for g = 1, 8 do
        for i = 1, 5 do
            Add(_G["CompactRaidGroup" .. g .. "Member" .. i])
        end
    end
    for f in pairs(seen) do
        Add(f)
    end
    return frames
end

function ns.UpdateMarkers()
    for f in pairs(GroupFrames()) do
        UpdateFrame(f)
    end
    -- Cadres qui ne sont plus de groupe (ex. sortie du raid).
    for f, m in pairs(markers) do
        if m:IsShown() and not GroupUnit(f) then
            m.entries = nil
            m:Hide()
        end
    end
end

-- Pour /sbl probe : cadres trouvés, cadres avec une unité de groupe, repères affichés.
function ns.MarkerStats()
    local total, withUnit, shown = 0, 0, 0
    for f in pairs(GroupFrames()) do
        total = total + 1
        if GroupUnit(f) then
            withUnit = withUnit + 1
        end
    end
    for _, m in pairs(markers) do
        if m:IsShown() then
            shown = shown + 1
        end
    end
    return string.format("%d found, %d with a group unit, %d marked (PartyFrame %s, raid hook %s)",
        total, withUnit, shown, PartyFrame and "yes" or "no", CompactUnitFrame_UpdateAll and "yes" or "no")
end

local pending = false
local function ScheduleUpdate(delay)
    if pending then
        return
    end
    pending = true
    C_Timer.After(delay or 0.5, function()
        pending = false
        ns.UpdateMarkers()
    end)
end

-- Les cadres de raid changent d'unité sans prévenir : on suit leurs mises à jour.
if hooksecurefunc then
    if CompactUnitFrame_UpdateAll then
        hooksecurefunc("CompactUnitFrame_UpdateAll", function(f)
            if type(f) == "table" and GroupUnit(f) then
                UpdateFrame(f)
            end
        end)
    end
    if PartyFrame and PartyFrame.UpdatePartyFrames then
        hooksecurefunc(PartyFrame, "UpdatePartyFrames", function()
            ScheduleUpdate(0.2)
        end)
    end
end

ns.RegisterEvent("GROUP_ROSTER_UPDATE", function()
    ScheduleUpdate(0.5)
end)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    ScheduleUpdate(2)
end)
ns.RegisterEvent("UNIT_NAME_UPDATE", function()
    ScheduleUpdate(0.5)
end)
ns.Listen("LIST_CHANGED", function()
    ScheduleUpdate(0.1)
end)
ns.Listen("SETTING_CHANGED", function(key)
    if key == "markers" then
        ns.UpdateMarkers()
    end
end)
