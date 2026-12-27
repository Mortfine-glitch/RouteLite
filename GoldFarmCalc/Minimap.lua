-- The minimap button: a gold coin on the edge of the minimap.
--   Click: the menu (settings and every page), on the page you had open. Right-click: the farm bar with its window
--   dropped down (again: closes it). Shift-click: the calculator. (1.9.0; before: left farm, right calculator,
--   shift menu.)
--   Drag it around the minimap; it keeps its place. /gfc minimap hides or shows it.
local _, GF = ...

local ICON = "Interface\\Icons\\INV_Misc_Coin_01"         -- the game's gold coin icon
local btn

local function Place()
  if not (btn and Minimap) then return end
  local angle = math.rad(tonumber(GF.DB().minimapAngle) or 200)
  local r = ((Minimap.GetWidth and Minimap:GetWidth() or 140) / 2) + 5
  btn:ClearAllPoints()
  btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

-- the angle (degrees) of the cursor around the minimap's centre
function GF.MinimapAngleAt(cx, cy, mx, my)
  local a = math.deg(math.atan2(cy - my, cx - mx))
  if a < 0 then a = a + 360 end
  return math.floor(a + 0.5)
end

local function Tip(self)
  if not GameTooltip then return end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:SetText("Gold Farm & Calculator", 1, 0.82, 0)
  local f = GF.FarmDB and GF.FarmDB()
  if f and GF.FarmTotal then
    GameTooltip:AddDoubleLine("This session", GF.FarmMoney(GF.FarmTotal()), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("Gold per hour", GF.FarmMoney(GF.FarmPerHour(GF.FarmTotal())), 0.8, 0.8, 0.8, 1, 1, 1)
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Click: menu and settings", 0.6, 0.6, 0.6)
  GameTooltip:AddLine("Right-click: farm bar and window", 0.6, 0.6, 0.6)
  GameTooltip:AddLine("Shift-click: calculator", 0.6, 0.6, 0.6)
  GameTooltip:AddLine("Drag: move this button", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

-- what a click does: "menu", "farm" or "calc"
function GF.MinimapClickAction(which, shift)
  if shift then return "calc" end
  if which == "RightButton" then return "farm" end
  return "menu"
end
function GF.MinimapClick(which, shift)
  local a = GF.MinimapClickAction(which, shift)
  if a == "calc" then GF.CalcToggle()
  elseif a == "farm" then
    local bar = GF.FarmBar and GF.FarmBar()
    local win = GF.FarmFrame and GF.FarmFrame()
    if bar and bar:IsShown() and win and win:IsShown() then GF.FarmToggle()       -- all of it closes
    else GF.FarmWindowToggle(true) end                                            -- the bar and its window
  else GF.MenuToggle() end                                                        -- the menu, on the last page
  return a
end

local function Build()
  if btn or not Minimap then return end
  btn = CreateFrame("Button", "GoldFarmCalcMinimapButton", Minimap)
  btn:SetSize(31, 31)
  btn:SetFrameStrata("MEDIUM")
  if btn.SetFrameLevel then btn:SetFrameLevel(8) end
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  btn:RegisterForDrag("LeftButton")
  if btn.SetHighlightTexture then btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight") end
  -- the round look of the game's own minimap buttons: dark disc, the coin, the gold ring
  btn.bg = btn:CreateTexture(nil, "BACKGROUND")
  btn.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  btn.bg:SetSize(20, 20); btn.bg:SetPoint("TOPLEFT", 7, -5)
  btn.icon = btn:CreateTexture(nil, "ARTWORK")
  btn.icon:SetTexture(ICON)
  btn.icon:SetSize(18, 18); btn.icon:SetPoint("TOPLEFT", 7, -6)
  btn.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  btn.border = btn:CreateTexture(nil, "OVERLAY")
  btn.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  btn.border:SetSize(53, 53); btn.border:SetPoint("TOPLEFT", 0, 0)

  btn:SetScript("OnClick", function(_, which) GF.MinimapClick(which, IsShiftKeyDown and IsShiftKeyDown()) end)
  btn:SetScript("OnEnter", Tip)
  btn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  btn:SetScript("OnDragStart", function(self)
    if GameTooltip then GameTooltip:Hide() end
    self:SetScript("OnUpdate", function()
      if not (GetCursorPosition and Minimap.GetCenter) then return end
      local mx, my = Minimap:GetCenter()
      local s = (Minimap.GetEffectiveScale and Minimap:GetEffectiveScale()) or 1
      local cx, cy = GetCursorPosition()
      GF.DB().minimapAngle = GF.MinimapAngleAt(cx / s, cy / s, mx, my)
      Place()
    end)
  end)
  btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  Place()
end

function GF.MinimapButton() return btn end

function GF.MinimapSetup()
  Build()
  if not btn then return end
  if GF.DB().minimapHidden then btn:Hide() else btn:Show() end
  Place()
end

function GF.MinimapToggle()
  local db = GF.DB()
  db.minimapHidden = not db.minimapHidden or nil
  GF.MinimapSetup()
  GF.Print(db.minimapHidden and "Minimap button hidden. /gfc minimap brings it back." or "Minimap button shown.")
end
