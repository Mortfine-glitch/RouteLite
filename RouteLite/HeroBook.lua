-- Hero Book (0.55, replaces Sky Raid): a gamebook where you are the hero. One page of story at a time, two to five
-- choices under it, and dice for anything risky. Every roll is shown with its sum, so you always know why it went the
-- way it did. It saves on every page (per character), so close it whenever your craft is done.
-- Menu > Extras > Hero Book, or /rlite book [new|shelf|reset]. The rules are HeroRules.lua (RL.HB), the stories
-- HeroStory.lua (book I) and HeroStory2.lua (book II).
-- 0.56: a campaign on a bookshelf, in the dark look of the mockups (boards 7 to 12: black page, rust border, bone text,
-- gold titles in the game's Morpheus lettering). Views: shelf (home), intro (book I's cover), create, previously (the
-- way into a later book: carry your hero over or take a ready-made one), page, fight, levelup (level 4's choice),
-- sheet, heroes, log.
local _, RL = ...
local HB = RL.HB

local W, H = 400, 480
local IN = W - 24                      -- width of the text inside the window
local MAX_CHOICES = 6
-- the dark look (mockups 7 to 12): gold titles, bone text, muted grey, ember for danger
local GOLD, GREY, GREEN, RED, BLUE, BONE = "d9b77a", "a39a8a", "8fd16a", "e0553c", "7fb2ff", "d8d0bf"
local DARK = { bg = { 0.051, 0.043, 0.043 }, border = { 0.42, 0.165, 0.133, 1 }, box = { 0.09, 0.07, 0.065 },
  btn = { 0.11, 0.075, 0.068 }, btnHover = { 0.17, 0.10, 0.085 }, edge = { 0.42, 0.165, 0.133 }, edgeHover = { 0.85, 0.72, 0.48 } }
local TITLE_FONT = "Fonts\\MORPHEUS.TTF"
local ROMAN = { "I", "II", "III", "IV", "V", "VI" }
-- Jacob's pictures (tests/tools/herobookart.py): covers 128x256, chapter banners 512x128
local MEDIA = "Interface\\AddOns\\RouteLite\\Media\\HeroBook\\"
-- books still being written: on the shelf, greyed, so the campaign's road is visible
local SOON = {
  { num = 3, title = "The Saltmarsh Debt", levels = "5-7", cover = "cover_book3" },
  { num = 4, title = "The Tide Charter", levels = "7-8", cover = "cover_book4" },
}
function RL.HeroBookPictures() return not (RouteLiteDB and RouteLiteDB.heroPictures == false) end
-- fight pictures by monster (bosses are drawn bigger), and the bag's item icons
local FOE_PIC = { goblin = "b1_foe_goblin", spider = "b1_foe_spider", ghoul = "b1_foe_ghoul", ooze = "b1_foe_ooze",
  zombie = "b1_foe_zombie", harl = "b1_boss_harl", warden = "b2_boss_ashen_warden", warden_weak = "b2_boss_ashen_warden", bats = "b1_foe_bats",
  ashwolf = "b2_foe_ash_wolf", hound = "b2_foe_hell_hound", gargoyle = "b2_foe_gargoyle", sentinel = "b2_foe_brass_sentinel",
  zealot = "b2_foe_zealot", calda = "b2_foe_magister_calda" }
local ITEM_ICON = { potion = "b1_icon_potion", torch = "b1_icon_torch", oil = "b1_icon_oil", picks = "b1_icon_picks",
  key = "b1_icon_key", journal = "b1_icon_journal", map = "b1_icon_map" }
-- ending pictures by class and mood (triumph, bitter, dark): Media/HeroBook/end_<class>_<mood>. The game can't tell
-- whether a file exists, so a picture is listed here once it is in the addon. A book's own ending picture (the
-- page's pic) comes first. Two pictures (fighter bitter, rogue dark) come in two takes: each hero keeps one of them.
local ENDING_ART = {}
for _, c in ipairs({ "fighter", "rogue", "wizard" }) do
  for _, m in ipairs({ "triumph", "bitter", "dark" }) do ENDING_ART[("end_%s_%s"):format(c, m)] = true end
end
local ENDING_TAKES = { end_fighter_bitter = 2, end_rogue_dark = 2 }
local function EndingPic(h, st, key)
  local e = st and st.endingOf and st.endingOf[key]
  local name = e and e.mood and ("end_%s_%s"):format(h.cls, e.mood)
  if not (name and ENDING_ART[name]) then return nil end
  local takes = ENDING_TAKES[name]
  return takes and ("%s_v%d"):format(name, #(h.name or "") % takes + 1) or name
end
local function Icon(name, size)
  if not (name and RL.HeroBookPictures()) then return "" end
  return ("|T%s%s:%d:%d|t "):format(MEDIA, name, size or 16, size or 16)
end
local function C(hex, s) return "|cff" .. hex .. s .. "|r" end

local win, bar, views = nil, nil, {}
local view = "shelf"                   -- shelf | intro | create | previously | page | fight | levelup | sheet | heroes | log
local sheetTab = "hero"
local draft = { cls = "rogue" }        -- the hero being made on the New hero screen
local prev = { book = "aurenth", ready = false, cls = "fighter" }   -- the Previously page: which book, carry or ready-made
local asiPick                          -- the level 4 choice picked but not yet confirmed

-- a flat dark button of the Hero Book's own (the skin leaves it alone: it has none of the game's button art)
local function Paint(b, hover)
  local bg = (hover and b:IsEnabled()) and DARK.btnHover or DARK.btn
  b.bg:SetColorTexture(bg[1], bg[2], bg[3], 0.96)
  local e = (hover and b:IsEnabled()) and DARK.edgeHover or DARK.edge
  for _, t in ipairs(b.edges) do t:SetColorTexture(e[1], e[2], e[3], 0.9) end
end
local function Btn(parent, w, h, text, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints(b)
  b.edges = {}
  for _, sd in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
                        { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local e = b:CreateTexture(nil, "BORDER")
    e:SetPoint(sd[1], b, sd[1], 0, 0); e:SetPoint(sd[2], b, sd[2], 0, 0)
    if sd[3] then e:SetWidth(sd[3]) else e:SetHeight(sd[4]) end
    b.edges[#b.edges + 1] = e
  end
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  fs:SetPoint("CENTER", b, "CENTER", 0, 0)
  if b.SetFontString then b:SetFontString(fs) end
  if b.SetNormalFontObject then b:SetNormalFontObject("GameFontHighlight") end
  if b.SetDisabledFontObject then b:SetDisabledFontObject("GameFontDisable") end
  b:SetText(text or "")
  if onClick then b:SetScript("OnClick", onClick) end
  if b.HookScript then
    b:HookScript("OnEnter", function(self) Paint(self, true) end)
    b:HookScript("OnLeave", function(self) Paint(self, false) end)
    b:HookScript("OnEnable", function(self) Paint(self, false) end)
    b:HookScript("OnDisable", function(self) Paint(self, false) end)
  end
  Paint(b, false)
  return b
end
local function FS(parent, font, w, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  if w then fs:SetWidth(w) end
  fs:SetJustifyH(justify or "LEFT")
  if (font or "GameFontHighlight"):find("Highlight") then fs:SetTextColor(0.847, 0.816, 0.749) end   -- bone
  return fs
end
-- a title in the game's Morpheus lettering (kept when the skin changes the other texts)
local function TitleFS(parent, size, w, justify)
  local fs = FS(parent, "GameFontNormalLarge", w, justify)
  pcall(fs.SetFont, fs, TITLE_FONT, size or 16, "")
  fs._rlOwnFont = true
  fs:SetTextColor(0.85, 0.72, 0.48)
  return fs
end
local function Box(parent)
  local t = parent:CreateTexture(nil, "BACKGROUND")
  t:SetColorTexture(DARK.box[1], DARK.box[2], DARK.box[3], 1)
  return t
end
local function Pic(parent, w, h, layer)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  t:SetSize(w, h)
  return t
end
local function ShowPic(t, name, grey)
  if name and RL.HeroBookPictures() then
    t:SetTexture(MEDIA .. name)
    if t.SetDesaturated then t:SetDesaturated(grey and true or false) end
    if t.SetVertexColor then if grey then t:SetVertexColor(0.6, 0.6, 0.6, 1) else t:SetVertexColor(1, 1, 1, 1) end end
    t:Show()
    return true
  end
  t:Hide()
  return false
end
local function BookNum(id) local st = HB.Book(id); return ROMAN[st and st.num or 1] or "?" end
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
  if not h or not (view == "page" or view == "fight" or view == "sheet") then bar:Hide(); return end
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
  v.book = TitleFS(v, 20, IN); v.book:SetPoint("TOPLEFT", 12, -44)
  v.where = FS(v, "GameFontHighlightSmall", IN); v.where:SetPoint("TOPLEFT", 12, -66)
  v.cover = Pic(v, 120, 240); v.cover:SetPoint("TOPRIGHT", v, "TOPRIGHT", -12, -44)
  v.blurb = FS(v, "GameFontHighlight", IN); v.blurb:SetPoint("TOPLEFT", 12, -90); v.blurb:SetWordWrap(true)
  v.blurb:SetText("A short adventure in which you are the hero. Read a page, pick what you do, and roll the dice when it gets risky. Every roll is shown with its sum, so you always know why it went that way.")
  v.more = FS(v, "GameFontHighlightSmall", IN); v.more:SetPoint("TOPLEFT", 12, -168); v.more:SetWordWrap(true)
  v.newBtn = Btn(v, 120, 24, "New hero", function() view = "create"; Draw() end)
  v.newBtn:SetPoint("TOPLEFT", 12, -214)
  v.dice = Btn(v, 120, 24, "How dice work")
  v.dice:SetPoint("LEFT", v.newBtn, "RIGHT", 8, 0)
  Tip(v.dice, function() return "How dice work", {
    "Checks: roll a d20, add your ability modifier and, if you are trained, your skill bonus. Reach the number and you succeed.",
    "Advantage: roll two d20 and keep the higher. Disadvantage: keep the lower.",
    "Fights: the same d20 against the foe's Armor Class (AC), then the weapon's damage dice. A 20 is a critical hit: double dice.",
    "If you fall, you wake at the last camp page with half your gold. Endings come from your choices, not one bad roll." } end)
  v.ends = FS(v, "GameFontHighlightSmall", IN); v.ends:SetPoint("TOPLEFT", 12, -250); v.ends:SetWordWrap(true)
  v.shelf = Btn(v, 120, 22, "Back to the shelf", function() view = "shelf"; Draw() end)
  v.shelf:SetPoint("BOTTOMLEFT", 12, 40)
  v.credit = FS(v, "GameFontDisableSmall", IN); v.credit:SetPoint("BOTTOMLEFT", 12, 12); v.credit:SetWordWrap(true)
  v.credit:SetText("Rules from the System Reference Document 5.2.1 by Wizards of the Coast LLC, CC-BY-4.0. Story and setting: RouteLite.")
end
local function DrawIntro()
  local v, st = views.intro, HB.Book(HB.FirstBook())
  local w = ShowPic(v.cover, st and st.cover) and (IN - 132) or IN
  for _, fs in ipairs({ v.book, v.where, v.blurb, v.more, v.ends }) do fs:SetWidth(w) end
  v.book:SetText(st and st.title or "Hero Book")
  v.where:SetText(C(GREY, ("Book 1 of the Ember Coast  -  %d pages, %d endings"):format(st and #st.order or 0, st and #st.endings or 0)))
  v.more:SetText(C(GREY, "It saves on every page, so close it whenever your craft is done."))
  local n, tot = HB.EndingCount(st and st.id)
  v.ends:SetText(n > 0 and ("Endings found: %d of %d."):format(n, tot) or "")
end

-- ===== New hero =====
local function DraftAbilities()
  if not draft.ab or draft.abCls ~= draft.cls then draft.ab = HB.BestSpread(draft.cls); draft.abCls = draft.cls; draft.rolled = false end
  return draft.ab
end
local function BuildCreate()
  local v = NewView("create")
  v.head = TitleFS(v, 16, IN); v.head:SetPoint("TOPLEFT", 12, -30); v.head:SetText("New hero")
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
  v.back = Btn(v, 80, 22, "Back", function() view = "intro"; Draw() end)
  v.back:SetPoint("BOTTOMLEFT", 12, 12)
  v.begin = Btn(v, 110, 24, "Begin", function()
    local name = v.name:GetText()
    if not name or name == "" then name = (UnitName and UnitName("player")) or "Hero" end
    HB.NewHero(name, draft.cls, DraftAbilities(), HB.FirstBook())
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
  rb:SetAllPoints(v.roll); rb:SetColorTexture(DARK.box[1], DARK.box[2], DARK.box[3], 1)
  v.rollWhat = FS(v.roll, "GameFontHighlightSmall", IN - 16); v.rollWhat:SetPoint("TOPLEFT", 8, -6); v.rollWhat:SetWordWrap(false)
  v.rollDie = FS(v.roll, "GameFontHighlightLarge", 120); v.rollDie:SetPoint("TOPLEFT", 8, -24); v.rollDie:SetWordWrap(false)
  v.rollRes = FS(v.roll, "GameFontNormalLarge", 200, "RIGHT"); v.rollRes:SetPoint("TOPRIGHT", -8, -24); v.rollRes:SetWordWrap(false)
  v.rollSum = FS(v.roll, "GameFontHighlightSmall", IN - 16); v.rollSum:SetPoint("TOPLEFT", 8, -50); v.rollSum:SetWordWrap(false)
  v.banner = Pic(v, IN, math.floor(IN / 4)); v.banner:SetPoint("TOPLEFT", 12, -52); v.banner:Hide()
  v.portrait = Pic(v, 52, 52); v.portrait:Hide()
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
      if what == "new" then view = "create"
      elseif what == "shelf" then view = "shelf"
      elseif what == "next" then
        local st = HB.Story(h)
        prev.book, prev.ready = st.next, false
        view = "previously"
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
      "A long rest at a camp page (an inn, a shelter) gives everything back." } end)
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
  local p = h and HB.Page(h.page, h)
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
  -- the chapter's picture on its first page, when the page's words and choices leave room for it
  local st = HB.Story(h)
  local text = HB.PageText(h, p)
  local lines = 0
  for para in (text .. "\n"):gmatch("(.-)\n") do lines = lines + math.max(1, math.ceil(#para / 60)) end
  local nCh = math.min(#HB.Choices(h), MAX_CHOICES)
  local banner = not r and (p.pic or (p.ending and EndingPic(h, st, p.ending)) or (st.chFirst and st.chFirst[p.ch] == h.page and st.banners and st.banners[p.ch]))
  local bh = math.floor(IN / 4)
  if banner and (52 + bh + 6 + lines * 14 + 40 + nCh * 28 + 34) > H then banner = nil end
  if ShowPic(v.banner, banner or nil) then top = top - bh - 6 end
  -- the speaker's portrait beside the words (or the moment: you fell, you rested)
  local face = ShowPic(v.portrait, (h.fallen and "moment_fallen") or (h.rested and "moment_rest") or (p.who and ("b1_portrait_" .. p.who)) or nil)
  if face then v.portrait:ClearAllPoints(); v.portrait:SetPoint("TOPRIGHT", v, "TOPRIGHT", -12, top) end
  v.text:SetWidth(face and (IN - 60) or IN)
  v.text:ClearAllPoints(); v.text:SetPoint("TOPLEFT", 12, top)
  v.text:SetText(text)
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
  if p.ending then
    local st = HB.Story(h)
    if h.dead then note = C(GREY, ("%s's road ends here. The endings found stay on the shelf."):format(h.name))
    elseif st.next and HB.Book(st.next) then
      note = C(GOLD, ("%s keeps level %d, %d gold and the bag. %s waits on the shelf."):format(h.name, h.lvl, h.gold, HB.Book(st.next).title))
    end
  end
  if h.lastRoll and not r then note = (note and (note .. "  ") or "") .. C(GREY, "Last roll: " .. h.lastRoll) end
  v.note:ClearAllPoints(); v.note:SetPoint("BOTTOMLEFT", 12, noteY)
  v.note:SetText(note and (h.fallen and C(RED, note) or C(GREEN, note)) or "")
  if v.text.SetTextColor then v.text:SetTextColor(0.847, 0.816, 0.749) end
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
    local bg = c:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(c); bg:SetColorTexture(DARK.box[1], DARK.box[2], DARK.box[3], 1)
    c.name = FS(c, "GameFontNormal", 170); c.name:SetPoint("TOPLEFT", 6, -5); c.name:SetWordWrap(false)
    c.hp = HPBar(c, 170); c.hp.back:SetPoint("TOPLEFT", c, "TOPLEFT", 6, -22)
    c.info = FS(c, "GameFontHighlightSmall", 170); c.info:SetPoint("TOPLEFT", 6, -32); c.info:SetWordWrap(false)
    return c
  end
  v.me, v.foe = Card(12), Card(206)
  v.pic = Pic(v, 96, 96); v.pic:Hide()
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
  -- the foe's picture, right of the log (bosses bigger)
  local pk = FOE_PIC[foe.key]
  local ps = (HB.MONSTERS[foe.key] or {}).boss and 96 or 64
  v.pic:SetSize(ps, ps)
  v.pic:ClearAllPoints(); v.pic:SetPoint("TOPRIGHT", v, "TOPRIGHT", -12, -104)
  local hasPic = ShowPic(v.pic, pk)
  if hasPic and foe.hp <= 0 and v.pic.SetDesaturated then v.pic:SetDesaturated(true) end
  v.log:SetWidth(hasPic and (IN - ps - 8) or IN)
  local per = hasPic and math.floor((IN - ps - 8) / 6) or 62
  -- each line of the log may wrap: count about 62 letters to a line of the small font, newest lines first
  local room = math.max(4, math.floor((H - 104 - actTop - 8) / 13))
  local shown, used = {}, 0
  for i = #f.log, 1, -1 do
    local plain = f.log[i]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local n = math.max(1, math.ceil(#plain / per))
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
      HB.StartOver(); view = "shelf"
      if RL.Print then RL.Print("Hero Book: your hero is gone. Your other heroes and the endings you found are kept.") end
      Draw()
    end
    if RL.Confirm then RL.Confirm("Start over without this hero? This hero is lost; your other heroes and the endings you found are kept.", "Start over", doit) else doit() end
  end)
  v.over:SetPoint("BOTTOMRIGHT", -12, 12)
end
local function DrawSheet()
  local v, h = views.sheet, HB.Hero()
  if not h then view = "intro"; return DrawIntro() end
  for k, b in pairs(v.tabs) do
    local label = (k == "hero" and "Hero") or (k == "bag" and "Bag") or "Endings"
    if k == "endings" then
      local n, t = HB.EndingCount(h.book)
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
    out[#out + 1] = (nxt and h.lvl < HB.LevelCap(h)) and ("XP %d, level %d at %d"):format(h.xp, h.lvl + 1, nxt) or ("XP %d (highest level in this book)"):format(h.xp)
    out[#out + 1] = ""
    local ab = {}
    for _, k in ipairs(HB.ABILITIES) do ab[#ab + 1] = ("%s %d (%s)"):format(HB.AB_SHORT[k], h.ab[k], HB.Signed(HB.Mod(h.ab[k]))) end
    out[#out + 1] = table.concat(ab, "   ", 1, 3)
    out[#out + 1] = table.concat(ab, "   ", 4, 6)
    out[#out + 1] = ""
    local bonus = HB.WeaponBonus(h)
    out[#out + 1] = ("%s: %s to hit, %s"):format(c.weapon.name, HB.Signed(bonus), c.armor)
    out[#out + 1] = ("Hit dice for short rests: %d (d%d)"):format(h.hitDice or 0, c.hd)
    if h.cls == "wizard" then out[#out + 1] = ("Spell slots: %d%s%s"):format(h.slots or 0, h.lvl >= 3 and ("  -  big slots: " .. (h.slots2 or 0)) or "",
      h.lvl >= 5 and ("  -  Fireball: " .. (h.slots3 or 0)) or "") end
    if h.cls == "fighter" and h.lvl >= 5 then out[#out + 1] = "Extra Attack: two blows each time you attack" end
    if h.cls == "rogue" and h.lvl >= 5 then out[#out + 1] = "Uncanny Dodge: the first hit each round does half damage" end
    if h.cls == "fighter" then out[#out + 1] = ("Second Wind: %s%s"):format(h.wind == 1 and "ready" or "used", h.lvl >= 2 and ("  -  Action Surge: " .. (h.surge == 1 and "ready" or "used")) or "") end
    if h.cls == "rogue" then out[#out + 1] = ("Sneak Attack: %s, when you strike from hiding"):format(HB.SneakDice(h)) end
  elseif sheetTab == "bag" then
    local keys = {}
    for k in pairs(h.bag) do keys[#keys + 1] = k end
    table.sort(keys)
    if #keys == 0 then out[#out + 1] = C(GREY, "Your bag is empty.") end
    for _, k in ipairs(keys) do
      local it = HB.ITEMS[k] or { name = k, text = "", color = "ffffff" }
      out[#out + 1] = ("%s%s%s  %s"):format(Icon(ITEM_ICON[k]), C(it.color, it.name), h.bag[k] > 1 and (" x" .. h.bag[k]) or "", C(GREY, it.text))
    end
  else
    out[#out + 1] = C(GREY, HB.Story(h).title)
    for _, e in ipairs(HB.EndingList(h.book)) do
      out[#out + 1] = e.found and C(GOLD, e.title) or C(GREY, "? ? ?")
    end
    out[#out + 1] = ""
    out[#out + 1] = C(GREY, "Endings stay found when you start over. Try another class or another choice.")
  end
  v.body:SetText(table.concat(out, "\n"))
  if sheetTab == "bag" and (h.bag.potion or 0) > 0 then v.drink:Show() else v.drink:Hide() end
  v.msgFS:SetText(sheetTab == "bag" and v.msg and C(GREEN, v.msg) or "")
end

-- ===== The bookshelf (mockup board 7): the campaign's home =====
local function HeroLine(h)
  if not h then return "" end
  local c = HB.CLASSES[h.cls]
  return ("%s  -  %s"):format(h.name, C(c.color, c.name .. " " .. h.lvl))
end
-- where the hero playing now stands with one book: the words on its row, and whether it is open to them
local function BookStatus(h, id)
  local st = HB.Book(id)
  if h and h.book == id and not h.ended then return ("%s is on page %d"):format(h.name, HB.PageNumber(h.page, h)), true end
  if h and h.book == id and h.ended then
    return (h.dead and "Fell: " or "Finished: ") .. HB.EndingTitle(id, h.ended), true
  end
  if h and h.past and h.past[id] then return "Finished: " .. HB.EndingTitle(id, h.past[id]), true end
  if st.after then
    if h and HB.CanContinue(h, id) then return C(GREEN, ("%s is ready to go on"):format(h.name)), true end
    return C(GREY, ("Finish book %s first, or take a ready-made hero"):format(BookNum(st.after))), true
  end
  return HB.BookDB(id).done and "Read before" or "Not started", true
end
-- the Open button of a book: carry on where the hero is, or the way in
local function OpenBook(id)
  local h, st = HB.Hero(), HB.Book(id)
  if h and h.book == id and not h.ended then view = "page"
  elseif st.after then prev.book = id; prev.ready = not (h and HB.CanContinue(h, id)); view = "previously"
  else view = "intro" end
  Draw()
end
local function BuildShelf()
  local v = NewView("shelf")
  v.lead = FS(v, "GameFontHighlightSmall", IN); v.lead:SetPoint("TOPLEFT", 12, -32); v.lead:SetWordWrap(true)
  v.lead:SetText(C(GREY, "The Ember Coast campaign. Your hero walks from book to book, and the coast remembers what you did."))
  v.rows = {}
  for i = 1, 4 do
    local r = CreateFrame("Frame", nil, v)
    r:SetPoint("TOPLEFT", 12, -64 - (i - 1) * 76); r:SetSize(IN, 70)
    local bg = Box(r); bg:SetAllPoints(r)
    r.cover = Pic(r, 31, 62); r.cover:SetPoint("LEFT", r, "LEFT", 4, 0)
    r.title = TitleFS(r, 16, IN - 100); r.title:SetWordWrap(false)
    r.info = FS(r, "GameFontHighlightSmall", IN - 100); r.info:SetWordWrap(false)
    r.status = FS(r, "GameFontHighlightSmall", IN - 100); r.status:SetWordWrap(false)
    r.open = Btn(r, 80, 24, "Open", function(self) if self.book then OpenBook(self.book) end end)
    r.open:SetPoint("RIGHT", r, "RIGHT", -8, 0)
    Tip(r.open, function(self) return self.tipTitle, self.tipLines end)
    r:Hide()
    v.rows[i] = r
  end
  v.more = FS(v, "GameFontHighlightSmall", IN); v.more:SetWordWrap(true)
  v.more:SetText(C(GREY, "Side tales will join the shelf later."))
  v.heroes = Btn(v, 96, 22, "Heroes", function() view = "heroes"; Draw() end)
  v.heroes:SetPoint("BOTTOMLEFT", 12, 12)
  Tip(v.heroes, function() return "Heroes", { "Every hero you made: pick who plays now." } end)
  v.log = Btn(v, 110, 22, "Campaign log", function() view = "log"; Draw() end)
  v.log:SetPoint("LEFT", v.heroes, "RIGHT", 6, 0)
  Tip(v.log, function() return "Campaign log", { "The books your hero finished, how, and every ending found." } end)
  v.go = Btn(v, 140, 24, "", function(self) if self.act then self.act() end end)
  v.go:SetPoint("BOTTOMRIGHT", -12, 12)
end
local function DrawShelf()
  local v, h = views.shelf, HB.Hero()
  local books = HB.Books()
  local y = -64
  for i, r in ipairs(v.rows) do
    local id = books[i]
    local st = id and HB.Book(id)
    local soon = not st and SOON[i - #books]
    local x = ShowPic(r.cover, st and st.cover or (soon and soon.cover), soon) and 42 or 8
    for _, fs in ipairs({ r.title, r.info, r.status }) do fs:SetWidth(IN - 96 - x) end
    r.title:ClearAllPoints(); r.title:SetPoint("TOPLEFT", x, -7)
    r.info:ClearAllPoints(); r.info:SetPoint("TOPLEFT", x, -30)
    r.status:ClearAllPoints(); r.status:SetPoint("TOPLEFT", x, -48)
    if soon and not st then
      r.title:SetText(C(GREY, ("%s. %s"):format(ROMAN[soon.num] or "?", soon.title)))
      r.info:SetText(C(GREY, ("Levels %s"):format(soon.levels)))
      r.status:SetText(C(GREY, "Still being written"))
      r.open.book = nil; r.open:Hide()
      r:Show()
      y = -64 - i * 76
    elseif st then
      r.open:Show()
      local n, t = HB.EndingCount(id)
      r.title:SetText(("%s. %s"):format(BookNum(id), st.title))
      r.info:SetText(C(GREY, ("Levels %s  -  %d of %d endings"):format(st.levels or "?", n, t)))
      local words = BookStatus(h, id)
      r.status:SetText(words)
      r.open.book = id
      local here = h and h.book == id and not h.ended
      r.open:SetText(here and "Continue" or "Open")
      r.open.tipTitle = st.title
      r.open.tipLines = { here and "Back to the page where you stopped." or
        (st.after and "Carry your hero over, or take a ready-made one." or "The book's cover: make a hero and begin.") }
      r:Show()
      y = -64 - i * 76
    else
      r:Hide(); r.open.book = nil
    end
  end
  v.more:ClearAllPoints(); v.more:SetPoint("TOPLEFT", 12, y - 2)
  local nh = #HB.Heroes()
  v.heroes:SetText(("Heroes (%d)"):format(nh))
  if nh > 0 then v.heroes:Enable() else v.heroes:Disable() end
  if h then v.log:Enable() else v.log:Disable() end
  -- the big button: the most likely next step
  if h and not h.ended then
    v.go:SetText(("Continue book %s"):format(BookNum(h.book))); v.go.act = function() view = "page"; Draw() end
  elseif h and HB.Story(h).next and HB.CanContinue(h, HB.Story(h).next) then
    local nx = HB.Story(h).next
    v.go:SetText(("Open book %s"):format(BookNum(nx))); v.go.act = function() OpenBook(nx) end
  else
    v.go:SetText("New hero"); v.go.act = function() view = "intro"; Draw() end
  end
end

-- ===== Previously... (mockup board 8): the way into a later book =====
local function BuildPreviously()
  local v = NewView("previously")
  v.banner = Pic(v, IN, math.floor(IN / 4)); v.banner:SetPoint("TOPLEFT", 12, -28)
  v.title = TitleFS(v, 20, IN)
  v.sub = FS(v, "GameFontHighlightSmall", IN)
  v.text = FS(v, "GameFontHighlight", IN); v.text:SetWordWrap(true)
  if v.text.SetJustifyV then v.text:SetJustifyV("TOP") end
  v.memHead = TitleFS(v, 13, IN)
  v.mem = {}
  for i = 1, 4 do
    local who = FS(v, "GameFontHighlightSmall", 120); who:SetWordWrap(false)
    local what = FS(v, "GameFontHighlightSmall", IN - 126); what:SetWordWrap(false)
    v.mem[i] = { who = who, what = what }
  end
  v.box = CreateFrame("Frame", nil, v); v.box:SetSize(IN, 70)
  local bg = Box(v.box); bg:SetAllPoints(v.box)
  v.boxHead = FS(v.box, "GameFontNormal", IN - 16); v.boxHead:SetPoint("TOPLEFT", 8, -6); v.boxHead:SetWordWrap(false)
  v.boxText = FS(v.box, "GameFontHighlightSmall", IN - 16); v.boxText:SetPoint("TOPLEFT", 8, -24); v.boxText:SetWordWrap(true)
  v.cls = {}
  for i, k in ipairs(HB.CLASS_ORDER) do
    local b = Btn(v.box, 110, 22, HB.CLASSES[k].name, function() prev.cls = k; Draw() end)
    b:SetPoint("BOTTOMLEFT", 8 + (i - 1) * 118, 8)
    Tip(b, function() return HB.CLASSES[k].name, { HB.CLASSES[k].blurb } end)
    v.cls[k] = b
  end
  v.back = Btn(v, 70, 22, "Shelf", function() view = "shelf"; Draw() end)
  v.back:SetPoint("BOTTOMLEFT", 12, 12)
  v.swap = Btn(v, 160, 22, "", function()
    local h = HB.Hero()
    if prev.ready and h and HB.CanContinue(h, prev.book) then prev.ready = false else prev.ready = true end
    Draw()
  end)
  v.swap:SetPoint("LEFT", v.back, "RIGHT", 6, 0)
  Tip(v.swap, function() return "Ready-made hero", { "A level 3 hero who finished book I with the Lamplighters, for a quick start. Your own heroes stay on the shelf." } end)
  v.begin = Btn(v, 100, 24, "Begin", function()
    local h = HB.Hero()
    local st = HB.Book(prev.book)
    if prev.ready or not (h and HB.CanContinue(h, prev.book)) then
      local name = (UnitName and UnitName("player")) or "Hero"
      HB.ReadyHero(prev.cls, prev.book, name)
    elseif h.book ~= prev.book then
      HB.ContinueTo(h, prev.book)
    end
    view = "page"
    if RL.Print and st then RL.Print(("Hero Book: %s begins %s."):format(HB.Hero().name, st.title)) end
    Draw()
  end)
  v.begin:SetPoint("BOTTOMRIGHT", -12, 12)
end
local function DrawPreviously()
  local v, h = views.previously, HB.Hero()
  local st = HB.Book(prev.book)
  if not st then view = "shelf"; return DrawShelf() end
  local carry = h and not prev.ready and HB.CanContinue(h, prev.book) and h.book ~= prev.book
  local mine = h and h.book == prev.book and not h.ended
  if mine then carry = false end
  local top = ShowPic(v.banner, st.banners and st.banners[1]) and -(28 + math.floor(IN / 4) + 4) or -30
  v.title:ClearAllPoints(); v.title:SetPoint("TOPLEFT", 12, top)
  v.sub:ClearAllPoints(); v.sub:SetPoint("TOPLEFT", 12, top - 24)
  v.text:ClearAllPoints(); v.text:SetPoint("TOPLEFT", 12, top - 44)
  v.title:SetText(st.title)
  v.sub:SetText(C(GREY, ("Book %s  -  Previously..."):format(BookNum(st.id))))
  -- the coast as this hero left it: a copy of the flags the book would set
  local probe = { flags = {}, past = {} }
  local src = (carry or mine) and h or nil
  if src then
    for k, val in pairs(src.flags) do probe.flags[k] = val end
    for k, val in pairs(src.past or {}) do probe.past[k] = val end
    if carry and st.after then probe.past[st.after] = h.ended end
  else
    for k, val in pairs(st.ready and st.ready.past or {}) do probe.past[k] = val end
    for _, f in ipairs(st.ready and st.ready.flags or {}) do probe.flags[f] = true end
  end
  if st.remember and not mine then st.remember(probe) end
  local opening = st.previously and ((carry and st.previously[h.ended]) or (mine and h.past and st.after and st.previously[h.past[st.after]])) or nil
  v.text:SetText(opening or (st.previously and st.previously._ready) or "")
  local textH = math.max(56, math.ceil(#(v.text:GetText() or "") / 60) * 14 + 8)
  local y = top - 44 - textH
  v.memHead:ClearAllPoints(); v.memHead:SetPoint("TOPLEFT", 12, y); v.memHead:SetText("What the coast remembers")
  y = y - 20
  local rows = st.remembered and st.remembered(probe) or {}
  for i, m in ipairs(v.mem) do
    local r = rows[i]
    if r then
      m.who:ClearAllPoints(); m.who:SetPoint("TOPLEFT", 12, y); m.who:SetText(Icon(r[3], 14) .. C(GOLD, r[1])); m.who:Show()
      m.what:ClearAllPoints(); m.what:SetPoint("TOPLEFT", 138, y); m.what:SetText(r[2]); m.what:Show()
      y = y - 16
    else
      m.who:Hide(); m.what:Hide()
    end
  end
  v.box:ClearAllPoints(); v.box:SetPoint("TOPLEFT", 12, y - 8)
  for k, b in pairs(v.cls) do b:SetText(k == prev.cls and ("> " .. HB.CLASSES[k].name .. " <") or HB.CLASSES[k].name) end
  if carry or mine then
    local c = HB.CLASSES[h.cls]
    v.boxHead:SetText(("%s carries over"):format(h.name))
    local items = {}
    for k, n in pairs(h.bag) do items[#items + 1] = ((HB.ITEMS[k] and HB.ITEMS[k].short) or k) .. (n > 1 and (" x" .. n) or "") end
    table.sort(items)
    v.boxText:SetText(("%s  -  %d health  -  %s\n%s\n%s"):format(C(c.color, c.name .. " " .. h.lvl), h.maxhp, C(GOLD, h.gold .. " gold"),
      #items > 0 and table.concat(items, ", ") or "an empty bag",
      C(GREY, ("Highest level in this book: %d. Health, hit dice and spells come back."):format(st.maxLevel or 3))))
    for _, b in pairs(v.cls) do b:Hide() end
    v.box:SetHeight(76)
  else
    v.boxHead:SetText("A ready-made hero")
    v.boxText:SetText(C(GREY, ("Level 3, %d gold, a healing potion or two. Pick a class:"):format(st.ready and st.ready.gold or 0)))
    for _, b in pairs(v.cls) do b:Show() end
    v.box:SetHeight(76)
  end
  local canCarry = h and HB.CanContinue(h, prev.book) and h.book ~= prev.book
  if mine then v.swap:Hide()
  elseif canCarry then v.swap:Show(); v.swap:SetText(prev.ready and ("Take " .. h.name) or "Use a ready-made hero")
  else v.swap:Hide() end
  v.begin:SetText(mine and "Continue" or "Begin")
end

-- ===== Level 4: raise your abilities (mockup board 11) =====
local function BuildLevelUp()
  local v = NewView("levelup")
  v.head = TitleFS(v, 18, IN - 70); v.head:SetPoint("TOPLEFT", 12, -32)
  v.moment = Pic(v, 64, 64); v.moment:SetPoint("TOPRIGHT", v, "TOPRIGHT", -12, -28)
  v.gain = FS(v, "GameFontHighlight", IN - 70); v.gain:SetPoint("TOPLEFT", 12, -60); v.gain:SetWordWrap(true)
  v.ask = TitleFS(v, 14, IN); v.ask:SetPoint("TOPLEFT", 12, -150); v.ask:SetText("Level 4 choice: raise your abilities")
  v.opts = {}
  for i = 1, 3 do
    local b = Btn(v, IN, 30, "", function(self) asiPick = self.key; Draw() end)
    b:SetPoint("TOPLEFT", 12, -174 - (i - 1) * 36)
    b.label = FS(b, "GameFontHighlight", 180); b.label:SetPoint("LEFT", 10, 0); b.label:SetWordWrap(false)
    b.what = FS(b, "GameFontHighlightSmall", IN - 200, "RIGHT"); b.what:SetPoint("RIGHT", -10, 0); b.what:SetWordWrap(false)
    v.opts[i] = b
  end
  v.hint = FS(v, "GameFontHighlightSmall", IN); v.hint:SetPoint("TOPLEFT", 12, -290); v.hint:SetWordWrap(true)
  v.hint:SetText(C(GREY, "You can change it until you press Done."))
  v.done = Btn(v, 100, 24, "Done", function()
    local h = HB.Hero()
    if h and asiPick and HB.ChooseAsi(h, asiPick) then
      asiPick = nil
      view = (h.asi and "levelup") or (h.fight and "fight") or "page"
    end
    Draw()
  end)
  v.done:SetPoint("BOTTOMRIGHT", -12, 12)
end
local function DrawLevelUp()
  local v, h = views.levelup, HB.Hero()
  if not (h and h.asi) then view = "page"; return DrawPage() end
  local c = HB.CLASSES[h.cls]
  v.head:SetText(("%s reaches level %d"):format(h.name, h.lvl))
  ShowPic(v.moment, "moment_levelup")
  local lines = { ("%s  -  %d health  -  proficiency %s"):format(C(c.color, c.name .. " " .. h.lvl), h.maxhp, HB.Signed(HB.Prof(h))) }
  if h.lvl >= 5 then lines[#lines + 1] = C(GOLD, HB.LevelText(h)) end
  v.gain:SetText(table.concat(lines, "\n"))
  for i, o in ipairs(HB.AsiOptions(h)) do
    local b = v.opts[i]
    b.key = o.key
    b.label:SetText((asiPick == o.key and "> " or "") .. o.label)
    b.what:SetText(C(GREY, o.what))
  end
  if asiPick then v.done:Enable() else v.done:Disable() end
end

-- ===== Heroes and the campaign log =====
local MAX_ROWS = 10
local function HeroWhere(x)
  local st = HB.Book(x.book)
  local bn = BookNum(x.book)
  if x.dead then return C(RED, ("fell in book %s"):format(bn)) end
  if x.ended then return ("finished book %s: %s"):format(bn, HB.EndingTitle(x.book, x.ended)) end
  return ("book %s, page %d"):format(bn, (st and st.number and st.number[x.page]) or 0)
end
local function BuildHeroes()
  local v = NewView("heroes")
  v.head = TitleFS(v, 16, IN); v.head:SetPoint("TOPLEFT", 12, -30); v.head:SetText("Heroes")
  v.rows = {}
  for i = 1, MAX_ROWS do
    local b = Btn(v, IN, 30, "", function(self)
      if self.idx then HB.SetActive(self.idx); view = "shelf"; Draw() end
    end)
    b:SetPoint("TOPLEFT", 12, -56 - (i - 1) * 34)
    b.label = FS(b, "GameFontHighlight", 190); b.label:SetPoint("LEFT", 10, 0); b.label:SetWordWrap(false)
    b.where = FS(b, "GameFontHighlightSmall", IN - 210, "RIGHT"); b.where:SetPoint("RIGHT", -10, 0); b.where:SetWordWrap(false)
    Tip(b, function() return "Play this hero", { "Makes this hero the one who plays now. Nothing is lost." } end)
    b:Hide()
    v.rows[i] = b
  end
  v.back = Btn(v, 120, 22, "Back to the shelf", function() view = "shelf"; Draw() end)
  v.back:SetPoint("BOTTOMLEFT", 12, 12)
  v.new = Btn(v, 100, 24, "New hero", function() view = "intro"; Draw() end)
  v.new:SetPoint("BOTTOMRIGHT", -12, 12)
end
local function DrawHeroes()
  local v = views.heroes
  local list, act = HB.Heroes(), HB.ActiveIndex()
  -- newest first
  for i, b in ipairs(v.rows) do
    local idx = #list - i + 1
    local x = list[idx]
    if x and idx >= 1 then
      local c = HB.CLASSES[x.cls]
      b.idx = idx
      b.label:SetText((idx == act and C(GOLD, "> ") or "") .. x.name .. "  " .. C(c.color, c.name .. " " .. x.lvl))
      b.where:SetText(HeroWhere(x))
      b:Show()
    else
      b.idx = nil; b:Hide()
    end
  end
end
local function BuildLog()
  local v = NewView("log")
  v.head = TitleFS(v, 16, IN); v.head:SetPoint("TOPLEFT", 12, -30); v.head:SetText("Campaign log")
  v.body = FS(v, "GameFontHighlight", IN); v.body:SetPoint("TOPLEFT", 12, -56); v.body:SetWordWrap(true)
  if v.body.SetJustifyV then v.body:SetJustifyV("TOP") end
  v.back = Btn(v, 120, 22, "Back to the shelf", function() view = "shelf"; Draw() end)
  v.back:SetPoint("BOTTOMLEFT", 12, 12)
end
local function DrawLog()
  local v, h = views.log, HB.Hero()
  local out = {}
  if h then
    out[#out + 1] = HeroLine(h)
    out[#out + 1] = ""
    for _, e in ipairs(h.log or {}) do
      local st = HB.Book(e.book)
      out[#out + 1] = ("%s  %s"):format(C(GOLD, "Book " .. BookNum(e.book)), st and st.title or e.book)
      out[#out + 1] = ("   %s, at level %d%s"):format(HB.EndingTitle(e.book, e.ending), e.lvl or 0, e.ready and C(GREY, " (ready-made hero)") or "")
    end
    if not h.ended then
      out[#out + 1] = ("%s  %s"):format(C(GOLD, "Book " .. BookNum(h.book)), HB.Story(h).title)
      out[#out + 1] = ("   on page %d, level %d, %d gold"):format(HB.PageNumber(h.page, h), h.lvl, h.gold)
    end
    out[#out + 1] = ""
  end
  out[#out + 1] = C(GREY, "Endings found, by any of your heroes:")
  for _, id in ipairs(HB.Books()) do
    local n, t = HB.EndingCount(id)
    out[#out + 1] = ("   %s: %d of %d"):format(HB.Book(id).title, n, t)
  end
  v.body:SetText(table.concat(out, "\n"))
end

-- ===== The window =====
local function Build()
  win = CreateFrame("Frame", "RouteLiteHeroBook", UIParent, "BackdropTemplate")
  win:SetSize(W, H)
  win:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  win:SetFrameStrata("DIALOG")
  if RL.Style then RL.Style(win, 0.97) end
  if RL.StyleColors then RL.StyleColors(win, DARK.bg, DARK.border) end      -- the dark book look stays whatever the skin
  if RL.PanelBind then RL.PanelBind("herobook", win) end
  win.titleFS = TitleFS(win, 15, 120); win.titleFS:SetPoint("TOPLEFT", 12, -8); win.titleFS:SetText("Hero Book")
  win.sub = FS(win, "GameFontHighlightSmall", 230, "RIGHT"); win.sub:SetPoint("TOPRIGHT", -44, -10); win.sub:SetWordWrap(false)
  BuildBar(); BuildShelf(); BuildIntro(); BuildCreate(); BuildPreviously(); BuildPage(); BuildFight(); BuildLevelUp()
  BuildSheet(); BuildHeroes(); BuildLog()
  win:Hide()
end

Draw = function()
  if not win then return end
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end
  local h = HB.Hero()
  if not h and (view == "page" or view == "fight" or view == "sheet" or view == "levelup" or view == "log") then view = "shelf" end
  if h and h.fight and view == "page" then view = "fight" end
  if h and not h.fight and view == "fight" then view = "page" end
  if h and h.asi and not h.fight and view == "page" then view = "levelup" end
  for k, f in pairs(views) do if k == view then f:Show() else f:Hide() end end
  DrawBar(h)
  if h and (view == "page" or view == "fight") then
    local p = HB.Page(h.page, h)
    win.sub:SetText(C(GREY, ("%s  -  page %d"):format(view == "fight" and ("Fight, round " .. h.fight.round) or ((p and p.place) or ""), HB.PageNumber(h.page, h))))
  elseif view == "shelf" or view == "heroes" or view == "log" then
    win.sub:SetText(h and HeroLine(h) or "")
  else
    local st = (view == "previously" and HB.Book(prev.book)) or (view == "intro" or view == "create") and HB.Book(HB.FirstBook()) or HB.Story(h)
    win.sub:SetText(C(GREY, st and st.title or ""))
  end
  if view == "shelf" then DrawShelf()
  elseif view == "previously" then DrawPreviously()
  elseif view == "levelup" then DrawLevelUp()
  elseif view == "heroes" then DrawHeroes()
  elseif view == "log" then DrawLog()
  elseif view == "intro" then DrawIntro()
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
HB.SetPrevious = function(book, ready, cls) prev.book = book or prev.book; prev.ready = ready and true or false; prev.cls = cls or prev.cls end
HB.SetAsiPick = function(k) asiPick = k end

function RL.HeroBookToggle()
  if not win then Build() end
  if win:IsShown() then win:Hide(); return end
  local h = HB.Hero()
  view = (h and not h.ended) and (h.fight and "fight" or "page") or "shelf"
  win:Show(); Draw()
end
function RL.HeroBookFrame() return win end

-- the Menu line's hint: where you stopped
function RL.HeroBookHint()
  local h = HB.Hero()
  if not h then return "" end
  if h.ended then return h.dead and ("%s fell"):format(h.name) or "an ending found" end
  return ("book %s, page %d - %s"):format(BookNum(h.book), HB.PageNumber(h.page, h), h.name)
end

-- Settings > Look > Hero Book pictures, or /rlite book pictures
function RL.HeroBookPicturesToggle()
  RouteLiteDB = RouteLiteDB or {}
  if RL.HeroBookPictures() then RouteLiteDB.heroPictures = false else RouteLiteDB.heroPictures = nil end
  if RL.Print then RL.Print(("Hero Book pictures: %s."):format(RL.HeroBookPictures() and "on" or "off")) end
  if win and win:IsShown() then Draw() end
end

-- /rlite book [new|shelf|pictures|reset]
function RL.HeroBookCommand(arg)
  arg = (arg or ""):lower()
  if arg == "reset" then
    local function doit()
      if RouteLiteDB then RouteLiteDB.herobook = nil end
      if RL.Print then RL.Print("Hero Book: every hero and every ending found reset.") end
      view = "shelf"
      if win then Draw() end
    end
    if RL.Confirm then RL.Confirm("Reset the Hero Book? All your heroes and every ending you found are lost.", "Reset", doit) else doit() end
    return
  end
  if not win then Build() end
  if arg == "new" then view = "create"; win:Show(); Draw(); return end
  if arg == "shelf" then view = "shelf"; win:Show(); Draw(); return end
  if arg == "pictures" then RL.HeroBookPicturesToggle(); return end
  RL.HeroBookToggle()
end
