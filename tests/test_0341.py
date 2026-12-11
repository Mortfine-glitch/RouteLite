"""0.34.1 : donnees mises a jour avec QuestieDB 1.1.12."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN")
L_ = "RL.OwnLib"
ok("les donnees viennent de QuestieDB 1.1.12 ou plus recent (0.43.4: 1.1.13)", "QuestieDB 1.1.1" in open(os.path.join(ADDON, "Data", "Quests.lua")).readline())
ok("nouvelle quete: You're Hired! (100360)", lua(L_ + ".Quest.name(100360)") == "You're Hired!")
ok("nouvelle quete: Field of Honor: Week 5", lua(L_ + ".Quest.name(96916)") == "Field of Honor: Week 5")
ok("XP ajoute pour une quete de plus (8114: niveau 60, 9950)", lua("RL.OwnLib.Support.Get('QuestXP').db[8114][2]") == 9950)
ok("nouveau PNJ: Zevrim Thornhoof", lua(L_ + ".Npc.name(11490)") == "Zevrim Thornhoof")
ok("nouvel objet: Loamy Soil", lua(L_ + ".Object.name(621767)") == "Loamy Soil")
ok("Helping Hands a maintenant des objectifs", lua("next(%s.Quest.objectives(94861)) ~= nil" % L_) == True)
for f, r, i, nxt in (("Horde", "Orc", 2, 2280), ("Alliance", "Human", 1, 2279)):
    run("function UnitFactionGroup() return '%s' end; function UnitRace() return '%s', '%s', %d end; RL.DataSideReset()" % (f, r, r, i))
    ok("%s: The Platinum Discs mene a la quete %d" % (f, nxt), lua(L_ + ".Quest.nextQuestInChain(2278)") == nxt)
ok("plus de 6110 quetes", lua("#%s.Quest.GetAllIds()" % L_) > 6110)
sys.exit(summary())
