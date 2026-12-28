-- Gold Farm & Calculator: favourite recipients at the mailbox.
-- When the mailbox opens, a small "Send to" list sits on the right of the game's mail window:
--   Favourites     names you pinned (your bank alt, a friend, a guild bank...); click one to fill in "To:"
--   My characters  your other characters on this realm and side, picked up as you log in on them
--   Recent         the last people you sent mail to
-- Click a name: the Send Mail tab opens with that name in "To:". Shift-click a character or a recent name: it becomes a
-- favourite. Right-click a favourite: it comes off the list. "+ Add" pins the name typed in "To:" (or your target).
-- Kept for the whole account (GoldFarmCalcMail), one list per realm, since mail does not cross realms.
-- Also: Menu > Settings > Mailbox, and /gfc mail add|remove Name, /gfc mail list, /gfc mail on|off.
local _, GF = ...

local MAX_RECENT, ROWS, ROW_H, PANEL_W0 = 5, 18, 15, 150
local PANEL_W = PANEL_W0        -- 1.10.0: wider with the corner grip (the height follows the names)
GF.MAIL_STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:11:11|t"   -- the game's yellow star
local panel

-- ===== Saved data =====
function GF.MailDB()
  if type(GoldFarmCalcMail) ~= "table" then GoldFarmCalcMail = {} end
  local m = GoldFarmCalcMail
  for _, k in ipairs({ "favs", "chars", "recent" }) do if type(m[k]) ~= "table" then m[k] = {} end end
  if m.panel == nil then m.panel = true end
  if m.showAlts == nil then m.showAlts = true end
  if m.showRecent == nil then m.showRecent = true end
  return m
end

local function Realm()
  local r = GetRealmName and GetRealmName()
  return (type(r) == "string" and r ~= "") and r or "?"
end
local function Me() local n = UnitName and UnitName("player"); return type(n) == "string" and n or "?" end
local function Side() local s = UnitFactionGroup and UnitFactionGroup("player"); return s end
local function RealmList(key)
  local t = GF.MailDB()[key]
  local r = Realm()
  if type(t[r]) ~= "table" then t[r] = {} end
  return t[r]
end

-- a name as typed: spaces around it off (spaces inside stay: some realms allow "Morty Banko"), "-ThisRealm" off
-- (the same realm needs none), first letter in capitals
function GF.MailName(s)
  s = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s%s+", " ")
  if s == "" then return nil end
  local n, r = s:match("^([^%-]+)%-(.+)$")
  if n and r:gsub("%s", ""):lower() == Realm():gsub("%s", ""):lower() then s = n end
  if s:find("[,;|]") or #s > 48 then return nil end
  return s:sub(1, 1):upper() .. s:sub(2)
end
local function Same(a, b) return type(a) == "string" and type(b) == "string" and a:lower() == b:lower() end
local function Find(list, name)
  for i, n in ipairs(list) do if Same(n, name) then return i end end
end

function GF.MailFavs() return RealmList("favs") end
function GF.MailIsFav(name) return Find(GF.MailFavs(), name) ~= nil end
function GF.MailAddFav(name)
  name = GF.MailName(name)
  if not name then return nil end
  local f = GF.MailFavs()
  if not Find(f, name) then f[#f + 1] = name end
  GF.MailRefresh()
  return name
end
function GF.MailRemoveFav(name)
  local f = GF.MailFavs()
  local i = Find(f, GF.MailName(name) or name)
  if i then table.remove(f, i) end
  GF.MailRefresh()
  return i ~= nil
end
-- move a favourite up (-1) or down (+1)
function GF.MailMoveFav(name, d)
  local f = GF.MailFavs()
  local i = Find(f, name)
  local j = i and i + d
  if not (j and f[j]) then return false end
  f[i], f[j] = f[j], f[i]
  GF.MailRefresh()
  return true
end

-- this character, remembered at login so the others can find it (realm, side, class)
function GF.MailSeen()
  local n = Me()
  if n == "?" or n == UNKNOWNOBJECT then return end
  local class
  if UnitClass then class = select(2, UnitClass("player")) end
  RealmList("chars")[n] = { side = Side(), class = class, level = UnitLevel and UnitLevel("player"), seen = (time or os.time)() }
end
-- your other characters on this realm and side, most recently played first
function GF.MailAlts()
  local out, me, side = {}, Me(), Side()
  for n, c in pairs(RealmList("chars")) do
    if type(c) == "table" and not Same(n, me) and (c.side == nil or side == nil or c.side == side) then
      out[#out + 1] = { name = n, class = c.class, level = c.level, seen = c.seen or 0 }
    end
  end
  table.sort(out, function(a, b) if a.seen ~= b.seen then return a.seen > b.seen end; return a.name < b.name end)
  return out
end
function GF.MailForget(name) RealmList("chars")[name] = nil; GF.MailRefresh() end

function GF.MailRecent() return RealmList("recent") end
function GF.MailNoteSent(name)
  name = GF.MailName(name)
  if not name then return end
  local r = GF.MailRecent()
  local i = Find(r, name)
  if i then table.remove(r, i) end
  table.insert(r, 1, name)
  while #r > MAX_RECENT do table.remove(r) end
  GF.MailRefresh()
end

-- the rows the panel shows, in order: { kind = "head"|"fav"|"alt"|"recent", name, class, level }
function GF.MailRows()
  local m, rows, listed = GF.MailDB(), {}, {}
  local function Add(r) rows[#rows + 1] = r; if r.name then listed[r.name:lower()] = true end end
  Add({ kind = "head", text = "Favourites" })
  local favs = GF.MailFavs()
  if #favs == 0 then Add({ kind = "hint", text = "None yet: + Add below" }) end
  local alts = {}
  for _, a in ipairs(GF.MailAlts()) do alts[a.name:lower()] = a end
  for _, n in ipairs(favs) do
    local a = alts[n:lower()]
    Add({ kind = "fav", name = n, class = a and a.class, level = a and a.level })
  end
  if m.showAlts then
    local first = true
    for _, a in ipairs(GF.MailAlts()) do
      if not listed[a.name:lower()] then
        if first then Add({ kind = "head", text = "My characters" }); first = false end
        Add({ kind = "alt", name = a.name, class = a.class, level = a.level })
      end
    end
  end
  if m.showRecent then
    local first = true
    for _, n in ipairs(GF.MailRecent()) do
      if not listed[n:lower()] and not Same(n, Me()) then
        if first then Add({ kind = "head", text = "Recent" }); first = false end
        Add({ kind = "recent", name = n })
      end
    end
  end
  return rows
end

-- ===== Filling in "To:" =====
local function SendTabShown() return SendMailFrame and SendMailFrame.IsShown and SendMailFrame:IsShown() end
function GF.MailSendTo(name)
  name = GF.MailName(name)
  if not name then return false end
  if not SendTabShown() then
    if MailFrameTab2 and MailFrameTab2.Click then MailFrameTab2:Click()
    elseif MailFrameTab_OnClick then pcall(MailFrameTab_OnClick, nil, 2) end
  end
  local box = SendMailNameEditBox
  if not box then return false end
  box:SetText(name)
  if box.SetCursorPosition then box:SetCursorPosition(#name) end
  -- on to the subject, so you can type it or just put items in and send
  if SendMailSubjectEditBox and SendMailSubjectEditBox.SetFocus then SendMailSubjectEditBox:SetFocus()
  elseif box.ClearFocus then box:ClearFocus() end
  GF.MailRefresh()
  return true
end

-- what "+ Add" pins: the name in "To:", else your target if it is a player
function GF.MailAddCurrent()
  local typed = SendMailNameEditBox and SendMailNameEditBox.GetText and SendMailNameEditBox:GetText()
  local name = GF.MailName(typed)
  if not name and UnitIsPlayer and UnitIsPlayer("target") then
    local n, r = UnitName("target")
    name = GF.MailName(r and r ~= "" and (n .. "-" .. r) or n)
  end
  if not name then
    GF.Print("Type a name in \"To:\" (or target a player), then + Add. A name can't have a comma or a semicolon.")
    return nil
  end
  GF.MailAddFav(name)
  GF.Print(name .. " is a favourite at the mailbox.")
  return name
end

-- ===== The panel beside the mail window =====
local function ClassColour(class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c then return c.r, c.g, c.b end
  return 0.87, 0.87, 0.87
end

local function RowClick(row, button)
  local r = row.data
  if not (r and r.name) then return end
  if button == "RightButton" then
    if r.kind == "fav" then
      GF.Confirm(("Take %s off your favourites?"):format(r.name), "Remove", function() GF.MailRemoveFav(r.name) end)
    elseif r.kind == "alt" or r.kind == "recent" then
      GF.MailAddFav(r.name)
    end
    return
  end
  if IsShiftKeyDown and IsShiftKeyDown() and r.kind ~= "fav" then GF.MailAddFav(r.name); return end
  GF.MailSendTo(r.name)
end

local function RowTip(row)
  local r = row.data
  if not (r and r.name and GameTooltip) then return end
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:SetText(r.name)
  if r.level then GameTooltip:AddLine(("Level %d, your character"):format(r.level), 0.8, 0.8, 0.8) end
  GameTooltip:AddLine("Click: send mail to " .. r.name .. ".", 1, 1, 1, true)
  if r.kind == "fav" then
    GameTooltip:AddLine("Right-click: take it off your favourites.", 1, 1, 1, true)
  else
    GameTooltip:AddLine("Shift-click or right-click: make it a favourite.", 1, 1, 1, true)
  end
  GameTooltip:Show()
end

local function Build()
  if not MailFrame then return nil end
  panel = CreateFrame("Frame", "GoldFarmCalcMailPanel", MailFrame, "BackdropTemplate")
  panel:SetSize(PANEL_W, 60)
  panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 2, -12)
  if panel.SetFrameStrata and MailFrame.GetFrameStrata then panel:SetFrameStrata(MailFrame:GetFrameStrata() or "MEDIUM") end
  GF.Style(panel, 0.95)
  panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  panel.title:SetPoint("TOPLEFT", 8, -7); panel.title:SetText("Send to")
  panel.close = GF.AddCloseX(panel, function() GF.MailDB().panel = false; panel:Hide()
    GF.Print("Mailbox favourites hidden. Back with /gfc mail on, or Menu > Settings > Mailbox.") end,
    "Hide this list", "Hides the favourites beside the mailbox. /gfc mail on brings it back.")
  panel.rows = {}
  for i = 1, ROWS do
    local b = CreateFrame("Button", nil, panel)
    b:SetSize(PANEL_W - 12, ROW_H); b:SetPoint("TOPLEFT", 6, -24 - (i - 1) * ROW_H)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.hl = b:CreateTexture(nil, "BACKGROUND"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.82, 0, 0.12); b.hl:Hide()
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("LEFT", 4, 0); b.label:SetWidth(PANEL_W - 20); b.label:SetJustifyH("LEFT")
    if b.label.SetWordWrap then b.label:SetWordWrap(false) end
    b:SetScript("OnClick", RowClick)
    b:SetScript("OnEnter", function(self) if self.data and self.data.name then self.hl:Show(); RowTip(self) end end)
    b:SetScript("OnLeave", function(self) self.hl:Hide(); if GameTooltip then GameTooltip:Hide() end end)
    panel.rows[i] = b
  end
  panel.add = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  panel.add:SetSize(PANEL_W - 28, 18); panel.add:SetText("+ Add")
  panel.add:SetScript("OnClick", function() GF.MailAddCurrent() end)
  GF.AddTooltip(panel.add, "Add a favourite", "Stars the name typed in \"To:\" (or your target, if a player).")
  panel.add:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")       -- under the button: on the right it can go off the screen
    GameTooltip:SetText("Add a favourite")
    GameTooltip:AddLine("Stars the name typed in \"To:\" (or your target, if a player).", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  GF.Style(panel, 0.95)    -- again, so the new buttons take the skin
  GF.AddResizeGrip(panel, "mail", nil, { w = PANEL_W0, h = 60, widthOnly = true, keepAnchor = true, cheap = true, apply = function(w)
    PANEL_W = w
    for _, b in ipairs(panel.rows) do b:SetWidth(PANEL_W - 12); b.label:SetWidth(PANEL_W - 20) end
    panel.add:SetWidth(PANEL_W - 28)
  end })
  return panel
end

function GF.MailPanel() return panel end

function GF.MailRefresh()
  if not panel then return end
  local rows = GF.MailRows()
  local cur = SendMailNameEditBox and SendMailNameEditBox.GetText and SendMailNameEditBox:GetText()
  local n = math.min(#rows, ROWS)
  for i, b in ipairs(panel.rows) do
    local r = rows[i]
    b.data = r
    if not r then b:Hide()
    else
      b:Show()
      if r.kind == "head" then
        b.label:SetText("|cff9d9d9d" .. r.text .. "|r"); b.label:SetTextColor(1, 1, 1)
      elseif r.kind == "hint" then
        b.label:SetText("|cff6f6f6f" .. r.text .. "|r"); b.label:SetTextColor(1, 1, 1)
      else
        local mark = r.kind == "fav" and (GF.MAIL_STAR .. " ") or "   "
        local on = Same(cur, r.name) and " |cff1eff00<|r" or ""
        b.label:SetText(mark .. r.name .. on)
        b.label:SetTextColor(ClassColour(r.class))
      end
    end
  end
  local h = 24 + n * ROW_H
  panel.add:ClearAllPoints(); panel.add:SetPoint("TOPLEFT", 6, -h - 4)
  panel:SetHeight(h + 30)
end

function GF.MailShow()
  if not GF.MailDB().panel then if panel then panel:Hide() end; return end
  if not panel and not Build() then return end
  GF.MailRefresh()
  panel:Show()
end

function GF.MailToggle(on)
  local m = GF.MailDB()
  if on == nil then on = not m.panel end
  m.panel = on and true or false
  if MailFrame and MailFrame.IsShown and MailFrame:IsShown() then GF.MailShow() end
  return m.panel
end

-- ===== /gfc mail =====
function GF.MailCommand(rest)
  rest = (rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, arg = rest:match("^(%S*)%s*(.*)$")
  cmd = (cmd or ""):lower()
  if cmd == "add" then
    local n = arg ~= "" and GF.MailAddFav(arg) or GF.MailAddCurrent()
    if n and arg ~= "" then GF.Print(n .. " is a favourite at the mailbox.") end
    if not n and arg ~= "" then GF.Print("Not a name: " .. arg) end
  elseif cmd == "remove" or cmd == "del" or cmd == "rm" then
    if GF.MailRemoveFav(arg) then GF.Print((GF.MailName(arg) or arg) .. " is no longer a favourite.")
    else GF.Print("Not in your favourites: " .. arg) end
  elseif cmd == "on" or cmd == "off" then
    GF.MailToggle(cmd == "on")
    GF.Print("Mailbox favourites " .. (cmd == "on" and "shown." or "hidden."))
  elseif cmd == "list" or cmd == "" then
    local f = GF.MailFavs()
    GF.Print(#f > 0 and ("Favourites on " .. Realm() .. ": " .. table.concat(f, ", ")) or "No favourites on this realm yet.")
    if cmd == "" then print("  /gfc mail add Name | remove Name | list | on | off") end
  else
    GF.Print("/gfc mail add Name | remove Name | list | on | off")
  end
end

-- ===== Events =====
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then
    GF.MailSeen()
    -- every letter you send, to the Recent list (and the green mark on the panel)
    if hooksecurefunc and SendMail then
      hooksecurefunc("SendMail", function(to) pcall(GF.MailNoteSent, to) end)
    end
    if hooksecurefunc and SendMailNameEditBox then
      pcall(function() SendMailNameEditBox:HookScript("OnTextChanged", function() GF.MailRefresh() end) end)
    end
  elseif e == "PLAYER_LEVEL_UP" then
    GF.MailSeen()
  elseif e == "MAIL_SHOW" then
    GF.MailShow()
  elseif e == "MAIL_CLOSED" then
    if panel then panel:Hide() end
  end
end)
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("MAIL_SHOW")
ev:RegisterEvent("MAIL_CLOSED")
