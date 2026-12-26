-- iMorph Rack (Forever) : onglet Coiffure et visage (une ligne par option : pastilles de couleur ou flèches + menu)
local _, ns = ...
local L, UI, S = ns.L, ns.UI, ns.Skin
local C = S.C

local LABEL_W, SWATCH, SW_GAP = 156, 22, 5
local ROW_W = UI.PAGE_W - 14
local CTRL_W = ROW_W - LABEL_W

-- groupe d'une option d'après son nom
local GROUPS = { "hair", "face", "body" }
local TITLES = { hair = "Hair and beard", face = "Face", body = "Body and accessories" }
local HAIR = { "hair", "beard", "mustache", "moustache", "sideburns", "foremane" }
local FACE = { "face", "eye", "ears", "nose", "jaw", "chin", "makeup", "piercing", "cheek", "brow", "tusk", "horn", "snout", "headdress", "grime", "scars" }
local function GroupOf(key)
    if key == "eyebrows" or key == "facialhair" then return "hair" end
    for _, w in ipairs(FACE) do if key:find(w, 1, true) and key ~= "earrings" then return "face" end end
    for _, w in ipairs(HAIR) do if key:find(w, 1, true) then return "hair" end end
    return "body"
end

local function Base() return ns.db.custBase or 0 end

-- choix actuel (1 à n), nil si on n'y a pas touché
local function Current(key)
    if not ns.LookActive() then return end
    local cust = ns.CharDB().look.cust
    local v = cust and tonumber(cust[key])
    return v and v - Base() + 1
end
local function Choose(key, i) ns.SetOptions({ { key, i - 1 + Base() } }) end

local function ChoiceText(c, i)
    if not i then return "|cff8193ad" .. L["Original"] .. "|r" end
    local name = c.names and c.names[i]
    return name and (i .. ". " .. name) or format(L["Choice %d"], i)
end

local function BuildAppearancePage(p)
    local filter = "all"
    local Refresh

    local seg = UI.Segment(p, {
        { "all", L["All"] },
        { "hair", L["Hair"], "charactercreate-icon-customize-hair" },
        { "face", L["Face"], "charactercreate-icon-customize-head" },
        { "body", L["Body"], "charactercreate-icon-customize-body" },
    }, 440, 32, function(key)
        filter = key
        ns.Stage.Focus(key == "body" and "body" or "face")
        Refresh(true)
    end)
    seg:SetPoint("TOPLEFT")

    -- au hasard : peau, visage et cheveux
    local MAIN = { skincolor = true, face = true, hairstyle = true, haircolor = true, facialhair = true, beard = true, hornstyle = true, hair = true }
    local random = UI.Button(p, L["Random"], 132, 32, function()
        local e = ns.Effective()
        local o, t = ns.OptionsFor(e.race, e.gender), {}
        for _, opt in ipairs(o and o.list or {}) do
            local n = ns.Choices(opt[1]).n
            if MAIN[opt[2]] and n > 0 then t[#t + 1] = { opt[2], math.random(n) - 1 + Base() } end
        end
        if #t > 0 then ns.SetOptions(t) end
    end)
    random:SetPoint("TOPRIGHT")
    UI.Tooltip(random, L["Random"], L["Picks a skin, a face and a hair style at random."])

    local note = UI.Label(p, "", 11, "muted")
    note:SetPoint("TOPLEFT", 0, -41)
    note:SetWidth(UI.PAGE_W)

    local scroll, child = S.Scroll(p)
    scroll:SetPoint("TOPLEFT", 0, -74)
    scroll:SetPoint("BOTTOMRIGHT", -12, 0)
    child:SetWidth(ROW_W)

    local heads, rows, built = {}, {}, nil

    local function BuildRow()
        local r = CreateFrame("Frame", nil, child)
        r:SetWidth(ROW_W)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.bg:SetColorTexture(1, 1, 1, 0.025)
        r.label = S.Text(r, 12, "text")
        r.label:SetPoint("LEFT", 10, 0)

        -- flèches + menu
        r.step = CreateFrame("Frame", nil, r)
        r.step:SetPoint("LEFT", LABEL_W, 0)
        r.step:SetSize(CTRL_W, 24)
        local function move(d)
            local n = r.choices.n
            if n == 0 then return end
            local i = Current(r.key)
            i = i and (i - 1 + d) % n + 1 or (d > 0 and 1 or n)
            Choose(r.key, i)
        end
        local prev = UI.IconButton(r.step, 24, "charactercreate-customize-backbutton", L["Previous choice"], function() move(-1) end)
        prev:SetPoint("LEFT")
        prev.icon:SetSize(20, 20)
        r.drop = S.Dropdown(r.step, 250, 250, function()
            local t = {}
            if r.choices then
                for i = 1, r.choices.n do t[i] = { i, ChoiceText(r.choices, i) } end
            end
            return t
        end, function() return r.key and Current(r.key) end, function(v) Choose(r.key, v) end, { maxRows = 14 })
        r.drop:SetPoint("LEFT", prev, "RIGHT", 6, 0)
        local nextB = UI.IconButton(r.step, 24, "charactercreate-customize-nextbutton", L["Next choice"], function() move(1) end)
        nextB:SetPoint("LEFT", r.drop, "RIGHT", 6, 0)
        nextB.icon:SetSize(20, 20)
        r.count = S.Text(r.step, 11, "muted")
        r.count:SetPoint("LEFT", nextB, "RIGHT", 10, 0)

        r.swatches = {}
        return r
    end

    local function Swatch(r, i)
        local b = r.swatches[i]
        if b then return b end
        b = CreateFrame("Button", nil, r)
        b:SetSize(SWATCH, SWATCH)
        b.ring = b:CreateTexture(nil, "BACKGROUND")
        b.ring:SetAllPoints()
        b.a = b:CreateTexture(nil, "ARTWORK")
        b.a:SetPoint("TOPLEFT", 2, -2); b.a:SetPoint("BOTTOMRIGHT", -2, 2)
        b.b = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.b:SetPoint("TOPLEFT", b, "TOP", 0, -2); b.b:SetPoint("BOTTOMRIGHT", -2, 2)
        local gloss = b:CreateTexture(nil, "OVERLAY")
        gloss:SetAllPoints(b.a)
        gloss:SetTexture(S.MEDIA .. "Gloss")
        function b:Paint(hover)
            if self.on then self.ring:SetColorTexture(S.Color(C.gold))
            elseif hover then self.ring:SetColorTexture(1, 1, 1, 0.9)
            else self.ring:SetColorTexture(0, 0, 0, 0.8) end
        end
        b:SetScript("OnEnter", function(self)
            self:Paint(true)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(r.label:GetText() .. " " .. i, 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self) self:Paint(); GameTooltip_Hide() end)
        b:SetScript("OnClick", function() Choose(r.key, i) end)
        r.swatches[i] = b
        return b
    end

    -- remplit une ligne, renvoie sa hauteur
    local function FillRow(r, opt)
        r.key, r.choices = opt[2], ns.Choices(opt[1])
        r.label:SetText(ns.CustomizationLabel(opt[2]))
        S.FitText(r.label, LABEL_W - 20, 12)
        local colors = r.choices.colors
        for _, b in ipairs(r.swatches) do b:Hide() end
        r.step:SetShown(not colors)
        if not colors then
            r.count:SetText(r.choices.n)
            r.drop.Refresh()
            r:SetHeight(34)
            return 34
        end
        local per = math.floor((CTRL_W + SW_GAP - 8) / (SWATCH + SW_GAP))
        local lines = math.ceil(r.choices.n / per)
        local h = lines * (SWATCH + SW_GAP) - SW_GAP + 12
        for i, col in ipairs(colors) do
            local b = Swatch(r, i)
            b:SetPoint("TOPLEFT", LABEL_W + ((i - 1) % per) * (SWATCH + SW_GAP), -6 - math.floor((i - 1) / per) * (SWATCH + SW_GAP))
            b.a:SetColorTexture(col[1][1], col[1][2], col[1][3])
            b.b:SetShown(col[2] ~= nil)
            if col[2] then b.b:SetColorTexture(col[2][1], col[2][2], col[2][3]) end
            b:Show()
        end
        r:SetHeight(h)
        return h
    end

    local function Layout(options)
        for _, r in ipairs(rows) do r:Hide() end
        for _, h in pairs(heads) do h:Hide() end
        local y, n = 0, 0
        for _, g in ipairs(GROUPS) do
            if filter == "all" or filter == g then
                local first = true
                for _, opt in ipairs(options) do
                    if GroupOf(opt[2]) == g and ns.Choices(opt[1]).n > 1 then
                        if first then
                            first = false
                            heads[g] = heads[g] or UI.Heading(child, L[TITLES[g]], 0, 0, ROW_W)
                            heads[g]:SetPoint("TOPLEFT", 0, y)
                            heads[g]:Show()
                            y = y - 30
                        end
                        n = n + 1
                        rows[n] = rows[n] or BuildRow()
                        local r = rows[n]
                        r:SetPoint("TOPLEFT", 0, y)
                        y = y - FillRow(r, opt) - 4
                        r:Show()
                    end
                end
                if not first then y = y - 10 end
            end
        end
        child:SetHeight(math.max(1, -y))
    end

    Refresh = function(top)
        local e = ns.Effective()
        local o = ns.OptionsFor(e.race, e.gender)
        local sig = e.race .. ":" .. e.gender .. filter
        if sig ~= built then
            built = sig
            Layout(o and o.list or {})
            top = true
        end
        if top then scroll.bar:SetValue(0) end
        for _, r in ipairs(rows) do
            if r:IsShown() then
                local now = Current(r.key)
                r.drop.Refresh()
                if not now then r.drop:SetText(ChoiceText(r.choices)) end
                for i, b in ipairs(r.swatches) do
                    b.on = i == now
                    b:Paint()
                end
            end
        end
        local text
        if not o then text = L["No option is known for this race."]
        elseif not ns.IsInjected() then text = L["The game cannot preview these choices on its own: launch iMorph to see them on your character."]
        else text = L["Change a hairstyle or a face: the viewer switches to your real character, live. Drag on it to turn, mouse wheel to zoom."] end
        note:SetText(text)
    end
    ns.OnLook(function() if p:IsVisible() then Refresh() end end)
    p:HookScript("OnShow", function() Refresh() end)
    Refresh()
end

ns.RegisterPage({ key = "look", label = "Hair / Face", icon = "INV_Misc_Head_Human_01", build = BuildAppearancePage })
