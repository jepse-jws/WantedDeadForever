-- Crimson Wax Seal Minimap Button, Addon Compartment, & Blizzard Settings Panel
local _, WDF = ...

local MinimapMod = {}
WDF.Minimap = MinimapMod

local mmButton

-- =============================================================================
-- ADDON COMPARTMENT HANDLERS
-- =============================================================================
function WDF_OnAddonCompartmentClick()
    if WDF.Book and WDF.Book.Toggle then
        WDF.Book.Toggle()
    end
end

function WDF_OnAddonCompartmentEnter(_, menuButtonFrame)
    GameTooltip:SetOwner(menuButtonFrame or UIParent, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cffc83232Wanted Dead|r |cffe6c88aForever|r")
    local openB, pendingCod, paidTotal, dnActive = WDF.DB.GetSummaryCounts()
    GameTooltip:AddLine("Active Bounties: |cffffd700" .. openB .. "|r", 0.9, 0.85, 0.72)
    if pendingCod > 0 then
        GameTooltip:AddLine("Pending Payouts: |cff44ee66" .. pendingCod .. "|r", 0.9, 0.9, 0.9)
    end
    GameTooltip:AddLine("Paid Leaderboard Bounties: " .. paidTotal, 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Death Notes Grudges: " .. dnActive, 0.8, 0.75, 0.7)
    GameTooltip:AddLine("Left-Click: Open Ledger  |  Right-Click: User Guide", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

function WDF_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

-- =============================================================================
-- DRAGGABLE WAX SEAL MINIMAP BUTTON
-- =============================================================================
local function PositionButton()
    if not mmButton or not Minimap then return end
    local settings = WDF.DB.GetSettings()
    local angle = math.rad(settings.minimapAngle or 215)
    local radius = (Minimap:GetWidth() / 2) + 8
    mmButton:ClearAllPoints()
    mmButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function CreateMinimapButton()
    if mmButton or not Minimap then return end

    local btn = CreateFrame("Button", "WDFMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local overlay = btn:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT")

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture(WDF.MEDIA .. "WaxSeal")
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)

    btn:SetScript("OnClick", function(_, mouseBtn)
        if mouseBtn == "RightButton" then
            if WDF.Book and WDF.Book.OpenTab then
                WDF.Book.OpenTab("guide")
            end
        else
            if WDF.Book and WDF.Book.Toggle then
                WDF.Book.Toggle()
            end
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cffc83232Wanted Dead|r |cffe6c88aForever|r")
        local openB, pendingCod, paidTotal, dnActive, dnPending = WDF.DB.GetSummaryCounts()
        GameTooltip:AddLine("Active Bounties: |cffffd700" .. openB .. "|r")
        if pendingCod > 0 then
            GameTooltip:AddLine("|cff44ee66" .. pendingCod .. " contract(s) awaiting gold payout!|r")
        end
        GameTooltip:AddLine("Paid Leaderboard: " .. paidTotal .. "  •  Death Notes: " .. dnActive, 0.85, 0.82, 0.74)
        if dnPending > 0 then
            GameTooltip:AddLine("|cff55ee66" .. dnPending .. " Death Note revenge(s) ready to scratch off!|r")
        end
        local honesty = WDF.DB.GetHonestyInfo(WDF.GetPlayerDisplayName())
        GameTooltip:AddLine("Your Honesty: " .. honesty.hex .. honesty.label .. "|r")
        GameTooltip:AddLine("Left-Click: Open WDF  |  Right-Click: User Guide", 0.72, 0.72, 0.72)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local deg = math.deg(math.atan2(cy - my, cx - mx))
            WDF.DB.GetSettings().minimapAngle = deg
            PositionButton()
        end)
    end)
    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    mmButton = btn
    PositionButton()
    if WDF.DB.GetSettings().minimapHidden then
        mmButton:Hide()
    else
        mmButton:Show()
    end
end

function MinimapMod.SetVisible(show)
    local settings = WDF.DB.GetSettings()
    settings.minimapHidden = not show
    if mmButton then
        if show then mmButton:Show() else mmButton:Hide() end
    end
end

function MinimapMod.ToggleVisible()
    local show = WDF.DB.GetSettings().minimapHidden == true
    MinimapMod.SetVisible(show)
    WDF.Print("Minimap button " .. (show and "shown." or "hidden."))
end

-- =============================================================================
-- NATIVE BLIZZARD SETTINGS PANEL (Options > AddOns > Wanted Dead Forever)
-- =============================================================================
local function RegisterSettingsPanel()
    local panel = CreateFrame("Frame", "WDFOptionsPanel")
    panel.name = "Wanted Dead Forever"

    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(46, 46)
    icon:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -20)
    icon:SetTexture(WDF.MEDIA .. "WaxSeal")

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("LEFT", icon, "RIGHT", 12, 6)
    title:SetText("|cffc83232Wanted Dead|r |cffe6c88aForever|r  (WDF)")

    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    sub:SetText("Open-World Azeroth Bounty Registry, Direct-Gold Seal of Trust & Death Notes. Open with /wdf")

    local function MakeCheck(yOffset, label, getter, setter)
        local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, yOffset)
        local text = cb.Text or cb.text or cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        if not cb.Text and not cb.text then
            text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        end
        text:SetText(label)
        cb:SetScript("OnShow", function(self) self:SetChecked(getter()) end)
        cb:SetScript("OnClick", function(self)
            setter(self:GetChecked() and true or false)
            WDF.PlayClickSound()
        end)
        return cb
    end

    MakeCheck(-86, "Show Red Wax Seal Raid-Warning notifications (spotted targets, kills, payouts)",
        function() return WDF.DB.GetSettings().alertsEnabled ~= false end,
        function(v) WDF.DB.GetSettings().alertsEnabled = v end)

    MakeCheck(-116, "Play sound on WDF notifications",
        function() return WDF.DB.GetSettings().alertSound ~= false end,
        function(v) WDF.DB.GetSettings().alertSound = v end)

    MakeCheck(-146, "Notify when any online player posts a new bounty",
        function() return WDF.DB.GetSettings().alertNewBounties ~= false end,
        function(v) WDF.DB.GetSettings().alertNewBounties = v end)

    MakeCheck(-176, "Alert when spotting ANY active Wanted target (off = only targets you clicked 'Take Bounty' on)",
        function() return WDF.DB.GetSettings().alertAllWantedSpotted ~= false end,
        function(v) WDF.DB.GetSettings().alertAllWantedSpotted = v end)

    MakeCheck(-206, "Show 'Set Bounty' popup on open-world PvP death",
        function() return WDF.DB.GetSettings().showDeathPopup ~= false end,
        function(v) WDF.DB.GetSettings().showDeathPopup = v end)

    MakeCheck(-236, "Join hidden WDFWantedNet channel for server-wide bounty broadcasts",
        function() return WDF.DB.GetSettings().autoJoinChannel ~= false end,
        function(v) WDF.DB.GetSettings().autoJoinChannel = v end)

    MakeCheck(-266, "Show Wax Seal minimap button",
        function() return not WDF.DB.GetSettings().minimapHidden end,
        function(v) MinimapMod.SetVisible(v) end)

    local openBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openBtn:SetSize(200, 28)
    openBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", 22, -310)
    openBtn:SetText("Open WDF Ledger (/wdf)")
    openBtn:SetScript("OnClick", function()
        if WDF.Book and WDF.Book.Show then WDF.Book.Show() end
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "Wanted Dead Forever")
        category.ID = "WantedDeadForever"
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    WDF.DB.Ensure()
    CreateMinimapButton()
    RegisterSettingsPanel()
    WDF.Print("Loaded v" .. WDF.VERSION .. " — Type |cffffd27d/wdf|r to open the Bounty Ledger, or |cffffd27d/wdf help|r for test commands.")
end)
