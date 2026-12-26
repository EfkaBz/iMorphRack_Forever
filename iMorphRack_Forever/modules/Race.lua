-- iMorph Rack (Forever) : onglet Race et genre (portraits à cliquer, essayés sur le personnage en 3D)
local _, ns = ...
local L, UI, S = ns.L, ns.UI, ns.Skin
local C = S.C

local COLS = 8

local function BuildTile(parent, race, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.race = race
    S.Rounded(b, 6, C.btn1, C.btn2, C.trim)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(42, 42)
    b.icon:SetPoint("TOP", 0, -5)
    b.icon:SetAlpha(0.85)
    b.text = S.Text(b, 10, "text")
    b.text:SetPoint("CENTER", b, "BOTTOM", 0, 17)
    b.text:SetJustifyH("CENTER")
    b.text:SetText(L[race.name])
    if L[race.name]:find("[ %-]") then
        b.text:SetWidth(w - 6)
        b.text:SetMaxLines(2)
    else
        S.FitText(b.text, w - 4, 10)
    end
    local glow = b:CreateTexture(nil, "BORDER", nil, 2)
    glow:SetPoint("TOPLEFT", 2, -2); glow:SetPoint("BOTTOMRIGHT", -2, 2)
    S.Gradient(glow, { C.gold[1], C.gold[2], C.gold[3], 0 }, { C.gold[1], C.gold[2], C.gold[3], 0.25 })
    glow:SetBlendMode("ADD")
    S.HoverFade(b, glow)
    b:HookScript("OnEnter", function(self)
        self.icon:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L[race.name])
        GameTooltip:AddLine(L["Click: see it on your character"], 0.4, 1, 0.4)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function(self)
        self.icon:SetAlpha(self.on and 1 or 0.85)
        GameTooltip_Hide()
    end)
    b:SetScript("OnClick", function() ns.DraftRace(race.id) end)
    function b:Update(e)
        local atlas = race.atlas and "raceicon128-" .. race.atlas .. (e.gender == 1 and "-female" or "-male")
        if UI.HasAtlas(atlas) then b.icon:SetAtlas(atlas)
        else
            b.icon:SetTexture("Interface\\Icons\\" .. (race.icon or "INV_Misc_QuestionMark"))
            b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        end
        local on = not e.morph and not e.mount and e.race == race.id
        if b.on ~= on then
            b.on = on
            b.icon:SetAlpha(on and 1 or 0.85)
            S.TintBorder(b, on and C.gold or C.trim)
            b.text:SetTextColor(S.Color(on and C.gold or C.text))
        end
    end
    return b
end

local function BuildRacePage(p)
    -- genre
    UI.Heading(p, L["Gender"], 0, 0)
    local gender = UI.Segment(p, {
        { 0, L["Male"], "charactercreate-gendericon-male" },
        { 1, L["Female"], "charactercreate-gendericon-female" },
    }, 330, 34, function(g) ns.DraftGender(g) end)
    gender:SetPoint("TOPLEFT", 0, -30)

    local tiles = {}
    local gap = 6
    local w = (UI.PAGE_W - gap * (COLS - 1)) / COLS
    local function Grid(parent, list, y, width, h)
        for i, r in ipairs(list) do
            local t = BuildTile(parent, r, width, h)
            t:SetPoint("TOPLEFT", ((i - 1) % COLS) * (width + gap), y - math.floor((i - 1) / COLS) * (h + gap))
            tiles[#tiles + 1] = t
        end
        return y - math.ceil(#list / COLS) * (h + gap)
    end

    local scroll, child = S.Scroll(p)
    scroll:SetPoint("TOPLEFT", 0, -78)
    scroll:SetPoint("BOTTOMRIGHT", -12, 0)
    child:SetWidth(UI.PAGE_W - 12)
    w = (UI.PAGE_W - 14 - gap * (COLS - 1)) / COLS
    UI.Heading(child, L["Classic races"], 0, 0, UI.PAGE_W - 14)
    local y = Grid(child, ns.RACES, -30, w, 76)
    UI.Heading(child, L["Other races (depends on the client)"], 0, y - 8, UI.PAGE_W - 14)
    y = Grid(child, ns.EXTRA_RACES, y - 38, w, 76)
    child:SetHeight(-y)

    local function Refresh()
        local e = ns.Effective()
        gender:Select(e.gender)
        for _, t in ipairs(tiles) do t:Update(e) end
    end
    ns.OnLook(function() if p:IsVisible() then Refresh() end end)
    p:HookScript("OnShow", Refresh)
    Refresh()
end

ns.RegisterPage({ key = "race", label = "Race / Gender", icon = "Spell_Shadow_Charm", build = BuildRacePage })
