# BiSmith

World of Warcraft addon for planning best-in-slot gear. Part of the LimoUI Suit.

It shows the best gear for your spec, what you already own, where to get the rest, and which enchants, gems and embellishments are still missing.

## Use

- `/bismith` opens the window. So does the addon menu at the minimap.
- Click an item to open the boss that drops it in the Adventure Guide. In the slim list, click the selected item.
- The minimap button opens it too. Middle-click it for **To get**, right-click it for the options, and drag it to move it. You can turn it off in the options.
- With EllesmereUI DataBars or another data broker display, you can also add BiSmith to a bar from its list of plugins.
- The cog in the title, or `/bismith options`, opens the options. With EllesmereUI installed, you can turn off **Match EllesmereUI** there for the standard look. With LimoUI installed, the options are a page in its window instead.
- The three small buttons in the title switch between **Slim list**, **Character sheet** and **Wide table**.
- **To get** lists what is missing in three tabs. **Dungeons** starts with the one where you still need the most items, marked "Run next". **Raids** goes by raid. **Other** has upgrades, crafted items, gear you wear that is not finished, and what to buy now and later.
- **List** and **Icons** above **Dungeons**, **Raids** and **Bonus roll** switch between lines with item names and blocks with item icons. Each page remembers its own.
- **Bonus roll**, also under **To get**, orders raid bosses and Mythic+ dungeons by the chance that one roll gives you something on your list. It goes by your loot specialization, leaves out what you already rolled, and counts an item you own only if the roll would have a higher item level. If it misses an item you rolled earlier, right-click it and tick **Already rolled**.
- **List** picks a ready-made list: Overall, Raid or Mythic+.
- Everything you wear is checked for a missing enchant or an empty socket, also when it is not on the list. The line at the bottom and **To get** name those items. A hollow yellow dot marks the slot when you don't have its listed item yet.
- **Import** takes a pasted SimulationCraft gear list. Items it does not know are marked, not guessed.
- Item tooltips everywhere say **BiS for you** if the item is on your list, and an alert tells you when one drops for you or can be rolled for. Both can be turned off in the options.

A small tick on an icon means your best-in-slot piece is in that slot.

To ask for another enchant or gem than the list does, right-click the item, or use the dropdowns under the slim list. You can choose any enchant or gem the guides name, and keep the enchant that is on your item now. **List's pick** takes you back.

BiSmith can warn you about your tier set; turn it on in the options. Then, if you own 4 pieces of the tier set but wear fewer, a banner and a sound tell you when you come into a city or inn, take a piece off there, enter a dungeon or raid, or get a ready check. Close it with its button, a right click or Escape. `/bismith 4set` checks right away, even while the warning is off.

A **BiSmith** button on the character window opens it too: a tab at the bottom right, or a tab at the side. Choose in the options.

An item you own below the item level of the list is not done yet: it has a yellow arrow in the slim list, and all views say "Owned, too low" with both levels. **To get** puts it under **Upgrade** if yours can still reach the level. Right-click it and tick **Good enough for me** if you don't want a better one. That is saved for each character.

In the slim list a filled dot means done, yellow means missing on gear you own, hollow gray means you don't have the item yet, and a hollow dot in your class color means something else is on it.

## Credit

The ready-made lists are the picks of the gear guides on [Icy Veins](https://www.icy-veins.com).

In the game, open the list menu and click **Link to this guide** to copy the address of the guide your list comes from.

## Licence

MIT, see [LICENSE](LICENSE). The picks from Icy Veins are used with their permission and are not part of that licence, see [CREDITS.txt](CREDITS.txt).

## For the developer

- `python tools/build_lists.py --all --refresh` reads the guides again and writes `Data/`.
- `python tests/test_gear.py`, and the other tests in `tests/`, run the addon in a simulated WoW (`pip install lupa`).
- `python tools/make_media.py` draws the images (`pip install pillow`).
- `git archive --format=zip --prefix=BiSmith/ -o BiSmith.zip HEAD` makes the file for players from the last commit. `.gitattributes` says what it leaves out, and `python tests/test_package.py` checks it. Nothing is uploaded by itself.
