"""Hero Book balance check (0.56): plays a book many times with random choices and a simple fight policy per class,
then prints how often heroes fall, in which fights, which endings come up and the level at the last chapter.
usage (from tests/): python3 tools/hbsim.py [book] [runs per class]   book = lantern | aurenth (ready-made hero)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
book = sys.argv[1] if len(sys.argv) > 1 else "aurenth"
runs = int(sys.argv[2]) if len(sys.argv) > 2 else 400
sys.argv = sys.argv[:1]
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN")
out = lua("""(function(book, runs)
local HB = RL.HB
math.randomseed(56)
HB.rand = function(n) return math.random(n) end
local stats = {}
local function add(t, k, n) t[k] = (t[k] or 0) + (n or 1) end
local function fightPolicy(h)
  local acts = {}
  for _, a in ipairs(HB.FightActions(h)) do if not a.off then acts[a.key] = true end end
  if acts.shake then return 'shake' end
  if h.hp < h.maxhp * 0.3 and acts.potion then return 'potion' end
  local f = h.fight
  local foe = HB.Target(f)
  local alive = 0; for _, x in ipairs(f.foes) do if x.hp > 0 then alive = alive + 1 end end
  local big = HB.MONSTERS[foe.key].boss or foe.hp >= 30
  if h.cls == 'fighter' then
    if acts.wind and h.hp < h.maxhp * 0.5 then return 'wind' end
    if acts.surge and big then return 'surge' end
    return 'attack'
  elseif h.cls == 'wizard' then
    if acts.fireball and (alive > 1 or big) then return 'fireball' end
    if acts.ray and big then return 'ray' end
    if acts.missile and (big or foe.hp >= 15) and (h.slots or 0) > 1 then return 'missile' end
    if acts.shield and h.hp < h.maxhp * 0.5 and (h.slots or 0) > 0 then return 'shield' end
    return 'firebolt'
  else
    return 'hide'
  end
end
local per = {}
for _, cls in ipairs({ 'fighter', 'wizard', 'rogue' }) do
  local S = { runs = 0, falls = 0, done = 0, stuck = 0, endings = {}, lostTo = {}, fights = {}, lvlAtCrown = {}, potions = 0, steps = 0 }
  per[cls] = S
  for r = 1, runs do
    RouteLiteDB.herobook = nil
    local h
    if book == 'lantern' then h = HB.NewHero('Sim', cls) else h = HB.ReadyHero(cls, book, 'Sim') end
    S.runs = S.runs + 1
    local steps = 0
    while not h.ended and steps < 600 do
      steps = steps + 1
      if h.asi then HB.ChooseAsi(h, 'main') end
      if h.fight then
        local key = fightPolicy(h)
        if key == 'potion' then S.potions = S.potions + 1 end
        local fk = h.fight.foes[1].key
        local res = HB.FightAct(h, key)
        if res == 'lost' then S.falls = S.falls + 1; add(S.lostTo, fk) end
        if res == 'won' or res == 'lost' or res == 'fled' then add(S.fights, fk .. ':' .. res) end
      else
        if h.page == 'crown1' or h.page == 'v_fight' then local k = h.page .. ' L' .. h.lvl; add(S.lvlAtCrown, k) end
        -- a short rest when hurt and dice are left; a long rest is a choice like the others
        if h.hp < h.maxhp * 0.5 and (h.hitDice or 0) > 0 then HB.ShortRest(h) end
        local list = HB.Choices(h)
        local open, fresh = {}, {}
        for _, it in ipairs(list) do
          local ch = it.ch
          if HB.ChoiceOpen(h, ch) and not (ch.go and ch.go:sub(1, 1) == '_') then
            open[#open + 1] = it.i
            local tgt = ch.go or ch.ok or ch.win
            if ch.rest and (h.hp < h.maxhp * 0.6 or (h.cls == 'wizard' and (h.slots or 0) < 2)) then fresh[#fresh + 1] = it.i
            elseif tgt and not h.seen[tgt] and not ch.rest then fresh[#fresh + 1] = it.i end
          end
        end
        -- at a camp, a tired hero sleeps first (as a player would after waking there)
        local tired = h.hp < h.maxhp * 0.6 or (h.cls == 'wizard' and (h.slots or 0) < 2)
        for _, it in ipairs(list) do if it.ch.rest and tired then fresh = { it.i } end end
        local pool = #fresh > 0 and fresh or open
        if #pool == 0 then break end
        HB.Choose(h, pool[math.random(#pool)])
      end
    end
    S.steps = S.steps + steps
    if h.ended then S.done = S.done + 1; add(S.endings, h.ended) else S.stuck = S.stuck + 1 end
  end
end
local lines = {}
for _, cls in ipairs({ 'fighter', 'wizard', 'rogue' }) do
  local S = per[cls]
  local function dump(t) local k = {}; for a, n in pairs(t) do k[#k + 1] = a .. '=' .. n end; table.sort(k); return table.concat(k, ' ') end
  lines[#lines + 1] = ('%s: %d runs, %d finished, %d stuck, falls %.2f per run, potions %.1f, steps %.0f'):format(cls, S.runs, S.done, S.stuck, S.falls / S.runs, S.potions / S.runs, S.steps / S.runs)
  lines[#lines + 1] = '  endings: ' .. dump(S.endings)
  lines[#lines + 1] = '  falls to: ' .. dump(S.lostTo)
  lines[#lines + 1] = '  fights: ' .. dump(S.fights)
  lines[#lines + 1] = '  level at the last chapter: ' .. dump(S.lvlAtCrown)
end
return table.concat(lines, '\\n')
end)""")(book, runs)
print(out)
