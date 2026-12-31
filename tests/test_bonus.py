"""The bonus roll page: where one roll has the best chance to give you something on your list."""
from wow import Client, check, finish

HEAD_FROM, NECK = 268230, 268265  # On the Hunter list; the head is made from HEAD_FROM

SETUP = r'''
now = 0
function GetTime() return now end
lootSpec, difficulty = 0, 15
function GetLootSpecialization() return lootSpec end
function GetInstanceInfo() return "x", "raid", difficulty end
local SPECS = { { 254, "Marksmanship" }, { 253, "Beast Mastery" } }
C_SpecializationInfo.GetNumSpecializations = function() return #SPECS end
C_SpecializationInfo.GetSpecializationInfo = function(i) return unpack(SPECS[i]) end
C_CurrencyInfo = { GetCurrencyInfo = function(id) assert(id == 3418); return { quantity = 2 } end }

-- One raid with two bosses, one season dungeon
local tiers = {
    { [true] = { { 1320, "The Venomous Abyss" } }, [false] = {} },
    { [true] = {}, [false] = { { 1202, "Ruby Life Pools" } } },
}
function EJ_GetNumTiers() return #tiers end
function EJ_GetInstanceByIndex(i, isRaid) local x = tiers[journal.tier][isRaid][i]; if x then return x[1], x[2] end end
raid = { { itemID = 268230, encounterID = 2888 }, { itemID = 1, encounterID = 2888 },
    { itemID = 268265, encounterID = 2895 }, { itemID = 2, encounterID = 2895 },
    { itemID = 3, encounterID = 2895 }, { itemID = 4, encounterID = 2895 } }
local dungeon = { { itemID = 5, encounterID = 1 }, { itemID = 6, encounterID = 1 } }
local function here()
    if journal.instance == 1320 then return raid end
    -- Beast Mastery gets one item fewer in the dungeon
    return dungeon
end
function EJ_GetNumLoot() return #here() end
C_EncounterJournal.GetLootInfoByIndex = function(i) return here()[i] end
function EJ_GetEncounterInfo(e) return ({ [2888] = "Nek'zali", [2895] = "Ula'tek", [1] = "Boss" })[e] end
cache = {}
C_TooltipInfo.GetItemByID = function(id)
    if not cache[id] then return { lines = {} } end
    local lines = { { leftText = "Nebulous Voidcache" } }
    for _, name in ipairs(cache[id]) do lines[#lines + 1] = { leftText = "|cffa335ee- " .. name .. "|r" } end
    return { lines = lines }
end
for i = 1, 6 do names[i] = "Filler " .. i end
names[268230], names[268265] = "Head Base", "Reliquary"
'''

c = Client(SETUP)
g = c.g


def settle():
    for _ in range(40):
        g.now = g.now + 1
        g.runTimers(1)


def data():
    d = c.do("return ns.BonusRolls((ns.BuildRows()))")
    return d, [(s.title, s.percent, s.wanted, s.left) for s in d.sources.values()]


c.open()
c.do("ns.ToggleToGet()")
data()
settle()
d, got = data()
check("the boss with the best odds comes first", got == [("Nek'zali", 50, 1, 2), ("Ula'tek", 25, 1, 4)], got)
check("loot spec and Voidcores are named", (d.spec, d.cores, d.reading) == ("Marksmanship", 2, False))
check("journal filter put back", g.journal["class"] == 3 and g.journal.spec == 254)

c.do(f"ns.SetRolled(15, 2, true)")
d, got = data()
check("something you rolled leaves the pool", ("Ula'tek", 33, 1, 3) in got, got)
c.do("ns.db.bonusDifficulty = 16")
d, got = data()
check("rolls count only for their difficulty", ("Ula'tek", 25, 1, 4) in got, got)
c.do("ns.db.bonusDifficulty = 15")

g.fire("BONUS_ROLL_RESULT", "item", "|Hitem:3::::|h[x]|h", 1)
d, got = data()
check("a roll BiSmith sees is remembered", ("Ula'tek", 50, 1, 2) in got, got)

g.cache[278284] = c.lua.table_from(["Reliquary"])
g.fire("BONUS_ROLL_RESULT", "money", None, 1)
data()
settle()
d, got = data()
check("the Voidcache tooltip drops what it no longer offers", got[0] == ("Ula'tek", 100, 1, 1), got)

g.cache[278284] = c.lua.table_from(["Something else"])
g.fire("BONUS_ROLL_RESULT", "money", None, 1)
data()
settle()
d, got = data()
check("a tooltip that names nothing of the pool is ignored", ("Ula'tek", 50, 1, 2) in got, got)
c.do("ns.SetRolled(15, 268265, true)")
d, got = data()
check("rolled away: stays at the bottom so you can untick it", got[-1] == ("Ula'tek", 0, 0, 1), got)
c.do("ns.SetRolled(15, 268265, false)")

g.bags[1] = f"item:{HEAD_FROM}:mine"
c.do('levelOf = function(l) return l:find("mine") and 360 or 318 end')
d, got = data()
check("what you already have better is not counted", all(t != "Nek'zali" for t, *_ in got), got)
c.do('levelOf = function(l) return l:find("mine") and 300 or 318 end')
d, got = data()
notes = [i.note for s in d.sources.values() if s.title == "Nek'zali" for i in s["items"].values()]
check("a lower one is, with its level", notes == ["yours is 300"], notes)

c.do("ns.ToggleToGet() ns.ToggleToGet()")
view = c.do('''for _, f in ipairs(frames) do if f.text == "Bonus roll" then f:Fire("OnClick") return true end end''')
texts = c.do('''local t = {} for _, f in ipairs(frames) do
    if f.what and f.shown then t[#t + 1] = f.what.text .. " | " .. (f.where.text or "") end end
    return table.concat(t, "\\n")''')
check("the page lists them with their odds", view and "1. " in texts and "%" in texts and "Reliquary" in texts, texts)
c.do("ns.db.layouts = { bonus = 'icons' } ns.Refresh()")
tiles = c.do('''local n = 0 for _, f in ipairs(frames) do if f.slot and f.note and f.shown then n = n + 1 end end return n''')
check("as icons, each item has a tile", tiles > 0, tiles)

# A new season: none of its dungeons has a known Voidcache
new = Client(SETUP.replace('{ 1202, "Ruby Life Pools" }', '{ 9999, "New Dungeon" }'))
new.open()
new.do("ns.ToggleToGet()")
d = new.do("return ns.BonusRolls((ns.BuildRows()))")
check("a new season shows no old bosses and does not keep reading",
    (d.newSeason, d.reading, len(list(d.sources.values()))) == (True, False, 0))
new.do('for _, f in ipairs(frames) do if f.text == "Bonus roll" then f:Fire("OnClick") break end end')
said = new.do('for _, f in ipairs(frames) do if f.what and f.shown and f.what.text:find("this season yet") then return true end end')
check("and says so", said)
finish()
