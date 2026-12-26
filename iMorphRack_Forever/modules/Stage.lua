-- iMorph Rack (Forever) : le personnage en 3D (scène, caméra, emplacements d'équipement, boutons Appliquer / Annuler)
local _, ns = ...
local L, UI, S = ns.L, ns.UI, ns.Skin
local C = S.C

local Stage = {}
ns.Stage = Stage

local FOV = 0.7
local HAND = { [16] = "MAINHANDSLOT", [17] = "SECONDARYHANDSLOT" }
local LEFT, RIGHT = { 1, 3, 15, 5, 4, 19, 9 }, { 10, 6, 7, 8, 16, 17, 18 }

local scene, actor, frame, sceneW, sceneH
local unitRev = 0          -- change quand le vrai personnage change
local loaded = {}          -- ce que montre l'acteur : sig, item
local pending = {}         -- objets dont le jeu n'a pas encore les données
local failed = {}          -- modèles refusés par le jeu, un par un : l'échec de l'un ne change rien aux autres
local actors = {}          -- un acteur par modèle : rien (texture, tenue, blanc) ne passe de l'un à l'autre
local lastCmd = 0          -- iMorph met un instant à agir : pas de contrôle juste après une commande
local cam = { yaw = 0, zoom = 0, pan = 0, D = 4, H = 2, spin = 0 }
local undressed, sheathed = false, false
local live = {}            -- onglet Coiffure : le cadre peut s'ouvrir sur le vrai personnage (voir Stage.Live)

-- Caméra ---------------------------------------------------------------------------
local function lerp(a, b, p) return a + (b - a) * p end

local function PlaceCamera()
    local z = cam.zoom
    local dist = lerp(cam.D, cam.D * 0.3, z)
    -- de près, on vise la tête (les créatures, elles, restent centrées)
    local height = lerp(0, cam.creature and 0 or cam.H * 0.39, z) + cam.pan
    scene:SetCameraNearClip(math.max(0.01, dist * 0.02))
    scene:SetCameraFarClip(cam.D * 8)
    scene:SetCameraPosition(dist, 0, height)
    scene:SetCameraOrientationByYawPitchRoll(math.pi, 0, 0)
    actor:SetYaw(cam.yaw)
end

-- cadre le modèle selon ses dimensions
local function Fit()
    local a, b, c, d, e, f = actor:GetActiveBoundingBox()
    local w, h
    if type(a) == "table" and type(b) == "table" then
        w, h = math.max(b.x - a.x, b.y - a.y), b.z - a.z
    elseif type(f) == "number" then
        w, h = math.max(d - a, e - b), f - c
    end
    if not h or h <= 0 then return false end
    local aspect = sceneW / sceneH
    local t = math.tan(FOV / 2) / math.sqrt(1 + aspect * aspect)
    cam.H = h
    cam.D = math.max(h / 2 / t, w / 2 / (t * aspect * 0.8)) * 1.22 + w * 0.25
    PlaceCamera()
    return true
end

local function TweenCamera(zoom, pan, yaw)
    local z0, p0, y0 = cam.zoom, cam.pan, cam.yaw
    -- la rotation revient par le plus court chemin
    if yaw then y0 = (y0 + math.pi) % (2 * math.pi) - math.pi end
    S.Tween(cam, { dur = 0.45, from = 0, to = 1, ease = "inOutCubic", set = function(v)
        cam.zoom, cam.pan = lerp(z0, zoom, v), lerp(p0, pan or 0, v)
        if yaw then cam.yaw = lerp(y0, yaw, v) end
        PlaceCamera()
    end })
end

-- "face" : portrait, "body" : en pied
function Stage.Focus(kind)
    if not scene then return end
    if live.on then live.Zoom(kind == "face" and 2.2 or 5.5) return end
    TweenCamera(kind == "face" and 1 or 0, 0, kind == "face" and 0 or nil)
end

-- Modèle ---------------------------------------------------------------------------
local isCached = C_Item and C_Item.IsItemDataCachedByID
local request = C_Item and C_Item.RequestLoadItemDataByID

local worn = {}            -- apparences portées (transmo comprise), relevées sur le modèle du joueur
local tryResult = {}       -- dernière réponse du jeu par emplacement (journal)

-- apparence d'un objet : le jeu la connaît même quand les données de l'objet ne sont pas encore chargées
local function Source(id)
    if not (C_TransmogCollection and C_TransmogCollection.GetItemInfo) then return end
    local _, source = C_TransmogCollection.GetItemInfo(id)
    return source
end

local function Wear(slot, id)
    if id == 0 then actor:UndressSlot(slot) return end
    local source
    if isCached and not isCached(id) then
        pending[id] = slot
        if request then request(id) end
        source = Source(id)
    end
    tryResult[slot] = actor:TryOn(source or "item:" .. id, HAND[slot])
end

local function EachSlot(fn)
    for _, s in ipairs(ns.SLOTS) do
        if s.id ~= 18 then fn(s.id) end
    end
    fn(18) -- l'arme à distance en dernier : elle prend la place des autres armes
end

-- onglet Coiffure / Visage : le casque est retiré
local function HeadBare() return ns.db.tab == "look" end

-- arme qui occupe les deux mains : la main gauche portée ne doit pas la chasser
local function TwoHands(id)
    local kind = id and id > 0 and C_Item and C_Item.GetItemInventoryTypeByID and C_Item.GetItemInventoryTypeByID(id)
    return kind == 15 or kind == 17 or kind == 26
end

-- baseline : pour les modèles que le jeu n'habille pas lui-même (mannequins). Le modèle du joueur, lui, porte déjà
-- sa tenue avec la transmo : lui remettre les objets de base l'effacerait.
local function Dress(e, baseline)
    EachSlot(function(slot)
        if slot == 1 and HeadBare() then actor:UndressSlot(1) return end
        local id = e.item[slot]
        -- sans équipement : seulement ce qu'on est en train d'essayer
        if undressed and not ns.draft.item[slot] then return end
        if id then
            if not (slot == 18 and id == 0) then Wear(slot, id) end
            return
        end
        -- l'arme à distance portée n'est montrée que si on la choisit
        if not baseline or slot == 18 or (slot == 17 and TwoHands(e.item[16])) then return end
        if worn[slot] then actor:TryOn(worn[slot], HAND[slot]) return end
        id = GetInventoryItemID("player", slot)
        if id then Wear(slot, id) end
    end)
end

local function RaceDisplay(race, gender)
    local m = ns.RACE_MODELS[race]
    m = m and (m[gender] or m[0])
    return m and m[1], m and m[2], m and m[3], m and m[4] -- display ID, fichier, textures, mannequin (voir Gallery.lua)
end

-- clé du modèle, manière de l'afficher, display ID
local function Signature(e)
    if e.mount then return "d" .. e.mount, "display", e.mount end
    if e.morph then return "d" .. e.morph, "display", e.morph end
    local who = e.race .. ":" .. e.gender
    -- votre personnage, tel que le jeu le lit : vérifié en jeu, il garde toujours sa vraie race et son vrai genre,
    -- même changés par iMorph ; seule la « race personnalisée » lui donne une autre race
    if e.gender == ns.RealGender() then
        if not e.fromScratch and e.race == select(3, UnitRace("player")) and not failed["u" .. who] then return "u" .. who, "unit" end
        local _, _, textured = RaceDisplay(e.race, e.gender)
        if textured == 1 and not failed["r" .. who] then return "r" .. who, "race" end
    end
    return "m" .. who, "model"
end

local function UseActor(key, kind)
    if kind == "display" then key = "display" end
    local a = actors[key]
    if not a then
        a = scene:CreateActor(nil, "ModelSceneActorTemplate")
        actors[key] = a
    end
    if actor ~= a then
        S.StopTween(actor)
        actor:ClearModel()
        actor:Hide()
        actor = a
        actor:SetAlpha(1)
    end
    actor:Show()
end

local function Load(e, sig, kind, display)
    local fade = sig ~= loaded.sig
    UseActor(sig, kind)
    loaded = { sig = sig, rev = unitRev, bareHead = HeadBare(), kind = kind, item = CopyTable(e.item), waiting = true, race = e.race, gender = e.gender }
    wipe(pending)
    local native = true
    if PlayerUtil and PlayerUtil.ShouldUseNativeFormInModelScene then native = PlayerUtil.ShouldUseNativeFormInModelScene() end
    cam.creature = kind == "display"
    actor:SetUseCenterForOrigin(true, true, true)
    local ok, blank
    if kind == "unit" then
        ok = actor:SetModelByUnit("player", sheathed, not undressed, false, native and true or false, false)
    elseif kind == "race" then
        ok = actor:SetModelByUnit("player", sheathed, not undressed, false, true, false, e.race)
    end
    if ok then
        Dress(e)
    elseif kind ~= "display" then
        loaded.kind = "model"
        -- l'autre genre : le mannequin du jeu, en couleurs (le modèle d'origine s'affiche tout blanc).
        -- Sa peau est figée : casque, épaules, cape et armes s'y accrochent, pas le reste de la tenue
        local bare, _, _, npc = RaceDisplay(e.race, e.gender)
        local color = npc and npc > 0
        blank = color and "npc" or "bare"
        display = color and npc or bare
        ok = display and actor:SetModelByCreatureDisplayID(display, false)
        if ok then
            actor:SetSheathed(sheathed, false)
            if color then actor:Undress() end -- certains PNJ portent déjà des vêtements
            Dress(e, true)
        end
    else
        ok = actor:SetModelByCreatureDisplayID(display, false)
    end
    actor:SetAnimation(0)
    frame.missing:SetShown(not ok)
    -- modèle sans textures : silhouette sombre et message plutôt qu'un personnage tout blanc
    blank = ok and blank or false
    frame.blank:SetShown(blank)
    frame.blank:SetText(blank == "npc" and L["Chest, legs, gloves and boots only show once applied."]
        or L["The game has no textured preview for this choice. Click \"Apply\" to see it."])
    if blank == "bare" then
        scene:SetLightAmbientColor(0.05, 0.09, 0.15)
        scene:SetLightDiffuseColor(0.05, 0.08, 0.12)
    else
        scene:SetLightAmbientColor(0.72, 0.72, 0.74)
        scene:SetLightDiffuseColor(0.75, 0.73, 0.68)
    end
    -- petit fondu du nouveau modèle
    if not fade then return end
    local a = actor
    a:SetAlpha(0.35)
    S.Tween(a, { dur = 0.3, from = 0.35, to = 1, set = function(v) a:SetAlpha(v) end })
end

local function Refresh()
    if not frame:IsVisible() then return end
    local e = ns.Effective()
    if live.on then Stage.UpdateLabels(e) return end
    local sig, kind, display = Signature(e)
    local reload = sig ~= loaded.sig or (kind ~= "display" and (loaded.rev ~= unitRev or loaded.bareHead ~= HeadBare()))
    if not reload and kind ~= "display" then
        -- un aperçu retiré : il faut rhabiller le personnage
        for slot in pairs(loaded.item) do if e.item[slot] == nil then reload = true end end
    end
    if reload then
        Load(e, sig, kind, display)
    elseif kind ~= "display" then
        for slot, id in pairs(e.item) do
            if loaded.item[slot] ~= id then
                loaded.item[slot] = id
                if slot ~= 1 or not HeadBare() then
                    Wear(slot, id)
                    Stage.Verify(slot, id)
                end
            end
        end
    end
    Stage.UpdateLabels(e, kind)
end

-- le vrai personnage a (peut-être) changé : on relit son modèle
local revQueued
function Stage.UnitChanged()
    if revQueued then return end
    revQueued = true
    C_Timer.After(0.15, function()
        revQueued = false
        unitRev = unitRev + 1
        if frame then Refresh() end
    end)
end

-- apparence que l'acteur porte dans un emplacement
function Stage.Wearing(slot)
    local ok, info = pcall(actor.GetItemTransmogInfo, actor, slot)
    local id = ok and type(info) == "table" and info.appearanceID
    return id and id > 0 and id or nil
end

-- contrôle après un clic : mesuré en jeu, l'acteur garde parfois l'objet d'avant. S'il ne porte pas celui qu'on vient
-- de choisir, son modèle est rechargé une fois, avec tous les objets essayés.
local toCheck, checkGen = {}, 0
function Stage.Verify(slot, id)
    toCheck[slot] = id
    checkGen = checkGen + 1
    local mine = checkGen
    C_Timer.After(0.35, function()
        if mine ~= checkGen then return end
        local reload = false
        local log = ns.db.diag3d -- journal : seulement si la table existe déjà dans la sauvegarde
        for s, item in pairs(toCheck) do
            if loaded.item and loaded.item[s] == item and item > 0 and loaded.kind ~= "display" then
                local want, got = Source(item), Stage.Wearing(s)
                if not want or want ~= got then reload = true end
                if log then
                    tinsert(log, strjoin(" ", "objet", loaded.sig, s, item, "reponse", tostring(tryResult[s]),
                        "voulu", tostring(want), "porte", tostring(got)))
                end
            end
        end
        wipe(toCheck)
        while log and #log > 120 do tremove(log, 1) end
        if reload then
            unitRev = unitRev + 1
            Refresh()
        end
    end)
end

-- modèle chargé : cadrage, puis contrôle que le jeu a bien donné la race et le genre demandés.
-- Un refus ne concerne que cette race et ce genre, et il est oublié à la prochaine commande envoyée.
local function CheckLoaded()
    if not loaded.waiting or not actor:IsLoaded() or not Fit() then return end
    loaded.waiting = false
    local file, _, want = actor:GetModelFileID(), RaceDisplay(loaded.race, loaded.gender)
    local early = GetTime() - lastCmd < 1.1
    -- le jeu rhabille le personnage en finissant de le charger : on remet la tenue essayée par-dessus
    if loaded.kind ~= "display" then
        local mine = loaded
        local e, base = ns.Effective(), loaded.kind == "model"
        if loaded.kind == "unit" and not undressed then
            for _, s in ipairs(ns.SLOTS) do
                if not e.item[s.id] then worn[s.id] = Stage.Wearing(s.id) end
            end
        end
        Dress(e, base)
        C_Timer.After(0.3, function() if loaded == mine and frame:IsVisible() then Dress(ns.Effective(), base) end end)
    end
    -- journal des derniers modèles (lu dans les variables sauvegardées en cas de souci)
    local log = ns.db.diag3d
    if log then
        tinsert(log, strjoin(" ", loaded.sig, loaded.kind, tostring(file), tostring(want), early and "early" or "",
            "real", select(3, UnitRace("player")) .. ":" .. ns.RealGender(), "sex", tostring(UnitSex("player"))))
        if #log > 120 then tremove(log, 1) end
    end
    if loaded.kind == "display" or loaded.kind == "model" or early then return end
    if not file or not want or file == want then return end
    -- fichier d'une autre race ou de l'autre genre : l'aperçu mentirait (une forme inconnue est laissée telle quelle)
    for _, m in pairs(ns.RACE_MODELS) do
        for _, d in pairs(m) do
            if d[2] == file then
                failed[loaded.sig] = true
                Refresh()
                return
            end
        end
    end
end

-- Emplacements ---------------------------------------------------------------------
local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local getQuality = C_Item and C_Item.GetItemQualityByID

local function BuildSlot(parent, info)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(38, 38)
    b.id = info.id
    S.Rounded(b, 6, { 0.03, 0.05, 0.09, 0.92 }, { 0.01, 0.02, 0.04, 0.92 }, C.trim)
    b.base = b:CreateTexture(nil, "ARTWORK")
    b.base:SetPoint("TOPLEFT", 3, -3); b.base:SetPoint("BOTTOMRIGHT", -3, 3)
    if UI.HasAtlas(info.atlas) then b.base:SetAtlas(info.atlas) end
    b.base:SetAlpha(0.55)
    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.icon:SetPoint("TOPLEFT", 3, -3); b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.hidden = S.Text(b, 20, "bad")
    b.hidden:SetPoint("CENTER")
    b.hidden:SetText("x")
    local glow = b:CreateTexture(nil, "OVERLAY")
    glow:SetTexture(S.MEDIA .. "Glow")
    glow:SetBlendMode("ADD")
    glow:SetPoint("CENTER")
    glow:SetSize(58, 58)
    glow:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.5)
    S.HoverFade(b, glow, 0.6)
    b.mark = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.mark:SetTexture(S.MEDIA .. "Dot")
    b.mark:SetSize(9, 9)
    b.mark:SetPoint("TOPRIGHT", 2, 2)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then ns.ClearSlot(self.id) return end
        ns.ShowSlot(self.id)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.item and self.item > 0 then GameTooltip:SetItemByID(self.item)
        else GameTooltip:AddLine(L[info.name]) end
        GameTooltip:AddLine(" ")
        if self.state == "draft" then GameTooltip:AddLine(L["Preview, not applied yet"], 1, 0.76, 0.24)
        elseif self.state == "look" then GameTooltip:AddLine(L["Applied by iMorph"], 0.31, 0.82, 1) end
        GameTooltip:AddLine(L["Click: choose an appearance"], 0.4, 1, 0.4)
        if self.state ~= "worn" then GameTooltip:AddLine(L["Right-click: back to my item"], 0.4, 1, 0.4) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local function UpdateSlots(e)
    for id, b in pairs(frame.slots) do
        local item = e.item[id]
        local state = ns.draft.item[id] and "draft" or item and "look" or "worn"
        item = item or GetInventoryItemID("player", id)
        b.item, b.state = item, state
        b.icon:SetTexture(item and item > 0 and getIcon and getIcon(item) or nil)
        b.icon:SetShown(item ~= nil and item > 0)
        b.hidden:SetShown(item == 0)
        b.mark:SetShown(state ~= "worn")
        b.mark:SetVertexColor(S.Color(state == "draft" and C.gold or C.accent))
        local col = C.trim
        if state == "draft" then col = C.gold
        elseif state == "look" then col = C.accent
        elseif item and getQuality then
            local q = getQuality(item)
            local qc = q and q > 1 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
            if qc then col = { qc.r, qc.g, qc.b, 0.8 } end
        end
        if ns.selectedSlot == id and ns.db.tab == "items" then col = { 1, 1, 1, 1 } end
        S.TintBorder(b, col)
        b:SetAlpha((e.morph or e.mount) and 0.4 or 1)
    end
end

function Stage.UpdateLabels(e, kind)
    e = e or ns.Effective()
    kind = kind or loaded.kind
    if e.mount then frame.name:SetText(L["Mount"] .. " " .. e.mount)
    elseif e.morph then frame.name:SetText(L["Model"] .. " " .. e.morph)
    else frame.name:SetText(ns.ModelName(e.race, e.gender)) end
    local draft = ns.HasDraft()
    frame.tag:SetText(live.on and L["Your real character, live"] or draft and L["Preview"] or ns.LookActive() and L["Current look"] or L["Your character"])
    frame.tag:SetTextColor(S.Color(draft and C.gold or C.accent))
    frame.apply:SetEnabled(draft)
    frame.cancel:SetEnabled(draft)
    UpdateSlots(e)
    -- décor de la race affichée
    local token
    for _, races in ipairs({ ns.RACES, ns.EXTRA_RACES }) do
        for _, r in ipairs(races) do if r.id == e.race then token = r.bg end end
    end
    token = "transmog-background-race-" .. (token or "human")
    if frame.token ~= token and UI.HasAtlas(token) then
        frame.token = token
        local a = C_Texture.GetAtlasInfo(token)
        frame.bg:SetAtlas(token)
        -- rogne le décor pour remplir la scène sans le déformer
        local want, have = sceneW / sceneH, a.width / a.height
        local l, r, t, b = a.leftTexCoord, a.rightTexCoord, a.topTexCoord, a.bottomTexCoord
        if want > have then
            local cut = (b - t) * (1 - have / want)
            t, b = t + cut * 0.4, b - cut * 0.6
        else
            local cut = (r - l) * (1 - want / have) / 2
            l, r = l + cut, r - cut
        end
        frame.bg:SetTexCoord(l, r, t, b)
        frame.bg:SetAlpha(0)
        S.FadeTo(frame.bg, 0.75, 0.4)
    end
end

-- casque aussi retiré sur le vrai personnage (option « afficher le casque » du jeu) tant que l'onglet Coiffure est
-- ouvert, puis remis ; helmOff est enregistré pour le remettre même après une déconnexion
function Stage.Helmet()
    if not ShowHelm or not ShowingHelm then return end
    local bare = frame and frame:IsVisible() and HeadBare()
    if bare and not ns.db.helmOff and ShowingHelm() then
        ns.db.helmOff = true
        ShowHelm(false)
    elseif not bare and ns.db.helmOff then
        ns.db.helmOff = nil
        ShowHelm(true)
    end
end
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function() if ns.db then Stage.Helmet() end end)

-- Construction ---------------------------------------------------------------------
local function BuildScene(f)
    scene = CreateFrame("ModelScene", nil, f)
    scene:SetPoint("TOPLEFT", 3, -3)
    scene:SetPoint("BOTTOMRIGHT", -3, 3)
    scene:SetFrameLevel(f:GetFrameLevel() + 2)
    scene:SetCameraFieldOfView(FOV)
    if Enum.ModelLightType then scene:SetLightType(Enum.ModelLightType.Directional) end
    scene:SetLightDirection(-0.85, -0.35, -0.4)
    scene:SetLightAmbientColor(0.72, 0.72, 0.74)
    scene:SetLightDiffuseColor(0.75, 0.73, 0.68)
    scene:SetLightVisible(true)
    actor = scene:CreateActor(nil, "ModelSceneActorTemplate")

    -- glisser : tourner (gauche) ou monter / descendre (droit) ; molette : zoom vers le visage
    scene:EnableMouse(true)
    scene:EnableMouseWheel(true)
    local drag, lastX, lastY
    scene:SetScript("OnMouseDown", function(_, button)
        drag = button
        lastX, lastY = GetCursorPosition()
        S.StopTween(cam)
        cam.spin = 0
    end)
    scene:SetScript("OnMouseUp", function() drag = nil end)
    scene:SetScript("OnMouseWheel", function(_, d)
        local to = math.max(-0.4, math.min(1.15, (cam.goal or cam.zoom) + d * 0.18))
        cam.goal = to
        S.Tween(cam, { dur = 0.22, from = cam.zoom, to = to, set = function(v) cam.zoom = v; PlaceCamera() end,
            done = function() cam.goal = nil end })
    end)
    scene:SetScript("OnUpdate", function(_, elapsed)
        CheckLoaded()
        if drag and not IsMouseButtonDown(drag) then drag = nil end
        if drag then
            local x, y = GetCursorPosition()
            if drag == "LeftButton" then
                local dx = (x - lastX) * 0.012
                cam.yaw = cam.yaw + dx
                cam.spin = elapsed > 0 and lerp(cam.spin, dx / elapsed, 0.4) or cam.spin
            else
                cam.pan = math.max(-cam.H * 0.6, math.min(cam.H * 0.6, cam.pan - (y - lastY) * cam.H * 0.0018))
            end
            lastX, lastY = x, y
            PlaceCamera()
        elseif frame.turn then
            cam.yaw = cam.yaw + frame.turn * elapsed * 2.4
            PlaceCamera()
        elseif math.abs(cam.spin) > 0.05 then
            -- élan : la rotation ralentit en douceur
            cam.yaw = cam.yaw + cam.spin * elapsed
            cam.spin = cam.spin * math.max(0, 1 - 5 * elapsed)
            PlaceCamera()
        end
    end)
end

local function BuildTools(f)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetFrameLevel(f:GetFrameLevel() + 6)
    local defs = {
        { "common-icon-rotateleft", L["Turn left"], turn = -1 },
        { "charactercreate-icon-customize-body", L["Full body"], function()
            if live.on then Stage.Focus("body") else TweenCamera(0, 0, 0) end
        end },
        { "charactercreate-icon-customize-head", L["Face"], function() Stage.Focus("face") end },
        { "transmog-gearslot-unassigned-chest", L["Show / hide my gear"], function(self)
            undressed = not undressed
            self:SetOn(undressed)
            unitRev = unitRev + 1
            Refresh()
        end },
        { "transmog-gearslot-unassigned-mainhand", L["Draw / sheathe weapons"], function(self)
            sheathed = not sheathed
            self:SetOn(sheathed)
            actor:SetSheathed(sheathed, false)
        end },
        { "common-icon-rotateright", L["Turn right"], turn = 1 },
    }
    local size, gap = 28, 5
    bar:SetSize(#defs * (size + gap) - gap, size)
    bar:SetPoint("BOTTOM", 0, 12)
    for i, d in ipairs(defs) do
        local b = UI.IconButton(bar, size, d[1], d[2], d[3])
        b:SetPoint("LEFT", (i - 1) * (size + gap), 0)
        if i == 4 or i == 5 then live[#live + 1] = b end -- sans effet sur le vrai personnage
        if d.turn then -- tourne tant que le bouton est enfoncé
            b:HookScript("OnMouseDown", function() S.StopTween(cam); cam.spin = 0; f.turn = d.turn
                if live.on then (d.turn > 0 and MoveViewRightStart or MoveViewLeftStart)(0.6) end
            end)
            b:HookScript("OnMouseUp", function() f.turn = nil; if live.on then MoveViewRightStop(); MoveViewLeftStop() end end)
            b:HookScript("OnHide", function() f.turn = nil end)
        end
    end
end

function Stage.Build(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    frame = f
    local view = CreateFrame("Frame", nil, f)
    f.view = view
    view:SetPoint("TOPLEFT")
    view:SetSize(w, h - 40)
    S.Rounded(view, 10, { 0.06, 0.1, 0.17, 1 }, { 0.02, 0.03, 0.06, 1 }, C.trim)
    sceneW, sceneH = w - 6, h - 46

    f.bg = view:CreateTexture(nil, "BACKGROUND", nil, 3)
    f.bg:SetPoint("TOPLEFT", 3, -3); f.bg:SetPoint("BOTTOMRIGHT", -3, 3)
    local function shade(point, relTo, height, a1, a2)
        local t = view:CreateTexture(nil, "BACKGROUND", nil, 4)
        t:SetPoint(point .. "LEFT", 3, relTo); t:SetPoint(point .. "RIGHT", -3, relTo)
        t:SetHeight(height)
        S.Gradient(t, { 0.01, 0.02, 0.04, a1 }, { 0.01, 0.02, 0.04, a2 })
    end
    shade("TOP", -3, 70, 0.85, 0)
    shade("BOTTOM", 3, 130, 0, 0.9)

    BuildScene(view)

    local over = CreateFrame("Frame", nil, view)
    over:SetAllPoints()
    over:SetFrameLevel(view:GetFrameLevel() + 6)
    f.name = S.Text(over, 15, "gold")
    f.name:SetPoint("TOP", 0, -12)
    f.name:SetJustifyH("CENTER")
    f.tag = S.Text(over, 11, "accent")
    f.tag:SetPoint("TOP", f.name, "BOTTOM", 0, -3)
    f.missing = S.Text(over, 13, "muted")
    f.missing:SetPoint("CENTER")
    f.missing:SetText(L["This model does not exist in the game."])
    f.missing:Hide()
    f.blank = S.Text(over, 12, "text")
    f.blank:SetPoint("BOTTOM", 0, 78)
    f.blank:SetWidth(w - 130)
    f.blank:SetJustifyH("CENTER")
    f.blank:SetText(L["The game has no textured preview for this choice. Click \"Apply\" to see it."])
    f.blank:Hide()

    f.slots = {}
    local infos = {}
    for _, s in ipairs(ns.SLOTS) do infos[s.id] = s end
    for side, list in ipairs({ LEFT, RIGHT }) do
        for i, id in ipairs(list) do
            local b = BuildSlot(over, infos[id])
            local y = -52 - (i - 1) * 46
            if side == 1 then b:SetPoint("TOPLEFT", 12, y) else b:SetPoint("TOPRIGHT", -12, y) end
            f.slots[id] = b
        end
    end
    BuildTools(view)
    f.liveButton = UI.Button(view, L["See my character live"], 220, 24, function()
        live.want = not live.want
        ns.db.noLive = not live.want or nil -- revenu au modèle 3D : la vue ne s'ouvre plus toute seule
        Stage.Live(true)
    end)
    f.liveButton:SetPoint("BOTTOM", 0, 46)
    f.liveButton:SetFrameLevel(view:GetFrameLevel() + 7)
    f.liveButton:Hide()

    -- actions
    f.apply = UI.Button(f, L["Apply"], w - 236, 30, function() ns.CommitDraft() end, true)
    f.apply:SetPoint("BOTTOMLEFT", 0, 0)
    UI.Tooltip(f.apply, L["Apply"], L["Sends the preview to iMorph: your character changes in the game."])
    f.cancel = UI.Button(f, L["Undo"], 100, 30, function() ns.DiscardDraft() end)
    f.cancel:SetPoint("LEFT", f.apply, "RIGHT", 8, 0)
    UI.Tooltip(f.cancel, L["Undo"], L["Forgets the preview and shows your current look again."])
    f.reset = UI.Button(f, L["Reset"], 120, 30, function() ns.DiscardDraft(); ns.Run(".reset") end)
    f.reset:SetPoint("BOTTOMRIGHT", 0, 0)
    UI.Tooltip(f.reset, L["Reset"], L["Removes every morph and gives you back your real appearance."])

    -- pas de UNIT_MODEL_CHANGED : iMorph le déclenche sans cesse et le rechargement effaçait les objets essayés
    f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    f:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    f:SetScript("OnEvent", function(_, event, id)
        if event ~= "ITEM_DATA_LOAD_RESULT" then Stage.UnitChanged() return end
        local slot = pending[id]
        if not slot then return end
        pending[id] = nil
        if loaded.kind ~= "display" and (loaded.item[slot] == nil or loaded.item[slot] == id)
            and (slot ~= 1 or not HeadBare()) then
            actor:TryOn("item:" .. id, HAND[slot])
        end
        Stage.UpdateLabels()
    end)
    f:SetScript("OnShow", function() Stage.UnitChanged(); Stage.Helmet() end)
    f:SetScript("OnHide", function() live.want = nil; Stage.Helmet(); Stage.Live() end)
    ns.OnLook(Refresh)
    -- iMorph met un instant à reconstruire le personnage : on relit le modèle un peu après
    local track, gen = ns.OnLookChanged, 0
    ns.OnLookChanged = function()
        track()
        gen = gen + 1
        lastCmd = GetTime()
        wipe(failed)
        local mine = gen
        C_Timer.After(1.2, function() if mine == gen then Stage.UnitChanged() end end)
    end
    C_Timer.After(0, Refresh)
    return f
end
Stage.Refresh = function() if frame then Refresh() end end

-- Le vrai personnage en direct ------------------------------------------------------------------------------------
-- Aucun modèle d'interface ne montre la coiffure d'iMorph (vérifié en jeu). Sur l'onglet Coiffure / Visage, changer une
-- option (ou le bouton) ouvre donc le cadre sur le monde : le fond de la fenêtre est donc percé derrière le cadre 3D, la fenêtre se place pour que le
-- personnage du monde soit au milieu du trou, et la caméra du jeu passe devant son visage.
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self, e)
    if self.yaw then
        self.yaw = self.yaw - e
        if self.yaw <= 0 then self.yaw = nil; MoveViewRightStop() end
    end
    if self.goal then
        self.wait = self.wait - e
        if self.wait <= 0 then -- la caméra glisse : une seule correction à l'arrivée
            local d = GetCameraZoom() - self.goal
            self.goal = nil
            if d > 0.3 then CameraZoomIn(d) elseif d < -0.3 then CameraZoomOut(-d) end
        end
    end
    if not self.yaw and not self.goal then self:Hide() end
end)

function live.Zoom(to)
    local d = GetCameraZoom() - to
    if d > 0 then CameraZoomIn(d) elseif d < 0 then CameraZoomOut(-d) end
    driver.goal, driver.wait = to, 1
    driver:Show()
end

-- demi-tour de la caméra en 0,8 s
local function HalfTurn()
    local speed = tonumber(C_CVar.GetCVar("cameraYawMoveSpeed") or "") or 180
    if speed < 1 then speed = 180 end
    MoveViewRightStop()
    MoveViewRightStart(180 / (speed * 0.8))
    driver.yaw = 0.8
    driver:Show()
end

-- textures de fond qui passent derrière le trou : chacune est remplacée par quatre morceaux autour
local function Punch(main)
    local view = frame.view
    local x1, x2, y1, y2 = view:GetLeft() + 3, view:GetRight() - 3, view:GetTop() - 3, view:GetBottom() + 3
    local ox, oy = main:GetLeft(), main:GetTop()
    live.hide, live.show = {}, {}
    local function Try(t)
        if t:GetObjectType() ~= "Texture" or not t:IsShown() then return end
        local l, r, top, bot = t:GetLeft(), t:GetRight(), t:GetTop(), t:GetBottom()
        -- les liserés et lueurs du bord ne font que mordre un peu : on les garde
        if not l or l > x1 + 40 or r < x2 - 40 or top < y1 - 40 or bot > y2 + 40 then return end
        live.hide[#live.hide + 1] = t
        local layer, sub = t:GetDrawLayer()
        local ulx, uly, _, lly, urx = t:GetTexCoord()
        local solid = t == main.fillCenter
        if t == main.shadowCenter then return end
        local function Piece(a, b, c, d) -- gauche, droite, haut, bas
            a, b, c, d = math.max(a, l), math.min(b, r), math.min(c, top), math.max(d, bot)
            if b - a < 0.5 or c - d < 0.5 then return end
            local p = t:GetParent():CreateTexture(nil, layer, nil, sub)
            p:SetTexture(t:GetTexture())
            local function u(x) return ulx + (urx - ulx) * (x - l) / (r - l) end
            local function v(y) return uly + (lly - uly) * (top - y) / (top - bot) end
            p:SetTexCoord(u(a), u(b), v(c), v(d))
            p:SetPoint("TOPLEFT", main, "TOPLEFT", a - ox, c - oy)
            p:SetSize(b - a, c - d)
            if solid then
                local function shade(y)
                    local q, out = (top - y) / (top - bot), {}
                    for i = 1, 4 do out[i] = lerp(C.bg1[i] or 1, C.bg2[i] or 1, q) end
                    return out
                end
                S.Gradient(p, shade(c), shade(d), false, true)
            else
                p:SetVertexColor(t:GetVertexColor())
                p:SetAlpha(t:GetAlpha())
            end
            live.show[#live.show + 1] = p
        end
        Piece(l, r, top, y1)
        Piece(l, r, y2, bot)
        Piece(l, x1, y1, y2)
        Piece(x2, r, y1, y2)
    end
    for _, holder in ipairs({ main, main.shadow or false, main.Bg or false, main.Inset or false, main.NineSlice or false }) do
        if holder and holder.GetRegions and holder:GetObjectType() ~= "Texture" then
            for _, t in ipairs({ holder:GetRegions() }) do Try(t) end
        end
    end
end

-- la fenêtre se cale pour que le trou soit au centre de l'écran, là où se trouve le personnage
local function Align(main)
    local view = frame.view
    local cx, cy = view:GetCenter()
    local hx, hy = cx - main:GetLeft(), main:GetTop() - cy
    main:SetScale(math.min(live.scale, (UIParent:GetWidth() / 2 - 6) / (main:GetWidth() - hx)))
    main:ClearAllPoints()
    main:SetPoint("TOPLEFT", UIParent, "CENTER", -hx, hy)
    main.home = { "TOPLEFT", UIParent, "CENTER", -hx, hy }
end
function Stage.Realign()
    if live.on then Align(frame:GetParent()) end
    return live.on
end

-- une coiffure ou un visage vient d'être changé : le visualiseur passe sur le vrai personnage, seul à le montrer
function Stage.ShowLive()
    if not frame or live.on or ns.db.noLive or not frame:IsVisible() or not HeadBare() then return end
    live.want = true
    Stage.Live(true)
end

-- ouvre ou ferme le trou selon l'onglet ; focus = cadrer aussi le visage
function Stage.Live(focus)
    if not frame then return end
    local main = frame:GetParent()
    if not HeadBare() then live.want = nil end
    frame.liveButton:SetShown(HeadBare())
    frame.liveButton.text:SetText(live.want and L["Back to the 3D model"] or L["See my character live"])
    local on = frame:IsVisible() and live.want or false
    if on == (live.on or false) then return end
    live.on = on
    if on then
        S.StopTween(main)
        main:SetAlpha(1)
        if not live.hide then Punch(main) end
        live.scale, live.zoom = main:GetScale(), GetCameraZoom()
        live.point = main.home or { main:GetPoint(1) }
        Align(main)
        HalfTurn()
        if focus then Stage.Focus("face") end
    else
        main:SetScale(live.scale)
        main:ClearAllPoints()
        main:SetPoint(unpack(live.point))
        main.home = live.point
        MoveViewLeftStop()
        HalfTurn()
        live.Zoom(live.zoom)
        loaded.sig = nil
    end
    -- le bouton gauche tourne la caméra du jeu à travers le trou
    main:SetHitRectInsets(on and (frame:GetRight() - main:GetLeft()) or 0, 0, 0, 0)
    for _, t in ipairs(live.hide) do t:SetShown(not on) end
    for _, t in ipairs(live.show) do t:SetShown(on) end
    local view = frame.view
    if S.BLIZZ then
        if view.SetBackdropColor then view:SetBackdropColor(0.04, 0.03, 0.02, on and 0 or 0.92) end
    end
    local edges = {}
    for _, t in ipairs(view.borders or {}) do edges[t] = true end
    if on then
        live.fill = {}
        for _, t in ipairs({ view:GetRegions() }) do
            if not edges[t] and t:IsShown() and t:GetDrawLayer() == "BACKGROUND" and (not S.BLIZZ or t ~= view.Center) then
                live.fill[#live.fill + 1] = t
            end
        end
    end
    for _, t in ipairs(live.fill) do t:SetShown(not on) end
    scene:SetShown(not on)
    if on then frame.blank:Hide(); frame.missing:Hide() end
    for _, b in pairs(frame.slots) do b:SetShown(not on) end
    for _, b in ipairs(live) do b:SetShown(not on) end
    Refresh()
end
