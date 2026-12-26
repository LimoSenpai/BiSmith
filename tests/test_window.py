"""The window: opening, the three views, the menu, the import and both looks."""
from wow import Client, check, finish, plain

c = Client('bags[1] = "|Hitem:271495::::::::90:254::::|h[Chest]|h"')
g, ns = c.g, c.ns
check("the addon adds only its own global names", c.leaks <= {"BiSmith_Toggle", "SLASH_BISMITH1"}, c.leaks)
w = c.open()
click = lambda b: b.Fire(b, "OnClick")
page = lambda: [k for k, p in w.pages.items() if p.shown]
check("opens as the slim list, 384 x 636", (w.shown, w.w, w.h, page()) == (True, 384, 636, ["slim"]), (w.w, w.h, page()))
check("the footer says what to add and what you own", (w.footer.text, w["count"].text) == ("Add now: chest enchant", "1 of 15 owned"), (w.footer.text, w["count"].text))
check("the tab counts what is left", w.tabs.get.text == "To get (14)", w.tabs.get.text)
slim = w.pages.slim
chest = slim.rows[5]
check("a missing enchant is a yellow dot", chest.dots[1].shown and "dot.png" in chest.dots[1].texture and plain(chest.dots[1].color)[0] == 1)
check("not owned is a hollow gray dot", "ring.png" in slim.rows[1].dots[1].texture and plain(slim.rows[1].dots[1].color)[0] == 0.5)
check("no dot where nothing is needed", not slim.rows[4].dots[1].shown)
check("rows show real icons", chest.icon.texture == 1000 + 271495)
click(chest)
check("a click shows the details", [slim.details[i].text for i in (1, 3)] == ["Skulking Viper's Scuteplate", "Missing: Mark of the Worldsoul"], [slim.details[i].text for i in range(1, 6)])
chest.Fire(chest, "OnEnter")
check("pointing at your item shows your item", "271495" in g.GameTooltip.link and "Hitem" in g.GameTooltip.link)
row = slim.rows[2]; row.Fire(row, "OnEnter")
check("pointing at another item shows the version from the list", g.GameTooltip.link.endswith(":2:13848:13708"), g.GameTooltip.link)

w.left, w.top = 300, 900
w.Fire(w, "OnDragStop")
for key, size, name in (("sheet", (680, 585), "Character sheet"), ("table", (920, 512), "Wide table")):
    click(w.views[key])
    p = plain(w.points.TOPLEFT)
    check(f"{name}: {size[0]} x {size[1]}, same top left corner", (w.w, w.h) == size and page() == [key] and p[2:] == [300, 900], (w.w, w.h, page(), p))
    b = w.views[key]; b.Fire(b, "OnEnter")
    check(f"{name}: the button has a tooltip", g.GameTooltip.text == name)
check("table cells", [w.pages.table.rows[5].cells[i].text for i in range(1, 6)] == ["Chest", "Skulking Viper's Scuteplate", "Owned", "Missing: Mark of the Worldsoul", ""],
      [w.pages.table.rows[5].cells[i].text for i in range(1, 6)])
click(w.views.sheet)
check("sheet lines", [w.pages.sheet.rows[1].lines[i].text for i in (1, 3)] == ["Skulking Viper's Weeping Fangs", "Empowered Hex of Leeching + Powerful Eversong Diamond"],
      [w.pages.sheet.rows[1].lines[i].text for i in (1, 2, 3)])
for key in ("slim", "sheet", "table"):
    click(w.views[key]); click(w.tabs.get)
    lines = [l for l in w.pages.get.lines.values() if l.shown]
    check(f"To get works in the {key} view", page() == ["get"] and lines[0].what.text == "Raid" and len(lines) == 13, page())
    click(w.tabs.gear)
check("the view and place are saved", (g.BiSmithDB.view, g.BiSmithDB.left, g.BiSmithDB.top) == ("table", 300, 900))

# Menu
click(w.list)
check("the menu has the three lists", [r["label"] for r in plain(g.menu.radios)] == ["Overall", "Raid", "Mythic+"])
check("the menu credits Icy Veins", any("Icy Veins" in t for t in g.menu.titles.values()))
g.menu.radios[3].pick()
check("picking a list shows it", "Mythic+" in w.list.text and w.pages.table.rows[2].cells[2].text == "Graft of the Domanaar", w.pages.table.rows[2].cells[2].text)

click(w.tabs.get)
get = w.pages.get
shown = lambda: [l for l in get.lines.values() if l.shown]
labels = lambda: [get.tabs[k].text for k in ("dungeons", "raids", "other")]
opened = lambda: [k for k, t in get.tabs.items() if t.line.shown]
check("To get opens on the dungeons if there are any, with the best one first", opened() == ["dungeons"]
      and (shown()[0].what.text, shown()[0].where.text) == ("Murder Row", "Run next, 5 items"), (opened(), shown()[0].what.text))
check("in the accent color, unlike the next one", plain(shown()[0].where.color) == [0.67, 0.83, 0.45]
      and plain(shown()[6].where.color) != [0.67, 0.83, 0.45], shown()[6].what.text)
check("its tabs count the items", labels() == ["Dungeons (12)", "Raids (0)", "Other (2)"], labels())
click(w.views.slim)
names = {l.what.text: l for l in shown()}
long = names["Skulking Viper's Coiled Legwraps"]
check("a long name is never cut off: its slot goes on a line below", long.what.w >= len(long.what.text) * 7
      and long.h == 38 and long.where.points.BOTTOMRIGHT and not long.where.points.RIGHT, (long.what.w, long.h))
check("a short one stays on one line", names["Speakeasy Shroud"].h == 24)
check("lines don't overlap", all(plain(b.points.TOPLEFT)[1] == plain(a.points.TOPLEFT)[1] - a.h for a, b in zip(shown(), shown()[1:])))
click(w.views.table)
click(get.tabs.raids)
check("an empty tab says so", opened() == ["raids"] and [l.what.text for l in shown()] == ["Nothing left to get from raids."])
click(get.tabs.other)
check("crafted and what to buy are under Other", shown()[0].what.text == "Crafted" and any(l.what.text == "Buy later" for l in shown()))
click(get.tabs.dungeons)
click(w.tabs.gear)

# Import window
click(w["import"])
imp = g.BiSmithImport
imp.edit.SetText(imp.edit, "nothing"); click(imp.accept)
check("a bad text says why and stays open", imp.shown and "No gear" in imp.message.text)
imp.edit.SetText(imp.edit, "head=,id=271492\nneck=mystery"); click(imp.accept)
check("a good text becomes the list", not imp.shown and "Imported" in w.list.text and w["count"].text == "0 of 2 owned", w["count"].text)
bad = w.pages.table.rows[2]
check("an unknown item is visibly marked", bad.cells[2].text == "mystery" and plain(bad.cells[2].color) == [1, 0.35, 0.3] and bad.cells[3].text == "Item not recognized")
bad.Fire(bad, "OnEnter")
check("and its tooltip says why", "does not guess" in g.GameTooltip.lines[1])

# Quiet when closed
c.open()
check("the command closes it again", not w.shown)
c.do("built = 0; local old = ns.BuildRows; ns.BuildRows = function() built = built + 1; return old() end")
for _ in range(30): g.fire("BAG_UPDATE_DELAYED")
g.runTimers(2)
check("closed, it does no work", g.built == 0)
c.open(); g.runTimers(1); g.built = 0
for _ in range(30): g.fire("GET_ITEM_INFO_RECEIVED")
g.runTimers(1)
check("a burst of events draws once", g.built == 1, g.built)

# A wrong embellishment, next to a missing one
LINING, STONE = "13751:12384:8960", "13751:13771:8960"


def bracers(bonus):
    """The bracers in every view: the dot, the details, the sheet's line and the table's cell."""
    b = Client(f'bags[1] = "|Hitem:244584::::::::90:254:::{len(bonus.split(":"))}:{bonus}|h[Wrist]|h"')
    win = b.open()
    slim = win.pages.slim.rows[6]
    slim.Fire(slim, "OnClick")
    dot = slim.dots[3]
    out = {"dot": (dot.texture.split("\\")[-1].split("/")[-1], [round(x, 2) for x in plain(dot.color)[:3]]),
           "details": [win.pages.slim.details[i].text for i in range(3, 6)]}
    for key in ("sheet", "table"):
        win.views[key].Fire(win.views[key], "OnClick")
    out["sheet"] = (win.pages.sheet.rows[6].lines[3].text, plain(win.pages.sheet.rows[6].lines[3].color))
    out["table"] = win.pages.table.rows[6].cells[4].text
    return out


right, wrong, none = bracers(LINING), bracers(STONE), bracers("13751")
check("right, wrong and missing embellishments have three different dots",
      [x["dot"][0] for x in (right, wrong, none)] == ["dot.png", "ring.png", "dot.png"] and right["dot"][1] != none["dot"][1],
      [x["dot"] for x in (right, wrong, none)])
NOW = "Arcanoweave Lining (now: Hunter's Ritual Stone)"
check("the details, sheet and table say what is on it now", NOW in wrong["details"] and NOW in wrong["sheet"][0] and wrong["table"] == NOW, wrong)
check("and a missing one says so", none["table"] == "Missing: Arcanoweave Lining" and right["table"] == "Arcanoweave Lining", (none, right))

# Every spec, both weapons
SPECS = {"DEATHKNIGHT": (250, 251, 252), "DEMONHUNTER": (577, 581, 1480), "DRUID": (102, 103, 104, 105), "EVOKER": (1467, 1468, 1473),
         "HUNTER": (253, 254, 255), "MAGE": (62, 63, 64), "MONK": (268, 269, 270), "PALADIN": (65, 66, 70), "PRIEST": (256, 257, 258),
         "ROGUE": (259, 260, 261), "SHAMAN": (262, 263, 264), "WARLOCK": (265, 266, 267), "WARRIOR": (71, 72, 73)}
broken, seen = [], 0
for name, specs in SPECS.items():
    s = Client(f'class = "{name}"')
    win = None
    for spec in specs:
        s.g.spec = spec
        win = win or s.open()
        s.ns.Refresh()
        click(win.list)
        for radio in list(s.g.menu.radios.values()):
            radio.pick()
            for view, extra in (("slim", 25), ("sheet", 0), ("table", 25)):
                click(win.views[view])
                n = int(win["count"].text.split()[2])
                base = {"slim": 636, "sheet": 585, "table": 512}[view]
                if not 15 <= n <= 16 or win.h != base + (extra if n == 16 else 0):
                    broken.append((name, spec, radio.label, view, n, win.h))
            click(win.tabs.get); click(win.tabs.gear)
            seen += 1
    if name == "PRIEST":
        s.g.spec = 256; s.ns.Refresh(); click(win.list)
        check("Discipline has lists for both hero talents", len(s.g.menu.radios) == 6 and "Oracle" in s.g.menu.radios[4].label)
check(f"all lists of all 40 specs open in every view ({seen} lists)", not broken and seen == 123, broken[:3])

s = Client("spec = nil")
win = s.open()
check("no spec yet: opens empty, without errors", win["count"].text == "" and "No spec" in win.list.text, win.list.text)
click(win.list); click(win.tabs.get)

# EllesmereUI
e = Client(ellesmere=True)
win = e.open()
check("EUI is only used through RegisterSkin", e.g.skinName == "BiSmith" and len(e.g.skinned) == 0)
e.g.skin()
check("EUI paints the open window", e.g.skinned.Shell == 1 and e.g.skinned.Button >= 4 and e.g.skinned.ScrollBar == 1, plain(e.g.skinned))
line = win.tabs.gear.line
check("the accent is EUI's", plain(line.color)[:3] == [0, 1, 0.6], plain(line.color))
e.g.accent = e.lua.table(0.5, 0.5, 1); e.g.looksChanged()
check("and follows it live", plain(line.color)[:3] == [0.5, 0.5, 1])
click(win.tabs.get)
get = win.pages.get
check("To get keeps EUI's font, also when it draws again", all(x.font == "EUI" for l in get.lines.values() for x in (l.what, l.where)))
check("and its open tab has EUI's accent", get.tabs.raids.line.shown and plain(get.tabs.raids.line.color)[:3] == [0.5, 0.5, 1])
click(win["import"])
check("windows made later are painted too", e.g.skinned.Shell == 2)
check("without EUI the accent is the class color", plain(w.tabs.gear.line.color)[:3] == [0.67, 0.83, 0.45])
finish()
