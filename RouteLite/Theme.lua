-- Look of the windows: a dark warm background with a thin gold line and clipped (chamfered) corners, like the action bar
-- slots. Drawn with plain colored textures (no game art), so it works anywhere and follows every window as it grows.
--   RL.Style(frame, alpha)   styles a frame (replaces its backdrop); alpha is the opacity of the background
--   RL.StyleAlpha(frame[, a]) reads or sets that opacity (the side panels make themselves fully opaque)
--   /rlite theme [auto|gold|alliance|blue|minimal|undead|moonwood|magma|forge|arcane|journal|ghost|pixel|banner|scourge|kaldorei|goblin]
-- The look follows your side unless you pick one yourself: a Horde character gets the warm gold theme with its red
-- buttons, an Alliance character the blue one with blue buttons. One addon, the right look per character.
local _, RL = ...

local CUT = 3            -- size of the clipped corners, in pixels
local THEMES = {
  -- button = a tint laid over the game's own button art; nil leaves it as the game draws it (red)
  gold     = { border = { 0.76, 0.65, 0.43, 1 }, fill = { 0.07, 0.065, 0.055 } },
  -- 0.33: the Alliance crest blue, bright and saturated. Tinting the game's grey-turned button art can only darken it, so
  -- a second copy of the art is laid over it in additive light (glow) to bring the brightness back up.
  blue     = { border = { 0.25, 0.62, 1, 1 },    fill = { 0, 0, 0 }, button = { tint = { 0.16, 0.48, 1.0 }, glow = { 0.10, 0.34, 0.85 } } },
  -- Alliance: the windows keep the warm gold look, only the buttons turn the crest's blue (the game's button, tinted)
  alliance = { border = { 0.76, 0.65, 0.43, 1 }, fill = { 0.07, 0.065, 0.055 },
               button = { tint = { 0.16, 0.48, 1.0 }, glow = { 0.10, 0.34, 0.85 } } },
}
RL.ALLIANCE_BLUE = THEMES.alliance.button.tint
-- 0.30: colour skins, chosen in Menu > Skin or with /rlite theme NAME. Colours only, no image.
THEMES.minimal  = { border = { 0.36, 0.36, 0.36, 1 }, fill = { 0.02, 0.02, 0.02 },
                    button = { tint = { 0.80, 0.80, 0.80 } } }
THEMES.undead   = { border = { 0.48, 0.74, 0.38, 1 }, fill = { 0.035, 0.05, 0.035 },
                    button = { tint = { 0.78, 0.52, 1.0 } } }
THEMES.moonwood = { border = { 0.72, 0.80, 0.96, 1 }, fill = { 0.03, 0.05, 0.08 },
                    button = { tint = { 0.50, 1.0, 0.75 } } }
THEMES.magma    = { border = { 1.0, 0.46, 0.10, 1 }, fill = { 0.08, 0.03, 0.02 },
                    button = { tint = { 1.0, 0.62, 0.25 } } }
THEMES.horde = THEMES.gold

-- 0.45: full skins. Besides the colours they set the frame itself and the lettering:
--   cut      size of the clipped corners (0 = square), line = border thickness in pixels
--   band     a strip along the top of every window { height, {r,g,b,a} }
--   title    colour of the gold title lines (GameFontNormal), text = colour of the white lines (left as is when nil)
--   font     { title = file, body = file, tscale = size factor, bscale = size factor } from Media\Fonts (Settings > Look
--            can keep the game's font), ghost = no background or border: the text sits on the world
--   arrow    the direction arrow's colour; bars = colour of the progress bars that follow the skin
local F = "Interface\\AddOns\\RouteLite\\Media\\Fonts\\"
RL.SKIN_FONT_DIR = F
THEMES.forge    = { border = { 0.42, 0.33, 0.15, 1 }, fill = { 0.09, 0.075, 0.06 }, cut = 0, line = 2,
                    band = { 4, { 0.79, 0.64, 0.29, 1 } }, title = { 0.95, 0.85, 0.55 },
                    font = { title = F .. "Cinzel.ttf", tscale = 1.05 }, arrow = { 0.91, 0.76, 0.42 },
                    bars = { 0.79, 0.64, 0.29 }, button = { tint = { 0.85, 0.66, 0.30 } } }
THEMES.arcane   = { border = { 0.44, 0.89, 0.83, 0.55 }, fill = { 0.04, 0.06, 0.12 }, cut = 6, line = 1,
                    title = { 0.44, 0.89, 0.83 }, font = { title = F .. "SpaceGrotesk.ttf", tscale = 1.0 },
                    arrow = { 0.44, 0.89, 0.83 }, bars = { 0.44, 0.89, 0.83 }, button = { tint = { 0.30, 0.80, 0.78 } } }
THEMES.journal  = { border = { 0.54, 0.43, 0.27, 1 }, fill = { 0.20, 0.16, 0.11 }, cut = 2, line = 2,
                    band = { 2, { 0.48, 0.18, 0.10, 1 } }, title = { 0.96, 0.89, 0.72 }, text = { 0.93, 0.88, 0.78 },
                    font = { title = F .. "IMFell.ttf", body = F .. "AlegreyaSans.ttf", tscale = 1.15, bscale = 1.08 },
                    arrow = { 0.72, 0.30, 0.20 }, bars = { 0.72, 0.30, 0.20 }, button = { tint = { 0.70, 0.45, 0.28 } } }
THEMES.ghost    = { border = { 1, 1, 1, 0 }, fill = { 0, 0, 0 }, ghost = true, alpha = 0.12, cut = 0, line = 1,
                    title = { 0.75, 0.91, 1 }, font = { title = F .. "BarlowCondensed.ttf", tscale = 1.15 },
                    arrow = { 1, 1, 1 }, bars = { 1, 1, 1 }, button = { tint = { 0.75, 0.80, 0.85 } } }
THEMES.pixel    = { border = { 0.96, 0.95, 0.87, 1 }, fill = { 0.11, 0.10, 0.23 }, cut = 0, line = 3,
                    title = { 1, 0.82, 0.25 }, font = { title = F .. "PressStart2P.ttf", body = F .. "VT323.ttf", tscale = 0.72, bscale = 1.3 },
                    arrow = { 1, 0.82, 0.25 }, bars = { 1, 0.82, 0.25 }, button = { tint = { 0.55, 0.50, 1.0 } } }
THEMES.banner   = { border = { 0.16, 0.05, 0.04, 1 }, fill = { 0.30, 0.09, 0.07 }, cut = 0, line = 3,
                    band = { 3, { 0.88, 0.72, 0.40, 1 } }, title = { 0.94, 0.85, 0.66 },
                    font = { title = F .. "GrenzeGotisch.ttf", tscale = 1.2 }, arrow = { 0.85, 0.82, 0.77 },
                    bars = { 0.88, 0.72, 0.40 }, button = { tint = { 0.80, 0.22, 0.18 } } }
THEMES.scourge  = { border = { 0.81, 0.78, 0.69, 1 }, fill = { 0.086, 0.10, 0.10 }, cut = 8, line = 2,
                    band = { 3, { 0.65, 0.94, 0.29, 1 } }, title = { 0.81, 0.78, 0.69 },
                    font = { title = F .. "UncialAntiqua.ttf", tscale = 1.05 }, arrow = { 0.65, 0.94, 0.29 },
                    bars = { 0.65, 0.94, 0.29 }, button = { tint = { 0.55, 0.85, 0.30 } } }
THEMES.kaldorei = { border = { 0.73, 0.77, 0.90, 1 }, fill = { 0.086, 0.07, 0.19 }, cut = 7, line = 1,
                    title = { 0.91, 0.93, 1 }, font = { title = F .. "Cormorant.ttf", tscale = 1.25 },
                    arrow = { 0.91, 0.93, 1 }, bars = { 0.79, 0.72, 1 }, button = { tint = { 0.60, 0.55, 1.0 } } }
THEMES.goblin   = { border = { 0.73, 0.51, 0.18, 1 }, fill = { 0.165, 0.14, 0.125 }, cut = 2, line = 3,
                    band = { 5, { 1, 0.81, 0.25, 1 } }, stripes = true, title = { 1, 0.81, 0.25 },
                    font = { title = F .. "Bungee.ttf", tscale = 0.9 }, arrow = { 1, 0.81, 0.25 },
                    bars = { 0.44, 0.83, 0.42 }, button = { tint = { 0.95, 0.70, 0.25 } } }

-- 0.46: the parts of each full skin taken from its mockup (SkinParts.lua draws them)
--   guide  how the "Now" heading shows the step: big (large number), timeline (done / now / next), sketch (a small map
--          of the next stops), line (thin bar, capitals), segments (ten blocks), numerals (Roman), moons (moon phases),
--          work (work order: XP, gold and time tiles)
--   prog   the objectives' progress in the quest window: bar, line, ring, squares, ticks, blocks
--   marker a small shape before each quest title; stamp = the word stamped on a finished quest
--   names  the windows' titles; here = how the quests here are drawn (chips, pills, note, pennants); xpbar = the style
--          of RouteLite's own XP bar (framed, line, blocks, ribbon, tube)
THEMES.forge.parts    = { guide = "big", prog = "bar", here = "chips", xpbar = "framed", names = { tracker = "Quests", here = "Quests here", now = "Step" } }
THEMES.arcane.parts   = { guide = "timeline", prog = "ring", here = "pills", xpbar = "line", names = { tracker = "Quests", here = "Here", now = "Now" } }
THEMES.journal.parts  = { guide = "sketch", prog = "squares", here = "note", xpbar = "ribbon", stamp = "done!",
                          names = { tracker = "Errands", here = "Also around here", now = "Leaf" } }
THEMES.ghost.parts    = { guide = "line", prog = "ticks", here = "chips", xpbar = "line", names = { tracker = "QUESTS", here = "HERE", now = "STEP" } }
THEMES.pixel.parts    = { guide = "segments", prog = "blocks", here = "chips", xpbar = "blocks", marker = "diamond", stamp = "COMPLETE!",
                          names = { tracker = "LOG", here = "HERE", now = "QUEST" } }
THEMES.banner.parts   = { guide = "numerals", prog = "bar", here = "pennants", xpbar = "framed", marker = "diamond",
                          names = { tracker = "Orders", here = "Nearby", now = "Step" } }
THEMES.scourge.parts  = { guide = "segments", prog = "bar", here = "chips", xpbar = "framed", marker = "skull",
                          names = { tracker = "Ledger", here = "Here", now = "Your will be done" } }
THEMES.kaldorei.parts = { guide = "moons", prog = "line", here = "pills", xpbar = "line", marker = "leaf",
                          names = { tracker = "Tasks", here = "Nearby", now = "Now" } }
THEMES.goblin.parts   = { guide = "work", prog = "bar", here = "chips", xpbar = "tube", stamp = "PAID OUT",
                          names = { tracker = "Contracts", here = "On offer", now = "Work order" } }
function RL.SkinParts() local th = THEMES[RL.Theme()]; return th and th.parts end

-- The skins offered in the Menu, in this order. "auto" is no skin of its own: your side picks gold or alliance.
local SKIN_LIST = {
  { key = "auto", label = "Auto (your side)" },
  { key = "gold", label = "Gold (Horde)" },
  { key = "alliance", label = "Alliance" },
  { key = "blue", label = "Blue" },
  { key = "minimal", label = "Minimal" },
  { key = "undead", label = "Undead" },
  { key = "moonwood", label = "Moonwood" },
  { key = "magma", label = "Magma" },
  -- 0.45: full skins (frame, lettering, arrow)
  { key = "forge", label = "Forge", full = true },
  { key = "arcane", label = "Arcane glass", full = true },
  { key = "journal", label = "Field journal", full = true },
  { key = "ghost", label = "Ghost HUD", full = true },
  { key = "pixel", label = "Pixel quest", full = true },
  { key = "banner", label = "War banner", full = true },
  { key = "scourge", label = "Scourge", full = true },
  { key = "kaldorei", label = "Kaldorei", full = true },
  { key = "goblin", label = "Goblin", full = true },
}
function RL.SkinList() return SKIN_LIST end
-- the skin chosen by hand, or "auto"
function RL.SkinChosen()
  local n = RouteLiteDB and RouteLiteDB.theme
  if n == "horde" then n = "gold" end
  return THEMES[n] and n or "auto"
end
function RL.SkinLabel(key)
  for _, e in ipairs(SKIN_LIST) do if e.key == key then return e.label end end
  return key
end
local styled = {}        -- every styled frame, to recolor them when the theme changes
local function IsStyled(f) return type(f._rlLine) == "table" end
local function Neg(v) return v == 0 and 0 or -v end        -- no negative zero

-- The theme for this character when nothing was chosen by hand
local function SideTheme()
  local side = UnitFactionGroup and UnitFactionGroup("player")
  return (side == "Alliance") and "alliance" or "gold"
end

function RL.Theme()
  local n = RouteLiteDB and RouteLiteDB.theme
  return THEMES[n] and n or SideTheme()
end

local function Paint(t, r, g, b, a)
  if t.SetColorTexture then t:SetColorTexture(r, g, b, a) else t:SetTexture(r, g, b, a) end
end

-- 0.31.1: a themed button keeps the game's own button art (the same shape, shine and gold text as the red ones): its
-- pieces are turned grey (SetDesaturated) and tinted with the skin's colour (SetVertexColor). Only the game's panel
-- buttons are touched (the ones with the Left / Middle / Right pieces, or with the game's red button texture); the rows of
-- the lists, the small x and the other plain clickable lines are left alone. No skin colour: the red art comes back.
local function ButtonPieces(b)
  if b.Left and b.Middle and b.Right then return { b.Left, b.Middle, b.Right } end
  local n = b.GetNormalTexture and b:GetNormalTexture()
  local path = n and n.GetTexture and n:GetTexture()
  if type(path) == "string" and path:lower():find("ui%-panel%-button") then
    local out = { n }
    for _, get in ipairs({ "GetPushedTexture", "GetDisabledTexture" }) do
      local t = b[get] and b[get](b)
      if t then out[#out + 1] = t end
    end
    return out
  end
  return nil
end
RL.ThemeButtonPieces = ButtonPieces

-- The additive copy of one piece of the button art (see "glow" above), made once, kept in step with the piece
local function GlowOf(b, t, make)
  local g = t._rlGlow
  if g or not make then return g end
  if not b.CreateTexture then return nil end
  local ok, tex = pcall(b.CreateTexture, b, nil, "ARTWORK", nil, 7)
  if not ok or not tex then return nil end
  if tex.SetAllPoints then pcall(tex.SetAllPoints, tex, t) end
  if tex.SetBlendMode then pcall(tex.SetBlendMode, tex, "ADD") end
  t._rlGlow = tex
  return tex
end
local function SyncGlow(t)
  local g = t._rlGlow
  if not g then return end
  local okP, path = pcall(t.GetTexture, t)
  if okP and path then pcall(g.SetTexture, g, path) end
  if t.GetTexCoord and g.SetTexCoord then
    local okC, a, b2, c, d, e, f, gg, h = pcall(t.GetTexCoord, t)
    if okC and a then pcall(g.SetTexCoord, g, a, b2, c, d, e, f, gg, h) end
  end
  if g.SetDesaturated then pcall(g.SetDesaturated, g, true) end
end

-- 0.54: the clean look. The game's button art is hidden and the button is drawn flat: a dark fill a little lighter than
-- the window, a thin border in the skin's colour, the label in the skin's title colour, lighter under the mouse.
-- Settings > Look "Flat buttons" (on by default) brings the game's art back when off.
function RL.ButtonsFlat() return not (RouteLiteDB and RouteLiteDB.buttonLook == "classic") end
function RL.ButtonLookToggle()
  RouteLiteDB = RouteLiteDB or {}
  RouteLiteDB.buttonLook = RL.ButtonsFlat() and "classic" or nil
  RL.ThemeRetint()
end
local function FlatPaint(b, hover)
  local f = b._rlFlat
  if not f then return end
  local th = f.th or THEMES.gold
  local fill, bc = th.fill or { 0.07, 0.065, 0.055 }, th.border or { 0.76, 0.65, 0.43, 1 }
  local up = hover and 0.10 or 0.05
  Paint(f.bg, math.min(1, fill[1] + up), math.min(1, fill[2] + up), math.min(1, fill[3] + up * 0.8), 0.95)
  local a = hover and 0.95 or 0.55
  for _, e in ipairs(f.edges) do Paint(e, bc[1], bc[2], bc[3], a) end
end
local function FlatButton(b, th, on)
  local f = b._rlFlat
  if on and not f then
    if not b.CreateTexture then return end
    f = { edges = {} }
    f.bg = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    if f.bg.SetAllPoints then f.bg:SetAllPoints(b) end
    local sides = { { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
                    { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }
    for _, sd in ipairs(sides) do
      local e = b:CreateTexture(nil, "BORDER", nil, 1)
      e:SetPoint(sd[1], b, sd[1], 0, 0); e:SetPoint(sd[2], b, sd[2], 0, 0)
      if sd[3] then e:SetWidth(sd[3]) else e:SetHeight(sd[4]) end
      f.edges[#f.edges + 1] = e
    end
    b._rlFlat = f
    if b.HookScript then
      pcall(b.HookScript, b, "OnEnter", function(self) if self._rlFlat and self._rlFlat.on then FlatPaint(self, true) end end)
      pcall(b.HookScript, b, "OnLeave", function(self) if self._rlFlat and self._rlFlat.on then FlatPaint(self, false) end end)
    end
  end
  if not f then return end
  f.on, f.th = on and true or false, th
  for _, t in ipairs({ f.bg, unpack(f.edges) }) do if on then t:Show() else t:Hide() end end
  local hl = b.GetHighlightTexture and b:GetHighlightTexture()
  if hl and hl.SetAlpha then pcall(hl.SetAlpha, hl, on and 0 or 1) end
  local fs = b.GetFontString and b:GetFontString()
  if fs and fs.SetTextColor then
    local c = (on and th and th.title) or { 1, 0.82, 0 }
    pcall(fs.SetTextColor, fs, c[1], c[2], c[3])
  end
  if on then FlatPaint(b, false) end
end
RL.ThemeFlatButton = FlatButton

local function SkinButton(b, style, th)
  if not (b.GetObjectType and b:GetObjectType() == "Button") then return end
  local pieces = ButtonPieces(b)
  if not pieces then return end
  local flat = RL.ButtonsFlat() and not b._rlNoFlat
  for _, t in ipairs(pieces) do if t.SetAlpha then pcall(t.SetAlpha, t, flat and 0 or 1) end end
  FlatButton(b, th, flat)
  if flat then
    for _, t in ipairs(pieces) do if t._rlGlow then pcall(t._rlGlow.Hide, t._rlGlow) end end
    b._rlTint, b._rlGlowColor = nil, nil
    return
  end
  local tint = style and style.tint
  local glow = tint and style.glow
  -- only the pieces always on screen get a glow: the three pieces of the game's button, or its normal texture (the pushed
  -- and disabled textures are shown only now and then, a glow of theirs would sit on the button all the time)
  local lit = (b.Left and b.Middle and b.Right) and #pieces or 1
  for i, t in ipairs(pieces) do
    if t.SetDesaturated then pcall(t.SetDesaturated, t, tint ~= nil) end
    if t.SetVertexColor then
      if tint then pcall(t.SetVertexColor, t, tint[1], tint[2], tint[3], 1) else pcall(t.SetVertexColor, t, 1, 1, 1, 1) end
    end
    local g = GlowOf(b, t, glow ~= nil and i <= lit)
    if g then
      if glow then
        SyncGlow(t)
        pcall(g.SetVertexColor, g, glow[1], glow[2], glow[3], 1)
        pcall(g.Show, g)
      else
        pcall(g.Hide, g)
      end
    end
  end
  -- the game swaps the art of the pieces when the button is pressed and released: the glow follows
  if glow and not b._rlGlowHooked and b.HookScript then
    b._rlGlowHooked = true
    local function resync()
      local ps = ButtonPieces(b)
      if ps and b._rlTint then for _, t in ipairs(ps) do SyncGlow(t) end end
    end
    for _, ev in ipairs({ "OnMouseDown", "OnMouseUp", "OnEnable", "OnDisable", "OnShow" }) do pcall(b.HookScript, b, ev, resync) end
  end
  b._rlTint = tint
  b._rlGlowColor = glow
end

local function TintButtons(frame, style, th)
  local okKids, kids = pcall(function() return { frame:GetChildren() } end)
  if not okKids then return end
  th = th or THEMES[RL.Theme()]
  for _, c in ipairs(kids or {}) do
    if type(c) == "table" then
      pcall(SkinButton, c, style, th)
      if c.GetChildren then TintButtons(c, style, th) end
    end
  end
end

local MAXCUT = 10        -- 0.45: the largest corner a skin can ask for
local function Cut(th) return math.min(MAXCUT, math.max(0, th.cut or CUT)) end
local function Line(th) return math.max(1, th.line or 1) end

-- 0.45: places the background, border and band for the skin's corner and border size (on a skin change only)
local function Layout(frame, th)
  local cut, w = Cut(th), Line(th)
  local F, B = frame._rlFill, frame._rlLine
  local function at(t, p1, x1, y1, p2, x2, y2, tw, th2)
    t:ClearAllPoints(); t:SetPoint(p1, x1, y1)
    if p2 then t:SetPoint(p2, x2, y2) end
    if tw then t:SetWidth(tw) end
    if th2 then t:SetHeight(th2) end
    t:Show()
  end
  -- background: the middle, plus one row per pixel of the corner at the top and at the bottom, shorter towards it
  at(F[1], "TOPLEFT", 0, Neg(cut), "BOTTOMRIGHT", 0, cut)
  for i = 0, MAXCUT - 1 do
    local top, bot = F[2 + i * 2], F[3 + i * 2]
    if i < cut then
      local inset = cut - i
      at(top, "TOPLEFT", inset, Neg(i), "TOPRIGHT", -inset, Neg(i), nil, 1)
      at(bot, "BOTTOMLEFT", inset, i, "BOTTOMRIGHT", -inset, i, nil, 1)
    else top:Hide(); bot:Hide() end
  end
  -- the four straight sides, w pixels thick
  at(B[1], "TOPLEFT", cut, 0, "TOPRIGHT", -cut, 0, nil, w)
  at(B[2], "BOTTOMLEFT", cut, 0, "BOTTOMRIGHT", -cut, 0, nil, w)
  at(B[3], "TOPLEFT", 0, Neg(cut), "BOTTOMLEFT", 0, cut, w, nil)
  at(B[4], "TOPRIGHT", 0, Neg(cut), "BOTTOMRIGHT", 0, cut, w, nil)
  -- the clipped corners: one w x w square per step, stepping diagonally
  for i = 0, MAXCUT - 1 do
    local a, b = cut - 1 - i, i
    local t1, t2, t3, t4 = B[5 + i * 4], B[6 + i * 4], B[7 + i * 4], B[8 + i * 4]
    if i < cut then
      at(t1, "TOPLEFT", a, Neg(b), nil, nil, nil, w, w)
      at(t2, "TOPRIGHT", Neg(a), Neg(b), nil, nil, nil, w, w)
      at(t3, "BOTTOMLEFT", a, b, nil, nil, nil, w, w)
      at(t4, "BOTTOMRIGHT", Neg(a), b, nil, nil, nil, w, w)
    else t1:Hide(); t2:Hide(); t3:Hide(); t4:Hide() end
  end
  -- the band along the top
  local band = frame._rlBand
  if band then
    if th.band and not frame._rlNoBand then
      at(band, "TOPLEFT", math.max(cut, w), Neg(w), "TOPRIGHT", -math.max(cut, w), Neg(w), nil, th.band[1])
      if th.stripes then
        band:SetTexture("Interface\\AddOns\\RouteLite\\Media\\Stripes")
        if band.SetHorizTile then pcall(band.SetHorizTile, band, true) end
        if band.SetVertexColor then band:SetVertexColor(1, 1, 1, 1) end
      else
        local c = th.band[2]
        Paint(band, c[1], c[2], c[3], c[4] or 1)
      end
    else band:Hide() end
  end
  frame._rlLayout = RL.Theme()
end

-- 0.45: the skin's lettering. Every text of a styled window is noted once with its own font; gold lines (the game's
-- GameFontNormal family: titles and headings) take the skin's title font, the others its body font. With no skin font
-- (or "Skin font" off in Settings > Look) the text goes back to what it was.
local function FontOn() return not (RouteLiteDB and RouteLiteDB.skinFont == false) end
RL.SkinFontOn = FontOn
local function FontRole(fs)
  if fs._rlRole then return fs._rlRole end
  local obj = fs.GetFontObject and fs:GetFontObject()
  local name = obj and obj.GetName and obj:GetName() or (type(fs._font) == "string" and fs._font) or ""
  fs._rlRole = (type(name) == "string" and name:find("^GameFontNormal")) and "title" or "body"
  return fs._rlRole
end
-- 0.47.1: a button's label must stay inside its button: a wide lettering steps down a size at a time (to 60 %)
local function Fit(fs, path, size, flags, maxW)
  if not (maxW and maxW > 8 and fs.GetStringWidth) then return end
  local s = size
  local ok, w = pcall(fs.GetStringWidth, fs)
  while ok and type(w) == "number" and w > maxW and s > math.max(6, math.floor(size * 0.6)) do
    s = s - 1
    pcall(fs.SetFont, fs, path, s, flags)
    ok, w = pcall(fs.GetStringWidth, fs)
  end
end
-- button = the button the label sits on: its label takes the skin's body lettering (never the wide title one) and is
-- made to fit
local function ApplyFont(fs, th, button)
  if not (fs.GetFont and fs.SetFont) then return end
  if fs._rlOwnFont then return end                   -- 0.53.1: a skin part that sets its own lettering (SkinParts)
  -- 0.53.1: done once per skin, so it can run after every refresh and only reach the texts made since
  local stamp = tostring(RL.Theme()) .. (FontOn() and "+" or "-")
  if fs._rlStamp == stamp then return end
  fs._rlStamp = stamp
  if not fs._rlFont0 then
    local ok, path, size, flags = pcall(fs.GetFont, fs)
    if not ok or not path then return end
    fs._rlFont0 = { path, size, flags }
  end
  local o = fs._rlFont0
  local f = FontOn() and th.font
  local role = button and "body" or FontRole(fs)
  local path = f and f[role]
  local maxW
  if button and button.GetWidth then
    local okW, bw = pcall(button.GetWidth, button)
    if okW and type(bw) == "number" then maxW = bw - 6 end
  end
  if path then
    local scale = (role == "title" and f.tscale or f.bscale) or 1
    local size = math.floor((o[2] or 12) * scale + 0.5)
    pcall(fs.SetFont, fs, path, size, o[3] or "")
    fs._rlSkinFont = path
    Fit(fs, path, size, o[3] or "", maxW)
  elseif fs._rlSkinFont then
    pcall(fs.SetFont, fs, o[1], o[2], o[3])
    fs._rlSkinFont = nil
  end
  if th.ghost and fs.SetShadowOffset then
    pcall(fs.SetShadowOffset, fs, 1, -1); pcall(fs.SetShadowColor, fs, 0, 0, 0, 1)
  end
  -- 0.47.2: the game draws nothing for a text whose font changed until the text is set again (the labels went blank
  -- after a skin change until /reload): give it its own text back
  if fs.GetText and fs.SetText then
    local okT, t = pcall(fs.GetText, fs)
    if okT and type(t) == "string" and t ~= "" then pcall(fs.SetText, fs, ""); pcall(fs.SetText, fs, t) end
  end
end
-- 0.53.1: code that switches a text to another game font (the guide's step: large, or normal when folded) goes
-- through here, so the text keeps the skin's lettering at the new size and a later skin change starts from the
-- right font (before, the next refresh put the game's font back and the skin change "restored" the wrong one)
function RL.SetFontObj(fs, obj)
  if not (fs and obj and fs.SetFontObject) then return end
  fs:SetFontObject(obj)
  fs._rlFont0, fs._rlRole, fs._rlSkinFont, fs._rlStamp = nil, nil, nil, nil
  local th = THEMES[RL.Theme()]
  if th then ApplyFont(fs, th) end
end
local function FontsIn(frame, th, depth)
  if depth > 8 then return end
  -- a button's own label first: it takes the body lettering and is fitted (0.53.1: before its regions, since a text
  -- is now done once per skin)
  if frame.GetFontString then
    local ok, fs = pcall(frame.GetFontString, frame)
    if ok and type(fs) == "table" then ApplyFont(fs, th, frame) end
  end
  if frame.GetRegions then
    local ok, regions = pcall(function() return { frame:GetRegions() } end)
    if ok then
      for _, r in ipairs(regions) do
        if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "FontString" then ApplyFont(r, th) end
      end
    end
  end
  local okKids, kids = pcall(function() return { frame:GetChildren() } end)
  if okKids then for _, c in ipairs(kids or {}) do if type(c) == "table" then FontsIn(c, th, depth + 1) end end end
end
-- the skin's title lettering (nil when the skin has none or the skin fonts are off)
function RL.SkinTitleFont()
  local th = THEMES[RL.Theme()]
  if not (th and th.font and th.font.title) then return nil end
  if RL.SkinFontOn and not RL.SkinFontOn() then return nil end
  return th.font.title
end
function RL.SkinFonts(frame)
  local th = THEMES[RL.Theme()]
  if frame then FontsIn(frame, th, 0) end
end

local function Recolor(frame)
  local th = THEMES[RL.Theme()]
  if frame._rlLayout ~= RL.Theme() then Layout(frame, th) end
  local alpha = type(frame._rlAlpha) == "number" and frame._rlAlpha or 0.9
  if th.ghost and not frame._rlKeep then alpha = th.alpha or 0 end
  local fc = type(frame._rlFillColor) == "table" and frame._rlFillColor or th.fill
  for _, t in ipairs(frame._rlFill) do Paint(t, fc[1], fc[2], fc[3], alpha) end
  local bc = type(frame._rlBorder) == "table" and frame._rlBorder or th.border
  for _, t in ipairs(frame._rlLine) do Paint(t, bc[1], bc[2], bc[3], bc[4] or 1) end
  TintButtons(frame, th.button)
  FontsIn(frame, th, 0)
end
RL.SkinRelayout = function(frame) frame._rlLayout = nil; Recolor(frame) end

-- Tints every styled window's buttons again. A window is styled the moment it is created, before its buttons exist,
-- so one pass right after the frame is built is what actually colors them.
function RL.ThemeRetint()
  local th = THEMES[RL.Theme()]
  for _, f in ipairs(styled) do TintButtons(f, th.button); FontsIn(f, th, 0) end
end
-- 0.53.1: rows and labels a window makes after it opened (the tracker's lines, the settings rows, the chart labels)
-- get the skin's lettering on the next frame. Cheap: a text already done for this skin is skipped.
local soon = false
function RL.SkinFontsSoon()
  if soon then return end
  soon = true
  local function run()
    soon = false
    local th = THEMES[RL.Theme()]
    if not th then return end
    for _, f in ipairs(styled) do if f.IsShown and f:IsShown() then FontsIn(f, th, 0) end end
  end
  if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end

function RL.Style(frame, alpha)
  if IsStyled(frame) then if alpha then frame._rlAlpha = alpha end; Recolor(frame); return end
  if C_Timer and C_Timer.After then C_Timer.After(0, RL.ThemeRetint) end      -- once this frame's buttons exist
  if frame.SetBackdrop then frame:SetBackdrop(nil) end           -- no square backdrop under our own drawing
  frame._rlAlpha, frame._rlFill, frame._rlLine = alpha or 0.9, {}, {}
  local F, B = frame._rlFill, frame._rlLine
  local function tex(list, layer, sub)
    local t = frame:CreateTexture(nil, layer, nil, sub)
    list[#list + 1] = t
    return t
  end
  -- made once for the largest corner; Layout places (or hides) them for the skin in use
  tex(F, "BACKGROUND", -8)
  for _ = 1, MAXCUT * 2 do tex(F, "BACKGROUND", -8) end
  for _ = 1, 4 + MAXCUT * 4 do tex(B, "BORDER", 0) end
  frame._rlBand = frame:CreateTexture(nil, "BORDER", nil, 1)

  -- code written for a backdrop keeps working: the old calls now act on the drawing
  frame.SetBackdropColor = function(self, _, _, _, a) if a then self._rlAlpha = a end; Recolor(self) end
  frame.SetBackdropBorderColor = function(self, r, g, b, a) self._rlBorder = { r, g, b, a or 1 }; Recolor(self) end
  -- text added after the window was built gets the skin's lettering when it opens
  if frame.HookScript then frame:HookScript("OnShow", function(self) FontsIn(self, THEMES[RL.Theme()], 0) end) end
  styled[#styled + 1] = frame
  Recolor(frame)
end

-- 0.45: what the other modules ask the skin
function RL.SkinArrowColor()
  local th = THEMES[RL.Theme()]
  if RL.SkinArrowTexture() then return nil end          -- the skin's own arrow picture has its colours
  return th.arrow
end
-- 0.46: the full skins have an arrow picture of their own (Media\Arrow_<skin>.tga), unless Settings > Arrow keeps the classic one
function RL.ArrowStyleClassic() return RouteLiteDB and RouteLiteDB.arrowStyle == "classic" or false end
function RL.ArrowStyleToggle()
  RouteLiteDB = RouteLiteDB or {}
  RouteLiteDB.arrowStyle = (RouteLiteDB.arrowStyle ~= "classic") and "classic" or nil
  if RL.ArrowSkinChanged then RL.ArrowSkinChanged() end
end
function RL.SkinArrowTexture()
  local key = RL.Theme()
  local th = THEMES[key]
  if not (th and th.font) or RL.ArrowStyleClassic() then return nil end
  return "Interface\\AddOns\\RouteLite\\Media\\Arrow_" .. key
end
function RL.SkinBarColor() local th = THEMES[RL.Theme()]; return th.bars end
function RL.SkinTitleColor() local th = THEMES[RL.Theme()]; return th.title end
function RL.SkinIsFull(key) local th = THEMES[key or RL.Theme()]; return th and th.font ~= nil end
function RL.SkinPreview(key)
  local th = THEMES[key] or THEMES[SideTheme()]
  return th.fill, th.border, th.bars or th.border, th.band and th.band[2], th.title
end

-- Colors of its own for one frame (the attention box): they stay when the theme changes
function RL.StyleColors(frame, fill, border)
  if not IsStyled(frame) then return end
  frame._rlFillColor, frame._rlBorder, frame._rlKeep = fill, border, true
  Recolor(frame)
end

function RL.StyleAlpha(frame, a)
  if a and IsStyled(frame) then frame._rlAlpha = a; Recolor(frame) end
  return type(frame._rlAlpha) == "number" and frame._rlAlpha or nil
end

function RL.ThemeSet(name)
  if not THEMES[name] then return false end
  if RouteLiteDB then RouteLiteDB.theme = name end
  for _, f in ipairs(styled) do
    if not f._rlKeep then f._rlBorder = nil end
    Recolor(f)
  end
  RL.ThemeRetint()
  if RL.ArrowSkinChanged then RL.ArrowSkinChanged() end
  if RL.SkinPartsChanged then RL.SkinPartsChanged() end
  return true
end

-- Settings > Look: the skin's own lettering on or off
function RL.SkinFontToggle()
  RouteLiteDB = RouteLiteDB or {}
  if RouteLiteDB.skinFont == false then RouteLiteDB.skinFont = nil else RouteLiteDB.skinFont = false end
  RL.ThemeRetint()
end

-- Back to the look of your side
function RL.ThemeAuto()
  if RouteLiteDB then RouteLiteDB.theme = nil end
  for _, f in ipairs(styled) do
    if not f._rlKeep then f._rlBorder = nil end
    Recolor(f)
  end
  RL.ThemeRetint()
  if RL.ArrowSkinChanged then RL.ArrowSkinChanged() end
  if RL.SkinPartsChanged then RL.SkinPartsChanged() end
end

-- Menu > Skin: "auto" or a skin's key
function RL.SkinSet(key)
  if key == "auto" then RL.ThemeAuto(); return true end
  return RL.ThemeSet(key)
end

local function SkinNames()
  local t = {}
  for _, e in ipairs(SKIN_LIST) do t[#t + 1] = e.key end
  return table.concat(t, ", ")
end

function RL.ThemeCommand(arg)
  arg = (arg or ""):lower():match("^%s*(%S*)")
  if arg == "" then
    RL.Print(("Skin: %s (your side picks it unless you choose). /rlite theme NAME: %s."):format(RL.SkinLabel(RL.SkinChosen()), SkinNames()))
  elseif arg == "auto" then
    RL.ThemeAuto()
    RL.Print("Skin: follows your side again (" .. RL.Theme() .. ").")
  elseif RL.ThemeSet(arg) then
    RL.Print("Skin: " .. RL.SkinLabel(arg) .. ".")
  else
    RL.Print("Unknown skin. Try: " .. SkinNames() .. ".")
  end
  if RL.MenuRefresh then RL.MenuRefresh() end
end

-- 0.47.2: every skin lettering is loaded once at startup on a hidden text, so the first skin change finds them ready
do
  local holder = CreateFrame("Frame", nil, UIParent)
  holder:Hide()
  local done = {}
  for _, th in pairs(THEMES) do
    for _, key in ipairs({ "title", "body" }) do
      local path = th.font and th.font[key]
      if path and not done[path] then
        done[path] = true
        local fs = holder:CreateFontString(nil, "OVERLAY")
        if pcall(fs.SetFont, fs, path, 12, "") then fs:SetText("RouteLite") end
      end
    end
  end
end
