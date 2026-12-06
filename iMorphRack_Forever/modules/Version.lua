-- iMorph Rack (Forever) : alerte de nouvelle version
-- Les addons n'ont pas accès à internet : la version est comparée à celle des autres joueurs qui ont
-- l'addon. "V:<version>" part à la guilde à la connexion et au groupe / raid quand il change. Une version
-- plus récente entendue affiche une ligne dans le chat, puis un rappel à chaque connexion jusqu'à la mise
-- à jour. Un joueur en retard reçoit notre version (chuchotement d'addon, une fois).
local ADDON, ns = ...
local L = ns.L

local PREFIX = "iMorphRackFEV"
local CHAT = "|cff4fd2ffiMorph Rack|r : "
local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
local VERSION = getMeta(ADDON, "Version") or "?"

local function numbers(v)
    local t = {}
    for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
    return t
end

-- vrai si la version a est plus récente que b
function ns.IsNewerVersion(a, b)
    local x, y = numbers(a), numbers(b)
    if #x == 0 or #y == 0 then return false end
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p > q end
    end
    return false
end

local function enabled() return ns.db and not ns.db.noVersionCheck end

local warned = false
local function warn(v)
    if warned then return end
    warned = true
    print(CHAT .. format(L["a new version is available on CurseForge (v%s, you have v%s)."], v, VERSION))
end

local lastSent, replied = {}, {}
local function sendVersion(channel, target)
    if not (enabled() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    local key, now = channel .. (target or ""), GetTime()
    if lastSent[key] and now - lastSent[key] < 10 then return end
    lastSent[key] = now
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, "V:" .. VERSION, channel, target)
end

local function broadcast()
    if IsInGuild() then sendVersion("GUILD") end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then sendVersion("INSTANCE_CHAT")
    elseif IsInRaid() then sendVersion("RAID")
    elseif IsInGroup() then sendVersion("PARTY") end
end

-- version entendue d'un autre joueur (sender : tel que donné par l'événement, pour lui répondre)
local function onPeerVersion(v, sender)
    if not enabled() or not v or v == "" or v == "?" then return end
    if ns.IsNewerVersion(v, VERSION) then
        if not ns.db.newestVersion or ns.IsNewerVersion(v, ns.db.newestVersion) then
            ns.db.newestVersion = v
        end
        warn(v)
    elseif sender and ns.IsNewerVersion(VERSION, v) and not replied[sender] then
        replied[sender] = true
        C_Timer.After(1 + math.random() * 4, function() sendVersion("WHISPER", sender) end)
    end
end

-- /imr version [on|off]
function ns.VersionCommand(arg)
    if arg == "on" or arg == "off" then
        ns.db.noVersionCheck = arg == "off" or nil
        if arg == "on" then broadcast() end
    end
    print(CHAT .. format(L["version %s - new version alert: %s"], VERSION,
        enabled() and L["|cff00ff00on|r"] or L["|cffff5555off|r"]))
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event, prefix, msg, _, sender)
    if event == "PLAYER_LOGIN" then
        -- mis à jour depuis la dernière alerte : on l'oublie ; sinon, rappel
        local newest = ns.db.newestVersion
        if newest and not ns.IsNewerVersion(newest, VERSION) then
            ns.db.newestVersion = nil
        elseif newest and enabled() then
            C_Timer.After(8, function() warn(newest) end)
        end
        if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return end
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        self:RegisterEvent("CHAT_MSG_ADDON")
        self:RegisterEvent("GROUP_ROSTER_UPDATE")
        C_Timer.After(10, broadcast) -- la liste de guilde n'est pas prête dès la connexion
    elseif event == "GROUP_ROSTER_UPDATE" then
        C_Timer.After(2, broadcast)
    elseif prefix == PREFIX and sender then
        local v = msg:match("^V:(.+)$")
        if v and sender:gsub("%-.*$", "") ~= UnitName("player") then onPeerVersion(v, sender) end
    end
end)
