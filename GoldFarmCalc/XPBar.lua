-- The XP bar (from RouteLite's Settings > XP bar): a green part on the game's own XP bar for the quests ready to turn in,
-- and a short line of text: level %, XP to go, quests ready, XP per hour from the farm session, time to level, kills to
-- level, rested. The game's bar is never hidden or changed: a frame of ours is laid over it (mouse off).
-- The text can sit on the bar or anywhere you drag it (Menu > Settings > XP bar > Move the text), and its dark
-- background goes from 0 (none) to 100 (solid).   /gfc xp [on|off|move|lock|bg 0-100|reset]
local _, GF = ...

local DEFAULTS = {
  on = true,          -- the green part and the text
  text = true,        -- the line of text
  pct = true, left = true, ready = true, xph = true, ttl = true, kills = false, rested = false,
  bg = 65,            -- the text's background, 0-100
  size = 12,
  free = false,       -- true: the text sits where you dragged it (pos), not on the bar
  tip = true,         -- extra lines on the bar's tooltip
}
local ORDER = { "pct", "left", "ready", "xph", "ttl", "kills", "rested" }
GF.XP_PARTS = ORDER
GF.XP_PART_LABEL = {
  pct = "Level %", left = "XP to go", ready = "Quests ready to turn in", xph = "XP per hour (farm session)",
  ttl = "Time to level (farm session)", kills = "Kills to level", rested = "Rested XP",
}

local function Opts()
  local db = GF.DB()
  if type(db.xpbar) ~= "table" then db.xpbar = {} end
  return db.xpbar
end
function GF.XPOpt(k)
  local o = Opts()
  if o[k] ~= nil then return o[k] end
  return DEFAULTS[k]
end
function GF.XPSet(k, v)
  Opts()[k] = v
  if GF.XPRefresh then pcall(GF.XPRefresh) end
end
function GF.XPToggle(k) GF.XPSet(k, not GF.XPOpt(k)) end

local function Readable(v)
  if GF.FarmReadable and not GF.FarmReadable(v) then return nil end
  return v
end
local function Num(v) v = Readable(v); return type(v) == "number" and v or nil end

function GF.XPShort(n)
  n = tonumber(n) or 0
  if n >= 1000 then return ("%.1fk"):format(n / 1000) end
  return tostring(math.floor(n + 0.5))
end

local function MaxLevel()
  local m = GetMaxPlayerLevel and Num(GetMaxPlayerLevel())
  return m or 60
end

-- ===== XP per kill: the classic formula (RouteLite Levels.lua) =====
local function ZeroDiff(p)
  if p <= 7 then return 5 elseif p <= 9 then return 6 elseif p <= 11 then return 7 elseif p <= 15 then return 8
  elseif p <= 19 then return 9 elseif p <= 29 then return 11 elseif p <= 39 then return 12 elseif p <= 44 then return 13
  elseif p <= 49 then return 14 elseif p <= 54 then return 15 else return 16 end
end
local function GreyLevel(p)
  if p <= 5 then return 0 elseif p <= 39 then return p - 5 - math.floor(p / 10) else return p - 1 - math.floor(p / 5) end
end
function GF.MobXP(mob, player, elite)
  mob, player = tonumber(mob), tonumber(player)
  if not (mob and player) or player >= MaxLevel() then return 0 end
  local base = player * 5 + 45
  local xp
  if mob >= player then xp = base * (1 + 0.05 * math.min(mob - player, 4))
  elseif mob <= GreyLevel(player) then xp = 0
  else xp = base * (1 - (player - mob) / ZeroDiff(player)) end
  if elite then xp = xp * 2 end
  return math.max(0, math.floor(xp + 0.5))
end

-- kills to gain `remaining` XP at `each` per kill; a kill while rested gives double until the pool is used up
function GF.KillsFor(remaining, each, rested)
  if each <= 0 or remaining <= 0 then return 0 end
  rested = rested or 0
  if remaining <= 2 * rested then return math.ceil(remaining / (2 * each)) end
  local n = math.ceil(rested / each)
  return n + math.ceil(math.max(0, remaining - 2 * n * each) / each)
end

-- ===== Quests ready to turn in =====
local function QuestXP(id)
  if not (GetQuestLogRewardXP and id) then return nil end
  local ok, v = pcall(GetQuestLogRewardXP, id)
  v = ok and Num(v) or nil
  return (v and v > 0) and v or nil
end

-- { total, count, quests = { { id, title, xp } } }
function GF.ReadyQuestXP()
  local out = { total = 0, count = 0, quests = {} }
  local function add(id, title)
    local xp = QuestXP(id)
    if xp then
      out.total, out.count = out.total + xp, out.count + 1
      out.quests[#out.quests + 1] = { id = id, title = title, xp = xp }
    end
  end
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
    local okN, n = pcall(C_QuestLog.GetNumQuestLogEntries)
    for i = 1, (okN and Num(n)) or 0 do
      local ok, info = pcall(C_QuestLog.GetInfo, i)
      if ok and type(info) == "table" and not info.isHeader and info.questID then
        local id = info.questID
        local done = false
        if C_QuestLog.ReadyForTurnIn then local okR, r = pcall(C_QuestLog.ReadyForTurnIn, id); done = okR and r and true or false end
        if not done and C_QuestLog.IsComplete then local okC, c = pcall(C_QuestLog.IsComplete, id); done = okC and c and true or false end
        if done then add(id, info.title) end
      end
    end
  elseif GetNumQuestLogEntries and GetQuestLogTitle then
    local okN, n = pcall(GetNumQuestLogEntries)
    for i = 1, (okN and Num(n)) or 0 do
      local r = { pcall(GetQuestLogTitle, i) }
      -- title, level, tag, isHeader, collapsed, isComplete, frequency, questID
      if r[1] and not r[5] and r[7] == 1 and r[9] then add(r[9], r[2]) end
    end
  end
  return out
end

-- { n, nAfter, each } for a mob of your level; nil at the level cap
function GF.KillsToLevel()
  local level = Num(UnitLevel and UnitLevel("player")) or 1
  local xp, max = Num(UnitXP and UnitXP("player")), Num(UnitXPMax and UnitXPMax("player"))
  if level >= MaxLevel() or not (xp and max and max > 0) then return nil end
  local each = GF.MobXP(level, level, false)
  if each <= 0 then return nil end
  local rested = Num(GetXPExhaustion and GetXPExhaustion()) or 0
  local ready = GF.ReadyQuestXP().total
  return { n = GF.KillsFor(max - xp, each, rested), each = each,
           nAfter = ready > 0 and GF.KillsFor(max - xp - ready, each, rested) or nil }
end

-- XP per hour of the farm session and the seconds to level at that pace (nil while there is no pace yet)
function GF.XPPace()
  local f = GF.FarmDB and GF.FarmDB()
  if not (f and GF.FarmPerHour) then return nil end
  local xph = GF.FarmPerHour(f.s.xp or 0)
  if xph <= 0 then return nil end
  local xp, max = Num(UnitXP and UnitXP("player")), Num(UnitXPMax and UnitXPMax("player"))
  local ttl = (xp and max and max > 0) and (math.max(0, max - xp) / xph * 3600) or nil
  return xph, ttl
end

local function Clock(sec)
  sec = math.max(0, math.floor(sec or 0))
  local h, m = math.floor(sec / 3600), math.floor(sec / 60) % 60
  if h > 0 then return ("%d:%02d"):format(h, m) end
  return ("%dm"):format(m)
end

-- "43%  -  81.3k to go  -  3 ready +12.4k  -  12.3k/h  -  level in 6:35"
function GF.XPText()
  local level = Num(UnitLevel and UnitLevel("player")) or 1
  local xp, max = Num(UnitXP and UnitXP("player")), Num(UnitXPMax and UnitXPMax("player"))
  if level >= MaxLevel() or not (xp and max and max > 0) then return "" end
  local parts = {}
  local O = GF.XPOpt
  if O("pct") then parts[#parts + 1] = ("%d%%"):format(math.floor(xp / max * 100)) end
  if O("left") then parts[#parts + 1] = GF.XPShort(max - xp) .. " to go" end
  if O("ready") then
    local r = GF.ReadyQuestXP()
    if r.count > 0 then parts[#parts + 1] = ("|cff5cc74f%d ready +%s|r"):format(r.count, GF.XPShort(r.total)) end
  end
  local xph, ttl = GF.XPPace()
  if O("xph") and xph then parts[#parts + 1] = ("|cffffd100%s/h|r"):format(GF.XPShort(xph)) end
  if O("ttl") and ttl then parts[#parts + 1] = ("level in |cffffd100%s|r"):format(Clock(ttl)) end
  if O("kills") then
    local k = GF.KillsToLevel()
    if k and k.n then parts[#parts + 1] = ("~%d kills"):format(k.n) end
  end
  if O("rested") then
    local rested = Num(GetXPExhaustion and GetXPExhaustion()) or 0
    if rested > 0 then parts[#parts + 1] = "|cff6f9bffrested " .. GF.XPShort(rested) .. "|r" end
  end
  return table.concat(parts, "  -  ")
end

-- ===== The game's XP bar =====
local function GameXPBar()
  local info, mgr = rawget(_G, "StatusTrackingBarInfo"), rawget(_G, "StatusTrackingBarManager")
  local exp = type(info) == "table" and type(info.BarsEnum) == "table" and info.BarsEnum.Experience
  if exp and type(mgr) == "table" and type(mgr.barContainers) == "table" then
    for _, c in ipairs(mgr.barContainers) do
      local bar = type(c) == "table" and type(c.bars) == "table" and c.bars[exp]
      if type(bar) == "table" and bar.IsVisible and bar:IsVisible() then return bar end
    end
  end
  for _, name in ipairs({ "MainMenuExpBar", "MainMenuBarExpBar" }) do
    local f = rawget(_G, name)
    if type(f) == "table" and f.IsVisible and f:IsVisible() then return f end
  end
  return nil
end
GF.GameXPBar = GameXPBar

local overlay, textFrame, hooked = nil, nil, {}

local function Tooltip(bar)
  if not (GameTooltip and GameTooltip.AddLine) or not GF.XPOpt("tip") then return end
  local r = GF.ReadyQuestXP()
  local xp, max = Num(UnitXP and UnitXP("player")), Num(UnitXPMax and UnitXPMax("player"))
  local level = Num(UnitLevel and UnitLevel("player")) or 1
  if level >= MaxLevel() then return end
  if not GameTooltip:IsShown() then GameTooltip:SetOwner(bar, "ANCHOR_TOP"); GameTooltip:SetText("Experience", 1, 0.82, 0) end
  if r.count > 0 then
    GameTooltip:AddLine(("Ready to turn in: %d quest%s, +%s XP"):format(r.count, r.count == 1 and "" or "s", GF.XPShort(r.total)), 0.36, 0.78, 0.31)
    if xp and max and max > 0 then
      if xp + r.total >= max then GameTooltip:AddLine("Turning them in gives you a level.", 0.36, 0.78, 0.31)
      else GameTooltip:AddLine(("After turning them in: %d%% of the level"):format(math.floor((xp + r.total) / max * 100)), 0.36, 0.78, 0.31) end
    end
  end
  local xph, ttl = GF.XPPace()
  if xph then GameTooltip:AddLine(("Farm session: %s XP per hour%s"):format(GF.XPShort(xph), ttl and (", level in " .. Clock(ttl)) or ""), 1, 0.82, 0) end
  local k = GF.KillsToLevel()
  if k and k.n then
    GameTooltip:AddLine(("To level %d: about %d kills of a level %d mob (%s XP)"):format(level + 1, k.n, level, GF.XPShort(k.each)), 1, 1, 1)
    if k.nAfter then GameTooltip:AddLine(("About %d kills after the turn-ins"):format(k.nAfter), 1, 1, 1) end
  end
  GameTooltip:Show()
end

local function SavePos(self)
  local p, _, rp, x, y = self:GetPoint()
  if type(p) == "string" then Opts().pos = { p, rp, x, y } end
end

local function EnsureText()
  if textFrame then return textFrame end
  textFrame = CreateFrame("Frame", "GoldFarmCalcXPText", UIParent)
  textFrame:SetSize(200, 18)
  textFrame:SetFrameStrata("MEDIUM")
  textFrame:SetClampedToScreen(true)
  textFrame:SetMovable(true)
  textFrame:RegisterForDrag("LeftButton")
  textFrame:SetScript("OnDragStart", function(self) if self.unlocked then self:StartMoving() end end)
  textFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos(self); GF.XPSet("free", true) end)
  textFrame.bg = textFrame:CreateTexture(nil, "BACKGROUND")
  textFrame.bg:SetAllPoints()
  textFrame.edge = textFrame:CreateTexture(nil, "BORDER")      -- a gold outline while it can be moved
  textFrame.edge:SetAllPoints()
  textFrame.text = textFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  textFrame.text:SetPoint("CENTER", 0, 0)
  if textFrame.text.SetShadowOffset then textFrame.text:SetShadowOffset(1, -1) end
  textFrame:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("XP text", 1, 0.82, 0)
    GameTooltip:AddLine("Drag it where you want, then Lock in Menu > Settings > XP bar (or /gfc xp lock).", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  textFrame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  return textFrame
end

-- moving the text: unlocked, it takes the mouse and shows a gold outline; locked, clicks go through it
function GF.XPUnlock(on)
  EnsureText()
  textFrame.unlocked = on and true or false
  if on and not GF.XPOpt("free") then
    -- start from where it is now, so it does not jump
    local okL, l = pcall(textFrame.GetLeft, textFrame)
    local okB, b = pcall(textFrame.GetBottom, textFrame)
    if okL and okB and l and b then
      textFrame:ClearAllPoints(); textFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b); SavePos(textFrame)
    end
    Opts().free = true
  end
  pcall(GF.XPRefresh)
end
function GF.XPUnlocked() return textFrame ~= nil and textFrame.unlocked == true end

-- back on the bar
function GF.XPResetPos()
  local o = Opts()
  o.free, o.pos = nil, nil
  if textFrame then textFrame.unlocked = false end
  pcall(GF.XPRefresh)
end

function GF.XPRefresh()
  local bar = GameXPBar()
  local on = GF.XPOpt("on")
  -- the green part, on the bar
  if bar and on then
    if not hooked[bar] and bar.HookScript then
      hooked[bar] = true
      pcall(bar.HookScript, bar, "OnEnter", function(b) Tooltip(b) end)
    end
    if not overlay then
      overlay = CreateFrame("Frame", "GoldFarmCalcXPOverlay", bar)
      if overlay.EnableMouse then overlay:EnableMouse(false) end
      overlay.fill = overlay:CreateTexture(nil, "OVERLAY")
      overlay.fill:SetColorTexture(0.36, 0.78, 0.31, 0.55)
    end
    if overlay.bar ~= bar then
      overlay.bar = bar
      overlay:SetParent(bar); overlay:ClearAllPoints()
      overlay:SetAllPoints(type(bar.StatusBar) == "table" and bar.StatusBar or bar)
      if overlay.SetFrameLevel and bar.GetFrameLevel then overlay:SetFrameLevel((bar:GetFrameLevel() or 1) + 2) end
    end
    local xp, max = Num(UnitXP and UnitXP("player")), Num(UnitXPMax and UnitXPMax("player"))
    local r = GF.ReadyQuestXP()
    local w = overlay:GetWidth() or 0
    if w <= 0 and bar.GetWidth then w = bar:GetWidth() or 0 end
    local a = (xp and max and max > 0) and math.min(1, xp / max) or 0
    local b = (xp and max and max > 0) and math.min(1, (xp + r.total) / max) or 0
    if r.total > 0 and w > 0 and b > a then
      overlay.fill:ClearAllPoints()
      overlay.fill:SetPoint("TOPLEFT", overlay, "TOPLEFT", a * w, 0)
      overlay.fill:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", a * w, 0)
      overlay.fill:SetWidth(math.max(1, (b - a) * w))
      overlay.fill.from, overlay.fill.to = a, b
      overlay.fill:Show()
    else
      overlay.fill:Hide()
    end
    overlay:Show()
  elseif overlay then
    overlay:Hide()
  end

  -- the text: on the bar, or where you put it
  local text = (on and GF.XPOpt("text")) and GF.XPText() or ""
  if text == "" and not GF.XPUnlocked() then if textFrame then textFrame:Hide() end; return end
  EnsureText()
  local size = tonumber(GF.XPOpt("size")) or 12
  if textFrame.text.GetFont and textFrame.text.SetFont then
    local font = textFrame.text:GetFont()
    pcall(textFrame.text.SetFont, textFrame.text, font or "Fonts\\FRIZQT__.TTF", size, "OUTLINE")
  end
  textFrame.text:SetText(text ~= "" and text or "|cff9d9d9dXP text|r")
  local tw = (textFrame.text.GetStringWidth and textFrame.text:GetStringWidth()) or 0
  if tw <= 0 then tw = #text * 6 end
  textFrame:SetSize(tw + 12, size + 6)
  textFrame:ClearAllPoints()
  local pos = Opts().pos
  if GF.XPOpt("free") and type(pos) == "table" and type(pos[1]) == "string" then
    textFrame:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0)
  elseif bar then
    textFrame:SetPoint("CENTER", bar, "CENTER", 0, 0)
    if textFrame.SetFrameLevel and bar.GetFrameLevel then textFrame:SetFrameLevel((bar:GetFrameLevel() or 1) + 10) end
  else
    textFrame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 60)          -- no game bar to sit on (hidden by another addon)
  end
  local alpha = math.max(0, math.min(100, tonumber(GF.XPOpt("bg")) or 65)) / 100
  textFrame.bg:SetColorTexture(0, 0, 0, alpha)
  textFrame.bg.alpha = alpha
  local unlocked = GF.XPUnlocked()
  textFrame.edge:SetColorTexture(1, 0.82, 0, unlocked and 0.25 or 0)
  if textFrame.EnableMouse then textFrame:EnableMouse(unlocked) end
  textFrame:Show()
end
function GF.XPTextFrame() return textFrame end
function GF.XPOverlay() return overlay end

-- /gfc xp [on|off|move|lock|bg N|size N|reset]
function GF.XPCommand(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local P = GF.Print
  local n = tonumber(arg:match("^bg%s+(%d+)"))
  local sz = tonumber(arg:match("^size%s+(%d+)"))
  if arg == "on" then GF.XPSet("on", true); P("XP bar text on.")
  elseif arg == "off" then GF.XPSet("on", false); P("XP bar text off.")
  elseif arg == "move" or arg == "unlock" then GF.XPUnlock(true); P("Drag the XP text where you want, then /gfc xp lock.")
  elseif arg == "lock" then GF.XPUnlock(false); P("XP text locked.")
  elseif arg == "reset" then GF.XPResetPos(); P("XP text back on the XP bar.")
  elseif n then GF.XPSet("bg", math.max(0, math.min(100, n))); P(("XP text background: %d%%."):format(GF.XPOpt("bg")))
  elseif sz then GF.XPSet("size", math.max(8, math.min(20, sz))); P(("XP text size: %d."):format(GF.XPOpt("size")))
  else P("/gfc xp on | off | move | lock | reset | bg 0-100 | size 8-20") end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP",
                    "UPDATE_EXHAUSTION" }) do pcall(ev.RegisterEvent, ev, e) end
local pending = false
ev:SetScript("OnEvent", function()
  if not (C_Timer and C_Timer.After) then pcall(GF.XPRefresh); return end
  if pending then return end
  pending = true
  C_Timer.After(0.3, function() pending = false; pcall(GF.XPRefresh) end)
end)
-- XP per hour and time to level move with the clock
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(5, function() pcall(GF.XPRefresh) end) end
