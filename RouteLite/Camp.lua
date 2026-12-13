-- 0.48.0: campfire and sleeping bag (WoW Forever's resting features), Settings > Helpers.
--  * Campfire: sitting at a campfire gives "Welcoming Campfire", a one-minute wait before "Camp Benefits" starts. A round
--    icon counts that minute down (a draining ring and m:ss under it). Then, 5 minutes before Camp Benefits ends, a
--    warning in chat.
--  * Sleeping bag: resting in one fills "Well Rested" up to a few percent. While it fills, a round icon shows the
--    percent; when it reaches the target (3% by default, /rlite camp target N) it says so, with a sound, and goes.
-- Auras are read out of combat only (their data can be hidden from addons in combat). Drag an icon to move it.
-- /rlite camp            what RouteLite sees     /rlite camp test   shows both icons for a few seconds
local _, RL = ...

local FIRE_IDS, FIRE_NAME, FIRE_SECONDS = { 1229739 }, "welcoming campfire", 60
local CAMP_IDS, CAMP_NAME, WARN_AT = { 1229741 }, "camp benefits", 300
local BAG_IDS, BAG_NAME = { 429959 }, "well rested"
local BAG_IDLE = 180          -- the percent has not moved for this long: you left the bag, the icon goes

local function Now() return (GetTime and GetTime()) or 0 end
local function Secret(v)
  if not issecretvalue then return false end
  local ok, s = pcall(issecretvalue, v)
  return not ok or s
end

-- the aura you have among the given spell IDs, else by name (lowercase, part of it); nil when none or unreadable
local function FindAura(ids, name)
  if not C_UnitAuras then return nil end
  if C_UnitAuras.GetPlayerAuraBySpellID then
    for _, id in ipairs(ids) do
      local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
      if ok and type(a) == "table" then return a end
    end
  end
  if C_UnitAuras.GetAuraDataByIndex then
    for i = 1, 40 do
      local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
      if not ok or type(a) ~= "table" then break end
      local n = a.name
      if type(n) == "string" and not Secret(n) and n:lower():find(name, 1, true) then return a end
    end
  end
  return nil
end

-- the Well Rested percent: its stacks, else the first percent in its tooltip
local function BagPercent(a)
  local n = a.applications
  if type(n) == "number" and not Secret(n) and n > 0 then return n end
  if C_TooltipInfo and C_TooltipInfo.GetUnitBuffByAuraInstanceID and a.auraInstanceID then
    local ok, data = pcall(C_TooltipInfo.GetUnitBuffByAuraInstanceID, "player", a.auraInstanceID)
    if ok and type(data) == "table" then
      for _, line in ipairs(data.lines or {}) do
        local t = line.leftText
        if type(t) == "string" and not Secret(t) then
          local p = t:match("(%d+)%s*%%")
          if p then return tonumber(p) end
        end
      end
    end
  end
  return nil
end

function RL.CampTarget() return (RouteLiteDB and tonumber(RouteLiteDB.campBagTarget)) or 3 end

-- ===== the round icons =====
local icons = {}
local function Icon(key, tex, x)
  local f = icons[key]
  if f then return f end
  f = CreateFrame("Frame", "RouteLiteCamp_" .. key, UIParent)
  f:SetSize(48, 48); f:SetFrameStrata("MEDIUM")
  local pos = RouteLiteDB and RouteLiteDB.campPos and RouteLiteDB.campPos[key]
  if pos then f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos[1], pos[2]) else f:SetPoint("CENTER", UIParent, "CENTER", x, 180) end
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if RouteLiteDB and self.GetCenter then
      local cx, cy = self:GetCenter()
      if cx then RouteLiteDB.campPos = RouteLiteDB.campPos or {}; RouteLiteDB.campPos[key] = { cx, cy } end
    end
  end)
  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetAllPoints(); f.tex:SetTexture(tex)
  -- a round icon: the game's own circle mask where the client has it
  if f.CreateMaskTexture then
    local ok, m = pcall(f.CreateMaskTexture, f)
    if ok and m then
      m:SetAllPoints(); m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      if f.tex.AddMaskTexture then f.tex:AddMaskTexture(m) end
    end
  end
  f.ring = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
  f.ring:SetAllPoints()
  if f.ring.SetHideCountdownNumbers then f.ring:SetHideCountdownNumbers(true) end
  if f.ring.SetDrawEdge then f.ring:SetDrawEdge(true) end
  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.text:SetPoint("TOP", f, "BOTTOM", 0, -2)
  f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.sub:SetPoint("TOP", f.text, "BOTTOM", 0, -1)
  f:Hide()
  icons[key] = f
  return f
end
RL.CampIcon = function(key) return icons[key] end

-- ===== campfire =====
local fireSeen, warned
local function FireUpdate()
  local f = icons.fire
  if not RL.HelperOn("campfire") then if f then f:Hide() end; return end
  local a = FindAura(FIRE_IDS, FIRE_NAME)
  if a then
    local dur, exp = a.duration, a.expirationTime
    if Secret(dur) or Secret(exp) or type(dur) ~= "number" or dur <= 0 then
      fireSeen = fireSeen or Now()                 -- no timer of its own: one minute from when it showed
      dur, exp = FIRE_SECONDS, fireSeen + FIRE_SECONDS
    end
    local left = exp - Now()
    if left > 0 then
      f = Icon("fire", a.icon or "Interface\\Icons\\Spell_Fire_Fire", -60)
      if f.start ~= exp - dur then f.start = exp - dur; f.ring:SetCooldown(exp - dur, dur) end
      f.exp = exp
      f.text:SetText(RL.Clock and RL.Clock(left) or tostring(math.floor(left)))
      f.sub:SetText("Campfire")
      f:Show()
      return
    end
  else
    fireSeen = nil
  end
  if f then f:Hide() end
end

local function CampWarn()
  if not RL.HelperOn("campfire") then return end
  local a = FindAura(CAMP_IDS, CAMP_NAME)
  if not a or Secret(a.expirationTime) or type(a.expirationTime) ~= "number" or a.expirationTime <= 0 then warned = nil; return end
  local left = a.expirationTime - Now()
  if left <= WARN_AT and left > 0 then
    if warned ~= a.expirationTime then
      warned = a.expirationTime
      RL.Print(("Camp Benefits end in %d minute%s: find a campfire to keep them."):format(math.ceil(left / 60), left > 60 and "s" or ""))
    end
  end
end

-- ===== sleeping bag =====
local bag = { pct = nil, changed = 0, doneAt = nil }
local function BagUpdate()
  local f = icons.bag
  if not RL.HelperOn("sleepbag") then if f then f:Hide() end; return end
  local target = RL.CampTarget()
  local a = FindAura(BAG_IDS, BAG_NAME)
  local pct = a and BagPercent(a) or nil
  local now = Now()
  if pct ~= bag.pct then
    local first = bag.pct == nil
    local rising = pct and bag.pct and pct > bag.pct
    bag.pct = pct
    bag.changed = now
    -- already full at login or when the buff first shows full: nothing to count
    if pct and pct >= target and rising then
      bag.doneAt = now
      RL.Print(("Sleeping bag done: Well Rested %d%%."):format(pct))
      if PlaySound and SOUNDKIT and SOUNDKIT.READY_CHECK then pcall(PlaySound, SOUNDKIT.READY_CHECK) end
    elseif first then
      bag.changed = (pct and pct < target) and now or 0
    end
  end
  if bag.doneAt and now - bag.doneAt < 5 then
    f = Icon("bag", (a and a.icon) or "Interface\\Icons\\INV_Misc_Bag_08", 60)
    f.ring:SetCooldown(0, 0)
    f.text:SetText("|cff40ff40Done!|r"); f.sub:SetText(("Well Rested %d%%"):format(bag.pct or target))
    f:Show()
    return
  end
  bag.doneAt = nil
  if pct and pct < target and now - bag.changed < BAG_IDLE then
    f = Icon("bag", a.icon or "Interface\\Icons\\INV_Misc_Bag_08", 60)
    f.text:SetText(("%d%%"):format(pct)); f.sub:SetText(("Sleeping bag, to %d%%"):format(target))
    f:Show()
    return
  end
  if f then f:Hide() end
end

function RL.CampUpdate()
  if InCombatLockdown and InCombatLockdown() then return end
  pcall(FireUpdate); pcall(CampWarn); pcall(BagUpdate)
end

-- the countdown text moves every half second while an icon is up
local acc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, el)
  acc = acc + (el or 0)
  if acc < 0.5 then return end
  acc = 0
  local f = icons.fire
  if f and f:IsShown() and f.exp then
    local left = f.exp - Now()
    if left <= 0 then RL.CampUpdate() else f.text:SetText(RL.Clock and RL.Clock(left) or tostring(math.floor(left))) end
  end
end)

local ev = CreateFrame("Frame")
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") else ev:RegisterEvent("UNIT_AURA") end
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, unit)
  if event == "UNIT_AURA" and unit and unit ~= "player" then return end
  RL.CampUpdate()
end)
-- Camp Benefits' warning and the bag's idle check need a look now and then, auras or not
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(15, function() RL.CampUpdate() end) end
if RL.HelperListen then RL.HelperListen(function(key) if key == "campfire" or key == "sleepbag" then RL.CampUpdate() end end) end

function RL.CampCommand(arg)
  local sub, val = (arg or ""):match("^%s*(%S*)%s*(.-)$")
  if sub == "target" and tonumber(val) then
    if RouteLiteDB then RouteLiteDB.campBagTarget = math.max(1, math.min(10, math.floor(tonumber(val)))) end
    RL.Print(("Sleeping bag target: %d%%."):format(RL.CampTarget()))
    return
  end
  if sub == "test" then
    local f = Icon("fire", "Interface\\Icons\\Spell_Fire_Fire", -60)
    f.exp = Now() + 15; f.ring:SetCooldown(Now(), 15); f.sub:SetText("Campfire (test)"); f.text:SetText("0:15"); f:Show()
    local b = Icon("bag", "Interface\\Icons\\INV_Misc_Bag_08", 60)
    b.text:SetText("2%"); b.sub:SetText("Sleeping bag (test)"); b:Show()
    if C_Timer then C_Timer.After(15, function() RL.CampUpdate() end) end
    RL.Print("Campfire and sleeping bag icons shown for 15 seconds. Drag them where you want them.")
    return
  end
  if sub == "reset" then
    if RouteLiteDB then RouteLiteDB.campPos = nil end
    for k, f in pairs(icons) do f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", k == "fire" and -60 or 60, 180) end
    RL.Print("Campfire and sleeping bag icons put back in place.")
    return
  end
  local fire, camp, rest = FindAura(FIRE_IDS, FIRE_NAME), FindAura(CAMP_IDS, CAMP_NAME), FindAura(BAG_IDS, BAG_NAME)
  RL.Print(("Campfire wait: %s. Camp Benefits: %s. Well Rested: %s (target %d%%). /rlite camp test | reset | target N"):format(
    fire and "yes" or "no", camp and "yes" or "no", rest and ((BagPercent(rest) or "?") .. "%") or "no", RL.CampTarget()))
end
