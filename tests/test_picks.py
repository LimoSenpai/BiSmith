"""The tick for a finished slot, your own enchant and gem, and the button on the character window."""
from wow import Client, check, finish, plain

c = Client('CreateFrame("Frame", "CharacterFrame"); bags[1] = "|Hitem:271495::::::::90:254::::|h[Chest]|h"')
g, ns = c.g, c.ns
tab = g.BiSmithCharacterTab
click = lambda b, *a: b.Fire(b, "OnClick", *a)
check("a bottom tab on the character window by default", tab is not None and tab.shown and tab.text == "BiSmith" and g.BiSmithCharacterSideTab is None)
check("in the bottom right corner", plain(tab.points.TOPRIGHT)[1:] == ["BOTTOMRIGHT", -10, 2])
c.do('CreateFrame("Button", "EUI_CharSheet_CalcTab", CharacterFrame)')
g.CharacterFrame.Fire(g.CharacterFrame, "OnShow")
check("left of the Upgrades tab when that is there", plain(tab.points.TOPRIGHT)[1] == "TOPLEFT")
click(tab)
w = ns.window
check("it opens BiSmith", w.shown)
click(tab)
check("and closes it again", not w.shown)
click(tab)

slim = w.pages.slim
chest = slim.rows[5]
check("the right piece has a tick, a missing one none", chest.check.shown and not slim.rows[1].check.shown)
check("the tick is on the other views too", w.pages.sheet is not None)
click(chest)
drop = slim.drops[3]
check("the enchant line is a dropdown", drop.shown and drop.kind == "enchant")
click(drop)
radios = plain(g.menu.radios)
check("it offers the list's pick and the others", radios[0]["label"].startswith("List's pick: Mark of the Worldsoul")
      and "Mark of the Magister" in [r["label"] for r in radios], [r["label"] for r in radios])
next(r for r in g.menu.radios.values() if r.label == "Mark of the Magister").pick()
check("your pick is asked for instead", slim.details[3].text == "Missing: Mark of the Magister", slim.details[3].text)
check("and is what To get says to buy", "Mark of the Magister" in str([l["what"] for gr in plain(c.do("return (ns.ToGet((ns.BuildRows())))")) for l in gr["lines"]]))
click(w.views.sheet)
check("the sheet follows, and ticks the piece", "Mark of the Magister" in w.pages.sheet.rows[5].lines[3].text and w.pages.sheet.rows[5].check.shown)
row = w.pages.sheet.rows[5]
row.Fire(row, "OnMouseUp", "RightButton")
sub = g.menu.subs["Enchant"]
check("the right-click menu has it too", sub is not None and len(sub.radios) == len(radios))
sub.radios[1].pick()
check("back to the list's pick", "Mark of the Worldsoul" in w.pages.sheet.rows[5].lines[3].text)

ns.ToggleOptions()
button = g.BiSmithDB and c.do("return ns.db.characterButton")
check("the setting starts on the tab", button == "tab")
c.do('ns.db.characterButton = "side" ns.UpdateCharacterButton()')
check("the side tab instead", g.BiSmithCharacterSideTab.shown and not tab.shown)
c.do('ns.db.characterButton = "off" ns.UpdateCharacterButton()')
check("or neither", not g.BiSmithCharacterSideTab.shown and not tab.shown)

# With EllesmereUI both are painted like its own
for place in ("tab", "side"):
    e = Client(f'CreateFrame("Frame", "CharacterFrame"); BiSmithDB = {{ characterButton = "{place}" }}', ellesmere=True)
    e.g.skin()
    kind = "Tab" if place == "tab" else "Panel"
    check(f"the game's character window: the {place} keeps the standard look", not e.g.skinned[kind])
    e.do('CreateFrame("Frame", "EUI_CharSheet_StatsPanel", CharacterFrame)')
    e.g.CharacterFrame.Fire(e.g.CharacterFrame, "OnShow")
    e.g.CharacterFrame.Fire(e.g.CharacterFrame, "OnShow")
    check(f"EllesmereUI's character window: it paints the {place}, once", e.g.skinned[kind] == 1, plain(e.g.skinned))

# The side tab makes room for EllesmereUI's upgrade calculator
s = Client('CreateFrame("Frame", "CharacterFrame"); BiSmithDB = { characterButton = "side" }')
side = s.g.BiSmithCharacterSideTab
anchor = lambda: s.do("return BiSmithCharacterSideTab.points.TOPLEFT[1] == EUIUpgCalcFrame")
s.do('CreateFrame("Frame", "EUIUpgCalcFrame")')
s.g.CharacterFrame.Fire(s.g.CharacterFrame, "OnShow")
check("right of the upgrade calculator when it is open", anchor())
s.do("EUIUpgCalcFrame:Hide(); runTimers()")
check("back at the character window when it closes", s.do("return BiSmithCharacterSideTab.points.TOPLEFT[1] == CharacterFrame"))

# The enchant on your item that no guide names, and runes for Death Knights only
s = Client('bags[1] = "|Hitem:271495:9999:::::::90:254::::|h[Chest]|h"; enchants[9999] = "Old Enchant"; sockets[271495] = 0')
win = s.open()
click(win.pages.slim.rows[5])
click(win.pages.slim.drops[3])
labels = [r.label for r in s.g.menu.radios.values()]
check("it offers the one on it now", "Old Enchant (on it now)" in labels, labels)
next(r for r in s.g.menu.radios.values() if r.label == "Old Enchant (on it now)").pick()
check("picked, it counts as done", win.pages.slim.details[3].text == "Old Enchant", win.pages.slim.details[3].text)
check("no rune for other classes", not [x for x in labels if x.startswith("Rune of")])
s = Client()
runes = s.do("""UnitClass = function() return "Death Knight", "DEATHKNIGHT" end
    local row = { link = "item:1", listItem = { slot = "MAINHAND" }, slotKey = "MAINHAND1" }
    local n = 0 for _, o in ipairs(ns.Options(row, "enchant")) do if o.spell then n = n + 1 end end return n""")
check("a Death Knight gets the runes", runes >= 4, runes)

# Without a character window nothing breaks
check("no character window, no button", Client().g.BiSmithCharacterTab is None)
finish()
