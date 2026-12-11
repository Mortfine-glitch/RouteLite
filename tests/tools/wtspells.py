"""Builds RouteLite/Data/Spells.lua from What's Training? (MIT) Forever class files (Classes/Camelot/*.lua).
The Lua files are read as text, never run. usage: python3 -I wtspells.py <WhatsTraining dir> <RouteLite dir>"""
import os, re, sys
src, dst = sys.argv[1], sys.argv[2]
CLASSES = ["Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior"]
ENTRY = re.compile(r'\{id = (\d+), cost = (\d+)((?:, \w+ = (?:\{[^}]*\}|\d+|"\w+"))*)\}')
FIELD = re.compile(r'(\w+) = (\{[^}]*\}|\d+|"\w+")')
out = ["-- Spells every class trainer teaches in WoW Forever: spell ID, level, price, the spells needed first, the race",
       "-- (UnitRace's third value), the talent needed and the side (A or H). Built by tools/wtspells.py from the addon What's Training?",
       "-- (Sveng, MIT licence, see CREDITS.txt), its Forever class files. Names come from the game (GetSpellInfo).",
       "local _, RL = ...", "RL.DATA = RL.DATA or {}", "RL.DATA.SPELLS = {}", "RL.DATA.SPELL_GROUPS = {}"]
total = 0
for c in CLASSES:
    text = open(os.path.join(src, "Classes", "Camelot", c + ".lua"), encoding="utf-8").read()
    token = re.search(r'wt\.forClass\("(\w+)"\)', text).group(1)
    body = text[text.index("class.spellsByLevel = {"):]
    body = body[:re.search(r"\n}\s*(\n|$)", body).end()]
    rows = []
    level = None
    for line in body.splitlines():
        m = re.match(r"\s*\[(\d+)\] = \{", line)
        if m: level = int(m.group(1))
        for e in ENTRY.finditer(line):
            f = dict(FIELD.findall(e.group(3)))
            req = f.get("requiredIds")
            req = "{" + ",".join(re.findall(r"\d+", req)) + "}" if req else "nil"
            fac = f.get("faction", "nil").replace('"Alliance"', '"A"').replace('"Horde"', '"H"')
            row = [e.group(1), str(level), e.group(2), req, f.get("race", "nil"), f.get("requiredTalentId", "nil"), fac]
            while row[-1] == "nil": row.pop()
            rows.append("{" + ",".join(row) + "}")
    assert len(rows) == text.count("{id = "), (c, len(rows), text.count("{id = "))
    total += len(rows)
    out.append("RL.DATA.SPELLS.%s = {" % token)
    for i in range(0, len(rows), 6): out.append("  " + ",".join(rows[i:i + 6]) + ",")
    out.append("}")
    # rank groups: a later rank in the spellbook means the earlier ones are known
    locs = dict(re.findall(r"local (\w+) = \{([\d,\s]*)\}", text))
    g = re.search(r"class\.overriddenGroups = \{(.*?)\n\}", text, re.S)
    if g:
        names = re.findall(r"(\w+)", g.group(1))
        groups = ["{" + ",".join(re.findall(r"\d+", locs[n])) + "}" for n in names if n in locs]
        out.append("RL.DATA.SPELL_GROUPS.%s = { %s }" % (token, ", ".join(groups)))
# pets (0.37.7): the hunter's Beast Training abilities, and the warlock's Grimoires (books sold by demon trainers)
pets = open(os.path.join(src, "Classes", "Camelot", "HunterPets.lua"), encoding="utf-8").read()
petIds = sorted(set(int(x) for x in re.findall(r"\[(\d+)\] = true", pets)))
out.append("RL.DATA.PET_SPELLS = { HUNTER = { " + ", ".join("[%d] = true" % i for i in petIds) + " } }")
tomes = open(os.path.join(src, "Classes", "Camelot", "WarlockTomes.lua"), encoding="utf-8").read()
taught = dict((int(a), int(b)) for a, b in re.findall(r"\[(\d+)\] = (\d+),", tomes[tomes.index("tomeTaughtSpells"):]))
body = tomes[tomes.index("class.tomesByLevel"):tomes.index("class.tomeTaughtSpells")]
rows, level = [], None
for line in body.splitlines():
    m = re.match(r"\s*\[(\d+)\] = \{", line)
    if m: level = int(m.group(1))
    for t in re.finditer(r'itemId = (\d+), cost = (\d+), family = "(\w+)"', line):
        item = int(t.group(1))
        rows.append('{%d,%d,%s,"%s",%s}' % (level, item, t.group(2), t.group(3), taught.get(item, "nil")))
assert len(rows) == tomes.count("itemId ="), (len(rows), tomes.count("itemId ="))
out.append("-- Grimoires: { level, item ID, price, demon, spell it teaches }")
out.append("RL.DATA.TOMES = {")
for i in range(0, len(rows), 4): out.append("  " + ",".join(rows[i:i + 4]) + ",")
out.append("}")
open(os.path.join(dst, "Data", "Spells.lua"), "w").write("\n".join(out) + "\n")
print("spells:", total)
