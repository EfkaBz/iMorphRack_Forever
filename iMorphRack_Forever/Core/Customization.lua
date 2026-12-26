-- iMorph Rack (Forever) : personnalisation (peau, coiffure...) valable dans toutes les langues du client
local _, ns = ...

-- iMorph traduit le nom des options dans la langue du jeu : ".hairstyle 2" est refusé hors client anglais.
-- ".cust <id> <choix>" marche partout, mais l'ID dépend de la race et du genre affichés. On garde donc
-- les noms anglais dans l'addon (presets, look actuel) et on les convertit au moment de l'envoi.

-- anciens noms ou noms voisins, essayés si la race n'a pas l'option demandée
local ALIASES = {
    skin = { "skincolor" },
    hair = { "hairstyle" },
    hairstyle = { "hair" },
    features = { "facialhair", "facefeatures" },
    facialhair = { "beard" },
    beard = { "facialhair" },
    mustache = { "moustache" },
    moustache = { "mustache" },
    horns = { "hornstyle" },
    hornstyle = { "horns" },
    tusks = { "tusk" },
}

local parsed = {} -- [race * 2 + genre] = { list = { {id, clé}, ... }, ids = { clé = id } }
local idToKey, known = {}, {}
for key in pairs(ALIASES) do known[key] = true end
for race, sexes in pairs(ns.CUST_OPTIONS) do
    for sex, text in pairs(sexes) do
        local o = { list = {}, ids = {} }
        for id, key in text:gmatch("(%d+):(%a+)") do
            id = tonumber(id)
            o.list[#o.list + 1] = { id, key }
            o.ids[key] = id
            idToKey[id] = key
            known[key] = true
        end
        parsed[race * 2 + sex] = o
    end
end

-- race affichée : celle envoyée à iMorph, sinon la vraie
function ns.CurrentRace()
    local r = ns.db and ns.CharDB().race
    return r or select(3, UnitRace("player"))
end

-- options de la race et du genre affichés (nil si la race est inconnue)
function ns.CurrentOptions()
    return ns.OptionsFor(ns.CurrentRace(), ns.CurrentGender())
end
function ns.OptionsFor(race, gender) return race and parsed[race * 2 + gender] end

-- choix d'une option : nombre, noms { [i] = "..." }, couleurs { [i] = { {r,v,b}, {r,v,b} ou nil } }
local choices = {}
local function rgb(h)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end
function ns.Choices(id)
    local c = choices[id]
    if c then return c end
    local s = ns.CUST_CHOICES[id] or "0"
    local kind = s:sub(1, 1)
    c = { n = 0 }
    if kind == "n" or kind == "c" then
        c[kind == "n" and "names" or "colors"] = {}
        for v in s:sub(2):gmatch("[^,]+") do
            c.n = c.n + 1
            if kind == "n" then
                local e = ns.CHOICE_NAMES[tonumber(v)]
                c.names[c.n] = e and e[ns.IS_FRENCH and 2 or 1]
            else
                local a, b = v:match("^(%x+)/?(%x*)$")
                c.colors[c.n] = { rgb(a), b ~= "" and rgb(b) or nil }
            end
        end
    else
        c.n = tonumber(s) or 0
    end
    choices[id] = c
    return c
end

-- "Elfe de la nuit, Féminin"
function ns.RaceName(id)
    for _, races in ipairs({ ns.RACES, ns.EXTRA_RACES }) do
        for _, r in ipairs(races) do
            if r.id == id then return ns.L[r.name] end
        end
    end
    return ns.L["Race ID"] .. " " .. tostring(id)
end
function ns.ModelName(race, gender)
    return ns.RaceName(race) .. ", " .. ns.L[gender == 1 and "Female" or "Male"]
end

function ns.IsCustomization(name)
    if known[name] then return true end
    -- noms que l'addon iMorph connaît et que la table n'a pas
    if type(iMorphCustomization) == "function" then
        for _, n in ipairs(iMorphCustomization()) do
            if strtrim(n) == name then known[name] = true return true end
        end
    end
    return false
end

function ns.CustomizationLabel(key)
    local l = ns.CUST_LABELS[key]
    return l and l[ns.IS_FRENCH and 2 or 1] or key
end

local function Find(ids, name)
    if ids[name] then return ids[name], name end
    for _, alias in ipairs(ALIASES[name] or {}) do
        if ids[alias] then return ids[alias], alias end
    end
end

-- ".hairstyle 2" -> ".cust 51 2" (à envoyer), ".hairstyle 2" (à mémoriser)
-- Renvoie nil et le nom de l'option si la race affichée ne l'a pas.
function ns.TranslateCustomization(cmd)
    local name, args = cmd:match("^%.(%S+)%s*(.-)$")
    if not name then return cmd, cmd end
    name = name:lower()
    if name == "cust" or name == "customization" then
        local opt, v = args:match("^(%S+)%s+(%d+)$")
        if not opt then return cmd, cmd end
        if tonumber(opt) then
            local key = idToKey[tonumber(opt)]
            return cmd, key and ("." .. key .. " " .. v) or (".cust " .. opt .. " " .. v)
        end
        name, args = opt:lower():gsub("_", ""), v
    end
    local v = args:match("^%d+$")
    if not v or not ns.IsCustomization(name) then return cmd, cmd end
    local o = ns.CurrentOptions()
    if not o then return cmd, cmd end -- race absente de la table : on laisse iMorph décider
    local id, key = Find(o.ids, name)
    if not id then return nil, name end
    return ".cust " .. id .. " " .. v, "." .. key .. " " .. v
end
