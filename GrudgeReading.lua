-- Grudge reading: the Thane pastes a prepared reading (lines of /y or /s), then reads it aloud one click at a time.
-- Kept only on this computer (IronforgedDB.grudgeReading); nothing here is shared with the guild.
local ADDON, ns = ...
local UI = ns.UI
local Reading = {}
ns.GrudgeReading = Reading

local CHANNELS = {
  y = "YELL", yell = "YELL", sh = "YELL", shout = "YELL",
  s = "SAY", say = "SAY",
  e = "EMOTE", em = "EMOTE", me = "EMOTE", emote = "EMOTE",
  g = "GUILD", gu = "GUILD", guild = "GUILD",
  ra = "RAID", raid = "RAID", rw = "RAID_WARNING",
  p = "PARTY", party = "PARTY",
}
local LABEL = { YELL = "Yell", SAY = "Say", EMOTE = "Emote", GUILD = "Guild", RAID = "Raid", RAID_WARNING = "Raid warning", PARTY = "Party" }

local frame

function Reading.CanUse()
  local info = ns.roster[ns.PlayerName()]
  return info ~= nil and info.rankIndex == 0
end

local function store()
  ns.db.grudgeReading = ns.db.grudgeReading or { lines = {}, pos = 1 }
  return ns.db.grudgeReading
end

-- Turn pasted text into lines to read. "# heading" lines name what follows; "/y text", "/s text" and so on pick
-- the channel; a line with no slash command is yelled. Anything over 255 characters is cut at a word.
function Reading.Parse(text)
  local lines, head = {}, nil
  for raw in ((text or "") .. "\n"):gmatch("(.-)\r?\n") do
    local l = ns.Trim(raw)
    if l:sub(1, 1) == "#" then
      head = ns.Trim(l:sub(2))
    elseif l ~= "" then
      local chan, body = "YELL", l
      local cmd, rest = l:match("^/(%a+)%s+(.+)$")
      if cmd and CHANNELS[cmd:lower()] then chan, body = CHANNELS[cmd:lower()], ns.Trim(rest) end
      while #body > 255 do
        local cut = body:sub(1, 255):match("^(.*%S)%s") or body:sub(1, 255)
        lines[#lines + 1] = { chan = chan, text = cut, head = head }
        body = ns.Trim(body:sub(#cut + 1))
      end
      if body ~= "" then lines[#lines + 1] = { chan = chan, text = body, head = head } end
    end
  end
  return lines
end

function Reading.Import(text)
  local lines = Reading.Parse(text)
  local st = store()
  st.lines, st.pos = lines, 1
  return #lines
end

local function refresh()
  if not frame or not frame:IsShown() then return end
  local st = store()
  local n, pos = #st.lines, st.pos
  local cur, nxt = st.lines[pos], st.lines[pos + 1]
  if n == 0 then
    frame.sub:SetText("No reading loaded. Click Import and paste your reading.")
    frame.line:SetText("")
    frame.nextLine:SetText("")
  elseif not cur then
    frame.sub:SetText("|cff60ff60The reading is done.|r " .. n .. " lines read.")
    frame.line:SetText("")
    frame.nextLine:SetText("")
  else
    frame.sub:SetText("Line " .. pos .. " of " .. n .. ((cur.head and cur.head ~= "") and ("   |cffd4a017" .. cur.head .. "|r") or ""))
    frame.line:SetText(cur.text)
    frame.nextLine:SetText(nxt and ("|cff888888Next: " .. nxt.text .. "|r") or "|cff888888That's the last line.|r")
  end
  frame.bar:SetWidth(math.max(1, (frame:GetWidth() - 32) * (n > 0 and math.min(pos - 1, n) / n or 0)))
  frame.read:SetText(cur and (LABEL[cur.chan] or "Send") .. " it" or "Read")
  frame.read:SetEnabled(cur ~= nil)
  frame.back:SetEnabled(pos > 1)
  frame.skip:SetEnabled(cur ~= nil)
end
Reading.Refresh = function() refresh() end

-- Must run from a click: WoW only lets addons yell or say when you press something.
function Reading.ReadNext()
  local st = store()
  local cur = st.lines[st.pos]
  if not cur then return false end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not send or not pcall(send, cur.text, cur.chan) then
    ns.Print("Couldn't send that line.")
    return false
  end
  st.pos = st.pos + 1
  refresh()
  return true
end

function Reading.Move(by)
  local st = store()
  st.pos = math.max(1, math.min(#st.lines + 1, st.pos + by))
  refresh()
end

local function openImport()
  UI.OpenForm({
    title = "Import a grudge reading",
    width = 620,
    fields = {
      { type = "info", font = "GameFontHighlightSmall",
        value = "Paste the whole reading below (|cffd4a017Ctrl+V|r). Lines starting with /y are yelled, /s said, /e emoted; lines starting with # are headings and aren't sent. Importing replaces the reading you have now." },
      { key = "text", label = "", type = "multiline", value = "", height = 260, maxLen = 0 },
    },
    saveText = "Import",
    onSave = function(v)
      local count = Reading.Import(v.text)
      if count == 0 then ns.Print("Nothing to read in that text."); return false end
      ns.Print("Grudge reading loaded: " .. count .. " lines.")
      if C_Timer then C_Timer.After(0, Reading.Show) else Reading.Show() end
    end,
  })
end
Reading.OpenImport = openImport

local function buildFrame()
  if frame then return frame end
  frame = CreateFrame("Frame", "IronforgedGrudgeReading", UIParent, "BackdropTemplate")
  frame:SetSize(460, 250)
  frame:SetPoint("CENTER", 0, 120)
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:SetClampedToScreen(true)
  UI.Backdrop(frame)

  frame.title = UI.Label(frame, "Grudge reading", "GameFontNormalLarge")
  UI.TitleFont(frame.title, 20)
  frame.title:SetPoint("TOPLEFT", 16, -14)
  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)

  frame.sub = UI.Label(frame, "", "GameFontHighlightSmall")
  frame.sub:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -4)
  frame.sub:SetWidth(420)
  frame.sub:SetJustifyH("LEFT")

  local track = frame:CreateTexture(nil, "ARTWORK")
  track:SetColorTexture(0.25, 0.2, 0.15, 0.8)
  track:SetPoint("TOPLEFT", 16, -58)
  track:SetPoint("TOPRIGHT", -16, -58)
  track:SetHeight(4)
  frame.bar = frame:CreateTexture(nil, "OVERLAY")
  frame.bar:SetColorTexture(0.75, 0.15, 0.1, 1)
  frame.bar:SetPoint("TOPLEFT", track, "TOPLEFT")
  frame.bar:SetHeight(4)

  frame.line = UI.Label(frame, "", "GameFontHighlight")
  frame.line:SetPoint("TOPLEFT", 16, -72)
  frame.line:SetWidth(428)
  frame.line:SetJustifyH("LEFT")
  frame.line:SetJustifyV("TOP")
  frame.nextLine = UI.Label(frame, "", "GameFontDisableSmall")
  frame.nextLine:SetPoint("BOTTOMLEFT", 16, 50)
  frame.nextLine:SetWidth(428)
  frame.nextLine:SetJustifyH("LEFT")
  frame.nextLine:SetMaxLines(2)

  frame.read = UI.Button(frame, "Yell it", 150, 28, function() Reading.ReadNext() end)
  frame.read:SetPoint("BOTTOMLEFT", 16, 14)
  frame.back = UI.Button(frame, "Back", 60, 28, function() Reading.Move(-1) end)
  frame.back:SetPoint("LEFT", frame.read, "RIGHT", 6, 0)
  frame.skip = UI.Button(frame, "Skip", 60, 28, function() Reading.Move(1) end)
  frame.skip:SetPoint("LEFT", frame.back, "RIGHT", 4, 0)
  frame.import = UI.Button(frame, "Import", 70, 28, function() openImport() end)
  frame.import:SetPoint("BOTTOMRIGHT", -16, 14)
  frame.restart = UI.Button(frame, "Restart", 70, 28, function()
    UI.Confirm("Start the reading again from the first line?", function() store().pos = 1; refresh() end)
  end)
  frame.restart:SetPoint("RIGHT", frame.import, "LEFT", -4, 0)

  frame:SetScript("OnShow", refresh)
  frame:Hide()
  return frame
end

function Reading.Show()
  if not Reading.CanUse() then ns.Print("Only the Thane can lead a grudge reading."); return end
  buildFrame()
  frame:Show()
  refresh()
  if #store().lines == 0 then openImport() end
end

function Reading.Toggle()
  if frame and frame:IsShown() then frame:Hide() else Reading.Show() end
end
