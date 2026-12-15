-- Detached windows: a panel can open a second window of its own, holding one subject (one dungeon's quests, the steps of
-- one chain). They are independent of the panel that opened them, they can be dragged anywhere, several can be open at
-- once side by side, each keeps its place between sessions, and each closes with its own x. They stay live: their content
-- is rebuilt from the function that created them, so progress and distances keep up.
-- /rlite windows        lists what is open
-- /rlite windows reset  brings every window back to its default place (use it if one ends up off screen)
local _, RL = ...

-- 0.56.1: a row's tooltip is { title, body } or one plain string (the farm and grind spots); both show
function RL.ShowRowTip(owner, tip)
  if not (GameTooltip and tip) then return end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if type(tip) == "table" then
    GameTooltip:SetText(tostring(tip[1] or ""), 1, 0.82, 0)
    if tip[2] then GameTooltip:AddLine(tostring(tip[2]), 1, 1, 1, true) end
  else
    GameTooltip:SetText(tostring(tip), 1, 1, 1, 1, true)
  end
  GameTooltip:Show()
end

local ROWS, ROWH = 14, 16
local WIDTH = 560          -- 0.37.5: as wide as the Dungeons panel, so its lines fit the same way
local open = {}            -- key -> window
local spawned = 0

local function SavedPos(key)
  local db = RouteLiteDB and RouteLiteDB.winPos
  local p = db and db[key]
  if type(p) == "table" and type(p[1]) == "string" then return p end
  return nil
end

local function SavePos(key, w)
  if not RouteLiteDB then return end
  RouteLiteDB.winPos = RouteLiteDB.winPos or {}
  local p, _, rp, x, y = w:GetPoint()
  if type(p) == "string" then RouteLiteDB.winPos[key] = { p, rp, x, y } end
end

-- Where a brand new window goes: to the LEFT of the guide (the game's own tracker owns the right of the screen), stepped
-- down so it does not land exactly on the last one
local function Place(w, key)
  local p = SavedPos(key)
  w:ClearAllPoints()
  if p then
    w:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
    return
  end
  local step = spawned % 6
  spawned = spawned + 1
  if RL.frame then
    w:SetPoint("TOPRIGHT", RL.frame, "TOPLEFT", -16 - step * 24, -24 - step * 24)
  else
    w:SetPoint("CENTER", UIParent, "CENTER", -step * 24, -step * 24)
  end
end

local function Build(key, title)
  local w = CreateFrame("Frame", "RouteLiteWin" .. (key:gsub("%W", "")), UIParent, "BackdropTemplate")
  w:SetSize(WIDTH, 54 + ROWS * ROWH)
  w:SetFrameStrata("DIALOG")
  if RL.Style then RL.Style(w, 0.95) end
  w:SetMovable(true); w:EnableMouse(true); w:SetClampedToScreen(true)
  w:RegisterForDrag("LeftButton")
  w:SetScript("OnDragStart", w.StartMoving)
  w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos(key, self) end)
  w:SetScript("OnMouseDown", function(self) if self.Raise then self:Raise() end end)

  w.title = w:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  w.title:SetPoint("TOPLEFT", 10, -8); w.title:SetWidth(400); w.title:SetJustifyH("LEFT"); w.title:SetWordWrap(false)
  w.title:SetText(title or "")

  if RL.AddCloseX then
    RL.AddCloseX(w, function() RL.WindowClose(key) end, "Close this window",
      "Closes only this window. The others stay where they are.")
  end

  w.offset = 0
  w:EnableMouseWheel(true)
  w:SetScript("OnMouseWheel", function(self, delta)
    self.offset = math.max(0, self.offset - delta)
    RL.WindowRefresh(key)
  end)

  if RL.ScrollBarAdd then RL.ScrollBarAdd(w, 28, ROWS, ROWH) end
  w.rows = {}
  for i = 1, ROWS do
    local b = CreateFrame("Button", nil, w)
    b:SetSize(WIDTH - 20, ROWH)
    b:SetPoint("TOPLEFT", 10, -28 - (i - 1) * ROWH)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT"); b.text:SetJustifyH("LEFT"); b.text:SetWidth(330); b.text:SetWordWrap(false)
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.right:SetPoint("RIGHT"); b.right:SetJustifyH("RIGHT"); b.right:SetWidth(WIDTH - 20 - 334); b.right:SetWordWrap(false)
    b:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
    -- the same tooltips as in the panel (sharing, lead-ins, items, next quest)
    b:SetScript("OnEnter", function(self)
      if self.tip and GameTooltip and RL.ShowRowTip then RL.ShowRowTip(self, self.tip) end
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    w.rows[i] = b
  end

  w.hint = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  w.hint:SetPoint("BOTTOMLEFT", 10, 8)
  w.hint:SetText("|cff9d9d9dDrag to move it, corner grip to resize. Click a quest of a chain for its steps.|r")
  -- 0.37.5: its own size from the corner grip, like every other window (one size for all the detached windows)
  w._rlSavePos = function(self) SavePos(key, self) end
  if RL.AddResizeGrip then
    RL.AddResizeGrip(w, "detached", function()
      local list = { w }
      for _, o in pairs(open) do if o ~= w then list[#list + 1] = o end end
      return list
    end)
  end
  return w
end

-- Opens (or brings back) a window of its own for one subject.
--   key    tells one window from another, so asking twice for the same subject reuses its window
--   gen    returns the lines to show: { { text = ..., right = ..., onClick = ... }, ... }
function RL.WindowOpen(key, title, gen)
  if type(key) ~= "string" or type(gen) ~= "function" then return nil end
  local w = open[key]
  if not w then
    w = Build(key, title)
    open[key] = w
    Place(w, key)
  end
  w.gen = gen
  if title then w.title:SetText(title) end
  w:Show()
  if w.Raise then w:Raise() end
  RL.WindowRefresh(key)
  return w
end

function RL.WindowRefresh(key)
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end     -- 0.53.1: new rows get the skin lettering
  local w = open[key]
  if not (w and w:IsShown() and w.gen) then return end
  local okCall, lines = pcall(w.gen)
  if not okCall or type(lines) ~= "table" then lines = {} end
  local maxOffset = math.max(0, #lines - ROWS)
  if w.offset > maxOffset then w.offset = maxOffset end
  if w.scrollBar then w.scrollBar.Update(w.offset, #lines) end
  for i, row in ipairs(w.rows) do
    local l = lines[w.offset + i]
    if l then
      -- a line with no figures on the right gets the whole row, so nothing is cut short
      row.text:SetWidth((l.right and l.right ~= "") and 330 or (WIDTH - 24))
      row.text:SetText(l.text or ""); row.right:SetText(l.right or ""); row.onClick = l.onClick; row.tip = l.tip
      row:Show()
    else
      row:Hide(); row.onClick = nil; row.tip = nil
    end
  end
end

-- Keeps every open window up to date (quest progress, distances)
function RL.WindowRefreshAll()
  for key in pairs(open) do RL.WindowRefresh(key) end
end

function RL.WindowClose(key)
  local w = open[key]
  if w then w:Hide() end
end

function RL.WindowCloseAll()
  for _, w in pairs(open) do if w:IsShown() then w:Hide() end end
end

function RL.WindowIsOpen(key)
  local w = open[key]
  return w ~= nil and w:IsShown()
end

function RL.WindowList()
  local out = {}
  for key, w in pairs(open) do
    if w:IsShown() then out[#out + 1] = { key = key, title = w.title:GetText() } end
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

-- Puts every window, panel included, back where it started
function RL.WindowsReset()
  if RouteLiteDB then RouteLiteDB.winPos = nil end
  spawned = 0
  for key, w in pairs(open) do
    if w:IsShown() then Place(w, key) end
  end
  if RL.PanelsResetPositions then RL.PanelsResetPositions() end
  RL.Print("Windows put back in their usual places.")
end

function RL.WindowsCommand(arg)
  local sub = (arg or ""):match("^%s*(%S*)"):lower()
  if sub == "reset" then RL.WindowsReset(); return end
  if sub == "close" then RL.WindowCloseAll(); RL.Print("Detached windows closed."); return end
  local list = RL.WindowList()
  local panels = (RL.PanelsOpenList and RL.PanelsOpenList()) or {}
  if #list == 0 and #panels == 0 then
    RL.Print("No RouteLite window open besides the guide. /rlite windows reset puts them back in place.")
    return
  end
  if #panels > 0 then RL.Print("Open windows: " .. table.concat(panels, ", ")) end
  for _, e in ipairs(list) do RL.Print("Window: " .. (e.title ~= "" and e.title or e.key)) end
  RL.Print("Drag any of them where you like. /rlite windows reset puts them back, close closes the detached ones.")
end
