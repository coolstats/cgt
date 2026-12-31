local addon = {}
assert(loadfile("raid_teams/ForeverRaidTeams/Model.lua"))("ForeverRaidTeams", addon)
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why or ("check " .. checks)) end
function CreateFrame() return {RegisterEvent = function() end, SetScript = function() end} end
addon.Core = {}
assert(loadfile("raid_teams/ForeverRaidTeams/Invites.lua"))("ForeverRaidTeams", addon)
local M, Invites = addon.Model, addon.Invites
local function fixture()
    local clock, timers, calls, converts = 0, {}, {}, 0
    local c = {guild = "guild1", db = M.New(), me = {name = "Self", guid = "Player-1-SELF"}, allowed = true, members = {}}
    function c:CanEdit() return self.allowed end
    function c:Resolve(name) return self.members[name] end
    c.members.Self = {name = "Self", guid = c.me.guid, online = true}
    for i = 1, 18 do c.members["Player" .. i] = {name = "Player" .. i, guid = "Player-1-G" .. i, online = i ~= 2} end
    local names = {[1] = "Self", [2] = "Player1", [3] = "Player2", [4] = "Player1"}
    for i = 5, 20 do names[i] = "Player" .. (i - 2) end
    for slot = 1, 20 do M.Edit(c.db, c.me.guid, 100 + slot, names[slot], 8, 4, 1) end
    assert(M.Edit(c.db, c.me.guid, 141, "BenchGuest", 8, 3, 1))
    local state = {raid = false, size = 1, capacity = 5, guids = {[c.me.guid] = true}, names = {Self = true},
        combat = false, instance = false, canInvite = true, canConvert = true}
    local api = {state = function() return state end,
        invite = function(name)
            calls[#calls + 1] = {name = name, at = clock}
            return not state.failInvite
        end,
        convert = function()
            converts = converts + 1
            if not state.delayConversion then state.raid, state.capacity = true, 40 end
            return not state.failConvert
        end}
    local function schedule(delay, callback)
        local timer = {at = clock + delay, callback = callback}
        function timer:Cancel() self.cancelled = true end
        timers[#timers + 1] = timer
        return timer
    end
    local engine = Invites.New(c, api, schedule, function() return clock end)
    local function advance(seconds)
        local stop = clock + seconds
        local steps = 0
        while true do
            local nextTimer, index
            for i, t in ipairs(timers) do
                if not t.cancelled and t.at <= stop and (not nextTimer or t.at < nextTimer.at) then nextTimer, index = t, i end
            end
            if not nextTimer then break end
            table.remove(timers, index); clock = nextTimer.at; nextTimer.callback()
            steps = steps + 1
            assert(steps < 10000, "invitation scheduler did not advance")
        end
        clock = stop
    end
    return engine, c, state, calls, advance, function() return converts end
end

local e, c, s, calls, advance, conversions = fixture()
check(e:Start(1), "start selected team")
check(#calls == 1 and calls[1].name == "Player1", "first online eligible player invited immediately")
check(#e.run.queue == 17 and e.run.skipped == 3, "self, offline and duplicate slots skipped")
check(not e:Start(1), "duplicate batch cannot start")
advance(5)
check(#calls == 4 and e.run ~= nil, "solo party stops at four pending invites")
s.size = 2; s.guids[c.members.Player1.guid] = true
e:Wake()
check(conversions() == 1 and s.raid, "first acceptance triggers normal raid conversion")
advance(25)
check(#calls == 17 and not e.run and not e.timer, "full eligible roster invited and timer released")
local seen = {}
for i, call in ipairs(calls) do
    check(not seen[call.name], "one invite per unique player")
    seen[call.name] = true
    if i > 1 then check(call.at - calls[i - 1].at >= 0.999, "invite pacing") end
end
check(e.status:find("17 invite attempts sent", 1, true), "summary counts sends rather than claiming joins")

e, c, s, calls, advance = fixture()
s.raid, s.size, s.capacity = true, 3, 40
s.guids[c.members.Player1.guid] = true
check(e:Start(1), "existing raid starts")
check(calls[1].name ~= "Player1" and e.run.skipped == 4, "already grouped duplicate assignments both skipped")
c.members.Player4.online = false
advance(25)
check(not e.run, "raid batch completes")
for _, call in ipairs(calls) do check(call.name ~= "Player4", "online status rechecked at send time") end

e, c, s, calls, advance = fixture()
check(e:Start(1), "cancellable batch starts")
local weak = setmetatable({e.run, e.run.queue, e.run.pending}, {__mode = "v"})
e:Stop("Cancelled")
advance(10); collectgarbage("collect")
check(#calls == 1 and not e.run and not e.timer, "cancel stops unsent invites")
check(not weak[1] and not weak[2] and not weak[3], "cancel releases temporary invite tables")

for _, reason in ipairs({"combat", "instance", "canInvite", "editor"}) do
    e, c, s, calls, advance = fixture()
    if reason == "canInvite" then s.canInvite = false elseif reason == "editor" then c.allowed = false else s[reason] = true end
    check(not e:Start(1) and #calls == 0 and not e.run, "start permission check: " .. reason)
end
for _, reason in ipairs({"combat", "canInvite", "editor", "guild"}) do
    e, c, s, calls, advance = fixture()
    e:Start(1)
    if reason == "combat" then s.combat = true elseif reason == "canInvite" then s.canInvite = false
    elseif reason == "editor" then c.allowed = false else c.guild = "other" end
    advance(2)
    check(#calls == 1 and not e.run, "active batch revalidates: " .. reason)
end

e, c, s, calls, advance = fixture()
e:Start(1); advance(70)
check(#calls == 4 and not e.run, "no acceptances time out without exceeding party capacity")
e, c, s, calls, advance = fixture()
s.size, s.canConvert = 2, false
e:Start(1)
check(#calls == 0 and not e.run, "party leader must convert before further invites")
e, c, s, calls, advance, conversions = fixture()
s.size, s.delayConversion = 2, true
e:Start(1); advance(35)
check(conversions() == 1 and #calls == 0 and not e.run, "native conversion confirmation is not bypassed")
e, c, s, calls, advance = fixture()
s.failInvite = true
e:Start(1)
check(not e.run and e.status:find("rejected", 1, true), "API errors stop cleanly")
e, c, s, calls, advance = fixture()
s.raid, s.size, s.capacity = true, 40, 40
check(not e:Start(1) and #calls == 0, "full raid rejects batch")

-- Even a one-player queue waits for acceptance and becomes a raid.
e, c, s, calls, advance, conversions = fixture()
c.db.records = {}
M.Edit(c.db, c.me.guid, 101, "Player1", 8, 4, 1)
e:Start(1); advance(2)
check(e.run and #calls == 1, "small team keeps formation active")
s.size = 2; s.guids[c.members.Player1.guid] = true
e:Wake(); advance(2)
check(not e.run and conversions() == 1, "small team converts after joining")
e, c, s, calls, advance, conversions = fixture()
c.db.records = {}
M.Edit(c.db, c.me.guid, 101, "Guest Friend-OtherRealm", 1, 3, 2)
M.Edit(c.db, c.me.guid, 102, "guest friend-otherrealm", 1, 3, 2)
check(e:Start(1) and #calls == 1 and calls[1].name == "Guest Friend-OtherRealm" and e.run.skipped == 1,
    "unknown guests are invited once by name, with case-insensitive duplicate suppression")
advance(2)
s.size = 2; s.names["guest friend-otherrealm"] = true
e:Wake(); advance(2)
check(not e.run and conversions() == 1, "a guest acceptance is recognized by name without a cached guild GUID")
e, c, s, calls, advance = fixture()
c.db.records = {}
M.Edit(c.db, c.me.guid, 101, "Visitor-Realm", 1, 3, 0)
s.names["visitor-realm"] = true
check(not e:Start(1) and #calls == 0, "an already grouped guest is skipped by canonical name")
e, c, s, calls, advance = fixture()
c.db.records = {}
M.Edit(c.db, c.me.guid, 101, "First Guest", 1, 3, 0)
M.Edit(c.db, c.me.guid, 102, "Removed Guest", 1, 3, 0)
assert(e:Start(1)); M.Edit(c.db, c.me.guid, 102, "", 0, 0, 0); advance(3)
check(#calls == 1, "removing a guest before their turn cancels that queued invitation")
e:Stop("Test finished")
print(("PASS invitation batching: %d checks"):format(checks))
