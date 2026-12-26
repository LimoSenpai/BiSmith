"""The item tooltip: where it goes, that it stays there, and that it closes."""
import itertools

from wow import Client, check, finish, plain

c = Client()
g, ns = c.g, c.ns
w = c.open()
tip, (one, two) = g.GameTooltip, g.GameTooltip.shoppingTooltips.values()
rect = lambda f: (f.points.TOPLEFT[3], f.points.TOPLEFT[4], f.w, f.h)
enter = lambda f: f.Fire(f, "OnEnter")
leave = lambda f: f.Fire(f, "OnLeave")
watcher = next(f for f in g.frames.values() if f.scripts.OnUpdate and not f.shown)


def tick(seconds=0.02):
    if watcher.shown:
        watcher.Fire(watcher, "OnUpdate", seconds)


def move(left, top):
    w.left, w.top = left, top
    w.Fire(w, "OnDragStop")


def overlap(a, b):
    return min(a[0] + a[2], b[0] + b[2]) - max(a[0], b[0]) > 0.01 and min(a[1], b[1]) - max(a[1] - a[3], b[1] - b[3]) > 0.01


rows = w.pages.slim.rows
move(100, 1000)
enter(rows[1])
check("the item is right of the window, at its top", rect(tip)[:2] == (100 + 384 + 6, 1000), rect(tip))
check("Equipped is next to it, its label at the same height", rect(one)[:2] == (490 + 370 + 6, 980), rect(one))
check("both have one place only", len(plain(tip.points)) == 1 and len(plain(one.points)) == 1)
first = rect(tip)[:2], rect(one)[:2]
stayed = True
for i in range(2, 16):
    leave(rows[i - 1]); enter(rows[i]); tick()
    stayed = stayed and tip.shown and (rect(tip)[:2], rect(one)[:2]) == first
check("going down the list, both stay in place", stayed)

g.worn = 2
enter(rows[11])
check("a second ring goes next to the first", rect(two)[:2] == (866 + 400 + 6, 980), rect(two))
g.worn = 1
enter(rows[1])
tip.w = 500; tick()
check("lines added later move Equipped along", rect(one)[0] == 490 + 500 + 6, rect(one))
g.compare(0); tip.h = 320; tick()
check("the comparison comes back when an item finishes loading", one.shown)
tip.w, tip.h = 370, 300

leave(rows[1]); tick(0.05)
check("leaving the list: open for a moment", tip.shown)
tick(0.06)
check("then all of it closes", not tip.shown and not one.shown and not watcher.shown and not plain(one.points))
enter(rows[1]); leave(rows[1]); tip.SetOwner(tip, g.UIParent); tip.Show(tip); tick(1)
check("a tooltip of something else is left alone", tip.shown and not watcher.shown)
g.GameTooltip_ShowCompareItem(tip)
check("and so are its Equipped boxes", one.points.TOPRIGHT is not None)
tip.Hide(tip)

move(1700, 1000); enter(rows[1])
check("window at the right edge: on its left", (rect(tip)[0], rect(one)[0]) == (1700 - 6 - 370, 1324 - 6 - 400), (rect(tip), rect(one)))
move(100, 200); enter(rows[1])
check("window at the bottom: moved up, on the screen", rect(tip)[1] == 300 and rect(one)[1] == 380, (rect(tip), rect(one)))

w.views.table.Fire(w.views.table, "OnClick"); move(606, 1000)
rows = w.pages.table.rows
enter(rows[1])
check("wide table in the middle: one box on each side", (rect(tip)[0], rect(one)[0]) == (1532, 200), (rect(tip), rect(one)))
one.w = 180; enter(rows[2])
check("a smaller item does not make it change sides", rect(one)[0] == 606 - 6 - 180, rect(one))
one.w = 400

w.views.slim.Fire(w.views.slim, "OnClick"); move(100, 1000)
tip.scale = one.scale = 0.25; enter(w.pages.slim.rows[1])
check("tooltips with their own scale start at the same spot", rect(tip)[:2] == (980, 2000), rect(tip))
tip.scale = one.scale = 0.5
c.do("function issecretvalue(v) return v == 370 end"); enter(w.pages.slim.rows[1])
check("a size the game keeps secret: beside the window, no error", tip.points.TOPLEFT[2] == "TOPRIGHT")
c.do("issecretvalue = nil")

click = lambda b: b.Fire(b, "OnClick")
click(w.tabs.get)
line = next(l for l in w.pages.get.lines.values() if l.row)
enter(line)
check("To get uses it too", rect(tip)[:2] == (490, 1000) and one.shown)

# Many screens, window places and sizes
place = c.do("return function(sw, sh, l, t, w, h, boxes) return ns.PlaceBoxes({width=sw,height=sh},{left=l,top=t,width=w,height=h},boxes,6,{}) end")
off = hit = two_hit = sides = covered = total = 0
for (sw, sh), (ww, wh) in itertools.product(((1365, 768), (1707, 960), (2133, 1200), (2560, 1080)), ((384, 636), (680, 585), (920, 512))):
    for fx, fy in itertools.product((0, 0.3, 0.5, 0.8, 1), (0, 0.5, 1)):
        left, top = (sw - ww) * fx, wh + (sh - wh) * fy
        seen = set()
        for sizes in itertools.product(((250, 180), (447, 300), (483, 403)), repeat=3):
            for n in (1, 2, 3):
                boxes = c.lua.table_from([c.lua.table(width=a, height=b) for a, b in sizes[:n]])
                out = [(p.left, p.top, p.width, p.height) for p in place(sw, sh, left, top, ww, wh, boxes).values()]
                total += 1
                off += any(x < -0.01 or x + a > sw + 0.01 or y > sh + 0.01 or y - b < -0.01 for x, y, a, b in out)
                crowded = any(overlap(a, b) for a, b in itertools.combinations(out, 2))
                hit += crowded
                two_hit += crowded and n == 2
                room = max(left, sw - left - ww)
                if out[0][2] + 6 <= room:
                    covered += overlap(out[0], (left, top, ww, wh))
                    seen.add(out[0][0] > left)
        sides += len(seen) > 1
check(f"always on the screen ({total} layouts)", off == 0, off)
check("the item never changes sides", sides == 0, sides)
check("the item is never over the window when it fits beside it", covered == 0, covered)
check("with one Equipped box, they are never over each other", two_hit == 0, two_hit)
check("with two, only on small screens, and rarely", hit / total < 0.05, f"{hit} of {total}")
finish()
