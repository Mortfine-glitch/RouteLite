-- Hero Book, book 2: Ashes of Aurenth (0.56). RouteLite's own story, set on the Ember Coast (RouteLite's own setting).
-- Levels 3 to 5. The hero of book 1 walks in with level, gold, bag and flags; remember() turns book 1's ending and
-- deals into this book's flags (what the coast remembers). Page and choice fields as in HeroStory.lua, plus:
-- alt = { { flag, text } } (the page reads differently after an earlier choice), on.milestone = the level the hero
-- reaches here whatever the road.
local _, RL = ...
local HB = RL.HB

HB.ITEMS.horn = { name = "Lamplighters' signal horn", short = "Horn", text = "One blast calls the Lamplighters to you.", color = "0070dd" }
HB.ITEMS.mask = { name = "Ashcloth mask", short = "Mask", text = "Wet cloth and charcoal: breathe in an ash storm.", color = "1eff00" }
HB.ITEMS.shard = { name = "Sunglass shard", short = "Shard", text = "Warm, and brighter near the spire's heart.", color = "a335ee" }
HB.ITEMS.token = { name = "Brass Hand token", short = "Token", text = "A brass coin with a hand on it: Wren's lift.", color = "1eff00" }
HB.ITEMS.sigil = { name = "Circle sigil", short = "Sigil", text = "A grey ash-glass disc. Zealots let its bearer pass.", color = "1eff00" }

local P = {}
local ORDER = {}
local function page(id, t) P[id] = t; ORDER[#ORDER + 1] = id end

-- ===== Chapter 1: Cinderford =====
page("cf_road", { ch = 1, place = "the North Road",
  text = "Winter came early this year. North of Hollowmere the road climbs onto the Ashfall Moor, and the snow that falls on it is grey and warm.\n\nAhead, Cinderford huddles behind a wooden wall, the last town before the moor. Past it, far off, a broken needle of white stone leans against the sky, lit from inside like a lantern: the spire of Halcyra, a sky-city of Old Aurenth that fell before anyone's grandmother was born.",
  choices = {
    { t = "Go to the Lamplighters' waystation", go = "cf_inn" },
    { t = "Follow the crowd to the square", go = "cf_square" },
  } })
page("cf_inn", { ch = 1, place = "the Last Lantern", camp = true,
  text = "The Last Lantern is a Lamplighters' waystation: a long hall, a great hearth, maps on every wall. A grey-bearded sergeant argues over one of them. By the fire a familiar halfling sits on a familiar fish barrel. In the corner a woman in a dark hood watches the door and pretends not to.\n\nAsh hisses in the chimney.",
  choices = {
    { t = "Talk to the sergeant", go = "cf_ivo" },
    { t = "Talk to the halfling on the barrel", go = "cf_tibb" },
    { t = "Join the woman in the hood", go = "cf_wren" },
    { t = "Sleep here (long rest)", rest = "long", go = "cf_inn" },
    { t = "Go out to the square", go = "cf_square" },
    { t = "Head for the north gate and the moor", go = "cf_gate" },
  } })
page("cf_ivo", { ch = 1, place = "the Last Lantern",
  text = "\"Ivo Brandt, Lamplighters.\" He taps the map. \"Six towers on the moor road. All dark since the spire lit. I sent a patrol of five to see why. None came back.\"\n\nHe looks at you properly. \"Find my people, and find out what's burning in that spire. Eighty gold, and the guild's thanks.\"",
  alt = { { "f_lamp", "Ivo Brandt grins through his beard. \"Hollowmere's lantern-lighter! Marta wrote me about you.\"\n\nHe taps the map. \"Six towers on the moor road, all dark since the spire lit. I sent a patrol of five to see why. None came back. Find my people and find out what's burning up there. Eighty gold, and take this.\" He holds out a battered brass horn." } },
  choices = {
    { t = "Take the signal horn", onlyIf = "f_lamp", hideIf = "got_horn", give = { horn = 1 }, set = "got_horn", say = "Ivo's signal horn is yours.", go = "cf_ivo" },
    { t = "Take the job", set = "job_lamp", hideIf = "job_lamp", go = "cf_inn" },
    { t = "Ask what the spire was", check = { "int", skill = "history", diff = "medium" }, ok = "cf_ivo_ok", fail = "cf_ivo_fail", hideIf = "asked_ivo" },
    { t = "Back to the hall", go = "cf_inn" },
  } })
page("cf_ivo_ok", { ch = 1, place = "the Last Lantern",
  text = "You remember the old songs. Halcyra flew on a sunglass engine, a whole sun in a brass cage, and a guardian of brass and glass kept the engine from burning too hot. When the empire fell, the city fell with it.\n\n\"Then something has lit that engine again,\" Ivo says slowly, \"and it's drinking the warmth out of my moor.\"",
  on = { flag = { "lore", "asked_ivo" }, xp = 100 },
  choices = {
    { t = "Take the job", set = "job_lamp", hideIf = "job_lamp", go = "cf_inn" },
    { t = "Back to the hall", go = "cf_inn" },
  } })
page("cf_ivo_fail", { ch = 1, place = "the Last Lantern",
  text = "\"An old ruin that should have stayed dark,\" Ivo says. \"That's all anyone here knows. Ask the scholars, if you can stand them.\"",
  on = { flag = "asked_ivo" },
  choices = {
    { t = "Take the job", set = "job_lamp", hideIf = "job_lamp", go = "cf_inn" },
    { t = "Back to the hall", go = "cf_inn" },
  } })
page("cf_tibb", { ch = 1, place = "the Last Lantern",
  text = "\"Look who it is!\" Tibb pats the barrel. \"Moved north with the trade, didn't I. Ash is bad for fish and good for business.\"\n\nOn the lid: healing potions, cloth masks, little flasks of lamp oil.",
  choices = {
    { t = "Buy a Potion of Healing", cost = 12, give = { potion = 1 }, say = "Tibb wraps the potion in ashcloth.", go = "cf_tibb" },
    { t = "Buy an ashcloth mask", cost = 8, give = { mask = 1 }, hideIf = "got_mask", set = "got_mask", say = "\"Wet it before the storm, not during.\"", go = "cf_tibb" },
    { t = "Buy a flask of lamp oil", cost = 6, give = { oil = 1 }, say = "\"Burns lovely. Don't drink it.\"", go = "cf_tibb" },
    { t = "Back to the hall", go = "cf_inn" },
  } })
page("cf_wren", { ch = 1, place = "the Last Lantern",
  text = "\"Sit.\" A brass coin walks across her knuckles. \"Wren. I work for people with a hand stamped on their coins. Somewhere up that spire is an engine worth more than Cinderford. Bring me its core and you get two hundred gold. I'll even get you inside: we've rigged the old cargo lift.\"",
  alt = { { "f_brass", "\"Dace said you'd come north.\" A brass coin walks across her knuckles. \"Wren. The Hand pays its partners. There's an engine up that spire worth more than this town; bring me its core and you get two hundred gold. And this is yours already.\" She slides the coin across: a token for the cargo lift they have rigged." },
          { "f_brass_broke", "\"You.\" The coin stops on her knuckles. \"Wren. Dace lost a fortune in Hollowmere because of you.\" Still, she does not leave. \"There's an engine up that spire. Bring me its core and we're square, with two hundred gold on top. The cargo lift token costs you fifty. Call it interest.\"" } },
  choices = {
    { t = "Take the token, partner", onlyIf = "f_brass", hideIf = "got_token", give = { token = 1 }, set = "got_token", say = "The token is cold and heavy.", go = "cf_wren" },
    { t = "Pay for the lift token", onlyIf = "f_brass_broke", hideIf = "got_token", cost = 50, give = { token = 1 }, set = "got_token", say = "Wren pockets your gold without a word.", go = "cf_wren" },
    { t = "Take the deal: the core for gold", set = "brass2", hideIf = "brass2", go = "cf_wren_deal" },
    { t = "Ask how they rigged the lift", check = { "cha", skill = "persuasion", diff = "medium" }, ok = "cf_wren_ok", fail = "cf_wren_fail", hideIf = "asked_wren" },
    { t = "Back to the hall", go = "cf_inn" },
  } })
page("cf_wren_deal", { ch = 1, place = "the Last Lantern",
  text = "\"Good.\" She stands. \"We camp at the spire's east foot. The core is the bright thing in the middle of the brass rings. Don't let the scholars talk you out of it, and don't let the big guardian step on you.\"\n\nShe leaves a brass coin on the table: the lift token.",
  on = { give = { token = 1 }, flag = "got_token" },
  choices = { { t = "Back to the hall", go = "cf_inn" } } })
page("cf_wren_ok", { ch = 1, place = "the Last Lantern",
  text = "Wren likes the question. \"Chains from the old cargo dock to the gallery near the top. Pull the third lever, never the first. Without a token my people will cut the chain on you, so get one.\"\n\nYou now know the lift is there, and how it works.",
  on = { flag = { "lift", "asked_wren" }, xp = 100 },
  choices = { { t = "Back to her table", go = "cf_wren" } } })
page("cf_wren_fail", { ch = 1, place = "the Last Lantern",
  text = "\"Carefully,\" Wren says, and that is all.",
  on = { flag = "asked_wren" },
  choices = { { t = "Back to her table", go = "cf_wren" } } })
page("cf_square", { ch = 1, place = "Cinderford",
  text = "In the square a man in grey robes stands on the well, arms wide. \"The sky returns! Halcyra wakes, and the worthy will rise with her!\"\n\nThe crowd is cold, hungry and frightened. Somebody picks up a stone. Then somebody else does.",
  choices = {
    { t = "Listen to the preacher", go = "cf_preach" },
    { t = "Calm the crowd", check = { "cha", skill = "persuasion", diff = "medium" }, ok = "cf_calm", fail = "cf_riot", hideIf = "square_done" },
    { t = "Back to the waystation", go = "cf_inn" },
  } })
page("cf_preach", { ch = 1, place = "Cinderford",
  text = "\"Magister Calda Veyne has lit Halcyra's heart,\" he cries. \"The city will rise again, and the coast will look up to it!\" A stone hits the well beside him.\n\nHe is not a fighter. He is a frightened clerk who believes every word.",
  alt = { { "f_ash", "\"Magister Calda Veyne has lit Halcyra's heart,\" he cries, then sees you and stops. \"You. Ostric's friend from Hollowmere.\" He drops his voice. \"Ostric is camped at the spire's foot. He is afraid of what the Magister has done. Go to him.\"\n\nA stone hits the well beside him." } },
  on = { flag = "heard_calda" },
  choices = {
    { t = "Calm the crowd", check = { "cha", skill = "persuasion", diff = "medium" }, ok = "cf_calm", fail = "cf_riot", hideIf = "square_done" },
    { t = "Back to the waystation", go = "cf_inn" },
  } })
page("cf_calm", { ch = 1, place = "Cinderford",
  text = "You stand between the stones and the well and talk: about the cold, about the towers, about what a dead preacher would fix. One by one the stones go down.\n\nThe preacher presses a disc of grey glass into your hand. \"The Circle's sigil. Our people will let you pass. Thank you.\"",
  on = { flag = "square_done", give = { sigil = 1 }, xp = 150 },
  choices = { { t = "Back to the waystation", go = "cf_inn" } } })
page("cf_riot", { ch = 1, place = "Cinderford",
  text = "Nobody hears you. The stones fly, the preacher runs, and the crowd turns, looking for someone else to blame.\n\nThen the north gate bell rings, wild and fast. Wolves. Grey with ash and mad with cold, three of them come down the street, and the crowd scatters.",
  on = { flag = "square_done" },
  choices = { { t = "Fight the wolves", fight = { "ashwolf", "ashwolf" }, win = "cf_wolves_won" } } })
page("cf_gate", { ch = 1, place = "the north gate",
  text = "At the north gate the guards are pale. \"Wolves,\" one says. \"Ash-mad. They've been at the gate all night.\" Beyond the bars two grey shapes pace in the falling ash, eyes like coals.",
  alt = { { "wolves_done", "The guards wave you through. The moor road runs north into the grey, toward the leaning spire." } },
  choices = {
    { t = "Go out and fight them", fight = { "ashwolf", "ashwolf" }, win = "cf_wolves_won", hideIf = "wolves_done" },
    { t = "Throw burning oil at them", need = "oil", take = { oil = 1 }, go = "cf_wolves_fire", hideIf = "wolves_done" },
    { t = "Slip past along the wall", check = { "dex", skill = "stealth", diff = "medium" }, ok = "moor1", fail = "cf_wolves_seen", hideIf = "wolves_done" },
    { t = "Walk out onto the moor", onlyIf = "wolves_done", go = "moor1" },
    { t = "Back into town", go = "cf_inn" },
  } })
page("cf_wolves_fire", { ch = 1, place = "the north gate",
  text = "The flask bursts in a sheet of flame. The wolves yelp and bolt into the grey, and the guards cheer as if you had won a war.",
  on = { flag = "wolves_done", xp = 100 },
  choices = { { t = "Walk out onto the moor", go = "moor1" } } })
page("cf_wolves_seen", { ch = 1, place = "the north gate",
  text = "A loose stone turns under your boot. Two heads come up at once.",
  choices = { { t = "Fight", fight = { "ashwolf", "ashwolf" }, win = "cf_wolves_won" } } })
page("cf_wolves_won", { ch = 1, place = "the north gate",
  text = "The last wolf falls in the ash. The guards come out slowly, spears down, and one of them presses a few coins on you. \"For the town,\" he says. \"Go careful on the moor.\"",
  on = { flag = "wolves_done", gold = 15 },
  choices = {
    { t = "Walk out onto the moor", go = "moor1" },
    { t = "Back into town", go = "cf_inn" },
  } })

-- ===== Chapter 2: The Ashfall Moor =====
page("moor1", { ch = 2, place = "the Ashfall Moor",
  text = "The moor is grey to every edge of the world. Ash lies ankle-deep and warm, and nothing grows. The old Lamplighter road winds away to the east past a dark watchtower. Straight ahead, the spire leans over everything.\n\nThe wind is rising. In the north the sky has a brown, heavy look.",
  choices = {
    { t = "Follow the road to the watchtower", go = "moor_tower" },
    { t = "Cut straight across the moor", check = { "wis", skill = "survival", diff = "medium" }, ok = "moor_short", fail = "moor_storm" },
  } })
page("moor_short", { ch = 2, place = "the Ashfall Moor",
  text = "You read the wind and keep to the high ground, and when the storm comes in you are already in the lee of a great curved wreck, half buried in the ash.",
  on = { xp = 100 },
  choices = { { t = "Look at the wreck", go = "moor_barge" } } })
page("moor_storm", { ch = 2, place = "the Ashfall Moor",
  text = "The storm hits like a wall. Ash in your eyes, ash in your mouth, hot and choking. You stagger on blind until your hand finds metal: the curved side of a great wreck.",
  choices = {
    { t = "Breathe through the storm", check = { "con", diff = "medium", advIf = "mask" }, ok = "moor_barge", fail = "moor_choke" },
  } })
page("moor_choke", { ch = 2, place = "the Ashfall Moor",
  text = "You cough until you see stars. When the storm passes you are on your knees in the lee of the wreck, sore inside and out.",
  on = { hurt = "2d8" },
  choices = { { t = "Get up and look at the wreck", go = "moor_barge" } } })
page("moor_tower", { ch = 2, place = "the dark watchtower",
  text = "The watchtower stands alone, its great lamp dark. Around the top drift three pale flames, cold as winter. They turn toward you, slowly, curious.\n\nThe door at the foot hangs open. Inside, someone groans.",
  choices = {
    { t = "Fight the cold flames", fight = { "wisp" }, win = "moor_tower_in", flee = "moor1" },
    { t = "Climb up and relight the lamp", need = "oil", take = { oil = 1 }, go = "moor_tower_lit" },
    { t = "Slip inside unseen", check = { "dex", skill = "stealth", diff = "hard" }, ok = "moor_tower_in", fail = "moor_tower_seen" },
  } })
page("moor_tower_seen", { ch = 2, place = "the dark watchtower",
  text = "The flames swoop down, humming. The air goes cold enough to burn.",
  choices = { { t = "Fight", fight = { "wisp" }, win = "moor_tower_in" } } })
page("moor_tower_lit", { ch = 2, place = "the dark watchtower",
  text = "You race up the stair with the flask, the flames circling. The wick takes, the great lens swings, and a beam of honest yellow light sweeps the moor. The cold flames shriek and scatter.\n\nOn the lamp's hook hangs the tower's signal horn.",
  on = { flag = "tower_lit", give = { horn = 1 }, xp = 300 },
  choices = { { t = "Go down to whoever is inside", go = "moor_tower_in" } } })
page("moor_tower_in", { who = "lamplighter", ch = 2, place = "the watchtower", camp = true,
  text = "A young woman in a Lamplighter's coat lies by the cold hearth, one leg bound. \"Corporal Ansa Reed,\" she whispers. \"The patrol... brass men came out of the spire. Took the others inside, alive. I ran.\" She looks ashamed. \"There's a camp of scholars at the spire's foot. Not all of them are mad.\"",
  choices = {
    { t = "Give her a potion and send her home", need = "potion", take = { potion = 1 }, set = "ansa_saved", go = "moor_ansa" },
    { t = "Promise to find the others, and go", go = "moor_barge" },
    { t = "Rest by the hearth (long rest)", rest = "long", go = "moor_tower_in" },
  } })
page("moor_ansa", { who = "lamplighter", ch = 2, place = "the dark watchtower",
  text = "The colour comes back to her face. She stands, tests the leg, and grips your arm. \"I'll get to Cinderford and tell Ivo. If you need us up there, make some noise. We'll come.\"",
  on = { xp = 150 },
  choices = { { t = "Go on toward the spire", go = "moor_barge" } } })
page("moor_barge", { ch = 2, place = "the sky-barge wreck",
  text = "The wreck is a sky-barge of Old Aurenth, a brass and white-wood boat as long as a street, broken in two. Its ribs stick out of the ash like a whale's. Something glints deep in the hold. Something else moves there too: small, hunched shapes with ember eyes, chattering.",
  choices = {
    { t = "Search the hold quietly", check = { "int", skill = "investigation", diff = "medium" }, ok = "barge_loot", fail = "barge_nest" },
    { t = "Clear out the creatures", fight = { "mephit", "mephit" }, win = "barge_loot" },
    { t = "Leave it and push on", go = "moor_hounds" },
  } })
page("barge_nest", { ch = 2, place = "the sky-barge wreck",
  text = "You put your hand right into their nest. Two little ash-imps boil out, screeching, claws glowing.",
  choices = { { t = "Fight", fight = { "mephit", "mephit" }, win = "barge_loot" } } })
page("barge_loot", { ch = 2, place = "the sky-barge wreck",
  text = "In the captain's cabin, under a skeleton still wearing its brass buttons, you find a purse of old coins, a sealed healing draught, and a shard of sunglass the size of your thumb. It is warm. When you turn toward the spire, it glows a little brighter.",
  on = { gold = 30, give = { potion = 1, shard = 1 }, xp = 100 },
  choices = { { t = "Push on toward the spire", go = "moor_hounds" } } })
page("moor_hounds", { ch = 2, place = "the Ashfall Moor",
  text = "Half a mile from the spire, something howls. A great dog of ash and coals lopes over the rise, sniffing, smoke trailing from its jaws. It is hunting, and the wind is carrying your scent.",
  choices = {
    { t = "Stand and fight", fight = { "hound" }, win = "moor_hounds_won" },
    { t = "Lie flat in the ash", check = { "dex", skill = "stealth", diff = "medium" }, ok = "moor_camp", fail = "moor_hounds_seen" },
  } })
page("moor_hounds_seen", { ch = 2, place = "the Ashfall Moor",
  text = "The hound's head snaps round. It does not howl again. It just runs at you.",
  choices = { { t = "Fight", fight = { "hound" }, win = "moor_hounds_won" } } })
page("moor_hounds_won", { ch = 2, place = "the Ashfall Moor",
  text = "The hound breaks apart into embers and cooling ash. Ahead the spire fills the sky, and at its foot you can see tents and a thin line of smoke.",
  choices = { { t = "Go to the camp", go = "moor_camp" } } })
page("moor_camp", { pic = "b2_ch_ashen_camp", ch = 2, place = "the scholars' camp", camp = true,
  text = "At the foot of the spire a handful of grey tents shelter behind a fallen wall. A fire, a kettle, books stacked on crates. The scholars here look tired, not mad.\n\nAbove you the spire rises, enormous, its white stone veined with light. Three ways up: the great gate, the outer wall, and a chain lift on the east side.",
  on = { milestone = 4 },
  choices = {
    { t = "Find whoever leads this camp", go = "camp_ostric" },
    { t = "Rest by the fire (long rest)", rest = "long", go = "moor_camp" },
    { t = "Walk up to the great gate", go = "sp_gate" },
    { t = "Take the Brass Hand's lift", go = "sp_lift" },
    { t = "Climb the outer wall", go = "sp_climb" },
  } })
page("camp_ostric", { who = "ostric", ch = 2, place = "the scholars' camp",
  text = "A thin man in grey looks up from his ledger: Ostric Vane, of the Ashen Circle. \"Magister Calda Veyne found a sunglass heart in the Saltmarsh and set it in Halcyra's engine. It burns, but too hot. The Warden woke to cool it, and she has bound the Warden to guard her instead. If the city rises, the moor dies. All of it.\"",
  alt = { { "past_sun", "Ostric Vane looks up from his ledger, and his face falls. \"You. I gave the Magister the heart you brought me. She set it in Halcyra's engine.\" He shuts the ledger. \"It burns too hot. The Warden woke to cool it, and she has bound the Warden to guard her instead. If the city rises, the moor dies. This is my doing. And yours.\"" },
          { "past_brass", "Ostric Vane looks up from his ledger. \"The Brass Hand sold the Magister a sunglass heart. Your heart, from Hollowmere, I think.\" He does not smile. \"She set it in Halcyra's engine. It burns too hot. The Warden woke to cool it, and she has bound the Warden to guard her. If the city rises, the moor dies.\"" } },
  choices = {
    { t = "Ask what he owes you", onlyIf = "f_ash", hideIf = "weak", go = "camp_ostric_ok" },
    { t = "Ask how the Warden can be beaten", check = { "cha", skill = "persuasion", diff = "medium" }, ok = "camp_ostric_ok", fail = "camp_ostric_fail", hideIf = "asked_ostric", clsHide = true },
    { t = "Ask, though you broke your word", onlyIf = "f_ash_broke", check = { "cha", skill = "persuasion", diff = "hard" }, ok = "camp_ostric_ok", fail = "camp_ostric_fail", hideIf = "asked_ostric" },
    { t = "Back to the fire", go = "moor_camp" },
  } })
page("camp_ostric_ok", { who = "ostric", ch = 2, place = "the scholars' camp",
  text = "Ostric unrolls a drawing of a giant of brass and glass. \"The Warden was built in pieces. Here, under the left arm, the seam was never finished. Strike there and it cracks.\" He hesitates. \"Its maker gave it a name. If you find the name, you may not have to fight it at all.\"",
  on = { flag = { "weak", "asked_ostric" }, xp = 200 },
  choices = { { t = "Back to the fire", go = "moor_camp" } } })
page("camp_ostric_fail", { who = "ostric", ch = 2, place = "the scholars' camp",
  text = "\"I am not sure I trust you with that,\" Ostric says, and goes back to his ledger. \"The records are in the spire's library, if you can read them.\"",
  on = { flag = "asked_ostric" },
  choices = { { t = "Back to the fire", go = "moor_camp" } } })

-- ===== Chapter 3: The Broken Spire =====
page("sp_gate", { ch = 3, place = "the great gate",
  text = "The great gate is a ring of white stone three storeys high. On its pillars crouch two winged statues with faces like bored lions. As you come near, one of them turns its head and looks at you. Stone grinds on stone.",
  choices = {
    { t = "Walk on and fight", fight = { "gargoyle" }, win = "sp_gate_won" },
    { t = "Hold up the Circle's sigil", need = "sigil", go = "sp_gate_sigil" },
    { t = "Dart through under their wings", check = { "dex", skill = "acrobatics", diff = "hard" }, ok = "sp_hall", fail = "sp_gate_caught" },
    { t = "Back to the camp", go = "moor_camp" },
  } })
page("sp_gate_sigil", { ch = 3, place = "the great gate",
  text = "The statue's eyes find the grey disc in your hand. It settles back on its pillar with a sound like a sigh, and is stone again.",
  on = { xp = 200 },
  choices = { { t = "Go inside", go = "sp_hall" } } })
page("sp_gate_caught", { ch = 3, place = "the great gate",
  text = "A stone claw slams down in front of you. The thing drops off its pillar and stands, wings half open.",
  choices = { { t = "Fight", fight = { "gargoyle" }, win = "sp_gate_won" } } })
page("sp_gate_won", { ch = 3, place = "the great gate",
  text = "The gargoyle cracks across the middle and comes apart in heavy pieces. The other one never moved. You walk through the gate into the spire.",
  choices = { { t = "Go inside", go = "sp_hall" } } })
page("sp_lift", { ch = 3, place = "the cargo dock",
  text = "On the east side, an old Aurenth cargo dock sticks out from the spire like a shelf. New chains run up from it, and a cage of planks hangs at the bottom. Two hard-faced men in brass-buttoned coats sit on crates by the levers.",
  choices = {
    { t = "Show Wren's token", need = "token", go = "sp_lift_up" },
    { t = "Work the levers yourself (third lever)", onlyIf = "lift", check = { "int", skill = "investigation", diff = "easy" }, ok = "sp_lift_up", fail = "sp_lift_thugs" },
    { t = "Push past the guards", fight = { "thug", "thug" }, win = "sp_lift_won" },
    { t = "Back to the camp", go = "moor_camp" },
  } })
page("sp_lift_thugs", { ch = 3, place = "the cargo dock",
  text = "You pull the wrong lever. The cage drops a foot with a bang and both guards are on their feet, cudgels out.",
  choices = { { t = "Fight", fight = { "thug", "thug" }, win = "sp_lift_won" } } })
page("sp_lift_won", { ch = 3, place = "the cargo dock",
  text = "The guards lie groaning on the dock. Nobody will cut the chain now. You find the third lever and pull it.",
  choices = { { t = "Ride up", go = "sp_lift_up" } } })
page("sp_lift_up", { ch = 3, place = "the cargo lift",
  text = "The cage rises along the outside of the spire, swaying. The moor spreads out below you, grey to the sea. Near the top the cage bumps against a broken gallery, and you step off into the wind.",
  on = { xp = 200 },
  choices = { { t = "Go in", go = "sp_gallery" } } })
page("sp_climb", { ch = 3, place = "the outer wall",
  text = "The white stone is carved with suns and wings, and the carvings make handholds. It is a long way up.",
  choices = {
    { t = "Climb", check = { "str", skill = "athletics", diff = "hard" }, ok = "sp_climb_ok", fail = "sp_climb_fall" },
    { t = "Back to the camp", go = "moor_camp" },
  } })
page("sp_climb_ok", { ch = 3, place = "the outer wall",
  text = "Hand over hand, sun over wing. Your arms burn and the wind tugs at you, but you haul yourself over the rail of a high gallery and lie there, laughing at the sky.",
  on = { xp = 200 },
  choices = { { t = "Go in", go = "sp_gallery" } } })
page("sp_climb_fall", { ch = 3, place = "the outer wall",
  text = "A carved wing snaps off in your hand. You slide, scrape and drop the last few yards into deep ash, which saves your neck but not your pride. The only way in now is the gate.",
  on = { hurt = "2d6" },
  choices = { { t = "Go to the gate", go = "sp_gate" }, { t = "Limp back to the camp", go = "moor_camp" } } })
page("sp_gallery", { ch = 3, place = "the high gallery",
  text = "The gallery runs round the spire under broken windows of coloured glass. From here you can see down into the great stair, and up to a pair of brass doors at the top, glowing at the seams. Heat beats out of them like an oven.",
  choices = {
    { t = "Go up to the brass doors", go = "sp_door" },
    { t = "Go down the great stair", go = "sp_stair" },
  } })
page("sp_hall", { ch = 3, place = "the Hall of Floating Glass",
  text = "Inside, the spire is hollow. Shards of glass the size of doors hang in the air, turning slowly in the heat. Between them walks a hollow suit of brass armour, no one inside it, its helm turning from side to side.\n\nOn the floor lies a Lamplighter's lantern, its glass smashed.",
  choices = {
    { t = "Fight the armour", fight = { "sentinel" }, win = "sp_hall_won" },
    { t = "Dodge through the turning glass", check = { "dex", skill = "acrobatics", diff = "medium" }, ok = "sp_stair", fail = "sp_hall_cut" },
  } })
page("sp_hall_cut", { ch = 3, place = "the Hall of Floating Glass",
  text = "A shard turns into you and opens your arm. The empty helm turns at the sound, and the armour comes clanking.",
  on = { hurt = "1d6" },
  choices = { { t = "Fight", fight = { "sentinel" }, win = "sp_hall_won" } } })
page("sp_hall_won", { ch = 3, place = "the Hall of Floating Glass",
  text = "The armour falls apart, piece by piece, and lies still. Inside the breastplate someone has scratched a sun and a word you cannot read.",
  choices = { { t = "Go on to the great stair", go = "sp_stair" } } })
page("sp_stair", { ch = 3, place = "the great stair",
  text = "A stair wide enough for a parade winds up the inside of the spire. Doors open off its landings: one carved with books, one barred with bands of light, one small and plain with a sun painted over it. At the top, far above, brass doors glow.",
  choices = {
    { t = "The door carved with books", go = "sp_library", hideIf = "lib_done" },
    { t = "The door barred with light", go = "sp_cells", hideIf = "cells_done" },
    { t = "The small door with the sun", go = "sp_chapel" },
    { t = "Climb to the brass doors", go = "sp_door" },
  } })
page("sp_library", { ch = 3, place = "the library",
  text = "Shelves of brass-bound books climb into the dark. Most have burned. A desk still holds a great open ledger, and over it bends a figure made of ash, turning the pages with fingers that fall apart and form again.\n\nIt has not noticed you.",
  choices = {
    { t = "Read over its shoulder", check = { "int", skill = "arcana", diff = "medium" }, ok = "sp_lib_ok", fail = "sp_lib_shade" },
    { t = "Attack it", fight = { "shade" }, win = "sp_lib_won" },
    { t = "Leave it be", go = "sp_stair" },
  } })
page("sp_lib_ok", { ch = 3, place = "the library",
  text = "The ledger is the Warden's making. Its maker named it Oriel and wrote: \"made to stand between the sun and the land, and to keep the one from burning the other.\" A last line, in another hand: the seam under its left arm was never closed.\n\nThe ash figure sighs, and falls into a heap. Perhaps it was only waiting for someone to read it.",
  on = { flag = { "name", "weak", "lib_done" }, xp = 300 },
  choices = { { t = "Back to the stair", go = "sp_stair" } } })
page("sp_lib_shade", { ch = 3, place = "the library",
  text = "The figure turns. It has no face, only a hole where a face was, and it reaches for you across the desk.",
  choices = { { t = "Fight", fight = { "shade" }, win = "sp_lib_won" } } })
page("sp_lib_won", { ch = 3, place = "the library",
  text = "The ash settles. Most of the ledger has burned in the fight, but the first page is whole: a drawing of a giant of brass and glass, and under it one word, its name. Oriel.",
  on = { flag = { "name", "lib_done" } },
  choices = { { t = "Back to the stair", go = "sp_stair" } } })
page("sp_cells", { ch = 3, place = "the cells",
  text = "Behind bars of light sit four Lamplighters, filthy and furious. Two Circle zealots in grey guard them, knives glowing. \"The Magister needs their warmth,\" one says, \"for the rising.\" He raises his knife. \"Go away.\"",
  choices = {
    { t = "Fight the zealots", fight = { "zealot", "zealot" }, win = "sp_cells_won" },
    { t = "Show the Circle's sigil", need = "sigil", go = "sp_cells_sigil" },
    { t = "Scare them off", check = { "cha", skill = "intimidation", diff = "hard" }, ok = "sp_cells_free", fail = "sp_cells_fight" },
    { t = "Back to the stair", go = "sp_stair" },
  } })
page("sp_cells_sigil", { ch = 3, place = "the cells",
  text = "The zealots look at the disc, then at each other. \"The Magister sent you?\" You do not answer, and they step aside to let you open the bars.",
  choices = { { t = "Open the cells", go = "sp_cells_free" } } })
page("sp_cells_fight", { ch = 3, place = "the cells",
  text = "They laugh at you. Then they stop laughing and come at you, both together.",
  choices = { { t = "Fight", fight = { "zealot", "zealot" }, win = "sp_cells_won" } } })
page("sp_cells_won", { ch = 3, place = "the cells",
  text = "The zealots go down. You find the lever, and the bars of light wink out.",
  choices = { { t = "Free the patrol", go = "sp_cells_free" } } })
page("sp_cells_free", { who = "lamplighter", ch = 3, place = "the cells",
  text = "The four Lamplighters stumble out, blinking. Their leader, a broad woman with a burned cheek, takes your hand in both of hers. \"Hesper Vale. We owe you. We'll hold the stair behind you, so nothing comes up it while you deal with the Magister.\"",
  on = { flag = { "patrol", "cells_done" }, xp = 300 },
  choices = { { t = "Back to the stair", go = "sp_stair" } } })
page("sp_chapel", { ch = 3, place = "the sun chapel", camp = true,
  text = "A small round room with a sun of gold leaf on the ceiling. It is cool here, the only cool place in the spire, and silent. Whoever built Halcyra came here to be quiet.",
  choices = {
    { t = "Rest here (long rest)", rest = "long", go = "sp_chapel" },
    { t = "Back to the stair", go = "sp_stair" },
  } })
page("sp_door", { ch = 3, place = "the brass doors",
  text = "The brass doors are hot to stand near. Their lock is a sun-wheel of glass, dark in the middle. In front of them a hound of ash and coals lies across the threshold, and lifts its head.",
  choices = {
    { t = "Fight the hound", fight = { "hound" }, win = "sp_door_won" },
    { t = "Set the sunglass shard in the wheel", need = "shard", go = "sp_door_shard" },
    { t = "Pick the sun-lock", check = { "dex", skill = "thieves", diff = "hard" }, ok = "sp_door_shard", fail = "sp_door_fight" },
    { t = "Go down the stair", go = "sp_stair" },
  } })
page("sp_door_fight", { ch = 3, place = "the brass doors",
  text = "The lock spits sparks at your touch. The hound is up before you can step back.",
  choices = { { t = "Fight", fight = { "hound" }, win = "sp_door_won" } } })
page("sp_door_won", { ch = 3, place = "the brass doors",
  text = "The hound crumbles. The doors swing open by themselves, as if the spire itself wants to see what you will do.",
  choices = { { t = "Go through", go = "crown1" } } })
page("sp_door_shard", { ch = 3, place = "the brass doors",
  text = "The wheel turns, and the doors swing open. The hound raises its head, sniffs, and lies down again, as if you belong here.",
  on = { xp = 200 },
  choices = { { t = "Go through", go = "crown1" } } })

-- ===== Chapter 4: The Crown of Halcyra =====
page("crown1", { ch = 4, place = "the engine crown",
  text = "The engine fills the crown of the spire: a sun in a cage of brass rings, too bright to look at. A woman in grey and gold stands at the controls, Magister Calda Veyne. Between you stands a giant of brass and grey glass, burning from inside: the Ashen Warden.\n\nThe floor tilts. Halcyra is trying to rise.",
  on = { milestone = 5 },
  choices = {
    { t = "Speak to the Magister", go = "cr_calda" },
    { t = "Say the Warden's name", onlyIf = "name", go = "cr_name" },
    { t = "Blow the signal horn", need = "horn", go = "cr_horn" },
    { t = "Attack the Magister", fight = { "calda" }, win = "cr_calda_down" },
  } })
page("cr_calda", { ch = 4, place = "the engine crown",
  text = "\"Look at it,\" Calda says, not turning. \"Halcyra, rising. The coast will look up and see a city in the sky again, and it will behave.\" She smiles at you over her shoulder. \"The moor is a small price. Join me, and you'll never walk a muddy road again.\"",
  choices = {
    { t = "Take her hand", go = "cr_join" },
    { t = "Talk her down", check = { "cha", skill = "persuasion", diff = "hard" }, ok = "cr_calda_ok", fail = "cr_warden" },
    { t = "Refuse", go = "cr_warden" },
  } })
page("cr_join", { ch = 4, place = "the engine crown",
  text = "Her hand is hot. Together you push the great brass levers forward, and the whole spire groans, tears loose from the moor and rises, shedding stone like a dog shedding water.\n\nBelow you the ash rolls out over the land in a grey wave.",
  choices = { { t = "Rise", go = "end_rise" } } })
page("cr_calda_ok", { ch = 4, place = "the engine crown",
  text = "You tell her about Cinderford's empty fields, about the Lamplighters in her cells, about who will look up at her city and what they will feel. She listens. Slowly her hands come off the levers.\n\n\"Then do it yourself,\" she says, and steps back. The Warden lowers its fists. The heart burns on, waiting.",
  on = { xp = 400 },
  choices = { { t = "Go to the heart", go = "cr_heart" } } })
page("cr_warden", { ch = 4, place = "the engine crown",
  text = "\"Warden,\" Calda says, bored. The giant turns its head toward you. Light pours out of every crack in its glass, and it comes, each step shaking the floor.",
  alt = { { "patrol", "\"Warden,\" Calda says, bored. The giant turns its head toward you and comes, each step shaking the floor. Behind you boots pound on the stair: Hesper Vale's Lamplighters, holding the door so nothing else gets in." } },
  choices = {
    { t = "Fight the Warden", fight = { "warden" }, win = "cr_won", hideIf = "weak" },
    { t = "Fight it, striking at the open seam", onlyIf = "weak", fight = { "warden_weak" }, win = "cr_won" },
  } })
page("cr_calda_down", { ch = 4, place = "the engine crown",
  text = "Calda falls against the controls, gasping. \"Warden,\" she whispers, \"protect the engine.\" The giant turns its burning head toward you.",
  choices = {
    { t = "Say the Warden's name", onlyIf = "name", go = "cr_name" },
    { t = "Fight the Warden", fight = { "warden" }, win = "cr_won", hideIf = "weak" },
    { t = "Fight it, striking at the open seam", onlyIf = "weak", fight = { "warden_weak" }, win = "cr_won" },
  } })
page("cr_horn", { ch = 4, place = "the engine crown",
  text = "The horn's blast fills the crown. Far below, an answer: another horn, and another. Lamplighters pour up the great stair, Ivo Brandt at their head, and throw chains around the giant's legs. It staggers, cracks spreading through its glass.\n\n\"It's yours!\" Ivo roars. \"We can't hold it long!\"",
  on = { take = { horn = 1 } },
  choices = { { t = "Fight the chained Warden", fight = { "warden_weak" }, win = "cr_won" } } })
page("cr_name", { ch = 4, place = "the engine crown",
  text = "\"Oriel,\" you say.\n\nThe giant stops mid-step. Its burning head tilts, the way a dog's does at its name. A voice like a bell under water: \"WHO SPEAKS MY MAKER'S WORD?\"\n\nCalda is shouting. The Warden does not listen to her now. It is waiting for you.",
  choices = {
    { t = "Tell it what it was made for", check = { "wis", skill = "insight", diff = "medium", advIf = "shard" }, ok = "cr_oath", fail = "cr_name_fail" },
  } })
page("cr_name_fail", { ch = 4, place = "the engine crown",
  text = "You find the wrong words. The light in its glass flares, and Calda's binding closes over it again like a fist.",
  choices = {
    { t = "Fight the Warden", fight = { "warden" }, win = "cr_won", hideIf = "weak" },
    { t = "Fight it, striking at the open seam", onlyIf = "weak", fight = { "warden_weak" }, win = "cr_won" },
  } })
page("cr_oath", { ch = 4, place = "the engine crown",
  text = "\"To stand between the sun and the land,\" you say, \"and keep the one from burning the other.\"\n\nThe binding breaks with a sound like ice on a lake. The Warden kneels. Calda runs. The giant holds out its great hands to you, open, and waits for your word.",
  on = { flag = "oath", xp = 600 },
  choices = { { t = "Go to the heart", go = "cr_heart" } } })
page("cr_won", { ch = 4, place = "the engine crown",
  text = "The Warden falls to its knees and the light runs out of it. Calda is gone, down some stair. The heart blazes in its cage, the floor tilting under you, and you are alone with it.",
  choices = { { t = "Go to the heart", go = "cr_heart" } } })
page("cr_heart", { ch = 4, place = "the engine crown",
  text = "Up close the heart is a sphere of sunglass the size of a cartwheel, so hot your eyebrows crisp. The brass rings turn around it faster and faster. A great lever stands beside the controls, marked with a rising sun.\n\nWhatever you do, you have to do it now.",
  choices = {
    { t = "Pour ash on it and close the rings", go = "end_rest" },
    { t = "Ask the Warden to carry it into the sky", onlyIf = "oath", go = "end_star" },
    { t = "Cut out the core for the Brass Hand", onlyIf = "brass2", go = "end_salvage" },
    { t = "Pull the great lever", go = "end_fall" },
    { t = "Smash it", go = "end_ash" },
  } })

-- ===== Endings =====
local AGAIN = { { t = "Back to the shelf", go = "_shelf" }, { t = "Start a new hero", go = "_new" } }
local FELL = { { t = "Start a new hero", go = "_new" }, { t = "Back to the shelf", go = "_shelf" } }
page("end_rest", { ch = 5, place = "the Ashfall Moor", ending = "rest", on = { gold = 80 },
  text = "EMBERS LAID TO REST\n\nThe rings close with a sound like a great door. The light dims to a red glow, then to a warm amber sleep, and the spire settles back into the moor with a long sigh of stone.\n\nBy spring the ash has washed into the soil, and the moor is green for the first time in an age. Ivo pays you eighty gold and hangs your name on the waystation wall.",
  choices = AGAIN })
page("end_star", { ch = 5, place = "the sky", ending = "star",
  text = "A NEW STAR\n\nOriel lifts the heart out of its cage as if it weighs nothing, and walks up through the broken roof into the sky, and keeps going.\n\nThat night there is a new star over the Ember Coast, warm and bright, that does not move with the others. The ash stops falling. In Cinderford they call it the Warden's Lamp, and children are told it is keeping watch.",
  choices = AGAIN })
page("end_salvage", { ch = 5, place = "the Brass Hand's camp", ending = "salvage", on = { gold = 200 },
  text = "SALVAGE RIGHTS\n\nThe core comes out hissing. Wren weighs it in gloved hands and pays you two hundred gold on the spot. Behind you, the engine dies badly. Halcyra tips, slides, and comes down across the moor road in a slow white avalanche.\n\nThe ash falls on Cinderford for a whole year. Nobody there ever learns who sold the light.",
  choices = AGAIN })
page("end_rise", { ch = 5, place = "Halcyra", ending = "rise",
  text = "HALCYRA RISES\n\nThe sky-city climbs until the clouds lie below it like a floor, and Calda gives you a tower of your own, with a window over the whole coast.\n\nDown there the moor is dead and the Ember Road is grey. The towns pay what the Circle asks. You tell yourself that order is worth it. From up here, it is easy to believe.",
  choices = AGAIN })
page("end_fall", { ch = 5, place = "the Ember Sea", ending = "fall",
  text = "THE LONG FALL\n\nThe lever drops. The spire tears loose from the moor and rises, and rises, and then the rings scream, and the engine coughs, and Halcyra falls a second time.\n\nIt falls into the sea west of Varrowgate, and the wave is still talked about. Of the hero who pulled the lever, nothing is ever found.",
  choices = FELL })
page("end_ash", { ch = 5, place = "the Ashfall Moor", ending = "ash",
  text = "ASH AND CINDERS\n\nThe sunglass cracks under your blow, and the sun inside it comes out all at once.\n\nFrom Cinderford they see a second dawn in the north, white and silent. When the light fades the spire is gone, and so is the moor around it, and so are you. Ash falls on the Ember Coast all that winter, and the next.",
  choices = FELL })

local NUMBER = {}
for i, id in ipairs(ORDER) do NUMBER[id] = i end

-- what the coast remembers: book 1's ending and deals become this book's flags
local function Remember(h)
  local past = h.past and h.past.lantern
  local f = h.flags
  if past then f["past_" .. past] = true end
  if past == "relit" or past == "keeper" then f.f_lamp = true end
  if past == "sun" then f.f_ash = true elseif f.ash then f.f_ash_broke = true end
  if past == "brass" then f.f_brass = true elseif f.brass then f.f_brass_broke = true end
end

-- the "Previously..." page: { who, what, icon } lines from the flags Remember set
local function Remembered(h)
  local f = h.flags
  local out = {}
  out[#out + 1] = { "The Lamplighters", f.f_lamp and "friends: Sergeant Brandt has a horn for you" or "know your name", "b1_icon_lamplighters" }
  out[#out + 1] = { "The Ashen Circle", (f.f_ash and "owe you: Ostric will tell you what he knows")
    or (f.f_ash_broke and "you broke your word to Ostric") or "never met you", "b1_icon_ashen_circle" }
  out[#out + 1] = { "The Brass Hand", (f.f_brass and "partners: Wren has a lift token for you")
    or (f.f_brass_broke and "you cost them a fortune: the lift will cost you") or "never met you", "b1_icon_brass_hand" }
  return out
end

HB.AddBook("aurenth", {
  title = "Ashes of Aurenth", num = 2, levels = "3-5", maxLevel = 5, after = "lantern",
  cover = "cover_book2", banners = { "ch_b2_emberroad", "ch_b2_moor", "b2_ch_cracked_dome", "b2_ch_engine_crown" },
  setting = "The Ember Coast",
  start = "cf_road",
  firstCamp = "cf_inn",
  pages = P,
  order = ORDER,
  number = NUMBER,
  chapters = { "Cinderford", "The Ashfall Moor", "The Broken Spire", "The Crown of Halcyra", "The End" },
  endings = {
    { key = "rest", title = "Embers Laid to Rest", mood = "triumph" },
    { key = "star", title = "A New Star", mood = "triumph" },
    { key = "salvage", title = "Salvage Rights", mood = "bitter" },
    { key = "rise", title = "Halcyra Rises", mood = "bitter" },
    { key = "fall", title = "The Long Fall", fatal = true, mood = "dark" },
    { key = "ash", title = "Ash and Cinders", fatal = true, mood = "dark" },
  },
  -- the opening of the "Previously..." page, by the ending of book 1
  previously = {
    relit = "Winter came early to Hollowmere. The lanterns you relit still burn, and the miners drink to you in the Copper Kettle.\n\nBut since the first frost the northern sky has glowed the colour of a dying ember, and grey ash falls on the Ember Road.",
    sun = "Ostric Vane carried the sunglass heart north, and Hollowmere slept safe all autumn.\n\nThen the northern sky began to glow the colour of a dying ember, and grey ash began to fall on the Ember Road. You have a bad feeling you know why.",
    brass = "Dace's gold has kept you warm all autumn. Hollowmere's mine stays sealed, and you do not go there any more.\n\nNow the northern sky glows the colour of a dying ember, and ash falls on the Ember Road. Word is the Brass Hand sold something to the Ashen Circle.",
    keeper = "For a year you kept the deep under Hollowmere. Then one night the heart's song changed: far in the north, it said, a sister heart was burning, much too hot.\n\nIt let you go. You climbed into a grey dawn. Ash was falling on the Ember Road.",
    _ready = "Ash falls on the Ember Coast. For weeks the northern sky has glowed the colour of a dying ember, and the Lamplighters' towers on the moor have gone dark one by one.\n\nYou took work on the Ember Road, and the work has brought you north.",
  },
  remember = Remember,
  remembered = Remembered,
  -- the ready-made hero: book 1 done with the Lamplighters, level 3
  ready = { xp = 900, gold = 60, bag = { potion = 1 }, past = { lantern = "relit" }, flags = { "lamp" } },
})
