-- Shared Blacklist : fenêtre d'ajout et de modification d'une entrée.
--
-- Trois façons d'y arriver :
--   * clic droit sur un joueur (nom, classe, faction déjà connus) ;
--   * bouton « Ajouter un joueur » de la fenêtre principale ou /sbl add :
--     on tape le prénom et le nom de famille ;
--   * bouton « Signaler » du journal des jets (preuve jointe).
-- Catégorie obligatoire, note courte facultative, faction et règles du
-- serveur, captures d'écran (prises par le jeu, envoyées par l'application).

local _, ns = ...
local L = ns.L

local dialog
local WIDTH = 440
local SCREENSHOT_MAX_AGE = 2 * 60 * 60   -- « dernière capture » : 2 h au plus
local MAX_SHOTS = 8                       -- captures par signalement
local SHOT_ROW = 22

---------------------------------------------------------------------------
-- Captures d'écran : le jeu les enregistre dans le dossier Screenshots ;
-- on garde seulement leur heure. L'application compagnon retrouve le
-- fichier à partir de cette heure et l'envoie avec le signalement.
---------------------------------------------------------------------------

local lastScreenshotAt
local waitingForScreenshot = false

-- La dernière capture est gardée dans les SavedVariables : elle reste
-- proposée après un /reload.
local function RememberScreenshot(at)
    if type(at) == "number" and (not lastScreenshotAt or at > lastScreenshotAt) then
        lastScreenshotAt = at
        ns.DB().lastScreenshotAt = at
    end
end

ns.Listen("LOGIN", function()
    local db = ns.DB()
    RememberScreenshot(db.lastScreenshotAt)
    -- Captures des signalements pas encore envoyés (versions sans mémoire).
    for _, op in pairs(db.outbox) do
        local evidence = type(op) == "table" and op.evidence
        if type(evidence) == "table" then
            for _, e in ipairs(evidence.kind and { evidence } or evidence) do
                if type(e) == "table" and e.kind == "screenshot" then
                    RememberScreenshot(e.at)
                end
            end
        end
    end
end)

ns.RegisterEvent("SCREENSHOT_SUCCEEDED", function()
    RememberScreenshot(time())
    if waitingForScreenshot and dialog then
        waitingForScreenshot = false
        dialog:Show()
        ns.AttachScreenshot(lastScreenshotAt)
    end
end)

ns.RegisterEvent("SCREENSHOT_FAILED", function()
    if waitingForScreenshot and dialog then
        waitingForScreenshot = false
        dialog:Show()
        ns.Print(L["The screenshot failed."])
    end
end)

---------------------------------------------------------------------------
-- Boutons radio
---------------------------------------------------------------------------

local function MakeRadioGroup(parent, anchor, values, labelOf, columns, columnWidth)
    local group = { boxes = {} }
    for i, value in ipairs(values) do
        local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
        box:SetSize(22, 22)
        local column = (i - 1) % columns
        local row = math.floor((i - 1) / columns)
        box:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", column * columnWidth, -2 - row * 22)
        for _, key in ipairs({ "text", "Text" }) do
            if box[key] and box[key].SetText then
                box[key]:SetText("")
            end
        end
        box.label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.label:SetPoint("LEFT", box, "RIGHT", 1, 0)
        box.label:SetText(labelOf(value))
        box.value = value
        box:SetScript("OnClick", function()
            group:Set(value)
            if group.onChange then
                group.onChange(value)
            end
        end)
        group.boxes[i] = box
    end
    function group:Set(value)
        self.value = value
        for _, box in ipairs(self.boxes) do
            box:SetChecked(box.value == value)
        end
    end
    function group:SetEnabled(enabled)
        for _, box in ipairs(self.boxes) do
            box:SetEnabled(enabled)
            box.label:SetAlpha(enabled and 1 or 0.5)
        end
    end
    return group
end

local function FactionLabel(faction)
    if faction == "Horde" then
        return "|cffff5050" .. (FACTION_HORDE or "Horde") .. "|r"
    end
    return "|cff4fa0ff" .. (FACTION_ALLIANCE or "Alliance") .. "|r"
end

---------------------------------------------------------------------------
-- État
---------------------------------------------------------------------------

local function SetError(text)
    dialog.error:SetText(text and ("|cffff4040" .. text .. "|r") or "")
end

local function UpdateSaveButton()
    dialog.save:SetEnabled(dialog.category.value ~= nil)
end

local function UpdateCounter()
    local text = dialog.note:GetText() or ""
    local count = (strlenutf8 and strlenutf8(text)) or #text
    dialog.counter:SetText(string.format("%d / %d", count, ns.NOTE_MAX))
end

-- Captures de la fenêtre : celles déjà partagées (sauf celles qu'on retire),
-- puis celles pas encore envoyées.
local function ShotList()
    local removed = {}
    for _, at in ipairs(dialog.removedShots) do
        removed[at] = true
    end
    local shots = {}
    for _, at in ipairs(dialog.sharedShots) do
        if not removed[at] then
            shots[#shots + 1] = { at = at, shared = true }
        end
    end
    for _, e in ipairs(dialog.evidence or {}) do
        if e.kind == "screenshot" then
            shots[#shots + 1] = { at = e.at, evidence = e }
        end
    end
    return shots
end

local UpdateEvidence

local function RemoveShot(shot)
    if shot.shared then
        table.insert(dialog.removedShots, shot.at)
    else
        local kept = {}
        for _, e in ipairs(dialog.evidence or {}) do
            if e ~= shot.evidence then
                kept[#kept + 1] = e
            end
        end
        dialog.evidence = #kept > 0 and kept or nil
    end
    UpdateEvidence()
end

local function ShotRow(i)
    local row = dialog.shotRows[i]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, dialog)
    row:SetSize(WIDTH - 52, SHOT_ROW - 2)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 0, 0)
    row.text:SetJustifyH("LEFT")
    row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.remove:SetSize(80, 18)
    row.remove:SetPoint("RIGHT", 0, 0)
    row.remove:SetText(L["Remove"])
    row.remove:SetScript("OnClick", function(self)
        local shot = self:GetParent().shot
        if shot then
            RemoveShot(shot)
        end
    end)
    dialog.shotRows[i] = row
    return row
end

UpdateEvidence = function()
    -- Les preuves du journal des jets en texte, les captures une par ligne.
    local others = {}
    for _, e in ipairs(dialog.evidence or {}) do
        if e.kind ~= "screenshot" then
            others[#others + 1] = e
        end
    end
    local text = ns.EvidenceText(others)
    dialog.evidenceText:SetText(text)
    local textHeight = text ~= "" and (dialog.evidenceText:GetStringHeight() + 6) or 0

    local shots = ShotList()
    local y = -10 - textHeight
    local attached = false
    for i, shot in ipairs(shots) do
        local row = ShotRow(i)
        row.shot = shot
        local status = shot.shared and ("|cff60d060" .. L["already shared"] .. "|r")
            or ("|cffffa040" .. L["to send"] .. "|r")
        row.text:SetText(string.format(L["Screenshot taken at %s"], ns.FormatDate(shot.at)) .. "  ·  " .. status)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", dialog.takeShot, "BOTTOMLEFT", 0, y)
        row:Show()
        y = y - SHOT_ROW
        if shot.at == lastScreenshotAt then
            attached = true
        end
    end
    for i = #shots + 1, #dialog.shotRows do
        dialog.shotRows[i].shot = nil
        dialog.shotRows[i]:Hide()
    end

    local full = #shots >= MAX_SHOTS
    local recent = lastScreenshotAt and (time() - lastScreenshotAt) < SCREENSHOT_MAX_AGE
    dialog.takeShot:SetEnabled(not full)
    dialog.attachLast:SetEnabled(recent and not attached and not full)
    dialog.attachLast:SetText(recent and string.format(L["Attach my last screenshot (%s)"], date("%H:%M", lastScreenshotAt))
        or L["No recent screenshot"])
    dialog:SetHeight(468 + textHeight + #shots * SHOT_ROW)
end

function ns.AttachScreenshot(at)
    if not dialog or not dialog:IsShown() then
        return
    end
    -- Une capture partagée qu'on venait de retirer : on la garde, tout simplement.
    for i, removed in ipairs(dialog.removedShots) do
        if removed == at then
            table.remove(dialog.removedShots, i)
            UpdateEvidence()
            return
        end
    end
    if #ShotList() >= MAX_SHOTS then
        return
    end
    dialog.evidence = ns.MergeEvidence(dialog.evidence, { kind = "screenshot", at = at })
    UpdateEvidence()
end

-- Lit le prénom et le nom tapés. Un seul champ « Harald Köttgrotta » marche aussi.
local function TypedPlayer()
    local name, surname = ns.ParseName(dialog.nameBox:GetText())
    local typedSurname = dialog.surnameBox:GetText() or ""
    if typedSurname:match("%S") then
        local s = ns.ParseName(typedSurname)
        if not s then
            return nil, L["The last name must be a single word of letters."]
        end
        surname = s
    end
    if not name then
        return nil, L["Type a valid first name (letters only)."]
    end
    return { name = name, surname = surname }
end

local function Save()
    local category = dialog.category.value
    if not category then
        SetError(L["Choose a category."])
        return
    end
    local note = dialog.note:GetText()
    if dialog.entry then
        ns.EditEntry(dialog.entry, category, note, dialog.evidence, { removeShots = dialog.removedShots })
        dialog:Hide()
        return
    end

    local player = dialog.player
    if dialog.typingName then
        local typed, err = TypedPlayer()
        if not typed then
            SetError(err)
            return
        end
        local myName, mySurname = ns.UnitNames("player")
        if typed.name == myName and (typed.surname or "") == (mySurname or "") then
            SetError(L["You cannot add yourself."])
            return
        end
        -- Joueur venu du clic droit : on garde sa classe, son niveau et sa guilde.
        if player then
            typed.class, typed.level, typed.guild = player.class, player.level, player.guild
        end
        player = typed
    end
    player.faction = dialog.faction.value
    player.ruleset = dialog.ruleset.value
    ns.AddEntry(player, category, note, dialog.evidence)
    dialog:Hide()
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------

local function Label(parent, text, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    fs:SetText(text)
    return fs
end

local function Build()
    local f = CreateFrame("Frame", "SharedBlacklistDialog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(WIDTH, 468)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ns.ApplyBackdrop(f)
    tinsert(UISpecialFrames, f:GetName())
    dialog = f

    CreateFrame("Button", nil, f, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -4, -4)

    f.title = Label(f, "", "GameFontNormalLarge")
    f.title:SetPoint("TOP", 0, -20)

    -- Joueur connu : son nom. Ajout par nom : deux champs.
    f.playerText = Label(f, "", "GameFontHighlightLarge")
    f.playerText:SetPoint("TOP", 0, -46)

    f.nameLabel = Label(f, L["First name"])
    f.nameLabel:SetPoint("TOPLEFT", 26, -50)
    f.nameBox = CreateFrame("EditBox", "SharedBlacklistDialogName", f, "InputBoxTemplate")
    f.nameBox:SetSize(130, 22)
    f.nameBox:SetPoint("LEFT", f.nameLabel, "RIGHT", 10, 0)
    f.nameBox:SetAutoFocus(false)
    f.nameBox:SetMaxLetters(40)
    f.surnameLabel = Label(f, L["Last name"])
    f.surnameLabel:SetPoint("LEFT", f.nameBox, "RIGHT", 14, 0)
    f.surnameBox = CreateFrame("EditBox", "SharedBlacklistDialogSurname", f, "InputBoxTemplate")
    f.surnameBox:SetSize(130, 22)
    f.surnameBox:SetPoint("LEFT", f.surnameLabel, "RIGHT", 10, 0)
    f.surnameBox:SetAutoFocus(false)
    f.surnameBox:SetMaxLetters(40)
    f.nameBox:SetScript("OnTabPressed", function()
        f.surnameBox:SetFocus()
    end)
    f.surnameBox:SetScript("OnTabPressed", function()
        f.note:SetFocus()
    end)

    f.details = Label(f, "", "GameFontDisableSmall")
    f.details:SetPoint("TOP", 0, -76)

    local factionLabel = Label(f, L["Faction"])
    factionLabel:SetPoint("TOPLEFT", 26, -96)
    f.faction = MakeRadioGroup(f, factionLabel, { "Alliance", "Horde" }, FactionLabel, 2, 130)

    local rulesetLabel = Label(f, L["Server type"])
    rulesetLabel:SetPoint("TOPLEFT", factionLabel, "BOTTOMLEFT", 0, -30)
    f.ruleset = MakeRadioGroup(f, rulesetLabel, ns.RULESETS, ns.RulesetLabel, 3, 130)

    local categoryLabel = Label(f, L["Category (required)"])
    categoryLabel:SetPoint("TOPLEFT", rulesetLabel, "BOTTOMLEFT", 0, -52)
    f.category = MakeRadioGroup(f, categoryLabel, ns.CATEGORIES, ns.CategoryColored, 3, 130)
    f.category.onChange = function()
        SetError(nil)
        UpdateSaveButton()
    end

    local noteLabel = Label(f, L["Note (optional)"])
    noteLabel:SetPoint("TOPLEFT", categoryLabel, "BOTTOMLEFT", 0, -52)
    f.counter = Label(f, "", "GameFontDisableSmall")
    f.counter:SetPoint("RIGHT", f, "RIGHT", -28, 0)
    f.counter:SetPoint("BOTTOM", noteLabel, "BOTTOM")

    f.note = CreateFrame("EditBox", "SharedBlacklistDialogNote", f, "InputBoxTemplate")
    f.note:SetSize(WIDTH - 60, 22)
    f.note:SetPoint("TOPLEFT", noteLabel, "BOTTOMLEFT", 6, -4)
    f.note:SetAutoFocus(false)
    f.note:SetMaxLetters(ns.NOTE_MAX)
    f.note:SetScript("OnTextChanged", UpdateCounter)
    f.note:SetScript("OnEnterPressed", Save)
    f.note:SetScript("OnEscapePressed", function()
        f:Hide()
    end)

    -- Captures d'écran
    local shotLabel = Label(f, L["Screenshots (sent by the companion app)"])
    shotLabel:SetPoint("TOPLEFT", noteLabel, "BOTTOMLEFT", 0, -36)
    f.takeShot = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.takeShot:SetSize(150, 22)
    f.takeShot:SetPoint("TOPLEFT", shotLabel, "BOTTOMLEFT", 0, -4)
    f.takeShot:SetText(L["Take a screenshot"])
    f.takeShot:SetScript("OnClick", function()
        if not Screenshot then
            ns.Print(L["The screenshot failed."])
            return
        end
        -- La fenêtre se cache le temps de la capture, puis revient.
        waitingForScreenshot = true
        f:Hide()
        C_Timer.After(0.3, function()
            local ok = pcall(Screenshot)
            if not ok then
                waitingForScreenshot = false
                f:Show()
                ns.Print(L["The screenshot failed."])
            end
        end)
    end)
    f.attachLast = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.attachLast:SetSize(230, 22)
    f.attachLast:SetPoint("LEFT", f.takeShot, "RIGHT", 6, 0)
    f.attachLast:SetScript("OnClick", function()
        if lastScreenshotAt then
            ns.AttachScreenshot(lastScreenshotAt)
        end
    end)

    f.evidenceText = Label(f, "", "GameFontHighlightSmall")
    f.evidenceText:SetPoint("TOPLEFT", f.takeShot, "BOTTOMLEFT", 0, -10)
    f.evidenceText:SetWidth(WIDTH - 52)
    f.evidenceText:SetJustifyH("LEFT")
    f.evidenceText:SetSpacing(2)
    f.shotRows = {}
    f.sharedShots = {}
    f.removedShots = {}

    f.error = Label(f, "", "GameFontHighlightSmall")
    f.error:SetPoint("BOTTOM", 0, 48)

    f.save = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.save:SetSize(130, 24)
    f.save:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 18)
    f.save:SetText(L["Save"])
    f.save:SetScript("OnClick", Save)

    local cancel = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    cancel:SetSize(130, 24)
    cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 18)
    cancel:SetText(CANCEL or L["Cancel"])
    cancel:SetScript("OnClick", function()
        f:Hide()
    end)

    f:SetScript("OnHide", function()
        if not waitingForScreenshot then
            f.evidence = nil
        end
    end)
    f:Hide()
end

---------------------------------------------------------------------------
-- Textes
---------------------------------------------------------------------------

local function DetailsText(p)
    local parts = {}
    if p.level and p.level > 0 then
        parts[#parts + 1] = string.format(L["Level %d"], p.level)
    end
    if p.class then
        parts[#parts + 1] = ns.ClassName(p.class)
    end
    if p.guild and p.guild ~= "" then
        parts[#parts + 1] = "<" .. p.guild .. ">"
    end
    return table.concat(parts, " · ")
end

-- Une preuve ou une liste de preuves, une ligne chacune.
function ns.EvidenceText(evidence)
    if type(evidence) ~= "table" then
        return ""
    end
    local list = evidence.kind and { evidence } or evidence
    local lines = {}
    for _, e in ipairs(list) do
        if e.kind == "screenshot" then
            lines[#lines + 1] = string.format(L["Screenshot taken at %s"], ns.FormatDate(e.at))
        else
            local line = string.format(L["Evidence: %s on %s (%s, %s)"],
                ns.ChoiceLabel(e.choice), e.itemName or "?", e.instance or "?", ns.FormatDate(e.at))
            if e.detected then
                line = line .. "  |cffffa040" .. L["Detected by the add-on"] .. "|r"
            end
            lines[#lines + 1] = line
        end
    end
    return table.concat(lines, "\n")
end

-- Ajoute la note proposée à la note existante (deuxième signalement du même
-- joueur depuis le journal), sans la répéter.
local function CombineNotes(old, new)
    if type(old) ~= "string" or old == "" then
        return new
    end
    if type(new) ~= "string" or new == "" or old:find(new, 1, true) then
        return old
    end
    return old .. " ; " .. new
end

---------------------------------------------------------------------------
-- Ouverture
---------------------------------------------------------------------------

-- player  : { name, surname, ruleset, faction, class, level, guild }, ou nil
--           pour taper le nom ;
-- options : { category, note, evidence } (valeurs proposées).
-- Si le joueur a déjà une entrée à soi, on la modifie.
function ns.OpenEntryDialog(player, options)
    if not dialog then
        Build()
    end
    options = options or {}
    waitingForScreenshot = false

    local typing = player == nil
    local entry = player and ns.MyEntryFor(player.name, player.surname, player.ruleset)
    -- Nouvel ajout : prénom et nom modifiables (préremplis par le clic droit),
    -- car le jeu ne donne pas toujours le bon nom de famille.
    local editableName = not entry
    dialog.typingName = editableName
    dialog.entry = entry
    dialog.player = player

    dialog.title:SetText(entry and L["Edit my report"] or L["Add to the Shared Blacklist"])
    dialog.playerText:SetShown(not editableName)
    for _, region in ipairs({ dialog.nameLabel, dialog.nameBox, dialog.surnameLabel, dialog.surnameBox }) do
        region:SetShown(editableName)
    end
    if typing then
        dialog.nameBox:SetText(options.name or "")
        dialog.surnameBox:SetText(options.surname or "")
    else
        dialog.nameBox:SetText(player.name or "")
        dialog.surnameBox:SetText(player.surname or "")
    end

    if player then
        local source = entry or player
        dialog.playerText:SetText(ns.ClassColored(ns.DisplayName(player.name, player.surname), player.class or source.class))
        local details = DetailsText({
            level = player.level or source.level,
            class = player.class or source.class,
            guild = player.guild or source.guild,
        })
        if editableName then
            details = (details ~= "" and (details .. "  ·  ") or "") .. "|cffffa040" .. L["Check the last name"] .. "|r"
        end
        dialog.details:SetText(details)
    else
        dialog.details:SetText("")
    end

    -- Faction et règles : celles du joueur si on les connaît, sinon les nôtres.
    local source = entry or player or {}
    dialog.faction:Set(source.faction or ns.MyFaction() or "Alliance")
    dialog.ruleset:Set(ns.IsRuleset(source.ruleset) and source.ruleset or ns.MyRuleset())
    dialog.faction:SetEnabled(not entry)
    dialog.ruleset:SetEnabled(not entry)

    dialog.category:Set(options.category or (entry and entry.category) or nil)
    dialog.note:SetText(CombineNotes(entry and entry.note, options.note) or "")
    UpdateCounter()
    UpdateSaveButton()
    SetError(nil)

    -- Preuves déjà jointes (pas encore envoyées) + la nouvelle ; captures déjà
    -- partagées (que l'auteur peut retirer).
    dialog.evidence = ns.MergeEvidence(entry and ns.PendingEvidence(entry), options.evidence)
    dialog.sharedShots = {}
    for _, at in ipairs(entry and entry.shots or {}) do
        table.insert(dialog.sharedShots, at)
    end
    dialog.removedShots = {}
    for _, at in ipairs(entry and ns.PendingRemovedShots(entry) or {}) do
        table.insert(dialog.removedShots, at)
    end
    UpdateEvidence()

    dialog:Show()
    dialog:Raise()
    if typing then
        dialog.nameBox:SetFocus()
    else
        dialog.note:SetFocus()
        dialog.note:HighlightText(0, 0)
    end
end
