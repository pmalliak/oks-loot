-- Popup.lua: the raider's roll popup. One button per loot option, plus Pass.
local ADDON, ns = ...
local S = ns.Style

local pop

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
        local p, _, rp, x, y = self:GetPoint(1)
        if p then ns.db.pos.popup = { p, rp, x, y } end
    end)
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

    pop.buttons = {}
    pop:SetScript("OnUpdate", function(self)
        if not self.ends then return end
        local left = self.ends - GetTime()
        if left <= 0 then self:Hide(); return end
        self.bar:SetValue(left / self.total)
    end)
end

-- Same colours as the roll window: first option green, second gold, third blue...
local COLORS = {
    { 0.35, 0.85, 0.35 }, { 0.95, 0.8, 0.3 }, { 0.45, 0.7, 1 },
    { 0.8, 0.55, 0.95 }, { 0.95, 0.5, 0.5 }, { 0.6, 0.9, 0.9 },
}
local PASS_COLOR = { 0.6, 0.6, 0.6 }

local function Paint(b, hover)
    local c = b.tint or PASS_COLOR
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

-- from: who rolled it out; options: { { label, max }, ... } in priority order.
function ns.ShowPopup(from, link, secs, options)
    if not pop then Build() end
    pop.link, pop.ends, pop.total = link, GetTime() + (secs or 30), secs or 30
    ns.popupFrom = from
    local itemID = tonumber(link:match("|Hitem:(%d+)") or "")
    pop.itemID = itemID
    local function ShowItem(l)
        pop.link = l
        pop.item:SetText(l)
        local icon = itemID and (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
            or GetItemIcon and GetItemIcon(itemID))
        pop.icon:SetTexture(icon or 134400)
        -- Window edge, icon border and timer bar follow the item's quality color.
        local r, g, b = S.QualityColor(l, itemID)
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
    ShowItem(link)
    -- An item this client has not seen yet arrives as "[Item 12345]": load it, then
    -- show its real name and quality color.
    if itemID and link:find("[Item " .. itemID .. "]", 1, true) and Item and Item.CreateFromItemID then
        local ok, obj = pcall(Item.CreateFromItemID, Item, itemID)
        if ok and obj and obj.ContinueOnItemLoad then
            pcall(obj.ContinueOnItemLoad, obj, function()
                local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
                local _, real = getInfo and getInfo(itemID)
                if real and pop:IsShown() and pop.itemID == itemID then ShowItem(real) end
            end)
        end
    end
    pop.from:SetText("Rolled out by " .. (ns.Clean(from):match("^(%S+)") or from))

    local count = #options + 1
    local width = math.max(300, count * 74 + 14)
    pop:SetWidth(width)
    local bw = math.floor((width - 20 - (count - 1) * 4) / count)
    for i = 1, math.max(count, #pop.buttons) do
        local b = Button(i)
        if i <= count then
            local o = options[i]
            b:SetSize(bw, 22)
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * (bw + 4), 10)
            b.tint = o and (COLORS[i] or COLORS[#COLORS]) or PASS_COLOR
            Paint(b, false)
            if o then
                b:SetText(o.label)
                b:SetScript("OnClick", function()
                    RandomRoll(1, o.max)
                    pop:Hide()
                end)
            else
                b:SetText("Pass")
                b:SetScript("OnClick", function()
                    ns.SendPass(from)
                    pop:Hide()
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

function ns.TestPopup()
    local link = "|cffff8000|Hitem:19019::::::::60:::::|h[Thunderfury, Blessed Blade of the Windseeker]|h|r"
    ns.ShowPopup(ns.MyName() or "You", link, 30, ns.db.options)
end
