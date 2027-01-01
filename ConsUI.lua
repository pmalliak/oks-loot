-- ConsUI.lua: the Consumables tab of the OKS Raid window (everyone sees it).
local ADDON, ns = ...
local S = ns.Style
local M = ns.Market
local C = ns.Cons

local ROW_H, VISIBLE, ALTS = 20, 21, 5   -- 21 rows fill the window down to the "To buy" line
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

-- The small window for a row of your own, or one more item on a row.
local dlg
local function ShowDialog(mode, r)
    local p = pane
    if not dlg then
        dlg = CreateFrame("Frame", nil, p, S.TEMPLATE)
        dlg:SetSize(330, 196)
        dlg:SetPoint("CENTER", 0, 20)
        dlg:SetFrameStrata("DIALOG")
        dlg:EnableMouse(true)
        S.Flat(dlg); S.Fill(dlg, S.BG); S.Shadow(dlg)
        dlg.title = S.Text(dlg, "GameFontNormal"); dlg.title:SetPoint("TOPLEFT", 12, -10); dlg.title:SetWidth(300)
        local function Label(text, y)
            local t = S.Text(dlg, "GameFontHighlightSmall"); t:SetPoint("TOPLEFT", 12, y); t:SetText(text)
            return t
        end
        local function keep() return true end
        dlg.catLabel = Label("Category", -38)
        dlg.cat = S.Button(dlg, "", 206, 20, function(self)
            local function set(kind, cat, text) dlg.kind, dlg.catName = kind, cat; self:SetText(text); dlg.newCat:SetText("") end
            if MenuUtil and MenuUtil.CreateContextMenu then
                S.Menu(self, function(_, root)
                    root:CreateTitle("Category")
                    for _, k in ipairs(C.USER_KINDS) do root:CreateButton(k[2], function() set(k[1], nil, k[2]) end) end
                    local own = C.Categories()
                    if #own > 0 then root:CreateDivider(); root:CreateTitle("Your own") end
                    for _, name in ipairs(own) do root:CreateButton(name, function() set(nil, name, name) end) end
                end)
            else
                -- No menu API: each click steps to the next kind.
                local at = 0
                for i, k in ipairs(C.USER_KINDS) do if k[1] == dlg.kind then at = i end end
                local k = C.USER_KINDS[at % #C.USER_KINDS + 1]
                set(k[1], nil, k[2])
            end
        end, "Where the row goes: one of the list's categories, or one of your own.")
        dlg.cat:SetPoint("TOPLEFT", 108, -34)
        dlg.newLabel = Label("or a new one", -62)
        dlg.newCat = ns.EditBox(dlg, 200, keep); dlg.newCat:SetPoint("TOPLEFT", 112, -60)
        dlg.forLabel = Label("For (short name)", -86)
        dlg.label = ns.EditBox(dlg, 200, keep); dlg.label:SetPoint("TOPLEFT", 112, -84)
        Label("Item", -110)
        dlg.item = ns.EditBox(dlg, 200, keep); dlg.item:SetPoint("TOPLEFT", 112, -108)
        -- Drop an item from your bags on the box.
        local function Drop(self)
            if not GetCursorInfo then return end
            local kind, id, link = GetCursorInfo()
            if kind == "item" then
                self:SetText(link or tostring(id))
                if ClearCursor then ClearCursor() end
            end
        end
        dlg.item:SetScript("OnReceiveDrag", Drop)
        dlg.item:HookScript("OnMouseDown", Drop)
        local hint = S.Text(dlg, "GameFontDisableSmall"); hint:SetPoint("TOPLEFT", 12, -132); hint:SetWidth(306)
        if hint.SetWordWrap then hint:SetWordWrap(true) end
        hint:SetText("Click the Item box, then shift-click an item in your bags, or drag it onto the box. An item ID works too.")
        local ok = S.Button(dlg, "Add", 80, 20, function()
            local item = C.ItemFromText(dlg.item:GetText())
            local done, err
            if dlg.mode == "alt" then
                done, err = C.AddAlt(dlg.key, item)
            else
                local new = ns.Clean(dlg.newCat:GetText() or "")
                local kind, cat = dlg.kind, dlg.catName
                if new ~= "" then kind, cat = nil, new end
                done, err = C.AddRow(dlg.label:GetText(), kind, cat, item)
            end
            if not done then return ns.Print(err or "That did not work.") end
            dlg:Hide()
            ns.RefreshCons()
        end, nil, true)
        ok:SetPoint("BOTTOMRIGHT", -12, 10)
        local cancel = S.Button(dlg, "Cancel", 70, 20, function() dlg:Hide() end)
        cancel:SetPoint("RIGHT", ok, "LEFT", -6, 0)
        -- A shift-click on an item goes into the Item box while it has the cursor.
        local function Insert(link)
            if dlg:IsShown() and dlg.item:HasFocus() and type(link) == "string" then dlg.item:SetText(link) end
        end
        if hooksecurefunc then
            if ChatFrameUtil and ChatFrameUtil.InsertLink then pcall(hooksecurefunc, ChatFrameUtil, "InsertLink", Insert) end
            if ChatEdit_InsertLink then pcall(hooksecurefunc, "ChatEdit_InsertLink", Insert) end
        end
    end
    dlg.mode, dlg.key = mode, r and r.key
    local row = mode ~= "alt"
    for _, w in ipairs({ dlg.catLabel, dlg.cat, dlg.newLabel, dlg.newCat, dlg.forLabel, dlg.label }) do w:SetShown(row) end
    dlg.title:SetText(row and "Add a row of your own" or ("One more item for: " .. (r and r.label or "")))
    if row and not dlg.kind and not dlg.catName then
        dlg.kind = C.USER_KINDS[2][1]
        dlg.cat:SetText(C.USER_KINDS[2][2])
    end
    dlg.newCat:SetText(""); dlg.label:SetText(""); dlg.item:SetText("")
    dlg:Show()
    if dlg.Raise then dlg:Raise() end
end
ns.ConsDialog = ShowDialog

local function PickMenu(row)
    local r = row.r
    if not r then return end
    local my = C.My()
    local function choose(info)
        my.pick[r.key] = info.id
        my.need[r.key] = nil
        ns.RefreshCons()
    end
    if MenuUtil and MenuUtil.CreateContextMenu then
        S.Menu(row.pick, function(_, root)
            root:CreateTitle(r.label .. (#r.items > 1 and " (bring one)" or ""))
            for i, info in ipairs(r.items) do
                local price = M.Price(info.id)
                local text = ("%s  |cff888888%s%s|r"):format(info.name,
                    i == 1 and "best" or "", price and ((i == 1 and ", " or "") .. M.ShortMoney(price)) or "")
                root:CreateButton(text, function() choose(info) end)
            end
            -- Your own changes to this row.
            root:CreateDivider()
            root:CreateButton("Add another item to this row...", function() ShowDialog("alt", r) end)
            local mine = r.custom and r.custom.items or r.extra or {}
            for _, id in ipairs(mine) do
                if not (r.custom and #mine == 1) then
                    root:CreateButton("Remove: " .. (M.ItemName(id) or ("item " .. id)), function()
                        C.RemoveAlt(r.key, id); ns.RefreshCons()
                    end)
                end
            end
            if r.custom then
                root:CreateButton("|cffff6060Remove this row|r", function() C.RemoveRow(r.custom.id); ns.RefreshCons() end)
            end
        end)
    elseif #r.items > 1 then
        -- No menu API: each click steps to the next lower rank.
        local at = 1
        for i, info in ipairs(r.items) do if info.id == r.item.id then at = i end end
        choose(r.items[at % #r.items + 1])
    end
end

local function Build(p)
    pane = p
    local my = C.My()
    p.specs = {}
    local prev
    for i = 1, 4 do
        local b = S.Button(p, "", 78, 20, function(self)
            if not self.spec then return end
            C.My().spec = self.spec
            p.offset = 0
            ns.RefreshCons()
        end, "Show what this spec brings to a raid.")
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 10, 2) end
        prev = b
        p.specs[i] = b
    end
    local hl = S.Text(p, "GameFontHighlightSmall")
    hl:SetPoint("TOPLEFT", 346, -2)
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
    local wl = S.Text(p, "GameFontHighlightSmall")
    wl:SetPoint("LEFT", p.hours, "RIGHT", 8, 0)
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
        GameTooltip:AddLine("Elixirs and food buffs end when you die, so each wipe costs one more of each. Flasks stay. Potions are counted one per pull.", nil, nil, nil, true)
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
    Head("For", 44, 96)
    Head("Item", 140, 180)
    Head("Or instead (click)", 326, 100)
    Head("Need", 422, 36, "CENTER")
    Head("Have", 458, 38, "CENTER")
    Head("Buy", 494, 28, "CENTER")
    Head("Cost", 538, 70, "RIGHT")

    p.rows = {}
    for i = 1, VISIBLE do
        local row = CreateFrame("Frame", nil, p, S.TEMPLATE)
        row:SetSize(600, ROW_H)
        row:SetPoint("TOPLEFT", 10, top - 14 - (i - 1) * (ROW_H + 2))
        S.Flat(row)
        row.on = S.Toggle(row, "", function(_, on)
            if row.r then C.My().on[row.r.key] = on; ns.RefreshCons() end
        end)
        row.on:SetPoint("LEFT", 3, 0)
        row.what = S.Text(row, "GameFontHighlightSmall"); row.what:SetPoint("LEFT", 34, 0); row.what:SetWidth(94)
        row.pick = CreateFrame("Button", nil, row)
        row.pick:SetSize(182, ROW_H)
        row.pick:SetPoint("LEFT", 130, 0)
        row.icon = row.pick:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16); row.icon:SetPoint("LEFT", 0, 0); row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = S.Text(row.pick, "GameFontHighlightSmall"); row.name:SetPoint("LEFT", 20, 0); row.name:SetWidth(160)
        if row.name.SetWordWrap then row.name:SetWordWrap(false) end
        row.pick:SetScript("OnClick", function() PickMenu(row) end)
        row.pick:SetScript("OnEnter", function(self)
            local r = row.r
            if not r then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(r.item.id) else GameTooltip:SetText(r.item.name) end
            if #r.items > 1 then
                GameTooltip:AddLine("The icons to the right do not stack with this one. Click one to bring it instead.", 0.5, 0.8, 1, true)
            end
            GameTooltip:AddLine(r.custom and "Click: add another item to this row, or remove the row." or "Click: pick another one, or add an item of your own to this row.", 0.5, 0.8, 1, true)
            if r.minutes then GameTooltip:AddLine("Lasts " .. TimeText(r.minutes), 0.8, 0.8, 0.8) end
            if r.have > r.haveItem then
                GameTooltip:AddLine(("You own %d of this one and %d of the others in this row. All of them count."):format(r.haveItem, r.have - r.haveItem), 0.8, 0.8, 0.8, true)
            end
            if r.bank > 0 then
                GameTooltip:AddLine(("%d of them are in your bank. Take them out before the raid."):format(r.bank), 0.4, 0.73, 1, true)
            end
            local price, source = M.Price(r.item.id)
            if price then GameTooltip:AddLine(("Price each: %s (%s)"):format(M.Money(price), source or "?"), 0.8, 0.8, 0.8) end
            GameTooltip:Show()
        end)
        row.pick:SetScript("OnLeave", GameTooltip_Hide)
        row.alts = {}
        for n = 1, ALTS do
            local alt = CreateFrame("Button", nil, row)
            alt:SetSize(16, 16)
            alt:SetPoint("LEFT", 316 + (n - 1) * 19, 0)
            alt.icon = alt:CreateTexture(nil, "ARTWORK")
            alt.icon:SetAllPoints(); alt.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            alt:SetScript("OnClick", function(self)
                if not (row.r and self.info) then return end
                local my = C.My()
                my.pick[row.r.key] = self.info.id
                my.need[row.r.key] = nil
                ns.RefreshCons()
            end)
            alt:SetScript("OnEnter", function(self)
                if not self.info then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.info.id) else GameTooltip:SetText(self.info.name) end
                GameTooltip:AddLine("Click to bring this one instead.", 0.5, 0.8, 1, true)
                local price, source = M.Price(self.info.id)
                if price then GameTooltip:AddLine(("Price each: %s (%s)"):format(M.Money(price), source or "?"), 0.8, 0.8, 0.8) end
                GameTooltip:Show()
            end)
            alt:SetScript("OnLeave", GameTooltip_Hide)
            row.alts[n] = alt
        end
        row.head = S.Text(row, "GameFontNormalSmall"); row.head:SetPoint("LEFT", 6, 0); row.head:SetWidth(400)
        row.need = ns.EditBox(row, 34, function(text)
            if not row.r then return true end
            local n = tonumber(text)
            if text == "" or not n then C.My().need[row.r.key] = nil
            else C.My().need[row.r.key] = math.max(0, math.min(999, math.floor(n))) end
            ns.RefreshCons()
            return true
        end, true)
        row.need:SetPoint("LEFT", 413, 0)
        row.need.restore = function() return row.r and row.r.need or "" end
        row.have = S.Text(row, "GameFontHighlightSmall", "CENTER"); row.have:SetPoint("LEFT", 448, 0); row.have:SetWidth(38)
        row.buy = S.Text(row, "GameFontHighlightSmall", "CENTER"); row.buy:SetPoint("LEFT", 484, 0); row.buy:SetWidth(28)
        -- Cost: click to switch between buying the item and buying what it is made from.
        row.cost = CreateFrame("Button", nil, row)
        row.cost:SetSize(86, ROW_H); row.cost:SetPoint("RIGHT", -2, 0)
        row.cost.text = S.Text(row.cost, "GameFontHighlightSmall", "RIGHT")
        row.cost.text:SetPoint("RIGHT", -2, 0); row.cost.text:SetWidth(84)
        row.cost:SetScript("OnClick", function()
            local r = row.r
            if not r or not r.mats or r.quest then return end
            local my = C.My()
            my.mats[r.key] = not my.mats[r.key] or nil
            ns.RefreshCons()
        end)
        row.cost:SetScript("OnEnter", function(self)
            local r = row.r
            if not r then return end
            pane.hover = self
            local missing = false
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(r.item.name, 1, 1, 1)
            if r.buy <= 0 then
                GameTooltip:AddLine("You have enough.", 0.33, 1, 0.33)
            elseif not r.quest then
                GameTooltip:AddDoubleLine(("Buy %d ready made"):format(r.buy), r.cost and M.Money(r.cost) or "no price", 1, 1, 1, 1, 1, 1)
            end
            if r.mats and r.buy > 0 then
                GameTooltip:AddDoubleLine(r.quest and "Hand in at the quest" or "Buy the materials",
                    (r.matsCost and r.matsCost > 0) and (M.Money(r.matsCost) .. (r.matsUnknown and " +?" or "")) or "no price", 0.4, 0.73, 1, 1, 1, 1)
                for _, m in ipairs(r.mats) do
                    if not M.ItemName(m.id) then missing = true end
                    GameTooltip:AddLine(("  %d x %s%s"):format(m.need, M.ItemName(m.id, "(loading name...)"),
                        m.vendor and " |cff888888(vendor)|r" or ""), 0.8, 0.8, 0.8)
                end
                if r.quest then
                    GameTooltip:AddLine("This one binds when picked up, so the buy list gets what the quest asks for.", 0.5, 0.8, 1, true)
                else
                    GameTooltip:AddLine("Someone with the profession has to make it for you.", 0.6, 0.6, 0.6, true)
                    GameTooltip:AddLine(r.useMats and "Click: buy the item ready made instead." or "Click: buy the materials instead.", 0.5, 0.8, 1, true)
                end
            end
            GameTooltip:Show()
            -- A name was still loading: draw the tooltip again by itself while the
            -- mouse stays here (up to 20 tries, 6 seconds), no need to hover again.
            if missing and not self.waiting and (self.tries or 0) < 20 then
                self.waiting = true
                self.tries = (self.tries or 0) + 1
                C_Timer.After(0.3, function()
                    self.waiting = nil
                    if pane.hover == self and self:IsVisible() then self:GetScript("OnEnter")(self) end
                end)
            elseif not missing then
                self.tries = nil
            end
        end)
        row.cost:SetScript("OnLeave", function(self) if pane.hover == self then pane.hover = nil end; self.tries = nil; GameTooltip:Hide() end)
        row:Hide()
        p.rows[i] = row
    end
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d) p.offset = math.max(0, (p.offset or 0) - d * 3); ns.RefreshCons() end)
    p.bar = S.ScrollBar(p, VISIBLE * (ROW_H + 2) - 2, function(o) p.offset = o; ns.RefreshCons() end)
    p.bar:SetPoint("TOPRIGHT", -1, top - 14)
    -- said in words too, right under the list
    p.more = S.Text(p, "GameFontNormalSmall", "RIGHT")
    p.more:SetPoint("BOTTOMRIGHT", -14, 40)

    p.empty = S.Text(p, "GameFontDisableSmall", "CENTER")
    p.empty:SetPoint("TOP", 0, top - 60)
    p.empty:SetWidth(440)

    p.total = S.Text(p, "GameFontHighlight")
    p.total:SetPoint("BOTTOMLEFT", 12, 38)
    p.total:SetWidth(596)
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
        for _, r in ipairs(C.Rows()) do
            if r.on then
                if not r.quest then only[r.item.id] = math.max(1, r.buy) end
                -- the materials too, so both ways can be compared
                for _, m in ipairs(r.mats or {}) do
                    if not m.vendor then only[m.id] = math.max(only[m.id] or 0, math.max(1, m.need)) end
                end
            end
        end
        if next(only) == nil then return ns.Print("Tick something first.") end
        M.CheckPrices(only)
    end, "At the auction house: look up today's price of everything ticked and of its materials.")
    p.check:SetPoint("LEFT", p.list, "RIGHT", 6, 0)
    p.addRow = S.Button(p, "Add row", 70, 20, function() ShowDialog("row") end,
        "Add a row of your own: an item the list does not have, in one of its categories or in a category you name. To add one more item to a row that is there, click the row's item.")
    p.addRow:SetPoint("LEFT", p.check, "RIGHT", 6, 0)
    p.src = S.Text(p, "GameFontDisableSmall", "RIGHT")
    p.src:SetPoint("BOTTOMRIGHT", -12, 14)
    p.src:SetText("Prices: own, Auctionator, TSM, Naowh")

    p:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    pcall(p.RegisterEvent, p, "ITEM_DATA_LOAD_RESULT")   -- the answer to RequestLoadItemDataByID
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
    local spec = C.SPECS[my.spec]
    local list = C.CLASS_SPECS[spec.class]
    for i, b in ipairs(p.specs) do
        local sp = list[i]
        b.spec = sp and sp.key
        b:SetShown(sp ~= nil)
        if sp then
            local mine = sp.key == my.spec
            b:SetText(sp.label)
            S.Select(b, mine)
            if S.look == "wow" then b.text:SetTextColor(1, mine and 1 or 0.82, mine and 1 or 0)
            else b.text:SetTextColor(mine and 1 or 0.7, mine and 1 or 0.7, mine and 1 or 0.7) end
        end
    end
    if not p.hours:HasFocus() then p.hours:SetText(my.hours) end
    if not p.wipes:HasFocus() then p.wipes:SetText(my.wph) end
    local rows = C.Rows()
    -- What the list shows: a header line before each kind, then its rows.
    local lines, last = {}, nil
    for _, r in ipairs(rows) do
        local head = r.cat or C.KIND_LABEL[r.kind]
        if head ~= last then lines[#lines + 1] = { head = head }; last = head end
        lines[#lines + 1] = r
    end
    p.offset = math.max(0, math.min(p.offset or 0, #lines - VISIBLE))
    p.bar:Update(p.offset, VISIBLE, #lines)
    local below, above = #lines - VISIBLE - p.offset, p.offset
    if below > 0 then p.more:SetText(("%d more below, scroll down"):format(below))
    elseif above > 0 then p.more:SetText("End of the list, scroll up for the rest")
    else p.more:SetText("") end
    for i = 1, VISIBLE do
        local row, r = p.rows[i], lines[i + p.offset]
        local isHead = r and r.head
        row.r = (not isHead) and r or nil
        for _, w in ipairs({ row.on, row.what, row.pick, row.need, row.have, row.buy, row.cost }) do w:SetShown((r and not isHead) and true or false) end
        row.head:SetShown(isHead and true or false)
        if isHead then
            row.head:SetText(r.head)
            for _, alt in ipairs(row.alts) do alt:Hide() end
            row:Show()
        elseif r then
            row.what:SetText(r.label)
            row.on:SetChecked(r.on)
            row.icon:SetTexture(r.item.icon)
            row.name:SetText(r.item.name)
            local n = 0
            for _, info in ipairs(r.items) do
                if info.id ~= r.item.id and n < ALTS then
                    n = n + 1
                    local alt = row.alts[n]
                    alt.info = info
                    alt.icon:SetTexture(info.icon)
                    alt:SetAlpha(r.on and 0.9 or 0.4)
                    alt:Show()
                end
            end
            for k = n + 1, ALTS do row.alts[k].info = nil; row.alts[k]:Hide() end
            if not row.need:HasFocus() then row.need:SetText(r.need) end
            -- In bags, then what is still in the bank in blue.
            local bags = r.have - r.bank
            row.have:SetText((bags > 0 and bags or "|cff5555550|r") .. (r.bank > 0 and (" |cff66bbff+%d|r"):format(r.bank) or ""))
            row.buy:SetText(r.buy > 0 and ("|cffffd100%d|r"):format(r.buy) or "|cff55ff55ok|r")
            -- Blue "mats" = this row buys the materials.
            local costText = ""
            if r.buy > 0 then
                if r.useMats then
                    costText = "|cff66bbffmats|r  " .. ((r.matsCost and r.matsCost > 0) and M.ShortMoney(r.matsCost) or "?")
                else
                    local cheaper = r.mats and r.cost and r.matsCost and r.matsCost > 0 and not r.matsUnknown and r.matsCost < r.cost
                    -- "m" = can be made from materials (grey), green when that is cheaper
                    costText = (r.mats and (cheaper and "|cff55ff55m|r " or "|cff888888m|r ") or "") .. (r.cost and M.ShortMoney(r.cost) or "?")
                end
            end
            row.cost.text:SetText(costText)
            local a = r.on and 1 or 0.45
            row.what:SetAlpha(a); row.pick:SetAlpha(a); row.have:SetAlpha(a)
            row.buy:SetAlpha(a); row.cost:SetAlpha(a)
            row:Show()
        else
            row:Hide()
        end
    end
    if #rows == 0 then
        p.empty:SetText(C.pending and "Loading item data..." or "No consumables found for this spec at your level.")
    end
    p.empty:SetShown(#rows == 0)
    local inBank = 0
    for _, r in ipairs(rows) do if r.on then inBank = inBank + math.min(r.bank, r.need) end end
    local want, total, unknown = C.Shopping(rows)
    local n = 0
    for _ in pairs(want) do n = n + 1 end
    if n == 0 then
        p.total:SetText("|cff55ff55You have everything that is ticked.|r")
    else
        p.total:SetText(("To buy: %d items, %s%s"):format(n, M.Money(total), unknown and " |cff888888(some prices unknown)|r" or ""))
    end
    if inBank > 0 then
        p.total:SetText((p.total:GetText() or "") .. ("  |cff66bbff%d to take from your bank|r"):format(inBank))
    end
    -- Material names can arrive late: redraw the tooltip that is open.
    if p.hover and p.hover:IsVisible() and (not p.hover.IsMouseOver or p.hover:IsMouseOver()) then
        p.hover:GetScript("OnEnter")(p.hover)
    end
    if C.pending and not p.retry then
        p.retry = true
        C_Timer.After(1, function() p.retry = false; ns.RefreshCons() end)
    end
end

-- The Enchants tab -----------------------------------------------------------------
-- Suggested enchants for your spec (one per slot, each can be changed), or the
-- whole list by slot. Ticked enchants add up to one materials list for the buy
-- list. The last column names the guild members with the addon who know the recipe.
local E = ns.Ench
local EROWS = 21
-- The groups of the all view: every enchanting slot, then the armor kits.
E.KIT_GROUP = "Armor kits"
E.GROUPS = {}
for _, slot in ipairs(E.SLOTS) do if E.BY_SLOT[slot] then E.GROUPS[#E.GROUPS + 1] = slot end end
E.GROUPS[#E.GROUPS + 1] = E.KIT_GROUP
E.LIB_GROUP = "Librams"
E.GROUPS[#E.GROUPS + 1] = E.LIB_GROUP
local ep

local function WhoText(list, max)
    if #list == 0 then return "|cff666666nobody known|r" end
    local out = {}
    for i = 1, math.min(#list, max) do
        out[i] = (list[i].online and "|cff40ff40" or "|cff999999") .. list[i].name .. "|r"
    end
    local text = table.concat(out, ", ")
    if #list > max then text = text .. (" |cff999999+%d|r"):format(#list - max) end
    return text
end

-- "12g 40s", with "+?" when a price is missing and a red note for bind on pickup materials.
local function CostText(e, short)
    if e.rep then return E.RepText(e) end
    local mats, total, unknown = E.Cost(e)
    local text = total and (M.ShortMoney(total) .. (unknown and " +?" or "")) or "|cff888888?|r"
    for _, m in ipairs(mats) do
        if m.bop then return text .. (short and " |cffff6060+BoP|r" or " |cffff6060+ BoP material|r") end
    end
    return text
end

-- What an enchant gives (the game's own spell text), what it is made from and
-- who knows it. Returns true while a material name is still loading.
local function FillEnchTooltip(tip, e, hint)
    local shown = false
    if e.item then
        if tip.SetItemByID then shown = pcall(tip.SetItemByID, tip, e.item) end
    elseif tip.SetSpellByID then
        shown = pcall(tip.SetSpellByID, tip, e.id)
    end
    if not shown or (tip.NumLines and tip:NumLines() == 0) then
        tip:SetText(e.slot .. ": " .. e.name, 1, 1, 1)
    end
    tip:AddLine(" ")
    if e.rep then
        local met = E.RepMet(e)
        tip:AddLine("Needs " .. e.factionName .. " " .. E.STANDING[e.standing] .. " and " .. e.tokens .. " Argent Dawn Valor Tokens.", 1, 0.82, 0, true)
        if met ~= nil then
            tip:AddLine(met and "You have the reputation." or "You do not have the reputation yet.", met and 0.25 or 1, met and 1 or 0.38, met and 0.25 or 0.38, true)
        end
        tip:AddLine("A quest at the " .. e.where .. ". It binds to you and you use it yourself on a shoulder item. There is nothing to buy on the auction house.", 0.5, 0.8, 1, true)
        if hint then tip:AddLine(hint, 0.5, 0.8, 1, true) end
        return false
    end
    local mats, total, unknown = E.Cost(e)
    if e.kit then
        local ready = M.CostFor(e.item, 1)
        tip:AddLine("A leatherworking armor kit: an item you buy and use yourself on chest, legs, gloves or boots.", 0.5, 0.8, 1, true)
        tip:AddLine("It takes the enchant's place on that item, so use it where you have no enchant (legs always).", 0.5, 0.8, 1, true)
        tip:AddLine("On the auction house: " .. (ready and M.Money(ready) or "no price yet"), 1, 0.82, 0)
        tip:AddLine("A leatherworker makes it from:", 1, 0.82, 0)
    elseif e.quest then
        tip:AddLine("A libram quest. Hand in the libram and the materials below to " .. e.where .. ". You get this arcanum, it binds to you, and you use it yourself on a head or legs item.", 0.5, 0.8, 1, true)
        tip:AddLine("What can be bought: " .. (total and M.Money(total) or "no price yet") .. (unknown and total and " + ?" or "")
            .. ((e.gold or 0) > 0 and " (with the quest's 30 gold fee)" or ""), 1, 0.82, 0)
    else
        tip:AddLine("Materials: " .. (total and M.Money(total) or "no price yet") .. (unknown and total and " + ?" or ""), 1, 0.82, 0)
    end
    local missing, bop = false, false
    for _, m in ipairs(mats) do
        local price = M.Price(m.id)
        if not M.ItemName(m.id) then missing = true end
        local have = M.Owned(m.id)
        if m.bop then bop = true end
        tip:AddLine(("  %d x %s  %s%s"):format(m.need, M.ItemName(m.id, "(loading name...)"),
            m.bop and "|cffff6060binds when picked up|r" or m.vendor and "|cff888888vendor|r"
                or price and M.ShortMoney(price) .. " each" or "|cff888888no price|r",
            have > 0 and (" |cff66bbff(you have %d)|r"):format(have) or ""), 0.8, 0.8, 0.8)
    end
    if bop then
        tip:AddLine(e.quest and "The red materials bind when picked up: you farm those yourself, they cannot be bought or traded."
            or "A material binds when picked up: it cannot be bought or traded. Whoever casts the enchant has to have farmed it, so ask your enchanter first.", 1, 0.4, 0.4, true)
    end
    local who = E.Who(e.id)
    tip:AddLine(" ")
    if e.kit or e.quest then
        -- a kit or a quest needs no enchanter
    elseif #who == 0 then
        tip:AddLine("No guild member with OKS Raid is known to have this recipe.", 0.6, 0.6, 0.6, true)
    else
        tip:AddLine("Guild enchanters with this recipe (green = online):", 1, 0.82, 0)
        tip:AddLine(WhoText(who, 20), 1, 1, 1, true)
    end
    if hint then tip:AddLine(hint, 0.5, 0.8, 1, true) end
    return missing
end

local function EnchTooltip(owner, row)
    local e = row.e
    if not e then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local missing = FillEnchTooltip(GameTooltip, e, row.alt and "Also suggested for this slot. Use (the button to the right) picks it." or row.sug and "Change (the button to the right) picks another one for this slot." or (not row.e.rep) and "Click: tick it for the buy list." or nil)
    GameTooltip:Show()
    -- a material name still loading: draw again by itself while the mouse stays
    if missing and not owner.waiting and (owner.tries or 0) < 20 then
        owner.waiting = true
        owner.tries = (owner.tries or 0) + 1
        C_Timer.After(0.3, function()
            owner.waiting = nil
            if ep.hover == owner and owner:IsVisible() then EnchTooltip(owner, row) end
        end)
    elseif not missing then
        owner.tries = nil
    end
end

-- The list of a slot's enchants, to pick another one for a suggested row.
local function SlotMenu(owner, row)
    local list = E.BY_SLOT[row.slot] or {}
    local kits = E.KIT_SLOTS[row.slot] and E.KITS or {}
    local libs = E.LIB_SLOTS[row.slot] and E.LIBS or {}
    local also = E.AlsoList(row.slot)     -- one-hand enchants for a two-hander
    local spec = C.My().spec
    local function set(e) E.Pick(spec, row.slot, e.id); ns.RefreshEnch() end
    if MenuUtil and MenuUtil.CreateContextMenu then
        S.Menu(owner, function(_, root)
            if root.SetScrollMode then pcall(root.SetScrollMode, root, 400) end
            local function add(e)
                local text = (e.id == row.e.id and "|cff40ff40" or "") .. e.name .. "|r"
                    .. (E.IsOption(spec, row.slot, e.id) and "  |cffffd100(suggested)|r" or "") .. "   " .. CostText(e, true)
                local line = root:CreateButton(text, function() set(e) end)
                -- what it gives and what it costs, while the mouse is on the line
                if line and line.SetTooltip then
                    pcall(line.SetTooltip, line, function(tip)
                        FillEnchTooltip(tip, e, "Click: use this one for the slot.")
                    end)
                end
            end
            if #list > 0 then
                root:CreateTitle(row.slot .. ": Enchanting")
                for _, e in ipairs(list) do add(e) end
            end
            if #also > 0 then
                if #list > 0 then root:CreateDivider() end
                root:CreateTitle("One-hand weapon enchants (they work on a two-hander too)")
                for _, e in ipairs(also) do add(e) end
            end
            if #kits > 0 then
                if #list > 0 then root:CreateDivider() end
                root:CreateTitle(row.slot .. ": armor kits (Leatherworking)")
                for _, e in ipairs(kits) do add(e) end
            end
            if #libs > 0 then
                if #list + #kits > 0 then root:CreateDivider() end
                root:CreateTitle(row.slot .. ": librams (quest)")
                for _, e in ipairs(libs) do add(e) end
            end
        end)
    else
        -- No menu API: each click steps to the next one of the slot.
        local all = {}
        for _, e in ipairs(list) do all[#all + 1] = e end
        for _, e in ipairs(also) do all[#all + 1] = e end
        for _, e in ipairs(kits) do all[#all + 1] = e end
        for _, e in ipairs(libs) do all[#all + 1] = e end
        local at = 0
        for i, e in ipairs(all) do if e.id == row.e.id then at = i end end
        if all[at % #all + 1] then set(all[at % #all + 1]) end
    end
end

local function BuildEnch(p)
    ep = p
    p.specs = {}
    local prev
    for i = 1, 4 do
        local b = S.Button(p, "", 78, 20, function(self)
            if not self.spec then return end
            C.My().spec = self.spec
            p.offset = 0
            ns.RefreshEnch()
        end, "Show the suggested enchants of this spec.")
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 10, 2) end
        prev = b
        p.specs[i] = b
    end
    p.viewSug = S.Button(p, "Suggested", 76, 20, function() E.My().view = "sug"; p.offset = 0; ns.RefreshEnch() end,
        "One suggested enchant per slot for the spec on the left. A starting point: click an enchant to pick another one for its slot.")
    p.viewSug:SetPoint("TOPLEFT", 346, 2)
    p.viewAll = S.Button(p, "All enchants", 86, 20, function() E.My().view = "all"; p.offset = 0; ns.RefreshEnch() end,
        "Every enchant of the game, by slot.")
    p.viewAll:SetPoint("LEFT", p.viewSug, "RIGHT", 4, 0)
    p.slot = S.Button(p, "Slot: All", 96, 20, function(self)
        local function set(slot) p.slotFilter = slot; p.offset = 0; ns.RefreshEnch() end
        if MenuUtil and MenuUtil.CreateContextMenu then
            S.Menu(self, function(_, root)
                root:CreateTitle("Slot")
                root:CreateButton((not p.slotFilter and "|cff40ff40" or "") .. "All slots", function() set(nil) end)
                for _, slot in ipairs(E.GROUPS) do
                    root:CreateButton((p.slotFilter == slot and "|cff40ff40" or "") .. slot, function() set(slot) end)
                end
            end)
        else
            local at = 0
            for i, slot in ipairs(E.GROUPS) do if slot == p.slotFilter then at = i end end
            set(E.GROUPS[at + 1])
        end
    end, "Show the enchants of one slot only.")
    p.slot:SetPoint("LEFT", p.viewAll, "RIGHT", 4, 0)
    p.foldAll = S.Button(p, "Fold all", 78, 20, function()
        local fold, any = E.My().fold, false
        for _, slot in ipairs(E.GROUPS) do if not fold[slot] then any = true end end
        for _, slot in ipairs(E.GROUPS) do fold[slot] = any and true or nil end
        p.offset = 0
        ns.RefreshEnch()
    end, "Fold every slot's list to one line, or unfold them all. Click a slot's line to fold or unfold just that one.")
    p.foldAll:SetPoint("TOPLEFT", 10, 2)

    local top = -28
    local function Head(text, x, w, j)
        local t = S.Text(p, "GameFontDisableSmall", j)
        t:SetPoint("TOPLEFT", x, top)
        t:SetWidth(w)
        t:SetText(text)
    end
    Head("Buy", 10, 30)
    Head("Slot", 44, 80)
    Head("Enchant", 126, 190)
    Head("Materials", 324, 76, "RIGHT")
    Head("Guild enchanters with the recipe", 420, 186)

    p.rows = {}
    for i = 1, EROWS do
        local row = CreateFrame("Frame", nil, p, S.TEMPLATE)
        row:SetSize(600, ROW_H)
        row:SetPoint("TOPLEFT", 10, top - 14 - (i - 1) * (ROW_H + 2))
        S.Flat(row)
        row.on = S.Toggle(row, "", function(_, on)
            if row.e then E.My().touched = true; E.My().want[row.e.id] = on and true or nil; ns.RefreshEnch() end
        end)
        row.on:SetPoint("LEFT", 3, 0)
        row.slotText = S.Text(row, "GameFontHighlightSmall"); row.slotText:SetPoint("LEFT", 34, 0); row.slotText:SetWidth(82)
        row.pick = CreateFrame("Button", nil, row)
        row.pick:SetSize(190, ROW_H)
        row.pick:SetPoint("LEFT", 116, 0)
        row.name = S.Text(row.pick, "GameFontHighlightSmall"); row.name:SetPoint("LEFT", 0, 0); row.name:SetWidth(188)
        row.pick:SetScript("OnClick", function(self)
            if not row.e then return end
            if row.sug or row.e.rep then return end   -- suggested view: the Change button picks, the text does nothing
            E.My().touched = true; E.My().want[row.e.id] = (not E.My().want[row.e.id]) and true or nil; ns.RefreshEnch()
        end)
        row.pick:SetScript("OnEnter", function(self) p.hover = self; EnchTooltip(self, row) end)
        row.pick:SetScript("OnLeave", function(self) if p.hover == self then p.hover = nil end; self.tries = nil; GameTooltip:Hide() end)
        -- Suggested view: a real button, so it is plain that the enchant can be changed.
        row.change = S.Button(row, "Change", 56, 18, function(self)
            if not (row.e and row.sug) then return end
            if row.alt then E.Pick(C.My().spec, row.slot, row.e.id); ns.RefreshEnch() else SlotMenu(self, row) end
        end,
            "Pick another enchant for this slot. The list shows what each one costs, and its tooltip what it gives.")
        row.change:SetPoint("LEFT", 252, 0)
        row.cost = S.Text(row, "GameFontHighlightSmall", "RIGHT"); row.cost:SetPoint("LEFT", 300, 0); row.cost:SetWidth(100)
        row.who = S.Text(row, "GameFontHighlightSmall"); row.who:SetPoint("LEFT", 410, 0); row.who:SetWidth(184)
        -- All view: the line of a slot. Click it to fold or unfold that slot's list.
        row.fold = CreateFrame("Button", nil, row)
        row.fold:SetAllPoints()
        row.fold:SetScript("OnClick", function()
            if not row.headSlot then return end
            local fold = E.My().fold
            fold[row.headSlot] = (not fold[row.headSlot]) and true or nil
            ns.RefreshEnch()
        end)
        row.head = S.Text(row.fold, "GameFontNormalSmall"); row.head:SetPoint("LEFT", 6, 0); row.head:SetWidth(500)
        row:Hide()
        p.rows[i] = row
    end
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d) p.offset = math.max(0, (p.offset or 0) - d * 3); ns.RefreshEnch() end)
    p.bar = S.ScrollBar(p, EROWS * (ROW_H + 2) - 2, function(o) p.offset = o; ns.RefreshEnch() end)
    p.bar:SetPoint("TOPRIGHT", -1, top - 14)
    p.more = S.Text(p, "GameFontNormalSmall", "RIGHT")
    p.more:SetPoint("BOTTOMRIGHT", -14, 40)

    p.total = S.Text(p, "GameFontHighlight")
    p.total:SetPoint("BOTTOMLEFT", 12, 38)
    p.total:SetWidth(440)
    p.add = S.Button(p, "Add to buy list", 110, 20, function()
        local _, _, _, count = E.Shopping()
        if count == 0 then return ns.Print("Tick an enchant first.") end
        local n = E.AddToBuyList()
        if n == 0 then ns.Print("Nothing to buy: you own every material of the ticked enchants.")
        else
            ns.Print(("What %d ticked lines need is on your buy list (%d items). Open the auction house to buy them."):format(count, n))
            M.ShowBuy()
        end
    end, "Put the materials of every ticked enchant on your buy list, all together. What you own already is taken off.", true)
    p.add:SetPoint("BOTTOMLEFT", 10, 10)
    p.list = S.Button(p, "Buy list", 70, 20, function() M.ToggleBuy() end, "Show or hide your buy list.")
    p.list:SetPoint("LEFT", p.add, "RIGHT", 6, 0)
    p.check = S.Button(p, "Check prices", 90, 20, function()
        local only = E.Needs()
        if next(only) == nil then return ns.Print("Tick an enchant first.") end
        M.CheckPrices(only)
    end, "At the auction house: look up today's price of the materials of everything ticked.")
    p.check:SetPoint("LEFT", p.list, "RIGHT", 6, 0)
    p.clear = S.Button(p, "Untick all", 74, 20, function() E.My().touched = true; wipe(E.My().want); ns.RefreshEnch() end,
        "Take every tick off, in both views.")
    p.clear:SetPoint("LEFT", p.check, "RIGHT", 6, 0)
    p.auto = S.Button(p, "Tick what I miss", 112, 20, function()
        local mine = E.My()
        mine.touched = nil
        mine.view = "sug"
        wipe(mine.want)
        ns.RefreshEnch()
    end, "Tick the suggested enchant of every slot where the item you wear has no enchant, and untick the rest. This is how the list starts, and it follows your gear until you change a tick yourself.")
    p.auto:SetPoint("LEFT", p.clear, "RIGHT", 6, 0)

    p:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    pcall(p.RegisterEvent, p, "ITEM_DATA_LOAD_RESULT")
    p:RegisterEvent("BAG_UPDATE_DELAYED")
    pcall(p.RegisterEvent, p, "GUILD_ROSTER_UPDATE")
    pcall(p.RegisterEvent, p, "PLAYER_EQUIPMENT_CHANGED")
    local queued
    p:SetScript("OnEvent", function(_, event)
        if event == "GUILD_ROSTER_UPDATE" then E.cache = nil end
        if queued or not p:IsVisible() then return end
        queued = true
        C_Timer.After(0.5, function() queued = false; ns.RefreshEnch() end)
    end)
    M.OnChange(function() if p:IsVisible() then ns.RefreshEnch() end end)
end
ns.BuildEnchPane = BuildEnch

function ns.RefreshEnch()
    local p = ep
    if not p or not p:IsShown() then return end
    E.Ask()   -- ask the guild who knows what, at most once every ten minutes
    local my, mine = C.My(), E.My()
    local spec = C.SPECS[my.spec]
    local list = C.CLASS_SPECS[spec.class]
    local sugView = mine.view ~= "all"
    for i, b in ipairs(p.specs) do
        local sp = list[i]
        b.spec = sp and sp.key
        b:SetShown(sp ~= nil and sugView)
        if sp then
            local on = sp.key == my.spec
            b:SetText(sp.label)
            S.Select(b, on)
            if S.look == "wow" then b.text:SetTextColor(1, on and 1 or 0.82, on and 1 or 0)
            else b.text:SetTextColor(on and 1 or 0.7, on and 1 or 0.7, on and 1 or 0.7) end
        end
    end
    S.Select(p.viewSug, sugView)
    S.Select(p.viewAll, not sugView)
    p.slot:SetShown(not sugView)
    p.slot:SetText("Slot: " .. (p.slotFilter or "All"))
    p.foldAll:SetShown(not sugView)
    local anyOpen = false
    for _, slot in ipairs(E.GROUPS) do if not mine.fold[slot] then anyOpen = true end end
    p.foldAll:SetText(anyOpen and "Fold all" or "Unfold all")

    -- The lines to draw: suggested rows, or every enchant under a line per slot.
    local lines = {}
    -- Until you change a tick yourself, the ticks follow your gear: on for every
    -- slot whose item has no enchant yet.
    if sugView and not mine.touched then E.AutoTick(my.spec) end
    if sugView then
        for _, r in ipairs(E.Suggested(my.spec)) do
            lines[#lines + 1] = { e = r.e, slot = r.slot, sug = true, suggested = r.suggested }
            -- the other suggested options of the slot, each with a Use button
            for _, o in ipairs(r.others) do
                lines[#lines + 1] = { e = o, slot = r.slot, sug = true, alt = true, suggested = r.suggested }
            end
        end
    else
        for _, slot in ipairs(E.GROUPS) do
            if not p.slotFilter or p.slotFilter == slot then
                local list, folded = E.BY_SLOT[slot] or (slot == E.LIB_GROUP and E.LIBS) or E.KITS, mine.fold[slot]
                local ticked = 0
                for _, e in ipairs(list) do if mine.want[e.id] then ticked = ticked + 1 end end
                local title = slot == "Shoulder" and "Shoulder (Argent Dawn reputation)" or slot == E.KIT_GROUP and "Armor kits (Leatherworking): for chest, legs, gloves, boots"
                    or slot == E.LIB_GROUP and "Librams (quest): for head and legs" or slot
                lines[#lines + 1] = { head = slot, text = ("%s %s  |cff999999(%d%s)|r"):format(folded and "+" or "-", title, #list,
                    ticked > 0 and (", |cff40ff40%d ticked|r|cff999999"):format(ticked) or "") }
                if not folded then
                    for _, e in ipairs(list) do lines[#lines + 1] = { e = e, slot = slot } end
                end
            end
        end
    end
    p.offset = math.max(0, math.min(p.offset or 0, #lines - EROWS))
    p.bar:Update(p.offset, EROWS, #lines)
    local below, above = #lines - EROWS - p.offset, p.offset
    if below > 0 then p.more:SetText(("%d more below, scroll down"):format(below))
    elseif above > 0 then p.more:SetText("End of the list, scroll up for the rest")
    else p.more:SetText("") end
    for i = 1, EROWS do
        local row, r = p.rows[i], lines[i + p.offset]
        local isHead = r and r.head
        row.e, row.slot, row.sug, row.suggested, row.headSlot, row.alt = nil, nil, nil, nil, nil, nil
        for _, w in ipairs({ row.on, row.slotText, row.pick, row.cost, row.who }) do w:SetShown((r and not isHead) and true or false) end
        row.change:SetShown((r and r.sug) and true or false)
        row.fold:SetShown(isHead and true or false)
        if isHead then
            row.headSlot = r.head
            row.head:SetText(r.text)
            row:Show()
        elseif r then
            row.e, row.slot, row.sug, row.suggested, row.alt = r.e, r.slot, r.sug, r.suggested, r.alt
            row.on:SetChecked(mine.want[r.e.id] and true or false)
            row.on:SetShown(not r.e.rep and not r.alt)   -- nothing to buy for a reputation reward; "or" rows are picked with Use
            row.change:SetText(r.alt and "Use" or "Change")
            local state = r.sug and E.GearState(r.slot)
            row.slotText:SetText(not r.sug and "" or r.alt and "|cff999999   or|r" or state == "has" and (r.slot .. " |cff40ff40done|r")
                or state == "none" and ("|cff888888" .. r.slot .. "|r") or r.slot)
            local changed = r.sug and not r.alt and not E.IsOption(my.spec, r.slot, r.e.id)
            row.name:SetText(r.e.name .. (changed and " |cff999999(yours)|r" or ""))
            row.cost:SetText(CostText(r.e, true))
            row.pick:SetWidth(r.sug and 134 or 190)
            row.name:SetWidth(r.sug and 132 or 188)
            row.who:SetText(r.e.kit and "|cff999999armor kit, buy it and use it|r"
                or r.e.rep and E.RepText(r.e, true)
                or r.e.quest and ("|cff999999quest: " .. (r.e.where:match(", (.+)$") or r.e.where) .. "|r") or WhoText(E.Who(r.e.id), 3))
            row:Show()
        else
            row:Hide()
        end
    end
    local _, total, unknown, count = E.Shopping()
    if count == 0 then
        p.total:SetText(sugView and "Nothing ticked. \"done\" = your item has an enchant, grey = no such item on you."
            or "Tick the enchants you want.")
    else
        p.total:SetText(("%d ticked. Materials still to buy: %s%s"):format(count, M.Money(total),
            unknown and " |cffff8040+ some without a price|r" or ""))
    end
end

---------------------------------------------------------------------------
-- BiS tab: pick an item, tick the specs it is best in slot for (officers).
-- Everyone can look; the popup shows the specs when the item is rolled out.
---------------------------------------------------------------------------
local B = ns.Bis
local bp

local function BisItemText(id)
    local name, link
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if getInfo then
        local ok, n, l = pcall(getInfo, id)
        if ok then name, link = n, l end
    end
    return link or name or ("item " .. id)
end

-- Slots in the order of the character sheet, from the item's own equip place.
local BIS_SLOT = {
    INVTYPE_HEAD = "Head", INVTYPE_NECK = "Neck", INVTYPE_SHOULDER = "Shoulders", INVTYPE_CLOAK = "Back",
    INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest", INVTYPE_WRIST = "Wrist", INVTYPE_HAND = "Hands",
    INVTYPE_WAIST = "Waist", INVTYPE_LEGS = "Legs", INVTYPE_FEET = "Feet", INVTYPE_FINGER = "Rings",
    INVTYPE_TRINKET = "Trinkets", INVTYPE_WEAPON = "One-hand", INVTYPE_WEAPONMAINHAND = "One-hand",
    INVTYPE_2HWEAPON = "Two-hand", INVTYPE_WEAPONOFFHAND = "Off hand", INVTYPE_HOLDABLE = "Off hand",
    INVTYPE_SHIELD = "Off hand", INVTYPE_RANGED = "Ranged and relic", INVTYPE_RANGEDRIGHT = "Ranged and relic",
    INVTYPE_THROWN = "Ranged and relic", INVTYPE_RELIC = "Ranged and relic",
}
local BIS_SLOTS = { "Head", "Neck", "Shoulders", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet",
    "Rings", "Trinkets", "One-hand", "Two-hand", "Off hand", "Ranged and relic", "Other" }
local BIS_PLACE = {}
for i, name in ipairs(BIS_SLOTS) do BIS_PLACE[name] = i end
local BIS_ROWS, BIS_ROW_H, BIS_COL_W = 19, 20, 296
-- which side of the character sheet a slot is on
local BIS_RIGHT = { Hands = true, Waist = true, Legs = true, Feet = true, Rings = true, Trinkets = true,
    ["Off hand"] = true, ["Ranged and relic"] = true, Other = true }

-- Split a spec's list into the left and the right column.
function B.Columns(list)
    local left, right, into = {}, {}, nil
    for _, e in ipairs(list) do
        if e.header then into = BIS_RIGHT[e.header] and right or left end
        into[#into + 1] = e
    end
    return left, right
end
local RANK_TEXT = { "|cff40ff40Best|r", "|cffffd1002nd|r", "|cffff9a403rd|r" }

local function BisSlot(id)
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if instant then
        local ok, _, _, _, loc = pcall(instant, id)
        if ok and loc and BIS_SLOT[loc] then return BIS_SLOT[loc] end
    end
    return "Other"
end

-- The list of one spec: slot headings, and under each its items, best first.
-- keep: [itemID] = place on the list as it was last shown. Items in it stay in
-- that order inside their slot while an officer edits; new ones go under them.
function B.ListFor(specKey, keep)
    keep = keep or {}
    local items = {}
    for id, text in pairs(B.Store()) do
        local rank = B.Parse(text)[specKey]
        if rank then items[#items + 1] = { id = id, rank = rank, slot = BisSlot(id) } end
    end
    table.sort(items, function(a, b)
        if a.slot ~= b.slot then return BIS_PLACE[a.slot] < BIS_PLACE[b.slot] end
        local ka, kb = keep[a.id], keep[b.id]
        if ka and kb then return ka < kb end
        if ka or kb then return ka ~= nil end
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.id < b.id
    end)
    local list, slot = {}, nil
    for _, it in ipairs(items) do
        if it.slot ~= slot then
            slot = it.slot
            list[#list + 1] = { header = slot }
        end
        list[#list + 1] = it
    end
    return list, #items
end

-- Take an item off a spec's list. When nothing else in its slot holds its rank,
-- the items below it in that slot move up one (2nd becomes best, 3rd becomes 2nd).
function B.Drop(itemID, specKey)
    local rank = B.Get(itemID)[specKey]
    if not rank then return false end
    local slot = BisSlot(itemID)
    local ok, why = B.Set(itemID, specKey, false)
    if not ok then return false, why end
    local below, taken = {}, false
    for id, text in pairs(B.Store()) do
        local r = B.Parse(text)[specKey]
        if r and BisSlot(id) == slot then
            if r == rank then taken = true elseif r > rank then below[#below + 1] = { id = id, rank = r } end
        end
    end
    if not taken and slot ~= "Other" then
        for _, e in ipairs(below) do B.Set(e.id, specKey, e.rank - 1) end
    end
    return true
end

local function BuildBis(p)
    bp = p
    -- classes, then the specs of the class
    p.classes = {}
    local prev
    for _, class in ipairs(B.CLASSES) do
        local b = S.Button(p, B.ClassName(class), 64, 20, function(self)
            p.class = self.class
            p.spec = (C.CLASS_SPECS[self.class][1] or {}).key
            p.offset = 0
            p.keep = nil
            ns.RefreshBis()
        end)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 3, 0) else b:SetPoint("TOPLEFT", 10, 2) end
        b.class = class
        prev = b
        p.classes[#p.classes + 1] = b
    end
    p.specs = {}
    prev = nil
    for i = 1, 4 do
        local b = S.Button(p, "", 110, 20, function(self)
            if not self.spec then return end
            p.spec = self.spec
            p.offset = 0
            p.keep = nil
            ns.RefreshBis()
        end)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 10, -24) end
        prev = b
        p.specs[i] = b
    end
    p.count = S.Text(p, "GameFontDisableSmall", "RIGHT"); p.count:SetPoint("TOPRIGHT", -14, -28); p.count:SetWidth(150)

    -- the list
    local list = CreateFrame("Frame", nil, p)
    list:SetPoint("TOPLEFT", 10, -52)
    list:SetPoint("TOPRIGHT", -10, -52)
    list:SetHeight(BIS_ROWS * BIS_ROW_H)
    p.list = list
    p.rows = {}
    -- a small picture button with a tooltip
    local function IconButton(parent, texture, tip, onClick)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(14, 14)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.tex:SetTexture(texture)
        if b.tex.SetDesaturated then b.tex:SetDesaturated(true) end     -- grey until the mouse is on it
        b.tex:SetAlpha(0.45)
        b:SetScript("OnEnter", function(self)
            self.tex:SetAlpha(1)
            if self.tex.SetDesaturated then self.tex:SetDesaturated(false) end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            self.tex:SetAlpha(0.45)
            if self.tex.SetDesaturated then self.tex:SetDesaturated(true) end
            GameTooltip:Hide()
        end)
        b:SetScript("OnClick", onClick)
        return b
    end
    -- two columns, like the two sides of the character sheet
    for i = 1, BIS_ROWS * 2 do
        local right = i > BIS_ROWS
        local line = right and (i - BIS_ROWS) or i
        local row = CreateFrame("Button", nil, list)
        row:SetSize(BIS_COL_W, BIS_ROW_H - 2)
        row:SetPoint("TOPLEFT", right and (BIS_COL_W + 8) or 0, -(line - 1) * BIS_ROW_H)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16)
        row.icon:SetPoint("LEFT", 4, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = S.Text(row, "GameFontHighlightSmall")
        row.name:SetPoint("LEFT", 24, 0)
        row.name:SetWidth(BIS_COL_W - 24 - 78)
        if row.name.SetWordWrap then row.name:SetWordWrap(false) end
        row.head = S.Text(row, "GameFontNormalSmall")
        row.head:SetPoint("LEFT", 4, 0)
        row.rank = S.Text(row, "GameFontHighlightSmall", "RIGHT")
        row.rank:SetPoint("RIGHT", -40, 0)
        row.rank:SetWidth(32)
        row.step = IconButton(row, "Interface\\Buttons\\UI-RefreshButton", "Change the rank: best, 2nd, 3rd.", function()
            if not row.id or not p.spec then return end
            local rank = (B.Get(row.id)[p.spec] or 0) % B.RANKS + 1     -- best, 2nd, 3rd, best...
            local ok, why = B.Set(row.id, p.spec, rank)
            if not ok and why then ns.Print(why) end
            ns.RefreshBis()
        end)
        row.step:SetPoint("RIGHT", -22, 0)
        row.drop = IconButton(row, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", "Remove from this spec's list. The ones below it in the slot move up.", function()
            if not row.id or not p.spec then return end
            local ok, why = B.Drop(row.id, p.spec)
            if not ok and why then ns.Print(why) end
            ns.RefreshBis()
        end)
        row.drop:SetPoint("RIGHT", -4, 0)
        row:SetScript("OnEnter", function(self)
            if not self.id then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. self.id)
            local text = B.Text(B.Keys(self.id))
            if text ~= "" and not ns.db.bisTooltip then GameTooltip:AddLine("|cffffd100BiS:|r " .. text, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        -- a shift-click puts the item's link in chat, as everywhere in the game
        row:SetScript("OnClick", function(self)
            if not self.id or not (IsShiftKeyDown and IsShiftKeyDown()) then return end
            local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
            local ok, _, link = pcall(getInfo, self.id)
            if ok and link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
        end)
        p.rows[i] = row
    end
    local function Wheel(_, delta)
        p.offset = math.max(0, math.min((p.offset or 0) - delta * 3, math.max(0, (p.total or 0) - BIS_ROWS)))
        ns.RefreshBis()
    end
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", Wheel)
    -- coming back to the tab or reopening the window sorts the list again
    p:HookScript("OnShow", function()
        p.keep = nil
        ns.RefreshBis()
    end)
    p.more = S.Text(p, "GameFontDisableSmall", "RIGHT")
    p.more:SetPoint("TOPRIGHT", list, "BOTTOMRIGHT", -4, -2)
    p.empty = S.Text(p, "GameFontDisable", "CENTER")
    p.empty:SetPoint("TOP", list, "TOP", 0, -60)
    p.empty:SetWidth(460)
    if p.empty.SetWordWrap then p.empty:SetWordWrap(true) end

    -- officers: add an item to this spec, import a list, empty the list
    local by = -52 - BIS_ROWS * BIS_ROW_H - 22
    local al = S.Text(p, "GameFontHighlightSmall"); al:SetPoint("TOPLEFT", 14, by - 2); al:SetText("Add an item to this spec:")
    local function Add(text)
        local id = C.ItemFromText(text)
        if not id then
            if tostring(text or ""):match("%S") then ns.Print("No such item. Shift-click an item, drop it on the box, or type its ID.") end
            return false
        end
        local ok, why = B.Set(id, p.spec, B.Get(id)[p.spec] or 1)
        if not ok and why then ns.Print(why) end
        p.box:SetText("")
        p.box:ClearFocus()
        ns.RefreshBis()
        return true
    end
    p.box = ns.EditBox(p, 200, Add)
    p.box:SetPoint("TOPLEFT", 160, by)
    local function Drop()
        if not GetCursorInfo then return end
        local kind, id, link = GetCursorInfo()
        if kind == "item" then
            if ClearCursor then ClearCursor() end
            Add(link or tostring(id))
        end
    end
    p.box:SetScript("OnReceiveDrag", Drop)
    p.box:HookScript("OnMouseDown", Drop)
    if hooksecurefunc then
        local function Insert(link)
            if p:IsVisible() and p.box:HasFocus() and type(link) == "string" then Add(link) end
        end
        if ChatFrameUtil and ChatFrameUtil.InsertLink then pcall(hooksecurefunc, ChatFrameUtil, "InsertLink", Insert) end
        if ChatEdit_InsertLink then pcall(hooksecurefunc, "ChatEdit_InsertLink", Insert) end
    end
    local ah = S.Text(p, "GameFontDisableSmall"); ah:SetPoint("LEFT", p.box, "RIGHT", 8, 0)
    ah:SetText("click the box, then shift-click an item or drop it here")

    local il = S.Text(p, "GameFontHighlightSmall"); il:SetPoint("TOPLEFT", 14, by - 28); il:SetText("Paste a whole list:")
    p.paste = ns.EditBox(p, 200, function() return true end)
    p.paste:SetPoint("TOPLEFT", 160, by - 26)
    if p.paste.SetMaxLetters then p.paste:SetMaxLetters(0) end
    p.import = S.Button(p, "Import", 70, 20, function()
        local n, why = B.ImportText(p.paste:GetText(), false)
        if not n then ns.Print(why) else ns.Print(("BiS list: %d items imported."):format(n)) end
        p.paste:SetText("")
        p.paste:ClearFocus()
        ns.RefreshBis()
    end, "Adds the pasted list to yours. To start clean, press Remove all first.")
    p.import:SetPoint("LEFT", p.paste, "RIGHT", 8, 0)
    p.clear = S.Button(p, "Remove all", 90, 20, function(self)
        if not self.sure or GetTime() - self.sure > 5 then
            self.sure = GetTime()
            self:SetText("Click again")
            return
        end
        self.sure = nil
        B.Clear()
        ns.RefreshBis()
    end, "Empty the whole BiS list, for every spec. Click twice.")
    p.clear:SetPoint("LEFT", p.import, "RIGHT", 8, 0)
    p.officerOnly = { al, p.box, ah, il, p.paste, p.import, p.clear }
    p.note = S.Text(p, "GameFontDisableSmall"); p.note:SetPoint("TOPLEFT", 14, by - 54); p.note:SetWidth(600)
    if p.note.SetWordWrap then p.note:SetWordWrap(true) end
end
ns.BuildBisPane = BuildBis

function ns.RefreshBis()
    local p = bp
    if not p then return end
    local edit = ns.CanEdit()
    -- first look: my own class and spec
    if not p.spec then
        local mine = C.My and C.My().spec
        local class = mine and mine:match("^(%u+):")
        if not (class and C.CLASS_SPECS[class] and B.PLACE[mine]) then
            class = select(2, UnitClass("player"))
            if not C.CLASS_SPECS[class] then class = B.CLASSES[1] end
            mine = C.CLASS_SPECS[class][1].key
        end
        p.class, p.spec = class, mine
    end
    for _, b in ipairs(p.classes) do
        local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[b.class]
        local col = cc and ("|cff%02x%02x%02x"):format(cc.r * 255, cc.g * 255, cc.b * 255) or "|cffffffff"
        b:SetText((b.class == p.class and col or "|cff808080") .. B.ClassName(b.class) .. "|r")
    end
    local specs = C.CLASS_SPECS[p.class] or {}
    for i, b in ipairs(p.specs) do
        local spec = specs[i]
        b.spec = spec and spec.key
        b:SetShown(spec ~= nil)
        if spec then b:SetText((spec.key == p.spec and "|cff40ff40" or "") .. spec.label .. "|r") end
    end

    local list, count = B.ListFor(p.spec, p.keep)
    p.keep = {}
    for i, e in ipairs(list) do
        if e.id then p.keep[e.id] = i end
    end
    -- the two columns share the real width of the pane
    local width = p.list.GetWidth and p.list:GetWidth() or 0
    local col = (width and width > 200) and math.floor((width - 8) / 2) or BIS_COL_W
    if col ~= p.col then
        p.col = col
        for i, row in ipairs(p.rows) do
            local right = i > BIS_ROWS
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", right and (col + 8) or 0, -((right and (i - BIS_ROWS) or i) - 1) * BIS_ROW_H)
            row:SetWidth(col)
            row.name:SetWidth(col - 24 - 74)
        end
    end
    local left, right = B.Columns(list)
    p.total = math.max(#left, #right)
    p.offset = math.max(0, math.min(p.offset or 0, math.max(0, p.total - BIS_ROWS)))
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local icon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    local waiting = false
    for i, row in ipairs(p.rows) do
        local e
        if i > BIS_ROWS then e = right[i - BIS_ROWS + p.offset] else e = left[i + p.offset] end
        if not e then
            row.id = nil
            row:Hide()
        elseif e.header then
            row.id = nil
            row.head:SetText(e.header)
            row.head:Show()
            row.name:SetText("")
            row.rank:SetText("")
            row.icon:Hide()
            row.step:Hide()
            row.drop:Hide()
            row.bg:SetColorTexture(1, 0.82, 0.2, 0.08)
            row:Show()
        else
            row.id = e.id
            row.head:Hide()
            local name, link
            if getInfo then
                local ok, n, l = pcall(getInfo, e.id)
                if ok then name, link = n, l end
            end
            if not (link or name) then waiting = true end
            row.name:SetText(link or name or ("|cff999999item " .. e.id .. " (loading)|r"))
            local tex
            if icon then
                local ok, t = pcall(icon, e.id)
                if ok then tex = t end
            end
            row.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.icon:Show()
            row.rank:SetText(RANK_TEXT[e.rank] or "")
            row.step:SetShown(edit)
            row.drop:SetShown(edit)
            row.bg:SetColorTexture(S.PANEL[1], S.PANEL[2], S.PANEL[3], (i % 2 == 0) and 0.9 or 0.5)
            row:Show()
        end
    end
    local below = p.total - p.offset - BIS_ROWS
    p.more:SetText(below > 0 and ("scroll for " .. below .. " more lines") or (p.offset > 0 and "end of the list" or ""))
    local total = B.Count()
    p.empty:SetShown(#list == 0)
    p.empty:SetText(total == 0 and "The BiS list is empty. A loot officer fills it, and it reaches everyone in the guild by itself."
        or "Nothing on the list for this spec yet.")
    p.count:SetText(("%d items for this spec"):format(count))
    for _, w in ipairs(p.officerOnly) do w:SetShown(edit) end
    p.clear:SetText("Remove all")
    p.clear.sure = nil
    local stamp = ns.db.bisUpdated or 0
    p.note:SetText(("%d items on the whole list.%s  The list is shared with the guild by itself, and the roll popup shows an item's specs when it is rolled out. Put the mouse on an item for its tooltip and every spec it is listed for."):format(total,
        stamp > 0 and ("  Last changed " .. date("%d/%m %H:%M", stamp) .. (ns.db.bisFrom and (", from " .. ns.db.bisFrom) or "") .. ".") or ""))
    -- item names the game has not loaded yet: look again shortly, a few times
    if waiting and p:IsVisible() and (p.retries or 0) < 8 then
        p.retries = (p.retries or 0) + 1
        C_Timer.After(0.6, function() if p:IsVisible() then ns.RefreshBis() end end)
    elseif not waiting then
        p.retries = 0
    end
end
