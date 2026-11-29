-- Multi-transport sync engine for WoW Forever (Interface 16001):
--  1. Silent C_ChatInfo.SendAddonMessage over GUILD, PARTY, RAID, and direct WHISPER
--     to known peers, online friends, posters, and hunters (throttled queue).
--  2. Hardware-click broadcast over shared custom channel "WDFWantedNet"
--     (filtered out of chat windows so users never see raw wire lines).
local _, WDF = ...

local Comms = {}
WDF.Comms = Comms

local PREFIX = "WDFNet1"
local CUSTOM_CHANNEL = "WDFWantedNet"
local CHANNEL_TAG = "[WDF1]"
local QUEUE_TICK_SEC = 0.22
local MAX_MSG_LEN = 240

local outbox = {}
local tickAccum = 0
local lastSyncFrom = {}
local seenPacketIds = {}
local activeSessionPeers = {} -- [key] = { name = displayName, lastHeard = GetTime() }
local notifiedNewerVersion = false

local function ParseSemVer(ver)
    if type(ver) ~= "string" or #ver > 16 then return nil end
    local a, b, c = ver:match("^(%d+)%.(%d+)%.(%d+)$")
    if not a then
        a, b = ver:match("^(%d+)%.(%d+)$")
        c = "0"
    end
    a, b, c = tonumber(a), tonumber(b), tonumber(c)
    if not a or not b or not c then return nil end
    return a, b, c
end

local function IsRemoteVersionNewer(remoteVer, localVer)
    local ra, rb, rc = ParseSemVer(remoteVer)
    local la, lb, lc = ParseSemVer(localVer)
    if not ra or not la then return false end
    if ra ~= la then return ra > la end
    if rb ~= lb then return rb > lb end
    return rc > lc
end

-- =============================================================================
-- THROTTLED ADDON MESSAGE QUEUE
-- =============================================================================
local function EnqueueAddon(payload, chatType, target)
    if type(payload) ~= "string" or payload == "" then return end
    if #payload > MAX_MSG_LEN then
        payload = payload:sub(1, MAX_MSG_LEN)
    end
    table.insert(outbox, {
        payload = payload,
        chatType = chatType,
        target = target,
    })
end

local function SendAddonRaw(payload, chatType, target)
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        if target then
            pcall(C_ChatInfo.SendAddonMessage, PREFIX, payload, chatType, target)
        else
            pcall(C_ChatInfo.SendAddonMessage, PREFIX, payload, chatType)
        end
    elseif SendAddonMessage then
        if target then
            pcall(SendAddonMessage, PREFIX, payload, chatType, target)
        else
            pcall(SendAddonMessage, PREFIX, payload, chatType)
        end
    end
end

-- Gather ONLINE whisper targets only (prevents "No player named X is currently playing" spam)
local function CollectWhisperTargets(extraTarget)
    local targets = {}
    local seen = {}
    local me = WDF.GetPlayerDisplayName()
    local nowG = GetTime()

    local function Add(name)
        local clean = WDF.Trim(name)
        if clean == "" or WDF.NamesMatch(clean, me) then return end
        local k = WDF.MakeKey(clean)
        if k and not seen[k] then
            seen[k] = true
            table.insert(targets, clean)
        end
    end

    if extraTarget then Add(extraTarget) end

    -- Include peers heard from during this session (last 15 minutes)
    for k, rec in pairs(activeSessionPeers) do
        if (nowG - (rec.lastHeard or 0)) <= 900 then
            Add(rec.name)
        else
            activeSessionPeers[k] = nil
        end
    end

    -- Auto-discover online WoW friends so testing with a friend works with zero setup!
    if C_FriendList and C_FriendList.GetNumOnlineFriends and C_FriendList.GetFriendInfoByIndex then
        local okN, numOnline = pcall(C_FriendList.GetNumOnlineFriends)
        if okN and type(numOnline) == "number" and numOnline > 0 then
            for i = 1, math.min(numOnline, 20) do
                local okI, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
                if okI and WDF.IsPlainTable(info) and info.connected and type(info.name) == "string" then
                    Add(info.name)
                end
            end
        end
    end

    return targets
end

-- Broadcast a wire payload across all available silent transports + optional
-- hardware-click custom channel broadcast for server-wide reach.
local function BroadcastPayload(payload, isHardwareClick, directTarget)
    if IsInGuild and IsInGuild() then
        EnqueueAddon(payload, "GUILD")
    end
    if IsInGroup and IsInGroup() then
        if IsInRaid and IsInRaid() then
            EnqueueAddon(payload, "RAID")
        else
            EnqueueAddon(payload, "PARTY")
        end
    end

    local whisperTargets = CollectWhisperTargets(directTarget)
    for _, t in ipairs(whisperTargets) do
        EnqueueAddon(payload, "WHISPER", t)
    end

    -- On direct player clicks (Post Bounty, Claim, Mark Unpaid, Sync), also send
    -- on our hidden custom channel so cross-guild online WDF users receive it live!
    if isHardwareClick and WDF.DB.GetSettings().autoJoinChannel ~= false then
        local chanId = GetChannelName and GetChannelName(CUSTOM_CHANNEL)
        if type(chanId) == "number" and chanId > 0 and SendChatMessage then
            local msg = CHANNEL_TAG .. payload
            if #msg <= 250 then
                pcall(SendChatMessage, msg, "CHANNEL", nil, chanId)
            end
        end
    end
end

-- =============================================================================
-- WIRE SERIALIZATION
-- =============================================================================
local function SplitPipe(str)
    local out = {}
    local start = 1
    while true do
        local pos = str:find("|", start, true)
        if not pos then
            table.insert(out, str:sub(start))
            break
        end
        table.insert(out, str:sub(start, pos - 1))
        start = pos + 1
    end
    return out
end

local function SerializeBounty(b)
    return table.concat({
        "B",
        b.id or "",
        WDF.SanitizeWireText(b.targetName, 36),
        b.targetClass or "",
        WDF.SanitizeWireText(b.targetRace or "", 16),
        tostring(b.targetSex or 0),
        tostring(b.targetLevel or 0),
        b.targetFaction or "",
        WDF.SanitizeWireText(b.lastSeenZone or b.targetZone or "Azeroth", 34),
        WDF.SanitizeWireText(b.posterName, 36),
        tostring(math.floor(b.amountCopper or 0)),
        tostring(math.floor(b.createdAt or WDF.Now())),
        WDF.SanitizeWireText(b.note or "", 48),
    }, "|")
end

local function SerializeKill(b)
    return table.concat({
        "K",
        b.id or "",
        WDF.SanitizeWireText(b.killerName or "", 36),
        WDF.SanitizeWireText(b.killZone or "Azeroth", 36),
        tostring(math.floor(b.killTime or WDF.Now())),
        b.proofType or "WORLD_PVP",
        b.sealToken or "",
    }, "|")
end

local function SerializeMailSent(b)
    return table.concat({
        "M",
        b.id or "",
        WDF.SanitizeWireText(b.posterName or "", 36),
        tostring(math.floor(b.mailSentAt or WDF.Now())),
    }, "|")
end

local function SerializePaid(b)
    return table.concat({
        "P",
        b.id or "",
        tostring(math.floor(b.paidAt or WDF.Now())),
        b.paidVia or "MAIL_RECEIPT",
    }, "|")
end

local function SerializeUnpaid(b, reporter)
    return table.concat({
        "U",
        b.id or "",
        WDF.SanitizeWireText(reporter or b.killerName or WDF.GetPlayerDisplayName(), 36),
        tostring(math.floor(b.unpaidAt or WDF.Now())),
    }, "|")
end

local function SerializeFraudBan(cheater, reporter, reason, ts)
    return table.concat({
        "F",
        WDF.SanitizeWireText(cheater, 36),
        WDF.SanitizeWireText(reporter or WDF.GetPlayerDisplayName(), 36),
        WDF.SanitizeWireText(reason or "Short/Empty Payment Mismatch", 60),
        tostring(math.floor(ts or WDF.Now())),
    }, "|")
end

local function SerializeRedemption(b)
    return table.concat({
        "R",
        b.id or "",
        tostring(math.floor(b.redeemedAt or WDF.Now())),
    }, "|")
end

local function SerializeCancel(b)
    return table.concat({
        "X",
        b.id or "",
        WDF.SanitizeWireText(b.posterName or "", 36),
        tostring(math.floor(b.updatedAt or WDF.Now())),
    }, "|")
end

local function SerializeSighting(targetName, zone, ts)
    return table.concat({
        "S",
        WDF.SanitizeWireText(targetName, 36),
        WDF.SanitizeWireText(zone or WDF.GetCurrentZone(), 36),
        tostring(math.floor(ts or WDF.Now())),
    }, "|")
end

-- =============================================================================
-- PUBLIC BROADCAST API (Strictly blocks any local isTest records from syncing!)
-- =============================================================================
function Comms.BroadcastBounty(bounty, isHardwareClick)
    if not bounty or bounty.isTest then return end
    BroadcastPayload(SerializeBounty(bounty), isHardwareClick)
end

function Comms.BroadcastKill(bounty, isHardwareClick)
    if not bounty or bounty.isTest then return end
    BroadcastPayload(SerializeKill(bounty), isHardwareClick, bounty.posterName)
end

function Comms.BroadcastMailSent(bounty, isHardwareClick)
    if not bounty or bounty.isTest then return end
    BroadcastPayload(SerializeMailSent(bounty), isHardwareClick, bounty.killerName)
end

function Comms.BroadcastPaid(bounty, isHardwareClick)
    if not bounty or bounty.isTest then return end
    BroadcastPayload(SerializePaid(bounty), isHardwareClick, bounty.posterName)
end

function Comms.BroadcastUnpaidBan(bounty, reporter, isHardwareClick)
    if not bounty or bounty.isTest then return end
    BroadcastPayload(SerializeUnpaid(bounty, reporter), isHardwareClick, bounty.posterName)
end

function Comms.BroadcastRedemption(bounty, isHardwareClick)
    if not bounty or bounty.isTest then return end
    BroadcastPayload(SerializeRedemption(bounty), isHardwareClick, bounty.killerName)
end

function Comms.BroadcastFraudBan(cheaterName, reason, isHardwareClick)
    if not cheaterName then return end
    BroadcastPayload(SerializeFraudBan(cheaterName, WDF.GetPlayerDisplayName(), reason, WDF.Now()), isHardwareClick)
end

function Comms.BroadcastCancel(bounty, isHardwareClick)
    if not bounty or bounty.isTest then return end
    BroadcastPayload(SerializeCancel(bounty), isHardwareClick)
end

function Comms.BroadcastSighting(targetName, zone)
    if not targetName then return end
    BroadcastPayload(SerializeSighting(targetName, zone, WDF.Now()), false)
end

function Comms.RequestSync(targetPlayer, isHardwareClick)
    local payload = "Q|" .. tostring(WDF.Now()) .. "|" .. tostring(WDF.VERSION or "0.1.0")
    if targetPlayer and targetPlayer ~= "" then
        EnqueueAddon(payload, "WHISPER", targetPlayer)
        WDF.Print("Refresh request sent to |cffffd27d" .. targetPlayer .. "|r.")
    else
        BroadcastPayload(payload, isHardwareClick)
        if isHardwareClick then
            WDF.Print("Refreshed Wanted Board from guild, party, friends, and channel.")
        end
    end
end

-- Send our active registry + recent resolved contracts + ban list to a peer
local function SendLedgerSnapshotTo(peerName)
    if not peerName or WDF.NamesMatch(peerName, WDF.GetPlayerDisplayName()) then return end
    local now = GetTime()
    local pk = WDF.MakeKey(peerName)
    if pk and lastSyncFrom[pk] and (now - lastSyncFrom[pk]) < 8 then
        return
    end
    if pk then lastSyncFrom[pk] = now end

    local store = WDF.DB.Ensure()
    -- 1. Sync bans first so banned posters' old OPEN bounties are rejected!
    for _, rep in pairs(store.reputation) do
        if rep.banned then
            EnqueueAddon(SerializeFraudBan(rep.name, rep.bannedBy or "WDF", rep.banReason or "Unpaid contract", rep.bannedAt), "WHISPER", peerName)
        end
    end
    -- 2. Sync real bounties only (never sync local isTest records!)
    local all = {}
    for _, b in pairs(store.bounties) do
        if b.status ~= "CANCELLED" and not b.isTest then
            table.insert(all, b)
        end
    end
    table.sort(all, function(a, b) return (a.updatedAt or 0) > (b.updatedAt or 0) end)

    local limit = math.min(#all, 40)
    for i = 1, limit do
        local b = all[i]
        EnqueueAddon(SerializeBounty(b), "WHISPER", peerName)
        if b.status == "SLAIN" or b.status == "MAIL_SENT" or b.status == "PAID" or b.status == "UNPAID" then
            if b.killerName and b.sealToken then
                EnqueueAddon(SerializeKill(b), "WHISPER", peerName)
            end
        end
        if b.status == "MAIL_SENT" then
            EnqueueAddon(SerializeMailSent(b), "WHISPER", peerName)
        elseif b.status == "PAID" then
            if b.paidVia == "REDEMPTION" then
                EnqueueAddon(SerializeRedemption(b), "WHISPER", peerName)
            else
                EnqueueAddon(SerializePaid(b), "WHISPER", peerName)
            end
        elseif b.status == "UNPAID" then
            EnqueueAddon(SerializeUnpaid(b, b.killerName), "WHISPER", peerName)
        end
    end
end

-- =============================================================================
-- INCOMING PACKET HANDLER
-- =============================================================================
local function HandlePacket(payload, sender)
    if type(payload) ~= "string" or payload == "" then return end
    sender = WDF.Trim(sender or "")
    if sender == "" or WDF.NamesMatch(sender, WDF.GetPlayerDisplayName()) then return end

    -- Dedupe identical packets received over multiple channels within 4s
    local sig = payload .. "@" .. (WDF.MakeKey(sender) or "")
    local nowG = GetTime()
    if seenPacketIds[sig] and (nowG - seenPacketIds[sig]) < 4 then
        return
    end
    seenPacketIds[sig] = nowG

    WDF.DB.AddKnownPeer(sender)
    local sk = WDF.MakeKey(sender)
    if sk then
        activeSessionPeers[sk] = { name = sender, lastHeard = nowG }
    end

    local f = SplitPipe(payload)
    local op = f[1]

    if op == "B" then
        local bounty, isNew = WDF.DB.UpsertRemoteBounty({
            id = f[2],
            targetName = f[3],
            targetClass = f[4] ~= "" and f[4] or nil,
            targetRace = f[5] ~= "" and f[5] or nil,
            targetSex = tonumber(f[6]) and tonumber(f[6]) > 0 and tonumber(f[6]) or nil,
            targetLevel = tonumber(f[7]) and tonumber(f[7]) > 0 and tonumber(f[7]) or nil,
            targetFaction = f[8] ~= "" and f[8] or nil,
            targetZone = f[9] ~= "" and f[9] or "Azeroth",
            posterName = f[10],
            amountCopper = tonumber(f[11]) or 0,
            createdAt = tonumber(f[12]) or WDF.Now(),
            note = f[13] or "",
        })
        if isNew and bounty then
            -- Only fire alert toast for fresh bounties (posted within last 10 mins)
            if (WDF.Now() - (bounty.createdAt or 0)) <= 600 then
                if WDF.DB.GetSettings().alertNewBounties ~= false and WDF.Alerts then
                    WDF.Alerts.ShowNewBounty(bounty)
                end
                WDF.Print(string.format("New Bounty |cffffd700#%s|r: %s on |cffffd27d%s|r (%s) by %s.",
                    bounty.id, WDF.FormatMoney(bounty.amountCopper, true), bounty.targetName, bounty.targetZone, bounty.posterName))
            end
        end

    elseif op == "K" then
        local cid, killer, zone, killTime, proof, seal = f[2], f[3], f[4], tonumber(f[5]), f[6], f[7]
        local b = WDF.DB.GetBountyByID(cid)
        if b and b.status == "OPEN" and killer and killer ~= "" then
            local claimed = WDF.DB.ClaimKillForTarget(b.targetName, killer, zone, proof, killTime, cid, seal)
            if #claimed > 0 then
                local me = WDF.GetPlayerDisplayName()
                if WDF.NamesMatch(b.posterName, me) then
                    WDF.Print(string.format("|cff44dd66BOUNTY SLAIN!|r |cffffd27d%s|r killed |cffff6666%s|r in %s! Visit any mailbox within 24h to send %s directly to them.",
                        killer, b.targetName, zone or "Azeroth", WDF.FormatMoney(b.amountCopper, true)))
                    if WDF.Alerts then
                        WDF.Alerts.ShowPosterKillNotice(b)
                    end
                end
            end
        end

    elseif op == "M" then
        local cid, poster, ts = f[2], f[3], tonumber(f[4])
        local ok, b = WDF.DB.MarkMailSent(cid, poster, ts)
        if ok and b and b.killerName and WDF.NamesMatch(b.killerName, WDF.GetPlayerDisplayName()) then
            WDF.Print(string.format("|cffffd700PAYMENT SENT!|r |cffffd27d%s|r mailed %s for bounty |cffffd700#%s|r. Check your mailbox once it arrives to seal the Leaderboard!",
                b.posterName or poster, WDF.FormatMoney(b.amountCopper, true), b.id))
        end

    elseif op == "P" then
        local cid, paidAt, paidVia = f[2], tonumber(f[3]), f[4]
        local ok, b = WDF.DB.MarkBountyPaid(cid, paidVia, paidAt)
        if ok and b then
            local me = WDF.GetPlayerDisplayName()
            if WDF.NamesMatch(b.posterName, me) or (b.killerName and WDF.NamesMatch(b.killerName, me)) then
                if WDF.Alerts then WDF.Alerts.ShowBountyPaid(b) end
            end
        end

    elseif op == "U" then
        local cid, reporter, ts = f[2], f[3], tonumber(f[4])
        local ok, b = WDF.DB.MarkBountyUnpaid(cid, reporter, ts)
        if ok and b then
            WDF.Print(string.format("|cffff3333UNPAID CONTRACT:|r |cffffd27d%s|r missed the 24h window on bounty #%s — posting suspended until redeemed.",
                b.posterName, b.id))
        end

    elseif op == "F" then
        local cheater, reporter, reason, ts = f[2], f[3], f[4], tonumber(f[5])
        if cheater and cheater ~= "" then
            local _, isNewBan = WDF.DB.BanPlayer(cheater, reason, reporter, reason and reason:lower():find("short") ~= nil, ts)
            if isNewBan then
                WDF.Print(string.format("|cffff3333SUSPENDED:|r |cffffd27d%s|r — %s.", cheater, reason or "Unpaid / Mismatch"))
            end
        end

    elseif op == "R" then
        local cid, ts = f[2], tonumber(f[3])
        local ok, b = WDF.DB.CompleteRedemption(cid, ts)
        if ok and b then
            WDF.Print(string.format("|cff44dd66REDEMPTION VERIFIED:|r |cffffd27d%s|r settled unpaid bounty #%s (%s) — Suspension lifted!",
                b.posterName, b.id, WDF.FormatMoney(b.amountCopper, true)))
        end

    elseif op == "X" then
        local cid, poster = f[2], f[3]
        WDF.DB.CancelOpenBounty(cid, poster, true)

    elseif op == "S" then
        local targetName, zone, ts = f[2], f[3], tonumber(f[4])
        WDF.DB.UpdateTargetSighting(targetName, zone, ts)

    elseif op == "Q" then
        local remoteVer = f[3]
        if remoteVer and not notifiedNewerVersion and IsRemoteVersionNewer(remoteVer, WDF.VERSION) then
            notifiedNewerVersion = true
            WDF.Print(string.format("|cffffd700Update Available:|r Wanted Dead Forever |cff44dd66v%s|r is out (you have v%s). Update on CurseForge / GitHub!",
                remoteVer, tostring(WDF.VERSION)))
        elseif remoteVer and IsRemoteVersionNewer(WDF.VERSION, remoteVer) then
            -- Gently inform older peer of our newer version once
            EnqueueAddon("V|" .. tostring(WDF.VERSION), "WHISPER", sender)
        end
        SendLedgerSnapshotTo(sender)

    elseif op == "V" then
        local remoteVer = f[2]
        if remoteVer and not notifiedNewerVersion and IsRemoteVersionNewer(remoteVer, WDF.VERSION) then
            notifiedNewerVersion = true
            WDF.Print(string.format("|cffffd700Update Available:|r Wanted Dead Forever |cff44dd66v%s|r is out (you have v%s). Update on CurseForge / GitHub!",
                remoteVer, tostring(WDF.VERSION)))
        end
    end
end

-- =============================================================================
-- CUSTOM CHANNEL AUTO-JOIN (ALWAYS LAST SLOT — NEVER BUMPS /1 GENERAL!)
-- =============================================================================
local function HideChannelFromAllChatFrames()
    if not ChatFrame_RemoveChannel then return end
    local num = NUM_CHAT_WINDOWS or 10
    for i = 1, num do
        local cf = _G["ChatFrame" .. i]
        if cf then
            pcall(ChatFrame_RemoveChannel, cf, CUSTOM_CHANNEL)
        end
    end
end

-- Inspect GetChannelList() -> returns wdfId, maxId, hasOtherChannel
local function InspectChannelSlots()
    if type(GetChannelList) ~= "function" then return nil, 0, false end
    local list = { GetChannelList() }
    local wdfId, maxId, hasOther = nil, 0, false
    for i = 1, #list, 3 do
        local cid = tonumber(list[i])
        local cname = list[i + 1]
        if cid and type(cname) == "string" then
            if cid > maxId then maxId = cid end
            if cname:lower() == CUSTOM_CHANNEL:lower() then
                wdfId = cid
            else
                hasOther = true
            end
        end
    end
    return wdfId, maxId, hasOther
end

-- Bubble WDFWantedNet down to the very last occupied channel slot so /1 General,
-- /2 Trade, /3 LocalDefense stay untouched in their original slots!
local function MoveWDFChannelToLast()
    local wdfId, maxId = InspectChannelSlots()
    if not wdfId or not maxId or wdfId >= maxId then return end

    local swapFn = (C_ChatInfo and C_ChatInfo.SwapChatChannelsByChannelIndex) or SwapChatChannelByLocalID
    if type(swapFn) == "function" then
        for slot = wdfId, maxId - 1 do
            pcall(swapFn, slot, slot + 1)
        end
    elseif type(LeaveChannelByName) == "function" and type(JoinTemporaryChannel) == "function" then
        -- Fallback if swap API unavailable: leave & rejoin at the end
        pcall(LeaveChannelByName, CUSTOM_CHANNEL)
        C_Timer.After(1.5, function()
            pcall(JoinTemporaryChannel, CUSTOM_CHANNEL)
            HideChannelFromAllChatFrames()
        end)
    end
end

local channelJoinAttempts = 0
local function JoinNetworkChannelDeferred()
    if WDF.DB.GetSettings().autoJoinChannel == false then return end

    local wdfId, _, hasOther = InspectChannelSlots()
    -- Wait for Blizzard's default channels (/1 General, /2 Trade, etc.) to join first!
    if not hasOther and channelJoinAttempts < 6 then
        channelJoinAttempts = channelJoinAttempts + 1
        C_Timer.After(2.0, JoinNetworkChannelDeferred)
        return
    end

    if not wdfId then
        if type(JoinTemporaryChannel) == "function" then
            pcall(JoinTemporaryChannel, CUSTOM_CHANNEL)
        elseif type(JoinChannelByName) == "function" then
            pcall(JoinChannelByName, CUSTOM_CHANNEL)
        end
    end

    HideChannelFromAllChatFrames()
    C_Timer.After(1.0, function()
        MoveWDFChannelToLast()
        HideChannelFromAllChatFrames()
    end)
end

local function FilterChannelMessage(_, _, msg, _, _, _, _, _, _, _, chanName)
    local plainMsg = WDF.Plain(msg)
    local plainChan = WDF.Plain(chanName)
    if type(plainChan) == "string" and plainChan:lower() == CUSTOM_CHANNEL:lower() then
        return true
    end
    if type(plainMsg) == "string" and plainMsg:sub(1, #CHANNEL_TAG) == CHANNEL_TAG then
        return true
    end
    return false
end

if ChatFrame_AddMessageEventFilter then
    ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL", FilterChannelMessage)
end

-- =============================================================================
-- EVENT DRIVER
-- =============================================================================
local evt = CreateFrame("Frame")
evt:RegisterEvent("PLAYER_LOGIN")
evt:RegisterEvent("PLAYER_ENTERING_WORLD")
evt:RegisterEvent("CHAT_MSG_ADDON")
evt:RegisterEvent("CHAT_MSG_CHANNEL")
evt:RegisterEvent("GROUP_ROSTER_UPDATE")

evt:SetScript("OnUpdate", function(_, elapsed)
    if #outbox == 0 then return end
    tickAccum = tickAccum + elapsed
    if tickAccum < QUEUE_TICK_SEC then return end
    tickAccum = 0

    local item = table.remove(outbox, 1)
    if item then
        SendAddonRaw(item.payload, item.chatType, item.target)
    end
end)

local didInitialWorldJoin = false
evt:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4, arg5, _, _, _, arg9)
    if event == "PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
        elseif RegisterAddonMessagePrefix then
            pcall(RegisterAddonMessagePrefix, PREFIX)
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not didInitialWorldJoin then
            didInitialWorldJoin = true
            channelJoinAttempts = 0
            -- Wait for Blizzard's /1 General, /2 Trade, /3 LocalDefense to settle first!
            C_Timer.After(6, function()
                JoinNetworkChannelDeferred()
                Comms.RequestSync(nil, false)
            end)
        else
            -- On zone/instance transitions, keep WDFWantedNet parked in the last slot
            C_Timer.After(2, MoveWDFChannelToLast)
        end
    elseif event == "CHAT_MSG_ADDON" then
        local pfx = WDF.Plain(arg1)
        if pfx ~= PREFIX then return end
        local body = WDF.Plain(arg2)
        local sender = WDF.Plain(arg4)
        HandlePacket(body, sender)
    elseif event == "CHAT_MSG_CHANNEL" then
        local text = WDF.Plain(arg1)
        local sender = WDF.Plain(arg2)
        local chanName = WDF.Plain(arg9)
        if type(text) == "string" and text:sub(1, #CHANNEL_TAG) == CHANNEL_TAG then
            if not chanName or chanName:lower() == CUSTOM_CHANNEL:lower() then
                HandlePacket(text:sub(#CHANNEL_TAG + 1), sender)
            end
        end
    elseif event == "GROUP_ROSTER_UPDATE" then
        if IsInGroup and IsInGroup() then
            EnqueueAddon("Q|" .. tostring(WDF.Now()), IsInRaid() and "RAID" or "PARTY")
        end
    end
end)
