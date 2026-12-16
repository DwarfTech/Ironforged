# Ironforged

The guild addon for Ironforged, an all-dwarf guild in World of Warcraft: Forever. It handles the roster, clans, promotion trials, events, Looking for Dwarf groups, a profession directory, the Book of Grudges, the War Hall, titles and backstories, and it watches for non-dwarves in the hold. Everything recorded in it is shared automatically with every guildmate who has Ironforged installed.

Open it with the gold hammer button on the minimap, from the addon list beside the minimap, or with `/hold` (or `/ironforged`).

## Speak Dwarvish

The big **Dwarvish: ON/OFF** button at the top of the window shows whether you're speaking Dwarvish. Click it, right-click the minimap button, or type `/hold dwarvish` to see how to switch: open the chat menu (the speech bubble button beside your chat), choose Language, then Dwarvish. Fellow dwarves understand you, and everyone else sees gibberish. The addon never changes your chat itself, because on WoW: Forever an addon touching the chat box stops party, raid, whisper and battleground chat from sending.

## Cheers

Officers press **Call for Cheers!** at the top of the window, or type `/hold cheers`. You can say what the cheers is for (up to 80 characters, or leave it empty), or type it straight after the command: `/hold cheers Ragnaros is dead!`. The reason shows in the guild chat call, the banner and everyone's popup. The call goes out in guild chat, and everyone with the addon also gets a banner and a Cheers popup with a button to drink an ale from their bags. Ales and stouts are picked first, then other drinks. Drinks are not posted to guild chat: the popup lists who has drunk so far, and the drinker gets a private line ("You chug a Thunder Ale to Frugo. That's 3 mugs raised to the call."). No ale when the call comes? Buy one from an innkeeper: the drink button wakes up as soon as it lands in your bags, and the popup comes back if you closed it. One drink per dwarf per call. Calls last 5 minutes, and an officer can call once a minute. Cheers (guild chat), Cross Gambling (raid chat) and the neck check's Post to raid chat button are the only parts of the addon that post to chat. Members can turn the popup off in Settings.

## Cross Gambling

The **Gambling** button at the top of the window, beside Call for Cheers!, opens Cross Gambling. Nobles and above (and the guild master) can host. The rolling happens in the host's raid: the game itself shows every raid member's /roll to everyone in the raid, so no one can report a roll they didn't make.
1. The host sets the gold amount and presses **Open game**, in a raid or not. Guild chat is told the game is open, to type 1 to join, and to whisper the host **inv** (the host's invite keyword) for a raid invite. If the host is already in a raid, raid chat is told too. While a game is open, the host invites any guildmate who whispers it, even with auto-invite turned off. Guildmates with the addon get a popup with **Join** and, outside the raid, **Ask for invite**, which sends the whisper for them.
2. Players type **1** in guild or raid chat to join, or **-1** to leave. The host can post a **Last call**.
3. The host makes the group a raid (if it isn't one) and presses **Start rolling**. Anyone who joined but isn't in the raid yet is named in guild chat and told to get an invite. Everyone rolls 1 to the amount (`/roll 500`, or the Roll button, which appears once you're in the raid).
4. The highest roll wins, and the lowest roll pays the winner the difference between their rolls. Ties for highest or lowest roll again among the tied players.
5. The result is posted in raid chat. Gold changes hands by trade; the addon only keeps score.

The host can click a player's name in the players list to remove them from the game at any point. If a game drops below two players after rolling starts, it is cancelled.

The **Hall of Fortune** beside the table shows every dwarf's net gold and games played across all recorded games. Anyone in the raid can play, guildmate or not. Officers can delete a recorded game. Members can turn the popup off in Settings.

## Titles

Officers award titles from the **Titles** tab: press **Award a title**, pick the dwarf, type the title, and add a reason if you like. The member gets a popup. Click an awarded title there to strip it. A member can hold any number of titles.

Some titles are earned automatically and move to whoever holds the record. Ties share the title.
- **Elfbane:** most elves slain
- **The Hordebreaker:** most Horde slain
- **The Grudgebearer:** most grudges avenged
- **The Goldbringer:** most gold won at Cross Gambling

Titles show on the Titles tab, on the member's record, in the roster's Title column, and on their tooltip.

## Invite from whispers

Like Leatrix Plus: when a guildmate whispers you **inv**, you invite them to your group automatically. It works when you're solo, or when you lead the group (or have assist in a raid) and there's room. In Settings you can change the keyword (several work, separated by commas, such as `inv, 123`), allow anyone to be invited this way rather than only guildmates, or turn it off.

## Tabs

The side list is split into three sections: **Guild Management** (Roster, Clans, Promotions, Events), **In Game** (Looking for Dwarf, Professions, Challenges) and **Roleplay** (Book of Grudges, War Hall, Titles, Backstory), with Settings at the bottom.

Every list can be sorted: click a column title to sort by it, and click again to reverse. Any pick-a-dwarf list with more than 15 names (inviting to a clan, giving a trial, awarding a title and so on) opens with a search box: type part of a name, then click it or press Enter for the first match.

**Roster.** Every guildmate with rank, level, clan, title, race check and when they were last seen. Tick "Rule problems" to list only non-dwarves, and members flagged "(shamed)" for inviting a non-dwarf. "Scan races" looks up members who don't have the addon. **Export** lists everyone in the guild with name, class and level, as a spreadsheet (CSV) or a list grouped by class for Discord. Click a name for the full record: clan, titles, alts, who invited them, attendance, trials and backstory. Officers can edit the record and press **Manage**, which gives the `/gpromote`, `/gdemote` or `/gremove` command to copy and paste into chat.

**Clans.** Veterans and above can found a clan, and the founder is always its Clan Leader. Members join in two ways: the Clan Leader invites them, or they press **Ask to join** on the clan's page. Clan Leaders and officers press **Applications** to see who has asked, then click an applicant to accept or deny them. Only Longbeards and the guild master can delete a clan.

**Promotions.** Press **Give a trial**, pick the member and the rank it earns, and write up to 10 tasks. Leave the tasks blank to use suggested ones for that rank. Members can press **Request promotion**, but a trial can be given without a request. Every character's trial is visible to the whole guild. The member on the trial can tick their own tasks as they finish them and press Save progress. The officer who can give that trial sees which tasks the member marked, can untick any they don't accept, and is the only one who can complete the trial and promote. When every task is done, **Trial complete** gives the `/gpromote Name` command to copy and paste into chat; run it once per rank until they reach the trial's rank. Once all tasks are done and the member holds the trial's rank, the trial clears itself from the list for everyone.

**Events.** Officers schedule raids, gatherings and ceremonies. Everyone marks Going, Maybe or Can't go. Officers press **Take attendance** to record who showed up.

**Looking for Dwarf.** A group board for the guild. Type what the group is for ("Gnomeregan"), how many dwarves you need, and an optional note, then press **Post**. Every guildmate with the addon who is online gets a popup and signs up as Tank, Healer or Damage with one click. Nothing is posted in chat. The leader gets a popup for each sign-up with an **Invite** button, and the post's page has **Invite all**. You can sign up or drop out from the tab too. Each leader has one post at a time; posts close after two hours, when the leader goes offline, or when the leader presses **Close my post**. Officers can take down any post. Members can turn the popups off in Settings.

**Professions.** The hold's profession directory. Each member's professions and skill levels are recorded automatically when they log in. Their recipes are recorded the first time they open each profession window, and again whenever they learn more. Search a recipe ("bronze axe") to see every dwarf who can make it, online crafters first. Click a recipe to ask that dwarf to craft it: they get a private popup with your note, and nothing goes to chat. With the search empty, the tab shows one row per profession, with how many dwarves have it, how many are online and who is most skilled. Click a profession to see its dwarves, best first, then click a dwarf to see everything they can make. **Back** steps out a level, and **Online only** hides anyone offline.

**Challenges.** Press **Take on a challenge** and pick a ready-made one or write your own. You can start at any level; the level you started at is recorded and shown. The tab lists your own challenges. Your own challenges run on your honor. Every challenge completes itself when you reach max level; no one marks one completed by hand, and officers don't have to manage them. The ready-made ones are enforced by the addon:
- **Slayer:** no chest or shoulder armor, no shirt or tabard, and you stay flagged for PvP. Chest or shoulder armor, a shirt or a tabard you put on goes straight back into your bags. Blizzard only lets players switch PvP on themselves, so whenever you're not flagged (including right after you start, or if you turn it off) you get a warning to type /pvp, and if you're still not flagged a minute later, the challenge fails. `/hold pvp` shows whether you count as flagged.
- **Self-Made:** no auction house, trading or mail. They close as soon as they open.
- **One Life:** die once and the challenge is over.
- **Dwarf Found:** trade and group only with dwarves. Trades with anyone else are cancelled, invites from guildmates known not to be dwarves are turned down, and if a non-dwarf joins your group you get 15 seconds to remove them before you leave the group.

**Audit.** Experience only goes up by playing, so the addon remembers each character's level and experience: on your computer when you log out, and in the synced challenge record every few minutes and at each level. If you log in with more experience than the addon last saw, you played with Ironforged turned off, and a note is added to each challenge you have under way, for example "Played without Ironforged: level 20 to 22". The note shows when the challenge is opened. Nothing is announced. On a second computer, only levels gained without the addon count.

If forbidden armor can't come off (your bags are full), you get a warning and one minute to remove it before the challenge fails. Everyone's challenges under way or completed show in the roster's Challenge column and on their tooltip, for example "Challenge: Slayer (from level 12)", and in full on their roster record. Guildmates with the addon are told when a challenge starts, fails or is completed.

**Book of Grudges.** Anyone can write a grudge against someone outside the guild: who, their side (Horde or Alliance), where, and what they did. "Grudge my target" fills in your target's first and last name, their side, and the zone you're in. Guildmates can't be grudged. Everyone can read the book, with unavenged grudges listed first. Writing a grudge against someone already in the book adds your wrong under their grudge, and **Add a wrong** in a grudge's details does the same. Added wrongs carry the writer's name and date, and show in the exports.
- **Grudge reading (Thane only).** `/hold reading`, or **Grudge reading** in the Export window, opens a small reader. Click **Import** and paste a prepared reading (lines starting with /y are yelled, /s said, /e emoted; lines starting with # are headings). Each click of the big button sends the next line; **Back**, **Skip** and **Restart** move around. The reading is kept on your computer only and is never shared.
- A **Horde** grudge is avenged automatically when a guildmate with the addon gets an honorable kill on that foe. Only an honorable kill counts; seeing them dead doesn't. The whole guild is told who avenged it.
- An **Alliance** grudge is avenged by an officer with **Mark avenged**, choosing who gets the credit. Officers can also mark a Horde grudge by hand, or reopen one.
- The first time a grudged foe shows up on your nameplates, target or mouseover, you get a raid-warning alert and a sound, and the guild is told who spotted them and where. Each grudge alerts only once. A popup also offers to **Threaten** them: press the button and you threaten the foe with the wrath of doom (the game's /doom emote, aimed at them). If you're in combat, the popup waits until the fight is over. Their tooltip always shows a red "GRUDGE" line with what they did. You can turn alerts or the Threaten popup off in Settings.
- Avenged grudges are stamped **AVENGED** in the book, with who avenged them and when.
- Only officers can strike a grudge out.

**Greeting dwarves.** When you target another dwarf, a small bar under their portrait offers **Hail**, **Salute** and **Cheer**; press one to do that emote at them. It waits until you're out of combat, and you can turn it off in Settings.

**War Hall.** A leaderboard of every dwarf's Horde slain (their lifetime honorable kills), elves slain, and grudges avenged, ranked by Horde slain. Elves slain counts honorable kills on Horde elves: solo, every elf kill counts; in a party, only if the elf was your target when they died; in a raid, elf kills don't count. The same elf counts at most once an hour. Hover any column title in the War Hall (Horde slain, Elves slain, Avenged) to see how it's counted. Click a column title to sort by another. The most elves slain is highlighted in green. The tally also shows on each member's roster record. Clicking a dwarf here shows their record without the management buttons.

**Titles.** Every title in the hold. The automatic titles come first, with who holds each one now and their count; then every title an officer has awarded, with who awarded it, why and when. Officers press **Award a title** to give one, and click an awarded title to strip it.

**Backstory.** Your character's backstory and your standing in the hold.

**Settings.** Officers set the hold name. Each member chooses their notices, popups, tooltips and whether to show the minimap button.

## Rank powers

These are fixed and read from your in-game guild ranks:
- Officers are the Longbeards and the guild master. They manage events, member records, the hold name, can remove members, and get the non-dwarf popup.
- Nobles and above give promotion trials for ranks below Noble.
- Longbeards and the guild master give any trial, including Noble, Lord and Overlord.
- Veteran and above can found a clan.
- Only officers can delete clans and strike grudges.

The game itself still decides who may promote and remove members, based on each rank's permissions in Guild Control.

## Keeping the hold dwarven

- **Race.** Each member's addon reports their race. "Scan races" and grouping, targeting or mousing over someone fill in the rest.
- **Invites.** Every guild invite is logged by the inviter's addon, including the invitee's race when it's known.
  - If someone invites a non-dwarf, everyone with the addon sees who invited whom in chat.
  - The inviter is marked "(shamed)" on the roster, and the non-dwarf's row shows "(invited by ...)".
  - Officers get a popup.
- **New members.** When a non-dwarf joins or is found in the guild, everyone gets the same alert and popup, including who invited them if it was logged.
- **Gear.** The dwarf-crafted, enchanted gear rule is kept on the honor system. The addon doesn't check it.

## How kills are counted

Forever locks the combat log, so the addon counts kills from the game's "X dies, honorable kill" message. Elves are counted when the addon knows the victim's race, which it learns from their nameplate, your target or a mouseover, usually before the fight. Kills that don't give honor, like duels or the same player killed too often, aren't counted.

## Installing (for each guildmate)

1. If you had the earlier test version, delete its `Stonehold` folder from AddOns.
2. Unzip `Ironforged.zip` and move the `Ironforged` folder into your WoW: Forever `Interface\AddOns` folder. Check the result: you should have `...\Interface\AddOns\Ironforged\Ironforged.toc`.
3. Restart the game and make sure Ironforged is ticked in the AddOns list at character select.

If the game shows it as "out of date", type `/dump select(4, GetBuildInfo())` and change the number on the first line of `Ironforged.toc` to match.

Everyone needs the same version for records to sync. An older copy tells its owner to update.

## Commands

- `/hold` (or `/if`, `/ironforged`) opens the hold.
- `/hold dwarvish` shows how to speak Dwarvish.
- `/hold cheers` (officers) calls the hold to raise a mug.
- `/hold neck` (raid leaders, assistants and officers) checks that everyone in the raid has the Drakefire Amulet for Onyxia. Raiders' addons look in their bags and neck slot and answer privately; the leader gets a window showing who has it, who left it in the bank, who's missing it and who didn't answer, with a button to post the list to raid chat.
- `/hold sync` asks guildmates for the latest records.
- `/hold status` shows who the addon thinks you are and your rank.

## Notes

- Blizzard blocks any promotion or removal an addon starts, including commands an addon types into your chat box. The addon gives you the command to copy; you paste it and press Enter, or use the guild window yourself.
- Names follow Forever's first-and-last-name system. Grudges, alerts and kill tracking match on the full name. A grudge written with only a first name matches anyone with that first name, so add the surname when you know it.
- A non-dwarf's race can only be known once someone with the addon has seen them, or they've installed it.
- Trial accounts can't send addon messages in Forever, so their edits don't reach others.

## For developers

The addon's code lives in a git repository.
- `tests/` holds a mock WoW client and the test suite. Run it with Lua 5.1: `cd tests && lua5.1 tests.lua ..`
- On GitHub, every push and pull request runs the tests automatically (`.github/workflows/tests.yml`).
- When the version in `Ironforged.toc` changes on `main`, GitHub tags it `v<version>` (`.github/workflows/release.yml`). Each `v*` tag, including one pushed by hand with `git tag`, is packaged by `.github/workflows/package.yml`: it builds `Ironforged.zip`, publishes it as a GitHub release, and uploads it to CurseForge (project 1749567). The CurseForge upload needs the repository secret `CF_API_TOKEN`.
