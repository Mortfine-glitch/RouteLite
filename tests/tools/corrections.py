"""Reads QuestieDB's Forever dynamic (per-side) correction tables as data."""
import re, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from lualit import *

def build_env(root):
    S = lambda p: open(os.path.join(root, p), encoding='utf-8').read()
    env = {}
    def put(prefixes, d):
        for p in prefixes:
            for k, v in d.items(): env['%s.%s' % (p, k)] = v
    for ent, pre in [('quest', 'questKeys'), ('npc', 'npcKeys'), ('object', 'objectKeys'), ('item', 'itemKeys')]:
        keys = {k: int(v) for k, v in re.findall(r"\['(\w+)'\]\s*=\s*(\d+)", S('src/meta/%sMeta.lua' % ent).split('names = {')[0])}
        put([pre, 'QuestieDB.' + pre], keys)
    put(['zoneIDs', 'ZoneDB.zoneIDs'], enum_block(S('src/corrections/enum/zones.lua'), 'zoneIDs'))
    put(['factionIDs', 'QuestieDB.factionIDs'], enum_block(S('src/corrections/enum/factions.lua'), 'factionIDs'))
    q = S('src/corrections/enum/quests.lua')
    put(['sortKeys', 'QuestieDB.sortKeys'], enum_block(q, 'sortKeys'))
    put(['specialFlags', 'QuestieDB.specialFlags'], enum_block(q, 'specialFlags'))
    put(['questFlags', 'QuestieDB.questFlags'], enum_block(q, 'questFlags'))
    p = S('src/corrections/enum/professions.lua')
    put(['profKeys', 'QuestieProfessions.professionKeys'], enum_block(p, 'professionKeys'))
    put(['specKeys', 'QuestieProfessions.specializationKeys'], enum_block(p, 'specializationKeys'))
    put(['rankKeys', 'QuestieProfessions.rankNames'], enum_block(p, 'rankNames'))
    A, H = 1 + 4 + 8 + 64 + 2**32, 2 + 16 + 32 + 128 + 2**33
    races = dict(NONE=0, HUMAN=1, ORC=2, DWARF=4, NIGHT_ELF=8, UNDEAD=16, TAUREN=32, GNOME=64, TROLL=128, GOBLIN=256,
                 SKYBORNE_ALLIANCE=2**32, ALL_ALLIANCE=A, SKYBORNE_HORDE=2**33, ALL_HORDE=H)
    put(['raceIDs', 'raceKeys', 'QuestieDB.raceKeys'], races)
    classes = dict(NONE=0, WARRIOR=1, PALADIN=2, HUNTER=4, ROGUE=8, PRIEST=16, SHAMAN=64, MAGE=128, WARLOCK=256, DRUID=1024)
    put(['classIDs', 'classKeys', 'QuestieDB.classKeys'], classes)
    flags = enum_block(S('src/corrections/enum/expansions.lua').split('Forever = {', 1)[1], 'npcFlags')
    put(['npcFlags', 'QuestieDB.npcFlags'], flags)
    return env

FILES = [  # applied in this order: later wins (Forever overrides legacy)
    ('Quest', 'src/corrections/Forever/legacy/classicQuestFixes.lua', 'questFixes'),
    ('Npc', 'src/corrections/Forever/legacy/classicNPCFixes.lua', 'npcFixes'),
    ('Object', 'src/corrections/Forever/legacy/classicObjectFixes.lua', 'objectFixes'),
    ('Item', 'src/corrections/Forever/legacy/classicItemFixes.lua', 'itemFixes'),
    ('Quest', 'src/corrections/Forever/traces/foreverQuestDynamicTraces.lua', 'questFixes'),
    ('Quest', 'src/corrections/Forever/foreverQuestFixes.lua', 'questFixes'),
]
SIMPLE = [('Npc', 'src/corrections/Forever/foreverNPCFixes.lua'), ('Object', 'src/corrections/Forever/foreverObjectFixes.lua'),
          ('Item', 'src/corrections/Forever/foreverItemFixes.lua')]

def dynamic(root):
    """{ 'A'|'H': { entity: { id: { fieldIndex: value } } } }, list of problems"""
    env = build_env(root)
    out = {'A': {}, 'H': {}}; problems = []
    for ent, path, base in FILES:
        src = open(os.path.join(root, path), encoding='utf-8').read()
        for side, suffix in (('H', 'Horde'), ('A', 'Alliance')):
            t, bad = local_table(src, base + suffix, env)
            problems += ['%s %s: %s' % (os.path.basename(path), suffix, b) for b in bad]
            for id, fields in (t or {}).items():
                out[side].setdefault(ent, {}).setdefault(id, {}).update(fields)
    for ent, path in SIMPLE:
        src = open(os.path.join(root, path), encoding='utf-8').read()
        # 1.1.12+: some of these files hold one table per side, like the legacy ones
        m = re.search(r'local\s+(\w+)Horde\s*=\s*\{', src)
        if m:
            for side, suffix in (('H', 'Horde'), ('A', 'Alliance')):
                t, bad = local_table(src, m.group(1) + suffix, env)
                problems += ['%s %s: %s' % (os.path.basename(path), suffix, b) for b in bad]
                for id, fields in (t or {}).items():
                    out[side].setdefault(ent, {}).setdefault(id, {}).update(fields)
            continue
        t, bad = return_table(src, 'LoadDynamic', env)
        problems += ['%s: %s' % (os.path.basename(path), b) for b in bad]
        for id, fields in (t or {}).items():
            for side in 'AH': out[side].setdefault(ent, {}).setdefault(id, {}).update(fields)
    return out, problems

if __name__ == '__main__':
    d, p = dynamic(sys.argv[1])
    for side in 'AH':
        print(side, {e: len(v) for e, v in d[side].items()})
    print(len(p), 'problems'); [print('  ', x) for x in p[:30]]
