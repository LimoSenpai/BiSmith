"""A click on an item opens the boss that drops it in the Adventure Guide."""
from wow import Client, check, finish, plain

c = Client()
g, ns = c.g, c.ns
w = c.open()


def click(frame):
    g.opened = None
    frame.Fire(frame, "OnClick")
    return g.opened and plain(g.opened)


def find(frames, wanted):
    return next(f for f in frames.values() if f.shown and f.row and wanted(f.row))


def hint(frame):
    frame.Fire(frame, "OnEnter")
    return [l for l in plain(g.GameTooltip.lines) if "Adventure Guide" in l]


trinket = lambda row: row.id == 270175
raid = {"difficulty": 16, "instance": 20, "encounter": 2, "item": 270175, "tier": 2}
click(w.views.sheet)
check("before the journal is read, a click does nothing", click(find(w.pages.sheet.rows, trinket)) is None and not g.EncounterJournal)
g.runTimers(12)

for key in ("sheet", "table"):
    click(w.views[key])
    row = find(w.pages[key].rows, trinket)
    check(f"{key}: a click opens the boss, on Mythic, at the item", click(row) == raid, plain(g.opened))
    check(f"{key}: the tooltip says so", hint(row) == ["Click to show it in the Adventure Guide"], hint(row))

click(w.views.slim)
row = find(w.pages.slim.rows, trinket)
check("slim: the tooltip says two clicks", hint(row) == ["Click twice to show it in the Adventure Guide"], hint(row))
check("slim: the first click only shows the details", click(row) is None and w.pages.slim.details[1].text == row.row.name)
check("slim: the second opens the boss", click(row) == raid)

click(w.tabs.get)
row = find(w.pages.get.lines, trinket)
check("To get: a click opens the boss", click(row) == raid)
g.names[270175] = "Trinket"; g.modified = True
check("a modified click still links it in chat", click(row) is None and "270175" in g.chatLink)
g.modified = False
g.combat = True
check("in combat: the game's usual message, nothing opens", click(row) is None and "combat" in g.errorText)
g.combat = False

click(w.pages.get.tabs.other)
crafted = find(w.pages.get.lines, lambda r: r.kind == "crafted")
check("a crafted item: nothing happens, and no hint", click(crafted) is None and hint(crafted) == [])
click(w.pages.get.tabs.raids)
tier = find(w.pages.get.lines, lambda r: r.dropID and r.dropID != r.id and ns.JournalPlace(r.dropID))
check("a tier item opens what you put in the Catalyst", click(tier)["item"] == tier.row.dropID != tier.row.id)

ns.OpenJournal(158366)
check("a dungeon opens on Mythic+, on the season's page", plain(g.opened) == {"difficulty": 8, "instance": 30, "encounter": 3, "item": 158366, "tier": 3}, plain(g.opened))
g.invalidDifficulty[8] = True; ns.OpenJournal(158366)
check("without Mythic+ on Mythic", g.opened.difficulty == 23)
g.invalidDifficulty[16] = True; ns.OpenJournal(270175)
check("without either on what the game picks", g.opened.difficulty is None and g.opened.instance == 20)
finish()
