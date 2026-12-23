-- Style.lua: two looks. "wow" is the game's own look, built from the game's own
-- parts (dialog border, red panel buttons, input boxes, check boxes, the red close
-- button) on every window and popup, and is the default. "flat" matches
-- EllesmereUI: charcoal panels, 1 pixel grey borders, peach accent, pill switches.
-- S.Apply(look) picks one at load, before any frame is built.
local ADDON, ns = ...

local S = {}
ns.Style = S

local WHITE = "Interface\\Buttons\\WHITE8X8"
S.TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

-- Colours.
S.BG = { 0.055, 0.06, 0.065, 0.95 }      -- window
S.PANEL = { 0.085, 0.09, 0.1, 0.95 }     -- rows, header
S.BTN = { 0.1, 0.105, 0.115, 1 }         -- button fill
S.BTN_HOVER = { 0.15, 0.155, 0.17, 1 }
S.EDGE = { 0.22, 0.23, 0.25, 1 }         -- thin grey border
S.ACCENT = { 0.96, 0.66, 0.46, 1 }       -- peach
S.TEAL = { 0.27, 0.62, 0.66, 1 }
S.GOLD = { 0.85, 0.62, 0.25, 1 }
S.TEXT = { 0.86, 0.86, 0.86 }
S.BTN_TEXT = { 0.86, 0.86, 0.86 }        -- button labels
S.look = "flat"

local LOOKS = {
    flat = {
        BG = { 0.055, 0.06, 0.065, 0.95 }, PANEL = { 0.085, 0.09, 0.1, 0.95 },
        BTN = { 0.1, 0.105, 0.115, 1 }, BTN_HOVER = { 0.15, 0.155, 0.17, 1 },
        EDGE = { 0.22, 0.23, 0.25, 1 }, ACCENT = { 0.96, 0.66, 0.46, 1 },
        GOLD = { 0.85, 0.62, 0.25, 1 }, TEXT = { 0.86, 0.86, 0.86 }, BTN_TEXT = { 0.86, 0.86, 0.86 },
    },
    wow = {
        BG = { 0.03, 0.03, 0.04, 0.95 }, PANEL = { 0.13, 0.12, 0.11, 0.9 },
        BTN = { 0.38, 0.05, 0.04, 1 }, BTN_HOVER = { 0.6, 0.09, 0.07, 1 },
        EDGE = { 0.45, 0.42, 0.36, 1 }, ACCENT = { 1, 0.82, 0, 1 },
        GOLD = { 1, 0.82, 0, 1 }, TEXT = { 1, 1, 1 }, BTN_TEXT = { 1, 0.82, 0 },
    },
}

-- look: "wow", "flat" or "auto" (flat when EllesmereUI is loaded, else wow).
-- The colour tables are changed in place, so everything built later uses them.
function S.Resolve(look)
    if look == "wow" or look == "flat" then return look end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    local ok, yes = pcall(function() return loaded and loaded("EllesmereUI") end)
    return (ok and yes) and "flat" or "wow"
end

function S.Apply(look)
    look = S.Resolve(look)
    S.look = look
    for key, c in pairs(LOOKS[look]) do
        local t = S[key]
        for i = 1, 4 do t[i] = c[i] end
    end
end

local FLAT = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
-- The game's own window: tooltip background with the rounded grey border.
local WOW_WINDOW = { bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } }
local WOW_PLAIN = { bgFile = WHITE }      -- rows and fills: a faint band, no line around it
local WOW_BUTTON = "UIPanelButtonTemplate"

local function Fill(f, c, a)
    if f.SetBackdropColor then f:SetBackdropColor(c[1], c[2], c[3], a or c[4]) end
end
local function Edge(f, c)
    if f.wowBorder then
        -- the game's dialog border around a window: tint it, plain when asked for the usual grey
        if c == S.EDGE then f.wowBorder:SetBackdropBorderColor(1, 1, 1, 1)
        else f.wowBorder:SetBackdropBorderColor(c[1], c[2], c[3], c[4] or 1) end
        return
    end
    if f.SetBackdropBorderColor then f:SetBackdropBorderColor(c[1], c[2], c[3], c[4] or 1) end
end
S.Fill, S.Edge = Fill, Edge

-- Item quality color from a link ("|cffRRGGBB"), else from the item API. Returns r, g, b or nil.
function S.QualityColor(link, itemID)
    local hex = type(link) == "string" and link:match("|cff(%x%x%x%x%x%x)")
    -- newer links name the quality instead of a color: "|cnIQ4:"
    local iq = type(link) == "string" and tonumber(link:match("|cnIQ(%d+):"))
    local qc = iq and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[iq]
    if qc then return qc.r, qc.g, qc.b end
    if hex then
        return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
    end
    local q = itemID and C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return nil
end

-- A 1px colored frame around an icon texture. Returns the border holder with :SetColor(r, g, b).
function S.IconBorder(parent, icon)
    local h = CreateFrame("Frame", nil, parent, S.TEMPLATE)
    h:SetPoint("TOPLEFT", icon, "TOPLEFT", -1, 1)
    h:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 1, -1)
    h:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    function h:SetColor(r, g, b) self:SetBackdropBorderColor(r, g, b, 1) end
    h:SetColor(S.EDGE[1], S.EDGE[2], S.EDGE[3])
    return h
end

-- Flat panel. With r, g, b, a it uses that fill; otherwise the row colour.
function S.Flat(f, r, g, b, a)
    if f.SetBackdrop then
        f:SetBackdrop(S.look == "wow" and WOW_PLAIN or FLAT)
        if r then f:SetBackdropColor(r, g, b, a or 1) else Fill(f, S.PANEL) end
        Edge(f, S.EDGE)
    else
        local t = f:CreateTexture(nil, "BACKGROUND")
        t:SetAllPoints()
        t:SetColorTexture(r or S.PANEL[1], g or S.PANEL[2], b or S.PANEL[3], a or S.PANEL[4])
    end
end

function S.Text(parent, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    fs:SetShadowOffset(1, -1)
    return fs
end

-- A flat button. `primary` gives it the gold border, like EllesmereUI's Close.
-- The game's own red button. b.text is its label, as on the flat one.
local function WowLabel(b, label)
    if b.SetNormalFontObject and GameFontNormalSmall then
        b:SetNormalFontObject(GameFontNormalSmall)
        if GameFontHighlightSmall then b:SetHighlightFontObject(GameFontHighlightSmall) end
        if GameFontDisableSmall then b:SetDisabledFontObject(GameFontDisableSmall) end
    end
    if b.SetText then b:SetText(label or "") end
    local fs = b.GetFontString and b:GetFontString() or b.Text
    if type(fs) ~= "table" or not fs.SetText then
        fs = S.Text(b, "GameFontNormalSmall", "CENTER")
        fs:SetPoint("CENTER", 0, 0)
        fs:SetText(label or "")
    end
    b.text = fs
    b.SetText = function(self, t) self.text:SetText(t) end
    b.GetText = function(self) return self.text:GetText() end
end

local function WowButton(parent, label, width, height, onClick, tip)
    local b = CreateFrame("Button", nil, parent, WOW_BUTTON)
    b:SetSize(width, height or 20)
    WowLabel(b, label)
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        if tip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(label, 1, 1, 1)
            GameTooltip:AddLine(tip, nil, nil, nil, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function() GameTooltip_Hide() end)
    return b
end

-- Mark a button as the chosen one of a group (a spec, a direct award).
function S.Select(b, on, color)
    if S.look == "wow" then
        if on and b.LockHighlight then b:LockHighlight() elseif b.UnlockHighlight then b:UnlockHighlight() end
        return
    end
    Edge(b, on and (color or S.ACCENT) or S.EDGE)
end

-- The x that closes a window: the game's red close button in the wow look.
function S.CloseButton(parent, onClick)
    if S.look ~= "wow" then return S.IconButton(parent, "x", onClick) end
    local b = CreateFrame("Button", nil, parent, "UIPanelCloseButton")
    b:SetSize(22, 22)
    b:SetScript("OnClick", onClick)
    return b
end

function S.Button(parent, label, width, height, onClick, tip, primary)
    if S.look == "wow" then return WowButton(parent, label, width, height, onClick, tip) end
    local b = CreateFrame("Button", nil, parent, S.TEMPLATE)
    b:SetSize(width, height or 20)
    S.Flat(b)
    Fill(b, S.BTN)
    local rest = primary and S.GOLD or S.EDGE
    Edge(b, rest)
    b.text = S.Text(b, "GameFontHighlightSmall", "CENTER")
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetTextColor(S.BTN_TEXT[1], S.BTN_TEXT[2], S.BTN_TEXT[3])
    b.text:SetText(label)
    b.SetText = function(self, t) self.text:SetText(t) end
    b.GetText = function(self) return self.text:GetText() end
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        Fill(self, S.BTN_HOVER)
        Edge(self, S.ACCENT)
        if tip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(label, 1, 1, 1)
            GameTooltip:AddLine(tip, nil, nil, nil, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        Fill(self, S.BTN)
        Edge(self, self.selected and S.ACCENT or rest)
        GameTooltip_Hide()
    end)
    b:SetScript("OnMouseDown", function(self) self.text:SetPoint("CENTER", 1, -1) end)
    b:SetScript("OnMouseUp", function(self) self.text:SetPoint("CENTER", 0, 0) end)
    b:HookScript("OnDisable", function(self) self.text:SetTextColor(0.45, 0.45, 0.45) end)
    b:HookScript("OnEnable", function(self) self.text:SetTextColor(S.BTN_TEXT[1], S.BTN_TEXT[2], S.BTN_TEXT[3]) end)
    return b
end

-- A tab: text with a peach line under it when selected.
function S.Tab(parent, label, onClick)
    if S.look == "wow" then
        -- a row of the game's buttons; the open tab stays lit, with white text
        local t = CreateFrame("Button", nil, parent, WOW_BUTTON)
        WowLabel(t, label)
        t:SetSize((t.text:GetStringWidth() or 60) + 28, 22)
        t.SetSelected = function(self, on)
            self.on = on and true or false
            if on then
                if self.LockHighlight then self:LockHighlight() end
                self.text:SetTextColor(1, 1, 1)
            else
                if self.UnlockHighlight then self:UnlockHighlight() end
                self.text:SetTextColor(1, 0.82, 0)
            end
        end
        t:SetScript("OnClick", onClick)
        t:SetSelected(false)
        return t
    end
    local t = CreateFrame("Button", nil, parent)
    t.text = S.Text(t, "GameFontHighlight", "CENTER")
    t.text:SetPoint("CENTER", 0, 1)
    t.text:SetText(label)
    t:SetSize((t.text:GetStringWidth() or 60) + 20, 22)
    t.line = t:CreateTexture(nil, "OVERLAY")
    t.line:SetPoint("BOTTOMLEFT", 6, 0)
    t.line:SetPoint("BOTTOMRIGHT", -6, 0)
    t.line:SetHeight(2)
    t.line:SetColorTexture(S.ACCENT[1], S.ACCENT[2], S.ACCENT[3], 1)
    t.SetSelected = function(self, on)
        self.line:SetShown(on)
        if on then self.text:SetTextColor(1, 1, 1) else self.text:SetTextColor(0.6, 0.6, 0.6) end
    end
    t:SetScript("OnClick", onClick)
    t:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
    t:SetScript("OnLeave", function(self) self:SetSelected(self.line:IsShown()) end)
    t:SetSelected(false)
    return t
end

-- A pill switch with a label to its right. Works like a check box:
-- SetChecked, GetChecked, and onClick(self, checked).
local function WowCheck(parent, label, onClick)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(20, 20)
    c.box = c:CreateTexture(nil, "ARTWORK")
    c.box:SetAllPoints()
    c.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    c.check = c:CreateTexture(nil, "OVERLAY")
    c.check:SetAllPoints()
    c.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    c.hl = c:CreateTexture(nil, "HIGHLIGHT")
    c.hl:SetAllPoints()
    c.hl:SetTexture("Interface\\Buttons\\UI-CheckBox-Highlight")
    c.hl:SetBlendMode("ADD")
    c.label = S.Text(c, "GameFontHighlightSmall")
    c.label:SetPoint("LEFT", c, "RIGHT", 4, 0)
    c.label:SetText(label or "")
    c.label:SetTextColor(S.TEXT[1], S.TEXT[2], S.TEXT[3])
    local checked = false
    c.SetChecked = function(self, v)
        checked = v and true or false
        self.check:SetShown(checked)
    end
    c.GetChecked = function() return checked end
    c:SetScript("OnClick", function(self)
        self:SetChecked(not checked)
        if onClick then onClick(self, checked) end
    end)
    c:SetChecked(false)
    return c
end

function S.Toggle(parent, label, onClick)
    if S.look == "wow" then return WowCheck(parent, label, onClick) end
    local c = CreateFrame("Button", nil, parent, S.TEMPLATE)
    c:SetSize(26, 14)
    S.Flat(c)
    c.knob = c:CreateTexture(nil, "OVERLAY")
    c.knob:SetSize(10, 10)
    c.label = S.Text(c, "GameFontHighlightSmall")
    c.label:SetPoint("LEFT", c, "RIGHT", 6, 0)
    c.label:SetText(label or "")
    c.label:SetTextColor(S.TEXT[1], S.TEXT[2], S.TEXT[3])
    local checked = false
    c.SetChecked = function(self, v)
        checked = v and true or false
        self.knob:ClearAllPoints()
        if checked then
            Fill(self, S.ACCENT)
            Edge(self, S.ACCENT)
            self.knob:SetPoint("RIGHT", -2, 0)
            self.knob:SetColorTexture(1, 1, 1, 1)
        else
            Fill(self, { 0.16, 0.165, 0.18, 1 })
            Edge(self, S.EDGE)
            self.knob:SetPoint("LEFT", 2, 0)
            self.knob:SetColorTexture(0.55, 0.55, 0.58, 1)
        end
    end
    c.GetChecked = function() return checked end
    c:SetScript("OnClick", function(self)
        self:SetChecked(not checked)
        if onClick then onClick(self, checked) end
    end)
    c:SetChecked(false)
    return c
end

-- The game's pick list (context menu), a little bigger than the game makes it:
-- larger text on every line and a minimum width. build(owner, root) is the usual
-- builder; root has CreateTitle, CreateButton, CreateRadio, CreateCheckbox, CreateDivider.
S.MENU_GROW = 3        -- points added to the menu's font
S.MENU_WIDTH = 200
local function Bigger(desc)
    if not (desc and desc.AddInitializer) then return desc end
    pcall(desc.AddInitializer, desc, function(button)
        local fs = button and button.fontString
        if not (fs and fs.GetFont and fs.SetFont) then return end
        local file, size, flags = fs:GetFont()
        if not (file and size) then return end
        if not fs.oksBase then fs.oksBase = size end
        fs:SetFont(file, fs.oksBase + S.MENU_GROW, flags)
        if fs.SetTextToFit and fs.GetText then fs:SetTextToFit(fs:GetText()) end
    end)
    return desc
end

function S.Menu(owner, build)
    return MenuUtil.CreateContextMenu(owner, function(o, root)
        if root.SetMinimumWidth then pcall(root.SetMinimumWidth, root, S.MENU_WIDTH) end
        local big = {}
        function big:CreateTitle(...) return Bigger(root:CreateTitle(...)) end
        function big:CreateButton(...) return Bigger(root:CreateButton(...)) end
        function big:CreateDivider(...) return root:CreateDivider(...) end
        if root.CreateRadio then function big:CreateRadio(...) return Bigger(root:CreateRadio(...)) end end
        if root.CreateCheckbox then function big:CreateCheckbox(...) return Bigger(root:CreateCheckbox(...)) end end
        -- a long list scrolls instead of running off the screen
        if root.SetScrollMode then function big:SetScrollMode(h) return root:SetScrollMode(h) end end
        build(o, big)
    end)
end

-- A thin scroll bar for a list that scrolls by rows. It shows only when the list
-- is longer than what fits. Drag the thumb or click the track; onScroll(offset).
-- Call bar:Update(offset, visible, total) whenever the list is drawn.
function S.ScrollBar(parent, height, onScroll)
    local bar = CreateFrame("Button", nil, parent)
    bar:SetSize(8, height)
    bar.h = height
    bar.track = bar:CreateTexture(nil, "BACKGROUND")
    bar.track:SetAllPoints()
    bar.track:SetColorTexture(1, 1, 1, 0.1)
    bar.thumb = bar:CreateTexture(nil, "ARTWORK")
    bar.thumb:SetWidth(8)
    bar.thumb:SetColorTexture(S.ACCENT[1], S.ACCENT[2], S.ACCENT[3], 0.9)
    bar.offset, bar.visible, bar.total = 0, 1, 1
    function bar:Update(offset, visible, total)
        self.offset, self.visible, self.total = offset, visible, total
        if total <= visible then self:Hide(); return end
        self:Show()
        local th = math.max(18, self.h * visible / total)
        self.thumb:ClearAllPoints()
        self.thumb:SetPoint("TOP", 0, -(self.h - th) * (offset / (total - visible)))
        self.thumb:SetHeight(th)
    end
    local function FromCursor(self)
        local _, y = GetCursorPosition()
        local scale, top = self:GetEffectiveScale(), self:GetTop()
        if not (y and scale and top) then return end
        local frac = math.max(0, math.min(1, (top - y / scale) / self.h))
        local off = math.floor(frac * (self.total - self.visible) + 0.5)
        if off ~= self.offset then onScroll(off) end
    end
    bar:SetScript("OnMouseDown", function(self) FromCursor(self); self:SetScript("OnUpdate", FromCursor) end)
    bar:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    bar:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    bar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("The list is longer", 1, 1, 1)
        GameTooltip:AddLine("Drag this, or use the mouse wheel over the list.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function() GameTooltip_Hide() end)
    bar:Hide()
    return bar
end

-- A small grey icon with no border, white under the mouse: the buttons in
-- EllesmereUI's damage meter header. `glyph` is a texture path, or text.
function S.IconButton(parent, glyph, onClick, tip, title)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    local isTexture = glyph:find("\\", 1, true) ~= nil
    if isTexture then
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("CENTER")
        b.icon:SetSize(12, 12)
        b.icon:SetTexture(glyph)
        b.icon:SetDesaturated(true)
        b.icon:SetVertexColor(0.6, 0.6, 0.62)
    else
        b.text = S.Text(b, "GameFontHighlightSmall", "CENTER")
        b.text:SetPoint("CENTER")
        b.text:SetText(glyph)
        b.text:SetTextColor(0.6, 0.6, 0.62)
        b:SetWidth(math.max(16, (b.text:GetStringWidth() or 20) + 6))
        b.SetText = function(self, t)
            self.text:SetText(t)
            self:SetWidth(math.max(16, (self.text:GetStringWidth() or 20) + 6))
        end
    end
    local function Tint(v)
        if b.icon then b.icon:SetVertexColor(v, v, v + 0.02) end
        if b.text then b.text:SetTextColor(v, v, v + 0.02) end
    end
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        Tint(1)
        if tip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(title or "", 1, 1, 1)
            GameTooltip:AddLine(tip, nil, nil, nil, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function() Tint(0.6); GameTooltip_Hide() end)
    return b
end

-- A soft dark shadow around a frame instead of a hard border, like
-- EllesmereUI's damage meter. Four gradient strips and four corner squares.
local function Grad(t, orient, a1, a2)
    if t.SetGradient and CreateColor then
        t:SetColorTexture(1, 1, 1, 1)
        t:SetGradient(orient, CreateColor(0, 0, 0, a1), CreateColor(0, 0, 0, a2))
    else
        t:SetColorTexture(0, 0, 0, (a1 + a2) / 2)
    end
end

function S.Shadow(f, size, alpha)
    size, alpha = size or 6, alpha or 0.7
    if f.shadow then return end
    if S.look == "wow" then
        -- The game's look: the dialog border (the one of the game's own popups) around
        -- the window. It sits on a frame a little larger than the window, so nothing
        -- inside has to move. The window keeps a plain dark fill for readable text.
        local border = CreateFrame("Frame", nil, f, S.TEMPLATE)
        border:SetPoint("TOPLEFT", -9, 9)
        border:SetPoint("BOTTOMRIGHT", 9, -9)
        border:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
        if border.SetBackdrop then
            border:SetBackdrop(WOW_WINDOW)
            border:SetBackdropColor(1, 1, 1, 1)
            border:SetBackdropBorderColor(1, 1, 1, 1)
        end
        if f.SetBackdrop then
            f:SetBackdrop(WOW_PLAIN)
            Fill(f, S.BG)
        end
        f.wowBorder = border.SetBackdropBorderColor and border or nil
        f.shadow = border
        return
    end
    local holder = CreateFrame("Frame", nil, f)
    holder:SetPoint("TOPLEFT", -size, size)
    holder:SetPoint("BOTTOMRIGHT", size, -size)
    holder:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
    local function T() return holder:CreateTexture(nil, "BACKGROUND") end
    local l, r, t, b = T(), T(), T(), T()
    l:SetPoint("TOPRIGHT", f, "TOPLEFT"); l:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT"); l:SetWidth(size)
    Grad(l, "HORIZONTAL", 0, alpha)
    r:SetPoint("TOPLEFT", f, "TOPRIGHT"); r:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT"); r:SetWidth(size)
    Grad(r, "HORIZONTAL", alpha, 0)
    t:SetPoint("BOTTOMLEFT", f, "TOPLEFT"); t:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT"); t:SetHeight(size)
    Grad(t, "VERTICAL", alpha, 0)
    b:SetPoint("TOPLEFT", f, "BOTTOMLEFT"); b:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT"); b:SetHeight(size)
    Grad(b, "VERTICAL", 0, alpha)
    -- Corners: a fainter square each, fading outward.
    local corners = {
        { "BOTTOMRIGHT", "TOPLEFT", "HORIZONTAL", 0, alpha * 0.45 },
        { "BOTTOMLEFT", "TOPRIGHT", "HORIZONTAL", alpha * 0.45, 0 },
        { "TOPRIGHT", "BOTTOMLEFT", "HORIZONTAL", 0, alpha * 0.45 },
        { "TOPLEFT", "BOTTOMRIGHT", "HORIZONTAL", alpha * 0.45, 0 },
    }
    for _, c in ipairs(corners) do
        local tx = T()
        tx:SetSize(size, size)
        tx:SetPoint(c[1], f, c[2])
        Grad(tx, c[3], c[4], c[5])
    end
    f.shadow = holder
    -- The hard edge becomes a thin black line, as on the damage meter.
    if f.SetBackdropBorderColor then f:SetBackdropBorderColor(0, 0, 0, 0.9) end
end
