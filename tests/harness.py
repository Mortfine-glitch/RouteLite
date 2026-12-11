"""Loads RouteLite into the stand-in game so its windows can be inspected."""
import os, re, sys
from lupa.lua51 import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
# the addon folder: ROUTELITE_DIR if set, else a RouteLite folder next to (or inside) this one, else the old place
def _find_addon():
    cands = [os.environ.get("ROUTELITE_DIR"), os.path.join(HERE, "..", "RouteLite"), os.path.join(HERE, "RouteLite"),
             "/mnt/user-data/outputs/RouteLite"]
    for c in cands:
        if c and os.path.isfile(os.path.join(c, "RouteLite.toc")):
            return os.path.abspath(c)
    raise SystemExit("RouteLite folder not found: set ROUTELITE_DIR or put RouteLite next to the tests")
ADDON = _find_addon()

L = LuaRuntime(unpack_returned_tuples=True)
L.execute("_G = _G or _ENV")
L.execute(open(os.path.join(HERE, "wow.lua")).read())
L.execute("""
if _VERSION == 'Lua 5.1' then table.unpack = table.unpack or unpack end
-- 0.44.0: the tests use quests of every race and class, so the login clean-up of other races and classes is off
RouteLiteDB = { allQuests = true }
LibQuestieDB = nil
""")

# the addon's files, in the order the game loads them
order = [l.strip().replace("\\", "/") for l in open(os.path.join(ADDON, "RouteLite.toc")) if l.strip().endswith(".lua")]
# 0.34: the built-in quest data (Data/*.lua, 3 MB) is loaded only by the tests that ask for it (RL_OWN_DATA=1); the
# others keep their small hand-made databases, as before
if os.environ.get("RL_OWN_DATA") != "1":
    order = [f for f in order if not f.startswith("Data/")]
loader = L.eval("""function(src, name, RL)
  local chunk, err = loadstring(src, name)
  if not chunk then error(name .. ": " .. tostring(err)) end
  return chunk("RouteLite", RL)
end""")
RL = L.eval("{}")
for f in order:
    loader(open(os.path.join(ADDON, f)).read(), f, RL)
L.globals().RL = RL


def fire(event, *args):
    """Sends an event to every frame that registered for it."""
    L.execute("""
EVENT_ARGS = EVENT_ARGS or {}
function FireEvent(e, a1, a2, a3, a4)
  for _, f in ipairs(FRAMES) do
    if f._ev and f._ev[e] and f._s.OnEvent then f._s.OnEvent(f, e, a1, a2, a3, a4) end
  end
end""")
    L.globals().FireEvent(event, *args)


def lua(expr):
    return L.eval(expr)


def run(code):
    L.execute(code)


def clean(s):
    if s is None:
        return None
    return re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", str(s))


PASS, FAIL = [0], [0]


def ok(label, cond, extra=""):
    if cond:
        PASS[0] += 1
        print("OK   " + label + (("   " + str(extra)) if extra else ""))
    else:
        FAIL[0] += 1
        print("FAIL " + label + (("   " + str(extra)) if extra else ""))


def summary():
    print("\n%d verifications, %d echecs" % (PASS[0] + FAIL[0], FAIL[0]))
    return FAIL[0]
