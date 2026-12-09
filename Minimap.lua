-- Minimap.lua: a small square button on the minimap rim.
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
    return cx * (w + 5), cy * (h + 5)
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
    button = CreateFrame("Button", "OKSLootMinimapButton", Minimap, S.TEMPLATE)
    button:SetSize(24, 24)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    S.Flat(button, 0, 0, 0, 1)
    S.Shadow(button, 4, 0.7)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local hl = button:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", -1, 1)
    hl:SetColorTexture(1, 1, 1, 0.15)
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
