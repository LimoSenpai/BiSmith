# Changelog

Every set of changes raises the version: the last number for fixes and small additions, the middle one for bigger features. Changes go under Unreleased until a release, and become the draft of its release notes.

## Unreleased (1.1.3)

### Improved

- Ready for patch 12.2.
- BiSmith's page in LimoUI no longer has its own "What's new" button. LimoUI's window has one for all addons.
- In a new season, the Bonus roll tab says that it has no data for it yet, instead of showing last season's raid bosses.

### Fixed

- The Great Vault note in "What's new" now has an icon.

## 1.1.2

### New

- A 4-set warning: a banner and a sound if you wear fewer than 4 of the tier pieces you own. It checks when you come into a city or inn, take a piece off there, enter a dungeon or raid, or get a ready check. It is off until you turn it on in the options. `/bismith 4set` checks right away.
- A Bonus roll tab under "To get": raid bosses and Mythic+ dungeons, ordered by the chance that one roll gives you something on your list. It also says when another loot specialization would do better.
- The Great Vault marks the rewards that are on your list "BiS", or ticks them if you already have them as good.
- BiSmith is a data broker, so you can add it to EllesmereUI DataBars or another broker display.
- A "What's new" window after an update.

### Improved

- "To get" is easier to read, with headers per raid, dungeon or boss, items in columns with icons, and the slot for every item.
- A new Icons layout for "To get", chosen for each page.
- With LimoUI installed, BiSmith's options are a page in the LimoUI window.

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
