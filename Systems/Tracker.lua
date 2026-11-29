-- Open-World Azeroth PvP Tracker (WoW Forever / Interface 16001 safe — NO CLEU).
-- Handles:
--   * Killer detection on player death (C_DeathRecap + hostile cache + Killer Picker)
--   * Passive target spotting for Wanted Board targets & Death Notes enemies
--   * First-come, first-served open-world bounty kill confirmation + Death Notes revenge
local _, WDF = ...

local Tracker = {}
WDF.Tracker = Tracker

local HOSTILE_WINDOW_SEC = 15
local ALERT_COOLDOWN_SEC = 45
local SIGHTING_COOLDOWN_SEC = 35
local KILL_DEDUPE_SEC = 5

local recentHostiles = {}       -- key -> hostile record
local guidToHostile = {}        -- guid -> hostile record
local lastAlertTime = {}        -- key -> GetTime()
local lastSightingTime = {}     -- key -> GetTime()
local lastKillTime = {}         -- key -> GetTime()
local lastCombatTime = 0
local inCombat = false

-- =============================================================================
-- STRICT OPEN-WORLD AZEROTH GUARD (BGs, Arenas, Dungeons, Raids excluded!)
-- =============================================================================
function Tracker.IsOpenWorld()
    local inside, instType = WDF.SafeCall(IsInInstance)
    if inside then return false end
    if type(instType) == "string" and instType ~= "" and instType ~= "none" then
        return false
    end
    return true
end

-- =============================================================================
-- CHAT FORMAT PATTERN BUILDER (FOR HONOR / HOSTILE DEATH LINES)
-- =============================================================================
local function BuildFormatPattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local out, order, i = {}, {}, 1
    while i <= #fmt do
        local c = fmt:sub(i, i)
        if c == "%" then
            local pos, conv = fmt:match("^%%(%d)%$([sd])", i)
            local skip = 4
            if not conv then
                conv = fmt:match("^%%([sd])", i)
                skip = 2
            end
            if conv then
                order[#order + 1] = tonumber(pos) or (#order + 1)
                out[#out + 1] = conv == "d" and "([%d%.,]+)" or "(.-)"
                i = i + skip
            elseif fmt:sub(i + 1, i + 1) == "%" then
                out[#out + 1] = "%%"
                i = i + 2
            else
                out[#out + 1] = "%%"
                i = i + 1
            end
        elseif c:find("[%(%)%.%+%-%*%?%[%]%^%$]") then
            out[#out + 1] = "%" .. c
            i = i + 1
        else
            out[#out + 1] = c
            i = i + 1
        end
    end
    return { pattern = "^" .. table.concat(out), order = order }
end

local function MatchPattern(compiled, text)
    if not compiled or type(text) ~= "string" then return nil end
    local caps = { text:match(compiled.pattern) }
    if #caps == 0 then return nil end
    local args = {}
    for k, argIdx in ipairs(compiled.order) do
        args[argIdx] = caps[k]
    end
    return args
end

local chatPatterns
local function GetChatPatterns()
    if chatPatterns then return chatPatterns end
    chatPatterns = {
        honor1 = BuildFormatPattern(_G.COMBATLOG_HONORGAIN),
        honor2 = BuildFormatPattern(_G.COMBATLOG_HONORGAIN_NO_RANK),
        honor3 = BuildFormatPattern(_G.COMBATLOG_HONORGAIN_EXHAUSTION1),
        honor4 = BuildFormatPattern(_G.COMBATLOG_HONORGAIN_EXHAUSTION2),
        dies = BuildFormatPattern(_G.UNITDIESOTHER),
        slain = BuildFormatPattern(_G.SELFKILLOTHER),
    }
    return chatPatterns
end

-- =============================================================================
-- SECRET-SAFE HOSTILE UNIT INSPECTION & SPOTTING RADAR
-- =============================================================================
function Tracker.InspectUnit(unit, allowFriendly)
    if not unit then return nil end
    if not WDF.SafeCall(UnitIsPlayer, unit) then return nil end
    if WDF.SafeCall(UnitIsUnit, unit, "player") then return nil end

    local canAttack = WDF.SafeCall(UnitCanAttack, "player", unit)
    if not allowFriendly and not canAttack then return nil end

    local fullName = WDF.GetUnitFullName(unit)
    if not fullName or fullName == "" then return nil end

    local className, classToken = WDF.SafeCall(UnitClass, unit)
    local raceName, raceFile = WDF.SafeCall(UnitRace, unit)
    local sex = WDF.SafeCall(UnitSex, unit)
    local level = WDF.SafeCall(UnitLevel, unit)
    local faction = WDF.SafeCall(UnitFactionGroup, unit)
    local guid = WDF.SafeCall(UnitGUID, unit)

    return {
        name = fullName,
        key = WDF.MakeKey(fullName),
        guid = type(guid) == "string" and guid or nil,
        class = type(classToken) == "string" and classToken or nil,
        className = type(className) == "string" and className or nil,
        race = type(raceName) == "string" and raceName or nil,
        raceFile = type(raceFile) == "string" and raceFile or nil,
        sex = (type(sex) == "number" and (sex == 2 or sex == 3)) and sex or nil,
        level = (type(level) == "number" and level > 0) and level or nil,
        faction = type(faction) == "string" and faction or nil,
        canAttack = canAttack == true,
        zone = WDF.GetCurrentZone(),
    }
end

local function RememberHostile(unit, isTarget, triggerAlert)
    if not Tracker.IsOpenWorld() then return nil end
    local info = Tracker.InspectUnit(unit, false)
    if not info or not info.key then return nil end

    local now = GetTime()
    local targetingMe = WDF.SafeCall(UnitIsUnit, unit .. "target", "player") == true

    local rec = recentHostiles[info.key] or {}
    rec.name = info.name
    rec.key = info.key
    rec.guid = info.guid or rec.guid
    rec.class = info.class or rec.class
    rec.className = info.className or rec.className
    rec.race = info.race or rec.race
    rec.raceFile = info.raceFile or rec.raceFile
    rec.sex = info.sex or rec.sex
    rec.level = info.level or rec.level
    rec.faction = info.faction or rec.faction
    rec.zone = info.zone
    rec.lastSeen = now
    if targetingMe then rec.targetingMe = true end
    if isTarget then rec.wasTarget = true end

    recentHostiles[info.key] = rec
    if rec.guid then
        guidToHostile[rec.guid] = rec
    end

    -- Enrich stored Death Notes metadata & Wanted Board sighting metadata
    local noteEntry = WDF.DB.UpdateDeathNotePassive(info.name, rec)
    local pot, bountyCount = WDF.DB.GetTargetActivePot(info.name)

    if bountyCount > 0 then
        local prevSight = lastSightingTime[info.key] or 0
        if (now - prevSight) >= SIGHTING_COOLDOWN_SEC then
            lastSightingTime[info.key] = now
            WDF.DB.UpdateTargetSighting(info.name, info.zone, WDF.Now(), rec)
            if WDF.Comms then
                WDF.Comms.BroadcastSighting(info.name, info.zone)
            end
        end
    end

    -- Fire Raid-Warning style Red Round Seal spotted alert!
    if triggerAlert then
        local isDead = WDF.SafeCall(UnitIsDeadOrGhost, unit)
        if not isDead then
            local settings = WDF.DB.GetSettings()
            local prev = lastAlertTime[info.key] or 0
            if (now - prev) >= ALERT_COOLDOWN_SEC then
                local isTracked = WDF.DB.IsTargetTracked(info.key)
                if bountyCount > 0 and (isTracked or settings.alertAllWantedSpotted ~= false) then
                    lastAlertTime[info.key] = now
                    if WDF.Alerts then
                        WDF.Alerts.ShowWantedSpotted(info.name, pot, info.zone)
                    end
                elseif noteEntry and not noteEntry.pendingErase then
                    lastAlertTime[info.key] = now
                    if WDF.Alerts then
                        WDF.Alerts.ShowGrudgeSpotted(noteEntry)
                    end
                end
            end
        end
    end

    return rec
end

local function GetRecentHostileList(maxAge)
    local now = GetTime()
    local cutoff = now - (maxAge or HOSTILE_WINDOW_SEC)
    local list = {}
    for key, rec in pairs(recentHostiles) do
        if (rec.lastSeen or 0) >= cutoff then
            table.insert(list, rec)
        else
            recentHostiles[key] = nil
            if rec.guid and guidToHostile[rec.guid] == rec then
                guidToHostile[rec.guid] = nil
            end
        end
    end
    table.sort(list, function(a, b)
        if (a.targetingMe == true) ~= (b.targetingMe == true) then
            return a.targetingMe == true
        end
        if (a.wasTarget == true) ~= (b.wasTarget == true) then
            return a.wasTarget == true
        end
        return (a.lastSeen or 0) > (b.lastSeen or 0)
    end)
    return list
end

local function ResolveGUIDPlayer(guid)
    if type(GetPlayerInfoByGUID) ~= "function" then return nil end
    local ok, className, classToken, raceName, raceFile, sex, pName = pcall(GetPlayerInfoByGUID, guid)
    if not ok then return nil end
    pName = WDF.Plain(pName)
    if type(pName) ~= "string" or pName == "" then return nil end
    local cleanSex = WDF.Plain(sex)
    return pName, {
        name = pName,
        guid = guid,
        class = WDF.Plain(classToken),
        className = WDF.Plain(className),
        race = WDF.Plain(raceName),
        raceFile = WDF.Plain(raceFile),
        sex = (type(cleanSex) == "number" and (cleanSex == 2 or cleanSex == 3)) and cleanSex or nil,
    }
end

local function TryExtractKillerFromDeathRecap()
    local eventsList = nil
    if C_DeathRecap then
        local getter = C_DeathRecap.GetRecapEvents or C_DeathRecap.GetDeathRecapEvents
        if type(getter) == "function" then
            local ok, res = pcall(getter)
            if ok and WDF.IsPlainTable(res) and #res > 0 then
                eventsList = res
            end
        end
    end
    if not eventsList and type(DeathRecap_GetEvents) == "function" then
        local hasAny = true
        if type(DeathRecap_HasEvents) == "function" then
            local okH, h = pcall(DeathRecap_HasEvents)
            hasAny = okH and WDF.Plain(h) and true or false
        end
        if hasAny then
            local ok, res = pcall(DeathRecap_GetEvents)
            if ok and WDF.IsPlainTable(res) and #res > 0 then
                eventsList = res
            end
        end
    end
    if not eventsList then return nil end

    for i = #eventsList, 1, -1 do
        local ev = eventsList[i]
        if WDF.IsPlainTable(ev) then
            local srcGUID = WDF.Plain(ev.sourceGUID)
            local srcName = WDF.Plain(ev.sourceName)
            local isPlayerGUID = type(srcGUID) == "string" and srcGUID:sub(1, 7) == "Player-"

            if isPlayerGUID then
                local cached = guidToHostile[srcGUID]
                if cached and cached.name then
                    return cached.name, cached
                end
                local pName, pInfo = ResolveGUIDPlayer(srcGUID)
                if pName then
                    return pName, pInfo
                end
                if type(srcName) == "string" and srcName ~= "" then
                    return srcName, { name = srcName, guid = srcGUID }
                end
            elseif type(srcName) == "string" and srcName ~= "" then
                local clean = WDF.Trim(srcName)
                local key = WDF.MakeKey(clean)
                if key and recentHostiles[key] then
                    return recentHostiles[key].name, recentHostiles[key]
                end
            end
        end
    end
    return nil
end

-- =============================================================================
-- ON PLAYER DEATH -> RECORD IN DEATH NOTES + SHOW "SET BOUNTY" POPUP
-- =============================================================================
local function HandleConfirmedKiller(killerName, info)
    info = info or {}
    info.name = killerName
    info.zone = WDF.GetCurrentZone()

    local entry, _, wasReopened = WDF.DB.RecordKillerDeath(killerName, info)
    if entry then
        WDF.Print("Inscribed killer |cffffd27d" .. entry.name .. "|r in Death Notes (Kills on you: " .. entry.deathsToThem .. ").")
        if WDF.DB.GetSettings().showDeathPopup ~= false and WDF.DeathPopup and WDF.DeathPopup.ShowForKiller then
            WDF.DeathPopup.ShowForKiller(info, entry, wasReopened)
        end
    end
end

local function OnPlayerDead()
    if not Tracker.IsOpenWorld() then return end

    RememberHostile("target", true, false)
    local snapshotHostiles = GetRecentHostileList(HOSTILE_WINDOW_SEC)

    C_Timer.After(0.45, function()
        local killerName, killerInfo = TryExtractKillerFromDeathRecap()
        if killerName then
            local key = WDF.MakeKey(killerName)
            local cached = key and recentHostiles[key]
            local info = {}
            if cached then for k, v in pairs(cached) do info[k] = v end end
            if killerInfo then for k, v in pairs(killerInfo) do if v ~= nil then info[k] = v end end end
            HandleConfirmedKiller(killerName, info)
            return
        end

        if #snapshotHostiles == 1 then
            HandleConfirmedKiller(snapshotHostiles[1].name, snapshotHostiles[1])
        elseif #snapshotHostiles > 1 then
            if WDF.Alerts and WDF.Alerts.ShowKillerPicker then
                WDF.Alerts.ShowKillerPicker(snapshotHostiles, function(chosen)
                    HandleConfirmedKiller(chosen.name, chosen)
                end)
            end
        end
    end)
end

-- =============================================================================
-- ON ENEMY PLAYER KILLED -> CLAIM OPEN BOUNTIES + TRIGGER DEATH NOTES REVENGE
-- =============================================================================
local function ProcessHostileKill(rawName, info, proofType)
    if not Tracker.IsOpenWorld() then return false end
    local clean = WDF.Trim(rawName)
    local key = WDF.MakeKey(clean)
    if not key then return false end

    local now = GetTime()
    if lastKillTime[key] and (now - lastKillTime[key]) < KILL_DEDUPE_SEC then
        return false
    end

    local zone = (info and info.zone) or WDF.GetCurrentZone()
    local me = WDF.GetPlayerDisplayName()
    local didSomething = false

    -- 1. First-Come, First-Served Open Bounty Claim!
    local claimed = WDF.DB.ClaimKillForTarget(clean, me, zone, proofType or "WORLD_PVP")
    if #claimed > 0 then
        didSomething = true
        local totalPot = 0
        for _, b in ipairs(claimed) do
            totalPot = totalPot + (b.amountCopper or 0)
            if WDF.Comms then
                WDF.Comms.BroadcastKill(b, false)
            end
        end
        WDF.Print(string.format("|cff44dd66BOUNTY CLAIMED!|r You slew |cffffd27d%s|r for %s (%d %s). Poster has 24h to mail your gold!",
            clean, WDF.FormatMoney(totalPot, true), #claimed, #claimed == 1 and "contract" or "contracts"))
        if WDF.Alerts then
            WDF.Alerts.ShowKillClaimed(clean, claimed)
        end
    end

    -- 2. Integrated Death Notes Personal Revenge!
    local noteUpdated = WDF.DB.MarkPendingRevenge(clean, info)
    if noteUpdated then
        didSomething = true
        WDF.Print("|cff44cc66DEBT PAID!|r |cffffd27d" .. noteUpdated.name .. "|r has been slain. Open WDF Death Notes to watch them crossed off!")
        if #claimed == 0 and WDF.Alerts then
            WDF.Alerts.ShowDeathNoteRevenge(noteUpdated)
        end
        if WDF.Book and WDF.Book.IsShown and WDF.Book.IsShown() then
            WDF.Book.RunPendingEraseAnimations()
        end
    end

    if didSomething then
        lastKillTime[key] = now
    end
    return didSomething
end

local function OnHonorChat(rawText)
    if not Tracker.IsOpenWorld() then return end
    local text = WDF.Plain(rawText)
    if type(text) ~= "string" or text == "" then return end
    local p = GetChatPatterns()
    local args = MatchPattern(p.honor1, text)
        or MatchPattern(p.honor2, text)
        or MatchPattern(p.honor3, text)
        or MatchPattern(p.honor4, text)
    if args and type(args[1]) == "string" then
        ProcessHostileKill(args[1], { zone = WDF.GetCurrentZone() }, "HONOR_KILL")
    end
end

local function OnHostileDeathChat(rawText)
    if not Tracker.IsOpenWorld() then return end
    local text = WDF.Plain(rawText)
    if type(text) ~= "string" or text == "" then return end
    local p = GetChatPatterns()
    local args = MatchPattern(p.slain, text) or MatchPattern(p.dies, text)
    if args and type(args[1]) == "string" then
        ProcessHostileKill(args[1], { zone = WDF.GetCurrentZone() }, "HOSTILE_DEATH")
    end
end

local function OnPartyKill(_, rawTargetGUID)
    if not Tracker.IsOpenWorld() then return end
    local targetGUID = WDF.Plain(rawTargetGUID)
    if type(targetGUID) ~= "string" or targetGUID:sub(1, 7) ~= "Player-" then return end

    local cached = guidToHostile[targetGUID]
    if cached and cached.name then
        if ProcessHostileKill(cached.name, cached, "PARTY_KILL") then return end
    end
    local byGUID = WDF.DB.FindDeathNoteByGUID(targetGUID)
    if byGUID then
        if ProcessHostileKill(byGUID.name, { guid = targetGUID }, "PARTY_KILL") then return end
    end
    local pName, pInfo = ResolveGUIDPlayer(targetGUID)
    if pName then
        ProcessHostileKill(pName, pInfo, "PARTY_KILL")
    end
end

local function OnTargetHealthCheck(unit)
    if unit ~= "target" or not Tracker.IsOpenWorld() then return end
    if not inCombat and (GetTime() - lastCombatTime) > 4 then return end
    if not WDF.SafeCall(UnitIsDead, "target") then return end
    local info = Tracker.InspectUnit("target", false)
    if info and info.name then
        ProcessHostileKill(info.name, info, "TARGET_DEAD")
    end
end

-- =============================================================================
-- EVENT FRAME
-- =============================================================================
local evt = CreateFrame("Frame")
local EVENTS = {
    "ADDON_LOADED",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_DEAD",
    "PLAYER_TARGET_CHANGED",
    "UPDATE_MOUSEOVER_UNIT",
    "NAME_PLATE_UNIT_ADDED",
    "UNIT_TARGET",
    "UNIT_HEALTH",
    "PARTY_KILL",
    "CHAT_MSG_COMBAT_HONOR_GAIN",
    "CHAT_MSG_COMBAT_HOSTILE_DEATH",
}

for _, eventName in ipairs(EVENTS) do
    pcall(evt.RegisterEvent, evt, eventName)
end

evt:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 == WDF.ADDON_NAME then
            WDF.DB.Ensure()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
        lastCombatTime = GetTime()
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
        lastCombatTime = GetTime()
    elseif event == "PLAYER_DEAD" then
        OnPlayerDead()
    elseif event == "PLAYER_TARGET_CHANGED" then
        RememberHostile("target", true, true)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        RememberHostile("mouseover", false, true)
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        local unit = WDF.Plain(arg1)
        if type(unit) == "string" then
            RememberHostile(unit, false, false)
        end
    elseif event == "UNIT_TARGET" then
        local unit = WDF.Plain(arg1)
        if type(unit) == "string" and unit ~= "player" then
            RememberHostile(unit, false, false)
        end
    elseif event == "UNIT_HEALTH" then
        local unit = WDF.Plain(arg1)
        if unit == "target" then
            OnTargetHealthCheck(unit)
        end
    elseif event == "PARTY_KILL" then
        OnPartyKill(arg1, arg2)
    elseif event == "CHAT_MSG_COMBAT_HONOR_GAIN" then
        OnHonorChat(arg1)
    elseif event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
        OnHostileDeathChat(arg1)
    end
end)

-- =============================================================================
-- SUBTLE UNIT TOOLTIP TAG (Only if Click-Targeted OR Within ~50 Yards!)
-- =============================================================================
local function IsUnitTargetedOrNearby(unit)
    if not unit then return false end
    -- 1. Explicitly click-targeted
    if WDF.SafeCall(UnitIsUnit, unit, "target") == true then
        return true
    end
    -- 2. Within ~50 yards (active nameplate visible in Classic/Forever or interact range ~28yd)
    if C_NamePlate and type(C_NamePlate.GetNamePlateForUnit) == "function" then
        local plate = WDF.SafeCall(C_NamePlate.GetNamePlateForUnit, unit)
        if plate ~= nil then return true end
    end
    if type(CheckInteractDistance) == "function" then
        if WDF.SafeCall(CheckInteractDistance, unit, 1) == true then
            return true
        end
    end
    return false
end

local function AppendWantedTooltip(tooltip)
    if not tooltip or not Tracker.IsOpenWorld() then return end
    local _, unit = nil, nil
    if tooltip.GetUnit then
        local ok, _, u = pcall(tooltip.GetUnit, tooltip)
        if ok then unit = WDF.Plain(u) end
    end
    if type(unit) ~= "string" or unit == "" then return end
    if not IsUnitTargetedOrNearby(unit) then return end

    local info = Tracker.InspectUnit(unit, false)
    if not info or not info.name then return end

    local pot, count = WDF.DB.GetTargetActivePot(info.name)
    if count > 0 then
        local isMost = WDF.DB.IsMostWanted(pot, count)
        local badge = isMost and "|cffff2222MOST WANTED|r" or "|cffcc2222WANTED DEAD|r"
        tooltip:AddLine(string.format("%s  —  %s (%d %s)",
            badge, WDF.FormatMoney(pot, true), count, count == 1 and "Patron" or "Patrons"))
        tooltip:Show()
        return
    end

    local note = WDF.DB.FindDeathNoteByName(info.name)
    if note and not note.pendingErase then
        local d = note.deathsToThem or 0
        tooltip:AddLine(string.format("|cffcc4444Death Notes|r  —  Killed you %d %s",
            d, d == 1 and "time" or "times"))
        tooltip:Show()
    end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tooltip)
        if tooltip == GameTooltip then
            AppendWantedTooltip(tooltip)
        end
    end)
elseif GameTooltip and GameTooltip.HookScript then
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", AppendWantedTooltip)
end
