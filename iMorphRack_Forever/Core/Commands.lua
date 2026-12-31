-- iMorph Rack (Forever) : envoi des commandes à iMorph et détection de l'injection
local _, ns = ...

-- Mots-clés refusés : tout ce qui touche au gameplay (drapeaux, collisions, vitesse, etc.)
ns.BLOCKED = { "flag", "speed", "fly", "tele", "nameplate", "collision", "wallclimb", "gravity" }

function ns.IsAllowed(cmd)
    -- le texte d'un titre personnalisé est libre ("the_Butterfly" contient "fly")
    local l = cmd:lower():gsub("%.customtitle%s[^;\n]*", "")
    for _, word in ipairs(ns.BLOCKED) do
        if l:find(word, 1, true) then return false, word end
    end
    return true
end

-- Détection de l'injection d'iMorph.exe : à l'injection il écrit "iMorph: x.y.z loaded." dans le chat.
-- L'injection dure jusqu'à la fermeture du jeu : on retient l'heure de démarrage du processus
-- (time() - debugprofilestop()), identique après un /reload ou un changement de perso, différente au relancement.
local function ProcessStart()
    return time() - math.floor(debugprofilestop() / 1000)
end

function ns.IsInjected()
    local s = ns.db and ns.db.injectedProcess
    return s ~= nil and math.abs(s - ProcessStart()) <= 5
end

local function WatchChat(_, text)
    -- certains messages (combat, instances) sont des "valeurs secrètes" illisibles pour les addons
    if issecretvalue and issecretvalue(text) then return end
    if ns.db and type(text) == "string" and text:find("iMorph") and text:find("loaded") then
        local wasInjected = ns.IsInjected()
        ns.db.injectedProcess = ProcessStart()
        -- injection neuve : aucun morph actif, la race et le genre affichés sont les vrais
        if not wasInjected then ns.ClearModel() end
        -- iMorph vient d'être injecté : on applique ce qui attendait (réapplication auto)
        if not wasInjected and ns.OnInjected then C_Timer.After(1, ns.OnInjected) end
    end
end
for i = 1, NUM_CHAT_WINDOWS or 10 do
    local cf = _G["ChatFrame" .. i]
    if cf then hooksecurefunc(cf, "AddMessage", WatchChat) end
end

local sending = false -- vrai pendant nos propres envois

local function SendOne(cmd)
    cmd = strtrim(cmd)
    if cmd == "" then return end
    local ok, word = ns.IsAllowed(cmd)
    if not ok then
        print("|cffff5555iMorph Rack|r : " .. ns.L["Command refused"] .. " (" .. word .. ") : " .. cmd)
        return
    end
    -- ".gender" d'iMorph n'a pas d'argument : il bascule. On garde ".gender 0/1" (valeur absolue)
    -- et on n'envoie la bascule que si le genre affiché n'est pas déjà le bon.
    local track
    cmd, track = ns.TranslateCustomization(cmd)
    if not cmd then
        print("|cff4fd2ffiMorph Rack|r : " .. format(ns.L["\"%s\" does not exist for the displayed race."],
            ns.CustomizationLabel(track)))
        return
    end
    local g = cmd:lower():match("^%.gender%s*(%d?)$")
    if g then
        local now = ns.CurrentGender()
        local want = g ~= "" and math.min(tonumber(g), 1) or 1 - now
        track = ".gender " .. want
        if want == now then
            if ns.Track then ns.Track(track) end
            return
        end
        cmd = ".gender"
        ns.SetGender(want)
    end
    -- l'addon "iMorph" expose son gestionnaire : on l'appelle directement, sans passer par la barre de chat
    sending = true
    if iMorphChatHandler then
        iMorphChatHandler(cmd)
    else
        local eb = DEFAULT_CHAT_FRAME.editBox or ChatFrame1EditBox
        eb:SetText(cmd)
        -- le client 1.60.1 n'a plus les fonctions ChatEdit_* : l'envoi est une méthode du champ de chat
        if ChatEdit_SendText then ChatEdit_SendText(eb, 0) else eb:SendText(0) end
        eb:SetText("")
        if ChatEdit_DeactivateChat then ChatEdit_DeactivateChat(eb)
        elseif ChatFrameUtil and ChatFrameUtil.DeactivateChat then ChatFrameUtil.DeactivateChat(eb) end
    end
    sending = false
    if ns.Track then ns.Track(track) end
end

-- Commandes tapées dans le chat ou lancées par une macro : on suit la race et le genre affichés,
-- sinon les options de personnalisation viseraient la mauvaise race.
local function WatchTyped(msg)
    if sending or not ns.db or type(msg) ~= "string" then return end
    local name, args = msg:lower():match("^%.(%a+)%s*(.-)%s*$")
    if name == "race" then ns.StartLook(); ns.SetRace(args:match("^%d+"))
    elseif name == "gender" then ns.StartLook(); ns.SetGender(1 - ns.CurrentGender())
    elseif name == "reset" then ns.ClearModel() end
    ns.OnLookChanged()
end
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function()
    if iMorphChatHandler then hooksecurefunc("iMorphChatHandler", WatchTyped) end
end)

-- Exécute une ou plusieurs commandes séparées par ";" ou retour à la ligne
function ns.Run(text)
    -- ".item 16 1 .item 17 2" sans ; : on coupe aussi avant chaque nouvelle commande
    text = text:gsub("\n", ";"):gsub("%s+(%.%a)", ";%1")
    for part in (text .. ";"):gmatch("([^;]*);") do
        SendOne(part)
    end
end
