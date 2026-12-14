from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady()")
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end")
def open_menu(): run("if not RouteLiteMenu or not RouteLiteMenu:IsShown() then MENUBTN._s.OnClick(MENUBTN) end")
def btn(label):
    run("BTN = nil; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteMenu and f._text and f._text:find(%r, 1, true) then BTN = f end end" % label)
    return lua("BTN ~= nil")
def click(label):
    assert btn(label), label
    run("BTN._s.OnClick(BTN)")

open_menu()
print("=== 1. LE MENU SE FERME QUAND IL OUVRE UNE FENETRE ===")
for label, frame in [("Dungeons", "RouteLiteDungeons"), ("Places of interest", "RouteLitePlaces"),
                     ("Choose a zone", "RouteLiteZones"), ("What to train", "RouteLiteTrain"),
                     ("Quests to do here", "RouteLiteAvailFrame")]:
    open_menu()
    click(label)
    ok("'%s' ouvre sa fenetre et le menu s'efface" % label,
       lua("%s:IsShown()" % frame) == True and lua("RouteLiteMenu:IsShown()") == False,
       "fenetre=%s menu=%s" % (lua("%s:IsShown()" % frame), lua("RouteLiteMenu:IsShown()")))
open_menu()
click("Dungeons")
ok("   rouvrir le menu et recliquer ne referme pas la fenetre deja ouverte", lua("RouteLiteDungeons:IsShown()") == True)

print()
print("=== 2. LES REGLAGES GARDENT LE MENU OUVERT ===")
open_menu()
before = lua("RL.ArrowIsOn()")
click("Direction arrow")
ok("basculer un reglage change l'etat sans fermer le menu",
   lua("RL.ArrowIsOn()") != before and lua("RouteLiteMenu:IsShown()") == True)
ok("   et le libelle du bouton suit l'etat", ("on" if lua("RL.ArrowIsOn()") else "off") in lua("BTN._text"), lua("BTN._text"))

print()
print("=== 3. LE MENU EST RANGE PAR GROUPES ===")
heads = lua("(function() local o = {} for _, f in ipairs(FRAMES) do end local t = {} for _, c in ipairs(RouteLiteMenu._children or {}) do if c._text and c._text ~= '' then t[#t+1] = c._text end end return table.concat(t, ' | ') end)()")
for h in ["Leveling", "Gold and professions", "Extras", "Show or hide", "How it guides you", "Start routes", "Other"]:
    ok("groupe '%s'" % h, h.lower() in heads.lower(), heads[:120])

print()
print("=== 4. AUCUN LIBELLE NE DEBORDE DE SON BOUTON ===")
run("""
LONG = ''
for _, f in ipairs(FRAMES) do
  if f._parent == RouteLiteMenu and f._text and f._w then
    if #f._text * 7 > f._w - 8 then LONG = LONG .. f._text .. ' (' .. f._w .. ') | ' end
  end
end
""")
ok("tous les textes tiennent dans la largeur du bouton (232)", lua("LONG") == "", lua("LONG"))
run("CAPPED = 0; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteMenu and f._fsobj and f._fsobj._w == 222 then CAPPED = CAPPED + 1 end end")
ok("   et chaque libelle est en plus bride a la largeur du bouton", lua("CAPPED") > 10, "%s boutons" % lua("CAPPED"))

print()
print("=== 5. LES BOUTONS DE LA LISTE DISENT L'ETAT, PAS UN ORDRE ===")
run("RL.AvailSetShown(true); RL.AvailRefresh()")
def avail_labels():
    run("LBL = ''; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteAvailFrame and f._text then LBL = LBL .. f._text .. '|' end end")
    return lua("LBL")
l = avail_labels()
ok("'Area: close by' se lit comme l'etat courant, pas comme une action", "Area: close by" in l, l)
ok("'Soon: hidden' pareil", "Soon: hidden" in l, l)
run("RL.AvailCommand('scope zone'); RL.AvailRefresh()")
ok("   apres le clic l'etiquette devient 'Area: whole zone'", "Area: whole zone" in avail_labels())
run("RL.AvailCommand('soon'); RL.AvailRefresh()")
ok("   et 'Soon: shown'", "Soon: shown" in avail_labels())
run("RL.AvailCommand('scope sub'); RL.AvailRefresh()")
t = clean(lua("RouteLiteAvailFrame.title._text"))
ok("le titre tient dans la place laissee par les onglets", len(t) <= 30, repr(t))

import sys
sys.exit(summary())
