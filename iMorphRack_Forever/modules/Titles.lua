-- iMorph Rack (Forever) : onglet Titre (titres du jeu et titre personnalisé)
local _, ns = ...
local L, UI, S = ns.L, ns.UI, ns.Skin
local C = S.C

local SIDES = { "Alliance", "Horde" }

-- texte d'un titre ("%s l'Alchimiste"), accordé au genre affiché
local function Pattern(t)
    return t[(ns.IS_FRENCH and 5 or 3) + (ns.Effective().gender == 1 and 1 or 0)]
end

-- remplace %s sans passer par format() : le titre peut contenir un %
local function Fill(pattern, name)
    local a, b = pattern:find("%s", 1, true)
    if not a then return pattern end
    return pattern:sub(1, a - 1) .. name .. pattern:sub(b + 1)
end
local function WithName(pattern) return Fill(pattern, UnitName("player") or "?") end

local function TitleByID(id)
    for _, t in ipairs(ns.TITLES) do if t[1] == id then return t end end
end

-- ".customtitle <texte> <0|1>" : 0 = après le nom (vu en jeu), 1 = avant ; _ à la place des espaces.
-- iMorph colle le texte au nom (l'espace est à fournir) et l'ajoute au titre du jeu sans le remplacer.
local AFTER, BEFORE = 0, 1
local NO_CUSTOM = ".customtitle _ 0" -- aucun texte connu pour l'enlever : une simple espace après le nom
local function CleanTitle(text)
    return (strtrim((text:gsub("[;\n|_]", " "))):gsub("%s+", " "))
end

-- titre du jeu : enlève d'abord le titre personnalisé s'il y en a un
local function SendGameTitle(id)
    local look = ns.LookActive() and ns.CharDB().look
    ns.Run((look and look.customtitle and NO_CUSTOM .. "; " or "") .. ".title " .. id)
end
-- titre personnalisé : enlève d'abord le titre du jeu, sinon les deux s'affichent
local function SendCustomTitle(text, side)
    text = text:gsub(" ", "_")
    ns.Run(".title 0; .customtitle " .. (side == BEFORE and text .. "_" or "_" .. text) .. " " .. side)
end

-- titre envoyé à iMorph, sinon le vrai titre : numéro (0 = aucun), et le texte personnalisé s'il y en a un
local function Current()
    local look = ns.LookActive() and ns.CharDB().look or {}
    local custom
    local text, side = (look.customtitle or ""):match("^(%S+)%s+([01])$")
    if text then
        text = text:gsub("_", " ")
        custom = tonumber(side) == BEFORE and text .. "%s" or "%s" .. text
    end
    local id = look.title and tonumber(look.title:match("^%d+"))
    if not id and GetCurrentTitle then id = GetCurrentTitle() end
    return math.max(id or 0, 0), custom
end

local function BuildTitlePage(p)
    local Refresh

    -- Titre affiché ------------------------------------------------------------------
    UI.Heading(p, L["Displayed title"], 0, 0)
    local well = UI.ListBox(p)
    well:SetPoint("TOPLEFT", 0, -30)
    well:SetSize(UI.PAGE_W - 178, 36)
    local shown = S.Text(well, 15, "gold")
    shown:SetPoint("CENTER")
    shown:SetJustifyH("CENTER")
    local none = UI.Button(p, L["Remove the title"], 170, 28, function() SendGameTitle(0) end)
    none:SetPoint("TOPRIGHT", 0, -34)

    -- le jeu cache par défaut le nom de notre propre personnage
    local getCVar = C_CVar and C_CVar.GetCVar or GetCVar
    local setCVar = C_CVar and C_CVar.SetCVar or SetCVar
    local own = UI.Switch(p, L["Show my name and title above my character"], function()
        return getCVar("UnitNameOwn") == "1" and getCVar("UnitNamePlayerPVPTitle") ~= "0"
    end, function(v)
        pcall(setCVar, "UnitNameOwn", v and "1" or "0")
        if v then pcall(setCVar, "UnitNamePlayerPVPTitle", "1") end
    end)
    own:SetPoint("TOPLEFT", 0, -76)
    UI.Tooltip(own, L["Show my name and title above my character"],
        L["Game option: without it, you do not see your own name, so you do not see your title either."])

    -- Titre personnalisé -------------------------------------------------------------
    UI.Heading(p, L["Custom title"], 0, -110)
    local text = UI.EditBox(p, 222, L["e.g. the Magnificent"], 28)
    text:SetPoint("TOPLEFT", 0, -142)
    text:SetMaxLetters(40)
    local side = UI.Segment(p, { { AFTER, L["After the name"] }, { BEFORE, L["Before the name"] } }, 244, 28, function() end)
    side:SetPoint("LEFT", text, "RIGHT", 8, 0)
    local function send()
        local t = CleanTitle(text:GetText())
        if t == "" then text:SetFocus() return end
        text:ClearFocus()
        SendCustomTitle(t, side.value)
    end
    text:SetScript("OnEnterPressed", send)
    UI.Button(p, L["Apply"], 102, 28, send, true):SetPoint("TOPRIGHT", 0, -142)

    -- Titres du jeu ------------------------------------------------------------------
    local head = UI.Heading(p, L["Game titles"], 0, -184)
    local search = UI.EditBox(p, 260, L["Search a title"], 24)
    search:SetPoint("TOPLEFT", 0, -214)
    UI.Label(p, L["One click applies the title right away."], 11, "muted"):SetPoint("LEFT", search, "RIGHT", 12, 0)

    local current
    local list = UI.List(p, UI.PAGE_W, UI.PAGE_H - 248, 28, function(r)
        r.name = S.Text(r, 13, "text")
        r.name:SetPoint("LEFT", 12, 0)
        r.info = S.Text(r, 11, "muted")
        r.info:SetPoint("RIGHT", -8, 0)
        r:SetScript("OnClick", function(self) SendGameTitle(self.item[1]) end)
    end, function(r, t)
        r.name:SetText(WithName(Pattern(t)))
        r.info:SetText((SIDES[t[2]] and L[SIDES[t[2]]] .. "  ·  " or "") .. t[1])
        r.sel:SetShown(current == t[1])
    end)
    list:SetPoint("TOPLEFT", 0, -248)
    list.empty:SetText(L["No title found."])

    local function Filter()
        local q = strtrim(search:GetText()):lower()
        local found = {}
        for _, t in ipairs(ns.TITLES) do
            local hay = table.concat({ t[3], t[5], t[6], SIDES[t[2]] or "", tostring(t[1]) }, "\n"):lower()
            if q == "" or hay:find(q, 1, true) then found[#found + 1] = t end
        end
        head.right:SetText(format(L["%d titles"], #found))
        list:SetData(found)
    end
    search:HookScript("OnTextChanged", Filter)
    search:SetScript("OnEnterPressed", search.ClearFocus)

    Refresh = function()
        local custom
        current, custom = Current()
        local t = TitleByID(current)
        shown:SetText(Fill(custom or "%s", WithName(t and Pattern(t) or "%s")))
        S.FitText(shown, UI.PAGE_W - 198, 15)
        own:Refresh()
        list:Update()
    end
    ns.OnLook(function() if p:IsVisible() then Refresh() end end)
    p:HookScript("OnShow", Refresh)
    Filter()
    Refresh()
end

ns.RegisterPage({ key = "title", label = "Title", icon = "INV_BannerPVP_02", build = BuildTitlePage })
