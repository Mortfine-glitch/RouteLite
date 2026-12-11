-- Sky Raid: a small shoot-'em-up to pass the time while you craft, with a light roguelite on top.
--   A run is up to 10 waves of winged creatures (whelps, harpies, bats, cave spiders), with a boss at waves 5 and 10.
--   Between two waves you pick 1 boon out of 3 (green common, blue rare, purple epic), reroll them for shards, or skip for a
--   heart. A run ends when your hearts run out or wave 10 falls. The shards it earned buy lasting camp upgrades.
--   Mouse only, and only while the mouse is on the window: move to steer, click (or hold) to shoot. The mouse leaves the
--   window and the game pauses by itself, so your crafting clicks are never caught. Best score and shards per character.
-- The game logic (RL.SR) knows nothing of frames, so it can be driven and checked on its own; the window only draws it.
local _, RL = ...

local SR = {}
RL.SR = SR

-- ===== Rules =====
local W, H = 336, 300               -- the playing field, in pixels
local MAX_WAVE, BOSS_EVERY = 10, 5
local SHIP_Y, SHIP_W, SHIP_H = 14, 24, 14
local FOE_W, FOE_H = 24, 16
local COLS, ROWS = 6, 4
local BOLT_SPEED, FIRE_DELAY = 300, 0.34
local SHOT_SPEED = 130
local MAX_HEARTS = 6
local BOSS_PACE = 40                -- the boss's sweep, pixels a second: a bolt aimed at its middle still lands
local FLASH = 0.1                   -- how long a hit foe flashes white
SR.BOSS_PACE = BOSS_PACE
local REROLL_COST = 10
SR.W, SR.H, SR.MAX_WAVE = W, H, MAX_WAVE

-- the creatures, one row each (top to bottom); colours: body, wings
local KINDS = {
  { key = "whelp", name = "Whelp", body = { 1.0, 0.42, 0.19 }, wing = { 0.45, 0.12, 0.05 }, points = 40 },
  { key = "harpy", name = "Harpy", body = { 0.18, 0.70, 0.77 }, wing = { 0.06, 0.25, 0.28 }, points = 30 },
  { key = "bat", name = "Bat", body = { 0.69, 0.36, 0.84 }, wing = { 0.22, 0.09, 0.30 }, points = 20 },
  { key = "spider", name = "Cave spider", body = { 0.49, 0.78, 0.25 }, wing = { 0.20, 0.32, 0.10 }, points = 10 },
}
SR.KINDS = KINDS

-- the boons: rarity 1 common (green), 2 rare (blue), 3 epic (purple). once = can only be taken one time.
local BOONS = {
  { key = "swift", name = "Swift Shot", rarity = 1, text = "Bolts fly 30% faster." },
  { key = "rapid", name = "Rapid Fire", rarity = 1, text = "You shoot 25% more often." },
  { key = "mend", name = "Mending", rarity = 1, text = "+1 heart now (up to 6)." },
  { key = "frost", name = "Frost Bolts", rarity = 2, text = "A hit slows every foe for 2 s.", once = true },
  { key = "pierce", name = "Piercing", rarity = 2, text = "Bolts go through one more foe." },
  { key = "ward", name = "Ember Ward", rarity = 2, text = "Blocks the first hit of each wave.", once = true },
  { key = "twin", name = "Twin Shot", rarity = 3, text = "Two bolts at once.", once = true },
  { key = "chain", name = "Chain Spark", rarity = 3, text = "Each kill zaps the nearest foe.", once = true },
}
SR.BOONS = BOONS
local BOON_BY_KEY = {}
for _, b in ipairs(BOONS) do BOON_BY_KEY[b.key] = b end
SR.RARITY_COLOR = { "1eff00", "0070dd", "a335ee" }

-- the camp: lasting upgrades bought with shards
local UPGRADES = {
  { key = "hearts", text = "Start with 4 hearts", cost = 30 },
  { key = "reroll", text = "1 free reroll per run", cost = 40 },
  { key = "rare", text = "Rare boons appear more", cost = 60 },
  { key = "twin", text = "Start a run with Twin Shot", cost = 120 },
}
SR.UPGRADES = UPGRADES

-- randomness goes through here, so a check can make it predictable
SR.rand = function(a, b) if a then return math.random(a, b) end return math.random() end

-- ===== Saved per character =====
function SR.DB()
  if not RouteLiteDB then RouteLiteDB = {} end
  local d = RouteLiteDB.skyraid
  if type(d) ~= "table" then d = {}; RouteLiteDB.skyraid = d end
  d.shards = tonumber(d.shards) or 0
  d.best = tonumber(d.best) or 0
  d.bestWave = tonumber(d.bestWave) or 0
  if type(d.upg) ~= "table" then d.upg = {} end
  return d
end

-- ===== One run =====
local s = { phase = "camp" }        -- camp (start / run over), play, boon
SR.state = function() return s end

local function Clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
local function Hit(a, b)
  return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local function BuildCover()
  s.cover = {}
  -- three shelters of 6 x 2 blocks of 6 px
  for i = 0, 2 do
    local x0 = 40 + i * 104
    for cx = 0, 5 do
      for cy = 0, 1 do
        s.cover[#s.cover + 1] = { x = x0 + cx * 6, y = 48 + cy * 6, w = 6, h = 6 }
      end
    end
  end
end

local function StartWave()
  s.foes, s.bolts, s.shots = {}, {}, {}
  s.dir, s.slowUntil, s.zaps, s.sparks = 1, 0, {}, {}
  s.wardUp = (s.boons.ward or 0) > 0
  s.shotClock = 0
  if s.wave % BOSS_EVERY == 0 then
    -- the Ember Drake: one big foe that sweeps the sky and breathes three bolts at a time
    -- 0.37.1: fewer hit points (26 at wave 5, 36 at wave 10) and a slower sweep, so aimed shots land
    local hp = 16 + s.wave * 2
    s.foes[1] = { x = W / 2 - 32, y = H - 70, w = 64, h = 36, kind = 1, hp = hp, maxHp = hp, boss = true }
    s.boss = s.foes[1]
  else
    s.boss = nil
    for r = 1, ROWS do
      for c = 1, COLS do
        s.foes[#s.foes + 1] = { x = 24 + (c - 1) * 40, y = H - 26 - (r - 1) * 26, w = FOE_W, h = FOE_H, kind = r, hp = 1 }
      end
    end
  end
  BuildCover()
  s.waveStart = s.time
end

function SR.NewRun()
  local d = SR.DB()
  s = {
    phase = "play", wave = 1, score = 0, shardsRun = 0, time = 0,
    hearts = d.upg.hearts and 4 or 3, boons = {}, freeRerolls = d.upg.reroll and 1 or 0,
    ship = { x = W / 2 - SHIP_W / 2, y = SHIP_Y, w = SHIP_W, h = SHIP_H }, cool = 0, hurtUntil = 0,
  }
  if d.upg.twin then s.boons.twin = 1 end
  StartWave()
  return s
end

local function FireDelay() return FIRE_DELAY / (1 + 0.25 * (s.boons.rapid or 0)) end
local function BoltSpeed() return BOLT_SPEED * (1 + 0.3 * (s.boons.swift or 0)) end

local function Fire()
  local cx = s.ship.x + SHIP_W / 2
  local pierce = s.boons.pierce or 0
  if (s.boons.twin or 0) > 0 then
    s.bolts[#s.bolts + 1] = { x = cx - 7, y = SHIP_Y + SHIP_H, w = 2, h = 10, pierce = pierce }
    s.bolts[#s.bolts + 1] = { x = cx + 5, y = SHIP_Y + SHIP_H, w = 2, h = 10, pierce = pierce }
  else
    s.bolts[#s.bolts + 1] = { x = cx - 1, y = SHIP_Y + SHIP_H, w = 2, h = 10, pierce = pierce }
  end
  s.cool = FireDelay()
end
SR.Fire = function() if s.phase == "play" then Fire() end end

local EndRun

local function Kill(i)
  local f = table.remove(s.foes, i)
  if f.boss then
    s.score = s.score + 500 + s.wave * 50
    s.shardsRun = s.shardsRun + 10
    s.boss = nil
  else
    s.score = s.score + KINDS[f.kind].points
  end
  return f
end

-- a hit on foe i; returns true when it died
local function Damage(i, bolt)
  local f = s.foes[i]
  if (s.boons.frost or 0) > 0 then s.slowUntil = s.time + 2 end
  f.hp = f.hp - 1
  f.hitAt = s.time
  s.sparks = s.sparks or {}
  while s.sparks[1] and s.time - s.sparks[1].t > 0.5 do table.remove(s.sparks, 1) end
  s.sparks[#s.sparks + 1] = { x = bolt and bolt.x or (f.x + f.w / 2), y = f.y, t = s.time }
  if f.hp > 0 then return false end
  local dead = Kill(i)
  -- Chain Spark: the nearest foe takes a hit too (once per kill, no chain of chains)
  if (s.boons.chain or 0) > 0 and #s.foes > 0 then
    local best, bd
    for j, g in ipairs(s.foes) do
      local d = (g.x - dead.x) ^ 2 + (g.y - dead.y) ^ 2
      if not bd or d < bd then best, bd = j, d end
    end
    local g = s.foes[best]
    s.zaps[#s.zaps + 1] = { x1 = dead.x + dead.w / 2, y1 = dead.y + dead.h / 2, x2 = g.x + g.w / 2, y2 = g.y + g.h / 2, t = s.time }
    g.hp = g.hp - 1
    if g.hp <= 0 then Kill(best) end
  end
  return true
end

local function Hurt()
  if s.time < s.hurtUntil then return end
  if s.wardUp then s.wardUp = false; s.hurtUntil = s.time + 0.6; return end
  s.hearts = s.hearts - 1
  s.hurtUntil = s.time + 1
  if s.hearts <= 0 then EndRun(false) end
end

local function RollBoons()
  local d = SR.DB()
  local w = d.upg.rare and { 45, 40, 15 } or { 60, 30, 10 }
  local offer, taken = {}, {}
  local tries = 0
  while #offer < 3 and tries < 200 do
    tries = tries + 1
    local roll = SR.rand() * 100
    local rarity = (roll < w[1]) and 1 or ((roll < w[1] + w[2]) and 2 or 3)
    local pool = {}
    for _, b in ipairs(BOONS) do
      local usable = b.rarity == rarity and not taken[b.key] and not (b.once and (s.boons[b.key] or 0) > 0)
      if b.key == "mend" and s.hearts >= MAX_HEARTS then usable = false end
      if usable then pool[#pool + 1] = b end
    end
    if #pool > 0 then
      local b = pool[SR.rand(1, #pool)] or pool[1]
      taken[b.key] = true
      offer[#offer + 1] = b
    end
  end
  return offer
end
SR.RollBoons = function() return RollBoons() end

local function WaveCleared()
  s.shardsRun = s.shardsRun + 3 + s.wave
  if s.wave >= MAX_WAVE then EndRun(true); return end
  s.phase = "boon"
  s.offer = RollBoons()
end

EndRun = function(won)
  s.phase = "camp"
  s.over = { won = won, wave = s.wave, score = s.score, shards = s.shardsRun, by = s.boss and "the Ember Drake" or nil }
  local d = SR.DB()
  d.shards = d.shards + s.shardsRun
  if s.score > d.best then d.best = s.score end
  local reached = won and MAX_WAVE or s.wave
  if reached > d.bestWave then d.bestWave = reached end
end
SR.EndRun = function(won) if s.phase ~= "camp" then EndRun(won) end end

-- One step of the game. mx = where the mouse is across the field (nil: the ship stays), firing = button held.
function SR.Step(dt, mx, firing)
  if s.phase ~= "play" then return end
  dt = math.min(dt or 0, 0.1)                 -- a long freeze never teleports anything
  s.time = s.time + dt
  if mx then s.ship.x = Clamp(mx - SHIP_W / 2, 0, W - SHIP_W) end
  s.cool = s.cool - dt
  if firing and s.cool <= 0 then Fire() end

  -- your bolts
  local speed = BoltSpeed()
  for i = #s.bolts, 1, -1 do
    local b = s.bolts[i]
    b.y = b.y + speed * dt
    local gone = b.y > H
    if not gone then
      for j = #s.cover, 1, -1 do
        if Hit(b, s.cover[j]) then table.remove(s.cover, j); gone = true; break end
      end
    end
    if not gone then
      for j = #s.foes, 1, -1 do
        local f = s.foes[j]
        if f and Hit(b, f) then
          Damage(j, b)
          if b.pierce > 0 then b.pierce = b.pierce - 1; b.y = f.y + f.h + 1 else gone = true end
          break
        end
      end
    end
    if gone then table.remove(s.bolts, i) end
  end

  -- the foes move: the pack sweeps side to side and steps down at each edge; the boss only sweeps
  local slow = (s.time < s.slowUntil) and 0.5 or 1
  local pace = (s.boss and BOSS_PACE or (22 + s.wave * 5 + (COLS * ROWS - #s.foes) * 1.6)) * slow
  local dx = s.dir * pace * dt
  local edge = false
  for _, f in ipairs(s.foes) do
    f.x = f.x + dx
    if f.x < 4 or f.x + f.w > W - 4 then edge = true end
  end
  if edge then
    s.dir = -s.dir
    for _, f in ipairs(s.foes) do
      f.x = Clamp(f.x, 4, W - 4 - f.w)
      if not f.boss then f.y = f.y - 10 end
    end
  end
  for _, f in ipairs(s.foes) do
    if f.y < SHIP_Y + SHIP_H + 4 then EndRun(false); return end     -- they reached you
  end

  -- they shoot back: the lowest foe of a random column, or the boss's breath
  s.shotClock = s.shotClock + dt
  local every = s.boss and 1.1 or math.max(0.35, 1.3 - s.wave * 0.08)
  if s.shotClock >= every and #s.foes > 0 then
    s.shotClock = 0
    if s.boss then
      local bx, by = s.boss.x + s.boss.w / 2, s.boss.y
      for _, vx in ipairs({ -50, 0, 50 }) do s.shots[#s.shots + 1] = { x = bx - 2, y = by, w = 4, h = 6, vx = vx } end
    else
      local f = s.foes[SR.rand(1, #s.foes)]
      local low = f
      for _, g in ipairs(s.foes) do if math.abs(g.x - f.x) < 4 and g.y < low.y then low = g end end
      s.shots[#s.shots + 1] = { x = low.x + low.w / 2 - 2, y = low.y, w = 4, h = 6, vx = 0 }
    end
  end
  for i = #s.shots, 1, -1 do
    local p = s.shots[i]
    p.y = p.y - SHOT_SPEED * dt
    p.x = p.x + (p.vx or 0) * dt
    local gone = p.y < -6
    if not gone then
      for j = #s.cover, 1, -1 do
        if Hit(p, s.cover[j]) then table.remove(s.cover, j); gone = true; break end
      end
    end
    if not gone and Hit(p, s.ship) then gone = true; Hurt() end
    if gone then table.remove(s.shots, i) end
    if s.phase ~= "play" then return end
  end
  if #s.foes == 0 then WaveCleared() end
end

-- ===== Between two waves =====
local function NextWave()
  s.wave = s.wave + 1
  s.phase = "play"
  s.offer = nil
  StartWave()
end

function SR.Pick(i)
  if s.phase ~= "boon" or not (s.offer and s.offer[i]) then return false end
  local b = s.offer[i]
  if b.key == "mend" then s.hearts = math.min(MAX_HEARTS, s.hearts + 1)
  else s.boons[b.key] = (s.boons[b.key] or 0) + 1 end
  NextWave()
  return true
end

-- a reroll is free while the camp's free reroll lasts, then it costs shards from your saved ones
function SR.RerollCost() return (s.freeRerolls or 0) > 0 and 0 or REROLL_COST end
function SR.Reroll()
  if s.phase ~= "boon" then return false end
  local d = SR.DB()
  if (s.freeRerolls or 0) > 0 then s.freeRerolls = s.freeRerolls - 1
  elseif d.shards + s.shardsRun >= REROLL_COST then
    -- the shards of this run are spent first, then the saved ones
    local fromRun = math.min(s.shardsRun, REROLL_COST)
    s.shardsRun = s.shardsRun - fromRun
    d.shards = d.shards - (REROLL_COST - fromRun)
  else
    return false
  end
  s.offer = RollBoons()
  return true
end
function SR.Skip()
  if s.phase ~= "boon" then return false end
  s.hearts = math.min(MAX_HEARTS, s.hearts + 1)
  NextWave()
  return true
end

-- ===== The camp =====
function SR.Buy(key)
  local d = SR.DB()
  for _, u in ipairs(UPGRADES) do
    if u.key == key then
      if d.upg[key] then return false, "owned" end
      if d.shards < u.cost then return false, "shards" end
      d.shards = d.shards - u.cost
      d.upg[key] = true
      return true
    end
  end
  return false, "unknown"
end

-- ===== The window =====
local win, field, overlay, pool, used
local paused, firing = true, false
local hud, hint, btnA, btnB, cards, campRows, msgTitle, msgBody, bossText

local function Tex(x, y, w, h, r, g, b, a)
  used = used + 1
  local t = pool[used]
  if not t then
    t = field:CreateTexture(nil, "ARTWORK")
    pool[used] = t
  end
  t:ClearAllPoints()
  t:SetPoint("BOTTOMLEFT", field, "BOTTOMLEFT", x, y)
  t:SetSize(math.max(1, w), math.max(1, h))
  t:SetColorTexture(r, g, b, a or 1)
  t:Show()
  return t
end

-- a creature from a few flat pieces: wings, body, two yellow eyes (a boss is drawn twice as big, with horns)
local function DrawFoe(f)
  local k = KINDS[f.kind]
  local sx, sy = f.w / FOE_W, f.h / FOE_H
  local flap = (math.floor(s.time * 4) % 2 == 0) and 0 or 2 * sy
  local wr, wg, wb = k.wing[1], k.wing[2], k.wing[3]
  local br, bg, bb = k.body[1], k.body[2], k.body[3]
  if f.hitAt and s.time - f.hitAt < FLASH then          -- just hit: a white flash
    wr, wg, wb, br, bg, bb = 1, 1, 1, 1, 0.95, 0.85
  end
  if f.kind == 4 then
    -- the spider: legs instead of wings
    for i = 0, 2 do
      Tex(f.x, f.y + (3 + i * 4) * sy, 7 * sx, 1.5 * sy, br, bg, bb)
      Tex(f.x + 17 * sx, f.y + (3 + i * 4) * sy, 7 * sx, 1.5 * sy, br, bg, bb)
    end
  else
    Tex(f.x, f.y + 5 * sy + flap, 9 * sx, 6 * sy, wr, wg, wb)
    Tex(f.x + 15 * sx, f.y + 5 * sy + flap, 9 * sx, 6 * sy, wr, wg, wb)
  end
  Tex(f.x + 7 * sx, f.y + 2 * sy, 10 * sx, 12 * sy, br, bg, bb)
  if f.kind == 3 then                                       -- the bat's ears
    Tex(f.x + 7 * sx, f.y + 14 * sy, 2 * sx, 2 * sy, br, bg, bb)
    Tex(f.x + 15 * sx, f.y + 14 * sy, 2 * sx, 2 * sy, br, bg, bb)
  end
  if f.boss then                                            -- horns
    Tex(f.x + 7 * sx, f.y + 14 * sy, 2 * sx, 3 * sy, 1, 0.75, 0.3)
    Tex(f.x + 15 * sx, f.y + 14 * sy, 2 * sx, 3 * sy, 1, 0.75, 0.3)
  end
  Tex(f.x + 9 * sx, f.y + 9 * sy, 2 * sx, 2 * sy, 1, 0.9, 0.4)
  Tex(f.x + 13 * sx, f.y + 9 * sy, 2 * sx, 2 * sy, 1, 0.9, 0.4)
end

local function DrawShip()
  local x, y = s.ship.x, s.ship.y
  local blink = s.time < s.hurtUntil and (math.floor(s.time * 10) % 2 == 0)
  if blink then return end
  Tex(x, y, SHIP_W, 4, 0.88, 0.69, 0.25)
  Tex(x + 5, y + 4, SHIP_W - 10, 5, 0.88, 0.69, 0.25)
  Tex(x + 10, y + 9, 4, 6, 1, 0.88, 0.54)
  if s.wardUp then Tex(x - 3, y - 3, SHIP_W + 6, 1, 1, 0.72, 0.25, 0.8); Tex(x - 3, y + SHIP_H + 2, SHIP_W + 6, 1, 1, 0.72, 0.25, 0.8) end
end

local function ShowOverlay(kind)
  for _, c in ipairs(cards) do c:Hide() end
  for _, r in ipairs(campRows) do r:Hide() end
  msgTitle:SetText(""); msgBody:SetText("")
  if not kind then overlay:Hide(); return end
  overlay:Show()
end

local function RarityText(b)
  return ("|cff%s%s|r"):format(SR.RARITY_COLOR[b.rarity], b.name)
end

local function Draw()
  if not win then return end
  used = 0
  local d = SR.DB()
  if s.phase == "play" or s.phase == "boon" then
    hud:SetText(("Wave |cffffffff%d|r/%d   Score |cffffffff%d|r   |cffffd100Shards %d|r   |cffff4040Hearts %d|r"):format(
      s.wave, MAX_WAVE, s.score, d.shards + s.shardsRun, s.hearts))
  else
    hud:SetText(("Best |cffa335eewave %d|r   Score |cffffffff%d|r   |cffffd100Shards %d|r"):format(d.bestWave, d.best, d.shards))
  end
  if s.phase == "play" then
    for _, c in ipairs(s.cover or {}) do Tex(c.x, c.y, c.w, c.h, 0.17, 0.55, 0.54, 0.85) end
    for _, f in ipairs(s.foes) do DrawFoe(f) end
    if s.boss then
      -- the boss's health: a wide bar along the top, with its name and hit points on it
      Tex(W / 2 - 100, H - 14, 200, 10, 0.25, 0.08, 0.04)
      Tex(W / 2 - 100, H - 14, 200 * s.boss.hp / s.boss.maxHp, 10, 1, 0.42, 0.19)
      if s.boss.hitAt and s.time - s.boss.hitAt < FLASH then Tex(W / 2 - 100, H - 14, 200, 10, 1, 1, 1, 0.35) end
    end
    if bossText then
      bossText:SetText(s.boss and ("Ember Drake  %d / %d"):format(s.boss.hp, s.boss.maxHp) or "")
    end
    for _, k in ipairs(s.sparks or {}) do              -- where a bolt struck: a small burst
      local age = s.time - k.t
      if age < 0.15 then
        local r = 3 + age * 40
        Tex(k.x - r, k.y - 1, r * 2, 2, 1, 0.9, 0.5, 1 - age / 0.15)
        Tex(k.x - 1, k.y - r / 2, 2, r, 1, 0.9, 0.5, 1 - age / 0.15)
      end
    end
    for _, b in ipairs(s.bolts) do Tex(b.x, b.y, b.w, b.h, 0.56, 0.85, 1) end
    for _, p in ipairs(s.shots) do Tex(p.x, p.y, p.w, p.h, 0.49, 1, 0.35) end
    for _, z in ipairs(s.zaps or {}) do
      if s.time - z.t < 0.15 then Tex(math.min(z.x1, z.x2), math.min(z.y1, z.y2), math.abs(z.x2 - z.x1) + 2, 2, 0.84, 0.55, 1) end
    end
    DrawShip()
  end
  if bossText and s.phase ~= "play" then bossText:SetText("") end
  for i = used + 1, #pool do pool[i]:Hide() end

  -- what sits over the field, and the two buttons at the bottom
  if s.phase == "play" then
    if paused then
      ShowOverlay("pause")
      msgTitle:SetText("Paused"); msgBody:SetText("Put the mouse back on the window to carry on.")
    else
      ShowOverlay(nil)
    end
    hint:SetText("Click or hold: fire")
    btnA:SetText("Give up"); btnA:Show(); btnB:Hide()
  elseif s.phase == "boon" then
    ShowOverlay("boon")
    msgTitle:SetText(("Wave %d cleared. Choose a boon"):format(s.wave))
    for i, c in ipairs(cards) do
      local b = s.offer and s.offer[i]
      if b then
        c.name:SetText(RarityText(b)); c.desc:SetText(b.text); c:Show()
      end
    end
    hint:SetText((s.wave + 1) % BOSS_EVERY == 0 and "Next: a boss wave" or ("Next: wave " .. (s.wave + 1)))
    local cost = SR.RerollCost()
    btnA:SetText(cost == 0 and "Reroll (free)" or ("Reroll (" .. cost .. ")")); btnA:Show()
    btnB:SetText("Skip: +1 heart"); btnB:Show()
  else
    ShowOverlay("camp")
    local o = s.over
    if o then
      msgTitle:SetText(o.won and "|cff40ff40The sky is yours!|r" or ("Fallen on wave %d"):format(o.wave))
      msgBody:SetText(("Score %d, +%d shards this run."):format(o.score, o.shards))
    else
      msgTitle:SetText("Sky Raid")
      msgBody:SetText("10 waves, a boss at 5 and 10. A boon after each wave.")
    end
    for i, r in ipairs(campRows) do
      local u = UPGRADES[i]
      local owned = d.upg[u.key]
      r.key = u.key
      r:SetText(owned and (u.text .. ": owned") or ("%s: %d shards"):format(u.text, u.cost))
      if r.SetEnabled then r:SetEnabled(not owned and d.shards >= u.cost) end
      r:Show()
    end
    hint:SetText("Spend your shards")
    btnA:SetText("New run"); btnA:Show(); btnB:Hide()
  end
end
SR.Draw = Draw

local function MouseX()
  if not (field and GetCursorPosition and field.GetLeft) then return nil end
  local left = field:GetLeft()
  if not left then return nil end
  local x = GetCursorPosition()
  local scale = (field.GetEffectiveScale and field:GetEffectiveScale()) or 1
  return x / scale - left
end

local function Hovered()
  if not (win and win.IsMouseOver) then return false end
  return win:IsMouseOver() and true or false
end

local function OnUpdate(_, elapsed)
  if s.phase == "play" then
    local wasPaused = paused
    paused = not Hovered()
    if paused then
      firing = false
      if not wasPaused then Draw() end          -- draw the "Paused" sign once, then nothing moves
      return
    end
    SR.Step(elapsed, MouseX(), firing)
    Draw()                                     -- the other screens are drawn when something changes, not every frame
  end
end
SR.OnUpdate = OnUpdate

local function Build()
  win = CreateFrame("Frame", "RouteLiteGame", UIParent, "BackdropTemplate")
  win:SetSize(W + 24, H + 88)
  win:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  win:SetFrameStrata("DIALOG")
  if RL.PanelBind then RL.PanelBind("skyraid", win) end
  if RL.Style then RL.Style(win, 0.95) end
  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -8); title:SetText("Sky Raid"); title:SetTextColor(1, 0.82, 0.2)
  hud = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hud:SetPoint("TOPLEFT", 12, -28); hud:SetWidth(W); hud:SetJustifyH("LEFT"); hud:SetWordWrap(false)

  field = CreateFrame("Frame", nil, win)
  field:SetSize(W, H); field:SetPoint("TOPLEFT", 12, -46)
  bossText = field:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bossText:SetPoint("TOP", field, "TOP", 0, -1); bossText:SetWidth(200); bossText:SetJustifyH("CENTER"); bossText:SetWordWrap(false)
  field:EnableMouse(true)
  if field.SetClipsChildren then pcall(field.SetClipsChildren, field, true) end
  local bg = field:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(field); bg:SetColorTexture(0.047, 0.059, 0.078, 1)
  field:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" or button == nil then firing = true; if s.phase == "play" and not paused then SR.Fire() end end
  end)
  field:SetScript("OnMouseUp", function() firing = false end)
  pool, used = {}, 0

  -- over the field: the pause sign, the three boon cards, the camp
  overlay = CreateFrame("Frame", nil, field)
  overlay:SetAllPoints(field)
  if overlay.SetFrameLevel and field.GetFrameLevel then overlay:SetFrameLevel(field:GetFrameLevel() + 5) end
  local shade = overlay:CreateTexture(nil, "BACKGROUND")
  shade:SetAllPoints(overlay); shade:SetColorTexture(0, 0, 0, 0.55)
  msgTitle = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  msgTitle:SetPoint("TOP", 0, -18); msgTitle:SetWidth(W - 20); msgTitle:SetWordWrap(false)
  msgBody = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  msgBody:SetPoint("TOP", 0, -44); msgBody:SetWidth(W - 30); msgBody:SetWordWrap(true)

  cards = {}
  for i = 1, 3 do
    local c = CreateFrame("Button", nil, overlay, "BackdropTemplate")
    c:SetSize(100, 120); c:SetPoint("TOPLEFT", 9 + (i - 1) * 109, -80)
    if RL.Style then RL.Style(c, 0.95) end
    c.name = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    c.name:SetPoint("TOP", 0, -12); c.name:SetWidth(92); c.name:SetWordWrap(true)
    c.desc = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.desc:SetPoint("TOP", 0, -46); c.desc:SetWidth(88); c.desc:SetWordWrap(true)
    c:SetScript("OnClick", function() SR.Pick(i); Draw() end)
    c:Hide()
    cards[i] = c
  end
  campRows = {}
  for i = 1, #UPGRADES do
    local r = CreateFrame("Button", nil, overlay, "UIPanelButtonTemplate")
    r:SetSize(W - 40, 22); r:SetPoint("TOP", 0, -84 - (i - 1) * 28)
    local fs = r.GetFontString and r:GetFontString()
    if fs and fs.SetWidth then fs:SetWidth(W - 52) end
    r:SetScript("OnClick", function(self) SR.Buy(self.key); Draw() end)
    if RL.AddTooltip then RL.AddTooltip(r, "Camp upgrade", "Bought once with shards, kept for every run of this character.") end
    r:Hide()
    campRows[i] = r
  end

  hint = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOMLEFT", 12, 13); hint:SetWidth(W - 218); hint:SetJustifyH("LEFT"); hint:SetWordWrap(false)
  btnB = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  btnB:SetSize(110, 20); btnB:SetPoint("BOTTOMRIGHT", -12, 9)
  btnA = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  btnA:SetSize(100, 20); btnA:SetPoint("BOTTOMRIGHT", -126, 9)
  btnA:SetScript("OnClick", function()
    if s.phase == "play" then SR.EndRun(false)
    elseif s.phase == "boon" then SR.Reroll()
    else SR.NewRun(); paused = true end
    Draw()
  end)
  btnB:SetScript("OnClick", function() if s.phase == "boon" then SR.Skip() end; Draw() end)

  win:SetScript("OnUpdate", OnUpdate)
  win:SetScript("OnHide", function() firing = false; paused = true end)
  win:Hide()
end

function SR.Frame() return win end
function SR.Field() return field end
function SR.SetPaused(v) paused = v and true or false end
function SR.IsPaused() return paused end

function RL.GameToggle()
  if not win then Build() end
  if win:IsShown() then win:Hide() else win:Show(); Draw() end
end
function RL.GameFrame() return win end

-- /rlite game [new|reset]
function RL.GameCommand(arg)
  arg = (arg or ""):lower()
  if arg == "reset" then
    if RouteLiteDB then RouteLiteDB.skyraid = nil end
    s = { phase = "camp" }
    RL.Print("Sky Raid: shards, best score and camp upgrades reset.")
    if win then Draw() end
    return
  end
  if not win then Build() end
  if arg == "new" then SR.NewRun(); win:Show(); Draw(); return end
  RL.GameToggle()
end
