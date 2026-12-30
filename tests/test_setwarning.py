"""The warning for a missing 4-piece tier set."""
from wow import Client, check, finish, plain

# The Hunter's set. 271492 head, 271490 shoulder, 271495 chest, 271493 hands, 271491 legs
PIECES = {1: (271492, "HEAD"), 3: (271490, "SHOULDER"), 5: (271495, "CHEST"), 10: (271493, "HAND"), 7: (271491, "LEGS")}


def client(saved="", **kwargs):
    c = Client(saved, **kwargs)
    c.do("sounds = {}")
    for _, (item, slot) in PIECES.items():
        c.do(f'equipLocs[{item}] = "INVTYPE_{slot}"')
    return c


def gear(c, worn, carried):
    c.do("for s = 1, 19 do equipped[s] = nil end; for i = #bags, 1, -1 do bags[i] = nil end")
    for slot in worn:
        c.do(f'equipped[{slot}] = "|Hitem:{PIECES[slot][0]}|h[x]|h"')
    for slot in carried:
        c.do(f'bags[#bags + 1] = "|Hitem:{PIECES[slot][0]}|h[x]|h"')


def shown(c):
    return bool(c.g.BiSmithSetWarning and c.g.BiSmithSetWarning.shown)


def ready(c):
    c.g.fire("READY_CHECK")


c = client("BiSmithDB = { setWarningOn = true }")
g = c.g
gear(c, [1, 3], [5, 10]); ready(c)
check("a ready check with two pieces in the bags warns", shown(c) and plain(g.sounds) == [8959], plain(g.sounds))
banner = g.BiSmithSetWarning
check("it says how many and where the rest are",
      banner.title.text == "NO 4-SET (2/4)" and "Chest, Hands" in banner.detail.text, (banner.title.text, banner.detail.text))
banner.close.Fire(banner.close, "OnClick")
check("the close button dismisses it", not shown(c))
ready(c); banner.Fire(banner, "OnClick", "RightButton")
check("so does a right click", not shown(c))
check("and Escape", "BiSmithSetWarning" in plain(g.UISpecialFrames))

ready(c); gear(c, [1, 3, 5, 10], []); g.fire("PLAYER_EQUIPMENT_CHANGED")
check("it goes away once the set is on", not shown(c))
g.sounds = c.lua.table(); ready(c)
check("no warning with the set on", not shown(c) and plain(g.sounds) == [])
gear(c, [1], [3, 5]); ready(c)
check("no warning without 4 pieces to wear", not shown(c))

gear(c, [1, 3], [5, 10])
g.combat = True; ready(c)
check("never in a fight", not shown(c))
g.combat = False; ready(c); g.fire("PLAYER_REGEN_DISABLED")
check("a fight hides it", not shown(c))

g.instance = "raid"; g.fire("PLAYER_ENTERING_WORLD")
check("not before the loading screen is gone", not shown(c))
g.runTimers(); check("entering a raid warns", shown(c))
g.instance = None; g.fire("PLAYER_ENTERING_WORLD")
check("leaving hides it", not shown(c))
g.instance = "pvp"; g.fire("PLAYER_ENTERING_WORLD"); g.runTimers()
check("no warning in a battleground", not shown(c))

# In a city or inn
g.instance = None
gear(c, [1, 3], [5, 10]); g.resting = True; g.sounds = c.lua.table(); g.fire("PLAYER_UPDATE_RESTING"); g.runTimers()
check("coming into a city warns", shown(c) and plain(g.sounds) == [8959])
banner.close.Fire(banner.close, "OnClick"); g.fire("PLAYER_UPDATE_RESTING"); g.fire("PLAYER_EQUIPMENT_CHANGED"); g.runTimers()
check("dismissed, it stays away while you are there", not shown(c))
gear(c, [1, 3, 5, 10], []); g.fire("PLAYER_EQUIPMENT_CHANGED"); g.runTimers()
gear(c, [1, 3], [5, 10]); g.fire("PLAYER_EQUIPMENT_CHANGED")
check("a gear swap gets a moment", not shown(c))
g.runTimers(); check("taking pieces off in a city warns", shown(c))
banner.close.Fire(banner.close, "OnClick")
g.sounds = c.lua.table(); g.fire("PLAYER_ENTERING_WORLD"); g.fire("PLAYER_UPDATE_RESTING"); g.runTimers(2)
check("a loading screen into a city warns once", shown(c) and plain(g.sounds) == [8959], plain(g.sounds))
banner.close.Fire(banner.close, "OnClick")
g.resting = False; g.fire("PLAYER_UPDATE_RESTING"); gear(c, [1, 3, 5, 10], []); g.fire("PLAYER_EQUIPMENT_CHANGED"); g.runTimers()
gear(c, [1, 3], [5, 10]); g.fire("PLAYER_EQUIPMENT_CHANGED"); g.runTimers()
check("out in the world, taking a piece off says nothing", not shown(c))

# A piece the lists don't name counts by its set number
g.setIDs[271492] = 1900; g.setIDs[999] = 1900; g.equipLocs[999] = "INVTYPE_HEAD"
gear(c, [3, 5, 10], []); c.do('equipped[1] = "|Hitem:999|h[x]|h"'); ready(c)
check("a piece with the same set number counts", not shown(c))

gear(c, [1, 3], [5, 10])
g.SlashCmdList.BISMITH("options"); o = g.BiSmithOptions
o.setWarning.Fire(o.setWarning, "OnClick"); ready(c)
check("it can be turned off", g.BiSmithDB.setWarningOn is False and not shown(c))
g.SlashCmdList.BISMITH("4set")
check("/bismith 4set still checks", shown(c))

off = client("BiSmithDB = { setWarningOn = false }")
gear(off, [1, 3], [5, 10]); ready(off)
check("off stays off after a reload", not shown(off))
fresh = client()
gear(fresh, [1, 3], [5, 10]); ready(fresh)
check("it is off until you turn it on", fresh.g.BiSmithDB.setWarningOn is False and not shown(fresh))
finish()
