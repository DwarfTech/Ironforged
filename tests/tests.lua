package.path = arg[0]:gsub("tests%.lua$", "?.lua") .. ";" .. package.path
local H = require("harness")
local passed, failed = 0, 0
local function check(cond, label)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. label) end
end

local function copyBoxText(client)
  for i = #client.frames, 1, -1 do
    local f = client.frames[i]
    if f.__kind == "EditBox" and f.__shown and type(f.__text) == "string" and f.__text:find("^/g") then return f.__text end
  end
end
-- Serializer
local A = H.makeClient("Thorin")           -- Thane (guild master)
local Ser = A.ns.Ser
local back = Ser.Decode(Ser.Encode({ a = "x;y:z|\n}{s3:", big = 1792000000123, nested = { { text = "ore" } } }))
check(back and back.a == "x;y:z|\n}{s3:" and back.big == 1792000000123 and back.nested[1].text == "ore", "serializer round trip")

local M = H.makeClient("Muradin")          -- Veteran
local D = H.makeClient("Dagna")            -- Noble
local K = H.makeClient("Kurdran")          -- Vanguard
local Hh = H.makeClient("Hilda", "Human")  -- Ironguard, not a dwarf
local B = H.makeClient("Brann")            -- Longbeard
local E = H.makeClient("Elda")             -- Elder
for _, c in ipairs({ A, M, D, K, Hh, B, E }) do H.boot(c) end
H.run(40)
local AD, MD, DD, KD, BD = A.ns.Data, M.ns.Data, D.ns.Data, K.ns.Data, B.ns.Data

-- Ranks come from the guild itself, including ranks nobody holds
check(A.ns.ranks[3] == "Overlord" and A.ns.ranks[6] == "General" and A.ns.ranks[9] == "Ironguard", "all guild ranks read from the game")
check(A.ns.RankSetting("officerRank") == 2 and A.ns.RankSetting("nobleRank") == 5 and A.ns.RankSetting("founderRank") == 7, "rank powers from rank names")
check(A.ns.IsLongbeardOrGM("Thorin") and A.ns.IsLongbeardOrGM("Brann") and not A.ns.IsLongbeardOrGM("Elda"), "Longbeard/GM check")

-- Race scan and gear
A.ns.Gear.ScanGuild()
H.run(10)
check(K.ns.Gear.IsDwarf("Gimli") == true and K.ns.Gear.IsDwarf("Grimm") == false, "race scan shared")
M.items[5] = { link = "|Hitem:100:0:0|h[Chest]|h", crafter = "Dagna" }
M.ns.Gear.Report()
H.run(5)
check(AD.SelfReport("Muradin") and AD.SelfReport("Muradin").race == "Dwarf" and AD.SelfReport("Muradin").issues == nil, "race reported, no gear check")
check(M.ns.Gear.Status == nil and M.ns.Gear.Scan == nil, "gear check removed")

-- Promotion trials
local function give(client, member, rank, id)
  return client.ns.Data.Put("progress", member, { title = "T", rank = rank,
    tasks = { { id = "a", text = "One" }, { id = "b", text = "Two" } }, done = {} }, true)
end
check(give(D, "Kurdran", 7, "p1"), "Noble gives a Veteran trial without a request")
check(not give(D, "Kurdran", 5, "p2"), "Noble cannot give a Noble trial")
check(not give(D, "Kurdran", 3, "p3"), "Noble cannot give an Overlord trial")
check(not give(D, "Dagna", 7, "p4"), "Noble cannot give themselves a trial")
check(not give(M, "Kurdran", 9, "p5"), "Veteran cannot give trials")
check(give(B, "Dagna", 4, "p6"), "Longbeard gives a Lord trial")
check(give(B, "Muradin", 3, "p7"), "Longbeard gives an Overlord trial")
check(give(A, "Thorin", 1, "p8"), "guild master can give any trial, even to self")
H.run(5)
check(#Hh.ns.Data.AssignedTrials() == 4, "everyone sees every trial")
check(DD.Put("progress", "Kurdran", { title = "T", rank = 7, tasks = { { id = "a", text = "One" }, { id = "b", text = "Two" } }, done = { a = true } }), "giver marks progress")
check(not KD.Put("progress", "Kurdran", { title = "T", rank = 7, tasks = {}, done = {} }, true), "member cannot edit own trial")
check(not DD.Put("progress", "Dagna", { title = "T", rank = 7, tasks = {}, done = {} }, true), "cannot downgrade own trial to edit it")
H.run(5)
check(select(1, Hh.ns.Data.TrialProgress("Kurdran")) == 1, "progress visible to everyone")
check(KD.Put("requests", "Kurdran", { note = "Ready", ts = 1 }), "member requests promotion")
H.run(5)
check(DD.Delete("requests", "Kurdran"), "Noble clears a request")
check(DD.Delete("progress", "Kurdran"), "Noble ends a trial they can give")
check(not DD.Delete("progress", "Muradin"), "Noble cannot end an Overlord trial")
H.run(5)
check(AD.Get("progress", "Kurdran") == nil, "ended trial gone everywhere")

-- Trial complete: promote button, then finish and announce
check(give(D, "Kurdran", 7, "p9"), "Noble gives Kurdran a Veteran trial")
check(DD.Put("progress", "Kurdran", { title = "Veteran Trial", rank = 7, tasks = { { id = "a", text = "One" } }, done = { a = true } }), "all tasks done")
D.ns.ToggleMain("trials")
local ttab
for _, f in ipairs(D.frames) do if f.panel and f.giveButton then ttab = f end end
D.ns.UI.SelectTab("trials")
for i, row in ipairs(ttab.list.rows) do
  if row.item and row.item.data == "Kurdran" then row.__scripts.OnClick(row, "LeftButton") end
end
H.run(1)
local panel = ttab.panel
check(panel.promote:IsShown() and panel.promote.target == "Kurdran", "promote button ready")
panel.promote.__scripts.OnClick(panel.promote)
check(#D.chatOpened == 0 and copyBoxText(D) == "/gpromote Kurdran", "promote gives a /gpromote command to copy, nothing put in chat")
check(panel.promote.__text:find("Veteran", 1, true) ~= nil, "promote button names the rank")
check(not panel.finishButton:IsShown(), "finish hidden until promoted")
for _, r in ipairs(H.ROSTER) do if r[1] == "Kurdran-Forever" then r[2], r[3] = "Veteran", 7 end end
for _, c in ipairs({ A, M, D, K, Hh, B, E }) do H.fire(c, "GUILD_ROSTER_UPDATE") end
H.run(2)
H.run(5)
local chatBefore = #D.guildChat
check(AD.Get("progress", "Kurdran") == nil and KD.Get("progress", "Kurdran") == nil, "trial cleared from the list for everyone once promoted")
check(#D.guildChat == chatBefore, "clearing a trial posts nothing to guild chat")
D.ns.UI.SelectTab("trials")
H.run(1)
check(not panel.promote:IsShown(), "no promote button once cleared")
for _, r in ipairs(H.ROSTER) do if r[1] == "Kurdran-Forever" then r[2], r[3] = "Vanguard", 8 end end
for _, c in ipairs({ A, M, D, K, Hh, B, E }) do H.fire(c, "GUILD_ROSTER_UPDATE") end
H.run(2)

-- Member marks their own tasks; only the giver completes and promotes
check(give(D, "Kurdran", 7, "m1"), "Noble gives Kurdran a trial")
H.run(5)
check(KD.Put("taskmarks", "Kurdran", { done = { a = true, b = true } }), "member marks their own tasks")
check(not MD.Put("taskmarks", "Kurdran", { done = {} }, true), "others can't mark someone else's tasks")
check(not KD.Put("progress", "Kurdran", { title = "T", rank = 7, tasks = {}, done = { a = true }, completed = 1 }, true), "member can't complete their own trial")
H.run(5)
check(select(1, DD.TrialProgress("Kurdran")) == 2, "giver sees the member's marks")
K.ns.ToggleMain("trials")
local ktab
for _, f in ipairs(K.frames) do if f.panel and f.giveButton then ktab = f end end
for _, row in ipairs(ktab.list.rows) do if row.item and row.item.data == "Kurdran" then row.__scripts.OnClick(row, "LeftButton") end end
H.run(1)
check(ktab.panel.saveButton:IsShown() and not ktab.panel.promote:IsShown() and not ktab.panel.finishButton:IsShown(), "member can save progress but sees no promote button")
check(ktab.panel.progress.__text:find("officer will review", 1, true) ~= nil, "member told an officer will review")
-- giver unticks one claimed task
D.ns.ToggleMain("trials")
for _, row in ipairs(ttab.list.rows) do if row.item and row.item.data == "Kurdran" then row.__scripts.OnClick(row, "LeftButton") end end
H.run(1)
check(ttab.panel.checks[1].label.__text:find("marked by Kurdran", 1, true) ~= nil, "giver sees which tasks the member marked")
ttab.panel.checks[2]:SetChecked(false)
ttab.panel.saveButton.__scripts.OnClick(ttab.panel.saveButton)
H.run(5)
check(select(1, KD.TrialProgress("Kurdran")) == 1, "giver can overrule a member's mark")
DD.Delete("progress", "Kurdran")
H.run(3)

-- Display names drop realm suffixes; matching ignores them
check(A.ns.Name("Frugo Firehammer-ClassicBetaPvP") == "Frugo Firehammer", "realm suffix dropped from display")
check(A.ns.NameKey("Frugo Firehammer-ClassicBetaPvP") == "frugo firehammer", "realm suffix dropped from matching")

-- Column sorting
A.ns.ToggleMain("roster")
H.run(1)
local rt
for _, f in ipairs(A.frames) do if f.list and f.count and f.scan then rt = f end end
local lvlHeader = rt.list.headers[3]
lvlHeader.__scripts.OnClick(lvlHeader)
local ascOK = true
for i = 2, #rt.list.items do if (tonumber(rt.list.items[i].cols[3]) or 0) < (tonumber(rt.list.items[i - 1].cols[3]) or 0) then ascOK = false end end
check(ascOK and lvlHeader.label.__text:find("Arrow-Up", 1, true), "roster sorts by level ascending")
lvlHeader.__scripts.OnClick(lvlHeader)
local descOK = true
for i = 2, #rt.list.items do if (tonumber(rt.list.items[i].cols[3]) or 0) > (tonumber(rt.list.items[i - 1].cols[3]) or 0) then descOK = false end end
check(descOK, "second click reverses")
local nameHeader = rt.list.headers[1]
nameHeader.__scripts.OnClick(nameHeader)
check(rt.list.items[1].data < rt.list.items[#rt.list.items].data, "roster sorts by name")
A.ns.UI.ScheduleRefresh()
H.run(1)
check(rt.list.sortCol == 1, "sort survives a refresh")

-- Clans: the founder leads to begin with, no sponsor
local clanId = "bronzebeard"
check(MD.Put("clans", clanId, { name = "Bronzebeard", founder = "Muradin", leader = "Muradin" }), "Veteran founds clan")
check(not MD.Put("clans", "anvilmar", { name = "Anvilmar", founder = "Muradin", leader = "Kurdran" }, true), "a new clan is led by its founder")
H.run(5) -- Kurdran has to know the clan before he can be refused
check(not KD.Put("clans", clanId, { name = "Bronzebeard", founder = "Kurdran", leader = "Kurdran" }, true), "nobody takes over an existing clan name")
check(not MD.Put("clans", "wrongkey", { name = "Bronzebeard", founder = "Muradin", leader = "Muradin" }, true), "a clan's key is its name")
check(not AD.Put("clans", "x", { name = "X", founder = "Muradin", leader = "Thorin" }, true), "even officers found a clan with its founder leading")
check(not KD.Put("clans", "y", { name = "Y", founder = "Kurdran", leader = "Kurdran" }, true), "a Vanguard can't found a clan")
check(AD.Put("clans", "y", { name = "Y", founder = "Kurdran", leader = "Kurdran" }, true), "an officer can still set one up for anyone")
AD.Delete("clans", "y") -- tidy up: only a Longbeard or the guild master removes clans
H.run(3)
do -- the button follows the rule
  K.ns.ToggleMain("clans")
  local nb
  for _, f in ipairs(K.frames) do if f.newButton then nb = f.newButton end end
  check(nb and not nb:IsShown(), "no Found a clan button below Veteran")
  M.ns.ToggleMain("clans")
  local mb
  for _, f in ipairs(M.frames) do if f.newButton then mb = f.newButton end end
  check(mb and mb:IsShown(), "Veterans see the Found a clan button")
  K.ns.ToggleMain(); M.ns.ToggleMain()
end
H.run(5)
check(KD.Clan(clanId) ~= nil, "clan active everywhere")
check(MD.Put("invites", clanId .. "#Kurdran", { by = "Muradin" }), "leader invites")
H.run(5)
check(KD.Put("clanship", "Kurdran", { clan = clanId }), "member joins")
H.run(5)
check(AD.ClanOf("Kurdran") == clanId, "membership synced")
check(not MD.Delete("clans", clanId), "founder cannot delete clan")
check(not E.ns.Data.Delete("clans", clanId), "Elder cannot delete clan")
check(BD.Delete("clans", clanId), "Longbeard deletes clan")
H.run(5)
check(KD.Clan(clanId) == nil and KD.ClanOf("Kurdran") == nil, "clan deletion synced")

-- Book of Grudges through the actual buttons
local gk = "grubnak"
check(Hh.ns.Data.Put("grudges", gk, { against = "Grubnak", deed = "Camped our flight master", ts = 1 }), "anyone writes a grudge")
H.run(5)
check(KD.Get("grudges", gk) ~= nil, "everyone reads the grudge")
check(not MD.Delete("grudges", gk), "Veteran cannot strike a grudge")

local function dialogButton(client, text)
  local d = client.env.IronforgedDialog
  for _, b in ipairs(d and d.buttons or {}) do if b.__text == text then return b end end
end
B.ns.ToggleMain("grudges")
local gtab
for _, f in ipairs(B.frames) do if f.list and f.writeButton then gtab = f end end
check(gtab ~= nil, "grudges tab built")
if gtab then
  local row = gtab.list.rows[1]
  check(row.item and row.item.data == gk, "grudge listed")
  row.__scripts.OnClick(row, "LeftButton")
  local strike = dialogButton(B, "Strike it out")
  check(strike ~= nil, "strike button shown to a Longbeard")
  if strike then
    strike.__scripts.OnClick(strike)
    local d = B.env.IronforgedDialog
    check(d:IsShown() and d.title.__text == "Are you sure?", "confirmation stays open")
    local yes = dialogButton(B, "Yes")
    if yes then yes.__scripts.OnClick(yes) end
    H.run(5)
    check(AD.Get("grudges", gk) == nil and KD.Get("grudges", gk) == nil, "grudge struck everywhere")
  end
end

-- Clan applications
local c3 = "ironhand"
check(MD.Put("clans", c3, { name = "Ironhand", founder = "Muradin", leader = "Muradin" }), "clan for applications")
H.run(5)
check(KD.Put("applications", c3 .. "#Kurdran", { note = "Let me in", ts = 5 }), "member asks to join")
check(not KD.Put("applications", c3 .. "#Hilda", { note = "x", ts = 5 }, true), "cannot apply for someone else")
check(Hh.ns.Data.Put("applications", c3 .. "#Hilda", { note = "me too", ts = 6 }), "second applicant")
H.run(5)
check(#MD.Applications(c3) == 2, "leader sees both applications")
check(not DD.Put("invites", c3 .. "#Kurdran", { by = "Dagna" }, true), "non-leader cannot accept")
check(MD.Put("invites", c3 .. "#Kurdran", { by = "Muradin" }), "leader accepts")
check(MD.Delete("applications", c3 .. "#Hilda"), "leader denies")
H.run(5)
check(AD.ClanOf("Kurdran") == c3, "accepted applicant is in the clan everywhere")
check(AD.ClanOf("Hilda") == nil and #AD.Applications(c3) == 0, "denied applicant out, no open applications")

-- Open joining: anyone joins any clan; the leader can remove, and only an invite lets them back
local HD = Hh.ns.Data
check(HD.Put("clanship", "Hilda", { clan = c3 }), "Hilda joins without applying")
H.run(5)
check(AD.ClanOf("Hilda") == c3 and KD.ClanOf("Hilda") == c3, "an open join shows for everyone")
check(not DD.Put("invites", c3 .. "#Hilda", { removed = true, by = "Dagna" }, true), "only the leader (or an officer) removes members")
check(MD.Put("invites", c3 .. "#Hilda", { removed = true, by = "Muradin" }), "the leader removes Hilda")
H.run(5)
check(AD.ClanOf("Hilda") == nil and HD.ClanOf("Hilda") == nil, "a removed member is out everywhere")
check(not HD.Delete("invites", c3 .. "#Hilda"), "a removed member can't lift the removal")
HD.Put("clanship", "Hilda", { clan = c3 }); H.run(5)
check(AD.ClanOf("Hilda") == nil, "rejoining after removal doesn't count")
check(MD.Put("invites", c3 .. "#Hilda", { by = "Muradin" }), "the leader invites her back")
H.run(5)
check(AD.ClanOf("Hilda") == c3, "an invite lets a removed member back in")
-- an old request to join that was never answered now counts as joining
local c4 = "stonefist"
check(MD.Put("clans", c4, { name = "Stonefist", founder = "Muradin", leader = "Muradin" }), "clan for an old application")
H.run(5)
DD.Put("applications", c4 .. "#Dagna", { note = "old request", ts = 7 }); H.run(5)
check(AD.ClanOf("Dagna") == c4, "an unanswered request to join counts as joined")
-- a guildmate who missed clan records gets them when their authors re-share
local raw = AD.Raw("clans"); raw[c4] = nil
check(AD.ClanOf("Dagna") == nil, "(the officer has lost the clan record)")
local shared = M.ns.Comm.ShareMine(); H.run(10)
check(shared > 0 and AD.Get("clans", c4) ~= nil and AD.ClanOf("Dagna") == c4, "re-sharing fills in missing clan records")

-- Non-dwarf invite: logged with inviter, announced, inviter shamed, Longbeard popup
M.target = { name = "Orcy", race = "Orc" }
M.env.C_GuildInfo.Invite("Orcy")
H.run(5)
check(AD.Get("invitelog", "Muradin#orcy") ~= nil, "invite logged with inviter")
local announced = false
for _, m in ipairs(K.chat) do if m:find("Muradin invited Orcy, who is not a dwarf", 1, true) then announced = true end end
check(announced, "everyone is told who invited a non-dwarf")
check(#K.ns.Gear.NonDwarfInvites("Muradin") == 1, "inviter flagged")
local bd = B.env.IronforgedDialog
check(bd and bd:IsShown() and bd.title.__text:find("non-dwarf", 1, true), "Longbeard gets a popup")
local kd = K.env.IronforgedDialog
check(not (kd and kd:IsShown() and kd.title.__text:find("non-dwarf", 1, true)), "regular member gets no popup")
table.insert(H.ROSTER, { "Orcy-Forever", "Ironguard", 9, 10, "Warrior", "WARRIOR" })
for _, c in ipairs({ A, M, D, K, Hh, B, E }) do
  H.fire(c, "CHAT_MSG_SYSTEM", "Orcy has joined the guild.")
  H.fire(c, "GUILD_ROSTER_UPDATE")
end
H.run(15)
check(A.ns.Gear.IsDwarf("Orcy") == false and K.ns.Gear.IsDwarf("Orcy") == false, "joined non-dwarf known to all")
check(A.ns.Gear.InvitersOf("Orcy")[1] == "Muradin", "inviter linked to the new member")

-- Officers (not just Longbeards) get the popup; the non-dwarf's row names the inviter
local ed = E.env.IronforgedDialog
check(not (ed and ed:IsShown() and ed.title.__text:find("non-dwarf", 1, true)), "Elder is not an officer, no popup")
check(not E.ns.IAmOfficer() and B.ns.IAmOfficer() and A.ns.IAmOfficer(), "officers are Longbeards and the guild master")
A.ns.ToggleMain("roster")
H.run(1)
local rosterTab
for _, f in ipairs(A.frames) do if f.list and f.count and f.scan then rosterTab = f end end
local orcRow
for _, item in ipairs(rosterTab.list.items) do if item.data == "Orcy" then orcRow = item end end
check(orcRow and orcRow.cols[1]:find("invited by Muradin", 1, true), "non-dwarf's roster row names the inviter")
local muradinRow
for _, item in ipairs(rosterTab.list.items) do if item.data == "Muradin" then muradinRow = item end end
check(muradinRow and muradinRow.cols[1]:find("shamed", 1, true), "inviter flagged on their roster row")

-- Remove from guild button (/gremove) behind a confirmation
A.ns.UI.ShowMember("Hilda")
local manageBtn
for _, b in ipairs(A.env.IronforgedDialog.buttons) do if b.__text == "Manage" then manageBtn = b end end
check(manageBtn ~= nil, "Manage button shown to officers")
if manageBtn then manageBtn.__scripts.OnClick(manageBtn) end
local removeB
for _, b in ipairs(A.env.IronforgedDialog.buttons) do if b.__text == "Remove" then removeB = b end end
check(removeB ~= nil, "Manage offers Remove")
removeB.__scripts.OnClick(removeB)
check(#A.chatOpened == 0 and A.guildWindowOpened == nil and copyBoxText(A) == "/gremove Hilda", "Remove gives a /gremove command to copy; nothing opened for you")
M.ns.UI.ShowMember("Hilda")
local memberManage = false
for _, b in ipairs(M.env.IronforgedDialog.buttons) do if b.__text == "Manage" and b:IsShown() then memberManage = true end end
check(not memberManage, "non-officers get no Manage button")

-- Minimap button
check(A.env.IronforgedMinimapButton ~= nil and A.env.IronforgedMinimapButton:IsShown(), "minimap button shown")
A.env.IronforgedMinimapButton.__scripts.OnClick(A.env.IronforgedMinimapButton)

-- Speak Dwarvish: the addon never touches the chat box; the button follows the game's language
-- and shows how to switch it in the game's own chat menu
do
  local eb = K.env.ChatFrame1EditBox
  local function untouched(c) local e = c.env.ChatFrame1EditBox; return e.languageID == nil and e.language == nil end
  check(untouched(K) and untouched(Hh), "the chat box is never touched at login")
  check(eb.__scripts.OnShow == nil, "no hooks on the game's chat boxes")
  check(not K.ns.Lang.IsOn(), "the button starts off")
  K.ns.ToggleMain()
  local lb
  for _, f in ipairs(K.frames) do if f.__text == "Dwarvish: OFF" then lb = f end end
  check(lb ~= nil, "big Dwarvish button in the header")
  local shown
  local realNotice = K.ns.UI.Notice
  K.ns.UI.Notice = function(spec) shown = spec end
  if lb then lb.__scripts.OnClick(lb) end
  check(untouched(K), "clicking it leaves the chat box alone")
  check(shown and shown.id == "dwarvish" and shown.text:find("choose Language, then Dwarvish", 1, true), "it shows how to pick Dwarvish in the game's chat menu")
  -- the player switches in the game's menu: the button follows
  eb.languageID, eb.language = 6, "Dwarvish"
  if lb then lb.__scripts.OnUpdate(lb, 1.1) end
  check(K.ns.Lang.IsOn() and lb and lb.__text == "Dwarvish: ON", "the button shows ON once the game is set to Dwarvish")
  shown = nil
  K.env.SlashCmdList.IRONFORGED("dwarvish")
  check(shown and shown.text:find("then Common", 1, true) and eb.languageID == 6, "/hold dwarvish shows how to switch back, and changes nothing itself")
  local mmb = K.env.IronforgedMinimapButton
  shown = nil
  mmb.__scripts.OnClick(mmb, "RightButton")
  check(shown ~= nil and eb.languageID == 6, "minimap right-click shows the steps too")
  eb.languageID, eb.language = nil, nil
  shown = nil
  Hh.ns.Lang.Toggle()
  check(shown == nil and untouched(Hh), "non-dwarves are told only dwarves speak it")
  K.ns.UI.Notice = realNotice
  K.instanceType = nil
end

-- Book of Grudges: factions, guildmates protected, avenging
check(not Hh.ns.Data.Put("grudges", "kurdran", { against = "Kurdran", faction = "Horde", deed = "x", ts = 1 }, true), "guildmates can't be grudged")
check(not Hh.ns.Data.Put("grudges", "kurdran-forever", { against = "kurdran-Forever", faction = "Horde", deed = "x", ts = 1 }, true), "guildmates can't be grudged with realm or case tricks")
local hg, ag = "grubnak", "elandril"
check(Hh.ns.Data.Put("grudges", hg, { against = "Grubnak", faction = "Horde", deed = "Camped the flight master", ts = 2 }), "Horde grudge written")
check(Hh.ns.Data.Put("grudges", ag, { against = "Elandril", faction = "Alliance", deed = "Ninja'd the Thunderfury bindings", ts = 3 }), "Alliance grudge written")
H.run(5)
-- a second wrong by someone already in the book goes under their grudge
do
  local UIk, spec = K.ns.UI, nil
  local real = UIk.OpenForm
  UIk.OpenForm = function(sp) spec = sp end
  UIk.WriteGrudge("grubnak")
  UIk.OpenForm = real
  local closes = spec.onSave({ against = "grubnak", faction = "Horde", where = "Wetlands", deed = "Stole Kurdran's mithril" })
  check(closes ~= false, "writing a grudge against someone already in the book is accepted")
  H.run(5)
  local adds = A.ns.Data.GrudgeAdds(hg)
  check(#adds == 1 and adds[1].by == "Kurdran" and adds[1].data.deed == "Stole Kurdran's mithril" and adds[1].data.where == "Wetlands",
    "the new wrong is added under the existing grudge, everywhere")
  check(A.ns.Data.Get("grudges", hg).deed == "Camped the flight master", "the original grudge is unchanged")
  check(not M.ns.Data.Delete("grudgeadds", adds[1].key), "someone else can't remove an added wrong")
  check(not M.ns.Data.Put("grudgeadds", hg .. "#Kurdran#1", { grudge = hg, deed = "forged", ts = 1 }, true), "no one adds a wrong in another's name")
  local ok = D.ns.Data.AddToGrudge(hg, "Laughed at Dagna's beard", "")
  check(ok, "a second guildmate adds another wrong")
  H.run(5)
  check(#Hh.ns.Data.GrudgeAdds(hg) == 2, "both added wrongs are kept")
  local text = A.ns.UI.GrudgeExportReading(true)
  check(text:find("Camped the flight master / Also, ", 1, true) and text:find("Stole Kurdran's mithril [Wetlands]", 1, true)
    and text:find("Laughed at Dagna's beard", 1, true), "exports include the added wrongs")
  -- the details window shows them, and has the button to add one
  local d = Hh.env.IronforgedDialog
  local UIh = Hh.ns.UI
  local realH, shown = UIh.OpenForm, nil
  UIh.OpenForm = function(sp) shown = sp end
  Hh.ns.ToggleMain("grudges"); H.run(1)
  local tab
  for _, f in ipairs(Hh.frames) do if f.list and f.writeButton and f.targetButton then tab = f end end
  for _, row in ipairs(tab.list.rows) do if row.item and row.item.data == hg then row.__scripts.OnClick(row, "LeftButton") end end
  UIh.OpenForm = realH
  local info = shown and shown.fields[1].value or ""
  check(info:find("Stole Kurdran's mithril", 1, true) and info:find("Laughed at Dagna's beard", 1, true), "grudge details list the added wrongs")
  local hasAdd = false
  for _, b in ipairs(shown and shown.buttons or {}) do if b.text == "Add a wrong" then hasAdd = true end end
  check(hasAdd, "grudge details have an Add a wrong button")
  local listed = false
  for _, item in ipairs(tab.list.items) do if item.data == hg and item.cols[4]:find("(+2)", 1, true) then listed = true end end
  check(listed, "the book's list shows how many wrongs were added")
end
-- sighting: Grubnak's nameplate shows up for Kurdran
K.units.nameplate1 = { name = "Grubnak", race = "Orc", faction = "Horde" }
H.fire(K, "NAME_PLATE_UNIT_ADDED", "nameplate1")
H.run(3)
local nearMsg, guildMsg = false, false
for _, m in ipairs(K.chat) do if m:find("GRUDGED FOE IS NEAR", 1, true) and m:find("Grubnak", 1, true) then nearMsg = true end end
for _, m in ipairs(D.chat) do if m:find("Kurdran sees Grubnak in Arathi Highlands", 1, true) then guildMsg = true end end
check(nearMsg, "alert when you see a grudged foe")
local doomF = K.env.IronforgedDoomFrame
check(doomF ~= nil and doomF:IsShown(), "doom popup when a grudged foe is near")
check(doomF.go:GetAttribute("type") == "macro" and doomF.go:GetAttribute("macrotext") == "/doom Grubnak", "/doom is a secure macro aimed at the foe")
if doomF then doomF.go.__scripts.PostClick(doomF.go) end
check(#K.emotes == 0, "the addon never emotes by itself (Blizzard blocks it)")
check(doomF and not doomF:IsShown(), "doom popup closes after the click")
check(guildMsg, "guild told who spotted the foe and where")
local function countMsgs(chat, needle) local n = 0; for _, m in ipairs(chat) do if m:find(needle, 1, true) then n = n + 1 end end; return n end
H.run(400)
K.units.nameplate1 = { name = "Grubnak", race = "Orc", faction = "Horde" }
H.fire(K, "NAME_PLATE_UNIT_ADDED", "nameplate1")
H.fire(K, "PLAYER_TARGET_CHANGED")
H.run(3)
check(countMsgs(K.chat, "GRUDGED FOE IS NEAR") == 1, "grudge alert only happens once")
check(countMsgs(D.chat, "Kurdran sees Grubnak") == 1, "guild sighting only once")
-- tooltip warning
local tipLines = {}
K.env.GameTooltip.GetUnit = function() return "Grubnak", "nameplate1" end
K.env.GameTooltip.AddLine = function(_, t) tipLines[#tipLines + 1] = t end
K.ns.Blood.CheckUnit("nameplate1")
local fakeTip = { GetUnit = function() return "Grubnak", "nameplate1" end,
  AddLine = function(_, t) tipLines[#tipLines + 1] = t end, Show = function() end }
K.ns.Blood._addGrudgeLines(fakeTip)
check(tipLines[1] and tipLines[1]:find("GRUDGE: 1 wrong unavenged", 1, true) and tipLines[2]:find("Camped", 1, true), "tooltip warns about the grudge")
-- an Alliance member cannot avenge by hand; an officer can
check(not KD.Put("avenged", ag, { by = "Kurdran", how = "officer", ts = 1 }, true), "member can't mark an Alliance grudge avenged")
check(not KD.Put("avenged", ag, { by = "Kurdran", how = "slain", ts = 1 }, true), "Alliance grudge isn't avenged by a kill")
-- Kurdran kills an elf and then Grubnak
K.units.nameplate2 = { name = "Sylvanor", race = "BloodElf", faction = "Horde" }
H.fire(K, "NAME_PLATE_UNIT_ADDED", "nameplate2")
H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Sylvanor dies, honorable kill Rank: Sentinel (Estimated Honor Points: 12)")
K.hk = 41
H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Grubnak dies, honorable kill Rank: Grunt (Estimated Honor Points: 9)")
H.run(12)
check(AD.Avenged(hg) and AD.Avenged(hg).by == "Kurdran" and AD.Avenged(hg).how == "slain", "Horde grudge avenged on the kill, everywhere")
Hh.ns.ToggleMain("grudges")
H.run(1)
local gtab2
for _, f in ipairs(Hh.frames) do if f.list and f.writeButton and f.targetButton then gtab2 = f end end
local stamped = false
for _, item in ipairs(gtab2.list.items) do if item.data == hg and item.cols[5]:find("AVENGED", 1, true) then stamped = true end end
check(stamped, "book shows the grudge as AVENGED")
local cheer = false
for _, m in ipairs(D.chat) do if m:find("GRUDGE AVENGED", 1, true) and m:find("Grubnak", 1, true) then cheer = true end end
check(cheer, "guild hears the grudge was avenged")
local hk, elves, av = A.ns.Blood.Tally("Kurdran")
check(hk == 41 and elves == 1 and av == 1, "Blood Tally shared: 41 Horde, 1 elf, 1 avenged")
-- the same elf counts once an hour
H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Sylvanor dies, honorable kill Rank: Sentinel (Estimated Honor Points: 12)")
H.run(12)
check(select(2, A.ns.Blood.Tally("Kurdran")) == 1, "the same elf only counts once an hour")
H.clock = H.clock + 3700
H.server = H.server + 3700
H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Sylvanor dies, honorable kill Rank: Sentinel (Estimated Honor Points: 12)")
H.run(12)
check(select(2, A.ns.Blood.Tally("Kurdran")) == 2, "an hour later the same elf counts again")
K.target = { name = "Aelindra", race = "NightElf" }
H.fire(K, "CHAT_MSG_SYSTEM", "Kurdran has defeated Aelindra in a duel")
H.run(12)
check(select(2, A.ns.Blood.Tally("Kurdran")) == 2, "duels don't count")
K.target = nil
-- Elfbane rules: elf kills count in a party and in a raid, target or not
K.units.nameplate3 = { name = "Vaelith", race = "BloodElf", faction = "Horde" }
H.fire(K, "NAME_PLATE_UNIT_ADDED", "nameplate3")
K.units.nameplate4 = { name = "Seryn", race = "BloodElf", faction = "Horde" }
H.fire(K, "NAME_PLATE_UNIT_ADDED", "nameplate4")
K.inGroup = true
H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Vaelith dies, honorable kill Rank: Scout (Estimated Honor Points: 5)")
H.run(12)
check(select(2, A.ns.Blood.Tally("Kurdran")) == 3, "party kill on an elf you didn't target counts")
K.target = { name = "Seryn", race = "BloodElf" }
H.fire(K, "PLAYER_TARGET_CHANGED")
H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Seryn dies, honorable kill Rank: Scout (Estimated Honor Points: 5)")
H.run(12)
check(select(2, A.ns.Blood.Tally("Kurdran")) == 4, "party kill on your target counts")
K.inGroup, K.inRaid = false, true
H.clock = H.clock + 3700; H.server = H.server + 3700
H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Seryn dies, honorable kill Rank: Scout (Estimated Honor Points: 5)")
H.run(12)
check(select(2, A.ns.Blood.Tally("Kurdran")) == 5, "elf kills in a raid count")
K.inRaid = false
K.target = nil
-- Forever's Horde Sky Elves: counted whatever the game calls the race internally
K.units.nameplate5 = { name = "Lyriel", race = "Skyborne", raceName = "Windshaper Skyborne", faction = "Horde" }
H.fire(K, "NAME_PLATE_UNIT_ADDED", "nameplate5")
local beforeElves = select(2, A.ns.Blood.Tally("Kurdran")) or 0
H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Lyriel dies, honorable kill Rank: Scout (Estimated Honor Points: 5)")
H.run(12)
check(select(2, A.ns.Blood.Tally("Kurdran")) == beforeElves + 1, "a Windshaper Skyborne counts as an elf")
check(K.ns.db.lastKills[1].name == "Lyriel" and K.ns.db.lastKills[1].raceName == "Windshaper Skyborne", "last kills remember the race seen")
K.env.SlashCmdList.IRONFORGED("kills")

check(K.ns.Blood.ELF_RULES:find("Battleground kills don't count", 1, true) and K.ns.Blood.ELF_RULES:find("once an hour", 1, true), "Elfbane rules written for the tooltip")
check(K.ns.Blood.AVENGED_RULES:find("open grudge", 1, true), "Avenged rules written for the tooltip")
-- seeing a grudged foe dead does not avenge the grudge
check(Hh.ns.Data.Put("grudges", "zug", { against = "Zug", faction = "Horde", deed = "Ganked lowbies", ts = 4 }), "second Horde grudge")
H.run(5)
D.units.nameplate3 = { name = "Zug", race = "Troll", faction = "Horde", dead = true }
H.fire(D, "NAME_PLATE_UNIT_ADDED", "nameplate3")
H.run(5)
check(AD.Avenged("zug") == nil, "seeing them dead doesn't avenge the grudge")
-- officer avenges the Alliance grudge
check(B.ns.Blood.MarkAvenged(ag, "Dagna"), "officer marks Alliance grudge avenged")
H.run(5)
check(KD.Avenged(ag) and KD.Avenged(ag).by == "Dagna", "Alliance avenging synced")
check(not KD.Delete("avenged", ag), "member can't reopen")
-- Blood Tally tab
A.ns.ToggleMain("blood")
H.run(1)
local btab
for _, f in ipairs(A.frames) do if f.mine and f.list and f.note then btab = f end end
check(btab and btab.list.items[1] and btab.list.items[1].data == "Kurdran", "Kurdran tops the Blood Tally")

-- First and last names (Forever)
table.insert(H.ROSTER, { "Thrain Ironbeard-Forever", "Vanguard", 8, 30, "Warrior", "WARRIOR" })
for _, c in ipairs({ A, K, Hh }) do H.fire(c, "GUILD_ROSTER_UPDATE") end
H.run(2)
check(not Hh.ns.Data.Put("grudges", "thrain ironbeard", { against = "Thrain Ironbeard", faction = "Horde", deed = "x", ts = 9 }, true), "guildmate with surname can't be grudged")
check(not Hh.ns.Data.Put("grudges", "thrain", { against = "Thrain", faction = "Horde", deed = "x", ts = 9 }, true), "bare first name of a guildmate is refused")
check(Hh.ns.Data.Put("grudges", "thrain bloodaxe", { against = "Thrain Bloodaxe", faction = "Horde", deed = "Stole our kills", ts = 9 }), "different surname is fine")
H.run(5)
K.target = { name = "Thrain", surname = "Bloodaxe", race = "Orc", faction = "Horde" }
K.subzone = "Refuge Pointe"
K.ns.ToggleMain("grudges")
local gtab3
for _, f in ipairs(K.frames) do if f.list and f.writeButton and f.targetButton then gtab3 = f end end
gtab3.targetButton.__scripts.OnClick(gtab3.targetButton)
local kdlg = K.env.IronforgedDialog
local prefilledName, prefilledZone = false, false
for _, f in ipairs(K.frames) do
  if f.__kind == "EditBox" and f.__text == "Thrain Bloodaxe" then prefilledName = true end
  if f.__kind == "EditBox" and f.__text == "Refuge Pointe, Arathi Highlands" then prefilledZone = true end
end
check(prefilledName, "Grudge my target fills in first and last name")
check(prefilledZone, "Grudge my target fills in the zone")
H.fire(K, "PLAYER_TARGET_CHANGED")
H.run(3)
local found = false
for _, m in ipairs(K.chat) do if m:find("GRUDGED FOE IS NEAR", 1, true) and m:find("Thrain Bloodaxe", 1, true) then found = true end end
check(found, "grudged foe with surname recognized")
H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Thrain Bloodaxe dies, honorable kill Rank: Scout (Estimated Honor Points: 5)")
H.run(6)
check(AD.Avenged("thrain bloodaxe") ~= nil, "surname foe avenged on kill")
K.target = nil

-- Cheers
K.bags[3] = { id = 2686, name = "Thunder Ale", count = 3 }
D.bags[1] = { id = 4540, name = "Tough Hunk of Bread", count = 5 }
D.bags[2] = { id = 99999, name = "Dark Iron Stout", count = 1 }
local beforeCount = 0
for _, c in pairs(H.clients) do beforeCount = beforeCount + #c.guildChat end
K.ns.Cheers.Call()
H.run(3)
check(not (D.env.IronforgedCheersFrame and D.env.IronforgedCheersFrame:IsShown()), "non-officers can't call for cheers")
A.ns.Cheers.Call()
H.run(3)
local kf = K.env.IronforgedCheersFrame
check(kf and kf:IsShown(), "cheers popup shown to guildmates")
local kd = K.env.IronforgedCheersDrink
check(kd and kd:GetAttribute("type") == "item" and kd:GetAttribute("item") == "item:2686" and kd:IsEnabled(), "drink button set to the Thunder Ale")
check(kd.__text:find("Thunder Ale", 1, true) ~= nil, "button names the drink")
local dd = D.env.IronforgedCheersDrink
check(dd and dd:GetAttribute("item") == "item:99999", "an unknown stout is found by its name")
local hd = Hh.env.IronforgedCheersDrink
check(hd and not hd:IsEnabled() and hd.__text:find("No ale", 1, true), "no ale, no drink button")
-- Kurdran clicks and drinks
kd.__scripts.PostClick(kd)
K.bags[3].count = 2
H.fire(K, "BAG_UPDATE_DELAYED")
H.run(4)
local heard = false
for _, m in ipairs(K.chat) do if m:find("You chug a Thunder Ale to Thorin. First to drink!", 1, true) then heard = true end end
local spam = false
for _, c in pairs(H.clients) do for _, m in ipairs(c.guildChat) do if m:find(" chug", 1, true) then spam = true end end end
check(heard and not spam, "the drinker sees their drink, and guild chat stays quiet")
check(D.env.IronforgedCheersFrame.drinkers.__text:find("Kurdran", 1, true) ~= nil, "popup lists who has drunk")
check(not kd:IsEnabled(), "one ale per call")
A.ns.Cheers.Call()
H.run(2)
local again = 0
for _, m in ipairs(A.guildChat) do if m:find("CHEERS!", 1, true) then again = again + 1 end end
check(again == 1, "officer cooldown between calls")
local afterCount = 0
for _, c in pairs(H.clients) do afterCount = afterCount + #c.guildChat end
check(afterCount == beforeCount + 1 and #A.guildChat > 0 and A.guildChat[#A.guildChat]:find("CHEERS!", 1, true), "cheers: only the call goes to guild chat, not the drinks")

-- A call gets through a sync backlog, and reaches guildmates who are mid-fight
do
  kf:Hide()
  H.clock = H.clock + 120 -- past the officer cooldown
  for i = 1, 300 do A.ns.Comm.Send({ op = "S", n = "backlog " .. i, z = "x" }, "GUILD") end
  K.inCombat = true
  A.ns.Cheers.Call()
  H.run(3)
  check(not kf:IsShown(), "a guildmate mid-fight gets no popup yet")
  check(A.ns.Comm.QueueLength() > 200, "with 300 sync messages still waiting...")
  K.inCombat = false
  H.fire(K, "PLAYER_REGEN_ENABLED"); H.run(1)
  check(kf:IsShown() and kf.sub.__text:find("Thorin", 1, true), "...the call still got through, and pops up when the fight ends")
  kf:Hide()
  -- the caller mid-fight still gets the call out
  H.clock = H.clock + 120
  A.inCombat = true
  A.ns.Cheers.Call()
  H.run(3)
  A.inCombat = false
  check(kf:IsShown(), "an officer can call for cheers mid-fight")
  local told = false
  for _, l in ipairs(A.chat or {}) do if l:find("Your call went out to the hold", 1, true) then told = true end end
  check(told, "the caller is told once the call has gone out")
  kf:Hide()
  H.run(300) -- let the backlog drain
end

-- What the cheers is for: the officer's button asks, and the reason goes to guild chat, the banner and the popup
do
  H.clock = H.clock + 120
  local UIa, spec = A.ns.UI, nil
  local real = UIa.OpenForm
  UIa.OpenForm = function(sp) spec = sp end
  A.ns.Cheers.Ask()
  UIa.OpenForm = real
  check(spec and spec.fields[2].key == "reason", "Call for Cheers asks what it's for")
  spec.onSave({ reason = "Ragnaros is dead!" })
  H.run(3)
  check(A.guildChat[#A.guildChat] == 'CHEERS! Thorin raises a mug to the hold for "Ragnaros is dead!". Grab an ale and drink!', "the reason is in the guild chat call")
  check(kf:IsShown() and kf.sub.__text:find("For: Ragnaros is dead!", 1, true), "guildmates' popups show what the cheers is for")
  kf:Hide()
  H.clock = H.clock + 120
  spec = nil
  UIa.OpenForm = function(sp) spec = sp end
  A.ns.Cheers.Ask()
  UIa.OpenForm = real
  spec.onSave({ reason = "  " })
  H.run(3)
  check(A.guildChat[#A.guildChat] == "CHEERS! Thorin raises a mug to the hold. Grab an ale and drink!" and not kf.sub.__text:find("For:", 1, true),
    "an empty reason is a plain cheers")
  kf:Hide()
  H.clock = H.clock + 120
  A.ns.Cheers.Call("Thane's |cffff0000name day")
  H.run(3)
  check(kf.sub.__text:find("For: Thane's /cffff0000name day", 1, true), "the reason can't carry chat colour codes")
  kf:Hide()
end

-- No ale when the call comes? Buy one and the call can still be answered
do
  H.clock = H.clock + 120
  M.bags = {}
  A.ns.Cheers.Call("Fresh casks")
  H.run(3)
  local mf, md = M.env.IronforgedCheersFrame, M.env.IronforgedCheersDrink
  check(mf and mf:IsShown() and not md:IsEnabled() and md.__text == "No ale in your bags", "without ale the button waits")
  M.bags[2] = { id = 2686, name = "Thunder Ale", count = 1 }
  H.fire(M, "BAG_UPDATE_DELAYED"); H.run(1)
  check(md:IsEnabled() and md:GetAttribute("item") == "item:2686", "buying an ale wakes the button up")
  mf:Hide()
  M.bags[2] = nil
  H.fire(M, "BAG_UPDATE_DELAYED"); H.run(1)
  check(not mf:IsShown(), "a closed popup stays closed while there's still no ale")
  M.bags[3] = { id = 2596, name = "Skin of Dwarven Stout", count = 2 }
  H.fire(M, "BAG_UPDATE_DELAYED"); H.run(1)
  check(mf:IsShown() and md:IsEnabled() and md:GetAttribute("item") == "item:2596", "a closed popup comes back once a drink is bought")
  md.__scripts.PostClick(md)
  M.bags[3].count = 1
  H.fire(M, "BAG_UPDATE_DELAYED"); H.run(2)
  local saw = false
  for _, l in ipairs(M.chat) do if l:find("You chug a Skin of Dwarven Stout to Thorin", 1, true) then saw = true end end
  check(saw and mf.drinkers.__text:find(M.ns.PlayerName():match("^(%S+)") or "", 1, true), "and that drink counts for the call")
  mf:Hide()
  M.bags = {}
end

-- Cross Gambling
check(D.ns.Gamble._parseRoll("Kurdran rolls 57 (1-100)") == "Kurdran", "roll message parsed")
K.ns.Gamble.Open(100)
check(not K.ns.Gamble.game, "only Nobles and above can host")
-- a game can open outside a raid; the rolling has to happen in one
D.ns.Gamble.Open(20); H.run(2)
check(D.ns.Gamble.game and K.ns.Gamble.game and K.ns.Gamble.game.host == "Dagna", "a Noble opens a game outside a raid")
local gpost = false
for _, m in ipairs(D.guildChat) do if m:find("Rolls happen in Dagna's raid", 1, true) then gpost = true end end
check(gpost, "guild told to type 1 and get into the raid")
K.ns.Gamble.Join(); M.ns.Gamble.Join(); H.run(2)
check(#D.ns.Gamble.game.order == 2, "join by typing 1 in guild chat")
D.ns.Gamble.StartRolling()
check(D.ns.Gamble.game.phase == "open", "rolling waits until the host is in a raid")
D.inRaid, K.inRaid = true, true
D.ns.Gamble.StartRolling(); H.run(2)
local prompt = false
for _, m in ipairs(D.guildChat) do if m:find("Muradin: join Dagna's raid to roll", 1, true) then prompt = true end end
check(D.ns.Gamble.game.phase == "rolling" and prompt, "players outside the raid are told to join it to roll")
local mp = M.env.IronforgedGambleFrame
check(mp and mp:IsShown() and mp.ask:IsShown() and not mp.roll:IsShown(), "outside the raid: Ask for invite, no Roll")
D.ns.Gamble.Cancel(); H.run(2)
D.inRaid, K.inRaid = false, false
A.inRaid, K.inRaid, D.inRaid, M.inRaid = true, true, true, false
A.leader = true
A.invites = {}
A.ns.settings.autoInvite = false -- hosting overrides it
A.ns.Gamble.Open(100)
H.run(2)
local raidPost, guildPost = false, false
for _, m in ipairs(A.guildChat) do
  if m:find("Type 1 to join", 1, true) then raidPost = true end
  if m:find("whisper Thorin \"inv\" for an invite", 1, true) then guildPost = true end
end
check(raidPost, "game opened in raid chat")
check(guildPost, "guild told to whisper inv to get into the raid")
local mpop = M.env.IronforgedGambleFrame
check(mpop and mpop:IsShown() and mpop.ask:IsShown(), "outside the raid: popup offers Ask for invite")
mpop.ask.__scripts.OnClick(mpop.ask)
H.run(2)
check(A.invites[#A.invites] == "Muradin", "asking whispers inv and the host invites")
M.inRaid = true
H.fire(M, "GROUP_ROSTER_UPDATE")
check(mpop.join:IsShown() and not mpop.ask:IsShown(), "in the raid: no need to ask")
A.ns.settings.autoInvite = true
check(K.env.IronforgedGambleFrame and K.env.IronforgedGambleFrame:IsShown(), "guildmates get the gambling popup")
K.ns.Gamble.Join(); D.ns.Gamble.Join(); M.ns.Gamble.Join(); A.ns.Gamble.Join()
H.run(2)
check(#A.ns.Gamble.game.order == 4, "four players joined by typing 1")
M.ns.Gamble.Leave()
H.run(2)
check(#A.ns.Gamble.game.order == 3 and #K.ns.Gamble.game.order == 3, "-1 leaves, and everyone sees the table")
A.ns.Gamble.StartRolling()
H.run(2)
check(K.ns.Gamble.game.phase == "rolling", "rolling started everywhere")
K.rollQueue = { 88 }; D.rollQueue = { 88 }; A.rollQueue = { 12 }
K.ns.Gamble.Roll(); D.ns.Gamble.Roll(); A.ns.Gamble.Roll()
H.run(3)
check(A.ns.Gamble.game.phase == "tiehigh", "tie for high goes to a re-roll")
-- a faked roll report from a player's addon is ignored
K.ns.Comm.Send({ op = "XV", id = A.ns.Gamble.game.id, roll = 100 }, "WHISPER", "Thorin"); H.run(2)
check(A.ns.Gamble.game.tieRolls["Kurdran"] == nil, "a roll reported by an addon doesn't count")
K.rollQueue = { 40 }; D.rollQueue = { 70 }
K.ns.Gamble.Roll(); D.ns.Gamble.Roll()
H.run(3)
local g = A.ns.Gamble.game
check(g.phase == "done" and g.high == "Dagna" and g.low == "Thorin" and g.owed == 76, "high wins, low pays the difference (88 - 12 = 76)")
check(A.guildChat[#A.guildChat]:find("Thorin owes Dagna 76g", 1, true), "result announced in the game's chat")
H.run(5)
local st = K.ns.Gamble.Standings()
local dag, tho
for _, x in ipairs(st) do if x.name == "Dagna" then dag = x end if x.name == "Thorin" then tho = x end end
check(dag and dag.net == 76 and tho and tho.net == -76, "Hall of Fortune synced to everyone")
-- no management buttons from the gambling page
A.ns.ToggleMain("gamble")
local gtab
for _, f in ipairs(A.frames) do if f.players and f.board then gtab = f end end
local brow
for _, row in ipairs(gtab.board.rows) do if row.item then brow = row end end
brow.__scripts.OnClick(brow, "LeftButton")
local gManage = false
for _, b in ipairs(A.env.IronforgedDialog.buttons) do if b.__text == "Manage" or b.__text == "Edit record" then gManage = true end end
check(not gManage, "no management buttons from the gambling page")
A.env.IronforgedDialog:Hide()
-- Gambling opens from the header, and the host can remove a player
A.ns.ToggleMain("roster")
local gbtn = A.env.StoneholdNone
for _, f in ipairs(A.frames) do if f.__text == "Gambling" and f.__kind == "Button" then gbtn = f end end
check(gbtn ~= nil, "Gambling button in the header")
local navGamble = 0
for _, f in ipairs(A.frames) do if f.__text == "Gambling" then navGamble = navGamble + 1 end end
check(navGamble == 1, "no Gambling entry in the side list")
A.ns.Gamble.Open(50)
H.run(2)
K.ns.Gamble.Join(); D.ns.Gamble.Join(); M.ns.Gamble.Join()
H.run(2)
gbtn.__scripts.OnClick(gbtn)
H.run(1)
local gt
for _, f in ipairs(A.frames) do if f.players and f.board then gt = f end end
local mrow
for _, row in ipairs(gt.players.rows) do if row.item and row.item.data == "Muradin" then mrow = row end end
mrow.__scripts.OnClick(mrow, "LeftButton")
local yes
for _, b in ipairs(A.env.IronforgedDialog.buttons) do if b.__text == "Yes" then yes = b end end
yes.__scripts.OnClick(yes)
H.run(2)
check(#A.ns.Gamble.game.order == 2 and #K.ns.Gamble.game.order == 2, "host removed a player by clicking their name")
A.ns.Gamble.StartRolling()
K.rollQueue = { 30 }
K.ns.Gamble.Roll()
H.run(3)
check(A.ns.Gamble.game.phase == "rolling", "still waiting on a roll")
A.ns.Gamble.Kick("Dagna")
H.run(2)
check(A.ns.Gamble.game.phase == "cancelled", "removing down to one player cancels the game")
A.inRaid, K.inRaid, D.inRaid, M.inRaid = false, false, false, false

check(not KD.Put("gambles", "Thorin#fake", { high = "Kurdran", low = "Thorin", owed = 9999, players = {} }, true), "can't record a game in someone else's name")

-- Profession directory
K.profs = { { name = "Blacksmithing", skill = 150, max = 225 }, { name = "Mining", skill = 160, max = 225 }, { name = "First Aid", skill = 141, max = 150 }, { name = "Fishing", skill = 1, max = 75 } }
K.ns.Prof.ScanSkills()
H.run(3)
H.clock = H.clock + 301; D.ns.Comm.PullCrafts(); H.run(6) -- crafts are pulled from a Longbeard on demand
check(D.ns.Data.Get("crafts", "Kurdran#First Aid") == nil and D.ns.Data.Get("crafts", "Kurdran#Fishing") == nil, "First Aid and Fishing left out")
check(D.ns.Data.Get("crafts", "Kurdran#Blacksmithing") ~= nil and D.ns.Data.Get("crafts", "Kurdran#Mining").skill == 160, "professions shared with the guild")
K.trade = { name = "Blacksmithing", skill = 151, max = 225, recipes = { [3491] = true, [2741] = true, [12259] = false } }
H.fire(K, "TRADE_SKILL_SHOW")
H.run(3)
H.clock = H.clock + 301; D.ns.Comm.PullCrafts(); H.run(6)
local kb = D.ns.Data.Get("crafts", "Kurdran#Blacksmithing")
check(kb and kb.skill == 151 and D.ns.Prof.RecipeCount(kb) == 2, "known recipes recorded when the profession window opens")
local rn = D.ns.Prof.Recipes(kb)
check(rn[1] == "Big Bronze Knife" and rn[2] == "Bronze Axe", "recipe names resolved on other clients")
local sent = K.ns.Comm.stats.sent
H.fire(K, "TRADE_SKILL_SHOW"); H.run(3)
check(K.ns.Comm.stats.sent == sent, "no resend when nothing changed")
K.trade = { name = "Blacksmithing", linked = true, skill = 300, max = 300, recipes = { [3297] = true } }
H.fire(K, "TRADE_SKILL_SHOW"); H.run(3)
H.clock = H.clock + 301; D.ns.Comm.PullCrafts(); H.run(6) -- crafts are pulled from a Longbeard on demand
check(D.ns.Prof.RecipeCount(D.ns.Data.Get("crafts", "Kurdran#Blacksmithing")) == 2, "someone else's linked profession is ignored")
check(not D.ns.Data.Put("crafts", "Kurdran#Alchemy", { prof = "Alchemy", skill = 300, max = 300 }, true), "can't write someone else's professions")
-- search the directory and ask for a craft
D.ns.ToggleMain("professions")
local pt
for _, f in ipairs(D.frames) do if f.crafters and f.recipes then pt = f end end
pt.search:SetText("bronze axe")
pt.search.__scripts.OnTextChanged(pt.search)
check(pt.recipes:IsShown() and #pt.recipes.items == 1 and pt.recipes.items[1].data.member == "Kurdran", "recipe search finds the crafter")
local before = #K.chat
pt.recipes.rows[1].__scripts.OnClick(pt.recipes.rows[1], "LeftButton")
local askB
for _, b in ipairs(D.env.IronforgedDialog.buttons) do if b.__text == "Ask" then askB = b end end
askB.__scripts.OnClick(askB)
H.run(2)
local gotReq = false
for i = before + 1, #K.chat do if K.chat[i]:find("Craft request", 1, true) and K.chat[i]:find("Bronze Axe", 1, true) then gotReq = true end end
check(gotReq and K.env.IronforgedNotice and K.env.IronforgedNotice:IsShown(), "craft request reaches the crafter privately")
pt.search:SetText(""); pt.search.__scripts.OnTextChanged(pt.search)
check(pt.profs:IsShown() and #pt.profs.items == 2, "directory opens on one row per profession")
local bsRow
for _, row in ipairs(pt.profs.rows) do if row.item and row.item.data.prof == "Blacksmithing" then bsRow = row end end
bsRow.__scripts.OnClick(bsRow, "LeftButton")
check(pt.crafters:IsShown() and #pt.crafters.items == 1 and pt.crafters.items[1].data.key == "Kurdran#Blacksmithing", "clicking a profession lists its dwarves")
pt.crafters.rows[1].__scripts.OnClick(pt.crafters.rows[1], "LeftButton")
check(pt.recipes:IsShown() and #pt.recipes.items == 2, "clicking a dwarf lists their recipes")
pt.back.__scripts.OnClick(pt.back); pt.back.__scripts.OnClick(pt.back)
check(pt.profs:IsShown(), "Back returns to the professions")
K.profs = { { name = "Blacksmithing", skill = 151, max = 225 } }
K.ns.Prof.ScanSkills(); H.run(3)
H.clock = H.clock + 301; D.ns.Comm.PullCrafts(); H.run(6) -- crafts are pulled from a Longbeard on demand
check(D.ns.Data.Get("crafts", "Kurdran#Mining") == nil, "dropped profession removed")

-- Titles
-- (their own counts match what they share, as they would in play)
D.ns.db.pvp = D.ns.db.pvp or {}; D.ns.db.pvp.Dagna = { elves = 3, avenged = 0, world = 0 }
M.ns.db.pvp = M.ns.db.pvp or {}; M.ns.db.pvp.Muradin = { elves = 40, avenged = 2, world = 0 }
D.ns.Data.Put("pvp", "Dagna", { hk = 900, elves = 3, avenged = 0 })
M.ns.Data.Put("pvp", "Muradin", { hk = 10, elves = 40, avenged = 2 })
H.run(3)
check(A.ns.Titles.Holds("Muradin", "Elfbane") and not A.ns.Titles.Holds("Dagna", "Elfbane"), "Elfbane goes to the most elves slain")
check(A.ns.Titles.Holds("Dagna", "The Hordebreaker"), "The Hordebreaker goes to the most Horde slain")
check(not K.ns.Titles.Award("Dagna", "Keg Champion"), "only officers award titles")
check(A.ns.Titles.Award("Muradin", "Keg Champion", "Drank Kurdran under the table"), "officer awards a title")
H.run(3)
check(D.ns.Titles.Text("Muradin") == "Elfbane, The Grudgebearer, Keg Champion", "titles shared, automatic ones first")
check(M.env.IronforgedNotice:IsShown() and M.env.IronforgedNotice.id == "title", "member told about their new title")
check(not A.ns.Titles.Award("Muradin", "keg champion"), "no duplicate titles")
A.ns.ToggleMain("blood")
local bt
for _, f in ipairs(A.frames) do if f.mine and f.list and not f.champs then bt = f end end
local mrow2
for _, row in ipairs(bt.list.rows) do if row.item and row.item.data == "Muradin" then mrow2 = row end end
check(mrow2 and mrow2.cells[5]:GetText():find("|cff7fff5f40", 1, true), "most elves slain highlighted in the War Hall")
check(not mrow2.cells[2]:GetText():find("[Elfbane]", 1, true), "no title tags in the War Hall")
do -- ranked by world kills, then Horde slain
  M.ns.Data.Put("pvp", "Muradin", { hk = 10, elves = 40, avenged = 2, world = 99 })
  H.run(3)
  A.ns.ToggleMain("blood"); A.ns.ToggleMain("blood")
  local first = bt.list.rows[1] and bt.list.rows[1].item
  check(first and first.data == "Muradin", "the War Hall ranks by world kills")
  M.ns.Data.Put("pvp", "Muradin", { hk = 10, elves = 40, avenged = 2 })
  H.run(3)
end
-- Titles tab: automatic holders and awarded titles
A.ns.ToggleMain("titles")
local tt
for _, f in ipairs(A.frames) do if f.awardB and f.list then tt = f end end
local sawElf, sawKeg = false, false
for _, it in ipairs(tt.list.items) do
  if it.cols[1]:find("Elfbane", 1, true) and it.cols[2]:find("Muradin", 1, true) then sawElf = true end
  if it.cols[1] == "Keg Champion" and it.cols[2]:find("Muradin", 1, true) then sawKeg = true end
end
check(sawElf and sawKeg, "Titles tab lists automatic and awarded titles")
check(tt.awardB:IsShown(), "officers can award from the Titles tab")
check(A.ns.Titles.PRESETS == nil, "no ready-made titles")
A.ns.UI.AwardTitleForm()
local tdlg = A.env.IronforgedDialog
local boxes = {}
for _, f in ipairs(A.frames) do if f.__kind == "EditBox" and f:GetParent() == tdlg.body then boxes[#boxes + 1] = f end end
boxes[1]:SetText("Ale-Sworn")
local awardBtn
for _, b in ipairs(tdlg.buttons) do if b.__text == "Award" then awardBtn = b end end
awardBtn.__scripts.OnClick(awardBtn); H.run(2)
local gotAle = false
for _, t in ipairs(D.ns.Titles.Of(A.ns.rosterList[1])) do if t.title == "Ale-Sworn" then gotAle = true end end
check(gotAle, "award form on the Titles tab: pick a dwarf, type a title")
A.ns.ToggleMain("blood")
mrow2.__scripts.OnClick(mrow2, "LeftButton")
local hasManage, hasAward = false, false
for _, b in ipairs(A.env.IronforgedDialog.buttons) do
  if b.__text == "Manage" or b.__text == "Edit record" then hasManage = true end
  if b.__text == "Award title" then hasAward = true end
end
check(not hasManage and not hasAward, "no management or title buttons from the War Hall")
local tkey
for _, t in ipairs(A.ns.Titles.Of("Muradin")) do if t.key then tkey = t.key end end
A.ns.Titles.Strip(tkey); H.run(3)
check(D.ns.Titles.Text("Muradin") == "Elfbane, The Grudgebearer", "officer strips a title")

-- Challenges
local CK = K.ns.Challenges
K.level = 5
local late = CK.Start("slayer")
check(late and K.ns.Data.Get("challenges", late).startLevel == 5, "challenges can start at any level")
check(A.ns.Challenges.Label(K.ns.Data.Get("challenges", late)) == "Slayer (from level 5)", "start level shown")
CK.Abandon(late)
K.level = 1
K.equip[5] = 6125; K.equip[3] = 1000; K.equip[4] = 45; K.equip[19] = 5976; K.equip[16] = 25
K.pvp = true
local slayerKey = CK.Start("slayer")
H.run(2)
check(slayerKey and K.equip[5] == nil and K.equip[3] == nil and K.equip[4] == nil and K.equip[19] == nil and K.equip[16] == 25, "Slayer takes off chest, shoulders, shirt and tabard, leaves the weapon")
check(D.ns.Data.Get("challenges", slayerKey) and D.ns.Data.Get("challenges", slayerKey).status == "active", "challenge shared with the guild")
-- bags full: a chest piece that can't come off fails the challenge after a minute
local savedBags = K.bags
K.bags = {}
for i = 1, 16 do K.bags[i] = { id = 1, count = 1, name = "Junk" } end
K.equip[5] = 6125
H.fire(K, "PLAYER_EQUIPMENT_CHANGED", 5)
H.run(1)
check(K.ns.Data.Get("challenges", slayerKey).status == "active", "warned first, not failed at once")
H.run(70)
local sd = D.ns.Data.Get("challenges", slayerKey)
check(sd.status == "failed" and sd.reason:find("chest", 1, true), "wearing chest armor fails Slayer")
K.bags = savedBags; K.equip[5] = nil
-- Outlander is retired: no new runs, but one already under way is still enforced
check(not CK.Start("selfmade"), "Outlander can't be started any more")
local smKey = K.ns.PlayerName() .. "#oldoutlander"
K.ns.Data.Put("challenges", smKey, { name = "Outlander", rules = CK.PRESETS.selfmade.rules, preset = "selfmade", ts = K.ns.Now(),
  startLevel = 1, lvl = 1, status = "active" }); H.run(2)
H.fire(K, "TRADE_SHOW"); H.fire(K, "MAIL_SHOW"); H.fire(K, "AUCTION_HOUSE_SHOW")
check(K.closed.trade and K.closed.mail and K.closed.ah, "an Outlander run already under way still shuts trade, mail and the auction house")
local olKey = CK.Start("onelife")
H.fire(K, "PLAYER_DEAD"); H.run(2)
check(K.ns.Data.Get("challenges", olKey).status == "failed", "One Life ends on death")
check(K.ns.Data.Get("challenges", smKey).status == "active", "other challenges carry on")
H.fire(K, "PLAYER_LEVEL_UP", 60); H.run(2)
check(D.ns.Data.Get("challenges", smKey).status == "completed" and D.ns.Data.Get("challenges", smKey).lvl == 60, "completed at max level")
-- Dwarf Found
local dfKey = CK.Start("dwarffound")
K.closed.mail, K.closed.ah = nil, nil
H.fire(K, "MAIL_SHOW"); H.fire(K, "AUCTION_HOUSE_SHOW")
check(K.closed.mail and K.closed.ah, "Dwarf Found shuts the mailbox and the auction house")
K.units.NPC = { name = "Hilda", race = "Human" }
K.closed.trade = nil
H.fire(K, "TRADE_SHOW")
check(K.closed.trade, "Dwarf Found cancels trades with non-dwarves")
K.units.NPC = { name = "Dagna", race = "Dwarf" }
K.closed.trade = nil
H.fire(K, "TRADE_SHOW")
check(not K.closed.trade, "trading with a dwarf is fine")
K.units.NPC = nil
K.inGroup = true
K.units.party1 = { name = "Dagna", race = "Dwarf" }
H.fire(K, "GROUP_ROSTER_UPDATE"); H.run(20)
check(not K.left, "grouping with dwarves is fine")
K.units.party2 = { name = "Hilda", race = "Human" }
H.fire(K, "GROUP_ROSTER_UPDATE"); H.run(5)
check(not K.left, "a warning first")
H.run(15)
check(K.left, "leaves a group with a non-dwarf in it")
local warnings = 0
H.fire(K, "GROUP_ROSTER_UPDATE"); H.run(3)
for _, m in ipairs(K.chat) do if m:find("is no dwarf", 1, true) then warnings = warnings + 1 end end
check(warnings == 1, "warned once, not again while leaving")
-- an instance (group finder) group may hold non-dwarves
K.left = false
K.instanceGroup = true
H.run(15)
H.fire(K, "GROUP_ROSTER_UPDATE"); H.run(30)
check(not K.left, "non-dwarves are fine in an instance group")
-- ...but a home party built before queueing still has to be all dwarves
K.homeParty = { "Dagna", "Hilda" }
H.fire(K, "GROUP_ROSTER_UPDATE"); H.run(40)
check(K.left and K.leftCategory == 1, "leaves the home party, not the instance group, when it holds a non-dwarf")
K.homeParty = nil
K.instanceGroup = false
K.inGroup = false
H.fire(K, "GROUP_ROSTER_UPDATE")
K.units.party1, K.units.party2 = nil, nil
H.fire(K, "PARTY_INVITE_REQUEST", "Hilda")
check(K.declined, "declines invites from non-dwarf guildmates")
CK.Abandon(dfKey)
-- Slayer: the addon never touches the PvP flag itself (Blizzard blocks that); it warns and fails
local pvpCalls = 0
local realSet, realToggle = K.env.SetPVP, K.env.TogglePVP
K.env.SetPVP = function(...) pvpCalls = pvpCalls + 1; return realSet(...) end
K.env.TogglePVP = function(...) pvpCalls = pvpCalls + 1; return realToggle(...) end
K.pvp = false
local slayer2 = CK.Start("slayer"); H.run(3)
local asked = false
for _, m in ipairs(K.chat) do if m:find("Type |cffffd040/pvp|r within", 1, true) then asked = true end end
check(asked and K.env.IronforgedNotice:IsShown() and K.env.IronforgedNotice.id == "pvp", "not flagged: told to type /pvp")
check(pvpCalls == 0, "the addon never calls the protected PvP functions")
K.pvp = true; H.fire(K, "PLAYER_FLAGS_CHANGED", "player"); H.run(70)
check(K.ns.Data.Get("challenges", slayer2).status == "active", "flagging in time keeps the challenge")
K.pvp = false; H.fire(K, "PLAYER_FLAGS_CHANGED", "player"); H.run(30)
check(K.ns.Data.Get("challenges", slayer2).status == "active", "a minute to flag again before failing")
H.run(40)
local s2 = K.ns.Data.Get("challenges", slayer2)
check(s2.status == "failed" and s2.reason:find("PvP", 1, true), "Slayer fails if not flagged within a minute")
check(pvpCalls == 0, "still no protected calls")
-- dungeons drop the flag: Slayer rests inside and gives a minute after leaving
CK.Remove(slayer2); H.run(1)
K.pvp = true
local slayer3 = CK.Start("slayer"); H.run(3)
K.instanceType = "party"; K.pvp = false; H.fire(K, "PLAYER_ENTERING_WORLD"); H.fire(K, "PLAYER_FLAGS_CHANGED", "player"); H.run(600)
check(K.ns.Data.Get("challenges", slayer3).status == "active", "Slayer: ten minutes unflagged inside a dungeon is fine")
K.instanceType = "raid"; H.run(300)
check(K.ns.Data.Get("challenges", slayer3).status == "active", "Slayer: inside a raid is fine too")
K.instanceType = nil; H.fire(K, "PLAYER_ENTERING_WORLD"); H.run(12)
local told = false
for _, m in ipairs(K.chat) do if m:find("the dungeon took your PvP flag", 1, true) then told = true end end
check(told and K.ns.Data.Get("challenges", slayer3).status == "active", "Slayer: leaving the dungeon unflagged gives a minute, with the reason")
K.pvp = true; H.fire(K, "PLAYER_FLAGS_CHANGED", "player"); H.run(90)
check(K.ns.Data.Get("challenges", slayer3).status == "active", "Slayer: flagging after the dungeon keeps it going")
K.instanceType = "party"; K.pvp = false; H.run(60)
K.instanceType = nil; H.run(75)
check(K.ns.Data.Get("challenges", slayer3).status == "failed", "Slayer: not flagging within a minute of leaving still fails")
K.env.SlashCmdList.IRONFORGED("pvp")
check(pvpCalls == 0, "/hold pvp only reports")
K.env.SetPVP, K.env.TogglePVP = realSet, realToggle

-- audit: experience gained while Ironforged was off leaves a quiet note on the challenge
K.level, K.xp = 20, 100
local ak = CK.Start(nil, "Audit Me", "Play fair.")
H.run(2)
CK.SaveSnapshot()
local chatBefore = #A.chat
K.xp = 900 -- a little experience the addon didn't see (a crash, say): no note
CK.Audit(true); H.run(2)
check((tonumber(D.ns.Data.Get("challenges", ak).flags) or 0) == 0, "experience within the same level leaves no note")
CK.SaveSnapshot()
K.level = 21 -- a level gained with the addon off
CK.Audit(true); H.run(2)
local ad = D.ns.Data.Get("challenges", ak)
check(ad.flags == 1 and ad.audit:find("level 20 to 21", 1, true), "a level gained with the addon off leaves a note")
local announced = false
for i = chatBefore + 1, #A.chat do if A.chat[i]:find("Audit Me", 1, true) or A.chat[i]:find("without Ironforged", 1, true) then announced = true end end
check(not announced, "nothing is announced")
check(not A.ns.Challenges.Label(ad):find("FLAG", 1, true), "nothing on the tooltip")
CK.Audit(true); H.run(2)
check(D.ns.Data.Get("challenges", ak).flags == 1, "no new note when nothing was missed")
-- another computer (no snapshot here): XP within the same level isn't counted, a new level is
K.ns.db.xpSnap = nil
K.xp = 1500
CK.Audit(true); H.run(2)
check(D.ns.Data.Get("challenges", ak).flags == 1, "same level on another computer: no note")
K.ns.db.xpSnap = nil
K.level = 23
CK.Audit(true); H.run(2)
local ad2 = D.ns.Data.Get("challenges", ak)
check(ad2.flags == 2 and ad2.audit:find("level 21 to 23", 1, true), "levels gained with the addon off: noted")
CK.Abandon(ak); H.run(1)
K.level, K.xp = 1, 0
-- leveling before the guild has synced still counts as playing with the addon on
do
  K.level, K.xp = 10, 0
  K.ns.db.xpSnap[K.ns.PlayerName()] = nil -- a fresh character
  local bk = CK.Start(nil, "Fresh Dwarf", "Play fair.")
  H.run(2)
  CK.SaveSnapshot()
  -- the guild isn't ready yet, but experience keeps being saved
  local realReady = K.ns.Data.Ready
  K.ns.Data.Ready = function() return false end
  K.level = 14
  H.fire(K, "PLAYER_XP_UPDATE", "player")
  K.ns.Data.Ready = realReady
  check(K.ns.db.xpSnap[K.ns.PlayerName()].lv == 14, "experience is saved before the guild has synced")
  CK.Audit(true); H.run(2)
  check((tonumber(D.ns.Data.Get("challenges", bk).flags) or 0) == 0, "and the next check finds no gap")
  CK.Abandon(bk); H.run(1)
  K.level, K.xp = 1, 0
end

-- the snapshot never goes backwards: logging out (or the moment of a level-up) can report
-- an old level with no experience, and that mustn't read as play with the addon off next time
do
  K.level, K.xp = 32, 5000
  K.ns.db.xpSnap[K.ns.PlayerName()] = nil
  local sk = CK.Start(nil, "Snapshot Check", "Play fair.")
  H.run(2)
  CK.SaveSnapshot()
  K.level, K.xp = 33, 100
  H.fire(K, "PLAYER_LEVEL_UP", 33); H.fire(K, "PLAYER_XP_UPDATE", "player"); H.run(1)
  -- logging out: the game reports level 32 with no experience
  K.level, K.xp = 32, 0
  H.fire(K, "PLAYER_LOGOUT"); H.fire(K, "PLAYER_XP_UPDATE", "player"); H.run(1)
  check(K.ns.db.xpSnap[K.ns.PlayerName()].lv == 33, "a bad reading while logging out doesn't lower the snapshot")
  -- next login, at 33: no note
  K.level, K.xp = 33, 100
  CK.Audit(true); H.run(2)
  check((tonumber(D.ns.Data.Get("challenges", sk).flags) or 0) == 0, "and the next login finds no gap")
  -- the moment of a level-up: experience resets before the level does
  K.level, K.xp = 33, 0
  H.fire(K, "PLAYER_XP_UPDATE", "player")
  H.fire(K, "PLAYER_LEVEL_UP", 34); H.run(1)
  check(K.ns.db.xpSnap[K.ns.PlayerName()].lv == 34, "a level-up is saved at the new level straight away")
  CK.Abandon(sk); H.run(1)
  K.level, K.xp = 1, 0
end

-- notes left by the old checks are never shown, even before their owner logs in to clear them
check(not A.ns.Challenges.Flagged({ flags = 3, audit = "Played without Ironforged: level 30 to 31 (2026-11-19)." }),
  "an old false note isn't shown to anyone")

-- old records that said "Start at level 1" get today's wording
local oldKey = "Kurdran#old1"
K.ns.Data.Put("challenges", oldKey, { name = "One Life", preset = "onelife", rules = "Start at level 1. Die once and the challenge is over.", ts = 1, startLevel = 1, lvl = 1, status = "failed" })
K.ns.Challenges.RefreshOldRules(); H.run(2)
check(not D.ns.Data.Get("challenges", oldKey).rules:find("level 1", 1, true), "old level-1 wording replaced")

-- start form shows rules for a ready-made pick, and name/rules boxes only for your own
K.ns.UI.StartChallengeForm("slayer")
local dlg = K.env.IronforgedDialog
local hasName = false
for _, f in ipairs(K.frames) do if f.__kind == "EditBox" and f:IsShown() and f:GetParent() == dlg.body then hasName = true end end
check(not hasName, "no name box for a ready-made challenge")
K.ns.UI.StartChallengeForm("custom")
hasName = false
for _, f in ipairs(K.frames) do if f.__kind == "EditBox" and f:GetParent() == dlg.body then hasName = true end end
check(hasName, "name box for your own challenge")
dlg:Hide()

-- custom, honor system
K.level = 20
local myKey = CK.Start(nil, "No Hearthstone", "Walk everywhere.")
H.run(2)
check(myKey and D.ns.Data.Get("challenges", myKey).name == "No Hearthstone", "custom challenge any level")
check(not D.ns.Data.Put("challenges", "Kurdran#x", { name = "x", status = "failed" }, true), "can't write someone else's challenge")
check(#A.ns.Challenges.Showing("Kurdran") >= 1, "guildmates' challenges listed for the roster and tooltip")
check(A.ns.Challenges.Judge == nil and A.ns.UI.JudgeChallenges == nil, "officers don't handle challenges")
K.level = 60
H.fire(K, "PLAYER_LEVEL_UP", 60); H.run(2)
check(D.ns.Data.Get("challenges", myKey).status == "completed", "your own challenge completes itself at max level")
K.level = 1

-- Greeting bar when targeting a dwarf
K.target = { name = "Dagna", race = "Dwarf" }
H.fire(K, "PLAYER_TARGET_CHANGED")
local gbar = K.env.IronforgedGreetBar
check(gbar and gbar:IsShown(), "greeting bar when targeting a dwarf")
check(K.env.IronforgedGreetHail:GetAttribute("macrotext") == "/hail" and K.env.IronforgedGreetSalute:GetAttribute("macrotext") == "/salute"
  and K.env.IronforgedGreetCheer:GetAttribute("macrotext") == "/cheer", "Hail, Salute and Cheer are secure emote buttons")
K.target = { name = "Hilda", race = "Human" }
H.fire(K, "PLAYER_TARGET_CHANGED")
check(not gbar:IsShown(), "no greeting bar for a non-dwarf")
K.target = nil
H.fire(K, "PLAYER_TARGET_CHANGED")

-- Search picker for long lists
local picked
local many = {}
for i = 1, 30 do many[#many + 1] = { text = "Dwarf" .. i, value = "v" .. i } end
many[#many + 1] = { text = "Muradin", value = "Muradin" }
A.ns.UI.Pick(nil, many, function(v) picked = v end, "Pick a dwarf")
local pk = A.env.IronforgedPicker
check(pk and pk:IsShown() and #pk.list.items == 31, "long lists open a picker with a search box")
pk.search:SetText("mura"); pk.search.__scripts.OnTextChanged(pk.search)
check(#pk.list.items == 1, "search narrows the list")
pk.list.rows[1].__scripts.OnClick(pk.list.rows[1], "LeftButton")
check(picked == "Muradin" and not pk:IsShown(), "clicking a match picks it")
A.ns.UI.Pick(nil, many, function(v) picked = v end, "Pick a dwarf")
pk.search:SetText("dwarf3"); pk.search.__scripts.OnTextChanged(pk.search)
pk.search.__scripts.OnEnterPressed(pk.search)
check(picked == "v3", "Enter picks the first match")

-- Invite from whispers
K.invites = {}
H.fire(K, "CHAT_MSG_WHISPER", " INV ", "Dagna")
check(K.invites[1] == "Dagna", "guildmate whispering inv gets invited")
H.fire(K, "CHAT_MSG_WHISPER", "can you inv me later", "Dagna")
H.fire(K, "CHAT_MSG_WHISPER", "inv", "Grubnak")
check(#K.invites == 1, "only the keyword, and only guildmates by default")
K.ns.settings.inviteAnyone = true
H.fire(K, "CHAT_MSG_WHISPER", "inv", "Grubnak")
check(K.invites[2] == "Grubnak", "anyone can be invited when allowed")
K.ns.settings.inviteAnyone = false
K.ns.settings.inviteKeyword = "inv, 123"
H.fire(K, "CHAT_MSG_WHISPER", "123", "Muradin")
check(K.invites[3] == "Muradin", "custom keywords work")
K.ns.settings.autoInvite = false
H.fire(K, "CHAT_MSG_WHISPER", "inv", "Muradin")
check(#K.invites == 3, "auto invite can be turned off")
K.ns.settings.autoInvite = true
K.ns.settings.inviteKeyword = "inv"
K.invites = {}

-- Looking for Dwarf
local LK = K.ns.LFD
D.level, M.level = 33, 50 -- Gnomeregan is 29-38: Dagna's in range, Muradin isn't
local postKey = LK.Post("Gnomeregan", 2, "Meet at the tram")
H.run(3)
check(not M.env.IronforgedNotice:IsShown() or M.env.IronforgedNotice.id ~= "lfd", "a guildmate outside the dungeon's level range gets no popup")
check(#M.ns.LFD.Posts() == 1, "but still sees the post in the tab")
local gp = D.ns.Data.Get("lfd", postKey)
check(gp and gp.dungeon == "gnomer" and gp.min == 29 and gp.max == 38, "a dungeon post carries its level range")
check(postKey and #D.ns.LFD.Posts() == 1, "group post reaches the guild")
check(D.env.IronforgedNotice:IsShown() and D.env.IronforgedNotice.id == "lfd", "guildmates get a sign-up popup")
local healB
for _, b in ipairs(D.env.IronforgedNotice.buttons) do if b.__text == "Healer" then healB = b end end
healB.__scripts.OnClick(healB)
H.run(3)
local joins = LK.Joins(postKey)
check(#joins == 1 and joins[1].member == "Dagna" and joins[1].role == "healer", "signed up as healer from the popup")
check(K.env.IronforgedNotice:IsShown() and K.env.IronforgedNotice.id == "lfdjoin", "leader told who answered")
local invB
for _, b in ipairs(K.env.IronforgedNotice.buttons) do if b.__text == "Invite" then invB = b end end
invB.__scripts.OnClick(invB)
check(K.invites[1] == "Dagna", "leader invites from the popup")
check(not M.ns.Data.Put("lfdjoin", postKey .. "#Dagna", { role = "tank", ts = 1 }, true), "can't sign someone else up")
check(not M.ns.Data.Put("lfd", "Kurdran#fake", { what = "x", need = 1, ts = 1 }, true), "can't post in someone else's name")
M.ns.LFD.Join(postKey, "tank"); H.run(3)
check(LK.IsFull(postKey), "post fills up")
H.clock = H.clock + 7300
check(#D.ns.LFD.Posts() == 0, "posts close after two hours")
LK.Sweep(); H.run(3)
check(D.ns.Data.Get("lfd", postKey) == nil and #D.ns.LFD.Joins(postKey) == 0, "expired post and sign-ups cleaned up")
local p2 = LK.Post("Deadmines", 4); H.run(2)
local p3 = LK.Post("Stockades", 3); H.run(2)
check(#D.ns.LFD.Posts() == 1 and D.ns.LFD.Posts()[1].data.what == "Stockades", "one post per leader")
do -- level ranges: names and short names, posts that aren't dungeons, edges of the range
  local LD = D.ns.LFD
  check(LD.MatchDungeon("BRD jailbreak").key == "brd" and LD.MatchDungeon("need tank for sm lib").key == "smlib", "short names pick the dungeon")
  check(LD.MatchDungeon("dm east").key == "dme" and LD.MatchDungeon("DM").key == "dm", "DM is Deadmines, DM East is Dire Maul")
  check(LD.MatchDungeon("Hall of Thanes").key == "hot" and LD.MatchDungeon("krol'dok run").key == "kroldok"
    and LD.MatchDungeon("Alcaz Island Prison").key == "alcaz" and LD.MatchDungeon("Barrow Deeps").key == "barrow", "Forever's new dungeons and raids are on the list")
  check(#LD.DUNGEONS == 38, "every Forever dungeon and raid is listed")
  check(LD.MatchDungeon("quest help in Westfall") == nil, "plain posts aren't dungeons")
  local r = { min = 29, max = 38 }
  check(LD.InRange(r, 29) and LD.InRange(r, 38) and not LD.InRange(r, 28) and not LD.InRange(r, 39), "the range includes both ends")
  check(LD.InRange({}, 5), "posts with no range are for everyone")
  -- a plain post pops up for everyone, any level
  M.env.IronforgedNotice:Hide()
  local qk = LK.Post("Hogger, need help", 2); H.run(3)
  check(M.env.IronforgedNotice:IsShown() and M.env.IronforgedNotice.id == "lfd", "a post that isn't a dungeon pops up for every level")
  check(D.ns.Data.Get("lfd", qk).min == nil, "and carries no range")
  -- the tab: the Dungeon button fills in the name, and the range shows in the list
  K.ns.ToggleMain("lfd")
  local lt
  for _, f in ipairs(K.frames) do if f.dungeonB and f.what then lt = f end end
  check(lt ~= nil, "the tab has a Dungeon button")
  if lt then
    local okP = pcall(K.ns.UI.PickDungeon, lt.dungeonB, function(dg) lt.what:SetText(dg.name) end)
    check(okP, "the dungeon list opens")
  end
  M.level, D.level = 1, 1
end
do -- popups wait out combat, and instances if you've turned them off there
  local notice = M.env.IronforgedNotice
  notice:Hide()
  M.inCombat = true
  local ck = LK.Post("Help with the Defias Traitor", 2); H.run(3)
  check(not notice:IsShown(), "no group popup in combat")
  M.inCombat = false
  H.fire(M, "PLAYER_REGEN_ENABLED"); H.run(2)
  check(notice:IsShown() and notice.id == "lfd", "it comes up when the fight ends")
  notice:Hide()
  -- inside a dungeon: shows by default, waits when turned off
  M.instanceType = "party"
  local ik = LK.Post("Bring ale, any dwarf", 2); H.run(3)
  check(notice:IsShown() and notice.id == "lfd", "by default it shows inside a dungeon")
  notice:Hide()
  M.ns.settings.lfdPopupInstance = false
  local ik2 = LK.Post("Hogger again, lads", 2); H.run(3)
  check(not notice:IsShown(), "with the option off, nothing pops up inside a dungeon")
  M.instanceType = nil
  H.fire(M, "PLAYER_ENTERING_WORLD"); H.run(4)
  check(notice:IsShown() and notice.id == "lfd", "it comes up after leaving, if the post is still open")
  notice:Hide()
  M.ns.settings.lfdPopupInstance = true
  -- a post that closed while you waited doesn't come up
  M.inCombat = true
  local gone = LK.Post("Quick Wetlands run", 2); H.run(3)
  LK.Close(gone); H.run(3)
  M.inCombat = false
  H.fire(M, "PLAYER_REGEN_ENABLED"); H.run(2)
  check(not notice:IsShown(), "a post closed during the fight doesn't pop up after")
  -- the leader's "who answered" popup waits out combat too
  local lk2 = LK.Post("Stockade, two more", 2); H.run(3)
  K.inCombat = true
  K.env.IronforgedNotice:Hide()
  M.ns.LFD.Join(lk2, "tank"); H.run(3)
  check(not K.env.IronforgedNotice:IsShown(), "the leader isn't interrupted mid-fight")
  K.inCombat = false
  H.fire(K, "PLAYER_REGEN_ENABLED"); H.run(2)
  check(K.env.IronforgedNotice:IsShown() and K.env.IronforgedNotice.id == "lfdjoin", "and hears who answered once it's over")
  K.env.IronforgedNotice:Hide()
  LK.Close(lk2); H.run(3)
end

-- Call for aid: one line in chat, no popup, up to a raid of 40
LK.Close(p3, true); H.run(2)
D.env.IronforgedNotice:Hide()
K.subzone = "Refuge Pointe"
K.units.nameplate7 = { name = "Grashnak", race = "Orc", faction = "Horde" }
H.fire(K, "NAME_PLATE_UNIT_ADDED", "nameplate7")
local dChat = #D.chat
local aidKey = LK.CallForAid(); H.run(3)
local aid = D.ns.Data.Get("lfd", aidKey)
check(aid and aid.aid and aid.need == 39 and aid.what == "Aid in Refuge Pointe, Arathi Highlands", "call for aid posts where you are, for a full raid")
check(aid and aid.note:find("Grashnak", 1, true), "call for aid names the Horde seen")
local heard = false
for i = dChat + 1, #D.chat do
  local l = D.chat[i]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  if l:find("Kurdran calls for aid in Refuge Pointe, Arathi Highlands!", 1, true) and l:find("Looking for Dwarf tab", 1, true) then heard = true end
end
check(heard, "guildmates get one chat line for a call for aid, saying where")
check(not D.env.IronforgedNotice:IsShown(), "no popup for a call for aid")
check(D.ns.LFD.Posts()[1].key == aidKey, "calls for aid list first")
D.ns.LFD.Join(aidKey, "dps"); H.run(3)
check(#LK.Joins(aidKey) == 1, "a guildmate heeds the call")
K.invites = {}; K.inGroup, K.leader, K.inRaid = true, true, false
LK.InviteAll(aidKey)
check(K.converted and K.inRaid and K.invites[1] == "Dagna", "a call for aid turns the party into a raid and invites")
K.inGroup, K.leader, K.inRaid, K.converted = false, false, false, nil
H.clock = H.clock + 1900
check(D.ns.LFD.IsOpen(aidKey) == false, "calls for aid close after half an hour")
K.invites = {}

-- Drunken: stay drunk, or drink within 30 seconds of sobering up
do
  local CK = K.ns.Challenges
  for _, c in ipairs(CK.MyEnforced()) do CK.Abandon(c.key) end
  H.run(2)
  K.bags[5] = { id = 2596, name = "Skin of Dwarven Stout", count = 3 }
  for _, ev in ipairs({ "MERCHANT_CLOSED", "BANKFRAME_CLOSED", "MAIL_CLOSED", "TRADE_CLOSED", "AUCTION_HOUSE_CLOSED" }) do H.fire(K, ev) end
  local savedLevel = K.level
  K.level = 4
  local dk = CK.Start("drunken"); H.run(3)
  local df = K.env.IronforgedDrunkFrame
  check(dk and not (df and df:IsShown()), "Drunken can start below level 10 without asking for ale")
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel sober again."); H.run(40)
  check(K.ns.Data.Get("challenges", dk).status == "active", "sobering up below level 10 doesn't fail Drunken")
  K.level = 10
  H.fire(K, "PLAYER_LEVEL_UP", 10); H.run(4)
  df = K.env.IronforgedDrunkFrame
  check(df and df:IsShown(), "at level 10 Drunken asks for a drink")
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel tipsy."); H.run(1)
  check(not df:IsShown(), "feeling tipsy clears the popup")
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel sober again."); H.run(2)
  check(df:IsShown() and df.title.__text == "Your buzz is wearing off!", "sobering up brings the popup back")
  check(K.env.IronforgedDrunkDrink:GetAttribute("item") == "item:2686", "the popup's button drinks the best ale in your bags")
  K.bags[5].count = 2
  H.fire(K, "BAG_UPDATE", 0); H.run(2)
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel tipsy from the Skin of Dwarven Stout."); H.run(1)
  check(not df:IsShown() and K.ns.Data.Get("challenges", dk).status == "active", "a drink in time keeps the challenge going")
  -- Beer Basted Boar Ribs: food with "beer" in its name doesn't count as drinking
  H.ITEM_SPELLS[2888] = "Food"; H.ITEM_TYPES[2888] = { 0, 0 }
  K.bags[8] = { id = 2888, name = "Beer Basted Boar Ribs", count = 3 }
  H.fire(K, "BAG_UPDATE", 0); H.run(1)
  check(K.ns.Cheers.IsDrinkItem(2888) == false, "Beer Basted Boar Ribs are food, not a drink")
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel sober again."); H.run(2)
  K.bags[8].count = 2; H.fire(K, "BAG_UPDATE", 0); H.run(2)
  check(df:IsShown(), "eating the ribs doesn't clear the sober popup")
  check(K.env.IronforgedDrunkDrink:GetAttribute("item") ~= "item:2888", "the drink button never picks the ribs")
  -- an ale that leaves the bags without the game confirming a buzz doesn't count (once known sober)
  K.bags[5].count = 1; H.fire(K, "BAG_UPDATE", 0); H.run(12)
  local noBuzz = false
  for _, m in ipairs(K.chat) do if m:find("didn't give you a buzz", 1, true) then noBuzz = true end end
  check(noBuzz and df:IsShown(), "no buzz message after a drink: the countdown carries on")
  H.run(30)
  check(K.ns.Data.Get("challenges", dk).status == "failed", "staying sober after eating ribs fails Drunken")
  K.bags[8] = nil
  K.ns.Challenges.Abandon(dk); H.run(1)
  dk = K.ns.Challenges.Start("drunken"); H.run(3)
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel tipsy."); H.run(1)
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel sober again."); H.run(20)
  check(K.ns.Data.Get("challenges", dk).status == "active", "still under way partway through the 30 seconds")
  H.run(15)
  local dd = K.ns.Data.Get("challenges", dk)
  check(dd.status == "failed" and dd.reason:find("Sobered up", 1, true), "staying sober for 30 seconds fails Drunken")
  K.bags[5] = nil
  K.level = savedLevel
end

-- Class challenges
do
  local CK = K.ns.Challenges
  local function clear() for _, c in ipairs(CK.MyPresets()) do CK.Abandon(c.key) end; H.run(1) end
  local function status(k) return K.ns.Data.Get("challenges", k).status end
  local savedLevel = K.level
  H.ITEM_TYPES[9001] = { 4, 6 }   -- shield
  H.ITEM_TYPES[9002] = { 2, 7 }   -- one-handed sword
  H.ITEM_TYPES[9003] = { 2, 13 }  -- fist weapon
  H.ITEM_TYPES[9004] = { 2, 4 }   -- one-handed mace
  H.ITEM_TYPES[9005] = { 2, 3 }   -- gun
  H.ITEM_TYPES[9006] = { 2, 19 }  -- wand
  clear()
  for i = 1, 16 do if K.bags[i] and K.bags[i].name == "Junk" then K.bags[i] = nil end end

  -- class limits
  K.class = "PRIEST"
  check(not CK.Start("ironbreaker"), "a priest can't take on a warrior challenge")
  K.class = "SHAMAN"
  local sh = table.concat(CK.Available(), ",")
  check(sh:find("ironbreaker", 1, true) and sh:find("brawler", 1, true) and sh:find("hammerer", 1, true) and not sh:find("doomseeker", 1, true),
    "shamans get Ironbreaker, Brawler and Hammerer")
  check(sh:find("cleaver", 1, true) and sh:find("earthbreaker", 1, true), "shamans get Cleaver and Earthbreaker")
  K.class = "ROGUE"
  check(not table.concat(CK.Available(), ","):find("cleaver", 1, true), "rogues can't use axes, so no Cleaver")
  K.class = "WARRIOR"
  check(table.concat(CK.Available(), ","):find("hammerer", 1, true), "warriors get Hammerer")
  K.class = "PRIEST"
  local avail = table.concat(CK.Available(), ",")
  check(avail:find("lightbringer", 1, true) and not avail:find("ironbreaker", 1, true), "only your class's challenges are offered")
  check(not avail:find("selfmade", 1, true), "Outlander isn't offered any more")

  -- Ironbreaker: a shield from level 5
  K.class = "WARRIOR"; K.level = 3
  local ib = CK.Start("ironbreaker"); H.run(12)
  check(status(ib) == "active", "Ironbreaker isn't enforced before level 5")
  K.level = 5; H.fire(K, "PLAYER_LEVEL_UP", 5); H.run(2)
  local warnedShield = false
  for _, m in ipairs(K.chat) do if m:find("put a shield on within a minute", 1, true) then warnedShield = true end end
  check(warnedShield, "Ironbreaker warns when there's no shield")
  K.equip[17] = 9001; H.run(70)
  check(status(ib) == "active", "a shield in time keeps Ironbreaker going")
  K.equip[17] = nil; H.run(75)
  check(status(ib) == "failed", "no shield for a minute fails Ironbreaker")
  clear()

  -- Doomseeker: no shield (taken off), no Defensive Stance, warned about the quests
  K.equip[17] = 9001
  local ds = CK.Start("doomseeker"); H.run(2)
  check(K.equip[17] == nil, "Doomseeker takes your shield off")
  K.questTitle = "Vejrek"; H.fire(K, "QUEST_DETAIL"); H.run(1)
  check(K.env.IronforgedNotice:IsShown() and K.env.IronforgedNotice.id == "doomseeker", "Doomseeker warns about the Defensive Stance quests")
  K.known = { [71] = true }; H.fire(K, "LEARNED_SPELL_IN_TAB"); H.run(2)
  check(status(ds) == "failed", "learning Defensive Stance fails Doomseeker")
  K.known = nil; K.questTitle = nil; K.env.IronforgedNotice:Hide()
  clear()

  -- Brawler: fist weapons only, but the wrong weapon only gets a reminder
  K.equip[16] = 9002
  local before = #K.chat
  local br = CK.Start("brawler"); H.run(2)
  local reminded = false
  for i = before + 1, #K.chat do if K.chat[i]:find("doesn't count against you", 1, true) then reminded = true end end
  check(K.equip[16] == 9002 and reminded, "Brawler reminds you about a sword and leaves it on")
  H.run(120)
  check(status(br) == "active", "a wrong weapon never fails Brawler")
  local reminders = 0
  for i = before + 1, #K.chat do if K.chat[i]:find("doesn't count against you", 1, true) then reminders = reminders + 1 end end
  check(reminders == 1, "one reminder per weapon, not every few seconds")
  K.equip[16] = nil; H.run(12)
  check(status(br) == "active", "no weapon at all is fine")
  -- fishing: a pole (by type, or by name on clients that file it differently) is always fine
  H.ITEM_TYPES[6256] = { 2, 20 }; K.equip[16] = 6256; H.fire(K, "PLAYER_EQUIPMENT_CHANGED"); H.run(12)
  check(status(br) == "active" and K.equip[16] == 6256 and K.ns.Challenges.Fishing(), "fishing doesn't break Brawler")
  K.equip[16] = 9003; H.run(12)
  check(K.equip[16] == 9003 and status(br) == "active", "Brawler keeps a fist weapon")
  K.equip[16] = nil
  clear()

  -- Ironbreaker: a fishing pole takes both hands, so the shield clock rests while fishing
  local ibf = CK.Start("ironbreaker"); H.run(1)
  K.equip[16] = 6256; H.fire(K, "PLAYER_EQUIPMENT_CHANGED"); H.run(120)
  check(status(ibf) == "active", "fishing without a shield doesn't fail Ironbreaker")
  K.equip[16] = nil
  clear()

  -- Warriors keep a ranged weapon for its stats in weapon challenges; other classes get the reminder
  H.ITEM_TYPES[9010] = { 2, 2 } -- a bow
  K.class = "WARRIOR"; K.level = 10
  K.equip[16], K.equip[18] = 9004, 9010
  local wBefore = #K.chat
  CK.Start("hammerer"); H.run(12)
  local bowNag = false
  for i = wBefore + 1, #K.chat do if K.chat[i]:find("doesn't count against you", 1, true) then bowNag = true end end
  check(not bowNag and K.equip[18] == 9010, "a Warrior's bow is a stat stick: no reminder in Hammerer")
  clear()
  K.class = "ROGUE"
  wBefore = #K.chat
  CK.Start("hammerer"); H.run(12)
  bowNag = false
  for i = wBefore + 1, #K.chat do if K.chat[i]:find("doesn't count against you", 1, true) then bowNag = true end end
  check(bowNag, "a Rogue still gets the reminder for a ranged weapon")
  K.equip[16], K.equip[18] = nil, nil
  clear()

  -- Hammerer (rogue, level 10): maces only
  K.class = "ROGUE"; K.level = 10
  K.equip[16], K.equip[17] = 9004, 9002
  CK.Start("hammerer"); H.run(2)
  check(K.equip[16] == 9004 and K.equip[17] == 9002, "Hammerer leaves a sword on (a reminder only)")
  K.equip[17] = nil
  K.equip[16] = nil
  clear()

  -- Brute: stealth for more than 5 seconds fails
  local bu = CK.Start("brute"); H.run(1)
  K.stealthed = true; H.fire(K, "UPDATE_STEALTH"); H.run(3)
  K.stealthed = false; H.fire(K, "UPDATE_STEALTH"); H.run(4)
  check(status(bu) == "active", "breaking stealth within 5 seconds is fine")
  K.stealthed = true; H.fire(K, "UPDATE_STEALTH"); H.run(6)
  check(status(bu) == "failed", "staying stealthed fails Brute")
  K.stealthed = false
  clear()

  -- Beastmaster (hunter, level 10): no ranged weapon
  K.class = "HUNTER"
  K.equip[18] = 9005
  CK.Start("beastmaster"); H.run(2)
  check(K.equip[18] == nil, "Beastmaster takes off the gun")
  clear()

  -- Rifleman: abandon the pet, dismissing isn't enough
  local rf = CK.Start("rifleman"); H.run(1)
  K.units.pet = { name = "Snarl" }; H.fire(K, "UNIT_PET", "player"); H.run(2)
  K.env.PetAbandon(); H.fire(K, "UNIT_PET", "player"); H.run(70)
  check(status(rf) == "active", "abandoning the pet keeps Rifleman going")
  K.units.pet = { name = "Snarl II" }; H.fire(K, "UNIT_PET", "player"); H.run(2)
  K.units.pet = nil; H.fire(K, "UNIT_PET", "player"); H.run(70) -- dismissed, not abandoned
  check(status(rf) == "failed", "dismissing the pet isn't enough for Rifleman")
  clear()

  -- Lightbringer and Voidbringer: spells by name
  K.class = "PRIEST"
  K.equip[18] = 9006
  local lb = CK.Start("lightbringer"); H.run(70)
  check(K.equip[18] == 9006 and status(lb) == "active", "Lightbringer priests may wear a wand for its stats")
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "g1", 585); H.run(1)
  check(status(lb) == "active", "Smite is fine for Lightbringer")
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "g1b", 8129); H.run(1)
  check(status(lb) == "active", "Mana Burn (Discipline) is fine for Lightbringer")
  K.charmed = true -- mind-controlled by a boss
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "g1c", 589); H.run(1)
  K.charmed = false
  check(status(lb) == "active", "a Shadow spell cast while mind-controlled doesn't count")
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "g2", 589); H.run(1)
  check(status(lb) == "failed", "Shadow Word: Pain fails Lightbringer")
  clear()
  local lb2 = CK.Start("lightbringer"); H.run(1)
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "g2b", 5019); H.run(1)
  check(status(lb2) == "failed", "shooting the wand fails Lightbringer")
  K.equip[18] = nil
  clear()
  local vb = CK.Start("voidbringer"); H.run(1)
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "g3", 17); H.run(1)
  check(status(vb) == "active", "Power Word: Shield is fine for Voidbringer")
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "g4", 2050); H.run(1)
  check(status(vb) == "failed", "a heal fails Voidbringer")
  clear()

  -- Cleaver: axes only; Earthbreaker: two-handed axe or mace, no shield, no heals
  H.ITEM_TYPES[9007] = { 2, 0 }  -- one-handed axe
  H.ITEM_TYPES[9008] = { 2, 1 }  -- two-handed axe
  K.class, K.level = "SHAMAN", 20
  K.equip[16], K.equip[17] = 9007, 9004
  local cv = CK.Start("cleaver"); H.run(2)
  check(K.equip[16] == 9007 and K.equip[17] == 9004 and status(cv) == "active", "Cleaver leaves a mace on (a reminder only)")
  K.equip[17] = nil
  check(not CK.Start("hammerer"), "Cleaver and Hammerer can't be taken on together")
  clear()
  K.equip[16], K.equip[17] = 9007, 9001
  local eb = CK.Start("earthbreaker"); H.run(2)
  H.run(70)
  check(K.equip[16] == 9007 and K.equip[17] == 9001 and status(eb) == "active", "Earthbreaker only reminds you about a one-hander and a shield")
  K.equip[16] = 9008; H.run(12)
  check(K.equip[16] == 9008 and status(eb) == "active", "Earthbreaker keeps a two-handed axe")
  K.spellNames = true
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "s1", 331); H.run(1)
  check(status(eb) == "failed", "Healing Wave fails Earthbreaker")
  K.equip[16] = nil
  clear()

  -- Oathbreaker (paladin)
  K.class = "PALADIN"
  local ob = CK.Start("oathbreaker"); H.run(1)
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "g5", 879); H.run(1)
  check(status(ob) == "active", "Exorcism is fine for Oathbreaker")
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "g6", 465); H.run(1)
  check(status(ob) == "failed", "Devotion Aura fails Oathbreaker")
  clear()
  K.class, K.level = nil, savedLevel
end

-- Edge cases: combat, death, reloads, level edges, conflicts
do
  local CK = K.ns.Challenges
  local function clear() for _, c in ipairs(CK.MyPresets()) do CK.Abandon(c.key) end; H.run(1) end
  local function status(k) return K.ns.Data.Get("challenges", k).status end
  local savedLevel = K.level
  clear()

  -- a gun put on in combat can't come off until the fight ends; that isn't a failure (Beastmaster)
  K.class, K.level = "HUNTER", 20
  local br = CK.Start("beastmaster"); H.run(1)
  K.inCombat = true; K.equip[18] = 9005
  H.fire(K, "PLAYER_EQUIPMENT_CHANGED"); H.run(30)
  check(K.equip[18] == 9005 and status(br) == "active", "a forbidden weapon worn in combat gets a grace period")
  K.inCombat = false; H.fire(K, "PLAYER_REGEN_ENABLED"); H.run(1)
  check(K.equip[18] == nil and status(br) == "active", "it comes off when the fight ends")
  -- but staying in combat past the grace fails
  K.inCombat = true; K.equip[18] = 9005; H.fire(K, "PLAYER_EQUIPMENT_CHANGED"); H.run(75)
  check(status(br) == "failed", "a forbidden weapon kept on for a minute fails, even in combat")
  K.inCombat = false; K.equip[18] = nil
  clear()

  -- level edges: Hammerer isn't enforced at 9; at 10 it starts reminding
  K.class, K.level = "ROGUE", 9
  K.equip[16] = 9002
  local before = #K.chat
  local hm = CK.Start("hammerer"); H.run(12)
  local early = false
  for i = before + 1, #K.chat do if K.chat[i]:find("doesn't count against you", 1, true) then early = true end end
  check(not early and status(hm) == "active", "Hammerer says nothing about your sword below level 10")
  K.level = 10; H.fire(K, "PLAYER_LEVEL_UP", 10); H.run(3)
  local late = false
  for i = before + 1, #K.chat do if K.chat[i]:find("Hammerer:|r that's a weapon that isn't a mace", 1, true) then late = true end end
  check(late and K.equip[16] == 9002, "Hammerer reminds you about the sword on reaching level 10")
  K.equip[16] = nil
  clear()

  -- spells before the start level, and other people's spells, don't count
  K.class, K.level = "PRIEST", 2
  local vb = CK.Start("voidbringer"); H.run(1)
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "e1", 585); H.run(1)
  check(status(vb) == "active", "Smite at level 2 doesn't fail Voidbringer (enforced from 4)")
  K.level = 4
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "party1", "e2", 2050); H.run(1)
  check(status(vb) == "active", "a party member's heal doesn't count against you")
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "e3", 8326); H.run(1)
  check(status(vb) == "active", "spells on no list are fine")
  clear()

  -- challenges that can't both be kept aren't allowed together
  K.class, K.level = "WARRIOR", 20
  local a1 = CK.Start("ironbreaker"); H.run(1)
  check(a1 and not CK.Start("doomseeker"), "Ironbreaker and Doomseeker can't be taken on together")
  clear()
  K.class = "PALADIN"
  CK.Start("oathbreaker"); H.run(1)
  check(not CK.Start("ironbreaker"), "Oathbreaker and Ironbreaker can't be taken on together")
  clear()

  -- one failing challenge leaves the others alone
  K.class = "PRIEST"
  local lb = CK.Start("lightbringer"); local d1 = CK.Start("drunken"); H.run(2)
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel tipsy."); H.run(1)
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "e4", 589); H.run(1)
  check(status(lb) == "failed" and status(d1) == "active", "failing one challenge leaves the others running")

  -- Drunken: the clock stops in combat and while dead
  K.bags[6] = { id = 2596, name = "Skin of Dwarven Stout", count = 2 }
  K.inCombat = true
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel sober again."); H.run(45)
  check(status(d1) == "active", "Drunken waits while you're in combat")
  K.inCombat = false; K.dead = true; H.run(45)
  check(status(d1) == "active", "Drunken waits while you're dead")
  K.dead = false; H.run(20)
  check(status(d1) == "active", "the clock picks up again after")
  H.run(15)
  check(status(d1) == "failed", "and runs out")
  clear()

  -- Drunken: giving up mid-countdown hides the popup and fails nothing
  local d2 = CK.Start("drunken"); H.run(3)
  check(K.env.IronforgedDrunkFrame:IsShown(), "popup up for a new Drunken run")
  CK.Abandon(d2); H.run(3)
  check(not K.env.IronforgedDrunkFrame:IsShown() and status(d2) == "abandoned", "giving up clears the popup")
  H.run(70)
  check(status(d2) == "abandoned", "an abandoned Drunken run can't fail later")

  -- Drunken: a reload keeps the buzz; a fresh login asks again
  local d3 = CK.Start("drunken"); H.run(2)
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel tipsy."); H.run(1)
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(10)
  check(not K.env.IronforgedDrunkFrame:IsShown(), "a /reload keeps your buzz")
  H.fire(K, "PLAYER_ENTERING_WORLD", true, false); H.run(10)
  check(K.env.IronforgedDrunkFrame:IsShown(), "a fresh login asks for a drink")
  K.bags[6].count = 1; H.fire(K, "BAG_UPDATE", 0); H.run(2)
  check(not K.env.IronforgedDrunkFrame:IsShown() and status(d3) == "active", "drinking after login is enough")
  K.bags[6] = nil
  clear()

  -- Rifleman: a pet you were told to abandon is still owed after a reload
  K.class = "HUNTER"
  local rf = CK.Start("rifleman"); H.run(1)
  K.units.pet = { name = "Snarl" }; H.fire(K, "UNIT_PET", "player"); H.run(2)
  K.units.pet = nil; H.fire(K, "UNIT_PET", "player")
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(30)
  K.env.PetAbandon(); H.run(45)
  check(status(rf) == "active", "abandoning after a reload still counts")
  clear()

  -- a record saved as Self-Made is renamed Outlander
  local me = K.ns.PlayerName()
  local old = me .. "#oldsm"
  K.ns.Data.Put("challenges", old, { name = "Self-Made", rules = "Start at level 1.", preset = "selfmade", ts = 1, status = "active", startLevel = 1, lvl = 1 })
  CK.RefreshOldRules(); H.run(2)
  check(K.ns.Data.Get("challenges", old).name == "Outlander", "old Self-Made challenges are renamed Outlander")
  check(D.ns.Data.Get("challenges", old) and D.ns.Data.Get("challenges", old).name == "Outlander", "the rename reaches guildmates")
  clear()
  K.class, K.level = nil, savedLevel
end

-- Fixes from the code review
do
  local CK = K.ns.Challenges
  local function clear() for _, c in ipairs(CK.MyPresets()) do CK.Abandon(c.key) end; H.run(1) end
  local function status(k) return K.ns.Data.Get("challenges", k).status end
  local savedLevel = K.level
  clear()
  K.class, K.level = "WARRIOR", 20

  -- an item that won't move (only a quiver slot free) is warned about and fails after the grace
  local savedPick, savedInv = K.env.C_Container.PickupContainerItem, K.env.PickupInventoryItem
  K.env.C_Container.PickupContainerItem = function() end -- the game puts it back where it was
  K.env.PickupInventoryItem = function() end
  K.class = "HUNTER"
  local br = CK.Start("beastmaster"); H.run(1)
  K.equip[18] = 9005; H.fire(K, "PLAYER_EQUIPMENT_CHANGED"); H.run(8)
  local stuckWarn = false
  for _, m in ipairs(K.chat) do if m:find("take off your ranged weapon within a minute", 1, true) then stuckWarn = true end end
  K.equip[18] = K.equip[18] or 9005
  check(stuckWarn and status(br) == "active", "a weapon that won't come off is warned about, not counted as removed")
  H.run(65)
  check(status(br) == "failed", "and fails once the minute is up")
  K.env.C_Container.PickupContainerItem = savedPick; K.env.PickupInventoryItem = savedInv; K.equip[18] = nil
  K.class = "WARRIOR"
  clear()

  -- Doomseeker can't be started by a warrior who already knows Defensive Stance
  K.known = { [71] = true }
  check(not CK.Start("doomseeker"), "Doomseeker refused when Defensive Stance is already known")
  K.known = nil

  -- Ironbreaker: a /reload doesn't restart the minute; dying gives a fresh one
  local ib = CK.Start("ironbreaker"); H.run(40)
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(25)
  check(status(ib) == "failed", "a /reload doesn't restart Ironbreaker's minute")
  clear()
  local ib2 = CK.Start("ironbreaker"); H.run(40)
  K.dead = true; H.run(120); K.dead = false; H.run(40)
  check(status(ib2) == "active", "time spent dead doesn't count against Ironbreaker")
  clear()

  -- Drunken: the drink-named message counts; selling an ale doesn't; a reload keeps the clock
  K.class = "PRIEST"
  K.bags[7] = { id = 2686, name = "Thunder Ale", count = 5 }
  local dr = CK.Start("drunken"); H.run(3)
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel tipsy from the Thunder Ale."); H.run(1)
  check(not K.env.IronforgedDrunkFrame:IsShown(), "\"You feel tipsy from the Thunder Ale.\" counts as a buzz")
  H.fire(K, "CHAT_MSG_SYSTEM", "You feel sober again."); H.run(5)
  H.fire(K, "MERCHANT_SHOW"); K.bags[7].count = 4; H.fire(K, "BAG_UPDATE", 0); H.run(2)
  check(K.env.IronforgedDrunkFrame:IsShown(), "selling an ale to a vendor isn't drinking it")
  H.fire(K, "MERCHANT_CLOSED")
  H.run(10)
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(16)
  check(status(dr) == "failed", "a /reload doesn't restart Drunken's 30 seconds")
  K.bags[7] = nil
  clear()

  -- Rifleman: a quest or item companion isn't a hunter pet
  K.class = "HUNTER"
  local rf = CK.Start("rifleman"); H.run(1)
  K.units.pet = { name = "Escort", temp = true }; H.fire(K, "UNIT_PET", "player"); H.run(70)
  check(status(rf) == "active", "a temporary companion doesn't fail Rifleman")
  local before = #K.chat
  local okD = pcall(CK.Diagnose)
  check(okD and #K.chat > before, "/hold check reports on challenges under way")
  -- classic-era clients answer 1 instead of true
  K.class = "ROGUE"
  local bu = CK.Start("brute"); H.run(1)
  local realStealth = K.env.IsStealthed
  K.env.IsStealthed = function() return 1 end
  H.fire(K, "UPDATE_STEALTH"); H.run(6)
  check(status(bu) == "failed", "Brute works when the game answers 1 for stealthed")
  K.env.IsStealthed = realStealth
  K.units.pet = nil
  clear()
  K.class, K.level = nil, savedLevel
end

-- The challenge menu: class challenges under their own heading
do
  local made = {}
  K.env.MenuUtil = { CreateContextMenu = function(owner, gen)
    local root = {}
    function root:CreateTitle(t) made[#made + 1] = "T:" .. t end
    function root:CreateDivider() made[#made + 1] = "--" end
    function root:CreateButton(t, fn) made[#made + 1] = "B:" .. t end
    gen(owner, root)
  end }
  K.class = "WARRIOR"
  local UIk = K.ns.UI
  local realOpen, spec = UIk.OpenForm, nil
  UIk.OpenForm = function(sp) spec = sp end
  UIk.StartChallengeForm()
  UIk.OpenForm = realOpen
  local dlg
  if spec then UIk.Pick(K.env.UIParent, spec.fields[1].options, function() end, "Challenge") end
  local list = table.concat(made, "|")
  check(list:find("B:Slayer", 1, true) and list:find("B:My own challenge|--|T:Warrior challenges|B:Ironbreaker", 1, true),
    "class challenges sit under their own heading in the menu (" .. list .. ")")
  check(not list:find("B:Brute", 1, true), "other classes' challenges aren't in the menu")
  K.env.MenuUtil = nil; K.class = nil
  if dlg then dlg:Hide() end
end

-- Iron Chef: only food you cooked
do
  local CK = K.ns.Challenges
  for _, c in ipairs(CK.MyPresets()) do CK.Abandon(c.key) end; H.run(1)
  H.ITEM_TYPES[2683] = { 0, 5 } -- Spiced Wolf Meat
  H.ITEM_TYPES[4540] = { 0, 5 } -- Tough Hunk of Bread
  H.ITEM_TYPES[159] = { 0, 5 }  -- Refreshing Spring Water
  local savedBags = K.bags
  K.bags = { [1] = { id = 4540, name = "Tough Hunk of Bread", count = 4 }, [2] = { id = 159, name = "Refreshing Spring Water", count = 5 } }
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true)
  local ic = CK.Start("ironchef"); H.run(1)
  local function status() return K.ns.Data.Get("challenges", ic).status end
  -- cook three, eat one: fine
  K.bags[3] = { id = 2683, name = "Spiced Wolf Meat", count = 3 }
  H.fire(K, "CHAT_MSG_LOOT", "You create: |cffffffff|Hitem:2683::::::::|h[Spiced Wolf Meat]|h|rx3."); H.fire(K, "BAG_UPDATE_DELAYED"); H.run(1)
  check((CK.CookedLedger()[2683] or 0) == 3, "cooking adds to the Iron Chef ledger")
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "f1", 433)
  K.bags[3].count = 2; H.fire(K, "BAG_UPDATE_DELAYED"); H.run(2)
  check(status() == "active" and CK.CookedLedger()[2683] == 2, "eating food you cooked is fine")
  -- drinking water is fine
  K.bags[2].count = 4; H.fire(K, "BAG_UPDATE_DELAYED")
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "f2", 430); H.run(2)
  check(status() == "active", "drinking water is fine")
  -- selling bread isn't eating it
  K.bags[1].count = 3; H.fire(K, "BAG_UPDATE_DELAYED"); H.run(5)
  check(status() == "active", "food leaving your bags without eating doesn't count")
  -- eating the starter bread fails
  K.bags[1].count = 2; H.fire(K, "BAG_UPDATE_DELAYED"); H.run(0.5)
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "f3", 433); H.run(2)
  check(status() == "active", "eating food you didn't cook doesn't fail Iron Chef")
  check(K.env.IronforgedNotice:IsShown() and K.env.IronforgedNotice.id == "ironchef", "it gets a popup instead")
  local scolded = false
  for _, m in ipairs(K.chat) do if m:find("Don't eat that, lad! You're an Iron Chef!", 1, true) then scolded = true end end
  check(scolded, "\"Don't eat that, lad! You're an Iron Chef!\"")
  K.env.IronforgedNotice:Hide()
  -- classic data: cheese is a plain "Consumable" (subclass 0); its use spell says it's food
  for _, c in ipairs(CK.MyPresets()) do CK.Abandon(c.key) end; H.run(1)
  H.ITEM_TYPES[414] = { 0, 0 }; H.ITEM_SPELLS[414] = "Food"   -- Dalaran Sharp
  H.ITEM_TYPES[118] = { 0, 1 }; H.ITEM_SPELLS[118] = "Healing Potion"
  H.ITEM_SPELLS[159] = "Drink"
  K.bags[4] = { id = 414, name = "Dalaran Sharp", count = 3 }
  K.bags[5] = { id = 118, name = "Minor Healing Potion", count = 2 }
  H.fire(K, "BAG_UPDATE_DELAYED")
  local ic3 = CK.Start("ironchef"); H.run(1)
  check(CK.FoodVerdict(414, 3) == "notyours" and CK.FoodVerdict(159, 1) == nil and CK.FoodVerdict(118, 2) == nil,
    "classic cheese glows red; water and potions don't glow")
  K.bags[4].count = 2; H.fire(K, "BAG_UPDATE_DELAYED")
  H.fire(K, "UNIT_SPELLCAST_SUCCEEDED", "player", "f4", 433); H.run(2)
  check(K.ns.Data.Get("challenges", ic3).status == "active" and K.env.IronforgedNotice.id == "ironchef", "eating classic cheese you didn't make gets the popup")
  K.env.IronforgedNotice:Hide()
  K.bags[4], K.bags[5] = nil, nil
  -- the bag glow: green for food you cooked, red for food you didn't, yellow for a mixed stack
  local ic2 = ic3 -- still under way: eating the cheese only got a scolding
  check(CK.FoodVerdict(2683, 2) == "cooked", "cooked food glows green")
  check(CK.FoodVerdict(4540, 2) == "notyours", "bought or looted food glows red")
  check(CK.FoodVerdict(2683, 9) == "mixed", "a stack holding more than you cooked glows yellow")
  check(CK.FoodVerdict(159, 1) == "notyours" or CK.FoodVerdict(159, 1) == nil, "water is food & drink in the game's eyes")
  -- classic-style bag frame: buttons get a glow texture
  local cf = K.env.CreateFrame("Frame", "ContainerFrame1")
  cf.GetID = function() return 0 end; cf.GetName = function() return "ContainerFrame1" end; cf.size = 3
  for s = 1, 3 do local btn = K.env.CreateFrame("Button", "ContainerFrame1Item" .. s); btn.GetID = function() return s end end
  local okG = pcall(CK.RefreshFoodGlow)
  local g3, g1 = K.env.ContainerFrame1Item3.IronforgedChefGlow, K.env.ContainerFrame1Item1.IronforgedChefGlow
  check(okG and type(g3) == "table" and g3:IsShown(), "Iron Chef puts a glow on food in the bags")
  check(type(g1) == "table" and g1:IsShown(), "bread gets its glow too")
  CK.Abandon(ic2); H.run(1)
  pcall(CK.RefreshFoodGlow)
  check(not K.env.ContainerFrame1Item3.IronforgedChefGlow:IsShown(), "the glow goes away when the challenge ends")
  K.bags = savedBags
  for _, c in ipairs(CK.MyPresets()) do CK.Abandon(c.key) end; H.run(1)
end

-- Appeals: the member appeals a failure; the guild master or a Longbeard rules
do
  local CK, AK, AA = K.ns.Challenges, K.ns.Appeals, A.ns.Appeals
  for _, c in ipairs(CK.MyPresets()) do CK.Abandon(c.key) end; H.run(1)
  local ol = CK.Start("onelife"); H.run(3)
  H.fire(K, "PLAYER_DEAD"); H.run(3)
  check(K.ns.Data.Get("challenges", ol).status == "failed", "appeal setup: One Life failed")
  check(AK.CanAppeal(ol), "a failed challenge can be appealed")
  check(not AK.File(ol, ""), "an appeal needs a reason")
  check(AK.File(ol, "Disconnected mid-fight and came back dead"), "appeal filed")
  H.run(4)
  check(#AA.Pending() == 1 and AA.Pending()[1].key == ol, "the guild master sees the appeal")
  check(not AK.CanAppeal(ol), "one appeal per failure")
  check(not D.ns.Appeals.Rule(ol, "restored"), "regular members can't rule on appeals")
  check(not K.ns.Data.Put("appeals", ol, { text = "x", ts = 1, ruling = "restored" }, true), "you can't rule on your own appeal")
  check(AA.Rule(ol, "restored"), "the guild master restores it")
  H.run(6)
  local d1 = K.ns.Data.Get("challenges", ol)
  check(d1.status == "active" and d1.history and d1.history:find("restored on appeal", 1, true), "a restored challenge is under way again, with a note")
  check(D.ns.Data.Get("challenges", ol).status == "active", "guildmates see it restored")
  check(#AA.Pending() == 0, "no appeals left waiting")
  -- fail again, appeal again, denied this time
  H.run(5)
  H.fire(K, "PLAYER_DEAD"); H.run(3)
  check(AK.CanAppeal(ol), "a new failure can be appealed again")
  AK.File(ol, "Lagged into a cliff"); H.run(4)
  AA.Rule(ol, "denied"); H.run(6)
  local denied = false
  for _, m in ipairs(K.chat) do if m:find("Appeal denied", 1, true) then denied = true end end
  check(K.ns.Data.Get("challenges", ol).status == "failed" and denied, "a denied appeal leaves it failed, and the member is told")
  check(not AK.CanAppeal(ol), "and it can't be appealed again")
  local okS = pcall(K.ns.UI.ShowChallenge, ol)
  local okN = pcall(A.ns.UI.ShowNextAppeal)
  check(okS and okN, "appeal screens open")
  CK.Remove(ol); H.run(2)
end

-- Ironbreaker and fishing, the ways people actually do it
do
  local CK = K.ns.Challenges
  for _, c in ipairs(CK.MyPresets()) do CK.Abandon(c.key) end; H.run(1)
  local function status(k) return K.ns.Data.Get("challenges", k).status end
  local function equip(slot, id) K.equip[slot] = id; H.fire(K, "PLAYER_EQUIPMENT_CHANGED", slot); H.run(1) end
  local savedLevel, savedClass = K.level, K.class
  K.class, K.level = "WARRIOR", 20
  H.ITEM_TYPES[9001] = { 4, 6 }; H.ITEM_TYPES[9002] = { 2, 7 }; H.ITEM_TYPES[6256] = { 2, 20 }
  K.equip[16], K.equip[17] = 9002, 9001
  local ib = CK.Start("ironbreaker"); H.run(12)
  -- 1. sword and shield on, then the pole goes on (the game takes the shield off with it)
  K.equip[17] = nil; equip(16, 6256); H.run(300)
  check(status(ib) == "active", "Ironbreaker: five minutes fishing with the pole is fine")
  -- 2. back to sword, shield goes on a few seconds later
  equip(16, 9002); H.run(8); equip(17, 9001); H.run(120)
  check(status(ib) == "active", "Ironbreaker: putting the sword and then the shield back on is fine")
  -- 3. shield off first, 50 seconds, then the pole: the pole stops the clock
  equip(17, nil); H.run(50); equip(16, 6256); H.run(300)
  check(status(ib) == "active", "Ironbreaker: taking the shield off before fishing is fine")
  -- 4. pole off and no shield: a fresh minute starts then
  equip(16, 9002); H.run(50)
  check(status(ib) == "active", "Ironbreaker: a fresh minute after fishing")
  equip(17, 9001); H.run(30)
  -- 5. a /reload while fishing
  K.equip[17] = nil; equip(16, 6256); H.run(20)
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(200)
  check(status(ib) == "active", "Ironbreaker: a /reload while fishing is fine")
  -- 6. a pole the game files differently is still known by its name
  H.ITEM_TYPES[6365] = { 2, 14 }
  local realName = K.env.C_Item.GetItemNameByID
  K.env.C_Item.GetItemNameByID = function(id) if id == 6365 then return "Strong Fishing Pole" end end
  equip(16, 6365); H.run(200)
  check(status(ib) == "active", "Ironbreaker: a pole recognised by its name")
  K.env.C_Item.GetItemNameByID = realName
  -- 7. and it still fails when you're really without a shield
  equip(16, 9002); H.run(75)
  check(status(ib) == "failed", "Ironbreaker still fails after a minute with no shield and no pole")
  K.equip[16], K.equip[17] = nil, nil
  K.class, K.level = savedClass, savedLevel
end

-- Elves in battlegrounds don't count toward Elfbane; out in the world they do
do
  local B = K.ns.Blood
  local me = K.ns.PlayerName()
  local function elves() return (K.ns.db.pvp[me] and K.ns.db.pvp[me].elves) or 0 end
  local function kill(name) H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", name .. " dies, honorable kill Rank: Scout (Estimated Honor Points: 12)"); H.run(11) end
  K.inBG, K.instanceGroup, K.instanceRaid = true, true, true
  K.inGroup, K.inRaid = false, false
  K.scores = {
    { name = "Lyriel Dawnshard", faction = 0, raceName = "Windshaper Skyborne" },
    { name = "Thalor Sunstrider", faction = 0, raceName = "Blood Elf" },
  }
  H.fire(K, "UPDATE_BATTLEFIELD_SCORE"); H.run(1)
  local before = elves()
  kill("Lyriel Dawnshard")
  check(elves() == before, "WSG: elf kills don't count toward Elfbane")
  local told = false
  for _, m in ipairs(K.chat) do if m:find("in a battleground don't count toward Elfbane", 1, true) then told = true end end
  check(told, "WSG: you're told why")
  check(B.IsElf(nil, "Windshaper Skyborne") and B.IsElf(nil, "Blood Elf") and not B.IsElf(nil, "Orc"), "the elf check reads the display name when the internal one is missing")
  -- out in the world, in a group or a raid, it counts
  K.inBG, K.instanceGroup, K.instanceRaid, K.inGroup = false, false, false, true
  kill("Thalor Sunstrider")
  check(elves() == before + 1, "out in the world, an elf kill in a group counts")
  K.inGroup, K.inRaid = false, true
  H.clock = H.clock + 3700
  kill("Lyriel Dawnshard")
  check(elves() == before + 2, "out in the world, an elf kill in a raid counts")
  K.inRaid, K.scores = false, nil
end

-- Kills noticed from the kill count (when the game names no victim), and world kills (Warbringer)
do
  local B = K.ns.Blood
  local me = K.ns.PlayerName()
  local function p() return K.ns.db.pvp[me] end
  K.inBG, K.instanceGroup, K.instanceRaid, K.inGroup, K.inRaid, K.instanceType = false, false, false, false, false, nil
  K.sessionHK = 10
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(1)
  local elves0, world0 = p().elves or 0, p().world or 0
  H.clock = H.clock + 3700
  -- an elf on my target dies; the game raises the kill count but prints no "dies, honorable kill" line
  K.target = { name = "Sylaria Dawnwhisper", race = "Skyborne", raceName = "Windshaper Skyborne", faction = "Horde" }
  H.fire(K, "PLAYER_TARGET_CHANGED"); H.run(1)
  K.target.dead = true
  H.fire(K, "UNIT_HEALTH", "target"); H.run(1)
  K.sessionHK = 11
  H.fire(K, "PLAYER_PVP_KILLS_CHANGED"); H.run(6)
  check((p().elves or 0) == elves0 + 1, "an elf kill counts even when the game names no victim")
  check((p().world or 0) == world0 + 1, "a kill outside a battleground is a world kill")
  -- the same kill noticed both ways counts once
  K.target = { name = "Ilyren Dawnwhisper", race = "Skyborne", raceName = "Windshaper Skyborne", faction = "Horde" }
  H.fire(K, "PLAYER_TARGET_CHANGED"); H.run(1)
  K.target.dead = true; H.fire(K, "UNIT_HEALTH", "target"); H.run(1)
  H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Ilyren Dawnwhisper dies, honorable kill Rank: Scout (Estimated Honor Points: 12)")
  K.sessionHK = 12; H.fire(K, "PLAYER_PVP_KILLS_CHANGED"); H.run(6)
  check((p().elves or 0) == elves0 + 2, "a kill seen both ways counts once")
  check((p().world or 0) == world0 + 2, "and is one world kill")
  -- an orc kill is a world kill but not an elf
  K.target = { name = "Brakk Ironjaw", race = "Orc", raceName = "Orc", faction = "Horde", dead = true }
  H.fire(K, "PLAYER_TARGET_CHANGED"); H.fire(K, "UNIT_HEALTH", "target"); H.run(1)
  K.sessionHK = 13; H.fire(K, "PLAYER_PVP_KILLS_CHANGED"); H.run(6)
  check((p().elves or 0) == elves0 + 2 and (p().world or 0) == world0 + 3, "an orc counts as a world kill only")
  -- in a battleground: not a world kill
  K.inBG, K.instanceType = true, "pvp"
  K.sessionHK = 15; H.fire(K, "PLAYER_PVP_KILLS_CHANGED"); H.run(6)
  check((p().world or 0) == world0 + 3, "battleground kills aren't world kills")
  K.inBG, K.instanceType = false, nil
  -- a new day resets the game's daily count without losing anything
  K.sessionHK = 0; H.fire(K, "PLAYER_PVP_KILLS_CHANGED"); H.run(2)
  K.sessionHK = 1; H.fire(K, "PLAYER_PVP_KILLS_CHANGED"); H.run(6)
  check((p().world or 0) == world0 + 4, "world kills keep counting after the daily reset")
  -- published, shown, and the leader holds Warbringer
  H.run(15)
  check(select(4, A.ns.Blood.Tally("Kurdran")) == world0 + 4, "world kills reach the guild")
  check(A.ns.Titles.Holds("Kurdran", "Warbringer"), "the most world kills holds Warbringer")
  K.env.SlashCmdList.IRONFORGED("kills")
  local diagShown = false
  for _, m in ipairs(K.chat) do if m:find("Kill-count rises:", 1, true) then diagShown = true end end
  check(diagShown, "/hold kills reports which kill signals the game sends")
  K.target = nil
end

-- Elf kills when the game holds things back: every way a kill can be noticed on Forever
do
  local B = K.ns.Blood
  local me = K.ns.PlayerName()
  local function elves() return (K.ns.db.pvp[me] and K.ns.db.pvp[me].elves) or 0 end
  K.inBG, K.instanceGroup, K.instanceRaid, K.inGroup, K.inRaid, K.instanceType = false, false, false, false, false, nil
  local function newElf(name)
    H.clock = H.clock + 3700
    K.target = { name = name, race = "Skyborne", raceName = "Windshaper Skyborne", faction = "Horde" }
    H.fire(K, "PLAYER_TARGET_CHANGED"); H.fire(K, "UNIT_HEALTH", "target"); H.run(1)
  end
  local function rise() K.sessionHK = (K.sessionHK or 0) + 1; H.fire(K, "PLAYER_PVP_KILLS_CHANGED"); H.run(6) end
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(1)

  -- 1. no kill message, and the death is never seen (the nameplate vanishes): your Horde target gets it
  local e0 = elves()
  newElf("Faerin Dawnblade")
  K.target = nil; H.fire(K, "PLAYER_TARGET_CHANGED"); H.run(2) -- target cleared as they drop
  rise()
  check(elves() == e0 + 1, "no message, death not seen: the elf you were fighting counts")

  -- 2. the game hides the kill message's text (a secret value)
  local e1 = elves()
  newElf("Caelis Dawnblade")
  local realSecret = K.env.issecretvalue
  K.env.issecretvalue = function(v) return v == "SECRET" end
  local okMsg = pcall(H.fire, K, "CHAT_MSG_COMBAT_HONOR_GAIN", "SECRET")
  rise()
  K.env.issecretvalue = realSecret
  check(okMsg and elves() == e1 + 1, "a hidden kill message: the kill count still catches it")

  -- 3. the game hides whether the unit is dead
  local e2 = elves()
  newElf("Rhaelan Dawnblade")
  K.env.issecretvalue = function(v) return v == "SECRET" end
  local realDead = K.env.UnitIsDeadOrGhost
  K.env.UnitIsDeadOrGhost = function(u) if u == "player" then return false end return "SECRET" end
  H.fire(K, "UNIT_HEALTH", "target"); H.run(1)
  rise()
  K.env.UnitIsDeadOrGhost, K.env.issecretvalue = realDead, realSecret
  check(elves() == e2 + 1, "a hidden death: the elf you were fighting counts")

  -- 4. no daily count on this client: the lifetime count is used
  local e3 = elves()
  local realSession = K.env.GetPVPSessionStats
  K.env.GetPVPSessionStats = nil
  K.hk = (K.hk or 0) + 0
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(1)
  newElf("Ithren Dawnblade")
  K.hk = K.hk + 1; H.fire(K, "PLAYER_PVP_KILLS_CHANGED"); H.run(6)
  K.env.GetPVPSessionStats = realSession
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(1)
  check(elves() == e3 + 1, "only a lifetime kill count: still counts")

  -- 5. message and kill count for the same elf: counted once
  local e4 = elves()
  newElf("Moriel Dawnblade")
  H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Moriel Dawnblade dies, honorable kill Rank: Scout (Estimated Honor Points: 12)")
  rise()
  check(elves() == e4 + 1, "message plus kill count: one elf")

  -- 6. an old target doesn't get credit for a later kill
  local e5 = elves()
  newElf("Sorrel Dawnblade")
  H.run(30)
  rise()
  check(elves() == e5, "a target from half a minute ago doesn't get a later kill")
  K.target = nil
end

-- Elf kills without honor, and the combat log
do
  local B = K.ns.Blood
  local me = K.ns.PlayerName()
  local function elves() return (K.ns.db.pvp[me] and K.ns.db.pvp[me].elves) or 0 end
  K.inBG, K.instanceType = false, nil
  local function elf(name)
    H.clock = H.clock + 3700
    K.units.nameplate9 = { name = name, race = "Skyborne", raceName = "Windshaper Skyborne", faction = "Horde" }
    H.fire(K, "NAME_PLATE_UNIT_ADDED", "nameplate9"); H.run(1)
    K.units.nameplate9 = nil
  end
  -- "You have slain X!" with no honor: counts
  local e0 = elves()
  elf("Talwyn Gray")
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Talwyn Gray!"); H.run(2)
  check(elves() == e0 + 1, "an elf you slew with no honor counts")
  -- "X dies." for an elf you weren't fighting: doesn't
  elf("Quillon Gray")
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "Quillon Gray dies."); H.run(2)
  check(elves() == e0 + 1, "an elf someone else killed, that you weren't fighting, doesn't count")
  -- "X dies." for the elf on your target: counts
  elf("Merith Gray")
  K.target = { name = "Merith Gray", race = "Skyborne", raceName = "Windshaper Skyborne", faction = "Horde" }
  H.fire(K, "PLAYER_TARGET_CHANGED"); H.run(1)
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "Merith Gray dies."); H.run(2)
  check(elves() == e0 + 2, "the elf you were fighting dies: counts")
  -- your target seen dead with no message at all: counts
  H.clock = H.clock + 3700
  K.target = { name = "Orrin Gray", race = "Skyborne", raceName = "Windshaper Skyborne", faction = "Horde" }
  H.fire(K, "PLAYER_TARGET_CHANGED"); H.run(1)
  K.target.dead = true; H.fire(K, "UNIT_HEALTH", "target"); H.run(2)
  check(elves() == e0 + 3, "your target elf seen dead, no honor, no message: counts")
  -- then the honorable kill arrives for the same elf: still counted once, and a grudge on them is avenged
  A.ns.Data.Put("grudges", A.ns.Data.KeyOf("Orrin Gray"), { against = "Orrin Gray", faction = "Horde", deed = "camped the flight master", ts = A.ns.Now() })
  H.run(4)
  H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Orrin Gray dies, honorable kill Rank: Scout (Estimated Honor Points: 12)"); H.run(4)
  check(elves() == e0 + 3, "the same elf isn't counted twice")
  check(K.ns.Data.Avenged(A.ns.Data.KeyOf("Orrin Gray")) ~= nil, "and the honorable kill still avenges the grudge")
  -- the full combat log is off-limits on Forever: never registered (it pops "blocked from an action")
  check((_G.IRONFORGED_FORBIDDEN or 0) == 0, "the addon never registers the protected full combat log")
  -- in a battleground: still no
  K.inBG = true
  elf("Wyn Gray")
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Wyn Gray!"); H.run(2)
  K.inBG = false
  check(elves() == e0 + 3, "battleground elves still don't count")
  K.target = nil
end

-- Grudge targets are avenged through every way a kill is noticed, elf or not
do
  local me = K.ns.PlayerName()
  local function avengedCount() return (K.ns.db.pvp[me] and K.ns.db.pvp[me].avenged) or 0 end
  local function elves() return (K.ns.db.pvp[me] and K.ns.db.pvp[me].elves) or 0 end
  K.inBG, K.instanceType = false, nil
  local function grudge(name, faction)
    A.ns.Data.Put("grudges", A.ns.Data.KeyOf(name), { against = name, faction = faction or "Horde", deed = "camped the flight master", ts = A.ns.Now() })
    H.run(4)
    return A.ns.Data.KeyOf(name)
  end
  local function avenged(key) return K.ns.Data.Avenged(key) ~= nil end
  local function fight(name, race)
    H.clock = H.clock + 3700
    K.target = { name = name, race = race or "Orc", raceName = race or "Orc", faction = "Horde" }
    H.fire(K, "PLAYER_TARGET_CHANGED"); H.fire(K, "UNIT_HEALTH", "target"); H.run(1)
  end
  local function rise() K.sessionHK = (K.sessionHK or 0) + 1; H.fire(K, "PLAYER_PVP_KILLS_CHANGED"); H.run(6) end
  H.fire(K, "PLAYER_ENTERING_WORLD", false, true); H.run(1)
  local a0 = avengedCount()

  -- the kill message names them
  local k1 = grudge("Grashnak One")
  fight("Grashnak One")
  H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Grashnak One dies, honorable kill Rank: Scout (Estimated Honor Points: 12)"); H.run(4)
  check(avenged(k1), "a grudge target named in the kill message is avenged")
  -- no message, death not seen: the kill count goes to the Horde player you were fighting
  local k2 = grudge("Grashnak Two")
  fight("Grashnak Two")
  K.target = nil; H.fire(K, "PLAYER_TARGET_CHANGED"); H.run(2)
  rise()
  check(avenged(k2), "no message, death not seen: the grudge target you were fighting is avenged")
  -- a kill with no honor: you slew them
  local k3 = grudge("Grashnak Three")
  fight("Grashnak Three")
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Grashnak Three!"); H.run(2)
  check(avenged(k3), "\"You have slain\" with no honor avenges the grudge")
  -- no honor, your target seen dead
  local k4 = grudge("Grashnak Four")
  fight("Grashnak Four")
  K.target.dead = true; H.fire(K, "UNIT_HEALTH", "target"); H.run(2)
  check(avenged(k4), "your grudge target seen dead with no honor is avenged")
  -- "X dies." while you're fighting them
  local k5 = grudge("Grashnak Five")
  fight("Grashnak Five")
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "Grashnak Five dies."); H.run(2)
  check(avenged(k5), "\"X dies.\" for the grudge target you were fighting avenges it")
  -- "X dies." for someone you weren't fighting: not yours
  K.target = nil; H.fire(K, "PLAYER_TARGET_CHANGED"); H.run(20)
  local k6 = grudge("Grashnak Six")
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "Grashnak Six dies."); H.run(2)
  check(not avenged(k6), "a grudge target dying to someone else, out of your fight, isn't avenged by you")
  -- Alliance grudges are still an officer's call
  local k7 = grudge("Tagthief Eight", "Alliance")
  H.clock = H.clock + 3700
  K.target = { name = "Tagthief Eight", race = "Human", raceName = "Human", faction = "Alliance" }
  H.fire(K, "PLAYER_TARGET_CHANGED"); H.run(1)
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Tagthief Eight!"); H.run(2)
  check(not avenged(k7), "Alliance grudges aren't avenged by a kill")
  -- each grudge counts once, however many ways the kill shows up
  check(avengedCount() == a0 + 5, "five grudges avenged, five on the tally")
  local k9 = grudge("Grashnak Nine")
  fight("Grashnak Nine")
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Grashnak Nine!"); H.run(1)
  H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Grashnak Nine dies, honorable kill Rank: Scout (Estimated Honor Points: 12)")
  rise()
  check(avenged(k9) and avengedCount() == a0 + 6, "no-honor line, honor message and kill count for one foe: avenged once")
  -- an elf with a grudge: both count; in a battleground the grudge is avenged but the elf isn't counted
  local e0 = elves()
  local k10 = grudge("Sylwen Grudgeleaf")
  fight("Sylwen Grudgeleaf", "BloodElf")
  H.fire(K, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Sylwen Grudgeleaf!"); H.run(2)
  check(avenged(k10) and elves() == e0 + 1, "a grudged elf: avenged and counted")
  K.inBG = true
  local k11 = grudge("Lirael Grudgeleaf")
  fight("Lirael Grudgeleaf", "BloodElf")
  H.fire(K, "CHAT_MSG_COMBAT_HONOR_GAIN", "Lirael Grudgeleaf dies, honorable kill Rank: Scout (Estimated Honor Points: 12)"); H.run(4)
  K.inBG = false
  check(avenged(k11) and elves() == e0 + 1, "in a battleground the grudge is avenged, the elf isn't counted")
  K.target = nil
end

-- Regions: Aussie dwarves find each other
do
  local CK = K.ns.CharInfo
  check(CK.MyRegion() == nil, "no region until you pick one")
  check(CK.SetRegion("oce") and M.ns.CharInfo.SetRegion("oce") and D.ns.CharInfo.SetRegion("eu"), "members pick their region")
  check(not CK.SetRegion("mars"), "only the listed regions")
  H.run(8)
  check(A.ns.CharInfo.RegionName("Kurdran") == "Australia / NZ", "guildmates see the region")
  local oce = A.ns.CharInfo.InRegion("oce")
  check(#oce == 2, "the Australia / NZ group has its two dwarves")
  -- the Roster finds them by region words
  A.ns.ToggleMain("roster")
  local rf
  for _, f in ipairs(A.frames) do if f.list and f.scan then rf = f end end
  rf.search:SetText("aussie"); rf.search.__scripts.OnTextChanged(rf.search); H.run(2)
  local names = {}
  for _, it in ipairs(rf.list.items or {}) do names[#names + 1] = it.data end
  table.sort(names)
  check(table.concat(names, ",") == "Kurdran,Muradin", "searching \"aussie\" in the Roster shows that group")
  rf.search:SetText(""); rf.search.__scripts.OnTextChanged(rf.search); H.run(2)
  -- the Standing tab shows the group and opens it in the Roster
  K.ns.ToggleMain("profile")
  local pf
  for _, f in ipairs(K.frames) do if f.regionInfo then pf = f end end
  check(pf and pf.regionButton.__text == "Australia / NZ" and pf.regionInfo.__text:find("2 in the guild", 1, true),
    "Standing shows your region and how many share it")
  check(pf.regionInfo.__text:find("Muradin", 1, true) ~= nil, "and who from it is online")
  check(pcall(K.ns.UI.ShowRegionInRoster, "oce"), "the Show them in the Roster button works")
  K.ns.ToggleMain()
  -- one choice covers every character on the account
  check(K.ns.db.region == "oce", "the region is kept for the whole account")
  check(CK.SetRegion(nil) and (H.run(6) or true) and A.ns.CharInfo.Region("Kurdran") == nil, "and can be cleared")
end

-- PvP ranks in the Roster
do
  local B = K.ns.Blood
  check(B.MyPvPRank() == nil, "no PvP rank before any rank title is earned")
  K.titles[3] = "Private %s"; K.titles[19] = "Knight-Lieutenant %s"; K.titles[5] = "Corporal "
  check(B.MyPvPRank() == 7, "the PvP rank comes from the highest rank title earned")
  B.Publish(); H.run(6)
  check(A.ns.Blood.PvPRankOf("Kurdran") == 7, "guildmates get the PvP rank")
  A.ns.ToggleMain("roster")
  local rl
  for _, f in ipairs(A.frames) do if f.list and f.scan then rl = f.list end end
  local cell
  for _, it in ipairs(rl and rl.items or {}) do if it.data == "Kurdran" then cell = it.cols[4] end end
  check(cell == "R7 Knight-Lt", "the Roster shows it in the PvP column")
  local total = 0
  for _, h in ipairs(rl.headers) do total = total + h:GetWidth() + 2 end
  check(total <= rl:GetWidth() - 20, "the Roster's columns fit inside the window")
  check(A.ns.Blood.PvPRankName(7) == "R7 Knight-Lieutenant", "the member card spells it out")
  K.env.UnitPVPRank = function() return 14 end
  check(B.MyPvPRank() == 10, "the game's rank function is used when it has one")
  K.env.UnitPVPRank = nil
  -- Forever: the rank is a renown track (faction 2800), as the game's PvP pane reads it
  K.env.C_MajorFactions = { GetMajorFactionProgressionInfo = function(id) if id == 2800 then return { renownLevel = 5 } end end }
  local r, from = B.MyPvPRank()
  check(r == 5 and from == "pvp", "on Forever the rank comes from the PvP rank track")
  K.env.C_MajorFactions.GetMajorFactionProgressionInfo = function(id) if id == 2800 then return { renownLevel = 0 } end end
  check(B.MyPvPRank() == 0 and B.PvPRankName(0) == "Unranked", "no rank yet reads Unranked")
  K.env.C_MajorFactions = nil
  -- Forever's lifetime stats: (kills, highest rank)
  K.env.GetPVPLifetimeStats = function() return 120, 9 end
  check(B.MyPvPRank() == 5, "Forever's lifetime stats give the highest rank")
  K.env.GetPVPLifetimeStats = nil
  K.titles = {}
  K.env.SlashCmdList.IRONFORGED("pvprank")
  check(K.chat[#K.chat]:find("couldn't read your PvP rank", 1, true) ~= nil, "/hold pvprank says when it can't read the rank")
  B.Publish(); H.run(6)
end

-- Character notes and account ranks
do
  local CK, CM, CA = K.ns.CharInfo, M.ns.CharInfo, A.ns.CharInfo
  -- a note, shown to everyone
  check(CK.SetNote("Known as Grimbeard on the forums"), "a member saves a note for their character")
  H.run(6)
  check(CA.Note("Kurdran") == "Known as Grimbeard on the forums", "guildmates see the note")
  check(not A.ns.Data.CanWrite("charinfo", "Kurdran", { note = "hacked" }, "Muradin"), "nobody else can write your note")
  check(not CK.SetNote(string.rep("x", 200)) or #CA.Note("Kurdran") <= 60, "notes are kept short")
  CK.SetNote("Known as Grimbeard"); H.run(6)
  check(pcall(A.ns.UI.ShowMember, "Kurdran"), "the member card shows it")
  check(pcall(K.ns.ToggleMain, "profile") and pcall(K.ns.ToggleMain, "profile"), "the Standing tab draws with the note box")
  -- account ranks: Kurdran (Vanguard) and Muradin (Veteran) are on one account
  K.env.IronforgedDB.accountChars = { Kurdran = true, Muradin = true }
  M.env.IronforgedDB.accountChars = { Kurdran = true, Muradin = true }
  CK.Refresh(); CM.Refresh(); H.run(8)
  local best, from = CA.BestRank("Kurdran")
  check(best == "Veteran" and from == "Muradin", "an alt shows the account's highest rank")
  check(CA.RankText("Kurdran"):find("Vanguard", 1, true) and CA.RankText("Kurdran"):find("(Veteran)", 1, true), "as \"Vanguard (Veteran)\"")
  check(CA.BestRank("Muradin") == nil, "the higher-ranked character shows just its own rank")
  -- a claim the other character doesn't back up shows nothing
  E.env.IronforgedDB.accountChars = { Elda = true, Thorin = true }
  E.ns.CharInfo.Refresh(); H.run(8)
  check(CA.BestRank("Elda") == nil, "listing the Thane as your alt doesn't borrow their rank")
  check(pcall(K.ns.ToggleMain, "roster"), "the roster draws with account ranks")
  check(CA.Note("Kurdran") == "Known as Grimbeard", "note still there after the account update")
end

-- "X has arrived": only for a real login, never for a reload
-- (members say hello to the relays, so an officer is the one who hears it)
do
  local function arrivals(c, who, from)
    local n = 0
    for i = from + 1, #c.chat do
      for _, a in ipairs(c.ns.Flavor.lines.arrival) do
        if c.chat[i]:find((a:gsub("%%s", who)), 1, true) then n = n + 1 end
      end
    end
    return n
  end
  local c0 = #A.chat
  D = H.relog(D); H.run(60)
  check(arrivals(A, "Dagna", c0) == 0, "a guildmate who reloads isn't announced")
  c0 = #A.chat
  H.logout(D); H.run(5)
  D = H.relog(D); H.run(60)
  check(arrivals(A, "Dagna", c0) == 1, "a guildmate who logs in is announced once")
  c0 = #A.chat
  H.run(1000)
  check(arrivals(A, "Dagna", c0) == 0, "and not again while they stay on")
  check(arrivals(D, "Thorin", 0) == 0, "someone logging in isn't told about everyone already on")
end

-- Every popup waits until the fight is over, then they come up one at a time
do
  local n = M.env.IronforgedNotice
  if n then n:Hide() end
  M.inCombat = true
  M.ns.UI.Notice({ id = "t1", title = "First", text = "one" })
  M.ns.UI.Notice({ id = "t2", title = "Second", text = "two" })
  M.ns.UI.Notice({ id = "t2", title = "Second (newer)", text = "two again" })
  M.ns.UI.Notice({ id = "t3", title = "Dropped", text = "three" })
  M.ns.UI.HideNotice("t3")
  n = M.env.IronforgedNotice
  check(not (n and n:IsShown()), "no popup mid-fight")
  check(M.ns.UI.PendingNotices() == 2, "they wait, a newer one replacing the older with the same id")
  M.inCombat = false
  H.fire(M, "PLAYER_REGEN_ENABLED"); H.run(1)
  n = M.env.IronforgedNotice
  check(n and n:IsShown() and n.id == "t1", "the first comes up when the fight ends")
  n:Hide(); H.run(1)
  check(n:IsShown() and n.id == "t2" and n.title.__text == "Second (newer)", "then the next, the newer version")
  n:Hide(); H.run(1)
  check(not n:IsShown() and M.ns.UI.PendingNotices() == 0, "and nothing left over")
  -- a fight starting between popups holds the rest
  M.inCombat = true
  M.ns.UI.Notice({ id = "t4", title = "Later", text = "four" })
  M.inCombat = false
  M.ns.UI.Notice({ id = "t5", title = "Now", text = "five" })
  check(n:IsShown() and n.id == "t5", "out of combat a popup shows right away")
  M.inCombat = true
  n:Hide(); H.run(1)
  check(not n:IsShown(), "closing one mid-fight doesn't bring up the next")
  M.inCombat = false
  H.fire(M, "PLAYER_REGEN_ENABLED"); H.run(1)
  check(n:IsShown() and n.id == "t4", "it comes up after")
  n:Hide(); H.run(1)
end

-- Grudges are matched even when the names don't line up exactly
do
  local function grudge(name)
    A.ns.Data.Put("grudges", A.ns.Data.KeyOf(name), { against = name, faction = "Horde", deed = "camped the flight master", ts = A.ns.Now() })
    H.run(4)
    return A.ns.Data.KeyOf(name)
  end
  local D_ = K.ns.Data
  -- the kill message gives just the first name; the grudge has the surname
  local k1 = grudge("Zugrak Bonesplitter")
  check(#D_.GrudgesAgainst("Zugrak") == 1, "a first name alone finds the grudge written with the surname")
  H.clock = H.clock + 3700
  K.ns.Blood.OnHonorableKill("Zugrak"); H.run(4)
  check(D_.Avenged(k1) ~= nil, "and a kill naming only the first name avenges it")
  -- the grudge was typed without the accent the game uses
  local k2 = grudge("Jael Darkleaf")
  check(#D_.GrudgesAgainst("Jaël Darkleaf") == 1, "accents don't stop a match")
  H.clock = H.clock + 3700
  K.ns.Blood.OnHonorableKill("Jaël Darkleaf"); H.run(4)
  check(D_.Avenged(k2) ~= nil, "a kill on the accented name avenges the plain-typed grudge")
  -- and the other way round
  local k3 = grudge("Ñoam Stompsky")
  check(#D_.GrudgesAgainst("Noam Stompsky") == 1, "an accented grudge matches the plain name")
  -- different people stay different
  local k4 = grudge("Zugrak Skullcrusher")
  check(#D_.GrudgesAgainst("Zugrak Bonecrusher") == 0, "a different surname doesn't match")
end

-- A grudge avenged in a group counts for every guildmate in the group
do
  local function grudge(name)
    A.ns.Data.Put("grudges", A.ns.Data.KeyOf(name), { against = name, faction = "Horde", deed = "ganked the flight master", ts = A.ns.Now() })
    H.run(4)
    return A.ns.Data.KeyOf(name)
  end
  local function tally(c) local p = c.ns.db.pvp[c.ns.PlayerName()]; return p and p.avenged or 0 end
  local k1 = grudge("Grimtusk Gorefang")
  K.inGroup = true
  K.units.party1 = { name = "Muradin" }
  K.units.party2 = { name = "Randomhuman" } -- not in the guild
  local kBefore, mBefore, dBefore = tally(K), tally(M), tally(D)
  H.clock = H.clock + 3700
  K.ns.Blood.OnHonorableKill("Grimtusk Gorefang"); H.run(8)
  local a = A.ns.Data.Avenged(k1)
  check(a and a.by == "Kurdran" and type(a.party) == "table" and #a.party == 1 and a.party[1] == "Muradin",
    "the avenged record names the guildmates in the group")
  check(tally(K) == kBefore + 1 and tally(M) == mBefore + 1, "the slayer and their grouped guildmate both get it")
  check(tally(D) == dBefore, "guildmates outside the group don't")
  H.run(20)
  check(tally(M) == mBefore + 1, "and it counts only once")
  check(A.ns.Blood.AvengedBy(a) == "Kurdran, with Muradin", "the Book reads \"Kurdran, with Muradin\"")
  -- a battleground's group of strangers isn't a group for this
  K.inGroup = false; K.units.party1 = nil; K.units.party2 = nil
  K.instanceGroup = true; K.units.raid1 = { name = "Dagna" }
  check(#K.ns.Blood.GroupGuildmates() == 0, "a battleground's random group doesn't share the credit")
  K.instanceGroup = false; K.units.raid1 = nil
end

-- Recovery: a guildmate who doesn't have a clan yet takes it, whoever founded it and whoever leads it now
do
  local KD = M.ns.Data
  -- a clan founded by a lower rank, now led by someone else (handed over)
  local rec = { name = "Blunderblast", founder = "Kurdran", leader = "Dagna" }
  check(KD.CanWrite("Dagna", "clans", "blunderblast", rec), "a handed-over clan is taken from its current leader")
  check(KD.CanWrite("Kurdran", "clans", "blunderblast", rec), "or from its founder")
  check(not KD.CanWrite("Elda", "clans", "blunderblast", rec), "but not from someone unrelated")
  check(KD.Merge("clans", "blunderblast", { d = rec, t = (M.ns.Now() - 100) * 1000, b = "Dagna" }), "and it arrives when catching up")
  KD.Merge("clans", "blunderblast", { x = true, t = K.ns.Now() * 1000, b = "Thorin" }, true)
end
-- Recovery: data saved under another key for the same guild comes back
do
  local db = K.ns.db
  local key = K.ns.GuildKey()
  local guildName = key:match("^(.-)%-") or key
  local other = guildName .. "-SomeOldRealm"
  db.guilds[other] = { colls = { challenges = {
    ["Kurdran#lost1"] = { d = { name = "Lost Challenge", status = "active", ts = 1 }, t = 1000, b = "Kurdran" } } } }
  check(K.ns.Data.AdoptOtherStores(key, guildName) >= 1, "a store saved under another realm name is merged back")
  check(db.guilds[other] == nil and K.ns.Data.Get("challenges", "Kurdran#lost1") ~= nil, "and its challenges are back")
  -- before the game says which realm: the saved store is used, never a new empty one
  local realGNRN = K.env.GetNormalizedRealmName
  K.env.GetNormalizedRealmName = function() return nil end
  check(K.ns.GuildKey() == key, "with no realm name yet, the guild's saved data is still used")
  -- a game that never gives a realm name, and no saved data: the guild still loads
  local realRN = K.env.GetRealmName
  K.env.GetRealmName = function() return nil end
  local savedGuilds = K.ns.db.guilds
  K.ns.db.guilds = {}
  check(K.ns.GuildKey() == guildName, "with no realm name and no saved data, the guild loads under its own name")
  K.ns.db.guilds = savedGuilds
  K.env.GetRealmName = realRN
  K.env.GetNormalizedRealmName = realGNRN
  K.ns.Data.Merge("challenges", "Kurdran#lost1", { x = true, t = K.ns.Now() * 1000, b = "Kurdran" })
end

-- Lost records come back from the guild with a full sync, even right after a recent sync
do
  local ck = K.ns.Challenges.Start(nil, "Keep Me", "Play fair.")
  H.run(10)
  check(A.ns.Data.Get("challenges", ck) ~= nil, "the officers hold the challenge")
  -- the member's copy goes missing (not deleted: just gone from their saved data)
  local raw = K.ns.Data.Raw("challenges")
  raw[ck] = nil
  local clans = K.ns.Data.Raw("clans")
  local lostClan
  local lostRec
  for k, r in pairs(clans) do if not r.x then lostClan, lostRec = k, r; clans[k] = nil; break end end
  K.ns.db.syncedAt, K.ns.db.fullSyncAt = K.ns.Now() * 1000, K.ns.Now() * 1000 -- synced moments ago
  K.env.SlashCmdList.IRONFORGED("sync"); H.run(120)
  check(K.ns.Data.Get("challenges", ck) ~= nil, "/hold sync brings the lost challenge back")
  check(not lostClan or K.ns.Data.Get("clans", lostClan) ~= nil, "and the lost clan")
  K.ns.Challenges.Abandon(ck); H.run(5)
end

-- A failed challenge stays failed when another of the member's computers still shows it under way
do
  local ck = K.ns.Challenges.Start(nil, "Two Computers", "Play fair.")
  H.run(60) -- the sender has sync messages queued ahead
  local DD = A.ns.Data
  local _, liveRec = DD.Get("challenges", ck)
  check(liveRec ~= nil, "guildmates have the challenge")
  -- a stale copy on the member's other computer, touched later, still "active"
  local stale = {}
  for k, v in pairs(liveRec.d) do stale[k] = v end
  stale.lvl = (stale.lvl or 1) + 1
  K.ns.Challenges.Fail(ck, "Cast Shadow Word: Pain."); H.run(60)
  check(DD.Get("challenges", ck).status == "failed", "the failure reaches guildmates")
  check(not DD.Merge("challenges", ck, { d = stale, t = (K.ns.Now() + 30) * 1000, b = "Kurdran" }),
    "a newer copy still under way from another computer doesn't undo it")
  check(DD.Get("challenges", ck).status == "failed", "it stays failed")
  -- and a computer still showing it under way takes the failure, even though its own copy is newer
  local MDd = M.ns.Data
  local failed = select(2, DD.Get("challenges", ck))
  MDd.Raw("challenges")[ck] = { d = stale, t = (K.ns.Now() + 30) * 1000, b = "Kurdran" }
  check(MDd.Merge("challenges", ck, failed), "the other computer takes the failure")
  check(MDd.Get("challenges", ck).status == "failed", "and shows it failed")
  -- an upheld appeal still brings it back
  local restored = {}
  for k, v in pairs(DD.Get("challenges", ck)) do restored[k] = v end
  restored.status, restored.restoredAt = "active", K.ns.Now() + 60
  check(DD.CanWrite("Kurdran", "challenges", ck, restored), "an upheld appeal can still reinstate it")
end

-- A member whose saved data is lost entirely gets their challenges, clan and War Hall counts back
do
  local me = K.ns.PlayerName()
  local ck = K.ns.Challenges.Start(nil, "Survives a wipe", "Play fair.")
  local p = K.ns.db.pvp[me]
  p.world, p.elves = (p.world or 0) + 28, (p.elves or 0) + 4
  K.ns.Blood.Publish(); H.run(60)
  local worldWas, elvesWas = p.world, p.elves
  check(A.ns.Data.Get("pvp", me).world == worldWas and A.ns.Data.Get("challenges", ck) ~= nil, "the guild holds the challenge and the counts")
  -- the saved-data file is lost: a brand new, empty one
  K.env.IronforgedDB = nil
  K = H.relog(K)
  K.ns.Blood.loadedAt = K.env.GetTime() -- a computer starting from nothing waits for the guild's copy
  H.run(5)
  check(K.ns.Data.Get("challenges", ck) == nil, "(the new computer starts empty)")
  H.run(240)
  check(K.ns.Data.Get("challenges", ck) ~= nil, "the challenge comes back from the officers")
  check(K.ns.db.pvp[me] and K.ns.db.pvp[me].world == worldWas and K.ns.db.pvp[me].elves == elvesWas,
    "the War Hall counts come back")
  check(A.ns.Data.Get("pvp", me).world == worldWas, "and the guild's copy was never overwritten with zeros")
  K.ns.Challenges.Abandon(ck); H.run(5)
end

-- A grudge target one-shot without being targeted (a grey lowbie, no honor) is still avenged
do
  local name = "Lowbie Gankfodder"
  A.ns.Data.Put("grudges", A.ns.Data.KeyOf(name), { against = name, faction = "Horde", deed = "camped the flight master", ts = A.ns.Now() })
  H.run(4)
  local gk = A.ns.Data.KeyOf(name)
  K.target = nil
  K.units.nameplate3 = { name = name, race = "Orc", raceName = "Orc", faction = "Horde", player = true }
  H.fire(K, "NAME_PLATE_UNIT_ADDED", "nameplate3"); H.run(1)
  -- out of combat (someone else's fight): not mine
  K.units.nameplate3.dead = true
  H.fire(K, "UNIT_HEALTH", "nameplate3"); H.run(2)
  check(K.ns.Data.Avenged(gk) == nil, "a grudge target dying near me out of my fight isn't avenged by me")
  -- in the fight, never targeted
  K.units.nameplate3.dead = false
  H.clock = H.clock + 30
  K.inCombat = true
  K.units.nameplate3.dead = true
  H.fire(K, "UNIT_HEALTH", "nameplate3"); H.run(2)
  K.inCombat = false
  check(K.ns.Data.Avenged(gk) ~= nil, "one-shot in my fight without being targeted: avenged")
  K.units.nameplate3 = nil
end

-- Dying near the Horde points to Call for Aid, but not in battlegrounds, and not over and over
do
  local function hints()
    local n = 0
    for _, m in ipairs(D.chat) do if m:find("fell with the Horde", 1, true) then n = n + 1 end end
    return n
  end
  local before = hints()
  D.target = { name = "Bgfoe Orc", race = "Orc", raceName = "Orc", faction = "Horde" }
  H.fire(D, "PLAYER_TARGET_CHANGED"); H.run(1)
  D.instanceType = "pvp"
  H.fire(D, "PLAYER_DEAD"); H.run(1)
  check(hints() == before, "no Call for Aid hint when dying in a battleground")
  D.instanceType = "arena"
  H.fire(D, "PLAYER_DEAD"); H.run(1)
  check(hints() == before, "or in an arena")
  D.instanceType = nil
  H.fire(D, "PLAYER_TARGET_CHANGED"); H.run(1)
  H.fire(D, "PLAYER_DEAD"); H.run(1)
  check(hints() == before + 1, "the hint shows when dying near the Horde in the open world")
  H.fire(D, "PLAYER_TARGET_CHANGED"); H.run(1)
  H.fire(D, "PLAYER_DEAD"); H.run(1)
  check(hints() == before + 1, "but not again on the next death right after")
  D.target = nil
end

-- The Book of Grudges: search by name, and the "grudged foe is near" popup shows the whole deed
do
  local long = "Stole a Silver Vein from me when I cleared the whole cave to claim it myself, then danced on my corpse and laughed in say chat about it"
  A.ns.Data.Put("grudges", A.ns.Data.KeyOf("Searchy Foe"), { against = "Searchy Foe", faction = "Horde", deed = long, ts = A.ns.Now() })
  H.run(3)
  A.ns.ToggleMain("grudges")
  local gf
  for _, f in ipairs(A.frames) do if f.search and f.writeButton then gf = f end end
  check(gf ~= nil, "the Book has a search box")
  gf.search:SetText("searchy"); gf.search.__scripts.OnTextChanged(gf.search); H.run(1)
  local rows = gf.list.items or {}
  check(#rows == 1 and rows[1].data == A.ns.Data.KeyOf("Searchy Foe"), "searching a name finds that grudge")
  gf.search:SetText(""); gf.search.__scripts.OnTextChanged(gf.search); H.run(1)
  check(#(gf.list.items or {}) > 1, "clearing the search shows the whole book")
  A.ns.ToggleMain()
  -- the popup gets the whole deed and can open the grudge
  local got
  A.ns.On("GRUDGE_NEAR", function(foe, deed, count, key) got = { deed = deed, key = key } end)
  A.target = { name = "Searchy Foe", race = "Orc", raceName = "Orc", faction = "Horde" }
  H.fire(A, "PLAYER_TARGET_CHANGED"); H.run(2)
  check(got and got.deed == long and got.key == A.ns.Data.KeyOf("Searchy Foe"), "the alert carries the whole deed and the grudge")
  local doom = A.env.IronforgedDoomFrame
  check(doom and doom:IsShown() and doom.read:IsShown(), "the popup has a Read grudge button")
  doom.read.__scripts.OnClick(doom.read)
  check(A.env.IronforgedDialog:IsShown(), "which opens the grudge")
  A.env.IronforgedDialog:Hide(); doom:Hide(); A.target = nil
  if A.ns.UI.Refresh then A.ns.ToggleMain(); A.ns.ToggleMain() end
end

-- Officers post the recruitment message from the Roster tab
do
  local R = A.ns.Recruit
  R.ResetCooldown()
  A.publicChat = {}
  check(R.Message():find("is recruiting dwarves", 1, true) ~= nil, "a default recruitment message is ready")
  local ok = R.Send("Join us, lads!", "General")
  check(ok and A.publicChat[1] and A.publicChat[1].channel == "CHANNEL" and A.publicChat[1].target == 1, "officer posts to General")
  local ok2, why2 = R.Send("Again!", "General")
  check(not ok2 and why2:find("minute", 1, true), "one post a minute")
  R.ResetCooldown()
  A.channels = { 1, "General - Dun Morogh", false }
  local ok3, why3 = R.Send("Trade?", "Trade")
  check(not ok3 and why3:find("capital cities", 1, true), "Trade outside a city explains why")
  check(R.Send("Zone general", "General") and A.publicChat[#A.publicChat].target == 1, "a zone's General is found by name")
  R.ResetCooldown()
  check(R.Send("Hear me!", "YELL") and A.publicChat[#A.publicChat].channel == "YELL", "yell works too")
  A.channels = { 1, "General", false, 2, "Trade", false }
  local okK, whyK = K.ns.Recruit.Send("I'm only a Vanguard", "General")
  check(not okK and whyK:find("Veterans and above", 1, true), "ranks below Veteran can't send it")
  M.publicChat = {}
  M.ns.Recruit.ResetCooldown()
  check(M.ns.Recruit.Send("A Veteran recruits!", "General") and M.publicChat[1] and M.publicChat[1].target == 1, "Veterans can send it")
  check(M.ns.Recruit.CanSend() and E.ns.Recruit.CanSend() and not K.ns.Recruit.CanSend(), "Veteran and above recruit; Vanguard doesn't")
  -- the window: send with a changed message, and it's saved for every officer
  R.ResetCooldown()
  A.ns.UI.OpenRecruit()
  local d = A.env.IronforgedDialog
  check(d:IsShown(), "the Recruit window opens for officers")
  local sendBtn
  for _, b in ipairs(d.buttons or {}) do if b.__text == "Send to General" and b:IsShown() then sendBtn = b end end
  local before = #A.publicChat
  if sendBtn then sendBtn:Click() end
  check(sendBtn ~= nil and #A.publicChat == before + 1 and A.publicChat[#A.publicChat].text == R.Message(), "the Send to General button posts the message")
  check(A.publicChat[#A.publicChat].channel == "CHANNEL" and A.publicChat[#A.publicChat].target == 1, "and it goes to General")
  check(R.SaveMessage("Ironforged wants YOU. Whisper me!"), "officers save the message")
  H.run(6)
  check(B.ns.Recruit.Message() == "Ironforged wants YOU. Whisper me!", "the saved message reaches other officers")
  check(not E.ns.Recruit.SaveMessage("hacked") and not M.ns.Recruit.SaveMessage("hacked"), "only officers change the saved message")
  -- a Veteran's window: sends, but their edits don't replace the guild's message
  M.ns.Recruit.ResetCooldown()
  M.ns.UI.OpenRecruit()
  local md = M.env.IronforgedDialog
  check(md:IsShown(), "the Recruit window opens for Veterans")
  local mb
  for _, b in ipairs(md.buttons or {}) do if b.__text == "Send to General" and b:IsShown() then mb = b end end
  local mBefore = #M.publicChat
  if mb then mb:Click() end
  check(#M.publicChat == mBefore + 1, "a Veteran's Send button posts")
  H.run(4)
  check(A.ns.Recruit.Message() == "Ironforged wants YOU. Whisper me!", "and the guild's message stays as the officers set it")
  d:Hide()
  A.ns.ToggleMain()
  local okR = pcall(A.ns.UI.Refresh or function() end)
  check(okR, "the roster draws with the Recruit button")
end

-- The greeting bar can be dragged by its grip, and right-click puts it back
do
  local bar, grip = K.env.IronforgedGreetBar, K.env.IronforgedGreetGrip
  check(bar ~= nil and grip ~= nil, "the greeting bar has a drag grip")
  if bar and grip then
    bar.GetPoint = function() return "CENTER", K.env.UIParent, "CENTER", 120, -80 end
    grip.__scripts.OnDragStart(grip); grip.__scripts.OnDragStop(grip)
    local pos = K.ns.settings.greetPos
    check(pos and pos.point == "CENTER" and pos.x == 120 and pos.y == -80, "dragging the bar saves its spot")
    grip.__scripts.OnClick(grip, "RightButton")
    check(K.ns.settings.greetPos == nil, "right-click puts the bar back under the target")
    K.inCombat = true
    local moved = false
    bar.StartMoving = function() moved = true end
    grip.__scripts.OnDragStart(grip)
    check(not moved, "the bar can't be moved in combat")
    K.inCombat = false
  end
end

-- Clan leaders rename their clan: the key stays, members stay, everyone sees the new name
do
  local MD, KD, AD = M.ns.Data, K.ns.Data, A.ns.Data
  check(MD.Put("clans", "ironhelm", { name = "Ironhelm", founder = "Muradin", leader = "Muradin" }), "a clan to rename")
  H.run(5)
  KD.Put("clanship", "Kurdran", { clan = "ironhelm" }); H.run(5)
  local function rename(client, id, newName)
    local UIc, spec = client.ns.UI, nil
    local real = UIc.OpenForm
    UIc.OpenForm = function(sp) spec = sp end
    UIc.EditClan(id)
    UIc.OpenForm = real
    local c = client.ns.Data.Get("clans", id)
    return spec.onSave({ name = newName, motto = c.motto or "", desc = c.desc or "" })
  end
  rename(M, "ironhelm", "Stonehelm Brotherhood"); H.run(6)
  check(AD.Get("clans", "ironhelm").name == "Stonehelm Brotherhood" and KD.Get("clans", "ironhelm").name == "Stonehelm Brotherhood",
    "the leader renames the clan and everyone sees it")
  check(AD.ClanOf("Kurdran") == "ironhelm" and KD.ClanName("ironhelm") == "Stonehelm Brotherhood", "members stay in the renamed clan")
  check(not KD.Put("clans", "ironhelm", { name = "Kurdran's Clan", firstName = "Ironhelm", founder = "Muradin", leader = "Muradin" }, true),
    "a member who isn't the leader can't rename it")
  check(D.ns.Data.Put("clans", "goldbeard", { name = "Goldbeard", founder = "Dagna", leader = "Dagna" }), "a second clan")
  H.run(5)
  rename(M, "ironhelm", "Goldbeard"); H.run(2)
  check(MD.Get("clans", "ironhelm").name == "Stonehelm Brotherhood", "a clan can't take another clan's name")
  rename(D, "goldbeard", "Stonehelm Brotherhood"); H.run(2)
  check(D.ns.Data.Get("clans", "goldbeard").name == "Goldbeard", "nor the other way round")
  rename(M, "ironhelm", "Ironhelm"); H.run(6)
  check(AD.Get("clans", "ironhelm").name == "Ironhelm" and AD.Get("clans", "ironhelm").firstName == nil, "renaming back to the founding name")
  check(not MD.Put("clans", "fakekey", { name = "Something", firstName = "Other", founder = "Muradin", leader = "Muradin" }, true),
    "a clan's key must match the name it was founded under")
end

-- Clan leaders hand leadership to another member
do
  local MD, KD, AD = M.ns.Data, K.ns.Data, A.ns.Data
  -- Muradin leads "ironhelm" (from the rename test); Kurdran is a member
  check(AD.ClanOf("Kurdran") == "ironhelm" and AD.IsClanLeader("Muradin", "ironhelm"), "(setup) Muradin leads, Kurdran is in")
  check(not KD.HandOverClan("ironhelm", "Kurdran"), "a member can't make themselves leader")
  check(MD.HandOverClan("ironhelm", "Kurdran"), "the leader hands the clan to Kurdran")
  H.run(6)
  check(AD.IsClanLeader("Kurdran", "ironhelm") and KD.IsClanLeader("Kurdran", "ironhelm"), "everyone sees Kurdran as leader")
  check(AD.Get("clanship", "Muradin") and AD.Get("clanship", "Muradin").clan == "ironhelm" and AD.ClanOf("Kurdran") == "ironhelm",
    "the old leader stays in the clan as a member")
  check(AD.Get("clans", "ironhelm").founder == "Muradin", "the founder is still recorded as Muradin")
  local c = MD.Get("clans", "ironhelm")
  check(not MD.Put("clans", "ironhelm", { name = "Muradin's Again", firstName = c.firstName or c.name, founder = "Muradin", leader = "Muradin" }, true),
    "the old leader can't take it back or edit it")
  local kc = KD.Get("clans", "ironhelm")
  check(KD.Put("clans", "ironhelm", { name = kc.name, firstName = kc.firstName, motto = "Iron holds", founder = "Muradin", leader = "Kurdran" }),
    "the new leader edits the clan")
  check(not KD.Put("clans", "ironhelm", { name = kc.name, firstName = kc.firstName, founder = "Kurdran", leader = "Kurdran" }, true),
    "the founder can't be rewritten")
  H.run(5)
  -- an officer can hand it on too, and the old leader stays a member
  check(A.ns.Data.HandOverClan("ironhelm", "Muradin"), "an officer hands the clan back to Muradin")
  H.run(6)
  check(KD.IsClanLeader("Muradin", "ironhelm") and KD.ClanOf("Kurdran") == "ironhelm", "Muradin leads again; Kurdran is still in")
  local okS = pcall(M.ns.UI.ShowClan, "ironhelm")
  check(okS, "the clan page opens with the hand-over button")
end

-- Officers export the Book of Grudges as text or CSV
do
  A.ns.Data.Put("grudges", A.ns.Data.KeyOf("Quote Guy"), { against = "Quote Guy", faction = "Horde", where = "Loch Modan", deed = 'Said "dwarves are short", twice', ts = A.ns.Now() })
  H.run(3)
  local txt = A.ns.UI.GrudgeExportText(true)
  check(txt:find("Book of Grudges", 1, true) and txt:find("Quote Guy (Horde)", 1, true) and txt:find("[Loch Modan]", 1, true),
    "export as text lists the grudges")
  check(txt:find("__UNAVENGED__", 1, true) ~= nil, "text export groups unavenged grudges")
  local csvText = A.ns.UI.GrudgeExportCSV(true)
  check(csvText:find("^Date,Against,Side,Where,What they did") ~= nil, "CSV export has a header row")
  check(csvText:find('"Said ""dwarves are short"", twice"', 1, true) ~= nil, "CSV quotes commas and quotation marks properly")
  local avengedOnlyHidden = A.ns.UI.GrudgeExportText(false)
  check(not avengedOnlyHidden:find("__AVENGED__", 1, true), "avenged grudges left out when not shown")
  local reading = A.ns.UI.GrudgeExportReading(true)
  check(reading:find("Quote Guy | Horde | ", 1, true) and reading:find('| Said "dwarves are short", twice', 1, true),
    "the reading export has name, faction, date and the deed on one line")
  check(reading:find("^Name | Faction | Date | What they did | Written by\n") ~= nil, "the reading header names the writer column")
  check(reading:find('twice | ' .. A.ns.Name(A.full), 1, true) ~= nil, "and each line ends with who wrote the grudge")
  check(not reading:find("Loch Modan", 1, true), "and nothing else")
  local okE = pcall(A.ns.UI.ExportGrudges, "csv")
  check(okE and A.env.IronforgedDialog:IsShown(), "officers get the export window")
  A.env.IronforgedDialog:Hide()
  local before = #D.chat
  D.ns.UI.ExportGrudges("text")
  local refused = false
  for i = before + 1, #D.chat do if D.chat[i]:find("Only officers can export", 1, true) then refused = true end end
  check(refused, "regular members can't export")
end

-- Call for aid from a solo start: four invites, then a raid, then the rest
do
  local LKa = K.ns.LFD
  local ak = LKa.CallForAid(); H.run(2)
  for _, c in ipairs({ D, M, A }) do c.ns.LFD.Join(ak, "dps") end
  H.run(3)
  local n = #LKa.Joins(ak)
  K.invites = {}; K.inGroup, K.inRaid, K.leader = false, false, false
  -- pretend a few more signed up so there are more than four
  for i = 1, 3 do K.ns.Data.Merge("lfdjoin", ak .. "#" .. ({ "Hilda", "Thorin", "Frugo" })[i], { d = { role = "dps", ts = 1 }, t = K.ns.Stamp(), b = ({ "Hilda", "Thorin", "Frugo" })[i] }, true) end
  local online = 0
  for _, j in ipairs(LKa.Joins(ak)) do if K.ns.roster[j.member] and K.ns.roster[j.member].online then online = online + 1 end end
  LKa.InviteAll(ak)
  check(#K.invites == math.min(4, online), "solo: only four invites go out at first (" .. #K.invites .. " of " .. online .. " online)")
  if online > 4 then
    K.inGroup, K.leader = true, true
    K.partyNames = {}; for _, nm in ipairs(K.invites) do K.partyNames[nm] = true end
    H.fire(K, "GROUP_ROSTER_UPDATE"); H.run(1)
    check(K.inRaid and #K.invites == online, "once the party forms it becomes a raid and the rest are invited")
  end
  LKa.Close(ak, true); H.run(2)
  K.inGroup, K.inRaid, K.leader, K.partyNames, K.invites = false, false, false, nil, {}
end

-- Late joiner converges
local F = H.makeClient("Frugo", nil, "Frugo-Mega"); F.guidOverride = "Player-Frugo-Mega"
H.boot(F)
H.run(90)
for _, coll in ipairs(AD.COLLECTIONS) do
  if not AD.LOCAL_ONLY[coll] then -- crafts are pulled on demand, not synced at login
    check(F.ns.Data.Digest(coll) == AD.Digest(coll), "late joiner digest " .. coll)
  end
end
do
  local function tokenSet(c)
    local set = {}
    for tok in c.ns.Data.RowTokens():gmatch("(%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x)") do set[tok] = true end
    return set
  end
  local ts, ta, missing = tokenSet(F), tokenSet(A), 0
  for tok in pairs(ta) do if not ts[tok] then missing = missing + 1 end end
  check(missing == 0, "late joiner holds every Clans/Promotions/Events/Grudges/War Hall/Titles row in its current version (" .. missing .. " missing)")
  check(AD.ALWAYS_SYNC.clans and AD.ALWAYS_SYNC.events and AD.ALWAYS_SYNC.requests and AD.ALWAYS_SYNC.grudges and AD.ALWAYS_SYNC.pvp and AD.ALWAYS_SYNC.titles and not AD.ALWAYS_SYNC.profiles, "always-sync groups")
  check(not AD.Digests().events and not AD.Digests().grudges and AD.Digests().members, "always-sync collections left out of login digests")
  -- backstories are frozen: kept, but never synced, accepted or written
  local store = AD.Raw("profiles")
  store["Kurdran"] = { d = { backstory = "Born under the mountain" }, t = A.ns.Stamp(), b = "Kurdran" }
  check(not AD.Digests().profiles, "backstories are left out of sync")
  check(not AD.Put("profiles", A.ns.PlayerName(), { backstory = "new" }, true), "backstories can't be written any more")
  A.ns.Comm.Inject("Kurdran", { op = "P", c = "profiles", k = "Kurdran", r = { d = { backstory = "overwritten" }, t = A.ns.Stamp() + 5, b = "Kurdran" } })
  check(AD.Get("profiles", "Kurdran").backstory == "Born under the mountain", "incoming backstories are ignored and the saved one is kept")
  AD.PruneDeparted()
  check(AD.Get("profiles", "Kurdran") ~= nil, "saved backstories are never pruned")
end
do
  -- messages from another protocol version are ignored
  check(A.ns.PROTOCOL == 12 and A.ns.VERSION == "2.18.24", "version 2.18.24 on protocol 12")
  local before = A.ns.Data.Get("profiles", "Kurdran")
  local ok = A.ns.Comm.Inject("Kurdran", { op = "P", c = "profiles", k = "Kurdran", p = 11,
    r = { d = { backstory = "from an old version" }, t = A.ns.Stamp() + 5000, b = "Kurdran" } })
  local after = A.ns.Data.Get("profiles", "Kurdran")
  check(not ok and (not after or after.backstory ~= "from an old version"), "messages from protocol 11 are ignored")
end
do
  local DA = A.ns.Data
  local nowMs = A.ns.Now() * 1000
  check(not DA.Merge("pvp", "Kurdran", { d = { hk = 1 }, t = nowMs + 10 * 60 * 1000, b = "Kurdran" }, false), "stamps from the future are rejected")
  check(not DA.Merge("pvp", "Kurdran", { t = nowMs - (DA.MAX_TOMBSTONE_AGE + 100) * 1000, b = "Kurdran", x = true }, false), "tombstones past their keeping age are rejected")
  -- people who left the guild
  DA.Raw("pvp")["Ghost Walker"] = { d = { hk = 1 }, t = nowMs - 100000, b = "Ghost Walker" }
  check(DA.PruneDeparted() >= 1 and DA.Raw("pvp")["Ghost Walker"] == nil, "rows of people who left the guild are forgotten")
  check(not DA.Merge("pvp", "Ghost Walker", { d = { hk = 1 }, t = nowMs - 50000, b = "Ghost Walker" }, false), "rows from people who left are refused")
  check(DA.Merge("pvp", "Hilda", { d = { hk = 1 }, t = nowMs - 1000, b = "Hilda" }, false) and DA.Raw("pvp")["Hilda"] ~= nil, "guildmates' rows are still accepted")
  check(DA.PruneDeparted() == 0 and DA.Raw("pvp")["Hilda"] ~= nil, "guildmates' rows are kept")
  -- a child row that arrives before its parent waits for it
  local pk = "pendingclan"
  A.ns.Comm.Inject("Muradin", { op = "B", c = "invites", recs = { [pk .. "#Kurdran"] = { d = { by = "Muradin" }, t = A.ns.Stamp(), b = "Muradin" } } }, "WHISPER")
  check(DA.Get("invites", pk .. "#Kurdran") == nil, "an invite for an unknown clan waits")
  A.ns.Comm.Inject("Muradin", { op = "B", c = "clans", recs = { [pk] = { d = { name = "Pendingclan", founder = "Muradin", leader = "Muradin" }, t = A.ns.Stamp(), b = "Muradin" } } }, "WHISPER")
  check(DA.Get("invites", pk .. "#Kurdran") ~= nil, "...and is accepted once its clan arrives")
end
check(F.ns.PlayerName() == "Frugo Mega" and F.ns.IAmOfficer(), "matched by character ID")

-- A guildmate with a Forever surname: whispers go to their real character name
local Bc = H.makeClient("Buttercup", nil, "Buttercup Clamstone-Forever"); Bc.guidOverride = "Player-Buttercup Clamstone-Forever"
H.boot(Bc)
H.run(240)
check(Bc.ns.PlayerName() == "Buttercup Clamstone", "surnamed member recognised")
check(Bc.ns.Data.Digest("grudges") == AD.Digest("grudges"), "surnamed member syncs (whispered records arrive)")
check(A.ns.Name("Buttercup Clamstone-Forever") == "Buttercup Clamstone" and A.ns.Name("Buttercup Clamstone") == "Buttercup Clamstone" and A.ns.Name("Thorin-Forever") == "Thorin", "character name is first name and surname without the realm")
H.run(60) -- let the newcomers' catch-up traffic drain first
A.inRaid, K.inRaid, D.inRaid, Bc.inRaid = true, true, true, true
A.ns.Gamble.Open(100); H.run(2)
Bc.ns.Gamble.Join(); K.ns.Gamble.Join(); H.run(2)
A.ns.Gamble.StartRolling(); H.run(2)
Bc.rollQueue = { 86 }; K.rollQueue = { 12 }
Bc.ns.Gamble.Roll(); K.ns.Gamble.Roll(); H.run(4)
check(A.ns.Gamble.game.rolls["Buttercup Clamstone"] == 86 and A.ns.Gamble.game.phase == "done", "surnamed player's roll counted in a raid")
Bc.ns.Gamble.Open(50); H.run(2)
K.ns.Gamble.Join(); D.ns.Gamble.Join(); H.run(2)
Bc.ns.Gamble.StartRolling(); H.run(2)
K.rollQueue = { 40 }; D.rollQueue = { 7 }
K.ns.Gamble.Roll(); D.ns.Gamble.Roll(); H.run(4)
check(Bc.ns.Gamble.game.phase == "done" and Bc.ns.Gamble.game.rolls["Kurdran"] == 40, "rolls reach a surnamed host")
A.inRaid, K.inRaid, D.inRaid, Bc.inRaid = false, false, false, false

-- UI smoke test for every role
for _, client in ipairs({ A, M, D, K, Hh, B, F }) do
  local cns = client.ns
  local ok, err = pcall(function()
    cns.ToggleMain()
    for _, id in ipairs({ "roster", "clans", "trials", "events", "lfd", "professions", "challenges", "grudges", "blood", "titles", "gamble", "profile", "settings" }) do cns.UI.SelectTab(id) end
    H.run(1)
    cns.UI.ShowMember("Muradin")
    cns.UI.GiveTrial("Kurdran")
    local snapshot = {}
    for i, f in ipairs(client.frames) do snapshot[i] = f end
    for _, f in ipairs(snapshot) do
      if f.__kind == "Button" and f.__scripts.OnClick and f.__text ~= "" then
        CLICKS = (CLICKS or 0) + 1
        local okc, e = pcall(f.__scripts.OnClick, f, "LeftButton")
        if not okc then error("button '" .. tostring(f.__text) .. "': " .. tostring(e)) end
      end
    end
    H.run(2)
  end)
  check(ok, "UI smoke " .. client.name .. (ok and "" or (": " .. tostring(err))))
end

local ok = pcall(function()
  for _, cmd in ipairs({ "", "toast", "lore", "oath", "sync", "status", "help" }) do A.env.SlashCmdList.IRONFORGED(cmd) end
end)
check(ok and A.env.SLASH_IRONFORGED3 == "/if", "slash commands, including /if")

local anyGuild = 0
for _, c in pairs(H.clients) do
  for _, m in ipairs(c.guildChat) do if not (m:find("CHEERS!", 1, true) or m:find(" chugs ", 1, true) or m:find("Gambling", 1, true) or m:find("^%-?1$") or m:find(" owes ", 1, true) or m:find("Rolling for", 1, true) or m:find("Tie for", 1, true) or m:find("Last call", 1, true) or m:find("removed from the game", 1, true) or m:find("Not enough players", 1, true) or m:find("Rolling has started", 1, true)) then anyGuild = anyGuild + 1; print("GUILDCHAT: " .. m) end end
end

-- Anyone can export the guild: name, class and level
do
  local csvRoster = D.ns.UI.RosterExportCSV()
  check(csvRoster:find("^Name,Class,Level\n") ~= nil, "roster export has a header row")
  local lines = 0
  for _ in csvRoster:gmatch("\n") do lines = lines + 1 end
  check(lines == #D.ns.rosterList, "roster export has one line per guild member")
  check(not csvRoster:find("Human", 1, true), "and no race")
  local rows = D.ns.UI.RosterExportRows()
  local sorted = true
  for i = 2, #rows do
    local a, b = rows[i - 1], rows[i]
    if a.class > b.class or (a.class == b.class and a.level < b.level) then sorted = false end
  end
  check(#rows > 0 and sorted, "rows are sorted by class, then highest level first")
  local list = D.ns.UI.RosterExportList()
  check(list:find("^__") ~= nil and list:find("\n%- ") ~= nil, "the Discord list is grouped under class headings")
  for _, fmt in ipairs({ "csv", "list" }) do
    local okR = pcall(K.ns.UI.ExportRoster, fmt)
    check(okR and K.env.IronforgedDialog:IsShown(), "a Vanguard opens the guild export (" .. fmt .. ")")
    K.env.IronforgedDialog:Hide()
  end
end
check(anyGuild == 0, "only Cheers and Cross Gambling post to guild chat")
-- Grudge reading: only the Thane, paste a reading, one line per click
do
  local R, RK = A.ns.GrudgeReading, K.ns.GrudgeReading
  check(R.CanUse() and not RK.CanUse() and not B.ns.GrudgeReading.CanUse(), "only the Thane can lead a grudge reading")
  RK.Show()
  check(not (K.env.IronforgedGrudgeReading and K.env.IronforgedGrudgeReading:IsShown()), "the reading window stays shut for everyone else")
  local long = "/y Grudge 9: " .. string.rep("wordy ", 60) .. "end."
  local paste = "# Open the reading\n/y Kin of Ironforged, gather close!\n\n# Grudge 1: Grubnak of the Horde\n/s Camped the flight master.\n" ..
    "/e raises the book.\nNo command, so it is yelled.\n" .. long .. "\n"
  local n = R.Import(paste)
  local st = A.ns.db.grudgeReading
  check(n == 6 and st.pos == 1, "the pasted reading is loaded: headings skipped, long lines split")
  check(st.lines[1].chan == "YELL" and st.lines[1].head == "Open the reading" and st.lines[2].chan == "SAY"
    and st.lines[2].text == "Camped the flight master." and st.lines[3].chan == "EMOTE" and st.lines[4].chan == "YELL", "each line keeps its channel and heading")
  local fits = true
  for _, l in ipairs(st.lines) do if #l.text > 255 then fits = false end end
  check(fits and st.lines[6].text:find("end.", 1, true), "no line is over 255 characters")
  R.Show(); H.run(1)
  local win = A.env.IronforgedGrudgeReading
  check(win and win:IsShown() and win.line:GetText() == "Kin of Ironforged, gather close!", "the window shows the first line")
  A.publicChat = {}
  win.read.__scripts.OnClick(win.read, "LeftButton")
  win.read.__scripts.OnClick(win.read, "LeftButton")
  check(#A.publicChat == 2 and A.publicChat[1].channel == "YELL" and A.publicChat[1].text == "Kin of Ironforged, gather close!"
    and A.publicChat[2].channel == "SAY", "each click sends one line in its channel")
  check(st.pos == 3 and win.sub:GetText():find("Line 3 of 6", 1, true), "the reading moves on and shows where it is")
  win.back.__scripts.OnClick(win.back, "LeftButton")
  check(st.pos == 2 and win.line:GetText() == "Camped the flight master.", "Back goes to the line before")
  for _ = 1, 10 do win.read.__scripts.OnClick(win.read, "LeftButton") end
  check(st.pos == 7 and #A.publicChat == 6 and win.sub:GetText():find("done", 1, true), "the reading stops at the end")
end

-- Onyxia neck check: raid leaders call it, raiders' addons look for the Drakefire Amulet
do
  local AMULET = 16309
  local raiders = { K, M, D, Hh, B }
  for _, c in ipairs(raiders) do c.inRaid, c.groupSize, c.raidRank = true, #raiders + 1, 0 end
  K.raidRank = 2                                   -- Kurdran leads the raid (a Vanguard, not an officer)
  H.extraRaiders = { { full = "Galiath-Forever", raidRank = 0 } } -- from another guild, no addon
  M.bags[5] = { id = AMULET, count = 1, name = "Drakefire Amulet" }
  D.equip[2] = AMULET                              -- wearing it
  Hh.bank = { AMULET }                             -- left it in the bank
  K.bags[6] = { id = AMULET, count = 1, name = "Drakefire Amulet" }
  -- B (Brann) has none
  for _, c in ipairs(raiders) do c.chat = {} end
  D.ns.Neck.Call()
  check(not (D.env.IronforgedNeckFrame and D.env.IronforgedNeckFrame:IsShown()), "a raider who isn't leader, assistant or officer can't call a neck check")
  K.ns.Neck.Call()
  check(K.env.IronforgedNeckFrame and K.env.IronforgedNeckFrame:IsShown(), "the raid leader's neck check window opens")
  H.run(3)
  local got = {}
  for _, r in ipairs(K.ns.Neck.Results()) do got[r.name] = r.status end
  check(got["Muradin"] == "bag", "amulet in bags counts")
  check(got["Dagna"] == "worn", "a worn amulet counts")
  check(got["Hilda"] == "bank", "an amulet in the bank is flagged")
  check(got["Brann"] == "none", "a raider without the amulet shows as missing")
  check(got["Kurdran"] == "bag", "the leader checks themselves too")
  check(got["Galiath"] == "wait", "a raider without the addon is still waiting at first")
  H.run(8)
  got = {}
  for _, r in ipairs(K.ns.Neck.Results()) do got[r.name] = r.status end
  check(got["Galiath"] == "noaddon", "no answer after a few seconds means no addon")
  check(K.ns.Neck.Results()[1].name == "Brann", "missing raiders are listed first")
  local function said(c, pat) for _, m in ipairs(c.chat) do if m:find(pat, 1, true) then return true end end return false end
  check(said(B, "You don't have the Drakefire Amulet"), "the raider without it is warned")
  check(said(Hh, "in your BANK"), "the raider with it in the bank is told to grab it")
  check(said(M, "you have your Drakefire Amulet"), "raiders with it get a quiet all-clear")
  check(not said(E, "Neck check"), "guildmates outside the raid hear nothing")
  local sum = K.ns.Neck.Summary()
  check(sum:find("MISSING the Drakefire Amulet: Brann", 1, true) and sum:find("In the bank, grab it: Hilda", 1, true) and sum:find("No answer (no addon or an old version), check your own bags: Galiath", 1, true) and sum:find("3 ready", 1, true), "the raid chat summary names who's missing")
  local before = #(H.raidBus or {})
  K.env.IronforgedNeckFrame.post.__scripts.OnClick(K.env.IronforgedNeckFrame.post)
  check(#(H.raidBus or {}) == before + 1 and H.raidBus[#H.raidBus].text:find("Ony neck check", 1, true), "Post to raid chat sends the summary to the raid")
  -- an assistant can call too, and a check from someone outside the raid is ignored
  M.raidRank = 1
  M.ns.Neck.Call()
  check(M.env.IronforgedNeckFrame and M.env.IronforgedNeckFrame:IsShown(), "a raid assistant can call a neck check")
  H.run(3)
  local n = 0; for _ in pairs(M.ns.Neck.Results()) do n = n + 1 end
  check(n == 6, "the assistant sees the whole raid")
  local okNoRaid = true
  E.chat = {}
  E.ns.Neck.Call()
  check(said(E, "Join a raid first"), "outside a raid the neck check says to join one")
  for _, c in ipairs(raiders) do c.inRaid, c.groupSize, c.raidRank = false, 0, nil end
  H.extraRaiders = nil
  for _, c in ipairs(raiders) do if c.env.IronforgedNeckFrame then c.env.IronforgedNeckFrame:Hide() end end
end
print("buttons clicked: " .. tostring(CLICKS))
print(string.format("%d passed, %d failed, %d messages delivered", passed, failed, H.delivered or 0))
os.exit(failed == 0 and 0 or 1)
