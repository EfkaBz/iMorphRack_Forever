-- iMorph Rack (Forever) : aperçu en cours (« brouillon ») : ce que montre le modèle 3D avant d'être envoyé à iMorph
local _, ns = ...

-- race, gender, morph, mount, preset (touched = retouché depuis), item = { [emplacement] = id, 0 = masqué }
local D = { item = {} }
ns.draft = D

local listeners = {}
function ns.OnLook(fn) listeners[#listeners + 1] = fn end
local queued = false
function ns.NotifyLook()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        for _, fn in ipairs(listeners) do fn() end
    end)
end
ns.OnLookChanged = ns.NotifyLook -- appelé par ns.Track à chaque commande envoyée

function ns.HasDraft()
    return (D.race or D.gender or D.morph or D.mount or D.preset or next(D.item)) ~= nil
end

local function Clear()
    D.race, D.gender, D.morph, D.mount, D.preset, D.touched, D.base = nil, nil, nil, nil, nil, nil, nil
    wipe(D.item)
end
function ns.DiscardDraft() Clear(); ns.NotifyLook() end

-- race et genre réellement affichés par le jeu (ceux d'iMorph s'il est actif)
function ns.ShownRace() return ns.LookActive() and ns.CurrentRace() or select(3, UnitRace("player")) end
function ns.ShownGender()
    if ns.LookActive() then return ns.CurrentGender() end
    return ns.RealGender()
end

local function num(v) return v and tonumber(tostring(v):match("^%d+")) end

-- ce que le modèle 3D doit montrer : look actif + brouillon
function ns.Effective()
    local active = ns.LookActive()
    local look = active and not D.preset and ns.CharDB().look or {}
    local e = { item = {}, mount = D.mount }
    if D.preset then
        e.race = D.race or select(3, UnitRace("player"))
        e.gender = D.gender or ns.RealGender()
        e.fromScratch = active
    else
        e.race = D.race or ns.ShownRace()
        e.gender = D.gender or ns.ShownGender()
    end
    e.morph = D.morph or (not D.race and not D.gender and num(look.morph)) or nil
    for slot, v in pairs(look.item or {}) do e.item[tonumber(slot)] = num(v) end
    for slot, v in pairs(D.item) do e.item[slot] = v end
    return e
end

local function Changed()
    D.touched = D.preset ~= nil
    ns.NotifyLook()
    if ns.db.instant and ns.IsInjected() and ns.HasDraft() then ns.CommitDraft() end
end

function ns.DraftItem(slot, id, silent)
    local look = ns.LookActive() and not D.preset and ns.CharDB().look
    local now = look and look.item and num(look.item[tostring(slot)])
    D.item[slot] = id ~= now and id or nil
    if D.morph or D.mount then D.morph, D.mount = nil, nil end
    if silent then D.touched = D.preset ~= nil else Changed() end
end

-- retire l'aperçu d'un emplacement ; sinon remet l'objet porté à la place du morph
function ns.ClearSlot(slot)
    if D.preset then
        ns.DraftItem(slot, GetInventoryItemID("player", slot) or 0)
        return
    end
    if D.item[slot] then
        D.item[slot] = nil
        ns.NotifyLook()
        return
    end
    local look = ns.LookActive() and ns.CharDB().look
    if look and look.item and look.item[tostring(slot)] then
        ns.DraftItem(slot, GetInventoryItemID("player", slot) or 0)
    end
end

function ns.DraftRace(id)
    D.morph, D.mount = nil, nil
    local look = ns.LookActive() and ns.CharDB().look
    D.race = (D.preset or id ~= ns.ShownRace() or (look and look.morph)) and id or nil
    Changed()
end

function ns.DraftGender(g)
    D.morph, D.mount = nil, nil
    D.gender = (D.preset or g ~= ns.ShownGender()) and g or nil
    Changed()
end

function ns.DraftMorph(id) D.mount, D.morph = nil, id; Changed() end
function ns.DraftMount(id) D.morph, D.mount = nil, id; Changed() end

-- aperçu d'un preset complet : coiffure et enchantements ne sont visibles qu'une fois appliqués
function ns.DraftPreset(p)
    Clear()
    D.preset = p
    for part in (p.cmd:gsub("\n", ";") .. ";"):gmatch("([^;]*);") do
        local name, args = strtrim(part):lower():match("^%.(%a+)%s*(.-)$")
        if name == "race" then D.race = num(args)
        elseif name == "gender" then D.gender = num(args)
        elseif name == "morph" then D.morph = num(args)
        elseif name == "item" then
            local slot, id = args:match("^(%d+)%s+(%d+)")
            if slot then D.item[tonumber(slot)] = tonumber(id) end
        end
    end
    D.base = { race = D.race, gender = D.gender, morph = D.morph, item = CopyTable(D.item) }
    ns.NotifyLook()
end

-- retouches faites sur un preset : seulement ce qui diffère de ses propres commandes
local function PresetChanges()
    local b, out = D.base, {}
    local unmorph = b.morph and not D.morph and not D.mount -- quitter la créature du preset
    local race = D.race
    if unmorph and not race then race = select(3, UnitRace("player")) end
    local newRace = race and (unmorph or race ~= b.race)
    if newRace then out[#out + 1] = ".race " .. race end
    -- une nouvelle race peut remettre le genre d'origine : il est renvoyé après elle
    if D.gender and (newRace or D.gender ~= b.gender) then out[#out + 1] = ".gender " .. D.gender end
    if D.morph and D.morph ~= b.morph then out[#out + 1] = ".morph " .. D.morph end
    for _, s in ipairs(ns.SLOTS) do
        local id = D.item[s.id]
        if id and id ~= b.item[s.id] then out[#out + 1] = ".item " .. s.id .. " " .. id end
    end
    if D.mount then out[#out + 1] = ".mount " .. D.mount end
    return out
end

local function DraftCommands()
    local base, rest = {}, {}
    if D.race then base[#base + 1] = ".race " .. D.race end
    if D.gender then base[#base + 1] = ".gender " .. D.gender end
    if D.morph then base[#base + 1] = ".morph " .. D.morph end
    for _, s in ipairs(ns.SLOTS) do
        if D.item[s.id] then rest[#rest + 1] = ".item " .. s.id .. " " .. D.item[s.id] end
    end
    if D.mount then rest[#rest + 1] = ".mount " .. D.mount end
    return base, rest
end

-- envoie l'aperçu à iMorph ; after() est appelé quand tout est parti
function ns.CommitDraft(after)
    local detected = ns.IsInjected()
    local base, rest = DraftCommands()
    if D.preset then
        local p = D.preset
        ns.ApplyLook((ns.VisibleLook()))
        -- l'aperçu reste affiché le temps qu'iMorph reconstruise le personnage
        C_Timer.After(1.3, function()
            if D.preset == p and detected then Clear() end
            ns.NotifyLook()
            if after then after() end
        end)
        return
    end
    if #base > 0 then
        ns.Run(table.concat(base, "; "))
        if detected then D.race, D.gender, D.morph = nil, nil, nil end
    end
    local sent = {}
    for slot, id in pairs(D.item) do sent[slot] = id end
    local function finish()
        if #rest > 0 then ns.Run(table.concat(rest, "; ")) end
        if detected then
            for slot, id in pairs(sent) do if D.item[slot] == id then D.item[slot] = nil end end
            D.mount = nil
        end
        ns.NotifyLook()
        if after then after() end
    end
    -- iMorph reconstruit le modèle après une race : le reste part un peu plus tard
    if #base > 0 and (#rest > 0 or after) then C_Timer.After(0.7, finish) else finish() end
end

-- coiffure, visage... : le jeu n'en permet pas l'aperçu, iMorph les applique tout de suite
function ns.SetOptions(list)
    local cmds = {}
    for _, o in ipairs(list) do cmds[#cmds + 1] = "." .. o[1] .. " " .. o[2] end
    local function send() ns.Run(table.concat(cmds, "; ")) end
    if D.race or D.gender or D.morph then ns.CommitDraft(send) else send() end
    if ns.IsInjected() then ns.Stage.ShowLive() end
end

-- look actuel + brouillon : ce qu'on voit, à enregistrer en preset
function ns.VisibleLook()
    if D.preset then
        local text = D.preset.cmd
        if D.touched then -- les retouches passent après les commandes du preset
            local list = PresetChanges()
            if #list > 0 then text = text .. "; " .. table.concat(list, "; ") end
        end
        return text, ns.CountCommands(text)
    end
    local copy = {}
    for k, v in pairs(ns.CharDB().look) do copy[k] = type(v) == "table" and CopyTable(v) or v end
    if D.race then copy.race, copy.morph = tostring(D.race), nil end
    if D.gender then copy.gender = tostring(D.gender) end
    if D.morph then copy.morph = tostring(D.morph) end
    if D.mount then copy.mount = tostring(D.mount) end
    if next(D.item) then
        copy.item = copy.item or {}
        for slot, id in pairs(D.item) do copy.item[tostring(slot)] = tostring(id) end
    end
    return ns.LookCommands(copy)
end
