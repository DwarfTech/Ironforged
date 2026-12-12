-- Ironforged: Onyxia neck check. A raid leader (or assistant, or officer) calls /hold neck; every
-- raider with the addon looks for the Drakefire Amulet (worn or in their bags; the bank doesn't
-- count for the door) and answers the caller privately. The caller gets a window listing the
-- whole raid: has it, in the bank, missing, no answer (no addon or an old version) or offline.
local ADDON, ns = ...

local Neck = {}
ns.Neck = Neck

local UI = ns.UI
local AMULET = 16309          -- Drakefire Amulet
local NECK_SLOT = 2
local ANSWER_WAIT = 8         -- seconds before a silent raider counts as "no addon"
local COOLDOWN = 10           -- seconds between checks from one caller

local STATUS = {
  worn = { text = "Wearing it", color = "|cff7fff5f", ok = true },
  bag = { text = "In bags", color = "|cff7fff5f", ok = true },
  bank = { text = "In the bank!", color = "|cffffa040" },
  none = { text = "Missing", color = "|cffff5050" },
  wait = { text = "Waiting\226\128\166", color = "|cff9d9d9d" },
  noaddon = { text = "No answer", color = "|cff9d9d9d" },
  offline = { text = "Offline", color = "|cff6f6f6f" },
}
Neck.STATUS = STATUS

local function shortFirst(name)
  return (ns.Name(name):match("^(%S+)")) or ns.Name(name)
end

local function numSlots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
  if GetContainerNumSlots then return GetContainerNumSlots(bag) or 0 end
  return 0
end

local function slotID(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local info = C_Container.GetContainerItemInfo(bag, slot)
    return info and info.itemID
  end
  if GetContainerItemInfo then return (select(10, GetContainerItemInfo(bag, slot))) end
end

local function itemCount(id, bank)
  local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not fn then return 0 end
  local ok, n = pcall(fn, id, bank and true or false)
  return (ok and type(n) == "number") and n or 0
end

-- Where my amulet is: "worn", "bag", "bank" or "none".
function Neck.MyAmulet()
  if GetInventoryItemID and GetInventoryItemID("player", NECK_SLOT) == AMULET then return "worn" end
  local inBags = 0
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, numSlots(bag) do
      if slotID(bag, slot) == AMULET then inBags = inBags + 1 end
    end
  end
  if inBags > 0 then return "bag" end
  -- the game only knows the bank once you've opened it this session; better than nothing
  if itemCount(AMULET, true) > 0 then return "bank" end
  return "none"
end

----------------------------------------------------------------------
-- The group: names, online, leader/assistant
----------------------------------------------------------------------
local function groupChannel()
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end

-- Everyone in my raid or party: list of { name, online, rank } (rank 2 leader, 1 assistant).
function Neck.Members()
  local list = {}
  if IsInRaid and IsInRaid() and GetRaidRosterInfo then
    for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do
      local name, rank, _, _, _, _, _, online = GetRaidRosterInfo(i)
      local full = ns.UnitDisplayName and ns.UnitDisplayName("raid" .. i) or nil
      if type(full) ~= "string" or full == "" then full = name end
      if type(full) == "string" and full ~= "" then
        list[#list + 1] = { name = ns.Name(full), online = online ~= false and online ~= nil, rank = rank or 0 }
      end
    end
  else
    list[#list + 1] = { name = ns.PlayerName(), online = true, rank = (UnitIsGroupLeader and UnitIsGroupLeader("player")) and 2 or 0 }
    for i = 1, 4 do
      local u = "party" .. i
      if UnitExists and UnitExists(u) then
        local full = ns.UnitDisplayName and ns.UnitDisplayName(u) or (UnitName and UnitName(u))
        if full then
          list[#list + 1] = { name = ns.Name(full), online = not UnitIsConnected or UnitIsConnected(u) and true or false,
            rank = (UnitIsGroupLeader and UnitIsGroupLeader(u)) and 2 or 0 }
        end
      end
    end
  end
  return list
end

local function rankOf(name)
  local key = ns.NameKey(name)
  local first = key:match("^(%S+)")
  for _, m in ipairs(Neck.Members()) do
    local k = ns.NameKey(m.name)
    if k == key or (first and k:match("^(%S+)") == first and not k:find(" ", 1, true)) then return m.rank, true end
  end
  return 0, false
end

-- Raid leader or assistant, or an officer anywhere in the group. In a 5-man party anyone may check.
function Neck.CanCall(name)
  if not groupChannel() then return false end
  local rank, inGroup = rankOf(name)
  if not inGroup then return false end
  if groupChannel() == "PARTY" then return true end
  return rank >= 1 or ns.IsOfficer(name)
end

----------------------------------------------------------------------
-- Calling and answering
----------------------------------------------------------------------
local current      -- { id, started, answers = { [name] = status } }
local lastCall = 0
local frame

local refresh

function Neck.Call()
  local channel = groupChannel()
  if not channel then ns.Print("Join a raid first, then call the neck check."); return end
  local me = ns.PlayerName()
  if not Neck.CanCall(me) then ns.Print("Only the raid leader, an assistant or an officer can call the neck check."); return end
  local t = GetTime()
  if t - lastCall < COOLDOWN then ns.Print("Give the last neck check a moment to come back."); return end
  lastCall = t
  local id = string.format("%x", ns.Hash(me .. ns.Now()) % 0xFFFFFF)
  current = { id = id, started = t, answers = { [me] = Neck.MyAmulet() } }
  ns.Comm.Send({ op = "NQ", id = id }, channel, nil, true)
  Neck.Show()
  if C_Timer then C_Timer.After(ANSWER_WAIT + 0.5, function() if current and current.id == id and refresh then refresh() end end) end
end

local function warnMe(caller, status)
  if status == "worn" or status == "bag" then
    ns.Print("|cffd4a017Neck check|r from " .. shortFirst(caller) .. ": you have your Drakefire Amulet. Onyxia awaits.")
    return
  end
  local msg = status == "bank" and "Your Drakefire Amulet is in your BANK. Put it in your bags before Onyxia!"
    or "You don't have the Drakefire Amulet! You can't enter Onyxia's Lair without it."
  ns.Print("|cffff5050Neck check|r from " .. shortFirst(caller) .. ": " .. msg)
  if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, msg, ChatTypeInfo.RAID_WARNING)
  end
  if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
end

function Neck.OnRequest(caller, id)
  if caller == ns.PlayerName() then return end
  if not Neck.CanCall(caller) then return end
  local status = Neck.MyAmulet()
  ns.Comm.Send({ op = "NA", id = id, s = status }, "WHISPER", caller, true)
  warnMe(caller, status)
end

function Neck.OnAnswer(sender, id, status)
  if not current or current.id ~= id or not STATUS[status] then return end
  current.answers[sender] = status
  if refresh then refresh() end
end

----------------------------------------------------------------------
-- The caller's window
----------------------------------------------------------------------
-- Every raider and what we know: list of { name, status }, worst first.
function Neck.Results()
  if not current then return {} end
  local waited = GetTime() - current.started >= ANSWER_WAIT
  local rows = {}
  for _, m in ipairs(Neck.Members()) do
    local s = current.answers[m.name]
    if not s then
      if not m.online then s = "offline" else s = waited and "noaddon" or "wait" end
    end
    rows[#rows + 1] = { name = m.name, status = s }
  end
  local order = { none = 1, bank = 2, noaddon = 3, wait = 4, offline = 5, bag = 6, worn = 7 }
  table.sort(rows, function(a, b)
    if order[a.status] ~= order[b.status] then return order[a.status] < order[b.status] end
    return a.name < b.name
  end)
  return rows
end

local function sayRaid(text)
  local channel = groupChannel()
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not channel or not send or not pcall(send, text, channel) then ns.Print(text) end
end

-- One line for raid chat: who's missing, who has it in the bank, who didn't answer.
function Neck.Summary()
  local miss, bank, silent, ok = {}, {}, {}, 0
  for _, r in ipairs(Neck.Results()) do
    if r.status == "none" then miss[#miss + 1] = shortFirst(r.name)
    elseif r.status == "bank" then bank[#bank + 1] = shortFirst(r.name)
    elseif r.status == "noaddon" or r.status == "wait" then silent[#silent + 1] = shortFirst(r.name)
    elseif STATUS[r.status].ok then ok = ok + 1 end
  end
  local parts = { "Ony neck check: " .. ok .. " ready." }
  if #miss > 0 then parts[#parts + 1] = "MISSING the Drakefire Amulet: " .. table.concat(miss, ", ") .. "." end
  if #bank > 0 then parts[#parts + 1] = "In the bank, grab it: " .. table.concat(bank, ", ") .. "." end
  if #silent > 0 then parts[#parts + 1] = "No answer (no addon or an old version), check your own bags: " .. table.concat(silent, ", ") .. "." end
  if #miss == 0 and #bank == 0 and #silent == 0 then parts[#parts + 1] = "Everyone has their amulet!" end
  return table.concat(parts, " ")
end

local ROWS = 40

local function buildFrame()
  if frame then return frame end
  frame = CreateFrame("Frame", "IronforgedNeckFrame", UIParent, "BackdropTemplate")
  frame:SetSize(440, 470)
  frame:SetPoint("CENTER", 0, 40)
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:SetClampedToScreen(true)
  UI.Backdrop(frame)

  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetSize(36, 36)
  icon:SetPoint("TOPLEFT", 16, -14)
  local tex = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(AMULET)) or (GetItemIcon and GetItemIcon(AMULET))
  icon:SetTexture(tex or "Interface\\Icons\\INV_Jewelry_Talisman_11")

  frame.title = UI.Label(frame, "Onyxia neck check", "GameFontNormalLarge")
  UI.TitleFont(frame.title, 20)
  frame.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
  frame.sub = UI.Label(frame, "", "GameFontHighlightSmall")
  frame.sub:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -3)
  frame.sub:SetWidth(330)

  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)

  frame.rows = {}
  for i = 1, ROWS do
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    local fs = UI.Label(frame, "", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", 18 + col * 205, -64 - row * 17)
    fs:SetWidth(200)
    fs:SetJustifyH("LEFT")
    frame.rows[i] = fs
  end

  frame.again = UI.Button(frame, "Check again", 130, 26, function() lastCall = 0; Neck.Call() end)
  frame.again:SetPoint("BOTTOMLEFT", 16, 14)
  frame.post = UI.Button(frame, "Post to raid chat", 150, 26, function() sayRaid(Neck.Summary()) end)
  frame.post:SetPoint("BOTTOMRIGHT", -16, 14)

  frame:Hide()
  return frame
end

refresh = function()
  if not frame or not frame:IsShown() then return end
  local rows = Neck.Results()
  local counts = {}
  for _, r in ipairs(rows) do counts[r.status] = (counts[r.status] or 0) + 1 end
  local ready = (counts.worn or 0) + (counts.bag or 0)
  frame.sub:SetText(ready .. " of " .. #rows .. " ready" ..
    ((counts.none or 0) > 0 and ("  |cffff5050" .. counts.none .. " missing|r") or "") ..
    ((counts.bank or 0) > 0 and ("  |cffffa040" .. counts.bank .. " in the bank|r") or "") ..
    (((counts.noaddon or 0) + (counts.wait or 0)) > 0 and ("  |cff9d9d9d" .. ((counts.noaddon or 0) + (counts.wait or 0)) .. " no answer|r") or ""))
  for i = 1, ROWS do
    local r = rows[i]
    if r then
      local st = STATUS[r.status]
      frame.rows[i]:SetText(st.color .. (st.ok and "\226\156\147 " or "\226\128\162 ") .. shortFirst(r.name) .. "|r  |cffbbbbbb" .. st.text .. "|r")
    else
      frame.rows[i]:SetText("")
    end
  end
end
Neck.Refresh = function() if refresh then refresh() end end

function Neck.Show()
  buildFrame()
  frame:Show()
  refresh()
end

ns.On("NECK_REQUEST", function(sender, id) Neck.OnRequest(sender, id) end)
ns.On("NECK_ANSWER", function(sender, id, s) Neck.OnAnswer(sender, id, s) end)
ns.RegisterEvent("GROUP_ROSTER_UPDATE", function() if frame and frame:IsShown() then refresh() end end)
