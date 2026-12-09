-- Minimal WoW API stub for OKSEllesmereExtras smoke tests
SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })
SECRETN = setmetatable({}, { __tostring = function() return "SECRETN" end })
function issecretvalue(v) return v == SECRET or v == SECRETN end
local rawtype = type
function type(v) if v == SECRETN then return "number" elseif v == SECRET then return "boolean" end return rawtype(v) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
STANDARD_TEXT_FONT = "font"
CurveConstants = { ScaleTo100 = "scale100" }
LOG = {}
local function log(s) LOG[#LOG+1] = s end

local function obj(kind, parent)
  local o = { _kind = kind, _shown = true, _alpha = 1, _scripts = {}, _attr = {}, _parent = parent, _level = parent and parent._level or 1 }
  setmetatable(o, { __index = function(t, k)
    if type(k) ~= "string" or not k:match("^%u") then return nil end
    local f = function() return nil end
    rawset(t, k, f); return f end })
  o.Show = function(s) local was = s._shown; s._shown = true; if not was and s._scripts.OnShow then s._scripts.OnShow(s) end end
  o.Hide = function(s) local was = s._shown; s._shown = false; if was and s._scripts.OnHide then s._scripts.OnHide(s) end end
  o.SetShown = function(s, v) s._shown = v and true or false end
  o.IsShown = function(s) return s._shown end
  o.IsVisible = function(s) local p = s while p do if not p._shown then return false end p = p._parent end return true end
  o.SetAlpha = function(s, a) s._alpha = a end
  o.GetAlpha = function(s) return s._alpha end
  o.SetAlphaFromBoolean = function(s, v, a, b) s._alpha = "bool"; s._boolArgs = {v, a, b}; log("AFB") end
  o.GetParent = function(s) return s._parent end
  o.SetScript = function(s, n, f) s._scripts[n] = f end
  o.GetScript = function(s, n) return s._scripts[n] end
  o.SetAttribute = function(s, k, v) s._attr[k] = v end
  o.GetAttribute = function(s, k) return s._attr[k] end
  o.GetFrameLevel = function(s) return s._level end
  o.SetFrameLevel = function(s, l) s._level = l end
  o.GetName = function(s) return s._name end
  o.CreateTexture = function(s) return obj("Texture", s) end
  o.SetSize = function(s, w, h) s._w, s._h = w, h end
  o.SetHeight = function(s, h) s._h = h end
  o.GetHeight = function(s) return s._h end
  o.SetEnabled = function(s, v) s._enabled = v end
  o.Click = function(s, b) if s._scripts.OnClick then s._scripts.OnClick(s, b or "LeftButton") end end
  o.SetTexCoord = function(s, ...) s._tc = {...} end
  o.CreateFontString = function(s) local fs = obj("FontString", s)
    fs.SetText = function(f, t) f._text = t end
    fs.GetText = function(f) return f._text end
    fs.GetStringWidth = function() return 40 end
    fs.SetFormattedText = function(f, fmt, v) if issecretvalue(v) then f._text = "SECRET-FMT" else f._text = string.format(fmt, v) end end
    return fs end
  o.CreateAnimationGroup = function(s)
    local ag = obj("AnimationGroup", s)
    ag.Play = function(a) a._playing = true end
    ag.Stop = function(a) a._playing = false end
    ag.IsPlaying = function(a) return a._playing end
    ag.CreateAnimation = function() return obj("Animation") end
    return ag end
  o.RegisterEvent = function(s, e) s._ev = s._ev or {}; s._ev[e] = true end
  o.RegisterUnitEvent = o.RegisterEvent
  o.UnregisterAllEvents = function(s) s._ev = {} end
  return o
end
OBJ = obj
FRAMES = {}
UIParent = obj("Frame")
function CreateFrame(kind, name, parent)
  local f = obj(kind, parent or UIParent)
  f._name = name
  if name then _G[name] = f end
  if kind == "EditBox" then f.SetText = function(s, t) s._text = t end; f.GetText = function(s) return s._text end end
  FRAMES[#FRAMES+1] = f
  return f
end
function FireEvent(ev, ...)
  for _, f in ipairs(FRAMES) do
    if f._ev and f._ev[ev] and f._scripts.OnEvent then f._scripts.OnEvent(f, ev, ...) end
  end
end
function Tick(dt)
  for _, f in ipairs(FRAMES) do if f._scripts.OnUpdate then f._scripts.OnUpdate(f, dt) end end
end


-- OKS Loot specifics
UISpecialFrames = {}
RAID_CLASS_COLORS = { MAGE = { r = 0.4, g = 0.8, b = 1 }, WARRIOR = { r = 0.8, g = 0.6, b = 0.4 } }
RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
YES, NO = "Yes", "No"
SlashCmdList = {}
NOW = 1000
function GetTime() return NOW end
function time() return 1765200000 end
function date(fmt, t) return "08/12 22:00" end
function GetRealmName() return "Forever EU" end
CHAT = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) CHAT[#CHAT+1] = "PRINT " .. m end }
C_ChatInfo = { SendChatMessage = function(m, ch) CHAT[#CHAT+1] = ch .. " " .. m end }
HOOKS = {}
function hooksecurefunc(a, b, c)
  if type(a) == "table" then
    local orig = a[b]
    a[b] = function(...) local r = { orig(...) }; c(...); return unpack(r) end
  else HOOKS[a] = b end
end
tinsert = table.insert
function HandleModifiedItemClick(link) if HOOKS and HOOKS.HandleModifiedItemClick then HOOKS.HandleModifiedItemClick(link) end end
KEYS = {}
function IsAltKeyDown() return KEYS.alt end
function IsShiftKeyDown() return KEYS.shift end
function IsControlKeyDown() return KEYS.ctrl end
-- Raid model: list of { first, last, class }
RAID = {}
function IsInRaid() return #RAID > 5 end
function IsInGroup() return #RAID > 1 end
function GetNumGroupMembers() return #RAID end
function GetNumSubgroupMembers() return #RAID - 1 end
local function who(unit)
  if unit == "player" then return RAID[1] end
  local n = unit:match("^raid(%d+)$"); if n then return RAID[tonumber(n)] end
  n = unit:match("^party(%d+)$"); if n then return RAID[tonumber(n) + 1] end
end
function UnitExists(u) return who(u) ~= nil end
function UnitName(u) local p = who(u); if not p then return nil end; if SECRETNAMES then return SECRET end; return p[1], p[2] end
function UnitClass(u) local p = who(u); return p and p[3], p and p[3] end
function UnitIsGroupLeader(u) return true end
function UnitIsGroupAssistant(u) return false end
C_Item = { GetItemIconByID = function() return 123 end }
function GameTooltip_Hide() end
GameTooltip = OBJ("Frame")
ChatFontNormal = {}
StaticPopupDialogs = {}
function StaticPopup_Show(n) StaticPopupDialogs[n].OnAccept() end
-- Loot window model
LOOT = {}      -- slot -> link
CANDS = {}     -- index -> name as the loot API gives it
GIVEN = {}
function GetNumLootItems() return #LOOT end
function GetLootSlotLink(s) return LOOT[s] end
function GetMasterLootCandidate(s, i) return CANDS[i] end
function GiveMasterLoot(s, i) GIVEN[#GIVEN+1] = { s, CANDS[i] } end

-- 0.3.0 additions
TIMERS = {}
C_Timer = { After = function(s, fn) TIMERS[#TIMERS+1] = fn end }
function RunTimers() local n = 0; while #TIMERS > 0 and n < 500 do local t = table.remove(TIMERS, 1); t(); n = n + 1 end end
GUILD = true
function IsInGuild() return GUILD end
INSTANCE = { "Hyjal Summit", "raid" }
function GetInstanceInfo() return INSTANCE[1], INSTANCE[2] end
function GetServerTime() return SERVERTIME or 1765200000 end
ADDONMSG = {}
BLOCK_ADDON = false
C_ChatInfo.RegisterAddonMessagePrefix = function(p) PREFIXES = p end
C_ChatInfo.SendAddonMessage = function(p, m, ch, target)
  if BLOCK_ADDON then return 9 end
  ADDONMSG[#ADDONMSG+1] = { p = p, m = m, ch = ch, target = target }; return 0
end
ROLLS_DONE = {}
function RandomRoll(a, b) ROLLS_DONE[#ROLLS_DONE+1] = a .. "-" .. b end
function UnitIsPlayer() return true end
local origCF = CreateFrame
function CreateFrame(kind, name, parent, tmpl)
  local f = origCF(kind, name, parent, tmpl)
  if kind == "EditBox" then
    f.HasFocus = function(s) return s._focus end
    f.SetFocus = function(s) s._focus = true; if s._scripts.OnEditFocusGained then s._scripts.OnEditFocusGained(s) end end
    f.ClearFocus = function(s) if s._focus then s._focus = false; if s._scripts.OnEditFocusLost then s._scripts.OnEditFocusLost(s) end end end
    f.HookScript = function(s, n, fn) local o = s._scripts[n]; s._scripts[n] = function(...) if o then o(...) end; fn(...) end end
  end
  if kind == "StatusBar" then f.SetValue = function(s, v) s._value = v end end
  return f
end
function StaticPopup_Show(n, a, b, data) local d = StaticPopupDialogs[n]; d.OnAccept(nil, data) end

-- guild
GUILD_RANK = 0
GUILD_ROSTER = {}   -- { {name, rankIndex}, ... }
function GetGuildInfo(unit) if not GUILD then return nil end return "One Knight Stands", "Rank", GUILD_RANK end
function GetNumGuildMembers() return #GUILD_ROSTER end
function GetGuildRosterInfo(i) local m = GUILD_ROSTER[i]; return m[1], "Rank", m[2] end
function GuildControlGetRankName(i) return ({ "Guild Master", "Officer", "Raider", "Member" })[i] end
C_GuildInfo = { GuildRoster = function() end }
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
Minimap = CreateFrame("Frame", "Minimap", UIParent)
function GetCursorPosition() return 0, 0 end

-- 0.5.0: items, tooltips, auction house
Enum = { AuctionHouseSortOrder = { Price = 1 } }
ITEMS = {}   -- [id] = { name, level, tooltip }
BAGS = {}    -- [id] = count
C_Item.GetItemInfo = function(id) local i = ITEMS[id]; if not i then return nil end
    return i[1], "|cffffffff|Hitem:" .. id .. "|h[" .. i[1] .. "]|h|r", 1, 1, i[2], "Consumable", "", 20 end
C_Item.GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end
C_Item.RequestLoadItemDataByID = function() end
BANK = {}
C_Item.GetItemCount = function(id, bank) return (BAGS[id] or 0) + (bank and BANK[id] or 0) end
C_TooltipInfo = { GetItemByID = function(id) local i = ITEMS[id]; if not i then return nil end
    return { lines = { { leftText = i[1] }, { leftText = "Use: " .. i[3] } } } end }
function UnitGUID(u) return "Player-1-0001" end
function UnitLevel(u) return 60 end
MONEY = 100000000
function GetMoney() return MONEY end
function GetMoneyString(c) return c .. "c" end
PRICES = {}
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, id) return PRICES[id] end } } }
AH = { searches = {}, quotes = {}, bought = {} }
C_AuctionHouse = {
    MakeItemKey = function(id) return { itemID = id } end,
    SendSearchQuery = function(key) AH.searches[#AH.searches + 1] = key.itemID end,
    IsThrottledMessageSystemReady = function() return true end,
    GetNumCommoditySearchResults = function(id) return AH.listings[id] and #AH.listings[id] or 0 end,
    GetCommoditySearchResultInfo = function(id, i) local r = AH.listings[id][i]; return { unitPrice = r[1], quantity = r[2], numOwnerItems = 0 } end,
    HasFullCommoditySearchResults = function() return true end,
    RequestMoreCommoditySearchResults = function() end,
    StartCommoditiesPurchase = function(id, qty) AH.quotes[#AH.quotes + 1] = { id, qty } end,
    ConfirmCommoditiesPurchase = function(id, qty) AH.bought[#AH.bought + 1] = { id, qty } end,
    CancelCommoditiesPurchase = function() end,
}
AH.listings = {}
LOOTMETHOD = { "group" }
function GetLootMethod() return LOOTMETHOD[1], LOOTMETHOD[2], LOOTMETHOD[3] end
function UnitIsUnit(a, b) return who(a) ~= nil and who(a) == who(b) end
