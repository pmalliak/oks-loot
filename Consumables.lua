-- Consumables.lua: what to bring to a raid. For your spec and the raid's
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
    flask = "Flask (one, stays through death)", elixir = "Elixirs and juju (one per row, lost on death)",
    food = "Food and drink (lost on death)", weapon = "Weapon and mage scrolls", world = "Blasted Lands buff (one)",
    potion = "Potions (one per pull)", protect = "Potions (one per pull)",
}
-- Minutes a buff lasts when the tooltip does not say.
C.DEFAULT_MINUTES = { flask = 120, elixir = 60, food = 30, weapon = 30, world = 60 }

C.MIN_PULLS = 2

-- Rows. Things in one row do not stack with each other, so you bring one of
-- them. Items are best first, then the alternatives. Taken from the consumable
-- tables of Wowhead's class guides for WoW: Forever (patch 1.60.1) and its
-- "Consumables for Raiding Overview" guide; labels are our own words.
-- No explosives or things a class makes for itself, except the mage scrolls Panos asked for.
local function R(kind, label, items, one) return { kind = kind, label = label, items = items, one = one } end
C.ROW = {
    -- Flask: one at a time, 2 hours, stays through death.
    fl_titans = R("flask", "Health", { 13510, 274275 }),
    fl_melee = R("flask", "Melee", { 274275, 274274, 13510 }),
    fl_power = R("flask", "Spell power", { 13512, 274273, 274276 }),
    fl_wis = R("flask", "Mana", { 13511, 274274, 274276 }),
    fl_hunt = R("flask", "Ranged", { 274274, 274275, 13511 }),
    fl_res = R("flask", "Magic resistance", { 13513 }),
    -- Elixirs and juju: one per stat.
    str = R("elixir", "Strength", { 12451, 9206, 250351 }),
    str_g = R("elixir", "Strength", { 250351, 12451, 9206 }),
    agi = R("elixir", "Agility", { 13452, 9187, 250328 }),
    ap = R("elixir", "Attack power", { 12460, 12820, 246948 }),
    hparm = R("elixir", "Health and armor", { 250329, 250335, 13445 }),
    hp = R("elixir", "Health", { 250335, 250329 }),
    arthas = R("elixir", "Enemy damage taken", { 9088 }),
    phys = R("elixir", "Physical damage", { 247755, 5206 }),
    regen = R("elixir", "Health regen", { 3826, 250336 }),
    sp = R("elixir", "Spell power", { 13454, 9155, 250342 }),
    fire = R("elixir", "Fire damage", { 6373 }),
    frost = R("elixir", "Frost damage", { 17708 }),
    shadow = R("elixir", "Shadow damage", { 9264 }),
    nature = R("elixir", "Nature damage", { 250343 }),
    holy = R("elixir", "Holy damage", { 21546 }),
    crit_i = R("elixir", "2% crit", { 250337, 250338, 250348 }),
    crit_s = R("elixir", "2% crit", { 250348, 250338, 250337 }),
    mp5 = R("elixir", "Mana regen", { 250341, 20007, 250340 }),
    int = R("elixir", "Intellect", { 9179, 250354, 250353 }),
    spi = R("elixir", "Spirit", { 250347 }),
    heal = R("elixir", "Healing", { 250333 }),
    -- Food: one Well Fed, plus chili, plus one alcohol.
    f_tank = R("food", "Well Fed", { 250081, 250068, 250070, 250071, 16766 }),
    f_ptank = R("food", "Well Fed", { 250081, 250068, 13933, 13935 }),
    f_str = R("food", "Well Fed", { 20452, 250070, 250071, 250065, 13810 }),
    f_agi = R("food", "Well Fed", { 250072, 250069, 250070, 250071 }),
    f_rogue = R("food", "Well Fed", { 250069, 250072, 13934, 13932 }),
    f_sp = R("food", "Well Fed", { 13933, 13935, 13931, 274971 }),
    f_heal = R("food", "Well Fed", { 249870, 249876, 250066 }),
    f_enh = R("food", "Well Fed", { 13928, 250067 }),
    chili = R("food", "Fire proc", { 12217 }),
    rum = R("food", "Alcohol", { 21151, 227286, 18269, 21114 }),
    stout = R("food", "Alcohol", { 18284, 21151, 18269 }),
    -- Weapon: one oil or stone per weapon.
    w_stone = R("weapon", "Stone", { 12404, 12643, 18262 }),
    w_tank = R("weapon", "Stone or oil", { 12404, 12643, 3829, 3824 }),
    w_proc = R("weapon", "Oil", { 3829, 3824, 20750 }),
    w_ret = R("weapon", "Oil or stone", { 3824, 3829, 20749, 12404 }),
    w_wiz = R("weapon", "Oil", { 20750, 20746, 20744 }),
    w_mana = R("weapon", "Oil", { 20747, 20750, 20746 }),
    -- Mage scrolls (Forever): a staff imbue goes on top of the oil, one at a time, 1 hour.
    -- The cat familiar is its own buff, 1 hour.
    sc_fire = R("weapon", "Staff imbue scroll", { 277500, 277502, 277497, 277494 }),
    sc_frost = R("weapon", "Staff imbue scroll", { 277501, 277502, 277496, 277494 }),
    sc_arc = R("weapon", "Staff imbue scroll", { 277502, 277500, 277501, 277494 }),
    sc_cat = R("weapon", "Familiar scroll", { 277493 }),
    -- Blasted Lands: one buff, and only one of each fits in your bags.
    bl_tank = R("world", "Buff", { 8411, 8412, 8410 }, true),
    bl_str = R("world", "Buff", { 8410, 8412 }, true),
    bl_agi = R("world", "Buff", { 8412, 8410 }, true),
    bl_int = R("world", "Buff", { 8423 }, true),
    bl_heal = R("world", "Buff", { 8424, 8423 }, true),
    -- Potions share a 2 minute cooldown; runes and tea share another.
    p_heal = R("potion", "Healing", { 13446, 241650 }),
    p_mana = R("potion", "Mana", { 13444, 13443 }),
    p_spell = R("potion", "Spell damage", { 250937, 250936 }),
    p_frenzy = R("potion", "Attack power", { 250943 }),
    p_rage = R("potion", "Rage", { 13442, 5633 }),
    p_armor = R("potion", "Armor", { 13455 }),
    p_dmg = R("potion", "Area damage", { 250951, 250950, 250953 }),
    p_slay = R("potion", "Demons / beasts", { 9224, 250955 }),
    p_mend = R("potion", "Healing power", { 250949 }),
    p_util = R("potion", "Utility", { 3387, 5634, 20008, 2459 }),
    rune = R("potion", "Rune", { 20520, 12662 }),
    tea = R("potion", "Energy", { 7676 }),
    -- One row for all schools: pick the school the fight needs.
    protect = R("protect", "Magic protection", { 13457, 13459, 13458, 13456, 13461, 13460 }),
}

-- What each spec brings: row keys in list order. "+" = ticked at the start
-- (what the guides call highly important); the rest is there to tick.
local TANK_END = "p_heal+ p_armor p_dmg p_slay p_util protect"
local CASTER = "fl_power+ sp+ %s crit_i+ mp5 hp f_sp+ w_wiz+ bl_int p_mana+ p_spell rune p_heal+ p_util protect"
local HEALER = "fl_wis+ heal+ mp5+ %s f_heal+ %s w_mana+ bl_heal p_mana+ p_mend rune p_heal+ protect"
local HUNTER = "fl_hunt+ agi+ ap+ mp5 hp f_agi+ chili %s bl_agi+ p_mana+ p_frenzy rune p_heal+ protect"
local ROGUE = "fl_melee+ agi+ str+ ap+ hp f_rogue+ chili bl_agi+ tea+ p_frenzy p_dmg p_slay p_util p_heal+ protect"
local SPEC = {
    WARRIOR = {
        { "arms", "Arms", "fl_titans str+ agi+ ap phys hparm regen f_str+ chili rum w_stone+ bl_str+ p_heal+ p_rage p_frenzy p_dmg p_slay p_util protect" },
        { "fury", "Fury", "fl_titans+ str+ agi+ ap+ hparm+ phys f_str+ chili w_stone+ bl_str+ p_heal+ p_rage+ p_frenzy p_dmg p_util protect" },
        { "prot", "Protection", "fl_titans+ fl_res str+ agi+ ap hparm+ arthas+ phys regen f_tank+ chili rum+ w_tank+ bl_tank p_rage " .. TANK_END },
    },
    PALADIN = {
        { "holy", "Holy", HEALER:format("crit_i+", "") },
        { "prot", "Protection", "fl_titans+ fl_power fl_res sp+ holy+ hparm+ arthas+ agi mp5 f_ptank+ chili rum+ w_proc+ bl_tank p_mana p_spell " .. TANK_END },
        { "ret", "Retribution", "fl_power+ holy+ sp+ str_g+ hparm ap f_sp+ chili rum w_ret+ bl_str p_spell p_heal+ p_mana+ rune protect" },
    },
    PRIEST = {
        { "disc", "Discipline", HEALER:format("crit_s+", "stout") },
        { "holy", "Holy", HEALER:format("crit_s+", "stout") },
        { "shadow", "Shadow", CASTER:format("shadow+") },
    },
    DRUID = {
        { "balance", "Balance", CASTER:format("nature+ int") },
        { "cat", "Feral", "fl_melee agi+ str+ ap+ mp5 hparm f_agi+ stout w_stone+ bl_agi tea p_frenzy p_mana p_heal+ p_slay rune protect" },
        { "bear", "Feral tank", "fl_titans+ fl_res str+ agi+ ap hparm+ arthas phys mp5 f_tank+ chili rum w_stone+ bl_tank p_rage " .. TANK_END },
        { "resto", "Restoration", HEALER:format("crit_s spi int hp", "stout") },
    },
    HUNTER = {
        { "bm", "Beast Mastery", HUNTER:format("w_mana") },
        { "mm", "Marksmanship", HUNTER:format("w_mana") },
        { "surv", "Survival", HUNTER:format("str w_stone") },
    },
    MAGE = {
        { "arcane", "Arcane", (CASTER:format("fire"):gsub("w_wiz%+", "w_wiz+ sc_arc+ sc_cat+")) },
        { "fire", "Fire", (CASTER:format("fire+"):gsub("w_wiz%+", "w_wiz+ sc_fire+ sc_cat+")) },
        { "frost", "Frost", (CASTER:format("frost+"):gsub("w_wiz%+", "w_wiz+ sc_frost+ sc_cat+")) },
    },
    ROGUE = {
        { "assa", "Assassination", ROGUE }, { "combat", "Combat", ROGUE }, { "sub", "Subtlety", ROGUE },
    },
    SHAMAN = {
        { "ele", "Elemental", CASTER:format("nature+") },
        { "enh", "Enhancement", "fl_power+ str_g+ agi+ sp+ ap+ hparm mp5 f_enh+ chili w_proc+ bl_str+ p_mana+ rune p_heal+ protect" },
        { "resto", "Restoration", HEALER:format("crit_s spi int hp", "stout") },
    },
    WARLOCK = {
        { "affli", "Affliction", CASTER:format("shadow+") },
        { "demo", "Demonology", CASTER:format("shadow+ fire") },
        { "destro", "Destruction", CASTER:format("shadow+ fire") },
    },
}
C.SPECS = {}        -- ["WARRIOR:prot"] = { key, class, label, rows = { { key, on } } }
C.CLASS_SPECS = {}  -- [class] = { spec, ... } in talent order
for class, list in pairs(SPEC) do
    C.CLASS_SPECS[class] = {}
    for _, def in ipairs(list) do
        local spec = { key = class .. ":" .. def[1], class = class, label = def[2], rows = {} }
        local seen = {}
        for word in def[3]:gmatch("%S+") do
            local key, on = word:match("^([%w_]+)(%+?)$")
            if key and C.ROW[key] and not seen[key] then
                seen[key] = true
                spec.rows[#spec.rows + 1] = { key = key, on = on == "+" }
            end
        end
        C.SPECS[spec.key] = spec
        table.insert(C.CLASS_SPECS[class], spec)
    end
end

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
    local parts, charges = {}, nil
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if type(text) == "string" and not ns.IsSecret(text) then
            local low = text:lower()
            if low:find("^use:") or low:find("well fed") or low:find("^equip:") then parts[#parts + 1] = text end
            charges = charges or tonumber(low:match("^(%d+) charges?$"))
        end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " "), charges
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
    local text, charges = TooltipText(id)
    if not text then C.pending = true end
    local parsed = C.Parse(text or "")
    local info = { id = id, name = name, level = level or 0, icon = M.ItemIcon(id), stats = parsed.stats,
        minutes = parsed.minutes, charges = charges or (C.CHARGES and C.CHARGES[id]) or 1 }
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
    local _, class = UnitClass("player")
    if not (my.spec and C.SPECS[my.spec]) then
        local list = C.CLASS_SPECS[class] or C.CLASS_SPECS.WARRIOR
        my.spec = list[1].key
    end
    if not my.v4 then    -- 0.7.0: rows per spec, new row keys
        my.v4, my.pick, my.on, my.need, my.role = true, {}, {}, {}, nil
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
    my.mats = my.mats or {}          -- [row key] = true: buy the materials, not the item
    my.rows = my.rows or {}          -- your own rows: { id, label, kind or nil, cat or nil, items = { itemID, ... } }
    my.extra = my.extra or {}        -- [row key] = { itemID, ... }: alternatives you added to a row
    return my
end

-- Rows ----------------------------------------------------------------------------
local function Minutes(kind, info)
    if kind == "potion" or kind == "protect" then return nil end
    if kind == "flask" then return C.DEFAULT_MINUTES.flask end   -- always 2 hours, whatever else the tooltip mentions
    if info.minutes and info.minutes >= 1 then return info.minutes end
    return C.DEFAULT_MINUTES[kind]
end

function C.NeedFor(g, info, my)
    if g.one then return 1 end
    local minutes = Minutes(g.kind, info)
    -- A row in a category of your own: by how long it lasts when the tooltip says so, else one.
    if g.kind == "custom" and not minutes then return 1 end
    -- Potions work at once and share a cooldown: count one per pull. Pulls per hour
    -- follow the wipes per hour, and never fewer than 2.
    if not minutes then return math.max(1, math.ceil(my.hours * math.max(my.wph or 0, C.MIN_PULLS) - 0.001)) end
    -- Elixirs and food end when you die, so they never last longer than the time between wipes.
    local wph = my.wph or 0
    if (g.kind == "elixir" or g.kind == "food") and wph > 0 then minutes = math.min(minutes, 60 / wph) end
    local n = math.max(1, math.ceil(my.hours * 60 / minutes - 0.001))
    if (info.charges or 1) > 1 then n = math.ceil(n / info.charges) end   -- one oil is good for several uses
    return n
end

-- One row per group for your spec:
-- { key, kind, label, items = { info, best first }, item, on, need, have, buy, minutes, price, cost }
function C.Rows()
    local my = C.My()
    local level = UnitLevel("player") or 60
    C.pending = false
    local rows = {}
    -- The spec's rows, then your own. Each: the row's ids plus the alternatives you added.
    local entries = {}
    for _, e in ipairs(C.SPECS[my.spec].rows) do
        entries[#entries + 1] = { key = e.key, on = e.on, g = C.ROW[e.key] }
    end
    for _, c in ipairs(my.rows) do
        entries[#entries + 1] = { key = "u" .. c.id, on = true, custom = c, cat = (not c.kind) and c.cat or nil,
            g = { kind = c.kind or "custom", label = c.label, items = c.items } }
    end
    for _, e in ipairs(entries) do
        local g = e.g
        local items, seen = {}, {}
        local function take(id)
            if seen[id] then return end
            seen[id] = true
            local info = C.Info(id)
            -- your own picks are not hidden by level
            if info and ((info.level or 0) <= level or e.custom) then items[#items + 1] = info end
        end
        for _, id in ipairs(g.items) do take(id) end
        if not e.custom then
            for _, id in ipairs(my.extra[e.key] or {}) do take(id) end
        end
        if #items > 0 then
            local item = items[1]
            for _, info in ipairs(items) do
                if info.id == my.pick[e.key] then item = info end
            end
            local on = my.on[e.key]
            if on == nil then on = e.on end
            local need = my.need[e.key] or C.NeedFor(g, item, my)
            -- Everything in a row does the same job, so what you own of any of them counts.
            local have, haveItem = 0, M.Owned(item.id)
            local bags = 0
            for _, info in ipairs(items) do
                have = have + M.Owned(info.id)
                bags = bags + M.InBags(info.id)
            end
            local bank = math.max(0, have - bags)   -- still in the bank: take it out before the raid
            local buy = math.max(0, need - have)
            local mats, matsCost, matsUnknown = C.MatsFor(item.id, buy)
            -- Ask for the material names now, so the cost tooltip has them when it opens.
            for _, m in ipairs(mats or {}) do M.ItemName(m.id) end
            local quest = C.MADE and C.MADE[item.id] and C.MADE[item.id].quest or false
            rows[#rows + 1] = {
                key = e.key, kind = g.kind, label = g.label, items = items, item = item, on = on and true or false,
                need = need, typed = my.need[e.key] ~= nil, have = have, haveItem = haveItem, bank = bank, buy = buy, one = g.one,
                minutes = Minutes(g.kind, item), price = M.Price(item.id), cost = M.CostFor(item.id, buy),
                mats = mats, matsCost = matsCost, matsUnknown = matsUnknown, quest = quest,
                useMats = mats ~= nil and (quest or my.mats[e.key] == true),
                cat = e.cat, custom = e.custom, extra = (not e.custom) and my.extra[e.key] or nil,
            }
        end
    end
    -- Your own rows of a built-in kind sit with that kind, after its last row.
    local out, own = {}, {}
    for _, r in ipairs(rows) do
        if r.custom and not r.cat then own[#own + 1] = r else out[#out + 1] = r end
    end
    for _, r in ipairs(own) do
        local at = #out + 1
        for i = #out, 1, -1 do
            if not out[i].cat and C.KIND_LABEL[out[i].kind] == C.KIND_LABEL[r.kind] then at = i + 1; break end
        end
        table.insert(out, at, r)
    end
    -- Rows of one own category stay together, in the order the categories were first used.
    local plain, cats, byCat = {}, {}, {}
    for _, r in ipairs(out) do
        if r.cat then
            if not byCat[r.cat] then byCat[r.cat] = {}; cats[#cats + 1] = r.cat end
            table.insert(byCat[r.cat], r)
        else
            plain[#plain + 1] = r
        end
    end
    for _, cat in ipairs(cats) do
        for _, r in ipairs(byCat[cat]) do plain[#plain + 1] = r end
    end
    return plain
end

-- Your own rows and alternatives -----------------------------------------------------
-- The kinds a row of your own can join, with a short name for the list to pick from.
C.USER_KINDS = {
    { "flask", "Flask" }, { "elixir", "Elixirs and juju" }, { "food", "Food and drink" },
    { "weapon", "Weapon and mage scrolls" }, { "world", "Blasted Lands buff" }, { "potion", "Potions" },
}

-- An item from what was typed or dropped: a link, an item ID, or the name of an item the game knows.
function C.ItemFromText(text)
    text = tostring(text or ""):match("^%s*(.-)%s*$")
    if text == "" then return nil end
    local id = tonumber(text:match("item:(%d+)")) or tonumber(text)
    if not id and C_Item and C_Item.GetItemInfoInstant then
        local ok, found = pcall(C_Item.GetItemInfoInstant, text)
        if ok then id = found end
    end
    if not id or id <= 0 then return nil end
    -- an ID the game has no item for
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, found = pcall(C_Item.GetItemInfoInstant, id)
        if ok and not found then return nil end
    end
    return math.floor(id)
end

-- The names of your own categories, in the order they were made.
function C.Categories()
    local list, seen = {}, {}
    for _, c in ipairs(C.My().rows) do
        if not c.kind and c.cat and not seen[c.cat] then seen[c.cat] = true; list[#list + 1] = c.cat end
    end
    return list
end

-- A row of your own. kind = one of USER_KINDS, or nil with cat = the name of your own category.
function C.AddRow(label, kind, cat, item)
    local my = C.My()
    if not item then return nil, "Drop an item in the box, shift-click one, or type its item ID." end
    label = ns.Clean and ns.Clean(label or "") or (label or "")
    cat = ns.Clean and ns.Clean(cat or "") or (cat or "")
    if not kind and cat == "" then return nil, "Pick a category or type a name for a new one." end
    my.nextRow = (my.nextRow or 0) + 1
    local c = { id = my.nextRow, label = label ~= "" and label or "Own", kind = kind, cat = (not kind) and cat or nil, items = { item } }
    my.rows[#my.rows + 1] = c
    return c
end

function C.RemoveRow(id)
    local my = C.My()
    for i, c in ipairs(my.rows) do
        if c.id == id then
            table.remove(my.rows, i)
            local key = "u" .. id
            my.pick[key], my.on[key], my.need[key], my.mats[key] = nil, nil, nil, nil
            return true
        end
    end
    return false
end

local function CustomByKey(my, key)
    local id = tonumber(tostring(key):match("^u(%d+)$"))
    if not id then return nil end
    for _, c in ipairs(my.rows) do if c.id == id then return c end end
end

-- One more item on a row (yours or a built-in one): something else that does the same job.
function C.AddAlt(key, item)
    local my = C.My()
    if not item then return false, "Drop an item in the box, shift-click one, or type its item ID." end
    local c = CustomByKey(my, key)
    local list
    if c then list = c.items
    else
        if not C.ROW[key] then return false, "That row is gone." end
        for _, id in ipairs(C.ROW[key].items) do if id == item then return false, "That item is already on this row." end end
        my.extra[key] = my.extra[key] or {}
        list = my.extra[key]
    end
    for _, id in ipairs(list) do if id == item then return false, "That item is already on this row." end end
    list[#list + 1] = item
    return true
end

-- Take away an item you added. A row of your own goes when its last item goes.
function C.RemoveAlt(key, item)
    local my = C.My()
    local c = CustomByKey(my, key)
    local list = c and c.items or my.extra[key]
    if not list then return false end
    for i, id in ipairs(list) do
        if id == item then
            table.remove(list, i)
            if my.pick[key] == item then my.pick[key] = nil end
            if c and #list == 0 then C.RemoveRow(c.id) end
            if not c and #list == 0 then my.extra[key] = nil end
            return true
        end
    end
    return false
end

-- What it takes to make qty of an item: { { id, need, vendor = price or nil }, ... },
-- what the materials cost together (nil when none has a price), and whether a price is missing.
function C.MatsFor(item, qty)
    local made = C.MADE and C.MADE[item]
    if not made then return nil end
    local crafts = math.ceil(math.max(qty, 0) / (made.made or 1))
    local list, total, unknown = {}, 0, false
    for i = 1, #made, 2 do
        local id, n = made[i], made[i + 1] * crafts
        local vendor = C.VENDOR and C.VENDOR[id]
        local cost = vendor and vendor * n or M.CostFor(id, n)
        if cost then total = total + cost else unknown = true end
        list[#list + 1] = { id = id, need = n, vendor = vendor }
    end
    return list, total, unknown
end

-- What is ticked and still missing: { [itemID] = qty } for the auction house, total cost,
-- whether a price is unknown. Rows set to materials add their materials (not the vendor ones).
function C.Shopping(rows)
    local want, total, unknown = {}, 0, false
    for _, r in ipairs(rows or C.Rows()) do
        if r.on and r.buy > 0 then
            if r.useMats then
                for _, m in ipairs(r.mats) do
                    if not m.vendor then want[m.id] = (want[m.id] or 0) + m.need end
                end
                total = total + (r.matsCost or 0)
                if r.matsUnknown then unknown = true end
            else
                want[r.item.id] = math.max(want[r.item.id] or 0, r.buy)
                if r.cost then total = total + r.cost else unknown = true end
            end
        end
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

-- Recipes -------------------------------------------------------------------------
-- What each consumable is made from, so the tab can compare buying the item
-- with buying its materials.
--   C.MADE[item] = { material, count, material, count, ..., made = how many one craft makes }
-- Game facts for WoW: Forever 1.60.1, taken from the recipe list of the
-- NaowhForever professions data. Items that drop or come from vendors are not here.
C.MADE = {
    [2459] = { 2452, 1, 2450, 1, 3371, 1 },
    [3387] = { 8839, 2, 8845, 1, 8925, 1 },
    [3824] = { 3818, 4, 3369, 4, 3372, 1, made = 2 },
    [3826] = { 3357, 1, 2453, 1, 3372, 1 },
    [3829] = { 3358, 4, 3819, 2, 3372, 1, made = 2 },
    [5633] = { 5637, 1, 3356, 1, 3372, 1 },
    [5634] = { 6370, 2, 3820, 1, 3372, 1 },
    [6373] = { 6371, 2, 3356, 1, 3372, 1 },
    [7676] = { 2452, 1, 159, 1 },
    [9088] = { 8836, 1, 8839, 1, 8925, 1 },
    [9155] = { 8839, 1, 3821, 1, 8925, 1 },
    [9179] = { 8839, 1, 3358, 1, 8925, 1 },
    [9187] = { 8838, 1, 3821, 1, 8925, 1 },
    [9206] = { 8838, 1, 8846, 1, 8925, 1 },
    [9224] = { 8846, 1, 8845, 1, 8925, 1 },
    [9264] = { 8845, 3, 8925, 1 },
    [12217] = { 12037, 1, 4402, 1, 2692, 1 },
    [12404] = { 12365, 1 },
    [12643] = { 12365, 1 },
    [13442] = { 8846, 3, 8925, 1 },
    [13443] = { 8838, 2, 8839, 2, 8925, 1 },
    [13444] = { 13463, 3, 13467, 2, 8925, 1 },
    [13445] = { 13423, 2, 8838, 1, 8925, 1 },
    [13446] = { 8925, 1, 3713, 3, 13464, 1 },
    [13452] = { 13465, 2, 13466, 2, 8925, 1 },
    [13454] = { 13463, 3, 13465, 1, 8925, 1 },
    [13455] = { 13423, 3, 10620, 1, 8925, 1 },
    [13456] = { 7070, 1, 13463, 1, 8925, 1 },
    [13457] = { 7068, 1, 13463, 1, 8925, 1 },
    [13458] = { 7067, 1, 13463, 1, 8925, 1 },
    [13459] = { 3824, 1, 13463, 1, 8925, 1 },
    [13461] = { 11176, 1, 13463, 1, 8925, 1 },
    [13510] = { 8846, 30, 13423, 10, 13468, 1, 8925, 1 },
    [13511] = { 13463, 30, 13467, 10, 13468, 1, 8925, 1 },
    [13512] = { 13463, 30, 13465, 10, 13468, 1, 8925, 1 },
    [13513] = { 13467, 30, 13465, 10, 13468, 1, 8925, 1 },
    [13928] = { 13755, 1, 3713, 1 },
    [13931] = { 13759, 1, 159, 1 },
    [13932] = { 13760, 1 },
    [13933] = { 13888, 1, 159, 1 },
    [13934] = { 13893, 1, 2692, 1, 3713, 1 },
    [13935] = { 13889, 1, 3713, 1 },
    [16766] = { 7974, 2, 2692, 1, 1179, 1, made = 2 },
    [17708] = { 3819, 2, 3358, 1, 3372, 1 },
    [18262] = { 7067, 2, 12365, 3 },
    [20007] = { 13463, 1, 13466, 2, 8925, 1 },
    [20008] = { 13467, 2, 13465, 2, 10286, 2, 8925, 1 },
    [20452] = { 20424, 1, 3713, 1 },
    [20744] = { 10940, 1, 17034, 1, 3371, 1 },
    [20746] = { 11137, 1, 17035, 2, 3372, 1 },
    [20747] = { 11176, 1, 8831, 1, 8925, 1 },
    [20749] = { 14344, 2, 4625, 3, 18256, 1 },
    [20750] = { 16204, 3, 4625, 2, 8925, 1 },
    [21546] = { 6371, 3, 4625, 3, 8925, 1 },
    [241650] = { 8925, 1, 13466, 1, 730, 1 },
    [246948] = { 3819, 4, 8846, 2, 3372, 1 },
    [247755] = { 765, 1, 3371, 1 },
    [249870] = { 8766, 1, 13465, 2 },
    [249876] = { 8766, 1, 3713, 4, 8146, 1 },
    [250065] = { 5471, 2, 2692, 3 },
    [250066] = { 3404, 3, 3713, 3 },
    [250067] = { 12223, 3, 3713, 2 },
    [250068] = { 3712, 3, 3713, 3 },
    [250069] = { 12203, 3, 3713, 3 },
    [250070] = { 3730, 3, 3713, 3 },
    [250071] = { 5471, 3, 3713, 4 },
    [250072] = { 12202, 3, 3713, 2 },
    [250081] = { 7974, 3, 3713, 4 },
    [250328] = { 13463, 3, 8846, 2, 8925, 1 },
    [250329] = { 13464, 2, 8838, 4, 8925, 1 },
    [250333] = { 8836, 3, 8831, 1, 8925, 1 },
    [250335] = { 8838, 4, 8925, 1 },
    [250336] = { 13464, 3, 13463, 2, 8925, 1 },
    [250337] = { 13463, 4, 13465, 2, 18256, 1 },
    [250338] = { 13463, 4, 13464, 2, 18256, 1 },
    [250340] = { 3356, 3, 3371, 1 },
    [250341] = { 8839, 3, 8836, 2, 8925, 1 },
    [250342] = { 3356, 4, 3372, 1 },
    [250343] = { 13464, 4, 8838, 2, 8925, 1 },
    [250347] = { 8836, 3, 8831, 2, 8925, 1 },
    [250348] = { 13463, 3, 8846, 1, 8925, 1 },
    [250351] = { 8846, 3, 8839, 1, 8925, 1 },
    [250353] = { 3356, 3, 3372, 1 },
    [250354] = { 3358, 3, 3372, 1 },
    [250936] = { 3819, 2, 3358, 2, 3372, 1 },
    [250937] = { 13463, 2, 13465, 1, 18256, 1 },
    [250943] = { 13466, 3, 8839, 2, 18256, 1 },
    [250949] = { 13463, 3, 8838, 1, 18256, 1 },
    [250950] = { 8846, 3, 13466, 2, 8925, 1 },
    [250951] = { 8845, 2, 3369, 2, 8925, 1 },
    [250953] = { 13465, 2, 4625, 2, 8925, 1 },
    [250955] = { 8846, 2, 13466, 2, 18256, 1 },
    [274273] = { 248822, 1, 248821, 12, 13464, 9, 18256, 1 },
    [274274] = { 248822, 1, 248821, 18, 13465, 6, 18256, 1 },
    [274275] = { 248822, 1, 248823, 12, 13463, 9, 18256, 1 },
    [274276] = { 248822, 1, 248823, 18, 13467, 6, 18256, 1 },
    [274971] = { 730, 2, 12206, 1, 2692, 1 },
}

-- Bind on pickup rewards of repeatable quests: you cannot buy these, only what
-- the quest asks for. quest = true; made = how many one turn-in gives.
-- Classic values, not yet checked on Forever.
local QUEST = {
    [8410] = { 8391, 3, 8392, 2, 8393, 1 },        -- R.O.I.D.S.: jowls, lungs, pincer
    [8411] = { 8392, 3, 8393, 2, 8394, 1 },        -- Lung Juice Cocktail: lungs, pincers, brain
    [8412] = { 8393, 3, 8396, 2, 8392, 1 },        -- Ground Scorpok Assay: pincers, gizzards, lung
    [8423] = { 8394, 10, 8396, 2 },                -- Cerebral Cortex Compound: brains, gizzards
    [8424] = { 8396, 10, 8391, 2 },                -- Gizzard Gum: gizzards, jowls
    [12451] = { 12431, 3, made = 3 },              -- Juju Power: Winterfall E'ko
    [12460] = { 12436, 3, made = 3 },              -- Juju Might: Frostmaul E'ko
}
for item, list in pairs(QUEST) do
    list.quest = true
    C.MADE[item] = list
end

-- Materials a vendor sells without limit: price in copper. Never put on the AH buy list.
C.VENDOR = {
    [159] = 5, [1179] = 25, [2692] = 40, [3371] = 4, [3372] = 40, [3713] = 160, [8925] = 500, [18256] = 6000,
}

-- Uses per item for oils (the tooltip wins when it says so).
C.CHARGES = { [20744] = 5, [20746] = 5, [20747] = 5, [20749] = 5, [20750] = 5 }
