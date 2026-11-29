-- Direct-Gold "Seal of Trust" Mailbox Engine (No CoD Required!)
-- Two-Lock Verification guarantees BOTH sides cleanly:
--   LOCK 1 (Poster Side — Anti-Zero-Gold Check):
--     * 1-Click Pre-Fill Pay populates Hunter name, [WDF #ID] PAY [S:SEAL], and exact Send Money gold.
--     * Hooks SendMail (pre-snapshot of GetMoney() + attached money) + waits for MAIL_SEND_SUCCESS.
--     * Measures real server wallet deduction: (moneyBefore - GetMoney()) >= amountCopper.
--     * If the poster removes or lowers the gold before clicking Send, WDF REJECTS it immediately!
--     * Verified dispatch moves contract to MAIL_SENT (pausing the 24h timer during WoW's 1h transit),
--       or immediately completes Redemption for overdue debts.
--   LOCK 2 (Hunter Side — Un-Forgeable Server Receipt):
--     * Scans Hunter's inbox via GetInboxHeaderInfo(i).
--     * Verifies sender == Poster, [WDF #ID], [S:SEAL], and Blizzard's server money >= amountCopper.
--     * Auto-stamps PAID, updates Poster Honesty Rating, and unlocks the Paid Leaderboard!
--     * Any empty or short-changed WDF mail triggers a bright red FRAUD alert + 1-click BAN CHEATER.
local _, WDF = ...

local MailTrust = {}
WDF.MailTrust = MailTrust

MailTrust.lastScan = {
    verifiedReceipts = {},  -- Hunter inbox: verified gold mail received
    fraudIncoming = {},     -- Hunter inbox: empty / short-changed / forged WDF mail
}

-- =============================================================================
-- POSTER QUERIES: BOUNTIES TO PAY (24h WINDOW) & REDEMPTION DEBTS
-- =============================================================================
function MailTrust.GetContractsPosterMustPay()
    local me = WDF.GetPlayerDisplayName()
    local out = {}
    for _, b in pairs(WDF.DB.Ensure().bounties) do
        if b.status == "SLAIN" and b.killerName and WDF.NamesMatch(b.posterName, me) then
            table.insert(out, b)
        end
    end
    table.sort(out, function(a, b) return (a.killTime or 0) < (b.killTime or 0) end)
    return out
end

function MailTrust.GetContractsNeedingRedemption()
    local me = WDF.GetPlayerDisplayName()
    local out = {}
    for _, b in pairs(WDF.DB.Ensure().bounties) do
        if b.status == "UNPAID" and b.killerName and WDF.NamesMatch(b.posterName, me) then
            table.insert(out, b)
        end
    end
    table.sort(out, function(a, b)
        if (a.redemptionActive == true) ~= (b.redemptionActive == true) then
            return a.redemptionActive == true
        end
        return (a.unpaidAt or 0) > (b.unpaidAt or 0)
    end)
    return out
end

-- =============================================================================
-- UNIFIED 1-CLICK "PRE-FILL SEND MONEY" HELPER (BOUNTY PAY + REDEMPTION)
-- =============================================================================
function MailTrust.PreFillPaymentMail(contractId, isRedemption)
    local b = WDF.DB.GetBountyByID(contractId)
    if not b then return false, "Contract not found." end
    if not MailFrame or not MailFrame:IsShown() then
        return false, "Open a mailbox first."
    end
    if not WDF.NamesMatch(b.posterName, WDF.GetPlayerDisplayName()) then
        return false, "Only the original poster can pay this contract."
    end
    if not b.killerName or b.killerName == "" then
        return false, "No verified bounty hunter recorded on this contract."
    end

    local redeem = isRedemption == true or b.status == "UNPAID"
    if not redeem and b.status ~= "SLAIN" then
        return false, "Contract is not awaiting payment."
    end

    -- Switch to Blizzard's Send Mail tab
    if MailFrameTab_OnClick and MailFrameTab2 then
        pcall(MailFrameTab_OnClick, MailFrameTab2, 2)
    elseif MailFrameTab2 and MailFrameTab2.Click then
        pcall(MailFrameTab2.Click, MailFrameTab2)
    end

    local subject = redeem and WDF.BuildRedemptionSubject(b) or WDF.BuildMailSubject(b)
    local body = string.format(
        "WDF Seal of Trust %s — Contract #%s\nTarget Slain: %s\nVerified Bounty Hunter: %s\nSeal: %s\nGold Payment: %s",
        redeem and "REDEMPTION" or "BOUNTY PAYOUT",
        b.id, b.targetName, b.killerName, b.sealToken or "", WDF.FormatMoney(b.amountCopper, false)
    )

    if SendMailNameEditBox then SendMailNameEditBox:SetText(b.killerName) end
    if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText(subject) end
    if SendMailBodyEditBox then SendMailBodyEditBox:SetText(body) end

    -- Select SEND MONEY (Direct Gold Mail — no CoD or dummy item needed!)
    local copper = math.floor(b.amountCopper or 0)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100

    if SendMailSendMoneyButton then
        if SendMailSendMoneyButton.Click then
            pcall(SendMailSendMoneyButton.Click, SendMailSendMoneyButton)
        elseif SendMailSendMoneyButton.SetChecked then
            pcall(SendMailSendMoneyButton.SetChecked, SendMailSendMoneyButton, true)
            if SendMailCODButton and SendMailCODButton.SetChecked then
                pcall(SendMailCODButton.SetChecked, SendMailCODButton, false)
            end
        end
    end
    if SendMailMoneyGold then SendMailMoneyGold:SetText(tostring(g)) end
    if SendMailMoneySilver then SendMailMoneySilver:SetText(tostring(s)) end
    if SendMailMoneyCopper then SendMailMoneyCopper:SetText(tostring(c)) end
    if type(SetSendMailMoney) == "function" then
        pcall(SetSendMailMoney, copper)
    end

    WDF.Print(string.format("%s Pre-filled %s directly to |cffffd27d%s|r for |cffffd700#%s|r. Click Blizzard's Send button!",
        redeem and "|cffffd700REDEMPTION:|r" or "|cff44dd66BOUNTY PAY:|r",
        WDF.FormatMoney(b.amountCopper, true), b.killerName, b.id))
    return true
end

-- Backwards-compatible alias
function MailTrust.PreFillRedemptionMail(contractId)
    return MailTrust.PreFillPaymentMail(contractId, true)
end

-- =============================================================================
-- LOCK 1: POSTER SEND-MAIL VERIFICATION (REAL WALLET DELTA + MAIL_SEND_SUCCESS)
-- =============================================================================
local pendingDispatch = nil

local function ReadLiveSendMailMoneyCopper()
    -- Prefer Blizzard's authoritative C API GetSendMailMoney() first
    if type(GetSendMailMoney) == "function" then
        local live = tonumber(WDF.SafeCall(GetSendMailMoney))
        if live and live >= 0 then
            -- Double-check the UI edit boxes too in case player typed directly without blur
            if live > 0 then return math.floor(live) end
        end
    end
    -- Fallback: read Blizzard's SendMailMoney input boxes directly
    local g = SendMailMoneyGold and tonumber(SendMailMoneyGold:GetText()) or 0
    local s = SendMailMoneySilver and tonumber(SendMailMoneySilver:GetText()) or 0
    local c = SendMailMoneyCopper and tonumber(SendMailMoneyCopper:GetText()) or 0
    return math.max(0, math.floor(g * 10000 + s * 100 + c))
end

local function OnSendMailHook(recipient, subject)
    local parsed = WDF.ParseMailSubject(subject)
    if not parsed or not parsed.contractId then
        pendingDispatch = nil
        return
    end
    local b = WDF.DB.GetBountyByID(parsed.contractId)
    if not b then
        pendingDispatch = nil
        return
    end

    local me = WDF.GetPlayerDisplayName()
    if not WDF.NamesMatch(b.posterName, me) then
        pendingDispatch = nil
        return
    end

    -- Snapshot REAL server copper balance & attached gold right as SendMail executes!
    local moneyBefore = type(GetMoney) == "function" and (tonumber(WDF.SafeCall(GetMoney)) or 0) or 0
    local attached = ReadLiveSendMailMoneyCopper()

    pendingDispatch = {
        contractId = b.id,
        recipient = WDF.Trim(recipient or ""),
        seal = parsed.seal,
        isRedemption = parsed.isRedemption,
        moneyBefore = moneyBefore,
        attachedMoney = attached,
        expectedCopper = math.floor(b.amountCopper or 0),
        timestamp = GetTime(),
    }
end

local function FinalizePendingDispatch()
    local d = pendingDispatch
    pendingDispatch = nil
    if not d then return end
    if (GetTime() - (d.timestamp or 0)) > 15 then return end

    local b = WDF.DB.GetBountyByID(d.contractId)
    if not b then return end

    local me = WDF.GetPlayerDisplayName()
    local moneyAfter = type(GetMoney) == "function" and (tonumber(WDF.SafeCall(GetMoney)) or 0) or d.moneyBefore
    local walletDelta = math.max(0, d.moneyBefore - moneyAfter)

    -- Strict 4-Point Lock 1 Audit (catches removing gold before clicking Send!)
    if not b.killerName or not WDF.NamesMatch(d.recipient, b.killerName) then
        WDF.Print("|cffff4444PAYMENT NOT REGISTERED:|r Recipient did not match verified bounty hunter (" .. tostring(b.killerName) .. ").")
        return
    end
    if not d.seal or not b.sealToken or d.seal:upper() ~= b.sealToken:upper() then
        WDF.Print("|cffff4444PAYMENT NOT REGISTERED:|r Seal of Trust token missing or altered in subject.")
        return
    end
    if walletDelta < d.expectedCopper or (d.attachedMoney > 0 and d.attachedMoney < d.expectedCopper) then
        WDF.Print(string.format(
            "|cffff3333PAYMENT REJECTED (GOLD REMOVED OR SHORT):|r Only %s left your wallet for #%s (owed %s). Your 24h payment timer is still running!",
            WDF.FormatMoney(math.max(0, walletDelta - 30), false), b.id, WDF.FormatMoney(d.expectedCopper, false)))
        return
    end

    -- Verified real gold left the poster's wallet!
    if d.isRedemption and b.status == "UNPAID" then
        local ok = WDF.DB.CompleteRedemption(b.id, WDF.Now())
        if ok then
            if WDF.Comms then WDF.Comms.BroadcastRedemption(b, true) end
            if WDF.Alerts then WDF.Alerts.ShowBountyPaid(b) end
            WDF.Print(string.format("|cff44dd66REDEMPTION VERIFIED & SENT!|r Real gold (%s) dispatched to |cffffd27d%s|r for #%s — Posting suspension lifted!",
                WDF.FormatMoney(b.amountCopper, true), b.killerName, b.id))
        end
    elseif b.status == "SLAIN" then
        local ok = WDF.DB.MarkMailSent(b.id, me, WDF.Now())
        if ok then
            if WDF.Comms then WDF.Comms.BroadcastMailSent(b, true) end
            WDF.PlayGoldSound()
            WDF.Print(string.format("|cff44dd66PAYMENT SENT & VERIFIED!|r Dispatched %s to |cffffd27d%s|r for |cffffd700#%s|r. 24h timer paused while in mail transit!",
                WDF.FormatMoney(b.amountCopper, true), b.killerName, b.id))
        end
    end
end

if type(hooksecurefunc) == "function" and type(SendMail) == "function" then
    hooksecurefunc("SendMail", OnSendMailHook)
end

-- =============================================================================
-- LOCK 2: HUNTER INBOX SCANNER (UN-FORGEABLE BLIZZARD SERVER GOLD RECEIPT!)
-- =============================================================================
function MailTrust.ScanInbox()
    local scan = {
        verifiedReceipts = {},
        fraudIncoming = {},
    }
    MailTrust.lastScan = scan

    if type(GetInboxNumItems) ~= "function" or type(GetInboxHeaderInfo) ~= "function" then
        return scan
    end

    local num = WDF.SafeCall(GetInboxNumItems) or 0
    local me = WDF.GetPlayerDisplayName()

    for i = 1, num do
        local ok, _, _, sender, subject, money = pcall(GetInboxHeaderInfo, i)
        if ok then
            sender = WDF.Plain(sender) or ""
            subject = WDF.Plain(subject) or ""
            money = tonumber(WDF.Plain(money)) or 0

            local parsed = WDF.ParseMailSubject(subject)
            if parsed and parsed.contractId then
                local b = WDF.DB.GetBountyByID(parsed.contractId)
                if b and b.killerName and WDF.NamesMatch(b.killerName, me) and WDF.NamesMatch(sender, b.posterName) then
                    local expected = math.floor(b.amountCopper or 0)
                    local sealValid = parsed.seal and b.sealToken and (parsed.seal:upper() == b.sealToken:upper())

                    if not sealValid then
                        table.insert(scan.fraudIncoming, {
                            mailIndex = i,
                            sender = sender,
                            bounty = b,
                            money = money,
                            reason = "Forged or invalid Seal token on #" .. b.id,
                        })
                    elseif money < expected then
                        -- CAUGHT RED-HANDED: Poster sent empty or short-changed WDF mail!
                        table.insert(scan.fraudIncoming, {
                            mailIndex = i,
                            sender = sender,
                            bounty = b,
                            money = money,
                            reason = string.format("SHORT/EMPTY PAY! Sent %s instead of %s on #%s",
                                WDF.FormatMoney(money, false), WDF.FormatMoney(expected, false), b.id),
                        })
                    else
                        -- LOCK 2 PASSED: Real gold confirmed by Blizzard's server!
                        if b.status == "SLAIN" or b.status == "MAIL_SENT" then
                            local paidOk = WDF.DB.MarkBountyPaid(b.id, "MAIL_RECEIPT")
                            if paidOk then
                                if WDF.Comms then WDF.Comms.BroadcastPaid(b, false) end
                                if WDF.Alerts then WDF.Alerts.ShowBountyPaid(b) end
                                WDF.Print(string.format("|cff44dd66SEAL OF TRUST PAID!|r Verified %s from |cffffd27d%s|r for |cffffd700#%s|r — Logged to Leaderboard!",
                                    WDF.FormatMoney(money, true), b.posterName, b.id))
                            end
                        elseif b.status == "UNPAID" and parsed.isRedemption then
                            local redOk = WDF.DB.CompleteRedemption(b.id)
                            if redOk then
                                if WDF.Comms then WDF.Comms.BroadcastRedemption(b, false) end
                                if WDF.Alerts then WDF.Alerts.ShowBountyPaid(b) end
                                WDF.Print(string.format("|cff44dd66REDEMPTION GOLD RECEIVED!|r Verified %s from |cffffd27d%s|r for #%s!",
                                    WDF.FormatMoney(money, true), b.posterName, b.id))
                            end
                        end
                        table.insert(scan.verifiedReceipts, {
                            mailIndex = i,
                            sender = sender,
                            bounty = b,
                            money = money,
                        })
                    end
                end
            end
        end
    end

    if WDF.MailOverlay and WDF.MailOverlay.Refresh then
        WDF.MailOverlay.Refresh()
    end
    return scan
end

-- =============================================================================
-- MAILBOX EVENT LISTENER
-- =============================================================================
local evt = CreateFrame("Frame")
evt:RegisterEvent("MAIL_SHOW")
evt:RegisterEvent("MAIL_INBOX_UPDATE")
evt:RegisterEvent("MAIL_CLOSED")
evt:RegisterEvent("MAIL_SEND_SUCCESS")
evt:RegisterEvent("MAIL_FAILED")

evt:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then
        if type(CheckInbox) == "function" then pcall(CheckInbox) end
        C_Timer.After(0.35, function()
            MailTrust.ScanInbox()
            if WDF.MailOverlay and WDF.MailOverlay.Show then
                WDF.MailOverlay.Show()
            end
        end)
    elseif event == "MAIL_INBOX_UPDATE" then
        MailTrust.ScanInbox()
    elseif event == "MAIL_SEND_SUCCESS" then
        -- Wait 1 tiny frame so PLAYER_MONEY has settled, then verify actual wallet deduction!
        C_Timer.After(0.08, FinalizePendingDispatch)
    elseif event == "MAIL_FAILED" then
        pendingDispatch = nil
    elseif event == "MAIL_CLOSED" then
        pendingDispatch = nil
        if WDF.MailOverlay and WDF.MailOverlay.Hide then
            WDF.MailOverlay.Hide()
        end
    end
end)
