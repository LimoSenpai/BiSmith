"""The minimap button, the options window and the switch for the EllesmereUI look."""
import math

from wow import ROOT, Client, check, finish, plain

c = Client()
g = c.g
b = g.BiSmithMinimapButton
click = lambda button, which="LeftButton": button.Fire(button, "OnClick", which)
window = lambda: c.ns.window
center = lambda button: plain(button.points.CENTER)[2:]
near = lambda a, b: all(abs(x - y) < 0.01 for x, y in zip(a, b))

check("shown by default, on the minimap, with BiSmith's icon", b.shown and b.icon.texture == "Interface\\AddOns\\BiSmith\\Media\\minimap.tga" and (ROOT / "Media/minimap.tga").exists())
check("it takes left, right and middle clicks", b.clicks == "LeftButtonUp RightButtonUp MiddleButtonUp")
spot = lambda angle: [75 * math.cos(math.radians(angle)), 75 * math.sin(math.radians(angle))]
check("it sits just outside the edge", near(center(b), spot(230)), center(b))

click(b); check("left click opens the window", window() and window().shown and window().pages.slim.shown)
click(b); check("left click closes it", not window().shown)
click(b, "MiddleButton"); check("middle click opens To get", window().shown and window().pages.get.shown)
click(b, "MiddleButton"); check("middle click closes it", not window().shown)
click(b); click(window().tabs.gear)
click(b, "MiddleButton"); check("middle click switches an open window to To get", window().shown and window().pages.get.shown)
click(b, "RightButton"); o = g.BiSmithOptions
check("right click opens the options", o.shown)
click(b, "RightButton"); check("right click closes them", not o.shown)
d = Client(); click(d.g.BiSmithMinimapButton, "MiddleButton")
check("middle click also works as the very first click", d.ns.window.shown and d.ns.window.pages.get.shown)

b.Fire(b, "OnEnter")
check("the tooltip explains every click", g.GameTooltip.text == "BiSmith" and len(g.GameTooltip.lines) == 4, plain(g.GameTooltip.lines))
b.Fire(b, "OnDragStart")
g.cursor = c.lua.table(500, 500)  # Straight up from the middle of the minimap, at half scale
b.Fire(b, "OnUpdate")
check("dragging moves it along the edge", near(center(b), [0, 75]) and abs(g.BiSmithDB.minimap.angle - 90) < 0.01, center(b))
g.GameTooltip.text = None; b.Fire(b, "OnEnter")
check("no tooltip while dragging", g.GameTooltip.text is None)
b.Fire(b, "OnDragStop")
check("letting go stops it", b.scripts.OnUpdate is None)
c.do("Minimap.w, Minimap.h = 200, 200"); g.Minimap.Fire(g.Minimap, "OnSizeChanged")
check("it follows the size of the minimap", near(center(b), [0, 105]), center(b))

click(window().options); check("the cog opens the options", o.shown)
check("the switch is in the accent color when on", near(plain(o.minimap.track.color)[:3], [0.67, 0.83, 0.45]))
click(o.minimap)
check("the switch hides the button and saves it", not b.shown and g.BiSmithDB.minimap.shown is False and plain(o.minimap.track.color)[0] == 0.35)
g.SlashCmdList.BISMITH(" Options "); check("/bismith options toggles them", not o.shown)
g.SlashCmdList.BISMITH("options"); click(o.minimap)
check("the switch brings the button back in its place", b.shown and near(center(b), [0, 105]))
if window().shown: window().Hide(window())
g.BiSmith_Toggle("BiSmith", "LeftButton"); check("the addon menu entry still works", window().shown)

s = Client('BiSmithDB = { view = "table", left = 300, top = 900, characters = { ["Player-1"] = { [254] = { list = "raid", set = 1 } } } }')
s.open()
db = plain(s.g.BiSmithDB)
check("settings from 0.1.0 stay", (db["view"], db["left"], db["top"], db["characters"]["Player-1"][254]["list"]) == ("table", 300, 900, "raid")
      and s.ns.window.pages.table.shown and s.g.BiSmithMinimapButton.shown, db)
s = Client("BiSmithDB = { minimap = { shown = false, angle = 10 } }")
check("turned off stays off after a restart, but the button exists", s.g.BiSmithMinimapButton and not s.g.BiSmithMinimapButton.shown and s.g.BiSmithDB.minimap.angle == 10)

s = Client('function GetMinimapShape() return "SQUARE" end BiSmithDB = { minimap = { shown = true, angle = 45 } }')
check("on a square minimap it sits in the corner", near(center(s.g.BiSmithMinimapButton), [75, 75]))

e = Client("relayouts = 0; function _EBS_ManagesAddonButton() return true end function _EBS_RelayoutAddonButtons() relayouts = relayouts + 1 end", ellesmere=True)
b = e.g.BiSmithMinimapButton
check("EllesmereUI places it: BiSmith keeps its hands off", len(b.points) == 0 and b.shown and e.g.relayouts == 1)
b.Fire(b, "OnEnter"); check("then the tooltip doesn't offer dragging", len(e.g.GameTooltip.lines) == 3)
b.Fire(b, "OnDragStart"); check("and dragging does nothing", b.scripts.OnUpdate is None)
e.g.skin(); click(b, "RightButton")
o = e.g.BiSmithOptions
check("EllesmereUI paints the options, with its accent", e.g.skinned.Shell == 1 and plain(o.minimap.track.color)[:3] == [0, 1, 0.6], plain(e.g.skinned))
click(o.minimap); check("hiding tells EllesmereUI to close the gap", not b.shown and e.g.relayouts == 2)

# The switch for the EllesmereUI look
CLASS, EUI = [0.67, 0.83, 0.45], [0, 1, 0.6]
check("without EllesmereUI there is no switch for its look", c.g.BiSmithOptions.matchEllesmereUI is None and c.g.BiSmithOptions.h == 80 + 6 * 32)
check("it is on by default", o.matchEllesmereUI.shown and e.g.BiSmithDB.matchEllesmereUI is True and e.g.BiSmithReload is None)
click(o.matchEllesmereUI); q = e.g.BiSmithReload
check("turning it off keeps the paint and asks for a reload", e.g.BiSmithDB.matchEllesmereUI is False and q.shown and e.g.skinned.Shell == 2, plain(e.g.skinned))
click(o.matchEllesmereUI); check("turning it on again takes the question away", not q.shown)
click(o.matchEllesmereUI); click(q.later); check("Later closes it and keeps the choice", not q.shown and e.g.BiSmithDB.matchEllesmereUI is False)
click(o.matchEllesmereUI); click(o.matchEllesmereUI)
e.do("function ReloadUI() reloaded = true end"); click(q.accept); check("Reload now reloads", q.shown and e.g.reloaded)

OFF = 'BiSmithDB = { matchEllesmereUI = false, view = "%s" } equipped[3] = "|Hitem:903|h[Old Pads]|h"; names[903] = "Old Pads"'
for view in ("slim", "sheet", "table"):
    s = Client(OFF % view, ellesmere=True)
    s.g.skin(); win = s.open()
    line = lambda tab: plain(tab.line.color)[:3]
    check(f"off: the {view} view opens in the standard look", len(s.g.skinned) == 0 and line(win.tabs.gear) == CLASS and win.tabs.gear.locked and not win.tabs.gear.line.shown, plain(s.g.skinned))
    click(win.tabs.get); get = win.pages.get
    for key in ("dungeons", "raids", "other"):
        click(get.tabs[key])
        check(f"off: To get, {key}, in the {view} view", get.tabs[key].locked and not get.tabs[key].line.shown and line(get.tabs[key]) == CLASS and all(x.font != "EUI" for l in get.lines.values() for x in (l.what, l.where)))
    shown = next(l for l in get.lines.values() if l.shown and l.row); shown.Fire(shown, "OnEnter")
    check(f"off: its item tooltip still works in the {view} view", s.g.GameTooltip.shown and s.g.GameTooltip.link is not None)
click(win["import"]); click(win.options); o = s.g.BiSmithOptions
check("off: the import and options windows too", len(s.g.skinned) == 0 and plain(o.minimap.track.color)[:3] == CLASS)
click(o.matchEllesmereUI)
check("turning it on asks for a reload too, and paints nothing before it", s.g.BiSmithReload.shown and s.g.BiSmithDB.matchEllesmereUI is True and len(s.g.skinned) == 0, plain(s.g.skinned))
s.g.skin(); check("also when EllesmereUI only gets ready then", len(s.g.skinned) == 0)

NOW = "local register = EllesmereUI.RegisterSkin; EllesmereUI.RegisterSkin = function(...) register(...); skin() end "
s = Client(NOW, ellesmere=True); s.open(); check("EllesmereUI may be ready before the settings are", s.g.skinned.Shell == 1)
s = Client(NOW + OFF % "slim", ellesmere=True); s.open(); check("and then the switch still counts", len(s.g.skinned) == 0)
s = Client(ellesmere=True); s.open(); click(s.ns.window.options); o = s.g.BiSmithOptions
row = o.matchEllesmereUI.parent; row.Fire(row, "OnEnter")
check("turned off in EllesmereUI itself: standard look, and the tooltip names that switch", len(s.g.skinned) == 0 and plain(o.minimap.track.color)[:3] == CLASS and "EllesmereUI has a switch for BiSmith too" in s.g.GameTooltip.lines[1])
# A dark knob on very light class colors only
for name, rgb, shade in (("PRIEST", (1, 1, 1), 0.15), ("ROGUE", (1, 0.96, 0.41), 0.15), ("HUNTER", (0.67, 0.83, 0.45), 1)):
    k = Client()
    k.do(f"""class = "{name}" C_ClassColor.GetClassColor = function() return CreateColor({rgb[0]}, {rgb[1]}, {rgb[2]}) end""")
    k.ns.ToggleOptions()
    switch = k.g.BiSmithOptions.minimap
    on = plain(switch.knob.color)[:3]
    switch.Fire(switch, "OnClick")
    check(f"{name}: the knob when on and off", (on, plain(switch.knob.color)[:3]) == ([shade] * 3, [1] * 3), (on, plain(switch.knob.color)))
# With LimoUI the options are a page in its window
page = c.g.LimoUIPages.BiSmith
rows = list(page.groups[1].options.values())
check("the page for LimoUI has the same options", [o.type for o in rows] == ["switch"] * 4 + ["choice", "button"], [o.name for o in rows])
rows[0].set(False); check("a switch there works like the own one", not c.g.BiSmithMinimapButton.shown and rows[0].get() is False)
rows[4].set("off"); check("so does the choice", c.g.BiSmithDB.characterButton == "off" and rows[4].get() == "off")
opened = c.g.BiSmithWindow and c.g.BiSmithWindow.shown
page.open(); check("its button opens BiSmith", bool(c.ns.window.shown) != bool(opened))
match = list(e.g.LimoUIPages.BiSmith.groups[1].options.values())[-2]
check("with EllesmereUI the look is there too, and asks for a reload", match.name == "Match EllesmereUI" and match.reload is True)

l = Client("asked = {}; function LimoUI_TogglePage(folder) table.insert(asked, folder) end")
l.g.SlashCmdList.BISMITH("options"); click(l.g.BiSmithMinimapButton, "RightButton"); l.open(); click(l.ns.window.options)
check("with LimoUI every way to the options opens its page", plain(l.g.asked) == ["BiSmith"] * 3 and l.g.BiSmithOptions is None, plain(l.g.asked))

data = Client()
broker = data.lua.eval('LibStub("LibDataBroker-1.1"):GetDataObjectByName("BiSmith")')
check("the data broker is a launcher with BiSmith's icon", broker.type == "launcher" and broker.icon == "Interface\\AddOns\\BiSmith\\icon.tga")
broker.OnClick(None, "LeftButton"); check("a click on it opens the window", data.ns.window.shown)
broker.OnClick(None, "MiddleButton"); check("a middle click on it goes to To get", data.ns.window.pages.get.shown)
broker.OnClick(None, "RightButton"); check("a right click on it opens the options", data.g.BiSmithOptions.shown)

finish()
