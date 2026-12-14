-- Calculator: a window of its own (Menu > Calculator, or /rlite calc) and a chat command (/rlite calc 12*(3+4)).
-- The text is never run as code. It is first checked against a short list of allowed characters (digits, the decimal
-- point, spaces, parentheses and + - * / % ^), then read by a small parser written here that only knows numbers and
-- those operators. Anything else is refused with a plain message.
local _, RL = ...

local MAX_LEN = 200
local HISTORY = 3

-- ===== The evaluator =====
-- Returns the number, or nil and a short reason.
function RL.CalcEval(text)
  if type(text) ~= "string" then return nil, "Nothing to compute" end
  if #text > MAX_LEN then return nil, "Too long" end
  if not text:match("^[%d%s%.%+%-%*/%%%^%(%)]*$") then return nil, "Only numbers and + - * / % ^ ( )" end
  local src = text:gsub("%s+", "")
  if src == "" then return nil, "Nothing to compute" end

  local pos = 1
  local function peek() return src:sub(pos, pos) end
  local function fail(msg) error({ calc = msg }, 0) end

  local expr
  local function number()
    local s = src:match("^%d*%.?%d*", pos)
    if s == "" or s == "." then fail("A number is missing") end
    pos = pos + #s
    return tonumber(s) or fail("Not a number: " .. s)
  end
  local function primary()
    local c = peek()
    if c == "(" then
      pos = pos + 1
      local v = expr()
      if peek() ~= ")" then fail("A ) is missing") end
      pos = pos + 1
      return v
    end
    return number()
  end
  local unary
  local function power()
    local base = primary()
    if peek() == "^" then
      pos = pos + 1
      return base ^ unary()                  -- 2^3^2 = 2^(3^2), and 2^-1 works
    end
    return base
  end
  function unary()
    local c = peek()
    if c == "-" then pos = pos + 1; return -unary() end
    if c == "+" then pos = pos + 1; return unary() end
    return power()
  end
  local function term()
    local v = unary()
    while true do
      local c = peek()
      if c == "*" then pos = pos + 1; v = v * unary()
      elseif c == "/" then
        pos = pos + 1
        local d = unary()
        if d == 0 then fail("Division by zero") end
        v = v / d
      elseif c == "%" then
        pos = pos + 1
        local d = unary()
        if d == 0 then fail("Division by zero") end
        v = v % d
      else return v end
    end
  end
  function expr()
    local v = term()
    while true do
      local c = peek()
      if c == "+" then pos = pos + 1; v = v + term()
      elseif c == "-" then pos = pos + 1; v = v - term()
      else return v end
    end
  end

  local ok, result = pcall(function()
    local v = expr()
    if pos <= #src then
      if peek() == ")" then fail("A ( is missing") end
      fail("Unexpected " .. peek())
    end
    return v
  end)
  if not ok then
    if type(result) == "table" and result.calc then return nil, result.calc end
    return nil, "Cannot compute this"
  end
  if result ~= result or result == math.huge or result == -math.huge then return nil, "Result too large" end
  return result
end

-- 3.5 -> "3.5", 1/3 -> "0.3333333333", 1e21 -> "1e+21"
function RL.CalcFormat(v)
  if type(v) ~= "number" then return tostring(v) end
  if v == math.floor(v) and math.abs(v) < 1e15 then return ("%d"):format(v) end
  local s = ("%.10g"):format(v)
  return s
end

-- ===== The window =====
-- 0.31.3: laid out like a desktop calculator. The line at the top is the sum you type or click (the keyboard works there
-- too); under it, in large figures, its result as you go. A memory row (MC MR M+ M- MS), then a 4 x 6 keypad:
--   %  CE  C  Del  /  1/x  x2  sqrt  /  7 8 9 x  /  4 5 6 -  /  1 2 3 +  /  +/-  0  .  =
-- % turns the number you are typing into a percentage (50 % -> 0.5); 1/x, x2, sqrt and +/- act on the whole line's value.
-- The History button shows the last three sums.
local frame, history, memory = nil, {}, nil
local DIV, MUL, SQUARE = "\195\183", "\195\151", "x\194\178"     -- the division and times signs, and x squared

local function Short(s, n)
  if #s <= n then return s end
  return "..." .. s:sub(#s - n + 4)
end

-- the display: figures in the large font, a message (in red) in the small one so it always fits
local function Big(text)
  if GameFontHighlightLarge then if RL.SetFontObj then RL.SetFontObj(frame.result, GameFontHighlightLarge) else frame.result:SetFontObject(GameFontHighlightLarge) end end
  frame.result:SetText(text)
end
local function Err(msg)
  if GameFontHighlightSmall then if RL.SetFontObj then RL.SetFontObj(frame.result, GameFontHighlightSmall) else frame.result:SetFontObject(GameFontHighlightSmall) end end
  frame.result:SetText("|cffff6060" .. msg .. "|r")
end

local function Show()
  if not frame then return end
  for i = 1, HISTORY do
    local h = history[i]
    frame.hist[i]:SetText(h and ("|cff9d9d9d" .. Short(h, 40) .. "|r") or "")
    frame.hist[i]:SetShown(frame.showHist == true)
  end
  frame.mark:SetText(memory and ("|cffffd100M|r |cff9d9d9d" .. Short(RL.CalcFormat(memory), 14) .. "|r") or "")
  local h = frame.baseH + (frame.showHist and (HISTORY * 14 + 4) or 0)
  frame:SetHeight(h)
end

-- the value of the line as it stands, quietly (nil when it is not a complete sum yet)
local function Value()
  local t = frame.edit:GetText() or ""
  if t:match("^%s*$") then return nil end
  return (RL.CalcEval(t))
end

-- as you type: the result so far, in grey; nothing when the sum is not finished
local function Live()
  if not frame then return end
  local v = Value()
  if v then Big("|cffd0d0d0" .. Short(RL.CalcFormat(v), 18) .. "|r")
  elseif (frame.edit:GetText() or "") == "" then Big("|cffd0d0d00|r") end
end

local function SetLine(t)
  frame.edit:SetText(t)
  Live()
end

local function Compute()
  if not frame then return end
  local text = frame.edit:GetText() or ""
  local v, err = RL.CalcEval(text)
  if v then
    local out = RL.CalcFormat(v)
    Big("|cffffffff" .. Short(out, 18) .. "|r")
    table.insert(history, 1, text:gsub("%s+", "") .. " = " .. out)
    while #history > HISTORY do table.remove(history) end
    frame.edit:SetText(out)                  -- carry on from the result
    Show()
  else
    Err(err)
  end
end

-- one value in, one value out, on the whole line (1/x, x2, sqrt, +/-)
local function Apply(fn, label)
  local text = frame.edit:GetText() or ""
  local v, err = RL.CalcEval(text)
  if not v then Err(err or "Nothing to compute"); return end
  local r, why = fn(v)
  if not r then Err(why); return end
  local out = RL.CalcFormat(r)
  table.insert(history, 1, label:format(text:gsub("%s+", "")) .. " = " .. out)
  while #history > HISTORY do table.remove(history) end
  Big("|cffffffff" .. Short(out, 18) .. "|r")
  frame.edit:SetText(out)
  Show()
end

local function Press(key)
  local e = frame.edit
  local t = e:GetText() or ""
  if key == "C" then e:SetText(""); Big("|cffd0d0d00|r"); return
  elseif key == "CE" then SetLine((t:gsub("%d*%.?%d*$", "")))          -- the number you are typing goes, the rest stays
  elseif key == "Del" then SetLine(t:sub(1, -2))
  elseif key == "=" then Compute()
  elseif key == "%" then
    local head, num = t:match("^(.-)(%d*%.?%d+)$")
    if num then SetLine(head .. RL.CalcFormat(tonumber(num) / 100)) end
  elseif key == "1/x" then Apply(function(v) if v == 0 then return nil, "Division by zero" end return 1 / v end, "1/(%s)")
  elseif key == "x2" then Apply(function(v) local r = v * v; if r == math.huge then return nil, "Result too large" end return r end, "(%s)^2")
  elseif key == "sqrt" then Apply(function(v) if v < 0 then return nil, "No root of a negative" end return math.sqrt(v) end, "sqrt(%s)")
  elseif key == "+/-" then Apply(function(v) return -v end, "-(%s)")
  elseif key == "MC" then memory = nil; Show()
  elseif key == "MR" then if memory then SetLine(t .. RL.CalcFormat(memory)) end
  elseif key == "MS" then local v = Value(); if v then memory = v; Show() end
  elseif key == "M+" then local v = Value(); if v then memory = (memory or 0) + v; Show() end
  elseif key == "M-" then local v = Value(); if v then memory = (memory or 0) - v; Show() end
  elseif #t < MAX_LEN then SetLine(t .. key) end
end
RL.CalcPress = function(key) if frame then Press(key) end end

-- { key, label } ; the label is what the button shows, the key what it does
local KEYS = {
  { { "%", "%" }, { "CE", "CE" }, { "C", "C" }, { "Del", "Del" } },
  { { "1/x", "1/x" }, { "x2", SQUARE }, { "sqrt", "sqrt" }, { "/", DIV } },
  { { "7", "7" }, { "8", "8" }, { "9", "9" }, { "*", MUL } },
  { { "4", "4" }, { "5", "5" }, { "6", "6" }, { "-", "-" } },
  { { "1", "1" }, { "2", "2" }, { "3", "3" }, { "+", "+" } },
  { { "+/-", "+/-" }, { "0", "0" }, { ".", "." }, { "=", "=" } },
}
local MEM = { "MC", "MR", "M+", "M-", "MS" }
local BW, BH, GAP = 58, 28, 4

local TIPS = {
  ["%"] = { "Percent", "The number you are typing becomes a percentage: 50 then % gives 0.5. (17 % 5 typed on the line is a remainder: 2.)" },
  ["CE"] = { "Clear entry", "Removes the number you are typing; the rest of the line stays." },
  ["C"] = { "Clear", "Empties the line." },
  ["Del"] = { "Delete", "Removes the last character." },
  ["1/x"] = { "Inverse", "1 divided by the line's value." },
  ["x2"] = { "Square", "The line's value times itself." },
  ["sqrt"] = { "Square root", "The square root of the line's value." },
  ["+/-"] = { "Change sign", "Turns the line's value negative, or back." },
  ["="] = { "Compute", "Enter does the same. The result stays on the line so you can carry on. You can also type ( ) and ^ on the line." },
  ["MC"] = { "Memory clear", "Forgets the number in memory." },
  ["MR"] = { "Memory recall", "Adds the number in memory to the line." },
  ["MS"] = { "Memory store", "Keeps the line's value in memory." },
  ["M+"] = { "Memory add", "Adds the line's value to the memory." },
  ["M-"] = { "Memory subtract", "Takes the line's value off the memory." },
}

local function Build()
  frame = CreateFrame("Frame", "RouteLiteCalc", UIParent, "BackdropTemplate")
  local width = 20 + 4 * BW + 3 * GAP
  frame:SetSize(width, 10)
  frame:SetFrameStrata("DIALOG")
  if RL.Style then RL.Style(frame, 0.95) end
  if RL.PanelBind then RL.PanelBind("calc", frame) end

  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("TOPLEFT", 10, -8); frame.title:SetWidth(90); frame.title:SetJustifyH("LEFT"); frame.title:SetWordWrap(false)
  frame.title:SetText("Calculator")
  frame.histBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.histBtn:SetSize(62, 18); frame.histBtn:SetPoint("TOPRIGHT", -26, -5); frame.histBtn:SetText("History")
  frame.histBtn:SetScript("OnClick", function() frame.showHist = not frame.showHist; Show() end)
  if RL.AddTooltip then RL.AddTooltip(frame.histBtn, "History", "Shows or hides your last three sums, under the keys.") end

  frame.edit = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
  frame.edit:SetSize(width - 26, 20); frame.edit:SetPoint("TOPLEFT", 14, -28)
  frame.edit:SetAutoFocus(false)
  if frame.edit.SetMaxLetters then frame.edit:SetMaxLetters(MAX_LEN) end
  if frame.edit.SetJustifyH then frame.edit:SetJustifyH("RIGHT") end
  frame.edit:SetScript("OnEnterPressed", function() Compute() end)
  frame.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  frame.edit:SetScript("OnTextChanged", function(_, user) if user then Live() end end)

  -- the result, large and on the right, like a desktop calculator's display
  frame.result = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  frame.result:SetPoint("TOPRIGHT", -12, -54); frame.result:SetWidth(width - 24); frame.result:SetJustifyH("RIGHT"); frame.result:SetWordWrap(false)
  frame.result:SetText("|cffd0d0d00|r")
  frame.mark = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.mark:SetPoint("TOPLEFT", 12, -58); frame.mark:SetWidth(90); frame.mark:SetJustifyH("LEFT"); frame.mark:SetWordWrap(false)

  frame.keys = {}
  local function key(k, label, x, y, w, h)
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(w, h); b:SetPoint("TOPLEFT", x, y); b:SetText(label)
    b:SetScript("OnClick", function() Press(k) end)
    if RL.AddTooltip and TIPS[k] then RL.AddTooltip(b, TIPS[k][1], TIPS[k][2]) end
    frame.keys[k] = b
    return b
  end
  -- the memory row: five small keys across the width
  local mw = math.floor((width - 20 - 4 * GAP) / 5)
  for i, k in ipairs(MEM) do key(k, k, 10 + (i - 1) * (mw + GAP), -82, mw, 18) end
  local y = -104
  for _, row in ipairs(KEYS) do
    for c, kl in ipairs(row) do key(kl[1], kl[2], 10 + (c - 1) * (BW + GAP), y, BW, BH) end
    y = y - (BH + GAP)
  end

  frame.hist = {}
  for i = 1, HISTORY do
    local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", 10, y - 2 - (i - 1) * 14); fs:SetWidth(width - 20); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
    fs:Hide()
    frame.hist[i] = fs
  end
  frame.baseH = -y + 6
  frame:SetHeight(frame.baseH)
  frame:Hide()
end

function RL.CalcFrame() return frame end

function RL.CalcToggle()
  if not frame then Build() end
  if frame:IsShown() then frame:Hide() else frame:Show(); Show() end
end

-- /rlite calc            opens or closes the window
-- /rlite calc 12*(3+4)   prints the result in chat
function RL.CalcCommand(arg)
  arg = arg or ""
  if arg:match("^%s*$") then RL.CalcToggle(); return end
  local v, err = RL.CalcEval(arg)
  if v then RL.Print(("%s = %s"):format(arg, RL.CalcFormat(v)))
  else RL.Print(("%s: %s"):format(arg, err)) end
end
