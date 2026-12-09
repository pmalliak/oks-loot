-- Consumables.lua: what to bring to a raid. For your role and the raid's
-- length it lists the best consumable of each kind plus the lower ranks,
-- how many you need, how many you have and what the rest costs.
--
-- The addon only ships item IDs per kind. What an item gives (stat, amount,
-- how long it lasts) is read from its tooltip in game, so new items and
-- changed numbers need no data update. English client text is assumed.
local ADDON, ns = ...
local M = ns.Market

local C = {}
ns.Cons = C

C.KINDS = { "flask", "elixir", "food", "weapon", "scroll", "potion", "other" }
C.KIND_LABEL = {
    flask = "Flask", elixir = "Elixir", food = "Food", weapon = "Weapon", scroll = "Scroll",
    potion = "Potion", other = "Other",
}
-- Minutes a buff lasts when the tooltip does not say.
C.DEFAULT_MINUTES = { flask = 120, elixir = 60, food = 30, weapon = 30, scroll = 30 }

C.ITEMS = {
    flask = { 274273, 274274, 274275, 274276, 13510, 13511, 13512, 13513 },
    elixir = {
        250328, 250333, 250337, 250343, 250350, 250351, 9206, 13454, 13452, 12820, 13453, 246948, 250332, 250349,
        9264, 21546, 9187, 9155, 17708, 217398, 8949, 250331, 250342, 3391, 3390, 6373, 250330, 2457, 2454, 8410,
        8412, 247754, 247755, 20079, 250329, 250335, 250336, 250338, 250341, 250347, 250348, 20004, 250334, 250346,
        250354, 13445, 20007, 9088, 13447, 9179, 8951, 3826, 3825, 250340, 250345, 250353, 3389, 3388, 3383, 250339,
        250344, 2458, 3382, 5997, 8411, 8423, 8424,
    },
    food = {
        238638, 13933, 13934, 13935, 20452, 21023, 249870, 249876, 250066, 250067, 250068, 250069, 250070, 250071,
        250072, 250075, 16971, 6887, 12212, 12218, 13927, 13928, 13929, 13931, 13932, 17222, 18045, 18254, 249869,
        249875, 250065, 250076, 286152, 21217, 3728, 4457, 6038, 8364, 12215, 12216, 13851, 20074, 249868, 249874,
        250073, 250074, 250078, 274971, 274976, 12209, 12210, 12214, 249867, 249873, 21072, 12213, 249866, 249872,
        250077, 250080, 263509, 263512, 268912, 268913, 249865, 249871, 250079, 12217, 18284, 21151,
    },
    weapon = {
        20750, 20749, 20748, 20747, 20746, 20745, 20744, 23123, 3829, 3824, 23122, 18262, 12404, 7964, 2871, 2863,
        2862, 12643, 7965, 3241, 3240, 3239,
    },
    scroll = { 10309, 10310, 10307, 10308, 10305, 10306, 4425, 4426, 4419, 4422, 4421, 4424 },
    potion = {
        13446, 241650, 3928, 18839, 247242, 1710, 247241, 929, 247240,   -- healing
        13444, 13443, 6149, 3827, 3385,                                   -- mana
        250943, 9224, 250955, 250954, 20520, 12662, 250953,              -- combat potions and runes
    },
    other = {
        12451, 12460, 12455, 12457, 8956, 5634, 3387,
        13457, 13456, 13458, 13459, 13461, 6049, 6050, 6048, 6052,   -- protection potions
    },
}

-- Stat keys and how they read on the consumables tab.
C.STAT_LABEL = {
    str = "Strength", agi = "Agility", sta = "Stamina", int = "Intellect", spi = "Spirit", ap = "Attack power",
    spell = "Spell damage", heal = "Healing", mp5 = "Mana regen", armor = "Armor", hp = "Health", maxmana = "Max mana",
    crit = "Crit", wdmg = "Weapon damage", def = "Defense", hpot = "Healing potion", mpot = "Mana potion",
    r_fire = "Fire resist", r_frost = "Frost resist", r_nature = "Nature resist", r_shadow = "Shadow resist",
    r_arcane = "Arcane resist", misc = "Other",
}
-- Resistance rows are offered to every role, switched off until you tick them.
C.RESIST = { "r_fire", "r_nature", "r_shadow", "r_frost", "r_arcane" }
local SCHOOL = { r_fire = "fire", r_frost = "frost", r_nature = "nature", r_shadow = "shadow", r_arcane = "arcane" }

C.ROLES = { "tank", "melee", "ranged", "caster", "healer" }
C.ROLE_LABEL = { tank = "Tank", melee = "Melee", ranged = "Ranged", caster = "Caster", healer = "Healer" }
-- The stats each role wants, most wanted first.
C.ROLE_STATS = {
    tank = { "hp", "sta", "armor", "def", "str", "agi", "wdmg", "hpot" },
    melee = { "ap", "str", "agi", "crit", "wdmg", "hpot" },
    ranged = { "agi", "ap", "crit", "maxmana", "mp5", "hpot", "mpot" },
    caster = { "spell", "int", "crit", "maxmana", "mp5", "spi", "hpot", "mpot" },
    healer = { "heal", "mp5", "int", "spi", "maxmana", "hpot", "mpot" },
}
local CLASS_ROLE = {
    WARRIOR = "melee", ROGUE = "melee", HUNTER = "ranged", MAGE = "caster", WARLOCK = "caster",
    PRIEST = "healer", PALADIN = "healer", SHAMAN = "healer", DRUID = "healer",
}

-- Tooltip reading ---------------------------------------------------------------
local function Number(text)
    -- "1050 to 1750" counts as the higher number; "1,200" as 1200.
    local best
    for n in text:gsub(",", ""):gmatch("%d+") do
        n = tonumber(n)
        if not best or n > best then best = n end
    end
    return best or 0
end

-- text: the effect lines of a tooltip. Returns { stats = { key = amount }, minutes = n or nil }.
function C.Parse(text)
    local out = { stats = {} }
    if type(text) ~= "string" then return out end
    local t = text:lower()
    -- Food: only the Well Fed part counts, not the health it restores while eating.
    local fed = t:find("well fed", 1, true)
    if fed then t = t:sub(fed) end
    local hrs = t:match("(%d+%.?%d*) ?hrs?") or t:match("(%d+%.?%d*) ?hours?")
    local min = t:match("(%d+) ?min")
    local sec = t:match("(%d+) ?sec")
    if hrs then out.minutes = tonumber(hrs) * 60
    elseif min then out.minutes = tonumber(min)
    elseif sec then out.minutes = tonumber(sec) / 60 end
    -- Take the duration out so its number is not read as the amount.
    local body = t:gsub("for %d+%.?%d* ?hrs?", ""):gsub("for %d+%.?%d* ?hours?", ""):gsub("for %d+ ?min%a*", "")
        :gsub("for %d+ ?sec%a*", ""):gsub("lasts %d+%.?%d* ?%a+", "")
    local amount = Number(body)
    local function set(key) out.stats[key] = amount end
    if body:find("restores? [%d,]+ to [%d,]+ health") or body:find("restores? [%d,]+ health") then set("hpot") end
    if body:find("restores? [%d,]+ to [%d,]+ mana") or body:find("restores? [%d,]+ mana") then set("mpot") end
    if out.stats.hpot or out.stats.mpot then return out end
    if body:find("all stats") then
        for _, k in ipairs({ "str", "agi", "sta", "int", "spi" }) do set(k) end
    end
    if body:find("strength") then set("str") end
    if body:find("agility") then set("agi") end
    if body:find("stamina") then set("sta") end
    if body:find("intellect") then set("int") end
    if body:find("spirit") then set("spi") end
    if body:find("attack power") then set("ap") end
    if body:find("mana every 5") or body:find("mana per 5") or body:find("mana regeneration") then set("mp5") end
    if body:find("maximum health") or body:find("max health") then set("hp") end
    if body:find("maximum mana") or body:find("max mana") then set("maxmana") end
    if body:find("critical") or body:find("crit ") then set("crit") end
    if body:find("defense") then set("def") end
    if body:find("armor") then set("armor") end
    if body:find("resist") or body:find("absorb") then
        local all = body:find("all resist") or body:find("all schools") or body:find("all magic")
        for key, word in pairs(SCHOOL) do
            if all or body:find(word) then set(key) end
        end
    end
    local magic = body:find("magical spells and effects") or body:find("spell power")
    if magic or body:find("spell damage") or body:find("damage done by") or body:find("damage dealt by") then set("spell") end
    if magic or body:find("healing") then set("heal") end
    if body:find("weapon") and body:find("damage") and not out.stats.spell then set("wdmg") end
    if next(out.stats) == nil then set("misc") end
    return out
end

-- The effect text of an item: its "Use:" lines and anything about being well fed.
local function TooltipText(id)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
    local parts = {}
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if type(text) == "string" and not ns.IsSecret(text) then
            local low = text:lower()
            if low:find("^use:") or low:find("well fed") or low:find("^equip:") then parts[#parts + 1] = text end
        end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " ")
end

local cache = {}
C.pending = false

-- { id, name, level, icon, stats, minutes } or nil while the game is still loading the item.
function C.Info(id)
    if cache[id] then return cache[id] end
    local name, _, _, _, level = C_Item.GetItemInfo(id)
    if not name then
        C_Item.RequestLoadItemDataByID(id)
        C.pending = true
        return nil
    end
    local text = TooltipText(id)
    if not text then C.pending = true end
    local parsed = C.Parse(text or "")
    local info = { id = id, name = name, level = level or 0, icon = M.ItemIcon(id), stats = parsed.stats,
        minutes = parsed.minutes }
    if text then cache[id] = info end
    return info
end

function C.Forget()
    wipe(cache)
end

-- Per character settings --------------------------------------------------------
function C.My()
    local db = ns.db
    db.cons = db.cons or {}
    local key = UnitGUID("player") or "unknown"
    local my = db.cons[key]
    if type(my) ~= "table" then
        my = {}
        db.cons[key] = my
    end
    if not my.role then
        local _, class = UnitClass("player")
        my.role = CLASS_ROLE[class] or "melee"
    end
    my.hours = my.hours or 3
    my.potions = my.potions or 4     -- potions per hour of raid
    my.wipes = my.wipes or 0         -- elixirs end when you die: one more set per wipe
    my.pick = my.pick or {}          -- [row key] = itemID chosen
    my.on = my.on or {}              -- [row key] = true/false (nil = default)
    my.need = my.need or {}          -- [row key] = amount typed by hand
    return my
end

-- Rows ----------------------------------------------------------------------------
local function Minutes(kind, info)
    if kind == "potion" then return nil end
    -- Short effects (protection potions, combat potions) are used like potions.
    if info.minutes and info.minutes < 5 and (kind == "other" or kind == "potion") then return nil end
    if info.minutes and info.minutes >= 1 then return info.minutes end
    return C.DEFAULT_MINUTES[kind]
end

function C.NeedFor(kind, info, my)
    local minutes = Minutes(kind, info)
    if not minutes then return math.max(1, math.ceil(my.hours * my.potions)) end
    local n = math.max(1, math.ceil(my.hours * 60 / minutes))
    if kind == "elixir" or kind == "scroll" or kind == "other" then n = n + (my.wipes or 0) end
    return n
end

-- One row per kind and stat your role wants: { key, kind, stat, items = { info, best first }, item, on, need, have, buy, cost }
function C.Rows()
    local my = C.My()
    local level = UnitLevel("player") or 60
    C.pending = false
    local rows = {}
    for _, kind in ipairs(C.KINDS) do
        local first = true
        local stats = {}
        for _, s in ipairs(C.ROLE_STATS[my.role] or {}) do stats[#stats + 1] = s end
        for _, s in ipairs(C.RESIST) do stats[#stats + 1] = s end
        for _, stat in ipairs(stats) do
            local items = {}
            for _, id in ipairs(C.ITEMS[kind]) do
                local info = C.Info(id)
                if info and info.stats[stat] and (info.level or 0) <= level then items[#items + 1] = info end
            end
            if #items > 0 then
                table.sort(items, function(a, b)
                    if a.stats[stat] ~= b.stats[stat] then return a.stats[stat] > b.stats[stat] end
                    if a.level ~= b.level then return a.level > b.level end
                    return a.name < b.name
                end)
                local key = kind .. ":" .. stat
                local item = items[1]
                for _, info in ipairs(items) do
                    if info.id == my.pick[key] then item = info end
                end
                local on = my.on[key]
                if on == nil then on = first and kind ~= "scroll" and kind ~= "other" and not SCHOOL[stat] end
                local need = my.need[key] or C.NeedFor(kind, item, my)
                local have = M.Owned(item.id)
                local buy = math.max(0, need - have)
                rows[#rows + 1] = {
                    key = key, kind = kind, stat = stat, items = items, item = item, on = on and true or false,
                    need = need, typed = my.need[key] ~= nil, have = have, buy = buy,
                    minutes = Minutes(kind, item), price = M.Price(item.id), cost = M.CostFor(item.id, buy),
                }
                if not SCHOOL[stat] then first = false end
            end
        end
    end
    return rows
end

-- What is ticked and still missing: { [itemID] = qty }, total cost, whether a price is unknown.
function C.Shopping(rows)
    local want, total, unknown = {}, 0, false
    for _, r in ipairs(rows or C.Rows()) do
        if r.on and r.buy > 0 then
            want[r.item.id] = math.max(want[r.item.id] or 0, r.buy)
        end
    end
    for id, qty in pairs(want) do
        local cost = M.CostFor(id, qty)
        if cost then total = total + cost else unknown = true end
    end
    return want, total, unknown
end

function C.AddToBuyList()
    local want = C.Shopping()
    local n = 0
    for id, qty in pairs(want) do
        M.ListSet(id, math.max(M.List()[id] or 0, qty))
        n = n + 1
    end
    return n
end
