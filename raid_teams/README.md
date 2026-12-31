# Cool Guild Tools — 0.9.143

One addon includes the guild search field, shared role/spec ledger, four raid
rosters and the Professions tab. The former Guild Lookup runtime is included in
the same manifest and private namespace. It no longer needs a separate addon.

**Open `/cgt bar` outside an instance to preview cooldown progress.**
Choose **Bars** to see each spell's class color and adjust the length,
height, timer size, fill opacity and direction. Saved List layouts switch
to Bars and keep their rows per column.

Use the three location checkboxes to control live visibility. All start
enabled. Battlegrounds includes arenas and Dungeons includes scenarios.
Use **A-Z** or drag one spell onto another to swap positions. **Original**
restores the default order. Click the style buttons to cycle through fonts,
text colors, textures, borders and backgrounds. Settings apply per character.

**Plan Soulstones before the raid.** The gem beside Engineering counts
all warlocks on the selected team. In Raid Rosters, select the team and
click a warlock. Officers and the guild master can click the Soulstone
gem below the specs, then click a highlighted player to save the pairing.
Right-click a roster row or press Cancel to leave the assignment unchanged.
Use Clear target to remove the pairing.
Moving a player between groups preserves the plan. Removing either player
clears the pairing. Hover over the warlock to see the target. A Soulstone
icon marks each planned recipient. Hover over their row to see the caster.

Both clients need 0.9.97 for saved plans. The assigned guild warlock gets
a local message when the plan loads or changes. Missed updates can sync
when an officer with the plan is online. When both players are grouped,
the bar uses the saved pairing. A five-second popup shows the warlock their
target on assignment, when the target joins and when the cooldown returns.
Enabled ready checks also trigger it if the warlock has a usable stone.
CGT skips reminders when it can see a Soulstone buff on the target.
At the start of a Blizzard pull countdown, a warlock with a ready stone
gets a private reminder unless their target is covered or CGT can see
their own Soulstone on another group member. With partial buff information
CGT asks the warlock to check. Cancelling the countdown clears the reminder.
The violet bar along the top drains over five seconds. The Group Finder
applicant chime plays when the popup opens and again halfway through.
Preview the popup locally with `/cgt stone` on any class.
An expired timer without a confirmed stone
prompts a bag check. Conflicting team targets require a live assignment.

**Override Soulstone or assign Rebirth live.** As group leader or raid assistant, unlock
the bar, target a group member and Shift-click the caster's live cooldown.
Repeat with the same target to clear it. Hover for the full target.
With player names enabled in Bars, a violet gem marks the Soulstone
recipient next to the timer. Short names leave more space for the warlock.
The caster gets a local notice. These are instructions only. Assignments
use live addon messages and require 0.9.95 on receiving clients. Reassign
after a reload, a missed message or a late arrival.

**Install 0.9.87 or later on both clients for Forever cooldown reports.** CGT matches
the full character name when receiving reports and sending addon whispers.
Run `/cgt cd debug` on both players to diagnose a missing cooldown.
After a fight, `/cgt cd status` shows combat scans, chat restrictions,
messages sent and received, visible uses and hidden cast events.
**Flag starts** counts estimates started from the caster's readable
cooldown activity flags when the timer itself was hidden. CGT reads those
flags during the cooldown event. Shamans can also detect Mana Tide through
a readable totem slot. **Last local combat estimate** identifies the last
spell detected on your client, the signal used and whether chat was locked.
During chat lockdown other players may see your previous status until CGT
can send an updated timer. CGT never uses incoming whispers as timer data.
Both players should update for this fallback. If neither a cast nor a
message reaches you, Alt-click a teammate's unlocked icon or bar to start
a local estimate. A fresh owner measurement corrects it automatically.

**Request a spell** by clicking another player's unlocked bar or icon.
CGT whispers only the caster, for example “JUMP SCARED has requested INNERVATE”.
Requests are limited to one every two seconds. Dragging, previewing and
using assignment or timer shortcuts never sends a request.

**Cast announcements** are configured per character in `/cgt bar` and work
with the bar hidden. The caster needs CGT. Recipients can read the messages
without installing it. CGT displays two spell icons on either side of the
message. Use `/cgt cd test` to preview examples locally without sending chat.

- **Whispers** privately tells the recipient of Soulstone, Innervate or Power Infusion.
  Creating a Soulstone stays silent.
- **Group chat** announces Mana Tide Totem and Fear Ward to the raid,
  party or instance group. In regular raids, Mana Tide also sends one
  party message to the shaman's subgroup. In raids, **Group chat** also
  announces Grounding Totem and Last Stand once to the raid. Grounding Totem
  has no cooldown bar entry. **Add BoP** includes Blessing of Protection.
- **/say** announces Rebirth and Divine Intervention in PvE instances.
  These spells also whisper their target when enabled. Group chat can
  carry the announcement if /say is unavailable.
- CGT skips automatic calls during chat lockdown and in battlegrounds or
  arenas. It skips target whispers when the recipient cannot be verified.

**Click Role, Prof. or Team in the guild roster to sort the list or your current search results.**
Click again to reverse the order. Role groups tanks, healers and DPS. Prof. sorts
by the profession names in icon order. Team sorts by initial, then team name.
Empty entries stay at the bottom. Right-click a custom header to clear the sort,
or click a Blizzard header to switch columns. Closing the roster resets the sort.

**Use `/cgt` to open Raid Tools and `/cgt help` for the command list.**
The existing shortcuts also accept a space after `/cgt`. Commands ignore
capitalization and extra spaces. Messages about permissions and restrictions
appear only in your own chat.

| Command | Shortcut | Action |
|---|---|---|
| `/cgt` | | Open Raid Tools |
| `/cgt rl` | `/cgtrl` | Toggle Raid Tools |
| `/cgt party` | `/cgtparty` | Open the consumables usage grid |
| `/cgt ready` | `/cgtready` | Preview the ready check locally |
| `/cgt cd` | `/cgtcd` | Open cooldown settings and the bar. Add `status` for diagnostics or `sync` to request reports as leader or assistant |
| `/cgt cd test` | `/cgtcd test` | Preview spell alerts locally without sending messages |
| `/cgt cd debug` | `/cgtcd debug` | Enable local cooldown diagnostics. Add `off` to stop |
| `/cgt bar` | `/cgtbar` | Configure the bar. Add `show` or `hide` to change visibility |
| `/cgt assist` | `/cgtassist` | Check saved assists. Raid leaders can add `apply` and an optional team number from 1 to 4 |
| `/cgt setup` | `/cgtsetup` | Edit character setup |
| `/cgt prof` | `/cgtprof` | Detect your professions |
| `/cgt recipes` | `/cgtrecipes` | Retry the recipe scan |
| `/cgt craftcd` | `/cgtcraftcd` | Check crafting cooldowns |
| `/cgt sync` | `/cgtsync` | Request guild data |
| `/cgt lookup` | `/guildlookup` | Show guild roster diagnostics |

**0.9.84 opens the floating bar and settings in one click.** Choose
**Raid Tools → Cooldowns** or type `/cgtcd`. The shortcut for checking
crafting cooldowns is now `/cgtcraftcd`.

**0.9.83 refreshes player cooldowns just before a pull.** CGT reports at
the start of a Blizzard countdown, including DBM's `/pull`. For countdowns
of at least five seconds it checks again about two seconds before the pull.
Cancelling the countdown or starting the encounter stops the pending check.

**0.9.82 refreshes cooldowns on resurrection, reconnect and boss pulls.**
The tracker also checks for instance changes without a loading screen.
Overlapping events share a single report.

**0.9.81 checks player cooldowns on group and dungeon entry.** Install
this version on both clients. Neither player needs to open the tracker
or cast a spell. Use `/cgtcd status` to check which peers have reported.

**0.9.80 adds private retries for player cooldowns.** Update both clients.
Paladins share their Guardian's Favor adjustment when readable. Hover a
cooldown to see its source or use `/cgtcd status` in a party.

**0.9.79 shows the floating cooldown tracker only in instanced content.**
Use `/cgtbar` anywhere to preview your layout.

**0.9.78 removes the black strip from cooldown icons.** Horizontal and
vertical layouts now use large outlined numbers over the spell artwork.

**0.9.77 keeps saved roster badges visible during chat restrictions** when
WoW still exposes enough information to identify the row. Existing raid
timers continue as estimates if connection status becomes unreadable.

**0.9.76 groups ready-check reports by consumable.** Each affected
category gets its own message with the names of the players who need it.

**0.9.75 adds stacked cooldown progress bars.** Open `/cgtbar` and choose
**Bars** to adjust the length and choose a fill or drain animation.

**0.9.74 adds horizontal, vertical and list layouts for raid cooldowns.**
Use `/cgtbar` to adjust scale, spacing and wrapping with a live preview.
Dragging keeps the same point under your cursor during roster refreshes.

**0.9.73 adds a floating raid cooldown bar.** Use `/cgtbar` to choose from
20 abilities and configure one icon per player and ability. The bar works
in parties and raids with Raid Command closed.

**0.9.95 shows each player's ready response for 20 seconds.** Preview the local check with
`/cgtready` outside combat. The preview sends no messages. Use
`/cgtcd status` for a local summary of cooldown reporting.

**0.9.70 preserves Raid Usage and Party Usage across `/reload`.** Update
everyone to preserve each player's counters. Reopen the grid with
`/cgtparty`. Events during the loading screen may be missed.

Open **Session history** to review previous raids or parties by date and
location. Select an attempt with the usual pull menu. **Back to live**
returns to the running log without stopping it. Starting a new log archives
the previous one if it has uses or pulls. Each character keeps ten previous
sessions plus the latest log, with the oldest archived session removed first.

**0.9.69 tracks weapon coatings in Raid Usage.** Update each party or raid
member so their client can report applications on both hands even when
the cast is missing. CGT compares temporary enchant IDs and remaining
time, and checks item charges when a refresh is ambiguous. Pre-existing
coatings establish the starting state. A use can go unrecorded if the
client hides both the cast and the weapon data.

**0.9.68 scans recipes automatically.** Each character checks the guild
recipe directory in small batches at login or reload, when a profession
opens or updates, and after learning a recipe. CGT shares new matches with
the guild. It keeps earlier reports when a scan is incomplete and waits
while you are in combat or editing your recipe list.

If a profession is high enough for a listed craft but nothing is detected,
CGT offers to open it once per character and profession. Choose **Later**
to dismiss the prompt. Open your profession at any time or run
`/cgtrecipes` to retry and see the detected count.

Use **Professions > Recipes > My recipes** to correct partial results.
Check or uncheck recipes, then click **Save & share**. Automatic scans
respect saved exclusions. Recheck a recipe and save to share it again.

**0.9.67 adds shared team colors.** Officers and the guild master can
select a team under **Raid Rosters**, click **Edit team**, choose a color
and save. The 16 swatches preview the team name before saving. The first
four colors are the defaults for teams without a saved color. The team
title, tab and each letter in the guild roster and search results match.
Upgrade officers before renaming a team. Older clients omit the color
when saving a name, which restores the default for that team.

**0.9.66 shows raid team initials** in the guild roster and search results.
Use `healer no team` to find healers without a raid assignment.

**0.9.65 adds party and raid cooldowns.** Open **Raid Tools → Cooldowns**
or use `/cgtcd` to see timers from other CGT players.

**0.9.64 updates crafting costs** for the December hotfixes. Search
**All recipes** for **Major Healing Potion** to see its First Aid materials.
Existing reports and favorites keep their original keys.

**0.9.63 opens the dressing room with Ctrl-click.** Ctrl-click the recipe
name or icon to try on crafted gear. For items without an appearance,
enchants and cooldown cards, Ctrl-click opens the details window.
This also works in **My recipes** without changing your selections.

**0.9.61 adds material icons.** Hover over a recipe to see each required
item's icon, quantity and name on one line per ingredient.

**0.9.59 keeps materials visible** when WoW redraws a recipe tooltip
during fast scrolling.

**0.9.58 fixes duplicate material lists** when item data arrives while
you hover over a recipe or scroll through the directory.

**0.9.57 adds favorites and materials to all 425 recipes.** Star a recipe
to pin it above other matches on this character. Hover a row to see the
materials per craft and the skill required. Scroll to compare tooltips
without moving the mouse. Click a crafter's name to open an editable whisper
with the item or enchant link, or its name if the link is unavailable.
Press Enter to send it.

**Relevance** puts online crafters first, then sorts by rarity and skill.
**Most crafters** counts matching guild reports. **Item level** loads
matching items in small batches. Direct enchants have no item level, so
use **Skill required** to order them by profession rank.

**0.9.56 adds item rarity colors.** Recipe names, icon borders and cooldown
titles reflect the crafted item's quality. Crafter names retain their class
colors. Direct enchants keep gold labels.

**0.9.55 expands the guild directory to 411 recipes.** Open Professions
and click an icon below the cooldown cards. The menu beside search filters
for **New in Forever**, **Raid gear** or **Flasks & elixirs**. Raid gear
includes crafts that use Malleable Essence of Nature. Click the same
profession again to deselect it or use **Reset** to clear all filters.
Hover a row for the crafted item's tooltip or a direct enchant's spell.
**Online only** limits results to online crafters. Click a name
to whisper or **+** to show more names. **No reports** means CGT has not
received a matching list yet. The **Members** tab opens profession profiles.

The catalogue uses [Forever profession data](https://wowforever.ninja/professions/).
Material counts were checked against [build 1.60.1.71427 profession tables](https://endgametools.com/en/wow-forever/professions)
and the local client hotfix cache. The addon bundles costs with each release.
Future hotfixes may change them.
Update guild members to 0.9.57 for expanded reports. Older recipe reports
still load. Large selections use one versioned bitmap in a guild message.
The addon automatically resends saved reports.

**0.9.53 adds Goblin Sapper Charge and a guild recipe directory.**
Open **Professions > Recipes > My recipes** and press **Scan**. The scan
adds known spell matches to your draft. Check missing recipes manually
and uncheck any you no longer know. **Save & share** replaces your list
for guild members running this version. Save an empty list to clear it.

The first 29 recipes cover Alchemy, Blacksmithing, Enchanting, Leatherworking
and Tailoring. Search by recipe, profession or player and click a match
to whisper. Reports come directly from each crafter. Offline results use
previously received reports and can be stale. New installations need
to see a crafter online to receive their list.

**0.9.52 adds Party usage.** Open `/cgtparty` and choose **Start log**.
Update everyone for private replies in instance groups. Converting your
party to a raid preserves the running log.

**0.9.51 reorganizes Raid usage.** Food now follows the flasks. Grouped
flasks and weapon coatings keep individual item counts on hover. Update
all raiders to 0.9.51 for Juju Flurry, Rumsey Rum Black Label and Lesser
Stoneshield reports.

**0.9.50 adds native item tooltips and individual consumable counts.**
Raid usage keeps the core items on one page and adds less common items
as they are observed. Its size, scale and position are saved separately.

**0.9.49 simplifies Raid usage.** All ten consumable categories fit across
one page, including Dark Rune and a single cheese icon for food. Escape
closes Raid Tools while recording continues.

**0.9.48 adds an icon grid and boss attempts.** Raid usage shows player and
item totals for the whole raid or a single attempt. Update each raider to
0.9.48 for private per-pull reports.

**0.9.47 adds Raid usage.** Start a session in Raid tools to track observed
consumables by player. Checks refresh immediately, and your ready checks
also post a named consumables report.

**0.9.46 adds named consumable reports.** Consumables announces the results
in raid or party chat. Private check shows the same results locally. Updated
clients can supply missing buff details.

**0.9.45 recognizes hybrid elixirs and corrects direct Armory links.**
Tank and damage paladins can use physical, Arcane or Holy Power elixirs.
Enhancement shamans can use physical, Arcane or Nature Power elixirs.
Hover to see each matching timer. The earliest expiry drives the warning.

**0.9.44 expands Raid tools → Consumables.** Inspect five checks per player,
hover for details and share one optional line of anonymous totals. Weapon
coating replies require 0.9.44 or later on the responding character.

**0.9.43 hardens saved-assistant promotion.** Brief raid-data gaps receive
bounded retries, GUIDs help match realmless guild names, and authority changes
wake the watch. Tooltips show why assignment is waiting or stopped. `/cgtassist`
prints status; the actual raid leader can run `/cgtassist apply` to retry, or
`/cgtassist apply 2` for a specific saved team.

**0.9.42 adds presence indicators to Professions.** Both the directory and
cooldown lists show green Online text and a green dot beside online players'
names; offline text and dots are grey. Update timestamps keep their normal colour.

**0.9.41 fixes character setup startup and expands attendance management.**
`/cgtsetup` now registers without the unsupported guild event. Attendance header
buttons sit above the drag region. Delete a selected raid with confirmation;
Raid actions can copy its lineup, move its date, mark everyone present or clear
checks. Updated sync generations keep stale caches from restoring deleted raids.
Attendance-sync users should all update to 0.9.41+.

**0.9.40 renames Leader tools to Raid tools and matches Attendance to its blue
button style.** Use `/cgtsetup` to preview or edit character setup even after
completing it. Choose Later or close the popup to preview without saving changes.

**0.9.39 redesigns team attendance.** A wider ledger shows raid dates side by
side with player rates, class icons, search, filters and sorting. Select a date
heading to see totals or mark current raid members. New raid uses a focused
creation form; accidental checkbox edits have Undo. Move, resize and scale the
window, with layout saved locally. Existing attendance and sync remain compatible.

**0.9.38 removes the extra spec controls from Guild Statistics.** Click a class
bar to show its main specs; the chart heading names that class. With no class
selected, it shows the largest guild class. Off-spec assignments remain in
Raid Rosters.

**0.9.37 softens the statistics baselines.** Muted gold, 25% opacity and half the
previous height give all four charts a subtle hairline.

**0.9.36 adds a thin golden x-axis line to all four statistics charts.** Each
line stays aligned with the bottoms of the bars as the panel resizes.

**0.9.35 counts only profession skills at 275+ in Guild Statistics.** Each
primary or secondary profession qualifies separately, still requiring a level 60
character. Percentages use members with at least one reported skill at 275+.
Unknown or lower skills are excluded; the Professions directory is unchanged.

**0.9.34 limits Guild Statistics to level 60 characters.** All four charts,
percentages and class drill-downs use level 60 guild members, including offline
members. Existing roster events update levels without new polling or saved data.

**0.9.33 adds team attendance.** Choose **Attendance** at the bottom of Raid
Rosters, enter a date (YYYY-MM-DD), and click **New raid** to snapshot the team's
players. Checkboxes save present/absent immediately; **Mark raid** checks connected
players in your current raid without clearing those who attended earlier. Guests
are included, and checked players do not need the addon. Everyone can view;
officers and the guild master can record attendance. Use the date selector to
revisit the latest twelve raids per team. Subsequent roster changes and
**Clear roster** preserve these snapshots. Edits sync between 0.9.33+ clients;
missed history catches up from an online officer when opened. Initial catch-up
can take longer for a full history. Storage is bounded, controls are reused and
closing the popup clears its temporary state; no idle polling is added.

**0.9.32 adds one-time character setup.** Five seconds after login, a centred
popup offers role, main-spec and profession icons. Save and finish records
completion per character and shares personal choices. Later postpones it until
the next login; `/cgtsetup` lets a completed character reopen it at any time.

**0.9.31 removes the background tracks behind statistics bars.** Actual data
bars, counts, tooltips and class-selection highlighting remain.

**0.9.30 removes the redundant statistics heading and filter toolbar.** Charts
use the freed space. Click class bars to drill down, switch classes or clear the
selection; the spec chart keeps its own class selector and MS/OS switch.

**0.9.29 keeps class context during drill-down.** Class bars retain their real
counts and heights; the selected class is highlighted while other classes are
muted. Roles, specs and professions still drill into the selection. Click a muted
class to switch, or click the selected class again to clear it.

**0.9.28 simplifies Guild Statistics.** Online/reporting counters and unknown
categories are removed, leaving larger charts for classes, roles, three specs
and professions. Percentages use known data, with their basis in hover tooltips.
Class/online filters and MS/OS selection remain available.

**0.9.27 puts Guild Statistics on one page.** Four vertical bar charts show
classes, roles, specs and professions together, without scrolling. Icons and
counts label the bars; hover for full names and percentages. A local class
selector keeps MS/OS to three specs plus Unknown, while the summary counters
retain the overall filtered guild coverage.

**0.9.26 adds Guild Statistics.** Open the blue chart tab below Professions for
class, role, main/off-spec and profession breakdowns. Summary cards show guild
characters, online players and data coverage. Filter by class or online status,
click class bars to cross-filter, and scroll through all charts. Class counts
include non-addon members; shared data and unknowns are labelled separately.

**0.9.25 simplifies player details and adds off-spec icons.** Main spec and
off-spec each have three class-specific icons; click the selected icon again to
clear it. The redundant Use player spec, Move and Remove buttons are gone.
Right-click a grouped player for Remove from team, or double-click as before.
Assist is now a blue command button below the crown, with the native silver
outline assistant badge retained on group rows. Tooltips use concise titles.
Off-specs are shared between updated clients independently of main specs.

**0.9.24 adds shared team assistants and automatic raid assist.** Officers and
the guild master can toggle the silver assistant icon opposite the crown in a
selected player's details. Multiple assistants and guests are supported. The
actual raid leader's addon applies assist for the team they view or invite,
including later joins, and waits through combat. Clearing the saved designation
keeps existing live raid permissions. Both clients need 0.9.24+.

**0.9.23 adds one raid-leader crown per saved team.** Select an assigned player
and click the empty crown beside their name. Officers and the guild master can
assign or clear it; choosing another player moves the crown. A gold marker also
appears on the leader's roster row, follows group moves and clears on removal.
The saved designation syncs between 0.9.23+ clients and does not change the live
raid's leader or permissions.

**0.9.22 adds inline check overviews and a pull-timer toggle.** Consumable
results show local green checks, red crosses, expiry and unknown totals
below the action buttons. **Hide summary** clears them without a popup. Pull 10
stays pressed and gold while active; click **Cancel pull** to stop the countdown.

**0.9.21 redesigns the remote as Raid command**, with action tiles, readiness
totals, Checks/Loot tabs, resizing, scale controls and saved layout. Local loot
history records the latest 500 rare+ group items, keeps unassigned drops separate
from confirmed recipients, and remains available across reloads. It includes
search, item tooltips and confirmed clearing. Game receipts do not assert later
trades or loot-council decisions; loot history is local in this first version.

**0.9.20 adds raid schedules and a floating Raid leader remote.** A clock in
Raid Rosters replaces the Sync button. Each team's raid days and CET start
time appear below its tab name; officers can edit them. **Leader tools** or
`/cgtrl` opens a movable panel with ready check, a shared 10-second pull countdown,
and flask and food checks for the current raid or party. Reports
distinguish missing data from Unknown and call out flasks with less than five
minutes remaining. Automatic roster synchronization continues; `/cgtsync`
requests a manual reconciliation when needed.

**0.9.19 adds shared crafting cooldowns to Professions.** Three summary cards
show Arcanite, Mooncloth and Cured Rugged Hide (Salt Shaker). Click a card or
**Cooldowns** to see crafters, time remaining, report age and online status.
Use **Ready only**, search, or click a crafter to whisper them. Your own report
updates on login/reload, after relevant crafts and hourly; **Refresh my CDs**
or `/cgtcraftcd` requests an explicit read. Offline or stale reports are estimates,
and unreadable data stays Unknown. This does not change profession detection's
login/reload-only schedule.

**0.9.17 limits automatic profession detection to login or `/reload`.** Skill
changes, zoning, tab opens, profile clearing and ordinary combat/restriction
events do not start another scan. Startup still waits for guild data and may
finish a deferred read after combat. **Detect mine** and `/cgtprof` remain
available for an explicit refresh during the session.

**0.9.16 fixes profession detection when indexed APIs are unavailable.** Known
skill IDs are read directly, independently of profession slot indexes or skill
list visibility. Unavailable individual skills retain their cached values while
readable skills update. Clearing your own primary slots to None schedules a fresh
read; opening the Professions tab also retries. **Detect mine** (or `/cgtprof`)
runs a confirmed scan and reports the actual detected skills or a failure reason.
It refreshes an open own editor without changing another player's draft.

**0.9.15 detects your own professions automatically** on login and after skill
changes, including skill levels, Cooking, First Aid and Fishing. Two matching
reads confirm changes before updating the existing shared profile. Unchanged
data sends no new update; empty or unavailable readings preserve saved data.
Detection uses profession IDs across client languages, opens no skill windows
and has no idle polling. Other members report their own skills through the addon;
manual editing remains available for yourself and, for officers, other members.

**0.9.14 gives professions a uniform display order**, regardless of entered slot.
Crafting professions come before Herbalism, Mining and Skinning; two crafting or
two gathering professions sort alphabetically. Known professions precede empty
slots. The directory, guild roster/search icons, selected raid-player circles,
tooltips and editor all use this order, with skills attached to the correct
profession. Opening/rendering profiles does not rewrite saved records or send
new sync messages; the existing nine-number records and protocol are unchanged.

**0.9.13 moves status dots to the far left**, before the class/spec icon, in both
assigned rows and drag previews. Player-name alignment is retained.

**0.9.12 adds Whisper and player status to Raid Rosters.** Right-click an assigned
player and choose Whisper to open Blizzard's normal whisper composer. All ranks
can use it, including for guests; the action does not send a message or edit the
team. It also appears in the shared role/player menus.

Small dots beside assigned names and in drag previews show green (online), grey
(offline), or amber (unknown), with status text in the row tooltip. Known guild
status uses the existing guild roster. When a character is in the current party
or raid, readable live connection data takes priority. Guests outside that group
remain unknown; presence is not guessed or requested through addon messages.
Connection/group/name/restriction events update the dots while this tab is open,
without resetting the query or rebuilding candidate lists. Closing drops the
temporary unit map and event subscriptions. No presence data is saved or polled.

**0.9.11 fixes Holy Priest's specialization icon** to use Guardian Spirit artwork
instead of sharing Holy Paladin's icon. The shared mapping updates raid slots,
guild roster/search rows, candidates and drag previews without changing saved specs.

**0.9.10 raises the selected player's name by four pixels** to give the detail
icons more breathing room in every supported layout.

**0.9.9 centers the selected player's name above the three detail circles**,
using larger outlined text for a heavier appearance while retaining class colors.

**0.9.8 colors the addon-list title neon blue** (#00CCFF).

**0.9.7 names the addon Cool Guild Tools**, after guild cool. The addon title,
search tooltip, status output and release ZIP use the new name. The internal
folder and SavedVariables name stay the same, preserving existing guild data.

**0.9.6 moves the engineer count after DPS in the same team totals line**, using
the Engineering profession icon. Hover the totals for the count's data coverage.

**0.9.5 gives the Armory icon a blue circular border**, with a brighter hover
highlight, so it stands out beside the two profession icons.

**0.9.4 puts player details in the selected assignment's right-hand panel.**
Three evenly spaced circular controls show both primary professions and the
anvil Armory button. Group rows, drag previews and search results no longer have
an Armory button beside every name. Shared profession icons update immediately;
unshared professions show a small +. Officers and the player themselves can
click a profession circle to open that exact player's existing profession editor.
Guest professions remain unknown unless they join the guild's shared ledger.
The form adapts to smaller windows without covering the class/role/spec controls.

The **Engineering icon and count** in the team totals counts unique assigned players whose shared
primary professions include Engineering, including offline players and skill 0.
Its tooltip reports incomplete/unshared profession profiles, so unknown guests
are not assumed to be non-engineers. Other teams and duplicate assignments do
not inflate the total. These details reuse the existing profession ledger and
refresh events; no extra synchronization, saved tables or polling are added.

The Armory button opens one reusable copy window with the official
Forever profile URL selected for Ctrl+C. Europe/Americas is detected where the
client reports it; otherwise choose a region in the window. Search by name is
available as a fallback. Punctuation/UTF-8 names use an encoded official name
search rather than guessing their slug. Guests and ordinary viewers can use it.
The button does not change the selected assignment. Closing drops the player
name, URL, profession textures and edit-box focus. No web
requests, browser launch, extra saved data or addon messages run in the addon.

**0.9.2 marks outside-guild raiders with (ext.)** beside their names in group
slots and while dragging. The marker reserves its own width so long names do
not clip it. Add guest buttons use a custom blue style with hover, pressed and
disabled states, retaining their normal click sound.

**0.9.1 adds guests outside the guild.** Use Add guest... below the guild-member
search. The form prefills the search text; enter the player's name (or Name-Realm)
and choose their class. Saving uses the next available slot and immediately opens
that player's existing role/spec editor. Guests support moving, swapping,
double-click removal and normal roster synchronization. They remain outside the
guild directory and GUID-based guild ledgers. Only officers/GM may add/edit them.

Guest role changes apply to all their existing saved assignments. The form
rejects duplicate names in the same team, malformed names and stale guild/team
contexts; closing drops the unsaved input. Forever display names containing
spaces/apostrophes and UTF-8 letters are supported.

Invite team attempts guests by name because their online status is unknown;
WoW reports availability/errors. Grouped guests and duplicate names are skipped,
and a removed entry is checked again before sending its invitation. Auto groups
matches a joined guest by full name/realm, then uses their actual raid GUID/index.
On Forever, enter the full first name and surname with a space. Auto groups
rechecks late name updates and reports unmatched guests in its status.
Guest-only rosters can wait for arrivals. Same-name players on different realms
are kept distinct. Class/spec/role are manual; guild-only profile
requests and profession editing are not offered for guests.

**0.9.0 adds Auto groups.** Invite team enables it when permitted, or use the
bottom-left Auto groups button for an existing raid. It matches actual raid
subgroups to Groups 1–4 of the selected saved team as members arrive or the plan
changes. Only the controlling officer/GM needs the addon and must also have raid
leader/assistant permission. Other members do not need it for live placement.
Enable it on one controlling client at a time.

Placement uses paced moves/swaps and waits for a fresh server snapshot after
each operation, resolving full-group cycles without repeatedly sending a swap.
Players outside the plan are left in place; a full target group blocked by such
players is reported rather than moving them. Duplicate planned players must be
resolved first. The saved plan is never rewritten by live placement.

Combat/chat restrictions pause grouping. It resumes after restrictions lift,
and stops on permission loss, raid exit, team change, clearing the roster or
closing the tab. Stop grouping disables it explicitly. There is no idle timer
when the live groups match, and no new saved data or addon messages are needed.
The engine and API adapter are simulated in tests; live placement needs a first
in-game check with a raid leader/assistant outside combat.

**0.8.7 adds double-click removal** on assigned raid rows for officers/GM. Single
click still opens the inspector; left double-click removes only that team's
assignment. It rejects changed assignments, active drags and post-drag clicks.
Shared player roles/professions and assignments in other teams remain intact.

Roster metadata now listens for restriction-state, encounter and roster events,
refreshing again after event dispatch. Temporary unreadable rows get at most
two short retries; there is no continuous polling, and closing cancels pending
work. This restores role/profession cells after chat restrictions lift without
requiring a scroll. Active search results recover too. Truly restricted/secret
identities remain unavailable. Native.lua and native member bindings are unchanged.

**0.8.6 adds Clear roster** at the bottom right of Raid Rosters. Officers/GM must
confirm the named selected team before its 20 slots are cleared. Other teams,
the team name and shared role/profession data are retained. The removals sync
using the existing protocol, including versioned empty slots. Pending invites
for that team stop. Cancel, switching teams or closing the window drops the
confirmation; saving rechecks the guild session and current editing permission.

**0.8.5 adds raid candidates by clicking their name.** An explicitly selected
empty slot takes priority; otherwise the next empty slot in the selected group
is used. Full groups are skipped in group order, wrapping to earlier groups
when necessary. The selected group follows the successful assignment, and the
search stays intact. The + button and single-result Enter shortcut use the same
placement. A full team never replaces anyone. Right-click a candidate for role,
profession and whisper actions. Team editing remains officer/GM only.

**0.8.4 lists members with shared professions first**, alphabetically within that
group, followed by members without professions in alphabetical order. A profile
with only secondary professions still counts as populated; cleared profiles do not.

**0.8.3 centres the Prof. header, icon pair and empty + on the same column axis.**
The missing-profession + uses its icon slot's centre in normal and filtered rows.

**0.8.2 takes profession shortcuts directly to the clicked player.** The directory
immediately shows and highlights their exact profile with the named editor open.
It resets stale directory filters and scroll position and includes offline players.
Saving keeps that profile visible; clearing the profession search restores normal
browsing. Closing the guild window drops the selected identity along with the query.

**0.8.1 lets the guild master and officers edit anyone's roles and professions.**
Other ranks can edit only their own. Click the role icon/+ for the role menu;
click the profession icons/+ to open that player's profession editor. The role
menu also offers Edit professions. Empty fields show a small green + when
editable and a muted + otherwise; a missing second profession has its own +.
Officers can find members without profiles in the Professions directory.
Permission checks run again when saving and when sending/receiving updates.
The original Blizzard member details and rank dropdown are unchanged.

**0.8.0 adds a named Prof. column beside Role**, with both reported primary
professions shown as icons in the normal roster and filtered search results.
Hover for names, skills and update time. The Class
and Name columns follow the new column, and the secure name-click area excludes
the profession icons. Offscreen native preparation still allocates no addon
decorations. Native.lua is unchanged from the user-verified working version.

**Migration:** the display name is Cool Guild Tools. The technical folder and
SavedVariables name remain `ForeverRaidTeams` / `ForeverRaidTeamsDB`, so all
existing rosters, roles, specs and professions survive. Run Install.ps1 to install
all runtime files and the MIT license, and move the old `AddOns/GuildLookup` folder to a dated
workspace `.backups/GuildLookup-*` directory. No saved-data files are moved or
edited. Restart WoW afterwards. For manual installation, keep only the combined
`ForeverRaidTeams` folder enabled; remove the obsolete GuildLookup addon folder.

Open **Professions > Members** below Raid Rosters to see shared profession profiles.
Your own professions and skills are detected automatically after login or
`/reload`; use **Detect mine** for an explicit refresh during the session.
Other members supply automatic reports from their own addon. Empty or
unreadable results do not erase saved profiles. For manual edits, open
**My professions**, choose up to two different primary professions, enter
skill levels (0 = unknown, up to 300), and optionally enter Cooking, First Aid and
Fishing skills. All ranks may edit their own profile; the guild master and
officers may edit any current guild member's profile, including offline players.

The directory filters by profession, name/text and online status. Primary skills
have icons; hovering a row shows all reported skills and its saved timestamp.
Cached offline reports remain visible with their last update time. Profiles may
include manual edits and offline data; they are not live inspections of other
characters. This does not train/change in-game professions or
claim to know recipes. No trade-skill windows are inspected automatically.

Profiles are stored per guild, keyed by GUID, in bounded 1000-record tables of
nine numbers. Each update fits one existing, paced guild addon packet. Discovery
requests get jittered replies; an officer can relay cached profiles while their
owners are offline. Replies stream through a bounded queue and matching officer
caches suppress redundant responses. Periodic digests repair missed edits.
Concurrent equal-time updates converge deterministically. All participants need
0.8.1 for officer profession updates; older clients accept only owner reports.
No existing raid/role data is
replaced and the message prefix stays compatible.

Professions uses an addon-owned overlay above the original content and above the
native chat controls, keeping the normal bottom bar. Switching tabs closes the
previous overlay without native view initialization. Closing drops query,
results, draft, row references and UI timers; the small shared ledger persists.
Sixteen directory rows are reused. Guild Lookup 1.5.0 also searches these reported
professions and the shared role ledger (`heal`, `healer`, `tank`, `dps`).

### Crafting cooldowns

The three summary cards remain visible in Professions. Click a card to
see the selected service with
named Cooldown, Last report and Status columns. Ready online crafters appear
first, followed by remaining timers, estimates and unknown data. **Ready only**
includes only online crafters with a readable report from the last two hours.
A ready cooldown does not confirm materials, crafting location or willingness
to craft. Clicking a row opens a whisper composer without sending a message.

Each client reads only its own learned recipes and cooldown APIs, without
opening trade-skill windows. Cured Rugged Hide uses the Salt Shaker cooldown;
the item must be carried for a reliable read. Unlearned recipes are unavailable;
missing items, restricted values or failed APIs are Unknown. An entirely failed
read preserves the saved report. Two matching reads confirm a report. Login and
hourly checks defer during combat/restrictions; relevant successful crafts also
schedule a read. Other transmutes recheck Arcanite's actual API result without
assuming a shared duration. `/cgtcraftcd` prints your detected states for testing.

Cooldown reports use five numbers per player in a separate, bounded 1000-player
table under the existing guild SavedVariables. Owners publish their own readings;
officers may relay cached reports for offline owners. Reports use the existing
paced hidden guild transport, with hourly discovery and explicit Sync catch-up.
Both participants need 0.9.19 or later. These reports cannot be manually edited
through the profession editor. No server or remote inspection is involved.

Countdowns advance locally. An offline crafter or a report older than two hours
shows an estimate, never a fresh Ready count. A 30-second display timer exists
only while Professions is open; closing cancels it and drops filtered rows and
editor state. The hourly collector remains active independently of that window.
Cooldown messages refresh only the addon-owned Professions view, without touching
native guild selection, promotion or removal controls.

**0.6.9** cooperates with Guild Lookup 1.4.0's secure-click experiment. Native
rows parked offscreen for member selection do not receive new role/spec widgets;
visible native decorations refresh after the viewport is restored. The raid
browser retains its addon-owned role menu and separate + assignment.

**0.6.6** anchors the panel to Blizzard's actual inset, whose bottom is at 26,
rather than the sidebar's 29. This closes the exposed strip above the normal
bottom bar while keeping the native footer controls visible and usable.
In the member browser, **click a name or + to add**, or **right-click for actions**.
Adding preserves the query and skips full groups. **0.6.8** removes the
failed Guild Lookup 1.3.0 native-row bridge: hovering/clicking a candidate never
scrolls or prepares Blizzard member rows. Right-click opens the shared-role
menu. Guild rank management belongs to
Blizzard's original roster/details; this menu has no promotion actions.
The first-open layering fix from **0.6.4** remains in place without reintroducing
native view initialization. The panel covers the native content area.
It uses HIGH strata, like Blizzard's chat scrollbar, and places its subtree above
the native chat input's level 1200. Layers are checked on open and native tab
refreshes, with no polling. An opaque fill also covers the backdrop's border
insets; mouse clicks and scrolling over blank space cannot reach the roster
underneath. The candidate browser is laid out before visible players are filled.
This works directly over Chat; switching to Roster first is unnecessary.

**0.6.3**, together with **Guild Lookup 1.1.4**, removes all addon-driven native
view switching, row initialization and Blizzard UI preloading. The live taint log
from 2 December 2026 confirmed blocked `SetGuildRankOrder()` and guild-avatar
initialization despite the previous secure-call wrapper. `securecallfunction`
is not a way to sanitize addon arguments to protected UI state.

Raid Rosters now opens an opaque addon panel above the current native view.
It neither changes Blizzard's display mode nor hides/shows native content, so
closing it does not run native initialization from an addon stack. Native tab
clicks still change views and close our panel. Guild Lookup's forced J-to-roster
behavior is suspended. Select Blizzard's original Roster tab for guild management.
Role menus remain on addon-owned controls; native player menus and the
rank dropdown are unchanged. **Update both addons and reload** to clear old taint.
Standalone Lua checks cannot reproduce the engine's taint VM.

## Shared roles and guild roster columns

A saved, guild-specific role ledger is keyed by character GUID.
Tank, healer, DPS and Unset are shared by the default guild roster, Guild Lookup
results and all four raid rosters. Setting a role in any of these views updates
the others immediately. Spec reports do not overwrite a manual ledger role.
Existing assignments supply a role until that character gets an explicit ledger
entry; where older teams disagree, the first team with a role supplies it.

Click/right-click a guild member's **role icon**, a raid assignment or a Guild
Lookup search result and choose **Raid role**. The guild master and first officer
rank can set anyone's role. Other
members can set **only their own**, including from their raid assignment inspector.
These permissions are checked again on selection and on received addon messages.
Changing a personal role cannot change assignments, specs, classes or team names.

The expanded guild roster and search results show **Role**, **Prof.** and
**Team** between Level and Class. The column headers follow Blizzard's native
header row and preserve sorting IDs. **Team** uses the first character after
a leading word "Team", or the first character of the name otherwise. Team Jump
shows **J**, Zebedy shows **Z** and Team 1 shows **1**. Two memberships appear
as **J/B**. Three or four initials appear together in roster order to save
space. Hover the role icon for full team names. A dash means no assignment.

Search for `unassigned`, `available`, `no team`, `teamless` or `unrostered`
to find members absent from all four rosters. Combine those filters with a
role, class or profession. **Show Offline Members** still applies.
Grouped professions and native extra-column layouts retain their original layout.

Roles and assignment metadata use one cached index rather than scanning all four
teams for every visible row. Native class lookup data is cached, unchanged rows
are not repeatedly repositioned, and a normal guild-window reopen no longer forces
a second native list build. These checks cover operation counts; live frame-time
and placement still require a game-client check.

At login the addon prepares only **32 reusable widgets** and three role-atlas
regions. It does not load `Blizzard_Communities` or initialize native rows. Once
Blizzard loads its UI, existing read-only display hooks attach the widgets.
Those 32 count toward the widgets used by visible native/search rows; they are
not an extra reserve recreated on every opening. Additional rows allocate once.
There is no frame per guild member, polling loop, duplicate guild-member snapshot
or forced garbage collection. Blizzard's first UI load may still take time.

Native row acquisition, initialization, showing and data refreshes all update
the role before painting. Hidden rows release their player-name interaction
targets but retain small numeric/icon/layout state. Header-pool rebuilds are
handled immediately, including direct native rebuilds outside list refreshes.
Saved GUID roles and an index of at most 80 assigned names can render before
the live guild-member cache arrives. During chat restrictions, accessible
names or known GUIDs allow read-only badges. A row with no accessible match
clears the previous player's badges. An unset role is **+**.

In battlegrounds or during chat restrictions, **Saved roster** uses the
last guild directory available in this session. It opens automatically when
all visible native identities are hidden. Search and sort the saved roles,
professions and team initials, hover for details, click to isolate one name
or right-click to clear the filter. Online status may be stale. Choose
**Live roster** for Blizzard member actions where available. Saved rows
never forward clicks to a hidden native player. A reload inside a restricted
instance may leave the directory unavailable until guild data returns.
With the guild roster visible, `/guildlookup` reports whether chat is paused
and how many visible rows CGT can identify. No names are printed.
The initial server data itself cannot be preloaded before the server provides it.

The regression harness checks 100 open/close cycles without new UI objects or
waiting for timers/server updates to decorate existing rows. Native-state guards
reject addon-origin initialization even through `securecallfunction`. Actual frame
time, graphics-resource memory and protected guild actions require the game client.

The role ledger holds at most 1,000 compact records. Each has its own revision,
author GUID and role; it does not consume the roster's edit clock. Newer revisions
win, with author GUID breaking equal revisions. Removals use an explicit Unset
record. Officers can relay cached records for everyone; ordinary members can
relay only their own self-authored record. Full offline catch-up therefore still
needs an online officer with the data, or the online owner of a self-authored role.
Snapshots stream through the paced queue rather than enqueueing 1,000 packets.
Everyone needs **0.5.0 or newer** for the shared ledger. Older builds still exchange
team assignments but ignore the new role messages.

## First use

1. Enable **Forever Raid Rosters**, reload, and open the guild window with **J**.
   For a newly installed addon, return to character selection or restart the
   client if the addon list has not detected it yet.
2. Click the new **Raid Rosters** icon in the right-hand tab strip.
3. Choose one of four teams. Each has four groups with five positions: **20 players**.
4. Click a group header or an empty position, then click a player or their **+**
   in the adjacent guild list to add them immediately. Right-click for player
   actions. Search by name or class; online players
   appear first, with an Offline checkbox and a scrollbar for larger lists.
   Players already in the team are excluded. Search remains after adding;
   Enter adds a sole matching result and **x** clears the query.
5. Click an assigned player for an inspector alongside the groups. Choose class,
   role and main/off-spec icons; changes save immediately. Drag to move or swap.
   Right-click for **Remove from team**, or double-click to remove. There is no
   large player picker popup or separate Save step.
6. Use **Edit team** for names and colors. Hover over assignments for full names, specs,
   and roles. Rows show class and role icons; taller layouts also show
   spec text. The tab uses Blizzard's native tab border, icon layout, checked
   highlight and tooltip, with the **guild-bank opening sound** when clicked.

Everyone running this addon in the guild can view all four teams. Editing,
moving and inviting are fixed to **Officer and above**: guild master (rank 0)
and the first officer rank (rank 1). There is no access dropdown. Previous saved
access overrides and settings sent by older clients are ignored. This uses guild
rank order, rather than a localized rank name or note/bank permissions.

Each participating player needs **Forever Raid Rosters**, not just Guild Lookup.
The ZIP in `dist` is the package to share with guildmates.

## Raid schedules and raid tools

Each saved team can have one designated raid leader. Select a player in one of
its groups, then click the hollow crown beside their name in the right-hand
inspector. It becomes gold when selected. Clicking the gold crown clears the
designation; choosing a different player replaces the previous leader. Guild
rank Officer or above is required to edit it; other members can view it. Guests
already assigned to the roster can also receive the crown.

The crown follows the player through moves/swaps between that team's groups,
survives role/spec edits, and clears when their last assignment is removed or
replaced. Clearing the whole roster also clears that team's crown, leaving other
teams alone. A small crown appears on the designated player's row. Four compact,
independently versioned leader records sync through paced authenticated guild
messages, including offline catch-up and deterministic concurrent edits. Both
clients need 0.9.23+. This is a saved roster designation, not an automatic change
to the current raid's native leader or permissions.

Each team tab shows its own schedule beneath the team name. Click the clock at
the top right to select raid days and a 24-hour start time in CET (UTC+1). The
guild master and officers can edit or clear a schedule; everyone can view it.
Schedules are four independent versioned records. Offline catch-up, concurrent
edits and clear tombstones use the existing bounded guild transport, without
changing roster or profession records. Both clients need 0.9.20+ for schedules.
There is no calendar invitation, local-time conversion or automatic invite job.

Select a player and click the blue command icon below the crown to assign or clear team
assist. Multiple assistants are allowed, including guests. Only officers and
the guild master edit these designations; everyone can view the silver row
badges. The gold leader badge takes precedence when a player has both saved
designations. Assist follows moves and spec edits, and clears on removal,
replacement or Clear roster. At most twenty independently versioned name
registers per team are stored and synced, including removal tombstones.

The actual raid leader must run 0.9.24+ and view or invite the intended team to
activate automatic assist. The watch remains active with the guild window
closed and applies assignments to later joins. Selecting another team changes
the watch; disbanding, logout or changing guild clears it. Ordinary guild members
who are actual raid leaders can apply the officer-defined assignments. Raid
assistants and guild officers without actual raid leadership cannot promote.
Combat, restrictions and matchmaking groups prevent actions. Brief unreadable
roster data gets up to five short retries; persistent gaps wait for another event
without idle polling. GUID matching aligns guild assistants with live members
when Forever omits a realm suffix, while promotions target a readable native raid
name. Promotions are paced and checked against fresh rank data, allowing up to
four seconds for confirmation and excluding time paused in combat/restrictions.
API rejection or missing confirmation ends the watch with a visible reason.

Hover **Auto groups** or the saved-assistant button for this client's status.
`/cgtassist` prints it locally. The actual raid leader can run **`/cgtassist apply`**
to start a fresh attempt, or `/cgtassist apply 2` for another saved team. This
explicit action reapplies saved assignments, including previously demoted players.
Selecting another team and returning also starts a fresh watch. Leadership changes
and returning from an instance wake an existing watch automatically.

Clearing a saved assistant does not demote that player in the current raid. A
manual native demotion is respected for the rest of the watch, until that player
leaves/rejoins, receives a new saved assignment, or another team is selected.
The addon never transfers native raid leadership or demotes unrelated assistants.

**Raid tools** opens a movable **Raid command** panel parented to the main game
UI, so closing the guild window leaves it open. Drag its header to move it, close
it with X, or toggle it using `/cgtrl`. Buttons act on the current raid/party,
including guests. The party leader, raid leader or raid assistants can run
checks and start a log without a guild rank or a saved team.

- **Ready check** starts Blizzard's ready check and posts a named consumables
  report. The same applies to a native ready check when the game identifies
  you as the initiator, even when the panel is closed.
- Turn off automatic CGT popups and reports with `/cgt ready off` or the
  **CGT ready checks** checkbox in `/cgt bar`. Blizzard's ready check and
  manual consumable checks still work. Restore with `/cgt ready on`.
- A ready check outside combat opens a movable popup for 20 seconds. The
  **Ready** column shows each player's native **Yes** or **No** independently
  of their buffs. **Waiting** becomes **No reply** when the check ends without
  a visible answer. Offline players are labeled separately. Up to 20 players
  fit at once. Scroll for more or close early with the X.
- The popup and automatic chat report check flasks, food, elixirs and
  Firewater. Leaders and assistants see confirmed gaps first. Other members
  see their own row first. Red crosses mark missing effects, **Low** marks
  under-tier food or elixirs and **?** marks unreadable data. The initiator gets private
  CGT buff reports. Other observers rely on locally visible effects.
- **Pull 10** starts Blizzard's shared 10-second countdown, without requiring DBM.
  While active, the button stays pressed and gold and reads **Cancel pull**.
  Click again to cancel the shared timer. Native start/cancel events and expiry
  reset its state; reopening during an active pull restores the cancel action.
- **Consumables** checks the current group, then automatically posts a named
  report to party, raid or instance chat. Each affected category gets its
  own message in order of flask, food, elixir, Firewater and weapon buff.
  Players appear under every applicable category. Separate labels identify
  missing buffs, low-tier food or elixirs and buffs expiring in under five minutes.
  Players with no confirmed issues are grouped separately by readiness,
  unverified weapons or unverified buffs.
- When the raid leader runs a public consumables check or an automatic
  ready check report, CGT whispers each affected raider about low-tier
  food or elixirs and about flasks, food or elixirs with under five minutes
  remaining. Timers show time left at the scan. Warnings are
  combined and limited to one per player per minute. Assistants do not
  send warnings. Missing or unreadable buffs alone never trigger one.
- **Private check** runs the same scan without posting to chat. Both checks
  display one row per player. Hover for names of effects,
  food strength, eligible elixirs and individual weapon results. A clock marks
  under five minutes, a dash means exempt and a question mark means unverified.
  Visible helpful buffs work for players without the addon. A hidden aura
  leaves the scan incomplete while later readable effects still count.
  CGT 0.9.46+ can supplement the leader's scan with a private report of the
  player's recognized consumable effects, remaining times and food tier.
  Hover a player to see whether a report arrived.
  - **Flask** includes Classic and Forever Natural flasks. A hidden timer
    leaves expiry unverified.
  - **Food 45+** compares the active effect against level-45 cooking bonuses
    (+20 primary stat or Spirit, +40 attack power, +28 spell damage or +44
    healing). Dragonbreath Chili also qualifies on its own. Lower values show Low. Different dishes can share the same buff,
    so this grades equivalent strength when readable, not the item itself.
  - **Elixir** accepts any recognized raid-tier option regardless of class,
    role or specialization. Players can combine different types. Extra
    recognized elixirs appear on hover with their remaining time when known.
    Standard Arcane, Cleric's and Mageblood require their Greater versions.
    Lesser Agility, Agility, Greater Agility, Strength and Lesser Intellect
    count as low tier. A qualifying elixir takes priority.
  - **Firewater** checks melee and tanks for Winterfall or Distilled Firewater
    or Juju Might independently of their elixir.
  - **Weapon** checks recognized stones and oils on each equipped weapon.
    A single hidden group request collects private replies for up to 1.25 seconds
    from CGT 0.9.44+ clients. Missing replies and unrecognized temporary
    enchants stay unknown. Shields, permanent enchants and class imbues
    do not count as weapon coatings.

Readiness checks run outside combat and restrictions. Results are snapshots.
Each click immediately refreshes visible effects and equipment. Replies
update the rows as they arrive. A newer check replaces the previous request
and cancels any unsent lines. Earlier clients can rate-limit repeat requests.
Completed checks show an inline local overview below the
action buttons, visible only to the player who ran the check. Native green checks,
red crosses, expiry warnings and unknown symbols summarize totals; the detailed
player table stays underneath. Hover the summary for attention details, or click
**Hide summary** to reclaim the space. The overview remains until hidden or
replaced. It follows the panel's resize/scale and stays out of the Loot tab.
Closing the remote or changing groups clears it. No public emote is sent.
Public reports use messages of up to 240 bytes, spaced 0.8 seconds apart.
Group changes, loss of leadership, restrictions
or closing the remote stop pending reports. Only group leaders and assistants
can request reports. Replies must match the sender, group and current request.
Results are temporary and
closing releases result tables, timers and UI event subscriptions while keeping
the small reusable row pool. Drag the bottom-right grip to resize, use **- / +**
to scale (65-150%), and **Reset size** to restore defaults. Position, dimensions
and scale persist across reloads. A fixed 28-row pool adapts to the available
space in each tab. Smaller layouts show fewer rows and scroll normally.

Click **Cooldowns** or enter `/cgtcd` to open settings and enable the
floating bar. Closing settings leaves the live tracker running. Hover an
unlocked icon to see the last report. Leaders and assistants can use
`/cgtcd sync` to request a fresh snapshot once every five seconds.
It appears automatically while grouped in a dungeon, raid instance,
battleground, arena or scenario. Leaving hides the display while the group
continues tracking cooldowns. Outside instances the settings window shows
examples until you close it. The Raid Tools tab remains available.
**Core** selects Rebirth, Soulstone, Mana Tide Totem, Innervate and Blessing
of Protection. Change individual spells or choose **All** or **None**.
The selection affects your display only. Your own abilities still report
to the rest of the group.

- **Horizontal** fills each row from left to right. **Vertical** stacks
  icons from top to bottom. Each layout remembers its wrap setting.
  A blue inner border distinguishes Reincarnation from Rebirth.
- Icon countdowns show seconds below 100 seconds and rounded-up minutes
  for longer timers. Hover an unlocked icon for the full timer. Bars
  always display minutes and seconds.
- **Bars** shows the player's first name beside the spell icon. Hover an
  unlocked bar for the spell and full player name. The preview uses a
  different sample first name for each class. Adjust **Bar length**
  from 140 to 440 px, **Bar height** from 22 to 44 px, **Timer size** from
  10 to 18 px and **Fill opacity** from 20 to 100%. **Fill toward ready** grows from left
  to right. **Drain toward ready** shows the fraction of time remaining.
  An elapsed spell timer shows amber **~Ready** until the owner confirms.
- Preview mode cycles through ten seconds of cooldown and two seconds
  of readiness per ability. Gray icons show countdowns. Full-color icons
  with green checks show ready examples. Preview timers stay local.
- Drag an icon or the grip to move the bar. Scroll over it to resize.
  Right-click to return to settings. The sliders adjust scale (50–200%),
  spacing (0–20 px) and icons per row or column (1–40). Large groups
  wrap or scale down automatically to stay within the screen.
- Disable **Player names** for icons only or compact bars. Hover to see the player, spell
  and report age. **Lock bar** lets clicks pass through. Use `/cgtbar` to
  unlock it. `/cgtbar hide` disables the bar, and `/cgtbar show` enables
  automatic visibility in instances again.
- Green checks indicate confirmed readiness. Reported timers appear in white
  on bars and light blue on icons. Amber timers are estimates and **?** means unverified. **~OK**
  on an icon means the last known spell timer has elapsed. **Unreported**
  includes potential abilities by class until a player reports. This does
  not confirm that they learned a particular talent. With no matches the
  settings panel previews the selected icons until you close it.

- CGT 0.9.65+ automatically shares known cooldowns with the current group
  through hidden party, raid or instance messages. The window can stay closed.
  Clients refresh on login, reload, reconnect, group or instance entry,
  resurrection, tracked casts, cooldown changes, ready checks, pull countdowns,
  encounter start and end, and combat end. A 30-second periodic check
  covers quiet periods. Releasing as a ghost does not trigger a resurrection
  report. A brief chat lock gets a delayed rescan when possible. Leaving
  the group releases the timers. Only active deadlines and durations are
  saved at logout. Matching players resume as estimates until a fresh report.
- On group entry, reload or zoning, CGT checks for missing reports after
  the initial broadcasts. Any member can request a fresh group report.
  Nearby requests share one staggered reply per client. A second local
  scan catches late spellbook or talent data. Group requests and replies
  run with both displays closed and respect chat restrictions.
  `/cgtcd status` counts recent peer reports separately from your own
  scan. An accepted send alone cannot confirm delivery.
- For a two-player test, enable `/cgt cd debug` on both clients. Enter the
  dungeon one at a time and wait five seconds after the second player loads.
  Run `/cgt cd status` on both before casting. Look for **1 of 1 peers
  reported**, the spell and **Group report** or **Private reply**. The
  paladin sees the BoP duration and its source. Compare accepted sends,
  received reports, empty replies, chat restrictions and the last rejection.
  Counters cover the current debug session. The hidden count covers the
  shared raid message prefix. Output stays local and resets with
  `/cgt cd debug off` or a UI reload. No packet log is saved.
- With the live bar visible, CGT can ask a group member for
  a private snapshot after a missed broadcast or observed cast. These
  rate-limited addon whispers require 0.9.80 on both sides. A reply is
  accepted only from the requested group member for eight seconds.
  The reporting player can leave the tracker closed. A group chat lock
  also pauses private retries.
- Hover a timer to distinguish group reports, private replies and local
  observations. An owner estimate means the sender also lacks a fresh
  measurement. The paladin's active Guardian's Favor trait rank adjusts the
  starting estimate for Blessing of Protection. A measured timer wins.
- **Ready** means the owner recently reported a clear cooldown. It does
  not check mana, range or target eligibility. **Last ready** means the
  report is stale or communication is restricted. The bar shows amber
  **~Ready** or **~OK** until a visible use or fresh report changes it.
  Hover for the age of the last confirmation. Soulstone requires a fresh
  inventory check. **No report** means
  CGT has not received a snapshot from this player.
- Each bar uses the spell's class color. Blessing of Protection and Divine
  Shield both use paladin pink. Amber edges and timers mark estimates.
  A visible cast can restart a timer using that player's last measured
  duration, a readable base duration or a fallback estimate for a first cast.
  A newly applied buff can also identify the caster when the game exposes
  its source and application time. During gaps the timer subtracts elapsed
  game time from the last known remaining duration. The bar can request
  confirmation after expiry. Soulstone still requires a stone in bags.
  When the game hides both casts and
  cooldowns, CGT can miss uses and resets until the next report.
- Tracked abilities include Rebirth, Soulstone, Mana Tide Totem, Innervate,
  Tranquility, Divine Shield, Blessing of Protection, Lay on Hands, Divine
  Intervention, Power Infusion, Fear Ward, Shield Wall, Last Stand, Ice
  Block, Vanish, Feign Death, Reincarnation, Challenging Shout, Challenging
  Roar and Evocation. Soulstone tracks the item cooldown and
  requires a stone in bags to report ready. It does not identify a target.
- Combat alone permits cooldown reports and private usage totals if the
  chat API is available. Chat lockdown suspends communication. Raid
  actions and consumable scans still require their existing safety checks.

The usage grid shows each player's reported spec or saved roster spec.
Hover the name for details. A class icon means the spec is unknown.
New histories save the latest known spec per player for the session.
The Σ column totals uses, with separate Dark Rune and Demonic Rune columns.

During active raid tracking, the raid leader privately suggests stronger
versions of recognized lower-tier potions and elixirs. CGT uses observed
casts, newly applied buffs and private reports from updated players.
It skips existing buffs when scanning a player for the first time.
Each distinct use gets its own whisper, even for the same potion within
a minute. CGT matches duplicate observations and queues reminders until
combat and chat restrictions end. Ready check warnings keep their separate
one-minute limit. These tips add no columns.

When you enter a raid instance as raid leader, choose **Start tracking** to
record consumable usage immediately. Uses before you accept are not counted.
**Not now** skips the prompt for this visit, including UI reloads. You can
still start manually. Active logs continue without a prompt.

Open `/cgtparty` for the current group's consumable grid. In **Party usage**,
choose **Start log** and **End log**. In **Raid usage**, use **Start raid**
and **End raid**. Closing the panel keeps recording. Ending a log preserves
the latest results for review across reloads and logins. A UI reload
resumes an active log if CGT can verify your permissions, group category
and at least one previous teammate within 30 seconds. A normal login
keeps the previous results without resuming recording.

A premade party uses party chat even inside a dungeon. A separate instance
group uses instance chat. Switching between those groups, leaving the group
or losing leader and assistant permissions ends the log. Converting the
same party to a raid keeps the totals.

- The grid starts with 37 columns. Titans, Distilled Wisdom and Supreme
  Power lead the grid. The four Natural flasks and Chromatic Resistance
  share the fourth column. Food is fifth. Both Firewater effects share a column.
  The cheese icon groups all food buffs. Hover it for an observed buff
  and a list of the food effects, since several dishes can share a spell.
  Healing potions and world buffs are excluded. Mender's counts as a combat
  potion because it boosts healing power.
- Elemental Sharpening Stone has its own column. Other tracked stones and
  oils share one. The two Stoneshield ranks also share a column. Hover
  grouped counts to see the most-used item's tooltip and the breakdown.
  Juju Might, Juju Flurry, Rumsey Rum Black Label and Greater Nature,
  Shadow and Arcane Protection each have a column. Juju Flurry counts
  the caster's successful use even when the recipient is another player.
- Hover an icon or a player's cell for the native item tooltip and use count.
  Hover a player name for their breakdown and last observed use times.
  The number under each icon is the group total. **Used only** hides empty
  columns. Escape closes the panel without stopping recording.
- Open **Whole party** or **Whole raid** to select a live pull, wipe or kill. Each encounter
  gets its own attempt number. The most recent 100 pulls remain selectable.
  CGT uses the game's encounter start and end events. Uses between pulls,
  unrecognized encounters and effects without a reliable application time
  contribute only to the full group totals. Existing buffs at pull time do
  not count as fresh uses.
- Existing buffs establish a baseline. Newly gained or refreshed buffs count
  once. Recognized potion, stone and oil casts count when they succeed.
  Checking repeatedly or swapping equipment adds no uses. Some dishes and
  potions share effects. The log groups these together.
- Starting a log asks each CGT client in the group to record its own uses.
  Keep everyone on 0.9.124 or later for the improved detection and retries.
  Players can be outside the leader's visible range or in another zone as
  long as they remain in the same group and can exchange addon messages.
  Each client privately sends its cumulative counts to the requesting leader
  or assistant. The leader retries enrollment after three seconds when
  replies are missing and refreshes the group every 30 seconds.
- In the live whole-group grid, **reporting** counts online teammates who
  replied within the last 75 seconds. A blue **+** marks a recent reply.
  An amber **?** means waiting or stale. Hover a name for the last report age.
  The recorder is excluded from that fraction. In history and pull views,
  **+** means a report was received for that view.
- Each client can record its own readable buffs and successful casts during
  combat, including while chat is locked. Failed sends retry with increasing
  delays up to ten seconds. Fresh requests also resend the current attempt
  and repeat recently completed attempts once.
  Version 0.9.48 tags pull reports with the encounter ID
  and start time. An ambiguous match is ignored. Older clients can still
  contribute whole-raid totals.
  Local and reported counts use the higher total for each effect to avoid
  double counting. Reporting ends automatically if the requester disappears.
- Blank cells mean no use was observed. Range, hidden spells, restrictions,
  missing packets and unrecognized effects can all cause undercounts.
  Use the Checks tab to see current buffs, including ones active before start.

The **Loot history** tab records local rare-or-better group drops. Readable loot
windows supply unassigned drops with a source identity; game encounter/loot-chat
receipts confirm recipients. Source identities prevent duplicate reopened corpses,
and chat/encounter echoes pair once without merging two legitimate copies.
Unreadable fields are skipped. The history does not alter loot methods, awards,
rolls or trades. A recipient is the player confirmed by a game receipt, which
may be a master looter rather than an eventual loot-council winner.

The most recent 500 entries persist account-wide under the existing SavedVariables
root in `localData`, independently of guild roster records and sync messages.
Recording continues while grouped with the panel closed, using events without
timers or polling. Search by item, recipient or source; hover for the item tooltip
and receipt details, or Shift-click to insert a link into chat. **Clear history**
requires confirmation. Closing drops search results, row references and UI refresh
work, while retaining the bounded saved log and panel settings. History is local;
this version does not synchronize it to other addon users or infer later trades.

## One-time character setup

An unconfigured character sees a centred setup popup five seconds after login
or reload. Click Tank, Healer or DPS, choose one of the class's three spec icons
(or Not set yet), and select up to two primary profession icons. Available skill
and profile data prefill the choices. Clicking a profession again removes it;
None clears the profession selection. Known skill ranks and secondary skills
are preserved without requiring extra fields.

**Save and finish** saves personal choices through the existing guild ledgers
and owner reports, then sets `CoolGuildToolsCharacterDB.setupComplete = 1`.
This variable and the compact preferences are declared with
`SavedVariablesPerCharacter`, so completion belongs to that character, not the
account or guild. A later login on that character does not show the popup.

**Later** or X closes the unsaved draft and leaves the flag at 0; it will be
offered next login, without reopening on every zone or guild update. Loading,
combat and chat restrictions defer the automatic popup. Failed saves do not mark
an unconfigured character complete. Logout cancels any pending timer and draft.

Characters without a guild can finish locally; sharing remains queued until
their guild identity is available. The saved role fills a missing personal
ledger but does not undo later guild-ledger edits on every login. The chosen
spec is used in that character's owner reports until changed with `/cgtsetup`.
This does not rewrite officer-authored raid assignments or anyone else's data.
Automatic profession detection continues to refresh actual skills on later logins.

Use **`/cgtsetup`** to edit these preferences manually without the login delay.
Completed characters allocate no automatic popup controls, and the feature uses
one login deadline plus events, without idle or per-frame polling.

## Team attendance

Open **Raid Rosters → Attendance** for the selected team's ledger. The latest
twelve raid dates appear chronologically across the table. Click a date heading
to select it; the cards show that raid's present/absent counts and the team's
overall rate across complete saved dates. A green check means present, a red X means
absent, `-` excludes the date from the player's rate, and `?` means the date is syncing.

Officers can click the padlock beside a date to lock or unlock that raid.
A gold lock prevents edits, bulk actions, moves and deletion on updated clients.
The lock syncs with attendance and does not change the 12-date history limit.

Player percentages, progress bars, date counts and the overall rate share
a color scale. Perfect attendance is green, 75% is yellow, 50% is orange
and 25% or below is red. Unrated players stay gray.

**Recording a replacement** — Turn off **Current roster only** and click
the original player's dash for that date to mark them absent. Check the
replacement's box to mark them present. Right-click a checkbox to exclude
the date from that player's rate. **Undo** reverses the last manual edit.

If a player has no row, select a date and click **+ Player**. Enter their
full guild name or enter a guest name and choose a class. The player starts
absent. Check their box if they attended. A date supports up to 40 entries
without changing the 20-player raid team. Update to **0.9.125** to see
all entries beyond the first 20.

**New raid** opens a date form, prefilled for today. Creating a date snapshots
the team's current lineup, including guests; choosing an existing date opens it
without resetting attendance. Later roster moves, removals and Clear roster
preserve historical lineups. The latest twelve dates per team are retained.

Officers and the guild master can edit checkboxes. **Mark current raid** checks
connected players who were rostered on the selected date, keeping earlier
attendees checked. Players being marked do not need the addon. **Undo** reverses
the last manual checkbox change only if a newer edit has not replaced it.
Everyone in the guild can view, including past members of that team.

**Delete raid** asks for confirmation before removing the selected date and its
attendance from the view. A shared deletion marker prevents stale caches from
restoring it. The bounded twelve-date window includes these hidden markers;
deleted dates can be explicitly recreated within that window.

**Raid actions** offers **Copy lineup to date** (everyone starts marked absent),
**Move raid to date** (keeps lineup and checks, removes the old date), **Mark all
present**, and **Mark all absent**. Bulk changes require confirmation. Copy and
move refuse to overwrite an active destination raid, and management actions
recheck permissions and whether their source changed while a form was open.

Search by name or class, toggle **Current roster only**, or click the Player and
Attendance headings to sort. Page controls and the mouse wheel reach historical
players. Rates count only raids that included that player in a complete snapshot;
unrostered dates are not absences. A player with no recorded raids shows `--`.

Drag the header, resize from the corner, or use **- / + / Reset** to adjust the
window. **Fit all** centers the filtered list, returns to the first row and
scales down as needed for a screenshot. Very long histories still page at
35% scale. **Reset** restores the default size. Only five local layout
numbers persist. Row controls are created as needed and reused.
Computed history, record references, search, filters, Undo and refresh timers are
released on close. Attendance uses a bounded per-team sync protocol
and adds no idle polling. Missed dates catch up from an online officer's cache.
Attendance-sync users need **0.9.41+** for managed raids and deletion support;
older saved dates migrate when explicitly managed. Other addon data is retained.

## Guild Statistics

Click the **blue chart tab below Professions**. Everyone in the guild can view
the dashboard; there are no officer-only statistics. It counts current level 60
guild characters, including offline players, rather than unique accounts.
Other or unknown levels, external raid guests, former members and duplicate
assignments are excluded from all charts and percentage denominators.

- **Classes:** the level 60 guild roster supplies class counts, including players
  who do not run the addon. Class-coloured bars show counts; hover for percentages.
- **Raid roles:** explicit shared roles take priority, including an explicit
  Unset. Saved raid roles and owner reports supply remaining known roles;
  classes alone never imply a role. The chart shows tank, healer and DPS only.
- **Main specs:** valid shared owner reports take priority, with the saved
  roster spec as a fallback. Click a class bar to see that class's three main specs.
  With no class selected, the chart shows the largest class and names it in the
  heading. Cached reports may
  describe an earlier session; missing or mismatched-class data is excluded.
- **Professions (275+):** primary and secondary skills from shared profiles,
  counting only skills of at least 275. Each profession qualifies separately;
  unknown ranks and skills below 275 are excluded. Percentages use level 60
  characters with at least one qualifying skill. Each character counts once per
  profession; someone with two qualifying crafts appears in both, so these
  percentages can total more than 100%.

There are no summary counters or unknown/unreported bars. Percentages are based
on known classes, assigned roles, known specs within the selected class, or members
with a reported profession skill at 275+. Hover tooltips identify that basis; unreported characters
are never guessed into a role, specialization or profession.

Click a class bar to drill into roles, specs and professions. The class chart retains all real counts, heights and its overall
percentage denominator; unselected classes become muted rather than zero.
Click a muted class to switch, or click the selected class again to clear it.
Online and offline level 60 guild characters are included; there is no separate header
or global filter toolbar.
All four vertical bar charts fit on one page, with class/profession icons below
their bars. Hover bars for full names, counts and percentages. Class data needs no other addon users; roles,
specs and professions become more complete as existing shared reports arrive.

The dashboard creates no new saved database or communication channel, performs
no inspection and adds no polling. It builds its controls only on first use,
coalesces updates while visible, reuses all chart rows, and clears computed
tables, filters and subscriptions when closed. Native guild-management controls
remain in their original view; the addon never invokes their handlers.

## Roles, classes, and specs

Choose the **tank**, **healer**, or **DPS** icon in the assignment inspector;
hover for a label. The small **x** clears the role. The DPS icon covers melee and
ranged damage. Class and classic talent-tree specs can be selected manually.
A manual class override is supported; the picker
starts from the member's class in the guild roster.

A selected spec replaces the class icon with its classic talent-tree icon,
including the drag ghost. Unset specs keep the original class icon. The guild
roster/search uses the first explicitly assigned spec in team order; each raid
assignment shows its own selected spec. No spec is guessed for an unassigned player.

The **MS** and **OS** rows each show that class's three specialization icons.
Click an icon to select it; click it again to clear. MS uses gold highlighting,
OS blue. Only officers and the guild master can edit these roster specs, including
guests. Main spec stays on the team assignment. Off-spec is a separate shared
player ledger, follows the player across teams, and is ignored when the selected
class does not match. Changing off-spec cannot change their main spec or role.
The ledger holds at most 1000 compact four-field records per guild, including
versioned clears. Both clients need 0.9.25+ for OS sharing, offline catch-up and
deterministic concurrent edits. Existing main-spec packets remain unchanged.

New assignments can use cached owner class/spec reports to prefill their main
spec. Background reports never overwrite the saved plan. This bounded cache
holds at most 500 profiles; no inspection or external character API is used.

## Moving players

Drag a player onto an empty slot to move them, or onto an occupied slot to swap
both players. Dropping on a group header or its free space chooses the first
empty slot in that group. A full group needs an explicit occupied-slot drop to
swap. Class, role and spec travel with each player. Drops outside the roster
cancel, and a source assignment changed during the drag must be dragged again.
Only editors can move assignments. These are saved team positions.

The four-way move cursor appears only during an active drag. Hovering over an
assignment keeps the normal cursor. While dragging,
the source dims and a translucent copy of the row stays attached to the point
you grabbed, including at different UI scales. There is no offset or lift
animation. An empty target highlights green for a move, an occupied target
highlights gold for a swap, and a full group header highlights red. Release uses
the same physical target detection as the preview, including small row gaps.
Dropping leaves the current inspector selection alone unless that selected player
moved; it does not automatically open an inspector for every drop.

Releasing, closing the tab, changing teams, or losing edit permission releases
the temporary drag state, source dimming, and target highlights. Cursor-following
updates run only during an active drag. The normal cursor returns when leaving
draggable rows.

Drag arming starts after **three physical pixels**, without waiting for the
engine's longer drag threshold. Ordinary clicks remain clicks. Its movement
watcher exists only while the mouse is held; release, closing or cancellation
removes the callback.


## Inviting a team

Click **Invite team** to invite the selected team's eligible online players.
The batch takes a snapshot of that team, skips yourself, duplicate assignments,
offline/left-guild players, and people already in your group, then paces invite
attempts one second apart. People being invited do not need this addon.

Inviting requires team editing access and the game's group invite permission.
An existing party needs its leader to convert it to a raid. Starting solo sends
up to four party invites, waits for someone to join, converts through the normal
raid API, then continues with the remaining players. Any native conversion
confirmation must be answered normally. No acceptance or conversion is forced.

The button becomes **Cancel invites** while active. Cancelling or closing the
Raid Rosters tab stops unsent invitations; already-sent invitations remain with
their recipients. Combat, loss of invite/edit permission, a guild change, or a
formation timeout also stops the batch. Switching the selected team leaves an
active batch attached to the team chosen when it started.

The footer and button tooltip report progress and skipped counts. "Sent" counts
successful invite API calls, not accepted invitations: server refusals still
appear through WoW's normal messages. You can retry later to invite anyone still
missing. Auto groups can arrange existing members and late joins to match the
selected team's saved groups while the tab remains open.

## Sync and saving

- Uses Blizzard's hidden **GUILD addon messages** with prefix `ForeverTeams2`.
  These do not appear in normal guild chat or require joining a custom channel.
- Local edits update the UI immediately and are queued for other online users.
  Output is paced, bounded, and retried after temporary send throttles.
- Login, opening Raid Rosters, **Sync**, and a lightweight two-minute digest check
  request reconciliation. Matching editors acknowledge the same roster; different
  copies exchange independently versioned position/name records.
- Different-slot edits merge. For simultaneous edits to the same slot, the larger
  logical revision wins; equal revisions use the author's GUID as a stable tie
  breaker. A conflict at the same slot does not produce a merge prompt.
- Removals have revision records, so an old snapshot cannot resurrect a removed
  assignment. Concurrently moving the same person to two different slots can
  leave a duplicate; the team summary flags it. Saving/moving that player again
  clears known duplicates in that team.
- Teams, names and profiles use account-wide SavedVariables,
  separated by guild ID. WoW writes them on normal logout or reload. The addon
  retains them when the guild window closes, while discarding its open editor,
  candidate member references, menu callbacks, and transient search state.
- There is no hosted server. **Catch-up requires an online authorized editor
  with the data.** With every editor offline, players can view their saved copy;
  a brand-new installation must wait for an editor. Viewers do not relay roster
  writes because a receiving addon must authenticate the sending character's
  current edit rank.
- Every edit or relayed roster record requires an Officer-or-above sender in the
  current guild roster. Access settings cannot grant lower ranks editing rights.

An ordinary single edit is one small packet. A full initial four-team transfer
can take about 13 seconds at the configured pace, longer if the client throttles
messages. The status reports local sends or agreement with an online editor;
it does not claim that every offline guild member has received an update.

## Install / distribute

Copy the `ForeverRaidTeams` folder to:

```text
D:\World of Warcraft\_forever_\Interface\AddOns\ForeverRaidTeams
```

Or run from the workspace:

```powershell
.\raid_teams\Install.ps1
.\raid_teams\Build.ps1
```

The build produces `dist/CoolGuildTools-0.9.143.zip` containing only the manifest,
runtime Lua files, the Soulstone texture and the project's MIT license. Tests and tools are excluded. There are no bundled
libraries or external services. Targets Forever Interface 16001 / Lua 5.1.4.

## Validation

To compare the catalogue with cached recipe hotfixes, run
`python raid_teams/tests/recipe_costs.py <path-to-DBCache.bin>` from the workspace
root. The cache only covers changed records. Check the full profession tables
after a client build change.

From the workspace root:

```powershell
Get-ChildItem raid_teams/ForeverRaidTeams/*.lua | ForEach-Object { luac5.1 -p $_.FullName }
lua5.1 raid_teams/tests/network.lua
lua5.1 raid_teams/tests/assistants.lua
lua5.1 raid_teams/tests/ui.lua .reference commands
lua5.1 raid_teams/tests/ui.lua .reference statistics
lua5.1 raid_teams/tests/ui.lua .reference onboarding
lua5.1 raid_teams/tests/ui.lua .reference attendance
lua5.1 raid_teams/tests/profession_order.lua
lua5.1 raid_teams/tests/auto_professions.lua
lua5.1 raid_teams/tests/cooldowns.lua
lua5.1 raid_teams/tests/loot.lua
lua5.1 raid_teams/tests/ui.lua
lua5.1 raid_teams/tests/invites.lua
lua5.1 raid_teams/tests/groups.lua
lua5.1 guild_lookup/tests/run.lua .reference/CommunitiesMemberList.lua
lua5.1 guild_lookup/tests/run.lua .reference/CommunitiesMemberList.lua .reference/GuildRoster.lua
lua5.1 guild_lookup/tests/run.lua .reference/CommunitiesMemberList.lua .reference/GuildRoster.lua .reference/GuildRoster.xml .reference/GameDialogDefsMainline.lua
lua5.1 raid_teams/tests/ui.lua .reference window
lua5.1 raid_teams/tests/ui.lua .reference window-reverse
lua5.1 raid_teams/tests/ui.lua .reference roster
lua5.1 raid_teams/tests/ui.lua .reference professions
lua5.1 raid_teams/tests/ui.lua .reference guests
lua5.1 raid_teams/tests/ui.lua .reference armory
lua5.1 raid_teams/tests/ui.lua .reference presence
lua5.1 raid_teams/tests/ui.lua .reference leader
lua5.1 raid_teams/tests/ui.lua .reference raid_cooldowns
.\raid_teams\tests\install.ps1
```

Everyone must use 0.2.0 or newer for the 20-player protocol; 0.2.1 fixes adding,
editing and moving players when Forever supplies no realm name. Saved assignments in
positions 1-20 carry over. Old positions 21-40 are retained locally in the saved
records as a legacy backup, excluded from the visible plan and synchronization.
The update does not edit the SavedVariables file on disk during installation.

Tests simulate multiple addon clients, viewer/outsider forgery, fixed officer access,
concurrent writes, disconnects, stale updates, deletion, lost packets, throttling,
profile requests, full 80-position transfer, legacy overflow preservation,
bounded caches, one-click assignment, native dropdown editing, native scrollbar
browsing, icon selection, grab-point tracking across UI scales, target previews,
empty/occupied/stale drag drops, invite pacing, solo
formation, raid conversion, permission loss, cancellation, row bounds at different window sizes, window cleanup, and continued
Guild Lookup behavior. Passing `.reference` as the UI test's first argument uses
the downloaded Blizzard tab mixins for an additional native behavior check.
The two `window` runs also require Forever's `CommunitiesFrame.lua` and
`CommunitiesMemberList.lua` and `CommunitiesFrame.xml` in that directory. They exercise native display-mode,
validation, tab update and member-list methods with both addon load orders,
delayed guild metadata, first-open rows and icons, and native/custom transitions.
They also open Raid Rosters directly from the initial Chat view, model the chat
input's actual XML level and HIGH-strata scrollbar, check content coverage and
footer separation, and verify candidate capacity after resizing without tab cycling.
Both load orders also exercise raid-browser queries, refusal to initialize native
member rows or issue addon promotion calls, and the separate + assignment button
without clearing search. Name clicks and + both fill empty positions, skip full
groups and refuse to replace players when all 20 slots are occupied.
The roster checks refuse global native-menu extensions and cover addon-owned
right-click menus, self-only role editing, stale-menu
authorization, recycled identities, the native column-header layout, geometry
restoration, secret identities, cached lookup counts and active search metadata.
The `roster` test additionally uses the ColumnDisplay methods extracted unchanged
from Forever's `SharedUIPanelTemplates.lua` as `.reference/ColumnDisplay.lua`.
Network checks cover forged roles, cached relays and the 1,000-record role-ledger
transfer. Raid Tools checks cover incomplete aura scans, private replies,
legacy weapon reports, named group chat, silent checks and timeout cleanup.

These do not replace a live Forever test. First live check:

1. Install the same build on an officer/master and a regular member. Open both
   tabs; confirm the member sees the teams but cannot open the editor.
2. Rename a team and assign a player on the officer. Check the other client.
3. Request an online participant's spec, then test role icons and moving/swapping
   players by dragging between groups.
4. Close/reopen, reload the receiving client, and press Sync. Check removals and
   all four teams. Also navigate native chat, roster, guild info, and minimization.
5. Confirm an officer can edit and an ordinary member remains view-only, with
   no access dropdown visible.
6. With willing guildmates online, press Invite team from solo and an existing
   raid. Check the first join converts the party and the remaining invites send;
   also test Cancel and closing the tab.
7. After restarting with the combined addon, open an original guild row and change a
   rank as an authorized officer. Repeat after clearing a search and
   after opening a role menu. Confirm no blocked-action popup appears.

Live-client placement, native UI
integration during combat, and actual inter-client delivery still need that check.
Encounter signups and a calendar are not included.

## References

- [Forever CommunitiesFrame and native display modes](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Communities/CommunitiesFrame.lua)
- [Forever native tab layout](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Communities/CommunitiesFrame.xml)
- [Forever roster column geometry](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Communities/CommunitiesMemberList.xml)
- [Forever row initialization callbacks](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/Shared/Scroll/ScrollUtil.lua)
- [Forever unit-menu extension tags](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupShared.lua)
- [Forever native header layout and templates](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.lua)
- [Forever guild-bank opening sound](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_GuildBankUI/Mainline/Blizzard_GuildBankUI.lua)
- [Forever inventory-count API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)
- [Forever native protected rank callbacks](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Communities/GuildRoster.lua)
- [Forever addon-message API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua)
- [Forever specialization API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpecializationInfoDocumentation.lua)
- [Forever group invite/conversion API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua)
- [Forever native role icon names](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_FrameXMLUtil/CommunitiesUtil.lua)
- [Workspace setup](../SETUP.md)
