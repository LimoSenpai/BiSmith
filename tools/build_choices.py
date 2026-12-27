"""Writes Data/Choices.lua: every enchant and gem the ready-made lists name, for the menus
where you pick your own. Run by build_lists.py; also works on its own.
"""
import re
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "Data"
ITEM = re.compile(r'\{ slot = "(\w+)".*')
BLOCK = r'%s = \{((?: \{[^{}]*\},?)+) \}'
ENTRY = re.compile(r'\{ id = (\d+), name = ("(?:[^"\\]|\\.)*")(, spell = \d+)? \}')


def entries(line, key):
    block = re.search(BLOCK % key, line)
    # Death Knight runes are spells, only for them, and come from their own lists
    return [(int(i), name) for i, name, spell in ENTRY.findall(block.group(1)) if not spell] if block else []


def main():
    enchants, gems = {}, {}
    for path in sorted(DATA.glob("*.lua")):
        if path.name == "Choices.lua":
            continue
        for line in path.read_text(encoding="utf8").splitlines():
            item = ITEM.search(line)
            if not item:
                continue
            for id_, name in entries(line, "enchants"):
                enchants.setdefault(item.group(1), {})[id_] = name
            gems.update(entries(line, "gems"))

    def rows(found, indent):
        return [f"{indent}{{ id = {i}, name = {name} }}," for i, name in sorted(found.items(), key=lambda e: (e[1], e[0]))]

    out = [
        "-- Written by tools/build_choices.py. Do not edit by hand.",
        "-- What you can pick instead of the enchant or gem of the list.",
        "",
        "local _, ns = ...",
        "",
        "ns.Choices = {",
        "    enchants = {",
    ]
    for slot in sorted(enchants):
        out += [f"        {slot} = {{", *rows(enchants[slot], " " * 12), "        },"]
    out += ["    },", "    gems = {", *rows(gems, " " * 8), "    },", "}", ""]
    (DATA / "Choices.lua").write_text("\n".join(out), encoding="utf8", newline="\n")


if __name__ == "__main__":
    main()
