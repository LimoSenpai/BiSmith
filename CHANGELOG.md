# Changelog

Every set of changes raises the version: the last number for fixes and small additions, the middle one for bigger features. Changes go under Unreleased until a release, and become the draft of its release notes.

## Unreleased (1.1.2)

- A banner and a sound when you come into a city or inn, take a piece off there, enter a dungeon or raid, or get a ready check, wearing fewer than 4 of the tier pieces you own. Close it with its button, a right click or Escape. It is off until you turn it on in the options, and `/bismith 4set` checks right away.
- "To get" is easier to read: a header for each raid, dungeon or boss, raids grouped by boss, items in columns with their icon, and a chance bar on "Bonus roll". A new **Icons** layout shows the items as icons instead, chosen for each page.
- Every item under "To get" says which slot it is for.
- "To get" has a new **Bonus roll** tab: every raid boss and Mythic+ dungeon, ordered by the chance that one roll gives you something on your list. It counts what you own and what you already rolled, and says when another loot specialization would do better.
- The Great Vault marks the rewards that are on your list: "BiS" on the ones you still want, a tick on the ones you already have as good. You can turn it off in the options.
- With LimoUI installed, BiSmith's options are a page in the LimoUI window, and the cog, the minimap button's right click and `/bismith options` open it. Without LimoUI nothing changes.
- A "What's new" window shows the notes after an update, together with those of your other LimoUI addons. Open it again from the options.
- BiSmith is now a data broker, so it can be added to EllesmereUI DataBars (in its Plugin list) and other broker displays. The clicks work like on the minimap button.

## 1.0.0

The first release. BiSmith shows the best-in-slot gear for your spec, what you already own and where to get the rest.

### Your list

- Ready-made lists for all 40 specs: Overall, Raid and Mythic+, for patch 12.1.7. The picks come from the guides on [Icy Veins](https://www.icy-veins.com), and the list menu gives you the link to your guide.
- Three views: slim list, character sheet or wide table.
- Or import your own list as SimulationCraft text.
- Choose your own enchant or gem for a slot, if you prefer another than the list's.

### What is still missing

- "To get" shows where the missing items come from, sorted into dungeons, raids and everything else, and which dungeon to run next.
- Missing enchants, empty sockets and embellishments are shown, also on worn gear that is not on your list.
- An item you own below the list's item level counts as not done yet. You can tick it as "Good enough for me".
- A tick on the icon marks the slots where you already have your best-in-slot piece.
- Click an item to see its boss in the Adventure Guide.

### While you play

- Items from your list say "BiS for you" in their tooltip.
- An alert when such an item drops for you or can be rolled for.
- Open BiSmith with `/bismith`, the minimap button or a button on the character window.
- Matches EllesmereUI if you use it. You can turn that off.
