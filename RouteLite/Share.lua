-- Share a map pin with your group.
-- The game has a chat link for map pins: anyone who clicks it gets the pin on their own map, with no addon needed. This
-- module sends that link to your party (or raid, or instance group), or puts it in your chat box when you are alone so you
-- can pick the channel yourself (guild, a friend's whisper...). Friends who also run RouteLite get their arrow pointed at it.
--   * the Share button on the arrow, or  /rlite share [party|raid|instance|guild|say|yell]  shares the pin you have now
--   * Shift-click a place or a trainer in the lists shares THAT spot, without setting the pin on your own map
local _, RL = ...

local CHANNELS = { party = "PARTY", raid = "RAID", instance = "INSTANCE_CHAT", guild = "GUILD", say = "SAY", yell = "YELL" }

-- The group channel to use: raid, instance group (dungeon finder / battleground) or party; nil when you are alone
local function GroupChannel()
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  if IsInGroup and IsInGroup() then return "PARTY" end
  return nil
end

-- The map pin you have right now: map, x, y (x and y in percent), or nil
function RL.CurrentPin()
  if C_Map and C_Map.HasUserWaypoint and C_Map.GetUserWaypoint and C_Map.HasUserWaypoint() then
    local ok, p = pcall(C_Map.GetUserWaypoint)
    if ok and type(p) == "table" and p.uiMapID and p.position then
      local x, y
      if p.position.GetXY then x, y = p.position:GetXY() else x, y = p.position.x, p.position.y end
      if x and y then return p.uiMapID, x * 100, y * 100 end
    end
  end
end

function RL.SharePinAvailable() return RL.CurrentPin() ~= nil end

-- The chat link of a spot. For the pin you have now, the game's own link is used when it offers one.
function RL.PinHyperlink(map, x, y, useGameLink)
  if useGameLink and C_Map and C_Map.GetUserWaypointHyperlink then
    local ok, link = pcall(C_Map.GetUserWaypointHyperlink)
    if ok and type(link) == "string" and link ~= "" then return link end
  end
  -- x and y travel as ten-thousandths of the map
  local fx, fy = math.floor(x * 100 + 0.5), math.floor(y * 100 + 0.5)
  return ("|cffffff00|Hworldmap:%d:%d:%d|h[Map Pin: %s %.1f, %.1f]|h|r"):format(map, fx, fy, RL.MapName and RL.MapName(map) or "map", x, y)
end

-- 0.56.1: chat refuses textures, atlases, colours and links typed into a line ("Invalid escape code"): a step's label
-- ("1. |T..bag..|t Collect: ...") is sent as its plain words; only the pin link itself keeps its codes
function RL.ChatSafeText(s)
  if type(s) ~= "string" then return nil end
  s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "")
  s = s:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  s = s:gsub("|n", " "):gsub("||", "\1"):gsub("|", ""):gsub("\1", "||")
  s = s:gsub("%s+", " "):gsub("^%s+", ""):gsub("[%s:]+$", "")
  return s ~= "" and s or nil
end

-- Sends the message to the group, or into your chat box when that is not possible. Returns the channel used (nil = chat box).
local function Send(msg, forced)
  local channel = forced or GroupChannel()
  if channel and SendChatMessage then
    local ok = pcall(SendChatMessage, msg, channel)
    if ok then return channel end
  end
  if ChatFrame_OpenChat then pcall(ChatFrame_OpenChat, msg, DEFAULT_CHAT_FRAME) end
  return nil
end

local function Report(channel, forced)
  if channel then
    RL.Print(("Map pin shared in %s chat."):format(({ PARTY = "party", RAID = "raid", INSTANCE_CHAT = "instance", GUILD = "guild", SAY = "say", YELL = "yell" })[channel] or channel))
  elseif forced then
    RL.Print("Could not send it there: the link is in your chat box, press Enter to send it yourself.")
  else
    RL.Print("You are not in a group: the link is in your chat box. Pick a channel (guild, whisper...) and press Enter.")
  end
end

-- Shares the pin you have now. channel: nil (your group), or "party", "raid", "instance", "guild", "say", "yell".
function RL.SharePin(channel)
  local map, x, y = RL.CurrentPin()
  if not map then
    RL.Print("No map pin to share. Set a waypoint first (click a place, a trainer, a quest line, or Ctrl-click the map).")
    return false
  end
  local forced = channel and CHANNELS[channel:lower()] or nil
  if channel and not forced then
    RL.Print("Unknown channel. Try: party, raid, instance, guild, say, yell.")
    return false
  end
  local label
  local m = RL.ArrowManual and RL.ArrowManual()
  if m and m.map == map and math.abs(m.x - x) < 0.2 and math.abs(m.y - y) < 0.2 then label = m.l1 end
  label = RL.ChatSafeText(label)
  local msg = (label and (label .. ": ") or "") .. RL.PinHyperlink(map, x, y, true)
  Report(Send(msg, forced), forced)
  return true
end

-- Shares a given spot (a place or a trainer of the lists) without setting the pin on your own map
function RL.ShareSpot(map, x, y, name)
  if not (map and x and y) then return false end
  name = RL.ChatSafeText(name)
  local msg = (name and (name .. ": ") or "") .. RL.PinHyperlink(map, x, y, false)
  Report(Send(msg))
  return true
end

-- /rlite share [channel]
function RL.ShareCommand(arg)
  arg = (arg or ""):match("^%s*(.-)%s*$")
  RL.SharePin(arg ~= "" and arg or nil)
end
