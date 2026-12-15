-- 0.46: the parts of the full skins that go beyond colours and frames, taken from their mockups:
--   the guide's "Now" heading (big number, Roman numerals, moon phases, ten blocks, a timeline of done / now / next,
--   a goblin work order with XP, gold and time, a small sketch map of the next stops), the objectives' progress in the
--   quest window (bars, rings, squares, ticks, blocks), a marker before each quest title and a stamp on finished ones,
--   the windows' names, how the quests here are drawn, and RouteLite's own XP bar (off unless you turn it on).
-- With a colour skin (or no parts) everything here hides itself and the windows look as they always did.
local _, RL = ...
local MEDIA = "Interface\\AddOns\\RouteLite\\Media\\"

local function Parts() return RL.SkinParts and RL.SkinParts() or nil end
local function Accent()
  local c = RL.SkinBarColor and RL.SkinBarColor()
  return c or { 1, 0.82, 0.2 }
end
local function Shade(t, c, a)
  if t.SetColorTexture then t:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1) else t:SetTexture(c[1], c[2], c[3], a or c[4] or 1) end
end
local function Tex(t, file, c, a)
  t:SetTexture(MEDIA .. file)
  if t.SetVertexColor then t:SetVertexColor(c[1], c[2], c[3], a or 1) end
end
local function Num(v)
  -- a plain number, or nil (the game can hand out values that cannot be read)
  if type(v) ~= "number" then return nil end
  local ok, r = pcall(function() return v + 0 end)
  return ok and r or nil
end
local function FontLike(fs, size)
  -- a text in the skin's title lettering at a given size (the game's large font when the skin has none)
  local f = RL.SKIN_FONT_DIR and RL.SkinTitleFont and RL.SkinTitleFont()
  fs._rlOwnFont = true                               -- 0.53.1: the skin font code leaves this text to us
  if f and fs.SetFont then pcall(fs.SetFont, fs, f, size, "") ; fs._rlSkinFont = f
  elseif GameFontNormalHuge and fs.SetFontObject then fs:SetFontObject(GameFontNormalHuge) end
end

function RL.SkinName(kind, default)
  local p = Parts()
  return (p and p.names and p.names[kind]) or default
end

function RL.Roman(n)
  n = math.floor(tonumber(n) or 0)
  if n <= 0 or n > 3999 then return tostring(n) end
  local vals = { { 1000, "M" }, { 900, "CM" }, { 500, "D" }, { 400, "CD" }, { 100, "C" }, { 90, "XC" }, { 50, "L" }, { 40, "XL" },
    { 10, "X" }, { 9, "IX" }, { 5, "V" }, { 4, "IV" }, { 1, "I" } }
  local out = ""
  for _, v in ipairs(vals) do while n >= v[1] do out = out .. v[2]; n = n - v[1] end end
  return out
end

-- ===================== Guide =====================
local SEGS, MOONS = 10, 7
local function GuideParts(frame)
  if frame._rlParts then return frame._rlParts end
  local g = {}
  g.big = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  g.big:SetJustifyH("LEFT"); g.big:SetWordWrap(false)
  g.segs, g.moons = {}, {}
  for i = 1, SEGS do g.segs[i] = frame:CreateTexture(nil, "OVERLAY") end
  for i = 1, MOONS do g.moons[i] = frame:CreateTexture(nil, "OVERLAY"); g.moons[i]:SetSize(12, 12) end
  -- timeline: three lines with a dot each
  g.tl = {}
  for i = 1, 3 do
    local dot = frame:CreateTexture(nil, "OVERLAY"); dot:SetSize(8, 8)
    local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT"); fs:SetWordWrap(false); fs:SetWidth((RL.BLOCK_W or 300) - 50)
    g.tl[i] = { dot = dot, fs = fs }
  end
  -- work order: three tiles
  g.tiles = {}
  for i = 1, 3 do
    local bg = frame:CreateTexture(nil, "ARTWORK")
    local cap = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    local val = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cap:SetJustifyH("CENTER"); val:SetJustifyH("CENTER")
    g.tiles[i] = { bg = bg, cap = cap, val = val }
  end
  -- sketch: a box, up to four stops and the dots between them
  g.sk = { bg = frame:CreateTexture(nil, "ARTWORK"), edge = frame:CreateTexture(nil, "BORDER"), stops = {}, dots = {} }
  for i = 1, 4 do
    local t = frame:CreateTexture(nil, "OVERLAY"); t:SetSize(14, 14)
    local n = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    g.sk.stops[i] = { t = t, n = n }
  end
  for i = 1, 24 do local d = frame:CreateTexture(nil, "OVERLAY"); d:SetSize(3, 3); g.sk.dots[i] = d end
  g.sk.you = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  frame._rlParts = g
  return g
end

local function HideGuideParts(g)
  g.big:Hide()
  for _, t in ipairs(g.segs) do t:Hide() end
  for _, t in ipairs(g.moons) do t:Hide() end
  for _, l in ipairs(g.tl) do l.dot:Hide(); l.fs:Hide() end
  for _, t in ipairs(g.tiles) do t.bg:Hide(); t.cap:Hide(); t.val:Hide() end
  g.sk.bg:Hide(); g.sk.edge:Hide(); g.sk.you:Hide()
  for _, s in ipairs(g.sk.stops) do s.t:Hide(); s.n:Hide() end
  for _, d in ipairs(g.sk.dots) do d:Hide() end
end

-- Called by the guide after it placed the "Now" heading and its bar. Changes the heading for the skin and returns how
-- many pixels the heading grew (the step text moves down by that much).
function RL.SkinGuideHead(frame, top, step, total, frac, zone)
  local g = GuideParts(frame)
  HideGuideParts(g)
  local p = Parts()
  if not (p and p.guide) or not (step and total and frac) then return 0 end
  local acc, barW = Accent(), (RL.BLOCK_W or 300) - 28
  local style = p.guide
  local now = RL.SkinName("now", "Now")
  if style == "big" then
    frame.nowLabel:Hide()
    g.big:ClearAllPoints(); g.big:SetPoint("TOPLEFT", 14, -(top + 4)); FontLike(g.big, 28); g.big:SetText(tostring(step)); g.big:Show()
    if g.big.SetTextColor then g.big:SetTextColor(acc[1], acc[2], acc[3]) end
    frame.nowCount:ClearAllPoints(); frame.nowCount:SetPoint("TOPLEFT", 60, -(top + 14))
    frame.nowCount:SetJustifyH("LEFT")
    frame.nowCount:SetText(("OF %d%s"):format(total, zone and zone ~= "" and ("  -  " .. zone:upper()) or ""))
    frame.barBg:ClearAllPoints(); frame.barBg:SetPoint("TOPLEFT", 14, -(top + 38))
    frame.barFill:ClearAllPoints(); frame.barFill:SetPoint("TOPLEFT", 14, -(top + 38))
    return 20
  end
  frame.nowCount:SetJustifyH("RIGHT")
  if style == "numerals" then
    frame.nowLabel:SetText(now .. " " .. RL.Roman(step)); frame.nowCount:SetText("of " .. RL.Roman(total))
  elseif style == "line" then
    frame.nowLabel:SetText(("%s %d / %d"):format(now:upper(), step, total)); frame.nowCount:SetText((zone or ""):upper())
  elseif style == "work" then
    frame.nowLabel:SetText(now:upper()); frame.nowCount:SetText(("#%03d/%03d"):format(step, total))
  elseif style == "segments" then
    frame.nowLabel:SetText(("%s %d/%d"):format(now:upper(), step, total)); frame.nowCount:SetText((zone or ""):upper())
  else
    frame.nowLabel:SetText(now); frame.nowCount:SetText(("%d of %d"):format(step, total))
  end
  if style == "segments" then
    frame.barBg:Hide(); frame.barFill:Hide()
    local lit = math.floor(frac * SEGS + 0.5)
    local w = (barW - (SEGS - 1) * 3) / SEGS
    for i, t in ipairs(g.segs) do
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 14 + (i - 1) * (w + 3), -(top + 18)); t:SetSize(w, 6)
      Shade(t, i <= lit and acc or { 1, 1, 1 }, i <= lit and 1 or 0.15); t:Show()
    end
    return 4
  elseif style == "moons" then
    frame.barBg:Hide(); frame.barFill:Hide()
    local v = frac * MOONS
    for i, t in ipairs(g.moons) do
      local kind = (i <= math.floor(v)) and "full" or ((i - v < 0.5 and i - 1 < v) and "half" or "empty")
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 14 + (i - 1) * 18, -(top + 17))
      Tex(t, "Moon_" .. kind, { 0.91, 0.93, 1 }); t:Show()
    end
    return 8
  end
  return 0
end

-- Called by the guide under the step text, inside the "Now" box. Adds the timeline, the work order tiles or the sketch
-- map and returns their height.
function RL.SkinGuideBody(frame, y, s, steps, step)
  local g = frame._rlParts
  local p = Parts()
  if not (g and p and s and steps) then return 0 end
  local acc = Accent()
  if p.guide == "timeline" then
    local rows = {
      { steps[step - 1], "|cff8ea4b8Done: ", { 0.33, 0.4, 0.48 } },
      { steps[step + 1], "|cffffffffNext: ", { 0.71, 0.61, 1 } },
      { steps[step + 2], "|cffa9c3d6Then: ", { 0.71, 0.61, 1 } },
    }
    local used = 0
    for i, r in ipairs(rows) do
      local l = g.tl[i]
      if r[1] and r[1].txt then
        l.dot:ClearAllPoints(); l.dot:SetPoint("TOPLEFT", 16, -(y + 3 + used * 14)); Shade(l.dot, r[3]); l.dot:Show()
        l.fs:ClearAllPoints(); l.fs:SetPoint("TOPLEFT", 30, -(y + used * 14))
        l.fs:SetText(r[2] .. tostring(r[1].txt):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r"); l.fs:Show()
        used = used + 1
      end
    end
    return used * 14 + (used > 0 and 4 or 0)
  elseif p.guide == "work" then
    local xp, coin, eta = "-", "-", "-"
    local name = s.turnin or s.accept
    if type(name) == "table" then name = name[1] end
    local lib = RL.Lib and RL.Lib()
    local ids = name and lib and lib.Quest and lib.Quest.IdsByName and lib.Quest.IdsByName(name)
    local id = ids and ids[1]
    if id then
      local x = RL.QuestXPRaw and RL.QuestXPRaw(id)
      if x and x > 0 then xp = "+" .. x end
      local c = RL.QuestReward and RL.QuestReward(id)
      if c and c > 0 then coin = RL.GoldShort(c) end
    end
    local tgt = RL.Target and RL.Target(s)
    if tgt and tgt.map and tgt.x and RL.PlayerPos then
      local px, py = RL.PlayerPos(tgt.map)
      if px and py then
        local w, h = 1000, 667
        if RL.MapSize then w, h = RL.MapSize(tgt.map) end
        local yd = (((tgt.x / 100 - px) * w) ^ 2 + ((tgt.y / 100 - py) * h) ^ 2) ^ 0.5
        local sec = math.floor(yd / 7 + 0.5)        -- running speed, about 7 yards a second
        eta = ("%d:%02d"):format(math.floor(sec / 60), sec % 60)
      end
    end
    local vals = { { "XP", xp, { 0.44, 0.83, 0.42 } }, { "GOLD", coin, { 1, 0.81, 0.25 } }, { "ETA", eta, { 0.95, 0.9, 0.84 } } }
    local w = ((RL.BLOCK_W or 300) - 28 - 12) / 3
    for i, v in ipairs(vals) do
      local t = g.tiles[i]
      local x = 14 + (i - 1) * (w + 6)
      t.bg:ClearAllPoints(); t.bg:SetPoint("TOPLEFT", x, -y); t.bg:SetSize(w, 30); Shade(t.bg, { 0.1, 0.09, 0.07 }, 0.9); t.bg:Show()
      t.cap:ClearAllPoints(); t.cap:SetPoint("TOP", t.bg, "TOP", 0, -2); t.cap:SetText(v[1]); t.cap:Show()
      t.val:ClearAllPoints(); t.val:SetPoint("TOP", t.bg, "TOP", 0, -14); t.val:SetText(v[2]); t.val:Show()
      if t.val.SetTextColor then t.val:SetTextColor(v[3][1], v[3][2], v[3][3]) end
    end
    return 36
  elseif p.guide == "sketch" then
    -- the next stops on the map you stand on, scaled into a small box: you, then up to three stops
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local px, py = map and RL.PlayerPos and RL.PlayerPos(map)
    if not (map and px) then return 0 end
    local pts = { { x = px * 100, y = py * 100, n = "you" } }
    for k = step, math.min(#steps, step + 6) do
      local t = RL.Target and RL.Target(steps[k])
      if t and t.map == map and t.x and t.y then pts[#pts + 1] = { x = t.x, y = t.y, n = tostring(k) } end
      if #pts >= 4 then break end
    end
    if #pts < 2 then return 0 end
    local W, H = (RL.BLOCK_W or 300) - 32, 84
    local minx, maxx, miny, maxy = 100, 0, 100, 0
    for _, q in ipairs(pts) do minx = math.min(minx, q.x); maxx = math.max(maxx, q.x); miny = math.min(miny, q.y); maxy = math.max(maxy, q.y) end
    local sx = (W - 24) / math.max(1, maxx - minx)
    local sy = (H - 24) / math.max(1, maxy - miny)
    local sc = math.min(sx, sy)
    local function at(q) return 16 + 12 + (q.x - minx) * sc, y + 12 + (q.y - miny) * sc end
    local sk = g.sk
    sk.bg:ClearAllPoints(); sk.bg:SetPoint("TOPLEFT", 16, -y); sk.bg:SetSize(W, H); Shade(sk.bg, { 0.87, 0.8, 0.66 }, 0.16); sk.bg:Show()
    local dot = 1
    for i, q in ipairs(pts) do
      local x, yy = at(q)
      local st = sk.stops[i]
      st.t:ClearAllPoints(); st.t:SetPoint("CENTER", frame, "TOPLEFT", x, -yy)
      Tex(st.t, "Moon_" .. (i == 1 and "full" or "empty"), i == 1 and { 0.72, 0.3, 0.2 } or { 0.95, 0.89, 0.75 }); st.t:Show()
      st.n:ClearAllPoints(); st.n:SetPoint("LEFT", st.t, "RIGHT", 2, 0); st.n:SetText(q.n); st.n:Show()
      local nxt = pts[i + 1]
      if nxt then
        local x2, y2 = at(nxt)
        for k = 1, 7 do
          local d = sk.dots[dot]
          if d then
            local f = k / 8
            d:ClearAllPoints(); d:SetPoint("CENTER", frame, "TOPLEFT", x + (x2 - x) * f, -(yy + (y2 - yy) * f))
            Shade(d, { 0.72, 0.3, 0.2 }); d:Show(); dot = dot + 1
          end
        end
      end
    end
    return H + 6
  end
  return 0
end

-- ===================== Quest window rows =====================
local MAXSEG = 20
local function RowParts(row)
  if row._rlParts then return row._rlParts end
  local r = { segs = {} }
  r.marker = row:CreateTexture(nil, "OVERLAY"); r.marker:SetSize(9, 9); r.marker:SetPoint("LEFT", 0, 0)
  r.ring = row:CreateTexture(nil, "OVERLAY"); r.ring:SetSize(12, 12); r.ring:SetPoint("RIGHT", -56, 0)
  r.stampBg = row:CreateTexture(nil, "ARTWORK")
  r.stampBg:SetPoint("TOPRIGHT", 2, 0); r.stampBg:SetPoint("BOTTOMRIGHT", 2, 0); r.stampBg:SetWidth(70)
  for i = 1, MAXSEG do r.segs[i] = row:CreateTexture(nil, "ARTWORK") end
  row._rlParts = r
  return r
end

-- "7/12" in an objective, or the objective's own counts
function RL.ObjectiveCounts(o)
  if type(o) ~= "table" then return nil end
  local have, need = tonumber(o.numFulfilled), tonumber(o.numRequired)
  if not (have and need and need > 0) and type(o.text) == "string" then
    local a, b = o.text:match("(%d+)%s*/%s*(%d+)")
    have, need = tonumber(a), tonumber(b)
  end
  if have and need and need > 0 then return math.min(have, need), need end
  if o.finished ~= nil then return o.finished and 1 or 0, 1 end
  return nil
end

-- Called for each row of the quest window after its text was set. l.prog = { have, need } on an objective line,
-- l.questId and l.complete on a quest's title line.
function RL.SkinTrackerRow(row, l)
  local r = RowParts(row)
  r.marker:Hide(); r.ring:Hide(); r.stampBg:Hide()
  for _, t in ipairs(r.segs) do t:Hide() end
  -- 0.57: a quest item button sits at the very start of a title: the marker and the text move right of it
  local base = (l and l.useItem) and 17 or 0
  row.text:ClearAllPoints(); row.text:SetPoint("LEFT", base, 0)
  r.marker:ClearAllPoints(); r.marker:SetPoint("LEFT", base, 0)
  local p = Parts()
  if not (p and l) then return end
  local acc = Accent()
  local title = RL.SkinTitleColor and RL.SkinTitleColor() or acc
  if l.isTitle and p.marker then
    Tex(r.marker, "Marker_" .. p.marker, l.complete and { 0.4, 1, 0.4 } or title); r.marker:Show()
    row.text:ClearAllPoints(); row.text:SetPoint("LEFT", base + 12, 0)
    if row.text.GetWidth and row.text:GetWidth() > 24 then row.text:SetWidth(row.text:GetWidth() - 12) end
  end
  if l.isTitle and l.complete and p.stamp then
    row.right:SetText(p.stamp)
    Shade(r.stampBg, { 0.25, 0.75, 0.25 }, 0.35); r.stampBg:Show()
  end
  local pr = l.prog
  if not pr or not p.prog then return end
  local have, need = pr[1], pr[2]
  local frac = need > 0 and have / need or 0
  local style = p.prog
  local w = (row.text.GetWidth and row.text:GetWidth() or 246) - 12
  if w <= 0 then w = 234 end
  if style == "ring" then
    Tex(r.ring, "Ring_" .. math.floor(frac * 8 + 0.5), have >= need and { 0.4, 1, 0.4 } or acc); r.ring:Show()
    return
  end
  local h = (style == "line") and 1 or ((style == "squares" or style == "blocks") and 4 or (style == "ticks" and 2 or 2))
  local segmented = (style == "squares" or style == "blocks" or style == "ticks") and need > 1 and need <= MAXSEG
  local done = have >= need and { 0.4, 1, 0.4 } or acc
  if segmented then
    local gap = (style == "ticks") and 2 or 2
    local sw = (style == "ticks") and math.min(14, (w - (need - 1) * gap) / need) or math.min(6, (w - (need - 1) * gap) / need)
    for i = 1, need do
      local t = r.segs[i]
      t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", 12 + (i - 1) * (sw + gap), 0); t:SetSize(sw, h)
      Shade(t, i <= have and done or { 1, 1, 1 }, i <= have and 1 or 0.18); t:Show()
    end
  else
    local bg, fill = r.segs[1], r.segs[2]
    bg:ClearAllPoints(); bg:SetPoint("BOTTOMLEFT", 12, 0); bg:SetSize(w, h); Shade(bg, { 1, 1, 1 }, 0.12); bg:Show()
    fill:ClearAllPoints(); fill:SetPoint("BOTTOMLEFT", 12, 0); fill:SetSize(math.max(1, w * frac), h); Shade(fill, done); fill:Show()
  end
end

-- ===================== Quests here =====================
-- Called for each row of the quest list: a chip, a pill, a pennant or a note line behind it
function RL.SkinHereRow(row, shown)
  if not row then return end
  if not row._rlChip then
    row._rlChip = row:CreateTexture(nil, "BACKGROUND")
    row._rlChip:SetPoint("TOPLEFT", -3, 0); row._rlChip:SetPoint("BOTTOMRIGHT", 3, 0)
    row._rlChipEdge = row:CreateTexture(nil, "BORDER")
    row._rlChipEdge:SetPoint("TOPLEFT", -3, 0); row._rlChipEdge:SetPoint("BOTTOMLEFT", -3, 0); row._rlChipEdge:SetWidth(2)
  end
  local p = Parts()
  local style = p and p.here
  if not (shown and style) then row._rlChip:Hide(); row._rlChipEdge:Hide(); return end
  local acc = Accent()
  if style == "chips" then
    Shade(row._rlChip, acc, 0.10); Shade(row._rlChipEdge, acc, 0.8); row._rlChipEdge:Show()
  elseif style == "pills" then
    Shade(row._rlChip, acc, 0.14); row._rlChipEdge:Hide()
  elseif style == "pennants" then
    Shade(row._rlChip, { 0.49, 0.11, 0.09 }, 0.45); Shade(row._rlChipEdge, { 0.88, 0.72, 0.4 }, 1); row._rlChipEdge:Show()
  elseif style == "note" then
    Shade(row._rlChip, { 0.95, 0.9, 0.65 }, 0.10); row._rlChipEdge:Hide()
  end
  row._rlChip:Show()
end

-- ===================== RouteLite's own XP bar =====================
-- Off by default (Settings > XP bar). The game's bar is never touched: this is a bar of RouteLite's, in the skin's
-- style: your XP, the XP of the quests ready to turn in (green) and your rested XP (blue), with the level and a short line.
local xb
local XB_W = 520
function RL.SkinXPBarOn() return RouteLiteDB and RouteLiteDB.skinXPBar == true or false end
local function XPStyle()
  local p = Parts()
  return (p and p.xpbar) or "framed"
end
local function EnsureXPBar()
  if xb then return xb end
  xb = CreateFrame("Frame", "RouteLiteXPBar", UIParent, "BackdropTemplate")
  xb:SetSize(XB_W, 26)
  local pos = RouteLiteDB and RouteLiteDB.skinXPBarPos
  if type(pos) == "table" and type(pos[1]) == "string" then xb:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0)
  else xb:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 120) end
  xb:SetMovable(true); xb:EnableMouse(true); xb:SetClampedToScreen(true); xb:RegisterForDrag("LeftButton")
  xb:SetScript("OnDragStart", xb.StartMoving)
  xb:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    if RouteLiteDB and type(p) == "string" then RouteLiteDB.skinXPBarPos = { p, rp, x, y } end
  end)
  xb.level = xb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  xb.level:SetPoint("LEFT", 0, 0); xb.level:SetWidth(40); xb.level:SetJustifyH("LEFT")
  xb.info = xb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  xb.info:SetPoint("RIGHT", 0, 0); xb.info:SetWidth(170); xb.info:SetJustifyH("RIGHT"); xb.info:SetWordWrap(false)
  xb.edge = xb:CreateTexture(nil, "BORDER")
  xb.track = xb:CreateTexture(nil, "ARTWORK")
  xb.fill = xb:CreateTexture(nil, "ARTWORK", nil, 1)
  xb.ready = xb:CreateTexture(nil, "ARTWORK", nil, 2)
  xb.rest = xb:CreateTexture(nil, "ARTWORK", nil, 1)
  xb.blocks = {}
  for i = 1, 20 do xb.blocks[i] = xb:CreateTexture(nil, "ARTWORK", nil, 3) end
  if RL.AddTooltip then RL.AddTooltip(xb, "RouteLite XP bar", "Your XP (skin colour), quests ready to turn in (green) and rested XP (blue). Drag to move. Settings > XP bar turns it off.") end
  return xb
end

function RL.SkinXPBarRefresh()
  if not RL.SkinXPBarOn() then if xb then xb:Hide() end; return end
  EnsureXPBar()
  local cur, max = Num(UnitXP and UnitXP("player")) or 0, Num(UnitXPMax and UnitXPMax("player")) or 1
  if max <= 0 then max = 1 end
  local rested = Num(GetXPExhaustion and GetXPExhaustion()) or 0
  local rq = RL.ReadyQuestXP and RL.ReadyQuestXP()
  local ready = (type(rq) == "table" and Num(rq.total)) or 0
  local style = XPStyle()
  local acc = Accent()
  local x0, w = 44, XB_W - 44 - 178
  local h = (style == "line") and 3 or ((style == "tube") and 12 or (style == "blocks" and 12 or 10))
  local f, fr, fs = cur / max, math.min(1, (cur + ready) / max), math.min(1, (cur + rested) / max)
  xb.edge:Hide(); xb.track:Hide(); xb.fill:Hide(); xb.ready:Hide(); xb.rest:Hide()
  for _, t in ipairs(xb.blocks) do t:Hide() end
  if style == "blocks" then
    local n, gap = 20, 2
    local bw = (w - (n - 1) * gap) / n
    for i = 1, n do
      local t = xb.blocks[i]
      local at = i / n
      local c, a = { 1, 1, 1 }, 0.15
      if at <= f + 1e-6 then c, a = acc, 1 elseif at <= fr + 1e-6 then c, a = { 0.49, 0.94, 0.42 }, 1 elseif at <= fs + 1e-6 then c, a = { 0.3, 0.5, 1 }, 0.8 end
      t:ClearAllPoints(); t:SetPoint("LEFT", x0 + (i - 1) * (bw + gap), 0); t:SetSize(bw, h); Shade(t, c, a); t:Show()
    end
  else
    if style == "framed" or style == "tube" or style == "ribbon" then
      local pad = (style == "tube") and 3 or 2
      xb.edge:ClearAllPoints(); xb.edge:SetPoint("LEFT", x0 - pad, 0); xb.edge:SetSize(w + pad * 2, h + pad * 2)
      Shade(xb.edge, RL.SkinPreview and select(2, RL.SkinPreview(RL.Theme())) or { 0.5, 0.4, 0.2 }); xb.edge:Show()
    end
    xb.track:ClearAllPoints(); xb.track:SetPoint("LEFT", x0, 0); xb.track:SetSize(w, h); Shade(xb.track, { 0.05, 0.05, 0.05 }, 0.9); xb.track:Show()
    local function seg(t, from, to, c, a)
      if to <= from then return end
      t:ClearAllPoints(); t:SetPoint("LEFT", x0 + w * from, 0); t:SetSize(math.max(1, w * (to - from)), h); Shade(t, c, a or 1); t:Show()
    end
    seg(xb.rest, f, fs, { 0.3, 0.5, 1 }, 0.55)
    seg(xb.fill, 0, f, acc)
    seg(xb.ready, f, fr, { 0.44, 0.83, 0.42 })
  end
  xb.level:SetText(tostring(Num(UnitLevel and UnitLevel("player")) or ""))
  local pct = math.floor(f * 100 + 0.5)
  local kt = RL.KillsToLevel and RL.KillsToLevel()
  local kills = type(kt) == "table" and Num(kt.n) or nil
  xb.info:SetText(("%d%%%s%s"):format(pct, ready > 0 and ("  |cff7cf06b+" .. ready .. "|r") or "", kills and ("  " .. kills .. " kills") or ""))
  xb:Show()
end
function RL.SkinXPBarToggle()
  RouteLiteDB = RouteLiteDB or {}
  RouteLiteDB.skinXPBar = (not RouteLiteDB.skinXPBar) or nil
  RL.SkinXPBarRefresh()
end
function RL.SkinXPBarFrame() return xb end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "QUEST_LOG_UPDATE" }) do ev:RegisterEvent(e) end
local xbPending = false
ev:SetScript("OnEvent", function()
  if xbPending then return end
  xbPending = true
  C_Timer.After(0.3, function() xbPending = false; pcall(RL.SkinXPBarRefresh) end)
end)

-- After a skin change: the guide, the quest windows and the XP bar take the new skin's parts
function RL.SkinPartsChanged()
  for _, fn in ipairs({ "Refresh", "TrackerRefresh", "AvailRefresh", "SkinXPBarRefresh" }) do
    if RL[fn] then pcall(RL[fn]) end
  end
end
