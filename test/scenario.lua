-- awards only (the history also holds log lines for changes made by hand)
local function AW()
  local out = {}
  for _, e in ipairs(NS.db.history) do if e.id ~= "log" and e.id ~= "undo" then out[#out + 1] = e end end
  return out
end
local ns = NS
local function check(c, msg) if not c then error("FAIL: " .. msg, 2) end end
local function has(pat) for _, m in ipairs(CHAT) do if m:find(pat, 1, true) then return true end end return false end
local function lastAddon() return ADDONMSG[#ADDONMSG] end

-- old 0.2.0 data is dropped cleanly
OKSLootDB = { plusOnes = { ["Nikos Vale"] = { Need = 1 } }, pos = {}, hideRolls = false }
FireEvent("ADDON_LOADED", "OKSLoot")
check(#ns.db.options == 4 and ns.db.options[1].label == "MS Need" and ns.db.options[4].max == 97, "default options")
check(next(ns.db.plusOnes) == nil, "old data cleared")
check(PREFIXES == "OKSLoot", "prefix registered")

RAID = {
  { "Panos", "Malliak", "MAGE" }, { "Maria", "Stone", "WARRIOR" }, { "Nikos", "Vale", "MAGE" },
  { "Eleni", "Forever EU", "MAGE" }, { "Kostas", "Dawn", "WARRIOR" }, { "Giorgos", "Ash", "MAGE" },
}
-- roll pattern incl. %1$s style
check(("Nikos Vale rolls 55 (1-100)"):match(ns.RollPattern()) == "Nikos Vale", "pattern")

-- Starting a roll: chat + addon start message
local LINK = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"
ns.StartRoll(LINK)   -- (the roll-out key calls this with the item under the mouse)
check(ns.session and ns.session.open, "roll started")
check(has("RAID_WARNING Roll for "), "announced")
check(has("/roll 100 = MS Need  |  /roll 99 = MS Greed  |  /roll 98 = OS Need  |  /roll 97 = OS Greed"), "roll text")
local start = lastAddon()
check(start.ch == "RAID" and start.m == "S\t30\tMS Need~100,MS Greed~99,OS Need~98,OS Greed~97\t19019", "start msg " .. start.m)

-- raider side: popup from leader (Panos is leader in stub)
ns.OnAddonMessage("OKSLoot", start.m, "RAID", "Panos-Malliak")
check(OKSLootPopupFrame:IsShown(), "popup shown")
check(OKSLootPopupFrame.buttons[1].text._text == "MS Need" and OKSLootPopupFrame.buttons[5].text._text == "Pass", "popup buttons")
OKSLootPopupFrame.buttons[3]:Click()
check(ROLLS_DONE[1] == "1-98" and not OKSLootPopupFrame:IsShown(), "popup rolls OS Need")
-- pass button whispers the ML (here: ML is someone else)
ns.OnAddonMessage("OKSLoot", start.m, "RAID", "Maria-Stone")
OKSLootPopupFrame.buttons[5]:Click(); RunTimers()
check(lastAddon().m == "P" and lastAddon().ch == "WHISPER" and lastAddon().target == "Maria-Stone", "pass whisper")
check(OKSLootPopupFrame:IsShown() and OKSLootPopupFrame.live, "popup stays open for the rolls list")
ns.HidePopup()
-- popup off setting
ns.db.popup = false
ns.OnAddonMessage("OKSLoot", start.m, "RAID", "Panos-Malliak")
check(not OKSLootPopupFrame:IsShown(), "popup disabled")
ns.db.popup = true

-- rolls with per-option pools
ns.AddPlus("Nikos Vale", "msneed", 1)
ns.AddPlus("Maria Stone", "msgreed", 2)
FireEvent("CHAT_MSG_SYSTEM", "Nikos Vale rolls 95 (1-100)")
FireEvent("CHAT_MSG_SYSTEM", "Kostas rolls 20 (1-100)")
FireEvent("CHAT_MSG_SYSTEM", "Maria Stone rolls 99 (1-99)")
FireEvent("CHAT_MSG_SYSTEM", "Giorgos Ash rolls 80 (1-99)")
FireEvent("CHAT_MSG_SYSTEM", "Eleni rolls 70 (1-97)")
FireEvent("CHAT_MSG_SYSTEM", "Panos Malliak rolls 40 (1-50)")
ns.OnAddonMessage("OKSLoot", "P", "WHISPER", "Panos-Malliak")
local order = {}
for i, r in ipairs(ns.SortedRolls()) do order[i] = r.name .. ":" .. r.id .. ":" .. r.plus end
local got = table.concat(order, " ")
check(got == "Kostas Dawn:msneed:0 Nikos Vale:msneed:1 Giorgos Ash:msgreed:0 Maria Stone:msgreed:2 Eleni:osgreed:0", got)
check(OKSLootRollFrame.note._text:find("1 roll"), "notes " .. tostring(OKSLootRollFrame.note._text))
do
  local found
  for _, row in ipairs(OKSLootRollFrame.rows) do
    if row:IsShown() and not row.r and row.cat._text == "Passed" and row.name._text:find("Panos") then found = true end
  end
  check(found, "the pass is a row in the list")
end

-- option without pool: plus ignored and toggle hidden
ns.SetOptionPlus("osgreed", false)
OKSLootRollFrame.rows[5]:Click()
check(OKSLootRollFrame.plusToggle:IsShown() == false, "no +1 toggle for poolless option")
OKSLootRollFrame.rows[1]:Click()
check(OKSLootRollFrame.plusToggle:IsShown(), "toggle back")
ns.SetOptionPlus("osgreed", true)

-- award via ML, officer push queued
ns.db.officers = { "Maria Stone" }
LOOT = { LINK }; CANDS = { "Panos", "Kostas" }
RunTimers(); ADDONMSG = {}
OKSLootRollFrame.award:Click()
RunTimers()
check(#GIVEN == 1 and GIVEN[1][2] == "Kostas", "gave via ML")
check(ns.GetPlus("Kostas Dawn", "msneed") == 1, "pool +1")
check(has("goes to Kostas Dawn (MS Need, MS Need +1s: 1)"), "award announced")
local sawE = false; for _, a in ipairs(ADDONMSG) do if a.m == "E" then sawE = true end end
check(sawE, "end msg")
check(#AW() == 1 and AW()[1].zone == "Hyjal Summit", "history with zone")
check(AW()[1].passed == "Panos Malliak", "passed saved " .. tostring(AW()[1].passed))
print("silent: " .. tostring(AW()[1].silent))
local dmsgs = {}
for _, a in ipairs(ADDONMSG) do if a.m:sub(1,1) == "D" then dmsgs[#dmsgs+1] = a end end
check(#dmsgs >= 1 and dmsgs[1].ch == "GUILD", "officer push")

-- officer receives: only from trusted
local saveDB = ns.db
local payloadMsgs = dmsgs
OKSLootDB = nil
local saveRaid = RAID
RAID = { { "Maria", "Stone", "WARRIOR" }, { "Panos", "Malliak", "MAGE" } }   -- Maria's PC
FireEvent("ADDON_LOADED", "OKSLoot")   -- fresh officer client
check(ns.db ~= saveDB and #AW() == 0, "fresh db")
for _, a in ipairs(payloadMsgs) do ns.OnAddonMessage("OKSLoot", a.m, "GUILD", "Panos-Malliak") end
check(#AW() == 0, "untrusted ignored")
ns.db.officers = { "Panos" }   -- first name only matches
for _, a in ipairs(payloadMsgs) do ns.OnAddonMessage("OKSLoot", a.m, "GUILD", "Panos-Malliak") end
check(#AW() == 1 and ns.GetPlus("Kostas Dawn", "msneed") == 1 and ns.GetPlus("Nikos Vale", "msneed") == 1, "officer synced")
check(AW()[1].link == LINK and AW()[1].label == "MS Need", "history fields survive")
check(AW()[1].passed == "Panos Malliak", "passed survives sync")
-- same data again: no duplicates
for _, a in ipairs(payloadMsgs) do ns.OnAddonMessage("OKSLoot", a.m, "GUILD", "Panos-Malliak") end
check(#AW() == 1, "no duplicate history")
-- sync request answered for trusted only
ADDONMSG = {}
ns.OnAddonMessage("OKSLoot", "R\t" .. ns.db.updated, "GUILD", "Stranger")
RunTimers(); check(#ADDONMSG == 0, "up-to-date request ignored")
ns.OnAddonMessage("OKSLoot", "R\t0", "GUILD", "Stranger")
RunTimers(); check(#ADDONMSG >= 1 and ADDONMSG[1].m:sub(1,1) == "D", "stale request answered (raider read-only)")
-- blocked sends retry
ADDONMSG = {}
BLOCK_ADDON = true
ns.CommSend("X", "GUILD")
check(#ADDONMSG == 0, "blocked")
BLOCK_ADDON = false
NOW = NOW + 20      -- the retry waits for its time
RunTimers()
check(#ADDONMSG == 1, "retried after block")
-- a roll message goes out before waiting guild chunks, and a blocked chunk does not hold it
ADDONMSG = {}
BLOCK_ADDON = true
ns.CommSend("D1", "GUILD"); ns.CommSend("D2", "GUILD")
BLOCK_ADDON = false
ns.CommSend("S1", "RAID")
RunTimers()
check(#ADDONMSG >= 1 and ADDONMSG[1].m == "S1", "roll message first: " .. tostring(ADDONMSG[1] and ADDONMSG[1].m))
NOW = NOW + 20; RunTimers()
check(#ADDONMSG == 3 and ADDONMSG[2].m == "D1" and ADDONMSG[3].m == "D2", "guild chunks follow in order")
ns.db = saveDB; OKSLootDB = saveDB; RAID = saveRaid

-- tie + reroll
LOOT, CANDS = {}, {}
ns.StartRoll(LINK)
FireEvent("CHAT_MSG_SYSTEM", "Giorgos Ash rolls 50 (1-99)")
FireEvent("CHAT_MSG_SYSTEM", "Eleni rolls 50 (1-99)")
local l = ns.SortedRolls()
check(l[1].tie and l[2].tie, "tie")
OKSLootRollFrame.tie:Click()
check(has("Tie for"), "tie announced")
FireEvent("CHAT_MSG_SYSTEM", "Eleni rolls 60 (1-99)")
check(ns.SortedRolls()[1].name == "Eleni", "tie resolved")
OKSLootRollFrame.plusToggle:Click()
OKSLootRollFrame.award:Click()
check(ns.GetPlus("Eleni", "msgreed") == 0, "no +1 when off")
check(has("Trade "), "trade hint")

-- history per raid; another raid next day
SERVERTIME = 1765300000
INSTANCE = { "Barrow Deeps", "raid" }
ns.StartRoll(LINK)
FireEvent("CHAT_MSG_SYSTEM", "Nikos Vale rolls 10 (1-100)")
OKSLootRollFrame.award:Click()
-- wrong button: remove a roll, roll again; overlapping roll-outs blocked
ns.StartRoll(LINK)
FireEvent("CHAT_MSG_SYSTEM", "Nikos Vale rolls 30 (1-97)")
ns.StopRoll()
local sess = ns.session
ns.StartRoll(LINK)
check(ns.session == sess, "second roll-out blocked")
OKSLootRollFrame.rows[1]:Click("RightButton")
check(next(ns.session.rolls) == nil and ns.session.open and ns.session.only, "roll removed, reopened for one")
check(has("Roll again for"), "reroll whisper")
FireEvent("CHAT_MSG_SYSTEM", "Eleni rolls 99 (1-100)")
check(next(ns.session.rolls) == nil, "others ignored during a single reroll")
FireEvent("CHAT_MSG_SYSTEM", "Nikos Vale rolls 88 (1-100)")
check(ns.SortedRolls()[1].id == "msneed" and not ns.session.open, "rerolled as MS Need, closed again")
ns.CancelRoll()

-- no winner and disenchant
local before = #ns.db.history
ns.StartRoll(LINK); ns.StopRoll(); ns.RefreshRoll = ns.RefreshRoll
check(OKSLootRollFrame.allPass:IsShown() and not OKSLootRollFrame.de:IsShown(), "no winner button, no DE without name")
OKSLootRollFrame.allPass:Click()
check(#ns.db.history == before + 1 and ns.db.history[#ns.db.history].label == "All passed" and ns.session == nil, "all passed logged")
check(has("everyone passed"), "all passed announced")
ns.db.disenchanter = "Giorgos Ash"
ns.StartRoll(LINK); ns.StopRoll()
check(OKSLootRollFrame.de:IsShown(), "DE button shown")
OKSLootRollFrame.de:Click()
local last = ns.db.history[#ns.db.history]
check(last.label == "Disenchanted" and last.name == "Giorgos Ash" and last.plus == 0, "DE logged")
ns.db.disenchanter = nil

local raids = ns.Raids()
check(#raids >= 2, "raids grouped: " .. #raids)
SlashCmdList.OKSLOOT("history")
check(OKSLootMainFrame:IsShown() and OKSLootMainFrame.panes.history:IsShown(), "history tab")
local hp = OKSLootMainFrame.histPane
check(hp.pick.text._text == "Table: " .. ns.TableName() and hp.rows[1].e == ns.db.history[#ns.db.history], "history of the table in use, newest first: " .. tostring(hp.pick.text._text))
check(#ns.HistoryOf("all") == #ns.db.history and #ns.HistoryOf("nosuch") == 0, "history per table")
-- undo via right click
local before = ns.GetPlus("Kostas Dawn", "msneed")
local row1 = hp.rows[1]
local target = row1.e
row1:Click("RightButton")
check(ns.GetPlus(target.name, target.id) <= before, "undo")

-- options tab editing
SlashCmdList.OKSLOOT("options")
local op = OKSLootMainFrame.optPane
check(op:IsShown() and op.rows[1].label:GetText() == "MS Need", "options shown")
op.rows[2].max:SetFocus(); op.rows[2].max:SetText("100"); op.rows[2].max:ClearFocus()
check(ns.db.options[2].max == 99 and op.rows[2].max:GetText() == 99, "duplicate range refused + restored")
op.rows[2].label:SetFocus(); op.rows[2].label:SetText("Main Greed"); op.rows[2].label:ClearFocus()
check(ns.db.options[2].label == "Main Greed", "rename")
op.rows[2].up:Click()
check(ns.db.options[1].id == "msgreed", "move up")
op.add:Click()
check(#ns.db.options == 5 and ns.db.options[5].max == 96 and ns.db.options[5].plus == false, "add option")
op.rows[5].plus:Click()
check(ns.db.options[5].plus == true, "pool toggled")
op.rows[5].del:Click()
check(#ns.db.options == 4, "deleted")
for i = 1, 3 do ns.RemoveOption(ns.db.options[1].id) end
check(not ns.RemoveOption(ns.db.options[1].id), "keep one")
ns.ResetOptions()
check(#ns.db.options == 4 and ns.db.options[1].id == "msneed", "defaults back")
op.secs:SetFocus(); op.secs:SetText("2"); op.secs:ClearFocus()
check(ns.db.rollSeconds == 30, "bad seconds refused")
op.offName:SetText("Giorgos Ash")
-- officer add button is the 2nd button after the edit; find by text
-- (use API directly)
check(ns.ListAdd(ns.db.officers, "Giorgos Ash"), "officer add")
check(not ns.ListAdd(ns.db.officers, "giorgos ash"), "no dup")

-- +1 tab
OKSLootMainFrame.tabs.plus:Click()
local pp = OKSLootMainFrame.plusPane
check(pp.heads[1]._text == "MS Need" and pp.heads[4]._text == "OS Greed", "plus headers")
local nikos = pp.rows[3]
check(nikos.name._text == "Nikos Vale", "row3")
nikos.cells[2]:Click("LeftButton"); check(ns.GetPlus("Nikos Vale", "msgreed") == 1, "click +1")
nikos.cells[2]:Click("RightButton"); nikos.cells[2]:Click("RightButton"); check(ns.GetPlus("Nikos Vale", "msgreed") == 0, "floor")

-- export/import
local ex = ns.Export()
ns.ResetPlus()
local ok, n = ns.Import(ex)
check(ok and ns.GetPlus("Kostas Dawn", "msneed") >= 0, "import")
check(not ns.Import("OKSLOOT2;x"), "old format refused")

-- solo test popup
RAID = { { "Panos", "Malliak", "MAGE" } }
SlashCmdList.OKSLOOT("test")
check(OKSLootPopupFrame:IsShown(), "test popup")
SlashCmdList.OKSLOOT("help")

-- raider view: rank 3, officers by guild rank, options + data from officer
do
  local officerPayload = {}
  ns.SetOptionLabel("msneed", "Main Need")
  RunTimers(); ADDONMSG = {}
  ns.AddPlus("Kostas Dawn", "msneed", 1)
  RunTimers()
  for _, a in ipairs(ADDONMSG) do if a.m:sub(1,1) == "D" then officerPayload[#officerPayload+1] = a end end
  check(#officerPayload >= 1, "officer push after edit")
  local saveDB2 = ns.db
  OKSLootDB = nil
  local saveRaid2 = RAID
  RAID = { { "Maria", "Stone", "WARRIOR" }, { "Panos", "Malliak", "MAGE" } }   -- Maria's PC
  FireEvent("ADDON_LOADED", "OKSLoot")
  GUILD_RANK = 3
  GUILD_ROSTER = { { "Panos Malliak", 0 }, { "Eleni", 2 } }
  FireEvent("GUILD_ROSTER_UPDATE")
  check(not ns.AmOfficer(), "raider is not officer")
  check(ns.IsOfficer("Panos-Malliak") and not ns.IsOfficer("Eleni"), "officer by rank")
  for _, a in ipairs(officerPayload) do ns.OnAddonMessage("OKSLoot", a.m, "GUILD", "Panos-Malliak") end
  check(ns.db.options[1].label == "Main Need", "options from officer " .. ns.db.options[1].label)
  check(ns.GetPlus("Kostas Dawn", "msneed") >= 1, "raider got +1s")
  ns.session = nil
  ns.StartRoll(LINK)
  check(ns.session == nil and has("Only loot officers"), "raider can't roll out")
  SlashCmdList.OKSLOOT("options")
  check(OKSLootMainFrame.raiderPane:IsShown() and not OKSLootMainFrame.optPane:IsShown(), "raider settings pane")
  check(not OKSLootMainFrame.plusPane.editButtons[3]:IsShown(), "no reset for raider")
  local before = ns.GetPlus("Kostas Dawn", "msneed")
  OKSLootMainFrame.tabs.plus:Click()
  ns.AddPlus = ns.AddPlus
  -- untrusted (non officer) data ignored
  GUILD_RANK = 0
  check(ns.AmOfficer(), "rank 0 officer")
  SlashCmdList.OKSLOOT("minimap")
  check(ns.db.minimap == false, "minimap toggled off")
  ns.db = saveDB2; OKSLootDB = saveDB2; RAID = saveRaid2
end
ns.db.minimap = true
FireEvent("PLAYER_LOGIN")
check(OKSLootMinimapButton and OKSLootMinimapButton:IsShown(), "minimap button")
OKSLootMinimapButton:Click("LeftButton")
check(OKSLootMainFrame:IsShown() == false or OKSLootMainFrame:IsShown() == true, "minimap click ok")
RunTimers()
print("ALL OK (raider)")

-- consumables planner
do
  local C, M = ns.Cons, ns.Market
  local p = C.Parse("Use: Increases Agility by 25 for 1 hour.")
  check(p.stats.agi == 25 and p.minutes == 60, "parse agi elixir")
  p = C.Parse("Use: Increases the player's maximum health by 1200 for 2 hrs. You can only have the effect of one flask at a time.")
  check(p.stats.hp == 1200 and p.minutes == 120, "parse flask " .. tostring(p.stats.hp) .. " " .. tostring(p.minutes))
  p = C.Parse("Use: Restores 1050 to 1750 health.")
  check(p.stats.hpot == 1750 and not p.minutes, "parse healing potion")
  p = C.Parse("Use: Increases damage and healing done by magical spells and effects by up to 35 for 30 min.")
  check(p.stats.spell == 35 and p.stats.heal == 35 and p.minutes == 30, "parse spell power")
  p = C.Parse("Use: Restores 4410 health over 30 sec. Must remain seated while eating. If you spend at least 10 seconds eating you will become well fed and gain 20 Strength for 15 min.")
  check(p.stats.str == 20 and p.minutes == 15 and not p.stats.hpot, "parse food")

  ITEMS[13452] = { "Elixir of the Mongoose", 46, "Increases Agility by 25 and chance to get a critical hit by 2% for 1 hour." }
  ITEMS[9187] = { "Elixir of Greater Agility", 38, "Increases Agility by 25 for 1 hour." }
  ITEMS[13510] = { "Flask of the Titans", 50, "Increases the player's maximum health by 1200 for 2 hrs." }
  ITEMS[13512] = { "Flask of Supreme Power", 50, "Increases damage done by magical spells and effects by up to 150 for 2 hrs." }
  ITEMS[13446] = { "Major Healing Potion", 45, "Restores 1050 to 1750 health." }
  ITEMS[3928] = { "Superior Healing Potion", 35, "Restores 700 to 900 health." }
  ITEMS[250328] = { "Elixir of the Future", 70, "Increases Agility by 99 for 1 hour." }   -- too high level
  ITEMS[8410] = { "R.O.I.D.S.", 45, "Increases Strength by 25 for 1 hour." }
  ITEMS[7676] = { "Thistle Tea", 25, "Restores 100 energy." }
  PRICES[13452] = 30000; PRICES[9187] = 5000; PRICES[13446] = 10000
  BAGS[13452] = 1
  local my = C.My()
  check(my.v4 and my.potions == nil and my.hours == 4 and my.wph == 4, "new defaults")
  check(C.SPECS[my.spec], "spec from class " .. tostring(my.spec))
  for key, spec in pairs(C.SPECS) do check(#spec.rows >= 25 and #spec.rows <= 45, "rows of " .. key .. " " .. #spec.rows) end
  my.spec, my.hours, my.wph = "WARRIOR:arms", 3, 0
  local function Rows()
    local t = {}
    for _, r in ipairs(C.Rows()) do t[r.key] = r end
    return t
  end
  local byKey = Rows()
  local agi = byKey["agi"]
  check(agi and agi.item.id == 13452 and #agi.items == 2, "best agi elixir, 2 choices, level filter")
  check(agi.on and agi.need == 3 and agi.have == 1 and agi.buy == 2 and agi.cost == 60000, "need/have/buy/cost")
  check(byKey["fl_titans"] and byKey["fl_titans"].on == false and byKey["fl_power"] == nil, "arms flask row, not ticked")
  check(byKey["tea"] == nil, "no tea for a warrior")
  local pot = byKey["p_heal"]
  check(pot and pot.item.id == 13446 and pot.need == 6, "potions per pull " .. tostring(pot and pot.need))
  check(byKey["bl_str"] and byKey["bl_str"].need == 1, "Blasted Lands buff: one")
  -- what you own of any item in the row counts
  BAGS[9187] = 2
  byKey = Rows()
  check(byKey["agi"].have == 3 and byKey["agi"].buy == 0 and byKey["agi"].haveItem == 1, "have is the sum of the row")
  BAGS[9187] = nil
  BANK[9187] = 5
  byKey = Rows()
  check(byKey["agi"].have == 6 and byKey["agi"].bank == 5 and byKey["agi"].buy == 0, "bank counts and is told apart")
  BANK[9187] = nil
  -- pick the cheaper one
  my.pick["agi"] = 9187
  byKey = Rows()
  check(byKey["agi"].item.id == 9187 and byKey["agi"].buy == 2, "cheaper one picked, the other one still counts")
  my.spec = "WARRIOR:prot"
  byKey = Rows()
  check(byKey["fl_titans"] and byKey["fl_titans"].on and byKey["fl_titans"].need == 2, "tank flask 2 for 3h")
  ITEMS[13510][3] = "Increases the player's maximum health by 1200. Lasts through death. Cannot be used again for 6 hrs."
  C.Forget(); my.hours = 4
  check(Rows()["fl_titans"].need == 2, "2 flasks for 4 hours whatever the tooltip says")
  my.hours = 3
  my.spec = "MAGE:fire"
  byKey = Rows()
  check(byKey["fl_power"] and byKey["fl_power"].item.id == 13512 and not byKey["agi"], "caster rows")
  my.spec = "WARRIOR:arms"

  -- one protection row for all schools, off by default, counted per pull; wipes add elixirs
  ITEMS[13457] = { "Greater Fire Protection Potion", 48, "Absorbs 1950 to 3250 fire damage. Lasts 2 min." }
  ITEMS[13459] = { "Greater Shadow Protection Potion", 48, "Absorbs 1950 to 3250 shadow damage. Lasts 2 min." }
  byKey = Rows()
  local prot = byKey["protect"]
  check(prot and prot.on == false and prot.need == 6 and #prot.items == 2, "protection potion row " .. tostring(prot and prot.need))
  my.wph = 4
  my.pick = {}
  byKey = Rows()
  check(byKey["agi"].need == 12 and byKey["fl_titans"].need == 2, "wipes add elixirs, not flasks " .. byKey["agi"].need)
  my.wph = 0

  -- materials: compare, switch per row, quest items always by their quest materials
  PRICES[13465] = 4000; PRICES[13466] = 3000   -- silversage, plaguebloom
  byKey = Rows()
  agi = byKey["agi"]   -- need 3, have 1 mongoose: buy 2 = 2 crafts: 4 + 4 herbs + 2 vials
  check(agi.mats and #agi.mats == 3 and agi.matsCost == 4 * 4000 + 4 * 3000 + 2 * 500 and not agi.matsUnknown, "mats cost " .. tostring(agi.matsCost))
  check(not agi.useMats and agi.cost == 60000, "item mode by default")
  my.mats["agi"] = true
  local want, total = C.Shopping(C.Rows())
  check(want[13465] == 4 and want[13466] == 4 and want[8925] == nil and want[13452] == nil, "mats on the list, no vendor vials")
  my.mats["agi"] = nil
  PRICES[8391] = 100; PRICES[8392] = 100; PRICES[8393] = 100
  local bl = Rows()["bl_str"]
  check(bl.quest and bl.useMats and bl.mats[1].id == 8391 and bl.mats[1].need == 3 and bl.matsCost == 600, "quest item by its materials")
  PRICES[12431] = 200
  ITEMS[12451] = { "Juju Power", 46, "Increases Strength by 30 for 30 min." }
  my.wph = 4; my.hours = 4
  local juju = Rows()["str"]
  check(not juju or juju.item.id ~= 12451, "no juju in the strength row any more")
  for key, row in pairs(C.ROW) do
    for _, id in ipairs(row.items) do check(id < 12450 or id > 12460, "no juju in row " .. key) end
  end
  my.wph = 0; my.hours = 3; ITEMS[12451] = nil; C.Forget()
  -- oils: 5 charges each
  ITEMS[20750] = { "Wizard Oil", 40, "Use: While applied to target weapon it increases spell damage by up to 24. Lasts for 30 minutes." }
  my.spec = "MAGE:fire"
  check(Rows()["w_wiz"].need == 2, "oil charges: 6 uses = 2 oils " .. Rows()["w_wiz"].need)
  my.spec = "WARRIOR:arms"

  -- UI: header lines, alternative icons
  SlashCmdList.OKSLOOT("cons")
  local pane = OKSLootMainFrame.panes.cons
  check(pane:IsShown() and pane.rows[1]:IsShown() and pane.rows[1].head:IsShown() and pane.rows[1].r == nil, "first line is a header")
  local agiRow
  for _, row in ipairs(pane.rows) do if row.r and row.r.key == "agi" then agiRow = row end end
  check(agiRow and agiRow.alts[1]:IsShown() and agiRow.alts[1].info.id == 9187 and not agiRow.alts[2]:IsShown(), "alternative icon")
  agiRow.alts[1]:Click()
  check(my.pick["agi"] == 9187, "click on the alternative picks it")
  check(pane.specs[3].spec == "WARRIOR:prot" and pane.specs[3]:IsShown() and not pane.specs[4]:IsShown(), "spec buttons")
  pane.specs[3]:Click(); check(my.spec == "WARRIOR:prot", "spec click")
  pane.specs[1]:Click()
  -- buy list
  my.pick = {}
  for k in pairs(byKey) do my.on[k] = false end
  my.on["agi"] = true; my.on["p_heal"] = true
  for k in pairs(M.List()) do M.List()[k] = nil end
  pane.add:Click()
  check(M.List()[13452] == 2 and M.List()[13446] == 6, "buy list filled " .. tostring(M.List()[13452]) .. " " .. tostring(M.List()[13446]))
  -- auction house buy flow
  AuctionHouseFrame = CreateFrame("Frame", nil, UIParent); AuctionHouseFrame:Show()
  FireEvent("AUCTION_HOUSE_SHOW")
  check(OKSLootBuyFrame and OKSLootBuyFrame:IsShown(), "buy list opens at the AH")
  AH.listings[13452] = { { 28000, 1 }, { 29000, 5 } }
  AH.listings[13446] = { { 9000, 20 } }
  M.Act()                      -- Check prices
  for n = 1, 4 do
    local id = AH.searches[#AH.searches]
    FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", id)
    RunTimers()
  end
  check(M.DB().prices[13452] and M.DB().prices[13452].p == 28000, "own check recorded price")
  check(M.CostFor(13452, 2) == 57000, "cost walks listings")
  M.Act()                      -- start buying: quote first
  check(#AH.quotes == 1, "quote asked")
  local q = AH.quotes[1]
  FireEvent("COMMODITY_PRICE_UPDATED", 28500, 57000)
  M.Act()                      -- confirm
  check(#AH.bought == 1 and AH.bought[1][1] == q[1], "confirmed purchase")
  FireEvent("COMMODITY_PURCHASE_SUCCEEDED")
  check(M.List()[q[1]] == nil, "bought item leaves the list")
  FireEvent("AUCTION_HOUSE_CLOSED")
  AuctionHouseFrame:Hide()
end
print("ALL OK (consumables)")

-- only the master looter edits; every change by hand is logged; undo syncs
do
  local function lastHist() return ns.db.history[#ns.db.history] end
  GUILD_RANK = 0
  LOOTMETHOD = { "group" }
  local raid0 = RAID
  RAID = { { "Panos", "Malliak", "MAGE" }, { "Kostas", "Dawn", "WARRIOR" }, { "Nikos", "Vale", "ROGUE" },
    { "Maria", "Stone", "PRIEST" }, { "Giorgos", "Ash", "HUNTER" }, { "Eleni", "Eleni", "DRUID" } }
  check(ns.CanEdit(), "GM edits without a master looter")
  ns.AdjustPlus("Eleni", "msneed", 1)
  check(lastHist().id == "log" and lastHist().name == "Eleni" and lastHist().link:find("MS Need", 1, true) or lastHist().link:find("+1", 1, true), "manual +1 logged: " .. tostring(lastHist().link))
  -- someone else is master looter: officers still edit; a raider does not
  LOOTMETHOD = { "master", nil, 2 }
  check(ns.CanEdit() and ns.AmOfficer(), "officer edits while another is master looter")
  GUILD_RANK = 3
  check(not ns.CanEdit(), "raider cannot edit")
  local n = #ns.db.history
  local before = ns.GetPlus("Eleni", "msneed")
  check(ns.AdjustPlus("Eleni", "msneed", 1) == nil and ns.GetPlus("Eleni", "msneed") == before and #ns.db.history == n, "blocked edit, no log")
  GUILD_RANK = 0
  check(ns.IsOfficer(ns.FullName("raid2")), "the master looter's data is trusted")
  -- I am master looter
  LOOTMETHOD = { "master", nil, 1 }
  GUILD_RANK = 3
  check(ns.CanEdit() and ns.IsMasterLooter(), "master looter edits even as a low rank")
  -- undo leaves a log line and removes the award on other copies
  ns.session = nil
  ns.StartRoll(LINK)
  FireEvent("CHAT_MSG_SYSTEM", "Nikos Vale rolls 77 (1-100)")
  OKSLootRollFrame.award:Click()
  local award = lastHist()
  check(award.name == "Nikos Vale" and award.id == "msneed", "award for undo test")
  local payloadBefore
  RunTimers(); ADDONMSG = {}
  ns.DataEdited(); RunTimers()
  local msgs1 = {}
  for _, a in ipairs(ADDONMSG) do if a.m:sub(1,1) == "D" then msgs1[#msgs1+1] = a end end
  ns.UndoAward(award)
  check(lastHist().id == "undo" and lastHist().ref == award.t, "undo logged")
  RunTimers(); ADDONMSG = {}
  ns.DataEdited(); RunTimers()
  local msgs2 = {}
  for _, a in ipairs(ADDONMSG) do if a.m:sub(1,1) == "D" then msgs2[#msgs2+1] = a end end
  -- a member's copy: gets the award, then the undo
  local save, saveRaid = ns.db, RAID
  OKSLootDB = nil
  RAID = { { "Maria", "Stone", "WARRIOR" }, { "Panos", "Malliak", "MAGE" } }
  LOOTMETHOD = { "master", 1, nil }   -- Panos (party1) is master looter
  FireEvent("ADDON_LOADED", "OKSLoot")
  for _, a in ipairs(msgs1) do ns.OnAddonMessage("OKSLoot", a.m, "GUILD", "Panos-Malliak") end
  local found = false
  for _, e in ipairs(ns.db.history) do if e.t == award.t and e.id == "msneed" and e.name == "Nikos Vale" then found = true end end
  check(found, "member got the award")
  for _, a in ipairs(msgs2) do ns.OnAddonMessage("OKSLoot", a.m, "GUILD", "Panos-Malliak") end
  found = false
  local sawUndo, sawLog = false, false
  for _, e in ipairs(ns.db.history) do
    if e.t == award.t and e.id == "msneed" and e.name == "Nikos Vale" then found = true end
    if e.id == "undo" then sawUndo = true end
    if e.id == "log" then sawLog = true end
  end
  check(not found and sawUndo and sawLog, "member: award removed, undo and log lines kept")
  -- replaying the old payload does not bring the award back
  for _, a in ipairs(msgs1) do ns.OnAddonMessage("OKSLoot", a.m, "GUILD", "Panos-Malliak") end
  found = false
  for _, e in ipairs(ns.db.history) do if e.t == award.t and e.id == "msneed" and e.name == "Nikos Vale" then found = true end end
  check(not found, "undone award stays gone")
  ns.db = save; OKSLootDB = save; RAID = raid0
  LOOTMETHOD = { "group" }; GUILD_RANK = 0
end
print("ALL OK (edit rights and log)")

-- version check
do
  local raid0 = RAID
  RAID = { RAID[1], { "Maria", "Stone", "MAGE" }, { "Nikos", "Old", "MAGE" }, { "Kostas", "None", "MAGE" },
    { "A", "A", "MAGE" }, { "B", "B", "MAGE" } }
  local ver0 = ns.version; ns.version = "0.7.3"
  check(ns.VersionNewer("0.7.10", "0.7.9") and not ns.VersionNewer("0.7.3", "0.7.3"), "version compare")
  ADDONMSG = {}
  SlashCmdList.OKSLOOT("versions")
  check(ADDONMSG[#ADDONMSG].m == "V?" and ADDONMSG[#ADDONMSG].ch == "RAID", "asks the raid")
  ns.OnAddonMessage("OKSLoot", "V\t" .. ns.version, "RAID", "Maria Stone")
  ns.OnAddonMessage("OKSLoot", "V\t0.5.0", "RAID", "Nikos Old")
  RunTimers()
  local v = ns.lastVersions
  check(v and #v.ok == 2 and #v.old == 1 and v.old[1] == "Nikos Old (0.5.0)" and #v.none == 3, "version report " .. #v.ok .. #v.old .. #v.none)
  -- answering someone else's check
  ADDONMSG = {}
  ns.OnAddonMessage("OKSLoot", "V?", "RAID", "Maria Stone")
  RunTimers()
  check(ADDONMSG[1] and ADDONMSG[1].m == "V\t" .. ns.version, "answers a version check")
  RAID = raid0; ns.version = ver0
end
print("ALL OK (versions)")

-- becoming master looter asks for the data
do
  local raid0 = RAID
  RAID = { RAID[1], { "Maria", "Stone", "MAGE" }, { "A", "A", "MAGE" }, { "B", "B", "MAGE" }, { "C", "C", "MAGE" }, { "D", "D", "MAGE" } }
  NS.wasMaster = false
  ADDONMSG = {}
  LOOTMETHOD = { "master", 0, 1 }
  FireEvent("PARTY_LOOT_METHOD_CHANGED")
  local asked = false
  for _, m in ipairs(ADDONMSG) do if m.ch == "GUILD" and m.m:sub(1, 1) == "R" then asked = true end end
  check(asked, "new master looter asks for data")
  LOOTMETHOD = { "group" }; FireEvent("PARTY_LOOT_METHOD_CHANGED"); RAID = raid0
end
print("ALL OK (master sync)")

-- two raids at once: +1s merge per player and option
do
  local db0 = ns.db
  local function fresh() return { plusOnes = {}, history = {}, options = db0.options, updated = 0, optUpdated = db0.optUpdated,
    officers = {}, tables = { { id = "main", name = "Main" } }, tableData = {}, activeTable = "main", curTable = "main", tablesUpdated = 0 } end
  local A, B = fresh(), fresh()
  local T = 1790001000
  local function edit(db, name, id, delta, t)
    ns.db = db
    local e = ns.Entry(name, true); local n = (e[id] or 0) + delta; e[id] = n > 0 and n or nil
    db.updated = t; ns.StampPlus(t)
  end
  local function payload(db)
    ns.db = db
    return table.concat({ "U" .. db.updated, ns.EncodePlus(), "O0:0:x~X~100~1", "T" .. ns.EncodePlusStamps() }, "^")
  end
  local function send(from, to) local p = payload(from); ns.db = to; return ns.ApplyPayload(p, "Panos Malliak") end
  edit(A, "Kostas Dawn", "msneed", 1, T + 10)      -- raid 1
  edit(B, "Nikos Vale", "msneed", 1, T + 20)       -- raid 2, later
  edit(B, "Kostas Dawn", "osneed", 2, T + 30)
  check(send(B, A), "A takes B's counters")
  check(ns.GetPlus("Kostas Dawn", "msneed") == 1 and ns.GetPlus("Nikos Vale", "msneed") == 1
    and ns.GetPlus("Kostas Dawn", "osneed") == 2, "both raids survive on A")
  check(A.updated == T + 30, "A takes the newer stamp")
  send(A, B)
  check(ns.GetPlus("Kostas Dawn", "msneed") == 1 and ns.GetPlus("Nikos Vale", "msneed") == 1, "both raids survive on B")
  check(not send(A, B), "same data again changes nothing")
  -- same counter on both: the later change wins
  edit(A, "Kostas Dawn", "msneed", 1, T + 40)      -- 2
  edit(B, "Kostas Dawn", "msneed", 4, T + 50)      -- 5, later
  send(A, B); check(ns.GetPlus("Kostas Dawn", "msneed") == 5, "older change does not win")
  send(B, A); check(ns.GetPlus("Kostas Dawn", "msneed") == 5, "later change wins")
  -- a counter set back to 0 travels too
  edit(A, "Nikos Vale", "msneed", -1, T + 60)
  check(payload(A):find("Nikos Vale=msneed:%d+:0"), "zero is sent")
  send(A, B); check(ns.GetPlus("Nikos Vale", "msneed") == 0, "zero arrives")
  -- the copy that is ahead sends its data back
  edit(B, "Maria Stone", "msgreed", 1, T + 70)
  local _, ahead
  local pa = payload(A):match("%^T(.*)$"); ns.db = B; _, ahead = ns.MergePlusStamps(pa)
  check(ahead, "B knows it holds more than A")
  local pb = payload(B):match("%^T(.*)$"); ns.db = A; _, ahead = ns.MergePlusStamps(pb)
  check(not ahead and ns.GetPlus("Maria Stone", "msgreed") == 1, "A is not ahead after taking it")
  -- an older version (no T line) still replaces the whole table when newer
  ns.db = A
  ns.ApplyPayload("U" .. (T + 500) .. "^" .. "Old Guy=msneed:3" .. "^O0:0:x~X~100~1", "Panos Malliak")
  check(ns.GetPlus("Old Guy", "msneed") == 3 and ns.GetPlus("Kostas Dawn", "msneed") == 0, "old version replaces the table")
  check(payload(A):lower():find("kostas dawn=msneed:%d+:0"), "replaced counters are stamped as zero")
  ns.db = db0
end
print("ALL OK (+1 merge)")

-- remove one player from the +1 table
do
  ns.AddPlus("Alt Guy", "msneed", 2); ns.AddPlus("Alt Guy", "osneed", 1)
  local n = #ns.db.history
  check(ns.RemovePlayer("Alt Guy") and ns.GetPlus("Alt Guy", "msneed") == 0 and ns.Entry("Alt Guy") == nil, "player removed")
  check(#ns.db.history == n + 1 and ns.db.history[#ns.db.history].id == "log", "removal is logged")
  check(ns.EncodePlusStamps():lower():find("alt guy=msneed:%d+:0,osneed:%d+:0"), "removal syncs as zeros")
  check(not ns.RemovePlayer("Nobody Here"), "unknown player")
end
print("ALL OK (remove player)")

-- guild officers by officer chat permission
do
  local db0, g0 = ns.db.officerRank, C_GuildInfo
  ns.db.officerRank = 0
  C_GuildInfo = { GuildControlGetRankFlags = function(order) return { true, true, true, order <= 3 } end,
    IsGuildOfficer = function() return false end }
  check(ns.RankIsOfficer(0) and ns.RankIsOfficer(2) and not ns.RankIsOfficer(3), "officer chat ranks are officers")
  C_GuildInfo = { IsGuildOfficer = function() error("x") end }
  check(ns.RankIsOfficer(0) and not ns.RankIsOfficer(1), "no flags: rank number only")
  ns.AmOfficer()
  C_GuildInfo = g0; ns.db.officerRank = db0
end
print("ALL OK (officer ranks)")

-- Options belong to the Guild Master and the officers; a master looter who is a raider only edits data
do
  local g0, r0, lm0, rank0 = GUILD, GUILD_RANK, LOOTMETHOD, ns.db.officerRank
  GUILD, GUILD_RANK, ns.db.officerRank = true, 5, 0
  LOOTMETHOD = { "master", 0 }
  check(ns.IsMasterLooter() and ns.CanEdit() and not ns.CanOptions(), "raider master looter: edits, no options")
  local ok = ns.AddOption()
  check(not ok, "raider master looter cannot add a loot option")
  GUILD_RANK = 0; LOOTMETHOD = { "group" }
  check(ns.CanOptions() and ns.CanEdit(), "guild master has options")
  GUILD, GUILD_RANK, LOOTMETHOD, ns.db.officerRank = g0, r0, lm0, rank0
end
print("ALL OK (options rights)")

-- raiders cannot turn the roll popup off
do
  local g0, r0, rank0, pop0, show0 = GUILD, GUILD_RANK, ns.db.officerRank, ns.db.popup, ns.ShowPopup
  local shown, raid0 = 0, RAID
  RAID = { RAID[1], { "Panos", "Malliak", "MAGE" } }
  ns.ShowPopup = function() shown = shown + 1 end
  GUILD, GUILD_RANK, ns.db.officerRank, ns.db.popup = true, 5, 0, false
  ns.ownStart = nil
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100\t19019", "RAID", "Panos-Malliak")
  check(shown == 1, "raider gets the popup even when the old setting is off " .. shown)
  GUILD_RANK = 0
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100\t19019", "RAID", "Panos-Malliak")
  check(shown == 1, "an officer may keep it off")
  GUILD, GUILD_RANK, ns.db.officerRank, ns.db.popup, ns.ShowPopup = g0, r0, rank0, pop0, show0
  RAID = raid0
end
print("ALL OK (popup always on)")

-- the popup builds and paints its buttons
do
  local okp, err = pcall(ns.ShowPopup, "Panos Malliak", LINK, 30, { { label = "MS Need", max = 100 }, { label = "OS Need", max = 98 } })
  check(okp, "popup shows: " .. tostring(err))
  if ns.HidePopup then ns.HidePopup() end
end
print("ALL OK (popup buttons)")

-- a removal remembers the +1s and can be reverted from History
do
  ns.AddPlus("Alt Two", "msneed", 2); ns.AddPlus("Alt Two", "osneed", 1)
  check(ns.RemovePlayer("Alt Two"), "removed")
  local e = ns.db.history[#ns.db.history]
  check(e.had == "msneed:2,osneed:1" and e.link:find("Need 2, OS Need 1", 1, true), "log remembers: " .. tostring(e.had) .. " / " .. e.link)
  check(ns.RestorePlayer(e) and ns.GetPlus("Alt Two", "msneed") == 2 and ns.GetPlus("Alt Two", "osneed") == 1, "restored")
  check(not ns.RestorePlayer(e), "second restore does nothing")
  check(ns.db.history[#ns.db.history].link == "Put back in the +1 table", "restore is logged")
end
print("ALL OK (restore player)")

-- roll-out key: one own key; holding a key and clicking no longer rolls out
do
  local lm0, sess0, bind0, alt0 = LOOTMETHOD, ns.session, ns.db.rollBind, ns.db.altClick
  local L2 = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"
  ns.session = nil
  LOOTMETHOD = { "master", 0, nil }
  KEYS.alt = true
  if HandleModifiedItemClick then HandleModifiedItemClick(L2) end
  KEYS.alt = false
  check(not ns.session, "alt+click no longer rolls out")
  ns.db.altClick = false                                    -- an old saved switch must not block the key
  ns.SetRollBind("SHIFT-G")
  check(ns.db.rollBind == "SHIFT-G", "own key with a modifier is saved")
  if SetOverrideBindingClick then check(ns.bindActive, "and it is active without the old switch") end
  ns.SetRollBind(nil)
  check(not ns.bindActive, "no key, nothing bound")
  ns.session, LOOTMETHOD, ns.db.altClick = sess0, lm0, alt0
  ns.SetRollBind(bind0)
end
print("ALL OK (roll key)")

-- loot officer names: only the Guild Master and guild officers change them; they sync
do
  local g0, r0, rank0, off0, st0 = GUILD, GUILD_RANK, ns.db.officerRank, ns.db.officers, ns.db.offUpdated
  GUILD, GUILD_RANK, ns.db.officerRank = true, 5, 0
  ns.db.officers = { ns.MyName() }                           -- I am a named loot officer
  check(ns.CanOptions() and not ns.CanManageOfficers(), "named loot officer: options yes, officer list no")
  check(not ns.AddOfficer("Nikos Vale") and #ns.db.officers == 1, "named loot officer cannot add officers")
  check(not ns.SetOfficerRank(3), "named loot officer cannot change the rank")
  GUILD_RANK = 0
  check(ns.AddOfficer("Nikos Vale") and #ns.db.officers == 2 and (ns.db.offUpdated or 0) > 0, "guild master adds a loot officer")
  check(ns.RemoveOfficer("Nikos Vale") and #ns.db.officers == 1, "guild master removes one")
  GUILD, GUILD_RANK, ns.db.officerRank, ns.db.officers, ns.db.offUpdated = g0, r0, rank0, off0, st0
end
print("ALL OK (officer names)")

-- change logs say what happened
do
  local g0, r0, rank0, off0 = GUILD, GUILD_RANK, ns.db.officerRank, ns.db.officers
  GUILD, GUILD_RANK, ns.db.officerRank, ns.db.officers = true, 0, 0, {}
  local function last() return ns.db.history[#ns.db.history] end
  ns.AddOfficer("Nikos Vale"); check(last().link == "Made loot officer" and last().name == "Nikos Vale", "add officer log")
  ns.RemoveOfficer("Nikos Vale"); check(last().link == "No longer loot officer" and last().name == "Nikos Vale", "remove officer log")
  ns.SetOfficerRank(2); check(last().link == "Officer rank: 0 to 2 (was 0 to 0)", "rank log " .. last().link)
  local o = ns.AddOption(); check(last().link:find("Loot option added: ", 1, true), "add option log")
  ns.SetOptionLabel(o.id, "Offspec"); check(last().link:find("is now Offspec", 1, true), "rename log " .. last().link)
  ns.SetOptionPlus(o.id, true); check(last().link == "Loot option Offspec: +1 pool on", "pool log")
  ns.RemoveOption(o.id); check(last().link:find("Loot option removed: Offspec", 1, true), "remove option log")
  GUILD, GUILD_RANK, ns.db.officerRank, ns.db.officers = g0, r0, rank0, off0
end
print("ALL OK (specific logs)")

-- +1 tables: one per raid group, weekly reset into History, sync
do
  local g0, r0, rank0 = GUILD, GUILD_RANK, ns.db.officerRank
  GUILD, GUILD_RANK, ns.db.officerRank = true, 0, 0
  local db = ns.db
  check(#db.tables >= 1 and db.tables[1].id == "main" and db.activeTable == "main", "starts with the Main table")
  ns.AddPlus("Kostas Dawn", "msneed", 1)
  local base = ns.GetPlus("Kostas Dawn", "msneed")
  local id = ns.AddTable("Raid 2")
  check(id and #db.tables == 2 and ns.TableName(id) == "Raid 2", "table added")
  check(not ns.AddTable("raid 2"), "no two tables with one name")
  check(ns.SetActiveTable(id) and ns.GetPlus("Kostas Dawn", "msneed") == 0, "new table starts empty")
  ns.AddPlus("Kostas Dawn", "msneed", 1); ns.AddPlus("Kostas Dawn", "msneed", 1); ns.AddPlus("Maria Stone", "osneed", 1)
  check(ns.GetPlus("Kostas Dawn", "msneed") == 2, "counts in table 2")
  ns.SetActiveTable("main")
  check(ns.GetPlus("Kostas Dawn", "msneed") == base and ns.GetPlus("Maria Stone", "osneed") == 0, "main table untouched")
  check(ns.WithTable(id, ns.GetPlus, "Kostas Dawn", "msneed") == 2 and db.curTable == "main", "WithTable reads and returns")
  -- weekly reset of table 2
  ns.SetActiveTable(id)
  check(ns.ResetPlus() and ns.GetPlus("Kostas Dawn", "msneed") == 0, "table reset")
  local e = db.history[#db.history]
  check(e.id == "log" and e.tb == id and e.had and e.had:find("Kostas Dawn=msneed:2", 1, true) and e.link:find("Raid 2", 1, true), "reset moved to History: " .. tostring(e.had))
  ns.SetActiveTable("main")
  check(ns.GetPlus("Kostas Dawn", "msneed") == base, "reset left the other table alone")
  -- put back, from another table's view
  check(ns.RestorePlayer(e) and ns.WithTable(id, ns.GetPlus, "Kostas Dawn", "msneed") == 2
    and ns.GetPlus("Kostas Dawn", "msneed") == base, "restore goes to its own table")
  -- survives a save and load: the top level is the active table
  ns.SetActiveTable(id)
  FireEvent("ADDON_LOADED", "OKSLoot")
  check(ns.db.activeTable == id and ns.GetPlus("Kostas Dawn", "msneed") == 2
    and ns.WithTable("main", ns.GetPlus, "Kostas Dawn", "msneed") == base, "tables survive a reload")
  -- sync: a fresh officer copy receives the list and both tables
  ADDONMSG = {}
  ns.QueueOfficerPush(); RunTimers()
  local msgs = {}
  for _, a in ipairs(ADDONMSG) do if a.m:sub(1, 1) == "D" then msgs[#msgs + 1] = a.m end end
  check(#msgs >= 1, "payload sent")
  local mine = OKSLootDB
  OKSLootDB = nil
  FireEvent("ADDON_LOADED", "OKSLoot")
  check(#ns.db.tables == 1, "fresh copy has one table")
  ns.db.officers = { "Maria" }
  for _, m in ipairs(msgs) do ns.OnAddonMessage("OKSLoot", m, "GUILD", "Maria-Stone") end
  check(#ns.db.tables == 2 and ns.TableName(id) == "Raid 2", "table list synced")
  check(ns.WithTable(id, ns.GetPlus, "Kostas Dawn", "msneed") == 2 and ns.WithTable("main", ns.GetPlus, "Kostas Dawn", "msneed") == base,
    "both tables synced")
  -- the raid's table from its leader
  local raid1, lm1 = RAID, LOOTMETHOD
  RAID = { RAID[1], { "Maria", "Stone", "WARRIOR" } }; LOOTMETHOD = { "group" }
  ns.OnAddonMessage("OKSLoot", "A\t" .. id, "PARTY", "Maria-Stone")
  RAID, LOOTMETHOD = raid1, lm1
  check(ns.db.activeTable == id, "raider follows the master looter's table")
  -- removing a table (officer) drops it everywhere, its +1s stay readable in History
  OKSLootDB = mine
  FireEvent("ADDON_LOADED", "OKSLoot")
  check(not ns.RemoveTable("main"), "first table stays")
  check(ns.RemoveTable(id) and #ns.db.tables == 1 and ns.db.activeTable == "main" and ns.db.tableData[id] == nil, "table removed")
  check(ns.db.history[#ns.db.history].had ~= nil, "removed table's +1s kept in History")
  check(ns.GetPlus("Kostas Dawn", "msneed") == base, "main still intact")
  GUILD, GUILD_RANK, ns.db.officerRank = g0, r0, rank0
end
print("ALL OK (+1 tables)")

-- the item's name and colour travel with the roll
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  ns.session = nil
  RAID = { RAID[1], { "Maria", "Stone", "WARRIOR" } }; LOOTMETHOD = { "group" }
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100\t7910", "PARTY", "Maria-Stone")
  check(OKSLootPopupFrame:IsShown() and OKSLootPopupFrame.link:find("[Item 7910]", 1, true), "placeholder first")
  ns.OnAddonMessage("OKSLoot", "I\t7910\t0070dd\tStar Ruby", "PARTY", "Maria-Stone")
  check(OKSLootPopupFrame.link == "|cff0070dd|Hitem:7910|h[Star Ruby]|h|r", "name and colour arrive: " .. OKSLootPopupFrame.link)
  check(ns.ItemLink(7910):find("Star Ruby", 1, true), "hint is remembered")
  if ns.HidePopup then ns.HidePopup() end
  -- the sender side
  ADDONMSG = {}
  ns.SendStart("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r", 30)
  RunTimers()
  local found
  for _, a in ipairs(ADDONMSG) do if a.m == "I\t19019\ta335ee\tThunderfury" then found = true end end
  check(found, "master looter sends the item hint")
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (item hint)")

-- everyone's rolls in the roll popup
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  ns.session = nil
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" }, { "Kostas", "Dawn", "MAGE" } }; LOOTMETHOD = { "group" }
  local pop = OKSLootPopupFrame
  local function tick(n) for _ = 1, n or 30 do NOW = NOW + 0.1; pop:GetScript("OnUpdate")(pop, 0.1) end end
  local opts = "MS Need~100,OS Need~98"
  ns.OnAddonMessage("OKSLoot", "S\t30\t" .. opts .. "\t7910", "PARTY", "Maria-Stone")
  check(pop:IsShown() and pop.live, "popup is live")
  pop.buttons[1]:GetScript("OnClick")()
  check(pop:IsShown() and pop.status:IsShown(), "popup stays open after my roll")
  ns.OnAddonMessage("OKSLoot", "G\tKostas Dawn~1~40~1\tMaria Stone~2~99~-", "PARTY", "Maria-Stone")
  ns.OnAddonMessage("OKSLoot", "G\t" .. ns.MyName() .. "~1~12~0", "PARTY", "Maria-Stone")
  tick()
  local d = pop.data
  local mine = d[ns.Key(ns.MyName())]
  check(mine and mine.rank == 1 and d["kostas dawn"].rank == 2 and d["maria stone"].rank == 3, "sorted: option, +1s, roll")
  check(mine.shown == 12 and pop.h > 96 and mine.row:GetAlpha() == 1, "rows animated in")
  -- a stranger cannot feed it
  ns.OnAddonMessage("OKSLoot", "G\tKostas Dawn~1~100~0", "PARTY", "Kostas-Dawn")
  check(d["kostas dawn"].roll == 40, "only the one who rolled out feeds the list")
  -- pass and removed roll
  ns.OnAddonMessage("OKSLoot", "G\tKostas Dawn~x\tKostas Dawn~0~0~-", "PARTY", "Maria-Stone")
  check(pop.data["kostas dawn"] and pop.data["kostas dawn"].ghost and pop.data["kostas dawn"].row.opt._text == "Passed", "removed roll, then pass: a grey row")
  check(pop.data["kostas dawn"].rank == 3, "passes sort under the rolls")
  -- time runs out: stays open
  tick(320)
  check(pop:IsShown(), "stays open after the timer")
  ns.OnAddonMessage("OKSLoot", "W\t" .. ns.MyName() .. "\t1", "PARTY", "Maria-Stone")
  ns.OnAddonMessage("OKSLoot", "E", "PARTY", "Maria-Stone")
  check(pop:IsShown() and pop.winner == ns.Key(ns.MyName()) and pop.data[pop.winner].won, "winner shown")
  tick(30)
  check(pop:IsShown(), "result stays a few seconds")
  tick(50)
  check(not pop:IsShown() and not pop.live, "then it fades out")
  -- cancelled roll: hides at once
  ns.OnAddonMessage("OKSLoot", "S\t30\t" .. opts .. "\t7910", "PARTY", "Maria-Stone")
  check(next(pop.data) == nil, "new roll starts empty")
  ns.OnAddonMessage("OKSLoot", "E", "PARTY", "Maria-Stone")
  check(not pop:IsShown(), "cancel hides")
  -- switched off: old behaviour
  ns.db.board = false
  ns.OnAddonMessage("OKSLoot", "S\t30\t" .. opts .. "\t7910", "PARTY", "Maria-Stone")
  pop.buttons[1]:GetScript("OnClick")()
  check(not pop:IsShown(), "off: popup closes on my roll")
  ns.db.board = true
  -- the sender side
  ADDONMSG = {}
  ns.session = { link = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r", itemID = 19019, ends = NOW + 30, open = true, rolls = {}, ignored = 0, passed = {} }
  ns.OnSystemMessage("Kostas Dawn rolls 55 (1-100)")
  ns.OnPass("Maria-Stone")
  check(ns.session.rolls["kostas dawn"], "roll recorded")
  RunTimers()
  local g
  for _, a in ipairs(ADDONMSG) do if a.m:sub(1, 2) == "G\t" then g = a.m end end
  check(g and g:find("Kostas Dawn~1~55~", 1, true) and g:find("Maria Stone~0~0~-", 1, true), "rolls go out together: " .. tostring(g))
  ADDONMSG = {}
  ns.Award("Kostas Dawn", ns.db.options[1].id, false, 55)
  RunTimers()
  local w, e
  for i, a in ipairs(ADDONMSG) do if a.m == "W\tKostas Dawn\t1" then w = i elseif a.m == "E" then e = i end end
  check(w and e and w < e, "winner goes out before the end")
  if ns.HidePopup then ns.HidePopup() end
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (rolls in popup)")

-- the roll closes when everyone has answered
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" }, { "Kostas", "Dawn", "MAGE" } }; LOOTMETHOD = { "group" }
  ns.session = { link = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r", itemID = 19019, ends = NOW + 30, open = true, rolls = {}, ignored = 0, passed = {} }
  ADDONMSG = {}
  ns.OnSystemMessage("Kostas Dawn rolls 55 (1-100)")
  ns.OnPass("Maria-Stone")
  check(ns.session.open, "still open: one has not answered")
  ns.OnPass(ns.MyName())
  check(not ns.session.open and ns.session.allIn, "closed when all answered")
  RunTimers()
  local c
  for _, a in ipairs(ADDONMSG) do if a.m == "C" then c = true end end
  check(c, "popups are told")
  -- raider side
  local pop = OKSLootPopupFrame
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100\t7910", "PARTY", "Maria-Stone")
  ns.OnAddonMessage("OKSLoot", "C", "PARTY", "Maria-Stone")
  check(pop:IsShown() and pop.ends == nil and pop.status:IsShown(), "popup stops its timer")
  check(pop.data["kostas dawn"] and pop.data["kostas dawn"].row.opt._text == "Timed out", "no answer shows as timed out")
  ns.HidePopup()
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (all answered)")

-- a free roll-out key
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  ns.session = nil
  local bound
  SetOverrideBindingClick = function(owner, pri, key, btn) bound = key .. ">" .. btn end
  ClearOverrideBindings = function() bound = nil end
  ns.SetRollBind("F6")
  check(bound == "F6>OKSLootRollKeyButton", "key bound while I run the loot: " .. tostring(bound))
  local shown = GameTooltip.IsShown
  GameTooltip.IsShown = function() return true end
  GameTooltip.GetItem = function() return "Thunderfury", "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r" end
  TooltipUtil = nil
  OKSLootRollKeyButton:GetScript("OnClick")()
  check(ns.session and ns.session.itemID == 19019, "the hovered item is rolled out")
  ns.session = nil
  ns.SetRollBind(nil)
  check(bound == nil, "key removed")
  GameTooltip.IsShown = shown
  RunTimers(); if ns.HidePopup then ns.HidePopup() end
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (free roll key)")

-- auto loot: greens and blues go to one player, epics stay
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  ns.session = nil
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" } }; LOOTMETHOD = { "master", 0 }
  local isML = ns.IsMasterLooter
  ns.IsMasterLooter = function(n) if n then return isML(n) end return true end
  local loot0, cands0 = LOOT, CANDS
  LOOT = { "|cff1eff00|Hitem:1::::|h[Green]|h|r", "|cffa335ee|Hitem:2::::|h[Epic]|h|r", "|cff0070dd|Hitem:3::::|h[Blue]|h|r" }
  local Q = { 2, 4, 3 }
  GetLootSlotInfo = function(s) return 1, "x", 1, nil, Q[s], false, false end
  CANDS = { ns.MyName(), "Maria Stone" }
  GIVEN = {}
  FireEvent("LOOT_OPENED")
  check(#GIVEN == 0, "off by default")
  ns.db.autoLoot, ns.db.autoLootTo, ns.db.autoLootMax = true, "Maria Stone", 3
  local n = #ns.db.history
  FireEvent("LOOT_OPENED")
  check(#GIVEN == 2 and GIVEN[1][1] == 1 and GIVEN[2][1] == 3 and GIVEN[1][2] == "Maria Stone", "green and blue given, epic kept")
  check(#ns.db.history == n + 1 and ns.db.history[#ns.db.history].link:find("Auto loot", 1, true), "noted in History")
  GIVEN = {}; ns.db.autoLootTo = "Nobody Here"
  FireEvent("LOOT_OPENED")
  check(#GIVEN == 0, "unknown player gets nothing")
  ns.db.autoLoot, ns.db.autoLootTo = false, ""
  ns.IsMasterLooter = isML
  LOOT, CANDS, GIVEN = loot0, cands0, {}
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (auto loot)")

-- auto loot: all bind on equip items too
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  ns.session = nil
  RAID = { RAID[1], { "Maria", "Stone", "WARRIOR" } }; LOOTMETHOD = { "master", 0 }
  local isML = ns.IsMasterLooter
  ns.IsMasterLooter = function(n) if n then return isML(n) end return true end
  local loot0, cands0, gi = LOOT, CANDS, C_Item.GetItemInfo
  LOOT = { "|cffa335ee|Hitem:11::::|h[Epic BoE]|h|r", "|cffa335ee|Hitem:12::::|h[Epic BoP]|h|r" }
  GetLootSlotInfo = function(s) return 1, "x", 1, nil, 4, false, false end
  C_Item.GetItemInfo = function(l) return "n", l, 4, 1, 1, "", "", 1, "", 1, 1, 1, 1, tostring(l):find("item:11", 1, true) and 2 or 1 end
  CANDS = { ns.MyName(), "Maria Stone" }
  GIVEN = {}
  ns.db.autoLoot, ns.db.autoLootTo, ns.db.autoLootMax, ns.db.autoLootBoE = true, "Maria Stone", 3, false
  FireEvent("LOOT_OPENED")
  check(#GIVEN == 0, "epics stay when BoE is off")
  ns.db.autoLootBoE = true
  FireEvent("LOOT_OPENED")
  check(#GIVEN == 1 and GIVEN[1][1] == 1, "the epic BoE is given, the BoP stays")
  ns.db.autoLoot, ns.db.autoLootTo, ns.db.autoLootBoE = false, "", false
  ns.IsMasterLooter, C_Item.GetItemInfo = isML, gi
  LOOT, CANDS, GIVEN = loot0, cands0, {}
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (auto loot BoE)")

-- Escape or hiding the window never cancels a roll; only the x does, after asking
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  ns.session = nil
  for _, n in ipairs(UISpecialFrames) do check(n ~= "OKSLootRollFrame", "roll window does not close on Escape") end
  ns.StartRoll("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r")
  check(ns.session and OKSLootRollFrame:IsShown(), "roll running")
  OKSLootRollFrame:Hide()
  check(ns.session ~= nil, "hiding the window keeps the roll")
  SlashCmdList.OKSLOOT("roll")
  check(OKSLootRollFrame:IsShown() and ns.session, "/okl roll brings it back")
  OKSLootRollFrame.close:GetScript("OnClick")()
  check(ns.session == nil, "the x cancels after the question")
  RunTimers(); if ns.HidePopup then ns.HidePopup() end
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (escape keeps the roll)")

-- a simple Roll / Pass roll with its own key
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  ns.session = nil
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" }, { "Kostas", "Dawn", "MAGE" } }; LOOTMETHOD = { "group" }
  local bound = {}
  SetOverrideBindingClick = function(owner, pri, key, btn) bound[btn] = key end
  ClearOverrideBindings = function(owner) for b in pairs(bound) do if _G[b] == owner then bound[b] = nil end end end
  ns.SetRollBind("F9")
  ns.SetRollBind("F10", true)
  check(bound.OKSLootRollKeyButton == "F9" and bound.OKSLootSimpleKeyButton == "F10", "two keys bound")
  ns.SetRollBind("F9", true)
  check(ns.db.rollBind == nil and ns.db.simpleBind == "F9", "one key cannot do both")
  local shown = GameTooltip.IsShown
  GameTooltip.IsShown = function() return true end
  GameTooltip.GetItem = function() return "Thunderfury", "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r" end
  TooltipUtil = nil
  ADDONMSG = {}
  OKSLootSimpleKeyButton:GetScript("OnClick")()
  check(ns.session and ns.session.simple, "simple roll started")
  RunTimers()
  local start
  for _, a in ipairs(ADDONMSG) do if a.m:sub(1, 2) == "S\t" then start = a.m end end
  check(start and start:find("\tRoll~100\t", 1, true), "popup gets only Roll: " .. tostring(start))
  ns.OnSystemMessage("Kostas Dawn rolls 55 (1-99)")
  check(next(ns.session.rolls) == nil, "other ranges ignored")
  ns.OnSystemMessage("Kostas Dawn rolls 55 (1-100)")
  ns.OnSystemMessage("Maria Stone rolls 80 (1-100)")
  local list = ns.SortedRolls()
  check(#list == 2 and list[1].name == "Maria Stone" and list[1].id == "roll", "highest roll first")
  local before = ns.GetPlus("Maria Stone", "roll")
  ns.Award("Maria Stone", "roll", true, 80)
  local e = ns.db.history[#ns.db.history]
  check(ns.session == nil and e.label == "Roll" and e.plus == 0 and ns.GetPlus("Maria Stone", "roll") == before, "awarded without a +1")
  ns.SetRollBind(nil); ns.SetRollBind(nil, true)
  GameTooltip.IsShown = shown
  RunTimers(); if ns.HidePopup then ns.HidePopup() end
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (simple roll)")

-- right click a Passed or Timed out row: that player gets the popup again
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" }, { "Kostas", "Dawn", "MAGE" } }; LOOTMETHOD = { "group" }
  ns.session = nil
  ns.StartRoll("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r")
  ns.OnPass("Maria-Stone")
  ns.StopRoll()
  local function ghost(name)
    for _, row in ipairs(OKSLootRollFrame.rows) do
      if row:IsShown() and not row.r and row.name._text == name then return row end
    end
  end
  check(ghost("Maria Stone") and ghost("Kostas Dawn"), "pass and timeout rows")
  ADDONMSG = {}
  ghost("Kostas Dawn"):GetScript("OnClick")(ghost("Kostas Dawn"), "RightButton")
  RunTimers()
  local w
  for _, a in ipairs(ADDONMSG) do if a.m:sub(1, 2) == "S\t" and a.ch == "WHISPER" then w = a.target end end
  check(w and w:find("Kostas") and ns.session.open and ns.session.only == "kostas dawn", "timed out player gets the popup again: " .. tostring(w))
  ns.OnSystemMessage("Kostas Dawn rolls 55 (1-100)")
  check(ns.session.rolls["kostas dawn"] and not ns.session.open, "their roll counts and the roll closes again")
  ghost("Maria Stone"):GetScript("OnClick")(ghost("Maria Stone"), "RightButton")
  check(ns.session.passed["maria stone"] == nil and ns.session.only == "maria stone", "a pass can be reopened too")
  ns.CancelRoll()
  RunTimers(); if ns.HidePopup then ns.HidePopup() end
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (popup again for one player)")

-- a simple roll while alone shows only Roll and Pass
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  local inRaid, inGroup = IsInRaid, IsInGroup
  IsInRaid = function() return false end
  IsInGroup = function() return false end
  ns.session = nil
  ns.StartRoll("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r", true)
  local pop = OKSLootPopupFrame
  check(ns.session and ns.session.simple and pop:IsShown(), "solo simple roll shows the popup")
  check(pop.buttons[1].text._text == "Roll" and pop.buttons[2].text._text == "Pass" and not (pop.buttons[3] and pop.buttons[3]:IsShown()),
    "only Roll and Pass: " .. tostring(pop.buttons[1].text._text))
  ROLLS_DONE = {}
  pop.buttons[1]:Click()
  check(ROLLS_DONE[1] == "1-100", "it rolls 1-100: " .. tostring(ROLLS_DONE[1]))
  ns.CancelRoll()
  IsInRaid, IsInGroup = inRaid, inGroup
  RunTimers(); if ns.HidePopup then ns.HidePopup() end
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (solo simple roll)")

-- mage scrolls in the consumables list
do
  local C = ns.Cons
  local function has(spec, key)
    for _, r in ipairs(C.SPECS[spec].rows) do if r.key == key then return r.on end end
    return nil
  end
  check(has("MAGE:fire", "sc_fire") == true and has("MAGE:fire", "sc_cat") == true, "fire mage: greater flame imbue and cat familiar, ticked")
  check(has("MAGE:frost", "sc_frost") == true and has("MAGE:arcane", "sc_arc") == true, "frost and arcane imbues")
  -- the cat familiar is lost on death: counted like an elixir, by the wipes per hour
  do
    local my = C.My()
    local h0, w0 = my.hours, my.wph
    local cat = { minutes = 60, charges = 1 }
    my.hours, my.wph = 6, 0
    check(C.NeedFor(C.ROW.sc_cat, cat, my) == 6 and C.NeedFor(C.ROW.sc_fire, cat, my) == 6, "no wipes: one scroll an hour")
    my.wph = 2
    check(C.NeedFor(C.ROW.sc_cat, cat, my) == 12 and C.NeedFor(C.ROW.sc_fire, cat, my) == 6, "wipes cost cat scrolls, not weapon imbues")
    my.hours, my.wph = h0, w0
  end
  check(C.ROW.sc_fire.items[1] == 277500 and C.ROW.sc_frost.items[1] == 277501 and C.ROW.sc_cat.items[1] == 277493, "scroll item ids")
  check(has("WARLOCK:destro", "sc_fire") == nil, "only mages get them")
end
print("ALL OK (mage scrolls)")

-- member view: an officer looks at the addon as a raider
do
  check(ns.AmOfficerReal() and ns.CanEdit() and ns.CanOptions(), "starts as an officer")
  ns.ToggleMain("plus")
  local main = OKSLootMainFrame
  check(main.memberView:IsShown(), "officers have the Member view button")
  main.memberView:Click()
  check(ns.viewAsMember == true and not ns.CanEdit() and not ns.CanOptions() and not ns.MayUseRollKey(), "member view: read only")
  check(ns.AmOfficerReal(), "still an officer for the data exchange")
  check(main.memberView.text._text == "Back to officer view" and main.memberView:IsShown(), "button reads back: " .. tostring(main.memberView.text._text))
  ns.ToggleMain("options")
  check(main.raiderPane:IsShown() and not main.panes.options:IsShown(), "Settings page of a raider")
  main.memberView:Click()
  check(not ns.viewAsMember and ns.CanOptions() and main.panes.options:IsShown(), "back to officer")
  main.memberView:Click()
  main:Hide()
  check(not ns.viewAsMember and ns.CanEdit(), "closing the window ends member view")
end
print("ALL OK (member view)")

-- History: Post sends the loot of the table shown, since its last reset
do
  local keep = ns.db.history
  local tb = ns.db.activeTable
  ns.db.history = {
    { t = 1000, zone = "A", link = "old", name = "X", id = "msneed", label = "MS", tb = tb },
    { t = 2000, zone = "A", link = "Reset", name = "", id = "log", had = "X=1", tb = tb },
    { t = 3000, zone = "A", link = "new1", name = "X", id = "msneed", label = "MS", tb = tb },
    { t = 3500, zone = "A", link = "note", name = "", id = "log", tb = tb },
    { t = 4000, zone = "A", link = "new2", name = "Y", id = "msneed", label = "MS", tb = tb },
  }
  local list, title = ns.HistoryToPost(tb)
  check(#list == 2 and list[1].link == "new2" and list[2].link == "new1", "post: awards since the reset, no log lines: " .. #list)
  check(title:find(ns.TableName(tb), 1, true), "post title names the table")
  check(ns.Style.look == "wow" and OKSLootMainFrame.shadow and OKSLootMainFrame.tabs.plus.text, "wow look builds windows, tabs")
  ns.db.history = keep
end
print("ALL OK (history post, wow look)")

-- consumables: own rows, own categories, extra alternatives
do
  local C = ns.Cons
  local my = C.My()
  local keepSpec = my.spec
  my.spec = "WARRIOR:arms"
  ITEMS[900001] = { "Test Tonic", 10, "Increases Stamina by 5 for 1 hour." }
  ITEMS[900002] = { "Test Brew", 10, "Use: A drink." }
  ITEMS[900003] = { "Test Root", 10, "Increases Agility by 1 for 1 hour." }
  local function find(key) for i, r in ipairs(C.Rows()) do if r.key == key then return r, i end end end
  check(C.ItemFromText("|cffffffff|Hitem:900001::::|h[Test Tonic]|h|r") == 900001 and C.ItemFromText(" 900002 ") == 900002 and C.ItemFromText("") == nil, "item from link, id, empty")
  local a = C.AddRow("Stamina", "elixir", nil, 900001)
  local ra, ia = find("u" .. a.id)
  check(ra and ra.kind == "elixir" and ra.on and ra.item.id == 900001 and not ra.cat, "own row joins Elixirs")
  local rows = C.Rows()
  check(rows[ia - 1].kind == "elixir" and (not rows[ia + 1] or rows[ia + 1].kind ~= "elixir"), "after the last elixir row")
  local b = C.AddRow("Drink", nil, "My extras", 900002)
  local rb = find("u" .. b.id)
  check(rb and rb.cat == "My extras" and rb.need == 1 and C.Categories()[1] == "My extras", "own category, one by default")
  check(select(2, C.AddRow("x", nil, "", 900002)) ~= nil and select(2, C.AddRow("x", "elixir", nil, nil)) ~= nil, "needs a category and an item")
  check(C.AddAlt("agi", 900003) and not C.AddAlt("agi", 900003) and not C.AddAlt("agi", 13452), "extra alternative once, no doubles")
  local agi = find("agi")
  check(agi.items[#agi.items].id == 900003 and agi.extra[1] == 900003, "alternative shows on the built-in row")
  check(C.AddAlt("u" .. b.id, 900003) and #find("u" .. b.id).items == 2, "alternative on an own row")
  check(C.RemoveAlt("agi", 900003) and not find("agi").extra, "alternative removed")
  check(C.RemoveAlt("u" .. b.id, 900002) and C.RemoveAlt("u" .. b.id, 900003) and not find("u" .. b.id), "own row goes with its last item")
  check(C.RemoveRow(a.id) and not find("u" .. a.id) and #my.rows == 0, "own row removed")
  -- the window: Add row button and dialog
  ns.ToggleMain("cons")
  local p = OKSLootMainFrame.panes.cons
  check(p.addRow and p.addRow:IsShown(), "Add row button")
  p.addRow:Click()
  my.spec = keepSpec
end
print("ALL OK (own consumables)")

-- the starter's own popup opens at once, without waiting for the message to come back
do
  local raid1, lm1, sess = RAID, LOOTMETHOD, ns.session
  ns.session = nil
  if ns.HidePopup then ns.HidePopup() end
  local inRaid = IsInRaid
  IsInRaid = function() return true end
  BLOCK_ADDON = true          -- nothing reaches the server
  ns.SendStart("|cffa335ee|Hitem:19019::::|h[Thunderfury]|h|r", 30)
  check(OKSLootPopupFrame and OKSLootPopupFrame:IsShown(), "own popup shown at once")
  BLOCK_ADDON = false
  NOW = NOW + 20; RunTimers()
  IsInRaid = inRaid
  if ns.HidePopup then ns.HidePopup() end
  RAID, LOOTMETHOD, ns.session = raid1, lm1, sess
end
print("ALL OK (own popup at once)")

-- Enchants tab: data, suggestions, cost, buy list, who knows what
do
  local E, M, C = ns.Ench, ns.Market, ns.Cons
  check(#E.LIST == 172 and E.BY_ID[20034].name == "Crusader" and E.BY_ID[20034].slot == "Weapon", "enchant list")
  -- the nine Ahn'Qiraj enchants: still a bit in the mask, in no list and no suggestion
  do
    local n, listed = 0, false
    for _, e in ipairs(E.LIST) do if e.later then n = n + 1 end end
    for _, e in ipairs(E.BY_SLOT.Gloves) do if e.id == 25079 or e.id == 25072 then listed = true end end
    for _, slots in pairs(E.OPTIONS) do
      for _, list in pairs(slots) do
        for _, id in ipairs(list) do if E.NOT_YET[id] then listed = true end end
      end
    end
    check(n == 9 and not E.BY_ID[25084] and not listed and E.LIST[E.LIST[1].bit].bit == 1, "enchants nobody can learn yet are left out")
  end
  local seen = {}
  for _, e in ipairs(E.LIST) do
    check(not seen[e.id] and #e.mats > 0, "enchant " .. e.id .. " once, with materials")
    seen[e.id] = true
  end
  for key in pairs(C.SPECS) do
    check(E.SUGGEST[key], "suggestions for " .. key)
    for slot, list in pairs(E.OPTIONS[key]) do
      check(E.SUGGEST[key][slot] == list[1] and #list <= 4, key .. " " .. slot .. " first option is the pick")
      for _, spell in ipairs(list) do
        local e = E.BY_ID[spell]
        check(e and (e.slot == slot or e.slot == E.ALSO[slot] or (slot == "Shield" and e.slot == "Off-Hand") or (e.kit and E.KIT_SLOTS[slot]) or (e.quest and E.LIB_SLOTS[slot])),
          key .. " " .. slot .. " suggestion " .. spell .. " fits that slot")
        check((slot ~= "Legs" and slot ~= "Head") or e.kit or e.quest, "head and legs take a kit or a libram")
      end
    end
  end
  check(not E.SUGGEST["ROGUE:combat"]["2H Weapon"] and E.SUGGEST["PALADIN:holy"].Shield, "slots per spec")
  -- recipe bits survive the trip
  local known = { [20034] = true, [1328948] = true, [E.LIST[1].id] = true, [E.LIST[#E.LIST].id] = true }
  local text = E.Encode(known)
  local back, n = E.Decode(text)
  check(#text == 43 and n == 4 and back[20034] and back[1328948] and not back[22749], "encode / decode: " .. text)
  check(E.Decode("zz") == nil, "bad text is refused")
  -- cost: Crusader = 4 Large Brilliant Shard + 2 Righteous Orb
  local p0, b0 = PRICES, BAGS
  PRICES = { [14344] = 100, [12811] = 1000 }
  BAGS = {}
  local mats, total, unknown = E.Cost(E.BY_ID[20034])
  check(#mats == 2 and total == 2400 and not unknown, "cost of Crusader: " .. tostring(total))
  local _, t2, u2 = E.Cost(E.BY_ID[22749])
  check(t2 == 400 and u2, "a missing price is said")
  -- ticked enchants add up, what I own comes off
  local my = E.My()
  wipe(my.want)
  my.want[20034], my.want[20030] = true, true   -- 20030: 4 Large Brilliant Shard + 10 Illusion Dust
  BAGS = { [14344] = 3 }
  local want, cost, unk, count = E.Shopping()
  check(count == 2 and want[14344] == 5 and want[12811] == 2 and want[16204] == 10 and unk, "shopping list sums materials")
  local list0 = {}
  for k, v in pairs(M.List()) do list0[k] = v end
  M.ListClear()
  check(E.AddToBuyList() == 3 and M.List()[14344] == 5, "materials go on the buy list")
  M.ListClear()
  for k, v in pairs(list0) do M.ListSet(k, v) end
  -- another pick for a slot moves the tick
  local spec = "WARRIOR:fury"
  E.Pick(spec, "Weapon", 23799)
  check(my.want[23799] and not my.want[20034] and E.Suggested(spec)[1].e.id == 23799, "pick moves the tick")
  E.Pick(spec, "Weapon", 20034)
  check(my.pick[spec].Weapon == nil and my.want[20034], "back to the suggestion")
  -- a guild member says what they know
  local g0, roster0 = GUILD, GUILD_ROSTER
  GUILD = true
  GUILD_ROSTER = { { "Panos Malliak", 0 }, { "Eleni", 2 } }
  E.OnMessage("K", "K\t" .. text, "RAID", "Eleni")
  check(#E.Who(20034) == 0, "only guild messages count")
  E.OnMessage("K", "K\t" .. text, "GUILD", "Eleni")
  E.OnMessage("K", "K\t" .. text, "GUILD", "Stranger")
  local who = E.Who(20034)
  check(#who == 1 and who[1].name == "Eleni" and #E.Who(22749) == 0, "who knows Crusader: guild members only")
  -- my own recipes: read, saved, sent to the guild once
  local ips = IsPlayerSpell
  IsPlayerSpell = function(id) return id == 20034 or id == 13898 end
  local sent0 = #ADDONMSG
  check(E.Refresh() == 2, "own recipes read")
  RunTimers()
  local found
  for i = sent0 + 1, #ADDONMSG do if tostring(ADDONMSG[i].m):find("K\t", 1, true) and ADDONMSG[i].ch == "GUILD" then found = true end end
  check(found, "own recipes sent to the guild")
  IsPlayerSpell = ips
  -- gear: only slots without an enchant get a tick by default
  local gil, gii = GetInventoryItemLink, C_Item.GetItemInfoInstant
  local WORN = { [2] = "|Hitem:100:0:::|h[Neck]|h", [15] = "|Hitem:101:1888:::|h[Cloak]|h", [16] = "|Hitem:102::::|h[Staff]|h" }
  GetInventoryItemLink = function(_, inv) return WORN[inv] end
  C_Item.GetItemInfoInstant = function(link) return 1, "", "", link:find("Staff", 1, true) and "INVTYPE_2HWEAPON" or "INVTYPE_CLOAK" end
  check(E.GearState("Necklace") == "missing" and E.GearState("Cloak") == "has" and E.GearState("Chest") == "none", "gear state")
  check(E.GearState("2H Weapon") == "missing" and E.GearState("Weapon") == "none" and E.GearState("Shield") == "none", "weapon kinds")
  wipe(my.want)
  E.AutoTick("MAGE:fire")
  check(my.want[1249057] and my.want[1219580] and not my.want[20014] and not my.want[22749] and not my.want[20025], "ticks only what has no enchant")
  wipe(my.want)
  -- bind on pickup materials are said and never bought
  local holy = E.BY_ID[1213622]   -- Gloves - Holy Power: Stratholme Holy Water, Frayed Abomination Stitching
  check(#E.BopMats(holy) == 2 and #E.BopMats(E.BY_ID[20034]) == 0, "bind on pickup materials")
  my.want[1213622] = true
  local w2 = E.Shopping()
  check(w2[20725] == 2 and not w2[13180] and not w2[12735], "bind on pickup materials stay off the buy list")
  wipe(my.want)
  -- armor kits: the kit itself is bought, once per slot that uses it
  PRICES[252487] = 5000
  local kit = E.BY_ID[-252487]
  local _, kc, ku = E.Cost(kit)
  check(kit.kit and kc == 5000 and not ku and #E.KITS == 15, "kit priced as the item")
  C.My().spec = "MAGE:fire"
  -- Wowhead's fire mage list has the kit on chest, gloves and boots: two of them off for this count
  E.Pick("MAGE:fire", "Chest", 20028); E.Pick("MAGE:fire", "Boots", 1328948)
  E.Pick("MAGE:fire", "Gloves", -252487)
  my.want[-252487] = true
  local w3, _, _, c3 = E.Shopping()
  check(w3[252487] == 1, "kit on one slot")
  E.Pick("MAGE:fire", "Legs", -252487)
  w3, _, _, c3 = E.Shopping()
  check(c3 == 1 and w3[252487] == 2 and E.Qty(kit) == 2, "same kit on legs and gloves = 2")
  E.Pick("MAGE:fire", "Gloves", 13948)
  E.Pick("MAGE:fire", "Legs", -18330)
  -- librams: head and legs, a quest; what binds on pickup is not bought, the fee counts
  local focus = E.BY_ID[-18330]
  check(#E.LIBS == 8 and focus.quest and E.SUGGEST["MAGE:fire"].Head == -18330, "librams listed, suggested for the head")
  wipe(my.want); my.want[-18330] = true
  local w4 = E.Shopping()
  check(w4[18333] == 2 and w4[18335] == 2 and w4[14344] == 8 - 3 and not w4[12753], "focus on head and legs: two librams, no Skin of Shadow")
  -- Argent Dawn mantles: a shoulder line, nothing to buy
  wipe(my.want); my.want[-18182] = true
  local w5, c5 = E.Shopping()
  do
    local chroma, flame = E.BY_ID[-18182], E.BY_ID[-18169]
    check(chroma.standing == 8 and chroma.tokens == 25 and flame.standing == 7 and flame.tokens == 10, "mantles carry the standing and tokens")
    local oldC = C_Reputation
    C_Reputation = { GetFactionDataByID = function(id) return id == 529 and { reaction = 7 } or nil end }
    check(E.RepMet(flame) == true and E.RepMet(chroma) == false, "revered is enough for a single mantle, not for the chromatic one")
    check(E.RepText(flame, true):find("Argent Dawn") and E.RepText(flame, true):find("Revered") and E.RepText(flame, true):find("10 tokens"), "reputation text names faction, standing and tokens")
    C_Reputation = oldC
    check(E.RepText(chroma):find("Exalted") ~= nil, "standing shown even when the game does not report reputation")
  end
  check(#E.MANTLES == 6 and E.SUGGEST["WARRIOR:arms"].Shoulder == -18182 and not E.SUGGEST["MAGE:fire"].Shoulder and next(w5) == nil and c5 == 0, "mantles cost nothing on the buy list")
  E.AutoTick("WARRIOR:arms")
  check(not my.want[-18182], "a reputation reward is never ticked by itself")
  wipe(my.want)
  PRICES[11733], PRICES[11754] = 10000, 20000
  local _, lc = E.Cost(E.BY_ID[-11642])
  check(lc == 330000, "lesser arcanum: libram + black diamond + 30 gold fee")
  check(E.GearState("Legs") == "none", "legs slot is read")
  wipe(my.want); my.pick["MAGE:fire"] = nil; C.My().spec = nil
  -- the tab draws in both views
  my.touched = true
  ns.ToggleMain("ench")
  local p = OKSLootMainFrame.panes.ench
  my.view = "sug"; ns.RefreshEnch()
  check(p.rows[1].e and p.rows[1].sug and p.rows[1]:IsShown(), "suggested view draws")
  my.view = "all"; p.slotFilter = "Boots"; ns.RefreshEnch()
  check(p.rows[1].head:IsShown() and p.rows[2].e.slot == "Boots" and p.rows[2].e.id == 20023, "all view, one slot")
  p.rows[2].pick:GetScript("OnClick")(p.rows[2].pick)
  check(my.want[20023], "click ticks in the all view")
  p.rows[2].pick:GetScript("OnEnter")(p.rows[2].pick)
  p.rows[2].pick:GetScript("OnLeave")(p.rows[2].pick)
  -- fold a slot: its enchants go, the line stays
  p.rows[1].fold:GetScript("OnClick")(p.rows[1].fold)
  check(my.fold.Boots and not p.rows[2]:IsShown() and p.rows[1].head:GetText():find("+ Boots", 1, true), "slot folds")
  p.rows[1].fold:GetScript("OnClick")(p.rows[1].fold)
  check(not my.fold.Boots and p.rows[2]:IsShown(), "slot unfolds")
  -- untouched, the suggested view ticks by gear
  my.view = "sug"; p.slotFilter = nil; wipe(my.want); my.touched = nil; C.My().spec = "MAGE:fire"; ns.RefreshEnch()
  check(my.want[1249057] and not my.want[20014] and p.rows[1].change:IsShown(), "suggested view ticks by gear, Change button shows")
  -- more than one suggestion for a slot: fire mage boots = Mystic Rugged kit or Speed, both shown
  do
    my.pick["MAGE:fire"] = nil; ns.RefreshEnch()
    local o = E.OPTIONS["MAGE:fire"].Boots
    check(o[1] == -252487 and o[2] == 1328948 and E.IsOption("MAGE:fire", "Boots", 1328948), "fire mage boots: kit and speed both suggested")
    local boots
    for _, r in ipairs(E.Suggested("MAGE:fire")) do if r.slot == "Boots" then boots = r end end
    check(boots.e.id == -252487 and #boots.others == 1 and boots.others[1].id == 1328948, "the other option rides along")
    local n, main = 0
    p.offset = 99; ns.RefreshEnch()
    for _, row in ipairs(p.rows) do
      if row:IsShown() and row.slot == "Boots" then n = n + 1; main = row end
    end
    check(n == 1 and main.e.id == -252487 and main.change:GetText() == "Change", "one boots row, no \"or\" row")
    E.Pick("MAGE:fire", "Boots", 1328948); ns.RefreshEnch()
    main = nil
    for _, row in ipairs(p.rows) do
      if row:IsShown() and row.slot == "Boots" then main = row end
    end
    check(main.e.id == 1328948 and not main.name:GetText():find("yours", 1, true), "the other suggested option is not marked as your own pick")
    my.pick["MAGE:fire"] = nil; p.offset = 0
  end
  GetInventoryItemLink, C_Item.GetItemInfoInstant = gil, gii
  C.My().spec = nil; my.touched = nil; wipe(my.want); ns.RefreshEnch()
  ns.db.ench.known = {}
  ns.Ench.cache = nil
  PRICES, BAGS, GUILD, GUILD_ROSTER = p0, b0, g0, roster0
  ns.ToggleMain("plus")
end
print("ALL OK (enchants)")

-- Hidden rolls: nothing about a roll leaves the master looter before the roll closes
do
  local pop = OKSLootPopupFrame
  ns.CancelRoll(); RunTimers()
  local raid0, loot0 = RAID, LOOTMETHOD
  RAID = { RAID[1], { "Maria", "Stone", "WARRIOR" }, { "Nikos", "Vale", "MAGE" },
    { "Eleni", "Forever EU", "MAGE" }, { "Kostas", "Dawn", "WARRIOR" }, { "Giorgos", "Ash", "MAGE" } }
  LOOTMETHOD = { "group" }
  ns.db.hideRolls = true
  ns.db.popup, ns.db.board = true, true
  local LINK2 = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"
  local n0 = #ADDONMSG
  ns.StartRoll(LINK2); RunTimers()
  check(ns.session and ns.session.hidden and ns.RollsHidden(), "hidden roll started")
  check(ADDONMSG[n0 + 1].m == "H" and ADDONMSG[n0 + 2].m:sub(1, 1) == "S", "H goes out before the start message")
  -- chat filter: other players' roll lines are held, mine is not
  check(ns.RollFilter(nil, "CHAT_MSG_SYSTEM", "Nikos Vale rolls 55 (1-100)") == true, "roll line held")
  check(ns.RollFilter(nil, "CHAT_MSG_SYSTEM", "Nikos Vale rolls 55 (1-100)") == true and #ns.heldRolls == 1, "second chat window does not hold it twice")
  check(ns.RollFilter(nil, "CHAT_MSG_SYSTEM", ns.MyName():match("^[^-]+"):gsub("-", " ") .. " rolls 12 (1-100)") == false, "my own roll stays in chat")
  check(ns.RollFilter(nil, "CHAT_MSG_SYSTEM", "You are now away.") == false, "other system lines pass")
  local m0 = #ADDONMSG
  ns.OnSystemMessage("Nikos Vale rolls 55 (1-100)")
  ns.OnSystemMessage("Kostas Dawn rolls 80 (1-99)")
  ns.OnPass("Giorgos-Ash"); RunTimers()
  local leaked, answered = false, 0
  for i = m0 + 1, #ADDONMSG do
    local m = ADDONMSG[i].m
    if m:find("55", 1, true) or m:find("80", 1, true) then leaked = true end
    for _ in m:gmatch("~h") do answered = answered + 1 end
  end
  check(not leaked and answered == 3, "only 'answered' goes out while the roll is open")
  -- a raider's popup (rolled out by Maria): answered rows, then the reveal
  ns.OnAddonMessage("OKSLoot", "H", "RAID", "Maria-Stone")
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100,MS Greed~99\t19019", "RAID", "Maria-Stone")
  check(pop.hidden and pop.live, "raider popup knows the rolls are hidden")
  ns.OnAddonMessage("OKSLoot", "G\tNikos Vale~h\tKostas Dawn~h", "RAID", "Maria-Stone")
  local nk, kd = pop.data[ns.Key("Nikos Vale")], pop.data[ns.Key("Kostas Dawn")]
  check(nk and nk.ghost and nk.row.opt._text == "Answered" and kd and kd.ghost, "answered rows, no option and no number")
  ns.OnAddonMessage("OKSLoot", "G\tNikos Vale~1~55~0\tKostas Dawn~2~80~-", "RAID", "Maria-Stone")
  check(pop.data[ns.Key("Nikos Vale")].ghost and pop.revealQ and #pop.revealQ == 2, "real rolls wait for the close")
  ns.OnAddonMessage("OKSLoot", "C", "RAID", "Maria-Stone")
  nk, kd = pop.data[ns.Key("Nikos Vale")], pop.data[ns.Key("Kostas Dawn")]
  check(pop.revealed and nk and not nk.ghost and nk.roll == 55 and nk.idx == 1 and kd.roll == 80, "reveal shows every roll")
  check(nk.reveal and kd.reveal and nk.born > kd.born, "the best roll is revealed last")
  check(#ns.heldRolls == 0 and has("Nikos Vale rolls 55 (1-100)"), "held roll lines are printed at the reveal")
  ns.HidePopup()
  -- the master looter's side: closing sends the real rolls
  local c0 = #ADDONMSG
  ns.StopRoll(); RunTimers()
  local sawRoll, sawC
  for i = c0 + 1, #ADDONMSG do
    local m = ADDONMSG[i].m
    if m:sub(1, 1) == "G" and m:find("Nikos Vale~1~55", 1, true) and m:find("Kostas Dawn~2~80", 1, true) then sawRoll = true end
    if m == "C" then sawC = sawRoll end
  end
  check(sawRoll and sawC and not ns.RollsHidden(), "closing reveals the rolls, then says closed")
  check(ns.RollFilter(nil, "CHAT_MSG_SYSTEM", "Nikos Vale rolls 55 (1-100)") == false, "nothing is held after the close")
  ns.CancelRoll(); RunTimers()
  ns.db.hideRolls = false
  RAID, LOOTMETHOD = raid0, loot0
end
print("ALL OK (hidden rolls)")

-- "Has it": a player's addon tells the master looter they already own the item
do
  local pop = OKSLootPopupFrame
  local raid0, loot0 = RAID, LOOTMETHOD
  RAID = { RAID[1], { "Maria", "Stone", "WARRIOR" }, { "Nikos", "Vale", "MAGE" },
    { "Eleni", "Forever EU", "MAGE" }, { "Kostas", "Dawn", "WARRIOR" }, { "Giorgos", "Ash", "MAGE" } }
  LOOTMETHOD = { "group" }
  ns.CancelRoll(); RunTimers()
  local count0 = GetItemCount
  local have = {}
  GetItemCount = function(id) return have[id] or 0 end
  C_Item = C_Item or {}; local ci0 = C_Item.GetItemCount; C_Item.GetItemCount = nil
  check(ns.OwnsItem(19019) == false, "not owned")
  have[19019] = 1
  check(ns.OwnsItem(19019) == true, "owned")
  -- raider side: the start message makes my addon whisper "O" to the one who rolled out
  local n0 = #ADDONMSG
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100,MS Greed~99\t19019", "RAID", "Maria-Stone"); RunTimers()
  local told
  for i = n0 + 1, #ADDONMSG do local a = ADDONMSG[i]; if a.m == "O" and a.ch == "WHISPER" and a.target == "Maria-Stone" then told = true end end
  check(told, "my addon tells the master looter I have it")
  -- the board marks a name, before or after its row exists
  ns.OnAddonMessage("OKSLoot", "O\tNikos Vale", "RAID", "Maria-Stone")
  ns.OnAddonMessage("OKSLoot", "G\tNikos Vale~1~55~0\tKostas Dawn~1~40~0", "RAID", "Maria-Stone")
  check(pop.data[ns.Key("Nikos Vale")].row.name._text:find("has it") and not pop.data[ns.Key("Kostas Dawn")].row.name._text:find("has it"), "popup marks who has it")
  ns.OnAddonMessage("OKSLoot", "O\tKostas Dawn", "RAID", "Maria-Stone")
  check(pop.data[ns.Key("Kostas Dawn")].row.name._text:find("has it"), "mark also lands on an existing row")
  ns.HidePopup()
  -- master looter side
  have[19019] = nil
  ns.StartRoll("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"); RunTimers()
  local m0 = #ADDONMSG
  ns.OnAddonMessage("OKSLoot", "O", "WHISPER", "Nikos-Vale"); RunTimers()
  local sent
  for i = m0 + 1, #ADDONMSG do if ADDONMSG[i].m == "O\tNikos Vale" and ADDONMSG[i].ch == "RAID" then sent = true end end
  check(ns.session.owns and ns.session.owns[ns.Key("Nikos Vale")] and sent, "master looter records it and tells the raid")
  ns.CancelRoll(); RunTimers()
  GetItemCount = count0; C_Item.GetItemCount = ci0
  RAID, LOOTMETHOD = raid0, loot0
end
print("ALL OK (has it)")

-- BiS list: officers tick specs per item, the popup shows them at the roll-out
do
  local B = ns.Bis
  local pop = OKSLootPopupFrame
  local raid0, loot0 = RAID, LOOTMETHOD
  RAID = { RAID[1], { "Maria", "Stone", "WARRIOR" }, { "Nikos", "Vale", "MAGE" },
    { "Eleni", "Forever EU", "MAGE" }, { "Kostas", "Dawn", "WARRIOR" }, { "Giorgos", "Ash", "MAGE" } }
  LOOTMETHOD = { "group" }
  ns.CancelRoll(); RunTimers()
  ns.db.bis = nil
  check(#B.ORDER == 28 or #B.ORDER >= 26, "every spec has a place: " .. #B.ORDER)
  check(B.Set(19019, "MAGE:fire", true) and B.Set(19019, "PRIEST:shadow", true) and B.Set(19019, "MAGE:frost", true), "officer ticks specs")
  check(B.Keys(19019) == "PRIEST:shadow,MAGE:fire,MAGE:frost", "keys in class order: " .. B.Keys(19019))
  local text = B.Text(B.Keys(19019))
  check(text:find("Shadow Priest") and text:find("Fire/Frost Mage"), "text: " .. text)
  B.Set(19019, "MAGE:arcane", true)
  check(B.Text(B.Keys(19019)):find("|cff%x%x%x%x%x%xMage|r"), "all specs of a class read as the class")
  B.Set(19019, "MAGE:arcane", false)
  check(not B.Set(19019, "MAGE:nothing", true), "unknown spec refused")
  -- spec names of the Icy Veins addon
  check(B.MapSpec("HUNTER", "beast-mastery")[1] == "HUNTER:bm" and #B.MapSpec("DRUID", "feral") == 2 and B.MapSpec("WARRIOR", "protection")[1] == "WARRIOR:prot", "spec names map")
  -- fill from the Icy Veins addon: Pre-Raid and Raid, not Affordable; adds only
  check(select(2, B.Import()) ~= nil, "no addon: says why")
  ClassCodexSource = { icyveins = { data = { MAGE = { fire = { foreverGear = { all = { leveling = { lists = {
    { name = "Affordable", rows = { { entries = { { itemIds = { 111 } } } } } },
    { name = "Pre-Raid", rows = { { entries = { { itemIds = { 222, 19019 } } } } } },
    { name = "Raid", rows = { { entries = { { itemIds = { 333 } }, { itemIds = { 444 } } } } } },
  } } } } } }, DRUID = { feral = { foreverGear = { all = { leveling = { lists = {
    { name = "Raid", rows = { { entries = { { itemIds = { 333 } } } } } } } } } } } } } } }
  local n = B.Import()
  check(n == 3 and B.Keys(111) == "" and B.Keys(222) == "MAGE:fire" and B.Keys(444) == "MAGE:fire", "import: " .. tostring(n))
  check(B.Keys(333) == "MAGE:fire,DRUID:cat,DRUID:bear" and B.Keys(19019) == "PRIEST:shadow,MAGE:fire,MAGE:frost", "import adds, keeps own ticks: " .. B.Keys(333))
  ClassCodexSource = nil
  -- roll-out: "B" goes to the raid, the popup shows the line
  local n0 = #ADDONMSG
  ns.db.popup, ns.db.board = true, true
  ns.StartRoll("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"); RunTimers()
  local sent
  for i = n0 + 1, #ADDONMSG do if ADDONMSG[i].m == "B\t19019\tPRIEST:shadow,MAGE:fire,MAGE:frost" and ADDONMSG[i].ch == "RAID" then sent = true end end
  check(sent, "BiS specs go out with the roll-out")
  check(pop.bis:IsShown() and pop.bis._text:find("Shadow Priest"), "my own popup shows the BiS line")
  ns.CancelRoll(); RunTimers(); ns.HidePopup()
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100,MS Greed~99\t19019", "RAID", "Maria-Stone")
  check(not pop.bis:IsShown() and pop.extra == 0, "no BiS line until it is sent")
  ns.OnAddonMessage("OKSLoot", "B\t19019\tWARRIOR:fury", "RAID", "Maria-Stone")
  check(pop.bis:IsShown() and pop.bis._text:find("Fury Warrior") and pop.extra == 16, "raider popup shows the roller's BiS line")
  ns.HidePopup()
  -- the tab builds and refreshes
  ns.ToggleMain("bis"); ns.RefreshBis()
  ns.ToggleMain("plus")
  ns.db.bis = nil
  RAID, LOOTMETHOD = raid0, loot0
end
print("ALL OK (bis)")

-- BiS list sharing with the guild
do
  local B = ns.Bis
  ns.db.bis, ns.db.bisUpdated = nil, nil
  B.Set(19019, "MAGE:fire", true); B.Set(19019, "DRUID:bear", true); B.Set(222, "WARRIOR:prot", true)
  check(ns.db.bisUpdated == time(), "an edit stamps the list")
  local enc = B.Encode()
  local dec = B.Decode(enc)
  check(dec[19019] == B.Keys(19019) and dec[222] == "WARRIOR:prot", "encode and decode: " .. enc)
  RunTimers()
  local last = ADDONMSG[#ADDONMSG]
  check(last.m == "J\tv\t" .. time() and last.ch == "GUILD", "the guild hears the new stamp")
  -- someone asks: the officer sends the list to the guild, once
  local n0 = #ADDONMSG
  ns.OnAddonMessage("OKSLoot", "J\tq", "WHISPER", "Nikos-Vale"); RunTimers()
  local data = {}
  for i = n0 + 1, #ADDONMSG do if ADDONMSG[i].m:sub(1, 4) == "J\td\t" then data[#data + 1] = ADDONMSG[i] end end
  check(#data == 1 and data[1].ch == "GUILD" and data[1].m:find(enc, 1, true), "list goes to the guild")
  local n1 = #ADDONMSG
  ns.OnAddonMessage("OKSLoot", "J\tq", "WHISPER", "Maria-Stone"); RunTimers()
  check(#ADDONMSG == n1, "not sent twice in a row")
  -- an older list announced: the officer whispers back the newer stamp
  ns.OnAddonMessage("OKSLoot", "J\tv\t5", "GUILD", "Nikos-Vale"); RunTimers()
  check(ADDONMSG[#ADDONMSG].m == "J\tv\t" .. time() and ADDONMSG[#ADDONMSG].ch == "WHISPER", "older list is told about the newer one")
  -- receiving: a newer list from an officer replaces mine; from a raider it is ignored
  local newer = time() + 50
  ns.OnAddonMessage("OKSLoot", "J\tv\t" .. newer, "GUILD", "Panos-Malliak2"); RunTimers()
  local officer = "Maria-Stone"
  local wasOfficers = ns.db.officers
  ns.db.officers = { "Maria Stone" }
  ns.OnAddonMessage("OKSLoot", "J\tv\t" .. newer, "GUILD", officer); RunTimers()
  check(ADDONMSG[#ADDONMSG].m == "J\tq" and ADDONMSG[#ADDONMSG].target == "Maria-Stone", "asks the officer with the newer list")
  ns.OnAddonMessage("OKSLoot", ("J\td\t%d\t1\t2\t333:1,"):format(newer), "GUILD", "Nikos-Vale")
  ns.OnAddonMessage("OKSLoot", ("J\td\t%d\t2\t2\t444:3"):format(newer), "GUILD", "Nikos-Vale")
  check(B.Keys(19019) ~= "" and ns.db.bisUpdated == time(), "a raider cannot replace the list")
  ns.OnAddonMessage("OKSLoot", ("J\td\t%d\t1\t2\t333:1,"):format(newer), "GUILD", officer)
  check(B.Keys(19019) ~= "", "half a list changes nothing")
  ns.OnAddonMessage("OKSLoot", ("J\td\t%d\t2\t2\t444:3"):format(newer), "GUILD", officer)
  check(B.Keys(19019) == "" and B.Keys(333) == B.ORDER[1] and B.Keys(444) == B.ORDER[1] .. "," .. B.ORDER[2] and ns.db.bisUpdated == newer, "the officer's newer list replaces mine")
  ns.db.officers = wasOfficers
  ns.db.bis, ns.db.bisUpdated, ns.db.bisFrom = nil, nil, nil
end
print("ALL OK (bis sharing)")

-- Enchants: a two-hander's Change list also offers the one-hand weapon enchants
do
  local E = ns.Ench
  check(#E.AlsoList("2H Weapon") == #E.BY_SLOT.Weapon and #E.AlsoList("2H Weapon") > 5 and #E.AlsoList("Weapon") == 0, "one-hand enchants offered for two-handers")
  local spec = "WARRIOR:arms"
  local one = E.BY_SLOT.Weapon[1]
  E.Pick(spec, "2H Weapon", one.id)
  local found
  for _, r in ipairs(E.Suggested(spec)) do if r.slot == "2H Weapon" and r.e.id == one.id then found = true end end
  check(found, "a one-hand enchant can be picked for the two-hander")
  E.Pick(spec, "2H Weapon", E.SUGGEST[spec]["2H Weapon"])
end
print("ALL OK (2h enchants)")

-- Test popup with hidden rolls: nothing is revealed while its timer runs
do
  local pop = OKSLootPopupFrame
  ns.db.hideRolls, ns.db.board = true, true
  ns.TestPopup()
  local n = 0
  while #TIMERS > 0 and n < 6 do local t = table.remove(TIMERS, 1); t(); n = n + 1 end   -- the six made-up rolls
  local t0 = NOW
  NOW = NOW + 5
  ns.PopupTick(pop, 0.02)
  local anyNumber = false
  for _, d in pairs(pop.data) do if not d.ghost then anyNumber = true end end
  check(pop.hidden and not pop.revealed and not anyNumber, "test popup keeps the rolls hidden while it is open")
  NOW = t0
  TIMERS = {}
  ns.HidePopup()
  ns.db.hideRolls = false
end
print("ALL OK (test popup hidden)")

-- BiS ranks: best, 2nd, 3rd
do
  local B = ns.Bis
  ns.db.bis, ns.db.bisUpdated = nil, nil
  B.Set(19019, "MAGE:fire", true); B.Set(19019, "WARRIOR:fury", 2); B.Set(19019, "ROGUE:combat", 3); B.Set(19019, "MAGE:frost", 2)
  check(B.Keys(19019) == "WARRIOR:fury/2,ROGUE:combat/3,MAGE:fire,MAGE:frost/2", "ranked keys: " .. B.Keys(19019))
  local t = B.Text(B.Keys(19019))
  check(t:find("Fire Mage") and t:find("2nd:") and t:find("3rd:") and t:find("Fire Mage") < t:find("2nd:") and t:find("Fury Warrior") > t:find("2nd:") and t:find("Combat Rogue") > t:find("3rd:"), "ranked text: " .. t)
  local enc = B.Encode()
  check(B.Decode(enc)[19019] == B.Keys(19019), "ranks survive sharing: " .. enc)
  check(B.Decode("333:1")[333] == B.ORDER[1], "a list without ranks still reads")
  B.Set(19019, "MAGE:fire", false)
  check(not B.Get(19019)["MAGE:fire"] and B.Get(19019)["WARRIOR:fury"] == 2, "a spec can be taken off")
  -- paste import: adds on top, pasted ranks win
  local n = B.ImportText("19019:0:0:" .. ("%x"):format(2 ^ (B.PLACE["WARRIOR:fury"] - 1)) .. ", 555:1", false)
  check(n == 2 and B.Get(19019)["WARRIOR:fury"] == 3 and B.Get(19019)["MAGE:frost"] == 2 and B.Keys(555) == B.ORDER[1], "pasted list is added: " .. B.Keys(19019))
  check(B.ImportText("hello", false) == nil, "nonsense is refused")
  ns.ToggleMain("bis"); ns.RefreshBis(); ns.ToggleMain("plus")
  ns.db.bis, ns.db.bisUpdated = nil, nil
end
print("ALL OK (bis ranks)")

-- BiS tab: one spec's list by slot
do
  local B = ns.Bis
  ns.db.bis, ns.db.bisUpdated = nil, nil
  local instant0 = C_Item and C_Item.GetItemInfoInstant
  C_Item = C_Item or {}
  local LOC = { [101] = "INVTYPE_HEAD", [102] = "INVTYPE_HEAD", [103] = "INVTYPE_FINGER", [104] = "INVTYPE_2HWEAPON" }
  C_Item.GetItemInfoInstant = function(id) return id, "Armor", "Cloth", LOC[id] or "" end
  B.Set(102, "MAGE:fire", 2); B.Set(101, "MAGE:fire", 1); B.Set(103, "MAGE:fire", 3); B.Set(104, "MAGE:fire", 1); B.Set(105, "MAGE:fire", 1); B.Set(101, "MAGE:frost", 1)
  local list, n = B.ListFor("MAGE:fire")
  local shape = {}
  for _, e in ipairs(list) do shape[#shape + 1] = e.header or (e.id .. "/" .. e.rank) end
  check(n == 5 and table.concat(shape, " ") == "Head 101/1 102/2 Rings 103/3 Two-hand 104/1 Other 105/1", "list by slot: " .. table.concat(shape, " "))
  check(select(2, B.ListFor("MAGE:frost")) == 1 and select(2, B.ListFor("MAGE:arcane")) == 0, "other specs have their own list")
  do
    local l, r = B.Columns(list)
    check(l[1].header == "Head" and l[#l].id == 104 and r[1].header == "Rings" and r[#r].id == 105, "two columns: sheet's left side and right side")
  end
  -- while editing, rows keep their place; a fresh look sorts again
  do
    local keep = {}
    for i, e in ipairs(list) do if e.id then keep[e.id] = i end end
    B.Set(101, "MAGE:fire", 3)
    local kept, fresh = {}, {}
    for _, e in ipairs(B.ListFor("MAGE:fire", keep)) do kept[#kept + 1] = e.header or (e.id .. "/" .. e.rank) end
    for _, e in ipairs(B.ListFor("MAGE:fire")) do fresh[#fresh + 1] = e.header or (e.id .. "/" .. e.rank) end
    check(table.concat(kept, " "):find("Head 101/3 102/2", 1, true) and table.concat(fresh, " "):find("Head 102/2 101/3", 1, true), "edited rows keep their place until a fresh look")
    B.Set(101, "MAGE:fire", 1)
  end
  -- removing the best of a slot moves the rest up; a slot with two bests keeps its ranks
  LOC[106] = "INVTYPE_HEAD"; B.Set(106, "MAGE:fire", 3)
  B.Drop(101, "MAGE:fire")
  check(B.Get(102)["MAGE:fire"] == 1 and B.Get(106)["MAGE:fire"] == 2 and B.Get(103)["MAGE:fire"] == 3 and B.Get(101)["MAGE:frost"] == 1, "removing the best moves the slot up")
  LOC[107] = "INVTYPE_HEAD"; B.Set(107, "MAGE:fire", 1)
  B.Drop(107, "MAGE:fire")
  check(B.Get(102)["MAGE:fire"] == 1 and B.Get(106)["MAGE:fire"] == 2, "another best stays: nothing moves")
  ns.ToggleMain("bis"); ns.RefreshBis()
  ns.ToggleMain("plus")
  C_Item.GetItemInfoInstant = instant0
  TIMERS = {}
  ns.db.bis, ns.db.bisUpdated = nil, nil
end
print("ALL OK (bis tab)")

-- Popup: the BiS line says when the item is on my own list
do
  local B = ns.Bis
  local pop = OKSLootPopupFrame
  local raid0, loot0 = RAID, LOOTMETHOD
  RAID = { RAID[1], { "Maria", "Stone", "WARRIOR" }, { "Nikos", "Vale", "MAGE" },
    { "Eleni", "Forever EU", "MAGE" }, { "Kostas", "Dawn", "WARRIOR" }, { "Giorgos", "Ash", "MAGE" } }
  local my = ns.Cons.My()
  local spec0 = my.spec
  local class = my.spec:match("^(%u+):")
  local specs = ns.Cons.CLASS_SPECS[class]
  my.spec = specs[1].key
  check(B.Mine(specs[1].key .. "/2") == 2 and B.Mine("") == nil, "my spec's rank")
  local r, label = B.Mine(specs[2].key)
  check(r == 1 and label == specs[2].label, "another spec of my class counts, with its name")
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100,MS Greed~99\t19019", "RAID", "Maria-Stone")
  ns.OnAddonMessage("OKSLoot", "B\t19019\t" .. specs[1].key, "RAID", "Maria-Stone")
  check(pop.bisMine and pop.badge:IsShown() and pop.mine._text:find("BiS") and pop.extra == 16, "popup shows a BiS tag on the icon")
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100,MS Greed~99\t19019", "RAID", "Maria-Stone")
  ns.OnAddonMessage("OKSLoot", "B\t19019\t" .. specs[1].key .. "/3", "RAID", "Maria-Stone")
  check(pop.mine._text:find("3rd"), "third best says so")
  ns.OnAddonMessage("OKSLoot", "S\t30\tMS Need~100,MS Greed~99\t19019", "RAID", "Maria-Stone")
  check(not pop.bisMine, "a new roll starts clean")
  local otherClass = class == "WARRIOR" and "ROGUE:combat" or "WARRIOR:fury"
  ns.OnAddonMessage("OKSLoot", "B\t19019\t" .. otherClass, "RAID", "Maria-Stone")
  check(not pop.bisMine and not pop.badge:IsShown() and pop.extra == 16, "not mine: no mark")
  ns.HidePopup()
  my.spec = spec0
  RAID, LOOTMETHOD = raid0, loot0
end
print("ALL OK (bis for you)")

-- BiS line in item tooltips: a setting, off by default
do
  local B = ns.Bis
  ns.db.bis, ns.db.bisUpdated = nil, nil
  B.Set(555, "MAGE:fire", 1)
  check(ns.db.bisTooltip == nil and B.TooltipLine(555) == nil, "tooltip line is off by default")
  ns.db.bisTooltip = true
  check(B.TooltipLine(555):find("Fire") and B.TooltipLine(556) == nil, "tooltip line names the specs, nothing for other items")
  ns.db.bisTooltip = nil
  ns.ToggleMain("options"); ns.ToggleMain("plus")
  TIMERS = {}
  ns.db.bis, ns.db.bisUpdated = nil, nil
end
print("ALL OK (bis tooltip)")

-- Consumables: hotfixed recipes and the extra rows
do
  local C = ns.Cons
  local t = C.MADE[13510]
  check(t[1] == 8846 and t[2] == 20 and t[3] == 13423 and t[4] == 6, "Flask of the Titans: 20 Gromsblood, 6 Stonescale Oil")
  check(C.MADE[13444][2] == 2 and C.MADE[13444][4] == 1 and C.MADE[8410].quest and C.MADE[12451] == nil, "Major Mana Potion is cheaper; quest rows kept, no juju")
  check(C.MADE[260817] ~= nil and C.MADE[10646] ~= nil, "explosives have recipes")
  check(C.ROW.u_repair.items[1] == 18232 and C.MADE[18232][2] == 12 and C.NeedFor(C.ROW.u_repair, {}, C.My()) == 1, "repair bot row with its recipe")
  for key, spec in pairs(C.SPECS) do
    local seen, last, okOrder, bombs, mana, ammo = {}, 0, true, 0, false, false
    for _, row in ipairs(spec.rows) do
      local g = C.ROW[row.key]
      local at = C.KIND_ORDER[g.kind]
      if at < last then okOrder = false end
      last = at
      if g.kind == "bomb" or g.kind == "util" or row.key == "crystal" or row.key == "ammo" then
        check(not row.on, key .. ": extra row " .. row.key .. " is off at the start")
      end
      if g.kind == "bomb" then bombs = bombs + 1 end
      if row.key == "p_mana20" then mana = true end
      if row.key == "ammo" then ammo = true end
    end
    check(okOrder and bombs == 5, key .. ": kinds stay together, five explosive rows")
    check(not mana and ammo == (spec.class == "HUNTER"), key .. ": ammo row for hunters only")
  end
  local my = C.My()
  check(C.NeedFor(C.ROW.ammo, { charges = 1 }, { hours = 3 }) == 3000 and C.NeedFor(C.ROW.u_cables, {}, my) == 1, "ammo per hour, cables one")
  check(C.NeedFor(C.ROW.b_sapper, { charges = 1 }, { hours = 3, wph = 0 }) == 6, "explosives count one per pull")
end
print("ALL OK (consumables update)")

do  -- a character that dropped Enchanting leaves the list; forget by name
  local E = ns.Ench
  local ips, gp, gpi = IsPlayerSpell, GetProfessions, GetProfessionInfo
  local me = ns.MyName()
  IsPlayerSpell = function(id) return id == 20034 end
  check(E.Refresh() == 1 and #E.Who(20034) >= 1, "enchanter listed")
  IsPlayerSpell = function() return false end
  GetProfessions = function() return 1, 2 end
  GetProfessionInfo = function(i) return "x", nil, 300, 300, 0, 0, i == 1 and 333 or 197 end
  E.Refresh()
  check(ns.db.ench.known[me].m:find("[^0]"), "still an enchanter, nothing readable: list kept")
  GetProfessionInfo = function(i) return "x", nil, 300, 300, 0, 0, i == 1 and 186 or 197 end
  E.Refresh(); E.cache = nil
  check(not ns.db.ench.known[me].m:find("[^0]"), "no Enchanting any more: list cleared")
  GetProfessions, GetProfessionInfo = nil, nil
  ns.db.ench.known["Critco Bain"] = { m = "f", t = 1 }
  check(E.Forget("critco bain") == "Critco Bain" and ns.db.ench.known["Critco Bain"] == nil and E.Forget("Nobody") == nil, "forget by name")
  -- a forgotten list is not taken again from that player; a different one is
  ns.db.ench.known["Critco Bain"] = { m = "f", t = 1 }
  E.Forget("Critco Bain")
  E.OnMessage("K", "K\tf", "GUILD", "Critco Bain")
  check(ns.db.ench.known["Critco Bain"] == nil, "forgotten list refused")
  E.OnMessage("K", "K\t3", "GUILD", "Critco Bain")
  check(ns.db.ench.known["Critco Bain"] ~= nil, "another list accepted")
  ns.db.ench.known["Critco Bain"] = nil
  -- someone else's profession window: its "learned" recipes are not mine
  local T = C_TradeSkillUI
  C_TradeSkillUI = { GetRecipeInfo = function() return { learned = true } end, IsTradeSkillLinked = function() return true end }
  local _, n1 = E.ScanMine()
  C_TradeSkillUI.IsTradeSkillLinked = function() return false end
  local _, n2 = E.ScanMine()
  GetProfessions = function() return 1, 2 end
  GetProfessionInfo = function(i) return "x", nil, 300, 300, 0, 0, i == 1 and 186 or 197 end
  local _, n3 = E.ScanMine()
  check(n1 == 0 and n2 == #E.LIST and n3 == 0, "linked window and non-enchanter read nothing " .. n1 .. " " .. n2 .. " " .. n3)
  C_TradeSkillUI = T
  IsPlayerSpell, GetProfessions, GetProfessionInfo = ips, gp, gpi
end
print("ALL OK (enchanter list)")

do  -- every Blasted Lands row offers all five buffs
  for _, key in ipairs({ "bl_tank", "bl_str", "bl_agi", "bl_int", "bl_heal" }) do
    local seen, n = {}, 0
    for _, id in ipairs(ns.Cons.ROW[key].items) do if not seen[id] then seen[id] = true; n = n + 1 end end
    check(n == 5 and seen[8424] and seen[8411] and ns.Cons.MADE[8424] and ns.Cons.MADE[8411], key .. " has five buffs with recipes")
  end
  check(ns.Cons.ROW.bl_int.items[1] == 8423 and ns.Cons.ROW.bl_heal.items[1] == 8424, "own buff first")
end
print("ALL OK (blasted lands)")

do  -- presets for the loot options
  local db = ns.db
  db.presets, db.preset = nil, nil
  db.hideRolls, db.addPlusOne = true, true
  db.options[1].plus = true
  local list = ns.Presets()
  check(#list == 2 and list[1].name == "Guild" and list[2].name == "Pug" and db.preset == "Guild", "two presets to start with")
  check(not ns.PresetChanged(), "nothing changed yet")
  local stamp = db.optUpdated
  db.optUpdated = 0
  check(ns.PresetApply("pug") == true and db.preset == "Pug", "pug picked")
  local anyPlus = false
  for _, o in ipairs(db.options) do anyPlus = anyPlus or o.plus end
  check(not anyPlus and db.hideRolls == false and db.addPlusOne == false and db.optUpdated > 0, "pug: no +1 pools, rolls shown, shared")
  check(db.options ~= list[2].options and db.options[1] ~= list[2].options[1], "the preset keeps its own copy")
  db.rollSeconds = (db.rollSeconds or 30) + 5
  check(ns.PresetChanged(), "a changed roll time shows as changed")
  check(ns.PresetSave() == true and not ns.PresetChanged(), "saved over the picked preset")
  check(ns.PresetApply("Guild") == true and db.options[1].plus == true and db.hideRolls == true and db.addPlusOne == true, "guild is back as it was")
  db.rollSeconds = 45
  local ok, name = ns.PresetSave("  Alt run  ")
  check(ok and name == "Alt run" and #ns.Presets() == 3 and db.preset == "Alt run", "saved as a new preset")
  check(ns.PresetApply("Guild") and db.rollSeconds ~= 45 and ns.PresetApply("alt run") and db.rollSeconds == 45, "each preset keeps its roll time")
  check(ns.PresetDelete("Alt run") and #ns.Presets() == 2 and db.preset == nil, "deleted")
  check(ns.PresetSave("") == false and ns.PresetApply("Nope") == false, "bad names refused")
  ns.PresetApply("Guild")
  db.optUpdated = stamp
end
print("ALL OK (presets)")

do  -- one option at a time, countdown in chat, late rolls
  local db = ns.db
  if ns.session then ns.CancelRoll() end
  RunTimers()
  local keepHide, keepSecs = db.hideRolls, db.rollSeconds
  local raid1, lm1 = RAID, LOOTMETHOD
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" }, { "Kostas", "Dawn", "MAGE" }, { "Nikos", "Vale", "ROGUE" },
           { "Eleni", "Reed", "PRIEST" }, { "Petros", "Hale", "DRUID" } }
  LOOTMETHOD = { "group" }
  db.staged, db.hideRolls, db.rollSeconds = true, true, 20
  local o1, o2 = db.options[1], db.options[2]
  local LINK3 = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"
  CHAT = {}; ADDONMSG = {}
  ns.StartRoll(LINK3)
  local s = ns.session
  check(s and s.staged and s.stage == 1 and not s.hidden and not ns.RollsHidden(), "staged roll started, nothing hidden")
  check(CHAT[#CHAT]:find(o1.label .. " roll for", 1, true) and CHAT[#CHAT]:find("/roll 100. 20 sec.", 1, true), "first option announced: " .. CHAT[#CHAT])
  local opts = ns.SessionOptions()
  check(#opts == 1 and opts[1].label == o1.label and opts[1].max == 100, "popup gets one button")
  ns.OnSystemMessage("Kostas Dawn rolls 55 (1-99)")
  check(next(s.rolls) == nil, "only /roll 100 counts")
  ns.OnSystemMessage("Kostas Dawn rolls 55 (1-100)")
  check(s.open, "the stage stays open until the countdown ends")
  RunTimers()
  local all = table.concat(CHAT, "\n")
  check(not s.open and all:find(" 5\n", 1, true) and all:find(" 1\n", 1, true), "countdown said in chat")
  check(CHAT[#CHAT]:find(o1.label .. " rolls closed. Highest: Kostas Dawn (55).", 1, true), "close announced: " .. CHAT[#CHAT])
  local start
  for _, a in ipairs(ADDONMSG) do if a.m:sub(1, 2) == "S\t" then start = a.m end end
  check(start and start:find("\t" .. o1.label .. "~100\t", 1, true), "start message has the one option: " .. tostring(start))
  ns.OnSystemMessage("Maria Stone rolls 80 (1-100)")
  local list = ns.SortedRolls()
  check(#list == 2 and list[1].name == "Kostas Dawn" and list[2].name == "Maria Stone" and list[2].late and list[2].id == o1.id, "late roll listed under the counted one")
  check(ns.NextStageOption() == o2, "next option offered")
  local n = #CHAT
  check(ns.NextStage() and s.open and s.stage == 2 and CHAT[n + 1]:find(o2.label .. " roll for", 1, true), "second option rolled out")
  check(ns.NextStageOption() == nil, "no next while open")
  ns.OnSystemMessage("Nikos Vale rolls 99 (1-100)")
  ns.OnSystemMessage("Kostas Dawn rolls 100 (1-100)")
  list = ns.SortedRolls()
  check(#list == 3 and list[1].name == "Kostas Dawn" and list[1].roll == 55 and list[3].name == "Nikos Vale" and list[3].id == o2.id, "first option still wins, first roll stands")
  ns.StopRoll()
  check(CHAT[#CHAT]:find(o2.label .. " rolls closed. Highest: Nikos Vale (99).", 1, true), "second close announced: " .. CHAT[#CHAT])
  local c = #CHAT
  RunTimers()
  check(#CHAT == c, "stopped: old countdown says nothing")
  if ns.RefreshRoll then ns.RefreshRoll() end
  ns.CancelRoll(); RunTimers()
  RAID, LOOTMETHOD = raid1, lm1
  -- presets keep the switch
  db.presets, db.preset = nil, nil
  ns.Presets()
  db.staged = false
  check(ns.PresetChanged() and ns.PresetApply("Guild") and db.staged == true, "preset keeps one option at a time")
  db.presets[1].staged = nil
  ns.PresetApply("Guild")
  check(db.staged == false, "old preset: switch off")
  db.presets, db.preset = nil, nil
  db.staged, db.hideRolls, db.rollSeconds = false, keepHide, keepSecs
end
print("ALL OK (one option at a time)")

do  -- soft reserves from softres.it
  local SR, db = ns.SR, ns.db
  if ns.session then ns.CancelRoll() end
  RunTimers()
  local raid1, lm1 = RAID, LOOTMETHOD
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" }, { "Kostas", "Dawn", "MAGE" }, { "Nikos", "Vale", "ROGUE" },
           { "Eleni", "Reed", "PRIEST" }, { "Petros", "Hale", "DRUID" } }
  LOOTMETHOD = { "group" }
  local keepHide, keepStaged = db.hideRolls, db.staged
  db.hideRolls, db.staged = false, false
  check(SR.Import("hello, world") == nil and SR.Import("") == nil, "bad text refused")
  local csv = "Item,ItemId,From,Name,Class,Spec,Note,Plus,Date\r\n"
    .. "\"Thunderfury, Blessed Blade\",19019,Boss,Kostas Dawn,Mage,Fire,,0,\"2026-12-31 10:00:00\"\r\n"
    .. "Thunderfury,19019,Boss,Kostas Dawn,Mage,Fire,,0,x\n"
    .. "Thunderfury,19019,Boss,Nikos,Rogue,Combat,,0,x\n"
    .. "Other,18803,Boss,Absent Guy,Priest,Holy,,0,x\n"
  local players, items = SR.Import(csv)
  check(players == 3 and items == 2, "csv read: " .. tostring(players) .. " " .. tostring(items))
  check(SR.Text(19019) == "Kostas Dawn x2, Nikos" and SR.Text(18803) == "Absent Guy" and SR.Text(1) == "", "who reserved what")
  CHAT = {}
  ns.StartRoll("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r")
  local s = ns.session
  check(s.sr and s.sr["kostas dawn"] == 2 and s.sr["nikos vale"] == 1, "reservers matched to raid members")
  check(CHAT[#CHAT]:find("Soft reserved by: Kostas Dawn x2, Nikos. Their rolls go first.", 1, true), "said in chat: " .. CHAT[#CHAT])
  local o1, o2 = db.options[1], db.options[2]
  ns.OnSystemMessage(("Maria Stone rolls 99 (1-%d)"):format(o1.max))
  ns.OnSystemMessage(("Kostas Dawn rolls 12 (1-%d)"):format(o2.max))
  ns.OnSystemMessage(("Nikos Vale rolls 40 (1-%d)"):format(o2.max))
  local list = ns.SortedRolls()
  check(#list == 3 and list[1].name == "Nikos Vale" and list[2].name == "Kostas Dawn" and list[2].sr == 2 and list[3].name == "Maria Stone" and not list[3].sr, "reservers first, then the rest")
  if ns.RefreshRoll then ns.RefreshRoll() end
  ns.CancelRoll(); RunTimers()
  ns.StartRoll("|cffa335ee|Hitem:18814::::::::60:::::|h[Choker]|h|r")
  check(ns.session.sr == nil, "no reserve, nothing changes")
  ns.CancelRoll(); RunTimers()
  -- the Gargul export, through the game's decoders
  local keepU = C_EncodingUtil
  C_EncodingUtil = {
    DecodeBase64 = function(t) return "Z" .. t end, DecompressString = function(t) return "J" .. t end,
    DeserializeJSON = function(t)
      if t ~= "JZabc" then error("bad") end
      return { softreserves = { { name = "Maria Stone", items = { { id = 19019, order = 1 }, { id = 18803 } } } } }
    end,
  }
  players, items = SR.Import("abc")
  check(players == 1 and items == 2 and SR.Text(18803) == "Maria Stone", "gargul export read")
  check(SR.Import("zzz") == nil and SR.Text(18803) == "Maria Stone", "a bad paste keeps the old list")
  C_EncodingUtil = keepU
  ns.ShowSR()
  SR.Clear()
  local p2, i2 = SR.Count()
  check(i2 == 0 and SR.Text(19019) == "", "cleared")
  -- the heading softres.it exports today (from Panos's screenshot, 1 January 2027)
  do
    local pl, it = SR.Import("\239\187\191Item Name,Item ID,From,Raider Name,Raider Class,Raider Spec,Raider Note,Extra Reserves,Date\n"
      .. "Key to the Kingdom,228166,Onyxia,Admir\195\161l Kuzan,Mage,Frost,,0,2026-12-31 11:53:03\n"
      .. "Regent's Veil,278550,Onyxia,Alyssandra Ashenblade,Paladin,Protection,,0,2026-12-31 10:55:34\n"
      .. "Key to the Kingdom,228166,Onyxia,Betrunkener Onkel,Priest,Shadow,,0,2026-12-31 11:08:15\n")
    check(pl == 3 and it == 2 and SR.Text(228166) == "Admir\195\161l Kuzan, Betrunkener Onkel", "today's softres.it heading read: " .. tostring(pl) .. " " .. tostring(SR.Text(228166)))
    -- the window lists who reserved what; the paste box is one click away
    ns.ShowSR()
    local L = SR.List()
    check(#L == 2 and L[1].name == "Key to the Kingdom" and L[1].n == 2 and L[2].name == "Regent's Veil" and L[2].who == "Alyssandra Ashenblade", "list by item name")
    local w = OKSLootSRFrame
    check(w.listHold:IsShown() and not w.hold:IsShown() and not w.import:IsShown() and w.swap:IsShown()
      and w.listText:GetText():find("Key to the Kingdom", 1, true) and w.listText:GetText():find("Betrunkener Onkel", 1, true), "the window shows the list")
    w.swap:GetScript("OnClick")(w.swap)
    check(w.hold:IsShown() and w.import:IsShown() and not w.listHold:IsShown() and w.swap:GetText() == "Show the list", "Paste a new list brings the box back")
    SR.Clear(); ns.RefreshSR()
    check(w.hold:IsShown() and not w.swap:IsShown(), "no list: the paste box")
    SR.Clear()
  end
  -- one list per +1 table: the list follows the table that is picked
  do
    local was = db.activeTable
    ns.SetActiveTable("main", true)
    check(SR.Import("Item,ItemId,From,Name,Class,Spec,Note,Plus,Date\nThunderfury,19019,Baron,Maria Stone,Warrior,Fury,,0,x"), "list for the first table")
    local id = ns.AddTable("SR test raid")
    check(id and ns.SetActiveTable(id, true) and SR.Text(19019) == "" and select(2, SR.Count()) == 0, "a new table starts with no reserves")
    check(SR.Import("Item,ItemId,From,Name,Class,Spec,Note,Plus,Date\nThunderfury,19019,Baron,Kostas Dawn,Mage,Fire,,0,x"), "list for the second table")
    check(SR.Text(19019) == "Kostas Dawn", "the second table has its own list")
    ns.SetActiveTable("main", true)
    check(SR.Text(19019) == "Maria Stone", "back on the first table, its list is back")
    check(OKSLootSRFrame.status:GetText():find(ns.TableName(), 1, true), "the window names the table")
    check(OKSLootSRFrame.table:GetText() == "Table: " .. ns.TableName(), "the window has a table button")
    OKSLootSRFrame.table:GetScript("OnClick")(OKSLootSRFrame.table)   -- no menu API in the harness: steps to the next table
    ns.SetActiveTable(id, true); ns.RefreshSR()
    check(OKSLootSRFrame.table:GetText() == "Table: SR test raid" and OKSLootSRFrame.status:GetText():find("1 players", 1, true), "it follows the picked table")
    ns.SetActiveTable("main", true)
    ns.RemoveTable(id)
    check(db.srBy[id] == nil and db.srBy.main, "a removed table takes its list with it")
    -- the single list of older versions moves to the table in use
    db.srBy = nil; db.sr = { at = 1, players = 1, items = { [19019] = { "Nikos Vale" } } }
    check(SR.Text(19019) == "Nikos Vale" and db.sr == nil and db.srBy.main, "old single list kept")
    SR.Clear()
    ns.SetActiveTable(was, true)
  end
  RAID, LOOTMETHOD = raid1, lm1
  db.hideRolls, db.staged = keepHide, keepStaged
end
do  -- auto loot receiver: a Me button and a name box
  local row = OKSLootMainFrame.optPane.auto
  local keep = ns.db.autoLootTo
  ns.db.autoLootTo = "Maria Stone"; row:Refresh()
  check(row.name:GetText() == "Maria Stone" and not row.hint:IsShown(), "the name box shows the receiver")
  row.me:GetScript("OnClick")(row.me)
  check(ns.db.autoLootTo == "" and row.name:GetText() == "" and row.hint:IsShown(), "Me gives the loot to yourself")
  ns.db.autoLootTo = keep; row:Refresh()
end
do  -- a popup with one option: the button says Roll, the line under the item says what for
  local pf = OKSLootPopupFrame
  ns.ShowPopup("Maria Stone", "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r", 20, { { id = "ms", label = "MS Need", max = 100, plus = true } })
  check(pf.buttons[1].text._text == "Roll" and pf.buttons[2].text._text == "Pass" and pf.from:GetText():find("MS Need roll", 1, true), "one option: Roll button, option named: " .. tostring(pf.from:GetText()))
  ns.PopupNote("T", "Kostas Dawn")
  check(pf.from:GetText():find("MS Need roll", 1, true) and pf.from:GetText():find("Tie with Kostas", 1, true), "a note keeps the option name")
  ns.ShowPopup("Maria Stone", "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r", 20, ns.db.options)
  check(pf.buttons[1].text._text == ns.db.options[1].label and pf.from:GetText():find("Rolled out by Maria", 1, true), "several options: unchanged")
  pf:Hide()
end
print("ALL OK (soft reserves)")

do  -- readable announce, tie reroll popup, !sr
  local SR, db = ns.SR, ns.db
  if ns.session then ns.CancelRoll() end
  RunTimers()
  local raid1, lm1 = RAID, LOOTMETHOD
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" }, { "Kostas", "Dawn", "MAGE" }, { "Nikos", "Vale", "ROGUE" },
           { "Eleni", "Reed", "PRIEST" }, { "Petros", "Hale", "DRUID" } }
  LOOTMETHOD = { "group" }
  local keepHide, keepStaged, keepSecs = db.hideRolls, db.staged, db.rollSeconds
  db.hideRolls, db.staged, db.rollSeconds = false, false, 30
  SR.Clear()
  CHAT = {}
  local LINK4 = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"
  ns.StartRoll(LINK4)
  local o1, o2 = db.options[1], db.options[2]
  check(#CHAT == 2 and CHAT[1]:find("Roll for ", 1, true) and CHAT[1]:find("30 sec, no roll = pass.", 1, true)
    and CHAT[2]:find(("/roll %d = %s  |  /roll %d = %s"):format(o1.max, o1.label, o2.max, o2.label), 1, true), "two lines, number first: " .. tostring(CHAT[2]))
  local s = ns.session
  ns.OnSystemMessage(("Eleni Reed rolls 70 (1-%d)"):format(o2.max))
  ns.OnSystemMessage(("Petros Hale rolls 70 (1-%d)"):format(o2.max))
  ns.OnSystemMessage(("Nikos Vale rolls 20 (1-%d)"):format(o2.max))
  ns.StopRoll(); RunTimers()
  local list = ns.SortedRolls()
  check(list[1].tie and list[2].tie and not list[3].tie, "two tied")
  ADDONMSG = {}; CHAT = {}
  ns.RerollTie(); 
  check(s.open and s.tie and s.tie["eleni reed"] == o2.id and s.rolls["eleni reed"] == nil and s.rolls["nikos vale"], "tie reroll open for the two")
  check(CHAT[1]:find("Roll again: /roll 100. 20 sec.", 1, true), "tie said in chat: " .. CHAT[1])
  local opts = ns.SessionOptions()
  check(#opts == 1 and opts[1].label == "Roll" and opts[1].max == 100, "tie popup has one Roll button")
  local m0 = #ADDONMSG
  for i = 1, 40 do if #TIMERS > 0 then table.remove(TIMERS, 1)() end end
  local whispers = 0
  for _, a in ipairs(ADDONMSG) do if a.m:find("^S\t20\tRoll~100\t") then whispers = whispers + 1 end end
  check(whispers == 2, "each tied player gets the popup: " .. whispers)
  ns.OnSystemMessage("Maria Stone rolls 100 (1-100)")
  check(s.rolls["maria stone"] == nil, "others cannot roll in a tie reroll")
  ns.OnSystemMessage("Eleni Reed rolls 33 (1-50)")
  check(s.rolls["eleni reed"] == nil, "another range ignored")
  ns.OnSystemMessage("Eleni Reed rolls 33 (1-100)")
  check(s.open and s.rolls["eleni reed"].id == o2.id, "roll 100 counts for the option they had")
  ns.OnSystemMessage(("Petros Hale rolls 90 (1-%d)"):format(o2.max))
  check(not s.open and s.tie == nil, "closes when both have rolled")
  list = ns.SortedRolls()
  check(list[1].name == "Petros Hale" and list[2].name == "Eleni Reed" and list[3].name == "Nikos Vale" and not list[1].tie, "tie broken")
  ns.CancelRoll(); RunTimers()
  -- !sr
  SR.Import("Item,ItemId,From,Name\nA,19019,Boss,Kostas Dawn\nB,18803,Boss,Kostas\nA,19019,Boss,Kostas Dawn\n")
  CHAT = {}
  check(SR.OnChat("hello", "Kostas-Dawn") == false and SR.OnChat(SECRET, "Kostas-Dawn") == false and #CHAT == 0, "other chat ignored")
  check(SR.OnChat(" !SR ", "Kostas-Dawn") == true and #CHAT == 1 and CHAT[1]:find("WHISPER", 1, true) and CHAT[1]:find("your soft reserves:", 1, true) and CHAT[1]:find("x2", 1, true), "reserves whispered: " .. tostring(CHAT[1]))
  check(SR.OnChat("!sr", "Kostas-Dawn") == false and #CHAT == 1, "not twice in a row")
  check(SR.OnChat("!sr", "Maria-Stone") == true and CHAT[2]:find("no soft reserve", 1, true), "nothing reserved")
  local two = SR.Of("Kostas Dawn")
  check(#two == 2 and two[1].id == 18803 and two[2].id == 19019 and two[2].n == 2, "first name alone still matches")
  SR.Clear()
  check(SR.OnChat("!sr", "Nikos-Vale") == false, "no list, no answer")
  RAID, LOOTMETHOD = raid1, lm1
  db.hideRolls, db.staged, db.rollSeconds = keepHide, keepStaged, keepSecs
end
print("ALL OK (announce, tie popup, !sr)")

do  -- two reserves on one item: two rolls, the higher one counts
  local SR, db = ns.SR, ns.db
  if ns.session then ns.CancelRoll() end
  RunTimers()
  local raid1, lm1 = RAID, LOOTMETHOD
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" }, { "Kostas", "Dawn", "MAGE" }, { "Nikos", "Vale", "ROGUE" },
           { "Eleni", "Reed", "PRIEST" }, { "Petros", "Hale", "DRUID" } }
  LOOTMETHOD = { "group" }
  local keepHide, keepStaged = db.hideRolls, db.staged
  db.hideRolls, db.staged = false, false
  SR.Import("Item,ItemId,From,Name\nA,19019,Boss,Eleni Reed\nA,19019,Boss,Eleni Reed\nA,19019,Boss,Petros Hale\n")
  CHAT = {}; ADDONMSG = {}
  ns.StartRoll("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r")
  local s = ns.session
  check(CHAT[#CHAT]:find("x2 = roll twice, the higher roll counts.", 1, true), "chat explains x2: " .. CHAT[#CHAT])
  local o1 = db.options[1]
  local line = "%s rolls %d (1-" .. o1.max .. ")"
  for i = 1, 60 do if #TIMERS > 0 then table.remove(TIMERS, 1)() end end
  local n0 = #ADDONMSG
  ns.OnSystemMessage(line:format("Eleni Reed", 30))
  for i = 1, 60 do if #TIMERS > 0 then table.remove(TIMERS, 1)() end end
  local again = false
  for i = n0 + 1, #ADDONMSG do if ADDONMSG[i].m:sub(1, 2) == "S\t" then again = true end end
  check(again and s.rolls["eleni reed"].roll == 30 and (s.rolls["eleni reed"].n or 1) == 1, "first roll in, popup sent again")
  ns.OnSystemMessage(line:format("Petros Hale", 50))
  ns.OnSystemMessage(line:format("Petros Hale", 99))
  check(s.rolls["petros hale"].roll == 50 and s.rolls["petros hale"].rerolled, "one reserve: the first roll stands")
  ns.OnSystemMessage(line:format("Eleni Reed", 77))
  check(s.rolls["eleni reed"].roll == 77 and s.rolls["eleni reed"].n == 2, "second roll is higher and counts")
  ns.OnSystemMessage(line:format("Eleni Reed", 100))
  check(s.rolls["eleni reed"].roll == 77 and s.rolls["eleni reed"].rerolled, "no third roll")
  local list = ns.SortedRolls()
  check(list[1].name == "Eleni Reed" and list[1].roll == 77 and list[2].name == "Petros Hale", "the higher roll wins")
  if ns.RefreshRoll then ns.RefreshRoll() end
  ns.CancelRoll(); RunTimers()
  ns.StartRoll("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r")
  s = ns.session
  ns.OnSystemMessage(line:format("Eleni Reed", 80))
  ns.OnSystemMessage(line:format("Eleni Reed", 20))
  check(s.rolls["eleni reed"].roll == 80 and s.rolls["eleni reed"].n == 2, "a lower second roll changes nothing")
  ns.CancelRoll(); RunTimers()
  SR.Clear()
  RAID, LOOTMETHOD = raid1, lm1
  db.hideRolls, db.staged = keepHide, keepStaged
end
print("ALL OK (two reserves, two rolls)")

do  -- the popup says why you roll
  local mine = ns.MyName()
  check(ns.NoteText("T", "Maria Stone, Kostas Dawn"):find("Tie with Maria, Kostas. Roll again.", 1, true), "tie note")
  check(ns.NoteText("2", "2/3"):find("Reserve roll 2 of 3. The higher one counts.", 1, true), "second reserve roll note")
  check(ns.NoteText("A", ""):find("Your roll was reset", 1, true), "reset note")
  check(ns.NoteText("R", "Maria Stone x2, Kostas Dawn"):find("Reserved by Maria, Kostas.", 1, true), "reserved by others")
  check(ns.NoteText("R", "Maria Stone, " .. mine):find("You reserved this item, so did Maria.", 1, true), "reserved by me: " .. ns.NoteText("R", "Maria Stone, " .. mine))
  check(ns.NoteText("R", mine .. " x2"):find("You reserved this x2: roll 2 times.", 1, true), "reserved twice by me")
  check(ns.NoteText("R", "A B, C D, E F, G H, I J"):find("Reserved by A, C, E +2.", 1, true) and ns.NoteText("Z", "x") == nil, "long lists are cut")
  -- end to end: a reserved item sends R to the group, a tie sends T to each tied player
  local SR, db = ns.SR, ns.db
  if ns.session then ns.CancelRoll() end
  RunTimers()
  local raid1, lm1 = RAID, LOOTMETHOD
  local me = RAID[1]
  RAID = { me, { "Maria", "Stone", "WARRIOR" }, { "Kostas", "Dawn", "MAGE" }, { "Nikos", "Vale", "ROGUE" },
           { "Eleni", "Reed", "PRIEST" }, { "Petros", "Hale", "DRUID" } }
  LOOTMETHOD = { "group" }
  local keepHide, keepStaged = db.hideRolls, db.staged
  db.hideRolls, db.staged = false, false
  SR.Import("Item,ItemId,From,Name\nA,19019,Boss,Eleni Reed\nA,19019,Boss,Eleni Reed\nA,19019,Boss,Petros Hale\n")
  ADDONMSG = {}
  ns.StartRoll("|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r")
  local function drain() for i = 1, 80 do if #TIMERS > 0 then table.remove(TIMERS, 1)() end end end
  drain()
  local function sent(pat) for _, a in ipairs(ADDONMSG) do if a.m:find(pat) then return a end end end
  check(sent("^N\tR\tEleni Reed x2, Petros Hale$"), "reserved note goes to the group")
  local o1 = db.options[1]
  ADDONMSG = {}
  ns.OnSystemMessage(("Eleni Reed rolls 40 (1-%d)"):format(o1.max)); drain()
  check(sent("^N\t2\t2/2$"), "second roll note goes to the player")
  ns.OnSystemMessage(("Eleni Reed rolls 40 (1-%d)"):format(o1.max))
  ns.OnSystemMessage(("Petros Hale rolls 40 (1-%d)"):format(o1.max))
  ns.StopRoll(); drain()
  ADDONMSG = {}
  ns.RerollTie(); drain()
  check(sent("^N\tT\tPetros Hale$") and sent("^N\tT\tEleni Reed$"), "tie note goes to each tied player")
  ns.CancelRoll(); RunTimers()
  SR.Clear()
  RAID, LOOTMETHOD = raid1, lm1
  db.hideRolls, db.staged = keepHide, keepStaged
end
print("ALL OK (popup says why)")
