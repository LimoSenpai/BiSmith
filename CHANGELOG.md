# Changelog

Changes since the last release go under Unreleased and become the release notes.

## Unreleased

First version, 0.1.0.

- See your best-in-slot gear in three views: slim list, character sheet or wide table. BiSmith remembers the one you pick.
- See which enchants, gems and embellishments are missing on gear you already own.
- An embellishment only counts when it is the one the list asks for. A different one shows what is on the item now, and looks different from a missing one.
- The "To get" tab shows where the missing items come from, and what to buy now and later.
- "To get" has separate tabs for dungeons, raids and everything else. Dungeons are ranked by how many items you still need there, and the best one says "Run next".
- Ready-made lists for all 40 specs: Overall, Raid and Mythic+. The picks come from the guides on [Icy Veins](https://www.icy-veins.com), patch 12.1.7.
- See missing enchants and empty sockets on everything you wear, also on gear that is not on the list. Only slots that take an enchant this season count, and only at the highest level.
- Import a SimulationCraft gear list.
- Item level counts: an item you own below the level of the list says "Owned, too low" with both levels, and stays in "To get". If yours can still reach that level it is under "Upgrade", otherwise under the place where a better one drops. If you can't or won't get a better one, right-click the item and tick "Good enough for me".
- In the game's standard look, the open tab stays lit and has white text.
- Matches EllesmereUI if you use it. Prefer the game's standard look? Turn off "Match EllesmereUI" in the options.
- Item tooltips stay in one place beside the window, always with the "Equipped" comparison. Where they go depends on the free space on your screen, so they cover the list only when there is no other room.
- Click an item to see the boss that drops it in the game's Adventure Guide, on the highest difficulty. This works in every view and in "To get". In the slim list the first click shows the details, as before, and the second opens the guide. Not possible during combat.
- A minimap button, on by default. Click it to open or close BiSmith, middle-click it for "To get", right-click it for the options, and drag it around the minimap to move it.
- Items from your list say "BiS for you" in their tooltip, wherever you see them: bags, loot, links, vendors and the Adventure Guide.
- An alert when an item from your list drops: a message and a sound when you can roll for it, and when you get it.
- A small tick on the icon shows the slots where you already have your best-in-slot piece.
- A BiSmith button on the character window: a tab at the bottom right, or a tab at the side. Pick one, or turn it off, in the options.
- Choose your own enchant or gem for a slot: right-click the item, or use the dropdowns under the slim list. "List's pick" takes you back. The choice covers every enchant and gem in the guides, and the enchant on your item now.
- A small options window, where you can turn the minimap button, the "BiS for you" line and the drop alerts off, and the EllesmereUI look if you have EllesmereUI. Open it with the cog in the title or `/bismith options`.
- "Link to this guide" in the list menu shows the address of the Icy Veins guide your list comes from, ready to copy.
- BiSmith now has a licence (MIT) and a credits file.
- On very light class colors (Priest, Rogue) a switch that is on has a dark knob, so that you can see it.
- For the developer: `python tools/build_lists.py --all` rebuilds the lists in `Data/`. Players never need it.
