-- Shared Blacklist : fenêtre principale (liste, journal des jets, réglages)
-- et icône de la minimap.

local _, ns = ...
local L = ns.L

local FRAME_WIDTH = 660
local FRAME_HEIGHT = 540
local LIST_ROW_HEIGHT = 40
local SMALL_ROW_HEIGHT = 20

local frame, scroll, child
local rows = {}
local activeTab = "list"
local expanded = {}
local searchText = ""

---------------------------------------------------------------------------
-- Lignes réutilisables
---------------------------------------------------------------------------

local function HideTooltip()
    GameTooltip:Hide()
end

local function NewRow()
    local row = CreateFrame("Frame", nil, child)
    row:EnableMouse(true)
    row:SetHyperlinksEnabled(true)
    row:SetScript("OnHyperlinkEnter", function(self, link)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        GameTooltip:Show()
    end)
    row:SetScript("OnHyperlinkLeave", HideTooltip)
    row:SetScript("OnHyperlinkClick", function(_, link, text, button)
        if SetItemRef then
            pcall(SetItemRef, link, text, button)
        end
    end)

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()

    row.btn2 = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.btn2:SetSize(80, 20)
    row.btn2:SetPoint("RIGHT", -4, 0)
    row.btn1 = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.btn1:SetSize(80, 20)
    row.btn1:SetPoint("RIGHT", row.btn2, "LEFT", -4, 0)

    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.right:SetJustifyH("RIGHT")
    row.right:SetWordWrap(false)

    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.left:SetJustifyH("LEFT")
    row.left:SetWordWrap(false)

    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    return row
end

-- buttons : nombre de boutons affichés à droite (0, 1 ou 2).
local function SetupRow(index, y, height, buttons, indent)
    local row = rows[index]
    if not row then
        row = NewRow()
        rows[index] = row
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    row:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    row:SetHeight(height)
    row:SetScript("OnMouseUp", nil)
    row.bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.04 or 0)

    local reserve = 6 + buttons * 84
    local tall = height > SMALL_ROW_HEIGHT + 4
    -- Ligne haute : texte en haut + sous-ligne ; ligne basse : centré.
    local leftPoint, rightPoint = "LEFT", "RIGHT"
    local top = 0
    if tall then
        leftPoint, rightPoint, top = "TOPLEFT", "TOPRIGHT", -5
    end
    row.right:ClearAllPoints()
    row.right:SetPoint(rightPoint, row, rightPoint, -reserve, top)
    row.right:SetText("")

    row.left:ClearAllPoints()
    row.left:SetPoint(leftPoint, row, leftPoint, 6 + (indent or 0), top)
    row.left:SetPoint(rightPoint, row.right, leftPoint, -8, 0)
    row.left:SetText("")

    row.sub:ClearAllPoints()
    row.sub:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6 + (indent or 0), 5)
    row.sub:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -reserve, 5)
    row.sub:SetText("")
    row.sub:SetShown(tall)

    row.btn1:Hide()
    row.btn2:Hide()
    row:Show()
    return row
end

local function SetButton(button, text, onClick)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    button:Show()
end

local function HideRowsFrom(index)
    for i = index, #rows do
        rows[i]:Hide()
    end
end

---------------------------------------------------------------------------
-- Onglet « Liste »
---------------------------------------------------------------------------

local function Matches(v, query)
    if query == "" then
        return true
    end
    local hay = table.concat({
        v.name or "", v.surname or "", v.note or "", v.author or "",
        ns.CategoryLabel(v.category), v.guild or "",
    }, " "):lower()
    return hay:find(query, 1, true) ~= nil
end

local function StatusText(v)
    if v.pending then
        if ns.SyncInfo() then
            return "|cffffa040" .. L["not sent yet"] .. "|r"
        end
        return "|cff999999" .. L["local"] .. "|r"
    end
    if v.disputed then
        return "|cffff8080" .. L["disputed"] .. "|r"
    end
    -- Liste commune : visible par les autres à partir de 2 joueurs, ou d'un jet détecté.
    if v.mine and (v.reporters or 1) < 2 and not v.detected then
        return "|cff999999" .. L["only you see it until a 2nd player reports them"] .. "|r"
    end
    return "|cff60d060" .. L["shared"] .. "|r"
end

local function FillList()
    local entries = {}
    local query = searchText:lower()
    for _, v in ipairs(ns.GetList()) do
        if Matches(v, query) then
            entries[#entries + 1] = v
        end
    end
    table.sort(entries, function(a, b)
        return (a.updatedAt or 0) > (b.updatedAt or 0)
    end)

    local y = 0
    for i, v in ipairs(entries) do
        local row = SetupRow(i, y, LIST_ROW_HEIGHT, v.mine and 2 or 0)
        local details = {}
        if v.level then
            details[#details + 1] = string.format(L["Level %d"], v.level)
        end
        if v.class then
            details[#details + 1] = ns.ClassName(v.class)
        end
        if v.guild and v.guild ~= "" then
            details[#details + 1] = "<" .. v.guild .. ">"
        end
        if v.faction == "Alliance" or v.faction == "Horde" then
            details[#details + 1] = v.faction == "Horde" and ("|cffff5050" .. (FACTION_HORDE or "Horde") .. "|cff999999")
                or ("|cff4fa0ff" .. (FACTION_ALLIANCE or "Alliance") .. "|cff999999")
        end
        local name = ns.ClassColored(ns.DisplayName(v.name, v.surname, v.ruleset), v.class)
        if #details > 0 then
            name = name .. "  |cff999999" .. table.concat(details, " · ") .. "|r"
        end
        row.left:SetText(name)
        row.right:SetText(ns.CategoryColored(v.category))

        local sub = {}
        if v.note and v.note ~= "" then
            sub[#sub + 1] = "|cffffffff« " .. v.note .. " »|r"
        end
        sub[#sub + 1] = "|cff999999" .. string.format(L["by %s, %s"], ns.AuthorText(v), ns.FormatDate(v.createdAt)) .. "|r"
        if v.detected then
            sub[#sub + 1] = "|cffffa040" .. L["Detected by the add-on"] .. "|r"
        elseif v.hasEvidence then
            sub[#sub + 1] = "|cff80c0ff" .. L["evidence"] .. "|r"
        end
        if (v.reporters or 1) > 1 then
            sub[#sub + 1] = "|cffff8080" .. string.format(L["reported by %d players"], v.reporters) .. "|r"
        end
        if (v.screenshots or 0) > 0 then
            sub[#sub + 1] = "|cff80c0ff" .. string.format(L["%d screenshot(s)"], v.screenshots) .. "|r"
        end
        sub[#sub + 1] = StatusText(v)
        row.sub:SetText(table.concat(sub, "  ·  "))

        if v.mine then
            SetButton(row.btn1, L["Edit"], function()
                ns.OpenEntryDialog({ name = v.name, surname = v.surname, ruleset = v.ruleset, class = v.class, level = v.level, guild = v.guild, faction = v.faction })
            end)
            SetButton(row.btn2, L["Remove"], function()
                ns.ConfirmRemove(v)
            end)
        end
        y = y + LIST_ROW_HEIGHT
    end
    HideRowsFrom(#entries + 1)

    if #ns.GetList() == 0 then
        frame.empty:SetText(L["The list is empty.\n\nTo add someone, right-click their name (portrait, group, raid or chat) and choose “Add to the blacklist”, or click “Add a player”."])
    elseif #entries == 0 then
        frame.empty:SetText(L["No match."])
    else
        frame.empty:SetText("")
    end
    child:SetHeight(math.max(y, 1))
end

---------------------------------------------------------------------------
-- Onglet « Journal des jets »
---------------------------------------------------------------------------

local function CountChoices(run)
    local needs = 0
    for _, drop in ipairs(run.drops) do
        for _, r in ipairs(drop.rolls or {}) do
            if r.choice == "NEED" and not r.self then
                needs = needs + 1
            end
        end
    end
    return needs, ns.CountAnomalies(run)
end

local function FillRolls()
    local runs = ns.GetRuns()
    local index, y = 0, 0
    local function Next(height, buttons, indent)
        index = index + 1
        local row = SetupRow(index, y, height, buttons, indent)
        y = y + height
        return row
    end

    for i, run in ipairs(runs) do
        if expanded[run.key] == nil then
            expanded[run.key] = (i == 1)
        end
        local open = expanded[run.key]
        local row = Next(SMALL_ROW_HEIGHT + 4, 0, 0)
        local live = (run == ns.CurrentRun()) and ("  |cff60d060" .. L["in progress"] .. "|r") or ""
        row.left:SetText(string.format("%s |cffffd100%s|r  |cff999999%s|r%s",
            open and "|TInterface\\Buttons\\UI-MinusButton-Up:14|t" or "|TInterface\\Buttons\\UI-PlusButton-Up:14|t",
            run.instance or "?", ns.FormatDate(run.startedAt), live))
        local needs, unusual = CountChoices(run)
        local right = string.format(L["%d item(s), %d Need by others"], #run.drops, needs)
        if unusual > 0 then
            right = right .. "  |cffffa040" .. string.format(L["%d unusual"], unusual) .. "|r"
        end
        row.right:SetText(right)
        row.bg:SetColorTexture(1, 0.82, 0, 0.08)
        row:SetScript("OnMouseUp", function()
            expanded[run.key] = not open
            ns.RefreshWindow()
        end)

        if open then
            if #run.drops == 0 then
                local empty = Next(SMALL_ROW_HEIGHT, 0, 20)
                empty.left:SetText("|cff999999" .. L["No item rolled yet."] .. "|r")
            end
            for _, drop in ipairs(run.drops) do
                local dropRow = Next(SMALL_ROW_HEIGHT, 0, 16)
                local boss = drop.boss and ("  |cff999999" .. drop.boss .. "|r") or ""
                dropRow.left:SetText((drop.item or "?") .. boss)
                if drop.hidden then
                    dropRow.right:SetText("|cffff8080" .. string.format(L["%d hidden by the game"], drop.hidden) .. "|r")
                end
                for _, roll in ipairs(drop.rolls or {}) do
                    local canReport = not roll.self and roll.choice ~= "HIDDEN"
                    local rollRow = Next(SMALL_ROW_HEIGHT, canReport and 1 or 0, 40)
                    local text = ns.ClassColored(ns.DisplayName(roll.name, roll.surname), roll.class)
                        .. "  " .. ns.ChoiceColored(roll.choice)
                    if roll.roll then
                        text = text .. "  |cffffffff" .. roll.roll .. "|r"
                    end
                    if roll.winner then
                        text = text .. "  |cffffd100" .. L["won"] .. "|r"
                    end
                    local listed = ns.Lookup(roll.name, roll.surname)
                    if listed then
                        text = text .. "  |cffff6060[" .. ns.CategoryLabel(listed[1].category) .. "]|r"
                    end
                    if roll.anomaly then
                        text = text .. "  |cffffa040" .. (ns.AnomalyText(roll.anomaly, roll.class) or "") .. "|r"
                        rollRow.bg:SetColorTexture(1, 0.55, 0.1, 0.15)
                    end
                    rollRow.left:SetText(text)
                    if canReport then
                        rollRow.btn2:ClearAllPoints()
                        rollRow.btn2:SetPoint("RIGHT", -4, 0)
                        SetButton(rollRow.btn2, roll.anomaly and ("|cffffa040" .. L["Report"] .. "|r") or L["Report"], function()
                            ns.ReportFromRoll(run, drop, roll)
                        end)
                    end
                end
            end
        end
    end
    HideRowsFrom(index + 1)

    if #runs == 0 then
        if ns.Setting("rollLog") then
            frame.empty:SetText(L["No dungeon recorded yet.\n\nIn a dungeon or raid, every Need, Greed or Pass is noted here. After the run, click “Report” next to a player to add them with the roll as evidence."])
        else
            frame.empty:SetText(L["The loot log is turned off (see the box below)."])
        end
    else
        frame.empty:SetText("")
    end
    child:SetHeight(math.max(y, 1))
end

---------------------------------------------------------------------------
-- En-tête : synchronisation
---------------------------------------------------------------------------

local function SyncText()
    local syncedAt = ns.SyncInfo()
    local lines = {}
    if syncedAt then
        lines[1] = string.format(L["Last sync: %s"], ns.FormatDate(syncedAt)) .. "  ·  " .. L["shared list"]
    else
        lines[1] = "|cffffa040" .. L["Local list only: the companion app has not synced yet, nothing is shared."] .. "|r"
    end
    local pending = ns.PendingCount()
    if pending > 0 and syncedAt then
        lines[1] = lines[1] .. "  ·  |cffffa040" .. string.format(L["%d change(s) waiting to be sent"], pending) .. "|r"
    end
    lines[2] = "|cff999999" .. L["The list only updates at login or /reload, never in real time."] .. "|r"
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------

local function MakeCheck(parent, label, getter, setter)
    local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    box:SetSize(24, 24)
    for _, key in ipairs({ "text", "Text" }) do
        if box[key] and box[key].SetText then
            box[key]:SetText("")
        end
    end
    box.label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.label:SetPoint("LEFT", box, "RIGHT", 0, 0)
    box.label:SetText(label)
    box:SetScript("OnShow", function(self)
        self:SetChecked(getter())
    end)
    box:SetScript("OnClick", function(self)
        setter(self:GetChecked() and true or false)
    end)
    return box
end

local function SelectTab(tab)
    activeTab = tab
    for name, button in pairs(frame.tabs) do
        if name == tab then
            button:LockHighlight()
        else
            button:UnlockHighlight()
        end
    end
    frame.search:SetShown(tab == "list")
    frame.addPlayer:SetShown(tab == "list")
    frame.clearLog:SetShown(tab == "rolls")
    frame.rollIntro:SetShown(tab == "rolls")
    scroll:SetVerticalScroll(0)
    ns.RefreshWindow()
end

local function Build()
    frame = CreateFrame("Frame", "SharedBlacklistFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    ns.ApplyBackdrop(frame)
    tinsert(UISpecialFrames, frame:GetName())

    CreateFrame("Button", nil, frame, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -4, -4)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -18)
    title:SetText("Shared Blacklist")

    frame.sync = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.sync:SetPoint("TOPLEFT", 22, -44)
    frame.sync:SetPoint("RIGHT", -22, 0)
    frame.sync:SetJustifyH("LEFT")
    frame.sync:SetSpacing(2)

    frame.tabs = {}
    local listTab = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    listTab:SetSize(150, 24)
    listTab:SetPoint("TOPLEFT", 20, -78)
    listTab:SetScript("OnClick", function()
        SelectTab("list")
    end)
    frame.tabs.list = listTab

    local rollTab = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    rollTab:SetSize(150, 24)
    rollTab:SetPoint("LEFT", listTab, "RIGHT", 6, 0)
    rollTab:SetText(L["Loot log"])
    rollTab:SetScript("OnClick", function()
        SelectTab("rolls")
    end)
    frame.tabs.rolls = rollTab

    frame.addPlayer = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.addPlayer:SetSize(130, 22)
    frame.addPlayer:SetPoint("TOPRIGHT", -24, -79)
    frame.addPlayer:SetText(L["Add a player"])
    frame.addPlayer:SetScript("OnClick", function()
        ns.OpenEntryDialog(nil)
    end)

    frame.search = CreateFrame("EditBox", "SharedBlacklistSearch", frame, "SearchBoxTemplate")
    frame.search:SetSize(160, 20)
    frame.search:SetPoint("RIGHT", frame.addPlayer, "LEFT", -12, 0)
    frame.search:HookScript("OnTextChanged", function(self)
        searchText = self:GetText() or ""
        ns.RefreshWindow()
    end)

    frame.clearLog = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.clearLog:SetSize(130, 22)
    frame.clearLog:SetPoint("TOPRIGHT", -24, -79)
    frame.clearLog:SetText(L["Clear the log"])
    frame.clearLog:SetScript("OnClick", function()
        StaticPopup_Show("SHAREDBLACKLIST_CLEAR_LOG")
    end)

    frame.rollIntro = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.rollIntro:SetPoint("TOPLEFT", 24, -108)
    frame.rollIntro:SetText(L["Who chose what in your last 20 dungeons. Click a dungeon to open or close it."])

    local listBg = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    listBg:SetPoint("TOPLEFT", 18, -124)
    listBg:SetPoint("BOTTOMRIGHT", -18, 70)
    if listBg.SetBackdrop then
        listBg:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        listBg:SetBackdropColor(0, 0, 0, 0.5)
        listBg:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    end

    scroll = CreateFrame("ScrollFrame", "SharedBlacklistScroll", listBg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)
    child = CreateFrame("Frame", nil, scroll)
    child:SetSize(FRAME_WIDTH - 36 - 34, 1)
    scroll:SetScrollChild(child)
    scroll:SetScript("OnSizeChanged", function(self, width)
        child:SetWidth(width)
    end)

    frame.empty = listBg:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    frame.empty:SetPoint("TOPLEFT", 30, -40)
    frame.empty:SetPoint("RIGHT", -30, 0)
    frame.empty:SetJustifyH("CENTER")
    frame.empty:SetSpacing(3)

    -- Réglages
    local settings = {
        { "alert", L["Alert when in my group"] },
        { "sound", L["Sound"] },
        { "tooltip", L["Tooltip line"] },
        { "markers", L["Mark group frames"] },
        { "rollLog", L["Loot log"] },
        { "detect", L["Report unusual rolls"] },
    }
    local previous
    for i, s in ipairs(settings) do
        local key = s[1]
        local box = MakeCheck(frame, s[2], function()
            return ns.Setting(key)
        end, function(value)
            ns.DB().settings[key] = value
            ns.RefreshWindow()
            ns.Fire("SETTING_CHANGED", key)
        end)
        if i == 1 then
            box:SetPoint("BOTTOMLEFT", 20, 40)
        elseif i == 5 then
            box:SetPoint("BOTTOMLEFT", 20, 16)
        else
            box:SetPoint("LEFT", previous.label, "RIGHT", 14, 0)
        end
        previous = box
    end
    local minimapBox = MakeCheck(frame, L["Minimap icon"], function()
        return not ns.DB().minimap.hide
    end, function(value)
        ns.DB().minimap.hide = not value
        ns.UpdateMinimapButton()
    end)
    minimapBox:SetPoint("LEFT", previous.label, "RIGHT", 14, 0)

    frame:SetScript("OnShow", function()
        ns.RefreshWindow()
    end)
    frame:Hide()
end

StaticPopupDialogs["SHAREDBLACKLIST_CLEAR_LOG"] = {
    text = L["Clear the whole loot log?"],
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function()
        ns.ClearRollLog()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function ns.RefreshWindow()
    if not frame or not frame:IsShown() then
        return
    end
    frame.sync:SetText(SyncText())
    frame.tabs.list:SetText(string.format(L["Blacklist (%d)"], #ns.GetList()))
    if activeTab == "list" then
        FillList()
    else
        FillRolls()
    end
end

function ns.OpenWindow(tab)
    if not frame then
        Build()
    end
    frame:Show()
    frame:Raise()
    SelectTab(tab or activeTab)
end

-- Ouvre la liste filtrée sur un joueur (clic sur le repère d'un portrait).
function ns.ShowPlayer(v)
    ns.OpenWindow("list")
    local text = v.name or ""
    if v.surname and v.surname ~= "" then
        text = text .. " " .. v.surname
    end
    searchText = text
    frame.search:SetText(text)
    ns.RefreshWindow()
end

function ns.ToggleWindow(tab)
    if frame and frame:IsShown() and (not tab or tab == activeTab) then
        frame:Hide()
    else
        ns.OpenWindow(tab)
    end
end

ns.Listen("LIST_CHANGED", ns.RefreshWindow)
ns.Listen("ROLLS_CHANGED", ns.RefreshWindow)

---------------------------------------------------------------------------
-- Icône de la minimap
---------------------------------------------------------------------------

local MINIMAP_ICON = "Interface\\Icons\\INV_Misc_Note_01"
local minimapButton

local function PlaceMinimapButton()
    if not minimapButton then
        return
    end
    local angle = math.rad(ns.DB().minimap.angle)
    local radius = (Minimap:GetWidth() / 2) + 5
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function CreateMinimapButton()
    if minimapButton or not Minimap then
        return
    end
    local button = CreateFrame("Button", "SharedBlacklistMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(MINIMAP_ICON)
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 6, -5)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if button.CreateMaskTexture and icon.AddMaskTexture then
        local mask = button:CreateMaskTexture()
        local ok = mask and pcall(mask.SetTexture, mask, "Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        if ok then
            mask:SetAllPoints(icon)
            icon:AddMaskTexture(mask)
        end
    end

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnClick", function(_, mouseButton)
        ns.ToggleWindow(mouseButton == "RightButton" and "rolls" or "list")
    end)
    button:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            ns.DB().minimap.angle = math.deg(math.atan2(py / scale - my, px / scale - mx))
            PlaceMinimapButton()
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        self:UnlockHighlight()
        self:SetScript("OnUpdate", nil)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Shared Blacklist")
        local syncedAt = ns.SyncInfo()
        GameTooltip:AddLine(string.format(L["%d player(s) in the list"], #ns.GetList()), 1, 1, 1)
        GameTooltip:AddLine(syncedAt and string.format(L["Last sync: %s"], ns.FormatDate(syncedAt)) or L["Never synced (local list)"], 0.7, 0.7, 0.7)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Left-click: the list"], 0.6, 0.8, 1)
        GameTooltip:AddLine(L["Right-click: the loot log"], 0.6, 0.8, 1)
        GameTooltip:AddLine(L["Drag: move this icon"], 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", HideTooltip)

    minimapButton = button
    PlaceMinimapButton()
end

function ns.UpdateMinimapButton()
    CreateMinimapButton()
    if minimapButton then
        minimapButton:SetShown(not ns.DB().minimap.hide)
    end
end

ns.Listen("LOGIN", ns.UpdateMinimapButton)
