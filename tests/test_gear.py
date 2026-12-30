"""Owned gear, missing extras, the shopping list, the import and the journal."""
import re

from wow import ROOT, Client, check, finish, plain

HEAD, CHEST, NECK, WRIST, RING = 271492, 271495, 268265, 244584, 268252
SETUP = f'''
names = {{ [240967] = "Powerful Eversong Diamond", [240908] = "Flawless Masterful Garnet", [240907] = "Flawless Masterful Garnet",
    [240914] = "Flawless Deadly Lapis", [240898] = "Flawless Deadly Amethyst", [240890] = "Flawless Deadly Peridot",
    [1] = "Some Other Gem", [243951] = "Enchant Helm - Empowered Hex of Leeching" }}
enchants = {{ [7001] = "Empowered Hex of Leeching", [7002] = "Something Else" }}
equipped[1] = "|cff|Hitem:{HEAD}:7001:240967::::::90:254::::|h[Head]|h|r"
equipped[5] = "|cff|Hitem:{CHEST}::::::::90:254::::|h[Chest]|h|r"
equipped[2] = "|cff|Hitem:{NECK}::240914::::::90:254::::|h[Neck]|h|r"
sockets[{NECK}] = 2
bags[1] = "|cff|Hitem:{WRIST}::240890::::::90:254:::4:13751:12384:8960:1808|h[Wrist]|h|r"
bags[2] = "|cff|Hitem:{RING}:7002:1::::::90:254::::|h[Ring]|h|r"
'''
c = Client(SETUP)
rows = lambda: {}
c.do("rows = ns.BuildRows()")
R = plain(c.g.rows)
row = lambda i: next(r for r in R if r.get("id") == i)
check("15 rows in the order of the character sheet", [r["slot"] for r in R] == ["Head", "Neck", "Shoulder", "Back", "Chest",
      "Wrist", "Hands", "Waist", "Legs", "Feet", "Ring", "Ring", "Trinket", "Trinket", "Weapon"], [r["slot"] for r in R])
check("equipped and carried items are owned, nothing else", sorted(r["id"] for r in R if r["owned"]) == sorted([HEAD, CHEST, NECK, WRIST, RING]))
check("the right enchant and gem are done", row(HEAD)["enchant"]["state"] == "done" and row(HEAD)["gem"]["state"] == "done", row(HEAD))
check("no enchant is missing", row(CHEST)["enchant"]["state"] == "missing")
check("one of two gems is missing, and it is the right one", row(NECK)["gem"]["state"] == "missing"
      and row(NECK)["gem"]["text"] == "Flawless Deadly Amethyst" and not row(NECK)["gem"]["noSocket"], row(NECK)["gem"])
check("an embellished item counts as embellished", row(WRIST)["embellishment"]["state"] == "done")


def wrist(bonus):
    """The bracers from the list, worn with these bonus numbers. The list wants Arcanoweave Lining."""
    count = len(bonus.split(":"))
    return plain(c.do(f'''local old = bags[1]; bags[1] = "|Hitem:{WRIST}::::::::90:254:::{count}:{bonus}|h[x]|h"
        local rows = ns.BuildRows(); bags[1] = old
        for _, r in ipairs(rows) do if r.id == {WRIST} then return r.embellishment end end'''))


wrong = wrist("13751:13771:8960")
check("another embellishment is wrong, not missing, and has a name", (wrong["state"], wrong["has"], wrong["text"])
      == ("other", "Hunter's Ritual Stone", "Arcanoweave Lining"), wrong)
unknown = wrist("13751:8960:99999")
check("an unknown embellishment is wrong too, without a guess at its name", unknown["state"] == "other" and "has" not in unknown, unknown)
check("no embellishment is missing", wrist("13751:1808")["state"] == "missing")
check("numbers after the bonus list don't count", plain(c.do(
    'return ns.ReadLink("|Hitem:1::::::::90:254:::1:13751:2:12384:8960|h[x]|h").embellished')) is False)
check("a list that asks for an embellishment we don't know is unsure", c.do(f'''
    local choice = ns.Choice(); choice.list = "import"
    choice.import = {{ {{ slot = "WRIST", id = {WRIST}, other = {{ {{ id = 5, name = "New One" }} }} }} }}
    local r = ns.BuildRows(); choice.list = "overall"; return r[1].embellishment.state''') == "unsure")
asked = {int(i) for f in (ROOT / "Data").glob("*.lua")
         for group in re.findall(r"other = \{ (.*?) \} \}", f.read_text(encoding="utf8")) for i in re.findall(r"\bid = (\d+)", group)}
table = (ROOT / "Gear.lua").read_text(encoding="utf8").split("local EMBELLISHMENTS = {")[1].split("\n}")[0]
known = {int(i) for i in re.findall(r"\bid = (\d+)", table)}
check("every embellishment in the lists can be recognized", asked and asked <= known, asked - known)
check("another enchant or gem is shown as such, not as missing", row(RING)["enchant"]["state"] == "other"
      and row(RING)["enchant"]["has"] == "Something Else" and row(RING)["gem"]["state"] == "other", row(RING))
check("extras of items you don't have wait", row(271490)["enchant"]["state"] == "later")
check("slots without extras have none", "enchant" not in row(268253))
check("add now names the chest enchant and the neck gem", plain(c.do("return ns.AddNow(rows)")) == ["neck gem", "chest enchant"], plain(c.do("return ns.AddNow(rows)")))

link = c.do(f"return ns.BuildLink({{ id = 268265, bonus = '13848:13708' }})")
fields = link.split(":")
check("a built link has level, spec and bonus numbers in the right places",
      (fields[1], fields[9], fields[10], fields[13], fields[14:]) == ("268265", "90", "254", "2", ["13848", "13708"]), link)
check("the same gem of another quality counts", c.do('''
    equipped[2] = "|Hitem:268252::240907::::::90:254::::|h[x]|h"; bags[2] = nil
    for _, r in ipairs(ns.BuildRows()) do if r.id == 268252 then return r.gem.state end end''') == "done")
check("two rows with one item need two of it", c.do('''
    local choice = ns.Choice(); choice.list = "import"
    choice.import = { { slot = "FINGER", id = 268252 }, { slot = "FINGER", id = 268252 } }
    local r = ns.BuildRows(); choice.list = "overall"; return r[1].owned and not r[2].owned''') is True)

# Other gear you wear. 900 and up are on no list.
WORN = "sockets = setmetatable({}, { __index = function() return 0 end })\n" + """
for slot, link in pairs({ [1] = "271492:7001:240967", [2] = "902::1", [3] = "903", [5] = "271495", [9] = "909", [15] = "915",
    [7] = "907:7002", [11] = "911", [12] = "912:7002", [16] = "916:7002", [17] = "917", [4] = "904" }) do
    equipped[slot] = "|cff|Hitem:" .. link .. "|h[Item " .. slot .. "]|h|r"
end
sockets[902], sockets[909] = 2, 1
"""
gaps = lambda c: {g["slot"]: (g["noEnchant"], g["emptySockets"]) for g in plain(c.do("rows, _, gaps = ns.BuildRows(); return gaps"))}
c = Client(WORN)
found = gaps(c)
check("only worn gear that can be enchanted or has an empty socket is named",
      found == {"Neck": (False, 1), "Shoulder": (True, 0), "Wrist": (False, 1), "Ring": (True, 0)}, found)
check("a listed item that already says so is not named twice", plain(c.do("return ns.AddNow(rows, gaps)")).count("chest enchant") == 1)
check("add now names the other gear too", plain(c.do("return ns.AddNow(rows, gaps)"))
      == ["chest enchant", "neck gem", "shoulder enchant", "wrist gem", "ring enchant"], plain(c.do("return ns.AddNow(rows, gaps)")))
R = plain(c.g.rows)
rings = [r["enchant"].get("wornLacks") for r in R if r["slot"] == "Ring"]
check("one bare ring marks one ring row", rings == ["none", None], rings)
check("the shoulder row is marked, the legs row is not", [r["enchant"].get("wornLacks") for r in R if r["slot"] in ("Shoulder", "Legs")] == ["none", None])
G = plain(c.do("local g = ns.ToGet(rows); ns.AddWornGroup(g, gaps); return g"))
worn = G[0]
check("To get says what each one lacks", [l["where"] for l in worn["lines"]]
      == ["Neck: empty socket", "Shoulder: no enchant", "Wrist: empty socket", "Ring: no enchant"], worn)
c.do("weapons[917] = true")
check("an off hand weapon needs an enchant, a shield or held item does not", gaps(c).get("Off hand") == (True, 0))
c.do("level = 80")
check("no warnings while leveling", gaps(c) == {})

# To get
c = Client(SETUP)
c.do("rows = ns.BuildRows(); groups, missing = ns.ToGet(rows)")
G = plain(c.g.groups)
check("10 items to get", c.g.missing == 10, c.g.missing)
check("groups: raid, crafted, buy now, buy later", [g["title"] for g in G] == ["Raid", "Crafted", "Buy now", "Buy later"], [g["title"] for g in G])
check("every missing item is in one group", sum(len(g["lines"]) for g in G[:2]) == 10)
check("crafted items name their embellishment", G[1]["lines"][0]["where"] == "Waist  ·  with Arcanoweave Lining", G[1])
check("buy now: the chest enchant and the neck gem", [(l["what"], l["where"]) for l in G[2]["lines"]]
      == [("Flawless Deadly Amethyst", "Neck"), ("Mark of the Worldsoul", "Chest")], G[2])
later = {l["what"]: l["where"] for l in G[3]["lines"]}
check("buy later puts the same gems together", later.get("Flawless Masterful Garnet x2") == "Waist, Ring", later)

# The best dungeon to run next
c = Client()
c.do('ns.Choice().list = "mythicPlus"')
groups = lambda: [g for g in plain(c.do("return (ns.ToGet(ns.BuildRows()))")) if g.get("page") == "dungeons"]
heads = lambda: [(g["title"], g["note"]) for g in groups()]
check("dungeons with the most items come first", heads() == [("Murder Row", "Run next, 5 items"), ("Temple of Sethraliss", "4 items"),
      ("King's Rest", "2 items"), ("Voidscar Arena", "1 item"), ("Ruby Life Pools", "1 item")], heads())
lines = [(l["what"], l["where"]) for l in groups()[0]["lines"]]
check("items name their slot, and the Catalyst", lines[:2] == [("Jaws of the Skulking Viper", "Shoulder, then Catalyst"), ("Speakeasy Shroud", "Back")], lines[:2])
c.do("""for _, item in ipairs(ns.CurrentList()) do
    if (item.source or ""):find("Murder Row") and item.slot ~= "BACK" then table.insert(bags, "|Hitem:" .. item.id .. "::::::::90:254::::|h[x]|h") end
end""")
check("getting items there moves a dungeon down", heads()[0] == ("Temple of Sethraliss", "Run next, 4 items") and ("Murder Row", "1 item") in heads(), heads())
c.do("""local choice = ns.Choice(); choice.list = "import"; choice.import = {
    { slot = "HEAD", id = 11, kind = "dungeon", source = "King's Rest" },
    { slot = "NECK", id = 12, kind = "dungeon", source = "Blinding Vale" },
    { slot = "BACK", id = 13, kind = "dungeon", source = "Catalyst on the gloves from The Blinding Vale" },
    { slot = "CHEST", id = 14, kind = "dungeon", source = "Catalyst or Blinding Vale" },
    { slot = "FEET", id = 15, kind = "dungeon" } }""")
check("one dungeon written in different ways is one dungeon", heads() == [("Blinding Vale", "Run next, 3 items"),
      ("King's Rest", "1 item"), ("Unknown dungeon", "1 item")], heads())

# Journal
c = Client(SETUP + '\njournal.late = 1; EncounterJournal = CreateFrame("Frame"); EncounterJournal.instanceID = 99; EncounterJournal:Hide()')
g = c.g
c.do("combat = true"); c.open(); g.runTimers(3)
check("no journal reading in combat", g.journal.calls == 0)
c.do("combat = false; EncounterJournal:Show()"); g.runTimers(3)
check("no journal reading while Blizzard's journal is open", g.journal.calls == 0)
c.do("EncounterJournal:Hide()"); g.runTimers(1)
check("reading starts afterwards", g.journal.calls == 1, g.journal.calls)
j = g.journal
state = (j.tier, j.difficulty, j["class"], j.spec, j.slot, j.instance)
check("the journal is put back after each step", state == (1, 14, 3, 254, 7, 99), state)
g.runTimers(12)
place = lambda i: plain(c.do(f"for _, r in ipairs(ns.BuildRows()) do if r.id == {i} then return r end end"))
trinket = place(270175)
check("a raid drop has its raid and boss, also when loot loads late", (trinket["instance"], trinket["place"]) == ("The Venomous Abyss", "Ula'tek"), trinket)
check("a tier item points to what you put in the Catalyst", place(HEAD)["place"] == "Nek'zali, then Catalyst", place(HEAD)["place"])
check("without journal data the list's source stays", place(268253)["place"] == "Coiled Altar")
calls = j.calls; c.open(); c.open(); g.runTimers(5)
check("the journal is read once per session", j.calls == calls)
check("the last two pages of the journal are enough", c.do("return ns.JournalPlace(158366).instance") == "Temple of Sethraliss")

# Item level. Bonus numbers 1 to 3 are versions of level 250, 321 and 334; the list asks for 334.
c = Client(f"""
levels = {{ [1] = 250, [2] = 321, [3] = 334 }}
levelOf = function(l) if l:find("Hitem") then return levels[tonumber(l:match(":(%d+)|h"))] end return 334 end
function have(id, version) return "|Hitem:" .. id .. "::::::::90:254:::1:" .. version .. "|h[x]|h" end
""")
c.do("""
    function try(item, versions, upgrade)
        upgradeOf, bags = upgrade, {}
        for i, version in ipairs(versions) do bags[i] = have(item.id, version) end
        local choice = ns.Choice(); choice.list, choice.import = "import", { item }
        local rows = ns.BuildRows(); return rows[1], (ns.ToGet(rows))
    end
    function drop() return { slot = "HEAD", id = 5, name = "Hat", kind = "raid", source = "Boss", bonus = "3" } end""")


def attempt(code):
    c.do("row, groups = try(" + code + ")")
    return plain(c.g.row), [(g["title"], g["lines"][0]["where"]) for g in plain(c.g.groups)]


r, get = attempt("drop(), { 1 }")
check("a level 250 copy is owned but too low", r["owned"] and r["tooLow"] and (r["level"], r["target"], r["need"]) == (250, 334, "get"), r)
check("and still has to be found", get == [("Raid", "Head  ·  250 of 334  ·  Boss")], get)
r, get = attempt("drop(), { 3 }")
check("the listed level is good enough", not r["tooLow"] and "need" not in r and get == [], (r, get))
r, get = attempt("drop(), { 1, 3, 2 }")
check("the best copy counts", r["level"] == 334 and "need" not in r, r)
r, get = attempt("drop(), { 2 }, function() return { maxItemLevel = 334 } end")
check("one that can reach the level is an upgrade", r["need"] == "upgrade" and get == [("Upgrade", "Head  ·  321 of 334")], get)
r, get = attempt("drop(), { 1 }, function() return { maxItemLevel = 308 } end")
check("one on a lower track is not", r["need"] == "get", r)
track = "drop(), {{ 2 }}, function(l) return {{ maxItemLevel = 0, trackString = 'Myth', maxLevel = 6, currentLevel = l:find('Hitem') and 2 or {} }} end"
check("without a highest level, the same track is an upgrade", attempt(track.format(6))[0]["need"] == "upgrade")
check("but not to a drop above the end of the track", attempt(track.format(9))[0]["need"] == "get")
r, get = attempt("{ slot = 'WRIST', id = 6, kind = 'crafted', bonus = '3' }, { 1 }")
check("a crafted item is recrafted", r["need"] == "upgrade" and get == [("Upgrade", "Wrist  ·  250 of 334, recraft")], get)
dungeon = "{ slot = 'BACK', id = 7, kind = 'dungeon', source = 'Murder Row', bonus = '3' }, { 1 }"
r, get = attempt(dungeon)
check("a dungeon item that is too low counts for that dungeon, slot first", get == [("Murder Row", "Back  ·  250 of 334")], get)
c.do("ns.SetAccepted(row, true)")
check("until you tick it off", attempt(dungeon)[1] == [])
r, get = attempt("{ slot = 'HEAD', id = 5 }, { 1 }")
check("a list without a level accepts any copy", not r["tooLow"] and "need" not in r, r)
check("levels that are still loading are never too low", c.do("levelOf = nil; C_Item.GetDetailedItemLevelInfo = function() end; return ns.TooLow(drop(), have(5, 1))")[0] is False)

# Import
c = Client(SETUP + "\nunknownItems[999999] = true; names[268253] = 'Silken Voodoo Drape'")
read = lambda text: c.do("r, why = ns.ReadSimC([==[" + text + "]==]); return r")
L = plain(read('''# comment
hunter="Name"
spec=marksmanship
head=,id=271492,enchant_id=7001,gem_id=240967/240908,bonus_id=12854/13848
# finger1=,id=5
back=silken_voodoo_drape
neck=Aqirbane Reliquary
chest=no_such_item,ilevel=300
legs=,id=999999
off_hand=empty
tabard=,id=3
'''))
by = {i["slot"]: i for i in L}
check("import reads ID, enchant, gems and bonus numbers", by["HEAD"]["id"] == 271492 and by["HEAD"]["bonus"] == "12854:13848"
      and by["HEAD"]["enchants"][0]["enchantID"] == 7001 and [x["id"] for x in by["HEAD"]["gems"]] == [240967, 240908], by["HEAD"])
check("names match only when they are exactly the same", by["BACK"]["id"] == 268253 and by["NECK"]["id"] == 268265)
check("anything else is marked, not guessed", by["CHEST"].get("unmatched") and "id" not in by["CHEST"] and by["LEGS"].get("unmatched"), by)
check("comments, tabards and empty slots are skipped", len(L) == 5, len(L))
check("a known item gets its source back", by["BACK"]["source"] == "Coiled Altar" and by["BACK"]["kind"] == "raid")
check("an imported enchant is compared by its number", c.do('''
    local choice = ns.Choice(); choice.import, choice.list = r, "import"
    local head = ns.BuildRows()[1]; return head.enchant.state .. head.enchant.text''') == "doneEmpowered Hex of Leeching")
check("unknown items are listed under Not recognized", "Not recognized" in [x["title"] for x in plain(c.do("return (ns.ToGet(ns.BuildRows()))"))])
check("another class is refused", read('mage="X"\nhead=,id=1') is None and "another class" in c.g.why)
check("text without gear is refused", read("hello") is None and "No gear" in c.g.why)
finish()
