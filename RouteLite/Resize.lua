-- Resizing: every RouteLite window has a small grip in its bottom-right corner. Drag it to make the window bigger or
-- smaller; double-click it to go back to the normal size. The guide, the quest window and the quests here are one block:
-- the guide's grip sizes the three together, so they stay lined up. The whole window grows, text and buttons included
-- (its scale), so nothing inside is ever cut or squeezed. Sizes are kept per character, from 60% to 160%.
--   /rlite size [block|calc|places|...] N   sets a size by hand (N in percent), /rlite size reset puts every one back
local _, RL = ...

local MIN, MAX = 0.6, 1.6
local GRIP = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"
local targets = {}        -- key -> function returning the frames that key sizes

local function Saved()
  if not RouteLiteDB then return {} end
  if type(RouteLiteDB.scale) ~= "table" then RouteLiteDB.scale = {} end
  return RouteLiteDB.scale
end

function RL.WindowScale(key)
  local v = tonumber(Saved()[key])
  if not v then return 1 end
  return math.max(MIN, math.min(MAX, v))
end

-- The new size from a drag: the window's right edge follows the mouse, its top-left corner stays put.
-- start = the scale when the drag began, width = the window's width at scale 1, dx = how far the mouse moved (screen units)
function RL.ScaleFromDrag(start, width, dx)
  if not (start and width and width > 0) then return start or 1 end
  local s = start * (width * start + (dx or 0)) / (width * start)
  s = math.floor(s * 100 + 0.5) / 100
  return math.max(MIN, math.min(MAX, s))
end

-- Sets a frame's scale without it jumping: its top-left corner stays where it is on screen.
local function ScaleInPlace(f, s)
  if not (f and f.SetScale) then return end
  local old = (f.GetScale and f:GetScale()) or 1
  if math.abs(old - s) < 0.001 then return end
  local left, top = f.GetLeft and f:GetLeft(), f.GetTop and f:GetTop()
  f:SetScale(s)
  if left and top and f.ClearAllPoints then
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / s, top * old / s)
    return true
  end
end

-- Applies a key's size to its frames. keep = true while dragging (the window stays where it is)
function RL.ApplyWindowScale(key, keep)
  local fn = targets[key]
  if not fn then return end
  local s = RL.WindowScale(key)
  for i, f in ipairs(fn()) do
    if i == 1 and keep then
      if ScaleInPlace(f, s) and f._rlSavePos then f._rlSavePos(f) end
    elseif f.SetScale then
      f:SetScale(s)
    end
  end
  if key == "block" and RL.BlockDock then RL.BlockDock() end
end

function RL.SetWindowScale(key, s, keep)
  if not targets[key] then return false end
  s = math.max(MIN, math.min(MAX, tonumber(s) or 1))
  local saved = Saved()
  if math.abs(s - 1) < 0.001 then saved[key] = nil else saved[key] = s end
  RL.ApplyWindowScale(key, keep)
  return true
end

-- The grip itself. frames() returns the frames it sizes, the first one being the window the grip sits on.
function RL.AddResizeGrip(win, key, frames)
  if not win or win._rlGrip then return end
  targets[key] = frames or function() return { win } end
  local g = CreateFrame("Button", nil, win)
  g:SetSize(14, 14)
  g:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -1, 1)
  if g.SetFrameLevel and win.GetFrameLevel then g:SetFrameLevel(win:GetFrameLevel() + 10) end
  if g.SetNormalTexture then
    pcall(g.SetNormalTexture, g, GRIP .. "Up")
    pcall(g.SetHighlightTexture, g, GRIP .. "Highlight")
    pcall(g.SetPushedTexture, g, GRIP .. "Down")
  end
  local dragging
  g:SetScript("OnMouseDown", function(self)
    if not (GetCursorPosition and UIParent.GetEffectiveScale) then return end
    local x = GetCursorPosition()
    dragging = { x = x / UIParent:GetEffectiveScale(), start = RL.WindowScale(key), width = win:GetWidth() }
    self:SetScript("OnUpdate", function()
      if not dragging then return end
      local cx = GetCursorPosition() / UIParent:GetEffectiveScale()
      local s = RL.ScaleFromDrag(dragging.start, dragging.width, cx - dragging.x)
      if s ~= RL.WindowScale(key) then RL.SetWindowScale(key, s, true) end
    end)
  end)
  g:SetScript("OnMouseUp", function(self)
    dragging = nil
    self:SetScript("OnUpdate", nil)
  end)
  g:SetScript("OnDoubleClick", function() RL.SetWindowScale(key, 1, true) end)
  if RL.AddTooltip then
    RL.AddTooltip(g, "Resize", "Drag to make this window bigger or smaller. Double-click: normal size.")
  end
  win._rlGrip = g
  RL.ApplyWindowScale(key)
  return g
end

-- /rlite size [window] N | reset
function RL.SizeCommand(arg)
  arg = (arg or ""):lower()
  if arg == "reset" then
    for key in pairs(targets) do RL.SetWindowScale(key, 1) end
    if RouteLiteDB then RouteLiteDB.scale = nil end
    RL.Print("Every window is back to its normal size.")
    return
  end
  local key, n = arg:match("^(%a+)%s+(%d+)$")
  if not key then n = arg:match("^(%d+)$"); key = "block" end
  if n and targets[key] then
    RL.SetWindowScale(key, tonumber(n) / 100)
    RL.Print(("Size of %s: %d%%."):format(key, math.floor(RL.WindowScale(key) * 100 + 0.5)))
    return
  end
  local names = {}
  for k in pairs(targets) do names[#names + 1] = k end
  table.sort(names)
  RL.Print("Drag the corner grip of a window to resize it, or: /rlite size [" .. table.concat(names, "|") .. "] N (60-160), /rlite size reset.")
end
