-- Helpers (0.39): small things that help while you quest, each with its own on / off line in the Helpers window
-- (Menu > Helpers, or /rlite helpers). Ideas from Polestar (GPLv3); the code is RouteLite's own.
--   xpbar     quest XP ready to turn in, painted on the game's own XP bar (the bar itself is never hidden or changed)
--   tips      quest lines on mob and item tooltips              plates   a star on the nameplate of a mob a quest needs
--   sell      sell grey items at a merchant                     repair   repair at a merchant that can
--   restock   top up the items you listed (/rlite restock)      warn     warn when a quest item is sold or deleted
--   timed     countdown on timed quests                         rares    alert when a rare or a treasure is near
--   ahtips    auction house price on item tooltips (0.40)       ahsell   fill the auction house sell price (0.40)
-- Shift held when a merchant opens skips sell, repair and restock.
local _, RL = ...

local DEFAULTS = { xpbar = true, tips = true, giver = true, plates = true, sell = true, repair = true, restock = true, warn = true,
                   timed = true, rares = true, rareSound = true, rareMap = true, gear = true, ahtips = true, ahsell = true,
                   campfire = true, sleepbag = true, disenchant = true }
local ORDER = { "xpbar", "tips", "giver", "plates", "sell", "repair", "restock", "warn", "timed", "rares", "rareSound", "rareMap", "gear", "disenchant", "campfire", "sleepbag", "ahtips", "ahsell" }
local LABEL = {
  xpbar = "Quest XP on the game's XP bar", tips = "Quest lines on mob and item tooltips",
  giver = "Quest preview on quest givers",
  plates = "Star on quest mobs' nameplates", sell = "Sell grey items at merchants", repair = "Repair at merchants",
  restock = "Restock your list at merchants", warn = "Warn when a quest item is sold or deleted",
  timed = "Countdown on timed quests", rares = "Alert when a rare or treasure is near", rareSound = "   Play a sound with the rare alert", rareMap = "Forever's rares on the world map", gear = "New and changed items on tooltips",
  ahtips = "Auction house price on item tooltips", ahsell = "Fill the auction house sell price",
  campfire = "Campfire countdown", sleepbag = "Sleeping bag progress",
  disenchant = "Disenchant results on tooltips",
}
local TIP = {
  xpbar = "A green part on the game's own XP bar shows the XP of the quests in your log that are ready to turn in. Hover the bar for the numbers. The game's bar is never hidden or changed.",
  tips = "Hover a mob or an item: the quests of your log that need it, and how many are left.",
  giver = "Hover an NPC: the quests you can take from them (!), the ones you turn in to them (?), and how many open later. Hold Shift for what the first one has you do.",
  plates = "A small gold star on the nameplate of every mob a quest of your log still needs.",
  sell = "When a merchant opens, every grey item in your bags is sold. Hold Shift to skip.",
  repair = "When a merchant that repairs opens, your gear is repaired if you have the money. Hold Shift to skip.",
  restock = "Tops up the items you listed, to the amount you set: /rlite restock [item] 200. /rlite restock lists them.",
  warn = "Sold an item a quest still needs? RouteLite offers to buy it back. Deleting one: the game's box says which quest needs it.",
  timed = "The time left on a timed quest, in RouteLite's tracker, with a warning in chat at 5 and 1 minute.",
  rares = "A small box when a rare mob or a treasure shows up on the minimap or on a nameplate. Click it to put the arrow on it.",
  rareSound = "Plays a short sound with the rare alert.",
  disenchant = "Only if you know Enchanting: green, blue and purple armor and weapons say what disenchanting them gives. Hold Shift for the chances.",
  gear = "Item tooltips say when an item is new in Forever or what Forever changed since Classic Era, and which vendor sells it.",
  rareMap = "A skull where each rare of Forever can stand, with its level, respawn time and best loot on hover. Click it to point the arrow there.",
  campfire = "Sit at a campfire: a round icon counts down the minute until its benefits start, then warns you in chat 5 minutes before they end.",
  sleepbag = "Rest in a sleeping bag: a round icon shows your Well Rested percent filling up, and says when it reaches 3%.",
  ahtips = "The price of the latest auction house scan, on one line. Hold Shift: what your stack, everything you own and a full stack are worth.",
  ahsell = "Old auction house only: when you put an item in the sell box, its price is set to the cheapest buyout seen minus 1 copper. The newer auction house (WoW Forever) already suggests the cheapest price by itself.",
}

function RL.HelperOn(key)
  local h = RouteLiteDB and RouteLiteDB.helpers
  if h and h[key] ~= nil then return h[key] and true or false end
  return DEFAULTS[key] and true or false
end

function RL.HelperSet(key, on)
  if not RouteLiteDB or DEFAULTS[key] == nil then return end
  RouteLiteDB.helpers = RouteLiteDB.helpers or {}
  RouteLiteDB.helpers[key] = on and true or false
  if RL.HelpersChanged then RL.HelpersChanged(key) end
end

function RL.HelperToggle(key) RL.HelperSet(key, not RL.HelperOn(key)) end

local listeners = {}
function RL.HelperListen(fn) listeners[#listeners + 1] = fn end
function RL.HelpersChanged(key)
  for _, fn in ipairs(listeners) do pcall(fn, key) end
  if RL.WindowRefresh then RL.WindowRefresh("helpers") end
end

local function HelperLines()
  local lines = { { text = "|cffffd100Click a line to turn it on or off.|r" } }
  for _, key in ipairs(ORDER) do
    local on = RL.HelperOn(key)
    lines[#lines + 1] = {
      text = LABEL[key], right = on and "|cff40ff40on|r" or "|cff9d9d9doff|r",
      onClick = function() RL.HelperToggle(key) end, tip = { LABEL[key]:gsub("^%s+", ""), TIP[key] },
    }
  end
  local n = 0
  for _ in pairs((RouteLiteDB and RouteLiteDB.restock) or {}) do n = n + 1 end
  lines[#lines + 1] = { text = ("|cff9d9d9dRestock list: %d item%s (/rlite restock)|r"):format(n, n == 1 and "" or "s") }
  return lines
end

-- 0.41: the helpers for the Settings window: { key, label, tip } in order
function RL.HelperList()
  local out = {}
  for _, key in ipairs(ORDER) do out[#out + 1] = { key = key, label = LABEL[key], tip = TIP[key] } end
  return out
end

function RL.HelpersOpen()
  if RL.WindowOpen then return RL.WindowOpen("helpers", "Helpers", HelperLines) end
end

-- /rlite helpers [name on|off]
function RL.HelpersCommand(arg)
  arg = (arg or ""):lower()
  local key, v = arg:match("^(%S+)%s+(%S+)$")
  if key and DEFAULTS[key] ~= nil and (v == "on" or v == "off") then
    RL.HelperSet(key, v == "on")
    RL.Print(("%s: %s."):format(LABEL[key]:gsub("^%s+", ""), v))
    return
  end
  RL.HelpersOpen()
end

-- ===== Readable values =====
-- Forever can hand addons "secret" values; one of those reads as unknown here.
local function Readable(v)
  if v == nil then return nil end
  if issecretvalue then
    local ok, secret = pcall(issecretvalue, v)
    if not ok or secret then return nil end
  end
  if canaccessvalue then
    local ok, can = pcall(canaccessvalue, v)
    if not ok or not can then return nil end
  end
  return v
end
RL.HelperReadable = Readable

-- ===== Quest XP ready to turn in, on the game's XP bar =====
-- The bar is found, never changed: a frame of ours is laid over it (a child of the bar, mouse off) with a green part
-- from your XP to your XP plus the quests ready to turn in. Its OnEnter gets a hook that adds lines to the tooltip.
local overlay, hookedBars = nil, {}

local function XPBar()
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
RL.HelperXPBar = XPBar

-- { total, count, quests = { { id, title, xp } } } for the quests of your log ready to turn in
function RL.ReadyQuestXP()
  local out = { total = 0, count = 0, quests = {} }
  local level = Readable(UnitLevel and UnitLevel("player")) or 1
  for _, q in ipairs((RL.TrackerQuests and RL.TrackerQuests()) or {}) do
    if q.complete then
      local xp
      if GetQuestLogRewardXP then
        local ok, v = pcall(GetQuestLogRewardXP, q.id)
        v = ok and Readable(v) or nil
        if type(v) == "number" and v > 0 then xp = v end
      end
      if not xp and RL.QuestXPRaw then xp = RL.QuestXPRaw(q.id, q.level, level) end
      if xp and xp > 0 then
        out.total, out.count = out.total + xp, out.count + 1
        out.quests[#out.quests + 1] = { id = q.id, title = q.title, xp = xp }
      end
    end
  end
  return out
end

-- ===== 0.43: Settings > XP bar =====
-- RouteLiteDB.xpbar = { text, pct, left, ready, kills, rested, nextq, show ("always" | "hover" | "nocombat"),
--                       killsFor ("level" | "target" | "grind"), tip }
local XPB_DEFAULTS = { text = true, pct = true, left = true, ready = true, kills = true, rested = false, nextq = true,
                       show = "always", killsFor = "level", tip = true, pos = "on", size = "normal" }
function RL.XPBarOpt(k)
  local o = RouteLiteDB and RouteLiteDB.xpbar
  if o and o[k] ~= nil then return o[k] end
  return XPB_DEFAULTS[k]
end
function RL.XPBarSet(k, v)
  if not RouteLiteDB then return end
  RouteLiteDB.xpbar = RouteLiteDB.xpbar or {}
  RouteLiteDB.xpbar[k] = v
  pcall(RL.XPOverlayRefresh)
end
function RL.XPBarToggle(k) RL.XPBarSet(k, not RL.XPBarOpt(k)) end
local SHOWS = { "always", "hover", "nocombat" }
local SHOW_LABEL = { always = "always", hover = "on mouse over", nocombat = "out of combat" }
local FORS = { "level", "target", "grind" }
local FOR_LABEL = { level = "a mob of your level", target = "your target", grind = "best grind spot" }
local function Cycle(list, cur) for i, v in ipairs(list) do if v == cur then return list[i % #list + 1] end end return list[1] end
function RL.XPBarShowLabel() return SHOW_LABEL[RL.XPBarOpt("show")] or "always" end
function RL.XPBarShowCycle() RL.XPBarSet("show", Cycle(SHOWS, RL.XPBarOpt("show"))) end
function RL.XPBarForLabel() return FOR_LABEL[RL.XPBarOpt("killsFor")] or FOR_LABEL.level end
function RL.XPBarForCycle() RL.XPBarSet("killsFor", Cycle(FORS, RL.XPBarOpt("killsFor"))) end

-- 0.43.1: where the text sits and how big it is
local SIZES = { small = 10, normal = 12, large = 14 }
local POSS = { "on", "above", "below" }
local POS_LABEL = { on = "on the bar", above = "above the bar", below = "below the bar" }
local SIZE_LIST = { "small", "normal", "large" }
function RL.XPBarPosLabel() return POS_LABEL[RL.XPBarOpt("pos")] or POS_LABEL.on end
function RL.XPBarPosCycle() RL.XPBarSet("pos", Cycle(POSS, RL.XPBarOpt("pos"))) end
function RL.XPBarSizeLabel() return RL.XPBarOpt("size") or "normal" end
function RL.XPBarSizeCycle() RL.XPBarSet("size", Cycle(SIZE_LIST, RL.XPBarOpt("size"))) end
function RL.XPBarStyleText(o)
  if not (o and o.text) then return end
  local size = SIZES[RL.XPBarOpt("size")] or 12
  if o.text.GetFont and o.text.SetFont then
    local font = o.text:GetFont()
    pcall(o.text.SetFont, o.text, font or "Fonts\\FRIZQT__.TTF", size, "OUTLINE")
  end
  o.text.size = size
  local pos = RL.XPBarOpt("pos")
  if o.textFrame then
    o.textFrame:ClearAllPoints(); o.textFrame:SetAllPoints(o)
    if o.textFrame.SetFrameLevel and o.GetFrameLevel then o.textFrame:SetFrameLevel((o:GetFrameLevel() or 1) + 10) end
  end
  o.text:ClearAllPoints()
  if pos == "above" then o.text:SetPoint("BOTTOM", o, "TOP", 0, 4)
  elseif pos == "below" then o.text:SetPoint("TOP", o, "BOTTOM", 0, -4)
  else o.text:SetPoint("CENTER", o, "CENTER", 0, 0) end
  o.text.pos = pos
end

-- Kills to the next level: { n, each, mobLevel, elite, name, nAfter (after turning in the quests ready) }, nil at 60.
-- A kill while rested gives double until the rested pool is used up.
local function KillsFor(remaining, each, rested)
  if each <= 0 or remaining <= 0 then return 0 end
  rested = rested or 0
  if remaining <= 2 * rested then return math.ceil(remaining / (2 * each)) end
  local n = math.ceil(rested / each)                         -- kills that use up the rested pool
  return n + math.ceil(math.max(0, remaining - 2 * n * each) / each)
end
RL.KillsForXP = KillsFor

function RL.KillsToLevel(mode)
  local level = Readable(UnitLevel and UnitLevel("player")) or 1
  local xp, max = Readable(UnitXP and UnitXP("player")), Readable(UnitXPMax and UnitXPMax("player"))
  if level >= 60 or not (xp and max and max > 0) then return nil end
  mode = mode or RL.XPBarOpt("killsFor")
  local mobLevel, elite, name = level, false, nil
  if mode == "target" and UnitExists and UnitExists("target") and UnitCanAttack and UnitCanAttack("player", "target") then
    local tl = Readable(UnitLevel("target"))
    if type(tl) == "number" and tl > 0 then
      mobLevel = tl
      local c = UnitClassification and Readable(UnitClassification("target"))
      elite = (c == "elite" or c == "rareelite" or c == "worldboss")
      name = UnitName and Readable(UnitName("target"))
    end
  elseif mode == "grind" and RL.GrindNear then
    local ok, spots = pcall(RL.GrindNear, 1)
    local s = ok and spots and spots[1]
    if s and s.lo then mobLevel, elite = math.floor((s.lo + (s.hi or s.lo)) / 2), s.elite; name = RL.GrindMobName and RL.GrindMobName(s.mob) end
  end
  local each = RL.MobXP and RL.MobXP(mobLevel, level, elite) or 0
  if each <= 0 then return { n = nil, each = 0, mobLevel = mobLevel, elite = elite, name = name } end
  local rested = Readable(GetXPExhaustion and GetXPExhaustion()) or 0
  local ready = RL.ReadyQuestXP().total
  return { n = KillsFor(max - xp, each, rested), nAfter = (ready > 0) and KillsFor(max - xp - ready, each, rested) or nil,
           each = each, mobLevel = mobLevel, elite = elite, name = name }
end

-- "43%  -  81.3k to go  -  3 ready +12.4k  -  ~161 kills  -  50: +6 quests"
function RL.XPBarText()
  local level = Readable(UnitLevel and UnitLevel("player")) or 1
  local xp, max = Readable(UnitXP and UnitXP("player")), Readable(UnitXPMax and UnitXPMax("player"))
  if level >= 60 or not (xp and max and max > 0) then return "" end
  local parts = {}
  if RL.XPBarOpt("pct") then parts[#parts + 1] = ("%d%%"):format(math.floor(xp / max * 100)) end
  if RL.XPBarOpt("left") then parts[#parts + 1] = RL.XPShort(max - xp) .. " to go" end
  if RL.XPBarOpt("ready") then
    local r = RL.ReadyQuestXP()
    if r.count > 0 then parts[#parts + 1] = ("%d ready +%s"):format(r.count, RL.XPShort(r.total)) end
  end
  if RL.XPBarOpt("kills") then
    local k = RL.KillsToLevel()
    if k and k.n then parts[#parts + 1] = ("~%d kills"):format(k.n) end
  end
  if RL.XPBarOpt("rested") then
    local rested = Readable(GetXPExhaustion and GetXPExhaustion()) or 0
    if rested > 0 then parts[#parts + 1] = "rested " .. RL.XPShort(rested) end
  end
  if RL.XPBarOpt("nextq") and RL.QuestsOpeningAt then
    local o = RL.QuestsOpeningAt(level + 1)
    if o.n > 0 then parts[#parts + 1] = ("%d: +%d quest%s"):format(level + 1, o.n, o.n == 1 and "" or "s") end
  end
  return table.concat(parts, "  -  ")
end

local function BarTooltip(bar)
  if not (GameTooltip and GameTooltip.AddLine) then return end
  local r = RL.ReadyQuestXP()
  if not RL.HelperOn("xpbar") then r = { total = 0, count = 0, quests = {} } end
  local xp, max = Readable(UnitXP and UnitXP("player")), Readable(UnitXPMax and UnitXPMax("player"))
  local level = Readable(UnitLevel and UnitLevel("player")) or 1
  local more = RL.XPBarOpt("tip") and level < 60
  if r.count == 0 and not more then return end
  if not GameTooltip:IsShown() then GameTooltip:SetOwner(bar, "ANCHOR_TOP"); GameTooltip:SetText("Experience", 1, 0.82, 0) end
  if r.count > 0 then
    GameTooltip:AddLine(("Ready to turn in: %d quest%s, +%s XP"):format(r.count, r.count == 1 and "" or "s", RL.XPShort and RL.XPShort(r.total) or r.total), 0.36, 0.78, 0.31)
    if xp and max and max > 0 then
      if xp + r.total >= max then GameTooltip:AddLine("Turning them in gives you a level.", 0.36, 0.78, 0.31)
      else GameTooltip:AddLine(("After turning them in: %d%% of the level"):format(math.floor((xp + r.total) / max * 100)), 0.36, 0.78, 0.31) end
    end
  end
  if more then
    local k = RL.KillsToLevel("level")
    if k and k.n then
      GameTooltip:AddLine(("To level %d: about %d kills of a level %d mob (%s XP)"):format(level + 1, k.n, k.mobLevel, RL.XPShort(k.each)), 1, 1, 1)
      if k.nAfter then GameTooltip:AddLine(("About %d kills after the turn-ins"):format(k.nAfter), 1, 1, 1) end
    end
    local mode = RL.XPBarOpt("killsFor")
    if mode ~= "level" then
      local t = RL.KillsToLevel(mode)
      if t and t.n and t.name then
        GameTooltip:AddLine(("%s %s %d%s: about %d kills"):format(mode == "target" and "Your target," or "Best grind spot,", t.name, t.mobLevel, t.elite and " elite" or "", t.n), 0.62, 0.62, 0.62)
      end
    end
    if RL.QuestsOpeningAt then
      local o = RL.QuestsOpeningAt(level + 1)
      if o.n > 0 then
        GameTooltip:AddLine(("At level %d: %d more quest%s open (+%s XP)"):format(level + 1, o.n, o.n == 1 and "" or "s", RL.XPShort(o.xp)), 0.4, 0.8, 1)
        GameTooltip:AddLine(RL.OpeningZonesText(o, 3), 0.62, 0.62, 0.62)
      end
    end
  end
  GameTooltip:Show()
end
RL.XPBarTooltip = BarTooltip

function RL.XPOverlayRefresh()
  local bar = (RL.HelperOn("xpbar") or RL.XPBarOpt("text") or RL.XPBarOpt("tip")) and XPBar() or nil
  if not bar then if overlay then overlay:Hide() end; return end
  if not hookedBars[bar] and bar.HookScript then
    hookedBars[bar] = true
    pcall(bar.HookScript, bar, "OnEnter", function(b) bar.rlHover = true; BarTooltip(b); pcall(RL.XPOverlayRefresh) end)
    pcall(bar.HookScript, bar, "OnLeave", function() bar.rlHover = false; pcall(RL.XPOverlayRefresh) end)
  end
  if not overlay then
    overlay = CreateFrame("Frame", "RouteLiteXPOverlay", bar)
    if overlay.EnableMouse then overlay:EnableMouse(false) end
    overlay.fill = overlay:CreateTexture(nil, "OVERLAY")
    overlay.fill:SetColorTexture(0.36, 0.78, 0.31, 0.55)
    overlay.label = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    overlay.label:SetPoint("BOTTOMLEFT", overlay, "TOPLEFT", 0, 2)
    overlay.label:SetTextColor(0.36, 0.78, 0.31)
    -- 0.43.1: the text sits on a frame of its own, above the bar's dividers, with outlined letters on a dark strip
    overlay.textFrame = CreateFrame("Frame", nil, overlay)
    if overlay.textFrame.EnableMouse then overlay.textFrame:EnableMouse(false) end
    overlay.textBg = overlay.textFrame:CreateTexture(nil, "BACKGROUND")
    overlay.textBg:SetColorTexture(0, 0, 0, 0.65)
    overlay.text = overlay.textFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if overlay.text.SetShadowOffset then overlay.text:SetShadowOffset(1, -1) end
  end
  if overlay.bar ~= bar then
    overlay.bar = bar
    overlay:SetParent(bar); overlay:ClearAllPoints()
    overlay:SetAllPoints(type(bar.StatusBar) == "table" and bar.StatusBar or bar)
    if overlay.SetFrameLevel and bar.GetFrameLevel then overlay:SetFrameLevel((bar:GetFrameLevel() or 1) + 2) end
  end
  local xp, max = Readable(UnitXP and UnitXP("player")), Readable(UnitXPMax and UnitXPMax("player"))
  local r = RL.ReadyQuestXP()
  local w = overlay:GetWidth() or 0
  if w <= 0 and bar.GetWidth then w = bar:GetWidth() or 0 end        -- not laid out yet: the bar's own width
  -- 0.43: the text on the bar (Settings > XP bar)
  local show = RL.XPBarOpt("show")
  local textOn = RL.XPBarOpt("text") and (show == "always" or (show == "hover" and bar.rlHover)
    or (show == "nocombat" and not (InCombatLockdown and InCombatLockdown())))
  local text = textOn and RL.XPBarText() or ""
  RL.XPBarStyleText(overlay)
  overlay.text:SetText(text)
  if overlay.textBg then
    local tw = (overlay.text.GetStringWidth and overlay.text:GetStringWidth()) or 0
    if tw <= 0 then tw = #text * 6 end
    overlay.textBg:ClearAllPoints()
    overlay.textBg:SetPoint("CENTER", overlay.text, "CENTER", 0, 0)
    overlay.textBg:SetSize(tw + 12, SIZES[RL.XPBarOpt("size")] + 4)
    overlay.textBg:SetShown(text ~= "")
  end
  local fillOn = RL.HelperOn("xpbar") and xp and max and max > 0 and r.total > 0 and w > 0
  local a = fillOn and math.min(1, xp / max) or 0
  local b = fillOn and math.min(1, (xp + r.total) / max) or 0
  if not fillOn or b <= a then
    overlay.fill:Hide(); overlay.label:SetText("")
    if text ~= "" then overlay:Show() else overlay:Hide() end
    return
  end
  overlay.fill:Show()
  overlay.fill:ClearAllPoints()
  overlay.fill:SetPoint("TOPLEFT", overlay, "TOPLEFT", a * w, 0)
  overlay.fill:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", a * w, 0)
  overlay.fill:SetWidth(math.max(1, (b - a) * w))
  overlay.fill.from, overlay.fill.to = a, b
  overlay.label:SetText((xp + r.total >= max) and "+1 level" or "")
  overlay:Show()
end
function RL.XPOverlay() return overlay end

-- ===== Timed quests =====
-- Seconds left on a timed quest, or nil. C_QuestLog.GetTimeAllowed(id) -> total, elapsed (modern client); the old
-- GetQuestTimers / GetQuestIndexForTimer pair otherwise.
function RL.QuestTimeLeft(id)
  if not RL.HelperOn("timed") then return nil end
  if C_QuestLog and C_QuestLog.GetTimeAllowed then
    local ok, total, elapsed = pcall(C_QuestLog.GetTimeAllowed, id)
    total, elapsed = Readable(total), Readable(elapsed)
    if ok and type(total) == "number" and total > 0 and type(elapsed) == "number" then return math.max(0, total - elapsed) end
  end
  if GetQuestTimers and GetQuestIndexForTimer and GetQuestLogTitle then
    local timers = { pcall(GetQuestTimers) }
    if timers[1] then
      for i = 2, #timers do
        local okI, idx = pcall(GetQuestIndexForTimer, i - 1)
        if okI and idx then
          local r = { pcall(GetQuestLogTitle, idx) }
          if r[1] and r[9] == id then return tonumber(timers[i]) end
        end
      end
    end
  end
  return nil
end

-- "11:42 left", orange under 15 minutes, red under 2
function RL.QuestTimeText(secs)
  if not secs then return "" end
  local color = secs < 120 and "|cffff3030" or (secs < 900 and "|cffff8040" or "|cffffd100")
  local h = math.floor(secs / 3600)
  local m, s = math.floor(secs / 60) % 60, math.floor(secs) % 60
  local t = h > 0 and ("%d:%02d:%02d"):format(h, m, s) or ("%d:%02d"):format(m, s)
  return color .. t .. " left|r"
end

local warned = {}
function RL.TimedQuestsTick()
  if not RL.HelperOn("timed") then return end
  for _, q in ipairs((RL.TrackerQuests and RL.TrackerQuests()) or {}) do
    local left = RL.QuestTimeLeft(q.id)
    if left then
      warned[q.id] = warned[q.id] or {}
      for _, mark in ipairs({ 300, 60 }) do
        if left <= mark and left > mark - 30 and not warned[q.id][mark] then
          warned[q.id][mark] = true
          RL.Print(("|cffff8040%s: %d minute%s left.|r"):format(q.title, mark / 60, mark == 60 and "" or "s"))
        end
      end
    end
  end
end

-- ===== Wiring =====
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_XP_UPDATE", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION",
                    "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do ev:RegisterEvent(e) end
-- 0.43.5: a burst of events (a kill fires several) asks for one refresh, not one per event
local xpPending = false
ev:SetScript("OnEvent", function()
  if not (C_Timer and C_Timer.After) then pcall(RL.XPOverlayRefresh); return end
  if xpPending then return end
  xpPending = true
  C_Timer.After(0.3, function() xpPending = false; pcall(RL.XPOverlayRefresh) end)
end)
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(5, function() pcall(RL.TimedQuestsTick); pcall(RL.XPOverlayRefresh) end)
end
RL.HelperListen(function(key) if key == "xpbar" then pcall(RL.XPOverlayRefresh) end end)

-- 0.52: the credits, asked for from Settings > Advanced (each tip used to carry its own "data from ...")
RL.CREDITS = {
  "Quests, NPCs, objects, items: QuestieDB (Questie team), GPLv3.",
  "Kills, drops, loot, coin, bosses, mob levels: CMaNGOS Classic-DB, GPLv3.",
  "Forever quests, drop rates, rares, services, hints: DonData (ForeverDB.net, GPLv3; ATT, MIT).",
  "Forever new and changed items: Forever Gear Database (Marantle), MIT.",
  "1-60 guide: vanilla-1-60-guidelime (ayanverse-io), MIT.",
  "Class trainer spells: What's Training? (Sveng), MIT.",
  "Flight times: InFlight, MIT.",
  "Dungeon Journal pictures: ForeverDungeonJournal (Exehn), with permission.",
  "Hero Book rules: System Reference Document 5.2.1 by Wizards of the Coast LLC, CC-BY-4.0. Story and setting: RouteLite's own.",
  "Full text: Data/CREDITS.txt and the LICENSE files in RouteLite's Data folder.",
}
function RL.CreditsPrint()
  RL.Print("Credits:")
  for _, l in ipairs(RL.CREDITS) do print("  " .. l) end
end

-- 0.53: a yes/no box before anything that removes something (the game's own box). Without one, it just runs.
-- RL.Confirm(text, yes, fn): text = the question, yes = the label of the button that does it.
function RL.Confirm(text, yes, fn)
  if not (StaticPopupDialogs and StaticPopup_Show) then return fn() end
  StaticPopupDialogs.ROUTELITE_CONFIRM = {
    text = text, button1 = yes or "Yes", button2 = "Cancel", timeout = 0, whileDead = true, hideOnEscape = true,
    showAlert = false, preferredIndex = 3,
    OnAccept = function() pcall(fn) end,
  }
  StaticPopup_Show("ROUTELITE_CONFIRM")
end
