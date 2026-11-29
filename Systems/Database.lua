local _, WDF = ...

local DB = {}
WDF.DB = DB

-- Core Gameplay Rules
DB.MAX_ACTIVE_BOUNTIES = 5        -- Max 5 active bounties per user at a time
DB.CANCEL_COOLDOWN_SEC = 3600     -- 1 hour timer before a poster can cancel an open bounty
DB.PAY_DEADLINE_SEC    = 86400    -- 24 hours after target is slain to mail gold -> auto-ban

local DEFAULTS = {
    version = 1,
    bounties = {},       -- [contractId] = bounty record (permanent registry!)
    tracked = {},        -- [targetKey] = true
    reputation = {},     -- [playerKey] = { name, paid, unpaid, totalPaidCopper, banned, banReason, bannedAt, bannedBy, fraudCount }
    deathNotes = {},     -- [targetKey] = personal grudge entry (integrated Death Notes!)
    knownPeers = {},     -- [peerKey] = displayName
    importedDeathNotes = false,
    settings = {
        alertsEnabled = true,
        alertSound = true,
        soundMuted = false,
        soundVolume = 1.0,
        alertSoundKey = "raid_warning",
        alertNewBounties = true,
        alertAllWantedSpotted = true, -- alert on any active bounty spotted, not just tracked
        minimapHidden = false,
        minimapAngle = 215,
        bookScale = 1.1,
        autoJoinChannel = true,
        showDeathPopup = true,
    },
    framePos = nil,
}

function DB.Ensure()
    if type(WantedDeadForeverDB) ~= "table" then
        WantedDeadForeverDB = {}
    end
    local s = WantedDeadForeverDB
    if type(s.bounties) ~= "table" then s.bounties = {} end
    if type(s.tracked) ~= "table" then s.tracked = {} end
    if type(s.reputation) ~= "table" then s.reputation = {} end
    if type(s.deathNotes) ~= "table" then s.deathNotes = {} end
    if type(s.knownPeers) ~= "table" then s.knownPeers = {} end
    if type(s.settings) ~= "table" then s.settings = {} end
    for k, v in pairs(DEFAULTS.settings) do
        if s.settings[k] == nil then
            s.settings[k] = v
        end
    end
    s.version = DEFAULTS.version

    -- One-time seamless migration if the player already has DeathNotesDB loaded
    if not s.importedDeathNotes and type(_G.DeathNotesDB) == "table" and type(_G.DeathNotesDB.entries) == "table" then
        local count = 0
        for key, old in pairs(_G.DeathNotesDB.entries) do
            if type(old) == "table" and type(old.name) == "string" and not s.deathNotes[key] then
                local copy = {}
                for ek, ev in pairs(old) do copy[ek] = ev end
                s.deathNotes[key] = copy
                count = count + 1
            end
        end
        s.importedDeathNotes = true
        if count > 0 then
            WDF.Print("Imported " .. count .. " sworn " .. (count == 1 and "enemy" or "enemies") .. " from Death Notes.")
        end
    end

    return s
end

function DB.GetSettings()
    return DB.Ensure().settings
end

function DB.ResetAll()
    local settings = DB.GetSettings()
    WantedDeadForeverDB = {
        version = DEFAULTS.version,
        bounties = {},
        tracked = {},
        reputation = {},
        deathNotes = {},
        knownPeers = {},
        importedDeathNotes = true,
        settings = settings,
        framePos = nil,
    }
    WDF.NotifyDataChanged()
end

-- =============================================================================
-- KNOWN PEERS (FOR DIRECT FRIEND WHISPER SYNC)
-- =============================================================================
function DB.AddKnownPeer(name)
    local clean = WDF.Trim(name)
    local key = WDF.MakeKey(clean)
    if not key or WDF.NamesMatch(clean, WDF.GetPlayerDisplayName()) then return end
    DB.Ensure().knownPeers[key] = clean
end

function DB.GetKnownPeers()
    local out = {}
    for _, name in pairs(DB.Ensure().knownPeers) do
        table.insert(out, name)
    end
    return out
end

-- =============================================================================
-- REPUTATION, HONESTY RATING & INSTANT BAN SYSTEM
-- =============================================================================
local function EnsureRep(playerName)
    local clean = WDF.Trim(playerName)
    local key = WDF.MakeKey(clean)
    if not key then return nil end
    local store = DB.Ensure()
    local rep = store.reputation[key]
    if not rep then
        rep = {
            key = key,
            name = clean,
            paid = 0,
            unpaid = 0,
            totalPaidCopper = 0,
            banned = false,
            banReason = nil,
            bannedAt = nil,
            bannedBy = nil,
            fraudCount = 0,
        }
        store.reputation[key] = rep
    elseif clean:find(" ", 1, true) and not (rep.name or ""):find(" ", 1, true) then
        rep.name = clean
    end
    return rep
end

function DB.IsBanned(playerName)
    local key = WDF.MakeKey(playerName)
    if not key then return false, nil end
    local rep = DB.Ensure().reputation[key]
    if rep and rep.banned then
        return true, rep.banReason or "Failure to pay bounty"
    end
    return false, nil
end

function DB.BanPlayer(playerName, reason, reportedBy, isFraud, ts)
    local rep = EnsureRep(playerName)
    if not rep then return nil end
    local alreadyBanned = rep.banned == true
    rep.banned = true
    rep.banReason = WDF.SanitizeWireText(reason or "Failure to pay bounty", 80)
    rep.bannedAt = tonumber(ts) or rep.bannedAt or WDF.Now()
    rep.bannedBy = WDF.Trim(reportedBy or WDF.GetPlayerDisplayName())
    if isFraud then
        rep.fraudCount = (rep.fraudCount or 0) + 1
    end
    WDF.NotifyDataChanged()
    return rep, not alreadyBanned
end

function DB.GetHonestyInfo(playerName)
    local key = WDF.MakeKey(playerName)
    local rep = key and DB.Ensure().reputation[key] or nil
    local paid = rep and (rep.paid or 0) or 0
    local unpaid = rep and (rep.unpaid or 0) or 0
    local total = paid + unpaid
    local totalCopper = rep and (rep.totalPaidCopper or 0) or 0

    if rep and rep.banned then
        local tag = (rep.fraudCount or 0) > 0 and "SUSPENDED · MISMATCH" or "SUSPENDED · UNPAID"
        return {
            label = tag,
            shortLabel = "SUSPENDED",
            pct = 0,
            paid = paid,
            unpaid = unpaid,
            totalPaidCopper = totalCopper,
            banned = true,
            banReason = rep.banReason,
            r = 0.72, g = 0.06, b = 0.06,
            hex = "|cffff3333",
        }
    end

    if total == 0 then
        return {
            label = "Unproven Patron",
            shortLabel = "Unproven",
            pct = nil,
            paid = 0,
            unpaid = 0,
            totalPaidCopper = 0,
            banned = false,
            r = 0.45, g = 0.32, b = 0.14,
            hex = "|cffccaa66",
        }
    end

    local pct = math.floor((paid / total) * 100 + 0.5)
    if pct >= 95 and paid >= 3 then
        return {
            label = string.format("Ironbound (%d%% · %d/%d)", pct, paid, total),
            shortLabel = string.format("Ironbound %d%%", pct),
            pct = pct, paid = paid, unpaid = unpaid, totalPaidCopper = totalCopper, banned = false,
            r = 0.10, g = 0.48, b = 0.16,
            hex = "|cff44dd66",
        }
    elseif pct >= 80 then
        return {
            label = string.format("Honorable (%d%% · %d/%d)", pct, paid, total),
            shortLabel = string.format("Honorable %d%%", pct),
            pct = pct, paid = paid, unpaid = unpaid, totalPaidCopper = totalCopper, banned = false,
            r = 0.16, g = 0.44, b = 0.18,
            hex = "|cff66cc66",
        }
    else
        return {
            label = string.format("Stained (%d%% · %d/%d)", pct, paid, total),
            shortLabel = string.format("Stained %d%%", pct),
            pct = pct, paid = paid, unpaid = unpaid, totalPaidCopper = totalCopper, banned = false,
            r = 0.62, g = 0.24, b = 0.08,
            hex = "|cffff7733",
        }
    end
end

-- =============================================================================
-- BOUNTY REGISTRY (PERMANENT — NEVER EXPIRES)
-- =============================================================================
function DB.GetBountyByID(id)
    if type(id) ~= "string" then return nil end
    return DB.Ensure().bounties[id:upper()]
end

function DB.GetPosterActiveCount(posterName)
    local count = 0
    for _, b in pairs(DB.Ensure().bounties) do
        if (b.status == "OPEN" or b.status == "SLAIN" or b.status == "MAIL_SENT")
            and WDF.NamesMatch(b.posterName, posterName) then
            count = count + 1
        end
    end
    return count
end

function DB.GetCancelRemainingSec(bounty)
    if not bounty or bounty.status ~= "OPEN" then return 0 end
    local elapsed = WDF.Now() - (tonumber(bounty.createdAt) or WDF.Now())
    return math.max(0, DB.CANCEL_COOLDOWN_SEC - elapsed)
end

function DB.GetPayRemainingSec(bounty)
    if not bounty or bounty.status ~= "SLAIN" then return 0 end
    local killAt = tonumber(bounty.killTime) or WDF.Now()
    return math.max(0, (killAt + DB.PAY_DEADLINE_SEC) - WDF.Now())
end

function DB.GetUnpaidContractsForPoster(posterName)
    local out = {}
    for _, b in pairs(DB.Ensure().bounties) do
        if b.status == "UNPAID" and WDF.NamesMatch(b.posterName, posterName) then
            table.insert(out, b)
        end
    end
    table.sort(out, function(a, b) return (a.unpaidAt or 0) > (b.unpaidAt or 0) end)
    return out
end

function DB.CreateBounty(opts)
    if type(opts) ~= "table" then return nil, "Invalid bounty data." end
    local posterName = WDF.Trim(opts.posterName or WDF.GetPlayerDisplayName())
    local posterKey = WDF.MakeKey(posterName)
    if not posterKey then return nil, "Unknown poster." end

    -- Suspension enforcement: suspended posters cannot post new bounties until redeemed!
    local banned, reason = DB.IsBanned(posterName)
    if banned then
        return nil, "Posting suspended (" .. tostring(reason) .. "). Use Redemption in Leaderboard -> Suspended to settle."
    end

    -- Max 5 active bounties per user at a time!
    local activeCount = DB.GetPosterActiveCount(posterName)
    if activeCount >= DB.MAX_ACTIVE_BOUNTIES then
        return nil, string.format("Maximum %d active bounties allowed at a time (%d/%d).",
            DB.MAX_ACTIVE_BOUNTIES, activeCount, DB.MAX_ACTIVE_BOUNTIES)
    end

    local targetName = WDF.Trim(opts.targetName)
    local targetKey = WDF.MakeKey(targetName)
    if not targetKey then return nil, "Enter a target name." end

    if WDF.NamesMatch(posterName, targetName) then
        return nil, "You cannot place a bounty on yourself."
    end

    local amountCopper = math.floor(tonumber(opts.amountCopper) or 0)
    if amountCopper < 100 then -- minimum 1 silver
        return nil, "Minimum bounty reward is 1 silver (0.01g)."
    end

    local now = tonumber(opts.createdAt) or WDF.Now()
    local id = opts.id and tostring(opts.id):upper() or WDF.GenerateContractID(posterName, targetName, amountCopper, now)
    local store = DB.Ensure()

    local tInfo = opts.targetInfo or {}
    local zone = WDF.SanitizeWireText(tInfo.zone or opts.targetZone or WDF.GetCurrentZone(), 48)
    local bounty = {
        id = id,
        targetName = targetName,
        targetKey = targetKey,
        targetClass = type(tInfo.class) == "string" and tInfo.class:upper() or nil,
        targetClassName = type(tInfo.className) == "string" and tInfo.className or nil,
        targetRace = type(tInfo.race) == "string" and tInfo.race or nil,
        targetRaceFile = type(tInfo.raceFile) == "string" and tInfo.raceFile or nil,
        targetSex = (type(tInfo.sex) == "number" and (tInfo.sex == 2 or tInfo.sex == 3)) and tInfo.sex or nil,
        targetLevel = (type(tInfo.level) == "number" and tInfo.level > 0) and tInfo.level or nil,
        targetFaction = type(tInfo.faction) == "string" and tInfo.faction or nil,
        targetGUID = type(tInfo.guid) == "string" and tInfo.guid or nil,
        targetZone = zone,
        lastSeenZone = zone,
        lastSeenAt = now,
        posterName = posterName,
        posterKey = posterKey,
        posterFaction = opts.posterFaction or WDF.GetPlayerFaction(),
        amountCopper = amountCopper,
        note = WDF.SanitizeWireText(opts.note or "", 72),
        createdAt = now,
        updatedAt = now,
        status = "OPEN", -- OPEN | SLAIN | MAIL_SENT | PAID | UNPAID | CANCELLED
        killerName = nil,
        killerKey = nil,
        killZone = nil,
        killTime = nil,
        proofType = nil,
        sealToken = nil,
        mailSentAt = nil,
        paidAt = nil,
        paidVia = nil,
        unpaidAt = nil,
        isTest = (opts.isTest == true) or (tInfo.isTest == true) or false,
    }

    store.bounties[id] = bounty
    EnsureRep(posterName)
    WDF.NotifyDataChanged()
    return bounty, nil
end

-- Merge a bounty received from the network (preserves more advanced states)
local STATUS_RANK = {
    OPEN = 1,
    CANCELLED = 2,
    SLAIN = 3,
    MAIL_SENT = 4,
    PAID = 5,
    UNPAID = 5,
}

function DB.UpsertRemoteBounty(data)
    if type(data) ~= "table" or not data.id then return nil, false end
    local id = tostring(data.id):upper()
    local posterName = WDF.Trim(data.posterName)
    local targetName = WDF.Trim(data.targetName)
    if posterName == "" or targetName == "" then return nil, false end

    -- Reject new OPEN bounties from banned posters!
    if (data.status or "OPEN") == "OPEN" and DB.IsBanned(posterName) then
        return nil, false
    end

    local store = DB.Ensure()
    local existing = store.bounties[id]
    if existing then
        -- Enrich metadata without regressing status
        if data.targetClass and not existing.targetClass then existing.targetClass = data.targetClass end
        if data.targetRace and not existing.targetRace then existing.targetRace = data.targetRace end
        if data.targetLevel and not existing.targetLevel then existing.targetLevel = data.targetLevel end
        if data.lastSeenAt and data.lastSeenAt > (existing.lastSeenAt or 0) then
            existing.lastSeenAt = data.lastSeenAt
            existing.lastSeenZone = data.lastSeenZone or existing.lastSeenZone
        end
        return existing, false
    end

    local createdAt = tonumber(data.createdAt) or WDF.Now()
    local bounty = {
        id = id,
        targetName = targetName,
        targetKey = WDF.MakeKey(targetName),
        targetClass = data.targetClass,
        targetClassName = data.targetClassName,
        targetRace = data.targetRace,
        targetRaceFile = data.targetRaceFile or data.targetRace,
        targetSex = tonumber(data.targetSex),
        targetLevel = tonumber(data.targetLevel),
        targetFaction = data.targetFaction,
        targetZone = data.targetZone or "Azeroth",
        lastSeenZone = data.lastSeenZone or data.targetZone or "Azeroth",
        lastSeenAt = tonumber(data.lastSeenAt) or createdAt,
        posterName = posterName,
        posterKey = WDF.MakeKey(posterName),
        posterFaction = data.posterFaction or WDF.GetPlayerFaction(),
        amountCopper = math.floor(tonumber(data.amountCopper) or 0),
        note = WDF.SanitizeWireText(data.note or "", 72),
        createdAt = createdAt,
        updatedAt = createdAt,
        status = "OPEN",
    }
    store.bounties[id] = bounty
    EnsureRep(posterName)
    WDF.NotifyDataChanged()
    return bounty, true
end

-- First-come, first-served: claim all OPEN contracts on targetName for killerName
function DB.ClaimKillForTarget(targetName, killerName, killZone, proofType, killTimeOverride, explicitId, explicitSeal)
    local targetKey = WDF.MakeKey(targetName)
    local cleanKiller = WDF.Trim(killerName)
    local killerKey = WDF.MakeKey(cleanKiller)
    if not targetKey or not killerKey then return {} end

    -- Banned cheaters cannot claim bounties
    if DB.IsBanned(cleanKiller) then return {} end

    local store = DB.Ensure()
    local now = tonumber(killTimeOverride) or WDF.Now()
    local zone = WDF.SanitizeWireText(killZone or WDF.GetCurrentZone(), 48)
    local claimed = {}

    for _, b in pairs(store.bounties) do
        local idMatches = (not explicitId) or (b.id == explicitId:upper())
        if idMatches and b.status == "OPEN" and WDF.NamesMatch(b.targetName, targetName) then
            -- First-come first-served lock to this exact killer!
            local expectedSeal = WDF.ComputeSealToken(b.id, cleanKiller, b.targetName, b.posterName, b.amountCopper, now)
            if explicitSeal and explicitSeal:upper() ~= expectedSeal then
                -- Reject forged/mismatched seal!
            else
                b.status = "SLAIN"
                b.killerName = cleanKiller
                b.killerKey = killerKey
                b.killZone = zone
                b.killTime = now
                b.proofType = proofType or "WORLD_PVP"
                b.sealToken = expectedSeal
                b.updatedAt = now
                table.insert(claimed, b)
            end
        end
    end

    if #claimed > 0 then
        store.tracked[targetKey] = nil
        WDF.NotifyDataChanged()
    end
    return claimed
end

-- Lock 1 verified: Poster dispatched real Send Money gold mail (pauses 24h auto-ban while in transit!)
function DB.MarkMailSent(contractId, posterName, ts)
    local b = DB.GetBountyByID(contractId)
    if not b then return false end
    if b.status ~= "SLAIN" and b.status ~= "MAIL_SENT" then return false end
    if posterName and b.posterName and not WDF.NamesMatch(posterName, b.posterName) then
        return false
    end
    b.status = "MAIL_SENT"
    b.mailSentAt = tonumber(ts) or WDF.Now()
    b.updatedAt = b.mailSentAt
    WDF.NotifyDataChanged()
    return true, b
end

-- Lock 2 verified: Hunter's inbox received the real gold -> boosts Poster Honesty & unlocks Leaderboard!
function DB.MarkBountyPaid(contractId, paidVia, ts)
    local b = DB.GetBountyByID(contractId)
    if not b then return false, "Contract not found." end
    if b.status == "PAID" then return false, "Already paid." end
    if b.status ~= "SLAIN" and b.status ~= "MAIL_SENT" then
        return false, "Contract must be slain before payment."
    end

    local now = tonumber(ts) or WDF.Now()
    b.status = "PAID"
    b.paidAt = now
    b.paidVia = paidVia or "MAIL_RECEIPT"
    b.updatedAt = now

    local rep = EnsureRep(b.posterName)
    if rep then
        rep.paid = (rep.paid or 0) + 1
        rep.totalPaidCopper = (rep.totalPaidCopper or 0) + (b.amountCopper or 0)
    end

    WDF.NotifyDataChanged()
    return true, b
end

-- Automatic 24-hour Unpaid Default -> Does NOT enter Leaderboard, auto-bans poster + stains honor!
function DB.MarkBountyUnpaid(contractId, reporterName, ts)
    local b = DB.GetBountyByID(contractId)
    if not b then return false, "Contract not found." end
    if b.status == "PAID" then return false, "Contract is already paid." end
    if b.status == "UNPAID" then return false, "Already marked unpaid." end
    if b.status ~= "SLAIN" and b.status ~= "MAIL_SENT" then
        return false, "Contract has not been slain yet."
    end

    local now = tonumber(ts) or WDF.Now()
    b.status = "UNPAID"
    b.unpaidAt = now
    b.updatedAt = now

    local rep = EnsureRep(b.posterName)
    if rep then
        rep.unpaid = (rep.unpaid or 0) + 1
        rep.banned = true
        rep.banReason = "Missed 24h payment on #" .. b.id .. " (" .. WDF.FormatMoney(b.amountCopper, false) .. ")"
        rep.bannedAt = now
        rep.bannedBy = WDF.Trim(reporterName or "24h Auto-Timer")
    end

    WDF.NotifyDataChanged()
    return true, b
end

-- Sweeps all un-sent SLAIN bounties; any contract past 24h automatically moves to UNPAID & bans poster!
function DB.ProcessOverdueBounties()
    local now = WDF.Now()
    local newlyExpired = {}
    for _, b in pairs(DB.Ensure().bounties) do
        if b.status == "SLAIN" and b.killTime then
            if now >= (b.killTime + DB.PAY_DEADLINE_SEC) then
                local ok = DB.MarkBountyUnpaid(b.id, "24h Auto-Timer", now)
                if ok then
                    table.insert(newlyExpired, b)
                end
            end
        end
    end
    if #newlyExpired > 0 then
        local me = WDF.GetPlayerDisplayName()
        for _, b in ipairs(newlyExpired) do
            if WDF.NamesMatch(b.posterName, me) then
                WDF.Print(string.format("|cffff3333PAYMENT OVERDUE (24h):|r Bounty #%s is now UNPAID and posting is suspended. Open Leaderboard -> Suspended and click |cffffd700Redemption|r to settle your balance!",
                    b.id))
            end
        end
    end
    return newlyExpired
end

-- Start Redemption: flags an overdue UNPAID contract so the Mailbox Overlay offers 1-click Redemption Pre-Fill!
function DB.StartRedemption(contractId)
    local b = DB.GetBountyByID(contractId)
    if not b then return false, "Contract not found." end
    if b.status ~= "UNPAID" then return false, "Only UNPAID contracts can be redeemed." end
    if not WDF.NamesMatch(b.posterName, WDF.GetPlayerDisplayName()) then
        return false, "Only the poster can redeem this debt."
    end
    local rep = DB.Ensure().reputation[b.posterKey]
    if rep and (rep.fraudCount or 0) > 0 then
        return false, "Payment mismatch suspensions cannot be auto-redeemed."
    end
    b.redemptionActive = true
    b.updatedAt = WDF.Now()
    WDF.NotifyDataChanged()
    return true, b
end

-- Complete Redemption: called automatically when poster sends the verified Redemption gold mail (or synced from network)!
function DB.CompleteRedemption(contractId, ts)
    local b = DB.GetBountyByID(contractId)
    if not b then return false, "Contract not found." end
    if b.status ~= "UNPAID" then return false, "Contract is not in UNPAID state." end

    local now = tonumber(ts) or WDF.Now()
    b.status = "PAID"
    b.redemptionActive = false
    b.redeemedAt = now
    b.paidAt = now
    b.paidVia = "REDEMPTION"
    b.updatedAt = now

    local rep = EnsureRep(b.posterName)
    if rep then
        rep.paid = (rep.paid or 0) + 1
        rep.totalPaidCopper = (rep.totalPaidCopper or 0) + (b.amountCopper or 0)
        -- Lift ban automatically once ALL unpaid debts for this poster are redeemed (and no fraud ban exists)!
        local remainingUnpaid = DB.GetUnpaidContractsForPoster(b.posterName)
        if #remainingUnpaid == 0 and (rep.fraudCount or 0) == 0 then
            rep.banned = false
            rep.banReason = nil
            rep.redeemedAt = now
        end
    end

    WDF.NotifyDataChanged()
    return true, b
end

function DB.CancelOpenBounty(contractId, requesterName, skipCooldownCheck)
    local b = DB.GetBountyByID(contractId)
    if not b then return false, "Contract not found." end
    if b.status ~= "OPEN" then
        return false, "Only unslain OPEN bounties can be cancelled."
    end
    if requesterName and not WDF.NamesMatch(requesterName, b.posterName) then
        return false, "Only the original poster can cancel this bounty."
    end
    if not skipCooldownCheck then
        local rem = DB.GetCancelRemainingSec(b)
        if rem > 0 then
            return false, "You must wait " .. WDF.FormatCountdown(rem) .. " before cancelling this bounty (1h minimum)."
        end
    end
    b.status = "CANCELLED"
    b.updatedAt = WDF.Now()
    WDF.NotifyDataChanged()
    return true, b
end

-- Periodic 30-second sweeper for automatic 24h payment deadlines
local sweepFrame = CreateFrame("Frame")
local sweepAccum = 0
sweepFrame:SetScript("OnUpdate", function(_, elapsed)
    sweepAccum = sweepAccum + elapsed
    if sweepAccum < 30 then return end
    sweepAccum = 0
    DB.ProcessOverdueBounties()
end)

function DB.UpdateTargetSighting(targetName, zone, ts, info)
    local targetKey = WDF.MakeKey(targetName)
    if not targetKey then return false end
    local now = tonumber(ts) or WDF.Now()
    local cleanZone = WDF.SanitizeWireText(zone or WDF.GetCurrentZone(), 48)
    local updated = false

    for _, b in pairs(DB.Ensure().bounties) do
        if b.status == "OPEN" and WDF.NamesMatch(b.targetName, targetName) then
            if now >= (b.lastSeenAt or 0) then
                b.lastSeenAt = now
                b.lastSeenZone = cleanZone
                if type(info) == "table" then
                    if info.class then b.targetClass = info.class:upper() end
                    if info.className then b.targetClassName = info.className end
                    if info.race then b.targetRace = info.race end
                    if info.raceFile then b.targetRaceFile = info.raceFile end
                    if info.sex then b.targetSex = info.sex end
                    if info.level and info.level > 0 then b.targetLevel = info.level end
                    if info.faction then b.targetFaction = info.faction end
                    if info.guid then b.targetGUID = info.guid end
                end
                updated = true
            end
        end
    end

    if updated then
        WDF.NotifyDataChanged()
    end
    return updated
end

-- =============================================================================
-- TRACKING ("TAKE BOUNTY" TOGGLE) & QUERIES
-- =============================================================================
function DB.IsTargetTracked(targetNameOrKey)
    local key = WDF.MakeKey(targetNameOrKey)
    return key and DB.Ensure().tracked[key] == true or false
end

function DB.SetTargetTracked(targetNameOrKey, state)
    local key = WDF.MakeKey(targetNameOrKey)
    if not key then return end
    DB.Ensure().tracked[key] = state and true or nil
    WDF.NotifyDataChanged()
end

function DB.GetOpenBounties()
    local list = {}
    for _, b in pairs(DB.Ensure().bounties) do
        if b.status == "OPEN" then
            table.insert(list, b)
        end
    end
    table.sort(list, function(a, b)
        return (a.createdAt or 0) > (b.createdAt or 0)
    end)
    return list
end

function DB.FindBestOpenBountyForTarget(targetName)
    local best = nil
    for _, b in pairs(DB.Ensure().bounties) do
        if b.status == "OPEN" and WDF.NamesMatch(b.targetName, targetName) then
            if not best or (b.amountCopper or 0) > (best.amountCopper or 0) then
                best = b
            end
        end
    end
    return best
end

function DB.GetTargetActivePot(targetNameOrKey)
    local total, count = 0, 0
    for _, b in pairs(DB.Ensure().bounties) do
        if b.status == "OPEN" and WDF.NamesMatch(b.targetName, targetNameOrKey) then
            total = total + (b.amountCopper or 0)
            count = count + 1
        end
    end
    return total, count
end

-- Most Wanted threshold: 3+ stacked patrons OR 20g+ combined pot
DB.MOST_WANTED_PATRONS = 3
DB.MOST_WANTED_COPPER  = 200000 -- 20g

function DB.IsMostWanted(totalPotCopper, patronCount)
    return (tonumber(patronCount) or 0) >= DB.MOST_WANTED_PATRONS
        or (tonumber(totalPotCopper) or 0) >= DB.MOST_WANTED_COPPER
end

-- Extract base zone name (strips subzone "(...)" for clean zone filtering)
local function BaseZoneName(z)
    if type(z) ~= "string" then return "" end
    local base = z:match("^(.-)%s*%(") or z
    return WDF.Trim(base)
end

function DB.GetActiveZones()
    local seen, out = {}, {}
    for _, b in pairs(DB.Ensure().bounties) do
        if b.status == "OPEN" then
            local z = BaseZoneName(b.lastSeenZone or b.targetZone or "")
            if z ~= "" and not seen[z:lower()] then
                seen[z:lower()] = true
                table.insert(out, z)
            end
        end
    end
    table.sort(out)
    return out
end

-- Group OPEN bounties by targetName for stacked Wanted Posters on the Wanted Board!
function DB.GetGroupedActiveTargets(searchText, onlyTracked, zoneFilter)
    local query = WDF.Trim(searchText or ""):lower()
    local zFilter = WDF.Trim(zoneFilter or "")
    local curBaseZone = BaseZoneName(WDF.GetCurrentZone()):lower()
    local groups = {}

    for _, b in pairs(DB.Ensure().bounties) do
        if b.status == "OPEN" then
            local k = b.targetKey or WDF.MakeKey(b.targetName)
            if k then
                local g = groups[k]
                if not g then
                    g = {
                        key = k,
                        name = b.targetName,
                        class = b.targetClass,
                        className = b.targetClassName,
                        race = b.targetRace,
                        raceFile = b.targetRaceFile,
                        sex = b.targetSex,
                        level = b.targetLevel,
                        faction = b.targetFaction,
                        lastZone = b.lastSeenZone or b.targetZone or "Azeroth",
                        lastSeenAt = b.lastSeenAt or b.createdAt or 0,
                        totalPot = 0,
                        bounties = {},
                        tracked = DB.IsTargetTracked(k),
                    }
                    groups[k] = g
                end
                if not g.class and b.targetClass then g.class = b.targetClass end
                if not g.className and b.targetClassName then g.className = b.targetClassName end
                if not g.race and b.targetRace then g.race = b.targetRace end
                if not g.raceFile and b.targetRaceFile then g.raceFile = b.targetRaceFile end
                if not g.sex and b.targetSex then g.sex = b.targetSex end
                if (b.targetLevel or 0) > (g.level or 0) then g.level = b.targetLevel end
                if not g.faction and b.targetFaction then g.faction = b.targetFaction end
                if (b.lastSeenAt or 0) > (g.lastSeenAt or 0) then
                    g.lastSeenAt = b.lastSeenAt
                    g.lastZone = b.lastSeenZone or b.targetZone or g.lastZone
                end
                g.totalPot = g.totalPot + (b.amountCopper or 0)
                table.insert(g.bounties, b)
            end
        end
    end

    local out = {}
    for _, g in pairs(groups) do
        table.sort(g.bounties, function(a, b) return (a.amountCopper or 0) > (b.amountCopper or 0) end)
        g.isMostWanted = DB.IsMostWanted(g.totalPot, #g.bounties)
        local keep = true
        if onlyTracked and not g.tracked then keep = false end

        -- Zone filter: "__CURRENT__" (This Zone) or specific zone name
        if keep and zFilter ~= "" and zFilter ~= "ALL" then
            local targetBase = BaseZoneName(g.lastZone):lower()
            if zFilter == "__CURRENT__" then
                if targetBase ~= curBaseZone then keep = false end
            else
                if targetBase ~= zFilter:lower() then keep = false end
            end
        end

        if keep and query ~= "" then
            local matched = (g.name or ""):lower():find(query, 1, true)
                or (g.lastZone or ""):lower():find(query, 1, true)
                or (g.className or ""):lower():find(query, 1, true)
                or (g.race or ""):lower():find(query, 1, true)
            if not matched then
                for _, b in ipairs(g.bounties) do
                    if (b.posterName or ""):lower():find(query, 1, true)
                        or (b.note or ""):lower():find(query, 1, true) then
                        matched = true
                        break
                    end
                end
            end
            if not matched then keep = false end
        end
        if keep then
            table.insert(out, g)
        end
    end

    table.sort(out, function(a, b)
        if a.tracked ~= b.tracked then return a.tracked end
        if a.isMostWanted ~= b.isMostWanted then return a.isMostWanted end
        if a.totalPot ~= b.totalPot then return a.totalPot > b.totalPot end
        return (a.lastSeenAt or 0) > (b.lastSeenAt or 0)
    end)
    return out
end

-- Contracts involving the local player (as hunter or poster)
function DB.GetMyContracts(filterMode)
    local me = WDF.GetPlayerDisplayName()
    local list = {}
    for _, b in pairs(DB.Ensure().bounties) do
        local isPoster = WDF.NamesMatch(b.posterName, me)
        local isKiller = b.killerName and WDF.NamesMatch(b.killerName, me)
        local isTrackedOpen = b.status == "OPEN" and DB.IsTargetTracked(b.targetKey)

        local include = false
        if filterMode == "hunter" then
            include = isKiller or isTrackedOpen
        elseif filterMode == "poster" then
            include = isPoster
        else
            include = isPoster or isKiller or isTrackedOpen
        end

        if include and b.status ~= "CANCELLED" then
            table.insert(list, b)
        end
    end

    local priority = { SLAIN = 1, MAIL_SENT = 2, OPEN = 3, PAID = 4, UNPAID = 5 }
    table.sort(list, function(a, b)
        local pa = priority[a.status] or 9
        local pb = priority[b.status] or 9
        if pa ~= pb then return pa < pb end
        return (a.updatedAt or 0) > (b.updatedAt or 0)
    end)
    return list
end

-- =============================================================================
-- PAID LEADERBOARD & HALL OF SHAME (STRICTLY PAID BOUNTIES ONLY!)
-- =============================================================================
function DB.GetLeaderboard(mode)
    local store = DB.Ensure()

    if mode == "shame" then
        local out = {}
        for _, rep in pairs(store.reputation) do
            if rep.banned then
                table.insert(out, {
                    key = rep.key,
                    name = rep.name,
                    sub = rep.banReason or "Unpaid contract",
                    metric = (rep.fraudCount or 0) > 0 and "DISPUTED" or "UNPAID",
                    sortVal = rep.bannedAt or 0,
                    rep = rep,
                })
            end
        end
        table.sort(out, function(a, b) return a.sortVal > b.sortVal end)
        return out
    end

    local hunters = {}
    local outlaws = {}
    local patrons = {}

    for _, b in pairs(store.bounties) do
        if b.status == "PAID" then
            -- Top Hunters
            if b.killerName then
                local hk = WDF.MakeKey(b.killerName)
                local h = hunters[hk] or { key = hk, name = b.killerName, kills = 0, gold = 0, lastAt = 0 }
                h.kills = h.kills + 1
                h.gold = h.gold + (b.amountCopper or 0)
                h.lastAt = math.max(h.lastAt, b.paidAt or 0)
                hunters[hk] = h
            end
            -- Most Wanted Outlaws (paid bounties collected on their head)
            if b.targetName then
                local tk = WDF.MakeKey(b.targetName)
                local t = outlaws[tk] or {
                    key = tk, name = b.targetName, class = b.targetClass, race = b.targetRace,
                    raceFile = b.targetRaceFile, sex = b.targetSex, faction = b.targetFaction,
                    deaths = 0, gold = 0, lastAt = 0,
                }
                t.deaths = t.deaths + 1
                t.gold = t.gold + (b.amountCopper or 0)
                t.lastAt = math.max(t.lastAt, b.paidAt or 0)
                outlaws[tk] = t
            end
            -- Honorable Patrons
            if b.posterName then
                local pk = WDF.MakeKey(b.posterName)
                local p = patrons[pk] or { key = pk, name = b.posterName, paid = 0, gold = 0, lastAt = 0 }
                p.paid = p.paid + 1
                p.gold = p.gold + (b.amountCopper or 0)
                p.lastAt = math.max(p.lastAt, b.paidAt or 0)
                patrons[pk] = p
            end
        end
    end

    local out = {}
    if mode == "outlaws" then
        for _, t in pairs(outlaws) do
            table.insert(out, {
                key = t.key, name = t.name, class = t.class, race = t.race, raceFile = t.raceFile,
                sex = t.sex, faction = t.faction,
                count = t.deaths, gold = t.gold, lastAt = t.lastAt,
                metric = WDF.FormatMoney(t.gold, false),
                sub = string.format("Claimed %d %s (Paid)", t.deaths, t.deaths == 1 and "time" or "times"),
            })
        end
        table.sort(out, function(a, b)
            if a.gold ~= b.gold then return a.gold > b.gold end
            return a.count > b.count
        end)
    elseif mode == "patrons" then
        for _, p in pairs(patrons) do
            local honesty = DB.GetHonestyInfo(p.name)
            table.insert(out, {
                key = p.key, name = p.name,
                count = p.paid, gold = p.gold, lastAt = p.lastAt,
                metric = WDF.FormatMoney(p.gold, false),
                sub = honesty.shortLabel .. " · " .. p.paid .. " Paid",
            })
        end
        table.sort(out, function(a, b)
            if a.gold ~= b.gold then return a.gold > b.gold end
            return a.count > b.count
        end)
    else
        -- Default: Top Hunters
        for _, h in pairs(hunters) do
            table.insert(out, {
                key = h.key, name = h.name,
                count = h.kills, gold = h.gold, lastAt = h.lastAt,
                metric = WDF.FormatMoney(h.gold, false),
                sub = string.format("%d Paid %s", h.kills, h.kills == 1 and "Bounty" or "Bounties"),
            })
        end
        table.sort(out, function(a, b)
            if a.count ~= b.count then return a.count > b.count end
            return a.gold > b.gold
        end)
    end
    return out
end

-- =============================================================================
-- INTEGRATED DEATH NOTES GRIMOIRE (PERSONAL GRUDGES & TALLIES)
-- =============================================================================
local function ApplyDeathNoteMeta(entry, info)
    if type(info) ~= "table" then return end
    if type(info.class) == "string" and info.class ~= "" then entry.class = info.class:upper() end
    if type(info.className) == "string" and info.className ~= "" then entry.className = info.className end
    if type(info.race) == "string" and info.race ~= "" then entry.race = info.race end
    if type(info.raceFile) == "string" and info.raceFile ~= "" then entry.raceFile = info.raceFile end
    if type(info.sex) == "number" and (info.sex == 2 or info.sex == 3) then entry.sex = info.sex end
    if type(info.level) == "number" and info.level > 0 then entry.level = info.level end
    if type(info.faction) == "string" and info.faction ~= "" then entry.faction = info.faction end
    if type(info.guid) == "string" and info.guid ~= "" then entry.lastGUID = info.guid end
end

function DB.FindDeathNoteByName(rawName)
    local store = DB.Ensure()
    local key = WDF.MakeKey(rawName)
    if not key then return nil end
    if store.deathNotes[key] then return store.deathNotes[key] end

    local firstWord = key:match("^(%S+)")
    if not firstWord then return nil end
    local match, count = nil, 0
    for ek, entry in pairs(store.deathNotes) do
        local eFirst = ek:match("^(%S+)")
        if ek == firstWord or eFirst == key or (not key:find(" ", 1, true) and eFirst == firstWord) then
            match = entry
            count = count + 1
        end
    end
    return count == 1 and match or nil
end

function DB.FindDeathNoteByGUID(guid)
    guid = WDF.Plain(guid)
    if type(guid) ~= "string" or guid == "" then return nil end
    for _, entry in pairs(DB.Ensure().deathNotes) do
        if entry.lastGUID == guid then return entry end
    end
    return nil
end

function DB.RecordKillerDeath(rawName, info)
    local store = DB.Ensure()
    local cleanName = WDF.Trim(rawName)
    local key = WDF.MakeKey(cleanName)
    if not key then return nil, false, false end

    local entry = DB.FindDeathNoteByName(cleanName)
    local isNew = false
    if entry then
        if cleanName:find(" ", 1, true) and not (entry.name or ""):find(" ", 1, true) then
            store.deathNotes[entry.key] = nil
            entry.key = key
            entry.name = cleanName
            store.deathNotes[key] = entry
        end
        ApplyDeathNoteMeta(entry, info)
    else
        isNew = true
        local now = WDF.Now()
        entry = {
            key = key,
            name = cleanName,
            deathsToThem = 0,
            pendingErase = false,
            createdAt = now,
            lastUpdated = now,
            lastZone = (info and info.zone) or WDF.GetCurrentZone(),
            lastKilledByChar = WDF.GetPlayerDisplayName(),
        }
        ApplyDeathNoteMeta(entry, info)
        store.deathNotes[key] = entry
    end

    local wasPending = entry.pendingErase == true
    entry.deathsToThem = (entry.deathsToThem or 0) + 1
    entry.pendingErase = false
    entry.avenged = false
    entry.lastZone = (info and info.zone) or WDF.GetCurrentZone()
    entry.lastUpdated = WDF.Now()
    entry.lastKilledByChar = WDF.GetPlayerDisplayName()

    WDF.NotifyDataChanged()
    return entry, isNew, wasPending
end

function DB.MarkPendingRevenge(rawName, info)
    local entry = DB.FindDeathNoteByName(rawName)
    if not entry or entry.pendingErase then return nil end
    ApplyDeathNoteMeta(entry, info)
    entry.pendingErase = true
    entry.avenged = true
    entry.avengedAt = WDF.Now()
    entry.avengedZone = (info and info.zone) or WDF.GetCurrentZone()
    entry.avengedByChar = WDF.GetPlayerDisplayName()
    entry.lastUpdated = WDF.Now()
    WDF.NotifyDataChanged()
    return entry
end

function DB.UpdateDeathNotePassive(rawName, info)
    local entry = DB.FindDeathNoteByName(rawName)
    if not entry then return nil end
    ApplyDeathNoteMeta(entry, info)
    return entry
end

function DB.DeleteDeathNote(key)
    local store = DB.Ensure()
    if not key or not store.deathNotes[key] then return false end
    store.deathNotes[key] = nil
    WDF.NotifyDataChanged()
    return true
end

function DB.GetPendingEraseKeys()
    local keys = {}
    for key, entry in pairs(DB.Ensure().deathNotes) do
        if entry.pendingErase then table.insert(keys, key) end
    end
    return keys
end

function DB.GetDeathNotesFiltered(searchText)
    local query = WDF.Trim(searchText or ""):lower()
    local list = {}
    for _, entry in pairs(DB.Ensure().deathNotes) do
        local keep = true
        if query ~= "" then
            local m = (entry.name or ""):lower():find(query, 1, true)
                or (entry.lastZone or ""):lower():find(query, 1, true)
                or (entry.className or ""):lower():find(query, 1, true)
                or (entry.race or ""):lower():find(query, 1, true)
            if not m then keep = false end
        end
        if keep then table.insert(list, entry) end
    end
    table.sort(list, function(a, b)
        if (a.pendingErase == true) ~= (b.pendingErase == true) then
            return a.pendingErase == true
        end
        if (a.lastUpdated or 0) ~= (b.lastUpdated or 0) then
            return (a.lastUpdated or 0) > (b.lastUpdated or 0)
        end
        return (a.name or "") < (b.name or "")
    end)
    return list
end

function DB.GetSummaryCounts()
    local store = DB.Ensure()
    local openBounties, pendingCod, paidTotal, deathNotesActive, deathNotesPending = 0, 0, 0, 0, 0
    local me = WDF.GetPlayerDisplayName()

    for _, b in pairs(store.bounties) do
        if b.status == "OPEN" then
            openBounties = openBounties + 1
        elseif b.status == "SLAIN" or b.status == "MAIL_SENT" then
            if WDF.NamesMatch(b.posterName, me) or (b.killerName and WDF.NamesMatch(b.killerName, me)) then
                pendingCod = pendingCod + 1
            end
        elseif b.status == "PAID" then
            paidTotal = paidTotal + 1
        end
    end
    for _, e in pairs(store.deathNotes) do
        if e.pendingErase then
            deathNotesPending = deathNotesPending + 1
        else
            deathNotesActive = deathNotesActive + 1
        end
    end
    return openBounties, pendingCod, paidTotal, deathNotesActive, deathNotesPending
end
