-- 0.44.0: RouteLite's memory. /rlite mem tells how much RouteLite uses, /rlite clean empties its caches and lets the
-- game take the memory back, Settings > Advanced has the same plus a Reload UI button. After a loading screen the
-- game is given a small, gentle clean-up step, and a one-time hint in chat says what to do when the use gets high.
-- Nothing here changes what you see: every cache is rebuilt by itself the next time it is needed.
local ADDON, RL = ...

RL.MEM_HINT_MB = 60          -- above this, one hint in chat per session

-- RouteLite's memory in KB, or nil when the game does not tell
function RL.MemKB()
  local upd = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or UpdateAddOnMemoryUsage
  local get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
  if not get then return nil end
  if upd then pcall(upd) end
  local ok, kb = pcall(get, ADDON or "RouteLite")
  if ok and type(kb) == "number" then return kb end
  return nil
end

function RL.MemLabel(kb)
  kb = kb or RL.MemKB()
  if not kb then return "unknown" end
  if kb >= 1024 then return ("%.1f MB"):format(kb / 1024) end
  return ("%d KB"):format(kb)
end

-- the caches /rlite clean empties: each is a function RouteLite already uses when a setting changes
local CLEARERS = { "DataCacheClear", "StopsClearCache", "QuestExtraClear", "ZoneStatsReset", "ChainShapeClear", "GrindReset" }
-- the cheap ones, also emptied when you change zone
local ZONE_CLEARERS = { "DataCacheClear", "QuestExtraClear" }   -- the route caches already empty on a zone change
RL.MEM_CLEARERS, RL.MEM_ZONE_CLEARERS = CLEARERS, ZONE_CLEARERS

local function Run(list)
  local n = 0
  for _, name in ipairs(list) do
    local fn = RL[name]
    if fn and pcall(fn) then n = n + 1 end
  end
  return n
end

local function Collect(full)
  if full then pcall(collectgarbage, "collect")
  else pcall(collectgarbage, "step", 200) end
end

-- empties the caches and gives the memory back; returns the KB before and after
function RL.MemClean(quiet)
  local before = RL.MemKB()
  if InCombatLockdown and InCombatLockdown() then
    if not quiet then RL.Print("Can't free memory during combat. Try again once the fight is over.") end
    return before, before
  end
  Run(CLEARERS)
  Collect(true)
  local after = RL.MemKB()
  if not quiet then
    if before and after then
      RL.Print(("Freed memory: %s to %s. /reload frees more."):format(RL.MemLabel(before), RL.MemLabel(after)))
    else
      RL.Print("Freed memory. /reload frees more.")
    end
  end
  if RL.SettingsRefresh then RL.SettingsRefresh() end
  return before, after
end

-- how many quests were left out at login (other races and classes), or nil
function RL.MemPruned() return RL.DATA and RL.DATA.pruned end

function RL.MemReport()
  RL.Print("RouteLite uses " .. RL.MemLabel() .. " of memory.")
  local p = RL.MemPruned()
  if p then
    print(("  %d quests of other races and classes are left out (Settings > Advanced keeps them all)."):format(p))
  elseif RouteLiteDB and RouteLiteDB.allQuests then
    print("  Every quest of every race and class is kept (Settings > Advanced).")
  end
  print("  /rlite clean empties RouteLite's caches; /reload starts it fresh.")
end

function RL.MemCommand(arg)
  arg = (arg or ""):lower()
  if arg == "clean" then RL.MemClean() else RL.MemReport() end
end

function RL.MemReload()
  if InCombatLockdown and InCombatLockdown() then RL.Print("Can't reload during combat. Try again once the fight is over."); return end
  if ReloadUI then ReloadUI() end
end

-- Settings > Advanced: keep quests of every race and class (needs a reload to come back)
function RL.AllQuestsOn() return RouteLiteDB and RouteLiteDB.allQuests and true or false end
function RL.AllQuestsToggle()
  RouteLiteDB = RouteLiteDB or {}
  RouteLiteDB.allQuests = (not RouteLiteDB.allQuests) or nil
  RL.Print(RouteLiteDB.allQuests and "Quests for every race and class come back after your next /reload." or
    "Quests of other races and classes will be left out from the next /reload.")
  if RL.SettingsRefresh then RL.SettingsRefresh() end
end

local hinted = false
function RL.MemHintCheck()
  if hinted then return false end
  local kb = RL.MemKB()
  if kb and kb > RL.MEM_HINT_MB * 1024 then
    hinted = true
    RL.Print(("RouteLite is using %s. Type /rlite clean, or /reload, to free it."):format(RL.MemLabel(kb)))
    return true
  end
  return false
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
local zonePending = false
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" then
    -- after a loading screen: a small step now, the hint check a bit later
    C_Timer.After(5, function()
      if not (InCombatLockdown and InCombatLockdown()) then Collect(false) end
      RL.MemHintCheck()
    end)
  elseif not zonePending then
    zonePending = true
    C_Timer.After(10, function()
      zonePending = false
      if InCombatLockdown and InCombatLockdown() then return end
      Run(ZONE_CLEARERS)
      Collect(false)
    end)
  end
end)

-- 0.53: Settings asks first
function RL.MemReloadAsk()
  RL.Confirm("Reload the interface now?", "Reload", function() RL.MemReload() end)
end
