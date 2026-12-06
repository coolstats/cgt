# Cool Guild Tools — 0.9.18

One addon includes the guild search field, shared role/spec ledger, four raid
rosters and the Professions tab. The former Guild Lookup runtime is included in
the same manifest and private namespace. It no longer needs a separate addon.

**0.9.18 refreshes the package version and ZIP filename for CurseForge
resubmission.** Addon behavior remains the same as 0.9.17.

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
Guest-only rosters can wait for arrivals. Same-name players on different realms
are kept distinct. Class/spec/role are manual; guild-only profile/readiness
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
profession and readiness actions. Team editing remains officer/GM only.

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
all thirteen runtime files and the MIT license, and move the old `AddOns/GuildLookup` folder to a dated
workspace `.backups/GuildLookup-*` directory. No saved-data files are moved or
edited. Restart WoW afterwards. For manual installation, keep only the combined
`ForeverRaidTeams` folder enabled; remove the obsolete GuildLookup addon folder.

The **Professions tab** below Raid Rosters shares compact profession profiles.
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

**0.6.9** cooperates with Guild Lookup 1.4.0's secure-click experiment. Native
rows parked offscreen for member selection do not receive new role/spec widgets;
visible native decorations refresh after the viewport is restored. The raid
browser retains its addon-owned role/readiness menu and separate + assignment.

**0.6.6** anchors the panel to Blizzard's actual inset, whose bottom is at 26,
rather than the sidebar's 29. This closes the exposed strip above the normal
bottom bar while keeping the native footer controls visible and usable.
In the member browser, **click a name or + to add**, or **right-click for actions**.
Adding preserves the query and skips full groups. **0.6.8** removes the
failed Guild Lookup 1.3.0 native-row bridge: hovering/clicking a candidate never
scrolls or prepares Blizzard member rows. Right-click opens the shared-role/readiness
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
Role/readiness menus remain on addon-owned controls; native player menus and the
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

In the standard expanded guild roster, **Role** is a named, 44-pixel native-style
column between Level and Class. It anchors to the actual pooled header buttons,
at the bottom of their 60-pixel container. Native sorting IDs are preserved.
The **Team column is removed** from the default guild roster and search results;
team assignments remain saved and synchronized in Raid Rosters.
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
the live guild-member cache arrives. Protected or genuinely unavailable identities
show **?** without hiding or changing the column layout; an unset role is **-**.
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
4. Click a group header or an empty position, then click **+** beside a player in
   the adjacent guild list to add them immediately. Click the player's name for
   management actions. Search by name or class; online players
   appear first, with an Offline checkbox and a scrollbar for larger lists.
   Players already in the team are excluded. Search remains after adding;
   Enter adds a sole matching result and **x** clears the query.
5. Click an assigned player for an inspector alongside the groups. Native
   dropdowns set class/spec; icon buttons select tank, healer, or DPS. Changes
   save immediately. **Move...** chooses
   another group with room; **Remove** clears the assignment. There is no large
   player picker popup or separate Save step.
6. Use **Rename** for team names. Hover over assignments for full names, specs,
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

**Use player spec** requests that character's current class/spec from their
addon if they are online and applies the response. This requires an explicit
officer action; background reports never overwrite the plan. If the
player is offline, a previous cached report can be used. The cache holds at most
500 compact profiles per guild. If the client cannot determine a spec, the report
leaves it Unset. Feral role is left unset unless the player has an explicit group
role; it is not guessed to be tank or damage.

An online player without the addon cannot answer these requests. This first
version does not initiate inspection or use external character APIs.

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

## Asking about Onyxia readiness

Right-click a role icon, raid assignment or Guild Lookup search result and choose
**Ask Onyxia readiness**. The requested character's addon checks for a carried
**Drakefire Amulet (16309)**, excluding bank storage, and replies over hidden guild
addon messages. The result appears in your local chat and raid-panel status.
This checks the required carried item, rather than claiming to inspect another
player's quest history. Blizzard's [Forever raid overview](https://worldofwarcraft.blizzard.com/en-gb/news/24303009)
states that each player must carry the amulet to enter Onyxia's Lair.

Both players need 0.6.0 or newer. Offline players, older addon versions and an
unavailable inventory API produce **Unknown**, including an eight-second timeout.
Replies must come from the requested current guild member and match the request
nonce. Responses are rate limited, pending requests are cancelled on guild change
or logout, and no inventory report is saved permanently.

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

The build produces `dist/CoolGuildTools-0.9.18.zip` containing only the manifest
and twelve runtime Lua files, plus the project's MIT license. Tests and tools are excluded. There are no bundled
libraries or external services. Targets Forever Interface 16001 / Lua 5.1.4.

## Validation

From the workspace root:

```powershell
Get-ChildItem raid_teams/ForeverRaidTeams/*.lua | ForEach-Object { luac5.1 -p $_.FullName }
lua5.1 raid_teams/tests/network.lua
lua5.1 raid_teams/tests/profession_order.lua
lua5.1 raid_teams/tests/auto_professions.lua
lua5.1 raid_teams/tests/ui.lua
lua5.1 raid_teams/tests/invites.lua
lua5.1 raid_teams/tests/groups.lua
lua5.1 guild_lookup/tests/run.lua .reference/CommunitiesMemberList.lua
lua5.1 guild_lookup/tests/run.lua .reference/CommunitiesMemberList.lua .reference/GuildRoster.lua
lua5.1 raid_teams/tests/ui.lua .reference window
lua5.1 raid_teams/tests/ui.lua .reference window-reverse
lua5.1 raid_teams/tests/ui.lua .reference roster
lua5.1 raid_teams/tests/ui.lua .reference professions
lua5.1 raid_teams/tests/ui.lua .reference guests
lua5.1 raid_teams/tests/ui.lua .reference armory
lua5.1 raid_teams/tests/ui.lua .reference presence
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
Network checks cover forged roles, cached relays, the 1,000-record role-ledger
transfer, and authenticated/negative/unknown Onyxia replies with timeout cleanup.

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
   after opening a role/readiness menu. Confirm no blocked-action popup appears.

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
