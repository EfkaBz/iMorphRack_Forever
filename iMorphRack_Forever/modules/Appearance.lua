-- iMorph Rack (Forever) : onglet Apparence
local _, ns = ...
local L, UI, S = ns.L, ns.UI, ns.Skin
local Button, Label, Heading, CommandRow = UI.Button, UI.Label, UI.Heading, UI.CommandRow
local COL2 = UI.COL2

-- menu des options : celles de la race et du genre affichés
local function CustomizationOptions()
    local t, o = {}, ns.CurrentOptions()
    for _, e in ipairs(o and o.list or {}) do
        local label = ns.CustomizationLabel(e[2])
        t[#t + 1] = { e[2], label, label .. "  |cff8a96a8" .. e[1] .. "|r" }
    end
    return t
end

-- "Elfe de la nuit, Féminin"
local function ModelName()
    local id = ns.CurrentRace()
    local name
    for _, races in ipairs({ ns.RACES, ns.EXTRA_RACES }) do
        for _, r in ipairs(races) do
            if r.id == id then name = L[r.name] end
        end
    end
    return (name or (L["Race ID"] .. " " .. tostring(id))) .. ", " .. L[ns.CurrentGender() == 1 and "Female" or "Male"]
end

-- dernière valeur envoyée pour une option (look actuel)
local function LastValue(name)
    local look = ns.CharDB().look
    local v = (look.cust and look.cust[name]) or look[name]
    return tonumber(v) or 0
end

local function BuildCustomization(p, x, y, heading)
    local current = "skincolor"

    Label(p, L["Option"], 12):SetPoint("TOPLEFT", x, y)
    local value
    local dd = S.Dropdown(p, 188, 230, CustomizationOptions, function() return current end, function(v)
        current = v
        value:SetText(tostring(LastValue(v)))
    end, { maxRows = 14 })
    dd:SetPoint("TOPLEFT", x + 142, y + 5)

    Label(p, L["Choice"], 12):SetPoint("TOPLEFT", x, y - 32)
    local function send(v)
        v = math.max(0, math.floor(tonumber(v) or 0))
        value:SetText(tostring(v))
        value:ClearFocus()
        ns.Run("." .. current .. " " .. v)
    end
    local prev = Button(p, "<", 26, 22, function() send((tonumber(value:GetText()) or 0) - 1) end)
    prev:SetPoint("TOPLEFT", x + 142, y - 27)
    value = UI.EditBox(p, 50)
    value:SetPoint("LEFT", prev, "RIGHT", 6, 0)
    value:SetNumeric(true)
    value:SetJustifyH("CENTER")
    value:SetText(tostring(LastValue(current)))
    value:SetScript("OnEnterPressed", function(self) send(self:GetText()) end)
    local nextB = Button(p, ">", 26, 22, function() send((tonumber(value:GetText()) or 0) + 1) end)
    nextB:SetPoint("LEFT", value, "RIGHT", 6, 0)
    UI.Tooltip(prev, L["Previous choice"])
    UI.Tooltip(nextB, L["Next choice"])

    local list = Button(p, L["Options of my race"], 188, 22, function() ns.Run(".customization") end)
    list:SetPoint("TOPLEFT", x + 142, y - 60)
    UI.Tooltip(list, L["Options of my race"], L["Asks iMorph for the options available for the race you are displaying."])

    local note = Label(p, L["Only the options of the displayed race and gender are listed. iMorph applies 8 or 9 of them at most."], 11, "muted")
    note:SetPoint("TOPLEFT", x, y - 92)
    note:SetWidth(UI.PAGE_W - x)
    note:SetJustifyH("LEFT")

    -- la race ou le genre ont pu changer : on garde l'option choisie si elle existe toujours
    local function Refresh()
        local options = CustomizationOptions()
        local found
        for _, o in ipairs(options) do found = found or o[1] == current end
        if not found and options[1] then current = options[1][1] end
        heading.right:SetText(ModelName())
        dd.Refresh()
        value:SetText(tostring(LastValue(current)))
    end
    p:HookScript("OnShow", Refresh)
    Refresh()
end

local function BuildAppearancePage(p)
    Heading(p, L["Model"], 0, 0, COL2 - 24)
    for i, a in ipairs(ns.APPEARANCE) do
        CommandRow(p, 0, -6 - i * 32, L[a.label], function(v) return a.cmd .. " " .. v end)
    end
    Button(p, L["Dismount (.mount 0)"], 200, 24, function() ns.Run(".mount 0") end):SetPoint("TOPLEFT", 0, -214)

    BuildCustomization(p, COL2, -38, Heading(p, L["Character"], COL2, 0))

    Heading(p, L["Pet"], 0, -262, COL2 - 24)
    CommandRow(p, 0, -300, L["Pet morph (display ID)"], function(v) return ".morphpet " .. v end)
    Heading(p, L["Shapeshift forms"], COL2, -262)
    CommandRow(p, COL2, -300, L["Form ID + display ID"], function(v) return ".shapeshift " .. v end)
    Label(p, L["e.g. 1 892 = cat form in display 892"], 11, "muted"):SetPoint("TOPLEFT", COL2, -326)
end

ns.RegisterPage({ key = "look", label = "Appearance", icon = "INV_Misc_Head_Human_01", build = BuildAppearancePage })
