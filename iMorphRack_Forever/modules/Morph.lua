-- iMorph Rack (Forever) : onglet Morph et montures (créatures par display ID, montures par nom)
local _, ns = ...
local L, UI, S = ns.L, ns.UI, ns.Skin

-- display IDs qui existent dans le jeu, triés
local ids
local function DisplayIDs()
    if not ids then
        ids = {}
        local last = 0
        for d in ns.DISPLAY_DELTAS:gmatch("%d+") do
            last = last + tonumber(d)
            ids[#ids + 1] = last
        end
    end
    return ids
end

-- ID existant suivant (dir = 1) ou précédent (dir = -1)
local function Neighbour(id, dir)
    local t = DisplayIDs()
    local lo, hi = 1, #t
    while lo < hi do -- premier ID >= id
        local mid = math.floor((lo + hi) / 2)
        if t[mid] < id then lo = mid + 1 else hi = mid end
    end
    if dir > 0 then
        if t[lo] <= id then lo = lo + 1 end
    else
        if t[lo] >= id then lo = lo - 1 end
    end
    if lo < 1 then lo = #t elseif lo > #t then lo = 1 end
    return t[lo]
end

local function BuildMorphPage(p)
    UI.Heading(p, L["Creature (display ID)"], 0, 0)
    local value
    local function show(id)
        id = tonumber(id)
        if not id or id < 1 then return end
        value:SetText(tostring(id))
        value:ClearFocus()
        ns.DraftMorph(id)
    end
    local prev = UI.IconButton(p, 28, "common-icon-rotateleft", L["Previous creature"], function()
        show(Neighbour(tonumber(value:GetText()) or 1, -1))
    end)
    prev:SetPoint("TOPLEFT", 0, -32)
    value = UI.EditBox(p, 100, "892", 28)
    value:SetPoint("LEFT", prev, "RIGHT", 8, 0)
    value:SetNumeric(true)
    value:SetJustifyH("CENTER")
    value:SetScript("OnEnterPressed", function(self) show(self:GetText()) end)
    local nextB = UI.IconButton(p, 28, "common-icon-rotateright", L["Next creature"], function()
        show(Neighbour(tonumber(value:GetText()) or 0, 1))
    end)
    nextB:SetPoint("LEFT", value, "RIGHT", 8, 0)
    local see = UI.Button(p, L["Preview"], 110, 28, function() show(value:GetText()) end, true)
    see:SetPoint("LEFT", nextB, "RIGHT", 8, 0)
    local random = UI.IconButton(p, 28, "charactercreate-icon-dice", L["Random creature"], function()
        local t = DisplayIDs()
        show(t[math.random(#t)])
    end)
    random:SetPoint("LEFT", see, "RIGHT", 8, 0)
    local note = UI.Label(p, L["The arrows only go through the models that exist in the game."], 11, "muted")
    note:SetPoint("TOPLEFT", 0, -68)

    UI.Heading(p, L["Mounts"], 0, -96)
    local search = UI.EditBox(p, 260, L["Search a mount"], 24)
    search:SetPoint("TOPLEFT", 0, -126)
    local dismount = UI.Button(p, L["Remove the mount morph"], 210, 24, function()
        ns.draft.mount = nil
        ns.Run(".mount 0")
    end)
    dismount:SetPoint("TOPRIGHT", 0, -126)

    local idx = ns.IS_FRENCH and 3 or 2
    local list = UI.List(p, UI.PAGE_W, UI.PAGE_H - 160, 28, function(r)
        r.name = S.Text(r, 13, "text")
        r.name:SetPoint("LEFT", 12, 0)
        r.id = S.Text(r, 11, "muted")
        r.id:SetPoint("RIGHT", -8, 0)
        r:SetScript("OnClick", function(self) ns.DraftMount(self.item[1]) end)
        r:SetScript("OnDoubleClick", function(self) ns.DraftMount(self.item[1]); ns.CommitDraft() end)
    end, function(r, m)
        r.name:SetText(m[idx])
        r.id:SetText(m[1])
        r.sel:SetShown(ns.draft.mount == m[1])
    end)
    list:SetPoint("TOPLEFT", 0, -160)
    list.empty:SetText(L["No mount found."])
    local function Filter()
        local text = strtrim(search:GetText()):lower()
        local t = {}
        for _, m in ipairs(ns.MOUNTS) do
            if text == "" or m[2]:lower():find(text, 1, true) or m[3]:lower():find(text, 1, true)
                or tostring(m[1]):find(text, 1, true) then t[#t + 1] = m end
        end
        table.sort(t, function(a, b)
            if a[idx] == b[idx] then return a[1] < b[1] end
            return a[idx] < b[idx]
        end)
        list:SetData(t)
    end
    search:HookScript("OnTextChanged", Filter)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    ns.OnLook(function() if p:IsVisible() then list:Update() end end)
    Filter()
end

ns.RegisterPage({ key = "morph", label = "Morph / Mounts", icon = "Spell_Nature_Polymorph", build = BuildMorphPage })
