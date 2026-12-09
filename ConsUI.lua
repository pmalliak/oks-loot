-- ConsUI.lua: the Consumables tab of the OKS Loot window (everyone sees it).
local ADDON, ns = ...
local S = ns.Style
local M = ns.Market
local C = ns.Cons

local ROW_H, VISIBLE = 20, 15
local pane

local function TimeText(minutes)
    if not minutes then return "" end
    if minutes >= 60 then
        local h = minutes / 60
        return (h == math.floor(h) and "%d h" or "%.1f h"):format(h)
    end
    if minutes < 1 then return ("%d s"):format(minutes * 60 + 0.5) end
    return ("%d m"):format(minutes)
end

local function PickMenu(row)
    local r = row.r
    if not r or #r.items < 2 then return end
    local my = C.My()
    local function choose(info)
        my.pick[r.key] = info.id
        my.need[r.key] = nil
        ns.RefreshCons()
    end
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(row.pick, function(_, root)
            root:CreateTitle(C.KIND_LABEL[r.kind] .. ": " .. r.label .. " (bring one)")
            for i, info in ipairs(r.items) do
                local price = M.Price(info.id)
                local text = ("%s  |cff888888%s%s|r"):format(info.name,
                    i == 1 and "best" or "", price and ((i == 1 and ", " or "") .. M.ShortMoney(price)) or "")
                root:CreateButton(text, function() choose(info) end)
            end
        end)
    else
        -- No menu API: each click steps to the next lower rank.
        local at = 1
        for i, info in ipairs(r.items) do if info.id == r.item.id then at = i end end
        choose(r.items[at % #r.items + 1])
    end
end

local function Build(p)
    pane = p
    local my = C.My()
    p.roles = {}
    local prev
    for _, role in ipairs(C.ROLES) do
        local b = S.Button(p, C.ROLE_LABEL[role], 48, 20, function()
            C.My().role = role
            p.offset = 0
            ns.RefreshCons()
        end, "Show the consumables for this role.")
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 10, 2) end
        prev = b
        p.roles[role] = b
    end
    local hl = S.Text(p, "GameFontHighlightSmall")
    hl:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    hl:SetText("Hours")
    p.hours = ns.EditBox(p, 34, function(text)
        local n = tonumber(text)
        if not n or n < 0.5 or n > 12 then return false, "Raid length: 0.5 to 12 hours." end
        C.My().hours = n
        ns.RefreshCons()
        return true
    end)
    p.hours:SetPoint("LEFT", hl, "RIGHT", 4, 0)
    p.hours.restore = function() return C.My().hours end
    local pl = S.Text(p, "GameFontHighlightSmall")
    pl:SetPoint("LEFT", p.hours, "RIGHT", 8, 0)
    pl:SetText("Potions/h")
    p.potions = ns.EditBox(p, 28, function(text)
        local n = tonumber(text)
        if not n or n < 0 or n > 30 then return false, "Potions per hour: 0 to 30." end
        C.My().potions = n
        ns.RefreshCons()
        return true
    end)
    p.potions:SetPoint("LEFT", pl, "RIGHT", 4, 0)
    p.potions.restore = function() return C.My().potions end
    local wl = S.Text(p, "GameFontHighlightSmall")
    wl:SetPoint("LEFT", p.potions, "RIGHT", 8, 0)
    wl:SetText("Wipes/h")
    p.wipes = ns.EditBox(p, 26, function(text)
        local n = tonumber(text)
        if not n or n < 0 or n > 10 then return false, "Wipes per hour: 0 to 10." end
        C.My().wph = n
        ns.RefreshCons()
        return true
    end, true)
    p.wipes:SetPoint("LEFT", wl, "RIGHT", 4, 0)
    p.wipes.restore = function() return C.My().wph end
    p.wipes:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Wipes per hour you expect", 1, 1, 1)
        GameTooltip:AddLine("Elixirs and food buffs end when you die, so each wipe costs one more of each. Flasks stay.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    p.wipes:HookScript("OnLeave", GameTooltip_Hide)

    local top = -28
    local function Head(text, x, w, j)
        local t = S.Text(p, "GameFontDisableSmall", j)
        t:SetPoint("TOPLEFT", x, top)
        t:SetWidth(w)
        t:SetText(text)
    end
    Head("Bring", 10, 30)
    Head("For", 44, 100)
    Head("Item (click for other choices)", 148, 190)
    Head("Lasts", 342, 36, "CENTER")
    Head("Need", 380, 36, "CENTER")
    Head("Have", 418, 32, "CENTER")
    Head("Buy", 452, 28, "CENTER")
    Head("Cost", 482, 54, "RIGHT")

    p.rows = {}
    for i = 1, VISIBLE do
        local row = CreateFrame("Frame", nil, p, S.TEMPLATE)
        row:SetSize(524, ROW_H)
        row:SetPoint("TOPLEFT", 10, top - 14 - (i - 1) * (ROW_H + 2))
        S.Flat(row)
        row.on = S.Toggle(row, "", function(_, on)
            if row.r then C.My().on[row.r.key] = on; ns.RefreshCons() end
        end)
        row.on:SetPoint("LEFT", 3, 0)
        row.what = S.Text(row, "GameFontHighlightSmall"); row.what:SetPoint("LEFT", 34, 0); row.what:SetWidth(102)
        row.pick = CreateFrame("Button", nil, row)
        row.pick:SetSize(192, ROW_H)
        row.pick:SetPoint("LEFT", 138, 0)
        row.icon = row.pick:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16); row.icon:SetPoint("LEFT", 0, 0); row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = S.Text(row.pick, "GameFontHighlightSmall"); row.name:SetPoint("LEFT", 20, 0); row.name:SetWidth(170)
        row.pick:SetScript("OnClick", function() PickMenu(row) end)
        row.pick:SetScript("OnEnter", function(self)
            local r = row.r
            if not r then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(r.item.id) else GameTooltip:SetText(r.item.name) end
            if #r.items > 1 then
                GameTooltip:AddLine(("Click: %d other choices that do not stack with this one."):format(#r.items - 1), 0.5, 0.8, 1, true)
            end
            local price, source = M.Price(r.item.id)
            if price then GameTooltip:AddLine(("Price each: %s (%s)"):format(M.Money(price), source or "?"), 0.8, 0.8, 0.8) end
            GameTooltip:Show()
        end)
        row.pick:SetScript("OnLeave", GameTooltip_Hide)
        row.lasts = S.Text(row, "GameFontDisableSmall", "CENTER"); row.lasts:SetPoint("LEFT", 332, 0); row.lasts:SetWidth(36)
        row.need = ns.EditBox(row, 34, function(text)
            if not row.r then return true end
            local n = tonumber(text)
            if text == "" or not n then C.My().need[row.r.key] = nil
            else C.My().need[row.r.key] = math.max(0, math.min(999, math.floor(n))) end
            ns.RefreshCons()
            return true
        end, true)
        row.need:SetPoint("LEFT", 371, 0)
        row.need.restore = function() return row.r and row.r.need or "" end
        row.have = S.Text(row, "GameFontHighlightSmall", "CENTER"); row.have:SetPoint("LEFT", 408, 0); row.have:SetWidth(32)
        row.buy = S.Text(row, "GameFontHighlightSmall", "CENTER"); row.buy:SetPoint("LEFT", 442, 0); row.buy:SetWidth(28)
        row.cost = S.Text(row, "GameFontHighlightSmall", "RIGHT"); row.cost:SetPoint("RIGHT", -4, 0); row.cost:SetWidth(56)
        row:Hide()
        p.rows[i] = row
    end
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d) p.offset = math.max(0, (p.offset or 0) - d * 3); ns.RefreshCons() end)

    p.empty = S.Text(p, "GameFontDisableSmall", "CENTER")
    p.empty:SetPoint("TOP", 0, top - 60)
    p.empty:SetWidth(440)

    p.total = S.Text(p, "GameFontHighlight")
    p.total:SetPoint("BOTTOMLEFT", 12, 38)
    p.total:SetWidth(520)
    p.add = S.Button(p, "Add to buy list", 110, 20, function()
        local n = C.AddToBuyList()
        if n == 0 then ns.Print("Nothing to buy: you have everything that is ticked.")
        else
            ns.Print(("%d consumables are on your buy list. Open the auction house to buy them."):format(n))
            M.ShowBuy()
        end
    end, "Put what is ticked and still missing on your buy list.", true)
    p.add:SetPoint("BOTTOMLEFT", 10, 10)
    p.list = S.Button(p, "Buy list", 70, 20, function() M.ToggleBuy() end, "Show or hide your buy list.")
    p.list:SetPoint("LEFT", p.add, "RIGHT", 6, 0)
    p.check = S.Button(p, "Check prices", 90, 20, function()
        local only = {}
        for _, r in ipairs(C.Rows()) do if r.on then only[r.item.id] = math.max(1, r.buy) end end
        if next(only) == nil then return ns.Print("Tick something first.") end
        M.CheckPrices(only)
    end, "At the auction house: look up today's price of everything ticked.")
    p.check:SetPoint("LEFT", p.list, "RIGHT", 6, 0)
    p.src = S.Text(p, "GameFontDisableSmall", "RIGHT")
    p.src:SetPoint("BOTTOMRIGHT", -12, 14)
    p.src:SetText("Prices: own check, Auctionator, TSM, Naowh")

    p:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    p:RegisterEvent("BAG_UPDATE_DELAYED")
    local queued
    p:SetScript("OnEvent", function()
        if queued or not p:IsVisible() then return end
        queued = true
        C_Timer.After(0.5, function() queued = false; ns.RefreshCons() end)
    end)
    M.OnChange(function() if p:IsVisible() then ns.RefreshCons() end end)
end
ns.BuildConsPane = Build

function ns.RefreshCons()
    local p = pane
    if not p or not p:IsShown() then return end
    local my = C.My()
    for role, b in pairs(p.roles) do
        S.Edge(b, role == my.role and S.ACCENT or S.EDGE)
        b.text:SetTextColor(role == my.role and 1 or 0.7, role == my.role and 1 or 0.7, role == my.role and 1 or 0.7)
    end
    if not p.hours:HasFocus() then p.hours:SetText(my.hours) end
    if not p.potions:HasFocus() then p.potions:SetText(my.potions) end
    if not p.wipes:HasFocus() then p.wipes:SetText(my.wph) end
    local rows = C.Rows()
    p.offset = math.max(0, math.min(p.offset or 0, #rows - VISIBLE))
    local lastKind
    for i = 1, VISIBLE do
        local row, r = p.rows[i], rows[i + p.offset]
        row.r = r
        if r then
            local prevRow = rows[i + p.offset - 1]
            local kind = (not prevRow or prevRow.kind ~= r.kind) and (C.KIND_LABEL[r.kind] .. ": ") or "   "
            row.what:SetText(kind .. r.label)
            row.on:SetChecked(r.on)
            row.icon:SetTexture(r.item.icon)
            row.name:SetText(r.item.name .. (#r.items > 1 and (" |cff888888(%d)|r"):format(#r.items) or ""))
            row.lasts:SetText(TimeText(r.minutes))
            if not row.need:HasFocus() then row.need:SetText(r.need) end
            row.have:SetText(r.have > 0 and r.have or "|cff5555550|r")
            row.buy:SetText(r.buy > 0 and ("|cffffd100%d|r"):format(r.buy) or "|cff55ff55ok|r")
            row.cost:SetText(r.buy > 0 and M.ShortMoney(r.cost) or "")
            local a = r.on and 1 or 0.45
            row.what:SetAlpha(a); row.pick:SetAlpha(a); row.lasts:SetAlpha(a); row.have:SetAlpha(a)
            row.buy:SetAlpha(a); row.cost:SetAlpha(a)
            row:Show()
        else
            row:Hide()
        end
    end
    if #rows == 0 then
        p.empty:SetText(C.pending and "Loading item data..." or "No consumables found for this role at your level.")
    end
    p.empty:SetShown(#rows == 0)
    local want, total, unknown = C.Shopping(rows)
    local n = 0
    for _ in pairs(want) do n = n + 1 end
    if n == 0 then
        p.total:SetText("|cff55ff55You have everything that is ticked.|r")
    else
        p.total:SetText(("To buy: %d items, %s%s"):format(n, M.Money(total), unknown and " |cff888888(some prices unknown)|r" or ""))
    end
    if C.pending and not p.retry then
        p.retry = true
        C_Timer.After(1, function() p.retry = false; ns.RefreshCons() end)
    end
end
