"""Walks every RouteLite window and flags any label wider than the room it has."""
from harness import *
import sys

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady(); RL.TrackerShow(); RL.AvailSetShown(true)")
run("RL.ZonesToggle(); RL.DungeonsToggle(); RL.PlacesToggle(); RL.TrainToggle(); RL.CalcToggle(); RL.FarmWindowToggle(); RL.FarmToggle()")
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
run("RL.SetDestination({ map = 1434, name = 'Stranglethorn Vale', min = 28, max = 50 }); if RL.ZonesRefresh then RL.ZonesRefresh() end")

# largeur approximative d'un caractere, par police
PER_CHAR = {"GameFontNormalLarge": 8.4, "GameFontHighlightLarge": 8.4, "GameFontNormal": 7.0, "GameFontHighlight": 7.0,
            "GameFontNormalSmall": 6.0, "GameFontHighlightSmall": 6.0}

run("""
REPORT = {}
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function walk(frame, wname)
  if not frame or not frame._children then return end
  for _, c in ipairs(frame._children) do
    if c._text and c._text ~= "" then
      -- 0.33: a label with no width of its own gets the window's inner width (one line per line of text)
      local w = c._w or 0
      local free = (w <= 0) and frame._w and frame._w > 0
      if free then w = frame._w - 16 end
      for line in (strip(c._text) .. "\\n"):gmatch("(.-)\\n") do
        REPORT[#REPORT + 1] = { win = wname .. (free and " (libre)" or ""), text = line, width = w, wrap = (not free) and c._wrap or false, font = c._font or "GameFontNormal" }
      end
    end
  end
end
for _, e in ipairs({
  { RouteLiteFrame, "guide" }, { RouteLiteTracker, "suivi" }, { RouteLiteAvailFrame, "liste des quetes" },
  { RouteLiteZones, "zones" }, { RouteLiteDungeons, "donjons" }, { RouteLitePlaces, "lieux" },
  { RouteLiteTrain, "entrainement" }, { RouteLiteMenu, "menu" }, { RouteLiteArrow, "fleche" }, { RouteLiteConfirm, "question" }, { RouteLiteCalc, "calculatrice" }, { RouteLiteFarm, "farm" }, { RouteLiteFarmBar, "barre farm" },
  { RouteLiteCallout, "encadre" }, { RouteLiteSkins, "skins" }
}) do if e[1] then walk(e[1], e[2]) end end
-- les rangees des listes : leur texte est un enfant du bouton de rangee
for _, f in ipairs(FRAMES) do
  if f._parent and f.text and f.text._text and f.text._text ~= "" and f:IsShown() then
    local wname
    for _, e in ipairs({ { RouteLiteTracker, "suivi" }, { RouteLiteAvailFrame, "liste des quetes" },
      { RouteLiteZones, "zones" }, { RouteLiteDungeons, "donjons" }, { RouteLitePlaces, "lieux" },
      { RouteLiteTrain, "entrainement" } }) do
      if f._parent == e[1] then wname = e[2] end
    end
    if wname then
      REPORT[#REPORT + 1] = { win = wname .. " (ligne)", text = strip(f.text._text), width = f.text._w or 0, wrap = f.text._wrap, font = f.text._font or "GameFontHighlightSmall" }
      if f.right and f.right._text and f.right._text ~= "" then
        REPORT[#REPORT + 1] = { win = wname .. " (chiffres)", text = strip(f.right._text), width = f.right._w or 0, wrap = f.right._wrap, font = f.right._font or "GameFontHighlightSmall" }
      end
    end
  end
end

-- les boutons portent leur texte sur eux-memes
for _, f in ipairs(FRAMES) do
  if f._text and f._text ~= "" and f._w and f._w > 0 and f._parent then
    local wname
    for _, e in ipairs({ { RouteLiteFrame, "guide" }, { RouteLiteTracker, "suivi" }, { RouteLiteAvailFrame, "liste des quetes" },
      { RouteLiteZones, "zones" }, { RouteLiteDungeons, "donjons" }, { RouteLitePlaces, "lieux" },
      { RouteLiteTrain, "entrainement" }, { RouteLiteMenu, "menu" }, { RouteLiteArrow, "fleche" }, { RouteLiteConfirm, "question" }, { RouteLiteCalc, "calculatrice" }, { RouteLiteSkins, "skins" }, { RouteLiteFarm, "farm" }, { RouteLiteFarmBar, "barre farm" } }) do
      if f._parent == e[1] then wname = e[2] end
    end
    if wname then REPORT[#REPORT + 1] = { win = wname, text = strip(f._text), width = f._w - 8, wrap = false, font = "GameFontNormal", button = true } end
  end
end
""")
rows = []
n = lua("#REPORT")
for i in range(1, n + 1):
    r = lua("REPORT[%d]" % i)
    rows.append((r["win"], r["text"], r["width"] or 0, bool(r["wrap"]), r["font"], bool(r["button"]) if "button" in dict(r) else False))

bad = []
for win, text, width, wrap, font, is_btn in rows:
    if wrap or width <= 0:
        continue
    est = len(text) * PER_CHAR.get(font, 7.0)
    if est > width:
        bad.append((win, text, width, round(est)))

print("%d libelles examines dans les fenetres ouvertes" % len(rows))
if not bad:
    print("Aucun texte ne depasse sa place.")
else:
    print("\nTextes trop longs pour leur place :")
    for win, text, width, est in sorted(bad):
        print("  [%-17s] %-52s place %4d, il faut ~%d" % (win, repr(text)[:52], width, est))
sys.exit(1 if bad else 0)
