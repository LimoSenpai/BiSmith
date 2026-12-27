"""Writes Data/Extras.lua: every enchant and gem that any list or guide names, so that the
player can pick another one than their list does. Reads Data/, downloads nothing.
build_lists.py runs it after writing the lists. Needs: pip install lupa
"""
from pathlib import Path

import lupa.lua51 as lupa

DATA = Path(__file__).resolve().parent.parent / "Data"
OIL = 243733  # A temporary weapon oil that one guide lists with the enchants
WEAPONS = {"MAINHAND", "OFFHAND", "WEAPON"}


def read(file):
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(f"function UnitClass() return '', '{file.stem.upper()}' end")
    ns = lua.table()
    lua.eval("function(source, ns) assert(loadstring(source))('BiSmith', ns) end")(file.read_text("utf-8"), ns)
    return ns.Lists.values()


def values(table):
    return list(table.values()) if table else []


def collect():
    enchants, gems = {}, {}

    def enchant(slot, e, token):
        slot = "WEAPON" if slot in WEAPONS else slot
        if e.id == OIL:
            return
        key = e.spell or e.id
        old = enchants.setdefault(slot, {}).get(key)
        # The guides' tables leave out "Enchant Ring - " and the like. Take the shortest name.
        name = e.name.split(" - ", 1)[-1]
        if not old or old["name"].startswith("+"):
            enchants[slot][key] = {"id": e.id, "spell": e.spell, "name": name,
                                   "class": token if e.spell else None}

    for file in sorted(DATA.glob("*.lua")):
        if file.stem == "Extras":
            continue
        token = file.stem.upper()
        for spec in read(file):
            for gear in values(spec.sets):
                for kind in ("overall", "raid", "mythicPlus"):
                    for item in values(gear[kind]):
                        for e in values(item.enchants):
                            enchant(item.slot, e, token)
                        for g in values(item.gems):
                            gems[g.id] = g.name
            for e in values(spec.enchants):
                enchant(e.slot, e, token)
            for g in values(spec.gems):
                gems[g.id] = g.name
    return enchants, gems


def quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    enchants, gems = collect()
    out = ["-- Written by tools/build_extras.py. Do not edit by hand.",
           "-- Every enchant and gem in the guides on Icy Veins (https://www.icy-veins.com).",
           "", "local _, ns = ...", "", "ns.Extras = {", "    enchants = {"]
    for slot in sorted(enchants):
        out.append(f"        {slot} = {{")
        for e in sorted(enchants[slot].values(), key=lambda e: e["name"]):
            parts = [f"id = {e['id']}" if e["id"] else None, f"spell = {e['spell']}" if e["spell"] else None,
                     f"name = {quote(e['name'])}", f"class = {quote(e['class'])}" if e["class"] else None]
            out.append(f"            {{ {', '.join(p for p in parts if p)} }},")
        out.append("        },")
    out += ["    },", "    gems = {"]
    out += [f"        {{ id = {i}, name = {quote(n)} }}," for i, n in sorted(gems.items(), key=lambda g: g[1])]
    out += ["    },", "}", ""]
    (DATA / "Extras.lua").write_text("\n".join(out), "utf-8", newline="\n")


if __name__ == "__main__":
    main()
