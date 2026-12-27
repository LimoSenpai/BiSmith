"""Builds BiSmith's best-in-slot lists from the Icy Veins gear guides.

A tool for the developer. Players never run it and it is not part of the addon.

    python tools/build_lists.py marksmanship-hunter      one spec
    python tools/build_lists.py --all                    every spec
    python tools/build_lists.py --all --refresh          ignore the local cache

It writes Data/<Class>.lua. It copies only the picks (slot, item, source, enchant,
gems) and no guide text. Item IDs come from the page's own markup; an ID that is
not there stays empty and is reported, never guessed.

It follows robots.txt, waits between requests, says honestly what it is, and stops
at the first refusal. Do not add a way around a refusal.
"""

import argparse
import html
import re
import sys
import time
import urllib.error
import urllib.request
import urllib.robotparser
from html.parser import HTMLParser
from pathlib import Path

import build_extras
from urllib.parse import parse_qs, urlsplit

SITE = "https://www.icy-veins.com"
USER_AGENT = "BiSmith-list-builder/0.1"
DELAY = 4.0  # seconds between requests; never below 3
ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / ".cache" / "icy-veins"
OUTPUT = ROOT / "Data"

# Page name -> (class token, class file, spec name, role in the page address).
SPECS = {}
for _class, _token, _role_specs in (
    ("Death Knight", "DEATHKNIGHT", "Blood:tank Frost:dps Unholy:dps"),
    ("Demon Hunter", "DEMONHUNTER", "Devourer:dps Havoc:dps Vengeance:tank"),
    ("Druid", "DRUID", "Balance:dps Feral:dps Guardian:tank Restoration:healing"),
    ("Evoker", "EVOKER", "Augmentation:dps Devastation:dps Preservation:healing"),
    ("Hunter", "HUNTER", "Beast_Mastery:dps Marksmanship:dps Survival:dps"),
    ("Mage", "MAGE", "Arcane:dps Fire:dps Frost:dps"),
    ("Monk", "MONK", "Brewmaster:tank Mistweaver:healing Windwalker:dps"),
    ("Paladin", "PALADIN", "Holy:healing Protection:tank Retribution:dps"),
    ("Priest", "PRIEST", "Discipline:healing Holy:healing Shadow:dps"),
    ("Rogue", "ROGUE", "Assassination:dps Outlaw:dps Subtlety:dps"),
    ("Shaman", "SHAMAN", "Elemental:dps Enhancement:dps Restoration:healing"),
    ("Warlock", "WARLOCK", "Affliction:dps Demonology:dps Destruction:dps"),
    ("Warrior", "WARRIOR", "Arms:dps Fury:dps Protection:tank"),
):
    for _entry in _role_specs.split():
        _spec, _role = _entry.split(":")
        _spec = _spec.replace("_", " ")
        _key = f"{_spec} {_class}".lower().replace(" ", "-")
        SPECS[_key] = (_token, _class.replace(" ", ""), _spec, _role)

# The game's own numbers for the specs, so that the addon needs no names.
SPEC_IDS = {
    "blood-death-knight": 250, "frost-death-knight": 251, "unholy-death-knight": 252,
    "havoc-demon-hunter": 577, "vengeance-demon-hunter": 581, "devourer-demon-hunter": 1480,
    "balance-druid": 102, "feral-druid": 103, "guardian-druid": 104, "restoration-druid": 105,
    "devastation-evoker": 1467, "preservation-evoker": 1468, "augmentation-evoker": 1473,
    "beast-mastery-hunter": 253, "marksmanship-hunter": 254, "survival-hunter": 255,
    "arcane-mage": 62, "fire-mage": 63, "frost-mage": 64,
    "brewmaster-monk": 268, "windwalker-monk": 269, "mistweaver-monk": 270,
    "holy-paladin": 65, "protection-paladin": 66, "retribution-paladin": 70,
    "discipline-priest": 256, "holy-priest": 257, "shadow-priest": 258,
    "assassination-rogue": 259, "outlaw-rogue": 260, "subtlety-rogue": 261,
    "elemental-shaman": 262, "enhancement-shaman": 263, "restoration-shaman": 264,
    "affliction-warlock": 265, "demonology-warlock": 266, "destruction-warlock": 267,
    "arms-warrior": 71, "fury-warrior": 72, "protection-warrior": 73,
}

SLOTS = {
    "helm": "HEAD", "helmet": "HEAD", "head": "HEAD", "neck": "NECK",
    "shoulders": "SHOULDER", "shoulder": "SHOULDER",
    "cloak": "BACK", "back": "BACK", "chest": "CHEST",
    "bracers": "WRIST", "wrist": "WRIST", "wrists": "WRIST",
    "hands": "HANDS", "gloves": "HANDS", "waist": "WAIST", "belt": "WAIST",
    "legs": "LEGS", "feet": "FEET", "boots": "FEET",
    "ring": "FINGER", "rings": "FINGER", "trinket": "TRINKET",
    "main hand": "MAINHAND", "off hand": "OFFHAND", "weapon": "WEAPON", "weapons": "WEAPON",
}
KINDS = ("overall", "mythicPlus", "raid")
IGNORED_SLOTS = {"shirt", "tabard"}


class Refused(Exception):
    """The site does not want this request. Stop; do not retry."""


# ---------------------------------------------------------------- fetching

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


class Site:
    def __init__(self, refresh=False):
        self.refresh = refresh
        self.last = None
        self.robots = None
        self.requests = 0
        self.opener = urllib.request.build_opener(NoRedirect)

    def _request(self, path):
        if self.last is not None:
            time.sleep(max(0.0, max(DELAY, 3.0) - (time.monotonic() - self.last)))
        request = urllib.request.Request(SITE + path, headers={"User-Agent": USER_AGENT})
        try:
            with self.opener.open(request, timeout=60) as reply:
                text = reply.read().decode("utf-8")
        except urllib.error.HTTPError as error:
            if error.code in (403, 429, 503) or error.headers.get("cf-mitigated"):
                raise Refused(f"{SITE + path} answered {error.code}") from None
            raise
        finally:
            self.last = time.monotonic()
            self.requests += 1
        title = re.search(r"<title[^>]*>(.*?)</title>", text, re.S)
        if title and re.search(r"just a moment|attention required", title.group(1), re.I):
            raise Refused(f"{SITE + path} answered with a bot check")
        return text

    @staticmethod
    def cached(name):
        file = CACHE / f"{name}.html"
        return file.read_text(encoding="utf-8") if file.exists() else None

    def page(self, name):
        """One guide page, from the cache if it is there."""
        file = CACHE / f"{name}.html"
        if not self.refresh and self.cached(name):
            return self.cached(name)
        if self.robots is None:
            rules = urllib.robotparser.RobotFileParser()
            rules.parse(self._request("/robots.txt").splitlines())
            self.robots = rules
        path = f"/wow/{name}"
        if not self.robots.can_fetch(USER_AGENT, SITE + path):
            raise Refused(f"robots.txt does not allow {path}")
        text = self._request(path)
        CACHE.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8", newline="")
        return text


# ----------------------------------------------------------------- parsing

VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link",
        "meta", "source", "track", "wbr"}


class Node:
    def __init__(self, tag, attrs, parent):
        self.tag, self.attrs, self.parent = tag, attrs, parent
        self.children = []

    @property
    def classes(self):
        return (self.attrs.get("class") or "").split()

    def walk(self):
        for child in self.children:
            if isinstance(child, Node):
                yield child
                yield from child.walk()

    def find(self, tag=None, cls=None):
        return [n for n in self.walk()
                if (tag is None or n.tag == tag) and (cls is None or cls in n.classes)]

    def text(self):
        parts = [c if isinstance(c, str) else c.text() for c in self.children]
        return re.sub(r"\s+", " ", "".join(parts)).strip()


class Tree(HTMLParser):
    def __init__(self, source):
        super().__init__(convert_charrefs=True)
        self.root = self.here = Node("root", {}, None)
        self.feed(source)
        self.close()

    def handle_starttag(self, tag, attrs):
        node = Node(tag, dict(attrs), self.here)
        self.here.children.append(node)
        if tag not in VOID:
            self.here = node

    def handle_startendtag(self, tag, attrs):
        self.here.children.append(Node(tag, dict(attrs), self.here))

    def handle_endtag(self, tag):
        node = self.here
        while node.parent is not None and node.tag != tag:
            node = node.parent
        if node.parent is not None:
            self.here = node.parent

    def handle_data(self, data):
        if self.here.tag not in ("script", "style"):
            self.here.children.append(data)


def item_of(span, spells=False):
    """The item a tooltip span points at, or None if it is not an item."""
    target = span.attrs.get("data-iv-tooltip") or ""
    spell = re.fullmatch(r"wow/spell/(\d+)", target)
    if spells and spell:  # Death Knight runes are spells
        return {"id": None, "spell": int(spell.group(1)), "name": span.text() or None}
    if not target.startswith("wow/item/"):
        return None
    parts = urlsplit(target)
    number = parts.path.rsplit("/", 1)[-1]
    query = parse_qs(parts.query)
    original = query.get("original", [""])[0]
    return {
        "id": int(number) if number.isdigit() else None,
        "name": span.text() or None,
        "bonus": query.get("bonus", [None])[0],
        "original": int(original) if original.isdigit() else None,
    }


def items_in(node):
    found = []
    for span in node.find(cls="wow-tooltip"):
        item = item_of(span)
        if item and item["id"] not in [f["id"] for f in found]:
            found.append(item)
    return found


def list_kind(heading):
    text = heading.lower()
    kinds = [kind for kind, words in (
        ("mythicPlus", ("mythic+", "mythic plus", "dungeon")),
        ("raid", ("raid",)),
        ("overall", ("overall",))) if any(word in text for word in words)]
    return kinds[0] if len(kinds) == 1 else None


def page_facts(source, problems, where):
    title = re.search(r"<title[^>]*>(.*?)</title>", source, re.S)
    patch = title and re.search(r"\b\d+\.\d+(?:\.\d+)?\b", title.group(1))
    date = re.search(r'"dateModified"\s*:\s*"(\d{4}-\d\d-\d\d)', source)
    if not patch:
        problems.append(f"{where}: no patch number found")
    if not date:
        problems.append(f"{where}: no page date found")
    return {"patch": patch.group(0) if patch else None,
            "date": date.group(1) if date else None}


def source_kind(drop):
    """raid, dungeon, crafted or world (boss), from the guides that the source links to."""
    kinds = set()
    for link in drop.find("a"):
        address = link.attrs.get("href") or ""
        for kind, part in (("raid", "-raid-"), ("dungeon", "-dungeon-"), ("crafted", "/professions-"),
                           ("world", "-world-bosses-")):
            if part in address:
                kinds.add(kind)
    return kinds.pop() if len(kinds) == 1 else None


def parse_item(node, problems, where):
    label = " ".join(n.text() for n in node.find(cls="bis_item_slot"))
    if label.lower() in IGNORED_SLOTS:
        return None
    if "bis_item--empty" in node.classes:
        return None
    slot = SLOTS.get(label.lower())
    if not slot:
        problems.append(f"{where}: unknown slot '{label}'")
        return None
    where = f"{where}, {label}"

    main, extras, enchants, sources, kinds = [], [], [], [], []
    for child in node.children:
        if not isinstance(child, Node):
            continue
        if "wow-tooltip" in child.classes:
            main.append(child)
        elif "bis_item_extras" in child.classes:
            extras += [s for s in child.find(cls="wow-tooltip")]
        elif "bis_item_footer" in child.classes:
            for part in child.children:
                if not isinstance(part, Node):
                    continue
                if "bis_item_drop" in part.classes:
                    sources.append(part.text())
                    kinds.append(source_kind(part))
                elif "bis_item_enchant" in part.classes:
                    enchants += part.find(cls="wow-tooltip")
                else:
                    problems.append(f"{where}: unknown footer part {part.classes}")
        elif not {"bis_item_slot", "bis_item_badge"} & set(child.classes):
            problems.append(f"{where}: unknown part <{child.tag}> {child.classes}")

    item = item_of(main[0]) if len(main) == 1 else None
    if not item:
        names = [m.text() for m in main]
        if len(main) != 1 or not names[0]:
            problems.append(f"{where}: expected one item, found {names}")
            return None
        item = {"id": None, "name": names[0], "bonus": None, "original": None}
    if not item["id"]:
        problems.append(f"{where}: no item ID for '{item['name']}'")
    if not item["name"]:
        problems.append(f"{where}: no name for item {item['id']}")
    if not sources or not sources[0]:
        problems.append(f"{where}: no source for '{item['name']}'")

    item["slot"] = slot
    item["source"] = "; ".join(s for s in sources if s) or None
    item["kind"] = kinds[0] if len(kinds) == 1 else None
    if item["source"] and not item["kind"]:
        problems.append(f"{where}: '{item['source']}' does not say what kind of place it is")
    bonus = (item["bonus"] or "").split(":")
    odd = [b for b in bonus if len(b) > 5]  # Typing mistakes in the guide
    if odd:
        problems.append(f"{where}: odd bonus number {', '.join(odd)}, left out")
        item["bonus"] = ":".join(b for b in bonus if b not in odd) or None
    item["extras"], item["enchants"] = [], []
    for spans, key in ((extras, "extras"), (enchants, "enchants")):
        for span in spans:
            extra = item_of(span, spells=key == "enchants")
            if extra:
                item[key].append(extra)
            else:
                problems.append(f"{where}: {key[:-1]} is not an item: "
                                f"{span.attrs.get('data-iv-tooltip')} '{span.text()}'")
    return item


def parse_gear(source, problems, where):
    """The lists, as [(hero talent or None, {kind: items})] in page order."""
    root = Tree(source).root
    variants = {}
    for block in root.find(cls="image_block_content"):
        grids = block.find(cls="bis_items_grid")
        if not grids or block.find(cls="image_block_content"):
            continue  # no list here, or only the frame around several lists
        # A few guides have one set of lists per hero talent, inside another block.
        outer = block.parent
        while outer and "image_block_content" not in outer.classes:
            outer = outer.parent
        name = None
        if outer:
            button = [n for n in root.walk() if n.attrs.get("id") == f"{outer.attrs.get('id')}_button"]
            name = button[0].text() if button else None
            if not name:
                problems.append(f"{where}: a set of lists without a name, left out")
                continue
        lists = variants.setdefault(name, {})
        here = f"{where}, {name}" if name else where
        headings = [n.text() for n in block.find("h3") + block.find("h2")]
        heading = headings[0] if headings else ""
        kind = list_kind(heading)
        if not kind or kind in lists:
            problems.append(f"{here}: list '{heading}' "
                            + ("appears twice" if kind else "is not Overall, Mythic+ or Raid")
                            + ", left out")
            continue
        items = []
        for grid in grids:
            for node in grid.find(cls="bis_item"):
                item = parse_item(node, problems, f"{here}, {heading}")
                if item:
                    items.append(item)
        lists[kind] = items
    for name, lists in (variants or {None: {}}).items():
        here = f"{where}, {name}" if name else where
        for kind in KINDS:
            if not lists.get(kind):
                problems.append(f"{here}: no {kind} list")
            elif not 14 <= len(lists[kind]) <= 16:
                problems.append(f"{here}: {kind} list has {len(lists[kind])} items")
    return list(variants.items())


def parse_gems(source, problems, where):
    """Enchants per slot, plus the gems and consumables in page order."""
    result = {"gems": [], "enchants": [], "consumables": []}
    content = Tree(source).root
    section = sub = None
    for node in content.walk():
        if node.tag == "h2":
            text = node.text().lower()
            section = ("gems" if "gem" in text else
                       "enchants" if "enchant" in text else
                       "consumables" if "consumable" in text else None)
            sub = None
        elif node.tag == "h3":
            sub = node.text()
        elif section and "wow-tooltip" in node.classes:
            item = item_of(node)
            if not item:
                continue
            if section == "enchants":
                row = node.parent
                while row and row.tag != "tr":
                    row = row.parent
                cells = [c for c in row.children if isinstance(c, Node)] if row else []
                if not cells:
                    continue  # mentioned in the text, not in the table
                label, _, note = cells[0].text().partition("(")
                slot = SLOTS.get(label.strip().lower())
                if not slot:
                    problems.append(f"{where}: enchant for unknown slot '{cells[0].text()}'")
                    continue
                item["group"], item["note"] = slot, note.strip(" )") or None
            else:
                item["group"] = sub if section == "consumables" else None
            seen = [(i["id"], i["group"]) for i in result[section]]
            if (item["id"], item["group"]) not in seen:
                result[section].append(item)
    for section, found in result.items():
        if not found:
            problems.append(f"{where}: no {section} found")
    return result


# ----------------------------------------------------------------- writing

def quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def fields(**values):
    parts = []
    for key, value in values.items():
        if value is None or value == []:
            continue
        if isinstance(value, list):
            value = "{ " + ", ".join(value) + " }"
        elif isinstance(value, str):
            value = quote(value)
        parts.append(f"{key} = {value}")
    return "{ " + ", ".join(parts) + " }"


def small(item):
    return fields(id=item["id"], spell=item.get("spell"), name=item["name"])


def gear_line(item):
    return fields(
        slot=item["slot"], id=item["id"], name=item["name"],
        source=item["source"], kind=item["kind"], bonus=item["bonus"], catalystFrom=item["original"],
        enchants=[small(e) for e in item["enchants"]],
        gems=[small(e) for e in item["extras"] if e["kind"] == "gem"],
        other=[small(e) for e in item["extras"] if e["kind"] == "other"])


def write_class(file, token, specs):
    out = ["-- Written by tools/build_lists.py. Do not edit by hand.",
           "-- The picks come from the guides on Icy Veins (https://www.icy-veins.com).",
           "", "local _, ns = ...",
           f"if select(2, UnitClass('player')) ~= '{token}' then return end", "",
           "-- By spec ID", "ns.Lists = {"]
    for spec in specs:
        out += [f"    [{SPEC_IDS[spec['key']]}] = {{",
                f"        spec = {quote(spec['spec'])},",
                '        credit = "Icy Veins",',
                f"        gear = {fields(url=spec['gearUrl'], **spec['gearFacts'])},",
                f"        extras = {fields(url=spec['gemsUrl'], **spec['gemsFacts'])},"]
        out += ["        -- One set of lists, or one per hero talent. The first is the default.",
                "        sets = {"]
        for name, lists in spec["lists"]:
            out.append("            {")
            if name:
                out.append(f"                hero = {quote(name)},")
            for kind in KINDS:
                out.append(f"                {kind} = {{")
                out += [f"                    {gear_line(item)}," for item in lists.get(kind, [])]
                out.append("                },")
            out.append("            },")
        out.append("        },")
        out.append("        gems = {")
        out += [f"            {small(i)}," for i in spec["extras"]["gems"]]
        out += ["        },", "        enchants = {"]
        out += [f"            {fields(slot=i['group'], id=i['id'], name=i['name'], note=i['note'])},"
                for i in spec["extras"]["enchants"]]
        out += ["        },", "        consumables = {"]
        out += [f"            {fields(group=i['group'], id=i['id'], name=i['name'])},"
                for i in spec["extras"]["consumables"]]
        out += ["        },", "    },"]
    out += ["}", ""]
    file.parent.mkdir(exist_ok=True)
    file.write_text("\n".join(out), encoding="utf-8", newline="\n")


# -------------------------------------------------------------------- main

def names_in(source, names, icons):
    """Item names the pages spell out, for icons that carry only an ID.

    icons collects the names in the icons' own descriptions, as a second choice.
    """
    for m in re.finditer(r'data-iv-tooltip="wow/item/(\d+)[^"]*">\s*<img[^>]*\balt="([^"]+) Icon"', source):
        icons.setdefault(int(m.group(1)), html.unescape(m.group(2)))
    for m in re.finditer(r'data-iv-tooltip="wow/item/(\d+)[^"]*">(.*?)</span>', source, re.S):
        name = html.unescape(re.sub(r"<[^>]+>", "", m.group(2))).strip()
        # The gear page shortens some names ("Forest Hunter's"); keep the full one.
        number, name = int(m.group(1)), re.sub(r"\s+", " ", name)
        if len(name) > len(names.get(number, "")):
            names[number] = name


def main():
    parser = argparse.ArgumentParser(description="Build BiSmith's lists from Icy Veins.")
    parser.add_argument("specs", nargs="*", help="for example marksmanship-hunter")
    parser.add_argument("--all", action="store_true", help="every retail spec")
    parser.add_argument("--refresh", action="store_true", help="download again")
    args = parser.parse_args()
    wanted = list(SPECS) if args.all else args.specs
    unknown = [s for s in wanted if s not in SPECS]
    if unknown or not wanted:
        parser.error(f"unknown spec {unknown}" if unknown else "name a spec or use --all")

    site, problems, parsed, names, icons, gem_ids = Site(args.refresh), [], {}, {}, {}, set()
    refused = None
    # The other specs come from the cache only: a class shares one file, and names
    # and gems found on one page help to read another.
    for key in wanted + [k for k in SPECS if k not in wanted]:
        token, class_file, spec, role = SPECS[key]
        gear_page = f"{key}-pve-{role}-gear-best-in-slot"
        gems_page = f"{key}-pve-{role}-gems-enchants-consumables"
        try:
            if key in wanted:
                gear, gems = site.page(gear_page), site.page(gems_page)
            else:
                gear, gems = site.cached(gear_page), site.cached(gems_page)
                if not gear or not gems:
                    continue
        except Refused as error:
            refused = error
            break
        except (urllib.error.URLError, OSError) as error:
            problems.append(f"{key}: could not load ({error})")
            continue
        names_in(gear, names, icons)
        names_in(gems, names, icons)
        extras = parse_gems(gems, problems, f"{key} gems page")
        gem_ids |= {i["id"] for i in extras["gems"]}
        parsed[key] = {
            "key": key, "token": token, "file": class_file, "spec": spec,
            "gearUrl": f"{SITE}/wow/{gear_page}", "gemsUrl": f"{SITE}/wow/{gems_page}",
            "gearFacts": page_facts(gear, problems, f"{key} gear page"),
            "gemsFacts": page_facts(gems, problems, f"{key} gems page"),
            "lists": parse_gear(gear, problems, key), "extras": extras,
        }

    unnamed = {}
    for key, spec in parsed.items():
        for items in [i for _, lists in spec["lists"] for i in lists.values()]:
            for item in items:
                for enchant in item["enchants"]:
                    enchant["name"] = names.get(enchant["id"]) or enchant["name"]
                for extra in item["extras"]:
                    extra["name"] = names.get(extra["id"]) or icons.get(extra["id"])
                    extra["kind"] = "gem" if extra["id"] in gem_ids else "other"
                    if not extra["name"]:
                        unnamed.setdefault(extra["id"], set()).add(key)
    for number, keys in sorted(unnamed.items()):
        problems.append(f"item {number}: icon without a name on any page read "
                        f"({len(keys)} specs), ID kept, name left empty")

    # A file holds a whole class, so write it only when all its specs were read.
    for class_file in dict.fromkeys(SPECS[k][1] for k in wanted):
        members = [k for k, v in SPECS.items() if v[1] == class_file]
        missing = [k for k in members if k in wanted and k not in parsed]
        if missing:
            problems.append(f"{class_file}.lua not written, missing: {', '.join(missing)}")
            continue
        chosen = [parsed[k] for k in members if k in parsed]
        write_class(OUTPUT / f"{class_file}.lua", chosen[0]["token"], chosen)
        print(f"Data/{class_file}.lua: " + ", ".join(
            f"{s['spec']} {hero or ''}({'/'.join(str(len(lists.get(k, []))) for k in KINDS)})"
            for s in chosen for hero, lists in s["lists"]))

    build_extras.main()  # Data/Extras.lua, from the files just written

    done = sum(k in parsed for k in wanted)
    print(f"{done} of {len(wanted)} specs read, {site.requests} requests")
    if problems:
        print(f"\nCould not parse or needs a look ({len(problems)}):")
        for problem in problems:
            print("  - " + problem)
    if refused:
        print(f"\nSTOPPED, the site refused: {refused}")
        return 2
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())
