local addon = {}
assert(loadfile("raid_teams/ForeverRaidTeams/Model.lua"))("ForeverRaidTeams", addon)
addon.Core = {}
SlashCmdList = {}
assert(loadfile("raid_teams/ForeverRaidTeams/Commands.lua"))("ForeverRaidTeams", addon)
function CreateFrame()
    return {events = {}, scripts = {}, RegisterEvent = function(f, event) f.events[event] = true end,
        SetScript = function(f, event, callback) f.scripts[event] = callback end}
end
assert(loadfile("raid_teams/ForeverRaidTeams/Assistants.lua"))("ForeverRaidTeams", addon)
local A, M, checks = addon.Assistants, addon.Model, 0
local function check(v, why) checks = checks + 1; assert(v, why) end
local function fixture()
    local clock, timers, calls = 0, {}, {}
    local c = setmetatable({guild = "guild1", db = M.New(), me = {guid = "Player-1-SELF"}, allowed = true}, {__index = addon.Core})
    function c:CanEdit() return self.allowed end
    function c:Canonical(name) return type(name) == "string" and name ~= "" and name or nil end
    c.sync = {TeamAssistantRecord = function() end}
    local state = {raid = true, leader = true, entries = {
        {name = "Leader-Realm", rank = 2}, {name = "Officer-Realm", rank = 0},
        {name = "Guest-Other", rank = 0}, {name = "Unplanned-Realm", rank = 0}}}
    for i, e in ipairs(state.entries) do
        if i < 4 then assert(M.Edit(c.db, c.me.guid, 100 + i, e.name, 8, 4, 1)) end
    end
    local api = {available = function() return not state.noAPI end, state = function() return state end}
    api.promote = function(name)
        check(state.leader and state.raid and not state.blocked and not state.instance, "promotions require real raid leadership outside restrictions")
        if #calls > 0 then check(clock - calls[#calls].at >= 0.299, "multiple promotions are paced") end
        calls[#calls + 1] = {name = name, at = clock}
        if not state.noAck and not state.reject then
            for _, e in ipairs(state.entries) do if e.name == name then e.rank = 1 end end
        end
        return not state.reject
    end
    local function schedule(delay, fn)
        local t = {at = clock + delay, fn = fn}
        function t:Cancel() self.cancelled = true end
        timers[#timers + 1] = t; return t
    end
    local function advance(seconds)
        local finish, steps = clock + seconds, 0
        while true do
            local best, index
            for i, t in ipairs(timers) do
                if not t.cancelled and t.at <= finish and (not best or t.at < best.at) then best, index = t, i end
            end
            if not best then break end
            table.remove(timers, index); clock = best.at; best.fn(); steps = steps + 1
            assert(steps < 1000, "assistant scheduler loop")
        end
        clock = finish
    end
    return A.New(c, api, schedule, function() return clock end), c, state, calls, advance
end
local a, c, s, calls, advance = fixture()
check(c:SetTeamAssistant(1, "Officer-Realm", true) and c:SetTeamAssistant(1, "Guest-Other", true), "multiple assistants including guests can be saved")
check(not c:SetTeamAssistant(1, "Unplanned-Realm", true) and not c:SetTeamAssistant(5, "Officer-Realm", true), "only assigned team players can be designated")
c.allowed = false
check(not c:SetTeamAssistant(1, "Leader-Realm", true), "ordinary members cannot edit saved assistants")
c.allowed = true
local before = M.Digest(c.db)
a:Select(1); advance(3)
check(#calls == 2 and s.entries[2].rank == 1 and s.entries[3].rank == 1 and s.entries[4].rank == 0, "only the selected team's designated assistants are promoted")
check(not a.timer and a.run and M.Digest(c.db) == before, "completion is event-driven and never rewrites the roster")
a:Wake(); advance(3600)
check(#calls == 2 and not a.timer, "no repeated promotions or hourly idle timer")
s.entries[2].rank = 0; a:Wake(); advance(3)
check(#calls == 2 and a.status:find("manually demoted", 1, true), "manual demotion is respected and explained instead of being immediately undone")
local departed = table.remove(s.entries, 2); a:Wake(); advance(1)
s.entries[#s.entries + 1] = departed; a:Wake(); advance(1)
check(#calls == 3 and departed.rank == 1, "an assistant who leaves and rejoins is promoted again")
check(c:SetTeamAssistant(1, "Guest-Other", false) and not c:TeamAssistant(1, "Guest-Other") and s.entries[2].rank == 1,
    "clearing a saved designation keeps existing live raid permissions")
s.entries[#s.entries + 1] = {name = "Late-Realm", rank = 0}
assert(M.Edit(c.db, c.me.guid, 104, "Late-Realm", 8, 4, 1)); assert(c:SetTeamAssistant(1, "Late-Realm", true))
s.blocked = true; a:Wake(); advance(3)
check(#calls == 3 and a.run and not a.timer, "combat pauses without a polling timer")
s.blocked = false; a:Wake(); advance(1)
check(#calls == 4 and s.entries[#s.entries].rank == 1, "combat ending resumes against a fresh roster")
a:Select(2); s.entries[#s.entries].rank = 0; a:Wake(); advance(1)
check(#calls == 4, "selecting another team stops the old team's promotions")
a:Stop(); advance(2)
check(not a.timer and not a.run, "stop releases session state and timers")

for _, restriction in ipairs({"leader", "raid", "instance", "blocked", "unavailable", "noAPI"}) do
    a, c, s, calls, advance = fixture()
    assert(c:SetTeamAssistant(1, "Officer-Realm", true))
    s[restriction] = restriction ~= "leader" and restriction ~= "raid"
    a:Select(1); advance(3)
    check(#calls == 0 and not a.timer, restriction .. " prevents promotion without retry polling")
    s[restriction] = restriction == "leader" or restriction == "raid"
    c.allowed = false -- Actual raid leadership, not guild editing rank, grants permission.
    a:Wake(); advance(1)
    check(#calls == 1, "restored " .. restriction .. " wakes saved assignments even for a non-officer raid leader")
end
for _, failure in ipairs({"noAck", "reject"}) do
    a, c, s, calls, advance = fixture()
    assert(c:SetTeamAssistant(1, "Officer-Realm", true)); s[failure] = true
    a:Select(1); advance(4); a:Wake(); advance(4)
    check(#calls == 1 and not a.run and not a.timer, "failed " .. failure .. " stops instead of spamming the server")
end

a, c, s, calls, advance = fixture()
assert(c:SetTeamAssistant(1, "Officer-Realm", true)); s.unavailable = true
a:Select(1); advance(0.1); s.unavailable = false; advance(1)
check(#calls == 1 and s.entries[2].rank == 1 and not a.timer,
    "brief unreadable raid data recovers through bounded startup retries without needing another roster event")
a, c, s, calls, advance = fixture()
assert(c:SetTeamAssistant(1, "Officer-Realm", true)); s.unavailable = true
a:Select(1); advance(60)
check(#calls == 0 and not a.timer and a.status:find("readable", 1, true), "persistent unreadable data has a visible waiting status and no idle polling")
a, c, s, calls, advance = fixture()
assert(c:SetTeamAssistant(1, "Officer-Realm", true)); s.leader = false
a:Select(1); advance(0.1)
check(#calls == 0 and a.status:find("actual raid leader", 1, true), "assistant-only authority reports why promotions are waiting")
s.leader = true; a:LeadershipChanged(); advance(1)
check(#calls == 1 and s.entries[2].rank == 1, "becoming raid leader wakes saved assignments")
a, c, s, calls, advance = fixture()
assert(c:SetTeamAssistant(1, "Officer-Realm", true)); s.noAck = true
a:Select(1); advance(2.9)
check(#calls == 1 and a.run and a.run.pending, "slow acknowledgements are not treated as failure after only two seconds")
s.entries[2].rank = 1; advance(1)
check(a.run and not a.timer and a.status:find("checked", 1, true), "late native confirmation completes the watch without resending the promotion")
a, c, s, calls, advance = fixture()
assert(c:SetTeamAssistant(1, "Officer-Realm", true)); s.noAck = true
a:Select(1); advance(0.1); s.blocked = true; a:Pause(); advance(20)
check(a.run and a.run.pending and not a.timer, "combat pauses pending confirmation without polling")
s.blocked = false; a:Wake(); advance(0.1)
check(a.run and a.run.pending, "time spent in combat does not consume confirmation timeout")
s.entries[2].rank = 1; advance(0.3)
check(a.run and not a.timer and #calls == 1, "confirmation resumes from a fresh post-combat roster")
a, c, s, calls, advance = fixture()
assert(c:SetTeamAssistant(1, "Officer-Realm", true)); s.noAck = true
a:Select(1); advance(5)
check(not a.run and a.status:find("not confirmed", 1, true), "a failed promotion exposes its reason instead of stopping silently")
s.noAck = false
check(a:Apply(1), "the actual raid leader can explicitly reapply a failed watch")
advance(1)
check(#calls == 2 and s.entries[2].rank == 1, "explicit reapply starts a fresh verified attempt")
s.leader = false
check(not a:Apply(1) and #calls == 2, "explicit reapply cannot grant raid-leader powers to an assistant")
a, c, s, calls, advance = fixture()
assert(c:SetTeamAssistant(1, "Officer-Realm", true)); a:Select(1); c.guild = "other"; advance(1)
check(#calls == 0 and not a.run, "guild changes discard queued promotions")
a, c, s, calls, advance = fixture()
assert(c:SetTeamAssistant(1, "Leader-Realm", true)); a:Select(1); advance(1)
check(#calls == 0, "an actual raid leader never needs promotion to assistant")
s.raid = false; a:Wake(); advance(1)
check(not a.run, "raid disband releases the watch")
-- Twenty-name bound, duplicates and removal tombstones survive validated reload.
a, c, s, calls, advance = fixture()
for slot = 1, M.SLOTS do
    local name = "Member" .. slot
    assert(M.Edit(c.db, c.me.guid, 100 + slot, name, 8, 4, 1))
    assert(c:SetTeamAssistant(1, name, true))
end
local count = 0; for _ in pairs(c.db.teamAssistants) do count = count + 1 end
check(count == 20 and c:TeamAssistant(1, "Member20"), "all twenty slots can be assistants within bounded storage")
local saved = M.Load(c.db)
check(M.TeamAssistantDigest(saved) == M.TeamAssistantDigest(c.db) and saved.teamAssistants[101] ~= c.db.teamAssistants[101], "sanitized reload copies compact assistant records")
c.db.clock = 2000000000
check(not c:SetTeamAssistant(1, "Member1", false), "revision exhaustion refuses partial removals")
-- Exercise the shipped adapter, including exact cross-realm names and both
-- API namespaces, rather than only the injected state-machine contract.
a, c, s, calls, advance = fixture()
assert(c:SetTeamAssistant(1, "Officer-Realm", true))
local core, live, modern, legacy, seconds = addon.Core, addon.Assisting, {}, {}, 0
core.db, core.guild, core.Canonical = c.db, c.guild, c.Canonical
function InCombatLockdown() return s.blocked end
function IsInRaid() return s.raid end
function UnitIsGroupLeader() return s.leader end
function IsInGroup() return s.instance end
function GetNumGroupMembers() return #s.entries end
function GetRaidRosterInfo(index) local e = s.entries[index]; return e.name, e.rank end
function UnitFullName(token)
    local e = s.entries[tonumber(token:match("raid(%d+)"))]
    return e.name:match("^(.-)%-(.+)$")
end
function GetTime() return seconds end
C_Timer = {NewTimer = function() return {Cancel = function() end} end}
local function promote(log, name, exact)
    log[#log + 1] = {name, exact}
    for _, e in ipairs(s.entries) do if e.name == name then e.rank = 1 end end
end
C_PartyInfo = {PromoteToAssistant = function(name, exact) promote(modern, name, exact) end}
function PromoteToAssistant(name, exact) promote(legacy, name, exact) end
live:Select(1); live:Tick(); live:Stop()
check(#modern == 1 and #legacy == 0 and modern[1][1] == "Officer-Realm" and modern[1][2] == true,
    "live adapter prefers the modern API with exact canonical player-realm matching")
C_PartyInfo = nil; s.entries[2].rank = 0
live:Select(1); live:Tick(); live:Stop()
check(#legacy == 1 and legacy[1][1] == "Officer-Realm" and legacy[1][2] == true, "legacy API fallback keeps exact matching")
s.entries[2].rank = 1; live:Select(1); live:Tick(); s.entries[2].rank = 0; seconds = 1; live:Tick()
check(#legacy == 1, "pre-existing raid assistants are tracked so a later manual demotion is also respected")
live:AssignmentChanged(1, "Officer-Realm"); live:Tick(); live:Stop()
check(#legacy == 2, "an explicit new saved assignment permits promotion after a manual demotion")
check(live.events.events.PARTY_LEADER_CHANGED and live.events.events.PLAYER_ENTERING_WORLD,
    "the shipped watch subscribes to authority changes and instance exits")
local secret = {}
function issecretvalue(value) return rawequal(value, secret) end
GetRaidRosterInfo = function(index) return secret, s.entries[index].rank end
s.entries[2].rank = 0; live:Select(1); live:Tick(); live:Stop()
check(#legacy == 3 and legacy[3][1] == "Officer-Realm", "an unused secret roster name does not block readable raid-unit identities")
GetRaidRosterInfo = function(index) local e = s.entries[index]; return e.name, e.rank end
local fullName = UnitFullName
UnitFullName = function() return secret, secret end
s.entries[2].rank = 0; live:Select(1); live:Tick(); live:Stop()
check(#legacy == 4 and legacy[4][1] == "Officer-Realm", "public native roster names are a safe fallback when unit full names are unavailable")
UnitFullName = fullName
s.entries[2].name, s.entries[2].rank = "Officer", 0
UnitFullName = function(token)
    local e = s.entries[tonumber(token:match("raid(%d+)"))]
    if e.name == "Officer" then return "Officer", nil end
    return e.name:match("^(.-)%-(.+)$")
end
function UnitGUID(token) return token == "raid2" and "Player-1-OFFICER" or "Player-1-OTHER" end
function core:ResolveGuid(guid) if guid == "Player-1-OFFICER" then return {name = "Officer-Realm"} end end
local canonical = core.Canonical
function core:Canonical(name)
    if name == "Officer" then return "Officer-InferredRealm" end
    return canonical(self, name)
end
live:Select(1); live:Tick(); live:Stop()
check(#legacy == 5 and legacy[5][1] == "Officer" and s.entries[2].rank == 1,
    "GUID matching finds saved assistants while promotion preserves the exact native name instead of appending an inferred realm")
core.Canonical = canonical
UnitGUID, core.ResolveGuid, UnitFullName = nil, nil, fullName
s.entries[2].name = "Officer-Realm"
local reports = {}
DEFAULT_CHAT_FRAME = {AddMessage = function(_, message) reports[#reports + 1] = message end}
s.leader = false; SlashCmdList.CGTASSIST("apply 1")
check(#legacy == 5 and reports[#reports]:find("actual raid leader", 1, true), "the real retry command explains missing raid-leader authority")
s.leader, s.entries[2].rank = true, 0
SlashCmdList.CGTASSIST("apply 1"); live:Tick(); live:Stop()
check(#legacy == 6 and live.selectedTeam == 1, "the real retry command restarts the selected team's saved assignments")
GetRaidRosterInfo = function() return secret, secret end
live:Select(1); live:Tick(); live:Stop()
check(#legacy == 6, "secret roster ranks cannot be compared or passed to promotion APIs")
print(("PASS saved/live assistants: %d checks"):format(checks))
