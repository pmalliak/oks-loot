-- Minimap.lua: a round button on the minimap rim, like other addons' buttons
-- (small icon inside the gold ring).
-- Left click opens or closes the OKS Loot window. Drag it around the rim.
local ADDON, ns = ...
local S = ns.Style

local button

-- Follows a square rim when the minimap is square (EllesmereUI, ElvUI).
local function Spot(angle)
    local w = (Minimap:GetWidth() or 140) / 2
    local h = (Minimap:GetHeight() or 140) / 2
    local r = math.rad(angle)
    local cx, cy = math.cos(r), math.sin(r)
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then
        local m = math.max(math.abs(cx), math.abs(cy))
        return cx / m * w, cy / m * h
    end
    return cx * (w + 10), cy * (h + 10)
end

local function Place()
    button:ClearAllPoints()
    local x, y = Spot(ns.db.minimapAngle or 200)
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function FollowCursor()
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    cx, cy = cx / scale, cy / scale
    ns.db.minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
    Place()
end

function ns.BuildMinimap()
    if button or not Minimap then return end
    -- The same parts and sizes other addons' minimap buttons use.
    button = CreateFrame("Button", "OKSLootMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(24, 24)
    bg:SetPoint("CENTER")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- round the icon where the client can
    if button.CreateMaskTexture and icon.AddMaskTexture then
        local mask = button:CreateMaskTexture()
        if mask then
            mask:SetAllPoints(icon)
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            icon:AddMaskTexture(mask)
        end
    end
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    -- A minimap button bar may resize the button: keep ring, background and icon in
    -- proportion and centred (the ring art is drawn off-centre, hence the offset).
    local function FitRound(self)
        local k = (self:GetWidth() or 31) / 31
        if k <= 0 then k = 1 end
        ring:SetSize(50 * k, 50 * k)
        ring:ClearAllPoints()
        ring:SetPoint("TOPLEFT", self, "CENTER", -15.5 * k, 15.5 * k)
        bg:SetSize(24 * k, 24 * k)
        icon:SetSize(18 * k, 18 * k)
    end
    FitRound(button)
    button:SetScript("OnSizeChanged", FitRound)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    Place()

    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowCursor) end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self.dragEnded = GetTime()
    end)
    button:SetScript("OnClick", function(self, mouse)
        if self.dragEnded and GetTime() - self.dragEnded < 0.2 then return end
        if mouse == "RightButton" then ns.ToggleMain("options") else ns.ToggleMain() end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("OKS Loot", 1, 1, 1)
        GameTooltip:AddLine("Left click: +1s and loot history")
        GameTooltip:AddLine("Right click: settings")
        GameTooltip:AddLine("Drag: move it around the minimap", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    button:SetShown(ns.db.minimap)
end

function ns.SetMinimap(on)
    ns.db.minimap = on and true or false
    if not button and on then ns.BuildMinimap() end
    if button then button:SetShown(ns.db.minimap) end
    ns.Changed()
end
