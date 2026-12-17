local ctx = ...
local C, M, UI, cf = ctx.C, ctx.M, ctx.addon.UI, ctx.cf
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why) end
-- Menu logic can be exercised independently of native roster decoration.
local native = CommunitiesFrame; CommunitiesFrame = nil
assert(loadfile("raid_teams/ForeverRaidTeams/Roster.lua"))("ForeverRaidTeams", ctx.addon)
CommunitiesFrame = native
local R = ctx.addon.Roster
cf.SetDisplayMode = ctx.nativeGuard(cf.SetDisplayMode)
cf:SetDisplayMode(COMMUNITIES_FRAME_DISPLAY_MODES.ROSTER); cf:Show(); UI:OpenTeams()
local units = {player = {name = "Master", realm = "Realm", connected = true}}
local raid, size, restricted = false, 0, false
local reads = 0
IsInRaid = function() return raid end
GetNumGroupMembers = function() return size end
UnitFullName = function(unit)
    reads = reads + 1
    local entry = units[unit]
    return entry and entry.name, entry and entry.realm
end
UnitIsConnected = function(unit)
    local entry = units[unit]
    if entry then return entry.connected end
end
C_ChatInfo.InChatMessagingLockdown = function() return restricted end
local function event(name, unit) UI.presenceEvents.scripts.OnEvent(UI.presenceEvents, name, unit) end
assert(C:SaveSlot(1, 1, "Master", 1, 1, 2))
assert(C:SaveSlot(1, 2, "Sleeper", 5, 2, 2))
assert(C:SaveSlot(1, 3, "Outside Raider", 8, 4, 0, true))
assert(C:SaveSlot(1, 4, "Outside Raider-OtherRealm", 8, 4, 0, true))
check(UI:PlayerOnline("Master") == true and UI:PlayerOnline("Sleeper") == false,
    "guild members use their known online/offline roster state")
check(UI:PlayerOnline("Outside Raider") == nil and UI.rows[3].online:IsShown(),
    "an ungrouped guest has a visible unknown marker, not a false offline report")
check(UI.rows[1].online.color[2] > UI.rows[1].online.color[1]
    and UI.rows[2].online.color[1] == UI.rows[2].online.color[2]
    and UI.rows[3].online.color[1] > UI.rows[3].online.color[2], "online, offline and unknown markers are visually distinct")
check(not UI.rows[5].online:IsShown(), "empty slots have no presence marker")
units.party1 = {name = "Outside Raider", realm = "Realm", connected = true}; size = 2
UI.browser.search:SetText("Raider"); UI.browser.search:SetFocus()
local digest = M.Digest(C.db)
event("GROUP_ROSTER_UPDATE")
check(UI:PlayerOnline("Outside Raider") == true and UI:PlayerOnline("Outside Raider-OtherRealm") == nil,
    "party guests are matched by exact full name/realm")
check(UI.browser.search:GetText() == "Raider" and UI.browser.search.focus and M.Digest(C.db) == digest,
    "presence updates leave search, keyboard focus and assignments intact")
units.party1.connected = false; event("UNIT_CONNECTION", "party1")
check(UI:PlayerOnline("Outside Raider") == false and UI.rows[3].online.color[1] == UI.rows[3].online.color[2],
    "disconnect events update the guest marker immediately")
units.party1 = nil; size = 0; event("GROUP_ROSTER_UPDATE")
check(UI:PlayerOnline("Outside Raider") == nil, "leaving the live group clears guest presence instead of caching an offline guess")
raid, size = true, 2
units.raid1 = units.player
units.raid2 = {name = "Outside Raider", realm = "Realm", connected = true}
event("UNIT_NAME_UPDATE", "raid2")
check(UI:PlayerOnline("Outside Raider") == true, "raid member name resolution refreshes guest presence")
UI:BeginDrag(3)
check(UI.drag and UI.dragGhost.online:IsShown() and UI.dragGhost.online.color[2] > UI.dragGhost.online.color[1],
    "the drag preview includes the player's current status")
units.raid2.connected = false; event("UNIT_CONNECTION", "raid2")
check(UI.dragGhost.online.color[1] == UI.dragGhost.online.color[2], "an active drag preview also follows connection changes")
UI:CancelDrag()
local beforeReads = reads; event("UNIT_NAME_UPDATE", "target")
check(reads == beforeReads, "unrelated target/nameplate events do not rescan the group")
local secret = setmetatable({}, {__tostring = function() error("secret formatted") end, __index = function() error("secret indexed") end})
issecretvalue = function(value) return rawequal(value, secret) end
units.raid2.connected = secret; event("UNIT_CONNECTION", "raid2")
check(UI:PlayerOnline("Outside Raider") == nil, "secret connection values remain unknown")
units.raid2.connected = true; units.raid2.name = secret; event("GROUP_ROSTER_UPDATE")
check(UI:PlayerOnline("Outside Raider") == nil, "secret names are never inspected or matched")
units.raid2.name = "Outside Raider"
restricted = true; event("ADDON_RESTRICTION_STATE_CHANGED")
check(UI:PlayerOnline("Outside Raider") == nil and UI:PlayerOnline("Sleeper") == false,
    "restrictions drop live unit data while retaining known guild roster status")
restricted = false; event("ADDON_RESTRICTION_STATE_CHANGED")
check(UI:PlayerOnline("Outside Raider") == true, "live guest status recovers when restrictions lift")
local function description()
    local root = {items = {}}
    function root:CreateTitle(title) self.items[#self.items + 1] = {title = title} end
    function root:CreateButton(title, callback)
        local child = description(); child.title, child.callback = title, callback
        self.items[#self.items + 1] = child; return child
    end
    function root:CreateRadio(title, selected, callback)
        self.items[#self.items + 1] = {title = title, selected = selected, callback = callback}
    end
    return root
end
local lastMenu, whispered, count = nil, nil, 0
MenuUtil = {CreateContextMenu = function(_, callback) lastMenu = description(); callback(nil, lastMenu) end}
ChatFrameUtil = {SendTell = function(name) whispered = name; count = count + 1 end}
SendChatMessage = function() error("whisper actions must never send a message") end
local draft
ChatFrameUtil.SendTellWithMessage = function(name, message) whispered, draft = name, message end
check(R:Whisper("Master", "Hey, could you craft [Persuader] for me?") and whispered == C:Canonical("Master")
    and draft:find("Persuader"), "craft request opens the editable native composer")
UI.rows[3].scripts.OnClick(UI.rows[3], "RightButton")
check(lastMenu.items[2].title == "Whisper", "right-clicking an assigned player offers Whisper first")
lastMenu.items[2].callback()
check(whispered == "Outside Raider-Realm" and UI.browser.search:GetText() == "Raider" and M.Digest(C.db) == digest,
    "Whisper opens the named guest's composer without changing the query or roster")
local master = C.me; C.me = C:Resolve("Raider")
UI.rows[1].scripts.OnClick(UI.rows[1], "RightButton")
lastMenu.items[2].callback()
check(whispered == C:Canonical("Master") and not C:CanEdit(), "ordinary viewers can whisper without gaining edit permissions")
C.me = master
local remove
UI.rows[4].scripts.OnClick(UI.rows[4], "RightButton")
for _, item in ipairs(lastMenu.items) do if item.title == "Remove from team" then remove = item.callback end end
check(type(remove) == "function", "officers have a Remove from team option beside existing player actions")
assert(C:SaveSlot(1, 4, "Outside Raider-OtherRealm", 8, 4, 1, true)); remove()
check(C.db.records[104][3] ~= "", "a stale removal menu cannot delete an assignment changed since opening")
UI.rows[4].scripts.OnClick(UI.rows[4], "RightButton")
for _, item in ipairs(lastMenu.items) do if item.title == "Remove from team" then remove = item.callback end end
C.me = C:Resolve("Raider"); remove()
check(C.db.records[104][3] ~= "", "stale removal callbacks recheck officer permission")
UI.rows[4].scripts.OnClick(UI.rows[4], "RightButton")
local offered = false; for _, item in ipairs(lastMenu.items) do if item.title == "Remove from team" then offered = true end end
check(not offered, "viewers are never offered a roster removal action")
C.me = master; remove()
check(C.db.records[104][3] == "", "a valid right-click removal clears only the chosen team slot")
ChatFrameUtil = nil
ChatFrame_SendTell = function(name) whispered = name; count = count + 1 end
check(R:Whisper("Sleeper") and whispered == C:Canonical("Sleeper"), "legacy chat clients can open the same whisper composer")
local priorCount = count
restricted = true
check(not R:Whisper("Master") and count == priorCount, "a stale menu rechecks chat restrictions before opening a composer")
restricted = false
local stale = description(); R:AppendMenu(stale, "Outside Raider")
assert(C:RemoveSlot(1, 3)); stale.items[1].callback()
check(count == priorCount, "a removed guest's stale menu cannot target another player")
ChatFrame_SendTell = nil
check(not R:Whisper("Master"), "unavailable chat UI fails gracefully")
local frameCount = #ctx.frames
cf:Hide()
check(UI.livePresence == nil and next(UI.presenceEvents.events) == nil, "closing drops the temporary unit map and all presence subscriptions")
for i = 1, 30 do cf:Show(); UI:OpenTeams(); cf:Hide() end
check(#ctx.frames == frameCount and UI.livePresence == nil and next(UI.presenceEvents.events) == nil,
    "reopening reuses all presence controls and always cleans up")
for _, frame in ipairs(ctx.frames) do check(not frame.scripts.OnUpdate, "presence has no idle frame polling") end
print(("PASS player presence/whisper: %d checks"):format(checks))
