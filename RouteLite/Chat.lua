-- Chat tabs (0.43.6): one click sets up a tidy chat for this character.
--   General    (the main tab, ChatFrame1): say, yell, emotes, party, raid, guild, whispers, system, NPC speech.
--   Whispers   only whispers (yours and theirs), so none get lost in the noise.
--   Guild      guild and officer chat (0.43.7).       Party   party, raid and instance chat (0.43.7).
--   (whispers, guild and party also stay in General)
--   Loot       loot, money, XP, reputation, skill-ups, tradeskills.
--   Trade/LFG  the General, Trade and LookingForGroup channels (taken out of the main tab).
--   Auctions   (0.52.1) only the auction house lines: sold, expired, outbid, won, cancelled. Once the tab exists they
--              leave the other tabs; remove the tab and they come back to General.
-- The Combat Log tab is left as the game made it. Other tabs of yours are left alone: a RouteLite tab is found again
-- by its name, so running it twice changes nothing more. Out of combat only (the game's chat code is not touched in a fight).
-- Settings > Look > Set up chat tabs / Remove RouteLite chat tabs, or /rlite chat [setup|remove].
local _, RL = ...

local MAIN_GROUPS = { "SAY", "YELL", "EMOTE", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "GUILD",
  "OFFICER", "WHISPER", "BN_WHISPER", "SYSTEM", "ERRORS", "IGNORED", "AFK", "DND", "CHANNEL", "MONSTER_SAY", "MONSTER_YELL",
  "MONSTER_EMOTE", "MONSTER_WHISPER", "MONSTER_BOSS_EMOTE", "MONSTER_BOSS_WHISPER", "BG_HORDE", "BG_ALLIANCE", "BG_NEUTRAL",
  "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" }
local LOOT_GROUPS = { "LOOT", "MONEY", "CURRENCY", "COMBAT_XP_GAIN", "COMBAT_HONOR_GAIN", "COMBAT_FACTION_CHANGE", "SKILL",
  "TRADESKILLS", "OPENING" }
local TRADE_CHANNELS = { "General", "Trade", "LookingForGroup" }

RL.CHAT_TABS = {
  { name = "Whispers", groups = { "WHISPER", "BN_WHISPER", "AFK", "DND" }, channels = {} },
  { name = "Guild", groups = { "GUILD", "OFFICER", "GUILD_ACHIEVEMENT" }, channels = {} },          -- 0.43.7
  { name = "Party", groups = { "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT",
                               "INSTANCE_CHAT_LEADER" }, channels = {} },
  { name = "Loot", groups = LOOT_GROUPS, channels = {} },
  { name = "Trade/LFG", groups = {}, channels = TRADE_CHANNELS },
  { name = "Auctions", groups = { "SYSTEM" }, channels = {}, auctions = true },                     -- 0.52.1
}
RL.CHAT_MAIN_GROUPS = MAIN_GROUPS

local function G(name) return rawget(_G, name) end
local function MaxWindows() return tonumber(G("NUM_CHAT_WINDOWS")) or 10 end

-- the game's helper if it has it, else the frame's own method of the same job (newer clients)
local function Call(fname, method, frame, ...)
  local f = G(fname)
  if type(f) == "function" then return pcall(f, frame, ...) end
  local m = frame and frame[method]
  if type(m) == "function" then return pcall(m, frame, ...) end
  return false
end

-- the chat frame whose tab has this name (nil if none)
function RL.ChatFindTab(name)
  local info = G("GetChatWindowInfo")
  for i = 1, MaxWindows() do
    local f = G("ChatFrame" .. i)
    local n, shown, docked
    if type(info) == "function" then
      local ok, a, _, _, _, _, _, s, _, d = pcall(info, i)
      if ok then n, shown, docked = a, s, d end
    end
    if f and n == name and (i == 1 or shown or docked or (f.IsShown and f:IsShown())) then return f, i end
  end
end

local function Used()
  local info, n = G("GetChatWindowInfo"), 0
  for i = 1, MaxWindows() do
    local f = G("ChatFrame" .. i)
    local shown, docked
    if type(info) == "function" then
      local ok, _, _, _, _, _, _, s, _, d = pcall(info, i)
      if ok then shown, docked = s, d end
    end
    if i == 1 or i == 2 or shown or docked then n = n + 1 end
  end
  return n
end
RL.ChatTabsUsed = Used

local function SetGroups(frame, groups, channels)
  Call("ChatFrame_RemoveAllMessageGroups", "RemoveAllMessageGroups", frame)
  if not Call("ChatFrame_RemoveAllChannels", "RemoveAllChannels", frame) then
    for _, c in ipairs(TRADE_CHANNELS) do Call("ChatFrame_RemoveChannel", "RemoveChannel", frame, c) end
  end
  for _, g in ipairs(groups) do Call("ChatFrame_AddMessageGroup", "AddMessageGroup", frame, g) end
  for _, c in ipairs(channels) do Call("ChatFrame_AddChannel", "AddChannel", frame, c) end
end

local function InCombat() return InCombatLockdown ~= nil and InCombatLockdown() == true end

-- Returns made, kept (counts) or nil, why
function RL.ChatSetup()
  if InCombat() then RL.Print("Chat tabs: not during a fight. Try again once it is over."); return nil, "combat" end
  local main = G("ChatFrame1")
  if not main then RL.Print("Chat tabs: the chat is not ready yet."); return nil, "nochat" end
  local missing = 0
  for _, t in ipairs(RL.CHAT_TABS) do if not RL.ChatFindTab(t.name) then missing = missing + 1 end end
  if Used() + missing > MaxWindows() then
    RL.Print(("Chat tabs: %d more tab%s needed but the game allows %d chat windows. Close a tab and try again."):format(
      missing, missing == 1 and "" or "s", MaxWindows()))
    return nil, "full"
  end
  -- the main tab: everything social, without loot and the public channels (your other channels stay)
  for _, g in ipairs(LOOT_GROUPS) do Call("ChatFrame_RemoveMessageGroup", "RemoveMessageGroup", main, g) end
  for _, c in ipairs(TRADE_CHANNELS) do Call("ChatFrame_RemoveChannel", "RemoveChannel", main, c) end
  for _, g in ipairs(MAIN_GROUPS) do Call("ChatFrame_AddMessageGroup", "AddMessageGroup", main, g) end
  local made, kept = 0, 0
  for _, t in ipairs(RL.CHAT_TABS) do
    local f = RL.ChatFindTab(t.name)
    if f then kept = kept + 1
    else
      local open = G("FCF_OpenNewWindow")
      if type(open) == "function" then
        local ok, r = pcall(open, t.name)
        f = (ok and type(r) == "table" and r) or RL.ChatFindTab(t.name)
      end
      if f then made = made + 1 end
    end
    if f then SetGroups(f, t.groups, t.channels) end
  end
  -- 0.56.1: no more selecting the General tab from here: the chat dock then held an addon's value, and later clicks on a
  -- chat tab (Blizzard's own code) were blocked or erred on secret chat values. A /reload clears what the setup touched.
  if RL.ChatFilterSync then RL.ChatFilterSync() end
  RL.Print(("Chat tabs set up: General, Whispers, Guild, Party, Loot, Trade/LFG and Auctions (%d new, %d already there). Combat Log left as it was."):format(made, kept))
  RL.Print("Type /reload once to finish: the tabs stay, and the game's chat code runs clean again.")
  return made, kept
end

-- Closes the RouteLite tabs and gives the main tab back everything they held
function RL.ChatRemove()
  if InCombat() then RL.Print("Chat tabs: not during a fight. Try again once it is over."); return nil, "combat" end
  local main = G("ChatFrame1")
  local n = 0
  for _, t in ipairs(RL.CHAT_TABS) do
    local f = RL.ChatFindTab(t.name)
    if f and f ~= main then
      local close = G("FCF_Close")
      if type(close) == "function" and pcall(close, f) then n = n + 1 end
    end
  end
  if main then
    for _, g in ipairs(LOOT_GROUPS) do Call("ChatFrame_AddMessageGroup", "AddMessageGroup", main, g) end
    for _, c in ipairs(TRADE_CHANNELS) do Call("ChatFrame_AddChannel", "AddChannel", main, c) end
  end
  if RL.ChatFilterSync then RL.ChatFilterSync() end
  RL.Print(("Chat tabs: %d RouteLite tab%s closed; loot and the public channels are back in the main tab."):format(n, n == 1 and "" or "s"))
  if n > 0 then RL.Print("Type /reload once to finish, so the game's chat code runs clean again.") end
  return n
end

function RL.ChatCommand(arg)
  arg = (arg or ""):lower()
  if arg == "remove" then return RL.ChatRemove() end
  if arg == "" or arg == "setup" or arg == "reset" then return RL.ChatSetup() end
  RL.Print("/rlite chat [setup|remove]: sets up the General, Whispers, Guild, Party, Loot, Trade/LFG and Auctions tabs, or removes them.")
end

-- ===== 0.52.1: the Auctions tab =====
-- The game sends "A buyer has been found for your auction of X." as a plain system line, so its chat settings cannot
-- split it out. The Auctions tab takes the system lines (SYSTEM group) and a chat filter keeps only the auction ones
-- there, and takes those out of every other tab while the Auctions tab exists. The patterns come from the game's own
-- strings, so they follow the client's language.
local AUCTION_KEYS = { "ERR_AUCTION_SOLD_S", "ERR_AUCTION_EXPIRED_S", "ERR_AUCTION_OUTBID_S", "ERR_AUCTION_WON_S",
  "ERR_AUCTION_REMOVED_S" }
local AUCTION_EN = { "A buyer has been found for your auction of %s.", "Your auction of %s has expired.",
  "You have been outbid on %s.", "You won an auction for %s", "Your auction of %s has been cancelled by the seller." }
local patterns
local function Patterns()
  if patterns then return patterns end
  patterns = {}
  for i, key in ipairs(AUCTION_KEYS) do
    local s = G(key)
    if type(s) ~= "string" or s == "" then s = AUCTION_EN[i] end
    s = s:gsub("%%%d%$", "%%")                                  -- "%1$s" (some languages) -> "%s"
    s = s:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", ".+"):gsub("%%d", "%%d+")
    patterns[#patterns + 1] = "^" .. s
  end
  return patterns
end
RL.ChatAuctionPatterns = Patterns

function RL.ChatIsAuctionLine(msg)
  if issecretvalue and issecretvalue(msg) then return false end
  if type(msg) ~= "string" then return false end
  for _, p in ipairs(Patterns()) do if msg:find(p) then return true end end
  return false
end

-- true hides the line in that chat frame
function RL.ChatAuctionFilter(frame, _, msg)
  local tab = RL.ChatFindTab("Auctions")
  if not tab then return false end
  local auction = RL.ChatIsAuctionLine(msg)
  if frame == tab then return not auction end
  return auction
end

-- 0.56.1: the filter only sits in the game's chat code while an Auctions tab exists (an addon's filter there runs inside
-- every system line); checked when you log in and after setting up or removing the tabs
local filterOn = false
function RL.ChatFilterSync()
  local want = RL.ChatFindTab("Auctions") ~= nil
  if want == filterOn then return filterOn end
  local fn = G(want and "ChatFrame_AddMessageEventFilter" or "ChatFrame_RemoveMessageEventFilter")
  if type(fn) == "function" and pcall(fn, "CHAT_MSG_SYSTEM", RL.ChatAuctionFilter) then filterOn = want end
  return filterOn
end
function RL.ChatFilterOn() return filterOn end
do
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_ENTERING_WORLD")
  ev:SetScript("OnEvent", function() pcall(RL.ChatFilterSync) end)
end

-- 0.53: Settings asks first
function RL.ChatRemoveAsk()
  RL.Confirm("Close the Whispers, Guild, Party, Loot, Trade/LFG and Auctions tabs?\nTheir messages go back to the main tab.", "Close tabs", function() RL.ChatRemove() end)
end
