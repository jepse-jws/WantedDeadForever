-- Docked Mailbox "Direct-Gold Seal of Trust" Assistant Panel
-- Docks to the right side of Blizzard's MailFrame when opened.
--   * Poster: 1-click Pre-Fill Pay (Send Money) for slain bounties & overdue Redemptions
--   * Hunter: Auto-verifies incoming gold mail (SEAL VERIFIED) or flags short/empty fraud (BAN CHEATER)
local _, WDF = ...

local MailOverlay = {}
WDF.MailOverlay = MailOverlay

local panel
local ROW_COUNT = 6

local function MakeBtn(parent, w, h, label, r, g, b)
    local btn = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    btn:SetSize(w, h)
    if btn.SetBackdrop then
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        btn:SetBackdropColor(r, g, b, 0.94)
        btn:SetBackdropBorderColor(0.76, 0.58, 0.26, 0.95)
    end
    btn.lbl = btn:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
    btn.lbl:SetPoint("CENTER")
    btn.lbl:SetText(label or "")
    return btn
end

local function EnsurePanel()
    if panel then return panel end

    local parent = MailFrame or UIParent
    local f = CreateFrame("Frame", "WDFMailTrustOverlay", parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(304, 412)
    if MailFrame then
        f:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 260, 0)
    end
    f:SetFrameStrata("HIGH")
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
            edgeSize = 18,
            insets = { left = 5, right = 5, top = 5, bottom = 5 },
        })
        f:SetBackdropColor(0.11, 0.07, 0.05, 0.96)
    end

    local seal = f:CreateTexture(nil, "ARTWORK")
    seal:SetSize(34, 34)
    seal:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -12)
    seal:SetTexture(WDF.MEDIA .. "WaxSeal")

    local title = f:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
    title:SetPoint("LEFT", seal, "RIGHT", 8, 5)
    title:SetText("WDF Seal of Trust")
    title:SetTextColor(1.0, 0.84, 0.36)

    local sub = f:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    sub:SetText("Direct-Gold Mailbox Verification")
    sub:SetTextColor(0.80, 0.74, 0.64)

    local scanBtn = MakeBtn(f, 58, 22, "Scan", 0.24, 0.16, 0.10)
    scanBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -16)
    scanBtn:SetScript("OnClick", function()
        WDF.PlayClickSound()
        if type(CheckInbox) == "function" then pcall(CheckInbox) end
        if WDF.MailTrust then WDF.MailTrust.ScanInbox() end
    end)

    local rule = f:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(0.70, 0.50, 0.22, 0.45)
    rule:SetSize(276, 1)
    rule:SetPoint("TOP", f, "TOP", 0, -52)

    local emptyFS = f:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
    emptyFS:SetPoint("CENTER", f, "CENTER", 0, 10)
    emptyFS:SetWidth(264)
    emptyFS:SetJustifyH("CENTER")
    emptyFS:SetTextColor(0.80, 0.74, 0.64)
    emptyFS:SetText("No pending WDF payments.\n\n• When your bounty is slain, click Pre-Fill Pay here to mail gold directly to the bounty hunter.\n• Incoming gold mail is verified automatically by WDF.")
    f.emptyFS = emptyFS

    f.rows = {}
    for i = 1, ROW_COUNT do
        local row = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        row:SetSize(278, 52)
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 13, -60 - (i - 1) * 56)
        if row.SetBackdrop then
            row:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                edgeSize = 8,
                insets = { left = 2, right = 2, top = 2, bottom = 2 },
            })
            row:SetBackdropColor(0.18, 0.12, 0.08, 0.90)
            row:SetBackdropBorderColor(0.55, 0.40, 0.20, 0.85)
        end

        local topLine = row:CreateFontString(nil, "ARTWORK", "WDF_GoldButton")
        topLine:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -6)
        topLine:SetWidth(182)
        topLine:SetJustifyH("LEFT")
        topLine:SetWordWrap(false)
        row.topLine = topLine

        local botLine = row:CreateFontString(nil, "ARTWORK", "WDF_InkSmall")
        botLine:SetPoint("TOPLEFT", topLine, "BOTTOMLEFT", 0, -3)
        botLine:SetWidth(182)
        botLine:SetJustifyH("LEFT")
        botLine:SetWordWrap(true)
        botLine:SetTextColor(0.84, 0.78, 0.68)
        row.botLine = botLine

        local actBtn = MakeBtn(row, 78, 26, "Action", 0.46, 0.10, 0.10)
        actBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.actBtn = actBtn

        row:Hide()
        f.rows[i] = row
    end

    local openBookBtn = MakeBtn(f, 276, 24, "Open WDF Bounty Ledger (/wdf)", 0.22, 0.14, 0.09)
    openBookBtn:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
    openBookBtn:SetScript("OnClick", function()
        WDF.PlayClickSound()
        if WDF.Book then WDF.Book.OpenTab("contracts") end
    end)

    f:Hide()
    panel = f
    return f
end

function MailOverlay.Refresh()
    if not panel then return end
    if WDF.DB and WDF.DB.ProcessOverdueBounties then
        WDF.DB.ProcessOverdueBounties()
    end

    local scan = (WDF.MailTrust and WDF.MailTrust.lastScan) or {
        verifiedReceipts = {}, fraudIncoming = {},
    }
    local mustPay = (WDF.MailTrust and WDF.MailTrust.GetContractsPosterMustPay()) or {}
    local readyRedeem = (WDF.MailTrust and WDF.MailTrust.GetContractsNeedingRedemption()) or {}

    local cards = {}

    -- 1. BOUNTY HUNTER INBOX: SHORT / EMPTY PAYMENT MISMATCH (Highest priority!)
    for _, item in ipairs(scan.fraudIncoming or {}) do
        table.insert(cards, {
            bg = { 0.36, 0.06, 0.06 },
            border = { 0.95, 0.20, 0.18 },
            top = "|cffff4444PAY MISMATCH:|r " .. (item.sender ~= "" and item.sender or "Unknown"),
            bot = item.reason or "Short/empty bounty mail",
            btnText = "Suspend",
            btnColor = { 0.65, 0.07, 0.07 },
            onClick = function()
                local senderName = item.sender ~= "" and item.sender or "Unknown"
                WDF.DB.BanPlayer(senderName, item.reason or "Short/Empty Payment Mismatch", WDF.GetPlayerDisplayName(), true)
                if WDF.Comms then WDF.Comms.BroadcastFraudBan(senderName, item.reason, true) end
                WDF.PlayAlertSound()
                WDF.Print("|cffff3333POSTING SUSPENDED:|r |cffffd27d" .. senderName .. "|r suspended from posting due to payment mismatch.")
                MailOverlay.Refresh()
            end,
        })
    end

    -- 2. POSTER: SLAIN BOUNTIES TO PAY WITHIN 24h (1-Click Send Money!)
    for _, b in ipairs(mustPay) do
        local rem = WDF.DB.GetPayRemainingSec(b)
        table.insert(cards, {
            bg = { 0.24, 0.15, 0.06 },
            border = { 0.92, 0.72, 0.24 },
            top = "|cffffd700PAY BOUNTY HUNTER:|r " .. WDF.FormatMoney(b.amountCopper, true),
            bot = string.format("#%s To: %s (%s left)", b.id, b.killerName or "Bounty Hunter", WDF.FormatCountdown(rem)),
            btnText = "Pre-Fill Pay",
            btnColor = { 0.48, 0.12, 0.10 },
            onClick = function()
                WDF.PlayClickSound()
                if WDF.MailTrust then WDF.MailTrust.PreFillPaymentMail(b.id, false) end
            end,
        })
    end

    -- 3. BANNED POSTER: OVERDUE REDEMPTION DEBT PAYMENT
    for _, b in ipairs(readyRedeem) do
        table.insert(cards, {
            bg = { 0.30, 0.16, 0.04 },
            border = { 1.0, 0.78, 0.22 },
            top = "|cffffd700REDEMPTION:|r " .. WDF.FormatMoney(b.amountCopper, true),
            bot = string.format("#%s Pay %s to lift suspension", b.id, b.killerName or "Bounty Hunter"),
            btnText = "Pre-Fill Pay",
            btnColor = { 0.56, 0.32, 0.06 },
            onClick = function()
                WDF.PlayClickSound()
                if WDF.MailTrust then WDF.MailTrust.PreFillPaymentMail(b.id, true) end
            end,
        })
    end

    -- 4. HUNTER INBOX: VERIFIED GOLD RECEIPTS ARRIVED!
    for _, item in ipairs(scan.verifiedReceipts or {}) do
        local b = item.bounty
        table.insert(cards, {
            bg = { 0.08, 0.24, 0.10 },
            border = { 0.32, 0.85, 0.42 },
            top = "|cff44ee66GOLD VERIFIED:|r " .. WDF.FormatMoney(item.money, true),
            bot = string.format("#%s From: %s (Mail #%d — Logged!)", b.id, b.posterName, item.mailIndex),
            btnText = "Open Inbox",
            btnColor = { 0.14, 0.42, 0.18 },
            onClick = function()
                WDF.PlayClickSound()
                if MailFrameTab_OnClick and MailFrameTab1 then
                    pcall(MailFrameTab_OnClick, MailFrameTab1, 1)
                end
                WDF.Print("Collect Mail #" .. item.mailIndex .. " from " .. b.posterName .. " in your Inbox!")
            end,
        })
    end

    for i = 1, ROW_COUNT do
        local row = panel.rows[i]
        local c = cards[i]
        if c then
            if row.SetBackdropColor then
                row:SetBackdropColor(c.bg[1], c.bg[2], c.bg[3], 0.94)
                row:SetBackdropBorderColor(c.border[1], c.border[2], c.border[3], 0.95)
            end
            row.topLine:SetText(c.top)
            row.botLine:SetText(c.bot)
            row.actBtn.lbl:SetText(c.btnText)
            if row.actBtn.SetBackdropColor then
                row.actBtn:SetBackdropColor(c.btnColor[1], c.btnColor[2], c.btnColor[3], 0.96)
            end
            row.actBtn:SetScript("OnClick", c.onClick)
            row:Show()
        else
            row:Hide()
        end
    end

    if #cards == 0 then
        panel.emptyFS:Show()
    else
        panel.emptyFS:Hide()
    end
end

function MailOverlay.Show()
    local f = EnsurePanel()
    MailOverlay.Refresh()
    f:Show()
end

function MailOverlay.Hide()
    if panel then panel:Hide() end
end

WDF.OnDataChanged(function()
    if panel and panel:IsShown() then
        MailOverlay.Refresh()
    end
end)
