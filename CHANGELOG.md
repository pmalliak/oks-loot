# Changelog

## 0.30.5

- Roll popup with a single option (one option at a time, or only one loot option set): the button just says "Roll". The line under the item says what the roll is for, for example "MS Need roll, by Ishii".

## 0.30.4

- Consumables: the mage's Scroll of Cat Familiar is counted with your wipes per hour, like elixirs and food, because the cat is gone when you die. Six hours with two wipes an hour is 12 scrolls, not 6.

## 0.30.3

- Soft reserves window: after an import it shows the list, item by item with who reserved it (x2 = reserved twice). The mouse wheel scrolls. "Paste a new list" brings the paste box back.

## 0.30.2

- Fixed: the softres.it CSV export was refused ("The first line must be the heading..."). The site now names its columns "Item ID" and "Raider Name"; both the new and the old heading are read.
- Soft reserves window: a Table button at the top. Pick the +1 table there and the window shows, imports and clears that table's soft reserves. The list shows how many players each table has.

## 0.30.1

- Auto give loot: a "Me" button next to the name box. One click sends the loot to yourself; to send it to someone else, type the player's name in the box.

## 0.30.0

- Soft reserves are kept per +1 table now. Each table has its own list, and picking another table switches the list with it.
- The Soft reserves window says which table its list belongs to. Import and Clear work on that table only.
- The list you had before this version stays with the table that is picked when you first open the addon.
- Removing a table removes its soft reserves too.

## 0.29.2

- Enchants tab: the "or" rows are gone. A slot is one row again; where more than one enchant is suggested, the Change list marks each of them as suggested.

## 0.29.1

- Enchants tab: nine enchants that are in the game data but cannot be learned yet are gone from the lists and the suggestions. Their formulas only drop in Ahn'Qiraj: Gloves Threat, Shadow Power, Frost Power, Fire Power, Healing Power and Superior Agility, and Cloak Stealth, Subtlety and Dodge. They come back when the raid opens.

## 0.29.0

- Enchants tab: the suggested enchants of every spec now follow the level 60 enchant tables of Wowhead's Forever class guides (read on 1 January 2027).
- Where a guide gives more than one option for a slot, all of them are suggested: the first one is picked, the others sit under it as "or" rows with a Use button. Example: fire mage boots show the Mystic Rugged kit and Speed.
- In the Change list every suggested option is marked.
- A slot the guide says nothing about has no suggested row any more (for example shoulders for most specs).
- Elemental shaman keeps the earlier suggestions: its Wowhead page has no level 60 table yet.
- Not in the addon's list, so not suggested: scopes, shield spikes, counterweights and Fiery Blaze.

## 0.28.2

- The roll popup says why you are rolling, in the line under the item name: "You reserved this item" or "Reserved by Name, Name" for a soft reserved item, "Reserve roll 2 of 2. The higher one counts." for the second roll of a double reserve, "Tie with Name. Roll again." for a tie reroll, and "Your roll was reset. Roll again." when the loot master resets your roll. The player needs 0.28.2 too to see the line.

## 0.28.1

- Soft reserves: a player who reserved the same item twice rolls twice, and the higher roll counts (three reserves, three rolls). Chat says so when the item is rolled out, their popup opens again for the next roll, and the roll window shows "SR 1/2" until the second roll is in. The roll does not close early while such a roll is still owed.

## 0.28.0

- The roll-out in chat is easier to read for people without the addon. Two lines now: "Roll for [item]. 30 sec, no roll = pass." and then what to type, number first: "/roll 100 = MS Need  |  /roll 99 = MS Greed  |  ...".
- Reroll tie: only the tied players roll, all on /roll 100, and each of them gets a popup with one Roll button. Their new roll stays in the option they had. It closes as soon as all of them have rolled (20 seconds at most), and nobody else can roll in between.
- Soft reserves: a raider can whisper you `!sr`, or type `!sr` in raid or party chat, and gets a whisper with the items they reserved on your list.

## 0.27.0

- Soft reserves from softres.it. Options has a "Soft reserves" button (also `/okl sr`): paste the CSV export of your raid (the Gargul export also works) and click Import.
- When a reserved item is rolled out, chat says "Soft reserved by: ..." and in the roll window the rolls of the players who reserved it are listed first, marked SR (SR x2 for a double reserve), whatever option they rolled. Everyone else follows in the usual order, so if no reserver rolls nothing changes.
- Hovering an item shows who reserved it, on your own screen.
- The list stays on your account until you import another one or click Clear.

## 0.26.0

- New way to roll, for pug raids: "One option at a time, countdown in chat" (Options, Rolling out, off by default, kept in presets). The top loot option is rolled first: "MS Need roll for [item]: /roll 100. 20 sec.", the last five seconds are counted down in chat, and then chat says who rolled highest. Nobody needs the addon: everyone types /roll 100. People with the addon get a popup with that one button.
- After the countdown the roll window gets a "Roll OS Need now" button (the next option on your list) that runs the same thing for that option. The rolls you already have stay in the list, the earlier option on top.
- A roll that comes after the countdown is still listed, under the counted rolls and marked "late", so you decide what to do with it.
- Rolls are never hidden in this mode.

## 0.25.0

- Loot presets (Options, to the right of the loot options): keep more than one set of loot rules and switch with one pick, for example one for guild raids and one for pug raids. A preset holds the loot options with their +1 pools, "Hide rolls until the roll closes", "+1 switched on when awarding", the raid warning and the roll time. You start with two: Guild is what you had, Pug is the same options with no +1 pools, no +1 when awarding and no hidden rolls. Change anything, then "Save changes" in the list, or type a name and click "Save as" for a new one. Also `/okl preset Name`.

## 0.24.1

- Consumables: the Blasted Lands buff row of every spec now offers all five buffs (Strength, Stamina, Agility, Intellect, Spirit). The one that fits the spec stays first; pick another from the row's item list, for example Spirit or Stamina on a mage.

## 0.24.0

- Consumables: recipe costs follow the hotfixes of 11 and 17 December. Flasks now take 20 and 6 herbs, and many potions and elixirs take fewer herbs or a Crystal Vial instead of an Imbued Vial (26 recipes changed).
- Consumables: new rows for every spec, all unticked at the start. Explosives (sapper, bombs, dynamite, grenades, mana bomb; the EZ-Thro and SAF-T ones need no Engineering), more potions (Major Rejuvenation, Magic Resistance, Petrification, Elemental Purging), engineering items (Field Repair Bot 74A, target dummy, jumper cables, glider, SAF-T Teleport) and hunter ammunition.
- Enchants: someone without Enchanting no longer shows under "Guild enchanters with the recipe". Opening another player's Enchanting link made the addon read that player's recipes as your own. `/okl ench forget Name` takes a name off your list at once.
- Consumables: jujus and Demonic Rune are no longer listed. The tab only lists things you can buy or make from bought materials.
- Consumables: new alternatives to pick in existing rows: Elixir of Fortitude, Elixir of the Sages, Dirge's Kickin' Chimaerok Chops, Filet o' Flank and Tender Wolf Steak.
- Hidden rolls (Options, Rolling out, on by default): while a roll is open nobody sees what the others rolled or which option they picked, only that they answered. The rolls are still the game's own /roll. When the roll closes they are revealed one by one, the best one last.
- The game's /roll lines are kept out of your chat while the roll is open and printed word for word when it closes, so everyone can check them. Your own roll always shows.
- The master looter's roll window shows only "Answered" until the roll closes.
- Test popup shows the reveal.
- Enchants: the Change list of a two-hand weapon also offers the one-hand weapon enchants, which work on a two-hander too.
- BiS tab: pick an item and tick the specs it is best in slot for (loot officers only, everyone can look). When the item is rolled out, the popup shows "BiS: ..." with those specs, from the list of whoever rolls it out. The addon itself ships no list.
- The BiS tab is now a list: pick a class and a spec and see its items by slot in two columns like the character sheet, marked Best, 2nd or 3rd, with the item tooltip on hover. Officers step or remove an item in its row and add items at the bottom. Removing an item moves the ones below it in that slot up one. Rows keep their place while you edit, and sort again when you switch spec or tab or reopen the window.
- New setting "Show BiS specs in item tooltips", off by default: hovering any item shows which specs it is on the list for.
- The popup tells you when the rolled item is on your own spec's list: a small tag on the item icon reads BiS, 2nd or 3rd in green, yellow or orange, the icon border takes that colour, and a sound plays. Your spec is the one picked on the Consumables or Enchants tab.
- BiS ranks: a spec button steps through best, 2nd, 3rd and off, and the popup shows them as "BiS: ...   2nd: ...   3rd: ...". The BiS tab has a paste box to import a list made outside the game.
- The BiS list is shared with the guild by itself: the newest list of a loot officer reaches everyone online, and the others when they log in.
- "has it": when an item is rolled out, each player's addon checks whether they already own it (worn, bags or bank) and the popup and the roll window mark their name. Works for tier pieces like any other item.

## 0.23.4

- Enchants: the Argent Dawn shoulder mantles now say what they need. A single resistance mantle needs Revered and 10 Argent Dawn Valor Tokens, the Chromatic one needs Exalted and 25. The standing is green when your character has it and red when it does not.

## 0.23.3

- Enchants: librams are in, for head and legs. Head is a slot now.
  - The three Dire Maul ones (Focus: 8 spell power, Rapidity: 1% haste,
    Protection: 1% dodge) and the five lesser ones from Burning Steppes
    (150 health, 125 armor, 8 to one stat, 150 mana, 20 fire resistance).
  - A libram enchant is a quest: you hand in the libram and some materials and
    get an arcanum that you use yourself. The line shows what the buyable part
    costs (the libram, the diamond, the shards, the 30 gold fee). Materials that
    bind when picked up are marked red and stay off the buy list.
  - Suggested: a libram for the head of every spec, and for the legs of casters,
    healers and melee. Tanks keep the Wild Leather kit on legs.
  - The Change list of legs shows the armor kits, a line, then the librams.
    All enchants has a "Librams (quest)" group at the end.
- Enchants: the Argent Dawn shoulder mantles are in (5 fire, frost, nature,
  shadow or arcane resistance, or 5 to all). Shoulder is a slot now, with the
  Chromatic Mantle suggested. They come from the Argent Dawn quartermaster for
  reputation and bind to you, so they have no price and no tick.

## 0.23.2

- Enchants: leatherworking armor kits are in, under their own heading and apart
  from the Enchanting enchants: Rugged, Forceful Rugged (attack power), Mystic
  Rugged (spell power), Wild Leather, Core and the lower ones.
  - Legs is a slot now. Only kits go on legs, so its suggestion is a kit.
  - For chest, gloves and boots the Change list shows the enchants first, then a
    line, then the kits.
  - A kit is an item you buy and use yourself: its price is the kit's own
    auction price, and the buy list gets the kit (one per slot that uses it).
    The tooltip also lists what a leatherworker makes it from.
  - All enchants has a new group "Armor kits (Leatherworking)" at the end, and
    the slot filter has it too.
- Enchants, suggested view: only the Change button opens the pick list now, a
  click on the enchant's name does nothing.

## 0.23.1

- Enchants, suggested view:
  - The ticks start on the slots where the item you wear has no enchant yet,
    and follow your gear until you change a tick yourself. "Tick what I miss"
    brings that back. A slot that has an enchant says "done".
  - Every line has a Change button, so it is plain that the enchant can be
    swapped. The list it opens shows the cost next to each enchant and a
    tooltip with what the enchant gives, its materials and who knows it.
- Enchants, all view: click a slot's line to fold or unfold its list, or use
  Fold all.
- Materials that bind when picked up are marked in red (+BoP) on the line and in
  the tooltip. They cannot be bought, so they stay off the buy list and out of
  the cost.

## 0.23.0

- New tab: Enchants.
  - Suggested: one enchant per slot for your class and spec (weapon, two-hand,
    off-hand, shield, necklace, cloak, chest, bracer, gloves, boots). The picks
    are a starting point: click an enchant to pick another one for its slot.
  - All enchants: every enchant of the game by slot, with a slot filter.
  - Each line shows what the materials cost, from the same price sources as
    Consumables. The tooltip lists the materials with their prices.
  - Tick the enchants you want and press Add to buy list: the materials of all
    of them go on the buy list together, minus what you own already.
  - The last column names the guild members who know the recipe (green =
    online). This comes from guild members who have OKS Raid 0.23.0 or newer:
    an enchanter's list is read when they log in and when they open their
    Enchanting window, and it is shared in the guild.

## 0.22.2

- The roll popup no longer shakes at its border while it grows for new rolls:
  it is held by its top edge and grows downward in whole pixels.

## 0.22.1

- +1 table names can be 32 letters long instead of 20, so a name with a full
  date fits ("Hyjal Summit 23/12/26"). The table buttons are wider to show it.
  Names saved before were cut at 20: rename the table once to get the rest back.

## 0.22.0

- Rolling out an item now has one hotkey. Holding Alt (or another key) and
  clicking the item is gone, and so is its switch. Set the key in Options,
  Rolling out, "Roll-out key": it can be a key alone or with Alt, Ctrl or Shift,
  such as F9 or Shift+G. Put the mouse on the item and press it.
- If you only used Alt + click until now, set a roll-out key once.
  /okl roll and a shift+clicked item still works too.

## 0.21.0

- The officer Options page is tidied into blocks with a heading and a line each:
  Loot options, Rolling out, Roll popup, Window, Awarding, and Loot officers and
  data. Nothing was removed, things only moved next to what they belong with.
- The roll-out keys read as plain lines now: the key you hold while clicking, a
  key of your own, and the simple roll key, each with its button in one column.
- The key to hold and the auto loot quality are picked from a list instead of
  clicking through the choices.
- Ask for data, Export and Import sit together.

## 0.20.0

- The addon is now called OKS Raid (it was OKS Loot): it does loot, +1 tables and consumables. Only the name you see changed: the title in the addon list, the windows, the chat lines and the minimap button. The folder is still OKSLoot and all saved +1s, history and settings stay, and it keeps working with guild members who are on an older version. /okl still works; /okr and /oksraid are new.

## 0.19.2

- Roll-out: your own roll popup opens the moment you start the roll. It no longer waits for the message to come back from the server.
- Roll messages (start, rolls, winner, end) now go out before the guild data exchange, and a blocked data message no longer holds them for 10 seconds. This was the likely cause of popups showing up seconds late for everyone.

## 0.19.1

- The pick lists (tables, History table, Look, consumable items and categories) are bigger: larger text and wider.

## 0.19.0

- Consumables can be changed to your own needs (kept per character):
  - "Add row" at the bottom adds a row of your own: pick one of the list's categories or type the name of a new category, give it a short name, and drop or shift-click the item into the Item box (an item ID works too). A new category gets its own heading at the end of the list.
  - Click the item of any row to add another item to that row (an alternative that does the same job), to remove an item you added, or to remove a row of your own.

## 0.18.4

- Lists that scroll (+1s, History, Consumables) have a scroll bar on the right when there is more than fits. Drag it, click it, or use the mouse wheel. Consumables also says under the list how many lines are below.

## 0.18.3

- Settings page of members: the loot options list showed only its first line. Every option is on its own line again.

## 0.18.2

- Look "WoW": the rows of the roll popup were white. Rows are dark bands again.

## 0.18.1

- Look "WoW": the window background is nearly solid, so the text is easy to read over the game world.

## 0.18.0

- Look "WoW": rebuilt from the game's own parts, on every window and popup and not only in Options. Windows, the roll popup and the buy list get the game's dialog border, buttons and tabs are the game's red buttons, text boxes are the game's input boxes, the x is the game's red close button, and list rows are faint bands without lines. In the roll popup each option keeps its colour as a bar under the label. The Flat look is unchanged.
- History: the button is now "Post" and posts the loot of the table you are looking at, everything awarded since that table was last reset.
- Consumables: the list shows 21 rows instead of 15 and fills the window down to the "To buy" line.

## 0.17.0

- History: one list per +1 table. A "Table" button on top opens a list of the tables (and "All tables"); it follows the table in use until you pick another. The paging by raid day is gone: the list is continuous, newest first, with the date on each line. "Post last raid" posts the newest raid day of the list.
- Options and Settings: Look opens a list to pick from (Auto, WoW, Flat) instead of changing on every click.

## 0.16.1

- Consumables: the cost tooltip no longer stays on "(loading name...)". The material names are asked for when the list is drawn, and a tooltip that still misses one redraws by itself while the mouse stays on it.

## 0.16.0

- Officers: a "Member view" button at the top right of the window shows the addon the way a raider has it: read only +1s and History, the Settings page in place of Options, no roll-out keys. Click "Back to officer view" to return. It also ends when you close the window or reload.

## 0.15.1

- +1s and History: the list shows 25 rows instead of 16, so a 20 man raid fits without scrolling. The window keeps its size, the rows use the empty space that was under the list.

## 0.15.0

- Consumables, mages: the mage scrolls are in the list. A "Staff imbue scroll" row (Greater Flame for fire, Greater Frost for frost, Precision for arcane, with the other imbues as alternatives to click) and a "Familiar scroll" row (Scroll of Cat Familiar). Both are ticked from the start and counted at one per hour of raid.

## 0.14.3

- Roll window: right click on a player now asks first ("Remove X's roll and let them roll again?" or "Show the roll popup to X again?"), so a stray right click cannot throw a roll away.

## 0.14.2

- Fixed: a simple roll started while you were alone showed the normal loot option buttons, so your roll had the wrong range and was ignored. It now shows only Roll and Pass. In a group it was already right.

## 0.14.1

- Roll window: right click a "Passed" or "Timed out" row to show the roll popup to that player again, for them only (they also get a whisper). It already worked on a roll; now it works for someone who passed by mistake or missed the timer.

## 0.14.0

- Simple roll, for BoE and quest items: a second key of your own (Options, "Simple roll ... Key: Set key"). Put the mouse on an item and press it: everyone gets a popup with only Roll and Pass, /roll 100, the highest roll wins, and no +1 is counted. /okl simple and a shift+clicked item does the same.
- The simple roll uses the same windows as a normal roll and is saved in History as "Roll".

## 0.13.3

- Passes and timeouts are now rows in the rolls list, not a line of text at the bottom. In the master looter's roll window and in everyone's popup, a player who passed shows as a grey "Passed" row and, once the roll is closed, a player who gave no answer shows as an orange "Timed out" row.

## 0.13.2

- Fixed: pressing Escape (or anything else that hid the roll window) cancelled the roll and closed the popups for everyone. Escape no longer touches the roll window, and hiding it never cancels the roll.
- Only the x on the roll window cancels a roll, and it asks first. If the window is ever out of sight, /okl roll brings it back.
- The roll-out key of your own (F9 or any other key) has its own button now, "Set key", next to the Alt button in Options: click it and press the key. Right click removes it. /okl key does the same. The key now also works when you are alone, so you can try it.

## 0.13.1

- Auto loot: new switch "and all BoE". Every bind on equip item also goes to the chosen player, whatever its quality, so only bind on pickup items above your quality stay for the roll.

## 0.13.0

- Auto loot for the master looter (Options, "Auto give loot up to"): when you open the boss loot, every item from green up to the quality you pick (Green, Blue or Epic) goes straight to one player you name, or to you when the name is empty. Better items stay for the roll. Each time it is noted in History.
- Off by default. Quest items and the item being rolled are never touched. The game's loot threshold decides which items a master looter can hand out at all.

## 0.12.5

- Roll-out with any key of your own: right click the key button in Options (or Settings), press the key you want, then put the mouse on an item and press it. Escape while picking removes the key. Holding Alt (or your modifier) and clicking still works.
- Your own key is only active while you are in a group and you are the one who rolls items out, so it does not take the key from its usual action the rest of the time.

## 0.12.4

- Minimap button: the ring, background and icon stay centred and in proportion when a minimap button bar resizes the button.

## 0.12.3

- Options tab tidied: the settings sit in two clean columns with nothing overlapping (Disenchanter no longer sits on top of a switch), the loot officers note shows in full on two lines, and the window is a little taller to fit.

## 0.12.2

- Roll window: the Award button shows whether it can hand the item over. Gold "Award to X" when the boss loot window is open and the player can receive it; grey "Award to X (trade)" when it cannot, in which case a click only records the award and you trade the item yourself.

## 0.12.1

- The roll closes as soon as everyone online has rolled or passed, without waiting for the timer. Players without the addon cannot pass with a button, so with them it still waits for the time.
- When the roll closes (everyone answered, Stop, or time), the popups stop their timer too.

## 0.12.0

- The roll popup now shows everyone's rolls, in the same window. After you roll or pass it stays open and lists each player with their option, their +1s in that option and their roll, sorted the way the master looter sees them. Rows slide in, move when the order changes, the leader glows, and the winner is highlighted before the window fades out.
- The master looter needs this version too: their copy sends the rolls. With an older master looter the popup works as before.
- "Passed" names are listed at the bottom. The x in the corner closes the window.
- Settings: "Show everyone's rolls in the roll popup" (on by default). Test popup now plays a demo with made-up rolls.

## 0.11.2

- Export and Import moved from the +1s tab to Options (Settings for a master
  looter who is not an officer). "Check versions" took their place on the
  +1s tab, next to "Post to raid".

## 0.11.1

- Minimap button: round, with a small icon inside the gold ring, like other
  addons' minimap buttons.

## 0.11.0

- Look: the windows now use the game's own look by default (rounded border,
  red buttons with gold text, check boxes). The flat EllesmereUI look is
  still there. "Look" in Options or Settings switches between Auto, WoW and
  Flat (`/okl look wow|flat|auto`), then asks for a reload. Auto picks Flat
  when EllesmereUI is loaded and WoW otherwise.

## 0.10.2

- Roll window (master looter): no coloured border around the window any
  more. The item icon keeps its quality colour.

## 0.10.1

- Roll window: more room between the rolls and the notes at the bottom.
- Roll popup: the item's name and quality colour now come from the master
  looter (sent with the roll), because the game does not always give an
  item's name from its ID. No more "[Item 12345]" in white. Both sides need
  0.10.1.

## 0.10.0

- +1 tables: a guild with several raids keeps one +1 table per raid group
  (for example Raid 1, Raid 2, 20 man). The "Table" button on the +1s tab
  picks the table; officers add, rename and remove tables there. The master
  looter's pick is the table the raid uses and everyone's window follows it.
  Awards, undo and History lines remember their table. What you had before
  is the table "Main".
- Weekly reset: "Reset table" sets the table in use back to 0 and moves its
  +1s to History. Hover that History line to read them, right click it to put
  them back. Removing a table keeps its +1s in History the same way.
- Tables and their +1s sync between officers (both sides need 0.10.0; older
  versions only see the first table).
- Roll window: when the time is up it says so instead of "Waiting for
  rolls", and it lists who timed out (counted as a pass). While the roll is
  open it lists who has not answered yet.
- Roll popup: an item your game has not seen yet no longer stays "[Item
  12345]" in white; the real name and quality colour appear once it loads.
  The item tooltip opens beside the popup and no longer covers the buttons.
- Windows: they reopen where you left them, a click brings a window to the
  front, the roll window and the popup always sit above the main window (no
  more windows drawn through each other), and "Lock the windows in place"
  (or `/okl lock`) stops them from being dragged.

## 0.9.5

- History lines for changes are specific: which loot option was added,
  removed, renamed, moved or got another roll or +1 pool, the old and new
  officer rank, and who was made or removed as loot officer.
- Roll-out key: choose the key that rolls an item out with a click (Alt,
  Ctrl, Shift, or two of them) with the button next to the switch. The click
  only works for the group's master looter (with no master looter set,
  officers can still use it). `/okl roll` still works for officers.
- Loot officer names: only the Guild Master and the guild officers can add or
  remove them, or change the officer rank. A loot officer added by name
  cannot add others. The names now sync to everyone.
- A master looter who is not Guild Master, officer or a named loot officer
  has no Options tab.

## 0.9.4

- The window keeps one width on every tab (the wider Consumables width), so
  it no longer jumps when you switch tabs.
- Removing a player from the +1 table now remembers what they had. The
  History line shows it, and a right click on that line gives the +1s back.

## 0.9.3

- Roll popup: every button has its own colour (the same colours as in the
  roll window: first option green, second gold, third blue, fourth purple)
  and Pass is grey.
- Raiders can no longer turn off the roll popup: it always shows when an item
  is rolled out. Only the Guild Master and the officers keep that switch.

## 0.9.2

- The Options tab (loot options, officer rank, officer names) is for the
  Guild Master and the officers only. A master looter who is not an officer
  still changes +1s, awards and history, and sees the roll settings under
  Settings.

## 0.9.1

- Guild officers are loot officers with no setup: every rank that can talk in
  officer chat counts, next to the Guild Master, the officer rank number and
  the names in Options. `/okl who` shows what the game reports.
- +1s tab: right click a player's name to remove them from the table (alts,
  people who left). The removal is logged in History and syncs to everyone.
  Players in your current group stay listed, with zeros.

## 0.9.0

- Two raids at the same time: +1s now merge per player and loot option.
  Every counter remembers when it last changed and the later change wins, so
  one raid's +1s no longer replace the other's. A copy that holds changes
  the sender lacks sends them back by itself.
- Both sides need 0.9.0 for the merge. Data from an older version still
  replaces the whole +1 table, as before.

## 0.8.4

- Edit rights: the Guild Master and the loot officers can always change +1s,
  awards, history and loot options, whoever is master looter. The master
  looter can change them too, even when not an officer. Every change by hand
  is still logged in History for everyone.

## 0.8.3

- The window is wider on the Consumables tab. Item names and the Cost column
  have more room, and a row that buys its materials reads "mats" and the
  price clearly.

## 0.8.2

- Consumables: tidier columns. Shorter headers, and a row that buys its
  materials shows a blue "m" with the price, so it no longer runs into the
  Buy column.
- The Cost tooltip fills in material names as soon as the game has loaded them.

## 0.8.1

- The recipe data moved into an existing file, so the materials show after a
  /reload and no game restart is needed.
- Consumables: every row that can be made from materials shows a small "m"
  in the Cost column, green when the materials are cheaper. Hover Cost to see
  them, click to buy the materials instead.

## 0.8.0

- Consumables: item or materials. The Cost column compares buying the item
  with buying what it is made from. A green star means the materials are
  cheaper; hover Cost for both prices and the list of materials, click it to
  put the materials on your buy list instead. Vendor materials (vials,
  spices) are priced but never put on the auction house list.
- Quest rewards that bind when picked up (the Blasted Lands buffs, Juju
  Power, Juju Might) put what the quest asks for on the buy list.
- Oils with charges count as several uses, so you need fewer of them.
- When you become the master looter, the addon asks the officers for the
  newest +1s and history right away, so a fresh copy does not start from zero.
- Test popup: Thunderfury now shows in legendary orange.

## 0.7.3

- Version check for loot officers and the master looter: the "Raid versions"
  button in Options, or /okl versions, asks everyone in your group which
  OKS Loot version they have and prints who is up to date, who is on an old
  version and who did not answer. Players need 0.7.3 or newer to answer.

## 0.7.2

- Consumables: a flask always counts as 2 hours, so a 4 hour raid needs 2.
  Before, another time in the flask's tooltip could be read as its duration.

## 0.7.1

- Consumables: Have counts everything in the row. If you own an alternative
  that does the same job, the row shows ok whichever one is selected.
- What is still in your bank is shown in blue next to what is in your bags
  ("2 +5"), and the line at the bottom says how many to take out.

## 0.7.0

- Consumables are now listed per spec, not per role. Pick your spec at the
  top; the rows come from the consumable tables of the Wowhead class guides
  for WoW: Forever. What a guide marks as highly important is ticked.
- The list is split into sections (flask, elixirs, food and drink, weapon,
  Blasted Lands, potions) so it is easier to read.
- Alternatives are shown as icons next to each item. Hover one to see it,
  click it to bring that one instead.
- Health and armor is one row (Elixir of the Phalanx gives both), and all
  magic protection potions are one row where you pick the school.
- Your ticks and picks on this tab are reset once, because the rows changed.

## 0.6.2

- Consumables: the Potions per hour box is gone. Buffs are counted from how
  long they last; potions are counted one per pull, and the pulls per hour
  follow your wipes per hour (never fewer than 2).
- Raid length starts at 4 hours.

## 0.6.1

- Consumables: the Wipes box is now wipes per hour and starts at 4. Elixirs
  and food are counted so that you can use a new one after every wipe.
  Flasks, oils and stones stay through death and are not affected.

## 0.6.0

- Consumables: the list is rebuilt from the stacking groups of the Wowhead
  raid consumables guide for WoW: Forever. One row per group of things that
  do not stack (flask, each elixir kind, food, weapon oil or stone, Blasted
  Lands buff, potions, protection potions), with the best one first and the
  cheaper choices in the row's menu.
- Rows follow your role and class (rage potions for warriors and druids,
  Thistle Tea for rogues and so on). No explosives.
- Only the core rows are ticked at the start; the rest is there to tick when
  a fight asks for it. Potions per hour now starts at 2.
- Your old ticks and picks on this tab are reset once, because the rows changed.

## 0.5.2

- In a group with master loot only the master looter can change anything (roll out, award, +1s, undo, loot options). Other officers see everything but cannot edit while someone else is master looter. Without a master looter: the Guild Master and the loot officers.
- Options are shown to the Guild Master, loot officers and the master looter only.
- Every change made by hand is written to the History for everyone: +1 added or removed, +1s reset or imported, loot options changed, awards undone.
- An undone award is now removed on everyone's copy, and the undo stays as a line in the History.

## 0.5.1

- Only the Guild Master is a loot officer by default (was the top two ranks, which made members officers in some guilds). Set more ranks or names in Options.
- The window shows "Loot officer" or "Raider, read only" next to the version. /okl who tells you your rank and why.

## 0.5.0

- New Consumables tab for everyone: pick your role and the raid length, see the best consumable of each kind and the lower ranks, how many you need, have and must buy, and what it costs.
- Resistance rows (fire, nature, shadow, frost, arcane) for every role, off until you tick them.
- Wipes box: elixirs end when you die, so each expected wipe adds one more of each.
- Prices from your own auction house check, Auctionator, TSM or Naowh.
- Buy list: Add to buy list, then buy at the auction house (Check prices, then one click per item). /okl cons, /okl buy.
- What each item gives and how long it lasts is read from its tooltip in game.

## 0.4.0

- Loot officers by guild rank (Options: ranks 0 to N, default Guild Master and the next rank), plus extra names.
- Raider view: everyone who is not an officer sees +1s and history read only, and a small Settings tab (popup, minimap button). No edit, award, reset or import.
- Officers share the loot options and officer rank too, so every popup matches.
- Raiders ask for the latest data at login; one officer answers, only when it has newer data.
- Minimap button: left click opens the window, right click options/settings, drag to move. /okl minimap hides it.
- Only loot officers can roll out items.

## 0.3.3

- Right click a roll = reroll for that player only: whisper + popup to them, 15 sec if the roll was closed, other new rolls ignored, closes again after their roll.

## 0.3.2

- History keeps who passed and who did not answer for each item (hover the row).
- No winner button logs "All passed". DE button gives the item to your disenchanter (Options) and logs "Disenchanted".
- Right click a roll in the loot window to remove it (wrong button): the player can roll again.
- Only one roll-out at a time; a second Alt+click waits until the current one is finished.

## 0.3.1

- Roll popup and loot window follow the item's quality color (window edge, icon border, timer bar).
- Item tooltip also shows when hovering the icon.

## 0.3.0

- First release.
- Loot options you set yourself: name, roll range, order (the top one wins first) and whether winning it costs a +1 from that option's own pool. Default: MS Need (/roll 100), MS Greed (99), OS Need (98), OS Greed (97), all with +1s. Pass is always there.
- Alt+click an item (bags, loot window or chat link) to roll it out. Raiders with OKS Loot get a popup with a button per option and Pass; everyone else types /roll.
- Roll window for the master looter: rolls sorted by option, then fewest +1s in that option, then the roll. Ties get a Reroll button. Award hands the item over by master loot and adds the +1.
- +1s tab (click to change, post to raid, export, import, reset), History tab grouped per raid night (right click to undo an award) and Options tab.
- Loot officers: +1s and history are shared through the guild with the officers on your list.
