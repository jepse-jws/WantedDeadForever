-- On-Death "Set Bounty on Killer?" Popup + Manual "Post Bounty" Dialog
local _, WDF = ...

local DeathPopup = {}
WDF.DeathPopup = DeathPopup

local popup
local currentTargetInfo = nil
local isManualMode = false

local PRESET_GOLD = { 1, 2, 5, 10, 25 }

local function StyleButton(btn, crimson)
    if btn.SetBackdrop then
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
    end
    btn._baseR = crimson and 0.48 or 0.20
    btn._baseG = crimson and 0.09 or 0.14
    btn._baseB = crimson and 0.09 or 0.10
    btn._hoverR = crimson and 0.64 or 0.32
    btn._hoverG = crimson and 0.13 or 0.21
    btn._hoverB = crimson and 0.13 or 0.14

    if btn.SetBackdropColor then
        btn:SetBackdropColor(btn._baseR, btn._baseG, btn._baseB, 0.95)
        btn:SetBackdropBorderColor(0.76, 0.58, 0.25, 0.95)
    end
    btn:SetScript("OnEnter", function(self)
        if self:IsEnabled() and self.SetBackdropColor then
            self:SetBackdropColor(self._hoverR, self._hoverG, self._hoverB, 1)
            self:SetBackdropBorderColor(0.95, 0.78, 0.36, 1)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if self.SetBackdropColor then
            self:SetBackdropColor(self._baseR, self._baseG, self._baseB, 0.95)
            self:SetBackdropBorderColor(0.76, 0.58, 0.25, 0.95)
        end
    end)
end

local function EnsurePopup()
    if popup then return popup end

    local f = CreateFrame("Frame", "WDFDeathBountyPopup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(376, 300)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 70)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if UISpecialFrames then
        table.insert(UISpecialFrames, "WDFDeathBountyPopup")
    end

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
            edgeSize = 22,
            insets = { left = 6, right = 6, top = 6, bottom = 6 },
        })
        f:SetBackdropColor(0.11, 0.07, 0.05, 0.96)
    end

    -- Top-right 'X' close button (for players who don't use ESC)
    local closeBtn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    closeBtn:SetSize(24, 24)
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -12)
    StyleButton(closeBtn, true)
    closeBtn.lbl = closeBtn:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
    closeBtn.lbl:SetPoint("CENTER")
    closeBtn.lbl:SetText("X")
    closeBtn:SetScript("OnClick", function()
        WDF.PlayClickSound()
        f:Hide()
    end)
    f.closeBtn = closeBtn

    -- Top Wax Seal & Title
    local seal = f:CreateTexture(nil, "OVERLAY")
    seal:SetSize(52, 52)
    seal:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -12)
    seal:SetTexture(WDF.MEDIA .. "WaxSeal")

    local hdr = f:CreateFontString(nil, "ARTWORK", "WDF_RaidWarnTarget")
    hdr:SetPoint("LEFT", seal, "RIGHT", 10, 6)
    hdr:SetWidth(250)
    hdr:SetJustifyH("LEFT")
    hdr:SetText("SET A BOUNTY")
    hdr:SetTextColor(1.0, 0.82, 0.34)
    f.hdr = hdr

    local sub = f:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    sub:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 0, -2)
    sub:SetWidth(256)
    sub:SetJustifyH("LEFT")
    sub:SetTextColor(0.84, 0.78, 0.68)
    f.sub = sub

    -- Divider
    local rule = f:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(0.70, 0.50, 0.22, 0.45)
    rule:SetSize(340, 1)
    rule:SetPoint("TOP", f, "TOP", 0, -68)

    -- Verified Target Display (Read-Only — prevents fake or typo names!)
    local targetLbl = f:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    targetLbl:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -78)
    targetLbl:SetText("VERIFIED TARGET:")
    targetLbl:SetTextColor(0.92, 0.78, 0.46)

    local targetCard = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    targetCard:SetSize(336, 26)
    targetCard:SetPoint("TOPLEFT", targetLbl, "BOTTOMLEFT", 0, -4)
    if targetCard.SetBackdrop then
        targetCard:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        targetCard:SetBackdropColor(0.16, 0.09, 0.06, 0.94)
        targetCard:SetBackdropBorderColor(0.68, 0.50, 0.22, 0.95)
    end
    local targetNameFS = targetCard:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
    targetNameFS:SetPoint("LEFT", targetCard, "LEFT", 10, 0)
    targetNameFS:SetWidth(316)
    targetNameFS:SetJustifyH("LEFT")
    targetNameFS:SetTextColor(1.0, 0.86, 0.42)
    f.targetCard = targetCard
    f.targetNameFS = targetNameFS

    -- Gold Reward Presets + Custom Box
    local rewardLbl = f:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    rewardLbl:SetPoint("TOPLEFT", targetCard, "BOTTOMLEFT", 0, -10)
    rewardLbl:SetText("GOLD REWARD (Sent via Verified Mail after kill):")
    rewardLbl:SetTextColor(0.92, 0.78, 0.46)

    f.presetBtns = {}
    for i, gVal in ipairs(PRESET_GOLD) do
        local pb = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        pb:SetSize(44, 22)
        pb:SetPoint("TOPLEFT", rewardLbl, "BOTTOMLEFT", (i - 1) * 48, -5)
        StyleButton(pb, false)
        pb.lbl = pb:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
        pb.lbl:SetPoint("CENTER")
        pb.lbl:SetText(gVal .. "g")
        pb:SetScript("OnClick", function()
            WDF.PlayClickSound()
            f.goldBox:SetText(tostring(gVal))
        end)
        f.presetBtns[i] = pb
    end

    local goldBox = CreateFrame("EditBox", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    goldBox:SetSize(84, 22)
    goldBox:SetPoint("LEFT", f.presetBtns[#PRESET_GOLD], "RIGHT", 10, 0)
    goldBox:SetAutoFocus(false)
    goldBox:SetNumeric(false)
    goldBox:SetFontObject("WDF_GoldButton")
    goldBox:SetTextInsets(6, 18, 0, 0)
    goldBox:SetText("1")
    if goldBox.SetBackdrop then
        goldBox:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        goldBox:SetBackdropColor(0.06, 0.04, 0.03, 0.92)
        goldBox:SetBackdropBorderColor(0.75, 0.58, 0.22, 0.95)
    end
    local gSuffix = goldBox:CreateFontString(nil, "OVERLAY", "WDF_GoldButton")
    gSuffix:SetPoint("RIGHT", goldBox, "RIGHT", -5, 0)
    gSuffix:SetText("|cffffd700g|r")
    goldBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    goldBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.goldBox = goldBox

    -- Optional Crime / Note
    local noteLbl = f:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    noteLbl:SetPoint("TOPLEFT", f.presetBtns[1], "BOTTOMLEFT", 0, -10)
    noteLbl:SetText("CRIME / NOTE (Optional):")
    noteLbl:SetTextColor(0.92, 0.78, 0.46)

    local noteBox = CreateFrame("EditBox", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    noteBox:SetSize(336, 24)
    noteBox:SetPoint("TOPLEFT", noteLbl, "BOTTOMLEFT", 0, -4)
    noteBox:SetAutoFocus(false)
    noteBox:SetMaxLetters(68)
    noteBox:SetFontObject("WDF_GoldButton")
    noteBox:SetTextInsets(8, 8, 0, 0)
    if noteBox.SetBackdrop then
        noteBox:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        noteBox:SetBackdropColor(0.06, 0.04, 0.03, 0.92)
        noteBox:SetBackdropBorderColor(0.55, 0.40, 0.20, 0.85)
    end
    noteBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    noteBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.noteBox = noteBox

    -- Status / Error / Ban Notice line
    local statusFS = f:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    statusFS:SetPoint("TOPLEFT", noteBox, "BOTTOMLEFT", 0, -8)
    statusFS:SetWidth(336)
    statusFS:SetJustifyH("CENTER")
    statusFS:SetText("")
    f.statusFS = statusFS

    -- Centered Primary Action Button (no 'Death Note Only' button — target is already inscribed!)
    local postBtn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    postBtn:SetSize(188, 28)
    postBtn:SetPoint("BOTTOM", f, "BOTTOM", 0, 16)
    StyleButton(postBtn, true)
    postBtn.lbl = postBtn:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
    postBtn.lbl:SetPoint("CENTER")
    postBtn.lbl:SetText("Set Bounty")
    f.postBtn = postBtn

    postBtn:SetScript("OnClick", function()
        if not currentTargetInfo or not currentTargetInfo.name or currentTargetInfo.name == "" then
            f.statusFS:SetText("|cffff5555No verified enemy target selected.|r")
            return
        end
        local tName = WDF.Trim(currentTargetInfo.name)
        local goldNum = tonumber(f.goldBox:GetText())
        if not goldNum or goldNum <= 0 then
            f.statusFS:SetText("|cffff5555Enter a valid gold amount (e.g. 5 or 0.5).|r")
            return
        end
        local copper = math.floor(goldNum * 10000 + 0.5)
        local noteText = WDF.Trim(f.noteBox:GetText())

        local bounty, err = WDF.DB.CreateBounty({
            targetName = tName,
            targetInfo = currentTargetInfo,
            amountCopper = copper,
            note = noteText,
        })
        if not bounty then
            f.statusFS:SetText("|cffff4444" .. tostring(err) .. "|r")
            return
        end

        -- Hardware click -> broadcasts over GUILD/PARTY/FRIENDS AND custom channel!
        if WDF.Comms then
            WDF.Comms.BroadcastBounty(bounty, true)
        end
        WDF.PlaySealStampSound()
        WDF.Print(string.format("Posted Bounty |cffffd700#%s|r: %s on |cffffd27d%s|r! Broadcasted to WDF bounty hunters.",
            bounty.id, WDF.FormatMoney(bounty.amountCopper, true), bounty.targetName))
        f:Hide()
    end)

    f:Hide()
    popup = f
    return f
end

local function FormatTargetLine(info)
    if not info or not info.name then return "Unknown" end
    local parts = { info.name }
    local meta = {}
    if info.level and info.level > 0 then table.insert(meta, "Lv " .. info.level) end
    if info.race and info.race ~= "" then table.insert(meta, info.race) end
    if info.className and info.className ~= "" then table.insert(meta, info.className) end
    if #meta > 0 then
        table.insert(parts, "|cffb5a48a(" .. table.concat(meta, " ") .. ")|r")
    end
    return table.concat(parts, "  ")
end

local function ApplyBanState(f)
    local me = WDF.GetPlayerDisplayName()
    local banned, reason = WDF.DB.IsBanned(me)
    local activeCount = WDF.DB.GetPosterActiveCount(me)
    if banned then
        f.postBtn:Disable()
        f.postBtn.lbl:SetText("SUSPENDED (UNPAID)")
        f.statusFS:SetText("|cffff3333SUSPENDED: " .. tostring(reason or "Unpaid contract") .. " — Use Redemption in Leaderboard -> Suspended.|r")
    elseif activeCount >= WDF.DB.MAX_ACTIVE_BOUNTIES then
        f.postBtn:Disable()
        f.postBtn.lbl:SetText("LIMIT REACHED (5/5)")
        f.statusFS:SetText("|cffff7744Max 5 active bounties allowed at a time.|r")
    else
        f.postBtn:Enable()
        f.postBtn.lbl:SetText("Set Bounty")
        f.statusFS:SetText(string.format("|cffb5a48aActive: %d/%d  •  1h cancel wait  •  24h to mail gold after kill.|r",
            activeCount, WDF.DB.MAX_ACTIVE_BOUNTIES))
    end
end

function DeathPopup.ShowForKiller(killerInfo, noteEntry, wasReopened)
    local f = EnsurePopup()
    isManualMode = false
    currentTargetInfo = killerInfo or {}
    if not currentTargetInfo.name and noteEntry then
        currentTargetInfo.name = noteEntry.name
    end

    local zone = currentTargetInfo.zone or WDF.GetCurrentZone()
    local kills = noteEntry and noteEntry.deathsToThem or 1

    f.hdr:SetText(wasReopened and "GRUDGE RE-OPENED!" or "YOU WERE SLAIN!")
    f.sub:SetText(string.format("Inscribed in Death Notes (%d %s) • %s", kills, kills == 1 and "kill" or "kills", zone))
    f.targetNameFS:SetText(FormatTargetLine(currentTargetInfo))
    f.goldBox:SetText("1")
    f.noteBox:SetText("Killed me in " .. zone)
    ApplyBanState(f)
    f:Show()
end

-- Show popup for a verified target (from Death Notes, Wanted Board stack, or current target)
function DeathPopup.ShowForVerifiedTarget(targetInfo, headerText)
    if type(targetInfo) ~= "table" or not targetInfo.name or targetInfo.name == "" then
        WDF.Print("Target a hostile player and use |cffffd27d/bounty <gold>|r, or pledge from Death Notes / Wanted Board.")
        return
    end
    local f = EnsurePopup()
    isManualMode = true
    currentTargetInfo = targetInfo

    f.hdr:SetText(headerText or "PLEDGE BOUNTY CONTRACT")
    f.sub:SetText("Verified Enemy Target • Open-World Azeroth • Direct Gold Mail")
    f.targetNameFS:SetText(FormatTargetLine(currentTargetInfo))
    f.goldBox:SetText("1")
    f.noteBox:SetText("")
    ApplyBanState(f)
    f:Show()
end

function DeathPopup.ShowForCurrentTarget()
    if WDF.Tracker and WDF.Tracker.IsOpenWorld and not WDF.Tracker.IsOpenWorld() then
        WDF.Print("|cffff5555Bounties can only be set in Open-World Azeroth.|r")
        return
    end
    local inspected = WDF.Tracker and WDF.Tracker.InspectUnit and WDF.Tracker.InspectUnit("target", false) or nil
    if not inspected then
        WDF.Print("No enemy player targeted. Target a hostile player and use |cffffd27d/bounty <gold> [note]|r, or pledge from Death Notes / Wanted Board.")
        return
    end
    DeathPopup.ShowForVerifiedTarget(inspected, "BOUNTY ON TARGET")
end

-- Backwards-compatible alias for Death Notes / Wanted Board buttons
function DeathPopup.ShowManual(prefillName, prefillInfo)
    if type(prefillInfo) == "table" and prefillInfo.name then
        DeathPopup.ShowForVerifiedTarget(prefillInfo, "PLEDGE BOUNTY CONTRACT")
    elseif type(prefillName) == "string" and prefillName ~= "" then
        DeathPopup.ShowForVerifiedTarget({ name = prefillName, zone = WDF.GetCurrentZone() }, "PLEDGE BOUNTY CONTRACT")
    else
        DeathPopup.ShowForCurrentTarget()
    end
end
