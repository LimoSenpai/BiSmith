"""The window: opening, the three views, the menu, the import and both looks."""
from wow import Client, check, finish, plain

c = Client('bags[1] = "|Hitem:271495::::::::90:254::::|h[Chest]|h"; sockets[271495] = 0')
g, ns = c.g, c.ns
check("the addon adds only its own global names", c.leaks <= {"BiSmith_Toggle", "SLASH_BISMITH1"}, c.leaks)
w = c.open()
click = lambda b: b.Fire(b, "OnClick")
page = lambda: [k for k, p in w.pages.items() if p.shown]
check("opens as the slim list, 384 x 666", (w.shown, w.w, w.h, page()) == (True, 384, 666, ["slim"]), (w.w, w.h, page()))
check("the footer says what to add and what you own", (w.footer.text, w["count"].text) == ("Add now: chest enchant", "1 of 15 done"), (w.footer.text, w["count"].text))
check("the tab counts what is left", w.tabs.get.text == "To get (14)", w.tabs.get.text)
slim = w.pages.slim
chest = slim.rows[5]
check("a missing enchant is a yellow dot", chest.dots[1].shown and "dot.png" in chest.dots[1].texture and plain(chest.dots[1].color)[0] == 1)
check("not owned is a hollow gray dot", "ring.png" in slim.rows[1].dots[1].texture and plain(slim.rows[1].dots[1].color)[0] == 0.5)
check("no dot where nothing is needed", not slim.rows[4].dots[1].shown)
check("rows show real icons", chest.icon.texture == 1000 + 271495)
click(chest)
picks = lambda s: [(p.label.text, p.dropdown.value.text) for p in s.picks.values() if p.shown]
check("a click shows the details", slim.details[1].text == "Skulking Viper's Scuteplate" and picks(slim) == [("Enchant", "Missing: Mark of the Worldsoul")], picks(slim))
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

# Owned, but too low
c2 = Client('bags[1] = "|Hitem:271495::::::::90:254::::|h[Chest]|h"; levelOf = function(l) return l:find("Hitem") and 250 or 334 end')
w2 = c2.open()
low, fine = w2.pages.slim.rows[5], slim.rows[5]
check("too low: an arrow instead of the check", low.low.shown and not low.check.shown and fine.check.shown and not fine.low.shown)
check("not owned: neither", not slim.rows[1].low.shown and not slim.rows[1].check.shown)
click(low)
check("too low: the details say so", w2.pages.slim.details[2].text == "Chest  ·  Owned, too low: 250 of 334", w2.pages.slim.details[2].text)
check("too low does not count as done", (w2["count"].text, w2.tabs.get.text) == ("0 of 15 done", "To get (15)"))
click(w2.views.sheet)
sheet = w2.pages.sheet.rows[5]
check("sheet: both levels, in yellow", "too low: 250 of 334" in sheet.lines[2].text and plain(sheet.level.color) == [1, 0.76, 0.28])
click(w2.views.table)
cell = w2.pages.table.rows[5].cells[3]
check("table: the same", cell.text == "Owned, too low: 250 of 334" and plain(cell.color) == [1, 0.76, 0.28], cell.text)
row = w2.pages.table.rows[5]
row.Fire(row, "OnEnter")
check("the tooltip says how to tick it off", c2.g.GameTooltip.lines[1] == "Right-click to tick it off anyway")
row.Fire(row, "OnMouseUp", "LeftButton")
check("a left click opens no menu", c2.g.menu is None)
row.Fire(row, "OnMouseUp", "RightButton")
box = c2.g.menu.checkbox
check("a right click offers it, not ticked yet", box.label == "Good enough for me at 250" and not box.isOn())
box.pick()
check("ticked off: counts as done", (w2["count"].text, w2.tabs.get.text, cell.text)
      == ("1 of 15 done", "To get (14)", "Owned, good enough: 250 of 334"), (w2["count"].text, cell.text))
click(w2.views.slim)
check("ticked off: the check instead of the arrow", low.check.shown and not low.low.shown)
c2.do('levelOf = function(l) return l:find("Hitem") and 240 or 334 end'); c2.ns.Refresh()
check("a worse copy is too low again", low.low.shown)
c2.do('levelOf = function(l) return l:find("Hitem") and 300 or 334 end'); c2.ns.Refresh()
check("a better copy keeps the tick", low.check.shown)
low.Fire(low, "OnMouseUp", "RightButton"); c2.g.menu.checkbox.pick()
check("the tick can be taken away", low.low.shown and w2["count"].text == "0 of 15 done")
c2.g.menu = None
other = w2.pages.slim.rows[1]; other.Fire(other, "OnMouseUp", "RightButton")
check("items you don't own have nothing to tick off", c2.g.menu is None or c2.g.menu.checkbox is None)

# Menu
click(w.list)
check("the menu has the three lists", [r["label"] for r in plain(g.menu.radios)] == ["Overall", "Raid", "Mythic+"])
check("the menu credits Icy Veins", any("Icy Veins" in t for t in g.menu.titles.values()))
g.menu.buttons["Link to this guide"]()
check("the menu shows the address of the guide", g.popup.data.startswith("https://www.icy-veins.com/wow/") and g.popup.which in g.StaticPopupDialogs, g.popup.data)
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
check("a good text becomes the list", not imp.shown and "Imported" in w.list.text and w["count"].text == "0 of 2 done", w["count"].text)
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
           "details": [win.pages.slim.details[3].text]}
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
                base = {"slim": 666, "sheet": 585, "table": 512}[view]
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

# Worn gear that is not on the list
s = Client('equipped[3] = "|Hitem:903|h[Old Pads]|h"; sockets[903] = 0; names[903] = "Old Pads"')
win = s.open()
check("the footer names it", win.footer.text == "Add now: shoulder enchant", win.footer.text)
dot = win.pages.slim.rows[3].dots[1]
check("its slot has a hollow yellow dot", "ring.png" in dot.texture and plain(dot.color)[0] == 1)
click(win.pages.slim.rows[3])
value = win.pages.slim.picks[1].dropdown.value.text
check("the details say why", value.endswith("(now: none)"), value)
for key in ("slim", "sheet", "table"):
    click(win.views[key]); click(win.tabs.get); click(win.pages.get.tabs.other)
    line = next(l for l in win.pages.get.lines.values() if l.shown and l.what.text == "Old Pads")
    line.Fire(line, "OnEnter")
    check(f"To get lists it with its tooltip in the {key} view", line.where.text == "Shoulder: no enchant" and "903" in s.g.GameTooltip.link)
    click(win.tabs.gear)

# The tick: only where you have your item, and it is good enough
s = Client('bags[1] = "|Hitem:271495::::::::90:254::::|h[Chest]|h"')
win = s.open()
for key in ("slim", "sheet", "table"):
    click(win.views[key])
    ticks = [i for i in range(1, 17) if win.pages[key].rows[i] and win.pages[key].rows[i].shown and win.pages[key].rows[i].check.shown]
    check(f"{key}: a tick only on the slot you have", ticks == [5], ticks)

# Your own enchant and gem
s = Client('bags[1] = "|Hitem:271495:243974:::::::90:254::::|h[Chest]|h"; enchants[243974] = "Mark of the Rootwarden"; sockets[271495] = 0')
g2 = s.g
win = s.open()
slim = win.pages.slim
chest = slim.rows[5]
click(chest)
value = lambda: [(p.label.text, p.dropdown.value.text) for p in slim.picks.values() if p.shown]
check("another enchant than the list's", value() == [("Enchant", "Mark of the Worldsoul (now: Mark of the Rootwarden)")], value())
click(slim.picks[1].dropdown)
radios = list(g2.menu.radios.values())
labels_ = [r.label for r in radios]
check("the dropdown offers the list's and the others, each once", labels_[0] == "Mark of the Worldsoul (from the list)"
      and sorted(labels_[1:]) == ["Mark of the Magister", "Mark of the Rootwarden"], labels_)
next(r for r in radios if r.label == "Mark of the Rootwarden").pick()
check("picked: it now counts as done", value() == [("Enchant", "Mark of the Rootwarden")] and "chest" not in (win.footer.text or ""), (value(), win.footer.text))
s.do("menu = nil")
chest.Fire(chest, "OnMouseUp", "RightButton")
radios = list(g2.menu.radios.values())
check("the right-click menu shows what is picked", [r.label for r in radios if r.isOn()] == ["Mark of the Rootwarden"])
radios[0].pick()
check("back to the list's", value()[0][1].startswith("Mark of the Worldsoul (now:") and not list(g2.BiSmithDB.characters["Player-1"][254].picks.keys()))
click(slim.rows[1])  # The head: enchant and gem
check("an item with both has two dropdowns", [v[0] for v in value()] == ["Enchant", "Gem"], value())
slim.rows[1].Fire(slim.rows[1], "OnMouseUp", "RightButton")
gem = next(r for r in g2.menu.subs["Gem"].values() if r.label == "Flawless Quick Lapis")
gem.pick()
check("a picked gem is shown and saved", value()[1] == ("Gem", "Flawless Quick Lapis"), value())
click(win.tabs.get); click(win.pages.get.tabs.other)
whats = [l.what.text for l in win.pages.get.lines.values() if l.shown]
check("and To get asks for that one", any(x.startswith("Flawless Quick Lapis") for x in whats), whats)

# The button on the character window
CHAR = """CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent); CharacterFrame.shown = false
CharacterFrameTab1 = CreateFrame("Button", nil, CharacterFrame); CharacterFrameTab1.w, CharacterFrameTab1.h = 90, 32
function CharacterFrame:GetRight() return 700 end
function PanelTemplates_TabResize() end
function PanelTemplates_DeselectTab() end
templates_ok = true"""


def buttons(s):
    found = s.do("""local t = {} for _, f in ipairs(frames) do
        if f.parent == CharacterFrame and f.clicks and f.shown then t[#t + 1] = f end end return t""")
    return list(found.values())


s = Client()
s.do("""CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent); CharacterFrame.shown = false
function PanelTemplates_TabResize() end
function PanelTemplates_DeselectTab() end""")
s.ns.CreateCharacterButton()
s.do("CharacterFrame:Show(); runTimers()")
found = buttons(s)
check("a tab below the character window", len(found) == 1 and found[0].text == "BiSmith" and found[0].points.TOPRIGHT, len(found))
click(found[0])
check("it opens BiSmith, and closes it again", s.ns.IsOpen() and not click(found[0]) and not s.ns.IsOpen())
found[0].Fire(found[0], "OnClick", "RightButton")
options = s.g.BiSmithOptions
click(options.characterButton)
radios = list(s.g.menu.radios.values())
check("the options offer both places and off", [r.label for r in radios] == ["Tab at the bottom", "Tab on the side", "Off"])
radios[1].pick()
found = buttons(s)
check("on the side", len(found) == 1 and found[0].points.TOPLEFT and found[0].w == 32, len(found))
radios[2].pick()
check("off", buttons(s) == [])
radios[0].pick()
s.do("""EUI_CharSheet_StatsPanel = CreateFrame("Frame", nil, CharacterFrame)
EUI_CharSheet_CalcTab = CreateFrame("Button", nil, CharacterFrame)
CharacterFrame:Hide(); CharacterFrame:Show(); runTimers()""")
found = buttons(s)
s.g.tested = found[0]
check("on EllesmereUI's window: left of its Upgrades button", len(found) == 1 and s.do("return tested.points.RIGHT[1] == EUI_CharSheet_CalcTab"), len(found))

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
