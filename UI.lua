-- UI.lua: the master looter's roll window, and the main window with three
-- tabs: +1s, History (per raid) and Options (loot options, settings, officers).
local ADDON, ns = ...
local S = ns.Style

local ROW_H = 18
local MAX_ROLL_ROWS = 25
local AskReroll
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
    -- The roll window sits a layer above the main window, and a click brings a
    -- window to the front, so two windows never draw through each other.
    f:SetFrameStrata(key == "roll" and "DIALOG" or "HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    local function Save(self)
        local p, _, rp, x, y = self:GetPoint(1)
        if p then ns.db.pos[key] = { p, rp, x, y } end
    end
    f:SetScript("OnDragStart", function(self)
        if ns.db.lockWindows then return end
        self.moving = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self.moving = nil
        self:StopMovingOrSizing()
        Save(self)
    end)
    local function Place(self)
        local pos = ns.db.pos[key]
        self:ClearAllPoints()
        if pos then self:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else self:SetPoint("CENTER", dx, dy) end
    end
    Place(f)
    -- Back where you left it every time it opens.
    f:SetScript("OnShow", function(self) Place(self); if self.Raise then self:Raise() end end)
    f:SetScript("OnHide", function(self)
        if self.moving then self.moving = nil; self:StopMovingOrSizing(); Save(self) end
    end)
    S.Flat(f)
    S.Fill(f, S.BG)
    S.Shadow(f)
    f.title = S.Text(f, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 10, -8)
    f.title:SetText("|cffffd100OKS|r " .. title)
    f.close = S.CloseButton(f, function() f:Hide() end)
    f.close:SetPoint("TOPRIGHT", S.look == "wow" and -2 or -6, S.look == "wow" and -2 or -6)
    -- Escape closes the main window, never the roll window: a running roll must not
    -- vanish (for everyone) because of a stray key press.
    if key ~= "roll" then tinsert(UISpecialFrames, name) end
    f:Hide()
    return f
end

-- A flat one-line edit box. onCommit(text) returns ok, err; on error the old text comes back.
local function Edit(parent, width, onCommit, numeric)
    -- wow look: the game's own input box
    local wow = S.look == "wow"
    local e = CreateFrame("EditBox", nil, parent, wow and "InputBoxTemplate" or S.TEMPLATE)
    e:SetSize(width, 18)
    e:SetAutoFocus(false)
    e:SetFontObject(GameFontHighlightSmall)
    e:SetTextInsets(4, 4, 0, 0)
    if numeric then e:SetNumeric(true) end
    if not wow then
        S.Flat(e)
        S.Fill(e, { 0.03, 0.035, 0.04, 1 })
    end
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
    if not wow then
        e:SetScript("OnEditFocusGained", function(self) S.Edge(self, S.ACCENT) end)
        e:HookScript("OnEditFocusLost", function(self) S.Edge(self, S.EDGE) end)
    end
    return e
end

ns.EditBox = Edit

---------------------------------------------------------------------------
-- Soft reserves window: paste the softres.it export, Import, Clear.
---------------------------------------------------------------------------
local srWin
local function RefreshSR()
    if not srWin then return end
    local players, items, at = ns.SR.Count()
    -- each +1 table has its own list: say which table this one belongs to
    srWin.table:SetText("Table: " .. ns.TableName())
    local tbl = "|cffffd100" .. ns.TableName() .. "|r: "
    if items > 0 then
        srWin.status:SetText(tbl .. ("|cff40ff40loaded,|r %d players, %d items%s."):format(players, items,
            at and date and (", imported " .. date("%d/%m %H:%M", at)) or ""))
    else
        srWin.status:SetText(tbl .. "no soft reserves loaded.")
    end
    srWin.clear:SetEnabled(items > 0)
    -- a loaded list is shown; the paste box comes back with "Paste a new list"
    if items == 0 then srWin.paste = true end
    local listView = items > 0 and not srWin.paste
    srWin.hold:SetShown(not listView)
    srWin.import:SetShown(not listView)
    srWin.listHold:SetShown(listView)
    srWin.swap:SetShown(items > 0)
    srWin.swap:SetText(listView and "Paste a new list" or "Show the list")
    if listView then
        local lines = {}
        for _, r in ipairs(ns.SR.List()) do
            lines[#lines + 1] = ("|cffffd100%s|r |cff999999(%d)|r\n   %s"):format(r.name, r.n, r.who)
        end
        srWin.listText:SetText(table.concat(lines, "\n"))
        local h = srWin.listText.GetStringHeight and srWin.listText:GetStringHeight() or 0
        srWin.listChild:SetHeight(math.max(148, (tonumber(h) or 0) + 8))
    end
end
ns.RefreshSR = RefreshSR

function ns.ShowSR()
    if not srWin then
        srWin = Window("OKSLootSRFrame", "sr", 440, 326, "Soft reserves", 0, 60)
        local f = srWin
        -- which +1 table the list belongs to: pick it here, same as on the +1s tab
        f.table = S.Button(f, "Table: Main", 250, 20, function(self)
            if MenuUtil and MenuUtil.CreateContextMenu then
                S.Menu(self, function(_, root)
                    root:CreateTitle("Soft reserves of table")
                    for _, t in ipairs(ns.db.tables) do
                        local st = ns.db.srBy and ns.db.srBy[t.id]
                        local n = st and st.players or 0
                        root:CreateButton((t.id == ns.db.activeTable and "|cff40ff40" or "") .. t.name .. "|r"
                            .. (n > 0 and ("  |cff999999(%d players)|r"):format(n) or "  |cff999999(empty)|r"),
                            function() ns.SetActiveTable(t.id) end)
                    end
                end)
            else
                local _, i = ns.TableById(ns.db.activeTable)
                ns.SetActiveTable(ns.db.tables[(i or 0) % #ns.db.tables + 1].id)
            end
        end, "Each +1 table has its own soft reserves. Pick the table of tonight's raid: this is the same pick as the Table button on the +1s tab, so the +1s switch with it.")
        f.table:SetPoint("TOPLEFT", 12, -30)
        f.status = S.Text(f, "GameFontHighlightSmall")
        f.status:SetPoint("TOPLEFT", 12, -58)
        local help = S.Text(f, "GameFontDisableSmall")
        help:SetPoint("TOPLEFT", 12, -76)
        help:SetWidth(416)
        help:SetJustifyH("LEFT")
        if help.SetWordWrap then help:SetWordWrap(true) end
        help:SetText("On softres.it open your raid, copy the CSV export (the Gargul export also works), click in the box, paste with Ctrl+V and click Import. A new import replaces the old list. Raiders can whisper you !sr, or type !sr in raid chat, and get a whisper with what they reserved.")
        local hold = CreateFrame("Frame", nil, f, S.TEMPLATE)
        hold:SetPoint("TOPLEFT", 12, -124)
        hold:SetSize(416, 156)
        S.Flat(hold)
        S.Fill(hold, { 0.03, 0.035, 0.04, 1 })
        local scroll = CreateFrame("ScrollFrame", nil, hold)
        scroll:SetPoint("TOPLEFT", 4, -4)
        scroll:SetPoint("BOTTOMRIGHT", -4, 4)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        box:SetFontObject(GameFontHighlightSmall)
        box:SetWidth(404)
        if box.SetMaxLetters then box:SetMaxLetters(0) end
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        scroll:SetScrollChild(box)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, d)
            local max = (self.GetVerticalScrollRange and self:GetVerticalScrollRange()) or 0
            local now = (self.GetVerticalScroll and self:GetVerticalScroll()) or 0
            self:SetVerticalScroll(math.max(0, math.min(max, now - d * 30)))
        end)
        hold:EnableMouse(true)
        hold:SetScript("OnMouseDown", function() box:SetFocus() end)
        f.box = box
        f.hold = hold
        -- the loaded list: item, how many reserves, who. Mouse wheel scrolls.
        local lh = CreateFrame("Frame", nil, f, S.TEMPLATE)
        lh:SetPoint("TOPLEFT", 12, -124)
        lh:SetSize(416, 156)
        S.Flat(lh)
        S.Fill(lh, { 0.03, 0.035, 0.04, 1 })
        local ls = CreateFrame("ScrollFrame", nil, lh)
        ls:SetPoint("TOPLEFT", 4, -4)
        ls:SetPoint("BOTTOMRIGHT", -4, 4)
        local child = CreateFrame("Frame", nil, ls)
        child:SetSize(404, 148)
        ls:SetScrollChild(child)
        local lt = S.Text(child, "GameFontHighlightSmall")
        lt:SetPoint("TOPLEFT", 2, -2)
        lt:SetWidth(398)
        lt:SetJustifyH("LEFT")
        if lt.SetJustifyV then lt:SetJustifyV("TOP") end
        if lt.SetWordWrap then lt:SetWordWrap(true) end
        ls:EnableMouseWheel(true)
        ls:SetScript("OnMouseWheel", function(self, d)
            local max = (self.GetVerticalScrollRange and self:GetVerticalScrollRange()) or 0
            local now = (self.GetVerticalScroll and self:GetVerticalScroll()) or 0
            self:SetVerticalScroll(math.max(0, math.min(max, now - d * 30)))
        end)
        f.listHold, f.listChild, f.listText = lh, child, lt
        f.import = S.Button(f, "Import", 80, 20, function()
            local players, items = ns.SR.Import(box:GetText() or "")
            if not players then ns.Print(items); return end
            box:SetText("")
            box:ClearFocus()
            f.paste = nil
            ns.Print(("Soft reserves imported: %d players, %d items."):format(players, items))
            RefreshSR()
        end, "Read the pasted text. It replaces the list you had.")
        f.import:SetPoint("BOTTOMLEFT", 12, 12)
        f.clear = S.Button(f, "Clear", 60, 20, function() ns.SR.Clear(); RefreshSR() end,
            "Throw the soft reserve list away, for example after the raid.")
        f.clear:SetPoint("BOTTOMLEFT", 98, 12)
        f.swap = S.Button(f, "Paste a new list", 120, 20, function() f.paste = not f.paste; RefreshSR() end,
            "Switch between the list of who reserved what and the box for pasting a new softres.it export.")
        f.swap:SetPoint("BOTTOMRIGHT", -12, 12)
    end
    srWin.paste = nil
    srWin:Show()
    RefreshSR()
end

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
    -- Only the icon carries the quality colour; the window keeps its plain edge.
    S.Edge(roll, S.EDGE)
    if qr then
        roll.iconBorder:SetColor(qr, qg, qb)
    else
        roll.iconBorder:SetColor(S.EDGE[1], S.EDGE[2], S.EDGE[3])
    end

    local list = ns.SortedRolls()
    -- Hidden rolls: while the roll is open the master looter sees no more than the raid.
    local hiding = ns.RollsHidden()
    local answered = hiding and list or nil
    if hiding then list = {} end
    roll.list = list
    -- Follow the top roll until the master looter picks someone by hand.
    if not roll.manualSelect or not Selected() then
        roll.manualSelect = false
        roll.selectedKey = list[1] and list[1].key or nil
    end

    local anyTie = false
    -- Under the rolls: who passed, and once the roll is closed who gave no answer.
    local ghosts = {}
    for key, name in pairs(s.passed) do
        if not s.rolls[key] then ghosts[#ghosts + 1] = { name = name, state = hiding and "Answered" or "Passed" } end
    end
    for _, r in ipairs(answered or {}) do ghosts[#ghosts + 1] = { name = r.name, state = "Answered" } end
    if not s.open and not s.only then
        local _, silent = ns.PassInfo(s)
        for _, name in ipairs(silent) do ghosts[#ghosts + 1] = { name = name, state = "Timed out" } end
    end
    table.sort(ghosts, function(a, b)
        if a.state ~= b.state then return a.state < b.state end
        return a.name < b.name
    end)
    for i = 1, MAX_ROLL_ROWS do
        local row, r = roll.rows[i], list[i]
        local g = not r and ghosts[i - #list]
        if r then
            row.r = r
            row.ghostKey = nil
            row.name:SetText(r.name)
            row.name:SetTextColor(ClassColor(r.class))
            local c = OptionColor(r.id)
            row.cat:SetText(ns.LabelFor(r.id))
            row.cat:SetTextColor(c[1], c[2], c[3])
            row.plus:SetText(r.hasPool and (r.plus > 0 and ("+" .. r.plus) or "0") or "")
            row.roll:SetText(r.roll)
            row.flag:SetText(r.tie and "|cffff6060tie|r" or (r.late and "|cffff9050late|r")
                or (r.sr and ("|cff40ff40SR" .. (r.sr > 1 and ((r.n or 1) < r.sr and s.open
                    and (" " .. (r.n or 1) .. "/" .. r.sr) or (" x" .. r.sr)) or "") .. "|r")) or (s.owns and s.owns[r.key] and "|cffffb060has it|r")
                or (r.rerolled and "|cff999999rerolled|r" or ""))
            if r.tie then anyTie = true end
            local sel = r.key == roll.selectedKey
            S.Fill(row, sel and { 0.2, 0.17, 0.13, 1 } or S.PANEL)
            S.Edge(row, sel and S.ACCENT or S.EDGE)
            row:Show()
        elseif g then
            row.r = nil
            row.ghostKey = ns.Key(g.name)
            local m = ns.FindMember(g.name)
            local cr, cg, cb = ClassColor(m and m.class)
            row.name:SetText(g.name)
            row.name:SetTextColor(cr * 0.65, cg * 0.65, cb * 0.65)
            row.cat:SetText(g.state)
            if g.state == "Passed" then row.cat:SetTextColor(0.6, 0.6, 0.6)
            elseif g.state == "Answered" then row.cat:SetTextColor(0.55, 0.75, 1)
            else row.cat:SetTextColor(1, 0.56, 0.38) end
            row.plus:SetText("")
            row.roll:SetText("")
            row.flag:SetText(s.owns and s.owns[row.ghostKey] and "|cffffb060has it|r" or "")
            S.Fill(row, { S.PANEL[1] * 0.7, S.PANEL[2] * 0.7, S.PANEL[3] * 0.7, S.PANEL[4] })
            S.Edge(row, S.EDGE)
            row:Show()
        else
            row.r = nil
            row:Hide()
        end
    end
    local shown = math.min(#list + #ghosts, MAX_ROLL_ROWS)
    roll.empty:SetShown(shown == 0)
    roll.empty:SetText(s.open and (s.staged and ("Waiting for %s rolls..."):format(ns.db.options[s.stage] and ns.db.options[s.stage].label or "") or "Waiting for rolls...")
        or (s.allIn and "Everyone passed." or "Time is up. Nobody rolled."))
    -- One option at a time: a button for the next option once this one is closed.
    local nextOpt = ns.NextStageOption and ns.NextStageOption()
    local extra = nextOpt and 26 or 0
    roll.extra = extra
    roll.next:SetShown(nextOpt ~= nil)
    if nextOpt then roll.next:SetText(("Roll %s now"):format(nextOpt.label)) end
    roll.note:ClearAllPoints()
    roll.note:SetPoint("BOTTOMLEFT", 12, 36 + extra)
    roll:SetHeight(134 + extra + math.max(1, shown) * (ROW_H + 2))

    local sel = Selected()
    roll.award:SetEnabled(sel ~= nil)
    -- Can the item be handed over right now (boss loot window open, player eligible)?
    -- If not the button turns grey and says "trade": it still records the award.
    local direct = sel and ns.GiveFromCorpse(s.link, sel.name, true) or false
    roll.award.direct = direct
    roll.award:SetText(sel and ("Award to " .. (sel.name:match("^(%S+)") or sel.name) .. (direct and "" or " (trade)")) or "Award")
    if sel then
        local c = direct and S.BTN_TEXT or { 0.6, 0.6, 0.6 }
        roll.award.text:SetTextColor(c[1], c[2], c[3])
        S.Select(roll.award, direct, S.GOLD)
    end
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
    -- Still waited for while the roll is open. Passes and timeouts are rows in the list.
    if s.open and not s.only then
        local _, silent = ns.PassInfo(s)
        local quiet = {}
        for _, name in ipairs(silent) do quiet[#quiet + 1] = name:match("^(%S+)") or name end
        if #quiet > 8 then
            local n = #quiet - 8
            quiet = { unpack(quiet, 1, 8) }
            quiet[#quiet + 1] = "+" .. n
        end
        if #quiet > 0 then notes[#notes + 1] = "Waiting for: " .. table.concat(quiet, ", ") end
    end
    if s.only then
        local m = ns.FindMember(s.only)
        notes[#notes + 1] = "Waiting for " .. (m and m.name or s.only) .. " to roll again"
    end
    if s.sr and ns.SR then notes[#notes + 1] = "Soft reserved by: " .. ns.SR.Text(s.itemID) end
    if s.ignored > 0 then notes[#notes + 1] = ("%d roll(s) with another range ignored"):format(s.ignored) end
    roll.note:SetText(table.concat(notes, ". "))
    -- A long note wraps: the window grows so it never covers the rows.
    local nh = roll.note.GetStringHeight and roll.note:GetStringHeight()
    if type(nh) == "number" and nh > 12 then
        roll:SetHeight(134 + (roll.extra or 0) + math.max(1, shown) * (ROW_H + 2) + math.ceil(nh - 12))
    end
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
    roll = Window("OKSLootRollFrame", "roll", 330, 200, "Raid", 260, 80)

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
            if not self.r then
                -- A Passed or Timed out row: right click gives that player the popup again.
                if button == "RightButton" and self.ghostKey then AskReroll(self.ghostKey, self.name:GetText(), false) end
                return
            end
            if button == "RightButton" then
                if roll.selectedKey == self.r.key then roll.selectedKey, roll.manualSelect = nil, nil end
                AskReroll(self.r.key, self.r.name, true)
                return
            end
            roll.selectedKey = self.r.key; roll.manualSelect = true; RefreshRoll()
        end)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.r then
                GameTooltip:AddLine("Left click: select. Right click: reroll for this player only (whisper + popup).", 1, 1, 1, true)
            else
                GameTooltip:AddLine("Right click: show the roll popup to this player again, for them only (whisper + popup).", 1, 1, 1, true)
            end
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
    roll.award:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.direct then
            GameTooltip:SetText("Award", 1, 1, 1)
            GameTooltip:AddLine("Gives the item to the selected player from the boss loot window and records it.", nil, nil, nil, true)
        else
            GameTooltip:SetText("Award, then trade", 1, 1, 1)
            GameTooltip:AddLine("The item cannot be handed over from here: the boss loot window is closed, the item is not in it, or the player cannot receive it. Open the boss loot and the button lights up. Clicking now only records the award (history and +1); you then trade the item yourself.", nil, nil, nil, true)
        end
        GameTooltip:Show()
    end)
    roll.award:SetScript("OnLeave", GameTooltip_Hide)

    roll.plusToggle = S.Toggle(roll, "+1", nil)
    roll.plusToggle:SetPoint("LEFT", roll.award, "RIGHT", 10, 0)

    roll.next = S.Button(roll, "Roll next", 170, 20, function() ns.NextStage() end,
        "Roll this item out again for the next loot option, with its own countdown in chat. The rolls you already have stay in the list.")
    roll.next:SetPoint("BOTTOMLEFT", 10, 36)
    roll.next:Hide()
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
    -- Only the x cancels a running roll, and it asks first. Escape, hiding the
    -- interface or anything else that hides the window leaves the roll alone.
    roll.close:SetScript("OnClick", function()
        if ns.session then StaticPopup_Show("OKSLOOT_CANCELROLL") else roll:Hide() end
    end)
end

-- again: bring a running roll's window back without touching the selection.
function ns.ShowRollWindow(again)
    if not roll then BuildRoll() end
    if not again then
        roll.selectedKey = nil
        roll.manualSelect = false
        roll.plusToggle:SetChecked(ns.db.addPlusOne)
    end
    roll:Show()
    UpdateTimer()
    RefreshRoll()
end

---------------------------------------------------------------------------
-- Main window
---------------------------------------------------------------------------
local main
local VISIBLE = 25     -- rows on the +1s and History tabs: a 20 man raid fits without scrolling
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
    pp.table:SetText("Table: " .. ns.TableName())
    local list = PlusRows()
    pp.offset = math.max(0, math.min(pp.offset or 0, #list - VISIBLE))
    pp.bar:Update(pp.offset, VISIBLE, #list)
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
    -- One list per +1 table, newest first. The table shown follows the table in use
    -- until you pick another one here.
    local tb = hp.tableId
    if tb ~= "all" and not ns.TableById(tb) then tb = ns.db.activeTable end
    local items = ns.HistoryOf(tb)
    hp.shownTable = tb
    hp.pick:SetText("Table: " .. (tb == "all" and "All tables" or ns.TableName(tb)))
    hp.raidLabel:SetText(#items == 0 and "Nothing here yet." or ("%d lines"):format(#items))
    hp.offset = math.max(0, math.min(hp.offset or 0, #items - VISIBLE))
    hp.bar:Update(hp.offset, VISIBLE, #items)
    for i = 1, VISIBLE do
        local row, e = hp.rows[i], items[i + hp.offset]
        if e then
            row.e = e
            row.when:SetText(date("%d/%m %H:%M", e.t))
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
    ns.Presets()
    op.preset:SetText(ns.db.preset and (ns.db.preset .. (ns.PresetChanged() and " *" or "")) or "Pick a preset")
    op.warn:SetChecked(ns.db.raidWarning)
    op.key:Refresh()
    op.popup:SetChecked(ns.db.popup)
    op.board:SetChecked(ns.db.board)
    op.hide:SetChecked(ns.db.hideRolls)
    op.staged:SetChecked(ns.db.staged and true or false)
    op.bisTip:SetChecked(ns.db.bisTooltip and true or false)
    op.plusDefault:SetChecked(ns.db.addPlusOne)
    if not op.secs:HasFocus() then op.secs:SetText(ns.db.rollSeconds) end
    if not op.de:HasFocus() then op.de:SetText(ns.db.disenchanter or "") end
    op.auto:Refresh()
    op.simple:Refresh()
    op.minimap:SetChecked(ns.db.minimap)
    op.lock:SetChecked(ns.db.lockWindows)
    op.look:SetText(ns.LookText())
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
    rp.lock:SetChecked(ns.db.lockWindows)
    rp.board:SetChecked(ns.db.board)
    rp.bisTip:SetChecked(ns.db.bisTooltip and true or false)
    rp.look:SetText(ns.LookText())
    local officer = ns.AmOfficer()
    rp.ml:SetShown(officer)
    if officer then
        rp.warn:SetChecked(ns.db.raidWarning)
        rp.key:Refresh()
        rp.plusDefault:SetChecked(ns.db.addPlusOne)
        if not rp.secs:HasFocus() then rp.secs:SetText(ns.db.rollSeconds) end
        if not rp.de:HasFocus() then rp.de:SetText(ns.db.disenchanter or "") end
        rp.auto:Refresh()
        rp.simple:Refresh()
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
    local real = ns.AmOfficerReal()
    main.memberView:SetShown(real)
    main.memberView.text:SetText(ns.viewAsMember and "Back to officer view" or "Member view")
    main.ver:SetText((ns.viewAsMember and "|cffffd100Member view|r" or ns.IsMasterLooter() and "Master looter" or officer and "Loot officer" or "Raider, read only") .. "  v" .. ns.version)
    if main.tab == "plus" then RefreshPlus()
    elseif main.tab == "history" then RefreshHistory()
    elseif main.tab == "cons" then if ns.RefreshCons then ns.RefreshCons() end
    elseif main.tab == "ench" then if ns.RefreshEnch then ns.RefreshEnch() end
    elseif main.tab == "bis" then if ns.RefreshBis then ns.RefreshBis() end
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

-- The look changes when the windows are built again, so offer a reload.
local LOOK_NAMES = { auto = "Auto", wow = "WoW", flat = "Flat" }
function ns.LookText() return "Look: " .. (LOOK_NAMES[ns.db.look] or "Auto") end
local function SetLook(look)
    ns.db.look = look
    RefreshMain()
    if ns.Style.Resolve(ns.db.look) ~= ns.Style.look then StaticPopup_Show("OKSLOOT_LOOK") end
end
-- A list to pick from (a dropdown). Without the menu API a click steps to the next look.
local function NextLook(self)
    if MenuUtil and MenuUtil.CreateContextMenu then
        S.Menu(self, function(_, root)
            root:CreateTitle("Look")
            for _, k in ipairs({ "auto", "wow", "flat" }) do
                local text = k == "auto" and "Auto (Flat with EllesmereUI, else WoW)" or k == "wow" and "WoW (the game's own look)" or "Flat (the EllesmereUI look)"
                if root.CreateRadio then
                    root:CreateRadio(text, function() return (ns.db.look or "auto") == k end, function() SetLook(k) end)
                else
                    root:CreateButton(((ns.db.look or "auto") == k and "|cff40ff40" or "") .. text, function() SetLook(k) end)
                end
            end
        end)
        return
    end
    local order = { auto = "wow", wow = "flat", flat = "auto" }
    SetLook(order[ns.db.look] or "wow")
end
local LOOK_TIP = "Click to pick the look from a list. WoW: the game's own look. Flat: the EllesmereUI look. Auto: Flat when EllesmereUI is loaded, else WoW. Needs a reload."
StaticPopupDialogs.OKSLOOT_LOOK = {
    text = "Reload the interface now to change the look?",
    button1 = YES or "Yes", button2 = "Later",
    OnAccept = function() ReloadUI() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
-- Export and Import of the +1 table in use, as text. They live in Options / Settings.
local function ExportImport(parent)
    local exp = S.Button(parent, "Export", 60, 20, function()
        TextDialog("Copy this (Ctrl+C)", ns.Export(), nil)
    end, "Copy the +1s of the table in use as text.")
    local imp = S.Button(parent, "Import", 60, 20, function()
        TextDialog("Paste an export (Ctrl+V), then OK", "", function(text)
            local ok, res = ns.Import(text)
            if ok then ns.Print(("Imported %d players."):format(res)) else ns.Print(res) end
        end)
    end, "Replace the +1s of the table in use with an export.")
    imp:SetPoint("LEFT", exp, "RIGHT", 6, 0)
    return exp, imp
end

StaticPopupDialogs.OKSLOOT_DELTABLE = {
    text = "Remove the +1 table %s? Its +1s move to History.",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function(self, id)
        local ok, err = ns.RemoveTable(id)
        if not ok then ns.Print(err) end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
-- Right click on a player in the roll window: ask before their roll is thrown away.
local rerollKey
StaticPopupDialogs.OKSLOOT_REROLL = {
    text = "%s",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function()
        if rerollKey then ns.RemoveRoll(rerollKey) end
        rerollKey = nil
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
function AskReroll(key, name, hasRoll)
    rerollKey = key
    name = name or key
    StaticPopup_Show("OKSLOOT_REROLL", hasRoll
        and ("Remove %s's roll and let them roll again?"):format(name)
        or ("Show the roll popup to %s again?"):format(name))
end

StaticPopupDialogs.OKSLOOT_CANCELROLL = {
    text = "Cancel this roll for everyone?\nThe item is not given to anyone and the popups close.",
    button1 = "Cancel the roll", button2 = "Keep rolling",
    OnAccept = function() ns.CancelRoll() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs.OKSLOOT_RESET = {
    text = "Reset the +1 table %s to 0?\nIts +1s move to History, where you can read them and put them back.",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function() if ns.ResetPlus() then ns.Print("Table reset. Its +1s are in History.") end end,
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
    pp.bar = S.ScrollBar(pp, VISIBLE * (ROW_H + 2) - 2, function(o) pp.offset = o; RefreshMain() end)
    pp.bar:SetPoint("TOPRIGHT", -1, top - 14)
    pp.empty = S.Text(pp, "GameFontDisableSmall", "CENTER")
    pp.empty:SetPoint("TOP", 0, top - 30)
    pp.empty:SetText("No players yet. Join a group or award an item.")
    pp.nopool = S.Text(pp, "GameFontDisableSmall", "CENTER")
    pp.nopool:SetPoint("TOP", 0, top - 50)
    pp.nopool:SetText("No loot option has a +1 pool. Turn one on in Options.")

    local post = S.Button(pp, "Post to raid", 84, 20, PostPlus, "Post everyone's +1s in raid or party chat.")
    post:SetPoint("BOTTOMLEFT", 10, 10)
    local vers = S.Button(pp, "Check versions", 100, 20, function() ns.CheckVersions() end,
        "Ask everyone in your group which OKS Raid version they have (the guild when you are not in a group). The answer is printed in chat after a few seconds.")
    vers:SetPoint("LEFT", post, "RIGHT", 6, 0)
    local reset = S.Button(pp, "Reset table", 76, 20, function() StaticPopup_Show("OKSLOOT_RESET", ns.TableName()) end,
        "Start of the raid week: set this table back to 0. Its +1s move to History, where a right click puts them back.")
    reset:SetPoint("BOTTOMRIGHT", -10, 10)
    -- Which +1 table: one per raid group (Raid 1, Raid 2, 20 man...). Everyone can
    -- look at any table; the master looter's pick is the one the raid uses.
    pp.table = S.Button(pp, "Table: Main", 250, 20, function(self)
        local function ask(title, text, fn)
            TextDialog(title, text, function(t)
                local ok, err = fn((t or ""):gsub("\n", " "))
                if not ok then ns.Print(err) end
            end)
        end
        if MenuUtil and MenuUtil.CreateContextMenu then
            S.Menu(self, function(_, root)
                root:CreateTitle("+1 tables")
                for _, t in ipairs(ns.db.tables) do
                    root:CreateButton((t.id == ns.db.activeTable and "|cff40ff40" or "") .. t.name, function() ns.SetActiveTable(t.id) end)
                end
                if ns.CanOptions() then
                    root:CreateDivider()
                    root:CreateButton("New table...", function()
                        ask("Name of the new table, then OK", "", function(name)
                            local id, err = ns.AddTable(name)
                            if id then ns.SetActiveTable(id) end
                            return id, err
                        end)
                    end)
                    root:CreateButton("Rename this table...", function()
                        ask("New name, then OK", ns.TableName(), function(name) return ns.RenameTable(ns.db.activeTable, name) end)
                    end)
                    if ns.db.activeTable ~= "main" then
                        root:CreateButton("Remove this table", function()
                            StaticPopup_Show("OKSLOOT_DELTABLE", ns.TableName(), nil, ns.db.activeTable)
                        end)
                    end
                end
            end)
        else
            -- No menu API: each click steps to the next table. /okl table does the rest.
            local _, i = ns.TableById(ns.db.activeTable)
            ns.SetActiveTable(ns.db.tables[(i or 0) % #ns.db.tables + 1].id)
        end
    end, "Each raid group has its own +1 table. Click to look at another one. The master looter's pick is the table the raid uses, and everyone's window follows it. Officers add, rename and remove tables here.")
    pp.table:SetPoint("RIGHT", reset, "LEFT", -8, 0)
    pp.editButtons = { post, vers, reset }
    pp.readOnly = S.Text(pp, "GameFontDisableSmall")
    pp.readOnly:SetPoint("BOTTOMLEFT", 12, 14)
    pp.readOnly:SetText("Read only. The loot officers keep these numbers.")
end

local function BuildHistoryPane(hp)
    -- Which +1 table's history: a list to pick from, the table in use by default.
    hp.pick = S.Button(hp, "Table: Main", 250, 20, function(self)
        local function set(id) hp.tableId = id; hp.offset = 0; RefreshMain() end
        if MenuUtil and MenuUtil.CreateContextMenu then
            S.Menu(self, function(_, root)
                root:CreateTitle("History of")
                for _, t in ipairs(ns.db.tables) do
                    root:CreateButton((t.id == hp.shownTable and "|cff40ff40" or "") .. t.name, function() set(t.id) end)
                end
                root:CreateDivider()
                root:CreateButton((hp.shownTable == "all" and "|cff40ff40" or "") .. "All tables", function() set("all") end)
            end)
        else
            -- No menu API: each click steps to the next table, then All tables.
            local _, i = ns.TableById(hp.shownTable)
            local nxt = i and ns.db.tables[i + 1]
            set(nxt and nxt.id or (i and "all") or ns.db.tables[1].id)
        end
    end, "Show the history of one +1 table: what was awarded and every change by hand. It follows the table in use until you pick another one.")
    hp.pick:SetPoint("TOPLEFT", 10, 2)
    hp.raidLabel = S.Text(hp, "GameFontDisableSmall")
    hp.raidLabel:SetPoint("LEFT", hp.pick, "RIGHT", 10, 0)

    local top = -28
    hp.rows = {}
    for i = 1, VISIBLE do
        local row = CreateFrame("Button", nil, hp, S.TEMPLATE)
        row:SetSize(NAME_W + ns.MAX_OPTIONS * (COL_W + 2), ROW_H)
        row:SetPoint("TOPLEFT", 10, top - (i - 1) * (ROW_H + 2))
        S.Flat(row)
        row:RegisterForClicks("RightButtonUp")
        row.when = S.Text(row, "GameFontDisableSmall"); row.when:SetPoint("LEFT", 4, 0); row.when:SetWidth(70)
        row.item = S.Text(row); row.item:SetPoint("LEFT", 78, 0); row.item:SetWidth(180)
        row.who = S.Text(row); row.who:SetPoint("LEFT", 262, 0); row.who:SetWidth(120)
        row.cat = S.Text(row); row.cat:SetPoint("LEFT", 386, 0); row.cat:SetWidth(90)
        row.roll = S.Text(row, nil, "RIGHT"); row.roll:SetPoint("RIGHT", -6, 0); row.roll:SetWidth(30)
        row:SetScript("OnClick", function(self)
            if self.e and ns.CanEdit() and self.e.id == "log" and self.e.had then
                StaticPopup_Show("OKSLOOT_RESTORE", (self.e.name or "") ~= "" and self.e.name or "everyone on that list", nil, self.e)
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
            if self.e.tb and #ns.db.tables > 1 and ns.TableById(self.e.tb) then
                GameTooltip:AddLine("Table: " .. ns.TableName(self.e.tb), 0.6, 0.8, 1)
            end
            if self.e.id == "log" and self.e.had and self.e.had:find("=", 1, true) then
                -- a table that was reset: what everyone had
                local snap, n = ns.DecodePlus(self.e.had) or {}, 0
                local names = {}
                for name in pairs(snap) do names[#names + 1] = name end
                table.sort(names)
                for _, name in ipairs(names) do
                    n = n + 1
                    if n <= 30 then
                        local parts = {}
                        for _, o in ipairs(ns.db.options) do
                            if snap[name][o.id] then parts[#parts + 1] = o.label .. " " .. snap[name][o.id] end
                        end
                        GameTooltip:AddDoubleLine(name, table.concat(parts, ", "), 1, 1, 1, 0.8, 0.8, 0.8)
                    end
                end
                if n > 30 then GameTooltip:AddLine(("...and %d more"):format(n - 30), 0.6, 0.6, 0.6) end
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
    hp.bar = S.ScrollBar(hp, VISIBLE * (ROW_H + 2) - 2, function(o) hp.offset = o; RefreshMain() end)
    hp.bar:SetPoint("TOPRIGHT", -1, top)

    local post = S.Button(hp, "Post", 60, 20, function()
        local list, title = ns.HistoryToPost(hp.shownTable)
        if #list == 0 then return ns.Print("Nothing to post: no loot in this list yet.") end
        ns.Say(title)
        for i = #list, 1, -1 do
            local e = list[i]
            if (e.name or "") == "" then
                ns.Say(("%s - %s"):format(e.link or "?", e.label or "?"))
            else
                ns.Say(("%s - %s (%s)"):format(e.link or "?", e.name, e.label or "?"))
            end
        end
    end, "Post the loot of the table you are looking at in raid or party chat: everything awarded since that table was last reset. With All tables: the newest raid day.")
    post:SetPoint("BOTTOMLEFT", 10, 10)
    hp.editButtons = { post }
end

local function Toggle(parent, label, x, y, onClick)
    local t = S.Toggle(parent, label, onClick)
    t:SetPoint("TOPLEFT", x, y)
    return t
end

-- A block heading with a thin line under it, so a page reads in blocks.
local function Section(parent, title, x, y, width)
    local h = S.Text(parent, "GameFontNormal")
    h:SetPoint("TOPLEFT", x, y)
    h:SetText(title)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.3)
    line:SetPoint("TOPLEFT", x, y - 15)
    line:SetSize(width, 1)
    return h
end

local function Label(parent, text, x, y)
    local t = S.Text(parent, "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", x, y)
    t:SetText(text)
    return t
end

-- Pick one of a few choices from a list ({ key, text } each). Without the
-- game's menu it falls back to stepping to the next choice.
local function ChoiceMenu(owner, title, choices, current, set, cycle)
    if MenuUtil and MenuUtil.CreateContextMenu then
        S.Menu(owner, function(_, root)
            root:CreateTitle(title)
            for _, c in ipairs(choices) do
                local key, text = c[1], c[2]
                if root.CreateRadio then
                    root:CreateRadio(text, function() return current() == key end, function() set(key); RefreshMain() end)
                else
                    root:CreateButton((current() == key and "|cff40ff40" or "") .. text, function() set(key); RefreshMain() end)
                end
            end
        end)
        return
    end
    cycle()
    RefreshMain()
end

-- "Auto give loot up to [Blue] to [name]": for whoever is the master looter.
local function AutoLootRow(parent, x, y)
    local row = {}
    row.on = Toggle(parent, "Auto give loot up to", x, y, function(_, on) ns.db.autoLoot = on end)
    row.q = S.Button(parent, "Blue", 60, 18, function(self)
        ChoiceMenu(self, "Auto give loot up to", { { 2, "Green" }, { 3, "Blue" }, { 4, "Epic" } },
            function() return ns.db.autoLootMax or 3 end,
            function(q) ns.db.autoLootMax = q end, ns.NextAutoLootQuality)
    end,
        "As master looter, every item from green up to this quality goes straight to the player on the right when you open the boss loot, and it is noted in History. Better items stay for the roll. Leave the name empty to take them yourself. \"and all BoE\" also sends every bind on equip item, whatever its quality. The game's loot threshold must be Uncommon (green) for greens to count.")
    row.q:SetPoint("TOPLEFT", x + 172, y)
    local to = S.Text(parent, "GameFontHighlightSmall")
    to:SetPoint("LEFT", row.q, "RIGHT", 8, 0)
    to:SetText("to")
    -- "Me": one click gives the loot to yourself (an empty name means you, on every character)
    row.me = S.Button(parent, "Me", 34, 18, function()
        ns.db.autoLootTo = ""
        row.name:ClearFocus()
        row:Refresh()
    end, "Auto give the loot to yourself. To give it to someone else, type the player's name in the box on the right.")
    row.me:SetPoint("LEFT", to, "RIGHT", 8, 0)
    row.name = Edit(parent, 120, function(text)
        ns.db.autoLootTo = ns.Clean(text or "")
        row:Refresh()
        return true
    end)
    row.name:SetPoint("LEFT", row.me, "RIGHT", 6, 0)
    row.name.restore = function() return ns.db.autoLootTo or "" end
    -- grey hint in the empty box
    row.hint = S.Text(row.name, "GameFontDisableSmall")
    row.hint:SetPoint("LEFT", 6, 0)
    row.hint:SetText("or a player's name")
    row.boe = S.Toggle(parent, "and all BoE", function(_, on) ns.db.autoLootBoE = on end)
    row.boe:SetPoint("LEFT", row.name, "RIGHT", 12, 0)
    function row:Refresh()
        self.on:SetChecked(ns.db.autoLoot)
        self.boe:SetChecked(ns.db.autoLootBoE)
        self.q:SetText(ns.AutoLootQualityText())
        if not self.name:HasFocus() then self.name:SetText(ns.db.autoLootTo or "") end
        local mine = (ns.db.autoLootTo or "") == ""
        self.hint:SetShown(mine and not self.name:HasFocus())
        if S.Select then S.Select(self.me, mine) end
    end
    row.name:HookScript("OnEditFocusGained", function() row.hint:Hide() end)
    row.name:HookScript("OnEditFocusLost", function() row:Refresh() end)
    return row
end

-- Pick any key for the roll-out: the next key press is saved (Escape removes it).
local capture
local MODS = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, LMETA = 1, RMETA = 1, UNKNOWN = 1 }
local function CaptureRollBind(simple)
    if InCombatLockdown and InCombatLockdown() then ns.Print("Not in combat.") return end
    if not capture then
        capture = CreateFrame("Frame", nil, UIParent, S.TEMPLATE)
        capture:SetSize(260, 44)
        capture:SetPoint("CENTER", 0, 120)
        capture:SetFrameStrata("FULLSCREEN_DIALOG")
        S.Flat(capture); S.Fill(capture, S.BG); S.Edge(capture, S.GOLD)
        local t = S.Text(capture, "GameFontHighlight", "CENTER")
        t:SetPoint("CENTER")
        capture.text = t
        capture:EnableKeyboard(true)
        capture:SetScript("OnKeyDown", function(self, key)
            if MODS[key] then return end
            self:Hide()
            if key == "ESCAPE" then
                ns.SetRollBind(nil, self.simple)
                ns.Print(self.simple and "Simple roll key removed." or "Roll-out key removed.")
                return
            end
            local full = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
            ns.SetRollBind(full, self.simple)
            ns.Print(((self.simple and "Simple roll key" or "Roll-out key") .. ": %s. Put the mouse on an item and press it."):format(full))
        end)
    end
    capture.simple = simple
    capture.text:SetText(simple and "Press the key for a simple Roll / Pass roll.\nEscape: no key."
        or "Press the key for rolling out items.\nEscape: no key.")
    capture:Show()
end

-- "Simple roll (Roll / Pass): [key]": a second key, for BoE and quest items.
local function SimpleRow(parent, x, y, text, bx)
    local label = S.Text(parent, "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", x + 2, y - 3)
    label:SetText(text or "Simple roll, only Roll / Pass, no +1s. Key:")
    local b = S.Button(parent, "Set key", 62, 18, function(_, mouse)
        if mouse == "RightButton" then ns.SetRollBind(nil, true) else CaptureRollBind(true) end
        RefreshMain()
    end, "For items that need no loot options, such as BoE and quest items. Click here and press a key. Then put the mouse on an item and press that key: everyone gets a popup with just Roll and Pass, the highest roll wins, and no +1 is counted. Right click removes the key. /okl simple and a shift+clicked item does the same.")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if bx then b:SetPoint("TOPLEFT", bx, y) else b:SetPoint("LEFT", label, "RIGHT", 8, 0) end
    function b:Refresh() self:SetText(ns.db.simpleBind or "Set key") end
    return b
end

ns.CaptureRollBind = CaptureRollBind

-- The roll-out key button: one key of your own, alone or with Alt, Ctrl, Shift.
local OWN_TIP = "Your key for rolling out an item. Click here, then press the key, alone or together with Alt, Ctrl or Shift (such as F9 or Shift+G). After that, put the mouse on an item and press it to roll the item out. Right click removes the key. It works whenever you may roll items out, so not while someone else is the master looter."
local function KeyButtons(parent, x, y)
    local own = S.Button(parent, "Set key", 90, 18, function(_, mouse)
        if mouse == "RightButton" then ns.SetRollBind(nil) else CaptureRollBind() end
        RefreshMain()
    end, OWN_TIP)
    own:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    own:SetPoint("TOPLEFT", x, y)
    function own:Refresh() self:SetText(ns.db.rollBind or "Set key") end
    return own
end

local function BuildOptionsPane(op)
    local h1 = Section(op, "Loot options", 10, 0, 600)
    local hint = S.Text(op, "GameFontDisableSmall")
    hint:SetPoint("LEFT", h1, "RIGHT", 12, 0)
    hint:SetText("The top one wins first. Pass is always there.")
    local hdr = S.Text(op, "GameFontDisableSmall")
    hdr:SetPoint("TOPLEFT", 34, -19)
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
    -- Presets, to the right of the option rows: one list to pick from, and a name
    -- box to keep what is set now as a new one.
    local PX = 436
    Label(op, "Preset", PX, -34)
    op.preset = S.Button(op, "Preset", 174, 20, function(self)
        if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
        S.Menu(self, function(_, root)
            root:CreateTitle("Loot presets")
            for _, p in ipairs(ns.Presets()) do
                local name = p.name
                local pick = function()
                    local ok, err = ns.PresetApply(name)
                    if not ok and err then ns.Print(err) end
                end
                if root.CreateRadio then
                    root:CreateRadio(name, function() return ns.db.preset == name end, pick)
                else
                    root:CreateButton((ns.db.preset == name and "|cff40ff40" or "") .. name, pick)
                end
            end
            local now = ns.db.preset and ns.PresetByName(ns.db.preset)
            if now then
                root:CreateDivider()
                if ns.PresetChanged() then
                    root:CreateButton(("Save changes to %s"):format(now.name), function()
                        local ok, err = ns.PresetSave(now.name)
                        if not ok and err then ns.Print(err) end
                    end)
                    root:CreateButton(("Undo changes (back to %s)"):format(now.name), function()
                        local ok, err = ns.PresetApply(now.name)
                        if not ok and err then ns.Print(err) end
                    end)
                end
                root:CreateButton(("Delete %s"):format(now.name), function()
                    local ok, err = ns.PresetDelete(now.name)
                    if not ok and err then ns.Print(err) end
                end)
            end
        end)
    end, "A preset keeps the loot options with their +1 pools, hidden rolls, the +1 switch when awarding, the raid warning and the roll time. Pick one for the raid you run, for example Guild or Pug. A star means you changed something since you picked it.")
    op.preset:SetPoint("TOPLEFT", PX, -50)
    op.presetName = Edit(op, 104, function() return true end)
    op.presetName:SetPoint("TOPLEFT", PX, -78)
    local saveAs = S.Button(op, "Save as", 64, 20, function()
        local ok, res = ns.PresetSave(op.presetName:GetText())
        if not ok then return ns.Print(res) end
        op.presetName:SetText("")
        op.presetName:ClearFocus()
        ns.Print(("Preset saved: %s."):format(res))
    end, "Type a name in the box and click here to keep what is set now as a preset. An existing name is overwritten.")
    saveAs:SetPoint("LEFT", op.presetName, "RIGHT", 6, -1)
    local pnote = S.Text(op, "GameFontDisableSmall")
    pnote:SetPoint("TOPLEFT", PX, -104)
    pnote:SetWidth(174)
    pnote:SetJustifyH("LEFT")
    if pnote.SetWordWrap then pnote:SetWordWrap(true) end
    pnote:SetText("Keeps the options on the left, hidden rolls, one option at a time, the +1 switch, the raid warning and the roll time.")

    local y = -32 - ns.MAX_OPTIONS * 24 - 4
    op.add = S.Button(op, "Add option", 84, 20, function()
        local o, err = ns.AddOption()
        if not o and err then ns.Print(err) end
    end)
    op.add:SetPoint("TOPLEFT", 32, y)
    local def = S.Button(op, "Default options", 100, 20, function() ns.ResetOptions() end,
        "MS Need 100, MS Greed 99, OS Need 98, OS Greed 97, all with +1s.")
    def:SetPoint("LEFT", op.add, "RIGHT", 6, 0)
    local srb = S.Button(op, "Soft reserves", 100, 20, function() ns.ShowSR() end,
        "Import the soft reserves of a raid from softres.it. When a reserved item is rolled out, chat says who reserved it and their rolls are listed first.")
    srb:SetPoint("LEFT", def, "RIGHT", 6, 0)

    -- Everything below sits in blocks with a heading and a line: two columns
    -- (left 14, right RX), then two blocks across the whole page.
    local RX = 320
    y = y - 30
    Section(op, "Rolling out", 10, y, 290)
    op.warn = Toggle(op, "Announce roll-outs as raid warnings", 14, y - 22, function(_, on) ns.db.raidWarning = on end)
    Label(op, "Roll-out key (mouse on the item):", 16, y - 47)
    op.key = KeyButtons(op, 206, y - 44)
    op.simple = SimpleRow(op, 14, y - 68, "Simple roll (Roll / Pass) key:", 206)
    Label(op, "Roll time (seconds):", 16, y - 95)
    op.secs = Edit(op, 40, function(text)
        local n = tonumber(text)
        if not n or n < 5 or n > 300 then return false, "Roll time: 5 to 300 seconds." end
        ns.db.rollSeconds = math.floor(n)
        return true
    end, true)
    op.secs:SetPoint("TOPLEFT", 208, y - 92)
    op.secs.restore = function() return ns.db.rollSeconds end
    op.hide = Toggle(op, "Hide rolls until the roll closes", 14, y - 118, function(_, on) ns.db.hideRolls = on end)
    op.staged = Toggle(op, "One option at a time, countdown in chat", 14, y - 138, function(_, on) ns.db.staged = on; RefreshMain() end)

    Section(op, "Roll popup", RX, y, 290)
    op.popup = Toggle(op, "Show the roll popup when someone rolls out", RX + 4, y - 22, function(_, on) ns.db.popup = on end)
    op.board = Toggle(op, "Show everyone's rolls in the popup", RX + 4, y - 42, function(_, on) ns.db.board = on end)
    local test = S.Button(op, "Test popup", 80, 20, function() ns.TestPopup() end, "Show the raider roll popup.")
    test:SetPoint("TOPLEFT", RX + 4, y - 64)

    Section(op, "Window", RX, y - 90, 290)
    op.minimap = Toggle(op, "Minimap button", RX + 4, y - 112, function(_, on) ns.SetMinimap(on) end)
    op.lock = Toggle(op, "Lock the windows", RX + 140, y - 112, function(_, on) ns.db.lockWindows = on end)
    op.bisTip = Toggle(op, "Show BiS specs in item tooltips", RX + 4, y - 132, function(_, on) ns.db.bisTooltip = on end)
    op.look = S.Button(op, "Look: Auto", 110, 20, NextLook, LOOK_TIP)
    op.look:SetPoint("LEFT", test, "RIGHT", 8, 0)   -- beside Test popup, as in the raider pane; y - 132 holds the BiS switch

    y = y - 160
    Section(op, "Awarding", 10, y, 600)
    op.plusDefault = Toggle(op, "+1 switched on when awarding", 14, y - 22, function(_, on) ns.db.addPlusOne = on end)
    local deLabel = Label(op, "Disenchanter:", RX + 4, y - 25)
    op.de = Edit(op, 130, function(text)
        ns.db.disenchanter = ns.Clean(text or "")
        return true
    end)
    op.de:SetPoint("LEFT", deLabel, "RIGHT", 8, 0)
    op.de.restore = function() return ns.db.disenchanter or "" end
    op.auto = AutoLootRow(op, 14, y - 46)

    y = y - 74
    local h3 = Section(op, "Loot officers and data", 10, y, 600)
    local rankLabel = S.Text(op, "GameFontHighlightSmall")
    rankLabel:SetPoint("LEFT", h3, "RIGHT", 16, 0)
    rankLabel:SetText("Guild ranks 0 to")
    op.rank = Edit(op, 26, function(text) return ns.SetOfficerRank(text) end, true)
    op.rank:SetPoint("LEFT", rankLabel, "RIGHT", 6, 0)
    op.rank.restore = function() return ns.db.officerRank or 0 end
    op.rankNames = S.Text(op, "GameFontDisableSmall")
    op.rankNames:SetPoint("LEFT", op.rank, "RIGHT", 8, 0)
    op.rankNames:SetWidth(270)
    local note = S.Text(op, "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", 14, y - 21)
    note:SetText("These ranks and the names below see Options.")
    op.offName = Edit(op, 140, function() return true end)
    op.offName:SetPoint("TOPLEFT", 14, y - 38)
    local add = S.Button(op, "Add", 44, 20, function()
        local ok, err = ns.AddOfficer(op.offName:GetText() or "")
        if not ok then ns.Print(err) else op.offName:SetText("") end
    end, "Add this name as a loot officer. Only the Guild Master and guild officers change the names.")
    add:SetPoint("LEFT", op.offName, "RIGHT", 6, 0)
    local target = S.Button(op, "Add target", 70, 20, function()
        local name = UnitIsPlayer("target") and ns.FullName("target")
        if name then
            local ok, err = ns.AddOfficer(name)
            if not ok then ns.Print(err) end
        end
    end, "Add the player you have targeted.")
    target:SetPoint("LEFT", add, "RIGHT", 6, 0)
    -- The data buttons share this line, on the right.
    local ask = S.Button(op, "Ask for data", 84, 20, function() ns.RequestSync() end,
        "Ask the officers for their latest +1s and history.")
    ask:SetPoint("TOPLEFT", RX + 4, y - 38)
    local exp = ExportImport(op)
    exp:SetPoint("LEFT", ask, "RIGHT", 6, 0)
    op.syncNote = S.Text(op, "GameFontDisableSmall")
    op.syncNote:SetPoint("TOPLEFT", RX + 4, y - 21)

    y = y + 10

    op.offRows = {}
    for i = 1, 8 do
        local r = CreateFrame("Frame", nil, op, S.TEMPLATE)
        r:SetSize(150, ROW_H)
        r:SetPoint("TOPLEFT", 14 + ((i - 1) % 3) * 160, y - 72 - math.floor((i - 1) / 3) * (ROW_H + 2))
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
    op.noOff:SetPoint("TOPLEFT", 14, y - 74)
    op.noOff:SetText("No extra names. Guild ranks above are officers.")
end

local function BuildMain()
    local width = 20 + NAME_W + ns.MAX_OPTIONS * (COL_W + 2)
    main = Window("OKSLootMainFrame", "main", width, 632, "Raid", -200, 40)
    main.baseWidth = width
    main.tab = "plus"

    main.ver = S.Text(main, "GameFontDisableSmall", "RIGHT")
    main.ver:SetPoint("RIGHT", main.close, "LEFT", -6, 0)
    main.ver:SetText("v" .. ns.version)

    main.panes, main.tabs = {}, {}
    local prev
    for _, t in ipairs({ { "plus", "+1s" }, { "history", "History" }, { "cons", "Consumables" }, { "ench", "Enchants" }, { "bis", "BiS" }, { "options", "Options" } }) do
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
    -- Officers: look at the addon the way a raider has it. Closing the window ends it.
    main.memberView = S.Button(main, "Back to officer view", 130, 20, function() ns.SetMemberView(not ns.viewAsMember) end,
        "See the addon the way a member of the guild has it: read only lists, the Settings page in place of Options, no roll-out keys. Click again to go back. It also ends when you close this window.")
    main.memberView:SetPoint("TOPRIGHT", -10, -28)
    main:HookScript("OnHide", function() ns.SetMemberView(false) end)
    main.plusPane, main.histPane, main.optPane = main.panes.plus, main.panes.history, main.panes.options
    BuildPlusPane(main.plusPane)
    BuildHistoryPane(main.histPane)
    BuildOptionsPane(main.optPane)
    if ns.BuildConsPane then ns.BuildConsPane(main.panes.cons) end
    if ns.BuildEnchPane then ns.BuildEnchPane(main.panes.ench) end
    if ns.BuildBisPane then ns.BuildBisPane(main.panes.bis) end

    -- Raider settings: only what a raider needs. Loot options come from the officers.
    local rp = CreateFrame("Frame", nil, main)
    rp:SetPoint("TOPLEFT", 0, -58)
    rp:SetPoint("BOTTOMRIGHT", 0, 0)
    main.raiderPane = rp
    local h = S.Text(rp, "GameFontNormal"); h:SetPoint("TOPLEFT", 10, 0); h:SetText("Settings")
    -- No switch for the roll popup here: raiders always get it.
    rp.lock = Toggle(rp, "Lock the windows in place", 180, -20, function(_, on) ns.db.lockWindows = on end)
    rp.minimap = Toggle(rp, "Minimap button", 14, -20, function(_, on) ns.SetMinimap(on) end)
    rp.board = Toggle(rp, "Show everyone's rolls in the roll popup", 14, -40, function(_, on) ns.db.board = on end)
    local test = S.Button(rp, "Test popup", 80, 20, function() ns.TestPopup() end, "Show the roll popup, with a demo of rolls coming in.")
    test:SetPoint("TOPLEFT", 14, -66)
    rp.look = S.Button(rp, "Look: Auto", 90, 20, NextLook, LOOK_TIP)
    rp.look:SetPoint("LEFT", test, "RIGHT", 8, 0)
    rp.bisTip = Toggle(rp, "Show BiS specs in item tooltips", 210, -69, function(_, on) ns.db.bisTooltip = on end)
    local h2 = S.Text(rp, "GameFontNormal"); h2:SetPoint("TOPLEFT", 10, -104); h2:SetText("Loot options (set by the loot officers)")
    rp.opts = S.Text(rp, "GameFontHighlightSmall"); rp.opts:SetPoint("TOPLEFT", 14, -122); rp.opts:SetWidth(400)
    -- one option per line: let the text run over several lines
    if rp.opts.SetWordWrap then rp.opts:SetWordWrap(true) end
    if rp.opts.SetMaxLines then rp.opts:SetMaxLines(0) end
    if rp.opts.SetJustifyV then rp.opts:SetJustifyV("TOP") end

    -- Loot officers who run the loot: their own roll-out settings (not the shared loot options).
    local ml = CreateFrame("Frame", nil, rp)
    ml:SetPoint("TOPLEFT", 0, -240)
    ml:SetPoint("BOTTOMRIGHT", 0, 40)
    rp.ml = ml
    local h3 = S.Text(ml, "GameFontNormal"); h3:SetPoint("TOPLEFT", 10, 0); h3:SetText("When you run the loot")
    rp.warn = Toggle(ml, "Announce roll-outs as raid warnings", 14, -20, function(_, on) ns.db.raidWarning = on end)
    Label(ml, "Roll-out key (mouse on the item):", 16, -43)
    rp.key = KeyButtons(ml, 206, -40)
    rp.plusDefault = Toggle(ml, "+1 switched on when awarding", 14, -60, function(_, on) ns.db.addPlusOne = on end)
    local mlExp = ExportImport(ml)
    mlExp:SetPoint("TOPLEFT", 14, -136)
    rp.simple = SimpleRow(ml, 14, -82)
    rp.auto = AutoLootRow(ml, 14, -106)
    local sl = S.Text(ml, "GameFontHighlightSmall"); sl:SetPoint("TOPLEFT", 330, -23); sl:SetText("Roll time (sec)")
    rp.secs = Edit(ml, 40, function(text)
        local n = tonumber(text)
        if not n or n < 5 or n > 300 then return false, "Roll time: 5 to 300 seconds." end
        ns.db.rollSeconds = math.floor(n)
        return true
    end, true)
    rp.secs:SetPoint("LEFT", sl, "RIGHT", 8, 0)
    rp.secs.restore = function() return ns.db.rollSeconds end
    local dl = S.Text(ml, "GameFontHighlightSmall"); dl:SetPoint("TOPLEFT", 330, -47); dl:SetText("Disenchanter")
    rp.de = Edit(ml, 130, function(text) ns.db.disenchanter = ns.Clean(text or ""); return true end)
    rp.de:SetPoint("LEFT", dl, "RIGHT", 8, 0)
    rp.de.restore = function() return ns.db.disenchanter or "" end
    local ask = S.Button(rp, "Get latest data", 100, 20, function() ns.RequestSync() end,
        "Ask the loot officers for the latest +1s, history and loot options.")
    ask:SetPoint("BOTTOMLEFT", 10, 10)
    rp.sync = S.Text(rp, "GameFontDisableSmall"); rp.sync:SetPoint("LEFT", ask, "RIGHT", 8, 0)
    rp:Hide()

    main:HookScript("OnShow", RefreshMain)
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
