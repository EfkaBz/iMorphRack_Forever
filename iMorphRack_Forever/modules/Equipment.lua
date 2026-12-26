-- iMorph Rack (Forever) : onglet Équipement (objets et ensembles, essayés sur le personnage en 3D)
local _, ns = ...
local L, UI, S = ns.L, ns.UI, ns.Skin
local C = S.C

local NAME_EN, NAME_FR = 7, 8
local ONE_HAND = { [200] = true, [204] = true, [207] = true, [213] = true, [215] = true }

local function ItemName(it) return it[ns.IS_FRENCH and NAME_FR or NAME_EN] end
local function CategoryName(cat)
    for _, c in ipairs(ns.CATEGORIES) do if c.id == cat then return L[c.name] end end
    return L["Other"]
end
local function QualityHex(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    return c and c.hex or "|cffffffff"
end

local byID
local function ItemByID(id)
    if not byID then
        byID = {}
        for _, it in ipairs(ns.ITEMS) do byID[it[1]] = it end
    end
    return byID[id]
end

-- objets de test de Blizzard : montrés seulement si on les cherche
local JUNK = { "^%[PH%]", "^%(", "^OLD", "^Old%u", "%f[%a]Test%f[%A]", "%f[%a]TEST%f[%A]", "^Deprecated", "^Monster %-", "%f[%a]DNT%f[%A]" }
local junk = {}
local function IsJunk(it)
    local v = junk[it[1]]
    if v == nil then
        v = false
        for _, pat in ipairs(JUNK) do if it[NAME_EN]:find(pat) then v = true break end end
        junk[it[1]] = v
    end
    return v
end

local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

local function BuildItems(p, h)
    local slotV, catV, qualV = 0, 0, -1
    local sortKey, sortDesc = "ilvl", true
    local Filter, list
    local ready = false

    local search = UI.EditBox(p, 150, L["Search name or ID"], 24)
    search:SetPoint("TOPLEFT")
    local slotDrop = S.Dropdown(p, 146, 170, function()
        local t = { { 0, L["All slots"] } }
        for _, s in ipairs(ns.SLOTS) do t[#t + 1] = { s.id, L[s.name] } end
        return t
    end, function() return slotV end, function(v)
        slotV = v
        ns.selectedSlot = v > 0 and v or nil
        Filter()
        ns.Stage.UpdateLabels()
    end, { maxRows = 16 })
    slotDrop:SetPoint("LEFT", search, "RIGHT", 8, 0)
    local catDrop = S.Dropdown(p, 138, 190, function()
        local t = { { 0, L["All categories"] } }
        for _, c in ipairs(ns.CATEGORIES) do t[#t + 1] = { c.id, L[c.name] } end
        t[#t + 1] = { -1, L["Other"] }
        return t
    end, function() return catV end, function(v) catV = v; Filter() end, { maxRows = 16 })
    catDrop:SetPoint("LEFT", slotDrop, "RIGHT", 6, 0)
    local qualDrop = S.Dropdown(p, 130, 160, function()
        local t = { { -1, L["All qualities"] } }
        for q = 0, 6 do t[#t + 1] = { q, QualityHex(q) .. (_G["ITEM_QUALITY" .. q .. "_DESC"] or q) .. "|r" } end
        return t
    end, function() return qualV end, function(v) qualV = v; Filter() end)
    qualDrop:SetPoint("LEFT", catDrop, "RIGHT", 6, 0)

    -- ligne 2 : niveau requis, nombre, masquer l'emplacement
    local lvl = UI.Label(p, L["Required level"], 12, "muted")
    lvl:SetPoint("TOPLEFT", 0, -38)
    local minLvl = UI.EditBox(p, 34)
    minLvl:SetPoint("LEFT", lvl, "RIGHT", 10, 0)
    UI.Label(p, "-", 12, "muted"):SetPoint("LEFT", minLvl, "RIGHT", 5, 0)
    local maxLvl = UI.EditBox(p, 34)
    maxLvl:SetPoint("LEFT", minLvl, "RIGHT", 15, 0)
    for _, e in ipairs({ minLvl, maxLvl }) do
        e:SetNumeric(true)
        e:SetMaxLetters(2)
        e:HookScript("OnTextChanged", function() if ready then Filter() end end)
        e:SetScript("OnEnterPressed", e.ClearFocus)
    end
    local count = UI.Label(p, "", 12, "accent")
    count:SetPoint("LEFT", maxLvl, "RIGHT", 16, 0)
    local restore = UI.Button(p, L["My item"], 104, 22, function()
        if slotV > 0 then ns.ClearSlot(slotV) end
    end)
    restore:SetPoint("TOPRIGHT", 0, -34)
    UI.Tooltip(restore, L["My item"], L["Back to the item you are really wearing in this slot."])
    local hide = UI.Button(p, L["Hide slot"], 104, 22, function()
        if slotV > 0 then ns.DraftItem(slotV, 0) end
    end)
    hide:SetPoint("RIGHT", restore, "LEFT", -6, 0)
    UI.Tooltip(hide, L["Hide slot"], L["Shows nothing in this slot."])

    local rowW = UI.PAGE_W - 24
    -- { clé, libellé, x, largeur }
    local COLS = {
        { "name", L["Name"],     34,         rowW - 34 - 272 },
        { "cat",  L["Category"], rowW - 268, 116 },
        { "req",  L["Level"],    rowW - 150, 44 },
        { "ilvl", L["iLvl"],     rowW - 104, 56 },
        { "id",   "ID",          rowW - 46,  50 },
    }
    local function Target(it)
        if it[2] == 16 and slotV == 17 then return 17 end
        return it[2]
    end
    list = UI.List(p, UI.PAGE_W, h - 64, 26, function(r)
        r:RegisterForClicks("LeftButtonUp")
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(22, 22)
        r.icon:SetPoint("LEFT", 5, 0)
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        r.cols = {}
        for i, c in ipairs(COLS) do
            local fs = S.Text(r, i == 1 and 12 or 11, i == 1 and "text" or "muted")
            fs:SetPoint("LEFT", c[3], 0)
            fs:SetWidth(c[4] - 4)
            fs:SetWordWrap(false)
            r.cols[i] = fs
        end
        r:SetScript("OnClick", function(self)
            local it = self.item
            if IsModifiedClick("CHATLINK") then
                local _, link = (C_Item and C_Item.GetItemInfo or GetItemInfo)(it[1])
                local insert = ChatFrameUtil and ChatFrameUtil.InsertLink or ChatEdit_InsertLink
                if link and insert then insert(link) end
                return
            end
            ns.DraftItem(Target(it), it[1])
        end)
        -- double-clic : essayer et appliquer
        r:SetScript("OnDoubleClick", function(self)
            ns.DraftItem(Target(self.item), self.item[1])
            if ns.HasDraft() then ns.CommitDraft() end
        end)
        r:HookScript("OnEnter", function(self)
            if not self.item then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.item[1])
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Click: try it on"], 0.4, 1, 0.4)
            GameTooltip:AddLine(L["Double-click: apply"], 0.4, 1, 0.4)
            GameTooltip:Show()
        end)
        r:HookScript("OnLeave", GameTooltip_Hide)
    end, function(r, it)
        r.cols[1]:SetText(QualityHex(it[3]) .. ItemName(it) .. "|r")
        r.cols[2]:SetText(CategoryName(it[6]))
        r.cols[3]:SetText(it[5] > 0 and it[5] or "-")
        r.cols[4]:SetText(it[4])
        r.cols[5]:SetText(it[1])
        r.icon:SetTexture(getIcon and getIcon(it[1]))
        r.sel:SetShown(list.worn ~= nil and list.worn[Target(it)] == it[1])
    end, 30)
    list:SetPoint("TOPLEFT", 0, -64)
    list.empty:SetText(L["No item matches these filters."])

    -- en-têtes cliquables pour trier
    local head = CreateFrame("Frame", nil, list)
    head:SetPoint("TOPLEFT", 8, -5)
    head:SetSize(rowW, 22)
    local line = head:CreateTexture(nil, "BORDER")
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
    S.Gradient(line, { C.ring[1], C.ring[2], C.ring[3], 0.6 }, { C.ring[1], C.ring[2], C.ring[3], 0.05 }, true)
    local heads = {}
    for i, c in ipairs(COLS) do
        local b = CreateFrame("Button", nil, head)
        b:SetPoint("TOPLEFT", c[3], 0)
        b:SetSize(c[4], 22)
        b.text = S.Text(b, 11, "gold")
        b.text:SetPoint("LEFT")
        b.text:SetText(c[2])
        S.FitText(b.text, c[4] - 4, 11)
        b.arrow = S.Chevron(b, C.accent)
        b.arrow:SetPoint("LEFT", b.text, "RIGHT", 2, 0)
        b:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
        b:SetScript("OnLeave", function(self) self.text:SetTextColor(S.Color(C.gold)) end)
        b:SetScript("OnClick", function()
            if sortKey == c[1] then sortDesc = not sortDesc
            else sortKey, sortDesc = c[1], c[1] == "req" or c[1] == "ilvl" end
            Filter()
        end)
        b.key = c[1]
        heads[i] = b
    end

    local FIELD = { cat = 6, req = 5, ilvl = 4, id = 1 }
    local known = {}
    for _, c in ipairs(ns.CATEGORIES) do known[c.id] = true end

    Filter = function()
        local results = {}
        local text = strtrim(search:GetText()):lower()
        local num = tonumber(text)
        local lo, hi = tonumber(minLvl:GetText()) or 0, tonumber(maxLvl:GetText()) or 999
        for _, it in ipairs(ns.ITEMS) do
            if (slotV == 0 or it[2] == slotV or (slotV == 17 and it[2] == 16 and ONE_HAND[it[6]]))
                and (catV == 0 or it[6] == catV or (catV == -1 and not known[it[6]]))
                and (qualV == -1 or it[3] == qualV)
                and it[5] >= lo and it[5] <= hi
                and ((text == "" and not IsJunk(it)) or (text ~= "" and ((num and tostring(it[1]):find(text, 1, true))
                    or it[NAME_EN]:lower():find(text, 1, true) or it[NAME_FR]:lower():find(text, 1, true)))) then
                results[#results + 1] = it
            end
        end
        local field = FIELD[sortKey] or (ns.IS_FRENCH and NAME_FR or NAME_EN)
        table.sort(results, function(a, b)
            local va, vb = a[field], b[field]
            if va == vb then return a[1] < b[1] end
            if sortDesc then return va > vb end
            return va < vb
        end)
        count:SetText(format(L["%d items"], #results))
        for _, b in ipairs(heads) do
            b.arrow:SetShown(b.key == sortKey)
            if b.key == sortKey then b.arrow:Flip(not sortDesc) end
        end
        hide:SetEnabled(slotV > 0)
        restore:SetEnabled(slotV > 0)
        list.worn = ns.Effective().item
        list:SetData(results)
    end
    search:HookScript("OnTextChanged", function() if ready then Filter() end end)
    -- Entrée avec un numéro : essaie cet ID, même absent de la liste
    search:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        local id = tonumber(strtrim(self:GetText()))
        local it = id and ItemByID(id)
        if it then ns.DraftItem(Target(it), id)
        elseif id and slotV > 0 then ns.DraftItem(slotV, id) end
    end)

    ns.OnSlotSelected = function(slot)
        slotV = slot
        slotDrop.Refresh()
        if ns.EquipmentMode then ns.EquipmentMode("items") end
        Filter()
    end
    ns.OnLook(function()
        if p:IsVisible() then list.worn = ns.Effective().item; list:Update() end
    end)
    p:HookScript("OnShow", function() list.worn = ns.Effective().item; list:Update() end)

    ready = true
    slotV = ns.selectedSlot or 0
    slotDrop.Refresh()
    Filter()
end

local function BuildSets(p, h)
    local idx = ns.IS_FRENCH and 2 or 1
    local search = UI.EditBox(p, 260, L["Search a set"], 24)
    search:SetPoint("TOPLEFT")
    local count = UI.Label(p, "", 12, "accent")
    count:SetPoint("LEFT", search, "RIGHT", 14, 0)

    local function Wear(set)
        local used = {}
        for i = 3, #set do
            local it = ItemByID(set[i])
            if it and not used[it[2]] then
                used[it[2]] = true
                ns.DraftItem(it[2], it[1], true)
            end
        end
        ns.selectedSet = set
        ns.NotifyLook()
        if ns.db.instant and ns.IsInjected() and ns.HasDraft() then ns.CommitDraft() end
    end
    local list = UI.List(p, UI.PAGE_W, h - 34, 30, function(r)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(24, 24)
        r.icon:SetPoint("LEFT", 5, 0)
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        r.name = S.Text(r, 13, "text")
        r.name:SetPoint("LEFT", 38, 0)
        r.name:SetWidth(UI.PAGE_W - 170)
        r.name:SetWordWrap(false)
        r.count = S.Text(r, 11, "muted")
        r.count:SetPoint("RIGHT", -8, 0)
        r:SetScript("OnClick", function(self) Wear(self.item) end)
        r:HookScript("OnEnter", function(self)
            local set = self.item
            if not set then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(set[idx])
            for i = 3, #set do
                local it = ItemByID(set[i])
                if it then GameTooltip:AddLine(QualityHex(it[3]) .. ItemName(it) .. "|r") end
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Click: try it on"], 0.4, 1, 0.4)
            GameTooltip:Show()
        end)
        r:HookScript("OnLeave", GameTooltip_Hide)
    end, function(r, set)
        local it = ItemByID(set[3])
        r.name:SetText((it and QualityHex(it[3]) or "") .. set[idx] .. "|r")
        r.count:SetText(format(L["%d items"], #set - 2))
        r.icon:SetTexture(getIcon and getIcon(set[3]))
        r.sel:SetShown(ns.selectedSet == set and ns.HasDraft())
    end)
    list:SetPoint("TOPLEFT", 0, -34)
    list.empty:SetText(L["No item matches these filters."])
    local function Filter()
        local text = strtrim(search:GetText()):lower()
        local t = {}
        for _, set in ipairs(ns.ITEMSETS) do
            if text == "" or set[1]:lower():find(text, 1, true) or set[2]:lower():find(text, 1, true) then t[#t + 1] = set end
        end
        table.sort(t, function(a, b)
            if a[idx] == b[idx] then return a[3] < b[3] end
            return a[idx] < b[idx]
        end)
        count:SetText(format(L["%d sets"], #t))
        list:SetData(t)
    end
    search:HookScript("OnTextChanged", Filter)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    ns.OnLook(function() if p:IsVisible() then list:Update() end end)
    Filter()
end

local function BuildEquipmentPage(p)
    local pages = {}
    local top = 34
    local build = { items = BuildItems, sets = BuildSets }
    local function Show(key)
        for _, s in pairs(pages) do s:Hide() end
        local s = pages[key]
        if not s then
            s = CreateFrame("Frame", nil, p)
            s:SetPoint("TOPLEFT", 0, -top)
            s:SetSize(UI.PAGE_W, UI.PAGE_H - top)
            pages[key] = s
            build[key](s, UI.PAGE_H - top)
        end
        s:Show()
    end
    local seg = UI.Segment(p, { { "items", L["Items"] }, { "sets", L["Item sets"] } }, 260, 24, Show)
    seg:SetPoint("TOPLEFT")
    local tip = UI.Label(p, L["Click an item to try it on."], 11, "muted")
    tip:SetPoint("LEFT", seg, "RIGHT", 14, 0)
    ns.EquipmentMode = function(key)
        if seg.value ~= key then seg:Select(key); Show(key) end
    end
    Show("items")
end

ns.RegisterPage({ key = "items", label = "Equipment", icon = "INV_Chest_Plate06", build = BuildEquipmentPage })
