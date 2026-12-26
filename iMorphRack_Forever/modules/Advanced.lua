-- iMorph Rack (Forever) : onglet Avancé (commandes par numéro, réglages)
local _, ns = ...
local L, UI = ns.L, ns.UI

local ROWS = {
    { "Character scale", function(v) return ".scale " .. v end },
    { "Title (ID)", function(v) return ".title " .. v end },
    { "Race by ID", function(v) return ".race " .. v end },
    { "Item set (ID)", function(v) return ".itemset " .. v end },
    { "Main hand enchant (ID)", function(v) return ".enchant 1 " .. v end },
    { "Off hand enchant (ID)", function(v) return ".enchant 2 " .. v end },
    { "Pet morph (display ID)", function(v) return ".morphpet " .. v end },
    { "Shapeshift: form ID + display ID", function(v) return ".shapeshift " .. v end, "e.g. 1 892 = cat form in display 892" },
}

local function BuildAdvancedPage(p)
    UI.Heading(p, L["Commands by number"], 0, 0)
    local y = -38
    for _, r in ipairs(ROWS) do
        local e = UI.CommandRow(p, 0, y, L[r[1]], 260, r[2])
        if r[3] then UI.Tooltip(e, L[r[1]], L[r[3]]) end
        y = y - 32
    end
    UI.Label(p, L["These commands are sent right away, without a preview."], 11, "muted"):SetPoint("TOPLEFT", 0, y - 2)
    y = y - 36

    UI.Heading(p, L["Settings"], 0, y)
    local base = UI.Switch(p, L["Number hair styles, faces and colors from 1"], function() return ns.db.custBase == 1 end, function(v)
        ns.db.custBase = v and 1 or 0
        ns.NotifyLook()
    end)
    base:SetPoint("TOPLEFT", 0, y - 34)
    UI.Tooltip(base, L["Number hair styles, faces and colors from 1"],
        L["Turn it on if iMorph always applies the choice next to the one you click."])
    local list = UI.Button(p, L["Options of my race"], 220, 24, function() ns.Run(".customization") end)
    list:SetPoint("TOPLEFT", 0, y - 66)
    UI.Tooltip(list, L["Options of my race"], L["Asks iMorph for the options available for the race you are displaying."])
end

ns.RegisterPage({ key = "adv", label = "Advanced", icon = "INV_Misc_Gear_01", build = BuildAdvancedPage })
