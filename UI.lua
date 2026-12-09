-- UI.lua: the master looter's roll window, and the main window with three
-- tabs: +1s, History (per raid) and Options (loot options, settings, officers).
local ADDON, ns = ...
local S = ns.Style

local ROW_H = 18
local MAX_ROLL_ROWS = 25
local COLORS = {
    { 0.35, 0.85, 0.35 }, { 0.95, 0.8, 0.3 }, { 0.45, 0.7, 1 },
    { 0.8, 0.55, 0.95 }, { 0.95, 0.5, 0.5 }, { 0.6, 0.9, 0.9 },
}

local function OptionColor(id)
    local _, i = ns.OptionById(id)
    return COLORS[i or 0] or S.TEXT
end

local function ClassColor(class)
    local c = class and (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class)
        or RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if c then return c.r, c.g, c.b end
    return S.TEXT[1], S.TEXT[2], S.TEXT[3]
end

local function Window(name, key, w, h, title, dx, dy)
    local f = CreateFrame("Frame", name, UIParent, S.TEMPLATE)
    f:SetSize(w, h)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint(1)
        ns.db.pos[key] = { p, rp, x, y }
    end)
    local pos = ns.db.pos[key]
    if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", dx, dy) end
    S.Flat(f)
    S.Fill(f, S.BG)
    S.Shadow(f)
    f.title = S.Text(f, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 10, -8)
    f.title:SetText("|cffffd100OKS|r " .. title)
    f.close = S.IconButton(f, "x", function() f:Hide() end)
    f.close:SetPoint("TOPRIGHT", -6, -6)
    tinsert(UISpecialFrames, name)
    f:Hide()
    return f
end

-- A flat one-line edit box. onCommit(text) returns ok, err; on error the old text comes back.
local function Edit(parent, width, onCommit, numeric)
    local e = CreateFrame("EditBox", nil, parent, S.TEMPLATE)
    e:SetSize(width, 18)
    e:SetAutoFocus(false)
    e:SetFontObject(GameFontHighlightSmall)
    e:SetTextInsets(4, 4, 0, 0)
    if numeric then e:SetNumeric(true) end
    S.Flat(e)
    S.Fill(e, { 0.03, 0.035, 0.04, 1 })
    local function commit(self)
        if self.committing then return end
        self.committing = true
        local ok, err = onCommit(self:GetText())
        if ok == false then
            if err then ns.Print(err) end
            if self.restore then self:SetText(self.restore()) end
        end
        self.committing = false
    end
    e:SetScript("OnEnterPressed", function(self) commit(self); self:ClearFocus() end)
    e:SetScript("OnEscapePressed", function(self)
        if self.restore then self:SetText(self.restore()) end
        self:ClearFocus()
    end)
    e:SetScript("OnEditFocusLost", commit)
    e:SetScript("OnEditFocusGained", function(self) S.Edge(self, S.ACCENT) end)
    e:HookScript("OnEditFocusLost", function(self) S.Edge(self, S.EDGE) end)
    return e
end

ns.EditBox = Edit

---------------------------------------------------------------------------
-- Roll window (master looter)
---------------------------------------------------------------------------
local roll

local function Selected()
    if not roll or not roll.list then return nil end
    for _, r in ipairs(roll.list) do
        if r.key == roll.selectedKey then return r end
    end
    return nil
end

local function RefreshRoll()
    if not roll or not roll:IsShown() then return end
    local s = ns.session
    if not s then roll:Hide(); return end

    roll.item:SetText(s.link)
    local icon = s.itemID and (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(s.itemID)
        or GetItemIcon and GetItemIcon(s.itemID))
    roll.icon:SetTexture(icon or 134400)
    local qr, qg, qb = S.QualityColor(s.link, s.itemID)
    if qr then
        S.Edge(roll, { qr, qg, qb, 1 })
        roll.iconBorder:SetColor(qr, qg, qb)
    else
        S.Edge(roll, S.EDGE)
        roll.iconBorder:SetColor(S.EDGE[1], S.EDGE[2], S.EDGE[3])
    end

    local list = ns.SortedRolls()
    roll.list = list
    -- Follow the top roll until the master looter picks someone by hand.
    if not roll.manualSelect or not Selected() then
        roll.manualSelect = false
        roll.selectedKey = list[1] and list[1].key or nil
    end

    local anyTie = false
    for i = 1, MAX_ROLL_ROWS do
        local row, r = roll.rows[i], list[i]
        if r then
            row.r = r
            row.name:SetText(r.name)
            row.name:SetTextColor(ClassColor(r.class))
            local c = OptionColor(r.id)
            row.cat:SetText(ns.LabelFor(r.id))
            row.cat:SetTextColor(c[1], c[2], c[3])
            row.plus:SetText(r.hasPool and (r.plus > 0 and ("+" .. r.plus) or "0") or "")
            row.roll:SetText(r.roll)
            row.flag:SetText(r.tie and "|cffff6060tie|r" or (r.rerolled and "|cff999999rerolled|r" or ""))
            if r.tie then anyTie = true end
            local sel = r.key == roll.selectedKey
            S.Fill(row, sel and { 0.2, 0.17, 0.13, 1 } or S.PANEL)
            S.Edge(row, sel and S.ACCENT or S.EDGE)
            row:Show()
        else
            row.r = nil
            row:Hide()
        end
    end
    local shown = math.min(#list, MAX_ROLL_ROWS)
    roll.empty:SetShown(#list == 0)
    roll:SetHeight(116 + math.max(1, shown) * (ROW_H + 2))

    local sel = Selected()
    roll.award:SetEnabled(sel ~= nil)
    roll.award:SetText(sel and ("Award to " .. (sel.name:match("^(%S+)") or sel.name)) or "Award")
    local o = sel and ns.OptionById(sel.id)
    roll.plusToggle:SetShown(o and o.plus or false)
    roll.tie:SetShown(anyTie)
    roll.stop:SetShown(s.open)
    roll.allPass:SetShown(not s.open)
    local hasDE = not s.open and (ns.db.disenchanter or "") ~= ""
    roll.de:SetShown(hasDE)
    roll.tie:ClearAllPoints()
    roll.tie:SetPoint("RIGHT", s.open and roll.stop or (hasDE and roll.de or roll.allPass), "LEFT", -6, 0)

    local notes = {}
    local passed = {}
    for _, name in pairs(s.passed) do passed[#passed + 1] = name:match("^(%S+)") or name end
    table.sort(passed)
    if #passed > 0 then notes[#notes + 1] = "Passed: " .. table.concat(passed, ", ") end
    if s.only then
        local m = ns.FindMember(s.only)
        notes[#notes + 1] = "Waiting for " .. (m and m.name or s.only) .. " to roll again"
    end
    if s.ignored > 0 then notes[#notes + 1] = ("%d roll(s) with another range ignored"):format(s.ignored) end
    roll.note:SetText(table.concat(notes, ". "))
end

local function UpdateTimer()
    local s = ns.session
    if not s or not roll then return end
    if s.open then
        local left = s.ends - GetTime()
        if left <= 0 then
            ns.StopRoll()
            roll.timer:SetText("|cffff8080Closed|r")
        else
            roll.timer:SetText(("%d s"):format(math.ceil(left)))
        end
    else
        roll.timer:SetText("|cffff8080Closed|r")
    end
end

local function BuildRoll()
    roll = Window("OKSLootRollFrame", "roll", 330, 200, "Loot", 260, 80)

    roll.icon = roll:CreateTexture(nil, "ARTWORK")
    roll.icon:SetSize(28, 28)
    roll.icon:SetPoint("TOPLEFT", 10, -28)
    roll.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    roll.iconBorder = S.IconBorder(roll, roll.icon)

    local itemBtn = CreateFrame("Button", nil, roll)
    itemBtn:SetPoint("LEFT", roll.icon, "RIGHT", 8, 0)
    itemBtn:SetSize(230, 28)
    roll.item = S.Text(itemBtn, "GameFontHighlight")
    roll.item:SetPoint("LEFT")
    roll.item:SetWidth(230)
    itemBtn:SetScript("OnEnter", function(self)
        if ns.session then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(ns.session.link)
            GameTooltip:Show()
        end
    end)
    itemBtn:SetScript("OnLeave", GameTooltip_Hide)
    -- Same tooltip when hovering the icon.
    local iconBtn = CreateFrame("Button", nil, roll)
    iconBtn:SetAllPoints(roll.icon)
    iconBtn:SetScript("OnEnter", itemBtn:GetScript("OnEnter"))
    iconBtn:SetScript("OnLeave", GameTooltip_Hide)

    roll.timer = S.Text(roll, "GameFontHighlight", "RIGHT")
    roll.timer:SetPoint("TOPRIGHT", -12, -36)

    local hy = -64
    local function Head(text, x, w, j)
        local t = S.Text(roll, "GameFontDisableSmall", j)
        t:SetPoint("TOPLEFT", x, hy)
        t:SetWidth(w)
        t:SetText(text)
    end
    Head("Player", 14, 120)
    Head("Option", 136, 70)
    Head("+1s", 206, 34, "CENTER")
    Head("Roll", 240, 34, "CENTER")

    roll.rows = {}
    for i = 1, MAX_ROLL_ROWS do
        local row = CreateFrame("Button", nil, roll, S.TEMPLATE)
        row:SetSize(310, ROW_H)
        row:SetPoint("TOPLEFT", 10, hy - 14 - (i - 1) * (ROW_H + 2))
        S.Flat(row)
        row.name = S.Text(row); row.name:SetPoint("LEFT", 4, 0); row.name:SetWidth(120)
        row.cat = S.Text(row); row.cat:SetPoint("LEFT", 126, 0); row.cat:SetWidth(70)
        row.plus = S.Text(row, nil, "CENTER"); row.plus:SetPoint("LEFT", 196, 0); row.plus:SetWidth(34)
        row.roll = S.Text(row, nil, "CENTER"); row.roll:SetPoint("LEFT", 230, 0); row.roll:SetWidth(34)
        row.flag = S.Text(row, nil, "RIGHT"); row.flag:SetPoint("RIGHT", -4, 0); row.flag:SetWidth(44)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self, button)
            if not self.r then return end
            if button == "RightButton" then
                if roll.selectedKey == self.r.key then roll.selectedKey, roll.manualSelect = nil, nil end
                ns.RemoveRoll(self.r.key)
                return
            end
            roll.selectedKey = self.r.key; roll.manualSelect = true; RefreshRoll()
        end)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("Left click: select. Right click: reroll for this player only (whisper + popup).", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row:Hide()
        roll.rows[i] = row
    end
    roll.empty = S.Text(roll, "GameFontDisableSmall", "CENTER")
    roll.empty:SetPoint("TOP", 0, hy - 18)
    roll.empty:SetText("Waiting for rolls...")

    roll.note = S.Text(roll, "GameFontDisableSmall")
    roll.note:SetPoint("BOTTOMLEFT", 12, 36)
    roll.note:SetWidth(306)

    roll.award = S.Button(roll, "Award", 150, 20, function()
        local r = Selected()
        if r then ns.Award(r.name, r.id, roll.plusToggle:GetChecked(), r.roll) end
    end, "Give the item to the selected player (master loot if the corpse is open, otherwise trade it).", true)
    roll.award:SetPoint("BOTTOMLEFT", 10, 10)

    roll.plusToggle = S.Toggle(roll, "+1", nil)
    roll.plusToggle:SetPoint("LEFT", roll.award, "RIGHT", 10, 0)

    roll.stop = S.Button(roll, "Stop", 50, 20, function() ns.StopRoll() end, "Close the roll now.")
    roll.stop:SetPoint("BOTTOMRIGHT", -10, 10)

    roll.allPass = S.Button(roll, "No winner", 66, 20, function() ns.NoWinner("pass") end,
        "Nobody gets it: log it as All passed and end the roll.")
    roll.allPass:SetPoint("BOTTOMRIGHT", -10, 10)
    roll.de = S.Button(roll, "DE", 30, 20, function() ns.NoWinner("de") end,
        "Give it to your disenchanter (set in Options) and log it as Disenchanted.")
    roll.de:SetPoint("RIGHT", roll.allPass, "LEFT", -6, 0)

    roll.tie = S.Button(roll, "Reroll tie", 70, 20, function() ns.RerollTie() end,
        "Announce the tie and let the tied players roll again.")
    roll.tie:SetPoint("RIGHT", roll.stop, "LEFT", -6, 0)

    local acc = 0
    roll:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.2 then return end
        acc = 0
        UpdateTimer()
    end)
    roll:SetScript("OnHide", function()
        if ns.session then ns.CancelRoll() end   -- closing the window cancels the roll
    end)
end

function ns.ShowRollWindow()
    if not roll then BuildRoll() end
    roll.selectedKey = nil
    roll.manualSelect = false
    roll.plusToggle:SetChecked(ns.db.addPlusOne)
    roll:Show()
    UpdateTimer()
    RefreshRoll()
end

---------------------------------------------------------------------------
-- Main window
---------------------------------------------------------------------------
local main
local VISIBLE = 16
local NAME_W, COL_W = 216, 62     -- wide enough for the Consumables tab: one width on every tab

local function PoolOptions()
    local list = {}
    for _, o in ipairs(ns.db.options) do if o.plus then list[#list + 1] = o end end
    return list
end

local function PlusRows()
    local seen, list = {}, {}
    local function add(name, class)
        local key = ns.Key(name)
        if not key or seen[key] then return end
        seen[key] = true
        list[#list + 1] = { name = name, class = class }
    end
    for _, m in ipairs(ns.Roster()) do add(m.name, m.class) end
    local stored = {}
    for name, e in pairs(ns.db.plusOnes) do if next(e) then stored[#stored + 1] = name end end
    table.sort(stored)
    for _, name in ipairs(stored) do add(name) end
    return list
end

local RefreshMain

local function RefreshPlus()
    local pp = main.plusPane
    local cols = PoolOptions()
    for c = 1, ns.MAX_OPTIONS do
        local h = pp.heads[c]
        if cols[c] then
            h:SetText(cols[c].label); h:SetTextColor(unpack(OptionColor(cols[c].id))); h:Show()
        else
            h:Hide()
        end
    end
    local list = PlusRows()
    pp.offset = math.max(0, math.min(pp.offset or 0, #list - VISIBLE))
    for i = 1, VISIBLE do
        local row, e = pp.rows[i], list[i + pp.offset]
        if e then
            row.name:SetText(e.name)
            row.who = e.name
            row.name:SetTextColor(ClassColor(e.class))
            for c = 1, ns.MAX_OPTIONS do
                local cell = row.cells[c]
                if cols[c] then
                    local n = ns.GetPlus(e.name, cols[c].id)
                    cell.who, cell.id, cell.label = e.name, cols[c].id, cols[c].label
                    cell.text:SetText(n > 0 and n or "|cff5555550|r")
                    cell:Show()
                else
                    cell:Hide()
                end
            end
            row:Show()
        else
            row:Hide()
        end
    end
    pp.empty:SetShown(#list == 0)
    pp.nopool:SetShown(#cols == 0)
end

local function RefreshHistory()
    local hp = main.histPane
    local raids = ns.Raids()
    hp.raidIndex = math.max(1, math.min(hp.raidIndex or 1, #raids))
    local r = raids[hp.raidIndex]
    hp.prev:SetEnabled(hp.raidIndex < #raids)
    hp.next:SetEnabled(hp.raidIndex > 1)
    if r then
        hp.raidLabel:SetText(("%s  %s  (%d items)"):format(r.day, r.zone, #r.items))
    else
        hp.raidLabel:SetText("Nothing awarded yet.")
    end
    local items = r and r.items or {}
    hp.offset = math.max(0, math.min(hp.offset or 0, #items - VISIBLE))
    for i = 1, VISIBLE do
        local row, e = hp.rows[i], items[i + hp.offset]
        if e then
            row.e = e
            row.when:SetText(date("%H:%M", e.t))
            row.item:SetText(e.link)
            row.who:SetText(e.name ~= "" and e.name or "|cff888888-|r")
            local c = ns.OptionById(e.id) and OptionColor(e.id) or S.TEXT
            if e.id == "pass" or e.id == "de" then c = { 0.6, 0.6, 0.6 } end
            if e.id == "log" or e.id == "undo" then c = { 1, 0.6, 0.4 } end
            row.cat:SetText((e.label or ns.LabelFor(e.id)) .. (e.plus == 1 and " +1" or ""))
            row.cat:SetTextColor(c[1], c[2], c[3])
            row.roll:SetText(e.roll and e.roll > 0 and e.roll or "")
            row:Show()
        else
            row.e = nil
            row:Hide()
        end
    end
end

local function RefreshOptions()
    local op = main.optPane
    local opts = ns.db.options
    for i = 1, ns.MAX_OPTIONS do
        local row, o = op.rows[i], opts[i]
        if o then
            row.id = o.id
            row.num:SetText(i .. ".")
            if not row.label:HasFocus() then row.label:SetText(o.label) end
            if not row.max:HasFocus() then row.max:SetText(o.max) end
            row.plus:SetChecked(o.plus)
            row.up:SetShown(i > 1)
            row.down:SetShown(i < #opts)
            row:Show()
        else
            row:Hide()
        end
    end
    op.add:SetEnabled(#opts < ns.MAX_OPTIONS)
    op.warn:SetChecked(ns.db.raidWarning)
    op.alt:SetChecked(ns.db.altClick)
    op.key:SetText(ns.RollKeyText())
    op.popup:SetChecked(ns.db.popup)
    op.plusDefault:SetChecked(ns.db.addPlusOne)
    if not op.secs:HasFocus() then op.secs:SetText(ns.db.rollSeconds) end
    if not op.de:HasFocus() then op.de:SetText(ns.db.disenchanter or "") end
    op.minimap:SetChecked(ns.db.minimap)
    if not op.rank:HasFocus() then op.rank:SetText(ns.db.officerRank or 0) end
    local names = {}
    for i = 0, ns.db.officerRank or 0 do names[#names + 1] = ns.RankName(i) end
    op.rankNames:SetText(table.concat(names, ", "))

    for i = 1, 8 do
        local r, name = op.offRows[i], ns.db.officers[i]
        if name then r.name:SetText(name); r.who = name; r:Show() else r:Hide() end
    end
    op.noOff:SetShown(#ns.db.officers == 0)
    if ns.lastSync then
        op.syncNote:SetText(("Last data from %s at %s"):format(ns.lastSync.from, date("%H:%M", ns.lastSync.at)))
    else
        op.syncNote:SetText("")
    end
end

local function RefreshRaider()
    local rp = main.raiderPane
    rp.minimap:SetChecked(ns.db.minimap)
    local officer = ns.AmOfficer()
    rp.ml:SetShown(officer)
    if officer then
        rp.warn:SetChecked(ns.db.raidWarning)
        rp.alt:SetChecked(ns.db.altClick)
        rp.key:SetText(ns.RollKeyText())
        rp.plusDefault:SetChecked(ns.db.addPlusOne)
        if not rp.secs:HasFocus() then rp.secs:SetText(ns.db.rollSeconds) end
        if not rp.de:HasFocus() then rp.de:SetText(ns.db.disenchanter or "") end
    end
    local parts = {}
    for _, o in ipairs(ns.db.options) do
        parts[#parts + 1] = ("%s: /roll %d%s"):format(o.label, o.max, o.plus and " (+1)" or "")
    end
    rp.opts:SetText(table.concat(parts, "\n"))
    if ns.lastSync then
        rp.sync:SetText(("Last data from %s at %s"):format(ns.lastSync.from, date("%H:%M", ns.lastSync.at)))
    else
        rp.sync:SetText("")
    end
end

RefreshMain = function()
    if not main or not main:IsShown() then return end
    local officer, edit = ns.AmOfficer(), ns.CanEdit()
    local master = ns.CanOptions()   -- Options: the Guild Master and the officers only
    for name, pane in pairs(main.panes) do
        pane:SetShown(main.tab == name and not (name == "options" and not master))
        main.tabs[name]:SetSelected(main.tab == name)
    end
    main.raiderPane:SetShown(main.tab == "options" and not master)
    for _, b in ipairs(main.plusPane.editButtons) do b:SetShown(edit) end
    main.plusPane.readOnly:SetShown(not edit)
    main.plusPane.readOnly:SetText(officer and ns.WhyNoEdit() or "Read only. The loot officers keep these numbers.")
    for _, b in ipairs(main.histPane.editButtons) do b:SetShown(edit) end
    main.tabs.options.text:SetText(master and "Options" or "Settings")
    main.ver:SetText((ns.IsMasterLooter() and "Master looter" or officer and "Loot officer" or "Raider, read only") .. "  v" .. ns.version)
    if main.tab == "plus" then RefreshPlus()
    elseif main.tab == "history" then RefreshHistory()
    elseif main.tab == "cons" then if ns.RefreshCons then ns.RefreshCons() end
    elseif master then RefreshOptions()
    else RefreshRaider() end
end

ns.OnDataChanged = function()
    RefreshRoll()
    RefreshMain()
end

local function TextDialog(title, text, onAccept)
    if not main.dialog then
        local d = CreateFrame("Frame", nil, main, S.TEMPLATE)
        d:SetPoint("CENTER")
        d:SetSize(340, 160)
        d:SetFrameLevel(main:GetFrameLevel() + 20)
        d:EnableMouse(true)
        S.Flat(d); S.Fill(d, S.BG); S.Shadow(d)
        d.title = S.Text(d, "GameFontNormal"); d.title:SetPoint("TOPLEFT", 10, -8)
        local sf = CreateFrame("ScrollFrame", nil, d, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 10, -28); sf:SetPoint("BOTTOMRIGHT", -30, 36)
        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true); eb:SetAutoFocus(true); eb:SetFontObject(ChatFontNormal); eb:SetWidth(290)
        eb:SetScript("OnEscapePressed", function() d:Hide() end)
        sf:SetScrollChild(eb)
        d.eb = eb
        d.ok = S.Button(d, "OK", 70, 20, function() if d.onAccept then d.onAccept(eb:GetText()) end d:Hide() end, nil, true)
        d.ok:SetPoint("BOTTOMRIGHT", -10, 10)
        d.cancel = S.Button(d, "Close", 70, 20, function() d:Hide() end)
        d.cancel:SetPoint("RIGHT", d.ok, "LEFT", -6, 0)
        main.dialog = d
    end
    local d = main.dialog
    d.title:SetText(title)
    d.eb:SetText(text or "")
    d.eb:HighlightText()
    d.onAccept = onAccept
    d.ok:SetShown(onAccept ~= nil)
    d:Show()
end

StaticPopupDialogs.OKSLOOT_RESET = {
    text = "Reset every OKS Loot +1 to 0?",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function() if ns.ResetPlus() then ns.Print("All +1s reset.") end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs.OKSLOOT_REMOVE = {
    text = "Remove %s from the +1 table?",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function(self, who) if ns.RemovePlayer(who) then ns.Print(who .. " removed from the +1 table.") end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs.OKSLOOT_RESTORE = {
    text = "Put %s back in the +1 table with the +1s they had?",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function(self, data)
        if data and not ns.RestorePlayer(data) then ns.Print("Nothing to give back: they already have these +1s.") end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs.OKSLOOT_UNDO = {
    text = "Undo this award and give back its +1?\n%s",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function(self, data) if data then ns.UndoAward(data) end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

local function PostPlus()
    local cols = PoolOptions()
    local parts = {}
    for _, e in ipairs(PlusRows()) do
        local nums, total = {}, 0
        for c, o in ipairs(cols) do
            nums[c] = ns.GetPlus(e.name, o.id); total = total + nums[c]
        end
        if total > 0 then parts[#parts + 1] = (e.name:match("^(%S+)") or e.name) .. " " .. table.concat(nums, "/") end
    end
    if #parts == 0 then ns.Print("Nobody has a +1 yet."); return end
    local labels = {}
    for c, o in ipairs(cols) do labels[c] = o.label end
    ns.Say("+1s (" .. table.concat(labels, "/") .. "):")
    local line = ""
    for _, p in ipairs(parts) do
        if #line + #p + 2 > 240 then ns.Say(line); line = "" end
        line = line == "" and p or (line .. ", " .. p)
    end
    if line ~= "" then ns.Say(line) end
end

local function BuildPlusPane(pp)
    local top = 0
    local ph = S.Text(pp, "GameFontDisableSmall")
    ph:SetPoint("TOPLEFT", 14, top); ph:SetText("Player")
    pp.heads = {}
    for c = 1, ns.MAX_OPTIONS do
        local h = S.Text(pp, "GameFontHighlightSmall", "CENTER")
        h:SetPoint("TOPLEFT", 10 + NAME_W + (c - 1) * (COL_W + 2), top); h:SetWidth(COL_W)
        pp.heads[c] = h
    end
    pp.rows = {}
    for i = 1, VISIBLE do
        local row = CreateFrame("Frame", nil, pp, S.TEMPLATE)
        row:SetSize(NAME_W + ns.MAX_OPTIONS * (COL_W + 2), ROW_H)
        row:SetPoint("TOPLEFT", 10, top - 14 - (i - 1) * (ROW_H + 2))
        S.Flat(row)
        row.name = S.Text(row); row.name:SetPoint("LEFT", 4, 0); row.name:SetWidth(NAME_W - 6)
        local nb = CreateFrame("Button", nil, row)      -- right click the name: remove the player
        nb:SetSize(NAME_W - 4, ROW_H); nb:SetPoint("LEFT", 2, 0)
        nb:RegisterForClicks("RightButtonUp")
        nb:SetScript("OnClick", function()
            if not row.who then return end
            if not ns.CanEdit() then ns.Print(ns.WhyNoEdit()); return end
            StaticPopup_Show("OKSLOOT_REMOVE", row.who, nil, row.who)
        end)
        nb:SetScript("OnEnter", function(self)
            if not (row.who and ns.CanEdit()) then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(row.who, 1, 1, 1)
            GameTooltip:AddLine("Right click: remove from the +1 table (alts, people who left). Logged in History.", nil, nil, nil, true)
            GameTooltip:Show()
        end)
        nb:SetScript("OnLeave", GameTooltip_Hide)
        row.cells = {}
        for c = 1, ns.MAX_OPTIONS do
            local b = CreateFrame("Button", nil, row)
            b:SetSize(COL_W, ROW_H)
            b:SetPoint("LEFT", NAME_W + (c - 1) * (COL_W + 2), 0)
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            b.text = S.Text(b, "GameFontHighlightSmall", "CENTER"); b.text:SetAllPoints()
            b:SetScript("OnClick", function(self, button)
                if self.who and ns.CanEdit() then ns.AdjustPlus(self.who, self.id, button == "RightButton" and -1 or 1) end
            end)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText((self.label or "") .. " +1s", 1, 1, 1)
                if ns.CanEdit() then GameTooltip:AddLine("Left click: +1. Right click: -1. Each change is logged in History.", nil, nil, nil, true) end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", GameTooltip_Hide)
            row.cells[c] = b
        end
        row:Hide()
        pp.rows[i] = row
    end
    pp:EnableMouseWheel(true)
    pp:SetScript("OnMouseWheel", function(_, d) pp.offset = math.max(0, (pp.offset or 0) - d * 3); RefreshMain() end)
    pp.empty = S.Text(pp, "GameFontDisableSmall", "CENTER")
    pp.empty:SetPoint("TOP", 0, top - 30)
    pp.empty:SetText("No players yet. Join a group or award an item.")
    pp.nopool = S.Text(pp, "GameFontDisableSmall", "CENTER")
    pp.nopool:SetPoint("TOP", 0, top - 50)
    pp.nopool:SetText("No loot option has a +1 pool. Turn one on in Options.")

    local post = S.Button(pp, "Post to raid", 84, 20, PostPlus, "Post everyone's +1s in raid or party chat.")
    post:SetPoint("BOTTOMLEFT", 10, 10)
    local exp = S.Button(pp, "Export", 60, 20, function()
        TextDialog("Copy this (Ctrl+C)", ns.Export(), nil)
    end, "Copy the +1s as text.")
    exp:SetPoint("LEFT", post, "RIGHT", 6, 0)
    local imp = S.Button(pp, "Import", 60, 20, function()
        TextDialog("Paste an export (Ctrl+V), then OK", "", function(text)
            local ok, res = ns.Import(text)
            if ok then ns.Print(("Imported %d players."):format(res)) else ns.Print(res) end
        end)
    end, "Replace all +1s with an export.")
    imp:SetPoint("LEFT", exp, "RIGHT", 6, 0)
    local reset = S.Button(pp, "Reset +1s", 70, 20, function() StaticPopup_Show("OKSLOOT_RESET") end,
        "Set every +1 back to 0, for example at the start of a new tier.")
    reset:SetPoint("BOTTOMRIGHT", -10, 10)
    pp.editButtons = { post, exp, imp, reset }
    pp.readOnly = S.Text(pp, "GameFontDisableSmall")
    pp.readOnly:SetPoint("BOTTOMLEFT", 12, 14)
    pp.readOnly:SetText("Read only. The loot officers keep these numbers.")
end

local function BuildHistoryPane(hp)
    hp.prev = S.Button(hp, "<", 24, 20, function() hp.raidIndex = (hp.raidIndex or 1) + 1; hp.offset = 0; RefreshMain() end, "Older raid")
    hp.prev:SetPoint("TOPLEFT", 10, 2)
    hp.next = S.Button(hp, ">", 24, 20, function() hp.raidIndex = (hp.raidIndex or 1) - 1; hp.offset = 0; RefreshMain() end, "Newer raid")
    hp.next:SetPoint("LEFT", hp.prev, "RIGHT", 4, 0)
    hp.raidLabel = S.Text(hp, "GameFontHighlight")
    hp.raidLabel:SetPoint("LEFT", hp.next, "RIGHT", 10, 0)

    local top = -28
    hp.rows = {}
    for i = 1, VISIBLE do
        local row = CreateFrame("Button", nil, hp, S.TEMPLATE)
        row:SetSize(NAME_W + ns.MAX_OPTIONS * (COL_W + 2), ROW_H)
        row:SetPoint("TOPLEFT", 10, top - (i - 1) * (ROW_H + 2))
        S.Flat(row)
        row:RegisterForClicks("RightButtonUp")
        row.when = S.Text(row, "GameFontDisableSmall"); row.when:SetPoint("LEFT", 4, 0); row.when:SetWidth(36)
        row.item = S.Text(row); row.item:SetPoint("LEFT", 42, 0); row.item:SetWidth(180)
        row.who = S.Text(row); row.who:SetPoint("LEFT", 226, 0); row.who:SetWidth(120)
        row.cat = S.Text(row); row.cat:SetPoint("LEFT", 350, 0); row.cat:SetWidth(90)
        row.roll = S.Text(row, nil, "RIGHT"); row.roll:SetPoint("RIGHT", -6, 0); row.roll:SetWidth(30)
        row:SetScript("OnClick", function(self)
            if self.e and ns.CanEdit() and self.e.id == "log" and self.e.had then
                StaticPopup_Show("OKSLOOT_RESTORE", self.e.name or "?", nil, self.e)
            elseif self.e and ns.CanEdit() and self.e.id ~= "log" and self.e.id ~= "undo" then
                StaticPopup_Show("OKSLOOT_UNDO", ("%s to %s"):format(self.e.link or "?", self.e.name or "?"), nil, self.e)
            end
        end)
        row:SetScript("OnEnter", function(self)
            if not self.e then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.e.link and self.e.link:find("|Hitem:", 1, true) then GameTooltip:SetHyperlink(self.e.link) end
            if self.e.id == "log" then
                GameTooltip:SetText(self.e.link or "", 1, 1, 1, 1, true)       -- the whole line, it can be long
                if (self.e.name or "") ~= "" then GameTooltip:AddLine(self.e.name, 0.9, 0.8, 0.5) end
            end
            GameTooltip:AddLine(" ")
            local function names(list)
                local out = {}
                for n in (list or ""):gmatch("[^,]+") do out[#out + 1] = n end
                return #out > 0 and table.concat(out, ", ") or nil
            end
            local p, q = names(self.e.passed), names(self.e.silent)
            if p then GameTooltip:AddLine("Passed: " .. p, 0.9, 0.9, 0.9, true) end
            if q then GameTooltip:AddLine("No answer: " .. q, 1, 0.6, 0.4, true) end
            if not p and not q and self.e.passed == nil then
                GameTooltip:AddLine("No pass info (older entry).", 0.5, 0.5, 0.5, true)
            end
            if self.e.id == "log" and self.e.had and ns.CanEdit() then
                GameTooltip:AddLine("Right click to give these +1s back.", 0.4, 0.9, 0.4, true)
            end
            GameTooltip:AddLine(("Logged by %s.%s"):format(self.e.by or "?", (ns.CanEdit() and self.e.id ~= "log" and self.e.id ~= "undo") and " Right click to undo." or ""), 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row:Hide()
        hp.rows[i] = row
    end
    hp:EnableMouseWheel(true)
    hp:SetScript("OnMouseWheel", function(_, d) hp.offset = math.max(0, (hp.offset or 0) - d * 3); RefreshMain() end)

    local post = S.Button(hp, "Post raid to chat", 110, 20, function()
        local raids = ns.Raids()
        local r = raids[hp.raidIndex or 1]
        if not r then return end
        ns.Say(("Loot %s %s:"):format(r.day, r.zone))
        for i = #r.items, 1, -1 do
            local e = r.items[i]
            if (e.name or "") == "" then
                ns.Say(("%s - %s"):format(e.link or "?", e.label or "?"))
            else
                ns.Say(("%s - %s (%s)"):format(e.link or "?", e.name, e.label or "?"))
            end
        end
    end, "Post this raid's loot in raid or party chat.")
    post:SetPoint("BOTTOMLEFT", 10, 10)
    hp.editButtons = { post }
end

local function Toggle(parent, label, x, y, onClick)
    local t = S.Toggle(parent, label, onClick)
    t:SetPoint("TOPLEFT", x, y)
    return t
end

local function BuildOptionsPane(op)
    local h1 = S.Text(op, "GameFontNormal")
    h1:SetPoint("TOPLEFT", 10, 0)
    h1:SetText("Loot options (top wins first). Pass is always there.")
    local hdr = S.Text(op, "GameFontDisableSmall")
    hdr:SetPoint("TOPLEFT", 34, -18)
    hdr:SetText("Name                                      /roll           +1 pool")

    op.rows = {}
    for i = 1, ns.MAX_OPTIONS do
        local row = CreateFrame("Frame", nil, op)
        row:SetSize(500, 20)
        row:SetPoint("TOPLEFT", 10, -32 - (i - 1) * 24)
        row.num = S.Text(row, "GameFontHighlightSmall"); row.num:SetPoint("LEFT", 0, 0)
        row.label = Edit(row, 150, function(text) return ns.SetOptionLabel(row.id, text) end)
        row.label:SetPoint("LEFT", 22, 0)
        row.label.restore = function() local o = ns.OptionById(row.id); return o and o.label or "" end
        row.max = Edit(row, 54, function(text) return ns.SetOptionMax(row.id, text) end, true)
        row.max:SetPoint("LEFT", row.label, "RIGHT", 10, 0)
        row.max.restore = function() local o = ns.OptionById(row.id); return o and o.max or "" end
        row.plus = S.Toggle(row, "", function(_, on) ns.SetOptionPlus(row.id, on) end)
        row.plus:SetPoint("LEFT", row.max, "RIGHT", 22, 0)
        row.up = S.IconButton(row, "up", function() ns.MoveOption(row.id, -1) end, "Move up (wins earlier).", "Move up")
        row.up:SetPoint("LEFT", row.plus, "RIGHT", 34, 0)
        row.down = S.IconButton(row, "down", function() ns.MoveOption(row.id, 1) end, "Move down.", "Move down")
        row.down:SetPoint("LEFT", row.up, "RIGHT", 4, 0)
        row.del = S.IconButton(row, "x", function()
            local ok, err = ns.RemoveOption(row.id)
            if not ok and err then ns.Print(err) end
        end, "Delete this option. Its +1s stay saved.", "Delete")
        row.del:SetPoint("LEFT", row.down, "RIGHT", 10, 0)
        row:Hide()
        op.rows[i] = row
    end
    local y = -32 - ns.MAX_OPTIONS * 24 - 4
    op.add = S.Button(op, "Add option", 84, 20, function()
        local o, err = ns.AddOption()
        if not o and err then ns.Print(err) end
    end)
    op.add:SetPoint("TOPLEFT", 32, y)
    local def = S.Button(op, "Default options", 100, 20, function() ns.ResetOptions() end,
        "MS Need 100, MS Greed 99, OS Need 98, OS Greed 97, all with +1s.")
    def:SetPoint("LEFT", op.add, "RIGHT", 6, 0)

    y = y - 34
    local h2 = S.Text(op, "GameFontNormal")
    h2:SetPoint("TOPLEFT", 10, y)
    h2:SetText("Settings")
    op.warn = Toggle(op, "Announce roll-outs as raid warnings", 14, y - 20, function(_, on) ns.db.raidWarning = on end)
    op.alt = Toggle(op, "Key+click an item to roll it out", 14, y - 40, function(_, on) ns.db.altClick = on end)
    op.key = S.Button(op, "Alt", 70, 18, function() ns.NextRollKey(); RefreshMain() end,
        "The roll-out key, for the master looter only. Click to change it: Alt, Ctrl, Shift or two of them. Ctrl+click also opens the dressing room and Shift+click links the item, so Alt is the safest.")
    op.key:SetPoint("TOPLEFT", 196, y - 40)
    op.popup = Toggle(op, "Show the roll popup when someone rolls out", 14, y - 60, function(_, on) ns.db.popup = on end)
    op.plusDefault = Toggle(op, "+1 switched on when awarding", 14, y - 80, function(_, on) ns.db.addPlusOne = on end)
    op.minimap = Toggle(op, "Minimap button", 14, y - 100, function(_, on) ns.SetMinimap(on) end)
    local secsLabel = S.Text(op, "GameFontHighlightSmall")
    secsLabel:SetPoint("TOPLEFT", 280, y - 20)
    secsLabel:SetText("Roll time (sec)")
    op.secs = Edit(op, 40, function(text)
        local n = tonumber(text)
        if not n or n < 5 or n > 300 then return false, "Roll time: 5 to 300 seconds." end
        ns.db.rollSeconds = math.floor(n)
        return true
    end, true)
    op.secs:SetPoint("LEFT", secsLabel, "RIGHT", 8, 0)
    op.secs.restore = function() return ns.db.rollSeconds end
    local test = S.Button(op, "Test popup", 80, 20, function() ns.TestPopup() end, "Show the raider roll popup.")
    test:SetPoint("TOPLEFT", 280, y - 44)
    local vers = S.Button(op, "Raid versions", 90, 20, function() ns.CheckVersions() end,
        "Ask everyone in your group which OKS Loot version they have. The answer is printed in chat after a few seconds.")
    vers:SetPoint("LEFT", test, "RIGHT", 6, 0)
    local deLabel = S.Text(op, "GameFontHighlightSmall")
    deLabel:SetPoint("TOPLEFT", 280, y - 74)
    deLabel:SetText("Disenchanter")
    op.de = Edit(op, 130, function(text)
        ns.db.disenchanter = ns.Clean(text or "")
        return true
    end)
    op.de:SetPoint("LEFT", deLabel, "RIGHT", 8, 0)
    op.de.restore = function() return ns.db.disenchanter or "" end

    y = y - 128
    local h3 = S.Text(op, "GameFontNormal")
    h3:SetPoint("TOPLEFT", 10, y)
    h3:SetText("Loot officers")
    local rankLabel = S.Text(op, "GameFontHighlightSmall")
    rankLabel:SetPoint("LEFT", h3, "RIGHT", 16, 0)
    rankLabel:SetText("Guild ranks 0 to")
    op.rank = Edit(op, 26, function(text) return ns.SetOfficerRank(text) end, true)
    op.rank:SetPoint("LEFT", rankLabel, "RIGHT", 6, 0)
    op.rank.restore = function() return ns.db.officerRank or 0 end
    op.rankNames = S.Text(op, "GameFontDisableSmall")
    op.rankNames:SetPoint("LEFT", op.rank, "RIGHT", 8, 0)
    op.rankNames:SetWidth(260)
    local note = S.Text(op, "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", 10, y - 16)
    note:SetWidth(500)
    note:SetText("Guild Master, officers and the names below see Options. Only the Guild Master and guild officers change this list. Extra loot officers by name:")
    op.offName = Edit(op, 150, function() return true end)
    op.offName:SetPoint("TOPLEFT", 14, y - 34)
    local add = S.Button(op, "Add", 44, 20, function()
        local ok, err = ns.AddOfficer(op.offName:GetText() or "")
        if not ok then ns.Print(err) else op.offName:SetText("") end
    end)
    add:SetPoint("LEFT", op.offName, "RIGHT", 6, 0)
    local target = S.Button(op, "Add target", 70, 20, function()
        local name = UnitIsPlayer("target") and ns.FullName("target")
        if name then
            local ok, err = ns.AddOfficer(name)
            if not ok then ns.Print(err) end
        end
    end, "Add the player you have targeted.")
    target:SetPoint("LEFT", add, "RIGHT", 6, 0)
    local ask = S.Button(op, "Ask for data", 84, 20, function() ns.RequestSync() end,
        "Ask the officers for their latest +1s and history.")
    ask:SetPoint("LEFT", target, "RIGHT", 6, 0)
    op.syncNote = S.Text(op, "GameFontDisableSmall")
    op.syncNote:SetPoint("LEFT", ask, "RIGHT", 8, 0)

    op.offRows = {}
    for i = 1, 8 do
        local r = CreateFrame("Frame", nil, op, S.TEMPLATE)
        r:SetSize(150, ROW_H)
        r:SetPoint("TOPLEFT", 14 + ((i - 1) % 3) * 160, y - 60 - math.floor((i - 1) / 3) * (ROW_H + 2))
        S.Flat(r)
        r.name = S.Text(r); r.name:SetPoint("LEFT", 4, 0); r.name:SetWidth(126)
        r.del = S.IconButton(r, "x", function()
            local ok, err = ns.RemoveOfficer(r.who)
            if not ok then ns.Print(err) end
        end)
        r.del:SetPoint("RIGHT", -2, 0)
        r:Hide()
        op.offRows[i] = r
    end
    op.noOff = S.Text(op, "GameFontDisableSmall")
    op.noOff:SetPoint("TOPLEFT", 14, y - 62)
    op.noOff:SetText("No extra names. Guild ranks above are officers.")
end

local function BuildMain()
    local width = 20 + NAME_W + ns.MAX_OPTIONS * (COL_W + 2)
    main = Window("OKSLootMainFrame", "main", width, 545, "Loot", -200, 40)
    main.baseWidth = width
    main.tab = "plus"

    main.ver = S.Text(main, "GameFontDisableSmall", "RIGHT")
    main.ver:SetPoint("RIGHT", main.close, "LEFT", -6, 0)
    main.ver:SetText("v" .. ns.version)

    main.panes, main.tabs = {}, {}
    local prev
    for _, t in ipairs({ { "plus", "+1s" }, { "history", "History" }, { "cons", "Consumables" }, { "options", "Options" } }) do
        local key = t[1]
        local tab = S.Tab(main, t[2], function() main.tab = key; RefreshMain() end)
        if prev then tab:SetPoint("LEFT", prev, "RIGHT", 4, 0) else tab:SetPoint("TOPLEFT", 8, -28) end
        prev = tab
        main.tabs[key] = tab
        local pane = CreateFrame("Frame", nil, main)
        pane:SetPoint("TOPLEFT", 0, -58)
        pane:SetPoint("BOTTOMRIGHT", 0, 0)
        main.panes[key] = pane
    end
    main.plusPane, main.histPane, main.optPane = main.panes.plus, main.panes.history, main.panes.options
    BuildPlusPane(main.plusPane)
    BuildHistoryPane(main.histPane)
    BuildOptionsPane(main.optPane)
    if ns.BuildConsPane then ns.BuildConsPane(main.panes.cons) end

    -- Raider settings: only what a raider needs. Loot options come from the officers.
    local rp = CreateFrame("Frame", nil, main)
    rp:SetPoint("TOPLEFT", 0, -58)
    rp:SetPoint("BOTTOMRIGHT", 0, 0)
    main.raiderPane = rp
    local h = S.Text(rp, "GameFontNormal"); h:SetPoint("TOPLEFT", 10, 0); h:SetText("Settings")
    -- No switch for the roll popup here: raiders always get it.
    rp.minimap = Toggle(rp, "Minimap button", 14, -20, function(_, on) ns.SetMinimap(on) end)
    local test = S.Button(rp, "Test popup", 80, 20, function() ns.TestPopup() end, "Show the roll popup.")
    test:SetPoint("TOPLEFT", 14, -46)
    local h2 = S.Text(rp, "GameFontNormal"); h2:SetPoint("TOPLEFT", 10, -104); h2:SetText("Loot options (set by the loot officers)")
    rp.opts = S.Text(rp, "GameFontHighlightSmall"); rp.opts:SetPoint("TOPLEFT", 14, -122); rp.opts:SetWidth(400)

    -- Loot officers who run the loot: their own roll-out settings (not the shared loot options).
    local ml = CreateFrame("Frame", nil, rp)
    ml:SetPoint("TOPLEFT", 0, -240)
    ml:SetPoint("BOTTOMRIGHT", 0, 40)
    rp.ml = ml
    local h3 = S.Text(ml, "GameFontNormal"); h3:SetPoint("TOPLEFT", 10, 0); h3:SetText("When you run the loot")
    rp.warn = Toggle(ml, "Announce roll-outs as raid warnings", 14, -20, function(_, on) ns.db.raidWarning = on end)
    rp.alt = Toggle(ml, "Key+click an item to roll it out", 14, -40, function(_, on) ns.db.altClick = on end)
    rp.key = S.Button(ml, "Alt", 70, 18, function() ns.NextRollKey(); RefreshMain() end,
        "The roll-out key, for the master looter only. Click to change it: Alt, Ctrl, Shift or two of them. Ctrl+click also opens the dressing room and Shift+click links the item, so Alt is the safest.")
    rp.key:SetPoint("TOPLEFT", 196, -40)
    rp.plusDefault = Toggle(ml, "+1 switched on when awarding", 14, -60, function(_, on) ns.db.addPlusOne = on end)
    local sl = S.Text(ml, "GameFontHighlightSmall"); sl:SetPoint("TOPLEFT", 280, -20); sl:SetText("Roll time (sec)")
    rp.secs = Edit(ml, 40, function(text)
        local n = tonumber(text)
        if not n or n < 5 or n > 300 then return false, "Roll time: 5 to 300 seconds." end
        ns.db.rollSeconds = math.floor(n)
        return true
    end, true)
    rp.secs:SetPoint("LEFT", sl, "RIGHT", 8, 0)
    rp.secs.restore = function() return ns.db.rollSeconds end
    local dl = S.Text(ml, "GameFontHighlightSmall"); dl:SetPoint("TOPLEFT", 280, -44); dl:SetText("Disenchanter")
    rp.de = Edit(ml, 130, function(text) ns.db.disenchanter = ns.Clean(text or ""); return true end)
    rp.de:SetPoint("LEFT", dl, "RIGHT", 8, 0)
    rp.de.restore = function() return ns.db.disenchanter or "" end
    local ask = S.Button(rp, "Get latest data", 100, 20, function() ns.RequestSync() end,
        "Ask the loot officers for the latest +1s, history and loot options.")
    ask:SetPoint("BOTTOMLEFT", 10, 10)
    rp.sync = S.Text(rp, "GameFontDisableSmall"); rp.sync:SetPoint("LEFT", ask, "RIGHT", 8, 0)
    rp:Hide()

    main:SetScript("OnShow", RefreshMain)
    main:RegisterEvent("GROUP_ROSTER_UPDATE")
    main:SetScript("OnEvent", RefreshMain)
end

function ns.ToggleMain(tab)
    if not main then BuildMain() end
    if tab then
        main.tab = tab
        if main:IsShown() then RefreshMain() else main:Show() end
        return
    end
    if main:IsShown() then main:Hide() else main:Show() end
end

function OKSLoot_OnCompartmentClick()
    ns.ToggleMain()
end
