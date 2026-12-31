# OKS Raid (was OKS Loot)

A loot addon from **One Knight Stands** for WoW Forever. You decide the roll options, and each option keeps its own +1 pool, so a player who won an MS Need item last week still has a fair chance on an OS Greed roll tonight.

## How it works

1. The master looter puts the mouse on an item (loot window, bags or a chat link) and presses the roll-out key, a hotkey of their own choice.
2. The raid sees a raid warning with the roll ranges, for example: MS Need /roll 100, MS Greed /roll 99, OS Need /roll 98, OS Greed /roll 97.
3. Raiders with OKS Raid get a small popup with one button per option and Pass. Everyone else just types /roll. Pugs don't need the addon.
4. The master looter sees the rolls sorted by option (top option first), then by fewest +1s in that option, then by the roll. One click on Award hands the item over by master loot and adds a +1 to that option's pool.

## Features

- **Your own loot options**: up to 6, each with a name, a roll range, a place in the order and a +1 pool you can switch on or off. Pass is always there.
- **Loot presets**: keep several sets of loot rules (options, +1 pools, hidden rolls, roll time) and switch with one pick, for example Guild and Pug.
- **Pug style rolls** (optional): one loot option at a time with a countdown in chat, for example MS first and then OS, everyone on /roll 100. Late rolls are listed apart.
- **Soft reserves from softres.it**: paste the export of your raid; when a reserved item is rolled out, chat names the reservers and their rolls are listed first.
- **Separate +1 pools**: winning an MS Need item only raises MS Need +1s.
- **Roll popup** for raiders who have the addon. One click rolls the right range.
- **Roll window** for the master looter: live rolls, passes, a tie warning with a Reroll button, and Award with master loot (or a reminder to trade).
- **+1s tab**: every player's +1s per option. Click to add or remove, post them to raid chat, export, import or reset (for a new tier).
- **History per raid night**: every award with time, item, player, option and roll. Browse raid by raid, post a raid's loot to chat, right click to undo a mistake.
- **Loot officers by guild rank**: pick which guild ranks are loot officers (plus extra names). Officers keep +1s, history and loot options in sync through the guild channel.
- **Raider view**: everyone else sees the +1s and loot history read only, with a small settings tab. They can't edit, award or reset anything.
- **Consumables planner** (for every raider): pick your role and the raid length and see the best flask, elixirs, food, weapon oil or stone and potions, with lower rank alternatives, how many you need, how many you have and what the rest costs. Resistance potions are there too when a raid asks for them.
- **Enchants** (for every raider): a suggested enchant per slot for your class and spec, the full enchant list by slot, what the materials cost, which guild enchanters know the recipe, and one click to put the materials of everything you ticked on the buy list.
- **BiS list of your guild**: the officers keep one best in slot list per spec (best, 2nd and 3rd, in character sheet order) and it is shared with the guild. The addon ships no list of its own. The roll popup shows which specs an item is BiS for, puts a badge on the icon when it is BiS for you, and marks who already has it. Optional: the same line in item tooltips.
- **Hidden rolls** (optional): rolls stay hidden until the roll closes, then they are revealed.
- **Buy list**: send what is missing to the built-in buy list and buy it at the auction house. Prices come from your own check, Auctionator, TSM or Naowh.
- **Minimap button** to open the window (drag to move, `/okl minimap` to hide).
- **Flat, dark look** that fits EllesmereUI and similar UIs.

## Commands

`/okl` window · `/okl options` loot options and settings · `/okl history` loot history · `/okl roll [item]` roll out an item · `/okl sync` ask the officers for data · `/okl test` show the roll popup · `/okl cons` consumables · `/okl ench` enchants · `/okl buy` buy list · `/okl minimap` show or hide the minimap button

## Notes

- WoW Forever blocks addon messages during boss fights. Popups and officer sync wait and send after the fight; /roll in chat always works.
- Only one person needs to run the loot. Officers and raiders install it for the popup and the shared +1s.
