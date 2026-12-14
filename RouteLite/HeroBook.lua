-- Hero Book (0.55, replaces Sky Raid): a gamebook where you are the hero. One page of story at a time, two to five
-- choices under it, and dice for anything risky. Every roll is shown with its sum, so you always know why it went the
-- way it did. It saves on every page (per character), so close it whenever your craft is done.
-- Menu > Extras > Hero Book, or /rlite book [new|reset]. The rules are HeroRules.lua (RL.HB), the story HeroStory.lua.
local _, RL = ...
local HB = RL.HB

local W, H = 400, 480
local IN = W - 24                      -- width of the text inside the window
local MAX_CHOICES = 6
local GOLD, GREY, GREEN, RED, BLUE = "ffd100", "b9b2a2", "8fd16a", "ff7a5c", "7fb2ff"
local function C(hex, s) return "|cff" .. hex .. s .. "|r" end

local win, bar, views = nil, nil, {}
local view = "intro"                   -- intro | create | page | fight | sheet
local sheetTab = "hero"
local draft = { cls = "rogue" }        -- the hero being made on the New hero screen

local function Btn(parent, w, h, text, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, h)
  b:SetText(text or "")
  if onClick then b:SetScript("OnClick", onClick) end
  return b
end
local function FS(parent, font, w, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  if w then fs:SetWidth(w) end
  fs:SetJustifyH(justify or "LEFT")
  return fs
end
local function Tip(b, fn)
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    local title, lines = fn(self)
    if not title then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 0.82, 0)
    for _, l in ipairs(lines or {}) do GameTooltip:AddLine(l, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
local function NewView(key)
  local f = CreateFrame("Frame", nil, win)
  f:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
  f:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 0)
  f:Hide()
  views[key] = f
  return f
end
local function HPBar(parent, w)
  local back = parent:CreateTexture(nil, "ARTWORK")
  back:SetSize(w, 8); back:SetColorTexture(0.18, 0.08, 0.07, 1)
  local fill = parent:CreateTexture(nil, "OVERLAY")
  fill:SetSize(w, 8); fill:SetColorTexture(0.78, 0.2, 0.12, 1)
  fill:SetPoint("LEFT", back, "LEFT", 0, 0)
  return { back = back, fill = fill, w = w,
    Set = function(self, v, max) self.fill:SetWidth(math.max(1, self.w * math.max(0, math.min(1, v / math.max(1, max))))) end }
end

local Draw

-- ===== The hero bar (under the title, on the story and fight screens) =====
local function BuildBar()
  bar = CreateFrame("Frame", nil, win)
  bar:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -28); bar:SetSize(IN, 18)
  bar.name = FS(bar, "GameFontHighlight", 140); bar.name:SetPoint("LEFT", 0, 0); bar.name:SetWordWrap(false)
  bar.hp = HPBar(bar, 110); bar.hp.back:SetPoint("LEFT", bar, "LEFT", 146, 0)
  bar.hpText = FS(bar, "GameFontHighlightSmall", 50); bar.hpText:SetPoint("LEFT", bar, "LEFT", 260, 0); bar.hpText:SetWordWrap(false)
  bar.right = FS(bar, "GameFontHighlightSmall", 66, "RIGHT"); bar.right:SetPoint("RIGHT", 0, 0); bar.right:SetWordWrap(false)
end
local function DrawBar(h)
  if not h or view == "intro" or view == "create" then bar:Hide(); return end
  bar:Show()
  local c = HB.CLASSES[h.cls]
  bar.name:SetText(("%s %s"):format(h.name, C(c.color, c.name .. " " .. h.lvl)))
  bar.hp:Set(h.hp, h.maxhp)
  bar.hpText:SetText(("%d/%d"):format(h.hp, h.maxhp))
  bar.right:SetText(("AC %d  %s"):format(HB.ArmorClass(h) + (h.shield and 5 or 0), C(GOLD, h.gold .. " g")))
end

-- ===== Intro: the book's cover =====
local function BuildIntro()
  local v = NewView("intro")
  v.book = FS(v, "GameFontNormalLarge", IN); v.book:SetPoint("TOPLEFT", 12, -44)
  v.where = FS(v, "GameFontHighlightSmall", IN); v.where:SetPoint("TOPLEFT", 12, -66)
  v.blurb = FS(v, "GameFontHighlight", IN); v.blurb:SetPoint("TOPLEFT", 12, -90); v.blurb:SetWordWrap(true)
  v.blurb:SetText("A short adventure in which you are the hero. Read a page, pick what you do, and roll the dice when it gets risky. Every roll is shown with its sum, so you always know why it went that way.")
  v.more = FS(v, "GameFontHighlightSmall", IN); v.more:SetPoint("TOPLEFT", 12, -168); v.more:SetWordWrap(true)
  v.newBtn = Btn(v, 120, 24, "New hero", function() view = "create"; Draw() end)
  v.newBtn:SetPoint("TOPLEFT", 12, -214)
  v.dice = Btn(v, 130, 24, "How dice work")
  v.dice:SetPoint("LEFT", v.newBtn, "RIGHT", 8, 0)
  Tip(v.dice, function() return "How dice work", {
    "Checks: roll a d20, add your ability modifier and, if you are trained, your skill bonus. Reach the number and you succeed.",
    "Advantage: roll two d20 and keep the higher. Disadvantage: keep the lower.",
    "Fights: the same d20 against the foe's Armor Class (AC), then the weapon's damage dice. A 20 is a critical hit: double dice.",
    "If you fall, you wake at the last camp page with half your gold. Endings come from your choices, not one bad roll." } end)
  v.ends = FS(v, "GameFontHighlightSmall", IN); v.ends:SetPoint("TOPLEFT", 12, -250); v.ends:SetWordWrap(true)
  v.credit = FS(v, "GameFontDisableSmall", IN); v.credit:SetPoint("BOTTOMLEFT", 12, 12); v.credit:SetWordWrap(true)
  v.credit:SetText("Rules from the System Reference Document 5.2.1 by Wizards of the Coast LLC, CC-BY-4.0. Story and setting: RouteLite.")
end
local function DrawIntro()
  local v, st = views.intro, HB.Story()
  v.book:SetText(st and st.title or "Hero Book")
  v.where:SetText(C(GREY, ("Book 1 of the Ember Coast  -  %d pages, %d endings"):format(st and #st.order or 0, st and #st.endings or 0)))
  v.more:SetText(C(GREY, "It saves on every page, so close it whenever your craft is done."))
  local n, tot = 0, 0
  for _, e in ipairs(HB.EndingList()) do tot = tot + 1; if e.found then n = n + 1 end end
  v.ends:SetText(n > 0 and ("Endings found: %d of %d."):format(n, tot) or "")
end

-- ===== New hero =====
local function DraftAbilities()
  if not draft.ab or draft.abCls ~= draft.cls then draft.ab = HB.BestSpread(draft.cls); draft.abCls = draft.cls; draft.rolled = false end
  return draft.ab
end
local function BuildCreate()
  local v = NewView("create")
  v.head = FS(v, "GameFontNormal", IN); v.head:SetPoint("TOPLEFT", 12, -30); v.head:SetText("New hero")
  v.lead = FS(v, "GameFontHighlightSmall", IN); v.lead:SetPoint("TOPLEFT", 12, -48); v.lead:SetWordWrap(true)
  v.lead:SetText(C(GREY, "Choose who walks into the Lantern Mine. Nothing is final until you press Begin."))
  v.cls = {}
  for i, k in ipairs(HB.CLASS_ORDER) do
    local b = Btn(v, 120, 26, HB.CLASSES[k].name, function() draft.cls = k; Draw() end)
    b:SetPoint("TOPLEFT", 12 + (i - 1) * 128, -68)
    Tip(b, function() return HB.CLASSES[k].name, { HB.CLASSES[k].blurb } end)
    v.cls[k] = b
  end
  v.nameLabel = FS(v, "GameFontHighlightSmall", 40); v.nameLabel:SetPoint("TOPLEFT", 12, -110); v.nameLabel:SetText("Name")
  v.name = CreateFrame("EditBox", nil, v, "InputBoxTemplate")
  v.name:SetSize(200, 20); v.name:SetPoint("TOPLEFT", 58, -104)
  v.name:SetAutoFocus(false)
  if v.name.SetMaxLetters then v.name:SetMaxLetters(24) end
  v.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  v.name:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  v.stat = {}
  for i, k in ipairs(HB.ABILITIES) do
    local fs = FS(v, "GameFontHighlight", 58, "CENTER")
    fs:SetPoint("TOPLEFT", 12 + (i - 1) * 63, -136)
    v.stat[k] = fs
  end
  v.best = Btn(v, 160, 22, "The class's best spread", function() draft.ab = HB.BestSpread(draft.cls); draft.rolled = false; Draw() end)
  v.best:SetPoint("TOPLEFT", 12, -196)
  Tip(v.best, function() return "The class's best spread", { "The standard numbers (15, 14, 13, 12, 10, 8), the best where your class needs them, plus 2 and 1 from your background." } end)
  v.roll = Btn(v, 150, 22, "Roll 4d6 for each", function() draft.ab = HB.RolledSpread(draft.cls); draft.abCls = draft.cls; draft.rolled = true; Draw() end)
  v.roll:SetPoint("LEFT", v.best, "RIGHT", 8, 0)
  Tip(v.roll, function() return "Roll 4d6 for each", { "Six times: roll four d6 and keep the best three. The highest go where your class needs them. Roll again as often as you like." } end)
  v.info = FS(v, "GameFontHighlightSmall", IN); v.info:SetPoint("TOPLEFT", 12, -230); v.info:SetWordWrap(true)
  v.back = Btn(v, 80, 22, "Back", function() view = HB.Hero() and "page" or "intro"; Draw() end)
  v.back:SetPoint("BOTTOMLEFT", 12, 12)
  v.begin = Btn(v, 110, 24, "Begin", function()
    local name = v.name:GetText()
    if not name or name == "" then name = (UnitName and UnitName("player")) or "Hero" end
    HB.NewHero(name, draft.cls, DraftAbilities())
    draft.ab = nil
    view = "page"
    if RL.Print then RL.Print(("Hero Book: %s the %s begins The Lantern Mine."):format(name, HB.CLASSES[draft.cls].name)) end
    Draw()
  end)
  v.begin:SetPoint("BOTTOMRIGHT", -12, 12)
end
local function DrawCreate()
  local v = views.create
  for k, b in pairs(v.cls) do
    local c = HB.CLASSES[k]
    b:SetText(k == draft.cls and ("> " .. c.name .. " <") or c.name)
  end
  if (v.name:GetText() or "") == "" and not v._named then
    v.name:SetText((UnitName and UnitName("player")) or "Hero"); v._named = true
  end
  local ab = DraftAbilities()
  for _, k in ipairs(HB.ABILITIES) do
    local m = HB.Mod(ab[k])
    local col = m > 0 and GREEN or (m < 0 and RED or GREY)
    v.stat[k]:SetText(("%s\n%d\n%s"):format(C(GREY, HB.AB_SHORT[k]:upper()), ab[k], C(col, HB.Signed(m))))
  end
  local c = HB.CLASSES[draft.cls]
  local fake = { cls = draft.cls, ab = ab }
  local w = c.weapon
  local skills = {}
  for _, s in ipairs({ "athletics", "acrobatics", "stealth", "thieves", "arcana", "history", "investigation", "insight", "perception", "persuasion", "intimidation", "survival" }) do
    if c.skills[s] then skills[#skills + 1] = HB.SKILL_NAME[s] .. (c.skills[s] == 2 and " (expert)" or "") end
  end
  v.info:SetText(("%s\n\n%s at level 1: %d health, Armor Class %d (%s), %s.\nTrained in: %s.%s"):format(
    c.blurb, c.name, HB.MaxHP(draft.cls, 1, ab.con), HB.ArmorClass(fake), c.armor:lower(), w.name:lower(),
    table.concat(skills, ", "), draft.rolled and ("\n\n" .. C(GREY, "Rolled stats. Roll again or take the class's spread.")) or ""))
end

-- ===== The story page =====
local function BuildPage()
  local v = NewView("page")
  -- the roll just made: what was checked, the die (and the one put aside), the sum, the result
  v.roll = CreateFrame("Frame", nil, v)
  v.roll:SetPoint("TOPLEFT", 12, -52); v.roll:SetSize(IN, 70)
  local rb = v.roll:CreateTexture(nil, "BACKGROUND")
  rb:SetAllPoints(v.roll); rb:SetColorTexture(0.105, 0.098, 0.082, 1)
  v.rollWhat = FS(v.roll, "GameFontHighlightSmall", IN - 16); v.rollWhat:SetPoint("TOPLEFT", 8, -6); v.rollWhat:SetWordWrap(false)
  v.rollDie = FS(v.roll, "GameFontHighlightLarge", 120); v.rollDie:SetPoint("TOPLEFT", 8, -24); v.rollDie:SetWordWrap(false)
  v.rollRes = FS(v.roll, "GameFontNormalLarge", 200, "RIGHT"); v.rollRes:SetPoint("TOPRIGHT", -8, -24); v.rollRes:SetWordWrap(false)
  v.rollSum = FS(v.roll, "GameFontHighlightSmall", IN - 16); v.rollSum:SetPoint("TOPLEFT", 8, -50); v.rollSum:SetWordWrap(false)
  v.text = FS(v, "GameFontHighlight", IN); v.text:SetWordWrap(true)
  if v.text.SetJustifyV then v.text:SetJustifyV("TOP") end
  v.note = FS(v, "GameFontHighlightSmall", IN); v.note:SetWordWrap(true)
  v.choices = {}
  for i = 1, MAX_CHOICES do
    local b = Btn(v, IN, 24, "")
    b.label = FS(b, "GameFontHighlight", IN - 140); b.label:SetPoint("LEFT", 10, 0); b.label:SetWordWrap(false)
    b.tag = FS(b, "GameFontHighlightSmall", 126, "RIGHT"); b.tag:SetPoint("RIGHT", -8, 0); b.tag:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
      local h = HB.Hero()
      if not (h and self.idx) then return end
      local what = HB.Choose(h, self.idx)
      if what == "new" then HB.StartOver(); view = "create"
      elseif what == "fight" then view = "fight" end
      Draw()
    end)
    Tip(b, function(self) return self.tipTitle, self.tipLines end)
    b:Hide()
    v.choices[i] = b
  end
  v.hero = Btn(v, 60, 22, "Hero", function() view = "sheet"; sheetTab = "hero"; Draw() end)
  v.hero:SetPoint("BOTTOMLEFT", 12, 12)
  v.bag = Btn(v, 66, 22, "Bag", function() view = "sheet"; sheetTab = "bag"; Draw() end)
  v.bag:SetPoint("LEFT", v.hero, "RIGHT", 6, 0)
  v.rest = Btn(v, 60, 22, "Rest", function()
    local h = HB.Hero(); if not h then return end
    local okr, why = HB.ShortRest(h)
    if not okr then h.note = why end
    Draw()
  end)
  v.rest:SetPoint("LEFT", v.bag, "RIGHT", 6, 0)
  Tip(v.rest, function()
    local h = HB.Hero()
    return "Short rest", { ("Spend a hit die to heal (d%d + Con). Hit dice left: %d."):format(h and HB.CLASSES[h.cls].hd or 8, h and h.hitDice or 0),
      "A long rest at a camp page (the inn, the pump house) gives everything back." } end)
  v.back = Btn(v, 96, 22, "Back a page", function() local h = HB.Hero(); if h and HB.Back(h) then Draw() end end)
  v.back:SetPoint("BOTTOMRIGHT", -12, 12)
  Tip(v.back, function(self)
    local h = HB.Hero()
    if h and h.canBack then return "Back a page", { "Go back to the page before. Rolls, fights and purchases can't be taken back." } end
    return "Back a page", { "Not after a roll, a fight or a purchase: what's done is done." }
  end)
end

local function ChoiceLook(h, ch)
  local okc, why = HB.ChoiceOpen(h, ch)
  local tag, title, lines = "", nil, nil
  if ch.check then
    local t, dc = HB.CheckTag(ch)
    local c = ch.check
    local adv = c.adv or (c.advIf and (h.flags[c.advIf] or (h.bag[c.advIf] or 0) > 0)) or (c.skill == "stealth" and h.cls == "rogue" and h.lvl >= 2)
    tag = C(BLUE, t)
    title = ("%s check, need %d"):format(HB.AB_NAME[c[1]], dc)
    lines = { ("Your bonus: %s (%s %s%s). About %d%% to succeed%s."):format(HB.Signed(HB.CheckBonus(h, c[1], c.skill)),
      HB.AB_SHORT[c[1]], HB.Signed(HB.Mod(h.ab[c[1]])),
      HB.SkillBonus(h, c.skill) > 0 and (", " .. HB.SKILL_NAME[c.skill] .. " " .. HB.Signed(HB.SkillBonus(h, c.skill))) or "",
      HB.Chance(h, c[1], c.skill, dc, adv), adv and ", with advantage" or "") }
  elseif ch.fight then
    tag = C(RED, "fight")
    local names = {}
    for _, k in ipairs(ch.fight) do names[#names + 1] = HB.MONSTERS[k].name end
    title = "Fight"; lines = { table.concat(names, ", ") .. "." }
    if ch.flee then lines[#lines + 1] = "You can try to run." end
  elseif ch.cost then
    tag = C(GOLD, ch.cost .. " gold")
  elseif ch.rest then
    tag = C(GREEN, "full heal")
    title = "Long rest"; lines = { "Full health, hit dice, spell slots and abilities back." }
  elseif ch.need then
    tag = C(GOLD, "uses: " .. (HB.ITEMS[ch.need] and HB.ITEMS[ch.need].short or ch.need))
  elseif ch.go and HB.Page(ch.go) and HB.Page(ch.go).ending then
    tag = ""
  end
  if ch.need and ch.check then tag = C(GOLD, HB.ITEMS[ch.need].short) .. "  " .. tag end
  if not okc then tag = C(GREY, why) end
  return okc, tag, title, lines
end

local function DrawPage()
  local v, h = views.page, HB.Hero()
  local p = h and HB.Page(h.page)
  if not p then return end
  local top = -52
  local r = h.roll
  if r then
    v.roll:Show()
    v.rollWhat:SetText(C(GREY, ("%s check, need %d%s"):format(HB.AB_NAME[r.ab]:upper(), r.dc,
      r.adv and "  -  advantage: rolled twice, kept the best" or "")))
    v.rollDie:SetText(C(GOLD, tostring(r.keep)) .. (r.d2 and C(GREY, ("  (%d)"):format(r.keep == r.d1 and r.d2 or r.d1)) or ""))
    v.rollRes:SetText(r.ok and C(GREEN, "Success") or C(RED, "Failed"))
    v.rollSum:SetText(HB.CheckSum(r) .. ("  vs %d"):format(r.dc))
    top = top - 76
  else
    v.roll:Hide()
  end
  v.text:ClearAllPoints(); v.text:SetPoint("TOPLEFT", 12, top)
  v.text:SetText(p.text)
  -- the choices, from the bottom up over the footer
  local list = HB.Choices(h)
  local n = math.min(#list, MAX_CHOICES)
  for i = 1, MAX_CHOICES do
    local b = v.choices[i]
    local it = list[i]
    if it and i <= n then
      local okc, tag, title, lines = ChoiceLook(h, it.ch)
      b.idx = it.i
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 12, 40 + (n - i) * 28)
      b.label:SetText(okc and it.ch.t or C(GREY, it.ch.t))
      b.tag:SetText(tag)
      -- the words get the room the tag leaves (about 6 px a letter of the small font)
      local tw = (tag ~= "") and (#(tag:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * 6 + 10) or 0
      b.tag:SetWidth(math.max(1, tw)); b.label:SetWidth(IN - 18 - tw)
      b.tipTitle, b.tipLines = title, lines
      if okc then b:Enable() else b:Disable() end
      b:Show()
    else
      b:Hide(); b.idx = nil
    end
  end
  local noteY = 40 + n * 28 + 4
  local note = h.note
  if h.lastRoll and not r then note = (note and (note .. "  ") or "") .. C(GREY, "Last roll: " .. h.lastRoll) end
  v.note:ClearAllPoints(); v.note:SetPoint("BOTTOMLEFT", 12, noteY)
  v.note:SetText(note and (h.fallen and C(RED, note) or C(GREEN, note)) or "")
  if v.text.SetHeight then v.text:SetHeight(math.max(40, H + top - noteY - 22)) end
  local bagN = 0
  for _, k in pairs(h.bag) do bagN = bagN + k end
  v.bag:SetText(("Bag (%d)"):format(bagN))
  if p.ending then v.rest:Disable() else v.rest:Enable() end
  if h.canBack then v.back:Enable() else v.back:Disable() end
end

-- ===== Fight =====
local function BuildFight()
  local v = NewView("fight")
  local function Card(x)
    local c = CreateFrame("Frame", nil, v)
    c:SetPoint("TOPLEFT", x, -52); c:SetSize(182, 44)
    local bg = c:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(c); bg:SetColorTexture(0.105, 0.098, 0.082, 1)
    c.name = FS(c, "GameFontNormal", 170); c.name:SetPoint("TOPLEFT", 6, -5); c.name:SetWordWrap(false)
    c.hp = HPBar(c, 170); c.hp.back:SetPoint("TOPLEFT", c, "TOPLEFT", 6, -22)
    c.info = FS(c, "GameFontHighlightSmall", 170); c.info:SetPoint("TOPLEFT", 6, -32); c.info:SetWordWrap(false)
    return c
  end
  v.me, v.foe = Card(12), Card(206)
  v.log = FS(v, "GameFontHighlightSmall", IN); v.log:SetPoint("TOPLEFT", 12, -104); v.log:SetWordWrap(true)
  if v.log.SetJustifyV then v.log:SetJustifyV("TOP") end
  v.acts = {}
  for i = 1, 8 do
    local b = Btn(v, 184, 24, "")
    b.label = FS(b, "GameFontHighlight", 110); b.label:SetPoint("LEFT", 8, 0); b.label:SetWordWrap(false)
    b.tag = FS(b, "GameFontHighlightSmall", 66, "RIGHT"); b.tag:SetPoint("RIGHT", -6, 0); b.tag:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
      local h = HB.Hero(); if not (h and self.key) then return end
      local res = HB.FightAct(h, self.key)
      if res ~= "fight" then view = "page" end
      Draw()
    end)
    Tip(b, function(self) return self.tipTitle, self.tipLines end)
    b:Hide()
    v.acts[i] = b
  end
  v.hint = FS(v, "GameFontHighlightSmall", IN); v.hint:SetPoint("BOTTOMLEFT", 12, 12); v.hint:SetWordWrap(false)
  v.hint:SetText(C(GREY, "If you fall, you wake at the last camp page with half your gold."))
end
local function DrawFight()
  local v, h = views.fight, HB.Hero()
  local f = h and h.fight
  if not f then view = "page"; return DrawPage() end
  local c = HB.CLASSES[h.cls]
  v.me.name:SetText(("%s %s"):format(h.name, C(c.color, c.name .. " " .. h.lvl)))
  v.me.hp:Set(h.hp, h.maxhp)
  v.me.info:SetText(("%d/%d health  -  AC %d%s"):format(h.hp, h.maxhp, HB.ArmorClass(h) + (h.shield and 5 or 0), h.shield and " (Shield)" or ""))
  local foe = HB.Target(f) or f.foes[#f.foes]
  local left = 0
  for _, x in ipairs(f.foes) do if x.hp > 0 then left = left + 1 end end
  v.foe.name:SetText(C(RED, foe.name))
  v.foe.hp:Set(foe.hp, foe.max)
  local how = foe.hp >= foe.max and "Unhurt" or (foe.hp > foe.max / 2 and "Hurt" or "Badly hurt")
  v.foe.info:SetText(("%s  -  AC %d%s"):format(how, foe.ac, left > 1 and ("  -  " .. (left - 1) .. " more") or ""))
  -- the last lines of the fight that fit above the buttons
  local acts = HB.FightActions(h)
  local rows = math.ceil(#acts / 2)
  local actTop = 34 + rows * 28
  -- each line of the log may wrap: count about 62 letters to a line of the small font, newest lines first
  local room = math.max(4, math.floor((H - 104 - actTop - 8) / 13))
  local shown, used = {}, 0
  for i = #f.log, 1, -1 do
    local plain = f.log[i]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local n = math.max(1, math.ceil(#plain / 62))
    if used + n > room then break end
    used = used + n
    table.insert(shown, 1, f.log[i])
  end
  v.log:SetText(table.concat(shown, "\n"))
  if v.log.SetHeight then v.log:SetHeight(H - 104 - actTop - 6) end
  for i = 1, #v.acts do
    local b, a = v.acts[i], acts[i]
    if a then
      local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 12 + col * 192, 34 + (rows - 1 - row) * 28)
      b.key = a.key
      b.label:SetText(a.off and C(GREY, a.label) or a.label)
      b.tag:SetText(C(a.off and GREY or BLUE, a.tag or ""))
      b.tipTitle, b.tipLines = a.label, { a.tip }
      if a.off then b:Disable() else b:Enable() end
      b:Show()
    else
      b:Hide(); b.key = nil
    end
  end
end

-- ===== Hero, bag and endings =====
local function BuildSheet()
  local v = NewView("sheet")
  v.tabs = {}
  local function Tab(key, label, x, w)
    local b = Btn(v, w, 22, label, function() sheetTab = key; Draw() end)
    b:SetPoint("TOPLEFT", x, -52)
    v.tabs[key] = b
  end
  Tab("hero", "Hero", 12, 70); Tab("bag", "Bag", 88, 70); Tab("endings", "Endings", 164, 100)
  v.body = FS(v, "GameFontHighlight", IN); v.body:SetPoint("TOPLEFT", 12, -84); v.body:SetWordWrap(true)
  if v.body.SetJustifyV then v.body:SetJustifyV("TOP") end
  v.drink = Btn(v, 120, 22, "Drink a potion", function()
    local h = HB.Hero(); if not h then return end
    local okd, why = HB.DrinkPotion(h)
    if not okd then h.note = why end
    v.msg = h.note
    Draw()
  end)
  v.drink:SetPoint("BOTTOMLEFT", 12, 44)
  v.msgFS = FS(v, "GameFontHighlightSmall", IN); v.msgFS:SetPoint("BOTTOMLEFT", 12, 72); v.msgFS:SetWordWrap(true)
  v.back = Btn(v, 130, 22, "Back to the story", function() local h = HB.Hero(); view = (h and h.fight) and "fight" or "page"; v.msg = nil; Draw() end)
  v.back:SetPoint("BOTTOMLEFT", 12, 12)
  v.over = Btn(v, 110, 22, "Start over...", function()
    local function doit()
      HB.StartOver(); view = "create"
      if RL.Print then RL.Print("Hero Book: your hero is gone. The endings you found are kept.") end
      Draw()
    end
    if RL.Confirm then RL.Confirm("Start the Hero Book over with a new hero? Your current hero is lost; the endings you found are kept.", "Start over", doit) else doit() end
  end)
  v.over:SetPoint("BOTTOMRIGHT", -12, 12)
end
local function DrawSheet()
  local v, h = views.sheet, HB.Hero()
  if not h then view = "intro"; return DrawIntro() end
  for k, b in pairs(v.tabs) do
    local label = (k == "hero" and "Hero") or (k == "bag" and "Bag") or "Endings"
    if k == "endings" then
      local n, t = 0, 0
      for _, e in ipairs(HB.EndingList()) do t = t + 1; if e.found then n = n + 1 end end
      label = ("Endings %d/%d"):format(n, t)
    end
    b:SetText(k == sheetTab and ("> " .. label) or label)
  end
  local out = {}
  if sheetTab == "hero" then
    local c = HB.CLASSES[h.cls]
    out[#out + 1] = ("%s, %s level %d"):format(h.name, C(c.color, c.name), h.lvl)
    out[#out + 1] = ("Health %d/%d  -  Armor Class %d  -  %s"):format(h.hp, h.maxhp, HB.ArmorClass(h), C(GOLD, h.gold .. " gold"))
    local nxt = HB.XP_LEVEL[h.lvl + 1]
    out[#out + 1] = nxt and ("XP %d, level %d at %d"):format(h.xp, h.lvl + 1, nxt) or ("XP %d (highest level in this book)"):format(h.xp)
    out[#out + 1] = ""
    local ab = {}
    for _, k in ipairs(HB.ABILITIES) do ab[#ab + 1] = ("%s %d (%s)"):format(HB.AB_SHORT[k], h.ab[k], HB.Signed(HB.Mod(h.ab[k]))) end
    out[#out + 1] = table.concat(ab, "   ", 1, 3)
    out[#out + 1] = table.concat(ab, "   ", 4, 6)
    out[#out + 1] = ""
    local bonus = HB.WeaponBonus(h)
    out[#out + 1] = ("%s: %s to hit, %s"):format(c.weapon.name, HB.Signed(bonus), c.armor)
    out[#out + 1] = ("Hit dice for short rests: %d (d%d)"):format(h.hitDice or 0, c.hd)
    if h.cls == "wizard" then out[#out + 1] = ("Spell slots: %d%s"):format(h.slots or 0, h.lvl >= 3 and ("  -  big slots: " .. (h.slots2 or 0)) or "") end
    if h.cls == "fighter" then out[#out + 1] = ("Second Wind: %s%s"):format(h.wind == 1 and "ready" or "used", h.lvl >= 2 and ("  -  Action Surge: " .. (h.surge == 1 and "ready" or "used")) or "") end
    if h.cls == "rogue" then out[#out + 1] = ("Sneak Attack: %s, when you strike from hiding"):format(h.lvl >= 3 and "2d6" or "1d6") end
  elseif sheetTab == "bag" then
    local keys = {}
    for k in pairs(h.bag) do keys[#keys + 1] = k end
    table.sort(keys)
    if #keys == 0 then out[#out + 1] = C(GREY, "Your bag is empty.") end
    for _, k in ipairs(keys) do
      local it = HB.ITEMS[k] or { name = k, text = "", color = "ffffff" }
      out[#out + 1] = ("%s%s  %s"):format(C(it.color, it.name), h.bag[k] > 1 and (" x" .. h.bag[k]) or "", C(GREY, it.text))
    end
  else
    for _, e in ipairs(HB.EndingList()) do
      out[#out + 1] = e.found and C(GOLD, e.title) or C(GREY, "? ? ?")
    end
    out[#out + 1] = ""
    out[#out + 1] = C(GREY, "Endings stay found when you start over. Try another class or another choice.")
  end
  v.body:SetText(table.concat(out, "\n"))
  if sheetTab == "bag" and (h.bag.potion or 0) > 0 then v.drink:Show() else v.drink:Hide() end
  v.msgFS:SetText(sheetTab == "bag" and v.msg and C(GREEN, v.msg) or "")
end

-- ===== The window =====
local function Build()
  win = CreateFrame("Frame", "RouteLiteHeroBook", UIParent, "BackdropTemplate")
  win:SetSize(W, H)
  win:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  win:SetFrameStrata("DIALOG")
  if RL.Style then RL.Style(win, 0.95) end
  if RL.PanelBind then RL.PanelBind("herobook", win) end
  win.titleFS = FS(win, "GameFontNormal", 100); win.titleFS:SetPoint("TOPLEFT", 12, -8); win.titleFS:SetText("Hero Book")
  win.sub = FS(win, "GameFontHighlightSmall", 230, "RIGHT"); win.sub:SetPoint("TOPRIGHT", -44, -10); win.sub:SetWordWrap(false)
  BuildBar(); BuildIntro(); BuildCreate(); BuildPage(); BuildFight(); BuildSheet()
  win:Hide()
end

Draw = function()
  if not win then return end
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end
  local h = HB.Hero()
  if not h and (view == "page" or view == "fight" or view == "sheet") then view = "intro" end
  if h and h.fight and view == "page" then view = "fight" end
  if h and not h.fight and view == "fight" then view = "page" end
  for k, f in pairs(views) do if k == view then f:Show() else f:Hide() end end
  DrawBar(h)
  local st = HB.Story()
  if h and (view == "page" or view == "fight") then
    local p = HB.Page(h.page)
    win.sub:SetText(C(GREY, ("%s  -  page %d"):format(view == "fight" and ("Fight, round " .. h.fight.round) or ((p and p.place) or ""), HB.PageNumber(h.page))))
  else
    win.sub:SetText(C(GREY, st and st.title or ""))
  end
  if view == "intro" then DrawIntro()
  elseif view == "create" then DrawCreate()
  elseif view == "page" then DrawPage()
  elseif view == "fight" then DrawFight()
  elseif view == "sheet" then DrawSheet() end
end
HB.Draw = function() return Draw() end
HB.View = function() return view end
HB.SetView = function(v) view = v; Draw() end
HB.Views = function() return views end
HB.SetDraftClass = function(k) draft.cls = k; draft.ab = nil end

function RL.HeroBookToggle()
  if not win then Build() end
  if win:IsShown() then win:Hide(); return end
  local h = HB.Hero()
  view = h and (h.fight and "fight" or "page") or "intro"
  win:Show(); Draw()
end
function RL.HeroBookFrame() return win end

-- the Menu line's hint: where you stopped
function RL.HeroBookHint()
  local h = HB.Hero()
  if not h then return "" end
  if h.ended then return "an ending found" end
  return ("page %d - %s"):format(HB.PageNumber(h.page), h.name)
end

-- /rlite book [new|reset]
function RL.HeroBookCommand(arg)
  arg = (arg or ""):lower()
  if arg == "reset" then
    local function doit()
      if RouteLiteDB then RouteLiteDB.herobook = nil end
      if RL.Print then RL.Print("Hero Book: hero and endings found reset.") end
      view = "intro"
      if win then Draw() end
    end
    if RL.Confirm then RL.Confirm("Reset the Hero Book? Your hero and every ending you found are lost.", "Reset", doit) else doit() end
    return
  end
  if not win then Build() end
  if arg == "new" then view = "create"; win:Show(); Draw(); return end
  RL.HeroBookToggle()
end
