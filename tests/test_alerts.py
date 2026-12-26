"""The "BiS for you" line in tooltips everywhere, the drop alerts, and their switches."""
from wow import Client, check, finish, plain

HEAD, HEAD_FROM, CLOAK, RAID_BOW = 271492, 268230, 268253, 268207  # On the Overall list; HEAD is made from HEAD_FROM
OTHER = 251132  # Only on the Mythic+ list
link = lambda i: f"|cffa335ee|Hitem:{i}::::::::90:254::::|h[Item {i}]|h|r"
SECRET = "function issecretvalue(v) return v == secret end secret = {}"
c = Client(SECRET)
g = c.g


def lines(item, client=c, tooltip="GameTooltip"):
    client.do(f"GameTooltip:SetOwner(UIParent); TooltipDataProcessor.item({tooltip}, {{ type = 0, id = {item} }})")
    return plain(client.g.GameTooltip.lines) or []


check("an item from the list is marked, with the list's name", lines(CLOAK) == ["BiS for you (Overall)"], lines(CLOAK))
check("so is the item a tier piece is made from", lines(HEAD_FROM) == ["BiS for you after the Catalyst (Overall)"], lines(HEAD_FROM))
check("the tier piece itself needs no Catalyst", lines(HEAD) == ["BiS for you (Overall)"])
check("other items are not marked", lines(OTHER) == [] and lines(1) == [])
c.do('ns.Choice().list = "mythicPlus"')
check("it follows the list you picked", lines(OTHER) == ["BiS for you (Mythic+)"] and lines(CLOAK) == [])
c.do('ns.Choice().list = "overall"')
check("hidden item numbers are left alone", lines("secret") == [])
c.do("GameTooltip.forbidden = true"); check("so are tooltips closed to addons", lines(CLOAK) == []); c.do("GameTooltip.forbidden = nil")
before = plain(g.GameTooltip.points)
lines(CLOAK); check("the line doesn't touch the tooltip's place", plain(g.GameTooltip.points) == before)
c.open()
c.do(f"local f = CreateFrame('Frame'); f.row = {{ link = 'item:{CLOAK}', id = {CLOAK} }}; ns.ShowItem(f); TooltipDataProcessor.item(GameTooltip, {{ id = {CLOAK} }})")
check("no line in BiSmith's own window", len(g.GameTooltip.lines) == 0)
s = Client("spec = nil"); check("no spec yet: no line, no error", lines(CLOAK, s) == [])

# Drops
alerts = lambda client=c: plain(client.g.printed)


def drop(code, client=c):
    client.do("printed, sounds, timers = {}, {}, {} for _, f in ipairs(frames) do f.messages = nil end")
    client.do(code)
    return plain(client.g.printed) or []


loot = lambda text: drop(f'fire("CHAT_MSG_LOOT", "{text}")')
roll = lambda item: drop(f'rolls[7] = {{ id = {item}, hyperlink = "{link(item)}" }}; fire("START_LOOT_ROLL", 7, 60000)')
out = loot(f"You receive loot: {link(CLOAK)}.")
check("getting an item from the list says so once, with a sound", len(out) == 1 and link(CLOAK) in out[0] and "Overall list" in out[0] and len(g.sounds) == 1, out)
check("and shows it on the screen", c.do("for _, f in ipairs(frames) do if f.messages then return #f.messages end end") == 1)
check("pushed items, such as rewards, count too", len(loot(f"You receive item: {link(CLOAK)}x1.")) == 1)
check("other people's loot doesn't", loot(f"Dana receives loot: {link(CLOAK)}.") == [])
check("other items don't", loot(f"You receive loot: {link(OTHER)}.") == [])
check("the base of a tier piece names the Catalyst", "Catalyst" in loot(f"You receive loot: {link(HEAD_FROM)}.")[0])
check("hidden text is left alone", drop('fire("CHAT_MSG_LOOT", secret)') == [])

out = roll(CLOAK); check("a roll for an item from the list alerts", len(out) == 1 and "roll now" in out[0], out)
check("a roll for another item doesn't", roll(OTHER) == [])
c.do("levels = {}; C_Item.GetDetailedItemLevelInfo = function(l) return levels[l] or 300 end")
g.bags[1] = f"item:{CLOAK}:mine"
check("no alert if yours is as good", roll(CLOAK) == [])
c.do(f'levels["item:{CLOAK}:mine"] = 280'); check("an alert if the drop is better", len(roll(CLOAK)) == 1)
c.do(f'ns.SetAccepted({{ id = {CLOAK}, level = 280 }}, true)')
check("no alerts for an item you ticked off", roll(CLOAK) == [] and loot(f"You receive loot: {link(CLOAK)}.") == [])
c.do(f'ns.SetAccepted({{ id = {CLOAK} }}, false)'); check("until you take the tick away", len(roll(CLOAK)) == 1)
g.bags[1] = f"item:{HEAD}:mine"
check("a tier piece you have also covers its base", roll(HEAD_FROM) == [])
g.bags[1] = None
check("an item still loading is asked for again", drop("rolls = {}; fire('START_LOOT_ROLL', 7, 60000)") == [] and len(g.timers) == 1)
c.do(f'rolls[7] = {{ id = {CLOAK}, hyperlink = "{link(CLOAK)}" }}; local t = timers; timers = {{}}; t[1]()')
check("and then alerts", len(alerts()) == 1)
drop("rolls = {}; fire('START_LOOT_ROLL', 7, 60000); for _ = 1, 20 do local t = timers; timers = {} for _, f in ipairs(t) do f() end end")
check("but not forever", len(g.timers) == 0)

# Switches
g.SlashCmdList.BISMITH("options")
o = g.BiSmithOptions
click = lambda button: button.Fire(button, "OnClick", "LeftButton")
click(o.tooltipLine); check("the tooltip line can be turned off", g.BiSmithDB.tooltipLine is False and lines(CLOAK) == [])
click(o.dropAlerts); check("so can the alerts", g.BiSmithDB.dropAlerts is False and roll(CLOAK) == [] and loot(f"You receive loot: {link(CLOAK)}.") == [])
check("without touching the other options", g.BiSmithDB.minimap.shown)
click(o.tooltipLine); click(o.dropAlerts)
check("and both can be turned on again", len(lines(CLOAK)) == 1 and len(roll(CLOAK)) == 1)
s = Client("BiSmithDB = { tooltipLine = false, dropAlerts = false }")
check("turned off stays off after a restart", lines(CLOAK, s) == [] and drop(f'fire("CHAT_MSG_LOOT", "You receive loot: {link(CLOAK)}.")', s) == [])
s = Client('BiSmithDB = { view = "table" }')
check("both are on for people who update", s.g.BiSmithDB.tooltipLine and s.g.BiSmithDB.dropAlerts)
finish()
