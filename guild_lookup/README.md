# Guild search in Cool Guild Tools

A small search field inside **Guild & Communities → Guild roster**, alongside
**Show Offline Members**. Targets Forever Interface **16001**. No libraries,
settings panel, saved variables or addon-message traffic of its own.

**Included in Cool Guild Tools 0.9.67.** All runtime files now live in
`raid_teams/ForeverRaidTeams/` and load from one manifest/private namespace.
Install only the combined addon; this directory retains documentation, tests and
forwarding build/install commands. A named Prof. column beside Role shows both
reported primary-profession icons in native and filtered results, with hover details.
Empty roles/professions show a green + for editable entries. The role control
opens the shared-role menu; the profession control opens that player's editor.
Officers/GM can edit everyone; other members can edit only themselves.

The **Team** column shows each initial in its team color in both views. A dash means
the member is outside all four teams. Search `no team`, `available` or
`unassigned` to find these members. Combine with other terms, for example
`healer no team`. Hover the role icon to see full team names.

**1.5.0 adds shared role and profession queries.** `heal` / `healer` / `healers`
and `healing` mean the Healer role; `tank` / `tanks` mean Tank; `dps` / `damage`
mean DPS. They use Forever Raid Rosters' role ledger, never a guess from class or
words in a name/note. Other words still narrow the result, e.g. `healer priest`.
Shared profession names and skill levels are searchable too (`alchemy 300`).
Metadata updates immediately re-filter active queries. Without the companion's
role data a role query returns no matches. Profession text is built only when a
term did not match the ordinary roster fields, avoiding work on role-only queries.

**The 1.4.0 secure-click path is confirmed working by the user.** The failed 1.3.0 implementation could
leave `memberInfo / GuildLookup` tainted while scrolling to native members and
moving their buttons. That implementation and the unshipped 1.3.1 two-click
handoff have been replaced.

Search stays filtered. One independent SecureActionButton forwards your physical
left/right click on the name area to a matching original Blizzard member row.
Blizzard's original handler creates its own details panel or player menu, notes
and rank dropdown. The addon never invokes those handlers or management APIs,
changes club selection, replaces the native provider or assigns member identity.
Role icons remain separate addon-owned controls.

When a matching native row is not rendered, only the native ScrollBox's geometry
is parked offscreen and enlarged in steps of **12 rows per frame**. The engine
does the native layout/initialization. Growth stops as soon as the requested row
exists. This starts on search, never on a normal guild-window open. Existing
native buttons retain their parent, position, scripts, alpha and bindings.
Native identity and club fields must pass live taint checks before the secure
button is enabled. If a click lands before preparation finishes, a chat message
reports the actual state instead of failing silently. `/guildlookup` reports
preparation/safety status, delivered secure clicks and the native panel audit.

This is a distinct implementation informed by Guildy's documented secure-pick
approach, written independently. The secure-click module is unchanged in 1.5.0.
Standalone Lua cannot reproduce the client's taint VM or establish real frame-time costs.

**J-to-roster defaulting remains suspended.** Blizzard owns club selection and
view mode. **Restart WoW after updating both addons**: Raid Rosters 0.7.0 adds a
Professions module. Existing roster assignments and role data are retained.

With **Forever Raid Rosters 0.7.0**, results also show the shared Role column
and assigned spec icons. Role-icon controls continue to open the addon-owned
role menu. The raid browser uses that menu on right-click;
it does not attempt native member selection on hover or click. While native rows
are parked for Guild Lookup, new role/spec widgets are not allocated for them.
The raid browser's names and + button add members to the next empty slot,
skipping full groups without resetting its separate query.

## Search

- Type a partial name, class, zone, guild rank, level, or public note.
- Use `heal`, `healer`, `tank` or `dps` to filter by the shared player role.
- Search reported professions and skills, e.g. `alchemy 300`.
- Multiple words must all match: `mage 60` or `paven warsong`.
- Case and common Latin-1 accents are ignored: `paven` finds `Páven`.
  Other writing systems remain literal; this is not full Unicode transliteration.
- Punctuation is literal. There are no Lua patterns or regular expressions.
- **Show Offline Members** controls whether offline players are included.
- Results retain native sorting. Click a name for Blizzard's member panel, or
  right-click its name area for the native menu. Query and result offset remain.
- The counter shows matches / currently eligible members. It hides when space is
  tight so the input can fit beside Blizzard's roster dropdown.
- Click **x** or press **Escape** to clear. **Enter** applies immediately and
  releases keyboard focus. Opening the roster does not take keyboard focus.

Search is available in the expanded guild roster. Switching guilds, opening a
different community, changing to chat or grouped professions, or closing the
roster clears the search. Invitations are omitted from active search results.

## Performance and cleanup

Typing uses one cancellable 60 ms timer. Clearing is immediate. The addon searches
the roster already provided by Blizzard; it does not fetch another copy or keep
a member cache. A temporary list of matching member references feeds reusable
addon-owned rows above the native list. Native member records and providers
are never modified. The input does not run native roster refreshes while typing.

Closing cancels the timer, drops the query/result tables, clears row references,
labels, text and focus, and hides the result layer. Temporary
strings and tables can then be reclaimed by WoW's garbage collector. The addon
does not force a full garbage collection, which could pause other addons.
WoW cannot destroy frames, so the small set of UI controls and hooks is retained
and reused. Blizzard continues to own its own roster data.

The offscreen native viewport returns to its original geometry on clear/close.
Preparation timers and secure click targets are dropped. Combat hides the pick
and clears both targets through a secure state driver; geometry restoration waits
until combat ends if necessary. The secure button is parented/anchored only to
UIParent so it does not make the addon result view protected.

Blizzard may retain additional member frames in its own pool after preparation.
Those frames cannot be destroyed by an addon. A large guild can therefore raise
the native pool's memory use, and native roster updates can cost more while its
viewport is enlarged. No native events are disabled in this test build. Real
memory/latency measurements remain part of the live test.

## Install

Install the combined **ForeverRaidTeams** folder (displayed as Cool Guild Tools) to:

```text
D:\World of Warcraft\_forever_\Interface\AddOns\ForeverRaidTeams
```

The final manifest path is `AddOns\ForeverRaidTeams\ForeverRaidTeams.toc`.
The installer backs up and retires the obsolete `AddOns\GuildLookup` directory,
preserving the existing saved database. Run from this workspace:

```powershell
.\guild_lookup\Install.ps1
```

Restart WoW and enable **Cool Guild Tools**. The separate Guild Lookup entry
is obsolete and must not load alongside the combined package.

## Validate and package

The installed Forever `Wow.exe` contains `Lua 5.1.4`; local `lua5.1.exe` and
`luac5.1.exe` also report 5.1.4. Validation uses that local interpreter/compiler,
not modern Lua syntax or compiled bytecode. The shipped addon is plain Lua.

From the workspace root:

```powershell
luac5.1 -p raid_teams/ForeverRaidTeams/Search.lua raid_teams/ForeverRaidTeams/Native.lua raid_teams/ForeverRaidTeams/GuildLookup.lua
lua5.1 guild_lookup/tests/run.lua
.\guild_lookup\Build.ps1
```

The forwarding build command produces the single CoolGuildTools ZIP with
twenty-two runtime files and the MIT license inside `ForeverRaidTeams/`. Tests and tools are excluded.

The test harness covers matching, rapid typing, sorting, live updates, incomplete
data, offline membership, layout, close/reopen, and garbage collection of search
tables. An optional first argument points to an unmodified Forever
`CommunitiesMemberList.lua` to run the same tests using Blizzard's actual
`RefreshListDisplay` method instead of the harness fixture:

```powershell
lua5.1 guild_lookup/tests/run.lua .reference/CommunitiesMemberList.lua
lua5.1 guild_lookup/tests/run.lua .reference/CommunitiesMemberList.lua .reference/GuildRoster.lua
lua5.1 guild_lookup/tests/run.lua .reference/CommunitiesMemberList.lua .reference/GuildRoster.lua .reference/GuildRoster.xml .reference/GameDialogDefsMainline.lua
```

Regression checks include chat lockdown, stale secret fields, refusing to pass a
secret class ID to a public API, leaving the native provider intact, result-list
scrolling after sorting, and refusing addon-origin native row scrolling,
member-details and native-menu initialization. Native mutation guards reject
calls from addon stacks even inside `securecallfunction`. The optional
second argument adds unmodified `GuildRoster.lua`: the test runs stock member
selection, details display and rank-dropdown callbacks with a stub rank setter.
Optional third and fourth arguments add the unmodified `GuildRoster.xml` and
Mainline `GameDialogDefs.lua` fixtures. These exercise the native Remove button,
confirmation text, cancellation, and confirmed removal with a stub guild-removal
API. No live guild operation is performed by these tests.
It also verifies role menus stay addon-owned. This models
those failure conditions; standalone Lua cannot reproduce the client's taint VM.
Interaction checks exercise stock SECURE_ACTIONS.click from an unmodified local
SecureTemplates.lua snapshot, stock member selection and rank callbacks, both
mouse buttons, retained search, simulated taint rejection, offscreen growth in
bounded steps, recycled targets, secret identities, close cleanup and secure
combat-state removal. Native scrolling is a test error. Geometry preparation is
modelled; actual taint flags and physical hit testing need the game.

These are simulated UI checks. In-game placement, player interactions, combat
behavior, and compatibility with other addons still need a live client check:

1. Open the guild roster; type a name and confirm only matches remain.
2. Search someone near the end of the guild list. Hover and left-click their
   name; confirm the original side panel appears while the query stays filtered.
   Run `/guildlookup`: check delivered secure clicks and clean native panel IDs,
   then test the stock rank dropdown. Right-click a result for the native menu.
   Also verify ordinary unfiltered promotions after clearing search.
3. Try an absent name, clear it, and verify the full list returns.
4. Close while typing, reopen, and confirm the search is empty.
5. Repeat in combat and switch between guild roster, chat, and other communities.

## Sources checked

- Research follow-up, 3 December 2026: temporary result tables are not themselves
  the protected-action failure. The original 1.0.0 package already reused native
  element references; 1.3.0 kept matching native member references in its own
  result array. Addon-driven native list initialization/binding is the problem
  observed in the client, not duplication of player records.
- [Guildy native member selection](https://github.com/svengabr/Guildy/blob/main/UI/Notes.lua)
  provides a distinct candidate: a UIParent-parented SecureActionButton forwards
  the physical click to an original native member row. The original row is not
  relocated to become an invisible mouse target. Its own native handler opens
  Blizzard's member panel, notes and rank menu. The 1.4.0 test build implements
  an independent version confirmed working by the user on 4 December 2026. Guildy's preparation keeps a native row
  for every member; its source and changelog document large-guild freezes and
  incremental growth/event throttling. Its approach needs memory/frame-time
  evaluation before adoption; do not copy the whole hidden-list strategy blindly.
- [RosterSearch implementation](https://github.com/wyler6/RosterSearch/blob/main/RosterSearch.lua)
  filters a replacement native provider while reusing original element records.
  This is the same broad approach as our initial build, so its description of
  working menus does not establish that protected rank changes remain clean.
- [Guild Roster Search author notes](https://www.curseforge.com/wow/addons/guild-roster-search)
  explicitly leave promotions to the unfiltered native roster and make result
  left-clicks inert. Its overlay is a deliberate limitation, not evidence that
  all possible secure native-click approaches are impossible.
- [Forever guild roster Lua](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Communities/CommunitiesMemberList.lua)
- [Forever guild roster XML](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Communities/CommunitiesMemberList.xml)
- [Forever member details and protected rank callbacks](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Communities/GuildRoster.lua)
- [Forever name-based guild actions and restriction metadata](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/GuildInfoDocumentation.lua)
- [Forever frame layout](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_Communities/CommunitiesFrame.xml)
- [Forever data provider](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_SharedXML/DataProvider.lua)
- [Atraeau development workspace and generated API reference](https://github.com/Atraeau/WoW-Addons)
- [Forever development guide](https://wowforeverguides.com/addons/developers)
- [Forever frame-script security API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/FrameScriptDocumentation.lua)
- [Forever chat-lockdown API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua)
- [ForeverMods Lua basics](https://www.forevermods.com/guides/wow-addon-lua-basics)

The HTTP item API namespaces in `SETUP.md` concern external Blizzard web services;
this addon uses the in-client guild roster and does not need those endpoints.
