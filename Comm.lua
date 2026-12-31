-- Comm.lua: addon messages.
--  * Roll popups: the master looter tells the group an item is up, raiders who
--    have OKS Raid get buttons that /roll for them. Pass goes back by whisper.
--  * Officer sync: +1s, history and loot options go over the guild channel.
--    A client only takes data from loot officers (guild rank or listed name).
--    Raiders get the same data, read-only.
-- Forever blocks addon messages during boss fights, so sends retry later.
local ADDON, ns = ...

local PREFIX = "OKSLoot"
local SEP = "\t"
local CHUNK = 200
local HISTORY_PUSH = 25     -- newest entries sent after an edit
local HISTORY_SYNC = 200    -- newest entries sent when someone asks
local outbox, sending = {}, false
local inbox = {}
local msgSeq = 0

local function Ok(sent, res)
    -- Older clients return nothing or true, newer ones an enum (0 = success).
    return sent and (res == nil or res == true or res == 0)
end

local function RawSend(msg, channel, target)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
    return Ok(pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, channel, target))
end

-- Queue messages; send a few per second; retry for a while when blocked.
-- Roll messages (raid, party, whisper) go before the guild data exchange, which can be
-- hundreds of chunks: a roll-out must never wait behind it. Each class keeps its order.
local function Now() return (GetTime and GetTime()) or 0 end
local function Pump()
    if #outbox == 0 then sending = false; return end
    sending = true
    local now = Now()
    local index
    for i, m in ipairs(outbox) do            -- the first roll message
        if not m.bulk then
            if (m.next or 0) <= now then index = i end
            break
        end
    end
    if not index then
        for i, m in ipairs(outbox) do        -- else the first guild chunk
            if m.bulk then
                if (m.next or 0) <= now then index = i end
                break
            end
        end
    end
    if not index then C_Timer.After(1, Pump); return end      -- everything waits for a retry
    local m = outbox[index]
    if RawSend(m.msg, m.channel, m.target) then
        table.remove(outbox, index)
        C_Timer.After(0.15, Pump)
    else
        m.tries = (m.tries or 0) + 1
        if m.tries > 40 then table.remove(outbox, index) end
        m.next = now + (m.bulk and 10 or 3)   -- blocked (a boss fight, the game's limit): try again later
        C_Timer.After(0.5, Pump)
    end
end

local function Send(msg, channel, target)
    if #msg > 255 then return end
    outbox[#outbox + 1] = { msg = msg, channel = channel, target = target, bulk = channel == "GUILD" }
    if not sending then Pump() end
end
ns.CommSend = Send

local function GroupChannel()
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
end

---------------------------------------------------------------------------
-- Roll popups.
---------------------------------------------------------------------------
-- A link for an item ID; "item:ID" until the client has the item cached.
-- Name and colour of rolled-out items, as the master looter sent them. The game
-- does not always give an item's name from its ID alone, so we do not rely on it.
ns.itemHints = {}

function ns.ItemLink(itemID)
    if ns.itemHints[itemID] then return ns.itemHints[itemID] end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, _, link = pcall(function() return getInfo and getInfo(itemID) end)
    if ok and type(link) == "string" and not ns.IsSecret(link) then return link end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
    return ("|cffffffff|Hitem:%d|h[Item %d]|h|r"):format(itemID, itemID)
end

-- "I <itemID> <rrggbb> <name>": goes out right after the roll start.
local function ItemHint(link)
    local itemID = link:match("|Hitem:(%d+)")
    local name = link:match("|h%[(.-)%]|h")
    if not itemID or not name or name == "" then return nil end
    local r, g, b = ns.Style.QualityColor(link, tonumber(itemID))
    local hex = r and ("%02x%02x%02x"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5) or "ffffff"
    return table.concat({ "I", itemID, hex, (name:gsub("[\t|]", " ")) }, "\t")
end
---------------------------------------------------------------------------
local function EncodeOptions()
    local parts = {}
    for _, o in ipairs(ns.SessionOptions()) do parts[#parts + 1] = o.label .. "~" .. o.max end
    return table.concat(parts, ",")
end

-- "B": the specs this item is BiS for, from the list of whoever rolls it out.
local function BisMessage(itemID)
    local keys = ns.Bis and ns.Bis.Keys(itemID) or ""
    if keys == "" then return nil end
    local msg = "B" .. SEP .. itemID .. SEP
    local first = true
    for key in keys:gmatch("[^,]+") do      -- messages stop at 255 bytes
        if #msg + #key + 1 > 240 then break end
        msg = msg .. (first and "" or ",") .. key
        first = false
    end
    return msg
end

-- "N": why the popup is asking for a roll. code R = reserved by (names), 2 = one more
-- soft reserve roll ("2/2"), T = tie with (names), A = your roll was reset.
-- To one player (target) or to the group. Goes out after the start message.
function ns.SendNote(code, text, target)
    local msg = table.concat({ "N", code, ((text or ""):gsub("[\t|]", " ")):sub(1, 200) }, SEP)
    if target then
        Send(msg, "WHISPER", ns.WhisperName(target))
    else
        local ch = GroupChannel()
        if ch then Send(msg, ch) elseif ns.PopupNote then ns.PopupNote(code, text) end
    end
end

-- target: send the popup to one player only (a reroll).
function ns.SendStart(link, secs, target)
    local ch = GroupChannel()
    local bis = BisMessage(link:match("|Hitem:(%d+)") or "0")
    if ch and target then
        local itemID = link:match("|Hitem:(%d+)") or "0"
        Send(table.concat({ "S", secs, EncodeOptions(), itemID }, SEP), "WHISPER", ns.WhisperName(target))
        local hint = ItemHint(link)
        if hint then Send(hint, "WHISPER", ns.WhisperName(target)) end
        if bis then Send(bis, "WHISPER", ns.WhisperName(target)) end
    elseif ch then
        -- Send the item ID, not the link: links can be long and messages stop at 255 bytes.
        local itemID = link:match("|Hitem:(%d+)") or "0"
        -- "H" first: the rolls of this roll-out stay hidden until it closes.
        -- A message of its own, so that older versions still open their popup.
        local hidden = ns.session and ns.session.hidden
        if hidden then Send("H", ch) end
        Send(table.concat({ "S", secs, EncodeOptions(), itemID }, SEP), ch)
        local hint = ItemHint(link)
        if hint then Send(hint, ch) end
        if bis then Send(bis, ch) end
        -- Your own popup opens at once. It does not wait for the message to come back
        -- from the server (the copy that does come back is skipped in OnAddonMessage).
        if ns.ShowPopup and (ns.db.popup or not ns.CanOptions()) then
            local simple = ns.session and ns.session.simple
            ns.ownStart = { t = Now(), item = tostring(itemID) }
            ns.hideNext = hidden and GetTime() or nil
            ns.ShowPopup(ns.MyName(), link, secs, ns.SessionOptions())
            if bis and ns.PopupBis then ns.PopupBis(tonumber(itemID), bis:match("^B\t%d+\t(.+)$")) end
        end
    elseif ns.ShowPopup then
        -- solo: show it to yourself, with the same buttons a group would get
        local simple = ns.session and ns.session.simple
        ns.ShowPopup(ns.MyName(), link, secs, ns.SessionOptions())
        if bis and ns.PopupBis then ns.PopupBis(tonumber(link:match("|Hitem:(%d+)")), bis:match("^B\t%d+\t(.+)$")) end
    end
end

-- The master looter (or, with no master looter, whoever runs the loot) tells the
-- group which +1 table this raid uses.
function ns.SendTable()
    local ch = GroupChannel()
    if ch and ns.MayUseRollKey and ns.MayUseRollKey() then
        Send("A" .. SEP .. (ns.db.activeTable or "main"), ch)
    end
end

-- Rolls for everyone's popup. They go out together, at most about once a second.
local boardQ, boardTimer = {}, false
local function FlushBoard()
    boardTimer = false
    local q = boardQ
    boardQ = {}
    local ch = GroupChannel()
    if not ch or #q == 0 then return end
    local msg = "G"
    for _, e in ipairs(q) do
        if #msg + 1 + #e > 240 then Send(msg, ch); msg = "G" end
        msg = msg .. SEP .. e
    end
    Send(msg, ch)
end

local function QueueBoard(e)
    boardQ[#boardQ + 1] = e
    if not boardTimer then
        boardTimer = true
        C_Timer.After(0.8, FlushBoard)
    end
end

-- idx: the option's place in the list, 0 = pass. plus: +1s in that option's pool, nil = no pool.
function ns.BoardRoll(name, idx, roll, plus)
    name = (ns.Clean(name):gsub("[~\t]", " "))
    local s = ns.session
    if s and s.hidden and not s.revealed then
        -- hidden roll: the group only hears that this player answered
        s.held = s.held or {}
        s.held[name] = table.concat({ name, idx or 0, roll or 0, plus or "-" }, "~")
        QueueBoard(name .. "~h")
        return
    end
    QueueBoard(table.concat({ name, idx or 0, roll or 0, plus or "-" }, "~"))
end

-- Who already has the item: names go to everyone's popup, a few at a time.
local ownQ, ownTimer = {}, false
local function FlushOwn()
    ownTimer = false
    local q = ownQ
    ownQ = {}
    local ch = GroupChannel()
    if not ch or #q == 0 then return end
    local msg = "O"
    for _, n in ipairs(q) do
        if #msg + 1 + #n > 240 then Send(msg, ch); msg = "O" end
        msg = msg .. SEP .. n
    end
    Send(msg, ch)
end
function ns.BoardOwn(name)
    ownQ[#ownQ + 1] = (ns.Clean(name):gsub("\t", " "))
    if not ownTimer then
        ownTimer = true
        C_Timer.After(1, FlushOwn)
    end
end

-- The hidden roll closed: now everyone gets every roll and pass.
function ns.RevealBoard()
    local s = ns.session
    if not s or not s.held then return end
    for _, e in pairs(s.held) do QueueBoard(e) end
    s.held = nil
    FlushBoard()
end

function ns.BoardRemove(name)
    local s = ns.session
    if s and s.held then s.held[(ns.Clean(name):gsub("[~\t]", " "))] = nil end
    QueueBoard((ns.Clean(name):gsub("[~\t]", " ")) .. "~x")
end

-- what: the option's place in the list, "de" or 0 (everyone passed). Goes out before the end.
function ns.BoardWinner(name, what)
    FlushBoard()
    local ch = GroupChannel()
    if ch then Send(table.concat({ "W", (ns.Clean(name or ""):gsub("\t", " ")), tostring(what or 0) }, SEP), ch) end
end

-- The roll is closed (everyone answered, Stop, or time is up): popups stop their timer.
function ns.SendClosed()
    local ch = GroupChannel()
    if ch then Send("C", ch) end
end

function ns.SendEnd()
    local ch = GroupChannel()
    if ch then Send("E", ch) elseif ns.HidePopup then ns.HidePopup() end
end

function ns.SendPass(ml)
    if ml and ns.Key(ml) == ns.Key(ns.MyName()) then
        ns.OnPass(ml)
    elseif ml then
        Send("P", "WHISPER", ns.WhisperName(ml))
    end
end

-- Only take roll-outs from the leader or an assistant (any member in a party).
local function MayRollOut(sender)
    local m = ns.FindMember(sender)
    if not m then return false end
    if not IsInRaid() then return true end
    return UnitIsGroupLeader(m.unit) or UnitIsGroupAssistant(m.unit)
end

---------------------------------------------------------------------------
-- Officer sync.
---------------------------------------------------------------------------
-- Lines are joined with "^" and fields with "~" (no newlines in addon messages).
local function Safe(s) return (tostring(s or ""):gsub("[~%^\n\t]", " ")) end

local function EncodeHistory(e)
    return table.concat({ e.t or 0, Safe(e.zone), Safe(e.link), Safe(e.name), Safe(e.id),
        Safe(e.label), e.roll or 0, e.plus or 0, Safe(e.by), Safe(e.passed), Safe(e.silent), e.ref or "", Safe(e.had), Safe(e.tb) }, "~")
end

local function DecodeHistory(line)
    local f = {}
    for v in (line .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
    local t, roll, plus = tonumber(f[1]), tonumber(f[7]), tonumber(f[8])
    if not t or not roll or not plus or #f < 9 then return nil end
    local function opt(v) return v ~= nil and v ~= "" and v or nil end
    return { t = t, zone = f[2], link = f[3], name = f[4], id = f[5], label = f[6],
        roll = roll, plus = plus, by = opt(f[9]), passed = opt(f[10]), silent = opt(f[11]), ref = tonumber(f[12] or ""), had = opt(f[13]), tb = opt(f[14]) }
end

local function HistoryKey(e)
    return ("%d|%s|%s%s"):format(e.t or 0, ns.Key(e.name) or "", tostring((e.link or ""):match("item:(%d+)") or e.link),
        e.id == "undo" and "|undo" or "")
end

local function Payload(count)
    local opts = {}
    for _, o in ipairs(ns.db.options) do
        opts[#opts + 1] = table.concat({ o.id, o.label, o.max, o.plus and 1 or 0 }, "~")
    end
    -- Lines 2 and "T" are the first table ("main"), the one older versions know.
    local lines = { "U" .. (ns.db.updated or 0), ns.WithTable("main", ns.EncodePlus) or "",
        ("O%d:%d:%s"):format(ns.db.optUpdated or 0, ns.db.officerRank or 0, table.concat(opts, ",")) }
    lines[#lines + 1] = "T" .. (ns.WithTable("main", ns.EncodePlusStamps) or "")
    -- loot officer names (0.9.5); taken only from the Guild Master or a guild officer
    local names = {}
    for _, n in ipairs(ns.db.officers) do names[#names + 1] = Safe(n):gsub(",", " ") end
    lines[#lines + 1] = ("N%d:%s"):format(ns.db.offUpdated or 0, table.concat(names, ","))
    -- +1 tables (0.10.0): the list, then the counters of every table after the first
    local tabs = {}
    for _, t in ipairs(ns.db.tables) do tabs[#tabs + 1] = t.id .. "~" .. Safe(t.name) end
    lines[#lines + 1] = ("L%d:%s"):format(ns.db.tablesUpdated or 0, table.concat(tabs, ","))
    for _, t in ipairs(ns.db.tables) do
        if t.id ~= "main" then
            lines[#lines + 1] = "B" .. t.id .. ":" .. (ns.WithTable(t.id, ns.EncodePlusStamps) or "")
        end
    end
    local h = ns.db.history
    for i = math.max(1, #h - count + 1), #h do lines[#lines + 1] = EncodeHistory(h[i]) end
    return table.concat(lines, "^")
end

local function SendPayload(text)
    if not (IsInGuild and IsInGuild()) then return false end
    msgSeq = msgSeq + 1
    local n = math.max(1, math.ceil(#text / CHUNK))
    for i = 1, n do
        Send(table.concat({ "D", msgSeq, i, n, text:sub((i - 1) * CHUNK + 1, i * CHUNK) }, SEP), "GUILD")
    end
    return true
end

local pushQueued = false
function ns.QueueOfficerPush()
    if pushQueued or not ns.AmOfficerReal() or not (IsInGuild and IsInGuild()) then return end
    pushQueued = true
    C_Timer.After(3, function()
        pushQueued = false
        SendPayload(Payload(HISTORY_PUSH))
    end)
end

-- quiet: the automatic ask at login. Officers only answer when they have newer data.
function ns.RequestSync(quiet)
    if IsInGuild and IsInGuild() then
        Send("R" .. SEP .. (ns.db.updated or 0), "GUILD")
        if not quiet then ns.Print("Asked the loot officers for the latest +1s and history.") end
    elseif not quiet then
        ns.Print("You need to be in a guild to sync.")
    end
end

local function ApplyOptions(line)
    local ts, rank, list = line:match("^O(%d+):(%d+):(.*)$")
    ts, rank = tonumber(ts), tonumber(rank)
    if not ts or ts <= (ns.db.optUpdated or 0) then return false end
    local opts = {}
    for item in list:gmatch("[^,]+") do
        local id, label, max, plus = item:match("^(.-)~(.-)~(%d+)~([01])$")
        if id and id ~= "" and label ~= "" then
            opts[#opts + 1] = { id = id, label = label, max = tonumber(max), plus = plus == "1" }
        end
    end
    if #opts == 0 or #opts > ns.MAX_OPTIONS then return false end
    ns.db.options = opts
    ns.db.officerRank = rank
    ns.db.optUpdated = ts
    return true
end

-- Merge data from a trusted officer. Newer counters win; history is merged.
function ns.ApplyPayload(text, sender)
    local lines = {}
    for line in (text .. "^"):gmatch("(.-)%^") do lines[#lines + 1] = line end
    local updated = tonumber((lines[1] or ""):match("^U(%d+)$"))
    if not updated then return false end
    local changed = false
    local first = 3
    if (lines[3] or ""):sub(1, 1) == "O" then
        if ApplyOptions(lines[3]) then changed = true end
        first = 4
    end
    ns.WithTable("main", function()
        if (lines[first] or ""):sub(1, 1) == "T" then
            -- 0.9.0 and newer: merge counter by counter, the later change of each one wins.
            local took, ahead = ns.MergePlusStamps(lines[first]:sub(2))
            if took then changed = true end
            if updated > (ns.db.updated or 0) then ns.db.updated = updated end
            if ahead then ns.QueueOfficerPush() end     -- we hold changes the sender lacks: send them back
            first = first + 1
        elseif updated > (ns.db.updated or 0) then
            -- An older version sent this: its whole table replaces ours, as before.
            local plus = ns.DecodePlus(lines[2] or "")
            if plus then
                ns.db.plusOnes = plus
                ns.db.updated = updated
                ns.StampPlus(updated)
                changed = true
            end
        end
    end)
    if (lines[first] or ""):sub(1, 1) == "N" then
        local ts, list = lines[first]:match("^N(%d+):(.*)$")
        ts = tonumber(ts)
        if ts and ts > (ns.db.offUpdated or 0) and ns.IsRankOfficer(sender) then
            local names = {}
            for n in list:gmatch("[^,]+") do names[#names + 1] = ns.Clean(n) end
            ns.db.officers, ns.db.offUpdated = names, ts
            changed = true
        end
        first = first + 1
    end
    if (lines[first] or ""):sub(1, 1) == "L" then
        local ts, list = lines[first]:match("^L(%d+):(.*)$")
        ts = tonumber(ts)
        if ts and ts > (ns.db.tablesUpdated or 0) then
            local tabs = {}
            for item in list:gmatch("[^,]+") do
                local id, name = item:match("^(.-)~(.+)$")
                if id and id ~= "" then tabs[#tabs + 1] = { id = id, name = name } end
            end
            if ns.ApplyTables(tabs, ts) then changed = true end
        end
        first = first + 1
    end
    while (lines[first] or ""):sub(1, 1) == "B" do
        local id, stamps = lines[first]:match("^B([^:]+):(.*)$")
        if id and ns.TableById(id) then
            local took, ahead = ns.WithTable(id, ns.MergePlusStamps, stamps)
            if took then changed = true end
            if ahead then ns.QueueOfficerPush() end
        end
        first = first + 1
    end
    if ns.pendingTable and ns.TableById(ns.pendingTable) then
        ns.SetActiveTable(ns.pendingTable, true)
        ns.pendingTable = nil
        changed = true
    end
    local have, undone = {}, {}
    local function AwardKey(t, e)
        return ("%d|%s|%s"):format(t or 0, ns.Key(e.name) or "", tostring((e.link or ""):match("item:(%d+)") or e.link))
    end
    for _, e in ipairs(ns.db.history) do
        have[HistoryKey(e)] = true
        if e.id == "undo" and e.ref then undone[AwardKey(e.ref, e)] = true end
    end
    for i = first, #lines do
        local e = DecodeHistory(lines[i])
        if e and not have[HistoryKey(e)] and not (e.id ~= "undo" and e.id ~= "log" and undone[AwardKey(e.t, e)]) then
            ns.db.history[#ns.db.history + 1] = e
            have[HistoryKey(e)] = true
            if e.id == "undo" and e.ref then undone[AwardKey(e.ref, e)] = true end
            changed = true
        end
    end
    -- An undo that arrived drops the award it refers to.
    for i = #ns.db.history, 1, -1 do
        local e = ns.db.history[i]
        if e.id ~= "undo" and e.id ~= "log" and undone[AwardKey(e.t, e)] then
            table.remove(ns.db.history, i)
            changed = true
        end
    end
    if changed then
        table.sort(ns.db.history, function(a, b) return (a.t or 0) < (b.t or 0) end)
        ns.lastSync = { from = ns.Clean(sender), at = time() }
        ns.Changed()
    end
    return changed
end

---------------------------------------------------------------------------
-- Receiving.
---------------------------------------------------------------------------
function ns.OnAddonMessage(prefix, msg, channel, sender)
    if prefix ~= PREFIX or type(msg) ~= "string" or ns.IsSecret(msg) or ns.IsSecret(sender) then return end
    local kind = msg:sub(1, 1)
    local me = ns.Key(ns.MyName())

    if kind == "K" or kind == "Q" then   -- enchant recipes of guild members (Enchants tab)
        if ns.Ench then ns.Ench.OnMessage(kind, msg, channel, sender) end
        return
    end
    if kind == "J" then   -- the guild's BiS list
        if ns.Bis then ns.Bis.OnMessage(msg, channel, sender) end
        return
    end
    if kind == "S" then
        local secs, opts, itemID = msg:match("^S\t(%d+)\t(.-)\t(%d+)$")
        if not secs or not MayRollOut(sender) then return end
        if not ns.db.popup and ns.CanOptions() then return end     -- only the GM and officers may turn it off
        -- my own roll-out to the group: the popup is already open
        if channel ~= "WHISPER" and ns.Key(sender) == me and ns.ownStart then
            local own = ns.ownStart
            ns.ownStart = nil
            if own.item == itemID and Now() - own.t < 60 then return end
        end
        local list = {}
        for label, max in opts:gmatch("([^,~]+)~(%d+)") do list[#list + 1] = { label = label, max = tonumber(max) } end
        if #list > 0 and ns.ShowPopup then
            ns.ShowPopup(sender, ns.ItemLink(tonumber(itemID)), tonumber(secs), list, channel == "WHISPER")
        end
        -- I already have this item: tell the one who rolled it out.
        if ns.Key(sender) ~= me and ns.OwnsItem(itemID) then Send("O", "WHISPER", ns.WhisperName(sender)) end
    elseif kind == "B" then
        local id, keys = msg:match("^B\t(%d+)\t(.+)$")
        if id and ns.PopupBis and ns.popupFrom and ns.Key(ns.popupFrom) == ns.Key(sender) and MayRollOut(sender) then
            ns.PopupBis(tonumber(id), keys)
        end
    elseif kind == "O" then
        if msg == "O" then
            if channel == "WHISPER" then ns.OnOwn(sender) end      -- to me, the one rolling out
        elseif ns.PopupOwn and ns.popupFrom and ns.Key(ns.popupFrom) == ns.Key(sender) and MayRollOut(sender) then
            for name in msg:sub(3):gmatch("[^\t]+") do ns.PopupOwn(name) end
        end
    elseif kind == "N" then
        local code, text = msg:match("^N\t(%w)\t(.*)$")
        if code and ns.PopupNote and ns.popupFrom and ns.Key(ns.popupFrom) == ns.Key(sender) and MayRollOut(sender) then
            ns.PopupNote(code, text)
        end
    elseif kind == "H" then
        if MayRollOut(sender) and ns.Key(sender) ~= me then ns.hideNext = GetTime() end
    elseif kind == "I" then
        -- The item's real name and colour, from whoever rolled it out.
        local id, hex, name = msg:match("^I\t(%d+)\t(%x%x%x%x%x%x)\t(.+)$")
        if not id or not MayRollOut(sender) then return end
        id = tonumber(id)
        local link = ("|cff%s|Hitem:%d|h[%s]|h|r"):format(hex, id, (name:gsub("|", "")))
        ns.itemHints[id] = link
        if ns.PopupItem then ns.PopupItem(id, link) end
    elseif kind == "A" then
        -- The raid's +1 table, from its master looter (or leader when there is none).
        local id = msg:match("^A\t(.+)$")
        if not id or ns.Key(sender) == me then return end
        local from = ns.MasterLooterUnit() and ns.IsMasterLooter(sender) or (not ns.MasterLooterUnit() and MayRollOut(sender))
        if not from then return end
        if ns.TableById(id) then
            if ns.db.activeTable ~= id then
                ns.SetActiveTable(id, true)
                ns.Print(("This raid uses the +1 table %s (set by %s)."):format(ns.TableName(id), ns.Clean(sender)))
            end
        else
            ns.pendingTable = id        -- a table we have not heard of yet: ask for the data
            ns.RequestSync(true)
        end
    elseif kind == "G" then
        -- Rolls, passes and removed rolls, for the list in the popup.
        if not ns.PopupRoll or not ns.popupFrom or ns.Key(ns.popupFrom) ~= ns.Key(sender) or not MayRollOut(sender) then return end
        for e in msg:sub(3):gmatch("[^\t]+") do
            local name, a, roll, plus = e:match("^([^~]+)~([^~]+)~?([^~]*)~?([^~]*)$")
            if name and a == "x" then
                ns.PopupRoll(name)
            elseif name and a == "h" then
                ns.PopupRoll(name, "h")
            elseif name and tonumber(a) then
                ns.PopupRoll(name, tonumber(a), tonumber(roll) or 0, tonumber(plus))
            end
        end
    elseif kind == "W" then
        local name, what = msg:match("^W\t([^\t]*)\t(.+)$")
        if not name or not ns.PopupWinner or not ns.popupFrom or ns.Key(ns.popupFrom) ~= ns.Key(sender) or not MayRollOut(sender) then return end
        ns.PopupWinner(name, tonumber(what) or what)
    elseif kind == "C" then
        if ns.PopupClosed and ns.popupFrom and ns.Key(ns.popupFrom) == ns.Key(sender) then ns.PopupClosed() end
    elseif kind == "E" then
        if ns.PopupEnd and ns.popupFrom and ns.Key(ns.popupFrom) == ns.Key(sender) then ns.PopupEnd() end
    elseif kind == "P" then
        ns.OnPass(sender)
    elseif kind == "V" then
        if msg == "V?" then
            -- Someone checks versions: answer in the same channel, a little spread out.
            if ns.Key(sender) == me then return end
            C_Timer.After(math.random() * 2, function() Send("V\t" .. tostring(ns.version), channel) end)
        elseif ns.versions then
            local v = msg:match("^V\t(.+)$")
            if v then ns.versions[ns.Key(sender)] = { name = sender, version = v } end
        end
    elseif kind == "R" then
        -- Any guild member may ask; officers answer when their data differs (the +1s merge,
        -- and an asker who is ahead sends back what we lack).
        -- One answer is enough: an officer who sees another answer first stays quiet.
        if ns.Key(sender) == me or not ns.AmOfficerReal() then return end
        local theirs = tonumber(msg:match("^R\t(%d+)") or "0") or 0
        if (ns.db.updated or 0) == theirs then return end
        if #ns.db.history == 0 and next(ns.db.plusOnes) == nil then return end
        if ns.answerPending then return end
        ns.answerPending = true
        C_Timer.After(1 + math.random() * 3, function()
            if ns.answerPending then SendPayload(Payload(HISTORY_SYNC)) end
            ns.answerPending = nil
        end)
    elseif kind == "D" then
        if ns.Key(sender) == me or not ns.IsOfficer(sender) then return end
        local seq, i, n, part = msg:match("^D\t(%d+)\t(%d+)\t(%d+)\t(.*)$")
        i, n = tonumber(i), tonumber(n)
        if not seq or not i or not n or n > 200 then return end
        if i == 1 and n > 2 then ns.answerPending = false end   -- someone else is answering
        local id = (ns.Key(sender) or "?") .. "#" .. seq
        local b = inbox[id] or { n = n, parts = {}, got = 0, t = GetTime() }
        inbox[id] = b
        if not b.parts[i] then b.parts[i] = part; b.got = b.got + 1 end
        if b.got == b.n then
            inbox[id] = nil
            ns.ApplyPayload(table.concat(b.parts), sender)
        end
        -- Drop half-received data older than two minutes.
        for k, v in pairs(inbox) do if GetTime() - v.t > 120 then inbox[k] = nil end end
    end
end

---------------------------------------------------------------------------
-- Version check: who in the raid (or the guild, when alone) has which version.
---------------------------------------------------------------------------
-- "0.7.10" > "0.7.9"
function ns.VersionNewer(a, b)
    local pa, pb = {}, {}
    for n in tostring(a):gmatch("%d+") do pa[#pa + 1] = tonumber(n) end
    for n in tostring(b):gmatch("%d+") do pb[#pb + 1] = tonumber(n) end
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or 0, pb[i] or 0
        if x ~= y then return x > y end
    end
    return false
end

function ns.CheckVersions()
    if not ns.AmOfficer() then return ns.Print("Only loot officers and the master looter can check versions.") end
    if ns.versions then return ns.Print("Still waiting for the answers.") end
    local channel = GroupChannel() or (IsInGuild() and "GUILD") or nil
    if not channel then return ns.Print("Join a group or a guild first.") end
    ns.versions = { [ns.Key(ns.MyName())] = { name = ns.MyName(), version = tostring(ns.version) } }
    Send("V?", channel)
    ns.Print(("Asking the %s for their OKS Raid version..."):format(channel == "GUILD" and "guild" or "group"))
    C_Timer.After(6, function()
        local got = ns.versions
        ns.versions = nil
        local newest = tostring(ns.version)
        for _, e in pairs(got) do if ns.VersionNewer(e.version, newest) then newest = e.version end end
        local ok, old, none = {}, {}, {}
        for _, e in pairs(got) do
            if e.version == newest then ok[#ok + 1] = e.name
            else old[#old + 1] = ("%s (%s)"):format(e.name, e.version) end
        end
        if channel ~= "GUILD" then
            for _, m in ipairs(ns.Roster()) do
                if not got[m.key] then none[#none + 1] = m.name end
            end
        end
        table.sort(ok); table.sort(old); table.sort(none)
        ns.lastVersions = { newest = newest, ok = ok, old = old, none = none }
        ns.Print(("Newest version: %s. Up to date: %d."):format(newest, #ok))
        if #ok > 0 then ns.Print("|cff55ff55Up to date:|r " .. table.concat(ok, ", ")) end
        if #old > 0 then ns.Print("|cffffd100Old version:|r " .. table.concat(old, ", ")) end
        if #none > 0 then ns.Print("|cffff5555No answer (no addon, offline, or in a boss fight):|r " .. table.concat(none, ", ")) end
    end)
end

function ns.InitComm()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    end
end
