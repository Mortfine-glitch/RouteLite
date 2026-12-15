-- Hero Book, book 1: The Lantern Mine. RouteLite's own story, set on the Ember Coast (RouteLite's own setting).
-- Pages: text, place (shown in the title bar), camp = you wake here if you fall and may take a long rest, on = what
-- happens the first time you arrive (gold, give/take items, flag, hurt dice, heal, xp), ending = an ending's key.
-- Choices: t = the words, go = the next page; check = { ability, skill =, diff = easy|medium|hard, advIf = flag or
-- item that gives advantage } with ok/fail pages; fight = monsters with win (and flee) pages; need = an item;
-- cost/give/take/set = a purchase or a deal; onlyIf/hideIf = a flag; cls = one class only; rest = "long".
-- 0.56: who = the speaker's portrait (Media/HeroBook/portrait_<who>), pic = a picture over the page's words.
local _, RL = ...

local P = {}
local ORDER = {}
local function page(id, t) P[id] = t; ORDER[#ORDER + 1] = id end

-- ===== Chapter 1: Hollowmere =====
page("road", { ch = 1, place = "The Ember Road",
  text = "Dusk on the Ember Road. Three days east of Varrowgate the guild lanterns thin out, and the Cinder Hills close in.\n\nAhead, Hollowmere sits by its black lake, a mining town of four hundred souls. Under your boots, faint and slow, something taps on the rock. Tap. Tap. Like a pick with nobody holding it.",
  choices = {
    { t = "Walk to the inn, the Copper Kettle", go = "inn" },
    { t = "Read the notice on the Lamplighters' post", go = "notice" },
  } })
page("notice", { ch = 1, place = "Hollowmere",
  text = "A woman with soot on her sleeves is nailing a paper to the post. It reads: LAMPLIGHTERS SEEK BRAVE HANDS. THE NIGHT SHIFT IS LOST IN THE LANTERN MINE. FIFTY GOLD.\n\nShe looks you over, from your boots to your weapon. \"Marta Quell. You're not a miner. Good. Miners won't go down any more.\"",
  choices = {
    { t = "Ask about the mine", go = "marta" },
    { t = "Go to the inn first", go = "inn" },
  } })
page("marta", { who = "marta", ch = 1, place = "Hollowmere",
  text = "\"Three nights ago every lantern below went dark at once. The night shift never came up. My brother Harl is the foreman. He went down to find them and didn't come back either.\"\n\nShe holds out a brass lantern badge. \"Bring them home and it's fifty gold, and this town owes you.\"",
  choices = {
    { t = "Take the badge: you'll go down", set = "lamp", go = "square", hideIf = "lamp" },
    { t = "Ask what else is down there", check = { "wis", skill = "insight", diff = "medium" }, ok = "marta_ok", fail = "marta_fail", hideIf = "asked_marta" },
    { t = "Go to the inn and think it over", go = "inn" },
  } })
page("marta_ok", { who = "marta", ch = 1, place = "Hollowmere",
  text = "She hesitates, and you see the fear she has been hiding. \"Harl's men broke through a wall a week ago. Smooth stone behind it, smooth as glass, and a gold light. The old folk say Old Aurenth left things in these hills. I thought it was talk.\"",
  on = { flag = { "knows_vault", "asked_marta" } },
  choices = {
    { t = "Take the badge: you'll go down", set = "lamp", go = "square", hideIf = "lamp" },
    { t = "Go to the inn", go = "inn" },
  } })
page("marta_fail", { who = "marta", ch = 1, place = "Hollowmere",
  text = "\"Dark and water and a lot of rock,\" she says flatly, and you can tell that's all you'll get. \"Are you going or not?\"",
  on = { flag = "asked_marta" },
  choices = {
    { t = "Take the badge: you'll go down", set = "lamp", go = "square", hideIf = "lamp" },
    { t = "Go to the inn", go = "inn" },
  } })
page("inn", { pic = "b1_camp_copper_kettle", ch = 1, place = "the Copper Kettle", camp = true,
  text = "The Copper Kettle is warm and half empty. Miners' wives talk low at the bar. In the corner a man in grey robes writes in a ledger, very neatly. By the fire a cheerful halfling sits on a fish barrel, selling things out of it.\n\nA room for the night is free for anyone going down the mine.",
  choices = {
    { t = "Talk to the man in grey", go = "ostric" },
    { t = "Talk to the halfling on the barrel", go = "tibb" },
    { t = "Sleep here (long rest)", rest = "long", go = "inn" },
    { t = "Go out to the square", go = "square" },
  } })
page("ostric", { who = "ostric", ch = 1, place = "the Copper Kettle",
  text = "\"Ostric Vane, of the Ashen Circle.\" He closes the ledger. \"Under this town lies a vault of Old Aurenth, and in it a sunglass heart, a piece of the old empire's bottled sun. It is dying. Bring it to me before it goes dark and the Circle will teach you things no one else can.\"",
  choices = {
    { t = "Agree to bring him the heart", set = "ash", go = "inn", hideIf = "ash" },
    { t = "Ask what the heart really does", check = { "int", skill = "arcana", diff = "medium" }, ok = "ostric_ok", fail = "ostric_fail", hideIf = "asked_ostric" },
    { t = "Back to the room", go = "inn" },
  } })
page("ostric_ok", { who = "ostric", ch = 1, place = "the Copper Kettle",
  text = "You know the old stories better than he expected. A sunglass heart powered the sky-cities; the vaults kept them safe. Lift it out gently and it sleeps. Break it, and everything it holds up comes down.\n\nOstric smiles thinly. \"Then you understand why it must be handled by experts.\"",
  on = { flag = { "knows_heart", "asked_ostric" } },
  choices = {
    { t = "Agree to bring him the heart", set = "ash", go = "inn", hideIf = "ash" },
    { t = "Back to the room", go = "inn" },
  } })
page("ostric_fail", { who = "ostric", ch = 1, place = "the Copper Kettle",
  text = "\"Scholarly matters,\" he says, and opens the ledger again. The conversation is over.",
  on = { flag = "asked_ostric" },
  choices = { { t = "Back to the room", go = "inn" } } })
page("tibb", { ch = 1, place = "the Copper Kettle",
  text = "\"Tibb, at your service!\" The halfling knocks on the barrel. \"Potions, torches, lamp oil, cheapest on the coast. And a word from my friends in the Brass Hand: anything shiny you bring up, we pay better than anyone. Bring it to the south shaft and we'll make the trouble go away. Quietly.\"",
  choices = {
    { t = "Buy a Potion of Healing", cost = 10, give = { potion = 1 }, say = "Tibb fishes a potion out of the barrel.", go = "tibb" },
    { t = "Buy a torch", cost = 2, give = { torch = 1 }, say = "A torch, wrapped in oilcloth.", go = "tibb" },
    { t = "Buy a flask of lamp oil", cost = 3, give = { oil = 1 }, say = "A flask of good lamp oil.", go = "tibb" },
    { t = "Shake on the Brass Hand's deal", set = "brass", go = "inn", hideIf = "brass" },
    { t = "Back to the room", go = "inn" },
  } })
page("square", { ch = 1, place = "Hollowmere",
  text = "The square is dark. The lift house over the mine shaft should be locked, but its door hangs open and you hear squabbling inside: goblins, three or four voices, stealing picks and rope.\n\nIf they cut the lift ropes, nobody goes down tonight.",
  choices = {
    { t = "Charge in", fight = { "goblin", "goblin" }, win = "lift_won" },
    { t = "Roar at them to get out", check = { "cha", skill = "intimidation", diff = "medium" }, ok = "lift_scared", fail = "lift_fail" },
    { t = "Slip around them to the lift", check = { "dex", skill = "stealth", diff = "medium" }, ok = "lift_sneak", fail = "lift_fail" },
    { t = "Back to the inn", go = "inn" },
  } })
page("lift_fail", { ch = 1, place = "the lift house",
  text = "Two goblins spin round, scimitars out, yellow eyes catching the moonlight. The others scatter into the dark with the rope. These two are not running.",
  choices = { { t = "Fight", fight = { "goblin", "goblin" }, win = "lift_won" } } })
page("lift_won", { ch = 1, place = "the lift house",
  text = "The last goblin drops. In its belt pouch: a few coins and a scrap of hide with a map scratched on it. Rails, a big blot marked with wavy lines, and past it a circle drawn over and over, pressed so hard the knife went through.",
  on = { gold = 4, give = { map = 1 } },
  choices = { { t = "Take the lift down", go = "lift" } } })
page("lift_scared", { ch = 1, place = "the lift house",
  text = "Your voice fills the lift house. The goblins drop everything and pour out the back like spilled beans. One leaves a pouch behind: coins and a scrap of hide with a map scratched on it, rails and a big blot of water and a circle drawn over and over.",
  on = { gold = 4, give = { map = 1 }, xp = 100 },
  choices = { { t = "Take the lift down", go = "lift" } } })
page("lift_sneak", { ch = 1, place = "the lift house",
  text = "You move along the wall while they argue over a coil of rope. By the time one of them looks up, you are in the lift cage and the brake is off.",
  on = { xp = 100 },
  choices = { { t = "Ride the lift down", go = "lift" } } })
page("lift", { ch = 1, place = "the lift",
  text = "The cage drops into the dark with a groan of old chain. The last light of the square shrinks to a coin, then a star, then nothing. Cold air rises from below, smelling of wet stone.\n\nThe tapping is louder down here.",
  choices = { { t = "Step out at the bottom", go = "up1" } } })

-- ===== Chapter 2: The Upper Workings =====
page("up1", { ch = 2, place = "the Upper Workings",
  text = "The lift stops at a gallery of cold lanterns. Rails run north into the dark; a side tunnel to the east breathes a draft. Someone has scratched on a beam: HQ - GONE TO SEE THE WALL.",
  choices = {
    { t = "Relight the gallery lantern", need = "oil", take = { oil = 1 }, set = "lit", go = "up1_lit", hideIf = "lit" },
    { t = "Follow the rails north", go = "carts" },
    { t = "Take the drafty side tunnel", go = "bats" },
  } })
page("up1_lit", { ch = 2, place = "the Upper Workings",
  text = "The wick catches and gold light spills along the rails. Far above, at the top of the shaft, someone shouts: Marta's voice. She has seen it. One lantern is lit again.",
  on = { xp = 25 },
  choices = {
    { t = "Follow the rails north", go = "carts" },
    { t = "Take the drafty side tunnel", go = "bats" },
  } })
page("carts", { ch = 2, place = "the ore carts",
  text = "Ore carts stand where they stopped, half full. A lunch pail. One boot. On the third cart something glints under the ore.",
  choices = {
    { t = "Search the carts", check = { "wis", skill = "perception", diff = "easy" }, ok = "carts_ok", fail = "carts_fail" },
    { t = "Go on to the foreman's office", go = "office" },
  } })
page("carts_ok", { ch = 2, place = "the ore carts",
  text = "Under the ore, wrapped in a miner's scarf: a potion and a little purse. Somebody hid their savings here before they went down. You promise yourself you'll find out who.",
  on = { give = { potion = 1 }, gold = 6 },
  choices = { { t = "Go on to the foreman's office", go = "office" } } })
page("carts_fail", { ch = 2, place = "the ore carts",
  text = "You lean on the cart and it rolls, slow then fast, and pins your leg against the rail before you shove it off. Nothing under the ore but ore.",
  on = { hurt = "1d6" },
  choices = { { t = "Limp on to the foreman's office", go = "office" } } })
page("bats", { ch = 2, place = "the side tunnel",
  text = "The side tunnel narrows and the draft turns into a roar of wings. The ceiling is alive: bats, thousands of them, and every one awake.",
  choices = {
    { t = "Fight through the swarm", fight = { "bats" }, win = "bats_won", flee = "up1" },
    { t = "Back out without a sound", check = { "dex", skill = "stealth", diff = "easy" }, ok = "carts", fail = "bats_wake" },
  } })
page("bats_wake", { ch = 2, place = "the side tunnel",
  text = "A pebble skitters under your heel. The roar becomes a storm.",
  choices = { { t = "Fight", fight = { "bats" }, win = "bats_won" } } })
page("bats_won", { ch = 2, place = "the south shaft",
  text = "Past the bats the tunnel climbs to an old air shaft, the south shaft, with a rope ladder and fresh night air. Someone has been using it: boot prints, a broken crate stamped with a brass hand.",
  choices = {
    { t = "Wait for the Brass Hand's man", onlyIf = "brass", go = "brass1" },
    { t = "Go on to the foreman's office", go = "office" },
  } })
page("brass1", { ch = 2, place = "the south shaft",
  text = "A wiry man drops down the ladder as if he'd been watching. \"Dace. Tibb said you'd come.\" He hands you a roll of lockpicks. \"For the doors. Bring the shiny thing to this shaft and we'll blow it shut behind you. No vault, no questions, no trouble.\"",
  on = { give = { picks = 1 } },
  choices = { { t = "Go on to the foreman's office", go = "office" } } })
page("office", { ch = 2, place = "the foreman's office",
  text = "A plank hut built into the rock: the foreman's office. Charts of the tunnels on the walls, a cot, and a heavy desk with a locked drawer. Fresh scratches around the keyhole, as if someone tried and gave up.",
  choices = {
    { t = "Pick the lock", need = "picks", check = { "dex", skill = "thieves", diff = "medium" }, ok = "office_open", fail = "office_jam" },
    { t = "Force the drawer", check = { "str", skill = "athletics", diff = "medium" }, ok = "office_open", fail = "office_jam" },
    { t = "Leave it and go deeper", go = "web" },
  } })
page("office_open", { ch = 2, place = "the foreman's office",
  text = "The drawer gives. Inside: a brass key on a leather cord, and Harl Quell's journal. The last page, in a shaking hand: \"We broke through to smooth stone and gold light behind it. The men hear singing. They won't stop digging. I'm going to look myself. Marta, if you read this, don't come down.\"",
  on = { give = { key = 1, journal = 1 }, xp = 50 },
  choices = { { t = "Go deeper", go = "web" } } })
page("office_jam", { ch = 2, place = "the foreman's office",
  text = "The lock jams solid. Above you, something heavy shifts across the ceiling of the tunnel and goes still, listening.",
  choices = { { t = "Go deeper, quickly", go = "web" } } })
page("web", { ch = 2, place = "the webbed tunnel",
  text = "Webs fill the tunnel ahead, thick as sailcloth. A goblin hangs in them, dried to a husk. Something the size of a pony unfolds its legs from the ceiling.",
  choices = {
    { t = "Fight the spider", fight = { "spider" }, win = "web_won" },
    { t = "Set the webs alight with your torch", need = "torch", take = { torch = 1 }, go = "web_burn" },
    { t = "Creep under the webs", check = { "dex", skill = "stealth", diff = "hard" }, ok = "web_past", fail = "web_caught" },
  } })
page("web_caught", { ch = 2, place = "the webbed tunnel",
  text = "A strand sticks to your sleeve and the whole web shivers. The spider drops.",
  choices = { { t = "Fight", fight = { "spider" }, win = "web_won" } } })
page("web_burn", { ch = 2, place = "the webbed tunnel",
  text = "The webs go up like dry straw. The spider shrieks and flees into a crack too small for anything that size, and the smoke clears on a cocoon at the far end that is moving.",
  on = { xp = 200 },
  choices = { { t = "Cut the cocoon open", go = "pell" } } })
page("web_past", { ch = 2, place = "the webbed tunnel",
  text = "Flat on your belly, one hand at a time. The spider never stirs. At the far end a cocoon hangs from the wall, and it is moving.",
  on = { xp = 200 },
  choices = { { t = "Cut the cocoon open", go = "pell" } } })
page("web_won", { ch = 2, place = "the webbed tunnel",
  text = "The spider curls up and goes still. You hack through the webs to the far end, where a cocoon hangs from the wall. It is moving.",
  choices = { { t = "Cut the cocoon open", go = "pell" } } })
page("pell", { ch = 2, place = "the webbed tunnel",
  text = "A young miner falls out, gasping. \"Pell. Night shift.\" He grips your arm. \"The others went down to the Flooded Gallery after the foreman. He came back up for us, but wrong. Cold. Gold in his eyes. He said keep digging.\"\n\nYou send Pell up toward the lift. He promises to tell Marta.",
  on = { flag = "pell", xp = 50 },
  choices = { { t = "Climb down the ladder to the Flooded Gallery", go = "fl1" } } })

-- ===== Chapter 3: The Flooded Gallery =====
page("fl1", { ch = 3, place = "the Flooded Gallery",
  text = "The lantern gutters. Ahead, the tunnel opens on a flooded gallery where old mine carts rust in black water. Something taps on the far wall, slow and patient.\n\nA narrow ledge runs along the left side. On the right, a rope bridge sags over the water. By the door, an old sluice gate holds the water back.",
  choices = {
    { t = "Creep along the ledge", check = { "dex", skill = "acrobatics", diff = "hard" }, ok = "fl_across", fail = "fl_fall" },
    { t = "Cross the rope bridge", check = { "str", skill = "athletics", diff = "easy" }, ok = "fl_across", fail = "fl_fall" },
    { t = "Light the old brazier with your torch", need = "torch", take = { torch = 1 }, go = "fl_brazier" },
    { t = "Look at the sluice gate", go = "sluice" },
  } })
page("fl_brazier", { ch = 3, place = "the Flooded Gallery",
  text = "The brazier roars up. In its light you see pale shapes in the water under the bridge, waiting, and a dry path of fallen beams along the back wall that nobody could see in the dark.",
  on = { xp = 50 },
  choices = { { t = "Take the dry path", go = "fl_across" } } })
page("fl_fall", { ch = 3, place = "the Flooded Gallery",
  text = "Your foot slips and the black water closes over your head, cold enough to stop your heart. You come up choking, and something with long nails grabs your ankle.",
  on = { hurt = "1d4" },
  choices = { { t = "Fight it off", fight = { "ghoul" }, win = "fl_across" } } })
page("sluice", { ch = 3, place = "the Flooded Gallery",
  text = "The sluice gate is iron, green with age, with a brass lock shaped like a lantern. Drain the gallery and you could walk across. But the water has to go somewhere, and the lower tunnels are full of miners.",
  choices = {
    { t = "Open it with the foreman's brass key", need = "key", go = "sluice_key" },
    { t = "Wrench it open by hand", go = "end_drowned" },
    { t = "Leave it", go = "fl1" },
  } })
page("sluice_key", { ch = 3, place = "the Flooded Gallery",
  text = "Harl's key turns, and the gate opens a hand's width at a time: the slow way, the way a foreman would do it, letting the water out into the old sump. The gallery drains to your knees and you walk across.",
  on = { xp = 100, flag = "drained" },
  choices = { { t = "Wade to the far side", go = "fl_across" } } })
page("fl_across", { ch = 3, place = "the pump house", camp = true,
  text = "On the far side stands an old pump house, dry, with a stove and blankets. Miners have been camping here. One is still here: an older man with a bandaged leg and a pick across his knees.\n\n\"Jory,\" he croaks. \"Took you long enough.\"",
  choices = {
    { t = "Give Jory a potion", need = "potion", take = { potion = 1 }, set = "jory", go = "fl_jory", hideIf = "jory" },
    { t = "Ask Jory what happened", go = "fl_talk", hideIf = "heard_jory" },
    { t = "Rest by the stove (long rest)", rest = "long", go = "fl_across" },
    { t = "Go on to the deep gallery", go = "deep" },
  } })
page("fl_jory", { who = "foreman", ch = 3, place = "the pump house",
  text = "Jory drinks and stands, testing the leg. \"I can walk. When the way's clear, I'll bring up whoever's left.\" He hands you his spare torch.",
  on = { give = { torch = 1 }, xp = 50 },
  choices = {
    { t = "Ask Jory what happened", go = "fl_talk", hideIf = "heard_jory" },
    { t = "Back to the stove", go = "fl_across" },
  } })
page("fl_talk", { who = "foreman", ch = 3, place = "the pump house",
  text = "\"Harl went into the wall alone. When he came out he was cold and his eyes were gold, and he told us to keep digging, to dig it out for her. The ones who refused, the water took. The ones who dug...\" He looks away. \"They're still digging.\"",
  on = { flag = "heard_jory" },
  choices = { { t = "Back to the stove", go = "fl_across" } } })
page("deep", { ch = 3, place = "the deep gallery",
  text = "In the deep gallery, two miners swing picks at the rock, over and over, in time with the tapping. Their skin is grey and wet. They turn toward your light together.",
  choices = {
    { t = "Fight", fight = { "zombie", "zombie" }, win = "deep_won" },
    { t = "Slip past along the rails", check = { "dex", skill = "stealth", diff = "medium" }, ok = "deep_past", fail = "deep_seen" },
  } })
page("deep_seen", { ch = 3, place = "the deep gallery",
  text = "A rail rings under your boot. The picks stop. Both of them come for you.",
  choices = { { t = "Fight", fight = { "zombie", "zombie" }, win = "deep_won" } } })
page("deep_won", { ch = 3, place = "the deep gallery",
  text = "They fall, and are only tired men again. You close their eyes. Beyond them the breach: a hole in the rock, and behind it stone as smooth as glass, veined with gold light. Something grey and glistening fills the bottom of the hole.",
  choices = {
    { t = "Fight the grey mass", fight = { "ooze" }, win = "vault1" },
    { t = "Pour lamp oil on it and set it alight", need = "oil", take = { oil = 1 }, go = "ooze_burn" },
  } })
page("deep_past", { ch = 3, place = "the deep gallery",
  text = "You pass behind them along the rails. They never look up. Beyond them, the breach: stone as smooth as glass, veined with gold light. Something grey and glistening fills the bottom of the hole.",
  on = { xp = 100 },
  choices = {
    { t = "Fight the grey mass", fight = { "ooze" }, win = "vault1" },
    { t = "Pour lamp oil on it and set it alight", need = "oil", take = { oil = 1 }, go = "ooze_burn" },
  } })
page("ooze_burn", { ch = 3, place = "the breach",
  text = "The ooze boils and shrinks and slides away into a drain, hissing. The way into the vault is open.",
  on = { xp = 100 },
  choices = { { t = "Step through the breach", go = "vault1" } } })

-- ===== Chapter 4: The Sunglass Vault =====
page("vault1", { ch = 4, place = "the Sunglass Vault",
  text = "A round hall of glass-smooth stone. On an altar in the middle, a heart of amber crystal pulses with weak gold light, like an ember breathing. Ostric Vane kneels at it with tools, prying. Behind him stands a tall man in a foreman's coat, tapping his pick on the wall. Tap. Tap.\n\nHarl Quell turns his head. His eyes are gold.",
  choices = {
    { t = "Call out to Ostric", go = "v_ostric" },
    { t = "Speak to Harl", go = "v_harl" },
    { t = "Sneak to the heart", check = { "dex", skill = "stealth", diff = "hard" }, ok = "v_heart", fail = "v_fight" },
    { t = "Attack Harl", go = "v_fight" },
  } })
page("v_ostric", { ch = 4, place = "the Sunglass Vault",
  text = "\"You! Good.\" Ostric doesn't look up. \"It is dying, and it holds him. Lift it out cleanly and it sleeps, the vault goes dark, and he is free. Or crack it, and the Circle has more power than it has had in three hundred years.\" His tool slips; the heart flares.",
  choices = {
    { t = "Help him lift it out cleanly", check = { "int", skill = "arcana", diff = "medium", advIf = "knows_heart" }, ok = "end_sun", fail = "end_buried" },
    { t = "Tell him to crack it", go = "end_buried" },
    { t = "Turn to Harl instead", go = "v_harl" },
  } })
page("v_harl", { ch = 4, place = "the Sunglass Vault",
  text = "Harl looks at you without knowing you. \"Keep digging,\" he says. \"She needs to be dug out. Keep digging.\" His voice is two voices: a tired man's, and under it something that sings.",
  choices = {
    { t = "Show him his own journal", need = "journal", check = { "wis", skill = "insight", diff = "medium" }, ok = "v_keeper", fail = "v_fight" },
    { t = "Tell him Marta is waiting for him", onlyIf = "lamp", check = { "cha", skill = "persuasion", diff = "hard", advIf = "pell" }, ok = "v_free", fail = "v_fight" },
    { t = "Draw your weapon", go = "v_fight" },
  } })
page("v_keeper", { ch = 4, place = "the Sunglass Vault",
  text = "He reads his own words and the gold in his eyes flickers. \"Marta.\" He sits down hard. \"It needs a keeper. It took me because I was here. I can't leave, not while it burns. Unless someone takes my place.\" He looks at you. \"Or breaks the binding on the altar, and lets me go.\"",
  choices = {
    { t = "Take his place as the keeper", go = "end_keeper" },
    { t = "Break the binding and set him free", go = "v_free" },
  } })
page("v_free", { who = "foreman", ch = 4, place = "the Sunglass Vault",
  text = "Your words, or your hand on the altar, cut whatever held him. The pick falls. The gold drains out of Harl's eyes, and for one moment he is only a tired foreman who smiles at you. Then he is dust, and the tapping stops for good. The heart dims to a sleeping glow.",
  on = { xp = 400 },
  choices = { { t = "Go home", go = "end_relit" } } })
page("v_fight", { ch = 4, place = "the Sunglass Vault",
  text = "Harl's pick becomes a sword in his hand, a foreman's sword black with age. He comes at you without hurry. The heart's light makes the walls burn gold.",
  choices = { { t = "Fight", fight = { "harl" }, win = "v_won" } } })
page("v_heart", { ch = 4, place = "the Sunglass Vault",
  text = "You reach the altar while Harl watches Ostric. The heart is warm in your hands, and lighter than it looks. Everyone in the vault turns to you.",
  choices = {
    { t = "Give it to Ostric, as you promised", onlyIf = "ash", go = "end_sun" },
    { t = "Run to the Brass Hand's shaft", onlyIf = "brass", go = "end_brass" },
    { t = "Put it down and face Harl", go = "v_fight" },
  } })
page("v_won", { ch = 4, place = "the Sunglass Vault",
  text = "Harl falls to one knee. \"Thank you,\" he says in one voice only, and is dust. The tapping stops. The heart flickers on its altar. Ostric is already on his feet, hands out for it.",
  choices = {
    { t = "Let Ostric take the heart", go = "end_sun" },
    { t = "Take it to the Brass Hand", onlyIf = "brass", go = "end_brass" },
    { t = "Leave the heart, seal the vault, go home", go = "end_relit" },
  } })

-- ===== Endings =====
-- 0.56: a hero who lived goes on to book II with everything; one who fell can only make way for a new hero
local AGAIN = { { t = "Continue to book II", go = "_next" }, { t = "Back to the shelf", go = "_shelf" }, { t = "Start a new hero", go = "_new" } }
local FELL = { { t = "Start a new hero", go = "_new" }, { t = "Back to the shelf", go = "_shelf" } }
page("end_relit", { pic = "b1_end_relit", ch = 5, place = "Hollowmere", ending = "relit", on = { gold = 50 },
  text = "THE LANTERN RELIT\n\nYou climb into the dawn with the survivors behind you. Marta lights the first lantern herself, then all of them, and the mine glows gold from the lake to the hills. She pays you fifty gold and the town sings your name in the Copper Kettle for a week.\n\nUnder Hollowmere, the heart sleeps.",
  choices = AGAIN })
page("end_sun", { pic = "b1_end_sun", ch = 5, place = "Hollowmere", ending = "sun",
  text = "A BRIGHTER SUN\n\nOstric lifts the heart out like a newborn and the vault goes dark and quiet. The town is safe. The Ashen Circle is grateful, and the Circle's gratitude is worth a great deal.\n\nBut on the road west, you keep wondering what they will do with a piece of the sun.",
  on = { gold = 30 }, choices = AGAIN })
page("end_brass", { pic = "b1_end_brass", ch = 5, place = "the south shaft", ending = "brass",
  text = "BRASS AND SILENCE\n\nDace weighs the heart, whistles, and pays you more gold than you've seen in your life. Behind you the south shaft comes down in a roar of black powder. No vault, no questions.\n\nThe miners who were still below are never mentioned again. Not by you.",
  on = { gold = 200 }, choices = AGAIN })
page("end_keeper", { pic = "b1_end_keeper", ch = 5, place = "the Sunglass Vault", ending = "keeper",
  text = "KEEPER OF THE DEEP\n\nHarl walks out into the morning, blinking, an old man and a free one. You stay. The heart's song is warm, and you understand it now: not a prison, a duty. The lanterns of Hollowmere will never go dark again while you keep the deep.\n\nSometimes, at night, miners hear you tapping. It is a friendly sound.",
  choices = AGAIN })
page("end_drowned", { pic = "b1_end_drowned", ch = 5, place = "the Flooded Gallery", ending = "drowned",
  text = "THE DROWNED GALLERY\n\nThe gate tears free and the lake comes with it, a black wall of water down every tunnel at once. You hear the tapping stop. Then you hear nothing at all.\n\nHollowmere seals the mine that winter.",
  choices = FELL })
page("end_buried", { pic = "b1_end_buried", ch = 5, place = "the Sunglass Vault", ending = "buried",
  text = "BURIED ALIVE\n\nThe heart cracks with a sound like a bell, and the light pours out of it. Everything it held up comes down: the vault, the gallery, a mile of rock. Ostric's scream is the last thing you hear.\n\nThe Ashen Circle sends another scholar the next spring.",
  choices = FELL })

local NUMBER = {}
for i, id in ipairs(ORDER) do NUMBER[id] = i end

RL.HB_STORY = {
  title = "The Lantern Mine", num = 1, levels = "1-3", maxLevel = 3, next = "aurenth",
  cover = "cover_book1", banners = { "ch_b1_hollowmere", "ch_b1_workings", "ch_b1_flooded", "ch_b1_vault" },
  setting = "The Ember Coast",
  start = "road",
  firstCamp = "inn",
  pages = P,
  order = ORDER,
  number = NUMBER,
  chapters = { "Hollowmere", "The Upper Workings", "The Flooded Gallery", "The Sunglass Vault", "The End" },
  endings = {
    { key = "relit", title = "The Lantern Relit", mood = "triumph" },
    { key = "sun", title = "A Brighter Sun", mood = "triumph" },
    { key = "brass", title = "Brass and Silence", mood = "bitter" },
    { key = "keeper", title = "Keeper of the Deep", mood = "bitter" },
    { key = "drowned", title = "The Drowned Gallery", fatal = true, mood = "dark" },
    { key = "buried", title = "Buried Alive", fatal = true, mood = "dark" },
  },
}
RL.HB.AddBook("lantern", RL.HB_STORY)
