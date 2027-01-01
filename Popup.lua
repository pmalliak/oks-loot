-- Popup.lua: the raider's roll popup. One button per loot option, plus Pass.
local ADDON, ns = ...
local S = ns.Style

local pop

-- Hold the popup by its top left corner. The game re-anchors a dragged frame to
-- the nearest screen region (often its centre or bottom), and then a growing
-- popup moves at both ends by half pixels, which makes the border shake. Held at
-- the top it only grows downward.
function ns.PinPopupTop(f)
    local left, top = f.GetLeft and f:GetLeft(), f.GetTop and f:GetTop()
    if not left or not top then return end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", math.floor(left + 0.5), math.floor(top + 0.5))
end

local function Build()
    pop = CreateFrame("Frame", "OKSLootPopupFrame", UIParent, S.TEMPLATE)
    pop:SetSize(300, 96)
    pop:SetFrameStrata("FULLSCREEN_DIALOG")     -- above our other windows
    pop:SetToplevel(true)
    pop:SetClampedToScreen(true)
    pop:EnableMouse(true)
    pop:SetMovable(true)
    pop:RegisterForDrag("LeftButton")
    pop:SetScript("OnDragStart", function(self)
        if ns.db.lockWindows then return end
        self.moving = true
        self:StartMoving()
    end)
    pop:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self.moving = nil
        self:StopMovingOrSizing()
        ns.PinPopupTop(self)
        local p, _, rp, x, y = self:GetPoint(1)
        if p then ns.db.pos.popup = { p, rp, x, y } end
    end)
    pop:HookScript("OnShow", function(self) ns.PinPopupTop(self) end)
    local pos = ns.db.pos.popup
    if pos then pop:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else pop:SetPoint("TOP", 0, -160) end
    S.Flat(pop); S.Fill(pop, S.BG); S.Shadow(pop)
    pop:Hide()

    pop.icon = pop:CreateTexture(nil, "ARTWORK")
    pop.icon:SetSize(32, 32)
    pop.icon:SetPoint("TOPLEFT", 10, -10)
    pop.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pop.iconBorder = S.IconBorder(pop, pop.icon)

    local itemBtn = CreateFrame("Button", nil, pop)
    itemBtn:SetPoint("TOPLEFT", pop.icon, "TOPRIGHT", 8, 0)
    itemBtn:SetSize(240, 16)
    pop.item = S.Text(itemBtn, "GameFontHighlight")
    pop.item:SetPoint("LEFT")
    pop.item:SetWidth(240)
    itemBtn:SetScript("OnEnter", function(self)
        if pop.link then
            -- beside the popup, so it never covers the buttons
            GameTooltip:SetOwner(pop, "ANCHOR_NONE")
            GameTooltip:ClearAllPoints()
            GameTooltip:SetPoint("TOPLEFT", pop, "TOPRIGHT", 6, 0)
            GameTooltip:SetHyperlink(pop.link)
            GameTooltip:Show()
        end
    end)
    itemBtn:SetScript("OnLeave", GameTooltip_Hide)
    -- Same tooltip when hovering the icon.
    local iconBtn = CreateFrame("Button", nil, pop)
    iconBtn:SetAllPoints(pop.icon)
    iconBtn:SetScript("OnEnter", itemBtn:GetScript("OnEnter"))
    iconBtn:SetScript("OnLeave", GameTooltip_Hide)

    pop.from = S.Text(pop, "GameFontDisableSmall")
    pop.from:SetPoint("TOPLEFT", pop.icon, "TOPRIGHT", 8, -18)

    pop.bar = CreateFrame("StatusBar", nil, pop)
    pop.bar:SetPoint("TOPLEFT", 10, -48)
    pop.bar:SetPoint("TOPRIGHT", -10, -48)
    pop.bar:SetHeight(4)
    pop.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    pop.bar:SetStatusBarColor(S.ACCENT[1], S.ACCENT[2], S.ACCENT[3], 1)
    pop.bar:SetMinMaxValues(0, 1)
    local bg = pop.bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.16, 0.165, 0.18, 1)

    -- For which specs the item is best in slot (the list of whoever rolled it out).
    pop.bis = S.Text(pop, "GameFontHighlightSmall")
    pop.bis:SetPoint("TOPLEFT", 10, -91)
    if pop.bis.SetWordWrap then pop.bis:SetWordWrap(false) end
    pop.bis:Hide()
    pop.extra = 0
    -- on my own list: a small tag on the corner of the item icon, in the colour of the rank
    pop.badge = CreateFrame("Frame", nil, pop)
    pop.badge:SetPoint("BOTTOMLEFT", pop.icon, "BOTTOMLEFT", 0, 0)
    pop.badge:SetPoint("BOTTOMRIGHT", pop.icon, "BOTTOMRIGHT", 0, 0)
    pop.badge:SetHeight(12)
    if pop.badge.SetFrameLevel and pop.GetFrameLevel then pop.badge:SetFrameLevel((pop:GetFrameLevel() or 1) + 5) end
    pop.badge.bg = pop.badge:CreateTexture(nil, "BACKGROUND")
    pop.badge.bg:SetAllPoints()
    pop.badge.bg:SetColorTexture(0, 0, 0, 0.8)
    pop.mine = S.Text(pop.badge, "GameFontNormalSmall", "CENTER")
    pop.mine:SetPoint("CENTER", 0, 0)
    pop.badge:Hide()

    pop.buttons = {}

    -- After your choice (or when time is up) this line takes the place of the buttons.
    pop.status = S.Text(pop, "GameFontHighlight", "CENTER")
    pop.status:SetPoint("TOP", 0, -68)
    pop.status:Hide()

    if S.look == "wow" then
        pop.close = S.CloseButton(pop, function() pop:Hide() end)
        pop.close:SetPoint("TOPRIGHT", -1, -1)
    else
        pop.close = CreateFrame("Button", nil, pop)
        pop.close:SetSize(16, 16)
        pop.close:SetPoint("TOPRIGHT", -4, -4)
        pop.close.text = S.Text(pop.close, "GameFontDisable", "CENTER")
        pop.close.text:SetPoint("CENTER")
        pop.close.text:SetText("x")
        pop.close:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
        pop.close:SetScript("OnLeave", function(self) self.text:SetTextColor(0.5, 0.5, 0.5) end)
        pop.close:SetScript("OnClick", function() pop:Hide() end)
    end

    pop.rows, pop.free, pop.data, pop.passed = {}, {}, {}, {}
    pop:SetScript("OnHide", function(self)
        self.live, self.ends, self.fadeAt, self.deadline, self.demo = nil, nil, nil, nil, nil
    end)
    pop:SetScript("OnUpdate", function(self, elapsed) ns.PopupTick(self, elapsed or 0.016) end)
end

-- Same colours as the roll window: first option green, second gold, third blue...
local COLORS = {
    { 0.35, 0.85, 0.35 }, { 0.95, 0.8, 0.3 }, { 0.45, 0.7, 1 },
    { 0.8, 0.55, 0.95 }, { 0.95, 0.5, 0.5 }, { 0.6, 0.9, 0.9 },
}
local PASS_COLOR = { 0.6, 0.6, 0.6 }

local function Paint(b, hover)
    local c = b.tint or PASS_COLOR
    if S.look == "wow" then
        -- the game's red button keeps its own face: the option's colour is a bar under
        -- the label, and the label turns white under the mouse
        if not b.bar then
            b.bar = b:CreateTexture(nil, "OVERLAY")
            b.bar:SetPoint("BOTTOMLEFT", 6, 3)
            b.bar:SetPoint("BOTTOMRIGHT", -6, 3)
            b.bar:SetHeight(2)
        end
        b.bar:SetColorTexture(c[1], c[2], c[3], 1)
        if hover then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(1, 0.82, 0) end
        return
    end
    local k = hover and 0.38 or 0.2
    S.Fill(b, { c[1] * k, c[2] * k, c[3] * k, 1 })
    S.Edge(b, { c[1], c[2], c[3], hover and 1 or 0.85 })
    b.text:SetTextColor(c[1], c[2], c[3])
end

local function Button(i)
    local b = pop.buttons[i]
    if not b then
        b = S.Button(pop, "", 60, 22, nil)
        b:SetScript("OnEnter", function(self) Paint(self, true) end)
        b:SetScript("OnLeave", function(self) Paint(self, false) end)
        pop.buttons[i] = b
    end
    return b
end

---------------------------------------------------------------------------
-- Everyone's rolls, in the same window. The master looter sends each roll with
-- the player's +1s in that option; rows slide in and reorder as they arrive.
---------------------------------------------------------------------------
local BASE_H, LIST_TOP, ROW_H, ROW_GAP = 96, 94, 22, 2
local GOLD = { 1, 0.82, 0.2 }
local GHOST_PASS, GHOST_TIMEOUT = 90, 91      -- sort after every real option
local GHOST_ANSWERED = 89                     -- hidden roll: answered, nothing more is known yet
local ANSWERED_COLOR = { 0.55, 0.75, 1 }

local function NewRow()
    local r = table.remove(pop.free)
    if r then return r end
    r = CreateFrame("Frame", nil, pop)
    r:SetHeight(ROW_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.glow = r:CreateTexture(nil, "BORDER")
    r.glow:SetAllPoints()
    r.glow:SetColorTexture(1, 1, 1, 1)
    r.glow:SetBlendMode("ADD")
    r.strip = r:CreateTexture(nil, "ARTWORK")
    r.strip:SetPoint("TOPLEFT")
    r.strip:SetPoint("BOTTOMLEFT")
    r.strip:SetWidth(3)
    r.rank = S.Text(r, "GameFontDisableSmall", "CENTER")
    r.rank:SetPoint("LEFT", 6, 0)
    r.rank:SetWidth(14)
    r.roll = S.Text(r, "GameFontNormalLarge", "RIGHT")
    r.roll:SetPoint("RIGHT", -8, 0)
    r.roll:SetWidth(34)
    r.plus = S.Text(r, "GameFontHighlightSmall", "RIGHT")
    r.plus:SetPoint("RIGHT", r.roll, "LEFT", -4, 0)
    r.plus:SetWidth(26)
    r.opt = S.Text(r, "GameFontHighlightSmall", "RIGHT")
    r.opt:SetPoint("RIGHT", r.plus, "LEFT", -8, 0)
    r.pill = r:CreateTexture(nil, "ARTWORK")
    r.pill:SetPoint("TOPLEFT", r.opt, "TOPLEFT", -5, 3)
    r.pill:SetPoint("BOTTOMRIGHT", r.opt, "BOTTOMRIGHT", 5, -3)
    r.name = S.Text(r, "GameFontHighlight")
    r.name:SetPoint("LEFT", 24, 0)
    r.name:SetPoint("RIGHT", r.opt, "LEFT", -10, 0)
    pop.rows[#pop.rows + 1] = r
    return r
end

local function ClearBoard()
    for _, d in pairs(pop.data) do
        d.row:Hide()
        pop.free[#pop.free + 1] = d.row
    end
    pop.data, pop.passed, pop.count = {}, {}, 0
    pop.winner, pop.result = nil, nil
    pop.revealQ, pop.revealQAt, pop.revealed = nil, nil, nil
    pop.owns = {}
end

local HAS_IT = "  |cffffb060has it|r"
-- This player already has the item (their own addon said so).
function ns.PopupOwn(name)
    if not pop or not pop.live then return end
    local key = ns.Key(name)
    if not key then return end
    pop.owns = pop.owns or {}
    pop.owns[key] = true
    local d = pop.data[key]
    if d and not d.owns then
        d.owns = true
        d.row.name:SetText(d.name .. HAS_IT)
    end
end

-- Same order as the master looter's list: option, fewer +1s, higher roll.
local function SortBoard()
    local list = {}
    for _, d in pairs(pop.data) do list[#list + 1] = d end
    table.sort(list, function(a, b)
        if a.idx ~= b.idx then return a.idx < b.idx end
        if a.plus ~= b.plus then return a.plus < b.plus end
        if a.roll ~= b.roll then return a.roll > b.roll end
        return a.name < b.name
    end)
    for i, d in ipairs(list) do
        d.rank = i
        d.ty = (i - 1) * (ROW_H + ROW_GAP)
        if not d.y then d.y = d.ty end
        d.row.rank:SetText(d.ghost and "" or i)
    end
    pop.count = #list
    pop.targetH = BASE_H + (pop.extra or 0) + (#list > 0 and (#list * (ROW_H + ROW_GAP) + 4) or 0)
end

-- The roll closed: whoever gave no answer shows as timed out (it counts as a pass).
local function MarkTimeouts()
    for _, m in ipairs(ns.Roster()) do
        if not pop.data[m.key] then ns.PopupRoll(m.name, GHOST_TIMEOUT) end
    end
end

local MINE_TEXT = { "BiS", "2nd", "3rd" }
local MINE_COLOR = { { 0.25, 1, 0.25 }, { 1, 0.82, 0 }, { 1, 0.6, 0.25 } }

-- "BiS: Fire Mage, Shadow Priest" under the buttons. The popup grows by one line.
-- Why this popup asks for a roll, in the line under the item name. The one who rolled
-- out sends a code and names (see "N" in Comm.lua); the words are made here.
function ns.NoteText(code, text)
    text = text or ""
    local function firsts(list, skip)
        local out, more = {}, 0
        for name in list:gmatch("[^,]+") do
            name = name:gsub("^%s+", ""):gsub("%s+$", "")
            local times = name:match(" x(%d+)$")
            local short = (name:gsub(" x%d+$", ""):match("^(%S+)")) or name
            if not (skip and skip(name:gsub(" x%d+$", ""), tonumber(times) or 1)) then
                if #out < 3 then out[#out + 1] = short else more = more + 1 end
            end
        end
        return table.concat(out, ", ") .. (more > 0 and (" +" .. more) or "")
    end
    if code == "T" then
        return "|cffff8040Tie with " .. firsts(text) .. ". Roll again.|r"
    elseif code == "2" then
        local i, n = text:match("^(%d+)/(%d+)$")
        return ("|cff40ff40Reserve roll %s of %s. The higher one counts.|r"):format(i or "2", n or "2")
    elseif code == "A" then
        return "|cffff8040Your roll was reset. Roll again.|r"
    elseif code == "R" then
        local me = ns.Key(ns.MyName())
        local first = me and me:match("^(%S+)")
        local mine
        local others = firsts(text, function(name, times)
            local k = ns.Key(name)
            if k and (k == me or k == first) then mine = times; return true end
        end)
        if mine then
            return "|cff40ff40You reserved this" .. (mine > 1 and (" x" .. mine .. ": roll " .. mine .. " times") or " item")
                .. (others ~= "" and mine == 1 and (", so did " .. others) or "") .. ".|r"
        end
        return "|cffffd100Reserved by " .. others .. ".|r"
    end
    return nil
end

function ns.PopupNote(code, text)
    if not pop or not pop:IsShown() then return end
    local line = ns.NoteText(code, text)
    if not line then return end
    pop.from:SetWidth(math.max(120, (pop.w or 300) - 64))
    if pop.one then line = "|cffffd100" .. pop.one .. " roll.|r " .. line end
    pop.from:SetText(line)
    pop.note = line
end

function ns.PopupBis(itemID, keys)
    if not pop or not pop:IsShown() or not ns.Bis then return end
    if itemID and pop.itemID and itemID ~= pop.itemID then return end
    local text = ns.Bis.Text(keys)
    if text == "" then return end
    pop.bis:SetWidth((pop.w or 300) - 20)
    -- on my list: a tag on the item icon in the colour of the rank, and a sound the first time
    local rank = ns.Bis.Mine(keys)
    if rank then
        local col = MINE_COLOR[rank] or MINE_COLOR[3]
        pop.mine:SetText(("|cff%02x%02x%02x%s|r"):format(col[1] * 255, col[2] * 255, col[3] * 255, MINE_TEXT[rank] or MINE_TEXT[3]))
        pop.iconBorder:SetColor(col[1], col[2], col[3])
        if not pop.bisMine and not pop.demo and PlaySound and SOUNDKIT then
            pcall(PlaySound, SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK or 8959, "Master")
        end
    end
    pop.bisMine = rank and true or false
    pop.badge:SetShown(pop.bisMine)
    pop.bis:SetText("|cffffd100BiS:|r " .. text)
    pop.bis:Show()
    local extra = 16
    if pop.extra ~= extra then
        pop.extra = extra
        SortBoard()
        if not pop.live then
            pop.h, pop.shownH = pop.targetH, nil
            pop:SetHeight(pop.targetH)
        end
    end
end

function StartReveal()
    if not pop or pop.revealed then return end
    pop.revealed = true
    local q = pop.revealQ or {}
    pop.revealQ, pop.revealQAt = nil, nil
    -- hidden rows that got no real line (should not happen) go away
    for key, d in pairs(pop.data) do
        if d.idx == GHOST_ANSWERED then
            d.row:Hide()
            pop.free[#pop.free + 1] = d.row
            pop.data[key] = nil
        end
    end
    local rolls = {}
    for _, e in ipairs(q) do
        if e[2] == 0 then ns.PopupRoll(e[1], 0) else rolls[#rolls + 1] = e end
    end
    table.sort(rolls, function(a, b)    -- worst first
        if a[2] ~= b[2] then return a[2] > b[2] end
        if (a[4] or 0) ~= (b[4] or 0) then return (a[4] or 0) > (b[4] or 0) end
        if a[3] ~= b[3] then return a[3] < b[3] end
        return a[1] > b[1]
    end)
    local step = math.min(0.45, 3.5 / math.max(1, #rolls))
    local now = GetTime()
    for i, e in ipairs(rolls) do
        ns.PopupRoll(e[1], e[2], e[3], e[4])
        local d = pop.data[ns.Key(e[1])]
        if d then d.born, d.reveal = now + 0.3 + (i - 1) * step, true end
    end
    MarkTimeouts()
end

local function Status(text)
    for _, b in ipairs(pop.buttons) do b:Hide() end
    pop.status:SetText(text)
    pop.status:Show()
end

-- One roll (idx = place of the option in the list), a pass (idx 0) or a removed roll (idx nil).
function ns.PopupRoll(name, idx, roll, plus)
    if not pop or not pop.live then return end
    local key = ns.Key(name)
    if not key then return end
    if pop.hidden and not pop.revealed and idx and idx ~= "h" then
        -- hidden roll: keep it for the reveal
        pop.revealQ = pop.revealQ or {}
        for i = #pop.revealQ, 1, -1 do
            if ns.Key(pop.revealQ[i][1]) == key then table.remove(pop.revealQ, i) end
        end
        pop.revealQ[#pop.revealQ + 1] = { name, idx, roll or 0, plus }
        pop.revealQAt = pop.revealQAt or GetTime()
        return
    end
    local old = pop.data[key]
    if idx == "h" then idx = GHOST_ANSWERED end
    if idx == 0 then idx = GHOST_PASS end
    if old and (not idx or old.idx ~= idx or old.roll ~= roll) then
        old.row:Hide()
        pop.free[#pop.free + 1] = old.row
        pop.data[key] = nil
        old = nil
    end
    if idx == 0 or idx == GHOST_PASS or idx == GHOST_TIMEOUT or idx == GHOST_ANSWERED then
        -- A pass, a timeout or a hidden answer: a grey row under the rolls.
        local timeout = idx == GHOST_TIMEOUT
        local answered = idx == GHOST_ANSWERED
        idx = timeout and GHOST_TIMEOUT or answered and GHOST_ANSWERED or GHOST_PASS
        if old then
            old.plus = 0
        else
            local row = NewRow()
            local m = ns.FindMember(name)
            local cc = m and m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
            local c = timeout and { 1, 0.56, 0.38 } or answered and ANSWERED_COLOR or PASS_COLOR
            row.bg:SetColorTexture(S.PANEL[1], S.PANEL[2], S.PANEL[3], 0.6)
            row.strip:SetColorTexture(c[1], c[2], c[3], 0.7)
            row.pill:SetColorTexture(c[1] * 0.2, c[2] * 0.2, c[3] * 0.2, 1)
            row.opt:SetText(timeout and "Timed out" or answered and "Answered" or "Passed")
            row.opt:SetTextColor(c[1], c[2], c[3])
            row.name:SetText(name)
            if cc then row.name:SetTextColor(cc.r * 0.7, cc.g * 0.7, cc.b * 0.7) else row.name:SetTextColor(0.6, 0.6, 0.6) end
            row.plus:SetText("")
            row.roll:SetText("")
            row.glow:SetAlpha(0)
            row:SetAlpha(0)
            row:SetWidth((pop.w or 300) - 16)
            row:Show()
            pop.data[key] = { key = key, name = name, idx = idx, roll = 0, plus = 0, ghost = true,
                row = row, color = c, born = GetTime(), dim = 1, shown = 0 }
        end
    elseif idx then
        local row = NewRow()
        local c = COLORS[idx] or COLORS[#COLORS]
        local m = ns.FindMember(name)
        local cc = m and m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
        local mine = key == ns.Key(ns.MyName())
        local k = mine and 1.7 or 1
        row.bg:SetColorTexture(S.PANEL[1] * k, S.PANEL[2] * k, S.PANEL[3] * k, 0.95)
        row.strip:SetColorTexture(c[1], c[2], c[3], 1)
        row.pill:SetColorTexture(c[1] * 0.28, c[2] * 0.28, c[3] * 0.28, 1)
        -- a popup with one button (tie reroll, one option at a time) has one label for every row
        local one = pop.options and #pop.options == 1 and pop.options[1].label
        row.opt:SetText(pop.options and pop.options[idx] and pop.options[idx].label or one or ("Option " .. idx))
        row.opt:SetTextColor(c[1], c[2], c[3])
        row.name:SetText(name)
        if cc then row.name:SetTextColor(cc.r, cc.g, cc.b) else row.name:SetTextColor(1, 1, 1) end
        row.plus:SetText(plus and ("+" .. plus) or "")
        if plus and plus > 0 then row.plus:SetTextColor(1, 0.55, 0.3) else row.plus:SetTextColor(0.5, 0.5, 0.5) end
        row.roll:SetText("0")
        row.glow:SetAlpha(0)
        row:SetAlpha(0)
        row:SetWidth((pop.w or 300) - 16)
        row:Show()
        pop.data[key] = { key = key, name = name, idx = idx, roll = roll or 0, plus = plus or 0, hasPlus = plus ~= nil,
            row = row, color = c, born = GetTime(), dim = 1, shown = -1 }
    end
    local d = pop.data[key]
    if d and pop.owns and pop.owns[key] and not d.owns then
        d.owns = true
        d.row.name:SetText(d.name .. HAS_IT)
    end
    SortBoard()
end

-- what: the option's place in the list, "de" (disenchant) or 0 (everyone passed).
function ns.PopupWinner(name, what)
    if not pop or not pop.live then return end
    pop.ends = nil
    pop.bar:SetValue(0)
    local short = name and name ~= "" and name or nil
    if what == "de" then
        pop.result = true
        Status("Nobody wanted it" .. (short and (". Disenchant: " .. short) or ""))
    elseif not short or what == 0 then
        pop.result = true
        Status("Everyone passed")
    else
        local key = ns.Key(short)
        pop.winner = key
        local d = pop.data[key]
        if d then d.won, d.wonAt = true, GetTime() end
        local label = pop.options and pop.options[what] and pop.options[what].label
        Status(("|cffffd100Winner:|r %s%s"):format(short, label and (" (" .. label .. ")") or ""))
        if key == ns.Key(ns.MyName()) and PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then
            pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST)
        end
    end
    pop.deadline = GetTime() + 60
end

-- The master looter closed the roll: no more waiting for the timer.
function ns.PopupClosed()
    if not pop or not pop:IsShown() then return end
    if not pop.demo then ns.ReleaseRolls() end
    if pop.live and pop.hidden and not pop.revealed then
        if not pop.ends then StartReveal(); return end   -- my own timer already ran out
    elseif not pop.ends then
        return
    end
    if not pop.live then pop:Hide(); return end
    pop.ends = nil
    pop.bar:SetValue(0)
    if not pop.chosen then Status("Roll closed") end
    if pop.hidden and not pop.revealed then StartReveal() else MarkTimeouts() end
    pop.deadline = GetTime() + 180
end

-- The roll is over: show the result a little longer, then fade out.
function ns.PopupEnd()
    if pop and not pop.demo then ns.ReleaseRolls() end
    if not pop or not pop:IsShown() then return end
    if pop.live and pop.hidden and not pop.revealed and pop.revealQ then StartReveal() end
    if pop.live and (pop.winner or pop.result) then
        pop.fadeAt = GetTime() + 6
    else
        pop:Hide()
    end
end

function ns.PopupTick(self, elapsed)
    local now = GetTime()
    if self.ends then
        local left = self.ends - now
        if left <= 0 then
            self.ends = nil
            if not self.live then self:Hide(); return end
            self.bar:SetValue(0)
            if not self.chosen then Status("Time is up") end
            MarkTimeouts()
            self.deadline = now + 180       -- never stays for ever if the end gets lost
        else
            self.bar:SetValue(left / self.total)
        end
    end
    if not self.live then return end
    -- the rolls of a hidden roll came but the "closed" message did not
    if self.revealQAt and not self.demo and now > self.revealQAt + 1.5 then StartReveal() end
    local k = math.min(1, elapsed * 10)
    for _, d in pairs(self.data) do
        local row = d.row
        d.y = d.y + (d.ty - d.y) * k
        if math.abs(d.ty - d.y) < 0.3 then d.y = d.ty end
        local age = math.max(0, now - d.born)     -- a row of the reveal waits for its turn
        local a = math.min(1, age / 0.3)
        local pulse = d.reveal and now >= d.born and math.max(0, 1 - age / 0.8) * 0.45 or 0
        local dim = (self.winner and not d.won) and 0.35 or 1
        d.dim = d.dim + (dim - d.dim) * k
        row:SetAlpha(a * d.dim)
        row:SetPoint("TOPLEFT", 8 + (1 - a) * (1 - a) * 50, -(LIST_TOP + (self.extra or 0) + d.y))
        -- the number counts up
        local n = math.floor(d.roll * math.min(1, age / 0.6) + 0.5)
        if n ~= d.shown and not d.ghost then d.shown = n; row.roll:SetText(n) end
        if d.ghost then
            row.glow:SetAlpha(0)
        elseif d.won then
            local flash = math.max(0, 1 - (now - d.wonAt) / 0.7)
            row.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
            row.glow:SetAlpha(0.16 + 0.06 * math.sin(now * 5) + flash * 0.5)
            row.roll:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        elseif d.rank == 1 and not self.winner then
            row.glow:SetVertexColor(d.color[1], d.color[2], d.color[3])
            row.glow:SetAlpha(0.08 + 0.05 * math.sin(now * 3) + pulse)
            row.roll:SetTextColor(1, 1, 1)
        else
            row.glow:SetVertexColor(d.color[1], d.color[2], d.color[3])
            row.glow:SetAlpha(pulse)
            row.roll:SetTextColor(0.75, 0.75, 0.75)
        end
    end
    if self.targetH then
        self.h = (self.h or BASE_H) + (self.targetH - (self.h or BASE_H)) * k
        if math.abs(self.targetH - self.h) < 0.5 then self.h = self.targetH end
        -- Whole pixels only: a border drawn at half a pixel shakes while it grows.
        local h = math.floor(self.h + 0.5)
        if h ~= self.shownH then
            self.shownH = h
            if PixelUtil and PixelUtil.SetHeight then PixelUtil.SetHeight(self, h) else self:SetHeight(h) end
        end
    end
    if self.fadeAt and now >= self.fadeAt then
        local f = 1 - (now - self.fadeAt) / 0.6
        if f <= 0 then self:SetAlpha(1); self:Hide(); return end
        self:SetAlpha(f)
    elseif self.deadline and now > self.deadline then
        self:Hide()
    end
end


local function ShowItem(l)
    local itemID = pop.itemID
    pop.link = l
    pop.item:SetText(l)
    local icon = itemID and (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
        or GetItemIcon and GetItemIcon(itemID))
    pop.icon:SetTexture(icon or 134400)
    -- Window edge, icon border and timer bar follow the item's quality color.
    local r, g, b
    if not l:find("[Item " .. tostring(itemID) .. "]", 1, true) then r, g, b = S.QualityColor(l, itemID) end
    if r then
        S.Edge(pop, { r, g, b, 1 })
        pop.iconBorder:SetColor(r, g, b)
        pop.bar:SetStatusBarColor(r, g, b, 1)
    else
        S.Edge(pop, S.EDGE)
        pop.iconBorder:SetColor(S.EDGE[1], S.EDGE[2], S.EDGE[3])
        pop.bar:SetStatusBarColor(S.ACCENT[1], S.ACCENT[2], S.ACCENT[3], 1)
    end
end

-- The master looter sent the item's name and colour: show them on the open popup.
function ns.PopupItem(itemID, link)
    if pop and pop:IsShown() and pop.itemID == itemID then ShowItem(link) end
end

-- from: who rolled it out; options: { { label, max }, ... } in priority order.
-- keep: a reroll for me only, the rolls already shown stay.
function ns.ShowPopup(from, link, secs, options, keep)
    if not pop then Build() end
    local me = ns.Key(ns.MyName())
    -- Everyone's rolls show here too; the one who rolled out has the roll window for that.
    local board = ns.db.board and (ns.popupDemo or ns.Key(from) ~= me) and true or false
    if not (keep and pop:IsShown() and pop.live and board) then
        ClearBoard()
        pop.extra = 0
        pop.bis:Hide()
        pop.badge:Hide()
        pop.bisMine = false
        pop.h, pop.targetH = BASE_H, BASE_H
        pop:SetHeight(BASE_H)
        pop.shownH = nil
    end
    pop.live, pop.demo, pop.options, pop.chosen = board, ns.popupDemo, options, nil
    -- Hidden rolls: the one who rolled out said so just before (see "H" in Comm.lua).
    pop.hidden = ns.hideNext and GetTime() - ns.hideNext < 5 and true or false
    ns.hideNext = nil
    if not keep then pop.revealed, pop.revealQ, pop.revealQAt = nil, nil, nil end
    if pop.hidden and not pop.demo then ns.HoldRolls(secs or 30) end
    pop.fadeAt, pop.deadline = nil, nil
    pop:SetAlpha(1)
    pop.status:Hide()
    pop.close:SetShown(board)
    pop.link, pop.ends, pop.total = link, GetTime() + (secs or 30), secs or 30
    ns.popupFrom = from
    local itemID = tonumber(link:match("|Hitem:(%d+)") or "")
    pop.itemID = itemID
    -- My own roll-out: I already hold the real link.
    if ns.session and ns.session.link and itemID and ns.session.link:find("|Hitem:" .. itemID .. ":", 1, true) then
        link = ns.session.link
    end
    ShowItem(link)
    -- One option only (one option at a time, or a single loot option): the button just
    -- says Roll, and the line under the item says what the roll is for.
    pop.one = (#options == 1 and options[1].label ~= "Roll") and options[1].label or nil
    pop.from:SetText((pop.one and ("|cffffd100" .. pop.one .. " roll|r, by ") or "Rolled out by ") .. (ns.Clean(from):match("^(%S+)") or from)
        .. (pop.hidden and "  |cff8cbfffrolls hidden until it closes|r" or ""))

    local count = #options + 1
    local width = math.max(300, count * 74 + 14)
    pop:SetWidth(width)
    pop.w = width
    local bw = math.floor((width - 20 - (count - 1) * 4) / count)
    for i = 1, math.max(count, #pop.buttons) do
        local b = Button(i)
        if i <= count then
            local o = options[i]
            b:SetSize(bw, 22)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 10 + (i - 1) * (bw + 4), -64)
            b.tint = o and (COLORS[i] or COLORS[#COLORS]) or PASS_COLOR
            Paint(b, false)
            if o then
                b:SetText(pop.one and "Roll" or o.label)
                b:SetScript("OnClick", function()
                    if pop.demo then ns.PopupRoll(ns.MyName(), i, math.random(1, o.max), 0) else RandomRoll(1, o.max) end
                    if pop.live then pop.chosen = true; Status("You rolled " .. o.label) else pop:Hide() end
                end)
            else
                b:SetText("Pass")
                b:SetScript("OnClick", function()
                    if pop.demo then ns.PopupRoll(ns.MyName(), 0) else ns.SendPass(from) end
                    if pop.live then pop.chosen = true; Status("You passed") else pop:Hide() end
                end)
            end
            b:Show()
        else
            b:Hide()
        end
    end
    pop:Show()
end

function ns.HidePopup()
    if pop then pop:Hide() end
end

-- A demo: the popup with made-up rolls coming in, then a winner.
function ns.TestPopup()
    local link = "|cffff8000|Hitem:19019::::::::60:::::|h[Thunderfury, Blessed Blade of the Windseeker]|h|r"
    ns.popupDemo = true
    ns.hideNext = ns.db.hideRolls and GetTime() or nil    -- the demo shows the reveal too
    ns.ShowPopup(ns.MyName() or "You", link, 12, ns.db.options)
    ns.popupDemo = nil
    -- the BiS line: the item's own specs when it is on the list, else two made-up ones
    local keys = ns.Bis and ns.Bis.Keys(19019) or ""
    -- made-up ones include your own spec, so you see the "for you" mark
    ns.PopupBis(19019, keys ~= "" and keys or ("WARRIOR:fury,ROGUE:combat/2," .. (ns.Cons.My().spec or "MAGE:fire")))
    if not pop.live then return end
    local run = {}
    pop.run = run
    local n = math.min(#ns.db.options, 3)
    local fake = {
        { 1.0, "Maria Stone", math.min(2, n), 41, 0 }, { 2.2, "Kostas Dawn", 1, 67, 1 },
        { 3.4, "Eleni Frost", n, 88, 0 }, { 4.6, "Nikos Vale", 1, 23, 0 }, { 5.4, "Petros Ash", 0 },
        { 6.6, "Anna Reed", 1, 95, 2 },
    }
    for _, f in ipairs(fake) do
        C_Timer.After(f[1], function()
            if pop.run ~= run or not pop.demo then return end
            if pop.hidden then ns.PopupRoll(f[2], "h") end     -- shown as "Answered", kept for the reveal
            ns.PopupRoll(f[2], f[3], f[4], f[5])
        end)
    end
    if pop.hidden then
        -- as in a real roll: nothing shows until the time is up
        C_Timer.After(12.1, function()
            if pop.run == run and pop.demo then ns.PopupClosed() end
        end)
    end
    C_Timer.After(pop.hidden and 17 or 13.5, function()
        if pop.run ~= run or not pop.demo then return end
        -- the winner: first option, fewest +1s, highest roll
        local best
        for _, d in pairs(pop.data) do if d.rank == 1 then best = d end end
        if best then ns.PopupWinner(best.name, best.idx) else ns.PopupWinner("", 0) end
        ns.PopupEnd()
    end)
end
