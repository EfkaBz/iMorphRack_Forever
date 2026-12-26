-- iMorph Rack (Forever) : fenêtre principale (onglets animés, langue, état d'iMorph, avertissement)
local ADDON, ns = ...
local L, UI, S = ns.L, ns.UI, ns.Skin
local C = S.C
local main

-- onglets, remplis par les modules de page dans l'ordre du .toc
ns.PAGES = {}
function ns.RegisterPage(page) ns.PAGES[#ns.PAGES + 1] = page end

local TAB_Y, TAB_H, TAB_GAP = -48, 28, 6

local function SelectTab(key, instant)
    ns.db.tab = key
    ns.Stage.Live()
    ns.Stage.Focus(key == "look" and "face" or "body")
    ns.Stage.Refresh()
    ns.Stage.Helmet()
    ns.Stage.UpdateLabels()
    for _, tab in ipairs(main.tabs) do
        local active = tab.info.key == key
        if main.blizz then
            -- thème Blizzard Forever : onglet icône coché + titre de page à l'encre
            tab:SetChecked(active)
            if active then main.pageTitle:SetText(L[tab.info.label]) end
        else
            tab.text:SetTextColor(S.Color(active and C.gold or C.text))
            S.TintBorder(tab, active and C.gold or C.trim, instant and 0.01 or 0.2)
            tab.borderBase = active and C.gold or C.trim
        end
        if active and not main.blizz then
            -- le soulignement glisse sous l'onglet actif
            local to = tab.x
            if instant or not main.indX then
                main.indX = to
                main.indicator:SetPoint("TOPLEFT", to, TAB_Y - TAB_H - 3)
            else
                S.Tween(main.indicator, { dur = 0.3, from = main.indX, to = to, ease = "outCubic", set = function(v)
                    main.indX = v
                    main.indicator:SetPoint("TOPLEFT", v, TAB_Y - TAB_H - 3)
                end })
            end
        end
        if active then
            if not tab.page then
                tab.page = CreateFrame("Frame", nil, main.pageArea)
                tab.page:SetSize(UI.PAGE_W, UI.PAGE_H)
                tab.page:SetPoint("TOPLEFT")
                tab.info.build(tab.page)
            end
            if not tab.page:IsShown() or instant then
                tab.page:Show()
                if not instant then
                    -- fondu + léger glissement de la nouvelle page
                    tab.page:SetAlpha(0)
                    S.Tween(tab.page, { dur = 0.25, from = 0, to = 1, ease = "outCubic", set = function(v)
                        tab.page:SetAlpha(v)
                        tab.page:SetPoint("TOPLEFT", 12 * (1 - v), 0)
                    end })
                end
            end
        elseif tab.page then
            S.StopTween(tab.page)
            tab.page:Hide()
        end
    end
end

local function BuildTabs(f)
    local n = #ns.PAGES
    local tabW = math.floor((UI.WIDTH - 32 - TAB_GAP * (n - 1)) / n)

    -- soulignement doré + halo cyan sous l'onglet actif
    local ind = CreateFrame("Frame", nil, f)
    ind:SetSize(tabW, 2)
    f.indicator = ind
    local line = ind:CreateTexture(nil, "OVERLAY")
    line:SetPoint("LEFT", 10, 0); line:SetPoint("RIGHT", -10, 0); line:SetHeight(2)
    S.Gradient(line, { C.gold[1], C.gold[2], C.gold[3], 0.2 }, { C.gold[1], C.gold[2], C.gold[3], 1 }, true)
    local line2 = ind:CreateTexture(nil, "OVERLAY")
    line2:SetPoint("LEFT", ind, "CENTER"); line2:SetPoint("RIGHT", -10, 0); line2:SetHeight(2)
    S.Gradient(line2, { C.gold[1], C.gold[2], C.gold[3], 1 }, { C.gold[1], C.gold[2], C.gold[3], 0.2 }, true)
    line:SetPoint("RIGHT", ind, "CENTER")
    local halo = ind:CreateTexture(nil, "ARTWORK")
    halo:SetTexture(S.MEDIA .. "Glow")
    halo:SetBlendMode("ADD")
    halo:SetPoint("CENTER")
    halo:SetSize(tabW * 0.9, 18)
    halo:SetVertexColor(0.3, 0.8, 1, 0.45)

    f.tabs = {}
    for i, info in ipairs(ns.PAGES) do
        local tab = CreateFrame("Button", nil, f)
        tab.info = info
        tab.x = 16 + (i - 1) * (tabW + TAB_GAP)
        tab:SetSize(tabW, TAB_H)
        tab:SetPoint("TOPLEFT", tab.x, TAB_Y)
        tab:SetScript("OnClick", function() SelectTab(info.key) end)
        S.Rounded(tab, 6, C.btn1, C.btn2, C.trim)
        local glow = tab:CreateTexture(nil, "ARTWORK", nil, 2)
        glow:SetPoint("TOPLEFT", 2, -2); glow:SetPoint("BOTTOMRIGHT", -2, 2)
        S.Gradient(glow, { 0.3, 0.8, 1, 0 }, { 0.3, 0.8, 1, 0.22 })
        glow:SetBlendMode("ADD")
        S.HoverFade(tab, glow)
        tab:HookScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
        tab:HookScript("OnLeave", function(self)
            self.text:SetTextColor(S.Color(ns.db.tab == info.key and C.gold or C.text))
        end)

        local icon = S.Icon(tab, 18)
        icon:SetPoint("LEFT", 6, 0)
        icon.tex:SetTexture("Interface\\Icons\\" .. info.icon)
        tab.text = S.Text(tab, 12, "text")
        tab.text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        tab.text:SetText(L[info.label])
        S.FitText(tab.text, tabW - 36, 12)
        f.tabs[i] = tab
    end
end

-- Thème Blizzard Forever : cadre portrait du jeu, pages du grimoire, onglets icônes -----
local function atlasExists(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function Parchment(f)
    local left = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    local right = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    left:SetPoint("TOPLEFT", 6, -62)
    left:SetPoint("BOTTOMRIGHT", f, "BOTTOM", 0, 6)
    right:SetPoint("TOPLEFT", f, "TOP", 0, -62)
    right:SetPoint("BOTTOMRIGHT", -6, 6)
    if atlasExists("spellbook-background-evergreen-left") then
        left:SetAtlas("spellbook-background-evergreen-left")
        right:SetAtlas("spellbook-background-evergreen-right")
    else
        left:SetTexture("Interface\\Spellbook\\Spellbook-Page-1")
        left:SetTexCoord(0, 0.86, 0, 0.9)
        right:SetTexture("Interface\\Spellbook\\Spellbook-Page-2")
        right:SetTexCoord(0, 0.86, 0, 0.9)
    end
end

local function BuildBlizzardFrame(title)
    local ok, f = pcall(CreateFrame, "Frame", "iMorphRackFrame", UIParent, "PortraitFrameTemplate")
    if not ok then
        f = CreateFrame("Frame", "iMorphRackFrame", UIParent, "BackdropTemplate")
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
            tile = true, tileSize = 32, edgeSize = 24,
            insets = { left = 6, right = 6, top = 6, bottom = 6 },
        })
        f.CloseButton = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        f.CloseButton:SetPoint("TOPRIGHT", -4, -4)
    end
    f.blizz = true
    f.themeDark = false -- texte à l'encre sur le parchemin
    f:SetSize(UI.WIDTH, UI.HEIGHT)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    -- la croix du modèle passe par HideUIPanel, bloqué en combat : on ferme nous-mêmes
    if f.CloseButton then f.CloseButton:SetScript("OnClick", function() S.AnimateClose(f) end) end
    f:HookScript("OnShow", function(self) S.AnimateOpen(self) end)

    if f.SetTitle then
        f:SetTitle(title)
    else
        local t = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
        if not t then
            t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            t:SetPoint("TOP", 0, -5)
        end
        t:SetText(title)
    end
    local portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
    if not portrait then
        portrait = f:CreateTexture(nil, "OVERLAY")
        portrait:SetSize(58, 58)
        portrait:SetPoint("TOPLEFT", -5, 7)
    end
    portrait:SetTexture(ns.ICON)
    if portrait.SetMask then portrait:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    Parchment(f)

    -- onglets icônes sous le titre, comme le grimoire
    f.tabs = {}
    for i, info in ipairs(ns.PAGES) do
        local tab = CreateFrame("CheckButton", nil, f)
        tab.info = info
        tab:SetSize(34, 34)
        tab:SetPoint("TOPLEFT", 70 + (i - 1) * 42, -26)
        local icon = tab:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetTexture("Interface\\Icons\\" .. info.icon)
        local border = tab:CreateTexture(nil, "OVERLAY")
        border:SetPoint("TOPLEFT", -3, 3)
        border:SetPoint("BOTTOMRIGHT", 3, -3)
        border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
        tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        tab:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
        tab:GetCheckedTexture():SetBlendMode("ADD")
        tab:SetScript("OnClick", function() SelectTab(info.key) end)
        tab:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(L[info.label])
            GameTooltip:Show()
        end)
        tab:SetScript("OnLeave", GameTooltip_Hide)
        f.tabs[i] = tab
    end

    -- nom de la page, à droite des onglets
    f.pageTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.pageTitle:SetPoint("LEFT", f.tabs[#f.tabs], "RIGHT", 16, 0)

    -- en haut à droite : thème, Bug, langue (sur la bande des onglets)
    f.lang = UI.LanguageSelector(f)
    f.lang:SetPoint("TOPRIGHT", -16, -32)
    local bug = UI.BugButton(f)
    bug:SetPoint("RIGHT", f.lang, "LEFT", -6, 0)
    f.theme = UI.ThemeSelector(f)
    f.theme:SetPoint("RIGHT", bug, "LEFT", -6, 0)

    -- zone sombre bordée d'or pour le contenu
    f.stage = ns.Stage.Build(f, UI.STAGE_W, UI.PAGE_H + 24)
    f.stage:SetPoint("TOPLEFT", 22, -74)
    local well = CreateFrame("Frame", nil, f)
    well:SetPoint("TOPLEFT", f.stage, "TOPRIGHT", 14, 0)
    well:SetSize(UI.PAGE_W + 28, UI.PAGE_H + 24)
    S.BlizzBox(well)
    f.pageArea = CreateFrame("Frame", nil, well)
    f.pageArea:SetPoint("TOPLEFT", 14, -12)
    f.pageArea:SetSize(UI.PAGE_W, UI.PAGE_H)
    return f
end

-- avertissement si iMorph.exe n'est pas injecté
local function BuildWarning(f)
    local warn = CreateFrame("Frame", nil, f)
    if f.blizz then
        warn:SetPoint("TOPLEFT", 10, -62)
        warn:SetPoint("BOTTOMRIGHT", -10, 10)
    else
        warn:SetPoint("TOPLEFT", 1, -40)
        warn:SetPoint("BOTTOMRIGHT", -1, 1)
    end
    warn:SetFrameLevel(f:GetFrameLevel() + 50)
    warn:EnableMouse(true) -- bloque les clics sur la fenêtre derrière
    S.Rounded(warn, 12, { 0.03, 0.05, 0.09, 0.97 }, { 0.01, 0.02, 0.04, 0.98 }, { 0, 0, 0, 0 })

    local pulse = warn:CreateTexture(nil, "ARTWORK")
    pulse:SetTexture(S.MEDIA .. "Glow")
    pulse:SetBlendMode("ADD")
    pulse:SetSize(150, 150)
    pulse:SetPoint("CENTER", 0, 150)
    pulse:SetVertexColor(1, 0.55, 0.15, 0.7)
    local mark = S.Text(warn, 64, "gold")
    mark:SetPoint("CENTER", pulse, "CENTER", 0, 0)
    mark:SetJustifyH("CENTER")
    mark:SetText("!")
    local clock = 0
    warn:SetScript("OnUpdate", function(_, e)
        clock = clock + e
        pulse:SetAlpha(0.55 + 0.35 * math.sin(clock * 2.4))
    end)

    local title = S.Text(warn, 20, "gold")
    title:SetPoint("TOP", pulse, "BOTTOM", 0, -2)
    title:SetJustifyH("CENTER")
    title:SetText(L["iMorph is not running"])
    local msg = S.Text(warn, 13, "text")
    msg:SetPoint("TOP", title, "BOTTOM", 0, -14)
    msg:SetWidth(560)
    msg:SetJustifyH("CENTER")
    msg:SetText(L["Launch iMorph and inject it into the game, then the commands will work. This window will disappear on its own."])

    -- encadré : iMorph Rack n'est pas iMorph (beaucoup de joueurs confondent les deux)
    local boxW = 560
    local box = CreateFrame("Frame", nil, warn)
    box:SetPoint("TOP", msg, "BOTTOM", 0, -18)
    box:SetWidth(boxW)
    S.Rounded(box, 10, { 0.06, 0.11, 0.19, 0.95 }, { 0.03, 0.06, 0.11, 0.95 }, { 0.31, 0.82, 1, 0.35 })
    local head = S.Text(box, 14, "accent")
    head:SetPoint("TOP", 0, -12)
    head:SetJustifyH("CENTER")
    head:SetText(L["iMorph Rack is NOT iMorph"])
    local lines = {
        L["iMorph Rack is only a control panel: it sends the commands to iMorph for you, so you don't have to type them."],
        L["iMorph is a separate program, not included with this addon. You must get it, launch it and inject it yourself."],
        L["Without iMorph, clicking the buttons changes nothing."],
    }
    local h = 12 + head:GetStringHeight()
    for _, s in ipairs(lines) do
        local fs = S.Text(box, 12, "text")
        fs:SetWidth(boxW - 40)
        fs:SetJustifyH("LEFT")
        fs:SetText("•  " .. s)
        fs:SetPoint("TOPLEFT", 20, -(h + 8))
        h = h + 8 + fs:GetStringHeight()
    end
    box:SetHeight(h + 14)

    local ignore = UI.Button(warn, L["Continue in preview mode"], 260, 28, function()
        warn.ignored = true
        S.FadeTo(warn, 0, 0.25, function() warn:Hide(); warn:SetAlpha(1) end)
    end)
    ignore:SetPoint("TOP", box, "BOTTOM", 0, -22)

    local function Check()
        local show = not ns.IsInjected() and not warn.ignored
        if show and not warn:IsShown() then
            warn:SetAlpha(0); warn:Show(); S.FadeTo(warn, 1, 0.25)
        elseif not show and warn:IsShown() and not S.IsTweening(warn) then
            S.FadeTo(warn, 0, 0.3, function() warn:Hide(); warn:SetAlpha(1) end)
        end
        f.status:Update()
    end
    local t = 0
    f:HookScript("OnUpdate", function(_, e)
        t = t + e
        if t > 1 then t = 0; Check() end
    end)
    f:HookScript("OnShow", Check)
    warn:SetShown(not ns.IsInjected())
end

-- pied de page : état d'iMorph (point qui pulse) + langue
local function BuildFooter(f)
    local status = CreateFrame("Frame", nil, f)
    status:SetSize(220, 20)
    status:SetPoint("BOTTOMLEFT", f.blizz and 32 or 18, f.blizz and 18 or 14)
    local dot = status:CreateTexture(nil, "OVERLAY")
    dot:SetTexture(S.MEDIA .. "Dot")
    dot:SetSize(8, 8)
    dot:SetPoint("LEFT")
    local glow = status:CreateTexture(nil, "ARTWORK")
    glow:SetTexture(S.MEDIA .. "Glow")
    glow:SetBlendMode("ADD")
    glow:SetSize(26, 26)
    glow:SetPoint("CENTER", dot)
    local text = S.Text(status, 12, "muted")
    text:SetPoint("LEFT", dot, "RIGHT", 8, 0)
    if f.blizz then -- petite plaque sombre à filet doré : lisible sur les ornements du parchemin
        local edge = status:CreateTexture(nil, "BACKGROUND", nil, 0)
        edge:SetColorTexture(0.55, 0.42, 0.18, 0.9)
        edge:SetPoint("TOPLEFT", dot, "LEFT", -9, 11)
        edge:SetPoint("BOTTOMRIGHT", text, "RIGHT", 10, -11)
        local plate = status:CreateTexture(nil, "BACKGROUND", nil, 1)
        plate:SetColorTexture(0.07, 0.05, 0.035, 1)
        plate:SetPoint("TOPLEFT", edge, 1, -1)
        plate:SetPoint("BOTTOMRIGHT", edge, -1, 1)
    end
    local clock = 0
    status:SetScript("OnUpdate", function(_, e)
        clock = clock + e
        glow:SetAlpha(0.45 + 0.35 * math.sin(clock * 2))
    end)
    function status:Update()
        local on = ns.IsInjected()
        local c = on and C.good or C.bad
        dot:SetVertexColor(S.Color(c))
        glow:SetVertexColor(c[1], c[2], c[3], 0.6)
        if f.blizz then text:SetTextColor(S.Color(c)) end
        text:SetText(on and L["iMorph detected"] or L["iMorph not detected"])
    end
    status:Update()
    f.status = status

    local instant = UI.Switch(f, L["Apply every click instantly"], function() return ns.db.instant end, function(v)
        ns.db.instant = v
        if v and ns.IsInjected() and ns.HasDraft() then ns.CommitDraft() end
    end)
    instant:SetPoint("BOTTOMRIGHT", f.blizz and -24 or -20, f.blizz and 18 or 12)
    if f.blizz and instant.text then instant.text:SetTextColor(S.Color(S.INK.text)) end
    UI.Tooltip(instant, L["Apply every click instantly"], L["On: each click is sent to iMorph right away. Off: you first see the result on the 3D character, then click \"Apply\"."])
end

local function Build()
    local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = getMeta(ADDON, "Version") or "?"
    local f
    if S.BLIZZ then
        -- un peu plus grand que le thème par défaut : les pages gardent la même taille
        UI.WIDTH, UI.HEIGHT = 1068, 650
        f = BuildBlizzardFrame("iMorph Rack (Forever)  |cff9d9d9dv" .. version .. "|r")
    else
        f = S.Window("iMorphRackFrame", UIParent, UI.WIDTH, UI.HEIGHT, "iMorph Rack")
    end
    main = f
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    -- petits écrans : la fenêtre entière reste visible
    f:SetScale(math.min(1, (UIParent:GetWidth() - 20) / UI.WIDTH, (UIParent:GetHeight() - 20) / UI.HEIGHT))
    if ns.db.layout ~= 2 then ns.db.layout, ns.db.pos = 2, nil end -- fenêtre bien plus large qu'avant
    local pos = ns.db.pos
    if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER") end
    S.Draggable(f, f.blizz and f or f.titleBar, function(self)
        if ns.Stage.Realign() then return end -- vue en direct : la fenêtre reste calée sur le personnage
        local p, _, rp, x, y = self:GetPoint(1)
        ns.db.pos = { p, rp, x, y }
    end)
    tinsert(UISpecialFrames, f:GetName())

    if not f.blizz then
        local icon = S.Icon(f.titleBar, 24)
        icon:SetPoint("LEFT", 12, 0)
        icon.tex:SetTexture(ns.ICON)
        icon.tex:SetTexCoord(0, 1, 0, 1)
        f.title:ClearAllPoints()
        f.title:SetPoint("LEFT", icon, "RIGHT", 10, 0)

        -- titre, "Forever", version, puis thème, Bug et langue à droite
        local forever = S.Text(f.titleBar, 15, "accent")
        forever:SetPoint("LEFT", f.title, "RIGHT", 5, 0)
        forever:SetText("Forever")
        local ver = S.Text(f.titleBar, 11, "muted")
        ver:SetPoint("BOTTOMLEFT", forever, "BOTTOMRIGHT", 6, 1)
        ver:SetText("v" .. version)

        f.lang = UI.LanguageSelector(f.titleBar)
        f.lang:SetPoint("RIGHT", f.close, "LEFT", -8, 0)
        f.lang:SetFrameLevel(f.titleBar:GetFrameLevel() + 5)
        local bug = UI.BugButton(f.titleBar)
        bug:SetPoint("RIGHT", f.lang, "LEFT", -6, 0)
        bug:SetFrameLevel(f.titleBar:GetFrameLevel() + 5)
        f.theme = UI.ThemeSelector(f.titleBar)
        f.theme:SetPoint("RIGHT", bug, "LEFT", -6, 0)
        f.theme:SetFrameLevel(f.titleBar:GetFrameLevel() + 5)

        f.stage = ns.Stage.Build(f, UI.STAGE_W, UI.PAGE_H)
        f.stage:SetPoint("TOPLEFT", 20, -92)
        f.pageArea = CreateFrame("Frame", nil, f)
        f.pageArea:SetPoint("TOPRIGHT", -20, -92)
        f.pageArea:SetSize(UI.PAGE_W, UI.PAGE_H)

        local rule = S.Rule(f, C.trim, 0.6)
        rule:SetPoint("BOTTOMLEFT", 20, 40)
        rule:SetPoint("BOTTOMRIGHT", -20, 40)

        BuildTabs(f)
    end
    BuildFooter(f)

    local valid = false
    for _, t in ipairs(ns.PAGES) do if t.key == ns.db.tab then valid = true end end
    SelectTab(valid and ns.db.tab or ns.PAGES[1].key, true)

    BuildWarning(f)
    f:Hide() -- un cadre neuf est déjà affiché : sans ça, le premier Show() ne déclenche pas OnShow
end

function ns.Toggle()
    if not main then Build() main:Show() return end
    if main:IsShown() then S.AnimateClose(main) else main:Show() end
end

-- ouvre la fenêtre (sans la refermer si elle est déjà ouverte)
function ns.Open()
    if not main then Build() end
    if not main:IsShown() then main:Show() end
end

-- ouvre la fenêtre sur un onglet donné
function ns.ShowTab(key)
    if not main then Build() end
    if not main:IsShown() then main:Show() end
    SelectTab(key)
end

-- choisit un emplacement (clic sur le personnage) et montre ses objets
function ns.ShowSlot(slot)
    ns.selectedSlot = slot
    ns.ShowTab("items")
    if ns.OnSlotSelected then ns.OnSlotSelected(slot) end
    ns.Stage.UpdateLabels()
end
