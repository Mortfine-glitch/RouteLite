-- Prices from Auctionator. This addon keeps no prices of its own: the auction price of an item is the one Auctionator
-- learned from your scans. Without Auctionator (or before it has a price) an item is worth what a vendor pays.
--   1. Auctionator.API.v1.GetAuctionPriceByItemLink(caller, link)   the current Auctionator, by item link
--   2. Auctionator.API.v1.GetAuctionPriceByItemID(caller, id)       the same, by item ID
--   3. Atr_GetAuctionPrice(name)                                    the old Classic Auctionator fork
-- Every call is protected (pcall): an Auctionator that changed or errors never breaks the window, it just gives no price.
-- When Auctionator saves new prices (Auctionator.API.v1.RegisterForDBUpdate) the looted items are valued again.
local _, GF = ...

local CALLER = "GoldFarmCalc"

local function API()
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if type(api) == "table" then return api end
  return nil
end

-- "api" (current Auctionator), "legacy" (old Classic fork), or nil when Auctionator is not loaded
function GF.Auctionator()
  local api = API()
  if api and (type(api.GetAuctionPriceByItemLink) == "function" or type(api.GetAuctionPriceByItemID) == "function") then
    return "api"
  end
  if type(Atr_GetAuctionPrice) == "function" then return "legacy" end
  return nil
end

local function Good(ok, v) return ok and type(v) == "number" and v > 0 end

-- the auction price in copper (each), or nil
function GF.AuctionPrice(link, id, name)
  local api = API()
  if api then
    if type(link) == "string" and link:find("item:") and type(api.GetAuctionPriceByItemLink) == "function" then
      local ok, v = pcall(api.GetAuctionPriceByItemLink, CALLER, link)
      if Good(ok, v) then return math.floor(v) end
    end
    if id and type(api.GetAuctionPriceByItemID) == "function" then
      local ok, v = pcall(api.GetAuctionPriceByItemID, CALLER, id)
      if Good(ok, v) then return math.floor(v) end
    end
  end
  if name and type(Atr_GetAuctionPrice) == "function" then
    local ok, v = pcall(Atr_GetAuctionPrice, name)
    if Good(ok, v) then return math.floor(v) end
  end
  return nil
end

-- how many days ago Auctionator last saw this item (nil when it cannot say)
function GF.AuctionAge(link, id)
  local api = API()
  if not api then return nil end
  if type(link) == "string" and type(api.GetAuctionAgeByItemLink) == "function" then
    local ok, v = pcall(api.GetAuctionAgeByItemLink, CALLER, link)
    if ok and type(v) == "number" then return v end
  end
  if id and type(api.GetAuctionAgeByItemID) == "function" then
    local ok, v = pcall(api.GetAuctionAgeByItemID, CALLER, id)
    if ok and type(v) == "number" then return v end
  end
  return nil
end

-- Auctionator tells us when its prices change (after a scan): the farm values its loot again
local registered = false
function GF.AuctionatorHook()
  if registered then return true end
  local api = API()
  if not (api and type(api.RegisterForDBUpdate) == "function") then return false end
  local ok = pcall(api.RegisterForDBUpdate, CALLER, function()
    if GF.FarmRevalue then GF.FarmRevalue() end
    if GF.FarmRefresh then GF.FarmRefresh() end
    if GF.RouteCacheClear then GF.RouteCacheClear() end   -- routes' gold an hour use the new prices
    if GF.ProfCacheClear then GF.ProfCacheClear() end     -- the profession paths too
  end)
  registered = ok and true or false
  return registered
end
