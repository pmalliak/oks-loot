-- Market.lua: item helpers, prices and the personal buy list (per character).
-- Prices: our own auction house check (under an hour old), then Auctionator,
-- TSM, Naowh, then our own older check. Same sources as OKS Writ Shopper.
local ADDON, ns = ...

local M = {}
ns.Market = M

local MAX_QTY = 9999
local CALLER = "OKSLoot"
local FRESH = 3600
local listeners = {}

function M.Print(fmt, ...)
    ns.Print(select("#", ...) > 0 and fmt:format(...) or fmt)
end

function M.DB()
    local db = ns.db
    db.market = db.market or {}
    local m = db.market
    m.lists = m.lists or {}
    m.prices = m.prices or {}
    m.missing = m.missing or {}
    m.depth = m.depth or {}
    return m
end

local function Positive(v)
    return type(v) == "number" and v > 0 and v or nil
end

-- Items -----------------------------------------------------------------------
function M.ItemName(item, fallback)
    local name = C_Item.GetItemNameByID(item)
    if not name then C_Item.RequestLoadItemDataByID(item) end
    return name or fallback or ("item " .. item)
end

function M.ItemIcon(item)
    return C_Item.GetItemIconByID(item) or 134400
end

-- Bags and bank together.
function M.Owned(item)
    return C_Item.GetItemCount(item, true, false, true) or 0
end

-- Bags only.
function M.InBags(item)
    return C_Item.GetItemCount(item, false, false, false) or 0
end

function M.Money(copper)
    copper = math.floor((copper or 0) + 0.5)
    return C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString and C_CurrencyInfo.GetCoinTextureString(copper)
        or GetMoneyString(copper, true)
end

function M.ShortMoney(c)
    if not c then return "|cff888888?|r" end
    c = math.floor(c + 0.5)
    local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    if g > 0 then return ("%d|cffffd700g|r %d|cffc7c7cfs|r"):format(g, s) end
    if s > 0 then return ("%d|cffc7c7cfs|r %d|cffeda55fc|r"):format(s, cp) end
    return ("%d|cffeda55fc|r"):format(cp)
end

-- Prices ----------------------------------------------------------------------
-- Returns price of one, the source name, and our scan time when it is ours.
function M.Price(item)
    local own = M.DB().prices[item]
    if own and time() - own.t < FRESH then return own.p, "OKS Loot check", own.t end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then
        local ok, v = pcall(api.GetAuctionPriceByItemID, CALLER, item)
        if ok and Positive(v) then return v, "Auctionator" end
    end
    if TSM_API and TSM_API.GetCustomPriceValue then
        for _, source in ipairs({ "dbminbuyout", "dbmarket" }) do
            local ok, v = pcall(TSM_API.GetCustomPriceValue, source, "i:" .. item)
            if ok and Positive(v) then return v, "TSM" end
        end
    end
    local nf = _G.NaowhForever
    if type(nf) == "table" and type(nf.AuctionPrice) == "function" then
        local ok, v = pcall(nf.AuctionPrice, item)
        if ok and Positive(v) then return v, "Naowh" end
    end
    if own then return own.p, "OKS Loot check", own.t end
end

function M.RecordPrice(item, copperEach)
    if Positive(copperEach) then
        M.DB().prices[item] = { p = math.floor(copperEach), t = time() }
        M.DB().missing[item] = nil
    end
end

function M.RecordMissing(item)
    M.DB().missing[item] = time()
    M.DB().depth[item] = nil
end

function M.NotOnAH(item)
    local t = M.DB().missing[item]
    return t ~= nil and time() - t < FRESH
end

local DEPTH_ROWS = 60
function M.RecordDepth(item, rows)
    if #rows == 0 then return end
    table.sort(rows, function(a, b) return a[1] < b[1] end)
    local keep = {}
    for i = 1, math.min(#rows, DEPTH_ROWS) do keep[i] = { math.floor(rows[i][1]), rows[i][2] } end
    M.DB().depth[item] = { t = time(), rows = keep }
end

-- What qty of an item costs: walks the listings of a fresh check like a real
-- purchase, otherwise qty x price. nil when no price is known.
function M.CostFor(item, qty)
    if qty <= 0 then return 0 end
    local d = M.DB().depth[item]
    if d and d.rows and #d.rows > 0 and time() - d.t < FRESH then
        local total, left, last = 0, qty, 0
        for _, r in ipairs(d.rows) do
            local n = math.min(left, r[2])
            total, left, last = total + n * r[1], left - n, r[1]
            if left <= 0 then return total end
        end
        return total + left * last
    end
    local p = M.Price(item)
    return p and p * qty or nil
end

-- Buy list --------------------------------------------------------------------
function M.List()
    local lists = M.DB().lists
    local key = UnitGUID("player") or "unknown"
    if type(lists[key]) ~= "table" then lists[key] = {} end
    return lists[key]
end

function M.Changed()
    for i = 1, #listeners do listeners[i]() end
end

function M.OnChange(fn)
    listeners[#listeners + 1] = fn
end

function M.ListAdd(item, qty)
    local list = M.List()
    list[item] = math.min(MAX_QTY, (list[item] or 0) + qty)
    M.Changed()
end

function M.ListSet(item, qty)
    M.List()[item] = qty > 0 and math.min(MAX_QTY, qty) or nil
    M.Changed()
end

function M.ListClear()
    wipe(M.List())
    M.Changed()
end

function M.ListCount()
    local n = 0
    for _ in pairs(M.List()) do n = n + 1 end
    return n
end
