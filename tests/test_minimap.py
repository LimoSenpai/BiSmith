"""The minimap button and the options window."""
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
finish()
