-- iMorph Rack (Forever) : entrée dans le menu des addons du jeu et page dans Échap > Options > AddOns
local ADDON, ns = ...
local L = ns.L
local S = ns.Skin

local NAME = "iMorph Rack (Forever)"
local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata

-- Menu des addons (bouton en haut à droite de la minicarte) : toujours présent, même sans le bouton rond
if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
    AddonCompartmentFrame:RegisterAddon({
        text = NAME,
        icon = ns.ICON,
        notCheckable = true,
        func = function() ns.Toggle() end,
        funcOnEnter = function(button)
            GameTooltip:SetOwner(button, "ANCHOR_LEFT")
            GameTooltip:AddLine(NAME)
            GameTooltip:AddLine(ns.L["Click: open / close"], 1, 1, 1)
            GameTooltip:Show()
        end,
        funcOnLeave = function() GameTooltip:Hide() end,
    })
end

-- Page des options du jeu
local function closeGameSettings()
    if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
    if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
end

local function openFromSettings()
    closeGameSettings()
    ns.Open()
end

local function buildSettingsPanel(panel)
    local icon = S.Icon(panel, 40)
    icon:SetPoint("TOPLEFT", 16, -16)
    icon.tex:SetTexture(ns.ICON)
    icon.tex:SetTexCoord(0, 1, 0, 1)
    local title = S.Text(panel, 18, "gold")
    title:SetPoint("LEFT", icon, "RIGHT", 12, 4)
    title:SetText(NAME)
    local version = S.Text(panel, 12, "muted")
    version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    version:SetText("v" .. (getMeta(ADDON, "Version") or "?"))

    local hint = S.Text(panel, 13, "text")
    hint:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -18)
    hint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText(L["All settings are in the addon window. You can also open it with /imr."])

    local open = S.Button(panel, L["Open iMorph Rack"], 200, 28, openFromSettings, true)
    open:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -14)
end

local function registerSettings()
    local panel = CreateFrame("Frame")
    panel.name = NAME
    panel:SetScript("OnShow", function(self)
        if not self.built then self.built = true; buildSettingsPanel(self) end -- construite tard : thème et langue chargés
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end
registerSettings()
