"""0.56.0: Hero Book campaign. A bookshelf of books, one hero carried from book to book (level, XP, gold, bag, flags),
a "Previously..." page with what the coast remembers, ready-made heroes, levels 4 and 5 (ability choice, Extra Attack,
Fireball, Uncanny Dodge, Sneak Attack 3d6, proficiency +3), Book II "Ashes of Aurenth", and the 0.55 save migrated."""
import re
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

def clean(s):
    return re.sub(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t", "", s or "")

run("""HB = RL.HB; RQ = {}
HB.rand = function(n) local v = table.remove(RQ, 1); return math.min(n, v or 1) end
function Q(...) RQ = { ... } end""")

print("=== the shelf of books ===")
ok("two books, in order: The Lantern Mine, then Ashes of Aurenth", lua("table.concat(HB.Books(), ',')") == "lantern,aurenth")
ok("   book II follows book I, levels 3-5, cap 5", lua("HB.Book('aurenth').after") == "lantern" and lua("HB.Book('aurenth').levels") == "3-5" and lua("HB.Book('aurenth').maxLevel") == 5)
ok("   book I still answers as RL.HB_STORY (cap 3)", lua("RL.HB_STORY == HB.Book('lantern') and RL.HB_STORY.maxLevel == 3") is True)

print("=== the 0.55 save is moved over ===")
run("""RouteLiteDB.herobook = { hero = { name = 'Old', cls = 'rogue', lvl = 2, xp = 400, ab = HB.BestSpread('rogue'), gold = 33,
  bag = { potion = 1 }, flags = { lamp = true }, hitDice = 2, seen = {}, page = 'fl1', camp = 'inn', maxhp = 34, hp = 30 },
  endings = { drowned = true, relit = true } }""")
ok("the one hero becomes the first of the heroes list, and plays", lua("HB.Hero().name") == "Old" and lua("#RouteLiteDB.herobook.heroes") == 1 and lua("RouteLiteDB.herobook.active") == 1)
ok("   it is in book I, on its page", lua("HB.Hero().book") == "lantern" and lua("HB.PageNumber(HB.Hero().page)") > 0)
ok("   book I's endings are kept under the book", lua("HB.Endings('lantern').drowned == true and HB.Endings('lantern').relit == true and HB.BookDB('lantern').done == true") is True)
ok("   the old keys are gone (no hero saved twice)", lua("RouteLiteDB.herobook.hero == nil and RouteLiteDB.herobook.endings == nil") is True)
ok("   Book I shows 2 of 6 endings, book II 0 of 6", lua("(function() local a, b = HB.EndingCount('lantern'); local c, d = HB.EndingCount('aurenth'); return a .. b .. c .. d end)()") == "2606")

print("=== heroes ===")
run("RouteLiteDB.herobook = nil; A = HB.NewHero('Ada', 'fighter'); B = HB.NewHero('Bo', 'wizard')")
ok("each new hero joins the list and plays", lua("#HB.Heroes()") == 2 and lua("HB.Hero() == B") is True)
ok("   pick another one", lua("HB.SetActive(1) == A and HB.Hero() == A") is True)
ok("Start over removes only the one playing", lua("(function() HB.StartOver(); return #HB.Heroes() .. ',' .. tostring(HB.Hero()) .. ',' .. HB.Heroes()[1].name end)()") == "1,nil,Bo")
run("for i = 1, 14 do HB.NewHero('H' .. i, 'rogue') end")
ok("the list keeps the 12 newest", lua("#HB.Heroes()") == 12 and lua("HB.Hero().name") == "H14")

print("=== levels 4 and 5 ===")
run("RouteLiteDB.herobook = nil; H = HB.NewHero('F', 'fighter')")
ok("XP for levels: 0, 300, 900, 2700, 6500", lua("table.concat(HB.XP_LEVEL, ',')") == "0,300,900,2700,6500")
run("HB.GainXP(H, 9000)")
ok("in book I a hero stops at level 3, XP kept", lua("H.lvl") == 3 and lua("H.xp") == 9000)
run("H.book = 'aurenth'; HB.GainXP(H, 0)")
ok("in book II the same XP counts: level 5", lua("H.lvl") == 5)
ok("   proficiency +3 at level 5", lua("HB.Prof(H)") == 3 and lua("HB.Prof({ lvl = 4 })") == 2)
ok("   level 4 asks for the ability choice", lua("H.asi") == 1)
opts = lua("(function() local o = {} for _, x in ipairs(HB.AsiOptions(H)) do o[#o + 1] = x.label end return table.concat(o, '|') end)()")
ok("   fighter: Str +2 / Str +1, Con +1 / Dex +2", opts == "Str +2|Str +1, Con +1|Dex +2", opts)
hp = lua("H.maxhp")
run("HB.ChooseAsi(H, 'split')")
ok("   Str +1, Con +1: Str 18, Con 16 and more health", lua("H.ab.str") == 18 and lua("H.ab.con") == 16 and lua("H.maxhp") > hp and lua("H.asi") is None)
ok("   no second pick", lua("HB.ChooseAsi(H, 'main')") is False)
ok("   a score stops at 20", lua("(function() local x = HB.NewHero('X', 'rogue'); x.book = 'aurenth'; x.ab.dex = 19; HB.GainXP(x, 2700); HB.ChooseAsi(x, 'main'); return x.ab.dex end)()") == 20)

print("=== level 5 features ===")
run("H = HB.NewHero('F', 'fighter'); H.book = 'aurenth'; HB.GainXP(H, 6500); HB.ChooseAsi(H, 'main'); HB.FightStart(H, { 'gargoyle' }, 'cf_inn'); Q(15, 4, 15, 4, 1, 1)")
run("HB.FightAct(H, 'attack')")
log = clean(lua("table.concat(H.fight.log, '\\n')"))
ok("Fighter: Extra Attack, two blows per Attack", log.count("You attack:") == 2, log)
ok("   the Attack tip says so", "Extra Attack" in lua("HB.FightActions(H)[1].tip"))
run("H = HB.NewHero('R', 'rogue'); H.book = 'aurenth'; HB.GainXP(H, 6500); HB.ChooseAsi(H, 'main')")
ok("Rogue: Sneak Attack 3d6", lua("HB.SneakDice(H)") == "3d6" and lua("HB.SneakDice({ lvl = 3 })") == "2d6" and lua("HB.SneakDice({ lvl = 2 })") == "1d6")
run("HB.FightStart(H, { 'gargoyle' }, 'cf_inn'); Q(1, 18, 6, 18, 6)")
run("HB.FightAct(H, 'attack')")
log = clean(lua("table.concat(H.fight.log, '\\n')"))
ok("Rogue: Uncanny Dodge halves the first hit of the round only (6+2=8 -> 4, then 8)", "You take 4. Uncanny Dodge: halved." in log and "You take 8." in log, log)
run("H = HB.NewHero('W', 'wizard'); H.book = 'aurenth'; HB.GainXP(H, 6500); HB.ChooseAsi(H, 'main')")
ok("Wizard level 5: 4 / 3 / 2 slots, Fire Bolt 2d10", lua("H.slots") == 4 and lua("H.slots2") == 3 and lua("H.slots3") == 2 and lua("HB.FireBoltDice(H)") == "2d10")
ok("   a long rest gives the same back", lua("(function() H.slots, H.slots2, H.slots3 = 0, 0, 0; HB.LongRest(H); return H.slots .. H.slots2 .. H.slots3 end)()") == "432")
ok("   spell save DC 8 + Int 4 + 3 = 15", lua("HB.SpellDC(H)") == 15)
run("HB.FightStart(H, { 'ashwolf', 'ashwolf' }, 'cf_inn'); Q(6,6,6,6,6,6,6,6, 20, 1)")
run("RES = HB.FightAct(H, 'fireball')")
log = clean(lua("table.concat((H.fight or H.lastFight).log, '\\n')"))
ok("Fireball: 8d6 = 48 on every foe, a save halves it", "8d6 = 48 fire" in log and "half: 24 damage" in log and "failed: 48 damage" in log, log)
ok("   both wolves burn, one slot used", lua("RES") == "won" and lua("H.slots3") == 1)
ok("   Fireball is in the moves from level 5 only", lua("(function() for _, a in ipairs(HB.FightActions({ cls = 'wizard', lvl = 4, ab = H.ab, bag = {}, slots = 1, slots2 = 1, fight = { foes = {} } })) do if a.key == 'fireball' then return true end end return false end)()") is False)

print("=== book II ===")
st = "HB.Book('aurenth')"
bad = lua("""(function() local o = {} local st = HB.Book('aurenth') local P = st.pages
 for id, p in pairs(P) do
   local texts = { p.text }; for _, a in ipairs(p.alt or {}) do texts[#texts + 1] = a[2] end
   for _, t in ipairs(texts) do if #t > 520 then o[#o + 1] = 'long ' .. id end; if t:find('[\\128-\\255]') then o[#o + 1] = 'ascii ' .. id end end
   for _, c in ipairs(p.choices or {}) do
   for _, k in ipairs({ 'go', 'ok', 'fail', 'win', 'flee' }) do local v = c[k]; if v and v:sub(1, 1) ~= '_' and not P[v] then o[#o + 1] = id .. '.' .. k end end
   if c.fight then for _, m in ipairs(c.fight) do if not HB.MONSTERS[m] then o[#o + 1] = 'monster ' .. m end end end
   if c.need and not HB.ITEMS[c.need] then o[#o + 1] = 'item ' .. c.need end
   for k in pairs(c.give or {}) do if not HB.ITEMS[k] then o[#o + 1] = 'item ' .. k end end
   if c.check and not (HB.AB_NAME[c.check[1]] and (not c.check.skill or HB.SKILL_NAME[c.check.skill])) then o[#o + 1] = 'check ' .. id end
 end end
 local seen, q = { [st.start] = true }, { st.start }
 while #q > 0 do local id = table.remove(q); for _, c in ipairs(P[id].choices or {}) do for _, k in ipairs({ 'go', 'ok', 'fail', 'win', 'flee' }) do local v = c[k]; if v and P[v] and not seen[v] then seen[v] = true; q[#q + 1] = v end end end end
 for id in pairs(P) do if not seen[id] then o[#o + 1] = 'unreached ' .. id end end
 return table.concat(o, ', ') end)()""")
ok("every choice leads somewhere, every page can be reached, ASCII, 520 letters at most", bad == "", bad)
n = lua("#" + st + ".order")
ok("   %d pages, 6 endings, two of them where the hero falls" % n, n >= 60 and lua("#" + st + ".endings") == 6 and lua("(function() local n = 0 for _, e in ipairs(" + st + ".endings) do if e.fatal then n = n + 1 end end return n end)()") == 2)
ends = lua("(function() local n = 0 for _, p in pairs(" + st + ".pages) do if p.ending then n = n + 1 end end return n end)()")
ok("   each ending has its page", ends == 6, ends)
ok("   four camps: the waystation, the watchtower, the scholars' camp, the chapel", lua("(function() local n = 0 for _, p in pairs(" + st + ".pages) do if p.camp then n = n + 1 end end return n end)()") == 4)
ok("   the 5 previously texts and the credits for its monsters", lua("(function() local n = 0 for _ in pairs(" + st + ".previously) do n = n + 1 end return n end)()") == 5)
ok("   its monsters are on the SRD core", all(lua("HB.MONSTERS.%s ~= nil" % k) for k in ["ashwolf", "thug", "zealot", "hound", "wisp", "mephit", "gargoyle", "sentinel", "shade", "calda", "warden", "warden_weak"]))

print("=== carrying a hero over ===")
run("RouteLiteDB.herobook = nil; H = HB.NewHero('Brenna', 'rogue'); H.flags.ash = true; H.flags.lamp = true; HB.GainXP(H, 1400); H.gold = 212; H.bag.key = 1; H.page = 'v_won'")
ok("a hero still in book I can't go on yet", lua("(function() local okc, why = HB.CanContinue(H, 'aurenth'); return tostring(okc) .. ':' .. why end)()") == "false:First finish The Lantern Mine.")
run("HB.Enter(H, 'end_relit')")
ok("an ending: the book is done, the log has a line", lua("HB.BookDB('lantern').done") is True and lua("H.log[1].ending") == "relit" and lua("H.log[1].lvl") == 3)
ok("   its choices: continue to book II, the shelf, a new hero", lua("(function() local o = {} for _, it in ipairs(HB.Choices(H)) do o[#o + 1] = it.ch.go end return table.concat(o, ',') end)()") == "_next,_shelf,_new")
ok("   Continue to book II answers 'next'", lua("HB.Choose(H, 1)") == "next")
ok("   now it may go on", lua("HB.CanContinue(H, 'aurenth')") is True)
ok("   the Lamplighters paid 50 gold at the ending", lua("H.gold") == 262)
run("H.hp = 3; HB.ContinueTo(H, 'aurenth')")
ok("in book II: level, XP, gold and bag kept", lua("H.book") == "aurenth" and lua("H.lvl") == 3 and lua("H.xp") == 1400 and lua("H.gold") == 262 and lua("H.bag.key") == 1)
ok("   health and hit dice back, first page", lua("H.hp == H.maxhp") is True and lua("H.hitDice") == 3 and lua("H.page") == "cf_road" and lua("H.camp") == "cf_inn")
ok("   the book remembers: past_relit, Lamplighters friends, Ostric's promise broken", lua("H.past.lantern") == "relit" and lua("H.flags.f_lamp") is True and lua("H.flags.f_ash_broke") is True and lua("H.flags.f_ash") is None)
ok("   the ending stays found for book I, not repeated in the log", lua("#H.log") == 1 and lua("H.ended") is None)
run("H.page = 'cf_ivo'")
ok("a page reads differently for a friend of the Lamplighters", "Marta wrote me" in lua("HB.PageText(H, HB.Page('cf_ivo'))"))
ok("   and offers the signal horn", lua("(function() for _, it in ipairs(HB.Choices(H)) do if it.ch.give and it.ch.give.horn then return true end end return false end)()") is True)
ok("   a fallen hero can't go on", lua("(function() local x = HB.NewHero('Z', 'wizard'); HB.Enter(x, 'end_drowned'); local okc, why = HB.CanContinue(x, 'aurenth'); return tostring(x.dead) .. tostring(okc) .. why end)()") == "truefalseZ fell in The Lantern Mine.")

print("=== a ready-made hero ===")
run("RouteLiteDB.herobook = nil; R = HB.ReadyHero('wizard', 'aurenth', 'Quick')")
ok("level 3 in book II, 60 gold, potions", lua("R.lvl") == 3 and lua("R.book") == "aurenth" and lua("R.gold") == 60 and lua("R.bag.potion") == 3)
ok("   as if book I ended with the Lamplighters", lua("R.past.lantern") == "relit" and lua("R.flags.f_lamp") is True and lua("R.ready") is True)
ok("   the campaign log says so", lua("R.log[1].ready") is True)

print("=== milestones ===")
run("R.page = 'moor_hounds'; HB.Enter(R, 'moor_camp')")
ok("the scholars' camp: at least level 4", lua("R.lvl") == 4 and lua("R.xp") == 2700 and lua("R.asi") == 1)
run("HB.ChooseAsi(R, 'main'); HB.Enter(R, 'crown1')")
ok("the engine crown: level 5 for the last fights", lua("R.lvl") == 5 and lua("R.slots3") == 2)

print("=== book II's endings ===")
run("R.flags.oath = true; R.page = 'cr_heart'")
ok("the secret ending needs the Warden's oath", lua("(function() for _, it in ipairs(HB.Choices(R)) do if it.ch.go == 'end_star' then return true end end return false end)()") is True)
run("HB.Enter(R, 'end_star')")
ok("an ending of book II is found and kept", lua("HB.Endings('aurenth').star") is True and lua("R.log[#R.log].book") == "aurenth")
ok("   no book III yet: no Continue choice", lua("(function() for _, it in ipairs(HB.Choices(R)) do if it.ch.go == '_next' then return true end end return false end)()") is False)

print("=== the window ===")
run("RouteLiteDB.herobook = nil; HB.rand = function(n) return math.random(n) end; if RouteLiteHeroBook then RouteLiteHeroBook:Hide() end; RL.HeroBookToggle(); V = HB.Views()")
ok("it opens on the bookshelf", lua("HB.View()") == "shelf")
ok("   two book rows with levels and endings", "I. The Lantern Mine" in clean(lua("V.shelf.rows[1].title:GetText()")) and "Levels 3-5" in clean(lua("V.shelf.rows[2].info:GetText()")) and lua("V.shelf.rows[3]:IsShown()") is False)
ok("   book II says how to get in", "ready-made" in clean(lua("V.shelf.rows[2].status:GetText()")))
ok("   the big button: New hero", clean(lua("V.shelf.go:GetText()")) == "New hero")
ok("   the titles use the book lettering, kept over skins", lua("V.shelf.rows[1].title._fpath") == "Fonts\\MORPHEUS.TTF" and lua("V.shelf.rows[1].title._rlOwnFont") is True)
ok("   the window wears the dark colours", lua("RouteLiteHeroBook._rlFillColor[1] < 0.06 and RouteLiteHeroBook._rlKeep == true") is True)
run("V.shelf.rows[1].open._s.OnClick(V.shelf.rows[1].open)")
ok("Open book I: its cover", lua("HB.View()") == "intro")
run("V.intro.shelf._s.OnClick(V.intro.shelf); V.shelf.rows[2].open._s.OnClick(V.shelf.rows[2].open)")
ok("Open book II with no hero: Previously, ready-made", lua("HB.View()") == "previously" and "ready-made" in clean(lua("V.previously.boxHead:GetText()")).lower())
ok("   the coast's memory has three lines", lua("V.previously.mem[3].who:IsShown()") is True and "Brass Hand" in clean(lua("V.previously.mem[3].who:GetText()")))
run("V.previously.cls.rogue._s.OnClick(V.previously.cls.rogue); V.previously.begin._s.OnClick(V.previously.begin)")
ok("   Begin: a level 3 rogue on book II's first page", lua("HB.View()") == "page" and lua("HB.Hero().cls") == "rogue" and lua("HB.Hero().lvl") == 3 and "Cinderford" in lua("V.page.text:GetText()"))
ok("   the title bar names the place", "North Road" in clean(lua("RouteLiteHeroBook.sub:GetText()")))
run("H = HB.Hero(); HB.Enter(H, 'moor_camp'); HB.Draw()")
ok("level 4: the ability choice opens by itself", lua("HB.View()") == "levelup" and lua("V.levelup.done:IsEnabled()") is False)
ok("   three ways, with what changes", clean(lua("V.levelup.opts[1].label:GetText()")) == "Dex +2" and clean(lua("V.levelup.opts[3].label:GetText()")) == "Wis +2" and "to" in clean(lua("V.levelup.opts[1].what:GetText()")))
run("V.levelup.opts[1]._s.OnClick(V.levelup.opts[1])")
ok("   picked, not yet final", lua("V.levelup.done:IsEnabled()") is True and lua("H.asi") == 1)
run("V.levelup.done._s.OnClick(V.levelup.done)")
ok("   Done: Dex +2, back to the story", lua("H.ab.dex") == 19 and lua("HB.View()") == "page")
run("RL.HeroBookToggle(); RL.HeroBookToggle()")
ok("closed and opened again: on the page", lua("HB.View()") == "page")
ok("the Menu hint names the book", "book II" in lua("RL.HeroBookHint()"))
run("HB.SetView('shelf')")
ok("the shelf: Continue book II, Heroes (1)", clean(lua("V.shelf.go:GetText()")) == "Continue book II" and clean(lua("V.shelf.heroes:GetText()")) == "Heroes (1)")
run("V.shelf.log._s.OnClick(V.shelf.log)")
body = clean(lua("V.log.body:GetText()"))
ok("Campaign log: book I by a ready-made hero, book II in progress", "The Lantern Relit" in body and "ready-made" in body and "on page" in body, body)
run("HB.NewHero('Ada', 'fighter'); HB.SetView('heroes')")
ok("Heroes: newest first, the one playing marked", "Ada" in clean(lua("V.heroes.rows[1].label:GetText()")) and clean(lua("V.heroes.rows[1].label:GetText()")).startswith(">"))
run("V.heroes.rows[2]._s.OnClick(V.heroes.rows[2])")
ok("   click another: it plays, back to the shelf", lua("HB.Hero().cls") == "rogue" and lua("HB.View()") == "shelf")
run("A = HB.SetActive(2); A.page = 'v_won'; HB.Enter(A, 'end_relit'); HB.SetView('page')")
ok("an ending page: the note says what carries over", "keeps level" in clean(lua("V.page.note:GetText()")) and "Ashes of Aurenth" in clean(lua("V.page.note:GetText()")))
run("V.page.choices[1]._s.OnClick(V.page.choices[1])")
ok("   Continue to book II: the Previously page for this hero", lua("HB.View()") == "previously" and "Ada carries over" in clean(lua("V.previously.boxHead:GetText()")))
ok("   it opens on what happened in book I", "lanterns you relit" in lua("V.previously.text:GetText()"))
ok("   and offers a ready-made hero instead", clean(lua("V.previously.swap:GetText()")) == "Use a ready-made hero" and lua("V.previously.swap:IsShown()") is True)
run("V.previously.begin._s.OnClick(V.previously.begin)")
ok("   Begin: Ada walks into book II", lua("HB.Hero().name") == "Ada" and lua("HB.Hero().book") == "aurenth" and lua("HB.View()") == "page")
run("SlashCmdList.ROUTELITE('book shelf')")
ok("/rlite book shelf opens the shelf", lua("HB.View()") == "shelf")
ok("What's new names the campaign", "Hero Book" in " ".join(lua("RL.WHATS_NEW").values()))
summary()
