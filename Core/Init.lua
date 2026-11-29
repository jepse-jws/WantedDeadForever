local ADDON_NAME, WDF = ...

_G.WantedDeadForever = WDF
_G.WDF = WDF
WDF.ADDON_NAME = ADDON_NAME
local tocVer = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version"))
    or (GetAddOnMetadata and GetAddOnMetadata(ADDON_NAME, "Version"))
if type(tocVer) ~= "string" or tocVer == "" or tocVer:find("@", 1, true) then
    tocVer = "0.1.0"
end
WDF.VERSION = tocVer
WDF.MEDIA = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\"

-- Keep false for public/GitHub/CurseForge releases!
-- Flip to true locally ONLY when testing (/wdf test* stays 100% local and never syncs live).
WDF.DEV_MODE = false

-- Detect WoW Forever (project ID 18 / WOW_PROJECT_CAMELOT, interface 16000-19999)
local interfaceVersion = select(4, GetBuildInfo()) or 0
WDF.IsForever = (WOW_PROJECT_ID == 18)
    or (WOW_PROJECT_CAMELOT and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT)
    or (interfaceVersion >= 16000 and interfaceVersion < 20000)

-- =============================================================================
-- SECRET-VALUE SAFE GUARDS (WoW Forever / 12.x engine)
-- =============================================================================
function WDF.Plain(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then
        return nil
    end
    return v
end

function WDF.IsPlainTable(t)
    if type(issecretvalue) == "function" and issecretvalue(t) then
        return false
    end
    if type(t) ~= "table" then
        return false
    end
    if type(issecrettable) == "function" and issecrettable(t) then
        return false
    end
    return true
end

function WDF.SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if not ok then return nil end
    return WDF.Plain(a), WDF.Plain(b), WDF.Plain(c), WDF.Plain(d), WDF.Plain(e), WDF.Plain(f)
end

-- =============================================================================
-- STRING, NAME & TIME UTILITIES
-- =============================================================================
function WDF.Trim(s)
    s = WDF.Plain(s)
    if type(s) ~= "string" then return "" end
    s = s:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
    return s
end

-- Sanitize user-entered text for safe wire serialization (strips protocol delimiters)
function WDF.SanitizeWireText(s, maxLen)
    s = WDF.Trim(s or "")
    s = s:gsub("[\r\n\t|~^]", " ")
    s = s:gsub("%s+", " ")
    if maxLen and #s > maxLen then
        s = s:sub(1, maxLen)
    end
    return s
end

-- Normalize a player name for lookup keys (handles Forever "First Last" surnames
-- as well as hyphenated wire/mail sender strings like "First-Realm").
function WDF.MakeKey(name)
    local clean = WDF.Trim(name)
    if clean == "" then return nil end
    if not WDF.IsForever then
        clean = clean:gsub("%-.*$", "")
    end
    return clean:lower()
end

-- Flexible name comparison across Forever surnames, mail senders, and wire senders
function WDF.NamesMatch(a, b)
    local ka = WDF.MakeKey(a)
    local kb = WDF.MakeKey(b)
    if not ka or not kb then return false end
    if ka == kb then return true end
    -- Compare space-normalized vs hyphen-normalized forms
    local sa = ka:gsub("%-", " ")
    local sb = kb:gsub("%-", " ")
    if sa == sb then return true end
    -- Strip trailing realm suffix if one side carries "-Realm" and the other does not
    local ra = ka:gsub("%-.*$", "")
    local rb = kb:gsub("%-.*$", "")
    if ra == rb and ra ~= "" then return true end
    return false
end

-- Read a unit's full display name, combining Forever's (name, surname) cleanly
function WDF.GetUnitFullName(unit)
    if not unit then return nil end
    local name, second
    if type(UnitFullName) == "function" then
        name, second = WDF.SafeCall(UnitFullName, unit)
    end
    if type(name) ~= "string" or name == "" then
        name = WDF.SafeCall(UnitName, unit)
    end
    name = WDF.Trim(name)
    if name == "" then return nil end
    if WDF.IsForever and type(second) == "string" then
        second = WDF.Trim(second)
        if second ~= "" and not name:find(" ", 1, true) then
            return name .. " " .. second
        end
    end
    return name
end

function WDF.GetPlayerDisplayName()
    return WDF.GetUnitFullName("player") or "Unknown"
end

function WDF.GetPlayerKey()
    return WDF.MakeKey(WDF.GetPlayerDisplayName()) or "unknown"
end

function WDF.GetPlayerFaction()
    local f = WDF.SafeCall(UnitFactionGroup, "player")
    return type(f) == "string" and f or "Unknown"
end

function WDF.GetCurrentZone()
    local zone = WDF.SafeCall(GetRealZoneText)
    if type(zone) ~= "string" or zone == "" then
        zone = WDF.SafeCall(GetZoneText)
    end
    local sub = WDF.SafeCall(GetSubZoneText)
    if type(zone) == "string" and zone ~= "" then
        if type(sub) == "string" and sub ~= "" and sub ~= zone then
            return zone .. " (" .. sub .. ")"
        end
        return zone
    end
    return "Azeroth"
end

function WDF.Now()
    local t = WDF.SafeCall(GetServerTime)
    if type(t) == "number" and t > 0 then return t end
    return time()
end

function WDF.FormatShortDate(ts)
    if type(ts) ~= "number" or ts <= 0 then return "" end
    local ok, formatted = pcall(date, "%b %d", ts)
    return ok and formatted or ""
end

function WDF.FormatAgo(ts)
    if type(ts) ~= "number" or ts <= 0 then return "Unknown" end
    local diff = math.max(0, WDF.Now() - ts)
    if diff < 60 then return "Just now" end
    if diff < 3600 then return math.floor(diff / 60) .. "m ago" end
    if diff < 86400 then return math.floor(diff / 3600) .. "h ago" end
    return math.floor(diff / 86400) .. "d ago"
end

function WDF.FormatCountdown(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds <= 0 then return "0m" end
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = seconds % 60
    if h > 0 then
        return string.format("%dh %02dm", h, m)
    elseif m > 0 then
        return string.format("%dm %02ds", m, s)
    else
        return string.format("%ds", s)
    end
end

-- =============================================================================
-- GOLD FORMATTING
-- =============================================================================
function WDF.FormatMoney(copper, colored)
    copper = math.floor(tonumber(copper) or 0)
    if copper < 0 then copper = 0 end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100

    local parts = {}
    if g > 0 then
        table.insert(parts, colored and ("|cffffd700" .. g .. "g|r") or (g .. "g"))
    end
    if s > 0 then
        table.insert(parts, colored and ("|cffc7c7cf" .. s .. "s|r") or (s .. "s"))
    end
    if c > 0 or #parts == 0 then
        table.insert(parts, colored and ("|cffeda55f" .. c .. "c|r") or (c .. "c"))
    end
    return table.concat(parts, " ")
end

-- =============================================================================
-- DETERMINISTIC SEAL OF TRUST HASH & CONTRACT ID GENERATOR (Pure Lua 5.1)
-- =============================================================================
function WDF.HashHex(str, len)
    str = tostring(str or "")
    len = len or 6
    local h1 = 5381
    local h2 = 2166136261
    for i = 1, #str do
        local b = str:byte(i)
        h1 = (h1 * 33 + b) % 4294967291
        h2 = ((h2 * 16777619) + b + i * 17) % 4294967291
    end
    local combined = string.format("%08X%08X", h1, h2)
    return combined:sub(1, len)
end

function WDF.GenerateContractID(posterName, targetName, amountCopper, createdAt)
    local seed = table.concat({
        tostring(posterName or ""),
        tostring(targetName or ""),
        tostring(amountCopper or 0),
        tostring(createdAt or WDF.Now()),
        tostring(math.random(1000, 99999)),
    }, ":")
    return WDF.HashHex(seed, 5)
end

-- Deterministic Seal of Trust token bound to exact contract + killer + target + poster + copper + killTime
function WDF.ComputeSealToken(contractId, killerName, targetName, posterName, amountCopper, killTime)
    local payload = table.concat({
        "WDFSEAL1",
        tostring(contractId or ""):upper(),
        WDF.MakeKey(killerName) or "",
        WDF.MakeKey(targetName) or "",
        WDF.MakeKey(posterName) or "",
        tostring(math.floor(tonumber(amountCopper) or 0)),
        tostring(math.floor(tonumber(killTime) or 0)),
    }, "|")
    return WDF.HashHex(payload, 6)
end

-- Standardized Direct-Gold Mail Subject for Seal of Trust verification
function WDF.BuildMailSubject(bounty)
    if not bounty then return "[WDF]" end
    local id = tostring(bounty.id or "00000"):upper()
    local seal = tostring(bounty.sealToken or "000000"):upper()
    local tName = WDF.SanitizeWireText(bounty.targetName or "Target", 20)
    return string.format("[WDF #%s] PAY %s [S:%s]", id, tName, seal)
end

-- Standardized Direct-Gold Redemption Subject (for Banned posters paying overdue debt)
function WDF.BuildRedemptionSubject(bounty)
    if not bounty then return "[WDF REDEMPTION]" end
    local id = tostring(bounty.id or "00000"):upper()
    local seal = tostring(bounty.sealToken or "000000"):upper()
    return string.format("[WDF #%s] REDEMPTION [S:%s]", id, seal)
end

function WDF.ParseMailSubject(subject)
    subject = WDF.Plain(subject)
    if type(subject) ~= "string" then return nil end
    local id = subject:match("%[WDF #([%w]+)%]")
    if not id then return nil end
    local seal = subject:match("%[S:([%w]+)%]")
    local lowerSub = subject:lower()
    return {
        contractId = id:upper(),
        seal = seal and seal:upper() or nil,
        isRedemption = lowerSub:find("redemption", 1, true) ~= nil,
    }
end

-- Keybinding globals for Bindings.xml (default SHIFT-B applied once if unbound)
_G.BINDING_HEADER_WANTEDDEADFOREVER = "Wanted Dead Forever"
_G.BINDING_NAME_WDF_TOGGLE = "Toggle Bounty Ledger"

function _G.WDF_ToggleBook()
    if WDF.Book and WDF.Book.Toggle then
        WDF.Book.Toggle()
    end
end

local bindFrame = CreateFrame("Frame")
bindFrame:RegisterEvent("PLAYER_LOGIN")
bindFrame:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    local store = WDF.DB and WDF.DB.Ensure() or nil
    if not store or store.defaultKeybindApplied then return end
    if type(GetBindingKey) == "function" and type(GetBindingAction) == "function" and type(SetBinding) == "function" then
        local existing = GetBindingKey("WDF_TOGGLE")
        local actionOnShiftB = GetBindingAction("SHIFT-B")
        if (not existing or existing == "") and (not actionOnShiftB or actionOnShiftB == "") then
            pcall(SetBinding, "SHIFT-B", "WDF_TOGGLE")
            if type(SaveBindings) == "function" and type(GetCurrentBindingSet) == "function" then
                pcall(SaveBindings, GetCurrentBindingSet())
            end
        end
    end
    store.defaultKeybindApplied = true
end)

-- =============================================================================
-- SOUNDS (MUTE, VOLUME SLIDER & ALERT SOUND PICKER) & CHAT OUTPUT
-- =============================================================================
WDF.ALERT_SOUNDS = {
    { key = "raid_warning",   label = "Raid Warning",         kitKey = "RAID_WARNING",            fallback = 8959  },
    { key = "war_horn",       label = "PvP War Horn",         kitKey = "PVP_THROUGH_QUEUE",       fallback = 8459  },
    { key = "pvp_update",     label = "Battleground Horn",    kitKey = "IG_PVP_UPDATE",           fallback = 4574  },
    { key = "boss_emote",     label = "Boss Warning Horn",    kitKey = "RAID_BOSS_EMOTE_WARNING", fallback = 12197 },
    { key = "alarm_bell",     label = "Watchtower Alarm",     kitKey = "ALARM_CLOCK_WARNING_3",   fallback = 12889 },
    { key = "ready_check",    label = "Bounty Hunter Chime",  kitKey = "READY_CHECK",             fallback = 8960  },
    { key = "quest_complete", label = "Contract Fanfare",     kitKey = "IG_QUEST_LIST_COMPLETE",  fallback = 878   },
    { key = "gold_coin",      label = "Gold Coins",           kitKey = "LOOT_WINDOW_COIN_SOUND",  fallback = 120   },
}

local savedDialogVol = nil
local restoreGen = 0

local function RestoreDialogVolume()
    if savedDialogVol ~= nil and type(SetCVar) == "function" then
        pcall(SetCVar, "Sound_DialogVolume", savedDialogVol)
        savedDialogVol = nil
    end
end

-- Ensure user's original Dialog CVar is always restored cleanly on logout/reload
local volGuard = CreateFrame("Frame")
volGuard:RegisterEvent("PLAYER_LOGOUT")
volGuard:SetScript("OnEvent", RestoreDialogVolume)

function WDF.GetAlertSoundOption(key)
    key = key or (WDF.DB and WDF.DB.GetSettings().alertSoundKey) or "raid_warning"
    for idx, opt in ipairs(WDF.ALERT_SOUNDS) do
        if opt.key == key then
            return opt, idx
        end
    end
    return WDF.ALERT_SOUNDS[1], 1
end

function WDF.PlayManagedSound(soundKitID, forcePreview)
    if not PlaySound or not soundKitID then return end
    local settings = WDF.DB and WDF.DB.GetSettings() or nil
    if settings and not forcePreview then
        if settings.soundMuted == true then return end
    end
    local vol = (settings and tonumber(settings.soundVolume)) or 1.0
    if vol <= 0.01 then return end
    if vol > 1.0 then vol = 1.0 end

    -- Route through Dialog channel with temporary volume scaling so WDF's slider
    -- works cleanly without permanently altering the player's WoW audio settings!
    if type(GetCVar) == "function" and type(SetCVar) == "function" and vol < 0.99 then
        if savedDialogVol == nil then
            savedDialogVol = WDF.SafeCall(GetCVar, "Sound_DialogVolume")
        end
        pcall(SetCVar, "Sound_DialogVolume", string.format("%.2f", vol))
        pcall(PlaySound, soundKitID, "Dialog")
        restoreGen = restoreGen + 1
        local myGen = restoreGen
        if C_Timer and C_Timer.After then
            C_Timer.After(2.8, function()
                if myGen == restoreGen then
                    RestoreDialogVolume()
                end
            end)
        end
    else
        pcall(PlaySound, soundKitID, "Master")
    end
end

function WDF.PlayPageSound()
    WDF.PlayManagedSound((SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN) or 836)
end

function WDF.PlayBookOpenSound()
    WDF.PlayManagedSound((SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN) or 829)
end

function WDF.PlayBookCloseSound()
    WDF.PlayManagedSound((SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_CLOSE) or 830)
end

function WDF.PlayAlertSound(forcePreview)
    local opt = WDF.GetAlertSoundOption()
    local id = (SOUNDKIT and opt.kitKey and SOUNDKIT[opt.kitKey]) or opt.fallback or 8959
    WDF.PlayManagedSound(id, forcePreview)
end

function WDF.PlaySealStampSound()
    WDF.PlayManagedSound((SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE) or 878)
end

function WDF.PlayGoldSound()
    WDF.PlayManagedSound((SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND) or 120)
end

function WDF.PlayClickSound()
    WDF.PlayManagedSound((SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) or 856)
end

function WDF.Print(msg)
    local line = "|cffc83232[WDF]|r " .. tostring(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(line)
    else
        print(line)
    end
end

-- Darkened class color so it stays legible on warm parchment
function WDF.GetParchmentClassColor(classToken)
    if type(classToken) == "string" then
        local tbl = CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS
        local c = tbl and tbl[classToken:upper()]
        if c then
            return c.r * 0.58, c.g * 0.58, c.b * 0.58
        end
    end
    return 0.24, 0.14, 0.08
end

-- =============================================================================
-- INTERNAL EVENT BUS
-- =============================================================================
WDF._listeners = {}
function WDF.OnDataChanged(fn)
    if type(fn) == "function" then
        table.insert(WDF._listeners, fn)
    end
end

function WDF.NotifyDataChanged()
    for _, fn in ipairs(WDF._listeners) do
        pcall(fn)
    end
end

-- =============================================================================
-- RANDOM TEST GENERATOR HELPERS
-- =============================================================================
local TEST_FIRST = {
    "Grimfang", "Vexia", "Thalor", "Kaelen", "Morgath", "Sera", "Brog", "Lyra",
    "Zuljin", "Darius", "Nyx", "Torin", "Krag", "Elara", "Fenris", "Draven",
}
local TEST_LAST = {
    "Bloodaxe", "Shadowstep", "Sunblade", "Ironhide", "Nightbane", "Frostwolf",
    "Duskweaver", "Stormfist", "Ashborn", "Blackthorn", "Doomhammer", "Silentblade",
}
local TEST_CLASSES = {
    { token = "WARRIOR", name = "Warrior" },
    { token = "ROGUE",   name = "Rogue" },
    { token = "MAGE",    name = "Mage" },
    { token = "PRIEST",  name = "Priest" },
    { token = "WARLOCK", name = "Warlock" },
    { token = "HUNTER",  name = "Hunter" },
    { token = "DRUID",   name = "Druid" },
    { token = "PALADIN", name = "Paladin" },
    { token = "SHAMAN",  name = "Shaman" },
}
local TEST_RACES = {
    { race = "Orc",       raceFile = "Orc",      faction = "Horde" },
    { race = "Undead",    raceFile = "Scourge",  faction = "Horde" },
    { race = "Tauren",    raceFile = "Tauren",   faction = "Horde" },
    { race = "Troll",     raceFile = "Troll",    faction = "Horde" },
    { race = "Human",     raceFile = "Human",    faction = "Alliance" },
    { race = "Night Elf", raceFile = "NightElf", faction = "Alliance" },
    { race = "Dwarf",     raceFile = "Dwarf",    faction = "Alliance" },
    { race = "Gnome",     raceFile = "Gnome",    faction = "Alliance" },
}
local TEST_ZONES = {
    "Stranglethorn Vale", "Hillsbrad Foothills", "Blackrock Mountain",
    "Eastern Plaguelands", "Tanaris", "Un'Goro Crater", "Ashenvale", "Winterspring",
}

function WDF.MakeRandomOutlaw(customName)
    local cls = TEST_CLASSES[math.random(#TEST_CLASSES)]
    local rc = TEST_RACES[math.random(#TEST_RACES)]
    local name = WDF.Trim(customName or "")
    if name == "" then
        name = TEST_FIRST[math.random(#TEST_FIRST)] .. " " .. TEST_LAST[math.random(#TEST_LAST)]
    end
    return {
        name = name,
        key = WDF.MakeKey(name),
        class = cls.token,
        className = cls.name,
        race = rc.race,
        raceFile = rc.raceFile,
        sex = math.random(2, 3),
        level = math.random(28, 60),
        faction = rc.faction,
        zone = TEST_ZONES[math.random(#TEST_ZONES)],
    }
end

-- =============================================================================
-- SLASH COMMANDS (/wdf, /wanted)
-- =============================================================================
SLASH_WANTEDDEADFOREVER1 = "/wdf"
SLASH_WANTEDDEADFOREVER2 = "/wanted"
SlashCmdList["WANTEDDEADFOREVER"] = function(rawMsg)
    local msg = WDF.Trim(rawMsg or "")
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "" or cmd == "open" or cmd == "show" or cmd == "toggle" then
        if WDF.Book and WDF.Book.Toggle then
            WDF.Book.Toggle()
        end
    elseif cmd == "board" or cmd == "bounties" then
        if WDF.Book then WDF.Book.OpenTab("board") end
    elseif cmd == "contracts" or cmd == "mine" then
        if WDF.Book then WDF.Book.OpenTab("contracts") end
    elseif cmd == "leaderboard" or cmd == "lb" then
        if WDF.Book then WDF.Book.OpenTab("leaderboard") end
    elseif cmd == "notes" or cmd == "grudges" then
        if WDF.Book then WDF.Book.OpenTab("notes") end
    elseif cmd == "guide" or cmd == "rules" then
        if WDF.Book then WDF.Book.OpenTab("guide") end
    elseif cmd == "settings" or cmd == "config" or cmd == "options" then
        if WDF.Book then WDF.Book.OpenTab("settings") end
    elseif cmd == "post" then
        if WDF.DeathPopup and WDF.DeathPopup.ShowForCurrentTarget then
            WDF.DeathPopup.ShowForCurrentTarget()
        end
    elseif cmd == "minimap" then
        if WDF.Minimap and WDF.Minimap.ToggleVisible then
            WDF.Minimap.ToggleVisible()
        end
    elseif cmd == "scale" then
        local val = tonumber(rest)
        if val and val >= 0.75 and val <= 2.5 then
            if WDF.Book and WDF.Book.SetScale then
                WDF.Book.SetScale(val)
            end
            WDF.Print(string.format("Book scale set to |cffffd27d%.2f|r.", val))
        else
            local cur = WDF.DB.GetSettings().bookScale or 1.1
            WDF.Print(string.format("Current scale: |cffffd27d%.2f|r. Usage: /wdf scale <0.75 - 2.5>", cur))
        end
    elseif cmd == "sync" then
        if WDF.Comms and WDF.Comms.RequestSync then
            local target = WDF.Trim(rest)
            WDF.Comms.RequestSync(target ~= "" and target or nil, true)
        end
    elseif cmd == "peer" then
        local target = WDF.Trim(rest)
        if target == "" then
            WDF.Print("Usage: /wdf peer <Friend Full Name>  (adds a direct whisper sync peer)")
        else
            WDF.DB.AddKnownPeer(target)
            if WDF.Comms and WDF.Comms.RequestSync then
                WDF.Comms.RequestSync(target, true)
            end
            WDF.Print("Added peer |cffffd27d" .. target .. "|r and initiated sync.")
        end
    elseif WDF.DEV_MODE and cmd == "testdeath" then
        local outlaw = WDF.MakeRandomOutlaw(rest)
        outlaw.isTest = true
        local entry, _, wasReopened = WDF.DB.RecordKillerDeath(outlaw.name, outlaw)
        WDF.Print("[LOCAL TEST] Simulated PvP death to |cffffd27d" .. outlaw.name .. "|r in " .. outlaw.zone .. ".")
        if WDF.DeathPopup and WDF.DeathPopup.ShowForKiller then
            WDF.DeathPopup.ShowForKiller(outlaw, entry, wasReopened)
        end
    elseif WDF.DEV_MODE and cmd == "testbounty" then
        local targetName, goldStr = rest:match("^(.-)%s+(%d+%.?%d*)$")
        local gold = tonumber(goldStr) or 5
        local outlaw = WDF.MakeRandomOutlaw(targetName or rest)
        outlaw.isTest = true
        local bounty, err = WDF.DB.CreateBounty({
            targetName = outlaw.name,
            targetInfo = outlaw,
            amountCopper = math.floor(gold * 10000),
            note = "Ganked in " .. outlaw.zone,
            isTest = true,
        })
        if bounty then
            if WDF.Alerts then
                WDF.Alerts.ShowNewBounty(bounty)
            end
            WDF.Print("[LOCAL TEST] Posted local test bounty |cffffd700#" .. bounty.id .. "|r (" .. WDF.FormatMoney(bounty.amountCopper, true) .. ") on |cffffd27d" .. bounty.targetName .. "|r (not broadcast).")
        else
            WDF.Print("|cffff5555Cannot post bounty:|r " .. tostring(err))
        end
    elseif WDF.DEV_MODE and cmd == "testspot" then
        local name = WDF.Trim(rest)
        local bounty
        if name ~= "" then
            bounty = WDF.DB.FindBestOpenBountyForTarget(name)
        else
            local open = WDF.DB.GetOpenBounties()
            bounty = open[1]
        end
        if bounty then
            local totalPot = WDF.DB.GetTargetActivePot(bounty.targetKey)
            WDF.Alerts.ShowWantedSpotted(bounty.targetName, totalPot, bounty.targetZone)
        else
            local outlaw = WDF.MakeRandomOutlaw(name)
            WDF.Alerts.ShowWantedSpotted(outlaw.name, 50000, outlaw.zone)
        end
    elseif WDF.DEV_MODE and cmd == "testkill" then
        local name = WDF.Trim(rest)
        local targetName = name
        if targetName == "" then
            local open = WDF.DB.GetOpenBounties()
            if open[1] then
                targetName = open[1].targetName
            else
                local notes = WDF.DB.GetDeathNotesFiltered("")
                for _, n in ipairs(notes) do
                    if not n.pendingErase then
                        targetName = n.name
                        break
                    end
                end
            end
        end
        if targetName == "" then
            WDF.Print("No open bounties or Death Notes enemies found. Run |cffffd27d/wdf testdeath|r or |cffffd27d/wdf testbounty|r first.")
            return
        end
        local claimed = WDF.DB.ClaimKillForTarget(targetName, WDF.GetPlayerDisplayName(), WDF.GetCurrentZone(), "SIMULATED")
        local noteUpdated = WDF.DB.MarkPendingRevenge(targetName, { zone = WDF.GetCurrentZone() })

        if #claimed > 0 then
            for _, b in ipairs(claimed) do
                b.isTest = true
            end
            WDF.Alerts.ShowKillClaimed(targetName, claimed)
            WDF.Print(string.format("[LOCAL TEST] Simulated kill on |cffffd27d%s|r! Claimed %d local contract(s).", targetName, #claimed))
        elseif noteUpdated then
            WDF.Alerts.ShowDeathNoteRevenge(noteUpdated)
            WDF.Print("|cff44cc66DEBT PAID!|r Open |cffffd27d/wdf notes|r to watch |cffffd27d" .. noteUpdated.name .. "|r get scratched off!")
        else
            WDF.Print("No open bounty or active Death Note matched '" .. targetName .. "'.")
        end
        if noteUpdated and WDF.Book and WDF.Book.IsShown and WDF.Book.IsShown() then
            WDF.Book.RunPendingEraseAnimations()
        end
    elseif WDF.DEV_MODE and cmd == "testpay" then
        local cid = WDF.Trim(rest):upper()
        local bounty = cid ~= "" and WDF.DB.GetBountyByID(cid) or nil
        if not bounty then
            for _, b in pairs(WDF.DB.Ensure().bounties) do
                if b.status == "SLAIN" or b.status == "MAIL_SENT" then
                    bounty = b
                    break
                end
            end
        end
        if not bounty then
            WDF.Print("No SLAIN/MAIL_SENT contract found. Run |cffffd27d/wdf testkill|r first.")
            return
        end
        bounty.isTest = true
        local ok, err = WDF.DB.MarkBountyPaid(bounty.id, "SIMULATED_RECEIPT")
        if ok then
            WDF.Alerts.ShowBountyPaid(bounty)
            WDF.Print("[LOCAL TEST] Simulated gold mail verified for |cffffd700#" .. bounty.id .. "|r (local only).")
        else
            WDF.Print("|cffff5555Error:|r " .. tostring(err))
        end
    elseif WDF.DEV_MODE and cmd == "testexpire" then
        local cid = WDF.Trim(rest):upper()
        local bounty = cid ~= "" and WDF.DB.GetBountyByID(cid) or nil
        if not bounty then
            for _, b in pairs(WDF.DB.Ensure().bounties) do
                if b.status == "SLAIN" then
                    bounty = b
                    break
                end
            end
        end
        if not bounty then
            WDF.Print("No SLAIN contract to expire. Run |cffffd27d/wdf testkill|r first.")
            return
        end
        bounty.isTest = true
        bounty.killTime = WDF.Now() - (WDF.DB.PAY_DEADLINE_SEC + 60)
        local expired = WDF.DB.ProcessOverdueBounties()
        WDF.Print("[LOCAL TEST] Fast-forwarded #" .. bounty.id .. " past 24h deadline (" .. #expired .. " auto-suspended). Check Leaderboard -> Suspended to test Redemption!")
    elseif WDF.DEV_MODE and cmd == "testredeem" then
        local cid = WDF.Trim(rest):upper()
        local bounty = cid ~= "" and WDF.DB.GetBountyByID(cid) or nil
        if not bounty then
            for _, b in pairs(WDF.DB.Ensure().bounties) do
                if b.status == "UNPAID" then
                    bounty = b
                    break
                end
            end
        end
        if not bounty then
            WDF.Print("No UNPAID contract found. Run |cffffd27d/wdf testexpire|r first.")
            return
        end
        bounty.isTest = true
        local ok, res = WDF.DB.CompleteRedemption(bounty.id)
        if ok then
            WDF.Print("[LOCAL TEST] |cff44dd66REDEMPTION COMPLETE!|r Debt for #" .. bounty.id .. " settled (local only) — suspension lifted!")
        else
            WDF.Print("|cffff5555" .. tostring(res) .. "|r")
        end
    elseif cmd == "reset" then
        if rest:lower() == "confirm" then
            WDF.DB.ResetAll()
            WDF.Print("All WDF data has been reset.")
        else
            WDF.Print("Type |cffffd27d/wdf reset confirm|r to wipe all bounties, leaderboard, suspensions, and Death Notes.")
        end
    elseif cmd == "help" then
        WDF.Print("Commands:")
        WDF.Print("  |cffffd27d/wdf|r - Open/close Wanted Dead Forever (default keybind: Shift+B)")
        WDF.Print("  |cffffd27d/bounty <gold> [note]|r - Place a verified bounty on your targeted enemy player")
        WDF.Print("  |cffffd27d/wdf guide|r - Open the in-book User Guide")
        WDF.Print("  |cffffd27d/wdf settings|r - Open the in-book Settings tab")
        WDF.Print("  |cffffd27d/wdf peer <FriendName>|r - Pair with an online friend & sync")
        WDF.Print("  |cffffd27d/wdf sync [Name]|r - Refresh registry with guild/party/peers")
        WDF.Print("  |cffffd27d/wdf scale <0.75-2.5>|r - Resize the book")
        WDF.Print("  |cffffd27d/wdf minimap|r - Toggle Wax Seal minimap button")
        if WDF.DEV_MODE then
            WDF.Print("  |cffaaaaaa-- Local Dev Test Commands (never broadcast) --|r")
            WDF.Print("  |cffffd27d/wdf testdeath [Name]|r - Simulate death + Bounty Popup")
            WDF.Print("  |cffffd27d/wdf testbounty [Name] [Gold]|r - Create a local test bounty")
            WDF.Print("  |cffffd27d/wdf testspot [Name]|r - Test Red Seal Raid-Warning spotted alert")
            WDF.Print("  |cffffd27d/wdf testkill [Name]|r - Simulate killing a bounty target / Death Note")
            WDF.Print("  |cffffd27d/wdf testpay [ID]|r - Simulate verified gold receipt -> Leaderboard")
            WDF.Print("  |cffffd27d/wdf testexpire [ID]|r - Fast-forward 24h payment timer -> Auto-Suspend")
            WDF.Print("  |cffffd27d/wdf testredeem [ID]|r - Simulate Redemption mail sent -> Lift Suspension")
        end
        WDF.Print("  |cffffd27d/wdf reset confirm|r - Clear all saved data")
    else
        WDF.Print("Unknown command. Type |cffffd27d/wdf help|r for options.")
    end
end

-- =============================================================================
-- /bounty <gold> [optional note]  — Verified Current Target Bounty Command!
-- =============================================================================
SLASH_WDFBOUNTY1 = "/bounty"
SlashCmdList["WDFBOUNTY"] = function(rawMsg)
    local msg = WDF.Trim(rawMsg or "")
    local goldStr, noteText = msg:match("^(%d+%.?%d*)%s*(.-)$")
    local goldNum = tonumber(goldStr)

    if not goldNum or goldNum <= 0 then
        WDF.Print("Usage: Target an enemy player and type |cffffd27d/bounty <gold> [optional note]|r  (e.g. |cffffd27d/bounty 5 Camped STV|r)")
        return
    end

    if WDF.Tracker and WDF.Tracker.IsOpenWorld and not WDF.Tracker.IsOpenWorld() then
        WDF.Print("|cffff5555Bounties can only be set in Open-World Azeroth|r (instances & battlegrounds excluded).")
        return
    end

    local targetInfo = WDF.Tracker and WDF.Tracker.InspectUnit and WDF.Tracker.InspectUnit("target", false) or nil
    if not targetInfo or not targetInfo.name then
        WDF.Print("|cffff5555No verified enemy player targeted.|r Target a hostile player first, then run |cffffd27d/bounty " .. goldStr .. "|r.")
        return
    end

    local copper = math.floor(goldNum * 10000 + 0.5)
    local bounty, err = WDF.DB.CreateBounty({
        targetName = targetInfo.name,
        targetInfo = targetInfo,
        amountCopper = copper,
        note = noteText or "",
    })
    if not bounty then
        WDF.Print("|cffff4444Cannot post bounty:|r " .. tostring(err))
        return
    end

    -- Typing /bounty + Enter is a hardware event -> broadcasts everywhere including channel!
    if WDF.Comms then
        WDF.Comms.BroadcastBounty(bounty, true)
    end
    WDF.PlaySealStampSound()
    if WDF.Alerts then
        WDF.Alerts.ShowNewBounty(bounty)
    end
    WDF.Print(string.format("Bounty |cffffd700#%s|r set on verified target |cffffd27d%s|r for %s!",
        bounty.id, bounty.targetName, WDF.FormatMoney(bounty.amountCopper, true)))
end
