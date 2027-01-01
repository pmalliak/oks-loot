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
    flask = "Flask (one, stays through death)", elixir = "Elixirs (one per row, lost on death)",
    food = "Food and drink (lost on death)", weapon = "Weapon and mage scrolls", world = "Blasted Lands buff (one)",
    potion = "Potions (one per pull)", protect = "Potions (one per pull)",
    bomb = "Explosives (one per pull, they share a 1 minute cooldown)", util = "Engineering and utility",
    ammo = "Ammunition",
}
-- The order of the kinds on the tab.
C.KIND_ORDER = { flask = 1, elixir = 2, food = 3, weapon = 4, world = 5, potion = 6, protect = 6, bomb = 7, util = 8, ammo = 9 }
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
    -- Elixirs: one per stat.
    str = R("elixir", "Strength", { 9206, 250351 }),
    str_g = R("elixir", "Strength", { 250351, 9206 }),
    agi = R("elixir", "Agility", { 13452, 9187, 250328 }),
    ap = R("elixir", "Attack power", { 12820, 246948 }),
    hparm = R("elixir", "Health and armor", { 250329, 250335, 13445, 250334 }),
    hp = R("elixir", "Health", { 250335, 250329, 250334 }),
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
    int = R("elixir", "Intellect", { 9179, 250354, 250353, 13447 }),
    spi = R("elixir", "Spirit", { 250347, 13447 }),
    heal = R("elixir", "Healing", { 250333 }),
    -- Food: one Well Fed, plus chili, plus one alcohol.
    f_tank = R("food", "Well Fed", { 250081, 250068, 250070, 250071, 16766, 21023 }),
    f_ptank = R("food", "Well Fed", { 250081, 250068, 13933, 13935, 21023 }),
    f_str = R("food", "Well Fed", { 20452, 250070, 250071, 250065, 13810 }),
    f_agi = R("food", "Well Fed", { 250072, 250069, 250070, 250071, 238638, 18045 }),
    f_rogue = R("food", "Well Fed", { 250069, 250072, 13934, 13932, 238638, 18045 }),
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
    sc_cat = R("weapon", "Familiar scroll", { 277493 }),   -- the cat is gone when you die (dies, set below)
    -- Blasted Lands: one buff, and only one of each fits in your bags.
    -- Every row offers all five buffs (25 of one stat for an hour), the spec's own first:
    -- 8410 Strength, 8411 Stamina, 8412 Agility, 8423 Intellect, 8424 Spirit. Panos wants
    -- to pick Spirit or Stamina on his mage too (29 December 2026).
    bl_tank = R("world", "Buff", { 8411, 8412, 8410, 8423, 8424 }, true),
    bl_str = R("world", "Buff", { 8410, 8412, 8411, 8423, 8424 }, true),
    bl_agi = R("world", "Buff", { 8412, 8410, 8411, 8423, 8424 }, true),
    bl_int = R("world", "Buff", { 8423, 8424, 8411, 8412, 8410 }, true),
    bl_heal = R("world", "Buff", { 8424, 8423, 8411, 8412, 8410 }, true),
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
    rune = R("potion", "Rune", { 20520 }),
    tea = R("potion", "Energy", { 7676 }),
    -- One row for all schools: pick the school the fight needs.
    protect = R("protect", "Magic protection", { 13457, 13459, 13458, 13456, 13461, 13460 }),
    -- Added 27 December 2026, all unticked at the start. Effects as the Forever item data gives them.
    -- Rule (Panos, 27 December 2026): nothing bind on pickup that cannot be bought. So no juju,
    -- Crystal Force, Restored Mana Potion, Felwood plants, Tea with Sugar or Stratholme Holy Water.
    -- More potions and things with a cooldown.
    p_rejuv = R("potion", "Health and mana", { 18253 }),
    p_allres = R("potion", "All resistances", { 9036 }),
    p_stone = R("potion", "Immunity", { 13506 }, true),
    p_elem = R("potion", "Elementals", { 250954 }),
    -- Explosives: the EZ-Thro and SAF-T ones need no Engineering, the others do.
    b_sapper = R("bomb", "Sapper (engineers)", { 10646 }),
    b_bomb = R("bomb", "Bomb with stun", { 260817, 16005 }),
    b_dyn = R("bomb", "Dynamite", { 260814, 18641, 18588 }),
    b_nade = R("bomb", "Grenade with stun", { 260816, 15993 }),
    b_mana = R("bomb", "Mana burn and silence", { 260818, 16040 }),
    -- Engineering and utility.
    u_repair = R("util", "Repair bot (engineers)", { 18232 }, true),
    u_dummy = R("util", "Target dummy (engineers)", { 16023 }),
    u_cables = R("util", "Jumper cables (engineers)", { 18587 }, true),
    u_glider = R("util", "Glider (engineers)", { 260825 }, true),
    u_tele = R("util", "Teleport", { 260830 }, true),
    -- Hunters: arrows or bullets, in stacks of 200.
    ammo = R("ammo", "Arrows or bullets", { 274387, 274388 }),
}
C.ROW.ammo.perHour = 1000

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
local EXTRA_ALL = "p_rejuv p_allres p_stone p_elem "
    .. "b_sapper b_bomb b_dyn b_nade b_mana u_repair u_dummy u_cables u_glider u_tele"
C.ROW.sc_cat.dies = true
C.SPECS = {}        -- ["WARRIOR:prot"] = { key, class, label, rows = { { key, on } } }
C.CLASS_SPECS = {}  -- [class] = { spec, ... } in talent order
for class, list in pairs(SPEC) do
    C.CLASS_SPECS[class] = {}
    for _, def in ipairs(list) do
        local spec = { key = class .. ":" .. def[1], class = class, label = def[2], rows = {} }
        local seen = {}
        -- every spec also gets the extra rows, unticked: tick what your raid uses
        local words = def[3] .. " " .. EXTRA_ALL
        if class == "HUNTER" then words = words .. " ammo" end
        for word in words:gmatch("%S+") do
            local key, on = word:match("^([%w_]+)(%+?)$")
            if key and C.ROW[key] and not seen[key] then
                seen[key] = true
                spec.rows[#spec.rows + 1] = { key = key, on = on == "+" }
            end
        end
        -- rows of one kind stay together, in the order they were written
        for i, row in ipairs(spec.rows) do row.at = i end
        table.sort(spec.rows, function(x, y)
            local kx, ky = C.KIND_ORDER[C.ROW[x.key].kind] or 99, C.KIND_ORDER[C.ROW[y.key].kind] or 99
            if kx ~= ky then return kx < ky end
            return x.at < y.at
        end)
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
    if kind == "potion" or kind == "protect" or kind == "bomb" or kind == "util" or kind == "ammo" then return nil end
    if kind == "flask" then return C.DEFAULT_MINUTES.flask end   -- always 2 hours, whatever else the tooltip mentions
    if info.minutes and info.minutes >= 1 then return info.minutes end
    return C.DEFAULT_MINUTES[kind]
end

function C.NeedFor(g, info, my)
    if g.one then return 1 end
    if g.perHour then return math.ceil(my.hours * g.perHour) end      -- ammunition
    local minutes = Minutes(g.kind, info)
    -- A row in a category of your own: by how long it lasts when the tooltip says so, else one.
    if g.kind == "custom" and not minutes then return 1 end
    -- Potions work at once and share a cooldown: count one per pull. Pulls per hour
    -- follow the wipes per hour, and never fewer than 2.
    if not minutes then return math.max(1, math.ceil(my.hours * math.max(my.wph or 0, C.MIN_PULLS) - 0.001)) end
    -- Elixirs and food end when you die, so they never last longer than the time between wipes.
    local wph = my.wph or 0
    -- The same goes for a row marked dies (the mage's cat familiar).
    if (g.kind == "elixir" or g.kind == "food" or g.dies) and wph > 0 then minutes = math.min(minutes, 60 / wph) end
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
    { "flask", "Flask" }, { "elixir", "Elixirs" }, { "food", "Food and drink" },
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
-- Game facts for WoW: Forever 1.60.1: the recipe list of the NaowhForever
-- professions data, with the counts as the game has them since the hotfixes
-- of 11 and 17 December 2026 (checked against Wowhead's spell data on 27 December). Items that drop or come from vendors are not here.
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
    [9036] = { 3358, 1, 8831, 1, 8925, 1 },
    [9088] = { 8836, 1, 8839, 1, 8925, 1 },
    [9155] = { 8839, 1, 3821, 1, 8925, 1 },
    [9179] = { 8839, 1, 3358, 1, 8925, 1 },
    [9187] = { 8838, 1, 3821, 1, 8925, 1 },
    [9206] = { 8838, 1, 8846, 1, 8925, 1 },
    [9224] = { 8846, 1, 8845, 1, 8925, 1 },
    [9264] = { 8845, 2, 8925, 1 },
    [10646] = { 4338, 1, 10505, 3, 10560, 1 },
    [12217] = { 12037, 1, 4402, 1, 2692, 1 },
    [12404] = { 12365, 1 },
    [12643] = { 12365, 1 },
    [13442] = { 8846, 2, 8925, 1 },
    [13443] = { 8838, 1, 8839, 1, 8925, 1 },
    [13444] = { 13463, 2, 13467, 1, 8925, 1 },
    [13445] = { 13423, 2, 8838, 1, 8925, 1 },
    [13446] = { 8925, 1, 3713, 3, 13464, 1 },
    [13447] = { 13463, 1, 13466, 2, 8925, 1 },
    [13452] = { 13465, 2, 13466, 2, 8925, 1 },
    [13454] = { 13463, 2, 13465, 1, 8925, 1 },
    [13455] = { 13423, 3, 10620, 1, 8925, 1 },
    [13456] = { 7070, 1, 13463, 1, 8925, 1 },
    [13457] = { 7068, 1, 13463, 1, 8925, 1 },
    [13458] = { 7067, 1, 13463, 1, 8925, 1 },
    [13459] = { 3824, 1, 13463, 1, 8925, 1 },
    [13461] = { 11176, 1, 13463, 1, 8925, 1 },
    [13506] = { 13423, 30, 13465, 10, 13468, 1, 8925, 1 },
    [13510] = { 8846, 20, 13423, 6, 13468, 1, 8925, 1 },
    [13511] = { 13463, 20, 13467, 6, 13468, 1, 8925, 1 },
    [13512] = { 13463, 20, 13465, 6, 13468, 1, 8925, 1 },
    [13513] = { 13467, 20, 13465, 6, 13468, 1, 8925, 1 },
    [13928] = { 13755, 1, 3713, 1 },
    [13931] = { 13759, 1, 159, 1 },
    [13932] = { 13760, 1 },
    [13933] = { 13888, 1, 159, 1 },
    [13934] = { 13893, 1, 2692, 1, 3713, 1 },
    [13935] = { 13889, 1, 3713, 1 },
    [15993] = { 15994, 1, 12359, 3, 15992, 3, 14047, 3, made = 3 },
    [16005] = { 15994, 2, 11371, 1, 15992, 3, 14047, 3, made = 3 },
    [16023] = { 10561, 1, 16000, 1, 15994, 2, 6037, 1, 8170, 2, 14047, 4 },
    [16040] = { 16006, 1, 12359, 3, 14047, 1, made = 3 },
    [16766] = { 7974, 2, 2692, 1, 1179, 1, made = 2 },
    [17708] = { 3819, 2, 3358, 1, 3372, 1 },
    [18045] = { 12208, 1, 3713, 1 },
    [18232] = { 12359, 12, 8170, 4, 7191, 1, 7067, 2, 7068, 1 },
    [18253] = { 10286, 1, 13464, 4, 13463, 4, 18256, 1 },
    [18262] = { 7067, 2, 12365, 3 },
    [18587] = { 15994, 2, 18631, 2, 7191, 2, 14227, 2, 7910, 2 },
    [18588] = { 10505, 1, 4306, 1, 260801, 1 },
    [18641] = { 15992, 2, 14047, 3, made = 2 },
    [20007] = { 13463, 1, 13466, 2, 8925, 1 },
    [20008] = { 13467, 2, 13465, 2, 10286, 2, 8925, 1 },
    [20452] = { 20424, 1, 3713, 1 },
    [20744] = { 10940, 1, 17034, 1, 3371, 1 },
    [20746] = { 11137, 1, 17035, 2, 3372, 1 },
    [20747] = { 11176, 1, 8831, 1, 8925, 1 },
    [20749] = { 14344, 2, 4625, 3, 18256, 1 },
    [20750] = { 16204, 3, 4625, 2, 8925, 1 },
    [21023] = { 2692, 1, 9061, 1, 8150, 1, 21024, 1, made = 5 },
    [21546] = { 6371, 3, 4625, 3, 8925, 1 },
    [238638] = { 12203, 2, 239016, 1, made = 2 },
    [241650] = { 8925, 1, 13466, 1, 730, 1 },
    [246948] = { 3819, 4, 8846, 1, 3372, 1 },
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
    [250328] = { 13463, 3, 8846, 1, 8925, 1 },
    [250329] = { 13464, 2, 8838, 2, 8925, 1 },
    [250333] = { 8836, 2, 8831, 1, 8925, 1 },
    [250334] = { 3821, 4, 3372, 1 },
    [250335] = { 8838, 3, 8925, 1 },
    [250336] = { 13464, 3, 13463, 1, 8925, 1 },
    [250337] = { 13463, 3, 13465, 2, 8925, 1 },
    [250338] = { 13463, 3, 13464, 2, 8925, 1 },
    [250340] = { 3356, 3, 3371, 1 },
    [250341] = { 8839, 2, 8836, 1, 8925, 1 },
    [250342] = { 3356, 4, 3372, 1 },
    [250343] = { 13464, 3, 8838, 1, 8925, 1 },
    [250347] = { 8836, 2, 8831, 2, 8925, 1 },
    [250348] = { 13463, 2, 8846, 1, 8925, 1 },
    [250351] = { 8846, 2, 8839, 1, 8925, 1 },
    [250353] = { 3356, 3, 3372, 1 },
    [250354] = { 3358, 3, 3372, 1 },
    [250936] = { 3819, 2, 3358, 2, 3372, 1 },
    [250937] = { 13463, 2, 13465, 1, 8925, 1 },
    [250943] = { 13466, 2, 8839, 2, 8925, 1 },
    [250949] = { 13463, 2, 8838, 1, 8925, 1 },
    [250950] = { 8846, 3, 13466, 2, 8925, 1 },
    [250951] = { 8845, 2, 3369, 2, 8925, 1 },
    [250953] = { 13465, 2, 4625, 2, 8925, 1 },
    [250954] = { 4625, 2, 3819, 2, 8925, 1 },
    [250955] = { 8846, 2, 13466, 2, 18256, 1 },
    [260814] = { 15992, 2, 14047, 3, 260813, 1 },
    [260816] = { 15994, 1, 12359, 3, 15992, 3, 14047, 3, 260815, 1 },
    [260817] = { 15994, 2, 11371, 1, 15992, 3, 14047, 3, 260815, 1 },
    [260818] = { 16006, 1, 12359, 3, 14047, 1, 260815, 1 },
    [260825] = { 249431, 2, 249726, 2, 249429, 8, 12359, 6 },
    [260830] = { 238786, 1, 260813, 2 },
    [274273] = { 248822, 1, 248821, 12, 13464, 9, 18256, 1 },
    [274274] = { 248822, 1, 248821, 18, 13465, 6, 18256, 1 },
    [274275] = { 248822, 1, 248823, 12, 13463, 9, 18256, 1 },
    [274276] = { 248822, 1, 248823, 18, 13467, 6, 18256, 1 },
    [274387] = { 251291, 8, 17056, 5, 7069, 1, made = 200 },
    [274388] = { 251291, 8, 12365, 8, 7067, 1, made = 200 },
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

-- Enchants --------------------------------------------------------------------------
-- The Enchants tab: what each enchant is made from (so it can be priced and its
-- materials put on the buy list), a suggestion per slot for every spec, and which
-- guild members with the addon know each recipe.
--   E.LIST[i] = { spellID, slot, name, material, count, material, count, ... }
-- Game facts for WoW: Forever 1.60.1 (spell names and reagents as the game shows
-- them). The position in this list is the bit a guild member sends for "I know
-- this recipe", so only ever ADD lines at the end, never move or remove one.
local E = {}
ns.Ench = E
E.SLOTS = { "Weapon", "2H Weapon", "Off-Hand", "Shield", "Head", "Shoulder", "Necklace", "Cloak", "Chest", "Legs", "Bracer", "Gloves", "Boots" }
E.LIST = {
    { 1231164, "Weapon", "Grand Sorcerer", 14344, 6, 12811, 3, 20725, 2, 12938, 1 },
    { 23804, "Weapon", "Mighty Intellect", 14344, 15, 16203, 12, 16204, 20 },
    { 23803, "Weapon", "Mighty Spirit", 14344, 10, 16203, 8, 16204, 15 },
    { 22749, "Weapon", "Spell Power", 14344, 4, 16203, 12, 7078, 4, 7080, 4, 7082, 4, 13926, 2 },
    { 22750, "Weapon", "Healing Power", 14344, 4, 16203, 8, 12803, 6, 7080, 6, 12811, 1 },
    { 23800, "Weapon", "Agility", 14344, 6, 16203, 6, 16204, 4, 7082, 2 },
    { 20032, "Weapon", "Lifestealing", 14344, 6, 12808, 6, 12803, 6 },
    { 23799, "Weapon", "Strength", 14344, 6, 16203, 6, 16204, 4, 7076, 2 },
    { 20031, "Weapon", "Superior Striking", 14344, 2, 16203, 10 },
    { 20033, "Weapon", "Unholy Weapon", 14344, 4, 12808, 4 },
    { 20029, "Weapon", "Icy Chill", 14343, 4, 7080, 1, 7082, 1, 13467, 1 },
    { 20034, "Weapon", "Crusader", 14344, 4, 12811, 2 },
    { 13915, "Weapon", "Demonslaying", 11177, 1, 11176, 1, 9224, 1 },
    { 13898, "Weapon", "Fiery Weapon", 11177, 2, 7078, 1 },
    { 13943, "Weapon", "Greater Striking", 11178, 1, 11175, 1 },
    { 21931, "Weapon", "Winter's Might", 11135, 1, 11137, 1, 11139, 1, 3819, 1 },
    { 13653, "Weapon", "Lesser Beastslayer", 5637, 1, 11138, 1 },
    { 13655, "Weapon", "Lesser Elemental Slayer", 7067, 1, 11138, 1 },
    { 13693, "Weapon", "Striking", 11135, 1, 11139, 1 },
    { 1248757, "Weapon", "Insight", 10940, 10, 11084, 4, 11082, 4, 249391, 4, 249399, 4 },
    { 1248760, "Weapon", "Recovery", 11083, 6, 11084, 4, 11082, 6, 249391, 4, 2775, 4 },
    { 1248805, "Weapon", "Revelation", 11083, 8, 11084, 6, 11082, 2, 249409, 2, 249410, 4 },
    { 7788, "Weapon", "Minor Striking", 10940, 1, 10938, 1, 10978, 1 },
    { 13503, "Weapon", "Lesser Striking", 11083, 1, 11084, 1 },
    { 7786, "Weapon", "Minor Beastslayer", 10940, 2, 10939, 1 },
    { 1219580, "2H Weapon", "Spellblasting", 20725, 3, 16204, 24, 12938, 1, 8831, 6 },
    { 1248636, "2H Weapon", "Mighty Healing Power", 248819, 4, 16203, 6, 249726, 4, 249274, 4, 20725, 4, 248820, 4 },
    { 1248607, "2H Weapon", "Mighty Spell Power", 248819, 2, 16203, 6, 7076, 4, 12808, 4, 20725, 2, 248820, 2 },
    { 27837, "2H Weapon", "Agility", 14344, 10, 16203, 6, 16204, 14, 7082, 4 },
    { 1248668, "2H Weapon", "Strength", 14344, 8, 16203, 10, 16204, 8, 12363, 4 },
    { 20036, "2H Weapon", "Major Intellect", 16203, 12, 14344, 2 },
    { 20035, "2H Weapon", "Major Spirit", 16203, 12, 14344, 2 },
    { 20030, "2H Weapon", "Superior Impact", 14344, 4, 16204, 10 },
    { 1248510, "2H Weapon", "Lesser Agility", 11137, 2, 11139, 1, 11174, 1 },
    { 1248511, "2H Weapon", "Lesser Strength", 11137, 1, 11139, 1, 11174, 2 },
    { 13937, "2H Weapon", "Greater Impact", 11178, 1, 11176, 1 },
    { 13695, "2H Weapon", "Impact", 11137, 2, 11139, 1 },
    { 13380, "2H Weapon", "Lesser Spirit", 10998, 1, 10940, 3 },
    { 13529, "2H Weapon", "Lesser Impact", 11083, 1, 11084, 1 },
    { 7745, "2H Weapon", "Minor Impact", 10940, 1, 10978, 1 },
    { 7793, "2H Weapon", "Lesser Intellect", 10938, 4 },
    { 1219578, "Off-Hand", "Excellent Spirit", 20725, 2, 16204, 18, 7080, 2 },
    { 1219577, "Off-Hand", "Superior Intellect", 20725, 2, 16204, 18, 7082, 2 },
    { 1219579, "Off-Hand", "Wisdom", 14344, 6, 16204, 18, 7082, 1, 7080, 1 },
    { 1219581, "Shield", "Excellent Stamina", 14344, 6, 16204, 18, 7076, 2 },
    { 1220623, "Shield", "Critical Strike", 14344, 5, 16204, 15, 12938, 1 },
    { 20016, "Shield", "Superior Spirit", 16203, 2, 16204, 4 },
    { 20017, "Shield", "Greater Stamina", 11176, 6 },
    { 13905, "Shield", "Greater Spirit", 11174, 2, 11176, 1 },
    { 13933, "Shield", "Frost Resistance", 11178, 1, 3829, 1 },
    { 13689, "Shield", "Lesser Block", 11135, 1, 11137, 1, 11139, 1 },
    { 13659, "Shield", "Spirit", 11134, 1, 11137, 1 },
    { 13817, "Shield", "Stamina", 11137, 2 },
    { 13631, "Shield", "Lesser Stamina", 11134, 1 },
    { 13485, "Shield", "Lesser Spirit", 10998, 1, 10940, 2 },
    { 13464, "Shield", "Lesser Protection", 10940, 1, 10978, 1 },
    { 13378, "Shield", "Minor Stamina", 10998, 1, 10940, 1 },
    { 1249019, "Necklace", "Strength", 11175, 4, 11178, 2, 11176, 10, 249410, 4, 249425, 4 },
    { 1249057, "Necklace", "Spell Power", 11175, 5, 11178, 2, 11176, 8, 249409, 2, 249430, 2 },
    { 1249058, "Necklace", "Healing Power", 11175, 3, 11178, 2, 11176, 4, 249391, 4, 249424, 4 },
    { 1249059, "Necklace", "Agility", 11175, 2, 11178, 2, 11176, 6, 249410, 4, 249430, 2 },
    { 1249060, "Necklace", "Deflection", 11175, 8, 11178, 2, 11176, 2, 249409, 2, 249430, 2 },
    { 25086, "Cloak", "Dodge", 20725, 3, 14344, 8, 12809, 8 },
    { 25081, "Cloak", "Greater Fire Resistance", 20725, 3, 14344, 8, 7078, 4 },
    { 25082, "Cloak", "Greater Nature Resistance", 20725, 2, 14344, 8, 12803, 4 },
    { 25083, "Cloak", "Stealth", 20725, 3, 14344, 8, 13468, 2 },
    { 25084, "Cloak", "Subtlety", 20725, 4, 14344, 6, 11754, 2 },
    { 1219587, "Cloak", "Agility", 16203, 3, 16204, 9, 7078, 1 },
    { 20015, "Cloak", "Superior Defense", 16204, 8 },
    { 20014, "Cloak", "Greater Resistance", 16202, 1, 7077, 1, 7075, 1, 7079, 1, 7081, 1, 7972, 1 },
    { 13882, "Cloak", "Lesser Agility", 11174, 1 },
    { 13794, "Cloak", "Resistance", 11174, 1 },
    { 13635, "Cloak", "Defense", 11138, 1, 11083, 1 },
    { 13657, "Cloak", "Fire Resistance", 11134, 1, 7068, 1 },
    { 13746, "Cloak", "Greater Defense", 11137, 1 },
    { 13421, "Cloak", "Lesser Protection", 10940, 3, 10978, 1 },
    { 7861, "Cloak", "Lesser Fire Resistance", 6371, 1, 10998, 1 },
    { 13522, "Cloak", "Lesser Shadow Resistance", 10998, 1, 6048, 1 },
    { 13419, "Cloak", "Minor Agility", 10998, 1 },
    { 7771, "Cloak", "Minor Protection", 10940, 2 },
    { 7454, "Cloak", "Minor Resistance", 10940, 1, 10938, 1 },
    { 20025, "Chest", "Greater Stats", 14344, 4, 16204, 15, 16203, 10 },
    { 20026, "Chest", "Major Stamina", 16204, 6, 14343, 1 },
    { 20028, "Chest", "Major Intellect", 16203, 3, 14343, 1 },
    { 1249071, "Chest", "Absorption", 11176, 10, 11175, 4, 11178, 2 },
    { 13941, "Chest", "Stats", 11178, 1, 11176, 1, 11175, 1 },
    { 13917, "Chest", "Superior Intellect", 11175, 1 },
    { 13700, "Chest", "Lesser Stats", 11135, 1, 11137, 1, 11139, 1 },
    { 13858, "Chest", "Superior Stamina", 11137, 3 },
    { 13663, "Chest", "Greater Intellect", 11134, 1 },
    { 13538, "Chest", "Lesser Absorption", 10940, 1, 10998, 1, 11084, 1 },
    { 13626, "Chest", "Minor Stats", 10998, 1, 11083, 1, 11084, 1 },
    { 7857, "Chest", "Stamina", 10940, 2, 10998, 1 },
    { 13640, "Chest", "Greater Stamina", 11083, 2 },
    { 13607, "Chest", "Intellect", 11082, 1 },
    { 7776, "Chest", "Lesser Intellect", 10938, 2 },
    { 7748, "Chest", "Lesser Stamina", 10940, 1, 10938, 1 },
    { 7420, "Chest", "Inferior Stamina", 10940, 1 },
    { 7426, "Chest", "Minor Absorption", 10938, 1 },
    { 7443, "Chest", "Minor Intellect", 10938, 1 },
    { 1217203, "Bracer", "Agility (9, Nexus)", 20725, 2, 16204, 10, 16203, 2, 7082, 2 },
    { 23802, "Bracer", "Healing Power", 14344, 2, 16204, 20, 16203, 4, 12803, 6 },
    { 1220624, "Bracer", "Greater Spellpower", 16203, 3, 16204, 9, 12808, 12, 8831, 2 },
    { 23801, "Bracer", "Mana Regeneration", 16204, 16, 16203, 4, 7080, 2 },
    { 20011, "Bracer", "Superior Stamina", 16204, 15 },
    { 20010, "Bracer", "Superior Strength", 16204, 6, 16203, 6 },
    { 1248661, "Bracer", "Superior Intellect", 16203, 10 },
    { 20009, "Bracer", "Superior Spirit", 16202, 2, 11176, 7 },
    { 1248599, "Bracer", "Superior Agility", 16204, 3, 16203, 3, 14344, 1 },
    { 1248665, "Bracer", "Superior Deflection", 14344, 3 },
    { 20008, "Bracer", "Greater Intellect", 16202, 2 },
    { 1248500, "Bracer", "Greater Agility", 11176, 3, 11174, 1 },
    { 13931, "Bracer", "Deflection", 11174, 2, 11176, 1 },
    { 13945, "Bracer", "Greater Stamina", 11176, 3 },
    { 13939, "Bracer", "Greater Strength", 11176, 1, 11174, 2 },
    { 13846, "Bracer", "Greater Spirit", 11174, 1, 11137, 1 },
    { 13822, "Bracer", "Intellect", 11174, 1 },
    { 13646, "Bracer", "Lesser Deflection", 11134, 1, 11083, 1 },
    { 1248498, "Bracer", "Lesser Healing Power", 11134, 2 },
    { 1248497, "Bracer", "Agility (5)", 11137, 1 },
    { 1248460, "Bracer", "Lesser Agility", 11134, 1 },
    { 13642, "Bracer", "Spirit", 11134, 1 },
    { 13661, "Bracer", "Strength", 11137, 1 },
    { 13648, "Bracer", "Stamina", 11083, 3 },
    { 13622, "Bracer", "Lesser Intellect", 11082, 1 },
    { 7859, "Bracer", "Lesser Spirit", 10998, 1 },
    { 13501, "Bracer", "Lesser Stamina", 11083, 1 },
    { 13536, "Bracer", "Lesser Strength", 11083, 1 },
    { 7779, "Bracer", "Minor Agility", 10940, 1, 10938, 2 },
    { 7782, "Bracer", "Minor Strength", 10940, 3 },
    { 1248459, "Bracer", "Minor Healing Power", 10938, 2 },
    { 7457, "Bracer", "Minor Stamina", 10940, 2 },
    { 7418, "Bracer", "Inferior Stamina", 247786, 1 },
    { 7428, "Bracer", "Minor Deflect", 10938, 1 },
    { 1248458, "Bracer", "Minor Intellect", 10938, 1 },
    { 7766, "Bracer", "Minor Spirit", 10938, 1 },
    { 25073, "Gloves", "Shadow Power", 20725, 3, 14344, 10, 12808, 6 },
    { 25072, "Gloves", "Threat", 20725, 4, 14344, 6, 18512, 8 },
    { 25074, "Gloves", "Frost Power", 20725, 3, 14344, 10, 7080, 4 },
    { 25078, "Gloves", "Fire Power", 20725, 2, 14344, 10, 7078, 4 },
    { 25080, "Gloves", "Superior Agility", 20725, 3, 14344, 8, 7082, 4 },
    { 1248640, "Gloves", "Superior Strength", 20725, 4, 16203, 8, 7076, 2 },
    { 25079, "Gloves", "Healing Power", 20725, 3, 14344, 8, 12811, 1 },
    { 1248645, "Gloves", "Natural Power", 20725, 2, 14344, 5, 248822, 4 },
    { 1213622, "Gloves", "Holy Power", 20725, 2, 14344, 5, 13180, 2, 12735, 1 },
    { 1213626, "Gloves", "Arcane Power", 20725, 2, 14344, 5, 12753, 1 },
    { 1294054, "Gloves", "Lotus Claw", 248822, 1, 14343, 2, 16204, 12, 16202, 4 },
    { 20013, "Gloves", "Greater Strength", 16203, 4, 16204, 4 },
    { 20012, "Gloves", "Greater Agility", 16202, 2, 16204, 2 },
    { 1248528, "Gloves", "Advanced Skinning", 11176, 2, 15407, 1 },
    { 13947, "Gloves", "Riding Skill", 11178, 1, 11176, 2 },
    { 13887, "Gloves", "Strength", 11174, 1, 11137, 2 },
    { 13948, "Gloves", "Minor Haste", 11178, 1, 8153, 1 },
    { 13868, "Gloves", "Advanced Herbalism", 11137, 2, 8838, 1 },
    { 13841, "Gloves", "Advanced Mining", 11137, 2, 6037, 1 },
    { 13698, "Gloves", "Skinning", 11137, 1, 7392, 1 },
    { 13815, "Gloves", "Agility", 11137, 1 },
    { 13620, "Gloves", "Fishing", 11083, 1, 6370, 1 },
    { 13617, "Gloves", "Herbalism", 11083, 1, 3356, 1 },
    { 13612, "Gloves", "Mining", 11083, 1, 2772, 1 },
    { 20023, "Boots", "Greater Agility", 16203, 8 },
    { 20024, "Boots", "Spirit", 16203, 2, 16202, 1 },
    { 1328948, "Boots", "Speed", 11178, 2, 11176, 8, 11175, 2, 12361, 1 },
    { 20020, "Boots", "Greater Stamina", 11176, 6 },
    { 13890, "Boots", "Minor Speed", 11177, 1, 7909, 1, 11174, 1 },
    { 13935, "Boots", "Agility", 11175, 1 },
    { 13687, "Boots", "Lesser Spirit", 11134, 2 },
    { 13836, "Boots", "Stamina", 11137, 2 },
    { 7867, "Boots", "Minor Agility", 10940, 3, 10998, 1 },
    { 13644, "Boots", "Lesser Stamina", 11083, 2 },
    { 13637, "Boots", "Lesser Agility", 11083, 1 },
    { 7863, "Boots", "Minor Stamina", 10940, 4 },
}
-- In the game data, but nobody can learn them yet: their formulas have no source on
-- Forever (on Wowhead, 1 January 2027, the only drops listed are the Classic ones
-- from Ahn'Qiraj bosses). They keep their place in E.LIST, because the position is
-- the bit in the "I know it" mask, and are left out of every list and pick.
-- To bring one back when its raid opens, take it out of this table.
E.NOT_YET = { [25072] = true, [25073] = true, [25074] = true, [25078] = true, [25079] = true, [25080] = true,
    [25083] = true, [25084] = true, [25086] = true }
E.BY_ID, E.BY_SLOT = {}, {}
for i, e in ipairs(E.LIST) do
    local row = { id = e[1], slot = e[2], name = e[3], bit = i, mats = {} }
    for n = 4, #e, 2 do row.mats[#row.mats + 1] = { id = e[n], n = e[n + 1] } end
    E.LIST[i] = row
    E.BY_SLOT[row.slot] = E.BY_SLOT[row.slot] or {}
    if E.NOT_YET[row.id] then
        row.later = true
    else
        E.BY_ID[row.id] = row
        table.insert(E.BY_SLOT[row.slot], row)
    end
end

-- Leatherworking armor kits: items anyone can buy and use on a chest, legs, gloves
-- or boots item. They are not Enchanting, so they have their own heading, and
-- they are the only thing that goes on legs. A kit is priced and bought as the
-- finished item; its materials are shown for whoever has it made.
--   { itemID, name (with what it gives, in our words), material, count, ... }
-- Their id in E.BY_ID and in the ticks is the item id made negative, so it never
-- meets a spell id.
E.KIT_SLOTS = { Chest = true, Legs = true, Gloves = true, Boots = true }
E.KITS = {
    { 279258, "Wild Leather Kit: 4 defense, 10 stamina", 248825, 22, 14341, 3 },
    { 18251, "Core Armor Kit: 3 defense", 17012, 3, 14341, 2 },
    { 252488, "Forceful Rugged Kit: 10 attack power, 40 armor", 15564, 1, 11176, 2, 9206, 2, 249429, 1, 248824, 1 },
    { 252487, "Mystic Rugged Kit: 6 spell power, 40 armor", 15564, 1, 11176, 2, 13444, 2, 249429, 1, 248824, 1 },
    { 15564, "Rugged Armor Kit: 5 stamina, 40 armor", 8170, 5 },
    { 252463, "Forceful Thick Kit: 8 attack power, 32 armor", 8173, 1, 11137, 2, 3391, 2 },
    { 252462, "Mystic Thick Kit: 5 spell power, 32 armor", 8173, 1, 11137, 2, 3827, 2 },
    { 8173, "Thick Armor Kit: 4 stamina, 32 armor", 4304, 5, 4291, 1 },
    { 252453, "Forceful Heavy Kit: 6 attack power, 24 armor", 4265, 1, 11083, 2, 6662, 2 },
    { 252452, "Mystic Heavy Kit: 4 spell power, 24 armor", 4265, 1, 11083, 2, 3385, 2 },
    { 4265, "Heavy Armor Kit: 3 stamina, 24 armor", 4234, 5, 2321, 1 },
    { 252437, "Forceful Medium Kit: 4 attack power, 16 armor", 2313, 1, 10940, 2, 2454, 2 },
    { 252436, "Mystic Medium Kit: 2 spell power, 16 armor", 2313, 1, 10940, 2, 2455, 2 },
    { 2313, "Medium Armor Kit: 2 stamina, 16 armor", 2319, 4, 2320, 1 },
    { 2304, "Light Armor Kit: 1 stamina, 8 armor", 2318, 1 },
}
for i, k in ipairs(E.KITS) do
    local row = { id = -k[1], item = k[1], kit = true, slot = "Armor kit", name = k[2], mats = {} }
    for n = 3, #k, 2 do row.mats[#row.mats + 1] = { id = k[n], n = k[n + 1] } end
    E.KITS[i] = row
    E.BY_ID[row.id] = row
end
local KIT_AP, KIT_SP, KIT_TANK = -252488, -252487, -279258

-- Librams: head and leg enchants from a quest. You hand in a libram (it drops, and
-- can be bought) with some materials, get an arcanum that binds to you, and use
-- it yourself on a head or legs item. What the quests ask for is read from the
-- Forever quest texts. Several materials bind when picked up, so those are farmed.
--   { arcanum itemID, name (what it gives, in our words), where, gold fee in copper,
--     libram and materials as item, count pairs }
E.LIB_SLOTS = { Head = true, Legs = true }
local DM, BS = "Lorekeeper Lydros, Dire Maul", "Mathredis Firestar, Burning Steppes"
E.LIBS = {
    { 18330, "Arcanum of Focus: 8 spell damage and healing", DM, 0, 18333, 1, 18335, 1, 14344, 4, 12753, 2 },
    { 18329, "Arcanum of Rapidity: 1% haste", DM, 0, 18332, 1, 18335, 1, 14344, 2, 12938, 2 },
    { 18331, "Arcanum of Protection: 1% dodge", DM, 0, 18334, 1, 18335, 1, 14344, 2, 12735, 1 },
    { 11642, "Lesser Arcanum of Constitution: 150 health", BS, 300000, 11733, 1, 11754, 1, 8411, 1, 11952, 4 },
    { 11643, "Lesser Arcanum of Tenacity: 125 armor", BS, 300000, 11734, 1, 11754, 1, 11564, 4, 11753, 1 },
    { 11645, "Lesser Arcanum of Voracity: 8 to one stat you choose", BS, 300000, 11737, 1, 11754, 1, 11951, 4, 11563, 4 },
    { 11622, "Lesser Arcanum of Rumination: 150 mana", BS, 300000, 11732, 1, 11754, 1, 11752, 1, 8424, 1 },
    { 11644, "Lesser Arcanum of Resilience: 20 fire resistance", BS, 300000, 11736, 1, 11754, 1, 11567, 4, 11751, 1 },
}
for i, k in ipairs(E.LIBS) do
    local row = { id = -k[1], item = k[1], quest = true, slot = "Libram", name = k[2], where = k[3], gold = k[4], mats = {} }
    for n = 5, #k, 2 do row.mats[#row.mats + 1] = { id = k[n], n = k[n + 1] } end
    E.LIBS[i] = row
    E.BY_ID[row.id] = row
end
local LIB_SP, LIB_HASTE, LIB_DODGE = -18330, -18329, -18331

-- Shoulders: the resistance mantles of the Argent Dawn. They are bought from the
-- Argent Dawn quartermaster for reputation and tokens and bind to you, so there
-- is nothing to price or to put on the buy list: they are listed so the slot is
-- not forgotten.
E.MANTLES = {
    { 18182, "Chromatic Mantle of the Dawn: 5 to all resistances", 8, 25 },
    { 18169, "Flame Mantle of the Dawn: 5 fire resistance", 7, 10 },
    { 18170, "Frost Mantle of the Dawn: 5 frost resistance", 7, 10 },
    { 18172, "Nature Mantle of the Dawn: 5 nature resistance", 7, 10 },
    { 18173, "Shadow Mantle of the Dawn: 5 shadow resistance", 7, 10 },
    { 18171, "Arcane Mantle of the Dawn: 5 arcane resistance", 7, 10 },
}
-- Standing and token count come from the Forever quest data (Mantles of the Dawn:
-- Revered and 10 Argent Dawn Valor Tokens, Chromatic: Exalted and 25).
E.STANDING = { [4] = "Neutral", [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
E.ARGENT_DAWN = 529
for i, k in ipairs(E.MANTLES) do
    local row = { id = -k[1], item = k[1], rep = true, slot = "Shoulder", name = k[2],
        where = "Argent Dawn quartermaster", mats = {},
        faction = E.ARGENT_DAWN, factionName = "Argent Dawn", standing = k[3], tokens = k[4] }
    E.MANTLES[i] = row
    E.BY_ID[row.id] = row
end

-- Does this character have the standing a reputation reward asks for?
-- true / false, or nil when the game does not say.
function E.RepMet(e)
    if not (e and e.faction and e.standing) then return nil end
    local reaction
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, e.faction)
        if ok and type(d) == "table" then reaction = d.reaction end
    end
    if not reaction and GetFactionInfoByID then
        local ok, _, _, standing = pcall(GetFactionInfoByID, e.faction)
        if ok then reaction = standing end
    end
    if type(reaction) ~= "number" then return nil end
    return reaction >= e.standing
end

-- "Revered" in green when you have it, red when you do not, white when unknown.
function E.RepText(e, long)
    local met = E.RepMet(e)
    local col = met == true and "|cff40ff40" or met == false and "|cffff6060" or "|cffffffff"
    local text = col .. (E.STANDING[e.standing] or "?") .. "|r"
    if long then text = e.factionName .. " " .. text .. "|cff999999, " .. e.tokens .. " tokens|r" end
    return text
end
E.BY_SLOT.Shoulder = E.MANTLES
local MANTLE = -18182

-- Suggestions per spec and slot, best first. Which enchant goes where follows the
-- level 60 enchant tables of Wowhead's Forever class guides (read 1 January 2027);
-- where a guide gives more than one option for a slot, all of them are listed.
-- A slot a guide says nothing about has no row. Negative ids are kits, librams
-- and mantles. Every row can be changed in the tab.
E.OPTIONS = {
    ["WARRIOR:arms"] = { Weapon = { 20034 }, ["2H Weapon"] = { 20034, 20030 }, Head = { -18329, -11645 }, Shoulder = { -18182, -18172 }, Necklace = { 1249019 }, Cloak = { 1219587 }, Chest = { 20025 }, Legs = { -18329, -11645 }, Bracer = { 20010 }, Gloves = { 1248640, 20013 }, Boots = { 1328948, 20023 } },
    ["WARRIOR:fury"] = { Weapon = { 20034 }, ["2H Weapon"] = { 20034 }, Head = { -18329 }, Shoulder = { -18182 }, Necklace = { 1249019 }, Cloak = { 1219587 }, Chest = { 20025 }, Legs = { -18329 }, Bracer = { 20010 }, Gloves = { 20013 }, Boots = { 1328948 } },
    ["WARRIOR:prot"] = { Weapon = { 23800, 1248760, 20034 }, Shield = { 1219581, 20017, 13689, 1220623 }, Head = { -11642, -11645 }, Shoulder = { -18182, -18172 }, Necklace = { 1249060, 1249059, 1249019 }, Cloak = { 1219587, 20015 }, Chest = { -279258, 20026, 20025 }, Legs = { -279258, -11642, -11645 }, Bracer = { 20011, 1248665, 20010 }, Gloves = { -279258, 20012, 1248640 }, Boots = { -279258, 20020, 20023, 1328948 } },
    ["PALADIN:holy"] = { Weapon = { 1248805 }, ["2H Weapon"] = { 1248636, 1248805 }, ["Off-Hand"] = { 1219579 }, Shield = { 1219579 }, Head = { -18330 }, Necklace = { 1249058 }, Cloak = { 20014 }, Chest = { 20028, -252487 }, Legs = { -18330 }, Bracer = { 23802, 1248498 }, Gloves = { -252487, 13948 }, Boots = { -252487, 1328948 } },
    ["PALADIN:prot"] = { Weapon = { 23800, 1248760, 13898, 22749 }, Shield = { 13689, 1219581, 20017 }, Head = { -11642, -11645, -18330 }, Shoulder = { -18182, -18172 }, Necklace = { 1249060, 1249059, 1249057 }, Cloak = { 1219587, 20015 }, Chest = { -279258, 20026, -252487 }, Legs = { -279258, -11642, -18330 }, Bracer = { 1248665, 20011, 1220624 }, Gloves = { -279258, 20012, 1213622 }, Boots = { -279258, 20020, -252487, 1328948 } },
    ["PALADIN:ret"] = { Weapon = { 20034 }, ["2H Weapon"] = { 20034, 1219580 }, Head = { -18329, -18330 }, Necklace = { 1249057, 1249019 }, Cloak = { 1219587 }, Chest = { 20025 }, Legs = { -18329, -18330 }, Bracer = { 1220624, 20010 }, Gloves = { 1213622, 13948, 20013 }, Boots = { 20023, -252487 } },
    ["HUNTER:bm"] = { Weapon = { 13898, 23800 }, ["2H Weapon"] = { 27837 }, Head = { -18329 }, Necklace = { 1249059 }, Cloak = { 1219587 }, Chest = { 20025 }, Legs = { -18329 }, Bracer = { 1248599 }, Gloves = { 20012 }, Boots = { 20023 } },
    ["HUNTER:mm"] = { Weapon = { 13898, 23800 }, ["2H Weapon"] = { 27837 }, Head = { -11645 }, Necklace = { 1249059 }, Cloak = { 1219587 }, Chest = { 20025 }, Legs = { -11645 }, Bracer = { 1248599 }, Gloves = { 20012 }, Boots = { 20023 } },
    ["HUNTER:surv"] = { Weapon = { 13898, 23800 }, ["2H Weapon"] = { 27837 }, Head = { -18329 }, Necklace = { 1249059 }, Cloak = { 1219587 }, Chest = { 20025 }, Legs = { -18329 }, Bracer = { 1248599 }, Gloves = { 13948 }, Boots = { 20023 } },
    ["ROGUE:assa"] = { Weapon = { 20034, 23800 }, Head = { -11645, -18329 }, Necklace = { 1249059 }, Cloak = { 1219587 }, Chest = { 20025, -252488 }, Legs = { -11645, -18329 }, Bracer = { 1248599 }, Gloves = { 20012 }, Boots = { 1328948, 20023 } },
    ["ROGUE:combat"] = { Weapon = { 20034, 23800 }, Head = { -11645, -18329 }, Necklace = { 1249059 }, Cloak = { 1219587 }, Chest = { 20025, -252488 }, Legs = { -11645, -18329 }, Bracer = { 1248599 }, Gloves = { 20012 }, Boots = { 1328948, 20023 } },
    ["ROGUE:sub"] = { Weapon = { 20034, 23800 }, Head = { -11645, -18329 }, Necklace = { 1249059 }, Cloak = { 1219587 }, Chest = { 20025, -252488 }, Legs = { -11645, -18329 }, Bracer = { 1248599 }, Gloves = { 20012 }, Boots = { 1328948, 20023 } },
    ["PRIEST:disc"] = { Weapon = { 1248757 }, ["2H Weapon"] = { 1248757, 1248636 }, ["Off-Hand"] = { 1219579 }, Head = { -11645, -18330 }, Necklace = { 1249058 }, Cloak = { 20014 }, Chest = { 20025, -252487 }, Legs = { -11645 }, Bracer = { 23802, 1248498 }, Gloves = { 13948, -252487 }, Boots = { 1328948, -252487 } },
    ["PRIEST:holy"] = { Weapon = { 1248757 }, ["2H Weapon"] = { 1248757, 1248636 }, ["Off-Hand"] = { 1219578, 1219579 }, Head = { -11645, -18330 }, Necklace = { 1249058 }, Cloak = { 20014 }, Chest = { 20025, -252487 }, Legs = { -11645, -18330 }, Bracer = { 23802, 1248498 }, Gloves = { 13948, -252487 }, Boots = { 1328948, -252487 } },
    ["PRIEST:shadow"] = { Weapon = { 22749, 1248757 }, ["2H Weapon"] = { 1219580 }, ["Off-Hand"] = { 1219579 }, Head = { -18330 }, Shoulder = { -18173 }, Necklace = { 1249057 }, Cloak = { 20014 }, Chest = { -252487 }, Legs = { -18330, -252487 }, Bracer = { 1220624 }, Gloves = { -252487 }, Boots = { -252487, 1328948 } },
    ["SHAMAN:enh"] = { Weapon = { 20034 }, ["2H Weapon"] = { 20034, 1219580 }, Head = { -18329 }, Necklace = { 1249019 }, Cloak = { 1219587 }, Chest = { 20025 }, Legs = { -18329 }, Bracer = { 20010, 1220624 }, Gloves = { 1248640 }, Boots = { 20023, 1328948 } },
    ["SHAMAN:resto"] = { Weapon = { 1248757, 22750 }, ["2H Weapon"] = { 1248636 }, ["Off-Hand"] = { 1219579 }, Head = { -18330 }, Necklace = { 1249058, 1249057 }, Cloak = { 20014, 20015 }, Chest = { 20025, -252487 }, Legs = { -18330 }, Bracer = { 23802, 1248498 }, Gloves = { -252487, 25079 }, Boots = { 1328948 } },
    ["MAGE:arcane"] = { Weapon = { 1248805 }, ["2H Weapon"] = { 1219580, 1248805 }, ["Off-Hand"] = { 1219579 }, Head = { -18330 }, Necklace = { 1249057 }, Chest = { -252487, 20028 }, Legs = { -18330, -252487 }, Bracer = { 1220624, 1248661 }, Gloves = { -252487, 1213626, 13948 }, Boots = { -252487, 1328948 } },
    ["MAGE:fire"] = { Weapon = { 1248805 }, ["2H Weapon"] = { 1219580, 1248805 }, ["Off-Hand"] = { 1219579 }, Head = { -18330 }, Necklace = { 1249057 }, Chest = { -252487 }, Legs = { -18330, -252487 }, Bracer = { 1220624 }, Gloves = { -252487, 13948 }, Boots = { -252487, 1328948 } },
    ["MAGE:frost"] = { Weapon = { 1248805 }, ["2H Weapon"] = { 1219580 }, ["Off-Hand"] = { 1219579 }, Head = { -18330 }, Necklace = { 1249057 }, Chest = { 20028 }, Legs = { -18330 }, Bracer = { 1220624 }, Gloves = { 13948 }, Boots = { 1328948 } },
    ["WARLOCK:affli"] = { Weapon = { 22749, 1248805 }, ["2H Weapon"] = { 1219580, 1248607 }, ["Off-Hand"] = { 1219577 }, Head = { -18330 }, Necklace = { 1249057 }, Cloak = { 20015, 20014 }, Chest = { -252487, 20028 }, Legs = { -18330, -252487 }, Bracer = { 1220624, 1248498 }, Gloves = { -252487 }, Boots = { 1328948, -252487 } },
    ["WARLOCK:demo"] = { Weapon = { 22749, 1248805 }, ["2H Weapon"] = { 1219580, 1248607 }, ["Off-Hand"] = { 1219577 }, Head = { -18330, -18329 }, Necklace = { 1249057 }, Cloak = { 20015, 20014 }, Chest = { -252487, 20028 }, Legs = { -18330, -18329, -252487 }, Bracer = { 1220624, 1248498 }, Gloves = { 13948, -252487 }, Boots = { 1328948, -252487 } },
    ["WARLOCK:destro"] = { Weapon = { 22749, 1248805 }, ["2H Weapon"] = { 1219580, 1248607 }, ["Off-Hand"] = { 1219577 }, Head = { -18330, -18329 }, Necklace = { 1249057 }, Cloak = { 20015, 20014 }, Chest = { -252487, 20028 }, Legs = { -18330, -18329, -252487 }, Bracer = { 1220624, 1248498 }, Gloves = { 13948, -252487 }, Boots = { 1328948, -252487 } },
    ["DRUID:balance"] = { Weapon = { 1248805, 22749 }, ["2H Weapon"] = { 1219580, 1248607 }, Head = { -18330 }, Necklace = { 1249057 }, Chest = { -252487 }, Legs = { -18330 }, Bracer = { 1220624 }, Gloves = { 1213626, 1248645 }, Boots = { -252487 } },
    ["DRUID:cat"] = { ["2H Weapon"] = { 20030 }, Head = { -11645 }, Shoulder = { -18182 }, Necklace = { 1249059 }, Cloak = { 1219587 }, Chest = { 20025 }, Legs = { -11645 }, Bracer = { 1248599 }, Gloves = { 20012 }, Boots = { 20023 } },
    ["DRUID:bear"] = { Weapon = { 1248760 }, ["2H Weapon"] = { 1248760, 27837, 20030 }, Head = { -11645 }, Shoulder = { -18182 }, Necklace = { 1249060, 1249019 }, Cloak = { 20015, 1219587 }, Chest = { -279258, -15564, 20026, 20025 }, Legs = { -279258, -15564, -11645 }, Bracer = { 1248665, 20011, 20010 }, Gloves = { -279258, -15564, -252488, 1248640 }, Boots = { -279258, -15564, -252488, 1328948 } },
    ["DRUID:resto"] = { Weapon = { 1248757, 22750 }, ["2H Weapon"] = { 1248757, 1248636 }, ["Off-Hand"] = { 1219578, 1219579 }, Head = { -11645, -18330 }, Necklace = { 1249058, 1249057 }, Cloak = { 20014, 20015 }, Chest = { 20025, -252487 }, Legs = { -11645 }, Bracer = { 23802, 1248498 }, Gloves = { -252487, 25079 }, Boots = { 1328948, 20024, -252487 } },
    -- Wowhead's Elemental page has no level 60 table yet: our own picks stay here.
    ["SHAMAN:ele"] = { Weapon = { 22749 }, ["2H Weapon"] = { 1219580 }, ["Off-Hand"] = { 1219577 }, Shield = { 1220623 },
        Head = { -18330 }, Shoulder = { -18182 }, Necklace = { 1249057 }, Cloak = { 20014 }, Chest = { 20025 },
        Legs = { -18330 }, Bracer = { 1220624 }, Gloves = { 1248645 }, Boots = { 1328948 } },
}
-- The first option of each slot is the one picked until you change it.
E.SUGGEST = {}
for key, slots in pairs(E.OPTIONS) do
    E.SUGGEST[key] = {}
    for slot, list in pairs(slots) do
        -- what is not in the game yet (E.NOT_YET) is never suggested
        for i = #list, 1, -1 do
            if not E.BY_ID[list[i]] then table.remove(list, i) end
        end
        E.SUGGEST[key][slot] = list[1]
    end
end

-- Per character: which enchants are ticked, and the pick per spec and slot.
function E.My()
    local my = C.My()
    my.ench = my.ench or {}
    local e = my.ench
    e.want = e.want or {}     -- [spellID] = true: on the list to buy materials for
    e.pick = e.pick or {}     -- [spec key] = { [slot] = spellID } where it differs from the suggestion
    e.view = e.view or "sug"  -- "sug" = suggested for my spec, "all" = every enchant
    e.fold = e.fold or {}     -- [slot] = true: that slot's list is folded in the all view
    return e
end

-- The suggested rows of a spec: { { slot, e (the enchant), suggested (spellID), options, others }, ... }
function E.IsOption(specKey, slot, id)
    for _, o in ipairs(((E.OPTIONS[specKey] or {})[slot]) or {}) do
        if o == id then return true end
    end
    return false
end

-- One-hand weapon enchants also go on a two-hander: its Change list offers both.
E.ALSO = { ["2H Weapon"] = "Weapon" }
function E.AlsoList(slot)
    return E.ALSO[slot] and E.BY_SLOT[E.ALSO[slot]] or {}
end

function E.Suggested(specKey)
    local sug = E.SUGGEST[specKey] or {}
    local pick = E.My().pick[specKey] or {}
    local rows = {}
    for _, slot in ipairs(E.SLOTS) do
        if sug[slot] then
            local e = E.BY_ID[pick[slot] or sug[slot]] or E.BY_ID[sug[slot]]
            -- options: everything suggested for the slot; others: the ones not picked
            local options, others = (E.OPTIONS[specKey] or {})[slot] or { sug[slot] }, {}
            for _, id in ipairs(options) do
                if e and id ~= e.id and E.BY_ID[id] then others[#others + 1] = E.BY_ID[id] end
            end
            if e then rows[#rows + 1] = { slot = slot, e = e, suggested = sug[slot], options = options, others = others } end
        end
    end
    return rows
end

-- What you wear in a slot of the list: "missing" = an item with no enchant on it,
-- "has" = an enchanted item, "none" = no item of that kind equipped (for example
-- the Shield line while you hold an off-hand, or 2H Weapon with a one-hander).
local INV = { Head = 1, Shoulder = 3, Necklace = 2, Cloak = 15, Chest = 5, Legs = 7, Bracer = 9, Gloves = 10, Boots = 8,
    Weapon = 16, ["2H Weapon"] = 16, ["Off-Hand"] = 17, Shield = 17 }
local LOC = { ["2H Weapon"] = "INVTYPE_2HWEAPON", ["Off-Hand"] = "INVTYPE_HOLDABLE", Shield = "INVTYPE_SHIELD" }
function E.GearState(slot)
    local inv = INV[slot]
    if not (inv and GetInventoryItemLink) then return "none" end
    local ok, link = pcall(GetInventoryItemLink, "player", inv)
    if not ok or type(link) ~= "string" or (ns.IsSecret and ns.IsSecret(link)) then return "none" end
    if inv >= 16 then
        local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        local loc = instant and select(4, instant(link))
        local two = loc == "INVTYPE_2HWEAPON"
        if slot == "Weapon" then
            if two then return "none" end
        elseif loc ~= LOC[slot] then
            return "none"
        end
    end
    local ench = tonumber(link:match("item:%d+:(%d*)") or "")
    return (ench and ench > 0) and "has" or "missing"
end

-- Tick the suggested enchants of the slots where your item has no enchant yet,
-- untick the others. Only the suggested rows of this spec are touched.
function E.AutoTick(specKey)
    local want = E.My().want
    for _, r in ipairs(E.Suggested(specKey)) do
        want[r.e.id] = (not r.e.rep and E.GearState(r.slot) == "missing") and true or nil
    end
end

-- Pick another enchant for a slot of a spec. A tick on the old one moves along.
function E.Pick(specKey, slot, spell)
    local my = E.My()
    local sug = (E.SUGGEST[specKey] or {})[slot]
    my.pick[specKey] = my.pick[specKey] or {}
    local old = my.pick[specKey][slot] or sug
    my.pick[specKey][slot] = (spell ~= sug) and spell or nil
    if old and old ~= spell and my.want[old] then my.want[old] = nil; my.want[spell] = true end
end

-- Materials that bind when picked up: nobody can buy or be handed these, the
-- player who wants the enchant has to farm them. Checked on Wowhead (Forever);
-- the game's own item data is asked too, in case more are added later.
E.BOP = { [13180] = true, [12735] = true, [12753] = true, [12938] = true,
    -- libram quest materials
    [8424] = true, [8411] = true, [11952] = true, [11564] = true, [11567] = true, [11563] = true, [11951] = true,
    [11751] = true, [11752] = true, [11753] = true }
function E.IsBop(item)
    if E.BOP[item] then return true end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if getInfo then
        local ok, bind = pcall(function() return (select(14, getInfo(item))) end)
        if ok and bind == 1 then return true end
    end
    return false
end

-- The bind on pickup materials of an enchant: { { id, need }, ... } (empty for most).
function E.BopMats(e)
    local out = {}
    for _, m in ipairs(e.mats) do
        if E.IsBop(m.id) then out[#out + 1] = { id = m.id, need = m.n } end
    end
    return out
end

-- What one enchant takes: { { id, need, vendor = price or nil, bop }, ... }, what the
-- buyable ones cost together (nil when no price is known at all), and whether a
-- price is missing. Bind on pickup materials have no price and are left out.
-- together (nil when no price is known at all), and whether a price is missing.
function E.Cost(e)
    local list, total, unknown, any = {}, 0, false, false
    local ready = e.kit and M.CostFor(e.item, 1)   -- a kit: the price of the finished item when known
    for _, m in ipairs(e.mats) do
        local vendor = C.VENDOR and C.VENDOR[m.id]
        local bop = E.IsBop(m.id)
        if not bop then
            local cost = vendor and vendor * m.n or M.CostFor(m.id, m.n)
            if cost then total = total + cost; any = true else unknown = true end
        end
        list[#list + 1] = { id = m.id, need = m.n, vendor = vendor, bop = bop }
    end
    if ready then return list, ready, false end
    if e.gold and e.gold > 0 then total = total + e.gold; any = true end   -- the quest's fee
    return list, any and total or nil, unknown
end

-- How many of a ticked thing: 1, or for an armor kit one per suggested slot of
-- your spec that uses it (the same kit on legs and gloves = 2).
function E.Qty(e)
    if not (e.kit or e.quest) then return 1 end
    local n = 0
    for _, r in ipairs(E.Suggested(C.My().spec)) do if r.e == e then n = n + 1 end end
    return math.max(1, n)
end

-- What everything ticked asks for, before what you own: { [itemID] = qty }, and
-- how many things are ticked. Enchants give their materials, kits the kit itself.
function E.Needs()
    local need, count = {}, 0
    for id in pairs(E.My().want) do
        local e = E.BY_ID[id]
        if e then
            count = count + 1
            if e.kit then
                need[e.item] = (need[e.item] or 0) + E.Qty(e)
            else
                local times = E.Qty(e)   -- a libram enchant on head and legs = the quest twice
                for _, m in ipairs(e.mats) do
                    if not (C.VENDOR and C.VENDOR[m.id]) and not E.IsBop(m.id) then need[m.id] = (need[m.id] or 0) + m.n * times end
                end
            end
        end
    end
    return need, count
end

-- Everything ticked: the materials still to buy { [itemID] = qty } (what you own
-- already is taken off), what that costs, whether a price is missing, how many enchants.
function E.Shopping()
    local need, count = E.Needs()
    local want, total, unknown = {}, 0, false
    for id, n in pairs(need) do
        local buy = math.max(0, n - M.Owned(id))
        if buy > 0 then
            want[id] = buy
            local cost = M.CostFor(id, buy)
            if cost then total = total + cost else unknown = true end
        end
    end
    return want, total, unknown, count
end

function E.AddToBuyList()
    local want = E.Shopping()
    local n = 0
    for id, qty in pairs(want) do
        M.ListSet(id, math.max(M.List()[id] or 0, qty))
        n = n + 1
    end
    return n
end

-- Who knows what ----------------------------------------------------------------
-- Every enchant is one bit, sent as hex text (4 bits a letter, the first enchant
-- of the list is the lowest bit of the first letter).
local HEX = "0123456789abcdef"
function E.Encode(known)
    local out = {}
    for i = 1, #E.LIST, 4 do
        local v = 0
        for b = 0, 3 do
            local e = E.LIST[i + b]
            if e and known[e.id] then v = v + 2 ^ b end
        end
        out[#out + 1] = HEX:sub(v + 1, v + 1)
    end
    return table.concat(out)
end

function E.Decode(text)
    local known, n = {}, 0
    for pos = 1, #text do
        local v = HEX:find(text:sub(pos, pos), 1, true)
        if not v then return nil end
        v = v - 1
        for b = 0, 3 do
            if v % 2 == 1 then
                local e = E.LIST[(pos - 1) * 4 + b + 1]
                if e then known[e.id] = true; n = n + 1 end
            end
            v = math.floor(v / 2)
        end
    end
    return known, n
end

local function Store()
    ns.db.ench = ns.db.ench or {}
    local s = ns.db.ench
    s.known = s.known or {}   -- [full name] = { m = hex text, t = when heard }
    return s
end

-- The recipes this character knows. Asked in every way the game may answer, as
-- it is not certain which one Forever fills in. The profession window gives the
-- sure answer, so the list is read again whenever that opens.
-- The profession window on screen is someone else's (a profession link from chat,
-- the guild's recipes, an NPC). The game then calls THEIR recipes "learned".
local function OthersWindow()
    local T = C_TradeSkillUI
    if not T then return false end
    for _, fn in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }) do
        if T[fn] then
            local ok, yes = pcall(T[fn])
            if ok and yes and not (ns.IsSecret and ns.IsSecret(yes)) then return true end
        end
    end
    return false
end

function E.ScanMine()
    local known, n = {}, 0
    -- A character with other professions and no Enchanting knows none of these, whatever
    -- the game answers (Critco Bain was listed without ever having Enchanting).
    if E.IsEnchanter() == false then return known, n end
    local window = not OthersWindow()
    for _, e in ipairs(E.LIST) do
        local has = (IsPlayerSpell and IsPlayerSpell(e.id)) or (IsSpellKnown and IsSpellKnown(e.id))
        if not has and window and C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
            local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, e.id)
            has = ok and type(info) == "table" and info.learned == true
        end
        if has and not (ns.IsSecret and ns.IsSecret(has)) then known[e.id] = true; n = n + 1 end
    end
    return known, n
end

-- true = this character has Enchanting, false = it does not, nil = cannot tell.
function E.IsEnchanter()
    if not (GetProfessions and GetProfessionInfo) then return nil end
    local ok, a, b = pcall(GetProfessions)
    if not ok then return nil end
    local read = false
    for i = 1, 2 do
        local index = (i == 1) and a or b
        if index then
            local ok2, _, _, _, _, _, _, line = pcall(GetProfessionInfo, index)
            if ok2 and type(line) == "number" then
                if line == 333 then return true end
                read = true
            end
        end
    end
    -- No profession read at all can also mean "not loaded yet" (right after login),
    -- so only another profession in the list counts as a sure no.
    if read then return false end
    return nil
end

-- Take someone off the enchanter list on this account. Returns the name removed.
function E.Forget(name)
    if not ns.db or type(name) ~= "string" or name == "" then return nil end
    local want = name:lower()
    for full in pairs(Store().known) do
        local short = full:match("^[^%-]+") or full
        if full:lower() == want or short:lower() == want then
            local st = Store()
            st.forgot = st.forgot or {}
            st.forgot[full] = st.known[full].m
            st.known[full] = nil
            E.cache = nil
            if ns.RefreshEnch then ns.RefreshEnch() end
            return short
        end
    end
end

local lastSent
function E.Announce(force)
    if not (ns.db and IsInGuild and IsInGuild()) then return end
    local me = ns.MyName()
    local mine = me and Store().known[me]
    if not mine or (not force and lastSent == mine.m) then return end
    lastSent = mine.m
    if ns.CommSend then ns.CommSend("K\t" .. mine.m, "GUILD") end
end

function E.Refresh()
    if not ns.db then return end
    local known, n = E.ScanMine()
    local me = ns.MyName()
    if not me then return end
    local s = Store()
    if n == 0 then
        -- Nothing readable now: keep what was read before, unless the character has no
        -- Enchanting (any more). Then the old list goes, and the guild is told.
        if E.IsEnchanter() == false and s.known[me] and (s.known[me].m or ""):find("[^0]") then
            s.known[me] = { m = E.Encode({}), t = time() }
            E.cache = nil
            E.Announce(true)
        end
        return n
    end
    local text = E.Encode(known)
    if not s.known[me] or s.known[me].m ~= text then
        s.known[me] = { m = text, t = time() }
        E.cache = nil
    end
    E.Announce()
    return n
end

-- From the guild: "K <hex>" = what the sender knows, "Q" = tell me what you know.
function E.OnMessage(kind, msg, channel, sender)
    if channel ~= "GUILD" or not ns.db or type(sender) ~= "string" then return end
    if ns.Key and ns.Key(sender) == ns.Key(ns.MyName()) then return end   -- my own echo
    if kind == "Q" then
        if E.answering then return end
        E.answering = true
        C_Timer.After(1 + math.random() * 8, function() E.answering = nil; E.Announce(true) end)
        return
    end
    local text = msg:match("^K\t(%x+)$")
    if not text or #text > 200 then return end
    local known = E.Decode(text:lower())
    if not known then return end
    local forgot = Store().forgot
    if forgot and forgot[sender] then
        if forgot[sender] == text:lower() then return end    -- the list an officer threw out
        forgot[sender] = nil
    end
    Store().known[sender] = { m = text:lower(), t = time() }
    E.cache = nil
    if ns.RefreshEnch then ns.RefreshEnch() end
end

local asked = 0
function E.Ask()
    if not (IsInGuild and IsInGuild()) then return end
    local now = (GetTime and GetTime()) or 0
    if asked > 0 and now - asked < 600 then return end
    asked = now + 0.001
    if ns.CommSend then ns.CommSend("Q", "GUILD") end
end

-- Guild members: [full name] = online (true / false). nil when the roster is not readable.
local function Roster()
    if not (IsInGuild and IsInGuild() and GetNumGuildMembers) then return nil end
    local t, any = {}, false
    for i = 1, GetNumGuildMembers() do
        local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
        if type(name) == "string" and not (ns.IsSecret and ns.IsSecret(name)) then
            t[name] = online and true or false
            t[(name:match("^[^%-]+"))] = t[name]
            any = true
        end
    end
    return any and t or nil
end

-- Who knows an enchant: { { name (short), online }, ... }, online first. Only people
-- who are in the guild now, when the guild list can be read.
function E.Who(spell)
    if not ns.db then return {} end
    if not E.cache or (GetTime() - (E.cacheAt or 0)) > 10 then
        local roster = Roster()
        local by = {}
        for full, rec in pairs(Store().known) do
            local short = full:match("^[^%-]+") or full
            local online = roster and (roster[full] or roster[short])
            if not roster or online ~= nil then
                local known = E.Decode(rec.m or "") or {}
                for id in pairs(known) do
                    by[id] = by[id] or {}
                    table.insert(by[id], { name = short, online = online and true or false })
                end
            end
        end
        for _, list in pairs(by) do
            table.sort(list, function(a, b)
                if a.online ~= b.online then return a.online end
                return a.name < b.name
            end)
        end
        E.cache, E.cacheAt = by, GetTime()
    end
    return E.cache[spell] or {}
end

-- Read my own recipes after login, when the profession window opens, and when a
-- recipe is learned.
do
    local f = CreateFrame("Frame")
    for _, ev in ipairs({ "PLAYER_LOGIN", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "NEW_RECIPE_LEARNED" }) do
        pcall(f.RegisterEvent, f, ev)
    end
    local queued
    f:SetScript("OnEvent", function(_, event)
        if queued then return end
        queued = true
        C_Timer.After(event == "PLAYER_LOGIN" and 30 or 2, function()
            queued = false
            E.Refresh()
            if event == "PLAYER_LOGIN" then E.Announce(true) end
        end)
    end)
end

---------------------------------------------------------------------------
-- BiS: for which specs an item is best in slot. The guild's own list: the
-- addon ships none. Officers tick specs per item on the BiS tab, or fill the
-- list once from the Icy Veins addon (Class Codex) when they have it installed.
-- Stored as ns.db.bis[itemID] = "MAGE:fire,PRIEST:shadow".
---------------------------------------------------------------------------
local B = {}
ns.Bis = B
B.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
B.ORDER = {}      -- every spec key, classes in the order above
B.PLACE = {}      -- [spec key] = place in B.ORDER
for _, class in ipairs(B.CLASSES) do
    for _, spec in ipairs(C.CLASS_SPECS[class] or {}) do
        B.ORDER[#B.ORDER + 1] = spec.key
        B.PLACE[spec.key] = #B.ORDER
    end
end

function B.Store()
    ns.db.bis = ns.db.bis or {}
    return ns.db.bis
end

-- "MAGE:fire,PRIEST:shadow/2" as a table: [spec key] = rank (1 = best, 2 and 3 = the next picks).
B.RANKS = 3
function B.Parse(text)
    local set = {}
    for word in tostring(text or ""):gmatch("[^,]+") do
        local key, rank = word:match("^([^/]+)/?(%d*)$")
        rank = tonumber(rank) or 1
        if key and B.PLACE[key] and rank >= 1 and rank <= B.RANKS then set[key] = rank end
    end
    return set
end

-- The specs of an item: [spec key] = rank.
function B.Get(itemID)
    return B.Parse(itemID and B.Store()[tonumber(itemID)])
end

local function Join(set)
    local keys = {}
    for _, key in ipairs(B.ORDER) do
        local rank = set[key]
        if rank then keys[#keys + 1] = key .. (rank > 1 and ("/" .. rank) or "") end
    end
    return table.concat(keys, ",")
end

local function Save(itemID, set)
    local text = Join(set)
    B.Store()[itemID] = text ~= "" and text or nil
end

function B.Keys(itemID)
    local text = itemID and B.Store()[tonumber(itemID)]
    return type(text) == "string" and text or ""
end

-- Officers only. Returns false and why when it was not changed.
function B.Set(itemID, key, on)
    itemID = tonumber(itemID)
    if not ns.CanEdit() then return false, ns.WhyNoEdit() end
    if not itemID or not B.PLACE[key] then return false end
    local set = B.Get(itemID)
    -- on: true = best, a number = that rank, false = off the list
    set[key] = on and (tonumber(on) or 1) or nil
    Save(itemID, set)
    B.Touch()
    return true
end

function B.Count()
    local n = 0
    for _ in pairs(B.Store()) do n = n + 1 end
    return n
end

local function ClassName(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return names and names[class] or (class:sub(1, 1) .. class:sub(2):lower())
end
B.ClassName = ClassName

-- "Fire/Frost Mage, Shadow Priest  2nd: Fury Warrior", each class in its own colour.
-- keys: "MAGE:fire,PRIEST:shadow,WARRIOR:fury/2"
B.RANK_NAME = { "", "2nd", "3rd" }
function B.Text(keys)
    local set = B.Parse(keys)
    local out = {}
    for rank = 1, B.RANKS do
        local parts = {}
        for _, class in ipairs(B.CLASSES) do
            local labels, all = {}, true
            for _, spec in ipairs(C.CLASS_SPECS[class] or {}) do
                if set[spec.key] == rank then labels[#labels + 1] = spec.label else all = false end
            end
            if #labels > 0 then
                local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
                local col = cc and ("|cff%02x%02x%02x"):format(cc.r * 255, cc.g * 255, cc.b * 255) or "|cffffffff"
                parts[#parts + 1] = col .. (all and "" or (table.concat(labels, "/") .. " ")) .. ClassName(class) .. "|r"
            end
        end
        if #parts > 0 then
            out[#out + 1] = (rank > 1 and ("|cffaaaaaa" .. B.RANK_NAME[rank] .. ":|r ") or "") .. table.concat(parts, ", ")
        end
    end
    return table.concat(out, "   ")
end

-- Is this item on my list? keys: "MAGE:fire,PRIEST:shadow/2".
-- Returns the rank for my spec (the one picked on the Consumables or Enchants tab),
-- or else the best rank among the other specs of my class with that spec's name.
function B.Mine(keys)
    local set = B.Parse(keys)
    local mine = C.My().spec
    if mine and set[mine] then return set[mine] end
    local class = mine and mine:match("^(%u+):")
    local best, label
    for _, spec in ipairs(C.CLASS_SPECS[class] or {}) do
        local rank = set[spec.key]
        if rank and (not best or rank < best) then best, label = rank, spec.label end
    end
    return best, label
end

-- Our spec keys for a class and a spec name of the Icy Veins addon ("beast-mastery").
function B.MapSpec(class, name)
    local want = tostring(name or ""):lower():gsub("[^a-z]", "")
    local out = {}
    for _, spec in ipairs(C.CLASS_SPECS[class] or {}) do
        local label = spec.label:lower():gsub("[^a-z]", "")
        if label == want or (want == "feral" and label:find("^feral")) then out[#out + 1] = spec.key end
    end
    return out
end

-- Fill the list from the Icy Veins addon on this PC (its Pre-Raid and Raid lists).
-- Adds to what is there, never unticks. Returns the number of items touched, or nil and why.
function B.Import()
    if not ns.CanEdit() then return nil, ns.WhyNoEdit() end
    local src = ClassCodexSource and ClassCodexSource.icyveins
    src = type(src) == "table" and src.data
    if type(src) ~= "table" then
        return nil, "The Icy Veins addon (Class Codex) is not installed or not switched on for this character."
    end
    local touched, sets = {}, {}
    local function Lists(t, depth, keys)
        if type(t) ~= "table" or depth > 5 then return end
        if type(t.lists) == "table" then
            for _, list in ipairs(t.lists) do
                if type(list) == "table" and list.name ~= "Affordable" and type(list.rows) == "table" then
                    for _, row in ipairs(list.rows) do
                        for _, entry in ipairs(type(row) == "table" and type(row.entries) == "table" and row.entries or {}) do
                            for _, id in ipairs(type(entry) == "table" and type(entry.itemIds) == "table" and entry.itemIds or {}) do
                                if type(id) == "number" then
                                    sets[id] = sets[id] or B.Get(id)
                                    for _, key in ipairs(keys) do
                                        if not sets[id][key] then sets[id][key] = 1; touched[id] = true end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            return
        end
        for _, v in pairs(t) do Lists(v, depth + 1, keys) end
    end
    for class, specs in pairs(src) do
        if C.CLASS_SPECS[class] and type(specs) == "table" then
            for name, data in pairs(specs) do
                local keys = B.MapSpec(class, name)
                if #keys > 0 and type(data) == "table" then Lists(data.foreverGear, 0, keys) end
            end
        end
    end
    local n = 0
    for id in pairs(touched) do Save(id, sets[id]); n = n + 1 end
    if n > 0 then B.Touch() end
    return n
end

function B.Clear()
    if not ns.CanEdit() then return false end
    ns.db.bis = {}
    B.Touch()
    return true
end

---------------------------------------------------------------------------
-- Sharing the list with the guild. The newest list wins, whole.
--   J v <stamp>                 "my list is from <stamp>" (guild, or a whisper back)
--   J q                         "send me yours" (whisper to an officer)
--   J d <stamp> <i> <n> <part>  the list in pieces (guild), from an officer
-- A piece is "itemID:hex,itemID:hex": hex = the specs as bits, bit = place in
-- B.ORDER. So B.ORDER is APPEND ONLY: a new spec goes at the end of its use here.
---------------------------------------------------------------------------
local function InGuild() return IsInGuild and IsInGuild() end

-- "itemID:hex:hex:hex": one group of bits per rank (best, 2nd, 3rd); empty ranks at the end are left out.
function B.Encode()
    local parts = {}
    for id, text in pairs(B.Store()) do
        local masks, last = { 0, 0, 0 }, 0
        for key, rank in pairs(B.Parse(text)) do
            masks[rank] = masks[rank] + 2 ^ (B.PLACE[key] - 1)
            if rank > last then last = rank end
        end
        if last > 0 then
            local hex = {}
            for rank = 1, last do hex[rank] = ("%x"):format(masks[rank]) end
            parts[#parts + 1] = id .. ":" .. table.concat(hex, ":")
        end
    end
    table.sort(parts)
    return table.concat(parts, ",")
end

function B.Decode(text)
    local out = {}
    for entry in tostring(text or ""):gmatch("[^,%s]+") do
        local id, rest = entry:match("^(%d+):([%x:]+)$")
        if id then
            local set, rank = {}, 0
            for hex in rest:gmatch("%x+") do
                rank = rank + 1
                local mask = tonumber(hex, 16)
                for i, key in ipairs(B.ORDER) do
                    if rank <= B.RANKS and mask and mask % 2 ^ i >= 2 ^ (i - 1) and not set[key] then set[key] = rank end
                end
            end
            local joined = Join(set)
            if joined ~= "" then out[tonumber(id)] = joined end
        end
    end
    return out
end

-- Officers: take a list from text (the same form the guild sharing uses), as made
-- outside the game. replace = throw the old list away first; else it is added on top.
function B.ImportText(text, replace)
    if not ns.CanEdit() then return nil, ns.WhyNoEdit() end
    local new = B.Decode(text)
    local n = 0
    for _ in pairs(new) do n = n + 1 end
    if n == 0 then return nil, "No BiS list found in that text." end
    if replace then ns.db.bis = {} end
    local store = B.Store()
    for id, keys in pairs(new) do
        local set = B.Parse(store[id])
        for key, rank in pairs(B.Parse(keys)) do set[key] = rank end
        store[id] = Join(set)
    end
    B.Touch()
    return n
end

local announceQueued = false
function B.Announce()
    if not InGuild() or not ns.CommSend then return end
    ns.CommSend("J\tv\t" .. (ns.db.bisUpdated or 0), "GUILD")
end

-- An officer changed the list: stamp it and tell the guild a little later.
function B.Touch()
    ns.db.bisUpdated = time()
    if announceQueued then return end
    announceQueued = true
    C_Timer.After(8, function()
        announceQueued = false
        B.Announce()
    end)
end

local lastBroadcast, lastTold, lastAsked = nil, {}, {}
function B.Broadcast()
    if not InGuild() or not ns.AmOfficerReal() or (ns.db.bisUpdated or 0) == 0 then return false end
    local stamp = ns.db.bisUpdated
    if lastBroadcast and lastBroadcast.stamp == stamp and GetTime() - lastBroadcast.t < 120 then return false end
    lastBroadcast = { stamp = stamp, t = GetTime() }
    local text = B.Encode()
    local pieces = {}
    while #text > 0 do
        local cut = #text <= 200 and #text or (text:sub(1, 200):match("^.*(),") or 200)
        pieces[#pieces + 1] = text:sub(1, cut)
        text = text:sub(cut + 1)
    end
    if #pieces == 0 then pieces[1] = "" end
    for i, part in ipairs(pieces) do
        ns.CommSend(("J\td\t%d\t%d\t%d\t%s"):format(stamp, i, #pieces, part), "GUILD")
    end
    return true
end

local inbox = {}
function B.OnMessage(msg, channel, sender)
    local me = ns.Key(ns.MyName())
    local who = ns.Key(sender)
    if not who or who == me then return end
    local mine = ns.db.bisUpdated or 0
    local kind = msg:sub(3, 3)
    if kind == "v" then
        local stamp = tonumber(msg:match("^J\tv\t(%d+)$") or "")
        if not stamp then return end
        if stamp > mine and ns.IsOfficer(sender) then
            if not lastAsked[who] or GetTime() - lastAsked[who] > 60 then
                lastAsked[who] = GetTime()
                ns.CommSend("J\tq", "WHISPER", ns.WhisperName(sender))
            end
        elseif stamp < mine and channel == "GUILD" and ns.AmOfficerReal() then
            if not lastTold[who] or GetTime() - lastTold[who] > 60 then
                lastTold[who] = GetTime()
                ns.CommSend("J\tv\t" .. mine, "WHISPER", ns.WhisperName(sender))
            end
        end
    elseif kind == "q" then
        if channel == "WHISPER" then B.Broadcast() end
    elseif kind == "d" then
        local stamp, i, n, part = msg:match("^J\td\t(%d+)\t(%d+)\t(%d+)\t(.*)$")
        stamp, i, n = tonumber(stamp), tonumber(i), tonumber(n)
        if not stamp or not i or not n or n > 400 or stamp <= mine or not ns.IsOfficer(sender) then return end
        local id = who .. "#" .. stamp
        local b = inbox[id] or { n = n, parts = {}, got = 0, t = GetTime() }
        inbox[id] = b
        if not b.parts[i] then b.parts[i] = part; b.got = b.got + 1 end
        if b.got == b.n then
            inbox[id] = nil
            ns.db.bis = B.Decode(table.concat(b.parts))
            ns.db.bisUpdated = stamp
            ns.db.bisFrom = ns.Clean(sender)
            if ns.RefreshBis then ns.RefreshBis() end
        end
        for k, v in pairs(inbox) do if GetTime() - v.t > 300 then inbox[k] = nil end end
    end
end

-- Item tooltips: one line with the specs the item is on the list for. A setting, off by default.
function B.TooltipLine(itemID)
    if not (ns.db and ns.db.bisTooltip) then return nil end
    if type(itemID) ~= "number" or (issecretvalue and issecretvalue(itemID)) then return nil end
    local text = B.Text(B.Keys(itemID))
    if text == "" then return nil end
    return "|cffffd100BiS:|r " .. text
end

do
    local function Add(tooltip, itemID)
        if not tooltip or not tooltip.AddLine then return end
        local ok, line = pcall(B.TooltipLine, itemID)
        local shown = false
        if ok and line then
            tooltip:AddLine(line, 1, 1, 1, true)
            shown = true
        end
        -- soft reserves of the list you imported (only you have that list)
        local ok2, sr = pcall(function()
            if type(itemID) ~= "number" or (issecretvalue and issecretvalue(itemID)) or not (ns.db and ns.SR) then return nil end
            local text = ns.SR.Text(itemID)
            return text ~= "" and text or nil
        end)
        if ok2 and sr then
            tooltip:AddLine("|cff40ff40Soft reserved:|r " .. sr, 1, 1, 1, true)
            shown = true
        end
        if shown and tooltip.Show then tooltip:Show() end
    end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tooltip, data)
            if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
            Add(tooltip, data and data.id)
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tooltip)
            local _, link = tooltip:GetItem()
            Add(tooltip, link and tonumber(link:match("item:(%d+)")))
        end)
    end
end
