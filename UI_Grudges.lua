-- Ironforged: the Book of Grudges. Anyone may write a grudge against someone outside the guild;
-- everyone can read them. Horde grudges are avenged when the foe falls to a guildmate;
-- Alliance grudges are avenged by an officer. Only officers strike grudges out.
local ADDON, ns = ...
local UI = ns.UI
local Data = ns.Data

local state = { showAvenged = true, search = "" }
local SIDES = { { text = "Horde", value = "Horde" }, { text = "Alliance", value = "Alliance" } }

local function guessSide(name)
  local c = ns.db and ns.db.foes and ns.db.foes[Data.FoeKey(name)]
  return c and c.faction or nil
end

local function currentZone()
  local zone = GetZoneText and GetZoneText() or ""
  local sub = GetSubZoneText and GetSubZoneText() or ""
  if issecretvalue and (issecretvalue(zone) or issecretvalue(sub)) then return "" end
  if sub ~= "" and sub ~= zone then return sub .. ", " .. zone end
  return zone or ""
end

local function writeGrudge(prefill, where)
  local guess = prefill and guessSide(prefill)
  UI.OpenForm({
    title = "Write in the Book of Grudges",
    width = 540,
    fields = {
      { type = "info", font = "GameFontHighlightSmall",
        value = "For wrongs done by those outside the guild. A Horde grudge is avenged when the foe falls to one of us. An Alliance grudge is avenged when an officer says so." },
      { key = "against", label = "Who wronged us (first and last name)", type = "text", value = prefill or "", maxLen = 60 },
      { key = "faction", label = "Their side", type = "choice", value = guess or "Horde", options = SIDES },
      { key = "where", label = "Where", type = "text", value = where or "", maxLen = 60 },
      { key = "deed", label = "What they did", type = "multiline", value = "", maxLen = 500, height = 100 },
    },
    saveText = "Record it",
    onSave = function(v)
      local against = ns.Clean(v.against, 60)
      local deed = ns.Clean(v.deed, 500)
      if against == "" or deed == "" then ns.Print("Name the wrongdoer and say what they did."); return false end
      if ns.IsGuildmateName(against) then
        if not ns.NameKey(against):find(" ", 1, true) then
          ns.Print("|cffff6060A guildmate is named " .. against .. ". Add the foe's surname so we grudge the right dwarf-hater.|r")
        else
          ns.Print("|cffff6060" .. against .. " is one of us. Guildmates can't be grudged. Take it to a Longbeard.|r")
        end
        return false
      end
      local gkey = Data.KeyOf(against)
      local existing = Data.Get("grudges", gkey)
      if existing then
        -- a new wrong by someone already in the book goes under their grudge
        if not Data.AddToGrudge(gkey, deed, ns.Clean(v.where, 60)) then return false end
        ns.Print("|cffff6060" .. (existing.against or against) .. "|r is already in the Book of Grudges. Your wrong is added to that grudge.")
        return
      end
      Data.Put("grudges", gkey, {
        against = against, faction = v.faction or "Horde", where = ns.Clean(v.where, 60), deed = deed, ts = ns.Now(),
      })
      ns.Print("The grudge is written. It will not be forgotten.")
    end,
  })
end
UI.WriteGrudge = writeGrudge

local function addWrong(key, onDone)
  local g = Data.Get("grudges", key)
  if not g then return end
  UI.OpenForm({
    title = "Add to the grudge against " .. (g.against or "?"),
    width = 540,
    fields = {
      { type = "info", font = "GameFontHighlightSmall",
        value = "A new wrong by " .. (g.against or "this foe") .. ". It is written under the grudge, with your name on it." },
      { key = "where", label = "Where", type = "text", value = currentZone(), maxLen = 60 },
      { key = "deed", label = "What they did", type = "multiline", value = "", maxLen = 500, height = 100 },
    },
    saveText = "Add it",
    onSave = function(v)
      local deed = ns.Clean(v.deed, 500)
      if deed == "" then ns.Print("Say what they did."); return false end
      if not Data.AddToGrudge(key, deed, ns.Clean(v.where, 60)) then return false end
      ns.Print("Added to the grudge against " .. (g.against or "?") .. ". It will not be forgotten.")
      if onDone and C_Timer then C_Timer.After(0, onDone) end
    end,
  })
end

-- The grudge's deed followed by every wrong added to it, on one line (for exports and searching).
local function fullDeed(key, g, withNames)
  local parts = { ((g.deed or ""):gsub("[\r\n]+", " ")) }
  for _, x in ipairs(Data.GrudgeAdds(key)) do
    local d = x.data
    parts[#parts + 1] = "Also" .. (withNames and (", " .. ns.FormatDate(d.ts) .. (x.by and (" by " .. ns.Name(x.by)) or "")) or "") ..
      ": " .. ((d.deed or ""):gsub("[\r\n]+", " ")) .. ((d.where and d.where ~= "") and (" [" .. d.where .. "]") or "")
  end
  return table.concat(parts, " / ")
end

local function avengedText(a)
  if not a then return nil end
  if a.how == "officer" then
    return "Avenged" .. (a.by and (", credited to " .. ns.Name(a.by)) or "") .. " (marked by " .. ns.Name(a.marker or a.by) .. ")"
  elseif a.how == "witnessed" then
    return "Avenged: seen falling by " .. ns.Name(a.by)
  end
  return "Avenged: slain by " .. ns.Blood.AvengedBy(a)
end

local function showGrudge(key)
  local g, grec = Data.Get("grudges", key)
  if not g then return end
  local author = grec and grec.b or "?"
  local a = Data.Avenged(key)
  local lines = {
    "|cffd4a017Against:|r " .. (g.against or "?") .. "  |cff999999(" .. (g.faction or "?") .. ")|r",
    "|cffd4a017Written:|r " .. ns.FormatDate(g.ts) .. " by " .. ns.ColorName(author),
  }
  if g.where and g.where ~= "" then lines[#lines + 1] = "|cffd4a017Where:|r " .. g.where end
  lines[#lines + 1] = " "
  lines[#lines + 1] = g.deed or ""
  lines[#lines + 1] = " "
  local adds = Data.GrudgeAdds(key)
  for _, x in ipairs(adds) do
    local d = x.data
    lines[#lines + 1] = "|cffd4a017Added " .. ns.FormatDate(d.ts) .. " by|r " .. ns.ColorName(x.by or "?") ..
      ((d.where and d.where ~= "") and ("  |cff999999(" .. d.where .. ")|r") or "")
    lines[#lines + 1] = d.deed or ""
    lines[#lines + 1] = " "
  end
  if a then
    lines[#lines + 1] = "|cffffd040AVENGED.|r " .. avengedText(a) .. " on " .. ns.FormatDate(a.ts) .. "."
  elseif g.faction == "Horde" then
    lines[#lines + 1] = "|cffff6060Unavenged.|r It will be avenged when " .. (g.against or "the foe") .. " falls to one of us."
  else
    lines[#lines + 1] = "|cffff6060Unavenged.|r An officer will mark it avenged when justice is done."
  end

  local buttons = {}
  local me = ns.PlayerName()
  local officer = ns.IsLongbeardOrGM(me)
  if ns.roster[me] ~= nil then
    buttons[#buttons + 1] = { text = "Add a wrong", onClick = function() addWrong(key, function() showGrudge(key) end) end }
  end
  if officer and not a then
    buttons[#buttons + 1] = { text = "Mark avenged", keepOpen = true, onClick = function()
      local opts = { { text = "(no one in particular)", value = false } }
      for _, o in ipairs(UI.RosterOptions(false)) do opts[#opts + 1] = o end
      UI.Pick(_G.IronforgedDialog, opts, function(who)
        if ns.Blood.MarkAvenged(key, who or nil) then showGrudge(key) end
      end, "Who avenged it?")
    end }
  end
  if officer and a then
    buttons[#buttons + 1] = { text = "Reopen", onClick = function() Data.Delete("avenged", key) end }
  end
  if officer then
    buttons[#buttons + 1] = { text = "Strike it out", onClick = function()
      UI.Confirm("Strike this grudge from the book?", function()
        for _, x in ipairs(Data.GrudgeAdds(key)) do Data.Delete("grudgeadds", x.key) end
        Data.Delete("grudges", key)
      end)
    end }
  end
  UI.OpenForm({ title = "Grudge against " .. (g.against or "?") .. (#adds > 0 and ("  |cff999999(" .. (#adds + 1) .. " wrongs)|r") or "") .. (a and "  |cffffd040AVENGED|r" or ""), width = 560,
    fields = { { type = "info", value = table.concat(lines, "\n") } }, buttons = buttons })
end

----------------------------------------------------------------------
-- Export (officers): the whole book as text to copy, for Discord or a spreadsheet
----------------------------------------------------------------------
local function grudgeRows(includeAvenged)
  local rows = {}
  for key, g in Data.Each("grudges") do
    local a = Data.Avenged(key)
    if includeAvenged or not a then
      local _, rec = Data.Get("grudges", key)
      rows[#rows + 1] = { key = key, g = g, a = a, by = rec and rec.b }
    end
  end
  table.sort(rows, function(x, y)
    if (x.a == nil) ~= (y.a == nil) then return x.a == nil end
    return (x.g.ts or 0) > (y.g.ts or 0)
  end)
  return rows
end

local function oneLine(s) return ((s or ""):gsub("[\r\n]+", " ")) end

function UI.GrudgeExportText(includeAvenged)
  local rows = grudgeRows(includeAvenged)
  local open, done = 0, 0
  for _, r in ipairs(rows) do if r.a then done = done + 1 else open = open + 1 end end
  local out = { "**Book of Grudges** (exported " .. date("%Y-%m-%d") .. "): " .. open .. " unavenged" ..
    (includeAvenged and (", " .. done .. " avenged") or "") }
  local section
  for _, r in ipairs(rows) do
    local s = r.a and "AVENGED" or "UNAVENGED"
    if s ~= section then section = s; out[#out + 1] = ""; out[#out + 1] = "__" .. s .. "__" end
    local g = r.g
    local line = "- " .. ns.FormatDate(g.ts) .. "  " .. (g.against or "?") .. " (" .. (g.faction or "?") .. "): " .. fullDeed(r.key, g, true) ..
      ((g.where and g.where ~= "") and (" [" .. g.where .. "]") or "") ..
      (r.by and (" (written by " .. ns.Name(r.by) .. ")") or "")
    if r.a then line = line .. " (avenged by " .. (r.a.by and ns.Blood.AvengedBy(r.a) or "?") .. " on " .. ns.FormatDate(r.a.ts) .. ")" end
    out[#out + 1] = line
  end
  if #rows == 0 then out[#out + 1] = ""; out[#out + 1] = "The book is empty. For now." end
  return table.concat(out, "\n")
end

-- For a grudge reading: the name, side, date, the deed and who wrote it, one grudge per line.
function UI.GrudgeExportReading(includeAvenged)
  local out = {}
  for _, r in ipairs(grudgeRows(includeAvenged)) do
    local g = r.g
    out[#out + 1] = (g.against or "?") .. " | " .. (g.faction or "?") .. " | " .. ns.FormatDate(g.ts) .. " | " .. fullDeed(r.key, g, true) ..
      (r.a and " (avenged)" or "") .. " | " .. (r.by and ns.Name(r.by) or "?")
  end
  if #out == 0 then return "The book is empty. For now." end
  return "Name | Faction | Date | What they did | Written by\n" .. table.concat(out, "\n")
end

local function csv(v)
  v = oneLine(tostring(v or ""))
  if v:find('[,"]') then v = '"' .. v:gsub('"', '""') .. '"' end
  return v
end

function UI.GrudgeExportCSV(includeAvenged)
  local out = { "Date,Against,Side,Where,What they did,Written by,Status,Avenged by,Avenged on" }
  for _, r in ipairs(grudgeRows(includeAvenged)) do
    local g, a = r.g, r.a
    out[#out + 1] = table.concat({ csv(ns.FormatDate(g.ts)), csv(g.against), csv(g.faction), csv(g.where), csv(fullDeed(r.key, g, true)),
      csv(r.by and ns.Name(r.by) or ""), csv(a and "Avenged" or "Unavenged"), csv(a and (a.by and ns.Blood.AvengedBy(a) or "?") or ""),
      csv(a and ns.FormatDate(a.ts) or "") }, ",")
  end
  return table.concat(out, "\n")
end

local function exportGrudges(format)
  if not ns.IAmOfficer() then ns.Print("Only officers can export the Book of Grudges."); return end
  format = format or "reading"
  local all = state.showAvenged
  local text = (format == "csv" and UI.GrudgeExportCSV(all)) or (format == "text" and UI.GrudgeExportText(all)) or UI.GrudgeExportReading(all)
  UI.OpenForm({
    title = "Export the Book of Grudges",
    width = 620,
    fields = {
      { key = "format", label = "Format", type = "choice", value = format,
        options = { { text = "For a grudge reading", value = "reading" }, { text = "Full text (for Discord)", value = "text" },
          { text = "Spreadsheet (CSV)", value = "csv" } },
        onChange = function(v) if v ~= format then exportGrudges(v) end end },
      { type = "info", font = "GameFontHighlightSmall", value = "Press |cffd4a017Ctrl+C|r to copy, then paste it where you like." ..
        (all and "" or " Avenged grudges are left out; tick Show avenged to include them.") ..
        (format == "text" and " Discord takes 2000 characters per message, so a long book may need splitting." or "") },
      { key = "out", label = "", type = "multiline", value = text, height = 260, select = true },
    },
    buttons = (ns.GrudgeReading and ns.GrudgeReading.CanUse()) and {
      { text = "Grudge reading", onClick = function() if C_Timer then C_Timer.After(0, ns.GrudgeReading.Show) else ns.GrudgeReading.Show() end end },
    } or nil,
  })
end
UI.ExportGrudges = exportGrudges

local function build(f, w, h)
  f.writeButton = UI.Button(f, "Write a grudge", 104, 22, function() writeGrudge(nil) end)
  f.writeButton:SetPoint("TOPLEFT", 4, -2)
  f.targetButton = UI.Button(f, "Grudge my target", 118, 22, function()
    local name = UnitExists("target") and UnitIsPlayer("target") and ns.UnitDisplayName("target")
    if not name then ns.Print("Target the wrongdoer first."); return end
    ns.Blood.Learn("target")
    writeGrudge(name, currentZone())
  end)
  f.targetButton:SetPoint("LEFT", f.writeButton, "RIGHT", 4, 0)
  local avengedBox = UI.Check(f, "Show avenged", function(self)
    state.showAvenged = self:GetChecked() and true or false
    UI.ScheduleRefresh()
  end)
  avengedBox:SetChecked(true)
  avengedBox:SetPoint("LEFT", f.targetButton, "RIGHT", 8, 0)
  -- find a grudge by name (or by what they did)
  local search = UI.EditBox(f, 96, 40)
  search:SetPoint("LEFT", avengedBox.label, "RIGHT", 14, 0)
  local hint = UI.Label(search, "Search names", "GameFontDisableSmall")
  hint:SetPoint("LEFT", 6, 0)
  search:SetScript("OnTextChanged", function(self)
    local text = self:GetText() or ""
    hint:SetShown(text == "")
    state.search = ns.Trim(text):lower()
    UI.ScheduleRefresh()
  end)
  search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  f.search = search
  f.count = UI.Label(f, "", "GameFontHighlightSmall")
  -- two short lines at the right edge, so the Export button never sits on top of the numbers
  f.count:SetPoint("TOPRIGHT", -6, -1)
  f.count:SetJustifyH("RIGHT")
  if f.count.SetSpacing then f.count:SetSpacing(1) end
  f.exportButton = UI.Button(f, "Export", 60, 22, function() exportGrudges("reading") end)
  f.exportButton:SetPoint("LEFT", search, "RIGHT", 8, 0)
  f.exportButton:Hide()
  f.list = UI.List(f, w, h - 30, {
    { title = "Date", width = 74 }, { title = "Against", width = 118 }, { title = "Side", width = 58 },
    { title = "What they did", width = 200 }, { title = "Status", width = 140 },
  }, function(key) showGrudge(key) end)
  f.list:SetPoint("TOPLEFT", 0, -28)
  f.list:SetPoint("BOTTOMRIGHT", 0, 2)
end

local function refresh(f)
  local items, open, avenged = {}, 0, 0
  for key, g in Data.Each("grudges") do
    local a = Data.Avenged(key)
    if a then avenged = avenged + 1 else open = open + 1 end
    local q = state.search
    local adds = #Data.GrudgeAdds(key)
    local hit = q == "" or (g.against or ""):lower():find(q, 1, true) or fullDeed(key, g):lower():find(q, 1, true)
      or ns.Data.FoeMatchKey(g.against or ""):find(ns.Data.FoeMatchKey(q), 1, true)
    if hit and (state.showAvenged or not a) then
      local status
      if a then
        status = "|cffffd040AVENGED|r |cff999999" .. ns.Name(a.by) .. "|r"
      else
        status = "|cffff6060Unavenged|r"
      end
      items[#items + 1] = {
        data = key, ts = g.ts or 0, open = not a, keys = { [1] = g.ts or 0, [5] = a and 1 or 0 },
        color = a and { 0.65, 0.6, 0.5 } or nil,
        cols = { ns.FormatDate(g.ts), (a and "|cff998866" or "|cffff8060") .. (g.against or "?") .. "|r",
          g.faction == "Alliance" and "|cff6699ffAlliance|r" or "|cffff4040Horde|r",
          (adds > 0 and ("|cffd4a017(+" .. adds .. ")|r ") or "") .. ((g.deed or ""):gsub("\n", " ")), status },
      }
    end
  end
  table.sort(items, function(a, b)
    if a.open ~= b.open then return a.open end
    return a.ts > b.ts
  end)
  f.list:SetItems(items, "The book is empty. For now.")
  f.count:SetText("|cffff6060" .. open .. "|r open\n|cffffd040" .. avenged .. "|r avenged")
  f.exportButton:SetShown(ns.IAmOfficer())
end

UI.RegisterTab("grudges", "Book of Grudges", build, refresh)

----------------------------------------------------------------------
-- Popup when a grudged foe is near: threaten them with /doom
----------------------------------------------------------------------
local doom

-- Blizzard blocks addons from doing emotes themselves, so the /doom button is a secure macro
-- button: the click is yours, and the game runs "/doom Name" as if you typed it. Secure buttons
-- can't be changed, shown or hidden in combat, so a sighting in combat waits until combat ends.
local hidePending, pendingDoom = false, nil
local function inCombat() return InCombatLockdown and InCombatLockdown() end

local function hideDoom()
  if not doom then return end
  if inCombat() then hidePending = true else doom:Hide() end
end

local function buildDoom()
  if doom then return doom end
  doom = CreateFrame("Frame", "IronforgedDoomFrame", UIParent, "BackdropTemplate")
  doom:SetSize(340, 136)
  doom:SetPoint("TOP", 0, -220)
  doom:SetFrameStrata("DIALOG")
  doom:EnableMouse(true)
  doom:SetMovable(true)
  doom:RegisterForDrag("LeftButton")
  doom:SetScript("OnDragStart", doom.StartMoving)
  doom:SetScript("OnDragStop", doom.StopMovingOrSizing)
  doom:SetClampedToScreen(true)
  UI.Backdrop(doom)
  local icon = doom:CreateTexture(nil, "ARTWORK")
  icon:SetSize(36, 36)
  icon:SetPoint("TOPLEFT", 16, -16)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
  doom.title = UI.Label(doom, "A grudged foe is near", "GameFontNormalLarge")
  UI.TitleFont(doom.title, 19)
  doom.title:SetTextColor(1, 0.35, 0.3)
  doom.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -2)
  doom.sub = UI.Label(doom, "", "GameFontHighlightSmall")
  doom.sub:SetPoint("TOPLEFT", doom.title, "BOTTOMLEFT", 0, -4)
  doom.sub:SetWidth(270)
  doom.sub:SetWordWrap(true)
  doom.sub:SetMaxLines(8)
  local close = CreateFrame("Button", nil, doom, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)
  close:SetScript("OnClick", hideDoom)
  local go = CreateFrame("Button", "IronforgedDoomButton", doom, "SecureActionButtonTemplate,BackdropTemplate")
  UI.StyleButton(go)
  go:SetSize(120, 26)
  go:SetText("Threaten")
  go:RegisterForClicks("AnyUp", "AnyDown")
  go:SetAttribute("type", "macro")
  go:SetScript("PostClick", function() hideDoom() end)
  go:SetPoint("BOTTOMLEFT", 18, 16)
  doom.go = go
  doom.read = UI.Button(doom, "Read grudge", 96, 26, function()
    if doom.key then ns.ToggleMain("grudges"); showGrudge(doom.key) end
  end)
  doom.read:SetPoint("LEFT", doom.go, "RIGHT", 8, 0)
  doom.no = UI.Button(doom, "Not now", 80, 26, hideDoom)
  doom.no:SetPoint("LEFT", doom.read, "RIGHT", 8, 0)
  doom:Hide()
  return doom
end

local function showDoom(foe, deed, count, key)
  local d = buildDoom()
  d.foe, d.key = foe, key
  -- the emote finds them by their character name
  local who = ns.Name(foe)
  d.go:SetAttribute("macrotext", "/doom " .. who)
  d.sub:SetText("|cffff8060" .. foe .. "|r" .. ((deed and deed ~= "") and (": " .. deed) or "") ..
    ((count or 1) > 1 and ("  |cff999999(+" .. (count - 1) .. " more)|r") or ""))
  -- grow to fit the whole deed
  local textH = (d.sub.GetStringHeight and d.sub:GetStringHeight()) or 30
  d:SetHeight(math.max(136, 100 + textH))
  d.read:SetShown(key ~= nil)
  d:Show()
  d.shownAt = GetTime and GetTime() or 0
  local at = d.shownAt
  if C_Timer then C_Timer.After(30, function() if d.shownAt == at then hideDoom() end end) end
end

ns.On("GRUDGE_NEAR", function(foe, deed, count, key)
  if not ns.settings or ns.settings.doomPopup == false then return end
  if inCombat() then
    pendingDoom = { foe = foe, deed = deed, count = count, key = key, at = GetTime and GetTime() or 0 }
    return
  end
  showDoom(foe, deed, count, key)
end)

ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  if hidePending and doom then hidePending = false; doom:Hide() end
  local p = pendingDoom
  pendingDoom = nil
  if p and (GetTime and GetTime() or 0) - p.at < 60 then showDoom(p.foe, p.deed, p.count, p.key) end
end)
