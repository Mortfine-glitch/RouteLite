"""Loads the real QuestieDB outside the game, so Alliance data can be queried."""
import os, re, sys
from lupa.lua51 import LuaRuntime

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "qdb", "QuestieDB")
L = LuaRuntime(unpack_returned_tuples=True)
L.execute(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "wow.lua")).read())
L.execute("""
if _VERSION == 'Lua 5.1' then table.unpack = table.unpack or unpack end
QuestieDBLoaded = {}
function GetAddOnMetadata(_, key) if key == "X-Flavor" then return "Forever" end return "1.1.11" end
function IsAddOnLoaded() return false end
Questie = Questie or { db = {}, Corrections = {} }
function GetTime() return 1000 end
function geterrorhandler() return function(e) print("ERR", e) end end
function securecall(f, ...) return f(...) end
WOW_PROJECT_ID = 2
WOW_PROJECT_CLASSIC = 2
LE_EXPANSION_CLASSIC = 0
""")
toc = open(os.path.join(ROOT, "QuestieDB_Forever.toc"), encoding="utf-8-sig").read()
files = [l.strip().replace("\\", "/") for l in toc.splitlines()
         if l.strip().endswith(".lua") and not l.strip().startswith("#")]
loader = L.eval("function(src, name, a, b) local f, e = loadstring(src, name) if not f then error(name..': '..tostring(e)) end return f(a, b) end")
ns = L.eval("{}")
loaded, failed = 0, []
for f in files:
    p = os.path.join(ROOT, f)
    if not os.path.exists(p):
        failed.append((f, "absent")); continue
    try:
        loader(open(p, encoding="utf-8-sig").read(), f, "QuestieDB", ns)
        loaded += 1
    except Exception as e:
        failed.append((f, str(e)[:90]))
print("fichiers charges: %d / %d" % (loaded, len(files)))
for f, e in failed[:6]:
    print("   echec:", f, "->", e)
print("LibQuestieDB present:", bool(L.eval("LibQuestieDB ~= nil")))
