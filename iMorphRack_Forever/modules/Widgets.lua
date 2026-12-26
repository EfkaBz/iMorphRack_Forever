-- iMorph Rack (Forever) : widgets partagés, construits sur le skin personnalisé (Core/Skin.lua)
local _, ns = ...
local L, S = ns.L, ns.Skin
local C = S.C

local UI = {}
ns.UI = UI
-- fenêtre : modèle 3D à gauche, page à droite
UI.WIDTH, UI.HEIGHT = 1040, 640
UI.STAGE_W = 396
UI.PAGE_W, UI.PAGE_H = 584, 502

function UI.HasAtlas(name)
    return name ~= nil and C_Texture ~= nil and C_Texture.GetAtlasInfo ~= nil and C_Texture.GetAtlasInfo(name) ~= nil
end

function UI.Button(parent, text, w, h, onClick, primary)
    return S.Button(parent, text, w or 100, h or 24, onClick, primary)
end

function UI.EditBox(parent, w, placeholder, h)
    return S.EditBox(parent, w or 80, h or 22, placeholder)
end

-- texte : taille, couleur de la palette ("text", "muted", "gold", "accent"...)
function UI.Label(parent, text, size, col)
    local fs = S.Text(parent, size or 13, col or "text")
    fs:SetText(text or "")
    return fs
end

-- titre de section (largeur w, par défaut jusqu'au bord droit de la page)
function UI.Heading(parent, text, x, y, w)
    local h = S.Section(parent, text)
    h:SetPoint("TOPLEFT", x, y)
    h:SetWidth(w or (UI.PAGE_W - x))
    return h
end

-- ligne "libellé + champ + Appliquer" (labelW : largeur du libellé)
function UI.CommandRow(parent, x, y, label, labelW, build)
    local l = UI.Label(parent, label, 12)
    l:SetPoint("TOPLEFT", x, y)
    S.FitText(l, labelW - 8, 12)
    local e = UI.EditBox(parent, 110)
    e:SetPoint("TOPLEFT", x + labelW, y + 5)
    local apply = function()
        local v = strtrim(e:GetText())
        if v ~= "" then ns.Run(build(v)); e:ClearFocus() end
    end
    e:SetScript("OnEnterPressed", apply)
    UI.Button(parent, L["Apply"], 90, 22, apply):SetPoint("LEFT", e, "RIGHT", 8, 0)
    return e
end

-- petit bouton carré à icône (atlas du jeu)
function UI.IconButton(parent, size, atlas, tooltip, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    S.Rounded(b, 6, { 0.06, 0.11, 0.18, 0.9 }, { 0.02, 0.04, 0.08, 0.9 }, C.trim)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("CENTER")
    b.icon:SetSize(size - 8, size - 8)
    if UI.HasAtlas(atlas) then b.icon:SetAtlas(atlas) end
    b.icon:SetAlpha(0.8)
    b:SetScript("OnEnter", function(self)
        self.icon:SetAlpha(1)
        S.TintBorder(self, C.gold)
        if tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(tooltip, 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        self.icon:SetAlpha(self.on and 1 or 0.8)
        S.TintBorder(self, self.on and C.gold or self.borderBase)
        GameTooltip_Hide()
    end)
    b:SetScript("OnMouseDown", function(self) self.icon:SetPoint("CENTER", 0, -1) end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetPoint("CENTER") end)
    b:SetScript("OnClick", onClick)
    function b:SetOn(on)
        self.on = on
        self.icon:SetAlpha(on and 1 or 0.8)
        S.TintBorder(self, on and C.gold or self.borderBase)
    end
    return b
end

-- interrupteur animé : pastille qui glisse
function UI.Switch(parent, label, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(20)
    local text = S.Text(b, 12, "text")
    text:SetText(label)
    local on
    if S.BLIZZ then
        local box = b:CreateTexture(nil, "ARTWORK")
        box:SetSize(24, 24)
        box:SetPoint("LEFT")
        box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
        local check = b:CreateTexture(nil, "OVERLAY")
        check:SetAllPoints(box)
        check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        text:SetPoint("LEFT", box, "RIGHT", 4, 0)
        function b:Refresh() check:SetShown(get()) end
    else
        local track = CreateFrame("Frame", nil, b)
        track:SetSize(34, 16)
        track:SetPoint("LEFT")
        S.Rounded(track, 6, C.well, C.well, C.trim)
        local fill = track:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("TOPLEFT", 3, -3); fill:SetPoint("BOTTOMRIGHT", -3, 3)
        fill:SetColorTexture(C.ring[1], C.ring[2], C.ring[3], 0.35)
        local knob = track:CreateTexture(nil, "OVERLAY")
        knob:SetTexture(S.MEDIA .. "Dot")
        knob:SetSize(14, 14)
        text:SetPoint("LEFT", track, "RIGHT", 8, 0)
        local pos = 0
        local function place(v)
            pos = v
            knob:SetPoint("CENTER", track, "LEFT", 9 + 16 * v, 0)
            fill:SetAlpha(v)
            knob:SetVertexColor(C.muted[1] + (C.gold[1] - C.muted[1]) * v, C.muted[2] + (C.gold[2] - C.muted[2]) * v,
                C.muted[3] + (C.gold[3] - C.muted[3]) * v)
        end
        function b:Refresh()
            local now = get() and true or false
            if on == nil then place(now and 1 or 0)
            elseif on ~= now then S.Tween(b, { dur = 0.18, from = pos, to = now and 1 or 0, set = place }) end
            on = now
        end
    end
    b.text = text
    b:SetWidth(46 + text:GetStringWidth())
    b:SetScript("OnClick", function(self) set(not get()); self:Refresh() end)
    b:Refresh()
    return b
end

-- boutons côte à côte dont un seul est actif : options = { {clé, libellé, atlas} }
function UI.Segment(parent, options, width, height, onSelect)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, height)
    f.buttons = {}
    local w = (width - 4 * (#options - 1)) / #options
    for i, o in ipairs(options) do
        local b = S.Button(f, o[2], w, height, function() f:Select(o[1]); onSelect(o[1]) end)
        b:SetPoint("LEFT", (i - 1) * (w + 4), 0)
        if UI.HasAtlas(o[3]) then
            local icon = b:CreateTexture(nil, "OVERLAY")
            icon:SetAtlas(o[3])
            icon:SetSize(height - 6, height - 6)
            icon:SetPoint("LEFT", 6, 0)
            if not S.BLIZZ then
                b.text:SetPoint("CENTER", (height - 6) / 2, 0)
                b:SetScript("OnMouseDown", nil); b:SetScript("OnMouseUp", nil)
            end
            b.fitWidth = w - height - 14
            b:SetText(o[2])
        end
        b.key = o[1]
        f.buttons[i] = b
    end
    function f:Select(key)
        f.value = key
        for _, b in ipairs(f.buttons) do
            local on = b.key == key
            if S.BLIZZ then
                if on then b:LockHighlight() else b:UnlockHighlight() end
            else
                b.borderBase = on and C.gold or C.trim
                S.TintBorder(b, b.borderBase)
            end
            b.text:SetTextColor(S.Color(on and C.gold or C.text))
        end
    end
    f:Select(options[1][1])
    return f
end

-- liste virtuelle : build(row) crée les éléments, update(row, item) les remplit
function UI.List(parent, width, height, rowH, build, update, top)
    top = top or 6
    local box = UI.ListBox(parent)
    box:SetSize(width, height)
    local n = math.floor((height - top - 6) / rowH)
    local rowW = width - 24
    local data, offset, rows = {}, 0, {}
    box.rowW = rowW

    function box:Update()
        for i, r in ipairs(rows) do
            local it = data[offset + i]
            r.item = it
            r:SetShown(it ~= nil)
            if it then
                r.bg:SetColorTexture(1, 1, 1, (offset + i) % 2 == 0 and 0.03 or 0)
                update(r, it)
            end
        end
        box.empty:SetShown(#data == 0)
    end
    local bar = S.ScrollBar(box, function(v) offset = v; box:Update() end)
    bar:SetPoint("TOPRIGHT", -6, -top - 2)
    bar:SetPoint("BOTTOMRIGHT", -6, 8)
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(_, d)
        local _, hi = bar:GetMinMaxValues()
        bar:SetValue(math.max(0, math.min(hi, offset - d * 3)))
    end)
    box.empty = S.Text(box, 13, "muted")
    box.empty:SetPoint("CENTER")
    box.empty:SetWidth(width - 60)
    box.empty:SetJustifyH("CENTER")
    for i = 1, n do
        local r = CreateFrame("Button", nil, box)
        r:SetSize(rowW, rowH)
        r:SetPoint("TOPLEFT", 8, -top - (i - 1) * rowH)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        S.RowHighlight(r)
        -- ligne choisie : voile doré
        r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 2)
        r.sel:SetAllPoints()
        S.Gradient(r.sel, { C.gold[1], C.gold[2], C.gold[3], 0.28 }, { C.gold[1], C.gold[2], C.gold[3], 0.03 }, true)
        r.sel:Hide()
        build(r)
        rows[i] = r
    end
    function box:SetData(t, keep)
        data = t
        bar:SetRange(#t - n, n, #t)
        if not keep then offset = 0; bar:SetValue(0) end
        box:Update()
    end
    return box
end

-- cadre sombre arrondi pour les listes
function UI.ListBox(parent)
    local box = CreateFrame("Frame", nil, parent)
    S.Rounded(box, 8, C.well, { 0.02, 0.035, 0.06, 1 }, C.trim)
    return box
end

-- infobulle simple sur un cadre (lignes : texte ou {texte, r, g, b})
function UI.Tooltip(frame, ...)
    local lines = { ... }
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        for i, l in ipairs(lines) do
            local t = type(l) == "function" and l() or l
            if type(t) == "table" then GameTooltip:AddLine(t[1], t[2], t[3], t[4], true)
            elseif i == 1 then GameTooltip:AddLine(t)
            else GameTooltip:AddLine(t, 1, 1, 1, true) end
        end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", GameTooltip_Hide)
end

-- Boîte de dialogue (confirmation / saisie), au style de l'addon --------------------
local dialog
local function Dialog()
    if dialog then return dialog end
    local d = S.Window("iMorphRackDialog", UIParent, 400, 150, "iMorph Rack")
    d:SetFrameStrata("FULLSCREEN_DIALOG")
    d:SetToplevel(true)
    d:SetPoint("CENTER", 0, 140)
    d:Hide()
    S.Draggable(d, d.titleBar)
    tinsert(UISpecialFrames, "iMorphRackDialog")

    d.msg = S.Text(d, 13, "text")
    d.msg:SetPoint("TOPLEFT", 20, -52)
    d.msg:SetPoint("TOPRIGHT", -20, -52)
    d.msg:SetJustifyH("CENTER")

    d.input = S.EditBox(d, 360, 24)
    d.input:SetPoint("TOP", d.msg, "BOTTOM", 0, -12)
    d.input:SetMaxLetters(0)

    d.ok = S.Button(d, OKAY, 130, 24, function()
        local cb, v = d.onAccept, d.input:GetText()
        d.onAccept = nil
        S.Close(d)
        if cb then cb(v) end
    end, true)
    d.ok:SetPoint("BOTTOMRIGHT", d, "BOTTOM", -6, 16)
    d.cancel = S.Button(d, CANCEL, 130, 24, function() d.onAccept = nil; S.Close(d) end)
    d.cancel:SetPoint("BOTTOMLEFT", d, "BOTTOM", 6, 16)
    -- texte verrouillé (lien à copier) : la saisie ne peut pas le modifier
    d.input:HookScript("OnTextChanged", function(self)
        if d.locked and self:GetText() ~= d.locked then
            self:SetText(d.locked)
            self:HighlightText()
        end
    end)
    d.input:SetScript("OnEnterPressed", function() d.ok:Click() end)
    d.input:SetScript("OnEscapePressed", function() d.cancel:Click() end)
    dialog = d
    return d
end

-- opts = { input = true, text = "texte initial", ok = "libellé", noCancel = true, locked = true }
function UI.Dialog(message, onAccept, opts)
    opts = opts or {}
    local d = Dialog()
    d.onAccept = onAccept
    d.msg:SetText(message)
    d.input:SetShown(opts.input and true or false)
    d.locked = nil
    d.input:SetText(opts.text or "")
    d.locked = opts.locked and (opts.text or "") or nil
    d.ok:SetText(opts.ok or OKAY)
    d.cancel:SetShown(not opts.noCancel)
    d.ok:ClearAllPoints()
    if opts.noCancel then d.ok:SetPoint("BOTTOM", 0, 16)
    else d.ok:SetPoint("BOTTOMRIGHT", d, "BOTTOM", -6, 16) end
    d:SetHeight(110 + d.msg:GetStringHeight() + (opts.input and 36 or 0))
    S.StopTween(d)
    d:SetAlpha(1)
    if d:IsShown() then S.AnimateOpen(d) else d:Show() end
    if opts.input then
        d.input:SetFocus()
        d.input:HighlightText()
    end
end

function UI.Confirm(message, onAccept) UI.Dialog(message, onAccept) end

-- Signaler un bug : le jeu ne peut pas ouvrir de lien, l'invitation Discord est affichée sélectionnée
ns.DISCORD = "https://discord.com/invite/2WXxyC84NJ"
function ns.ReportBug()
    UI.Dialog(L["Report a bug on Discord: press Ctrl+C to copy the link."], nil,
        { input = true, text = ns.DISCORD, ok = CLOSE, noCancel = true, locked = true })
end

-- petit bouton de barre de titre qui ouvre le signalement de bug
function UI.BugButton(parent)
    local b = S.Button(parent, L["Bug"], 34, 20, ns.ReportBug)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["Report a bug"], 1, 1, 1)
        GameTooltip:AddLine(L["Copy the link of the Discord server"], 0.5, 1, 0.5)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", GameTooltip_Hide)
    return b
end

-- menu des thèmes : « Par défaut » (skin de l'addon) ou « Forever » (interface du jeu) ; rechargement
function UI.ThemeSelector(parent)
    local options = {
        { "default", L["Default"], L["Default"] },
        { "blizzard", "Forever", "Forever" },
    }
    return S.Dropdown(parent, 130, 180, options, function() return ns.db.theme or "default" end, function(v)
        if (ns.db.theme or "default") == v then return end
        UI.Confirm(L["The interface will be reloaded to apply the theme."], function()
            ns.db.theme = v
            ReloadUI()
        end)
    end, { tooltip = L["Theme"] })
end

-- menu des langues (Auto + chaque langue) ; changer de langue demande un rechargement
UI.LANGS = {
    { "enUS", "EN", "English" },
    { "frFR", "FR", "Français" },
}
function UI.LanguageSelector(parent)
    local options = { { "auto", L["Auto"], L["Automatic (game language)"] } }
    for _, l in ipairs(UI.LANGS) do options[#options + 1] = { l[1], l[2], l[3] } end
    return S.Dropdown(parent, 52, 180, options, function() return ns.db.lang or "auto" end, function(v)
        if (ns.db.lang or "auto") == v then return end
        UI.Confirm(L["The interface will be reloaded to apply the language."], function()
            ns.db.lang = v
            ReloadUI()
        end)
    end, { tooltip = L["Language"] })
end
function UI.Prompt(message, text, onAccept) UI.Dialog(message, onAccept, { input = true, text = text }) end
