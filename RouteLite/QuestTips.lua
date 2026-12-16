-- Quest tips (0.39): which quests of your log need a mob or an item.
--   tooltips    hover a mob or an item: "Kobold Camp Cleanup: Kobold Vermin slain 3/10"
--   nameplates  a small gold star on the nameplate of a mob a quest still needs
--   warnings    an item a quest needs was sold: offer to buy it back; being deleted: the game's box says which quest
-- Ideas from Polestar (GPLv3); the code is RouteLite's own. Every read of a unit can be a "secret" value on Forever:
-- such a unit is passed over.
local _, RL = ...
-- 0.57.1: the Forever client has no global GetItemInfo (only C_Item.GetItemInfo)
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

-- 0.56.1: a secret value reads as nil (the old "X and Y(v) or v" handed the secret straight back)
local function Readable(v) if RL.HelperReadable then return RL.HelperReadable(v) end; return v end
local function Lib() return RL.Lib and RL.Lib() end

-- ===== The index: npc -> needs, item -> needs =====
-- A need is { quest = id, title = text, text = the objective's text from the game ("Kobold Vermin slain: 3/10"),
-- done = finished }. Built from the quest log and the quest data, again only when the log changes.
local byNpc, byItem, dirty = {}, {}, true

local function Objectives(lib, id)
  if not (lib and lib.Quest and lib.Quest.objectives) then return nil end
  local ok, o = pcall(lib.Quest.objectives, id)
  return ok and type(o) == "table" and o or nil
end

local function Add(map, key, need)
  if not key then return end
  map[key] = map[key] or {}
  table.insert(map[key], need)
end

function RL.QuestTipsRebuild()
  byNpc, byItem = {}, {}
  dirty = false
  local lib = Lib()
  for _, q in ipairs((RL.TrackerQuests and RL.TrackerQuests()) or {}) do
    local data = Objectives(lib, q.id) or {}
    -- the game's objectives, by kind, in order: the k-th "monster" one is the quest data's k-th creature
    local live = { monster = {}, item = {}, object = {} }
    for _, o in ipairs(q.objectives or {}) do
      local kind = o.type
      if live[kind] then table.insert(live[kind], o) end
    end
    for k, c in ipairs(data[1] or {}) do
      local npc = type(c) == "table" and c[1] or c
      local o = live.monster[k] or {}
      Add(byNpc, tonumber(npc), { quest = q.id, title = q.title, text = o.text, done = o.finished and true or false })
    end
    for k, it in ipairs(data[3] or {}) do
      local item = tonumber(type(it) == "table" and it[1] or it)
      local o = live.item[k] or {}
      local need = { quest = q.id, title = q.title, text = o.text, done = o.finished and true or false, item = item }
      Add(byItem, item, need)
      -- the mobs that drop it need killing too
      local drops
      if lib and lib.Item and lib.Item.npcDrops then
        local ok, d = pcall(lib.Item.npcDrops, item)
        drops = ok and type(d) == "table" and d or nil
      end
      local seenNpc = {}
      for _, npc in ipairs(drops or {}) do seenNpc[tonumber(npc) or 0] = true; Add(byNpc, tonumber(npc), need) end
      -- 0.48.2: the mobs ForeverDB saw drop it on Forever too (some are Forever's own mobs)
      for _, d in ipairs((RL.ForeverDrops and RL.ForeverDrops(item)) or {}) do
        if not seenNpc[d.npc] then seenNpc[d.npc] = true; Add(byNpc, d.npc, need) end
      end
    end
  end
end

local function Index() if dirty then RL.QuestTipsRebuild() end; return byNpc, byItem end
function RL.QuestNeedsNpc(id) local n = Index(); return n[tonumber(id) or 0] end
function RL.QuestNeedsItem(id) local _, i = Index(); return i[tonumber(id) or 0] end

-- the npc id in a creature's GUID: "Creature-0-1-2-3-<npc>-<spawn>"
local function ParseGUID(guid)
  local parts = {}
  for p in guid:gmatch("[^%-]+") do parts[#parts + 1] = p end
  local kind, id = parts[1], parts[6]
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end
-- 0.56.1: a secret GUID (mouseover, nameplates) gives nil; the parse is guarded too, so a value the game hides in a new
-- way can never raise an error here
function RL.NpcIdFromGUID(guid)
  guid = Readable(guid)
  if type(guid) ~= "string" then return nil end
  local ok, id = pcall(ParseGUID, guid)
  return ok and id or nil
end

local MAX_TIP_QUESTS = 3
-- the lines of one need: its quest, its objective, its Forever drop chance on this mob
local function NeedLines(out, n, npc)
  out[#out + 1] = { text = n.title, r = 1, g = 0.82, b = 0 }
  if n.text and n.text ~= "" then
    out[#out + 1] = { text = "  " .. n.text, r = n.done and 0.6 or 1, g = n.done and 0.6 or 1, b = n.done and 0.6 or 1 }
  end
  local d = npc and n.item and not n.done and RL.ForeverDropOf and RL.ForeverDropOf(n.item, npc)
  if d then
    out[#out + 1] = { text = ("  %s drop chance on Forever (%d looted)"):format(RL.PctText(d.pct), d.n), r = 0.55, g = 0.8, b = 1 }
  end
end
-- "0/1 Green Hills of Stranglethorn - Page 4" -> "Green Hills of Stranglethorn"
local function BaseName(text)
  if type(text) ~= "string" then return nil end
  local s = text:gsub("^%s*%d+%s*/%s*%d+%s*", ""):gsub("%s*:%s*%d+%s*/%s*%d+%s*$", ""):gsub("%s*%-%s*.-$", ""):gsub("%s+[Pp]age%s+%d+$", "")
  return s ~= "" and s or nil
end
-- lines for a tooltip: "Quest title" in gold, then the objective, grey when done; with npc (a mob's tooltip), the
-- chance this mob drops the item on Forever when ForeverDB measured it (0.48.2).
-- 0.53.1: short by default. Done objectives are left out, 3 or more objectives for the same thing become one line
-- ("Green Hills of Stranglethorn: 11 still needed"), and at most 3 quests show. Returns the lines, then the lines
-- left out (for Shift). full = true: every line, as before.
function RL.QuestTipLines(needs, npc, full)
  local list, seen = {}, {}
  for _, n in ipairs(needs or {}) do
    local key = n.quest .. ":" .. (n.text or "")
    if not seen[key] then seen[key] = true; list[#list + 1] = n end
  end
  local out, rest = {}, {}
  if full then for _, n in ipairs(list) do NeedLines(out, n, npc) end; return out, rest end
  local groups, order = {}, {}
  for _, n in ipairs(list) do
    if not n.done then
      local b = BaseName(n.text) or ("\0" .. n.quest)
      if not groups[b] then groups[b] = {}; order[#order + 1] = b end
      table.insert(groups[b], n)
    end
  end
  local shown = 0
  for _, b in ipairs(order) do
    local g = groups[b]
    if shown >= MAX_TIP_QUESTS then
      for _, n in ipairs(g) do NeedLines(rest, n, npc) end
    elseif #g >= 3 then
      out[#out + 1] = { text = ("%s: %d still needed"):format(b, #g), r = 1, g = 0.82, b = 0 }
      for _, n in ipairs(g) do NeedLines(rest, n, npc) end
      shown = shown + 1
    else
      for _, n in ipairs(g) do
        if shown < MAX_TIP_QUESTS then NeedLines(out, n, npc); shown = shown + 1 else NeedLines(rest, n, npc) end
      end
    end
  end
  for _, n in ipairs(list) do if n.done then NeedLines(rest, n, npc) end end
  return out, rest
end

-- 0.48.2: the texts already in a tooltip (the game's own quest lines on Forever: "Super Sticky / - 0/12 ...")
function RL.TooltipTexts(tip)
  local out = {}
  local name = tip and tip.GetName and Readable(tip:GetName())
  local n = tip and tip.NumLines and Readable(tip:NumLines())
  if type(name) ~= "string" or type(n) ~= "number" then return out end
  for i = 1, n do
    local fs = _G[name .. "TextLeft" .. i]
    local t = fs and fs.GetText and Readable(fs:GetText())
    if type(t) == "string" then
      t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
      out[t] = true
    end
  end
  return out
end

local pend = nil          -- 0.53: { tip = , lines = { { text, r, g, b } } } waiting for Shift
local function ShiftHeld() return IsShiftKeyDown ~= nil and IsShiftKeyDown() == true end
local function AddLines(tip, needs, npc)
  if not (tip and tip.AddLine) then return end
  -- a quest the game already lists in this tooltip is not listed again
  -- (only its Forever drop chance is added under it)
  local have, keep, extra = RL.TooltipTexts(tip), {}, {}
  for _, n in ipairs(needs or {}) do
    if not (n.title and have[n.title]) then keep[#keep + 1] = n
    else
      local d = npc and n.item and not n.done and RL.ForeverDropOf and RL.ForeverDropOf(n.item, npc)
      if d then extra[#extra + 1] = ("%s drop chance on Forever (%d looted)"):format(RL.PctText(d.pct), d.n) end
    end
  end
  if #keep == 0 and #extra == 0 then return {} end
  local lines, rest = RL.QuestTipLines(keep, npc, ShiftHeld())
  for _, l in ipairs(lines) do tip:AddLine(l.text, l.r, l.g, l.b) end
  for _, t in ipairs(extra) do tip:AddLine(t, 0.55, 0.8, 1) end
  if tip.Show then tip:Show() end
  local more = {}
  for _, l in ipairs(rest) do more[#more + 1] = { l.text, l.r, l.g, l.b } end
  return more
end
-- the "Shift: more" line, and what Shift adds
local function ShiftHint(tip, more)
  if #more == 0 or not (tip and tip.AddLine) then return end
  tip:AddLine("Shift: more", 0.6, 0.6, 0.6)
  pend = { tip = tip, lines = more }
  if tip.Show then tip:Show() end
end

function RL.QuestTipUnit(tip, unit)
  if not RL.HelperOn("tips") then return end
  local guid = UnitGUID and Readable(UnitGUID(unit or "mouseover"))
  local npc = RL.NpcIdFromGUID(guid)
  local needs = npc and RL.QuestNeedsNpc(npc)
  pend = nil
  if needs then ShiftHint(tip, AddLines(tip, needs, npc)) end
end

-- 0.43.4: quest-giver preview. Hovering an NPC: the quests you can take from them now (! up to 5), the quests of your
-- log you turn in to them (?), how many open later; Shift: what the first quest has you do (kills, from Kills.lua).
local MAX_GIVE = 5
function RL.QuestGiverLines(npc, shift)
  local out = {}
  npc = tonumber(npc)
  if not npc then return out end
  local lib = Lib()
  -- turn-ins first: you are probably here to hand something in
  for _, q in ipairs((RL.TrackerQuests and RL.TrackerQuests()) or {}) do
    local by = lib and lib.Quest and lib.Quest.finishedBy and select(2, pcall(lib.Quest.finishedBy, q.id))
    local npcs = type(by) == "table" and type(by[1]) == "table" and by[1] or {}
    for _, id in ipairs(npcs) do
      if id == npc then
        if q.complete then out[#out + 1] = { text = "? " .. q.title .. "  (ready)", r = 0.25, g = 1, b = 0.25 }
        else out[#out + 1] = { text = "? " .. q.title .. "  (not done)", r = 0.6, g = 0.6, b = 0.6 } end
        break
      end
    end
  end
  local g = RL.QuestsFromGiver and RL.QuestsFromGiver(npc)
  if g then
    for i, e in ipairs(g.now) do
      if i > MAX_GIVE then out[#out + 1] = { text = ("  +%d more"):format(#g.now - MAX_GIVE), r = 0.6, g = 0.6, b = 0.6 }; break end
      local name = RL.QuestNameById and RL.QuestNameById(e.id) or ("Quest " .. e.id)
      local hard = RL.IsTooHard and RL.IsTooHard(e)
      local xp = RL.AvailQuestXP and RL.AvailQuestXP(e)
      local t = ("! %s %s%s"):format(RL.LevelTag(e), name, hard and " |cffff5050(too hard)|r" or "")
      out[#out + 1] = { text = t, right = xp and RL.XPText and RL.XPText(xp) or nil, r = 1, g = 0.82, b = 0 }
      if shift and i == 1 and RL.QuestKillLines then
        local kl = RL.QuestKillLines(e.id)
        if kl and kl[1] then out[#out + 1] = { text = "   " .. kl[1], r = 0.8, g = 0.8, b = 0.8 } end
      end
    end
    if g.later > 0 then
      out[#out + 1] = { text = ("%d more later%s"):format(g.later, g.nextLevel and (" (next at level " .. g.nextLevel .. ")") or ""), r = 0.6, g = 0.6, b = 0.6 }
    end
  end
  return out
end

function RL.QuestGiverTip(tip, unit)
  if not (RL.HelperOn("giver") and tip and tip.AddLine) then return end
  local guid = UnitGUID and Readable(UnitGUID(unit or "mouseover"))
  local npc = RL.NpcIdFromGUID(guid)
  if not npc then return end
  local lines = RL.QuestGiverLines(npc, IsShiftKeyDown and IsShiftKeyDown())
  if #lines == 0 then return end
  for _, l in ipairs(lines) do
    if l.right and tip.AddDoubleLine then tip:AddDoubleLine(l.text, l.right, l.r, l.g, l.b, 0.75, 0.5, 1)
    else tip:AddLine(l.text, l.r, l.g, l.b) end
  end
  if tip.Show then tip:Show() end
end

-- 0.53: one line per topic; the rest waits for Shift. Shift held: everything at once. Shift pressed while the
-- tooltip is open: the rest is added once (the tooltip is never rebuilt, see Market.lua 0.43.3).
function RL.QuestTipItem(tip, itemId)
  pend = nil
  local shift, more = ShiftHeld(), {}
  -- 0.50: new or changed in Forever, and its vendor (GearInfo.lua; its own helper switch)
  if RL.ForeverGearTip then
    local ok, m = pcall(RL.ForeverGearTip, tip, itemId, shift)
    if ok and type(m) == "table" then for _, l in ipairs(m) do more[#more + 1] = l end end
  end
  -- 0.54.1: each part on its own, so a failing one cannot hide the others (the disenchant line did not show)
  if RL.HelperOn("tips") then pcall(function()
    local needs = itemId and RL.QuestNeedsItem(itemId)
    if needs then for _, l in ipairs(AddLines(tip, needs)) do more[#more + 1] = l end end
    -- 0.48.2: where it drops on Forever, for a quest item ForeverDB measured (0.53: the best one; Shift: all)
    local fl = itemId and RL.ForeverDropLines and RL.ForeverDropLines(itemId)
    if fl and tip and tip.AddLine then
      for i, l in ipairs(fl) do
        if i == 1 or shift then tip:AddLine(l, 0.55, 0.8, 1) else more[#more + 1] = { l, 0.55, 0.8, 1 } end
      end
      if tip.Show then tip:Show() end
    end
  end) end
  -- 0.54: what disenchanting it gives, only for enchanters (Disenchant.lua; its own helper switch)
  if RL.DisenchantTip then
    local ok, m = pcall(RL.DisenchantTip, tip, itemId, shift)
    if ok and type(m) == "table" then for _, l in ipairs(m) do more[#more + 1] = l end end
  end
  ShiftHint(tip, more)
end
-- Shift pressed over an open item tooltip: its details, once
function RL.QuestTipShift()
  local p = pend
  if not (p and ShiftHeld() and p.tip and p.tip.IsShown and p.tip:IsShown()) then return false end
  pend = nil
  for _, l in ipairs(p.lines) do p.tip:AddLine(l[1], l[2], l[3], l[4], true) end
  if p.tip.Show then p.tip:Show() end
  return true
end
do
  local mod = CreateFrame and CreateFrame("Frame")
  if mod and mod.RegisterEvent then
    pcall(mod.RegisterEvent, mod, "MODIFIER_STATE_CHANGED")
    mod:SetScript("OnEvent", function(_, _, key) if key == "LSHIFT" or key == "RSHIFT" then pcall(RL.QuestTipShift) end end)
  end
  if GameTooltip and GameTooltip.HookScript then pcall(GameTooltip.HookScript, GameTooltip, "OnHide", function() pend = nil end) end
end

local function ItemIdFromLink(link)
  link = Readable(link)
  if type(link) ~= "string" then return nil end
  return tonumber(link:match("item:(%d+)"))
end
RL.ItemIdFromLink = ItemIdFromLink

-- tooltip hooks: the modern TooltipDataProcessor when the client has it, the old OnTooltipSet* scripts otherwise
local function HookTooltips()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tip)
      if tip ~= GameTooltip then return end
      local _, unit = tip:GetUnit()
      pcall(RL.QuestTipUnit, tip, Readable(unit) or "mouseover")
      pcall(RL.QuestGiverTip, tip, Readable(unit) or "mouseover")
    end)
    pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tip, data)
      if tip ~= GameTooltip and tip ~= ItemRefTooltip then return end
      local id = type(data) == "table" and Readable(data.id)
      if not id and tip.GetItem then local _, link = tip:GetItem(); id = ItemIdFromLink(link) end
      pcall(RL.QuestTipItem, tip, tonumber(id))
    end)
    return
  end
  if GameTooltip and GameTooltip.HookScript then
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(tip)
      local _, unit = tip:GetUnit()
      pcall(RL.QuestTipUnit, tip, Readable(unit) or "mouseover")
      pcall(RL.QuestGiverTip, tip, Readable(unit) or "mouseover")
    end)
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tip)
      local _, link = tip:GetItem()
      pcall(RL.QuestTipItem, tip, ItemIdFromLink(link))
    end)
  end
end

-- ===== Nameplate stars =====
local stars = {}
function RL.PlateStar(unit)
  local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
  if not plate or (plate.IsForbidden and plate:IsForbidden()) then return end
  local npc = RL.NpcIdFromGUID(UnitGUID and UnitGUID(unit))
  local needs = npc and RL.HelperOn("plates") and RL.QuestNeedsNpc(npc)
  local open = false
  for _, n in ipairs(needs or {}) do if not n.done then open = true end end
  local star = stars[plate]
  if open and not star then
    star = plate:CreateTexture(nil, "OVERLAY")
    star:SetSize(14, 14)
    star:SetPoint("BOTTOM", plate, "TOP", 0, -2)
    star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
    stars[plate] = star
  end
  if star then star:SetShown(open) end
  return open
end

local function RefreshPlates()
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
  for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if unit then pcall(RL.PlateStar, unit) end
  end
end

-- ===== Sell and delete warnings =====
-- Every item an objective of your log asks for: a quest is not handed in yet, so selling it undoes your work.
local function NeededCount(id)
  if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id) or 0 end
  return GetItemCount and GetItemCount(id) or 0
end

local atMerchant, snapshot = false, {}
local function Snapshot()
  snapshot = {}
  local _, items = Index()
  for id in pairs(items) do snapshot[id] = NeededCount(id) end
end

-- called when your bags change at a merchant: a needed item that went down was sold
function RL.SellCheck()
  if not (atMerchant and RL.HelperOn("warn")) then return end
  local _, items = Index()
  for id, before in pairs(snapshot) do
    local now = NeededCount(id)
    if now < before and items[id] then
      RL.SellWarn(id, items[id][1])
    end
    snapshot[id] = now
  end
end

local function BuybackIndex(id)
  if not (GetNumBuybackItems and GetBuybackItemLink) then return nil end
  for i = GetNumBuybackItems() or 0, 1, -1 do
    if ItemIdFromLink(GetBuybackItemLink(i)) == id then return i end
  end
  return nil
end

function RL.SellWarn(id, need)
  local idx = BuybackIndex(id)
  local name = (GetItemInfo and GetItemInfo(id)) or ("item " .. id)
  local msg = ("You sold %s, which %s still needs."):format(name, need and need.title or "a quest")
  RL.lastSellWarn = { id = id, index = idx, text = msg }
  if not idx then RL.Print(msg); return end
  if StaticPopupDialogs and StaticPopup_Show then
    StaticPopupDialogs.ROUTELITE_BUYBACK = StaticPopupDialogs.ROUTELITE_BUYBACK or {
      button1 = "Buy back", button2 = "Keep sold", timeout = 0, whileDead = true, hideOnEscape = true,
      OnAccept = function(self, data) if data and BuybackItem then BuybackItem(data) end end,
    }
    StaticPopupDialogs.ROUTELITE_BUYBACK.text = msg .. " Buy it back?"
    StaticPopup_Show("ROUTELITE_BUYBACK", nil, nil, idx)
  else
    RL.Print(msg)
  end
end

-- the game's delete box: one more line when the item on the cursor is one a quest needs
function RL.DeleteNote()
  if not RL.HelperOn("warn") or not GetCursorInfo then return nil end
  local kind, id = GetCursorInfo()
  if Readable(kind) ~= "item" then return nil end
  local needs = RL.QuestNeedsItem(Readable(id))
  if not needs then return nil end
  return "Needed for: " .. needs[1].title
end

local function HookDelete()
  if not (hooksecurefunc and StaticPopup_Show) then return end
  pcall(hooksecurefunc, "StaticPopup_Show", function(which)
    if which ~= "DELETE_ITEM" and which ~= "DELETE_GOOD_ITEM" and which ~= "DELETE_QUEST_ITEM" then return end
    local note = RL.DeleteNote()
    if not note then return end
    local dialog = StaticPopup_FindVisible and StaticPopup_FindVisible(which)
    local fs = dialog and (dialog.text or dialog.Text)
    if fs and fs.GetText and fs.SetText then
      local t = fs:GetText() or ""
      if not t:find(note, 1, true) then pcall(fs.SetText, fs, t .. "\n|cffff8040" .. note .. "|r") end
    else
      RL.Print(note)
    end
  end)
end

-- ===== Wiring =====
local platesPending = false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "UNIT_QUEST_LOG_CHANGED",
                     "NAME_PLATE_UNIT_ADDED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a1)
  if event == "PLAYER_LOGIN" then
    HookTooltips(); HookDelete()
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    if RL.HelperOn("plates") then pcall(RL.PlateStar, a1) end
  elseif event == "MERCHANT_SHOW" then
    atMerchant = true; Snapshot()
  elseif event == "MERCHANT_CLOSED" then
    atMerchant = false
  elseif event == "BAG_UPDATE_DELAYED" then
    pcall(RL.SellCheck)
  else
    -- 0.43.5: one redraw per burst of quest events
    dirty = true
    if not platesPending and C_Timer and C_Timer.After then
      platesPending = true
      C_Timer.After(0.5, function() platesPending = false; RefreshPlates() end)
    end
  end
end)
RL.HelperListen(function(key) if key == "plates" then RefreshPlates() end end)
