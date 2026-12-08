-- Ironforged: Roster tab.
local ADDON, ns = ...
local UI = ns.UI
local Data = ns.Data

local state = { search = "" }

-- The two tick boxes are kept in the saved settings, so they survive /reload.
local problemsBox
local scanButton
-- The scan button is greyed out while a scan is running.
ns.On("SCAN_STATE", function()
  if not scanButton then return end
  local busy = ns.Gear.IsScanning()
  scanButton:SetEnabled(not busy)
  scanButton:SetText(busy and "Scanning..." or "Scan races")
end)
local function filterOn(key) return ns.settings and ns.settings[key] == true end
function UI.SetRosterProblems(on)
  if ns.settings then ns.settings.rosterProblemsOnly = on and true or false end
  if problemsBox then problemsBox:SetChecked(filterOn("rosterProblemsOnly")) end
end

function UI.EditMember(name)
  local m = Data.Member(name)
  UI.OpenForm({
    title = "Hold record: " .. ns.Name(name),
    fields = {
      { key = "main", label = "Alt of", type = "choice", value = m.main or false, options = UI.RosterOptions(true) },
      { key = "joined", label = "Joined (YYYY-MM-DD)", type = "text", value = m.joined, maxLen = 10 },
      { key = "note", label = "Hold record (guild can see)", type = "multiline", value = m.note, maxLen = 400, height = 70 },
    },
    onSave = function(v)
      Data.Put("members", name, {
        title = m.title, -- titles are awarded separately now; keep any old one
        main = (v.main and v.main ~= name) and v.main or nil,
        joined = ns.Clean(v.joined, 10),
        note = ns.Clean(v.note, 400),
      })
    end,
  })
end

-- Blizzard only lets promotions and removals run from something the player typed or clicked in
-- Blizzard's own UI. Anything an addon puts in the chat box or opens for you is "tainted" and
-- gets blocked. So the addon only hands you the command to copy: you paste it and press Enter.
function UI.CopyCommand(command, what)
  UI.OpenForm({
    title = what,
    width = 500,
    fields = {
      { type = "info", value = "Press |cffd4a017Ctrl+C|r to copy and |cffd4a017Enter|r to close this box. Then press |cffd4a017Enter|r to open chat, |cffd4a017Ctrl+V|r to paste, and |cffd4a017Enter|r to run it." },
      { key = "cmd", label = "Command", type = "text", value = command, maxLen = 80, select = true },
      { type = "info", font = "GameFontDisableSmall",
        value = "Or open the guild window yourself (the guild key, J by default), right-click the name, and choose from the menu." },
    },
  })
end

function UI.ManageInGuildWindow(name)
  local short = ns.Name(name)
  local info = ns.roster[name] or {}
  UI.OpenForm({
    title = "Manage " .. short,
    width = 520,
    fields = { { type = "info", value = "|cffd4a017" .. short .. "|r  (" .. (info.rankName or "?") .. ", level " .. tostring(info.level or "?") .. ")" ..
      "\n\nBlizzard only lets you promote, demote or remove someone with a command you type yourself, or from its own guild window. Pick one and the addon gives you the command to copy." } },
    buttons = {
      { text = "Remove", onClick = function() UI.CopyCommand("/gremove " .. ns.Name(name), "Remove " .. short) end },
      { text = "Demote", onClick = function() UI.CopyCommand("/gdemote " .. ns.Name(name), "Demote " .. short) end },
      { text = "Promote", onClick = function() UI.CopyCommand("/gpromote " .. ns.Name(name), "Promote " .. short) end },
    },
  })
end

-- opts.noManage: leave out Edit record and Manage (used where they don't belong, like the War Hall).
function UI.ShowMember(name, opts)
  opts = opts or {}
  UI.shownMember = { name = name, opts = opts }
  local info = ns.roster[name] or {}
  local m = Data.Member(name)
  local report = Data.SelfReport(name)
  local lines = {}
  local function add(label, value)
    if value and value ~= "" then lines[#lines + 1] = "|cffd4a017" .. label .. ":|r " .. value end
  end

  add("Rank", info.rankName and ns.CharInfo.RankText(name, info.rankName))
  add("Note", ns.CharInfo.Note(name) and ("\"" .. ns.CharInfo.Note(name) .. "\""))
  add("Region", ns.CharInfo.RegionName(name))
  add("PvP rank", ns.Blood.PvPRankName(ns.Blood.PvPRankOf(name)))
  add("Level", info.level and (info.level .. " " .. (info.className or "")) or nil)
  add("Race", ns.Gear.RaceStatus(name) .. (report and report.race and (" |cff999999(" .. report.race .. ")|r") or ""))
  local inviters = ns.Gear.InvitersOf(name)
  if #inviters > 0 then
    local short = {}
    for _, n in ipairs(inviters) do short[#short + 1] = ns.Name(n) end
    add("Invited by", table.concat(short, ", "))
  end
  local shame = ns.Gear.NonDwarfInvites(name)
  if #shame > 0 then add("|cffff4040Invited non-dwarves|r", "|cffff4040" .. table.concat(shame, ", ") .. "|r") end
  add("Where", info.online and info.zone or ns.LastSeenText(info))
  local clanId = Data.ClanOf(name)
  if clanId then
    add("Clan", Data.ClanName(clanId) .. (Data.IsClanLeader(name, clanId) and " |cff999999(Clan Leader)|r" or ""))
  end
  local tl = {}
  for _, t in ipairs(ns.Titles.Of(name)) do
    tl[#tl + 1] = "|cffffd040" .. t.title .. "|r" .. ((t.reason and t.reason ~= "") and (" |cff999999(" .. t.reason .. ")|r") or "")
  end
  add("Titles", table.concat(tl, ", "))
  local cl = {}
  for _, ch in ipairs(ns.Challenges.Of(name)) do
    cl[#cl + 1] = ch.data.name .. " |cff999999(from level " .. tostring(ch.data.startLevel or "?") .. ")|r " .. (ns.Challenges.STATUS[ch.data.status] or "") 
  end
  add("Challenges", table.concat(cl, ", "))
  if m.main then add("Alt of", ns.Name(m.main)) end
  local alts = {}
  for other, om in Data.Each("members") do
    if om.main == name then alts[#alts + 1] = ns.Name(other) end
  end
  table.sort(alts)
  add("Alts", table.concat(alts, ", "))
  add("Joined", m.joined)
  local attended, total = Data.AttendanceCount(name)
  if total > 0 then add("Attendance", attended .. " of " .. total .. " events") end
  local hk, elves, avenged = ns.Blood.Tally(name)
  if hk then add("War Hall", hk .. " Horde slain, " .. elves .. " elves slain, " .. avenged .. " grudges avenged") end
  for _, t in ipairs(Data.AssignedTrials(name)) do
    add("Trial", t.title .. " (" .. ns.RankName(t.rank) .. ") - " .. t.done .. "/" .. t.total ..
      (t.done == t.total and t.total > 0 and " |cff40ff40(complete)|r" or ""))
  end
  if Data.Get("requests", name) then add("Promotion", "|cffffd040requested|r") end


  add("Public note", info.publicNote)
  if info.officerNote and info.officerNote ~= "" then add("Officer note", info.officerNote) end
  add("Hold record", m.note)

  local buttons = {}
  if ns.IAmOfficer() and not opts.noManage then
    buttons[#buttons + 1] = { text = "Edit record", onClick = function() UI.EditMember(name) end }
    if name ~= ns.PlayerName() then
      buttons[#buttons + 1] = { text = "Manage", onClick = function() UI.ManageInGuildWindow(name) end }
    end
  end
  UI.OpenForm({
    title = ns.ColorName(name),
    width = 500,
    fields = { { type = "info", value = table.concat(lines, "\n") } },
    buttons = buttons,
  })
end

-- Invite a guildmate to my party; if the game refuses, offer the /invite command to copy.
local function inviteToParty(name)
  local info = ns.roster[name]
  if info and not info.online then
    ns.Print(ns.Name(name) .. " is not online.")
    return
  end
  local fn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if fn and pcall(fn, ns.Name(name)) then
    ns.Print("Invited " .. ns.Name(name) .. ".")
  elseif UI.CopyCommand then
    UI.CopyCommand("/invite " .. ns.Name(name), "Invite " .. ns.Name(name))
  end
end

-- Right-click menu on a roster row.
local function rowMenu(row, name)
  if MenuUtil and MenuUtil.CreateContextMenu then
    MenuUtil.CreateContextMenu(row, function(_, root)
      if root.CreateTitle then root:CreateTitle(ns.Name(name)) end
      root:CreateButton("Invite to party", function() inviteToParty(name) end)
    end)
  else
    inviteToParty(name) -- no menu API in this client: the one option runs directly
  end
end

local searchBox
-- Open the Roster on one region's guildmates (from the Standing tab).
function UI.ShowRegionInRoster(key)
  local r = ns.CharInfo.RegionInfo(key)
  if not r then return end
  ns.ToggleMain("roster")
  if searchBox then searchBox:SetText(r.search[1]) end
  state.search = r.search[1]
  UI.ScheduleRefresh()
end

local function build(f, w, h)
  local search = UI.EditBox(f, 130, 40)
  search:SetPoint("TOPLEFT", 6, -2)
  f.search = search
  searchBox = search
  local hint = UI.Label(search, "Search names, clans", "GameFontDisableSmall")
  hint:SetPoint("LEFT", 4, 0)
  search:SetScript("OnTextChanged", function(self)
    state.search = self:GetText():lower()
    hint:SetShown(self:GetText() == "")
    UI.ScheduleRefresh()
  end)

  local online = UI.Check(f, "Online only", function(self)
    ns.settings.rosterOnlineOnly = self:GetChecked() and true or false
    UI.ScheduleRefresh()
  end)
  online:SetPoint("LEFT", search, "RIGHT", 10, 0)
  online:SetChecked(filterOn("rosterOnlineOnly"))
  local problems = UI.Check(f, "Rule problems", function(self)
    ns.settings.rosterProblemsOnly = self:GetChecked() and true or false
    UI.ScheduleRefresh()
  end)
  problems:SetPoint("LEFT", online.label, "RIGHT", 10, 0)
  problems:SetChecked(filterOn("rosterProblemsOnly"))
  problemsBox = problems
  -- how many are online, just after the filters
  f.count = UI.Label(f, "", "GameFontHighlightSmall")
  f.count:SetPoint("LEFT", problems.label, "RIGHT", 10, 0)

  f.scan = UI.Button(f, "Scan races", 80, 22, function() ns.Gear.ScanGuild() end)
  scanButton = f.scan
  f.scan:SetPoint("TOPRIGHT", -2, -2)
  -- Veterans and above: post the guild's recruitment message
  f.recruit = UI.Button(f, "Recruit", 62, 22, function() UI.OpenRecruit() end)
  f.recruit:SetPoint("RIGHT", f.scan, "LEFT", -4, 0)
  -- everyone in the guild by class, race and level
  f.export = UI.Button(f, "Export", 56, 22, function() UI.ExportRoster() end)
  f.export:SetPoint("RIGHT", f.recruit, "LEFT", -4, 0)

  f.list = UI.List(f, w, h - 30, {
    { title = "Name", width = 136 }, { title = "Rank", width = 78 }, { title = "Lvl", width = 26 },
    { title = "PvP", width = 84 },
    { title = "Clan", width = 84 }, { title = "Title", width = 70 }, { title = "Challenge", width = 88 },
    { title = "Race", width = 44 }, { title = "Seen", width = 62 },
  }, function(name, row, button)
    if button == "RightButton" then rowMenu(row, name) else UI.ShowMember(name) end
  end)
  f.list:SetPoint("TOPLEFT", 0, -28)
  f.list:SetPoint("BOTTOMRIGHT", 0, 2)
end

-- The recruitment message window: change the words if you like, then send it to your zone's General chat.
function UI.OpenRecruit()
  local R = ns.Recruit
  if not R.CanSend() then ns.Print("Veterans and above can send the recruitment message."); return end
  local officer = ns.IAmOfficer()
  UI.OpenForm({
    title = "Send the recruitment message",
    width = 520,
    fields = {
      { key = "text", label = "Message", type = "multiline", value = R.Message(), height = 90, maxLen = 255 },
      { type = "info", font = "GameFontHighlightSmall", value = "Goes to the General chat of the zone you're in. " ..
        (officer and "Changes to the message are saved for everyone who recruits. " or "Changes are for this post only; officers set the saved message. ") ..
        "Up to 255 letters. One post a minute." },
    },
    saveText = "Send to General",
    onSave = function(v)
      local text = ns.Trim((v.text or ""):gsub("[\r\n]+", " "))
      if text == "" then text = R.DefaultMessage() end
      local ok, why = R.Send(text, "General")
      if not ok then ns.Print(why); return false end
      if officer then R.SaveMessage(text) end
      ns.Print("Recruitment message sent to General.")
    end,
  })
end

-- Roster cell: the member's challenges under way (completed ones in green).
local function challengeCell(name)
  local list = ns.Challenges.Showing(name)
  if #list == 0 then return "" end
  local first = list[1].data
  local text = (first.status == "completed" and "|cff40ff40" or "|cffffd040") .. first.name .. "|r"
  if #list > 1 then text = text .. " |cff999999+" .. (#list - 1) .. "|r" end
  return text
end

-- "R7 Knight-Lieutenant" (shortened to fit); blank until the member's addon has shared it
local SHORT = { ["Master Sergeant"] = "Master Sgt", ["Sergeant Major"] = "Sgt Major",
  ["Knight-Lieutenant"] = "Knight-Lt", ["Knight-Captain"] = "Knight-Capt", ["Knight-Champion"] = "Knight-Champ",
  ["Lieutenant Commander"] = "Lt Commander", ["Field Marshal"] = "Field Marshal", ["Grand Marshal"] = "Grand Marshal" }
local function pvpCell(name)
  local r = ns.Blood.PvPRankOf(name)
  if r == 0 then return "|cff777777-|r" end
  if not r or not ns.Blood.PVP_RANKS[r] then return "" end
  local n = ns.Blood.PVP_RANKS[r]
  return (r >= 10 and "|cffffd040" or "") .. "R" .. r .. " " .. (SHORT[n] or n) .. (r >= 10 and "|r" or "")
end

local function refresh(f)
  local recruiter = ns.Recruit.CanSend()
  f.recruit:SetShown(recruiter)
  f.export:ClearAllPoints()
  f.export:SetPoint("RIGHT", recruiter and f.recruit or f.scan, "LEFT", -4, 0)
  local items, shown, online = {}, 0, 0
  for _, name in ipairs(ns.rosterList) do
    local info = ns.roster[name]
    local m = Data.Member(name)
    local clan = Data.ClanName(Data.ClanOf(name)) or ""
    if info.online then online = online + 1 end
    local report = Data.SelfReport(name)
    local shamed = #ns.Gear.NonDwarfInvites(name) > 0
    local problem = ns.Gear.IsDwarf(name) == false or shamed
    local titles = ns.Titles.Of(name)
    local chs = {}
    for _, ch in ipairs(ns.Challenges.Showing(name)) do chs[#chs + 1] = ch.data.name end
    local hay = (name .. " " .. clan .. " " .. ns.Titles.Text(name, " ") .. " " .. table.concat(chs, " ")):lower()
    if (not filterOn("rosterOnlineOnly") or info.online) and (not filterOn("rosterProblemsOnly") or problem)
      and (state.search == "" or hay:find(state.search, 1, true) or ns.CharInfo.RegionMatches(name, state.search)) then
      local display = ns.ColorName(name)
      if m.main then display = display .. " |cff888888(alt)|r" end
      if shamed then display = display .. " |cffff4040(shamed)|r" end
      if ns.Gear.IsDwarf(name) == false then
        local by = ns.Gear.InvitersOf(name)
        if #by > 0 then display = display .. " |cffff4040(invited by " .. ns.Name(by[1]) .. ")|r" end
      end
      items[#items + 1] = {
        data = name,
        sortRank = info.rankIndex or 99,
        keys = { [1] = ns.NameKey(name), [2] = info.rankIndex or 99, [4] = -(ns.Blood.PvPRankOf(name) or 0), [9] = ns.SeenKey(info) },
        cols = { display, ns.CharInfo.RankText(name, info.rankName or ""), info.level or "",
          pvpCell(name), clan, titles[1] and (titles[1].title .. (#titles > 1 and (" |cff999999+" .. (#titles - 1) .. "|r") or "")) or "",
          challengeCell(name),
          ns.Gear.RaceStatus(name), ns.LastSeenText(info) },
      }
      shown = shown + 1
    end
  end
  table.sort(items, function(a, b)
    if a.sortRank ~= b.sortRank then return a.sortRank < b.sortRank end
    return a.data < b.data
  end)
  f.list:SetItems(items, "No guildmates match.")
  f.count:SetText(string.format("|cff40ff40%d|r/%d online", online, shown))
end


----------------------------------------------------------------------
-- Export: everyone in the guild by class, race and level.
----------------------------------------------------------------------
local function raceText(name)
  local r = ns.Gear.RaceOf(name)
  if not r or r == "" then return "Unknown" end
  return (r:gsub("(%l)(%u)", "%1 %2")) -- DarkIronDwarf -> Dark Iron Dwarf
end

-- One row per guild member, sorted by class, then level (highest first), then name.
function UI.RosterExportRows()
  local rows = {}
  for _, name in ipairs(ns.rosterList) do
    local info = ns.roster[name] or {}
    rows[#rows + 1] = { name = name, class = info.className or "?", race = raceText(name),
      level = tonumber(info.level) or 0, rank = info.rankName or "" }
  end
  table.sort(rows, function(a, b)
    if a.class ~= b.class then return a.class < b.class end
    if a.level ~= b.level then return a.level > b.level end
    return a.name < b.name
  end)
  return rows
end

local function csvCell(v)
  v = tostring(v or ""):gsub("[\r\n]+", " ")
  if v:find('[,"]') then v = '"' .. v:gsub('"', '""') .. '"' end
  return v
end

function UI.RosterExportCSV()
  local out = { "Name,Class,Race,Level,Rank" }
  for _, r in ipairs(UI.RosterExportRows()) do
    out[#out + 1] = table.concat({ csvCell(ns.Name(r.name)), csvCell(r.class), csvCell(r.race), r.level, csvCell(r.rank) }, ",")
  end
  return table.concat(out, "\n")
end

-- A list grouped by class, for pasting into Discord.
function UI.RosterExportList()
  local out, current = {}, nil
  for _, r in ipairs(UI.RosterExportRows()) do
    if r.class ~= current then
      if current then out[#out + 1] = "" end
      current = r.class
      out[#out + 1] = "__" .. r.class .. "__"
    end
    out[#out + 1] = "- " .. ns.Name(r.name) .. "  " .. r.level .. "  " .. r.race
  end
  if #out == 0 then return "No guildmates yet." end
  return table.concat(out, "\n")
end

-- How many of each class, race and level range.
function UI.RosterExportCounts()
  local rows = UI.RosterExportRows()
  local function tally(keyOf)
    local n, keys = {}, {}
    for _, r in ipairs(rows) do
      local k = keyOf(r)
      if not n[k] then n[k] = 0; keys[#keys + 1] = k end
      n[k] = n[k] + 1
    end
    return n, keys
  end
  local out = { "Ironforged: " .. #rows .. " members" }
  local function section(title, keyOf, order)
    local n, keys = tally(keyOf)
    table.sort(keys, order or function(a, b) if n[a] ~= n[b] then return n[a] > n[b] end return tostring(a) < tostring(b) end)
    out[#out + 1] = ""
    out[#out + 1] = title
    for _, k in ipairs(keys) do out[#out + 1] = "- " .. k .. ": " .. n[k] end
  end
  section("By class", function(r) return r.class end)
  section("By race", function(r) return r.race end)
  local function bracket(r)
    if r.level >= 60 then return "60" end
    local lo = math.floor(r.level / 10) * 10
    return (lo == 0 and 1 or lo) .. "-" .. (lo + 9)
  end
  section("By level", bracket, function(a, b) return (tonumber(a:match("^%d+")) or 0) > (tonumber(b:match("^%d+")) or 0) end)
  return table.concat(out, "\n")
end

function UI.ExportRoster(format)
  format = format or "csv"
  local text = (format == "list" and UI.RosterExportList()) or (format == "counts" and UI.RosterExportCounts()) or UI.RosterExportCSV()
  local unknown = 0
  for _, name in ipairs(ns.rosterList) do if not ns.Gear.RaceOf(name) then unknown = unknown + 1 end end
  UI.OpenForm({
    title = "Export the guild",
    width = 560,
    fields = {
      { key = "format", label = "Format", type = "choice", value = format,
        options = { { text = "Spreadsheet (CSV)", value = "csv" }, { text = "List by class (for Discord)", value = "list" },
          { text = "Counts by class, race and level", value = "counts" } },
        onChange = function(v) if v ~= format then UI.ExportRoster(v) end end },
      { type = "info", font = "GameFontHighlightSmall", value = "Press |cffd4a017Ctrl+C|r to copy, then paste it where you like." ..
        (unknown > 0 and (" " .. unknown .. " members' race isn't known yet; press Scan races, then export again.") or "") ..
        (format == "list" and " Discord takes 2000 characters per message, so a big guild may need splitting." or "") },
      { key = "out", label = "", type = "multiline", value = text, height = 260, select = true },
    },
  })
end

UI.RegisterTab("roster", "Roster", build, refresh)

-- Keep an open member card current when that member's records arrive.
ns.On("DATA_CHANGED", function()
  local shown = UI.shownMember
  local dlg = IronforgedDialog
  if shown and dlg and dlg:IsShown() and dlg.title and dlg.title:GetText() == ns.ColorName(shown.name) then
    UI.ShowMember(shown.name, shown.opts)
  end
end)
