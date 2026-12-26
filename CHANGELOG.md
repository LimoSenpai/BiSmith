# Changelog

Changes since the last release go under Unreleased and become the release notes.

## Unreleased

First version, 0.1.0.

- See your best-in-slot gear in three views: slim list, character sheet or wide table. BiSmith remembers the one you pick.
- See which enchants, gems and embellishments are missing on gear you already own.
- The "To get" tab shows where the missing items come from, and what to buy now and later.
- Ready-made lists for all 40 specs: Overall, Raid and Mythic+. The picks come from the guides on [Icy Veins](https://www.icy-veins.com), patch 12.1.7.
- Import a SimulationCraft gear list.
- Matches EllesmereUI if you use it.
- Item tooltips stay in one place beside the window, always with the "Equipped" comparison. Where they go depends on the free space on your screen, so they cover the list only when there is no other room.
- A minimap button, on by default. Click it to open or close BiSmith, middle-click it for "To get", right-click it for the options, and drag it around the minimap to move it.
- Items from your list say "BiS for you" in their tooltip, wherever you see them: bags, loot, links, vendors and the Adventure Guide.
- An alert when an item from your list drops: a message and a sound when you can roll for it, and when you get it.
- A small options window, where you can turn the minimap button, the "BiS for you" line and the drop alerts off. Open it with the cog in the title or `/bismith options`.
- For the developer: `python tools/build_lists.py --all` rebuilds the lists in `Data/`. Players never need it.
