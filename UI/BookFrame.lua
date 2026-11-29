-- Two-Page Parchment Ledger for Wanted Dead Forever (WDF)
-- 4 Tabs: Wanted Board | My Contracts | Leaderboard (Paid Only) | Death Notes (Integrated)
local _, WDF = ...

local Book = {}
WDF.Book = Book

local ROWS_PER_PAGE = 6
local MAX_TALLY_ICONS_ROW = 3
local MAX_TALLY_ICONS_POSTER = 5

local CLASS_COORDS = {
    WARRIOR     = { 0.00, 0.25, 0.00, 0.25 },
    MAGE        = { 0.25, 0.50, 0.00, 0.25 },
    ROGUE       = { 0.50, 0.75, 0.00, 0.25 },
    DRUID       = { 0.75, 1.00, 0.00, 0.25 },
    HUNTER      = { 0.00, 0.25, 0.25, 0.50 },
    SHAMAN      = { 0.25, 0.50, 0.25, 0.50 },
    PRIEST      = { 0.50, 0.75, 0.25, 0.50 },
    WARLOCK     = { 0.75, 1.00, 0.25, 0.50 },
    PALADIN     = { 0.00, 0.25, 0.50, 0.75 },
    DEATHKNIGHT = { 0.25, 0.50, 0.50, 0.75 },
    MONK        = { 0.50, 0.75, 0.50, 0.75 },
    DEMONHUNTER = { 0.75, 1.00, 0.50, 0.75 },
}

local RACE_ATLAS_MAP = {
    scourge            = "undead",
    highmountaintauren = "highmountain",
    lightforgeddraenei = "lightforged",
    zandalaritroll     = "zandalari",
    earthendwarf       = "earthen",
    harronir           = "haranir",
    ["night elf"]      = "nightelf",
    ["blood elf"]      = "bloodelf",
    ["high elf"]       = "bloodelf",
}

local RACE_CLASSIC_COORDS = {
    HUMAN_MALE      = { 0.00, 0.25, 0.00, 0.25 },
    DWARF_MALE      = { 0.25, 0.50, 0.00, 0.25 },
    GNOME_MALE      = { 0.50, 0.75, 0.00, 0.25 },
    NIGHTELF_MALE   = { 0.75, 1.00, 0.00, 0.25 },
    TAUREN_MALE     = { 0.00, 0.25, 0.25, 0.50 },
    SCOURGE_MALE    = { 0.25, 0.50, 0.25, 0.50 },
    UNDEAD_MALE     = { 0.25, 0.50, 0.25, 0.50 },
    TROLL_MALE      = { 0.50, 0.75, 0.25, 0.50 },
    ORC_MALE        = { 0.75, 1.00, 0.25, 0.50 },
    HUMAN_FEMALE    = { 0.00, 0.25, 0.50, 0.75 },
    DWARF_FEMALE    = { 0.25, 0.50, 0.50, 0.75 },
    GNOME_FEMALE    = { 0.50, 0.75, 0.50, 0.75 },
    NIGHTELF_FEMALE = { 0.75, 1.00, 0.50, 0.75 },
    TAUREN_FEMALE   = { 0.00, 0.25, 0.75, 1.00 },
    SCOURGE_FEMALE  = { 0.25, 0.50, 0.75, 1.00 },
    UNDEAD_FEMALE   = { 0.25, 0.50, 0.75, 1.00 },
    TROLL_FEMALE    = { 0.50, 0.75, 0.75, 1.00 },
    ORC_FEMALE      = { 0.75, 1.00, 0.75, 1.00 },
}

local frame
local activeTab = "board"         -- "board" | "contracts" | "leaderboard" | "notes" | "guide" | "settings"
local subFilter = "all"           -- contracts: "all"|"hunter"|"poster"; lb: "hunters"|"outlaws"|"patrons"|"shame"
local zoneFilter = "ALL"          -- "ALL" | "__CURRENT__" | "<Zone Name>"
local currentPage = 1
local selectedKey = nil
local searchText = ""

-- Scratch-off & erase animation state for integrated Death Notes tab
local anim = {
    active = false,
    key = nil,
    row = nil,
    phase = "idle",
    t = 0,
    rowScratchW = 140,
    titleScratchW = 180,
}

-- =============================================================================
-- SHARED VISUAL HELPERS
-- =============================================================================
local function CreateBookButton(parent, width, height, label, crimson)
    local btn = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    btn:SetSize(width, height)
    if btn.SetBackdrop then
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
    end
    btn._baseR = crimson and 0.46 or 0.24
    btn._baseG = crimson and 0.09 or 0.14
    btn._baseB = crimson and 0.09 or 0.09
    btn._hoverR = crimson and 0.62 or 0.36
    btn._hoverG = crimson and 0.13 or 0.22
    btn._hoverB = crimson and 0.13 or 0.13

    if btn.SetBackdropColor then
        btn:SetBackdropColor(btn._baseR, btn._baseG, btn._baseB, 0.95)
        btn:SetBackdropBorderColor(0.74, 0.56, 0.24, 0.95)
    end

    btn.label = btn:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
    btn.label:SetPoint("CENTER", 0, 0)
    btn.label:SetText(label or "")

    btn:SetScript("OnEnter", function(self)
        if self:IsEnabled() and self.SetBackdropColor then
            self:SetBackdropColor(self._hoverR, self._hoverG, self._hoverB, 0.99)
            self:SetBackdropBorderColor(0.92, 0.74, 0.36, 1)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if self.SetBackdropColor then
            self:SetBackdropColor(self._baseR, self._baseG, self._baseB, 0.95)
            self:SetBackdropBorderColor(0.74, 0.56, 0.24, 0.95)
        end
    end)
    return btn
end

local function SetButtonCrimson(btn, crimson)
    btn._baseR = crimson and 0.46 or 0.24
    btn._baseG = crimson and 0.09 or 0.14
    btn._baseB = crimson and 0.09 or 0.09
    btn._hoverR = crimson and 0.62 or 0.36
    btn._hoverG = crimson and 0.13 or 0.22
    btn._hoverB = crimson and 0.13 or 0.13
    if btn.SetBackdropColor then
        btn:SetBackdropColor(btn._baseR, btn._baseG, btn._baseB, 0.95)
    end
end

local function RenderTallies(icons, overflowText, count, iconSize, spacing, anchorParent, anchorPoint, startX, startY, alignMode)
    count = tonumber(count) or 0
    for i = 1, #icons do icons[i]:Hide() end
    if overflowText then
        overflowText:SetText("")
        overflowText:Hide()
    end
    if count <= 0 then return 0 end

    local groups = {}
    local rem = count
    while rem > 0 and #groups < #icons do
        if rem >= 5 then
            table.insert(groups, 5)
            rem = rem - 5
        else
            table.insert(groups, rem)
            rem = 0
        end
    end

    local totalW = #groups * iconSize + math.max(0, #groups - 1) * spacing
    for i, val in ipairs(groups) do
        local tex = icons[i]
        tex:SetSize(iconSize, iconSize)
        tex:SetTexture(WDF.MEDIA .. "Tally" .. val)
        tex:ClearAllPoints()
        if alignMode == "center" then
            local leftStart = -totalW / 2 + iconSize / 2
            tex:SetPoint(anchorPoint, anchorParent, anchorPoint, startX + leftStart + (i - 1) * (iconSize + spacing), startY)
        else
            local revIdx = #groups - i
            tex:SetPoint(anchorPoint, anchorParent, anchorPoint, startX - revIdx * (iconSize + spacing), startY)
        end
        tex:Show()
    end

    if rem > 0 and overflowText then
        overflowText:SetText("+" .. rem)
        overflowText:Show()
    end
    return totalW
end

local function ApplyRacePortrait(tex, info)
    if not tex then return end
    tex:SetTexCoord(0, 1, 0, 1)

    local rawRace = info and (info.raceFile or info.race)
    if type(rawRace) == "string" and rawRace ~= "" then
        local rk = rawRace:lower():gsub("%s+", "")
        local mapped = RACE_ATLAS_MAP[rawRace:lower()] or RACE_ATLAS_MAP[rk] or rk
        local isFemale = (info.sex == 3)

        if tex.SetAtlas then
            local atlasName = string.format("raceicon-%s-%s", mapped, isFemale and "female" or "male")
            local hasAtlas = true
            if C_Texture and type(C_Texture.GetAtlasInfo) == "function" then
                local okInfo, aInfo = pcall(C_Texture.GetAtlasInfo, atlasName)
                hasAtlas = okInfo and aInfo ~= nil
            end
            if hasAtlas then
                local ok = pcall(tex.SetAtlas, tex, atlasName, false)
                if ok then return end
            end
        end

        local classicKey = rk:upper() .. "_" .. (isFemale and "FEMALE" or "MALE")
        local c = RACE_CLASSIC_COORDS[classicKey]
        if c then
            tex:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Races")
            tex:SetTexCoord(c[1], c[2], c[3], c[4])
            return
        end
    end

    local cls = info and info.class and CLASS_COORDS[info.class:upper()]
    if cls then
        tex:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        tex:SetTexCoord(cls[1], cls[2], cls[3], cls[4])
    else
        tex:SetTexture(WDF.MEDIA .. "WaxSeal")
        tex:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    end
end

local function SavePosition(f)
    local store = WDF.DB.Ensure()
    local point, _, relPoint, x, y = f:GetPoint(1)
    if point and relPoint and x and y then
        store.framePos = { point = point, relPoint = relPoint, x = x, y = y, scale = f:GetScale() or 1.1 }
    end
end

local function RestorePosition(f)
    local store = WDF.DB.Ensure()
    local curScale = f:GetScale() or 1.1
    local pos = store.framePos
    f:ClearAllPoints()
    if type(pos) == "table" and pos.point and pos.relPoint and pos.x and pos.y and pos.scale == curScale then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

-- =============================================================================
-- DEATH NOTES SCRATCH-OUT & ERASE ANIMATION
-- =============================================================================
local function ResetAnimVisuals()
    if not frame then return end
    for _, row in ipairs(frame.rows) do
        row:SetAlpha(1)
        row.scratch:SetTexCoord(0, 1, 0, 1)
        row.scratch:Hide()
    end
    if frame.dossier then
        frame.dossier:SetAlpha(1)
        frame.dossier.scratch:SetTexCoord(0, 1, 0, 1)
        frame.dossier.scratch:Hide()
        frame.dossier.stampSeal:SetSize(84, 84)
        frame.dossier.stampSeal:SetAlpha(1)
        frame.dossier.stampSeal:Hide()
    end
end

local function FinishCurrentAnimation(chainNext)
    local keyToDelete = anim.key
    anim.active = false
    anim.key = nil
    anim.row = nil
    anim.phase = "idle"
    anim.t = 0
    if frame and frame.animDriver then
        frame.animDriver:SetScript("OnUpdate", nil)
    end
    ResetAnimVisuals()

    if keyToDelete then
        if selectedKey == keyToDelete then selectedKey = nil end
        WDF.DB.DeleteDeathNote(keyToDelete)
    end

    if chainNext and frame and frame:IsShown() and activeTab == "notes" then
        local remaining = WDF.DB.GetPendingEraseKeys()
        if #remaining > 0 then
            C_Timer.After(0.22, function()
                if frame and frame:IsShown() and activeTab == "notes" then
                    Book.RunPendingEraseAnimations()
                end
            end)
        end
    end
end

local function OnAnimUpdate(_, elapsed)
    if not anim.active or not frame or not frame:IsShown() or activeTab ~= "notes" then
        FinishCurrentAnimation(false)
        return
    end
    anim.t = anim.t + elapsed
    local row = anim.row
    local d = frame.dossier
    local showOnDossier = (selectedKey == anim.key) and d and d:IsShown()

    if anim.phase == "pause" then
        if anim.t >= 0.35 then
            anim.phase = "scratch"
            anim.t = 0
            WDF.PlayPageSound()
            if row then
                row.scratch:SetWidth(4)
                row.scratch:SetTexCoord(0, 0.02, 0, 1)
                row.scratch:Show()
            end
            if showOnDossier then
                d.scratch:SetWidth(4)
                d.scratch:SetTexCoord(0, 0.02, 0, 1)
                d.scratch:Show()
                d.stampSeal:SetSize(148, 148)
                d.stampSeal:SetAlpha(0)
                d.stampSeal:Show()
            end
        end
    elseif anim.phase == "scratch" then
        local p = math.min(1, anim.t / 0.48)
        local ease = 1 - (1 - p) * (1 - p)
        local tc = math.max(0.02, ease)
        if row then
            row.scratch:SetTexCoord(0, tc, 0, 1)
            row.scratch:SetWidth(math.max(4, anim.rowScratchW * ease))
        end
        if showOnDossier then
            d.scratch:SetTexCoord(0, tc, 0, 1)
            d.scratch:SetWidth(math.max(4, anim.titleScratchW * ease))
            local sp = math.max(0, math.min(1, (p - 0.25) / 0.55))
            local sease = 1 - (1 - sp) * (1 - sp)
            d.stampSeal:SetSize(84 * (1.8 - 0.8 * sease), 84 * (1.8 - 0.8 * sease))
            d.stampSeal:SetAlpha(math.min(1, sp * 1.4))
        end
        if p >= 1 then
            anim.phase = "hold"
            anim.t = 0
        end
    elseif anim.phase == "hold" then
        if anim.t >= 0.80 then
            anim.phase = "fade"
            anim.t = 0
        end
    elseif anim.phase == "fade" then
        local p = math.min(1, anim.t / 0.60)
        local alpha = math.max(0, 1 - p)
        if row then row:SetAlpha(alpha) end
        if showOnDossier then d:SetAlpha(alpha) end
        if p >= 1 then FinishCurrentAnimation(true) end
    end
end

function Book.RunPendingEraseAnimations()
    if not frame or not frame:IsShown() or anim.active or activeTab ~= "notes" then return end
    local pendingKeys = WDF.DB.GetPendingEraseKeys()
    if #pendingKeys == 0 then return end

    if searchText ~= "" and frame.searchBox then
        searchText = ""
        frame.searchBox:SetText("")
    end
    currentPage = 1
    local targetKey = pendingKeys[1]
    selectedKey = targetKey
    Book.Refresh()

    local targetRow = nil
    for _, row in ipairs(frame.rows) do
        if row:IsShown() and row.itemKey == targetKey then
            targetRow = row
            break
        end
    end
    if not targetRow then
        WDF.DB.DeleteDeathNote(targetKey)
        return
    end

    anim.active = true
    anim.key = targetKey
    anim.row = targetRow
    anim.phase = "pause"
    anim.t = 0
    anim.rowScratchW = math.max(58, math.min(200, (targetRow.nameFS:GetStringWidth() or 120) + 18))
    anim.titleScratchW = math.max(76, math.min(300, (frame.dossier.title:GetStringWidth() or 150) + 22))
    frame.animDriver:SetScript("OnUpdate", OnAnimUpdate)
end

-- =============================================================================
-- BUILD THE TWO-PAGE OPEN BOOK FRAME
-- =============================================================================
local function BuildFrame()
    if frame then return frame end

    local f = CreateFrame("Frame", "WDFBookFrame", UIParent)
    f:SetSize(880, 440)

    local settings = WDF.DB.GetSettings()
    local scale = tonumber(settings.bookScale) or 1.1
    if scale < 0.75 then scale = 0.75 elseif scale > 2.5 then scale = 2.5 end
    f:SetScale(scale)

    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self)
    end)
    f:SetScript("OnHide", function()
        if anim.active then FinishCurrentAnimation(false) end
    end)
    if UISpecialFrames then
        table.insert(UISpecialFrames, "WDFBookFrame")
    end

    f.animDriver = CreateFrame("Frame", nil, f)
    f._clockAccum = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        if activeTab ~= "contracts" or anim.active then return end
        self._clockAccum = self._clockAccum + elapsed
        if self._clockAccum < 1.0 then return end
        self._clockAccum = 0
        if WDF.DB and WDF.DB.ProcessOverdueBounties then
            WDF.DB.ProcessOverdueBounties()
        end
        Book.Refresh()
    end)

    -- Open leather & gold parchment spread
    local spreadLeft = f:CreateTexture(nil, "BACKGROUND")
    spreadLeft:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    spreadLeft:SetPoint("BOTTOMRIGHT", f, "BOTTOM", 0, 0)
    spreadLeft:SetTexture(WDF.MEDIA .. "BookSpreadLeft")

    local spreadRight = f:CreateTexture(nil, "BACKGROUND")
    spreadRight:SetPoint("TOPLEFT", f, "TOP", 0, 0)
    spreadRight:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    spreadRight:SetTexture(WDF.MEDIA .. "BookSpreadRight")

    -- Top Bookmark Tabs (4 tabs across the top spine)
    local TAB_DEFS = {
        { id = "board",       label = "Wanted Board",  w = 122 },
        { id = "contracts",   label = "My Contracts",  w = 118 },
        { id = "leaderboard", label = "Leaderboard",   w = 114 },
        { id = "notes",       label = "Death Notes",   w = 114 },
    }
    f.tabs = {}
    local tabX = 56
    for _, td in ipairs(TAB_DEFS) do
        local tb = CreateBookButton(f, td.w, 24, td.label, false)
        tb:SetPoint("BOTTOMLEFT", f, "TOPLEFT", tabX, -14)
        tb:SetFrameLevel(f:GetFrameLevel() + 4)
        tb.tabId = td.id
        tb:SetScript("OnClick", function()
            if anim.active then FinishCurrentAnimation(false) end
            WDF.PlayPageSound()
            activeTab = td.id
            currentPage = 1
            selectedKey = nil
            if td.id == "contracts" then subFilter = "all"
            elseif td.id == "leaderboard" then subFilter = "hunters"
            else subFilter = "all" end
            Book.Refresh()
            if td.id == "notes" then
                Book.RunPendingEraseAnimations()
            end
        end)
        f.tabs[td.id] = tb
        tabX = tabX + td.w + 6
    end

    -- Top-right utility buttons (User Guide tab, Settings tab, Close)
    local closeBtn = CreateBookButton(f, 24, 24, "X", true)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -20, -14)
    closeBtn:SetScript("OnClick", function() Book.Hide() end)

    local guideTabBtn = CreateBookButton(f, 92, 24, "User Guide", false)
    guideTabBtn:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -132, -14)
    guideTabBtn:SetFrameLevel(f:GetFrameLevel() + 4)
    guideTabBtn.tabId = "guide"
    guideTabBtn:SetScript("OnClick", function()
        if anim.active then FinishCurrentAnimation(false) end
        WDF.PlayPageSound()
        activeTab = "guide"
        Book.Refresh()
    end)
    f.tabs["guide"] = guideTabBtn

    local settingsTabBtn = CreateBookButton(f, 74, 24, "Settings", false)
    settingsTabBtn:SetPoint("LEFT", guideTabBtn, "RIGHT", 6, 0)
    settingsTabBtn:SetFrameLevel(f:GetFrameLevel() + 4)
    settingsTabBtn.tabId = "settings"
    settingsTabBtn:SetScript("OnClick", function()
        if anim.active then FinishCurrentAnimation(false) end
        WDF.PlayPageSound()
        activeTab = "settings"
        Book.Refresh()
    end)
    f.tabs["settings"] = settingsTabBtn

    -- =========================================================================
    -- LEFT PAGE: HEADER, SEARCH / SUB-FILTERS, 6 ROWS, PAGINATION
    -- =========================================================================
    local left = CreateFrame("Frame", nil, f)
    left:SetPoint("TOPLEFT", f, "TOPLEFT", 54, -42)
    left:SetSize(354, 352)
    f.leftPage = left

    local seal = left:CreateTexture(nil, "ARTWORK")
    seal:SetSize(32, 32)
    seal:SetPoint("TOPLEFT", left, "TOPLEFT", 0, 0)
    seal:SetTexture(WDF.MEDIA .. "WaxSeal")

    local bookTitle = left:CreateFontString(nil, "ARTWORK", "WDF_BookTitle")
    bookTitle:SetPoint("LEFT", seal, "RIGHT", 8, 1)
    bookTitle:SetText("Wanted Dead Forever")
    f.bookTitle = bookTitle

    local leftRule = left:CreateTexture(nil, "ARTWORK")
    leftRule:SetColorTexture(0.38, 0.24, 0.12, 0.55)
    leftRule:SetSize(354, 1)
    leftRule:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -36)

    -- Search box (shown on Wanted Board & Death Notes) + Zone Picker button (Wanted Board)
    local searchBox = CreateFrame("EditBox", nil, left, BackdropTemplateMixin and "BackdropTemplate" or nil)
    searchBox:SetSize(354, 22)
    searchBox:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -44)
    searchBox:SetAutoFocus(false)
    searchBox:SetFontObject("WDF_InkBody")
    searchBox:SetTextInsets(7, 7, 0, 0)
    if searchBox.SetBackdrop then
        searchBox:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        searchBox:SetBackdropColor(0.95, 0.90, 0.78, 0.55)
        searchBox:SetBackdropBorderColor(0.48, 0.34, 0.18, 0.75)
    end
    local searchHint = searchBox:CreateFontString(nil, "OVERLAY", "WDF_InkSmall")
    searchHint:SetPoint("LEFT", searchBox, "LEFT", 8, 0)
    searchHint:SetText("Search target, class, or poster...")
    searchHint:SetTextColor(0.45, 0.34, 0.22, 0.75)
    searchBox:SetScript("OnTextChanged", function(self)
        searchText = self:GetText() or ""
        if searchText == "" then searchHint:Show() else searchHint:Hide() end
        currentPage = 1
        Book.Refresh()
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.searchBox = searchBox
    f.searchHint = searchHint

    -- Zone Picker button (Left-click cycles All -> This Zone -> Active Zones; Right-click resets to All)
    local zoneBtn = CreateBookButton(left, 128, 22, "Zone: All", false)
    zoneBtn:SetPoint("TOPRIGHT", left, "TOPRIGHT", 0, -44)
    zoneBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    zoneBtn:SetScript("OnClick", function(_, mouseBtn)
        WDF.PlayClickSound()
        if mouseBtn == "RightButton" then
            zoneFilter = "ALL"
        else
            local options = { "ALL", "__CURRENT__" }
            for _, z in ipairs(WDF.DB.GetActiveZones()) do
                table.insert(options, z)
            end
            local curIdx = 1
            for idx, opt in ipairs(options) do
                if opt == zoneFilter then
                    curIdx = idx
                    break
                end
            end
            zoneFilter = options[(curIdx % #options) + 1] or "ALL"
        end
        currentPage = 1
        selectedKey = nil
        Book.Refresh()
    end)
    zoneBtn:SetScript("OnEnter", function(self)
        if self.SetBackdropColor then
            self:SetBackdropColor(self._hoverR, self._hoverG, self._hoverB, 0.99)
            self:SetBackdropBorderColor(0.92, 0.74, 0.36, 1)
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Zone Filter", 1, 0.85, 0.45)
        GameTooltip:AddLine("Left-Click: Cycle All / This Zone / Active Bounty Zones", 0.9, 0.88, 0.82)
        GameTooltip:AddLine("Right-Click: Reset to All Zones", 0.75, 0.75, 0.75)
        GameTooltip:Show()
    end)
    zoneBtn:SetScript("OnLeave", function(self)
        if self.SetBackdropColor then
            self:SetBackdropColor(self._baseR, self._baseG, self._baseB, 0.95)
            self:SetBackdropBorderColor(0.74, 0.56, 0.24, 0.95)
        end
        GameTooltip:Hide()
    end)
    zoneBtn:Hide()
    f.zoneBtn = zoneBtn

    -- Sub-filter bar (shown on My Contracts & Leaderboard)
    local filterBar = CreateFrame("Frame", nil, left)
    filterBar:SetSize(354, 22)
    filterBar:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -44)
    filterBar.btns = {}
    for i = 1, 4 do
        local fb = CreateBookButton(filterBar, 84, 22, "", false)
        fb:SetPoint("LEFT", filterBar, "LEFT", (i - 1) * 89, 0)
        fb:Hide()
        filterBar.btns[i] = fb
    end
    filterBar:Hide()
    f.filterBar = filterBar

    -- 6 Universal Ledger Rows
    f.rows = {}
    for i = 1, ROWS_PER_PAGE do
        local row = CreateFrame("Button", nil, left)
        row:SetSize(354, 38)
        row:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -74 - (i - 1) * 40)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(row)
        bg:SetColorTexture(0.46, 0.30, 0.14, 0)
        row.bg = bg

        local line = row:CreateTexture(nil, "BORDER")
        line:SetColorTexture(0.42, 0.28, 0.15, 0.28)
        line:SetSize(350, 1)
        line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2, 0)

        local dot = row:CreateTexture(nil, "ARTWORK")
        dot:SetSize(8, 8)
        dot:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -9)
        dot:SetColorTexture(0.55, 0.12, 0.12, 0.9)
        row.dot = dot

        local nameFS = row:CreateFontString(nil, "ARTWORK", "WDF_InkName")
        nameFS:SetPoint("TOPLEFT", row, "TOPLEFT", 20, -4)
        nameFS:SetWidth(215)
        nameFS:SetJustifyH("LEFT")
        nameFS:SetWordWrap(false)
        row.nameFS = nameFS

        local subFS = row:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
        subFS:SetPoint("TOPLEFT", nameFS, "BOTTOMLEFT", 0, -2)
        subFS:SetWidth(225)
        subFS:SetJustifyH("LEFT")
        subFS:SetWordWrap(false)
        row.subFS = subFS

        local rightFS = row:CreateFontString(nil, "ARTWORK", "WDF_InkHeading")
        rightFS:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        rightFS:SetWidth(112)
        rightFS:SetJustifyH("RIGHT")
        rightFS:SetWordWrap(false)
        row.rightFS = rightFS

        local scratch = row:CreateTexture(nil, "OVERLAY")
        scratch:SetSize(196, 22)
        scratch:SetPoint("LEFT", nameFS, "LEFT", -6, -1)
        scratch:SetTexture(WDF.MEDIA .. "ScratchOut")
        scratch:Hide()
        row.scratch = scratch

        row.tallies = {}
        for t = 1, MAX_TALLY_ICONS_ROW do
            local tex = row:CreateTexture(nil, "ARTWORK")
            tex:SetSize(18, 18)
            tex:Hide()
            row.tallies[t] = tex
        end
        local overflow = row:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
        overflow:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        overflow:SetTextColor(0.54, 0.08, 0.08)
        overflow:Hide()
        row.overflow = overflow

        row:SetScript("OnEnter", function(self)
            if self.itemKey ~= selectedKey then
                self.bg:SetColorTexture(0.46, 0.30, 0.14, 0.13)
            end
        end)
        row:SetScript("OnLeave", function(self)
            if self.itemKey ~= selectedKey then
                self.bg:SetColorTexture(0.46, 0.30, 0.14, 0)
            end
        end)
        row:SetScript("OnClick", function(self)
            if anim.active or not self.itemKey then return end
            WDF.PlayClickSound()
            selectedKey = self.itemKey
            Book.Refresh()
        end)

        row:Hide()
        f.rows[i] = row
    end

    local emptyText = left:CreateFontString(nil, "ARTWORK", "WDF_InkBody")
    emptyText:SetPoint("CENTER", left, "CENTER", 0, -10)
    emptyText:SetWidth(300)
    emptyText:SetJustifyH("CENTER")
    emptyText:Hide()
    f.emptyText = emptyText

    local prevBtn = CreateFrame("Button", nil, left)
    prevBtn:SetSize(26, 26)
    prevBtn:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 0, 0)
    prevBtn:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
    prevBtn:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
    prevBtn:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Disabled")
    prevBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    prevBtn:SetScript("OnClick", function()
        if anim.active then return end
        if currentPage > 1 then
            currentPage = currentPage - 1
            WDF.PlayPageSound()
            Book.Refresh()
        end
    end)
    f.prevBtn = prevBtn

    local nextBtn = CreateFrame("Button", nil, left)
    nextBtn:SetSize(26, 26)
    nextBtn:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0)
    nextBtn:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
    nextBtn:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Down")
    nextBtn:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Disabled")
    nextBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    nextBtn:SetScript("OnClick", function()
        if anim.active then return end
        currentPage = currentPage + 1
        WDF.PlayPageSound()
        Book.Refresh()
    end)
    f.nextBtn = nextBtn

    local pageLabel = left:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    pageLabel:SetPoint("BOTTOM", left, "BOTTOM", 0, 7)
    f.pageLabel = pageLabel

    -- =========================================================================
    -- RIGHT PAGE: WANTED POSTER / CONTRACT DOSSIER / LEADERBOARD PLAQUE
    -- =========================================================================
    local right = CreateFrame("Frame", nil, f)
    right:SetPoint("TOPRIGHT", f, "TOPRIGHT", -54, -42)
    right:SetSize(354, 352)
    f.rightPage = right

    local rightEmpty = CreateFrame("Frame", nil, right)
    rightEmpty:SetAllPoints(right)
    local emptySeal = rightEmpty:CreateTexture(nil, "ARTWORK")
    emptySeal:SetSize(84, 84)
    emptySeal:SetPoint("CENTER", rightEmpty, "CENTER", 0, 32)
    emptySeal:SetTexture(WDF.MEDIA .. "WaxSeal")
    emptySeal:SetAlpha(0.80)
    local emptyRightTitle = rightEmpty:CreateFontString(nil, "ARTWORK", "WDF_BookTitle")
    emptyRightTitle:SetPoint("TOP", emptySeal, "BOTTOM", 0, -10)
    emptyRightTitle:SetText("Wanted Dead Forever")
    emptyRightTitle:SetTextColor(0.32, 0.16, 0.08, 0.88)
    local emptyRightSub = rightEmpty:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    emptyRightSub:SetPoint("TOP", emptyRightTitle, "BOTTOM", 0, -6)
    emptyRightSub:SetWidth(300)
    emptyRightSub:SetJustifyH("CENTER")
    emptyRightSub:SetText("Open-World Azeroth Bounty Registry")
    rightEmpty.title = emptyRightTitle
    rightEmpty.sub = emptyRightSub
    rightEmpty:Hide()
    f.rightEmpty = rightEmpty

    local dossier = CreateFrame("Frame", nil, right)
    dossier:SetAllPoints(right)
    f.dossier = dossier

    local dTitle = dossier:CreateFontString(nil, "ARTWORK", "WDF_DossierTitle")
    dTitle:SetPoint("TOPLEFT", dossier, "TOPLEFT", 2, -2)
    dTitle:SetWidth(350)
    dTitle:SetJustifyH("LEFT")
    dTitle:SetWordWrap(false)
    dossier.title = dTitle

    local dScratch = dossier:CreateTexture(nil, "OVERLAY")
    dScratch:SetSize(250, 30)
    dScratch:SetPoint("LEFT", dTitle, "LEFT", -8, -1)
    dScratch:SetTexture(WDF.MEDIA .. "ScratchOut")
    dScratch:Hide()
    dossier.scratch = dScratch

    local dSub = dossier:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    dSub:SetPoint("TOPLEFT", dTitle, "BOTTOMLEFT", 0, -3)
    dSub:SetWidth(350)
    dSub:SetJustifyH("LEFT")
    dossier.sub = dSub

    local rightRule = dossier:CreateTexture(nil, "ARTWORK")
    rightRule:SetColorTexture(0.38, 0.24, 0.12, 0.55)
    rightRule:SetSize(354, 1)
    rightRule:SetPoint("TOPLEFT", dossier, "TOPLEFT", 0, -40)

    -- Poster Card
    local poster = CreateFrame("Frame", nil, dossier, BackdropTemplateMixin and "BackdropTemplate" or nil)
    poster:SetSize(354, 266)
    poster:SetPoint("TOPLEFT", dossier, "TOPLEFT", 0, -46)
    if poster.SetBackdrop then
        poster:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        poster:SetBackdropColor(0.46, 0.31, 0.15, 0.15)
        poster:SetBackdropBorderColor(0.44, 0.28, 0.14, 0.85)
    end
    dossier.poster = poster

    local pInner = CreateFrame("Frame", nil, poster, BackdropTemplateMixin and "BackdropTemplate" or nil)
    pInner:SetPoint("TOPLEFT", poster, "TOPLEFT", 6, -6)
    pInner:SetPoint("BOTTOMRIGHT", poster, "BOTTOMRIGHT", -6, 6)
    if pInner.SetBackdrop then
        pInner:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        pInner:SetBackdropBorderColor(0.42, 0.26, 0.12, 0.45)
    end

    local wantedHdr = poster:CreateFontString(nil, "ARTWORK", "WDF_BookTitle")
    wantedHdr:SetPoint("TOP", poster, "TOP", 0, -12)
    wantedHdr:SetText("— WANTED —")
    wantedHdr:SetTextColor(0.52, 0.08, 0.08)
    dossier.wantedHdr = wantedHdr

    local rewardBanner = poster:CreateFontString(nil, "ARTWORK", "WDF_GoldReward")
    rewardBanner:SetPoint("TOP", wantedHdr, "BOTTOM", 0, -1)
    dossier.rewardBanner = rewardBanner

    local factionIcon = poster:CreateTexture(nil, "ARTWORK")
    factionIcon:SetSize(34, 34)
    factionIcon:SetPoint("TOPRIGHT", poster, "TOPRIGHT", -12, -12)
    factionIcon:Hide()
    dossier.factionIcon = factionIcon

    -- Race + Sex Portrait Medallion
    local portraitBox = CreateFrame("Frame", nil, poster, BackdropTemplateMixin and "BackdropTemplate" or nil)
    portraitBox:SetSize(102, 102)
    portraitBox:SetPoint("TOP", rewardBanner, "BOTTOM", 0, -6)
    if portraitBox.SetBackdrop then
        portraitBox:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
            edgeSize = 14,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        portraitBox:SetBackdropColor(0.14, 0.09, 0.06, 0.92)
    end
    local portraitTex = portraitBox:CreateTexture(nil, "ARTWORK")
    portraitTex:SetPoint("TOPLEFT", portraitBox, "TOPLEFT", 7, -7)
    portraitTex:SetPoint("BOTTOMRIGHT", portraitBox, "BOTTOMRIGHT", -7, 7)
    dossier.portraitBox = portraitBox
    dossier.portraitTex = portraitTex

    -- Class Crest Badge
    local crestBox = CreateFrame("Frame", nil, portraitBox, BackdropTemplateMixin and "BackdropTemplate" or nil)
    crestBox:SetSize(36, 36)
    crestBox:SetPoint("BOTTOMRIGHT", portraitBox, "BOTTOMRIGHT", 10, -6)
    crestBox:SetFrameLevel(portraitBox:GetFrameLevel() + 2)
    if crestBox.SetBackdrop then
        crestBox:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 9,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        crestBox:SetBackdropColor(0.14, 0.08, 0.05, 0.96)
        crestBox:SetBackdropBorderColor(0.78, 0.58, 0.24, 1)
    end
    local crestTex = crestBox:CreateTexture(nil, "ARTWORK")
    crestTex:SetPoint("TOPLEFT", crestBox, "TOPLEFT", 4, -4)
    crestTex:SetPoint("BOTTOMRIGHT", crestBox, "BOTTOMRIGHT", -4, 4)
    crestTex:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
    dossier.crestBox = crestBox
    dossier.crestTex = crestTex

    -- Stamp Wax Seal overlay for animations
    local stampOverlay = CreateFrame("Frame", nil, portraitBox)
    stampOverlay:SetAllPoints(portraitBox)
    stampOverlay:SetFrameLevel(portraitBox:GetFrameLevel() + 5)
    local stampSeal = stampOverlay:CreateTexture(nil, "OVERLAY")
    stampSeal:SetSize(84, 84)
    stampSeal:SetPoint("CENTER")
    stampSeal:SetTexture(WDF.MEDIA .. "WaxSeal")
    stampSeal:Hide()
    dossier.stampSeal = stampSeal

    -- Death Notes Tallies (only shown on Death Notes tab)
    dossier.tallies = {}
    for t = 1, MAX_TALLY_ICONS_POSTER do
        local tex = poster:CreateTexture(nil, "ARTWORK")
        tex:SetSize(22, 22)
        tex:Hide()
        dossier.tallies[t] = tex
    end

    -- Multi-line detail body underneath portrait
    local detailBody = poster:CreateFontString(nil, "ARTWORK", "WDF_InkBody")
    detailBody:SetPoint("TOP", portraitBox, "BOTTOM", 0, -10)
    detailBody:SetWidth(326)
    detailBody:SetJustifyH("CENTER")
    detailBody:SetWordWrap(true)
    dossier.detailBody = detailBody

    local footerNote = poster:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    footerNote:SetPoint("BOTTOM", poster, "BOTTOM", 0, 10)
    footerNote:SetWidth(326)
    footerNote:SetJustifyH("CENTER")
    footerNote:SetWordWrap(true)
    dossier.footerNote = footerNote

    -- Bottom Action Buttons (2 slots below the poster)
    local act1 = CreateBookButton(dossier, 172, 26, "", true)
    act1:SetPoint("BOTTOMLEFT", dossier, "BOTTOMLEFT", 0, 4)
    act1:Hide()
    dossier.act1 = act1

    local act2 = CreateBookButton(dossier, 172, 26, "", false)
    act2:SetPoint("BOTTOMRIGHT", dossier, "BOTTOMRIGHT", 0, 4)
    act2:Hide()
    dossier.act2 = act2

    -- =========================================================================
    -- USER GUIDE TWO-PAGE SPREAD (Clean, Scannable & Simplified!)
    -- =========================================================================
    local function MakeGuideCard(parent, yTop, height, heading, bodyText)
        local card = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        card:SetSize(350, height)
        card:SetPoint("TOPLEFT", parent, "TOPLEFT", 2, yTop)
        if card.SetBackdrop then
            card:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Buttons\\WHITE8X8",
                edgeSize = 1,
            })
            card:SetBackdropColor(0.46, 0.31, 0.15, 0.12)
            card:SetBackdropBorderColor(0.42, 0.26, 0.12, 0.35)
        end

        local h = card:CreateFontString(nil, "ARTWORK", "WDF_InkHeading")
        h:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
        h:SetText(heading)

        local b = card:CreateFontString(nil, "ARTWORK", "WDF_InkBody")
        b:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4)
        b:SetWidth(330)
        b:SetJustifyH("LEFT")
        b:SetSpacing(3)
        b:SetText(bodyText)
        return card
    end

    local guideLeft = CreateFrame("Frame", nil, left)
    guideLeft:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -44)
    guideLeft:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0)

    MakeGuideCard(guideLeft, -2, 114, "HOW TO POST A BOUNTY (VERIFIED ONLY)",
        "• On Death: Set gold on your killer's popup.\n"
        .. "• Target Command: |cff7a1414/bounty <gold> [note]|r\n"
        .. "  Example: |cff5a3610/bounty 5 Camped STV|r\n"
        .. "• Death Notes / Wanted Board: Pledge or stack gold."
    )

    MakeGuideCard(guideLeft, -124, 96, "LIMITS & RULES",
        "• Max |cff7a14145 active bounties|r per player at once.\n"
        .. "• |cff7a14141 hour|r wait before cancelling an open bounty.\n"
        .. "• Open-World Azeroth only  •  First-come, first-served."
    )

    MakeGuideCard(guideLeft, -228, 72, "QUICK COMMANDS",
        "|cff7a1414/wdf|r  Open Ledger    •    |cff7a1414/bounty 5|r  Target Bounty\n"
        .. "|cff7a1414/wdf peer <Friend>|r  Sync    •    |cff7a1414/wdf scale 1.1|r  Size"
    )
    guideLeft:Hide()
    f.guideLeft = guideLeft

    local guideRight = CreateFrame("Frame", nil, right)
    guideRight:SetAllPoints(right)

    local grTitle = guideRight:CreateFontString(nil, "ARTWORK", "WDF_BookTitle")
    grTitle:SetPoint("TOPLEFT", guideRight, "TOPLEFT", 2, -2)
    grTitle:SetText("Seal of Trust")

    local grRule = guideRight:CreateTexture(nil, "ARTWORK")
    grRule:SetColorTexture(0.38, 0.24, 0.12, 0.55)
    grRule:SetSize(354, 1)
    grRule:SetPoint("TOPLEFT", guideRight, "TOPLEFT", 0, -36)

    MakeGuideCard(guideRight, -46, 98, "1. DIRECT GOLD MAIL PAYOUT",
        "• Bounty Hunter slays target -> contract locks + 24h starts.\n"
        .. "• Poster opens Mailbox & clicks |cff7a1414Pre-Fill Pay|r.\n"
        .. "• WDF verifies real gold left your wallet on Send."
    )

    MakeGuideCard(guideRight, -152, 86, "2. AUTO-VERIFIED LEADERBOARD",
        "• Bounty Hunter opens Mailbox -> WDF audits incoming gold.\n"
        .. "• Confirmed gold unlocks the Paid Leaderboard.\n"
        .. "• Unsent after 24h = automatic Suspension (no griefing)."
    )

    MakeGuideCard(guideRight, -246, 86, "3. REDEMPTION & FAIR PLAY",
        "• Missed a payment? Click |cff7a1414Redemption|r in Suspended\n"
        .. "  tab, then mail owed gold to restore posting.\n"
        .. "• Empty/short gold mail triggers a Suspension."
    )
    guideRight:Hide()
    f.guideRight = guideRight

    -- =========================================================================
    -- SETTINGS TWO-PAGE SPREAD (Left: Audio & Size | Right: Alerts & Sync)
    -- =========================================================================
    local function MakeSettingsCard(parent, yTop, height, heading)
        local card = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        card:SetSize(350, height)
        card:SetPoint("TOPLEFT", parent, "TOPLEFT", 2, yTop)
        if card.SetBackdrop then
            card:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Buttons\\WHITE8X8",
                edgeSize = 1,
            })
            card:SetBackdropColor(0.46, 0.31, 0.15, 0.12)
            card:SetBackdropBorderColor(0.42, 0.26, 0.12, 0.35)
        end
        local h = card:CreateFontString(nil, "ARTWORK", "WDF_InkHeading")
        h:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -8)
        h:SetText(heading)
        return card
    end

    local settingsLeft = CreateFrame("Frame", nil, left)
    settingsLeft:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -44)
    settingsLeft:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0)

    -- Card 1: Audio (Mute, Volume Slider, Alert Sound Picker + Test)
    local audioCard = MakeSettingsCard(settingsLeft, -2, 174, "AUDIO & ALERT SOUND")

    local muteBtn = CreateBookButton(audioCard, 156, 24, "Mute All Sounds", false)
    muteBtn:SetPoint("TOPLEFT", audioCard, "TOPLEFT", 10, -28)
    local muteStatusFS = audioCard:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    muteStatusFS:SetPoint("LEFT", muteBtn, "RIGHT", 10, 0)
    muteStatusFS:SetWidth(160)
    muteStatusFS:SetJustifyH("LEFT")
    muteBtn:SetScript("OnClick", function()
        local s = WDF.DB.GetSettings()
        s.soundMuted = not (s.soundMuted == true)
        if not s.soundMuted then WDF.PlayClickSound() end
        Book.Refresh()
    end)

    local volLbl = audioCard:CreateFontString(nil, "ARTWORK", "WDF_InkBody")
    volLbl:SetPoint("TOPLEFT", audioCard, "TOPLEFT", 10, -62)
    volLbl:SetText("Alert Volume: 100%")

    local volSlider = CreateFrame("Slider", "WDFSettingsVolumeSlider", audioCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    volSlider:SetSize(326, 16)
    volSlider:SetPoint("TOPLEFT", volLbl, "BOTTOMLEFT", 0, -6)
    volSlider:SetOrientation("HORIZONTAL")
    volSlider:SetMinMaxValues(0, 100)
    volSlider:SetValueStep(5)
    volSlider:SetObeyStepOnDrag(true)
    if volSlider.SetBackdrop then
        volSlider:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        volSlider:SetBackdropColor(0.24, 0.14, 0.08, 0.75)
        volSlider:SetBackdropBorderColor(0.62, 0.45, 0.20, 0.90)
    end
    local thumb = volSlider:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(16, 18)
    thumb:SetTexture(WDF.MEDIA .. "WaxSeal")
    volSlider:SetThumbTexture(thumb)
    volSlider:SetScript("OnValueChanged", function(_, value)
        local pct = math.floor(value + 0.5)
        WDF.DB.GetSettings().soundVolume = pct / 100
        volLbl:SetText("Alert Volume: " .. pct .. "%")
    end)
    volSlider:SetScript("OnMouseUp", function()
        WDF.PlayAlertSound(true)
    end)

    local sndLbl = audioCard:CreateFontString(nil, "ARTWORK", "WDF_InkBody")
    sndLbl:SetPoint("TOPLEFT", volSlider, "BOTTOMLEFT", 0, -10)
    sndLbl:SetText("Alert Sound:")

    local prevSndBtn = CreateBookButton(audioCard, 26, 24, "<", false)
    prevSndBtn:SetPoint("TOPLEFT", sndLbl, "BOTTOMLEFT", 0, -4)

    local sndBox = CreateFrame("Frame", nil, audioCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    sndBox:SetSize(206, 24)
    sndBox:SetPoint("LEFT", prevSndBtn, "RIGHT", 4, 0)
    if sndBox.SetBackdrop then
        sndBox:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        sndBox:SetBackdropColor(0.94, 0.89, 0.76, 0.65)
        sndBox:SetBackdropBorderColor(0.48, 0.34, 0.18, 0.80)
    end
    local sndNameFS = sndBox:CreateFontString(nil, "ARTWORK", "WDF_InkBody")
    sndNameFS:SetPoint("CENTER", sndBox, "CENTER", 0, 0)
    sndNameFS:SetWidth(196)
    sndNameFS:SetJustifyH("CENTER")

    local nextSndBtn = CreateBookButton(audioCard, 26, 24, ">", false)
    nextSndBtn:SetPoint("LEFT", sndBox, "RIGHT", 4, 0)

    local testSndBtn = CreateBookButton(audioCard, 56, 24, "Test", true)
    testSndBtn:SetPoint("LEFT", nextSndBtn, "RIGHT", 4, 0)

    local function CycleAlertSound(delta)
        local _, idx = WDF.GetAlertSoundOption()
        local total = #WDF.ALERT_SOUNDS
        local nextIdx = ((idx - 1 + delta) % total) + 1
        WDF.DB.GetSettings().alertSoundKey = WDF.ALERT_SOUNDS[nextIdx].key
        Book.Refresh()
        WDF.PlayAlertSound(true)
    end
    prevSndBtn:SetScript("OnClick", function() CycleAlertSound(-1) end)
    nextSndBtn:SetScript("OnClick", function() CycleAlertSound(1) end)
    testSndBtn:SetScript("OnClick", function() WDF.PlayAlertSound(true) end)

    -- Card 2: Book Size (Addon Scale — clean 4 preset buttons only!)
    local sizeCard = MakeSettingsCard(settingsLeft, -184, 86, "ADDON SIZE (BOOK SCALE)")

    local scaleLbl = sizeCard:CreateFontString(nil, "ARTWORK", "WDF_InkBody")
    scaleLbl:SetPoint("TOPLEFT", sizeCard, "TOPLEFT", 10, -26)
    scaleLbl:SetText("Current Size: 1.10x")

    local SCALE_PRESETS = {
        { label = "Small",  val = 0.90 },
        { label = "Normal", val = 1.10 },
        { label = "Large",  val = 1.30 },
        { label = "Huge",   val = 1.50 },
    }
    local scaleBtns = {}
    for i, sp in ipairs(SCALE_PRESETS) do
        local sb = CreateBookButton(sizeCard, 78, 24, sp.label, false)
        sb:SetPoint("TOPLEFT", sizeCard, "TOPLEFT", 10 + (i - 1) * 82, -50)
        sb._scaleVal = sp.val
        sb:SetScript("OnClick", function()
            WDF.PlayClickSound()
            Book.SetScale(sp.val)
            Book.Refresh()
        end)
        scaleBtns[i] = sb
    end

    settingsLeft:Hide()
    f.settingsLeft = settingsLeft

    -- Right Page of Settings: Alerts & Network Sync
    local settingsRight = CreateFrame("Frame", nil, right)
    settingsRight:SetAllPoints(right)

    local srTitle = settingsRight:CreateFontString(nil, "ARTWORK", "WDF_BookTitle")
    srTitle:SetPoint("TOPLEFT", settingsRight, "TOPLEFT", 2, -2)
    srTitle:SetText("Alerts & Network")

    local srRule = settingsRight:CreateTexture(nil, "ARTWORK")
    srRule:SetColorTexture(0.38, 0.24, 0.12, 0.55)
    srRule:SetSize(354, 1)
    srRule:SetPoint("TOPLEFT", settingsRight, "TOPLEFT", 0, -36)

    -- Card 1: Notification & UI Checkboxes
    local notifCard = MakeSettingsCard(settingsRight, -46, 152, "NOTIFICATIONS & INTERFACE")
    local settingChecks = {}
    local function AddSettingCheck(parent, yPos, label, getter, setter)
        local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
        cb:SetSize(22, 22)
        cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, yPos)
        local lbl = parent:CreateFontString(nil, "ARTWORK", "WDF_InkBody")
        lbl:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        lbl:SetWidth(308)
        lbl:SetJustifyH("LEFT")
        lbl:SetText(label)
        cb._getter = getter
        cb:SetScript("OnClick", function(self)
            setter(self:GetChecked() and true or false)
            WDF.PlayClickSound()
        end)
        table.insert(settingChecks, cb)
        return cb
    end

    AddSettingCheck(notifCard, -26, "Show Red Wax Seal Raid-Warning alerts",
        function() return WDF.DB.GetSettings().alertsEnabled ~= false end,
        function(v) WDF.DB.GetSettings().alertsEnabled = v end)
    AddSettingCheck(notifCard, -50, "Alert when new bounties are posted online",
        function() return WDF.DB.GetSettings().alertNewBounties ~= false end,
        function(v) WDF.DB.GetSettings().alertNewBounties = v end)
    AddSettingCheck(notifCard, -74, "Alert on ANY active Wanted target spotted",
        function() return WDF.DB.GetSettings().alertAllWantedSpotted ~= false end,
        function(v) WDF.DB.GetSettings().alertAllWantedSpotted = v end)
    AddSettingCheck(notifCard, -98, "Show Death Bounty Popup on PvP death",
        function() return WDF.DB.GetSettings().showDeathPopup ~= false end,
        function(v) WDF.DB.GetSettings().showDeathPopup = v end)
    AddSettingCheck(notifCard, -122, "Show Crimson Wax Seal minimap button",
        function() return not WDF.DB.GetSettings().minimapHidden end,
        function(v)
            if WDF.Minimap and WDF.Minimap.SetVisible then
                WDF.Minimap.SetVisible(v)
            else
                WDF.DB.GetSettings().minimapHidden = not v
            end
        end)

    -- Card 2: Network & Sync (Sync's new home!)
    local syncCard = MakeSettingsCard(settingsRight, -206, 140, "NETWORK & REGISTRY SYNC")

    local syncNowBtn = CreateBookButton(syncCard, 160, 26, "Refresh", true)
    syncNowBtn:SetPoint("TOPLEFT", syncCard, "TOPLEFT", 10, -28)
    syncNowBtn:SetScript("OnClick", function()
        WDF.PlayClickSound()
        if WDF.Comms and WDF.Comms.RequestSync then
            WDF.Comms.RequestSync(nil, true)
        end
    end)

    local testAlertBtn = CreateBookButton(syncCard, 160, 26, "Test Alert Banner", false)
    testAlertBtn:SetPoint("LEFT", syncNowBtn, "RIGHT", 10, 0)
    testAlertBtn:SetScript("OnClick", function()
        if WDF.Alerts then
            WDF.Alerts.ShowWantedSpotted("Grimfang Bloodaxe", 150000, "Stranglethorn Vale")
        end
    end)

    local peerBox = CreateFrame("EditBox", nil, syncCard, BackdropTemplateMixin and "BackdropTemplate" or nil)
    peerBox:SetSize(236, 22)
    peerBox:SetPoint("TOPLEFT", syncNowBtn, "BOTTOMLEFT", 0, -10)
    peerBox:SetAutoFocus(false)
    peerBox:SetFontObject("WDF_InkBody")
    peerBox:SetTextInsets(7, 7, 0, 0)
    if peerBox.SetBackdrop then
        peerBox:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        peerBox:SetBackdropColor(0.95, 0.90, 0.78, 0.65)
        peerBox:SetBackdropBorderColor(0.48, 0.34, 0.18, 0.80)
    end
    local peerHint = peerBox:CreateFontString(nil, "OVERLAY", "WDF_InkSmall")
    peerHint:SetPoint("LEFT", peerBox, "LEFT", 8, 0)
    peerHint:SetText("Pair online friend (Full Name)...")
    peerHint:SetTextColor(0.45, 0.34, 0.22, 0.75)
    peerBox:SetScript("OnTextChanged", function(self)
        if (self:GetText() or "") == "" then peerHint:Show() else peerHint:Hide() end
    end)
    peerBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local pairBtn = CreateBookButton(syncCard, 86, 22, "Pair & Sync", false)
    pairBtn:SetPoint("LEFT", peerBox, "RIGHT", 6, 0)
    local function DoPairFriend()
        local name = WDF.Trim(peerBox:GetText())
        if name == "" then
            WDF.Print("Enter a friend's full character name to pair and sync.")
            return
        end
        WDF.PlayClickSound()
        WDF.DB.AddKnownPeer(name)
        if WDF.Comms and WDF.Comms.RequestSync then
            WDF.Comms.RequestSync(name, true)
        end
        peerBox:SetText("")
        peerBox:ClearFocus()
        Book.Refresh()
    end
    pairBtn:SetScript("OnClick", DoPairFriend)
    peerBox:SetScript("OnEnterPressed", DoPairFriend)

    AddSettingCheck(syncCard, -92, "Join hidden WDFWantedNet server channel",
        function() return WDF.DB.GetSettings().autoJoinChannel ~= false end,
        function(v) WDF.DB.GetSettings().autoJoinChannel = v end)

    local netStatusFS = syncCard:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    netStatusFS:SetPoint("BOTTOMLEFT", syncCard, "BOTTOMLEFT", 10, 8)
    netStatusFS:SetWidth(330)
    netStatusFS:SetJustifyH("LEFT")

    settingsRight:Hide()
    f.settingsRight = settingsRight

    -- Helper to refresh all Settings controls cleanly when tab opens
    f.RefreshSettingsUI = function()
        local s = WDF.DB.GetSettings()
        local muted = s.soundMuted == true
        SetButtonCrimson(muteBtn, muted)
        muteBtn.label:SetText(muted and "MUTED (Unmute)" or "Mute All Sounds")
        muteStatusFS:SetText(muted and "|cff9e1414All WDF audio muted|r" or "|cff1a6e28WDF audio active|r")

        local volPct = math.floor(((tonumber(s.soundVolume) or 1.0) * 100) + 0.5)
        volSlider:SetValue(volPct)
        volLbl:SetText("Alert Volume: " .. volPct .. "%")

        local sndOpt, sndIdx = WDF.GetAlertSoundOption()
        sndNameFS:SetText(string.format("%s (%d/%d)", sndOpt.label, sndIdx, #WDF.ALERT_SOUNDS))

        local curScale = tonumber(s.bookScale) or 1.1
        scaleLbl:SetText(string.format("Current Size: %.2fx", curScale))
        for _, sb in ipairs(scaleBtns) do
            SetButtonCrimson(sb, math.abs(curScale - sb._scaleVal) < 0.04)
        end

        for _, cb in ipairs(settingChecks) do
            cb:SetChecked(cb._getter())
        end

        local openB, _, paidTotal = WDF.DB.GetSummaryCounts()
        local peers = WDF.DB.GetKnownPeers()
        netStatusFS:SetText(string.format("Active Bounties: %d  •  Paid: %d  •  Peers: %d  •  v%s",
            openB, paidTotal, #peers, WDF.VERSION))
    end

    RestorePosition(f)
    f:Hide()
    frame = f
    return frame
end

-- =============================================================================
-- RIGHT-PAGE RENDERERS FOR EACH TAB
-- =============================================================================
local function ResetDossierCommon(d)
    d:Show()
    d:SetAlpha(1)
    if not anim.active then
        d.scratch:Hide()
        d.stampSeal:Hide()
    end
    for i = 1, MAX_TALLY_ICONS_POSTER do d.tallies[i]:Hide() end
    d.act1:Hide()
    d.act2:Hide()
    d.act1:Enable()
    d.act2:Enable()
    d.factionIcon:Hide()
    d.crestBox:Hide()
    d.portraitBox:Show()
end

local function SetFactionAndClass(d, faction, classToken)
    local coords = classToken and CLASS_COORDS[classToken:upper()]
    if coords then
        d.crestTex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        d.crestBox:Show()
    else
        d.crestBox:Hide()
    end
    if faction == "Horde" then
        d.factionIcon:SetTexture("Interface\\TargetingFrame\\UI-PVP-Horde")
        d.factionIcon:Show()
    elseif faction == "Alliance" then
        d.factionIcon:SetTexture("Interface\\TargetingFrame\\UI-PVP-Alliance")
        d.factionIcon:Show()
    else
        d.factionIcon:Hide()
    end
end

local function RenderBoardDossier(group)
    local d = frame.dossier
    if not group then
        d:Hide()
        frame.rightEmpty.title:SetText("No Active Bounties")
        frame.rightEmpty.sub:SetText("Target an enemy player & type /bounty <gold>, pledge from Death Notes, or post when slain in open-world PvP.")
        frame.rightEmpty:Show()
        return
    end
    frame.rightEmpty:Hide()
    ResetDossierCommon(d)

    d.title:SetText(group.name)
    local r, g, b = WDF.GetParchmentClassColor(group.class)
    d.title:SetTextColor(r, g, b, 1)

    local parts = {}
    if group.level and group.level > 0 then table.insert(parts, "Lv " .. group.level) end
    if group.race and group.race ~= "" then table.insert(parts, group.race) end
    if group.className and group.className ~= "" then table.insert(parts, group.className) end
    if group.faction and group.faction ~= "" then table.insert(parts, group.faction) end
    d.sub:SetText(#parts > 0 and table.concat(parts, "  •  ") or "Open-World Wanted Outlaw")

    d.wantedHdr:SetText(group.isMostWanted and "— MOST WANTED —" or "— WANTED DEAD —")
    d.rewardBanner:SetText(WDF.FormatMoney(group.totalPot, false) .. " REWARD")

    ApplyRacePortrait(d.portraitTex, group)
    SetFactionAndClass(d, group.faction, group.class)

    -- Show top patrons + honesty ratings + notes
    local lines = {}
    local maxShow = math.min(#group.bounties, 2)
    for i = 1, maxShow do
        local bty = group.bounties[i]
        local h = WDF.DB.GetHonestyInfo(bty.posterName)
        local notePart = (bty.note and bty.note ~= "") and (" — \"" .. bty.note .. "\"") or ""
        table.insert(lines, string.format("%s (%s) • %s%s",
            bty.posterName, h.shortLabel, WDF.FormatMoney(bty.amountCopper, false), notePart))
    end
    if #group.bounties > maxShow then
        table.insert(lines, string.format("+ %d more stacked patron(s) on this head!", #group.bounties - maxShow))
    end
    d.detailBody:SetText(table.concat(lines, "\n"))

    d.footerNote:SetText(string.format("Last seen: %s (%s)  •  Open World Only  •  Direct Gold Mail",
        group.lastZone or "Azeroth", WDF.FormatAgo(group.lastSeenAt)))

    -- Action 1: Take / Track Bounty toggle
    local isTracked = WDF.DB.IsTargetTracked(group.key)
    SetButtonCrimson(d.act1, not isTracked)
    d.act1.label:SetText(isTracked and "Tracking (Click to Stop)" or "Take Bounty (Track)")
    d.act1:SetScript("OnClick", function()
        WDF.PlayClickSound()
        local newState = not WDF.DB.IsTargetTracked(group.key)
        WDF.DB.SetTargetTracked(group.key, newState)
        if newState then
            WDF.Print(string.format("Tracking |cffffd27d%s|r (%s). Slay them in Open-World Azeroth — the poster then has 24h to mail your gold!",
                group.name, WDF.FormatMoney(group.totalPot, true)))
        end
    end)
    d.act1:Show()

    -- Action 2: Add to Pot (+ Stack Bounty)
    SetButtonCrimson(d.act2, false)
    d.act2.label:SetText("Add Gold to Pot")
    d.act2:SetScript("OnClick", function()
        WDF.PlayClickSound()
        if WDF.DeathPopup and WDF.DeathPopup.ShowManual then
            WDF.DeathPopup.ShowManual(group.name, group)
        end
    end)
    d.act2:Show()
end

local function RenderContractDossier(b)
    local d = frame.dossier
    if not b then
        d:Hide()
        frame.rightEmpty.title:SetText("No Contracts Yet")
        frame.rightEmpty.sub:SetText("Take a bounty from the Wanted Board or post one of your own to track gold payouts here.")
        frame.rightEmpty:Show()
        return
    end
    frame.rightEmpty:Hide()
    ResetDossierCommon(d)

    local me = WDF.GetPlayerDisplayName()
    local isPoster = WDF.NamesMatch(b.posterName, me)
    local isKiller = b.killerName and WDF.NamesMatch(b.killerName, me)

    d.title:SetText(b.targetName .. "  (#" .. b.id .. ")")
    local r, g, bCol = WDF.GetParchmentClassColor(b.targetClass)
    d.title:SetTextColor(r, g, bCol, 1)

    local honesty = WDF.DB.GetHonestyInfo(b.posterName)
    d.sub:SetText(string.format("Poster: %s (%s)  •  Status: %s", b.posterName, honesty.shortLabel, b.status))

    local statusHdr = {
        OPEN = "— ACTIVE CONTRACT —",
        SLAIN = "— SLAIN · AWAITING PAY —",
        MAIL_SENT = "— GOLD SENT · IN TRANSIT —",
        PAID = "— PAID & SEALED —",
        UNPAID = "— UNPAID · SUSPENDED —",
    }
    d.wantedHdr:SetText(statusHdr[b.status] or "— CONTRACT —")
    d.rewardBanner:SetText(WDF.FormatMoney(b.amountCopper, false))

    ApplyRacePortrait(d.portraitTex, {
        race = b.targetRace, raceFile = b.targetRaceFile, sex = b.targetSex, class = b.targetClass
    })
    SetFactionAndClass(d, b.targetFaction, b.targetClass)

    local body = {}
    if b.killerName then
        table.insert(body, "Verified Killer: " .. b.killerName .. " (" .. (b.killZone or "Azeroth") .. ")")
        table.insert(body, "Seal of Trust: [S:" .. tostring(b.sealToken or "NONE") .. "]")
    else
        table.insert(body, "Last Seen: " .. (b.lastSeenZone or b.targetZone or "Azeroth"))
        if b.note and b.note ~= "" then
            table.insert(body, "Crime: \"" .. b.note .. "\"")
        end
    end

    if b.status == "SLAIN" then
        local remSec = WDF.DB.GetPayRemainingSec(b)
        table.insert(body, "|cff7a141424h Payment Timer: " .. WDF.FormatCountdown(remSec) .. " remaining|r")
        if isPoster then
            table.insert(body, "Open any Mailbox & click 'Pre-Fill Pay' to send gold directly to " .. (b.killerName or "bounty hunter") .. ".")
        elseif isKiller then
            table.insert(body, "Waiting for " .. b.posterName .. " to mail your gold (auto-suspends after 24h).")
        end
    elseif b.status == "MAIL_SENT" then
        table.insert(body, "|cff1a6e28Gold Mail Verified & In Transit!|r")
        if isKiller then
            table.insert(body, "Open your Mailbox once it arrives — WDF auto-seals the Leaderboard!")
        elseif isPoster then
            table.insert(body, "24h timer cleared. Awaiting " .. (b.killerName or "bounty hunter") .. "'s mailbox pickup.")
        end
    elseif b.status == "PAID" then
        table.insert(body, b.paidVia == "REDEMPTION"
            and "Settled via Redemption! Suspension lifted & logged to Leaderboard."
            or "Verified Paid! Recorded permanently on the Leaderboard.")
    elseif b.status == "UNPAID" then
        table.insert(body, isPoster
            and "24h expired — Posting Suspended. Click 'Redemption' below & visit a Mailbox to settle."
            or "24h expired — Excluded from Leaderboard & Poster suspended until redeemed.")
    end
    d.detailBody:SetText(table.concat(body, "\n"))
    d.footerNote:SetText("Contract #" .. b.id .. "  •  Created " .. WDF.FormatShortDate(b.createdAt))

    -- Contextual Buttons (NO manual 'Unpaid' button — strictly automatic after 24h!)
    if isPoster and b.status == "SLAIN" and MailFrame and MailFrame:IsShown() then
        SetButtonCrimson(d.act1, true)
        d.act1.label:SetText("Pre-Fill Pay Now")
        d.act1:SetScript("OnClick", function()
            WDF.PlayClickSound()
            if WDF.MailTrust then WDF.MailTrust.PreFillPaymentMail(b.id, false) end
        end)
        d.act1:Show()
    end

    if isKiller and (b.status == "SLAIN" or b.status == "MAIL_SENT") then
        SetButtonCrimson(d.act2, false)
        d.act2.label:SetText("Confirm Paid (Trade)")
        d.act2:SetScript("OnClick", function()
            local ok = WDF.DB.MarkBountyPaid(b.id, "MANUAL_CONFIRM")
            if ok then
                if WDF.Comms then WDF.Comms.BroadcastPaid(b, true) end
                if WDF.Alerts then WDF.Alerts.ShowBountyPaid(b) end
                WDF.Print("Confirmed paid for |cffffd700#" .. b.id .. "|r — logged to Leaderboard!")
            end
        end)
        d.act2:Show()
    elseif isPoster and b.status == "OPEN" then
        local cancelRem = WDF.DB.GetCancelRemainingSec(b)
        SetButtonCrimson(d.act1, true)
        if cancelRem > 0 then
            d.act1.label:SetText("Cancel in " .. WDF.FormatCountdown(cancelRem))
            d.act1:Disable()
        else
            d.act1.label:SetText("Cancel Unslain Bounty")
            d.act1:Enable()
            d.act1:SetScript("OnClick", function()
                local ok, err = WDF.DB.CancelOpenBounty(b.id, me)
                if ok then
                    if WDF.Comms then WDF.Comms.BroadcastCancel(b, true) end
                    WDF.Print("Cancelled unslain bounty #" .. b.id .. ".")
                else
                    WDF.Print("|cffff5555" .. tostring(err) .. "|r")
                end
            end)
        end
        d.act1:Show()

    elseif isPoster and b.status == "UNPAID" then
        local rep = WDF.DB.Ensure().reputation[b.posterKey]
        if not rep or (rep.fraudCount or 0) == 0 then
            SetButtonCrimson(d.act1, true)
            d.act1.label:SetText("Redemption (Pay Debt)")
            d.act1:SetScript("OnClick", function()
                WDF.PlayClickSound()
                local ok, res = WDF.DB.StartRedemption(b.id)
                if not ok then
                    WDF.Print("|cffff4444" .. tostring(res) .. "|r")
                    return
                end
                if MailFrame and MailFrame:IsShown() and WDF.MailTrust then
                    WDF.MailTrust.PreFillRedemptionMail(b.id)
                else
                    WDF.Print(string.format("|cffffd700REDEMPTION ARMED:|r Visit any Mailbox and click |cffffd700Pre-Fill Pay|r in the WDF panel to send %s to |cffffd27d%s|r and lift your suspension!",
                        WDF.FormatMoney(b.amountCopper, true), b.killerName or "the bounty hunter"))
                end
            end)
            d.act1:Show()
        end
    end
end

local function RenderLeaderboardDossier(item, rank)
    local d = frame.dossier
    if not item then
        d:Hide()
        if subFilter == "shame" then
            frame.rightEmpty.title:SetText("No Suspended Posters")
            frame.rightEmpty.sub:SetText("Posters with unsettled 24h unpaid contracts or payment mismatches appear here until resolved.")
        else
            frame.rightEmpty.title:SetText("Paid Leaderboard Empty")
            frame.rightEmpty.sub:SetText("Only bounties PAID & verified via the Seal of Trust appear on the Completed Leaderboard.")
        end
        frame.rightEmpty:Show()
        return
    end
    frame.rightEmpty:Hide()
    ResetDossierCommon(d)

    d.title:SetText("#" .. tostring(rank or 1) .. "  " .. (item.name or "Unknown"))
    d.title:SetTextColor(0.20, 0.09, 0.04, 1)

    if subFilter == "shame" then
        local rep = item.rep or {}
        local isFraud = (rep.fraudCount or 0) > 0
        local isMe = WDF.NamesMatch(item.name, WDF.GetPlayerDisplayName())
        local unpaidList = isMe and WDF.DB.GetUnpaidContractsForPoster(item.name) or {}

        d.sub:SetText(isFraud and "POSTING SUSPENDED (PAYMENT MISMATCH)" or "POSTING SUSPENDED (UNPAID 24h CONTRACT)")
        d.wantedHdr:SetText(isFraud and "— DISPUTED —" or "— UNPAID —")
        d.rewardBanner:SetText(item.metric or "SUSPENDED")
        d.portraitTex:SetTexture(WDF.MEDIA .. "WaxSeal")
        d.portraitTex:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        d.detailBody:SetText(string.format("Reason: %s\nRecorded by: %s\nDate: %s",
            rep.banReason or "Missed 24h payment", rep.bannedBy or "24h Auto-Timer", WDF.FormatShortDate(rep.bannedAt)))
        d.footerNote:SetText(isFraud
            and "Posting suspended due to short/empty payment mail."
            or "Missed payment? Click Redemption to mail owed gold and restore posting.")

        -- Redemption button for the banned poster themselves (missed-payment bans only!)
        if isMe and not isFraud and #unpaidList > 0 then
            local debt = unpaidList[1]
            SetButtonCrimson(d.act1, true)
            d.act1.label:SetText("Redemption (" .. WDF.FormatMoney(debt.amountCopper, false) .. ")")
            d.act1:SetScript("OnClick", function()
                WDF.PlayClickSound()
                local ok, res = WDF.DB.StartRedemption(debt.id)
                if not ok then
                    WDF.Print("|cffff4444" .. tostring(res) .. "|r")
                    return
                end
                if MailFrame and MailFrame:IsShown() and WDF.MailTrust then
                    WDF.MailTrust.PreFillRedemptionMail(debt.id)
                else
                    WDF.Print(string.format("|cffffd700REDEMPTION ARMED:|r Visit any Mailbox and click |cffffd700Pre-Fill Pay|r in the WDF panel to send %s to |cffffd27d%s|r and unlock your account!",
                        WDF.FormatMoney(debt.amountCopper, true), debt.killerName or "the bounty hunter"))
                end
            end)
            d.act1:Show()
        end
    else
        local modeTitle = subFilter == "outlaws" and "— MOST WANTED —"
            or (subFilter == "patrons" and "— HONORABLE PATRON —" or "— MASTER BOUNTY HUNTER —")
        d.sub:SetText(item.sub or "Verified Paid Record")
        d.wantedHdr:SetText(modeTitle)
        d.rewardBanner:SetText(WDF.FormatMoney(item.gold or 0, false))

        if subFilter == "outlaws" then
            ApplyRacePortrait(d.portraitTex, item)
            SetFactionAndClass(d, item.faction, item.class)
        else
            d.portraitTex:SetTexture(WDF.MEDIA .. "WaxSeal")
            d.portraitTex:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        end

        local honesty = WDF.DB.GetHonestyInfo(item.name)
        d.detailBody:SetText(string.format("%s\nHonesty Rating: %s\nLast Verified Activity: %s",
            item.sub or "", honesty.label, WDF.FormatShortDate(item.lastAt)))
        d.footerNote:SetText("Only Seal-of-Trust PAID bounties count toward the Leaderboard.")
    end
end

local function RenderDeathNoteDossier(entry)
    local d = frame.dossier
    if not entry then
        d:Hide()
        frame.rightEmpty.title:SetText("All Debts Paid")
        frame.rightEmpty.sub:SetText("No active personal grudges remain. Open-world PvP killers are automatically inscribed here.")
        frame.rightEmpty:Show()
        return
    end
    frame.rightEmpty:Hide()
    ResetDossierCommon(d)

    d.title:SetText(entry.name or "Unknown")
    local r, g, b = WDF.GetParchmentClassColor(entry.class)
    d.title:SetTextColor(r, g, b, 1)

    local parts = {}
    if entry.level and entry.level > 0 then table.insert(parts, "Lv " .. entry.level) end
    if entry.race and entry.race ~= "" then table.insert(parts, entry.race) end
    if entry.className and entry.className ~= "" then table.insert(parts, entry.className) end
    if entry.faction and entry.faction ~= "" then table.insert(parts, entry.faction) end
    d.sub:SetText(#parts > 0 and table.concat(parts, "  •  ") or "Sworn Enemy")

    d.wantedHdr:SetText("— SWORN ENEMY —")
    local deaths = entry.deathsToThem or 0
    d.rewardBanner:SetText(deaths == 1 and "KILLED YOU 1 TIME" or ("KILLED YOU " .. deaths .. " TIMES"))

    ApplyRacePortrait(d.portraitTex, entry)
    SetFactionAndClass(d, entry.faction, entry.class)

    RenderTallies(d.tallies, nil, deaths, 22, 3, d.poster, "BOTTOM", 0, 44, "center")
    d.detailBody:SetText("")
    d.footerNote:SetText(string.format("%s  (%s)", entry.lastZone or "Azeroth", WDF.FormatShortDate(entry.lastUpdated)))

    -- Escalate personal Death Note enemy straight onto the public Wanted Board!
    SetButtonCrimson(d.act1, true)
    d.act1.label:SetText("Post Public Bounty")
    d.act1:SetScript("OnClick", function()
        WDF.PlayClickSound()
        if WDF.DeathPopup and WDF.DeathPopup.ShowManual then
            WDF.DeathPopup.ShowManual(entry.name, entry)
        end
    end)
    d.act1:Show()

    SetButtonCrimson(d.act2, false)
    d.act2.label:SetText("Forgive / Erase")
    d.act2:SetScript("OnClick", function()
        WDF.PlayClickSound()
        WDF.DB.DeleteDeathNote(entry.key)
    end)
    d.act2:Show()
end

-- =============================================================================
-- MAIN REFRESH (DRIVES ALL 4 TABS CLEANLY)
-- =============================================================================
function Book.Refresh()
    if not frame then return end

    -- Highlight active bookmark tab
    for id, tb in pairs(frame.tabs) do
        SetButtonCrimson(tb, id == activeTab)
    end

    -- Configure header, search box vs sub-filter bar, and data list
    local items = {}
    local titleMap = {
        board = "Wanted Board",
        contracts = "My Contracts",
        leaderboard = "Paid Leaderboard",
        notes = "Death Notes",
        guide = "Bounty Hunter's Guide",
        settings = "Settings",
    }
    frame.bookTitle:SetText(titleMap[activeTab] or "Wanted Dead Forever")

    -- Dedicated 2-Page User Guide or Settings view
    if activeTab == "guide" or activeTab == "settings" then
        frame.searchBox:Hide()
        frame.zoneBtn:Hide()
        frame.filterBar:Hide()
        frame.emptyText:Hide()
        frame.prevBtn:Hide()
        frame.nextBtn:Hide()
        frame.pageLabel:Hide()
        for i = 1, ROWS_PER_PAGE do frame.rows[i]:Hide() end
        frame.dossier:Hide()
        frame.rightEmpty:Hide()
        if activeTab == "guide" then
            frame.settingsLeft:Hide()
            frame.settingsRight:Hide()
            frame.guideLeft:Show()
            frame.guideRight:Show()
        else
            frame.guideLeft:Hide()
            frame.guideRight:Hide()
            if frame.RefreshSettingsUI then frame.RefreshSettingsUI() end
            frame.settingsLeft:Show()
            frame.settingsRight:Show()
        end
        return
    end

    frame.guideLeft:Hide()
    frame.guideRight:Hide()
    frame.settingsLeft:Hide()
    frame.settingsRight:Hide()
    frame.prevBtn:Show()
    frame.nextBtn:Show()
    frame.pageLabel:Show()

    if activeTab == "board" or activeTab == "notes" then
        frame.searchBox:Show()
        frame.filterBar:Hide()
        if activeTab == "board" then
            frame.searchBox:SetWidth(220)
            frame.zoneBtn:Show()
            local zLbl
            if zoneFilter == "ALL" then
                zLbl = "Zone: All"
                SetButtonCrimson(frame.zoneBtn, false)
            elseif zoneFilter == "__CURRENT__" then
                zLbl = "Zone: Here"
                SetButtonCrimson(frame.zoneBtn, true)
            else
                zLbl = #zoneFilter > 13 and (zoneFilter:sub(1, 12) .. "..") or zoneFilter
                SetButtonCrimson(frame.zoneBtn, true)
            end
            frame.zoneBtn.label:SetText(zLbl)
            frame.searchHint:SetText("Search target, class, poster...")
            items = WDF.DB.GetGroupedActiveTargets(searchText, false, zoneFilter)
        else
            frame.searchBox:SetWidth(354)
            frame.zoneBtn:Hide()
            frame.searchHint:SetText("Search sworn enemy name, class, race, or zone...")
            items = WDF.DB.GetDeathNotesFiltered(searchText)
        end
    else
        frame.searchBox:Hide()
        frame.zoneBtn:Hide()
        frame.filterBar:Show()
        local defs
        if activeTab == "contracts" then
            defs = {
                { id = "all",    label = "All Mine",       w = 114 },
                { id = "hunter", label = "Bounty Hunter",  w = 122 },
                { id = "poster", label = "Posted",         w = 106 },
            }
            items = WDF.DB.GetMyContracts(subFilter)
        else
            defs = {
                { id = "hunters", label = "Bounty Hunters", w = 110 },
                { id = "outlaws", label = "Outlaws",        w = 70  },
                { id = "patrons", label = "Patrons",        w = 70  },
                { id = "shame",   label = "Suspended",      w = 86  },
            }
            items = WDF.DB.GetLeaderboard(subFilter)
        end
        local fx = 0
        for i = 1, 4 do
            local fb = frame.filterBar.btns[i]
            local def = defs[i]
            if def then
                fb:SetWidth(def.w or 84)
                fb:ClearAllPoints()
                fb:SetPoint("LEFT", frame.filterBar, "LEFT", fx, 0)
                fx = fx + (def.w or 84) + 6
                fb.label:SetText(def.label)
                SetButtonCrimson(fb, subFilter == def.id)
                fb:SetScript("OnClick", function()
                    WDF.PlayClickSound()
                    subFilter = def.id
                    currentPage = 1
                    selectedKey = nil
                    Book.Refresh()
                end)
                fb:Show()
            else
                fb:Hide()
            end
        end
    end

    local totalPages = math.max(1, math.ceil(#items / ROWS_PER_PAGE))
    if currentPage > totalPages then currentPage = totalPages end
    if currentPage < 1 then currentPage = 1 end

    -- Resolve selected item
    local selectedItem, selectedRank = nil, 1
    for idx, it in ipairs(items) do
        local k = (activeTab == "contracts") and it.id or it.key
        if k == selectedKey then
            selectedItem = it
            selectedRank = idx
            break
        end
    end
    if not selectedItem and #items > 0 then
        selectedItem = items[1]
        selectedRank = 1
        selectedKey = (activeTab == "contracts") and selectedItem.id or selectedItem.key
    end

    -- Render left-page rows
    local startIdx = (currentPage - 1) * ROWS_PER_PAGE
    for i = 1, ROWS_PER_PAGE do
        local row = frame.rows[i]
        local item = items[startIdx + i]
        for t = 1, MAX_TALLY_ICONS_ROW do row.tallies[t]:Hide() end
        row.overflow:Hide()

        if item then
            local k = (activeTab == "contracts") and item.id or item.key
            row.itemKey = k
            row.itemData = item
            if not anim.active or anim.key ~= k then
                row:SetAlpha(1)
                row.scratch:Hide()
            end

            if k == selectedKey then
                row.bg:SetColorTexture(0.55, 0.36, 0.14, 0.25)
            else
                row.bg:SetColorTexture(0.46, 0.30, 0.14, 0)
            end

            if activeTab == "board" then
                local cr, cg, cb = WDF.GetParchmentClassColor(item.class)
                row.dot:SetColorTexture(cr, cg, cb, 0.95)
                local prefix = ""
                if item.isMostWanted then
                    prefix = "|cffb81010[MOST WANTED]|r "
                elseif item.tracked then
                    prefix = "|cff8a2414[TRACK]|r "
                end
                row.nameFS:SetText(prefix .. item.name)
                row.subFS:SetText(string.format("%s  •  %d %s",
                    item.lastZone or "Azeroth", #item.bounties, #item.bounties == 1 and "patron" or "patrons"))
                row.rightFS:SetText(WDF.FormatMoney(item.totalPot, false))
                row.rightFS:SetTextColor(0.55, 0.34, 0.02, 1)
                row.rightFS:Show()

            elseif activeTab == "contracts" then
                local stColor = {
                    OPEN = { 0.45, 0.30, 0.10 },
                    SLAIN = { 0.12, 0.50, 0.18 },
                    MAIL_SENT = { 0.14, 0.38, 0.55 },
                    PAID = { 0.50, 0.35, 0.04 },
                    UNPAID = { 0.65, 0.08, 0.08 },
                }
                local c = stColor[item.status] or { 0.4, 0.2, 0.1 }
                row.dot:SetColorTexture(c[1], c[2], c[3], 0.95)
                row.nameFS:SetText(item.targetName)
                row.subFS:SetText(string.format("#%s  •  %s  •  Poster: %s", item.id, item.status, item.posterName))
                row.rightFS:SetText(WDF.FormatMoney(item.amountCopper, false))
                row.rightFS:SetTextColor(c[1], c[2], c[3], 1)
                row.rightFS:Show()

            elseif activeTab == "leaderboard" then
                local rankNum = startIdx + i
                if subFilter == "shame" then
                    row.dot:SetColorTexture(0.68, 0.06, 0.06, 0.95)
                else
                    row.dot:SetColorTexture(0.62, 0.44, 0.08, 0.95)
                end
                row.nameFS:SetText(string.format("#%d  %s", rankNum, item.name or "Unknown"))
                row.subFS:SetText(item.sub or "")
                row.rightFS:SetText(item.metric or "")
                if subFilter == "shame" then
                    row.rightFS:SetTextColor(0.66, 0.08, 0.08, 1)
                else
                    row.rightFS:SetTextColor(0.55, 0.34, 0.02, 1)
                end
                row.rightFS:Show()

            elseif activeTab == "notes" then
                local cr, cg, cb = WDF.GetParchmentClassColor(item.class)
                row.dot:SetColorTexture(cr, cg, cb, 0.95)
                row.nameFS:SetText(item.name or "Unknown")
                row.subFS:SetText(item.lastZone or "Azeroth")
                row.rightFS:Hide()
                local deaths = item.deathsToThem or 0
                local pad = deaths > (MAX_TALLY_ICONS_ROW * 5) and -26 or -6
                RenderTallies(row.tallies, row.overflow, deaths, 18, 2, row, "RIGHT", pad, 0, "right")
            end

            row:Show()
        else
            row.itemKey = nil
            row.itemData = nil
            row:Hide()
        end
    end

    if #items == 0 then
        local emptyMsgs = {
            board = "No open bounties on the registry yet.\n\nTarget an enemy player & type /bounty <gold>, or post from your Death Popup or Death Notes.",
            contracts = "No contracts match this filter yet.",
            leaderboard = subFilter == "shame"
                and "No suspended or unpaid contract records."
                or "No paid bounties on the Leaderboard yet.\n\nComplete a bounty and verify gold mail receipt to appear here!",
            notes = "No sworn enemies yet.\n\nOpen-world PvP killers are inscribed here automatically.",
        }
        frame.emptyText:SetText(emptyMsgs[activeTab] or "")
        frame.emptyText:Show()
    else
        frame.emptyText:Hide()
    end

    frame.pageLabel:SetText(string.format("Page %d / %d  •  %d Total", currentPage, totalPages, #items))
    if currentPage <= 1 then frame.prevBtn:Disable() else frame.prevBtn:Enable() end
    if currentPage >= totalPages then frame.nextBtn:Disable() else frame.nextBtn:Enable() end

    -- Render Right Page
    if activeTab == "board" then
        RenderBoardDossier(selectedItem)
    elseif activeTab == "contracts" then
        RenderContractDossier(selectedItem)
    elseif activeTab == "leaderboard" then
        RenderLeaderboardDossier(selectedItem, selectedRank)
    elseif activeTab == "notes" then
        RenderDeathNoteDossier(selectedItem)
    end
end

function Book.IsShown()
    return frame and frame:IsShown() or false
end

function Book.Show()
    if WDF.DB and WDF.DB.ProcessOverdueBounties then
        WDF.DB.ProcessOverdueBounties()
    end
    local f = BuildFrame()
    Book.Refresh()
    if not f:IsShown() then WDF.PlayBookOpenSound() end
    f:Show()
    if activeTab == "notes" then
        Book.RunPendingEraseAnimations()
    end
end

function Book.Hide()
    if frame and frame:IsShown() then
        WDF.PlayBookCloseSound()
        frame:Hide()
    end
end

function Book.Toggle()
    if frame and frame:IsShown() then Book.Hide() else Book.Show() end
end

function Book.OpenTab(tabId, keyToSelect)
    activeTab = tabId or "board"
    currentPage = 1
    if keyToSelect then selectedKey = keyToSelect end
    if activeTab == "contracts" then subFilter = "all"
    elseif activeTab == "leaderboard" then subFilter = "hunters" end
    Book.Show()
end

function Book.SetScale(scale)
    scale = tonumber(scale) or 1.1
    if scale < 0.75 then scale = 0.75 elseif scale > 2.5 then scale = 2.5 end
    WDF.DB.GetSettings().bookScale = scale
    if frame then
        frame:SetScale(scale)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        SavePosition(frame)
    end
end

WDF.OnDataChanged(function()
    if frame and frame:IsShown() and not anim.active then
        Book.Refresh()
    end
end)
