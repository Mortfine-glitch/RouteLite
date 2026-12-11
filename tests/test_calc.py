"""0.27 : la calculatrice (fenetre et /rlite calc), avec une evaluation sure."""
from harness import *

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

def ev(expr):
    run("CALC_V, CALC_E = RL.CalcEval(%s)" % lua_str(expr))
    return lua("CALC_V"), lua("CALC_E")

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

print("=== LE CALCUL ===")
for expr, want in [("1+2*3", 7), ("(1+2)*3", 9), ("2^10", 1024), ("2^3^2", 512), ("-3+5", 2), ("17 % 5", 2),
                   ("7/2", 3.5), ("2*-3", -6), (" 12 * ( 3 + 4 ) ", 84), ("0.1+0.2", 0.30000000000000004), ("2^-1", 0.5)]:
    v, e = ev(expr)
    ok("%s = %s" % (expr.strip(), want), v is not None and abs(v - want) < 1e-9, "%s %s" % (v, e or ""))

print()
print("=== LES ERREURS ===")
for expr, msg in [("1/0", "Division by zero"), ("5 % 0", "Division by zero"), ("(1+2", "A ) is missing"),
                  ("1+2)", "A ( is missing"), ("", "Nothing to compute"), ("1+", "A number is missing"),
                  ("1..2", "Unexpected ."), ("9^9^9", "Result too large")]:
    v, e = ev(expr)
    ok("'%s' : %s" % (expr, msg), v is None and e == msg, "%s / %s" % (v, e))

print()
print("=== JAMAIS DE CODE ===")
for expr in ["os.exit()", "print(1)", "1;os.exit()", "x=1", "a", "1e5", "'1'+1", "[[1]]", "0x10", "#t", "1..2 .. os"]:
    v, e = ev(expr)
    ok("refuse : %s" % expr, v is None and e is not None, e)
src = open(os.path.join(ADDON, "Calc.lua")).read()
ok("le module n'appelle ni loadstring, ni load, ni RunScript",
   "loadstring" not in src and "RunScript" not in src and "load(" not in src.replace("Load(", ""))
v, e = ev("1" * 201)
ok("une ligne trop longue est refusee", v is None and e == "Too long", e)
ok("un resultat entier s'affiche sans decimales", lua("RL.CalcFormat(84)") == "84")
ok("   un tiers s'affiche sur 10 chiffres", lua("RL.CalcFormat(1/3)") == "0.3333333333", lua("RL.CalcFormat(1/3)"))

print()
print("=== /rlite calc ===")
run("PRINTED = {}; SlashCmdList.ROUTELITE('calc 12*(3+4)')")
ok("/rlite calc 12*(3+4) repond dans le chat", "12*(3+4) = 84" in clean(lua("PRINTED[#PRINTED]")), clean(lua("PRINTED[#PRINTED]")))
run("SlashCmdList.ROUTELITE('calc 1/0')")
ok("   et dit l'erreur en clair", "Division by zero" in clean(lua("PRINTED[#PRINTED]")), clean(lua("PRINTED[#PRINTED]")))
run("SlashCmdList.ROUTELITE('calc')")
ok("/rlite calc seul ouvre la fenetre", lua("RouteLiteCalc ~= nil and RouteLiteCalc:IsShown()") == True)

print()
print("=== LA FENETRE ===")
def press(k):
    run("RouteLiteCalc.keys[%s]._s.OnClick(RouteLiteCalc.keys[%s])" % (lua_str(k), lua_str(k)))
def line():
    return lua("RouteLiteCalc.edit:GetText()")
def disp():
    return clean(lua("RouteLiteCalc.result._text"))
for k in ["C", "1", "2", "*"]:
    press(k)
run("RouteLiteCalc.edit:SetText(RouteLiteCalc.edit:GetText() .. '(3+4)')")
ok("les boutons ecrivent dans la ligne (et on y tape les parentheses)", line() == "12*(3+4)", line())
press("=")
ok("= donne le resultat, en grand", disp() == "84" and lua("RouteLiteCalc.result._font") == "GameFontHighlightLarge", disp())
ok("   qui reste sur la ligne pour continuer", line() == "84")
run("RouteLiteCalc.histBtn._s.OnClick(RouteLiteCalc.histBtn)")
ok("   et passe dans l'historique (bouton History)", clean(lua("RouteLiteCalc.hist[1]._text")) == "12*(3+4) = 84" and lua("RouteLiteCalc.hist[1]:IsShown()") == True, clean(lua("RouteLiteCalc.hist[1]._text")))
h_hist = lua("RouteLiteCalc._h")
run("RouteLiteCalc.histBtn._s.OnClick(RouteLiteCalc.histBtn)")
ok("   History encore une fois le cache et la fenetre raccourcit", lua("RouteLiteCalc.hist[1]:IsShown()") == False and lua("RouteLiteCalc._h") < h_hist)
press("/"); press("0"); press("=")
ok("une division par zero s'affiche en rouge, sans erreur Lua", "Division by zero" in disp() and "ff6060" in lua("RouteLiteCalc.result._text"))
ok("   en petit, pour tenir dans l'affichage", lua("RouteLiteCalc.result._font") == "GameFontHighlightSmall")
press("Del")
ok("Del efface le dernier caractere", line() == "84/", line())
press("C")
ok("C vide la ligne", line() == "" and disp() == "0")
run("RouteLiteCalc.edit:SetText('2^8'); RouteLiteCalc.edit._s.OnEnterPressed(RouteLiteCalc.edit)")
ok("Entree calcule aussi", disp() == "256")

print()
print("=== 0.31.3 : LES TOUCHES D'UNE CALCULATRICE DE BUREAU ===")
labels = lua("(function() local t = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteCalc and f._kind == 'Button' and f._text then t[#t + 1] = f._text end end return table.concat(t, ' ') end)()")
for k in ["MC", "MR", "M+", "M-", "MS", "%", "CE", "C", "Del", "1/x", "sqrt", "+/-", "=", "0", "9", "."]:
    ok("   la touche %s est la" % k, lua("RouteLiteCalc.keys[%s] ~= nil" % lua_str(k)) == True)
ok("les signes / et * s'affichent comme sur une calculatrice", lua("RouteLiteCalc.keys['/']._text == '\\195\\183' and RouteLiteCalc.keys['*']._text == '\\195\\151'") == True)
run("RouteLiteCalc.edit:SetText('')")
for k in ["9"]:
    press(k)
press("x2")
ok("x2 : 9 au carre = 81", line() == "81" and disp() == "81", line())
press("sqrt")
ok("sqrt : racine de 81 = 9", line() == "9", line())
press("1/x")
ok("1/x : 1/9", line().startswith("0.111"), line())
run("RouteLiteCalc.edit:SetText('4')"); press("+/-")
ok("+/- : 4 devient -4", line() == "-4", line())
press("sqrt")
ok("   pas de racine d'un negatif : message en clair", "negative" in disp(), disp())
run("RouteLiteCalc.edit:SetText('200+5')"); press("%")
ok("% : le nombre tape devient un pourcentage (200+5% -> 200+0.05)", line() == "200+0.05", line())
run("RouteLiteCalc.edit:SetText('12+345')"); press("CE")
ok("CE efface le nombre en cours, garde le reste", line() == "12+", line())
run("RouteLiteCalc.edit:SetText('20')"); press("MS")
ok("MS garde 20 en memoire, un M l'indique", "M 20" in clean(lua("RouteLiteCalc.mark._text")), clean(lua("RouteLiteCalc.mark._text")))
run("RouteLiteCalc.edit:SetText('5')"); press("M+")
ok("M+ ajoute : 25", "M 25" in clean(lua("RouteLiteCalc.mark._text")))
run("RouteLiteCalc.edit:SetText('2')"); press("M-")
ok("M- retire : 23", "M 23" in clean(lua("RouteLiteCalc.mark._text")))
run("RouteLiteCalc.edit:SetText('100-')"); press("MR")
ok("MR recopie la memoire sur la ligne", line() == "100-23", line())
press("MC")
ok("MC l'oublie", clean(lua("RouteLiteCalc.mark._text")) == "")
run("RouteLiteCalc.edit:SetText('7*6'); RouteLiteCalc.edit._s.OnTextChanged(RouteLiteCalc.edit, true)")
ok("en tapant, le resultat s'affiche deja", disp() == "42", disp())
ok("la fenetre est plus large et ses touches plus grandes", lua("RouteLiteCalc._w") >= 260 and lua("RouteLiteCalc.keys['7']._h") == 28)

print()
print("=== COMME LES AUTRES FENETRES ===")
a = lua("(function() local p = RouteLiteCalc._pt; return p and (tostring(p[1]) .. ' contre ' .. tostring(p[3])) end)()")
ok("elle s'ouvre a gauche du guide", a == "TOPRIGHT contre TOPLEFT", a)
ok("   elle a son x", lua("RouteLiteCalc.closeX ~= nil") == True)
run("RouteLiteCalc.closeX._s.OnClick(RouteLiteCalc.closeX)")
ok("   qui la ferme", lua("RouteLiteCalc:IsShown()") == False)
run("RL.CalcToggle(); RouteLiteCalc._pt = { 'CENTER', UIParent, 'CENTER', -200, 50 }; RouteLiteCalc._s.OnDragStop(RouteLiteCalc)")
ok("   elle se deplace et retient sa place", lua("RouteLiteDB.winPos.calc[1]") == "CENTER" and lua("RouteLiteDB.winPos.calc[3]") == -200)
run("RouteLiteCalc:Hide(); RL.CalcToggle()")
ok("   rouverte, elle revient a cet endroit", lua("RouteLiteCalc._pt[4]") == -200)
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
run("CALCBTN = nil; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteMenu and f._text == 'Calculator' then CALCBTN = f end end")
ok("le Menu a une entree Calculator", lua("CALCBTN ~= nil") == True)
run("RouteLiteCalc:Hide(); CALCBTN._s.OnClick(CALCBTN)")
ok("   qui ouvre la calculatrice et ferme le Menu", lua("RouteLiteCalc:IsShown()") == True and lua("RouteLiteMenu:IsShown()") == False)
ok("   elle figure dans les fenetres ouvertes", "calc" in str(lua("table.concat(RL.PanelsOpenList(), ',')")))

sys.exit(summary())
