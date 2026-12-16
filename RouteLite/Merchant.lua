-- Merchant helper (0.39): when a merchant opens, sell the grey items in your bags, repair, and top up the items on
-- your restock list (/rlite restock). Each part has its own line in the Helpers window; Shift held skips all three.
-- One line in chat says what was done. Ideas from Polestar (GPLv3); the code is RouteLite's own.
local _, RL = ...
-- 0.57.1: the Forever client has no global GetItemInfo (only C_Item.GetItemInfo)
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

-- 0.56.1: a secret value reads as nil (the old "X and Y(v) or v" handed the secret straight back)
local function Readable(v) if RL.HelperReadable then return RL.HelperReadable(v) end; return v end
local function Money(c) return RL.GoldText and RL.GoldText(c) or tostring(c) end

local function ContainerSlots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
  return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

-- { quality, count, price (vendor price of one), noValue, id }
local function SlotInfo(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if type(info) ~= "table" then return nil end
    local price = 0
    if GetItemInfo and info.itemID then price = select(11, GetItemInfo(info.itemID)) or 0 end
    return { quality = Readable(info.quality), count = Readable(info.stackCount) or 1, noValue = info.hasNoValue,
             id = Readable(info.itemID), price = price, locked = info.isLocked }
  end
  return nil
end

local function UseSlot(bag, slot)
  if C_Container and C_Container.UseContainerItem then return C_Container.UseContainerItem(bag, slot) end
  if UseContainerItem then return UseContainerItem(bag, slot) end
end

-- sells every grey item: returns how many stacks and their value in copper
function RL.SellGreys()
  local n, value = 0, 0
  for bag = 0, 4 do
    for slot = 1, ContainerSlots(bag) do
      local it = SlotInfo(bag, slot)
      if it and it.quality == 0 and not it.noValue and not it.locked and (it.price or 0) > 0 then
        UseSlot(bag, slot)
        n, value = n + 1, value + it.price * it.count
        if n >= 60 then return n, value end       -- the game takes about this many sales at once
      end
    end
  end
  return n, value
end

-- repairs everything if this merchant can and you have the money: returns the cost, or nil
function RL.RepairAll()
  if not (CanMerchantRepair and CanMerchantRepair() and GetRepairAllCost and RepairAllItems) then return nil end
  local cost, can = GetRepairAllCost()
  cost = Readable(cost)
  if not cost or cost <= 0 or not can then return nil end
  if GetMoney and GetMoney() < cost then RL.Print(("Repair costs %s, more than you have."):format(Money(cost))); return nil end
  RepairAllItems()
  return cost
end

-- ===== Restock =====
-- RouteLiteDB.restock = { [itemID] = amount to keep }. At a merchant selling one of them, buys what is missing.
local function List() RouteLiteDB.restock = RouteLiteDB.restock or {}; return RouteLiteDB.restock end

local function Have(id)
  if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id) or 0 end
  return GetItemCount and GetItemCount(id) or 0
end

-- returns { { id, name, count } } bought
function RL.Restock()
  local bought = {}
  if not (RouteLiteDB and GetMerchantNumItems and BuyMerchantItem) then return bought end
  local list = List()
  for i = 1, GetMerchantNumItems() or 0 do
    local id = GetMerchantItemID and GetMerchantItemID(i)
    if not id and GetMerchantItemLink then id = RL.ItemIdFromLink and RL.ItemIdFromLink(GetMerchantItemLink(i)) end
    local want = id and list[id]
    if want then
      local missing = want - Have(id)
      if missing > 0 then
        local name, _, price, stack, available = GetMerchantItemInfo(i)
        stack = (stack and stack > 0) and stack or 1     -- the merchant sells it in lots of `stack` (200 arrows)
        local lots = math.ceil(missing / stack)
        if available and available >= 0 and available < lots then lots = available end
        if price and price > 0 and GetMoney then lots = math.min(lots, math.floor(GetMoney() / price)) end
        -- BuyMerchantItem(index, items): items in whole lots, at most the merchant's stack limit per call
        local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(i)) or stack
        local per = maxStack >= stack and (maxStack - maxStack % stack) or stack
        local left = lots * stack
        while left > 0 do
          local n = math.min(left, per)
          BuyMerchantItem(i, n)
          left = left - n
        end
        if lots > 0 then bought[#bought + 1] = { id = id, name = name, count = lots * stack } end
      end
    end
  end
  return bought
end

-- /rlite restock [item link or id] [amount] | list | clear | remove [item]
function RL.RestockCommand(arg)
  if not RouteLiteDB then return end
  arg = arg or ""
  local list = List()
  local lower = arg:lower()
  if lower == "" or lower == "list" then
    local n = 0
    for id, amount in pairs(list) do
      n = n + 1
      RL.Print(("Restock: %s, keep %d (you have %d)."):format((GetItemInfo and GetItemInfo(id)) or ("item " .. id), amount, Have(id)))
    end
    if n == 0 then RL.Print("Your restock list is empty. Add an item: /rlite restock [shift-click the item] 200") end
    return
  end
  if lower == "clear" then RouteLiteDB.restock = {}; RL.Print("Restock list cleared."); return end
  local remove = lower:match("^remove%s+")
  local rest = remove and arg:gsub("^%S+%s+", "") or arg
  local id = (RL.ItemIdFromLink and RL.ItemIdFromLink(rest)) or tonumber(rest:match("^(%d+)"))
  if not id and GetItemInfoInstant then id = GetItemInfoInstant((rest:gsub("%s+%d+$", ""))) end
  if not id then RL.Print("Which item? /rlite restock [shift-click the item] 200"); return end
  if remove then list[id] = nil; RL.Print("Removed from the restock list."); return end
  local amount = tonumber(rest:match("(%d+)%s*$"))
  if amount and rest:match("^%d+%s*$") then amount = nil end      -- "/rlite restock 2512" alone: the id, no amount
  amount = amount or 20
  list[id] = amount
  RL.Print(("Restock: keep %d of %s."):format(amount, (GetItemInfo and GetItemInfo(id)) or ("item " .. id)))
end

-- what happens when a merchant opens; returns the chat line (also printed)
function RL.MerchantOpened()
  if IsShiftKeyDown and IsShiftKeyDown() then return nil end
  local parts = {}
  if RL.HelperOn("sell") then
    local n, value = RL.SellGreys()
    if n > 0 then parts[#parts + 1] = ("sold %d grey item%s for %s"):format(n, n == 1 and "" or "s", Money(value)) end
  end
  if RL.HelperOn("repair") then
    local cost = RL.RepairAll()
    if cost then parts[#parts + 1] = ("repaired for %s"):format(Money(cost)) end
  end
  if RL.HelperOn("restock") then
    for _, b in ipairs(RL.Restock()) do parts[#parts + 1] = ("bought %d %s"):format(b.count, b.name or ("item " .. b.id)) end
  end
  if #parts == 0 then return nil end
  local line = "Merchant: " .. table.concat(parts, ", ") .. ". (Hold Shift to skip.)"
  RL.Print(line)
  return line
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("MERCHANT_SHOW")
ev:SetScript("OnEvent", function()
  if C_Timer and C_Timer.After then C_Timer.After(0.2, function() pcall(RL.MerchantOpened) end) else pcall(RL.MerchantOpened) end
end)
