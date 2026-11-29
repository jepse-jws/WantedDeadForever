-- Private font families for Wanted Dead Forever so UI suites (e.g. ElvUI)
-- cannot overwrite parchment ink readability or Raid Warning alert clarity.
local _, WDF = ...

local ALPHABETS = { "roman", "korean", "simplifiedchinese", "traditionalchinese", "russian" }

local FONT_DEFS = {
    WDF_BookTitle = {
        color = { 0.20, 0.10, 0.05 },
        shadow = { 1, -1, 0.92, 0.84, 0.68, 0.65 },
        roman = { "Fonts\\MORPHEUS.ttf", 22, "" },
        korean = { "Fonts\\K_Pagetext.ttf", 20, "" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 20, "" },
        traditionalchinese = { "Fonts\\blei00d.ttf", 20, "" },
        russian = { "Fonts\\MORPHEUS_CYR.TTF", 22, "" },
    },
    WDF_DossierTitle = {
        color = { 0.16, 0.08, 0.04 },
        shadow = { 1, -1, 0.92, 0.84, 0.68, 0.5 },
        roman = { "Fonts\\MORPHEUS.ttf", 20, "" },
        korean = { "Fonts\\K_Pagetext.ttf", 18, "" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 18, "" },
        traditionalchinese = { "Fonts\\blei00d.ttf", 18, "" },
        russian = { "Fonts\\MORPHEUS_CYR.TTF", 20, "" },
    },
    WDF_InkName = {
        color = { 0.15, 0.08, 0.04 },
        shadow = nil,
        roman = { "Fonts\\MORPHEUS.ttf", 15, "" },
        korean = { "Fonts\\K_Pagetext.ttf", 14, "" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 14, "" },
        traditionalchinese = { "Fonts\\blei00d.ttf", 14, "" },
        russian = { "Fonts\\MORPHEUS_CYR.TTF", 15, "" },
    },
    WDF_InkHeading = {
        color = { 0.42, 0.12, 0.08 },
        shadow = nil,
        roman = { "Fonts\\FRIZQT__.TTF", 12, "" },
        korean = { "Fonts\\2002.TTF", 12, "" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 13, "" },
        traditionalchinese = { "Fonts\\bKAI00M.TTF", 13, "" },
        russian = { "Fonts\\FRIZQT___CYR.TTF", 12, "" },
    },
    WDF_InkBody = {
        color = { 0.18, 0.11, 0.06 },
        shadow = nil,
        roman = { "Fonts\\FRIZQT__.TTF", 11, "" },
        korean = { "Fonts\\2002.TTF", 11, "" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 12, "" },
        traditionalchinese = { "Fonts\\bKAI00M.TTF", 12, "" },
        russian = { "Fonts\\FRIZQT___CYR.TTF", 11, "" },
    },
    WDF_InkSmall = {
        color = { 0.34, 0.23, 0.14 },
        shadow = nil,
        roman = { "Fonts\\FRIZQT__.TTF", 10, "" },
        korean = { "Fonts\\2002.TTF", 10, "" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 11, "" },
        traditionalchinese = { "Fonts\\bKAI00M.TTF", 11, "" },
        russian = { "Fonts\\FRIZQT___CYR.TTF", 10, "" },
    },
    WDF_GoldButton = {
        color = { 0.96, 0.84, 0.54 },
        shadow = { 1, -1, 0, 0, 0, 0.9 },
        roman = { "Fonts\\FRIZQT__.TTF", 11, "" },
        korean = { "Fonts\\2002.TTF", 11, "" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 12, "" },
        traditionalchinese = { "Fonts\\blei00d.ttf", 12, "" },
        russian = { "Fonts\\FRIZQT___CYR.TTF", 11, "" },
    },
    WDF_GoldReward = {
        color = { 0.55, 0.34, 0.02 },
        shadow = { 1, -1, 0.96, 0.90, 0.72, 0.7 },
        roman = { "Fonts\\MORPHEUS.ttf", 19, "" },
        korean = { "Fonts\\K_Pagetext.ttf", 18, "" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 18, "" },
        traditionalchinese = { "Fonts\\blei00d.ttf", 18, "" },
        russian = { "Fonts\\MORPHEUS_CYR.TTF", 19, "" },
    },
    -- Raid-Warning style high-contrast outlined fonts (NO parchment box!)
    WDF_RaidWarnTitle = {
        color = { 1.0, 0.22, 0.16 },
        shadow = { 2, -2, 0, 0, 0, 0.95 },
        roman = { "Fonts\\MORPHEUS.ttf", 24, "THICKOUTLINE" },
        korean = { "Fonts\\K_Pagetext.ttf", 22, "THICKOUTLINE" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 22, "THICKOUTLINE" },
        traditionalchinese = { "Fonts\\blei00d.ttf", 22, "THICKOUTLINE" },
        russian = { "Fonts\\MORPHEUS_CYR.TTF", 24, "THICKOUTLINE" },
    },
    WDF_RaidWarnTarget = {
        color = { 1.0, 0.86, 0.32 },
        shadow = { 2, -2, 0, 0, 0, 0.95 },
        roman = { "Fonts\\FRIZQT__.TTF", 20, "OUTLINE" },
        korean = { "Fonts\\2002.TTF", 19, "OUTLINE" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 19, "OUTLINE" },
        traditionalchinese = { "Fonts\\blei00d.ttf", 19, "OUTLINE" },
        russian = { "Fonts\\FRIZQT___CYR.TTF", 20, "OUTLINE" },
    },
    WDF_RaidWarnSub = {
        color = { 0.96, 0.93, 0.86 },
        shadow = { 1, -1, 0, 0, 0, 0.95 },
        roman = { "Fonts\\FRIZQT__.TTF", 13, "OUTLINE" },
        korean = { "Fonts\\2002.TTF", 13, "OUTLINE" },
        simplifiedchinese = { "Fonts\\ARKai_T.ttf", 13, "OUTLINE" },
        traditionalchinese = { "Fonts\\blei00d.ttf", 13, "OUTLINE" },
        russian = { "Fonts\\FRIZQT___CYR.TTF", 13, "OUTLINE" },
    },
}

local function LocaleAlphabet()
    local loc = GetLocale and GetLocale() or "enUS"
    if loc == "koKR" then return "korean" end
    if loc == "zhCN" then return "simplifiedchinese" end
    if loc == "zhTW" then return "traditionalchinese" end
    if loc == "ruRU" then return "russian" end
    return "roman"
end

local function ApplyStyle(fontObj, def)
    if not fontObj then return end
    if def.color and fontObj.SetTextColor then
        pcall(fontObj.SetTextColor, fontObj, def.color[1], def.color[2], def.color[3], 1)
    end
    if fontObj.SetShadowOffset and fontObj.SetShadowColor then
        local s = def.shadow
        if s then
            pcall(fontObj.SetShadowOffset, fontObj, s[1], s[2])
            pcall(fontObj.SetShadowColor, fontObj, s[3], s[4], s[5], s[6] or 1)
        else
            pcall(fontObj.SetShadowOffset, fontObj, 0, 0)
        end
    end
end

local function BuildFont(name, def)
    if _G[name] then return _G[name] end
    if type(CreateFontFamily) == "function" then
        local members = {}
        for _, alpha in ipairs(ALPHABETS) do
            local m = def[alpha]
            members[#members + 1] = { alphabet = alpha, file = m[1], height = m[2], flags = m[3] }
        end
        local ok, made = pcall(CreateFontFamily, name, members)
        if ok and made then
            ApplyStyle(made, def)
            if made.GetFontObjectForAlphabet then
                for _, alpha in ipairs(ALPHABETS) do
                    local okSub, sub = pcall(made.GetFontObjectForAlphabet, made, alpha)
                    if okSub and sub then ApplyStyle(sub, def) end
                end
            end
            return made
        end
    end

    local font = CreateFont(name)
    local m = def[LocaleAlphabet()] or def.roman
    pcall(font.SetFont, font, m[1], m[2], m[3])
    ApplyStyle(font, def)
    return font
end

for fontName, def in pairs(FONT_DEFS) do
    BuildFont(fontName, def)
end
