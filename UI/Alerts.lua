-- Raid-Warning Style Floating Notifications with Red Round Wax Seal (NO beige parchment!)
-- Plus Multi-Attacker Killer Picker fallback for WoW Forever.
local _, WDF = ...

local Alerts = {}
WDF.Alerts = Alerts

local raidAlert
local pickerFrame

-- =============================================================================
-- RED ROUND WAX SEAL + RAID WARNING STYLE FLOATING NOTIFICATION
-- =============================================================================
local function EnsureRaidAlert()
    if raidAlert then return raidAlert end

    local f = CreateFrame("Frame", "WDFRaidWarnAlert", UIParent)
    f:SetSize(560, 156)
    f:SetPoint("TOP", UIParent, "TOP", 0, -135)
    f:SetFrameStrata("HIGH")
    f:SetAlpha(0)
    f:Hide()

    -- Prominent Red Round Wax Seal stamping down at top-center (no box/parchment behind it!)
    local seal = f:CreateTexture(nil, "OVERLAY")
    seal:SetSize(74, 74)
    seal:SetPoint("TOP", f, "TOP", 0, 0)
    seal:SetTexture(WDF.MEDIA .. "WaxSeal")
    f.seal = seal

    -- Bold Raid-Warning style header
    local title = f:CreateFontString(nil, "ARTWORK", "WDF_RaidWarnTitle")
    title:SetPoint("TOP", seal, "BOTTOM", 0, -4)
    title:SetWidth(540)
    title:SetJustifyH("CENTER")
    f.title = title

    -- Target Name prominently displayed below header
    local target = f:CreateFontString(nil, "ARTWORK", "WDF_RaidWarnTarget")
    target:SetPoint("TOP", title, "BOTTOM", 0, -2)
    target:SetWidth(540)
    target:SetJustifyH("CENTER")
    f.target = target

    -- Crisp subtitle (Gold pot / Zone / Instruction)
    local sub = f:CreateFontString(nil, "ARTWORK", "WDF_RaidWarnSub")
    sub:SetPoint("TOP", target, "BOTTOM", 0, -3)
    sub:SetWidth(540)
    sub:SetJustifyH("CENTER")
    f.sub = sub

    f.phase = "idle"
    f.phaseTime = 0
    f.holdDuration = 4.0
    f.onClickTab = "board"
    f.onClickKey = nil

    f:SetScript("OnUpdate", function(self, elapsed)
        self.phaseTime = self.phaseTime + elapsed
        if self.phase == "stamp" then
            -- Punchy wax-seal stamp impact (0.20s): scales 1.65 -> 1.0
            local t = math.min(1, self.phaseTime / 0.20)
            local ease = 1 - (1 - t) * (1 - t)
            local sz = 74 * (1.65 - 0.65 * ease)
            self.seal:SetSize(sz, sz)
            self:SetAlpha(math.min(1, t * 1.45))
            if t >= 1 then
                self.seal:SetSize(74, 74)
                self:SetAlpha(1)
                self.phase = "hold"
                self.phaseTime = 0
            end
        elseif self.phase == "hold" then
            if self.phaseTime >= self.holdDuration then
                self.phase = "out"
                self.phaseTime = 0
            end
        elseif self.phase == "out" then
            local a = math.max(0, 1 - (self.phaseTime / 0.65))
            self:SetAlpha(a)
            if a <= 0 then
                self.phase = "idle"
                self:Hide()
            end
        end
    end)

    f:EnableMouse(true)
    f:SetScript("OnMouseUp", function(self)
        self.phase = "out"
        self.phaseTime = 0
        if WDF.Book and WDF.Book.OpenTab then
            WDF.Book.OpenTab(self.onClickTab or "board", self.onClickKey)
        end
    end)

    raidAlert = f
    return f
end

local function FireAlert(titleText, tr, tg, tb, targetText, subText, holdSec, soundFn, openTab, openKey)
    local settings = WDF.DB.GetSettings()
    if settings.alertsEnabled == false then return end

    local f = EnsureRaidAlert()
    f.title:SetText(titleText or "")
    f.title:SetTextColor(tr or 1.0, tg or 0.22, tb or 0.16, 1)
    f.target:SetText(targetText or "")
    f.sub:SetText(subText or "")
    f.holdDuration = holdSec or 4.0
    f.onClickTab = openTab or "board"
    f.onClickKey = openKey
    f.phase = "stamp"
    f.phaseTime = 0
    f:Show()

    if settings.alertSound ~= false and type(soundFn) == "function" then
        soundFn()
    end
end

function Alerts.ShowWantedSpotted(targetName, totalPotCopper, zone)
    local potStr = totalPotCopper and totalPotCopper > 0 and (WDF.FormatMoney(totalPotCopper, true) .. " Bounty") or "Wanted Outlaw"
    local sub = potStr .. (zone and zone ~= "" and ("  •  " .. zone) or "")
    FireAlert("WANTED TARGET SPOTTED", 1.0, 0.20, 0.14, targetName, sub, 4.4, WDF.PlayAlertSound, "board", WDF.MakeKey(targetName))
end

function Alerts.ShowGrudgeSpotted(noteEntry)
    if not noteEntry then return end
    local d = noteEntry.deathsToThem or 0
    local sub = (d == 1 and "Killed you 1 time" or ("Killed you " .. d .. " times")) .. "  •  Death Notes"
    FireAlert("SWORN ENEMY SPOTTED", 1.0, 0.22, 0.16, noteEntry.name, sub, 4.2, WDF.PlayAlertSound, "notes", noteEntry.key)
end

function Alerts.ShowNewBounty(bounty)
    if not bounty then return end
    local sub = string.format("%s  •  %s  •  Posted by %s",
        WDF.FormatMoney(bounty.amountCopper, true),
        bounty.targetZone or "Azeroth",
        bounty.posterName or "Unknown")
    FireAlert("NEW BOUNTY POSTED", 1.0, 0.78, 0.22, bounty.targetName, sub, 4.6, WDF.PlayAlertSound, "board", bounty.targetKey)
end

function Alerts.ShowKillClaimed(targetName, claimedList)
    local total = 0
    for _, b in ipairs(claimedList or {}) do
        total = total + (b.amountCopper or 0)
    end
    local sub = string.format("%s Claimed — Poster has 24h to Mail Your Gold!", WDF.FormatMoney(total, true))
    FireAlert("BOUNTY SLAIN!", 0.30, 0.95, 0.42, targetName, sub, 5.0, WDF.PlaySealStampSound, "contracts", nil)
end

function Alerts.ShowPosterKillNotice(bounty)
    if not bounty then return end
    local sub = string.format("Slain by %s — Visit a Mailbox within 24h to Send %s",
        bounty.killerName or "Bounty Hunter", WDF.FormatMoney(bounty.amountCopper, true))
    FireAlert("YOUR BOUNTY WAS SLAIN!", 0.35, 0.92, 0.48, bounty.targetName, sub, 5.2, WDF.PlaySealStampSound, "contracts", nil)
end

function Alerts.ShowBountyPaid(bounty)
    if not bounty then return end
    local sub = string.format("%s Verified & Sealed — Recorded on Leaderboard!", WDF.FormatMoney(bounty.amountCopper, true))
    FireAlert("BOUNTY PAID & SEALED", 1.0, 0.84, 0.22, bounty.targetName, sub, 4.6, WDF.PlayGoldSound, "leaderboard", nil)
end

function Alerts.ShowDeathNoteRevenge(entry)
    if not entry then return end
    FireAlert("DEBT PAID!", 0.35, 0.92, 0.48, entry.name, "Open Death Notes to watch them crossed off", 3.8, WDF.PlaySealStampSound, "notes", entry.key)
end

-- =============================================================================
-- MULTI-ATTACKER KILLER PICKER (Only if Forever hides who dealt the killing blow)
-- =============================================================================
local function EnsurePicker()
    if pickerFrame then return pickerFrame end

    local f = CreateFrame("Frame", "WDFKillerPicker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(330, 190)
    f:SetPoint("TOP", UIParent, "TOP", 0, -240)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
            edgeSize = 20,
            insets = { left = 5, right = 5, top = 5, bottom = 5 },
        })
        f:SetBackdropColor(0.11, 0.07, 0.05, 0.96)
    end

    local seal = f:CreateTexture(nil, "ARTWORK")
    seal:SetSize(32, 32)
    seal:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
    seal:SetTexture(WDF.MEDIA .. "WaxSeal")

    local title = f:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
    title:SetPoint("LEFT", seal, "RIGHT", 8, 4)
    title:SetText("Who Struck the Fatal Blow?")
    title:SetTextColor(1.0, 0.82, 0.36)

    local sub = f:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    sub:SetText("Select your killer to inscribe & optionally set a bounty:")
    sub:SetTextColor(0.82, 0.76, 0.66)

    f.buttons = {}
    for i = 1, 4 do
        local btn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        btn:SetSize(288, 25)
        btn:SetPoint("TOP", f, "TOP", 0, -54 - (i - 1) * 29)
        if btn.SetBackdrop then
            btn:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                edgeSize = 10,
                insets = { left = 2, right = 2, top = 2, bottom = 2 },
            })
            btn:SetBackdropColor(0.28, 0.11, 0.08, 0.92)
            btn:SetBackdropBorderColor(0.72, 0.54, 0.24, 0.95)
        end
        btn.text = btn:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
        btn.text:SetPoint("CENTER")
        btn:SetScript("OnEnter", function(self)
            if self.SetBackdropColor then self:SetBackdropColor(0.46, 0.14, 0.10, 0.98) end
        end)
        btn:SetScript("OnLeave", function(self)
            if self.SetBackdropColor then self:SetBackdropColor(0.28, 0.11, 0.08, 0.92) end
        end)
        btn:Hide()
        f.buttons[i] = btn
    end

    local dismiss = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    dismiss:SetSize(120, 24)
    dismiss:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
    if dismiss.SetBackdrop then
        dismiss:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        dismiss:SetBackdropColor(0.18, 0.13, 0.10, 0.92)
        dismiss:SetBackdropBorderColor(0.62, 0.46, 0.22, 0.90)
    end
    dismiss.text = dismiss:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
    dismiss.text:SetPoint("CENTER")
    dismiss.text:SetText("Dismiss")
    dismiss:SetScript("OnClick", function() f:Hide() end)

    f:Hide()
    pickerFrame = f
    return f
end

function Alerts.ShowKillerPicker(candidates, onPick)
    if type(candidates) ~= "table" or #candidates == 0 then return end
    local f = EnsurePicker()
    local shown = math.min(#candidates, 4)

    for i = 1, 4 do
        local btn = f.buttons[i]
        local cand = candidates[i]
        if cand then
            local label = cand.name
            if cand.className then
                label = label .. " (" .. cand.className .. ")"
            end
            btn.text:SetText(label)
            btn:SetScript("OnClick", function()
                f:Hide()
                if type(onPick) == "function" then
                    onPick(cand)
                end
            end)
            btn:Show()
        else
            btn:Hide()
        end
    end

    f:SetHeight(100 + shown * 29)
    f:Show()
end
