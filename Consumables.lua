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

C.KIND_LABEL = {
    flask = "Flask", elixir = "Elixir", food = "Food", weapon = "Weapon", world = "Blasted Lands",
    potion = "Potion", protect = "Protection",
}
-- Minutes a buff lasts when the tooltip does not say.
C.DEFAULT_MINUTES = { flask = 120, elixir = 60, food = 30, weapon = 30, world = 60 }

C.MIN_PULLS = 2

C.ROLES = { "tank", "melee", "ranged", "caster", "healer" }
C.ROLE_LABEL = { tank = "Tank", melee = "Melee", ranged = "Ranged", caster = "Caster", healer = "Healer" }
local CLASS_ROLE = {
    WARRIOR = "melee", ROGUE = "melee", HUNTER = "ranged", MAGE = "caster", WARLOCK = "caster",
    PRIEST = "healer", PALADIN = "healer", SHAMAN = "healer", DRUID = "healer",
}

-- The list. One row per group: things in one group do not stack, so you bring
-- one of them. Items are best first, the rest are the cheaper or lower ranks.
-- Built from the stacking groups of Wowhead's "Consumables for Raiding
-- Overview" guide for WoW: Forever (patch 1.60.1), written in our own words.
--   roles: who sees the row (T tank, M melee, R ranged, C caster, H healer; nil = everyone)
--   only / never: class filter      on: ticked by default      one: you can only carry one
local T, Me, R, Cs, H = "tank", "melee", "ranged", "caster", "healer"
C.GROUPS = {
    -- Flask: one at a time, 2 hours, stays through death.
    { key = "flask_t", kind = "flask", label = "Flask", roles = { T }, on = true, items = { 13510, 13513, 13506 } },
    { key = "flask_m", kind = "flask", label = "Flask", roles = { Me }, on = true, items = { 13510, 274275 } },
    { key = "flask_r", kind = "flask", label = "Flask", roles = { R }, on = true, items = { 274273, 274274, 13510 } },
    { key = "flask_c", kind = "flask", label = "Flask", roles = { Cs }, on = true, items = { 13512, 274273, 274276 } },
    { key = "flask_h", kind = "flask", label = "Flask", roles = { H }, on = true, items = { 13511, 274274, 274276 } },
    -- Elixirs and Juju: one per stat.
    { key = "e_str", kind = "elixir", label = "Strength", roles = { Me, T }, never = { ROGUE = true, HUNTER = true },
        on = true, items = { 250351, 12451, 9206 } },
    { key = "e_agi", kind = "elixir", label = "Agility", roles = { Me, R, T }, on = true, items = { 13452, 250328, 9187 } },
    { key = "e_ap", kind = "elixir", label = "Attack power", roles = { Me, R }, on = true, items = { 12460, 12820, 246948 } },
    { key = "e_hp", kind = "elixir", label = "Max health", roles = { T }, on = true,
        items = { 250329, 250335, 250334, 3825, 2458 } },
    { key = "e_armor", kind = "elixir", label = "Armor", roles = { T }, on = true, items = { 13445, 250329 } },
    { key = "e_spell", kind = "elixir", label = "Spell power", roles = { Cs }, on = true,
        items = { 13454, 9155, 250342, 247754 } },
    { key = "e_school", kind = "elixir", label = "School damage", roles = { Cs }, items = { 9264, 6373, 17708, 250343, 21546 } },
    { key = "e_heal", kind = "elixir", label = "Healing", roles = { H }, on = true, items = { 250333 } },
    { key = "e_mp5", kind = "elixir", label = "Mana regen", roles = { H, Cs }, on = true,
        items = { 250341, 20007, 250340, 250339, 250336 } },
    { key = "e_crit", kind = "elixir", label = "2% crit", roles = { Cs, H }, items = { 250337, 250338, 250348 } },
    { key = "e_int", kind = "elixir", label = "Intellect", roles = { Cs, H }, items = { 9179, 250354, 250353 } },
    { key = "e_spi", kind = "elixir", label = "Spirit", roles = { H }, items = { 250347 } },
    { key = "e_regen", kind = "elixir", label = "Health regen", roles = { T }, items = { 3826, 250336 } },
    { key = "e_arthas", kind = "elixir", label = "Gift of Arthas", roles = { T }, items = { 9088 } },
    { key = "e_phys", kind = "elixir", label = "Physical damage", roles = { Me, R }, items = { 247755, 5206 } },
    -- Food: one Well Fed buff. Chili and one alcohol go on top.
    { key = "f_t", kind = "food", label = "Well Fed", roles = { T }, on = true, items = { 250081, 250068 } },
    { key = "f_m", kind = "food", label = "Well Fed", roles = { Me }, on = true, items = { 250070, 250071, 20452, 13928 } },
    { key = "f_r", kind = "food", label = "Well Fed", roles = { R }, on = true, items = { 13928, 250070 } },
    { key = "f_c", kind = "food", label = "Well Fed", roles = { Cs }, on = true, items = { 13933, 13935, 250066, 250067 } },
    { key = "f_h", kind = "food", label = "Well Fed", roles = { H }, on = true, items = { 249870, 249876, 250066, 250067 } },
    { key = "f_chili", kind = "food", label = "Dragonbreath Chili", roles = { T, Me }, items = { 12217 } },
    { key = "f_rum", kind = "food", label = "Alcohol", roles = { T }, items = { 21151 } },
    { key = "f_stout", kind = "food", label = "Alcohol", roles = { H }, items = { 18284 } },
    -- Weapon oil or stone: one per weapon.
    { key = "w_m", kind = "weapon", label = "Stone or oil", roles = { Me, T }, on = true,
        items = { 18262, 12404, 12643, 3824, 3829 } },
    { key = "w_c", kind = "weapon", label = "Oil", roles = { Cs }, on = true, items = { 20749, 20750, 20746, 20744 } },
    { key = "w_h", kind = "weapon", label = "Oil", roles = { H }, on = true, items = { 20748, 20749, 20747, 20745 } },
    -- Blasted Lands buffs: one active, and you can only carry one of each.
    { key = "bl_t", kind = "world", label = "Buff", roles = { T }, one = true, items = { 8411, 8410 } },
    { key = "bl_m", kind = "world", label = "Buff", roles = { Me }, one = true, items = { 8410, 8412 } },
    { key = "bl_r", kind = "world", label = "Buff", roles = { R }, one = true, items = { 8412 } },
    { key = "bl_c", kind = "world", label = "Buff", roles = { Cs }, one = true, items = { 8423 } },
    { key = "bl_h", kind = "world", label = "Buff", roles = { H }, one = true, items = { 8424, 8423 } },
    -- Potions (shared 2 minute cooldown) and runes (their own 2 minute cooldown).
    { key = "p_heal", kind = "potion", label = "Healing", on = true, items = { 13446, 241650, 3928 } },
    { key = "p_mana", kind = "potion", label = "Mana", roles = { Cs, H, R }, on = true, items = { 13444, 13443 } },
    { key = "p_spell", kind = "potion", label = "Spell damage", roles = { Cs }, items = { 250937 } },
    { key = "p_ap", kind = "potion", label = "Attack power", roles = { Me, R }, items = { 250943 } },
    { key = "p_rage", kind = "potion", label = "Rage", roles = { Me, T }, only = { WARRIOR = true, DRUID = true },
        items = { 13442, 5633 } },
    { key = "p_armor", kind = "potion", label = "Armor", roles = { T }, items = { 13455 } },
    { key = "p_mend", kind = "potion", label = "Healing power", roles = { H }, items = { 250949 } },
    { key = "p_rune", kind = "potion", label = "Rune", roles = { Cs, H }, items = { 20520, 12662 } },
    { key = "p_tea", kind = "potion", label = "Thistle Tea", only = { ROGUE = true }, items = { 7676 } },
    { key = "p_free", kind = "potion", label = "Utility", items = { 5634, 20008, 3387, 2459 } },
    -- Protection potions: only when a fight asks for it.
    { key = "r_fire", kind = "protect", label = "Fire", items = { 13457, 6049 } },
    { key = "r_nature", kind = "protect", label = "Nature", items = { 13458, 6052 } },
    { key = "r_shadow", kind = "protect", label = "Shadow", items = { 13459, 6048 } },
    { key = "r_frost", kind = "protect", label = "Frost", items = { 13456, 6050 } },
    { key = "r_arcane", kind = "protect", label = "Arcane", items = { 13461 } },
    { key = "r_holy", kind = "protect", label = "Holy", items = { 13460 } },
}

local SCHOOL = { r_fire = "fire", r_frost = "frost", r_nature = "nature", r_shadow = "shadow", r_arcane = "arcane" }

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
    if not my.v3 then my.v3, my.hours, my.potions = true, 4, nil end   -- 0.6.2: 4 hour raid by default
    my.hours = my.hours or 4
    if not my.v2 then    -- 0.6.0: new list, new row keys, calmer potion default
        my.v2, my.pick, my.on, my.need = true, {}, {}, {}
    end
    my.wph = my.wph or 4             -- wipes per hour: elixirs and food end when you die
    my.pick = my.pick or {}          -- [row key] = itemID chosen
    my.on = my.on or {}              -- [row key] = true/false (nil = default)
    my.need = my.need or {}          -- [row key] = amount typed by hand
    return my
end

-- Rows ----------------------------------------------------------------------------
local function Minutes(kind, info)
    if kind == "potion" or kind == "protect" then return nil end
    if info.minutes and info.minutes >= 1 then return info.minutes end
    return C.DEFAULT_MINUTES[kind]
end

function C.NeedFor(g, info, my)
    if g.one then return 1 end
    local minutes = Minutes(g.kind, info)
    -- Potions work at once and share a cooldown: count one per pull. Pulls per hour
    -- follow the wipes per hour, and never fewer than 2.
    if not minutes then return math.max(1, math.ceil(my.hours * math.max(my.wph or 0, C.MIN_PULLS) - 0.001)) end
    -- Elixirs and food end when you die, so they never last longer than the time between wipes.
    local wph = my.wph or 0
    if (g.kind == "elixir" or g.kind == "food") and wph > 0 then minutes = math.min(minutes, 60 / wph) end
    local n = math.max(1, math.ceil(my.hours * 60 / minutes - 0.001))
    return n
end

local function Shown(g, role, class)
    if g.only and not g.only[class] then return false end
    if g.never and g.never[class] then return false end
    if not g.roles then return true end
    for _, r in ipairs(g.roles) do if r == role then return true end end
    return false
end

-- One row per group for your role and class:
-- { key, kind, label, items = { info, best first }, item, on, need, have, buy, minutes, price, cost }
function C.Rows()
    local my = C.My()
    local level = UnitLevel("player") or 60
    local _, class = UnitClass("player")
    C.pending = false
    local rows = {}
    for _, g in ipairs(C.GROUPS) do
        if Shown(g, my.role, class) then
            local items = {}
            for _, id in ipairs(g.items) do
                local info = C.Info(id)
                if info and (info.level or 0) <= level then items[#items + 1] = info end
            end
            if #items > 0 then
                local item = items[1]
                for _, info in ipairs(items) do
                    if info.id == my.pick[g.key] then item = info end
                end
                local on = my.on[g.key]
                if on == nil then on = g.on or false end
                local need = my.need[g.key] or C.NeedFor(g, item, my)
                local have = M.Owned(item.id)
                local buy = math.max(0, need - have)
                rows[#rows + 1] = {
                    key = g.key, kind = g.kind, label = g.label, items = items, item = item, on = on and true or false,
                    need = need, typed = my.need[g.key] ~= nil, have = have, buy = buy, one = g.one,
                    minutes = Minutes(g.kind, item), price = M.Price(item.id), cost = M.CostFor(item.id, buy),
                }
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
