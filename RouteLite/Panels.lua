-- The panels: the zone quest list, the zone picker, the dungeons list, what to train, the places of interest and the Menu.
-- Each one is a window of its own. You can drag it anywhere, several can be open side by side showing different things,
-- each keeps its place between sessions, and each closes with its own x. Opening one no longer closes the others.
-- A panel can also open a detached window for one subject (Windows.lua), so you can keep two dungeons open at once.
local _, RL = ...

local panels = {}          -- name -> frame
local DEFAULTS = {}        -- name -> function placing the frame where it starts out

local function SavedPos(name)
  local db = RouteLiteDB and RouteLiteDB.winPos
  local p = db and db[name]
  if type(p) == "table" and type(p[1]) == "string" then return p end
  return nil
end

-- Where this panel starts out when nothing was saved: to the LEFT of the guide, each one stepped a little so they do not
-- hide one another when several are opened. Left, because the game's own objective tracker sits on the right of the screen
-- and that is where people expect it; opening there would leave no room.
local function PlaceDefault(name)
  local f = panels[name]
  if not f then return end
  local step = (DEFAULTS[name] or 0)
  f:ClearAllPoints()
  if RL.frame then
    f:SetPoint("TOPRIGHT", RL.frame, "TOPLEFT", -6 - step * 22, -step * 22)
  else
    f:SetPoint("CENTER", UIParent, "CENTER", -step * 22, -step * 22)
  end
end

local function Restore(name)
  local f = panels[name]
  local p = SavedPos(name)
  if not (f and p) then PlaceDefault(name); return end
  f:ClearAllPoints()
  f:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
end

local order = 0

-- Called once when a panel's frame is created
-- docked = true for a window that belongs to the guide block (RL.BlockDock places it): it keeps its x and its opaque
-- look, but it is not dragged on its own and does not remember a place of its own.
function RL.PanelBind(name, frame, docked)
  panels[name] = frame
  DEFAULTS[name] = order; order = order + 1
  frame._rlDocked = docked and true or false

  if not docked then
    -- its own window: drag it where you want, and it stays there
    frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
      self:StopMovingOrSizing()
      if RouteLiteDB then
        RouteLiteDB.winPos = RouteLiteDB.winPos or {}
        local p, _, rp, x, y = self:GetPoint()
        if type(p) == "string" then RouteLiteDB.winPos[name] = { p, rp, x, y } end
      end
    end)
    frame:SetScript("OnMouseDown", function(self) if self.Raise then self:Raise() end end)
  else
    frame:EnableMouse(true)
  end

  local function onShow()
    if docked then
      if RL.BlockDock then RL.BlockDock() end
    else
      Restore(name)
    end
    if RL.StyleAlpha and type(frame._rlLine) == "table" then RL.StyleAlpha(frame, 1)                -- fully opaque: no ghost of what is behind
    elseif frame.SetBackdropColor then frame:SetBackdropColor(0, 0, 0, 1) end
    if frame.Raise then frame:Raise() end
  end
  if frame.HookScript then frame:HookScript("OnShow", onShow) else frame:SetScript("OnShow", onShow) end
  -- every window an option opens closes with its own x, not only by clicking that option again
  if RL.AddCloseX and not frame.closeX then
    RL.AddCloseX(frame, function() frame:Hide() end, "Close", "Closes this window. The others stay open.")
  end
  -- its own size, from the grip in its corner (a window of the block is sized with the guide)
  if not docked and RL.AddResizeGrip then
    frame._rlSavePos = function(self)
      if not RouteLiteDB then return end
      RouteLiteDB.winPos = RouteLiteDB.winPos or {}
      local p, _, rp, x, y = self:GetPoint()
      if type(p) == "string" then RouteLiteDB.winPos[name] = { p, rp, x, y } end
    end
    RL.AddResizeGrip(frame, name)
  end
end

-- Which side panel is open right now (nil when none)
-- (the Menu belongs to the group but is not counted: it is a small pop-up, not a panel)
function RL.PanelOpen()
  for name, f in pairs(panels) do if name ~= "menu" and f:IsShown() then return name end end
  return nil
end

-- The names of every panel open right now
function RL.PanelsOpenList()
  local out = {}
  for name, f in pairs(panels) do if f:IsShown() then out[#out + 1] = name end end
  table.sort(out)
  return out
end

-- Closes whichever of these windows is open (the Menu included)
function RL.PanelsCloseAll()
  for _, f in pairs(panels) do if f:IsShown() then f:Hide() end end
end

-- Puts every panel back where it starts out
function RL.PanelsResetPositions()
  for name, f in pairs(panels) do
    if not f._rlDocked then PlaceDefault(name) end
  end
  if RL.BlockDock then RL.BlockDock() end
end

-- ===== Scroll bar (0.37.8) =====
-- The quest tracker's scroll bar for every window that scrolls: a thin track along the rows on the right edge and a
-- gold thumb showing which part of the list is on screen. Shown only when there are more lines than rows.
--   local bar = RL.ScrollBarAdd(frame, top, rows, rowH)    top = how far below the window's top the first row starts
--   bar.Update(offset, total)                                 call it from the window's refresh
function RL.ScrollBarAdd(frame, top, rows, rowH)
  local trackH = rows * rowH
  local track = frame:CreateTexture(nil, "ARTWORK")
  track:SetWidth(3); track:SetHeight(trackH)
  track:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -3, -top)
  track:SetColorTexture(1, 1, 1, 0.12)
  local thumb = frame:CreateTexture(nil, "OVERLAY")
  thumb:SetWidth(3)
  thumb:SetColorTexture(1, 0.82, 0.2, 0.9)
  track:Hide(); thumb:Hide()
  local bar = { track = track, thumb = thumb }
  function bar.Update(offset, total)
    total = tonumber(total) or 0
    if total <= rows then track:Hide(); thumb:Hide(); bar.shown = false; return end
    local maxOffset = math.max(1, total - rows)
    local thumbH = math.max(12, math.floor(trackH * rows / total))
    local y = math.floor((trackH - thumbH) * math.min(offset or 0, maxOffset) / maxOffset + 0.5)
    thumb:SetHeight(thumbH)
    thumb:ClearAllPoints(); thumb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -3, -top - y)
    track:Show(); thumb:Show()
    bar.shown, bar.y, bar.h = true, y, thumbH
  end
  frame.scrollBar = bar
  return bar
end
