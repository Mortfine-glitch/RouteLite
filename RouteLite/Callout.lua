-- The attention line of the guide window (0.29: one line instead of a tall box): a pulsing "!", one short sentence, a
-- "Show me" button that does the next useful thing, and an x. It appears only when there is something the player should
-- do to get better routes (today: open a flight master once so RouteLite learns the flights), disappears by itself when
-- done, and the x hides it for the rest of the session. Its tooltip gives the full explanation.
local _, RL = ...

local dismissed = false
local box
local HEIGHT, GAP = 22, 4

local function Build(parent)
  box = CreateFrame("Frame", "RouteLiteCallout", parent, "BackdropTemplate")
  box:SetHeight(HEIGHT)
  box:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 8, 32)
  box:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -8, 32)
  box:EnableMouse(true)
  if RL.Style then
    RL.Style(box, 0.98)
    if RL.StyleColors then RL.StyleColors(box, { 0.20, 0.11, 0.02 }, { 1.0, 0.62, 0.12, 1 }) end
  end

  box.icon = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  box.icon:SetPoint("LEFT", 8, 0); box.icon:SetText("!"); box.icon:SetTextColor(1, 0.72, 0.12)
  box.line = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  box.line:SetPoint("LEFT", 20, 0); box.line:SetWidth(222); box.line:SetJustifyH("LEFT"); box.line:SetWordWrap(false)

  box.go = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
  box.go:SetSize(62, 18); box.go:SetPoint("RIGHT", -22, 0)
  box.go:SetScript("OnClick", function() if box.action then box.action() end end)
  box.close = CreateFrame("Button", nil, box)
  box.close:SetSize(14, 14); box.close:SetPoint("RIGHT", -4, 0)
  local x = box.close:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  x:SetPoint("CENTER"); x:SetText("x")
  box.close:SetScript("OnClick", function() RL.CalloutDismiss() end)
  if RL.AddTooltip then
    RL.AddTooltip(box.close, "Hide this", "Hides this line until you log in again.")
    RL.AddTooltip(box.go, "Do it now", "Puts a waypoint and the arrow on the closest flight master.")
  end
  -- the whole line explains itself on hover
  box:SetScript("OnEnter", function(self)
    if not (GameTooltip and self.tipTitle) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tipTitle)
    if self.tipBody then GameTooltip:AddLine(self.tipBody, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  box:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

  -- a gentle pulse on the "!" so the eye finds it at first glance
  local t = 0
  box:SetScript("OnUpdate", function(self, elapsed)
    t = t + (elapsed or 0)
    if self.icon.SetAlpha then self.icon:SetAlpha(0.55 + 0.45 * math.abs(math.sin(t * 2.6))) end
  end)
  box:Hide()
end

function RL.CalloutAttach(parent)
  if not box then Build(parent) end
end

function RL.CalloutWanted()
  return (not dismissed) and RL.FlightsCallout ~= nil and RL.FlightsCallout() ~= nil
end

-- Called by the guide window each time it redraws. Returns the extra height the line needs (0 when hidden).
function RL.CalloutUpdate(show)
  if not box then return 0 end
  local c = (show and not dismissed and RL.FlightsCallout) and RL.FlightsCallout() or nil
  if not c then box:Hide(); return 0 end
  box.line:SetText(c.line or c.title); box.go:SetText(c.button)
  box.tipTitle, box.tipBody = c.title, c.body
  box.action = c.action
  box:Show()
  return HEIGHT + GAP
end

function RL.CalloutDismiss()
  dismissed = true
  if box then box:Hide() end
  if RL.Refresh then RL.Refresh() end
end
