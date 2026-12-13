-- 0.47.9: "Report a bug" (Menu, Settings > Advanced, /rlite bug). An addon cannot send anything over the internet, so
-- the window builds a ready-made report the player copies (Ctrl+A, Ctrl+C) and pastes into the Discord bug channel or
-- the GitHub bug form: RouteLite and game version, where you are, your character, the guide step, the arrow, your
-- quest log, hidden quests and the last RouteLite errors, plus a line for what went wrong.
-- Errors: RouteLite's own Lua errors (and the actions the game blocked for it) are kept, the last 6, between sessions.
local _, RL = ...

RL.BUG_GITHUB_URL = "https://github.com/Mortfine-glitch/RouteLite/issues/new?template=bug_report.yml"
RL.BUG_DISCORD_URL = nil          -- the Discord bug channel, once there is one

local MAX_ERRORS = 6
local pending = {}                 -- errors before the saved variables are loaded

local function Plain(s)
  s = tostring(s or "")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1")
  return s
end

local function ErrorList()
  if RouteLiteDB then
    RouteLiteDB.bugErrors = RouteLiteDB.bugErrors or {}
    return RouteLiteDB.bugErrors
  end
  return pending
end

-- msg: the error text; kept only when it comes from RouteLite
function RL.BugRecord(msg, stack)
  msg = Plain(msg)
  if not msg:find("RouteLite", 1, true) and not (stack and stack:find("RouteLite", 1, true)) then return false end
  msg = msg:gsub("^.-AddOns[/\\]", ""):sub(1, 220)
  local list = ErrorList()
  for _, e in ipairs(list) do
    if e.msg == msg then e.n = (e.n or 1) + 1; e.v = RL.Version and RL.Version() or e.v; return true end
  end
  local where = nil
  if type(stack) == "string" then
    local lines = {}
    for l in stack:gmatch("[^\n]+") do
      if l:find("RouteLite", 1, true) and #lines < 3 then lines[#lines + 1] = (l:gsub("^.-AddOns[/\\]", ""):sub(1, 90)) end
    end
    if #lines > 0 then where = table.concat(lines, " < ") end
  end
  list[#list + 1] = { msg = msg, where = where, n = 1, v = RL.Version and RL.Version() or "",
    t = (date and date("%m-%d %H:%M")) or "" }
  while #list > MAX_ERRORS do table.remove(list, 1) end
  return true
end

if geterrorhandler and seterrorhandler then
  local prev = geterrorhandler()
  seterrorhandler(function(msg, ...)
    pcall(RL.BugRecord, msg, debugstack and debugstack(3, 10, 0) or nil)
    if prev then return prev(msg, ...) end
  end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, a1, a2)
  if event == "ADDON_LOADED" then
    if a1 == "RouteLite" and RouteLiteDB then
      for _, e in ipairs(pending) do
        local list = ErrorList(); list[#list + 1] = e
        while #list > MAX_ERRORS do table.remove(list, 1) end
      end
      pending = {}
    end
  elseif a1 == "RouteLite" then
    RL.BugRecord(("RouteLite: the game blocked %s (%s)"):format(tostring(a2), event == "ADDON_ACTION_FORBIDDEN" and "forbidden" or "blocked"))
  end
end)

function RL.BugErrors() return ErrorList() end
function RL.BugClearErrors() if RouteLiteDB then RouteLiteDB.bugErrors = {} end; pending = {} end

-- ===== the report =====
local function Where()
  local zone = (GetRealZoneText and GetRealZoneText()) or ""
  local sub = (GetSubZoneText and GetSubZoneText()) or ""
  local out = zone ~= "" and zone or "?"
  if sub ~= "" and sub ~= zone then out = out .. " - " .. sub end
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if map then
    out = out .. (" (map %d)"):format(map)
    local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if pos then
      local x, y = pos:GetXY()
      if x and y then out = out .. (" %.1f, %.1f"):format(x * 100, y * 100) end
    end
  else
    out = out .. " (no map position: inside an instance?)"
  end
  if RL.CurrentDungeon then
    local ok, d = pcall(RL.CurrentDungeon)
    if ok and type(d) == "table" and d.name then out = out .. ", dungeon " .. d.name end
  end
  return out
end

local function Character()
  local race = UnitRace and UnitRace("player") or "?"
  local class = UnitClass and UnitClass("player") or "?"
  local side = UnitFactionGroup and UnitFactionGroup("player") or "?"
  return ("level %s %s %s (%s)"):format(tostring(UnitLevel("player")), tostring(race), tostring(class), tostring(side))
end

local function Guide()
  local db = RouteLiteDB
  if not db then return "?" end
  local r = RL.routes and db.route and RL.routes[db.route]
  local steps = RL.RouteSteps and RL.RouteSteps()
  local s = steps and steps[db.step or 1]
  local txt = s and (s.txt or s.text) or ""
  return ("%s, step %s of %s: %s"):format(r and Plain(r.name) or tostring(db.route), tostring(db.step), steps and #steps or "?",
    Plain(txt):gsub("%s+", " "):sub(1, 140))
end

local function Arrow()
  local t = RL.ArrowTarget and RL.ArrowTarget()
  if type(t) ~= "table" then return "none" end
  local txt = Plain(t.l1 or t.title or t.name or t.kind or "?")
  if t.l2 then txt = txt .. " (" .. Plain(t.l2) .. ")" end
  if t.map and t.x and t.y then txt = txt .. (" -> map %s %.1f, %.1f"):format(tostring(t.map), t.x, t.y) end
  if t.qid or t.questId then txt = txt .. " quest " .. tostring(t.qid or t.questId) end
  return txt:sub(1, 160)
end

local function QuestLog()
  local out, n = {}, 0
  local total = (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()) or 0
  for i = 1, total do
    local info = C_QuestLog.GetInfo(i)
    if info and not info.isHeader and info.questID then
      n = n + 1
      if #out < 12 then out[#out + 1] = ("%d %s"):format(info.questID, Plain(info.title or "")) end
    end
  end
  local sup = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
  local head = ("%d quests"):format(n)
  if sup and sup ~= 0 then head = head .. (", followed: %s"):format(tostring(sup)) end
  if #out == 0 then return head end
  return head .. ": " .. table.concat(out, "; ") .. (n > #out and "; ..." or "")
end

function RL.BugReportText(desc)
  local L = {}
  local function add(k, v) L[#L + 1] = k .. ": " .. tostring(v) end
  L[#L + 1] = "**RouteLite bug report**"
  add("What went wrong", (desc and desc ~= "") and desc or "(write it here)")
  local gv, gb = "", ""
  if GetBuildInfo then gv, gb = GetBuildInfo() end
  add("Version", ("RouteLite %s, game %s (%s)"):format(RL.Version and RL.Version() or "?", tostring(gv), tostring(gb)))
  add("Where", Where())
  add("Character", Character())
  add("Guide", Guide())
  add("Arrow", Arrow())
  add("Quest log", QuestLog())
  local hidden = RL.HiddenQuestList and RL.HiddenQuestList() or {}
  if #hidden > 0 then
    local ids = {}
    for i, q in ipairs(hidden) do if i <= 10 then ids[#ids + 1] = ("%d%s"):format(q.id, q.how == "giver" and "g" or "") end end
    add("Hidden quests", #hidden .. ": " .. table.concat(ids, ", "))
  end
  local others = {}
  for _, a in ipairs({ "Questie", "Auctionator", "RXPGuides", "Leatrix_Maps", "BugSack" }) do
    local ok, on = pcall(function() return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(a) end)
    if ok and on then others[#others + 1] = a end
  end
  add("Other addons", #others > 0 and table.concat(others, ", ") or "none of the usual ones")
  local errs = ErrorList()
  if #errs == 0 then
    add("Recent errors", "none")
  else
    L[#L + 1] = "Recent errors:"
    for i = #errs, 1, -1 do
      local e = errs[i]
      L[#L + 1] = ("- [%s, %s%s] %s%s"):format(e.t or "", e.v or "", (e.n or 1) > 1 and (", x" .. e.n) or "", e.msg,
        e.where and ("  @ " .. e.where) or "")
    end
  end
  local text = table.concat(L, "\n")
  -- a Discord message holds 2000 characters
  if #text > 1900 then text = text:sub(1, 1890) .. "\n(cut)" end
  return text
end

-- ===== the window =====
local box
local function Refresh()
  if not box then return end
  local desc = box.desc:GetText() or ""
  box.report:SetText(RL.BugReportText(desc))
  if box.report.HighlightText then box.report:HighlightText() end
end

local function LinkBox(parent, y, label, url)
  local l = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  l:SetPoint("TOPLEFT", 12, y); l:SetText(label)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(400, 18); e:SetPoint("TOPLEFT", 110, y + 3)
  e:SetAutoFocus(false); e:SetText(url)
  -- read-only: whatever is typed, the link comes back; a click selects it for Ctrl+C
  e:SetScript("OnTextChanged", function(self) if self:GetText() ~= url then self:SetText(url) end end)
  e:SetScript("OnEditFocusGained", function(self) if self.HighlightText then self:HighlightText() end end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  return e
end

local function Build()
  box = CreateFrame("Frame", "RouteLiteBugReport", UIParent, "BackdropTemplate")
  if RL.PanelBind then RL.PanelBind("bugreport", box) end
  box:SetSize(540, 420); box:SetPoint("CENTER"); box:SetFrameStrata("DIALOG")
  box:SetMovable(true); box:EnableMouse(true); box:RegisterForDrag("LeftButton")
  box:SetScript("OnDragStart", function(self) self:StartMoving() end)
  box:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  if RL.Style then RL.Style(box, 0.95) end
  if RL.AddCloseX then RL.AddCloseX(box, function() box:Hide() end, "Close", "Closes the bug report.") end
  box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  box.title:SetPoint("TOPLEFT", 12, -10); box.title:SetText("Report a bug")
  box.help = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  box.help:SetPoint("TOPLEFT", 12, -28); box.help:SetWidth(516); box.help:SetJustifyH("LEFT")
  box.help:SetText("1. Say what went wrong below and press Enter.  2. Click Select report, then Ctrl+C.  " ..
    "3. Paste it in the Discord bug channel or the GitHub bug form (links at the bottom).")

  local dl = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  dl:SetPoint("TOPLEFT", 12, -62); dl:SetText("What went wrong:")
  box.desc = CreateFrame("EditBox", "RouteLiteBugReportDesc", box, "InputBoxTemplate")
  box.desc:SetSize(400, 18); box.desc:SetPoint("TOPLEFT", 110, -59)
  box.desc:SetAutoFocus(false); box.desc:SetMaxLetters(300)
  box.desc:SetScript("OnEnterPressed", function(self) self:ClearFocus(); Refresh() end)
  box.desc:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box.desc:SetScript("OnTextChanged", function(_, user) if user then Refresh() end end)

  local sf = CreateFrame("ScrollFrame", "RouteLiteBugReportScroll", box, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 12, -84); sf:SetSize(490, 260)
  local bg = box:CreateTexture(nil, "BACKGROUND")
  bg:SetPoint("TOPLEFT", sf, "TOPLEFT", -4, 4); bg:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 4, -4)
  bg:SetColorTexture(0, 0, 0, 0.5)
  box.report = CreateFrame("EditBox", "RouteLiteBugReportText", sf)
  if box.report.SetMultiLine then box.report:SetMultiLine(true) end
  box.report:SetSize(486, 260); box.report:SetAutoFocus(false)
  box.report:SetFontObject("GameFontHighlightSmall")
  box.report:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  -- the report is not meant to be edited here: a typed change is undone (the description line is the place)
  box.report:SetScript("OnTextChanged", function(self, user) if user then Refresh() end end)
  box.report:SetScript("OnEditFocusGained", function(self) if self.HighlightText then self:HighlightText() end end)
  if sf.SetScrollChild then sf:SetScrollChild(box.report) end

  box.github = LinkBox(box, -356, "GitHub bug form:", RL.BUG_GITHUB_URL)
  if RL.BUG_DISCORD_URL then box.discord = LinkBox(box, -380, "Discord:", RL.BUG_DISCORD_URL) end

  box.copy = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
  box.copy:SetSize(110, 20); box.copy:SetPoint("BOTTOMRIGHT", -12, 10); box.copy:SetText("Select report")
  box.copy:SetScript("OnClick", function() Refresh(); box.report:SetFocus(); if box.report.HighlightText then box.report:HighlightText() end end)
  box.clear = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
  box.clear:SetSize(110, 20); box.clear:SetPoint("RIGHT", box.copy, "LEFT", -6, 0); box.clear:SetText("Forget errors")
  box.clear:SetScript("OnClick", function() RL.BugClearErrors(); Refresh() end)
  if RL.AddTooltip then
    RL.AddTooltip(box.clear, "Forget errors", "Empties the list of recent RouteLite errors, once the bug is reported or fixed.")
    RL.AddTooltip(box.copy, "Select report", "Selects the whole report: then Ctrl+C to copy it.")
  end
end

function RL.BugReportOpen()
  if not box then Build() end
  box:Show()
  if box.Raise then box:Raise() end
  Refresh()
  if box.desc.SetFocus then box.desc:SetFocus() end
end

function RL.BugReportFrame() return box end
