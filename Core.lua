-- Core.lua: loot roll-outs with options you define (name, roll range, order,
-- and whether winning it costs a +1 from that option's own pool).
-- Whoever runs the loot (the master looter) needs it; raiders with it get a
-- roll popup, raiders without it type /roll.
local ADDON, ns = ...

ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
    or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or "dev"

ns.MAX_OPTIONS = 6

-- Options in priority order: the first one wins over the second, and so on.
-- Pass is always there and is not an option.
ns.DEFAULT_OPTIONS = {
    { id = "msneed", label = "MS Need", max = 100, plus = true },
    { id = "msgreed", label = "MS Greed", max = 99, plus = true },
    { id = "osneed", label = "OS Need", max = 98, plus = true },
    { id = "osgreed", label = "OS Greed", max = 97, plus = true },
}

local HISTORY_MAX = 1000

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100OKS Raid|r: " .. tostring(msg))
end
ns.Print = Print

local function IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) == true
end
ns.IsSecret = IsSecret

local function Changed()
    if ns.OnDataChanged then ns.OnDataChanged() end
end
ns.Changed = Changed

-- Every +1 counter remembers when it last changed (db.plusT[player key][option] = time),
-- so two raids running at once can merge their +1s instead of one copy replacing the other.
-- StampPlus compares the counters with what was last seen and stamps what changed.
local function PlusSnapshot()
    local cur = {}
    for name, e in pairs(ns.db.plusOnes) do
        local key = ns.Key(name)
        if key then
            cur[key] = cur[key] or {}
            for id, n in pairs(e) do cur[key][id] = n end
        end
    end
    return cur
end

function ns.StampPlus(now)
    local db = ns.db
    db.plusT, db.plusSeen = db.plusT or {}, db.plusSeen or {}
    local cur = PlusSnapshot()
    for key, e in pairs(cur) do
        local seen = db.plusSeen[key] or {}
        for id, n in pairs(e) do
            if (seen[id] or 0) ~= n then
                db.plusT[key] = db.plusT[key] or {}
                db.plusT[key][id] = now
            end
        end
    end
    for key, seen in pairs(db.plusSeen) do      -- counters that went back to 0
        for id, n in pairs(seen) do
            if n ~= 0 and not (cur[key] and cur[key][id]) then
                db.plusT[key] = db.plusT[key] or {}
                db.plusT[key][id] = now
            end
        end
    end
    db.plusSeen = cur
end

-- Counters or history changed: remember when, and tell the officers.
local function DataEdited()
    ns.db.updated = (GetServerTime and GetServerTime()) or time()
    ns.StampPlus(ns.db.updated)
    Changed()
    if ns.QueueOfficerPush then ns.QueueOfficerPush() end
end
ns.DataEdited = DataEdited

-- Loot options or officer ranks changed: shared with officers and raiders.
local function OptionsEdited(what)
    ns.db.optUpdated = (GetServerTime and GetServerTime()) or time()
    -- Every change gets its own History line saying exactly what changed.
    if ns.Log then ns.Log(what or "Loot options changed") else DataEdited() end
end
ns.OptionsEdited = OptionsEdited

---------------------------------------------------------------------------
-- Names. Forever has no realms: a character is "First Last". UnitName gives
-- the last name where the realm would be (or a server label). Chat, rolls and
-- the loot API may use "First", "First Last" or "First-Last".
---------------------------------------------------------------------------
local function Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
ns.Trim = Trim

local function RealmKey()
    local r = GetRealmName and GetRealmName() or ""
    if IsSecret(r) or type(r) ~= "string" then return "" end
    return (r:gsub("[%s%-]", "")):lower()
end

function ns.Clean(name)
    name = Trim((name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
    local before, after = name:match("^(.-)%-([^%-]+)$")
    if before and before ~= "" and (after:gsub("[%s%-]", "")):lower() == RealmKey() then
        name = before
    end
    return name
end

function ns.Key(name)
    if type(name) ~= "string" or IsSecret(name) then return nil end
    local k = ns.Clean(name):gsub("%-", " "):gsub("%s+", " ")
    if k == "" then return nil end
    return k:lower()
end

-- "First Last" becomes "First-Last": the spelling whispers want.
function ns.WhisperName(name)
    local first, last = ns.Clean(name):match("^(%S+)%s+(.+)$")
    if first then return first .. "-" .. last end
    return ns.Clean(name)
end

function ns.FullName(unit)
    local first, last = UnitName(unit)
    if first == nil or IsSecret(first) or first == "" then return nil end
    if last ~= nil and not IsSecret(last) and last ~= "" and not first:find(" ", 1, true)
        and (last:gsub("[%s%-]", "")):lower() ~= RealmKey() then
        return first .. " " .. last
    end
    return first
end

function ns.MyName() return ns.FullName("player") end

function ns.Roster()
    local list = {}
    local function add(unit)
        if not UnitExists(unit) then return end
        local name = ns.FullName(unit)
        if not name then return end
        local _, class = UnitClass(unit)
        list[#list + 1] = {
            unit = unit, name = name, key = ns.Key(name),
            first = (name:match("^(%S+)") or name):lower(), class = class,
        }
    end
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do add("raid" .. i) end
    else
        add("player")
        if IsInGroup() then
            for i = 1, GetNumSubgroupMembers() do add("party" .. i) end
        end
    end
    return list
end

-- A bare first name only matches when exactly one member has it.
function ns.FindMember(name, roster)
    local key = ns.Key(name)
    if not key then return nil end
    roster = roster or ns.Roster()
    for _, m in ipairs(roster) do
        if m.key == key then return m end
    end
    if not key:find(" ", 1, true) then
        local hit
        for _, m in ipairs(roster) do
            if m.first == key then
                if hit then return nil end
                hit = m
            end
        end
        return hit
    end
    return nil
end

-- Name lists (officers, trusted senders) hold "First Last" strings.
function ns.ListHas(list, name)
    local key = ns.Key(name)
    if not key then return false end
    for _, n in ipairs(list) do
        if ns.Key(n) == key then return true end
        -- A list entry without a last name matches any last name.
        local k = ns.Key(n)
        if k and not k:find(" ", 1, true) and key:match("^(%S+)") == k then return true end
    end
    return false
end

function ns.ListAdd(list, name)
    name = ns.Clean(name or "")
    if name == "" or ns.ListHas(list, name) then return false end
    list[#list + 1] = name
    return true
end

function ns.ListRemove(list, name)
    local key = ns.Key(name)
    for i = #list, 1, -1 do
        if ns.Key(list[i]) == key then table.remove(list, i) end
    end
end

---------------------------------------------------------------------------
-- Loot options.
---------------------------------------------------------------------------
-- A simple roll (BoE, quest items...): one option, /roll 100, no +1s.
ns.SIMPLE = { id = "roll", label = "Roll", max = 100, plus = false }

function ns.OptionById(id)
    if id == "roll" then return ns.SIMPLE, 1 end
    for i, o in ipairs(ns.db.options) do
        if o.id == id then return o, i end
    end
    return nil
end

function ns.OptionForRange(low, high)
    if low ~= 1 then return nil end
    if ns.session and ns.session.simple then
        if high == 100 then return ns.SIMPLE, 1 end
        return nil
    end
    if ns.session and ns.session.staged then
        -- one option at a time: every /roll 100 counts for the option being rolled now
        if high == 100 then return ns.db.options[ns.session.stage], 1 end
        return nil
    end
    for i, o in ipairs(ns.db.options) do
        if o.max == high then return o, i end
    end
    return nil
end

---------------------------------------------------------------------------
-- Loot officers: guild ranks up to db.officerRank (0 = Guild Master), plus
-- names added by hand. Officers edit and award; everyone else only reads.
---------------------------------------------------------------------------
local rankCache = {}
function ns.ScanGuild()
    wipe(rankCache)
    if not (IsInGuild and IsInGuild()) or not GetNumGuildMembers then return end
    for i = 1, GetNumGuildMembers() do
        local name, _, rankIndex = GetGuildRosterInfo(i)
        if name and not IsSecret(name) then
            local key = ns.Key(name)
            if key then rankCache[key] = rankIndex end
        end
    end
end

function ns.GuildRank(name)
    local key = ns.Key(name)
    if not key then return nil end
    if rankCache[key] then return rankCache[key] end
    -- First name only (rolls, chat): match when exactly one guild member has it.
    if not key:find(" ", 1, true) then
        local found
        for k, r in pairs(rankCache) do
            if k:match("^(%S+)") == key then
                if found then return nil end
                found = r
            end
        end
        return found
    end
    return nil
end

-- The unit that is master looter of your group right now, or nil.
function ns.MasterLooterUnit()
    local get = (C_PartyInfo and C_PartyInfo.GetLootMethod) or GetLootMethod
    if not get then return nil end
    local ok, method, partyID, raidID = pcall(get)
    if not ok or method == nil then return nil end
    local master = method == "master" or (Enum and Enum.LootMethod and method == Enum.LootMethod.Masterlooter)
    if not master then return nil end
    if raidID and raidID > 0 then return "raid" .. raidID end
    if partyID == 0 then return "player" end
    if partyID and partyID > 0 then return "party" .. partyID end
    return nil
end

function ns.IsMasterLooter(name)
    local unit = ns.MasterLooterUnit()
    if not unit or not UnitExists(unit) then return false end
    if not name then return UnitIsUnit(unit, "player") and true or false end
    local full = ns.FullName(unit)
    local key = ns.Key(name)
    if not full or not key then return false end
    local fk = ns.Key(full)
    return fk == key or (not key:find(" ", 1, true) and fk:match("^(%S+)") == key)
end

-- A guild rank counts as officer when it is within db.officerRank, or when the
-- guild lets that rank talk in officer chat (so real officers work with no setup).
function ns.RankIsOfficer(rankIndex)
    if not rankIndex then return false end
    if rankIndex <= (ns.db.officerRank or 0) then return true end
    local get = C_GuildInfo and C_GuildInfo.GuildControlGetRankFlags
    if get then
        local ok, flags = pcall(get, rankIndex + 1)
        if ok and type(flags) == "table" and flags[4] == true then return true end
    end
    return false
end

-- Officers, plus whoever is master looter of your group right now.
function ns.IsOfficer(name)
    if not name or IsSecret(name) then return false end
    if ns.IsMasterLooter(name) then return true end
    if ns.ListHas(ns.db.officers, name) then return true end
    local r = ns.GuildRank(name)
    return r ~= nil and ns.RankIsOfficer(r)
end

-- Not in a guild = your own copy, full access. In a guild: rank or name decides.
-- ns.viewAsMember (this session only, the "Member view" button): an officer looks
-- at the addon the way a raider has it. The Real functions ignore it, so the
-- data exchange with the other officers goes on as usual.
function ns.AmOfficerReal()
    if not (IsInGuild and IsInGuild()) then return true end
    if ns.IsMasterLooter() then return true end
    return ns.AmGuildOfficerReal()
end

function ns.AmOfficer()
    if ns.viewAsMember then return false end
    return ns.AmOfficerReal()
end

function ns.SetMemberView(on)
    on = on and ns.AmOfficerReal() and true or false
    if (ns.viewAsMember or false) == on then return end
    ns.viewAsMember = on or nil
    if ns.ApplyRollBind then ns.ApplyRollBind() end
    if ns.OnDataChanged then ns.OnDataChanged() end
end

-- The Guild Master and the guild's officer ranks: only they choose who the loot officers are.
function ns.AmRankOfficer()
    if not (IsInGuild and IsInGuild()) then return true end
    local _, _, rankIndex = GetGuildInfo("player")
    if ns.RankIsOfficer(rankIndex) then return true end
    if C_GuildInfo and C_GuildInfo.IsGuildOfficer then
        local ok, yes = pcall(C_GuildInfo.IsGuildOfficer)
        if ok and yes == true then return true end
    end
    return false
end

function ns.IsRankOfficer(name)
    if not name or IsSecret(name) then return false end
    local r = ns.GuildRank(name)
    return r ~= nil and ns.RankIsOfficer(r)
end

-- The Guild Master, the officers and the loot officers named in Options (not a
-- master looter who is none of these): they own the Options.
function ns.AmGuildOfficerReal()
    if ns.AmRankOfficer() then return true end
    return ns.ListHas(ns.db.officers, ns.MyName() or "")
end

function ns.AmGuildOfficer()
    if ns.viewAsMember then return false end
    return ns.AmGuildOfficerReal()
end

function ns.CanManageOfficers()
    return ns.AmRankOfficer() and true or false
end

local function OfficersEdited(what, name)
    ns.db.offUpdated = (GetServerTime and GetServerTime()) or time()
    ns.Log(what, name)
end

function ns.AddOfficer(name)
    if not ns.CanManageOfficers() then return false, "Only the Guild Master and the guild officers can add loot officers." end
    if not ns.ListAdd(ns.db.officers, name) then return false, "Type a name (First Last), or that name is already on the list." end
    OfficersEdited("Made loot officer", name)
    return true
end

function ns.RemoveOfficer(name)
    if not ns.CanManageOfficers() then return false, "Only the Guild Master and the guild officers can remove loot officers." end
    ns.ListRemove(ns.db.officers, name)
    OfficersEdited("No longer loot officer", name)
    return true
end

-- Kept for older callers: the same as ns.CanEdit.
function ns.AmMaster()
    return ns.CanEdit()
end

-- Who may change anything (+1s, awards, undo, loot options): the Guild Master
-- and the loot officers always, and whoever is the group's master looter, even
-- when that player is not an officer. Every change by hand is logged in History.
function ns.CanEdit()
    return ns.AmOfficer() and true or false
end

function ns.CanOptions()
    return ns.AmGuildOfficer() and true or false
end

function ns.WhyNoOptions()
    return "Only the Guild Master and the officers can change the loot options."
end

function ns.WhyNoEdit()
    return "Only loot officers and the master looter can change this."
end

function ns.RankName(i)
    local n = GuildControlGetRankName and GuildControlGetRankName(i + 1)
    if n and n ~= "" and not IsSecret(n) then return n end
    return i == 0 and "Guild Master" or ("Rank " .. i)
end

function ns.SetOfficerRank(n)
    if not ns.CanManageOfficers() then return false, "Only the Guild Master and the guild officers can change the officer rank." end
    n = tonumber(n)
    if not n or n < 0 or n > 9 or n ~= math.floor(n) then return false, "Rank: 0 (Guild Master) to 9." end
    local before = ns.db.officerRank or 0
    if before == n then return true end
    ns.db.officerRank = n
    OptionsEdited(("Officer rank: 0 to %d (was 0 to %d)"):format(n, before))
    return true
end

function ns.AddOption()
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    local opts = ns.db.options
    if #opts >= ns.MAX_OPTIONS then return nil, ("At most %d options."):format(ns.MAX_OPTIONS) end
    local used = {}
    for _, o in ipairs(opts) do used[o.max] = true end
    local max = 100
    while used[max] and max > 2 do max = max - 1 end
    ns.db.nextId = (ns.db.nextId or 0) + 1
    local o = { id = "opt" .. ns.db.nextId, label = "Option " .. (#opts + 1), max = max, plus = false }
    opts[#opts + 1] = o
    OptionsEdited(("Loot option added: %s (/roll %d)"):format(o.label, o.max))
    return o
end

function ns.RemoveOption(id)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    local opts = ns.db.options
    if #opts <= 1 then return false, "Keep at least one option." end
    local _, i = ns.OptionById(id)
    if not i then return false, "No such option." end
    local gone = table.remove(opts, i)
    OptionsEdited(("Loot option removed: %s (/roll %d)"):format(gone.label, gone.max))
    return true
end

function ns.MoveOption(id, delta)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    local opts = ns.db.options
    local _, i = ns.OptionById(id)
    local j = i and i + delta
    if not j or j < 1 or j > #opts then return false end
    opts[i], opts[j] = opts[j], opts[i]
    OptionsEdited(("Loot option %s moved %s (now place %d)"):format(opts[j].label, delta < 0 and "up" or "down", j))
    return true
end

function ns.SetOptionLabel(id, label)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    local o = ns.OptionById(id)
    if not o or type(label) ~= "string" then return false, "No such option." end
    label = Trim((label:gsub("[|\t:,;=~]", "")))
    if label == "" then return false, "The name can't be empty." end
    if #label > 16 then label = label:sub(1, 16) end
    local before = o.label
    if before == label then return true end
    o.label = label
    OptionsEdited(("Loot option renamed: %s is now %s"):format(before, label))
    return true
end

function ns.SetOptionMax(id, max)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    local o = ns.OptionById(id)
    max = tonumber(max)
    if not o then return false, "No such option." end
    if not max or max ~= math.floor(max) or max < 2 or max > 10000 then
        return false, "The roll must be a whole number from 2 to 10000."
    end
    for _, other in ipairs(ns.db.options) do
        if other ~= o and other.max == max then
            return false, ("%s already uses /roll %d."):format(other.label, max)
        end
    end
    local before = o.max
    if before == max then return true end
    o.max = max
    OptionsEdited(("Loot option %s: /roll %d (was %d)"):format(o.label, max, before))
    return true
end

function ns.SetOptionPlus(id, on)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    local o = ns.OptionById(id)
    if not o then return false end
    o.plus = on and true or false
    OptionsEdited(("Loot option %s: +1 pool %s"):format(o.label, o.plus and "on" or "off"))
    return true
end

function ns.ResetOptions()
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    ns.db.options = {}
    for i, o in ipairs(ns.DEFAULT_OPTIONS) do
        ns.db.options[i] = { id = o.id, label = o.label, max = o.max, plus = o.plus }
    end
    OptionsEdited("Loot options reset to the defaults")
end

---------------------------------------------------------------------------
-- Presets: named sets of the loot options and how a roll runs, for example
-- one for guild raids and one for pug raids. Kept on this account.
-- db.presets = { { name, options = {...}, hideRolls, addPlusOne, raidWarning, rollSeconds } }
-- db.preset = the name of the one picked last.
---------------------------------------------------------------------------
local PRESET_KEYS = { "hideRolls", "addPlusOne", "raidWarning", "rollSeconds", "staged" }

local function CopyOptions(list, noPlus)
    local out = {}
    for i, o in ipairs(list or {}) do
        out[i] = { id = o.id, label = o.label, max = o.max, plus = (not noPlus and o.plus) and true or false }
    end
    return out
end

local function PresetNow(name)
    local p = { name = name, options = CopyOptions(ns.db.options) }
    for _, k in ipairs(PRESET_KEYS) do p[k] = ns.db[k] end
    return p
end

function ns.Presets()
    local db = ns.db
    if type(db.presets) ~= "table" then
        -- The first time: "Guild" is what is set now, "Pug" is the same options with
        -- no +1s and nothing hidden.
        local pug = PresetNow("Pug")
        pug.options = CopyOptions(db.options, true)
        pug.hideRolls, pug.addPlusOne = false, false
        db.presets = { PresetNow("Guild"), pug }
        db.preset = "Guild"
    end
    return db.presets
end

function ns.PresetByName(name)
    if type(name) ~= "string" then return nil end
    for i, p in ipairs(ns.Presets()) do
        if p.name:lower() == name:lower() then return p, i end
    end
end

-- true when what is set now differs from the picked preset.
function ns.PresetChanged()
    local p = ns.PresetByName(ns.db.preset)
    if not p then return false end
    for _, k in ipairs(PRESET_KEYS) do
        if (p[k] or false) ~= (ns.db[k] or false) then return true end
    end
    local a, b = p.options, ns.db.options
    if #a ~= #b then return true end
    for i = 1, #a do
        if a[i].id ~= b[i].id or a[i].label ~= b[i].label or a[i].max ~= b[i].max
            or (a[i].plus and true or false) ~= (b[i].plus and true or false) then return true end
    end
    return false
end

-- Save what is set now under a name (a new preset, or over the one with that name).
function ns.PresetSave(name)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    name = Trim(((name or ns.db.preset or ""):gsub("[|\t]", "")))
    if name == "" then return false, "Give the preset a name." end
    if #name > 20 then name = name:sub(1, 20) end
    local old, i = ns.PresetByName(name)
    local list = ns.Presets()
    if old then
        list[i] = PresetNow(old.name)
        name = old.name
    else
        if #list >= 12 then return false, "At most 12 presets. Delete one first." end
        list[#list + 1] = PresetNow(name)
    end
    ns.db.preset = name
    if ns.RefreshMain then ns.RefreshMain() end
    return true, name
end

function ns.PresetApply(name)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    if ns.session then return false, "Wait until the open roll has closed." end
    local p = ns.PresetByName(name)
    if not p then return false, "No such preset." end
    ns.db.options = CopyOptions(p.options)
    for _, k in ipairs(PRESET_KEYS) do
        if p[k] ~= nil then ns.db[k] = p[k]
        elseif k == "staged" then ns.db[k] = false end    -- presets saved before 0.26.0
    end
    ns.db.preset = p.name
    OptionsEdited(("Loot preset picked: %s"):format(p.name))
    if ns.RefreshMain then ns.RefreshMain() end
    return true, p.name
end

function ns.PresetDelete(name)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    local p, i = ns.PresetByName(name)
    if not p then return false, "No such preset." end
    table.remove(ns.Presets(), i)
    if ns.db.preset == p.name then ns.db.preset = nil end
    if ns.RefreshMain then ns.RefreshMain() end
    return true, p.name
end

-- Label for an option id, also for options that were deleted later.
function ns.LabelFor(id)
    local o = ns.OptionById(id)
    if o then return o.label end
    return ns.db.labels[id] or id
end

---------------------------------------------------------------------------
-- +1 pools: one counter per option that has a pool, per player.
---------------------------------------------------------------------------
local function Entry(name, create)
    local key = ns.Key(name)
    if not key then return nil end
    for stored, e in pairs(ns.db.plusOnes) do
        if ns.Key(stored) == key then return e, stored end
    end
    if not create then return nil end
    local clean = ns.Clean(name)
    ns.db.plusOnes[clean] = {}
    return ns.db.plusOnes[clean], clean
end
ns.Entry = Entry

function ns.GetPlus(name, id)
    local e = Entry(name)
    return e and (e[id] or 0) or 0
end

function ns.AddPlus(name, id, delta)
    local e = Entry(name, true)
    if not e or not id then return 0 end
    local n = math.max(0, (e[id] or 0) + (delta or 1))
    e[id] = n > 0 and n or nil
    DataEdited()
    return n
end

-- A +1 changed by hand: allowed for whoever may edit, and written to the history.
function ns.AdjustPlus(name, id, delta)
    if not ns.CanEdit() then Print(ns.WhyNoEdit()); return nil end
    local before = ns.GetPlus(name, id)
    local n = ns.AddPlus(name, id, delta)
    if n ~= before then
        ns.Log(("%s %s (now %d)"):format(ns.LabelFor(id), delta and delta < 0 and "-1" or "+1", n), name)
    end
    return n
end

-- Take one player (an alt, someone who left) out of the +1 table. Syncs as zeros.
function ns.RemovePlayer(name)
    if not ns.CanEdit() then Print(ns.WhyNoEdit()); return false end
    local e, stored = Entry(name)
    if not e then return false end
    -- The log line keeps what they had, so the removal can be reverted from History.
    local ids, shown = {}, {}
    for id, n in pairs(e) do if n > 0 then ids[#ids + 1] = id .. ":" .. n end end
    table.sort(ids)
    for _, o in ipairs(ns.db.options) do
        if (e[o.id] or 0) > 0 then shown[#shown + 1] = o.label .. " " .. e[o.id] end
    end
    ns.db.plusOnes[stored] = nil
    local entry = ns.Log("Removed from the +1 table" .. (#shown > 0 and (" (" .. table.concat(shown, ", ") .. ")") or ""), stored)
    entry.had = table.concat(ids, ",")
    return true
end

-- Revert a removal: give the player back the +1s the log line remembers.
function ns.RestorePlayer(entry)
    if not ns.CanEdit() then Print(ns.WhyNoEdit()); return false end
    if not entry or entry.id ~= "log" or not entry.had or entry.had == "" then return false end
    if entry.had:find("=", 1, true) then return ns.RestoreTable(entry) end     -- a whole table
    if (entry.name or "") == "" then return false end
    local id = ns.TableById(entry.tb) and entry.tb or ns.db.activeTable
    local changed = ns.WithTable(id, function()
        local e = Entry(entry.name, true)
        if not e then return false end
        local ch = false
        for cid, n in entry.had:gmatch("([^,:]+):(%d+)") do
            n = tonumber(n)
            if (e[cid] or 0) < n then e[cid] = n; ch = true end
        end
        if ch then ns.StampPlus((GetServerTime and GetServerTime()) or time()) end
        return ch
    end)
    if not changed then return false end
    ns.Log("Put back in the +1 table", entry.name)
    return true
end

---------------------------------------------------------------------------
-- +1 tables. A guild can run several raids in a week, each with its own +1s:
-- db.tables = { { id, name }, ... }, db.tableData[id] = { plusOnes, plusT, plusSeen }.
-- db.plusOnes / plusT / plusSeen are always the table in use (db.curTable), which
-- is the table you picked (db.activeTable) except briefly inside ns.WithTable.
---------------------------------------------------------------------------
ns.MAX_TABLES = 8

local function StashTable()
    local db = ns.db
    db.tableData[db.curTable] = db.tableData[db.curTable] or {}
    local d = db.tableData[db.curTable]
    d.plusOnes, d.plusT, d.plusSeen = db.plusOnes, db.plusT, db.plusSeen
end

local function LoadTable(id)
    local db = ns.db
    db.tableData[id] = db.tableData[id] or {}
    local d = db.tableData[id]
    d.plusOnes, d.plusT, d.plusSeen = d.plusOnes or {}, d.plusT or {}, d.plusSeen or {}
    db.plusOnes, db.plusT, db.plusSeen = d.plusOnes, d.plusT, d.plusSeen
    db.curTable = id
end

function ns.TableById(id)
    if not id then return nil end
    for i, t in ipairs(ns.db.tables) do
        if t.id == id then return t, i end
    end
    return nil
end

function ns.TableName(id)
    local t = ns.TableById(id or ns.db.activeTable)
    return t and t.name or "?"
end

-- Run fn on another table's +1s, then come back to the table in use.
function ns.WithTable(id, fn, ...)
    local db = ns.db
    if not ns.TableById(id) then return nil end
    local prev = db.curTable
    if prev == id then return fn(...) end
    StashTable(); LoadTable(id)
    local ok, a, b = pcall(fn, ...)
    StashTable(); LoadTable(prev)
    if not ok then error(a, 0) end
    return a, b
end

-- Pick the table your window shows and your awards count in. The master looter's
-- pick is sent to the group, so everyone's window follows it.
function ns.SetActiveTable(id, quiet)
    local db = ns.db
    if not ns.TableById(id) then return false end
    if db.activeTable ~= id or db.curTable ~= id then
        StashTable(); LoadTable(id)
        db.activeTable = id
    end
    Changed()
    if ns.RefreshSR then ns.RefreshSR() end
    if not quiet and ns.SendTable then ns.SendTable() end
    return true
end

local function TableNameClean(name)
    name = Trim((tostring(name or ""):gsub("[|\t:,;=~%^]", "")))
    if #name > 32 then name = name:sub(1, 32) end
    return name
end

local function TablesEdited(what)
    ns.db.tablesUpdated = (GetServerTime and GetServerTime()) or time()
    ns.Log(what)
end

function ns.AddTable(name)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    name = TableNameClean(name)
    if name == "" then return false, "Type a name for the table." end
    if #ns.db.tables >= ns.MAX_TABLES then return false, ("At most %d tables."):format(ns.MAX_TABLES) end
    for _, t in ipairs(ns.db.tables) do
        if t.name:lower() == name:lower() then return false, "There is already a table with that name." end
    end
    local id = ("t%d%d"):format((GetServerTime and GetServerTime()) or time(), math.random(100, 999))
    ns.db.tables[#ns.db.tables + 1] = { id = id, name = name }
    ns.db.tableData[id] = { plusOnes = {}, plusT = {}, plusSeen = {} }
    TablesEdited("+1 table added: " .. name)
    return id
end

function ns.RenameTable(id, name)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    local t = ns.TableById(id)
    name = TableNameClean(name)
    if not t then return false, "No such table." end
    if name == "" then return false, "Type a name for the table." end
    for _, o in ipairs(ns.db.tables) do
        if o ~= t and o.name:lower() == name:lower() then return false, "There is already a table with that name." end
    end
    if t.name == name then return true end
    local before = t.name
    t.name = name
    TablesEdited(("+1 table renamed: %s is now %s"):format(before, name))
    return true
end

function ns.RemoveTable(id)
    if not ns.CanOptions() then return false, ns.WhyNoOptions() end
    local t, i = ns.TableById(id)
    if not t then return false, "No such table." end
    if id == "main" then return false, "The first table stays. You can rename or reset it." end
    -- its +1s go to the History first, so nothing is lost
    local snap = ns.WithTable(id, ns.EncodePlus)
    if ns.db.activeTable == id then ns.SetActiveTable("main", true) end
    table.remove(ns.db.tables, i)
    ns.db.tableData[id] = nil
    if ns.SR then ns.SR.Prune() end
    ns.db.tablesUpdated = (GetServerTime and GetServerTime()) or time()
    local entry = ns.Log("+1 table removed: " .. t.name)
    if snap and snap ~= "" then entry.had = snap end
    entry.tb = nil
    return true
end

-- A newer table list arrived from an officer.
function ns.ApplyTables(list, ts)
    local db = ns.db
    local hasMain = false
    for _, t in ipairs(list) do if t.id == "main" then hasMain = true end end
    if not hasMain or #list == 0 or #list > ns.MAX_TABLES then return false end
    local keep = {}
    for _, t in ipairs(list) do keep[t.id] = true end
    StashTable()
    db.tables = list
    for id in pairs(db.tableData) do
        if not keep[id] then db.tableData[id] = nil end
    end
    if not keep[db.activeTable] then db.activeTable = "main" end
    LoadTable(db.activeTable)
    if ns.SR then ns.SR.Prune() end
    db.tablesUpdated = ts
    return true
end

-- Weekly reset: the table in use goes back to 0 and its +1s move to the History,
-- where the line shows them and a right click puts them back.
function ns.ResetPlus()
    if not ns.CanEdit() then Print(ns.WhyNoEdit()); return false end
    local snap, n = ns.EncodePlus(), 0
    for _, e in pairs(ns.db.plusOnes) do if next(e) then n = n + 1 end end
    wipe(ns.db.plusOnes)
    local entry = ns.Log(("Table %s reset: the +1s of %d players moved to History"):format(ns.TableName(ns.db.curTable), n))
    if snap ~= "" then entry.had = snap end
    return true
end

function ns.RestoreTable(entry)
    if not ns.CanEdit() then Print(ns.WhyNoEdit()); return false end
    if not entry or entry.id ~= "log" or not entry.had or not entry.had:find("=", 1, true) then return false end
    local id = ns.TableById(entry.tb) and entry.tb or ns.db.activeTable
    local snap = ns.DecodePlus(entry.had)
    if not snap then return false end
    local changed = ns.WithTable(id, function()
        local ch = false
        for name, cats in pairs(snap) do
            local e = ns.Entry(name, true)
            if e then
                for cid, n in pairs(cats) do
                    if (e[cid] or 0) < n then e[cid] = n; ch = true end
                end
            end
        end
        if ch then ns.StampPlus((GetServerTime and GetServerTime()) or time()) end
        return ch
    end)
    if not changed then return false end
    ns.Log(("Table %s: +1s put back from History"):format(ns.TableName(id)))
    return true
end

-- Text form of the counters: "name=id:n,id:n;name=..."
function ns.EncodePlus()
    local parts = {}
    for name, e in pairs(ns.db.plusOnes) do
        local cats = {}
        for id, n in pairs(e) do
            if n > 0 then cats[#cats + 1] = id .. ":" .. n end
        end
        table.sort(cats)
        if #cats > 0 then parts[#parts + 1] = name .. "=" .. table.concat(cats, ",") end
    end
    table.sort(parts)
    return table.concat(parts, ";")
end

function ns.DecodePlus(text)
    local fresh = {}
    for part in (text or ""):gmatch("[^;]+") do
        local name, rest = part:match("^(.-)=(.+)$")
        if not name or Trim(name) == "" then return nil, "Broken entry: " .. part end
        local e = {}
        for id, v in rest:gmatch("([^,:]+):(%d+)") do e[id] = tonumber(v) end
        fresh[Trim(name)] = e
    end
    return fresh
end

-- "player key=option:time:count,...;..." with every counter that ever changed, zeros included.
local EPOCH = 1790000000
function ns.EncodePlusStamps()
    local db = ns.db
    local cur = {}
    for name, e in pairs(db.plusOnes) do
        local key = ns.Key(name)
        if key then cur[key] = { e = e, name = name } end
    end
    local parts = {}
    for key, stamps in pairs(db.plusT or {}) do
        local cats = {}
        for id, t in pairs(stamps) do
            local n = cur[key] and cur[key].e[id] or 0
            cats[#cats + 1] = ("%s:%d:%d"):format(id, math.max(0, t - EPOCH), n)
        end
        table.sort(cats)
        if #cats > 0 then parts[#parts + 1] = (cur[key] and cur[key].name or key) .. "=" .. table.concat(cats, ",") end
    end
    table.sort(parts)
    return table.concat(parts, ";")
end

-- Take every counter that changed later on the other copy.
-- Returns changed (we took something) and ahead (we hold something the sender lacks).
function ns.MergePlusStamps(text)
    local db = ns.db
    ns.StampPlus(db.updated or 0)       -- anything not stamped yet counts as our last change
    local changed, ahead, theirs = false, false, {}
    for part in (text or ""):gmatch("[^;]+") do
        local name, rest = part:match("^(.-)=(.+)$")
        local key = name and ns.Key(name)
        if key then
            theirs[key] = theirs[key] or {}
            for id, t, n in rest:gmatch("([^,:]+):(%d+):(%d+)") do
                t, n = tonumber(t) + EPOCH, tonumber(n)
                theirs[key][id] = t
                local mine = db.plusT[key] and db.plusT[key][id] or 0
                local have = ns.GetPlus(name, id)
                if t > mine or (t == mine and n > have) then
                    local e = ns.Entry(name, n > 0)
                    if e then e[id] = n > 0 and n or nil end
                    if e and next(e) == nil then local _, stored = ns.Entry(name); ns.db.plusOnes[stored] = nil end
                    db.plusT[key] = db.plusT[key] or {}
                    db.plusT[key][id] = t
                    if n ~= have then changed = true end
                elseif mine > t or have > n then
                    ahead = true
                end
            end
        end
    end
    for key, stamps in pairs(db.plusT) do
        for id in pairs(stamps) do
            if not (theirs[key] and theirs[key][id]) then ahead = true end
        end
    end
    db.plusSeen = PlusSnapshot()        -- what we took is not an edit of our own
    return changed, ahead
end

function ns.Export()
    return "OKSLOOT3;" .. ns.EncodePlus()
end

function ns.Import(text)
    if type(text) ~= "string" then return false, "Nothing to import." end
    text = Trim(text)
    if text:sub(1, 9) ~= "OKSLOOT3;" then return false, "This is not an OKS Raid export." end
    local fresh, err = ns.DecodePlus(text:sub(10))
    if not fresh then return false, err end
    local n = 0
    for _ in pairs(fresh) do n = n + 1 end
    if not ns.CanEdit() then return false, ns.WhyNoEdit() end
    ns.db.plusOnes = fresh
    ns.Log(("+1s replaced by an import (%d players)"):format(n))
    return true, n
end

---------------------------------------------------------------------------
-- History, grouped per raid night: the date plus the instance name.
---------------------------------------------------------------------------
function ns.CurrentRaidName()
    local name, kind = GetInstanceInfo()
    if name and not IsSecret(name) and kind and kind ~= "none" then return name end
    return "Outside"
end

-- Every change made by hand goes into the history as a log line, for everyone to see.
function ns.Log(text, name)
    local entry = {
        t = time(), zone = ns.CurrentRaidName(), link = text, name = name and ns.Clean(name) or "",
        id = "log", label = "Changed by hand", roll = 0, plus = 0, by = ns.MyName(),
        tb = ns.db.curTable,
    }
    ns.AddHistory(entry)
    DataEdited()
    return entry
end

function ns.AddHistory(e)
    local h = ns.db.history
    h[#h + 1] = e
    while #h > HISTORY_MAX do table.remove(h, 1) end
end

-- Raids, newest first: { key, date, zone, items = { entries, newest first } }
function ns.Raids()
    local byKey, list = {}, {}
    for i = #ns.db.history, 1, -1 do
        local e = ns.db.history[i]
        local day = date("%Y-%m-%d", e.t)
        local key = day .. " " .. (e.zone or "?")
        local r = byKey[key]
        if not r then
            r = { key = key, day = day, zone = e.zone or "?", t = e.t, items = {} }
            byKey[key] = r
            list[#list + 1] = r
        end
        r.items[#r.items + 1] = e
    end
    return list
end

-- History of one +1 table (nil or "all" = every table), newest first. Entries
-- from before tables existed, or of a table that was removed, count as Main.
function ns.HistoryOf(tableId)
    local out = {}
    for i = #ns.db.history, 1, -1 do
        local e = ns.db.history[i]
        local tb = ns.TableById(e.tb) and e.tb or "main"
        if not tableId or tableId == "all" or tb == tableId then out[#out + 1] = e end
    end
    return out
end

-- What the Post button of History sends: the awards (no log lines) of one table
-- since it was last reset, newest first; for "all", the newest raid day.
function ns.HistoryToPost(tableId)
    local items, list = ns.HistoryOf(tableId), {}
    if not tableId or tableId == "all" then
        local day
        for _, e in ipairs(items) do
            if e.id ~= "log" and e.id ~= "undo" then
                day = day or date("%Y-%m-%d", e.t)
                if date("%Y-%m-%d", e.t) ~= day then break end
                list[#list + 1] = e
            end
        end
        return list, ("Loot %s:"):format(day or "")
    end
    for _, e in ipairs(items) do
        -- a reset leaves a log line that holds what everyone had ("name=...")
        if e.id == "log" and e.had and e.had:find("=", 1, true) then break end
        if e.id ~= "log" and e.id ~= "undo" then list[#list + 1] = e end
    end
    return list, ("Loot, %s:"):format(ns.TableName(tableId))
end

---------------------------------------------------------------------------
-- Chat out. Only call these from a click: Forever may block chat that an
-- addon sends from a timer or an event.
---------------------------------------------------------------------------
local function SendChat(msg, channel, target)
    local f = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not f or not pcall(f, msg, channel, nil, target) then Print(msg) end
end

function ns.CanWarn()
    return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end

function ns.Say(msg, warn)
    if IsInRaid() then
        SendChat(msg, (warn and ns.db.raidWarning and ns.CanWarn()) and "RAID_WARNING" or "RAID")
    elseif IsInGroup() then
        SendChat(msg, "PARTY")
    else
        Print(msg)
    end
end

---------------------------------------------------------------------------
-- Roll-outs (master looter side).
---------------------------------------------------------------------------
local ROLL_PATTERN
function ns.RollPattern()
    if ROLL_PATTERN then return ROLL_PATTERN end
    local p = RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
    p = p:gsub("%%(%d)%$", "%%")   -- "%1$s" style becomes "%s"
    p = p:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    ROLL_PATTERN = "^" .. p .. "$"
    return ROLL_PATTERN
end

---------------------------------------------------------------------------
-- Soft reserves, imported from softres.it by whoever runs the loot. Kept on this
-- account, one list per +1 table (the list follows the table that is picked):
-- db.srBy[tableId] = { at = time, players = n, items = { [itemID] = { "Name", ... } } }
-- (a name twice = reserved twice). When a reserved item is rolled out, chat says
-- who reserved it and their rolls are listed above everyone else's.
---------------------------------------------------------------------------
local SR = {}
ns.SR = SR

local function SRTable()
    local db = ns.db
    if type(db.srBy) ~= "table" then db.srBy = {} end
    local id = ns.TableById(db.activeTable) and db.activeTable or "main"
    -- the single list of 0.27 to 0.29 goes to the table that is picked now
    if type(db.sr) == "table" then
        if type(db.sr.items) == "table" and next(db.sr.items) and not db.srBy[id] then db.srBy[id] = db.sr end
        db.sr = nil
    end
    return db.srBy, id
end

function SR.Store()
    local by, id = SRTable()
    if type(by[id]) ~= "table" or type(by[id].items) ~= "table" then by[id] = { items = {} } end
    return by[id]
end

-- Lists of tables that are gone.
function SR.Prune()
    local by = SRTable()
    for id in pairs(by) do
        if not ns.TableById(id) then by[id] = nil end
    end
end

-- One CSV line into fields; "quoted, fields" may hold commas.
local function SplitCSV(line)
    local out, pos, len = {}, 1, #line
    while pos <= len + 1 do
        if line:sub(pos, pos) == '"' then
            local buf, i = {}, pos + 1
            while i <= len do
                local c = line:sub(i, i)
                if c == '"' then
                    if line:sub(i + 1, i + 1) == '"' then buf[#buf + 1] = '"'; i = i + 2 else break end
                else
                    buf[#buf + 1] = c; i = i + 1
                end
            end
            out[#out + 1] = table.concat(buf)
            local comma = line:find(",", i, true)
            pos = comma and comma + 1 or len + 2
        else
            local comma = line:find(",", pos, true)
            out[#out + 1] = line:sub(pos, (comma or len + 1) - 1)
            pos = comma and comma + 1 or len + 2
        end
    end
    return out
end

local function AddReserve(items, seen, itemID, name)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 or type(name) ~= "string" then return end
    name = ns.Clean(name):gsub("[|\t]", "")
    if name == "" then return end
    items[itemID] = items[itemID] or {}
    table.insert(items[itemID], name)
    seen[name:lower()] = true
end

-- The CSV export: a heading line with at least ItemId and Name, then one line per reserve.
function SR.ParseCSV(text)
    local items, seen, col, names = {}, {}, nil, nil
    for line in text:gmatch("[^\r\n]+") do
        local f = SplitCSV(line)
        if not col then
            -- softres.it has used both "Item,ItemId,From,Name,..." and
            -- "Item Name,Item ID,From,Raider Name,...": take either.
            col = {}
            for i, h in ipairs(f) do
                h = h:gsub("^\239\187\191", ""):gsub("[%s_\"]", ""):lower()
                if h == "itemname" or h == "item" then col.item = col.item or i
                elseif h == "itemid" or h == "id" then col.itemid = col.itemid or i
                elseif h == "name" or h == "raidername" or h == "raider" or h == "player" or h == "playername" or h == "character" then col.name = col.name or i end
            end
            if not (col.itemid and col.name) then return nil, "The first line must be the heading of the softres.it CSV export (Item Name,Item ID,From,Raider Name,...)." end
        else
            AddReserve(items, seen, f[col.itemid], f[col.name])
            -- the item's name as the site wrote it, for the list in the window
            local id, label = tonumber(f[col.itemid]), col.item and f[col.item]
            if id and items[id] and type(label) == "string" and label ~= "" then
                names = names or {}
                names[id] = ns.Clean(label):gsub("[|\t]", "")
            end
        end
    end
    return items, seen, names
end

-- The Gargul export: base64 of zlib of JSON. Read with the game's own decoders.
function SR.ParseGargul(text)
    local U = C_EncodingUtil
    if not (U and U.DecodeBase64 and U.DecompressString and U.DeserializeJSON) then
        return nil, "This text is not CSV. Use the CSV export on softres.it."
    end
    local ok, data = pcall(U.DecodeBase64, (text:gsub("%s", "")))
    if ok and data then
        local method = Enum and Enum.CompressionMethod and Enum.CompressionMethod.Zlib
        ok, data = pcall(U.DecompressString, data, method)
    end
    if ok and data then ok, data = pcall(U.DeserializeJSON, data) end
    if not ok or type(data) ~= "table" or type(data.softreserves) ~= "table" then
        return nil, "Could not read this text. Copy the whole export from softres.it (the CSV export works best)."
    end
    local items, seen = {}, {}
    for _, e in pairs(data.softreserves) do
        if type(e) == "table" and type(e.items) == "table" then
            for _, it in pairs(e.items) do
                AddReserve(items, seen, type(it) == "table" and it.id or it, e.name)
            end
        end
    end
    return items, seen
end

-- Returns players, items; or nil, why.
function SR.Import(text)
    if not ns.CanEdit() then return nil, ns.WhyNoEdit() end
    if type(text) ~= "string" or text:gsub("%s", "") == "" then return nil, "Paste the export from softres.it first." end
    local items, seen, names
    if text:find(",", 1, true) then items, seen, names = SR.ParseCSV(text) else items, seen = SR.ParseGargul(text) end
    if not items then return nil, seen end
    local nItems, nPlayers = 0, 0
    for _ in pairs(items) do nItems = nItems + 1 end
    for _ in pairs(seen) do nPlayers = nPlayers + 1 end
    if nItems == 0 then return nil, "No reserves found in this text." end
    local by, id = SRTable()
    by[id] = { at = time(), players = nPlayers, items = items, names = names }
    Changed()
    return nPlayers, nItems
end

function SR.Clear()
    local by, id = SRTable()
    by[id] = nil
    Changed()
end

function SR.Count()
    local st = SR.Store()
    local n = 0
    for _ in pairs(st.items) do n = n + 1 end
    return st.players or 0, n, st.at
end

-- The whole list of the table in use, for the window:
-- { { id = itemID, name = "Item name", who = "Name, Name x2", n = reserves }, ... } sorted by item name.
function SR.List()
    local st = SR.Store()
    local out = {}
    for id, names in pairs(st.items) do
        local name = (st.names and st.names[id]) or (C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)) or ("Item " .. id)
        out[#out + 1] = { id = id, name = name, who = SR.Text(id), n = #names }
    end
    table.sort(out, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return out
end

-- Who reserved an item: { { name = "Name", n = times }, ... } in the order of the list.
function SR.For(itemID)
    local names = ns.db and SR.Store().items[tonumber(itemID) or 0]
    local out, at = {}, {}
    for _, name in ipairs(names or {}) do
        local k = name:lower()
        if at[k] then out[at[k]].n = out[at[k]].n + 1
        else out[#out + 1] = { name = name, n = 1 }; at[k] = #out end
    end
    return out
end

function SR.Text(itemID)
    local parts = {}
    for _, r in ipairs(SR.For(itemID)) do parts[#parts + 1] = r.name .. (r.n > 1 and (" x" .. r.n) or "") end
    return table.concat(parts, ", ")
end

-- [member key] = times reserved, for the roll being started.
function SR.Keys(itemID)
    local map, any = {}, false
    for _, r in ipairs(SR.For(itemID)) do
        local m = ns.FindMember(r.name)
        local key = m and m.key or ns.Key(r.name)
        if key then map[key] = (map[key] or 0) + r.n; any = true end
    end
    return any and map or nil
end

-- What one player reserved: { { id = itemID, n = times }, ... } sorted by item.
function SR.Of(name)
    local key = ns.Key(name)
    local out = {}
    if not key or not ns.db then return out end
    local m = ns.FindMember(name)
    for itemID, names in pairs(SR.Store().items) do
        local n = 0
        for _, who in ipairs(names) do
            local k = ns.Key(who)
            local wm = k ~= key and m and ns.FindMember(who)
            if k == key or (wm and wm.key == m.key) then n = n + 1 end
        end
        if n > 0 then out[#out + 1] = { id = itemID, n = n } end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-- "!sr" whispered to you, or typed in raid or party chat: the player gets a whisper
-- with what they reserved on your list. Only whoever runs the loot answers.
local SR_WORDS = { ["!sr"] = true, ["!softres"] = true, ["!reserve"] = true, ["!reserves"] = true }
local srAsked = {}
function SR.OnChat(msg, sender)
    if IsSecret(msg) or IsSecret(sender) or type(msg) ~= "string" or type(sender) ~= "string" then return false end
    if not SR_WORDS[Trim(msg):lower()] then return false end
    if not ns.db or not ns.CanEdit() then return false end
    local _, items = SR.Count()
    if items == 0 then return false end
    local key = ns.Key(sender)
    local now = (GetTime and GetTime()) or 0
    if not key or (srAsked[key] and now - srAsked[key] < 5) then return false end
    srAsked[key] = now
    local to = ns.WhisperName(sender)
    local mine = SR.Of(sender)
    if #mine == 0 then
        SendChat("OKS Raid: you have no soft reserve on my list.", "WHISPER", to)
        return true
    end
    local line = "OKS Raid: your soft reserves:"
    for i, r in ipairs(mine) do
        local link = (ns.ItemLink and ns.ItemLink(r.id)) or ("item " .. r.id)
        local part = " " .. link .. (r.n > 1 and (" x" .. r.n) or "") .. (i < #mine and "," or "")
        if #line + #part > 250 then
            SendChat(line, "WHISPER", to)
            line = "OKS Raid:"
        end
        line = line .. part
    end
    SendChat(line, "WHISPER", to)
    return true
end

do
    local f = CreateFrame("Frame")
    for _, ev in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" }) do
        pcall(f.RegisterEvent, f, ev)
    end
    f:SetScript("OnEvent", function(_, _, msg, sender) pcall(SR.OnChat, msg, sender) end)
end

-- The options a roll popup shows for the roll that is running.
function ns.SessionOptions()
    local s = ns.session
    if s and s.simple then return { ns.SIMPLE } end
    if s and s.tie then return { { id = "tie", label = "Roll", max = 100, plus = false } } end   -- tie reroll: one button
    if s and s.staged then
        local o = ns.db.options[s.stage]
        if o then return { { id = o.id, label = o.label, max = 100, plus = o.plus } } end
    end
    return ns.db.options
end

function ns.RollText()
    if ns.session and (ns.session.simple or ns.session.staged) then return "/roll 100" end
    -- the number first: that is what people without the addon have to type
    local parts = {}
    for _, o in ipairs(ns.db.options) do parts[#parts + 1] = ("/roll %d = %s"):format(o.max, o.label) end
    return table.concat(parts, "  |  ")
end

-- Reroll for one player (wrong button): their roll is removed, they get a whisper and the popup.
-- A closed roll reopens for 15 sec for that player only; other new rolls are ignored.
function ns.RemoveRoll(key)
    local s = ns.session
    if not s then return end
    -- Also for someone who passed or timed out: they get the popup again.
    local m = ns.FindMember(key)
    local name = (s.rolls[key] and s.rolls[key].name) or s.passed[key] or (m and m.name)
    if not name then return end
    s.rolls[key] = nil
    s.passed[key] = nil
    s.allIn = nil
    if ns.BoardRemove then ns.BoardRemove(name) end
    local secs = math.max(1, math.ceil(s.ends - GetTime()))
    if not s.open then
        s.open, s.only, secs = true, key, 15
        s.ends = GetTime() + secs
    end
    SendChat(("Roll again for %s: %s. %d sec."):format(s.link, ns.RollText(), secs), "WHISPER", ns.WhisperName(name))
    if ns.SendStart then ns.SendStart(s.link, secs, name) end
    if ns.SendNote then ns.SendNote("A", "", name) end
    Print(("%s can roll again (%d sec)."):format(name, secs))
    Changed()
end

-- Do I already own this item (worn, in my bags or in my bank)?
function ns.OwnsItem(itemID)
    itemID = tonumber(itemID)
    if not itemID or itemID == 0 then return false end
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not count then return false end
    local ok, n = pcall(count, itemID, true)
    return ok and type(n) == "number" and not IsSecret(n) and n > 0 or false
end

-- A player's addon said they already have the item being rolled.
function ns.OnOwn(sender)
    local s = ns.session
    local m = ns.FindMember(sender)
    if not s or not m then return end
    s.owns = s.owns or {}
    if s.owns[m.key] then return end
    s.owns[m.key] = m.name
    if ns.BoardOwn then ns.BoardOwn(m.name) end
    Changed()
end

-- simple: a plain Roll / Pass roll instead of the loot options.
function ns.StartRoll(link, simple)
    if not ns.CanEdit() then
        Print(ns.WhyNoEdit():gsub("change this", "roll out items"))
        return
    end
    if ns.session then
        Print("Finish the current roll first (award it, No winner, or close it with the x).")
        if ns.ShowRollWindow then ns.ShowRollWindow(true) end
        return
    end
    if type(link) ~= "string" or not link:find("|Hitem:", 1, true) then
        Print("Put the mouse on an item and press your roll-out key (set it in Options), or type /okl roll and shift+click the item.")
        return
    end
    local secs = ns.db.rollSeconds
    -- One option at a time (db.staged): the top option is rolled first with a countdown
    -- in chat, the next one when the master looter asks for it. Nothing is hidden then.
    local staged = (ns.db.staged and not simple) and true or nil
    ns.session = {
        link = link, itemID = tonumber(link:match("|Hitem:(%d+)")),
        ends = GetTime() + secs, open = true, rolls = {}, ignored = 0, passed = {},
        simple = simple and true or nil,
        staged = staged, stage = staged and 1 or nil,
        hidden = (ns.db.hideRolls and not staged) and true or nil,   -- nobody sees a roll before the roll closes
    }
    if ns.session.hidden then ns.HoldRolls(secs) end
    if ns.OwnsItem(ns.session.itemID) then ns.OnOwn(ns.MyName()) end
    ns.session.sr = SR.Keys(ns.session.itemID)
    if staged then
        ns.Say(("%s roll for %s: /roll 100. %d sec."):format(ns.db.options[1].label, link, secs), true)
        ns.StageTimers(secs)
    elseif simple or #ns.db.options < 2 then
        ns.Say(("Roll for %s: %s. No roll = pass. %d sec."):format(link, ns.RollText(), secs), true)
    else
        -- Two lines: the item first, then what to type for each option.
        ns.Say(("Roll for %s. %d sec, no roll = pass."):format(link, secs), true)
        ns.Say(ns.RollText())
    end
    if ns.session.sr then
        local twice = false
        for _, n in pairs(ns.session.sr) do if n > 1 then twice = true end end
        ns.Say(("Soft reserved by: %s. Their rolls go first.%s"):format(SR.Text(ns.session.itemID),
            twice and " x2 = roll twice, the higher roll counts." or ""))
    end
    if ns.SendStart then ns.SendStart(link, secs) end
    if ns.session.sr and ns.SendNote then ns.SendNote("R", SR.Text(ns.session.itemID)) end
    if ns.SendTable then ns.SendTable() end
    if ns.ShowRollWindow then ns.ShowRollWindow() end
end

-- Hidden rolls: the real /roll lines are kept out of chat while a roll is open and
-- printed, word for word, when it closes. Nobody can pick an option after seeing
-- what the others rolled, and everyone can still check the game's own lines.
ns.heldRolls = {}
function ns.RollsHidden()
    local s = ns.session
    return s and s.hidden and not s.revealed and true or false
end

function ns.ReleaseRolls()
    ns.holdUntil = nil
    local q = ns.heldRolls
    ns.heldRolls = {}
    if #q == 0 then return end
    Print("The rolls, as the game sent them:")
    for _, line in ipairs(q) do DEFAULT_CHAT_FRAME:AddMessage(line, 1, 1, 0) end
end

function ns.HoldRolls(secs)
    local untilT = GetTime() + (secs or 30) + 4
    ns.holdUntil = untilT
    -- never keep lines for ever if the end of the roll gets lost
    C_Timer.After((secs or 30) + 4.2, function()
        if ns.holdUntil == untilT and GetTime() >= untilT - 0.5 then ns.ReleaseRolls() end
    end)
end

-- A chat filter: true keeps the line out of the chat window. Your own roll stays.
function ns.RollFilter(_, _, msg)
    if not ns.holdUntil or GetTime() >= ns.holdUntil then return false end
    if IsSecret(msg) or type(msg) ~= "string" then return false end
    local who = msg:match(ns.RollPattern())
    if not who then return false end
    if ns.Key(who) == ns.Key(ns.MyName()) then return false end
    -- the filter runs once for every chat window that shows the line
    local last = ns.heldRolls[#ns.heldRolls]
    if not (last == msg and ns.heldAt == GetTime()) then
        ns.heldRolls[#ns.heldRolls + 1] = msg
        ns.heldAt = GetTime()
    end
    return true
end
do
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if add then pcall(add, "CHAT_MSG_SYSTEM", ns.RollFilter) end
end

-- One option at a time: the countdown in chat and the end of the stage. A new stage,
-- a stop or a cancel makes the old timers do nothing.
function ns.StageTimers(secs)
    local s = ns.session
    if not s or not s.staged then return end
    local token = {}
    s.token = token
    local function live() return ns.session == s and s.open and s.token == token end
    for n = 1, math.min(5, math.floor(secs / 2)) do
        C_Timer.After(secs - n, function() if live() then ns.Say(tostring(n)) end end)
    end
    C_Timer.After(secs, function() if live() then ns.StopRoll() end end)
end

-- The option that "Next" would roll, when there is one and the current stage is closed.
function ns.NextStageOption()
    local s = ns.session
    if not s or not s.staged or s.open then return nil end
    return ns.db.options[s.stage + 1]
end

function ns.NextStage()
    local o = ns.NextStageOption()
    if not o then return false end
    if not ns.CanEdit() then return false end
    local s = ns.session
    local secs = ns.db.rollSeconds
    s.stage = s.stage + 1
    s.open, s.only, s.allIn = true, nil, nil
    s.ends = GetTime() + secs
    ns.Say(("%s roll for %s: /roll 100. %d sec."):format(o.label, s.link, secs), true)
    if ns.SendStart then ns.SendStart(s.link, secs) end
    ns.StageTimers(secs)
    Changed()
    return true
end

function ns.StopRoll()
    local s = ns.session
    if s and s.open then
        local wasOnly = s.only
        s.open, s.only, s.tie = false, nil, nil
        if s.staged and not wasOnly then
            s.token = nil
            local o = ns.db.options[s.stage]
            local best
            for _, r in pairs(s.rolls) do
                if o and r.id == o.id and not r.late then
                    local rs, bs = s.sr and s.sr[r.key] and true or false, best and s.sr and s.sr[best.key] and true or false
                    if not best or (rs and not bs) or (rs == bs and r.roll > best.roll) then best = r end
                end
            end
            ns.Say(("%s rolls closed. %s"):format(o and o.label or "The", best
                and ("Highest: %s (%d)."):format(best.name, best.roll) or "Nobody rolled."))
        end
        if s.hidden and not s.revealed then
            if ns.RevealBoard then ns.RevealBoard() end
            s.revealed = true
        end
        ns.ReleaseRolls()
        if ns.SendClosed then ns.SendClosed() end
        Changed()
    end
end

-- Everyone online has rolled or passed: no need to wait for the timer.
function ns.CheckAllAnswered()
    local s = ns.session
    if not s or not s.open or s.only or s.tie then return end
    if s.staged then return end    -- the countdown decides, not everyone rolls in every stage
    if s.sr then    -- someone with two reserves on this item still has a roll left
        for key, n in pairs(s.sr) do
            local r = s.rolls[key]
            if r and (r.n or 1) < n then return end
        end
    end
    for _, m in ipairs(ns.Roster()) do
        local online = not UnitIsConnected or UnitIsConnected(m.unit) ~= false
        if online and not s.rolls[m.key] and not s.passed[m.key] then return end
    end
    s.allIn = true
    ns.StopRoll()
end

function ns.CancelRoll()
    if ns.session then
        ns.session = nil
        ns.ReleaseRolls()
        if ns.SendEnd then ns.SendEnd() end
        Changed()
    end
end

-- A player who reserved the item more than once still has rolls left: their popup
-- opens again for the next one.
function ns.MoreRolls(m)
    local s = ns.session
    if not s or not s.open or s.tie or s.only or not s.sr or not m then return false end
    local r = s.rolls[m.key]
    if not r or (r.n or 1) >= (s.sr[m.key] or 1) then return false end
    local secs = math.max(1, math.ceil(s.ends - GetTime()))
    if ns.SendStart and ns.Key(m.name) ~= ns.Key(ns.MyName()) then
        ns.SendStart(s.link, secs, m.name)
        if ns.SendNote then ns.SendNote("2", ((r.n or 1) + 1) .. "/" .. s.sr[m.key], m.name) end
    end
    return true
end

function ns.OnSystemMessage(msg)
    local s = ns.session
    if not s then return nil end
    -- One option at a time: a roll after the countdown is still listed, marked late.
    local late = false
    if not s.open then
        if s.staged then late = true else return nil end
    end
    if IsSecret(msg) then
        if not s.warnedSecret then
            s.warnedSecret = true
            Print("Rolls are hidden from addons here. Read them in chat and award by hand.")
        end
        return nil
    end
    if type(msg) ~= "string" then return nil end
    local who, roll, low, high = msg:match(ns.RollPattern())
    if not who then return nil end
    roll, low, high = tonumber(roll), tonumber(low), tonumber(high)
    local m = ns.FindMember(who)
    local opt
    if s.tie and not late then
        -- Tie reroll: only the tied players, on /roll 100 (their old range counts too).
        -- The roll stays in the option they had.
        local id = m and s.tie[m.key]
        if not id then return nil end
        opt = ns.OptionById(id)
        if opt and (low ~= 1 or (high ~= 100 and high ~= opt.max)) then opt = nil end
    else
        opt = ns.OptionForRange(low, high)
    end
    if not opt then
        s.ignored = s.ignored + 1
        Changed()
        return nil
    end
    if not m then return nil end
    if s.only and m.key ~= s.only then return nil end   -- reroll for one player only
    if s.rolls[m.key] then
        local old = s.rolls[m.key]
        local allowed = (s.sr and not s.tie and not late and s.sr[m.key]) or 1
        if (old.n or 1) < allowed then
            -- Reserved more than once: one roll per reserve, the highest counts.
            old.n = (old.n or 1) + 1
            old.all = old.all or { old.roll }
            old.all[#old.all + 1] = roll
            if roll > old.roll then
                old.roll = roll
                if ns.BoardRoll then
                    local o, idx = ns.OptionById(old.id)
                    if s.staged then idx = 1 end
                    ns.BoardRoll(m.name, idx, roll, o and o.plus and ns.GetPlus(m.name, old.id) or nil)
                end
            end
            ns.MoreRolls(m)
            ns.CheckAllAnswered()
            Changed()
            return old
        end
        if not late then old.rerolled = true end   -- the first roll stands
        Changed()
        return nil
    end
    s.passed[m.key] = nil
    local r = { name = m.name, key = m.key, class = m.class, id = opt.id, roll = roll, late = late or nil }
    s.rolls[m.key] = r
    if late then Changed(); return r end
    if ns.BoardRoll then
        local o, idx = ns.OptionById(opt.id)
        if s.staged then idx = 1 end    -- the popup shows only the option being rolled
        ns.BoardRoll(m.name, idx, roll, o and o.plus and ns.GetPlus(m.name, opt.id) or nil)
    end
    if s.only then s.open, s.only = false, nil end   -- their reroll is in: close again
    if s.tie then
        local all = true
        for key in pairs(s.tie) do if not s.rolls[key] and not s.passed[key] then all = false end end
        if all then ns.StopRoll() end
    else
        ns.MoreRolls(m)
        ns.CheckAllAnswered()
    end
    Changed()
    return r
end

function ns.OnPass(sender)
    local s = ns.session
    local m = ns.FindMember(sender)
    if not s or not m or s.rolls[m.key] then return end
    s.passed[m.key] = m.name
    if ns.BoardRoll then ns.BoardRoll(m.name, 0) end
    ns.CheckAllAnswered()
    Changed()
end

-- Rolls sorted: option order, then fewer +1s in that option's pool, then the roll.
function ns.SortedRolls()
    local list = {}
    local s = ns.session
    if not s then return list end
    for _, r in pairs(s.rolls) do
        local o, idx = ns.OptionById(r.id)
        r.order = idx or 99
        r.hasPool = o and o.plus or false
        r.plus = r.hasPool and ns.GetPlus(r.name, r.id) or 0
        r.sr = s.sr and s.sr[r.key] or nil
        list[#list + 1] = r
    end
    table.sort(list, function(a, b)
        if (a.sr and true or false) ~= (b.sr and true or false) then return a.sr ~= nil end   -- soft reserves first
        if a.order ~= b.order then return a.order < b.order end
        if (a.late or false) ~= (b.late or false) then return not a.late end   -- late rolls under the counted ones
        if a.plus ~= b.plus then return a.plus < b.plus end
        if a.roll ~= b.roll then return a.roll > b.roll end
        return a.name < b.name
    end)
    for _, r in ipairs(list) do r.tie = nil end
    local top, second = list[1], list[2]
    if top and second and top.order == second.order and top.plus == second.plus and top.roll == second.roll
        and (top.late or false) == (second.late or false) and (top.sr and true or false) == (second.sr and true or false) then
        for _, r in ipairs(list) do
            if r.order == top.order and r.plus == top.plus and r.roll == top.roll
                and (r.late or false) == (top.late or false) and (r.sr and true or false) == (top.sr and true or false) then r.tie = true end
        end
    end
    return list
end

function ns.RerollTie()
    local s = ns.session
    if not s then return end
    local names, tied = {}, {}
    for _, r in ipairs(ns.SortedRolls()) do
        if r.tie then
            names[#names + 1] = r.name
            tied[r.key] = r.id
        end
    end
    if #names < 2 then return end
    for key in pairs(tied) do
        if ns.BoardRemove then ns.BoardRemove(s.rolls[key].name) end
        s.rolls[key] = nil
    end
    -- Only the tied players roll, all on /roll 100, and each gets a popup with one Roll
    -- button. Their new roll stays in the option they had.
    local secs = math.min(ns.db.rollSeconds, 20)
    s.tie = tied
    s.open, s.only, s.allIn = true, nil, nil
    s.ends = GetTime() + secs
    ns.Say(("Tie for %s between %s. Roll again: /roll 100. %d sec."):format(s.link, table.concat(names, ", "), secs), true)
    if ns.SendStart then
        for _, name in ipairs(names) do
            ns.SendStart(s.link, secs, name)
            local others = {}
            for _, other in ipairs(names) do if other ~= name then others[#others + 1] = other end end
            if ns.SendNote then ns.SendNote("T", table.concat(others, ", "), name) end
        end
    end
    if s.staged then ns.StageTimers(secs) end
    Changed()
end

-- check: only say whether it could be given (loot window open, item there, player eligible).
function ns.GiveFromCorpse(link, name, check)
    if not GetNumLootItems or not GiveMasterLoot or not GetMasterLootCandidate then return false end
    local itemID = tonumber(link:match("|Hitem:(%d+)"))
    local key = ns.Key(name)
    local first = key and key:match("^(%S+)")
    for slot = 1, GetNumLootItems() do
        local l = GetLootSlotLink(slot)
        if l and (l == link or tonumber(l:match("|Hitem:(%d+)") or "") == itemID) then
            for i = 1, 40 do
                local cand = GetMasterLootCandidate(slot, i)
                if cand and not IsSecret(cand) then
                    local ck = ns.Key(cand)
                    if ck == key or (ck and not ck:find(" ", 1, true) and ck == first) then
                        if not check then GiveMasterLoot(slot, i) end
                        return true
                    end
                end
            end
            return false
        end
    end
    return false
end

-- Auto loot: as master looter, items up to a chosen quality go straight to one
-- player (db.autoLootTo, empty = me) when the boss loot opens. The rest is rolled.
local QUALITY_TEXT = { [2] = "Green", [3] = "Blue", [4] = "Epic" }
function ns.AutoLootQualityText() return QUALITY_TEXT[ns.db.autoLootMax or 3] or "Blue" end
function ns.NextAutoLootQuality()
    local q = (ns.db.autoLootMax or 3) + 1
    if q > 4 then q = 2 end
    ns.db.autoLootMax = q
end

-- Bind on equip? From the item data, or else from the loot slot's tooltip text.
local function IsBoE(slot, link)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if getInfo then
        local ok, bind = pcall(function() return (select(14, getInfo(link))) end)
        if ok and type(bind) == "number" then return bind == 2 end
    end
    if C_TooltipInfo and C_TooltipInfo.GetLootItem and ITEM_BIND_ON_EQUIP then
        local ok, data = pcall(C_TooltipInfo.GetLootItem, slot)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, line in ipairs(data.lines) do
                local t = line.leftText
                if type(t) == "string" and not IsSecret(t) and t == ITEM_BIND_ON_EQUIP then return true end
            end
        end
    end
    return false
end
ns.IsBoE = IsBoE

function ns.AutoLoot()
    if not ns.db.autoLoot or not GetNumLootItems or not GetLootSlotInfo or not GiveMasterLoot or not GetMasterLootCandidate then return end
    if not ns.IsMasterLooter() then return end
    local target = ns.Clean(ns.db.autoLootTo or "")
    if target == "" then target = ns.MyName() end
    local key = ns.Key(target)
    if not key then return end
    local first = key:match("^(%S+)")
    local max = ns.db.autoLootMax or 3
    local given, missed = {}, false
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        local _, _, _, _, quality, _, isQuest = GetLootSlotInfo(slot)
        local rolling = ns.session and link and ns.session.itemID == tonumber(link:match("|Hitem:(%d+)") or "")
        local isItem = type(link) == "string" and not IsSecret(link) and link:find("|Hitem:", 1, true)
        local want = isItem and not isQuest and not rolling
            and ((type(quality) == "number" and quality >= 2 and quality <= max) or (ns.db.autoLootBoE and IsBoE(slot, link)))
        if want then
            local hit
            for i = 1, 40 do
                local cand = GetMasterLootCandidate(slot, i)
                if cand and not IsSecret(cand) then
                    local ck = ns.Key(cand)
                    if ck == key or (ck and not ck:find(" ", 1, true) and ck == first) then hit = i; break end
                end
            end
            if hit then
                GiveMasterLoot(slot, hit)
                given[#given + 1] = link
            else
                missed = true
            end
        end
    end
    if #given > 0 then
        local shown = {}
        for i = 1, math.min(#given, 4) do shown[i] = given[i] end
        local text = "Auto loot: " .. table.concat(shown, " ") .. (#given > 4 and (" and %d more"):format(#given - 4) or "")
        Print(("%s to %s"):format(text, target))
        ns.Log(text, target)
    elseif missed then
        Print(("Auto loot: %s cannot receive these items (not in the raid, not in range, or not eligible)."):format(target))
    end
end

-- Who passed and who said nothing, as sorted name lists (full names).
function ns.PassInfo(s)
    s = s or ns.session
    local passed, silent = {}, {}
    if not s then return passed, silent end
    for _, name in pairs(s.passed) do passed[#passed + 1] = name end
    for _, m in ipairs(ns.Roster()) do
        if not s.rolls[m.key] and not s.passed[m.key] then silent[#silent + 1] = m.name end
    end
    table.sort(passed); table.sort(silent)
    return passed, silent
end

-- End the roll with nobody winning: "pass" = all passed, "de" = given to the disenchanter.
function ns.NoWinner(kind)
    local s = ns.session
    if not s then return end
    local passed, silent = ns.PassInfo(s)
    local name, label, given = "", "All passed", true
    if kind == "de" then
        name = ns.Clean(ns.db.disenchanter or "")
        if name == "" then Print("Set a disenchanter in Options first."); return end
        label = "Disenchanted"
        given = ns.GiveFromCorpse(s.link, name)
    end
    local entry = {
        t = time(), zone = ns.CurrentRaidName(), link = s.link, name = name,
        id = kind, label = label, roll = 0, plus = 0, by = ns.MyName(),
        passed = table.concat(passed, ","), silent = table.concat(silent, ","),
    }
    ns.AddHistory(entry)
    if kind == "de" then
        ns.Say(("%s: nobody wanted it, %s will disenchant it."):format(s.link, name))
        if not given then Print(("Trade %s to %s."):format(s.link, name)) end
    else
        ns.Say(("%s: everyone passed."):format(s.link))
    end
    ns.session = nil
    if ns.BoardWinner then ns.BoardWinner(name, kind == "de" and "de" or 0) end
    if ns.SendEnd then ns.SendEnd() end
    if ns.QueueAwardPush then ns.QueueAwardPush(entry) end
    DataEdited()
end

function ns.Award(name, id, addPlusOne, roll)
    local s = ns.session
    if not s then return end
    local passed, silent = ns.PassInfo(s)
    local o = ns.OptionById(id)
    local label = o and o.label or id
    ns.db.labels[id] = label
    addPlusOne = (addPlusOne and o and o.plus) and true or false
    local plus = 0
    if addPlusOne then
        local e = Entry(name, true)
        plus = (e[id] or 0) + 1
        e[id] = plus
    end
    local given = ns.GiveFromCorpse(s.link, name)
    local entry = {
        t = time(), zone = ns.CurrentRaidName(), link = s.link, name = ns.Clean(name),
        id = id, label = label, roll = roll, plus = addPlusOne and 1 or 0, by = ns.MyName(),
        passed = table.concat(passed, ","), silent = table.concat(silent, ","),
        tb = ns.db.curTable,
    }
    ns.AddHistory(entry)
    local msg = ("%s goes to %s (%s"):format(s.link, name, label)
    if addPlusOne then msg = msg .. (", %s +1s: %d"):format(label, plus) end
    ns.Say(msg .. ")")
    if not given then Print(("Trade %s to %s."):format(s.link, name)) end
    ns.session = nil
    if ns.BoardWinner then ns.BoardWinner(name, select(2, ns.OptionById(id)) or 0) end
    if ns.SendEnd then ns.SendEnd() end
    if ns.QueueAwardPush then ns.QueueAwardPush(entry) end
    DataEdited()
end

-- Undo an award from the history: remove it and give back the +1.
function ns.UndoAward(entry)
    if not ns.CanEdit() then Print(ns.WhyNoEdit()); return false end
    if entry.id == "log" or entry.id == "undo" then return false end
    for i = #ns.db.history, 1, -1 do
        if ns.db.history[i] == entry then
            table.remove(ns.db.history, i)
            -- The undo stays in the history, and tells other copies to drop the award.
            ns.AddHistory({
                t = time(), zone = entry.zone, link = entry.link, name = entry.name, id = "undo",
                label = "Undone (" .. (entry.label or "?") .. ")", roll = 0, plus = 0, by = ns.MyName(), ref = entry.t,
            })
            if entry.plus == 1 then
                -- the +1 comes off the table the award counted in
                ns.WithTable(ns.TableById(entry.tb) and entry.tb or ns.db.curTable, function()
                    local e = Entry(entry.name)
                    if e and e[entry.id] then
                        e[entry.id] = e[entry.id] > 1 and e[entry.id] - 1 or nil
                        ns.StampPlus((GetServerTime and GetServerTime()) or time())
                    end
                end)
            end
            DataEdited()
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Saved data, events, slash commands.
---------------------------------------------------------------------------
local function LoadDB()
    OKSLootDB = OKSLootDB or {}
    local db = OKSLootDB
    -- The look is chosen before any window is built: "auto" = the game's look,
    -- or the flat one when EllesmereUI is loaded.
    if db.look ~= "wow" and db.look ~= "flat" then db.look = "auto" end
    if ns.Style and ns.Style.Apply then ns.Style.Apply(db.look) end
    -- 0.1.0 and 0.2.0 kept other shapes; start clean but keep nothing broken.
    if not db.options then
        db.plusOnes, db.history, db.cats, db.modifier, db.pos = nil, nil, nil, nil, nil
    end
    if type(db.options) ~= "table" or #db.options == 0 then
        db.options = {}
        for i, o in ipairs(ns.DEFAULT_OPTIONS) do
            db.options[i] = { id = o.id, label = o.label, max = o.max, plus = o.plus }
        end
    end
    db.plusOnes = db.plusOnes or {}
    db.history = db.history or {}
    db.labels = db.labels or {}
    db.officers = db.officers or {}
    db.trusted = db.trusted or {}
    db.pos = db.pos or {}
    db.updated = db.updated or 0
    db.optUpdated = db.optUpdated or 0
    -- 0.5.1: only the Guild Master is an officer by default (rank 1 is often a big rank).
    if db.officerRank == nil or not db.rankFix then db.officerRank = 0 end
    db.rankFix = true
    if db.minimap == nil then db.minimap = true end
    if db.rollSeconds == nil then db.rollSeconds = 30 end
    if db.hideRolls == nil then db.hideRolls = true end
    if db.staged == nil then db.staged = false end
    if db.raidWarning == nil then db.raidWarning = true end
    if db.addPlusOne == nil then db.addPlusOne = true end
    if db.popup == nil then db.popup = true end
    if db.board == nil then db.board = true end
    db.version = ns.version
    ns.db = db
    if not db.plusT then ns.StampPlus(db.updated) end
    -- +1 tables (0.10.0): what was the one table becomes "Main".
    if type(db.tables) ~= "table" or #db.tables == 0 then db.tables = { { id = "main", name = "Main" } } end
    db.tableData = db.tableData or {}
    db.tablesUpdated = db.tablesUpdated or 0
    if not ns.TableById(db.activeTable) then db.activeTable = db.tables[1].id end
    db.curTable = db.activeTable
    db.plusSeen = db.plusSeen or {}
    StashTable()        -- the saved top level always is the table that was in use
end

local f = CreateFrame("Frame")
ns.eventFrame = f
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("CHAT_MSG_SYSTEM")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
f:RegisterEvent("PLAYER_GUILD_UPDATE")
f:RegisterEvent("PARTY_LOOT_METHOD_CHANGED")
for _, ev in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do pcall(f.RegisterEvent, f, ev) end
for _, ev in ipairs({ "LOOT_OPENED", "LOOT_CLOSED", "LOOT_SLOT_CLEARED" }) do pcall(f.RegisterEvent, f, ev) end
f:SetScript("OnEvent", function(_, event, a1, ...)
    if event == "ADDON_LOADED" and a1 == ADDON then
        LoadDB()
        if ns.InitComm then ns.InitComm() end
        if ns.Market and ns.Market.BuyInit then ns.Market.BuyInit() end
    elseif event == "PLAYER_LOGIN" then
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
        if ns.BuildMinimap then ns.BuildMinimap() end
        -- Raiders ask the officers for the latest data once per login.
        C_Timer.After(20, function()
            if ns.RequestSync and IsInGuild and IsInGuild() then ns.RequestSync(true) end
        end)
        C_Timer.After(28, function() if ns.Bis then ns.Bis.Announce() end end)
    elseif (event == "LOOT_OPENED" or event == "LOOT_CLOSED" or event == "LOOT_SLOT_CLEARED") and ns.db then
        if event == "LOOT_OPENED" then ns.AutoLoot() end
        if ns.session then Changed() end      -- the Award button shows whether it can hand the item over
    elseif (event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD") and ns.db then
        if event ~= "PLAYER_REGEN_ENABLED" or ns.bindDirty then ns.ApplyRollBind() end
    elseif event == "PARTY_LOOT_METHOD_CHANGED" and ns.db then
        ns.ApplyRollBind()
        -- Just became the master looter: fetch the newest +1s and history first,
        -- so a fresh copy does not start from zero.
        local ml = ns.IsMasterLooter() and true or false
        if ml and not ns.wasMaster and ns.RequestSync and IsInGuild and IsInGuild() then
            ns.RequestSync(true)
            if (ns.db.updated or 0) == 0 then
                Print("You are the master looter and have no loot data yet. Asking the officers for the +1s and history; wait for it before the first roll.")
            end
        end
        if ml and not ns.wasMaster and ns.SendTable then ns.SendTable() end
        ns.wasMaster = ml
        Changed()
    elseif (event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE") and ns.db then
        ns.ScanGuild()
        Changed()
    elseif event == "CHAT_MSG_SYSTEM" and ns.db then
        ns.OnSystemMessage(a1)
    elseif event == "CHAT_MSG_ADDON" and ns.db and ns.OnAddonMessage then
        ns.OnAddonMessage(a1, ...)
    end
end)

-- The roll-out hotkey is a key of your own (db.rollBind, such as "F9" or
-- "SHIFT-G"): put the mouse on an item and press it. Holding a key while
-- clicking an item was removed in 0.22.0.

-- The hotkey is the master looter's: in a group with a master looter nobody else
-- rolls items out with a click. With no master looter set, officers still can.
function ns.MayUseRollKey()
    if ns.MasterLooterUnit() then return ns.IsMasterLooter() end
    return ns.CanEdit()
end

-- A free key (db.rollBind, like "F6" or "SHIFT-G"): hover an item and press it.
-- It is a real key binding, so it is only taken while you may roll items out (not
-- while someone else is the master looter), and it cannot be changed in combat.
function ns.RollHovered(simple)
    local link
    if GameTooltip and GameTooltip:IsShown() then
        if TooltipUtil and TooltipUtil.GetDisplayedItem then
            local ok, _, l = pcall(TooltipUtil.GetDisplayedItem, GameTooltip)
            if ok then link = l end
        elseif GameTooltip.GetItem then
            local _, l = GameTooltip:GetItem()
            link = l
        end
    end
    if type(link) == "string" and not IsSecret(link) and link:find("|Hitem:", 1, true) then
        ns.StartRoll(link, simple)
    else
        Print("Put the mouse on an item first, then press the roll-out key.")
    end
end

local bindButton, simpleButton
function ns.ApplyRollBind()
    if not ns.db or not SetOverrideBindingClick or not ClearOverrideBindings then return end
    if InCombatLockdown and InCombatLockdown() then ns.bindDirty = true; return end
    ns.bindDirty = nil
    if not bindButton then
        bindButton = CreateFrame("Button", "OKSLootRollKeyButton", UIParent)
        bindButton:SetScript("OnClick", function() ns.RollHovered() end)
        simpleButton = CreateFrame("Button", "OKSLootSimpleKeyButton", UIParent)
        simpleButton:SetScript("OnClick", function() ns.RollHovered(true) end)
    end
    ClearOverrideBindings(bindButton)
    ClearOverrideBindings(simpleButton)
    local may = ns.MayUseRollKey()
    local key = ns.db.rollBind
    ns.bindActive = (key and key ~= "" and may) and true or false
    if ns.bindActive then SetOverrideBindingClick(bindButton, true, key, "OKSLootRollKeyButton") end
    local key2 = ns.db.simpleBind
    if key2 and key2 ~= "" and may then SetOverrideBindingClick(simpleButton, true, key2, "OKSLootSimpleKeyButton") end
end

-- simple: the key for the plain Roll / Pass roll. One key cannot do both.
function ns.SetRollBind(key, simple)
    key = (key and key ~= "") and key or nil
    local field, other = simple and "simpleBind" or "rollBind", simple and "rollBind" or "simpleBind"
    ns.db[field] = key
    if key and ns.db[other] == key then ns.db[other] = nil end
    ns.ApplyRollBind()
    Changed()
end

SLASH_OKSLOOT1 = "/okl"
SLASH_OKSLOOT2 = "/oksloot"
SLASH_OKSLOOT3 = "/oksraid"
SLASH_OKSLOOT4 = "/okr"
SlashCmdList.OKSLOOT = function(input)
    input = input or ""
    local cmd, rest = input:match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "show" then
        if ns.ToggleMain then ns.ToggleMain() end
    elseif cmd == "options" or cmd == "config" then
        if ns.ToggleMain then ns.ToggleMain("options") end
    elseif cmd == "history" then
        if ns.ToggleMain then ns.ToggleMain("history") end
    elseif cmd == "roll" then
        if rest == "" and ns.session and ns.ShowRollWindow then ns.ShowRollWindow(true) else ns.StartRoll(rest) end
    elseif cmd == "simple" then
        ns.StartRoll(rest, true)
    elseif cmd == "key" then
        if ns.CaptureRollBind then ns.CaptureRollBind() end
    elseif cmd == "sync" then
        if ns.RequestSync then ns.RequestSync() end
    elseif cmd == "cons" or cmd == "consumables" then
        if ns.ToggleMain then ns.ToggleMain("cons") end
    elseif cmd == "ench" or cmd == "enchants" then
        if rest == "scan" and ns.Ench then
            Print(("Enchant recipes read from this character: %d."):format(ns.Ench.Refresh() or 0))
        elseif rest:lower():find("^forget%s") and ns.Ench then
            local gone = ns.Ench.Forget(rest:match("^%S+%s+(.-)%s*$"))
            Print(gone and (gone .. " is off the enchanter list.") or "Nobody with that name is on the enchanter list.")
        elseif ns.ToggleMain then ns.ToggleMain("ench") end
    elseif cmd == "sr" or cmd == "softres" then
        if ns.ShowSR then ns.ShowSR() end
    elseif cmd == "preset" or cmd == "presets" then
        if rest == "" then
            local names = {}
            for _, p in ipairs(ns.Presets()) do names[#names + 1] = p.name .. (p.name == ns.db.preset and " (picked)" or "") end
            Print("Presets: " .. table.concat(names, ", ") .. ". Pick one with /okl preset Name.")
        else
            local ok, res = ns.PresetApply(rest)
            Print(ok and ("Loot preset: " .. res .. ".") or res)
        end
    elseif cmd == "buy" then
        if ns.Market and ns.Market.ToggleBuy then ns.Market.ToggleBuy() end
    elseif cmd == "versions" or cmd == "version" or cmd == "ver" then
        ns.CheckVersions()
    elseif cmd == "who" then
        local guild, rankName, rankIndex = GetGuildInfo("player")
        local chat = "?"
        if C_GuildInfo and C_GuildInfo.IsGuildOfficer then
            local ok, yes = pcall(C_GuildInfo.IsGuildOfficer); chat = ok and tostring(yes) or "error"
        end
        Print(("Guild officer by the game: %s. Rank has officer chat: %s."):format(chat, tostring(ns.RankIsOfficer(rankIndex))))
        Print(("Guild: %s. Your rank: %s (number %s). Officers are ranks 0 to %d%s. You are %s."):format(
            tostring(guild or "none"), tostring(rankName or "?"), tostring(rankIndex or "?"), ns.db.officerRank or 0,
            #ns.db.officers > 0 and (" plus " .. table.concat(ns.db.officers, ", ")) or "",
            ns.IsMasterLooter() and "the master looter" or ns.AmOfficer() and "a loot officer" or "a raider (read only)"))
    elseif cmd == "look" then
        local want = rest:lower()
        if want == "wow" or want == "flat" or want == "auto" then
            ns.db.look = want
            Print("Look set to " .. want .. ". Type /reload to see it.")
        else
            Print("/okl look wow | flat | auto   (now: " .. tostring(ns.db.look) .. ")")
        end
    elseif cmd == "lock" then
        ns.db.lockWindows = not ns.db.lockWindows
        Print(ns.db.lockWindows and "Windows locked in place." or "Windows unlocked: drag them where you want.")
        Changed()
    elseif cmd == "table" then
        -- /okl table            list
        -- /okl table Name       look at / use that table
        -- /okl table new Name   (officers) add a table
        local sub, arg = rest:match("^(%S*)%s*(.-)$")
        if rest == "" then
            local names = {}
            for _, t in ipairs(ns.db.tables) do names[#names + 1] = (t.id == ns.db.activeTable and "[" .. t.name .. "]" or t.name) end
            Print("+1 tables: " .. table.concat(names, ", "))
        elseif sub:lower() == "new" then
            local id, err = ns.AddTable(arg)
            if id then ns.SetActiveTable(id); Print("Table added: " .. ns.TableName(id)) else Print(err) end
        else
            local found
            for _, t in ipairs(ns.db.tables) do if t.name:lower() == rest:lower() then found = t end end
            if found then ns.SetActiveTable(found.id); Print("Table: " .. found.name) else Print("No table with that name. /okl table lists them.") end
        end
    elseif cmd == "minimap" then
        if ns.SetMinimap then ns.SetMinimap(not ns.db.minimap) end
    elseif cmd == "test" then
        if ns.TestPopup then ns.TestPopup() end
    else
        Print("/okl  open the window (+1s, history, options)")
        Print("/okl roll [item]  roll out an item (or press your roll-out key on it)")
        Print("/okl simple [item]  a plain Roll / Pass roll, no loot options and no +1s (BoE, quest items)")
        Print("/okl key  pick your own roll-out key (F9 or any other): hover an item and press it")
        Print("/okl sync  ask the officers for the latest +1s and history")
        Print("/okl test  show the roll popup with a demo of rolls coming in")
        Print("/okl cons  consumables for your spec and raid length")
        Print("/okl buy  your buy list")
        Print("/okl who  your guild rank and whether you are a loot officer")
        Print("/okl versions  officers: which OKS Raid version everyone in the raid has")
        Print("/okl minimap  show or hide the minimap button")
    end
end
