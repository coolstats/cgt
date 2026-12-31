local addon = {}
assert(loadfile("raid_teams/ForeverRaidTeams/Model.lua"))("ForeverRaidTeams", addon)
addon.Core = {}
function CreateFrame() return {RegisterEvent = function() end, SetScript = function() end} end
assert(loadfile("raid_teams/ForeverRaidTeams/Groups.lua"))("ForeverRaidTeams", addon)
local G, M, checks = addon.Groups, addon.Model, 0
local function check(v, why) checks = checks + 1; assert(v, why) end
local function fixture(correct)
    local clock, timers, calls = 0, {}, {}
    local c = {guild = "guild1", db = M.New(), me = {guid = "Player-1-SELF"}, allowed = true, members = {}}
    function c:CanEdit() return self.allowed end
    function c:Resolve(name) return self.members[name] end
    local state = {canManage = true, raid = true, entries = {}}
    for i = 1, 20 do
        local name, guid = "Member" .. i, "Player-1-M" .. i
        c.members[name] = {name = name, guid = guid}
        assert(M.Edit(c.db, c.me.guid, 100 + i, name, 8, 3, 1))
        state.entries[i] = {index = i, guid = guid, group = correct and math.ceil(i / 5) or math.ceil(((i + 4) % 20 + 1) / 5)}
    end
    local function entry(index)
        for _, e in ipairs(state.entries) do if e.index == index then return e end end
        error("Stale raid index")
    end
    local api = {available = function() return not state.noAPI end, state = function() return state end}
    local function record(a, b)
        if #calls > 0 then check(clock - calls[#calls].at >= 0.199, "actions are paced") end
        calls[#calls + 1] = {a = a.guid, b = b and b.guid, at = clock}
        if state.reindex then
            for i, e in ipairs(state.entries) do e.index = #state.entries - i + 1 end
        end
    end
    api.move = function(index, group)
        local e, count = entry(index), 0
        for _, other in ipairs(state.entries) do if other.group == group then count = count + 1 end end
        check(count < 5, "a move never overfills a live subgroup")
        if not state.reject and not state.noAck then e.group = group end
        record(e)
        return not state.reject
    end
    api.swap = function(a, b)
        local x, y = entry(a), entry(b)
        if not state.reject and not state.noAck then x.group, y.group = y.group, x.group end
        record(x, y)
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
            assert(steps < 1000, "grouping scheduler loop")
        end
        clock = finish
    end
    return G.New(c, api, schedule, function() return clock end), c, state, calls, advance
end
local e, c, s, calls, advance = fixture()
local before = M.Digest(c.db)
check(e:Start(1), "start automatic grouping")
s.reindex = true; advance(8)
for i, row in ipairs(s.entries) do check(row.group == math.ceil(i / 5), "full-group cycles settle into their saved groups") end
check(#calls > 0 and #calls <= 20 and e.run and not e.timer, "completion keeps an event-only watch without an idle timer")
check(M.Digest(c.db) == before, "live grouping never rewrites the saved roster")
local count = #calls; advance(120); e:Wake(); advance(1)
check(#calls == count and not e.timer, "idle watches do not repeat already completed moves")
local weak = setmetatable({e.run}, {__mode = "v"})
e:Stop(); advance(1); collectgarbage("collect")
check(not e.run and not e.timer and not weak[1], "stop drops all session tables and pending work")

e, c, s, calls, advance = fixture(true)
for i = #s.entries, 3, -1 do table.remove(s.entries, i) end
assert(M.Edit(c.db, c.me.guid, 102, "", 0, 0, 0))
assert(M.Edit(c.db, c.me.guid, 141, "Member2", 8, 3, 1))
s.entries[2].group = 7
check(e:Start(1), "watch a partly formed raid")
advance(1); check(#calls == 0 and not e.timer, "a benched player already in the live raid stays untouched")
s.entries[#s.entries + 1] = {index = 3, guid = c.members.Member20.guid, group = 1}
e:Wake(); advance(1)
check(s.entries[3].group == 4 and #calls == 1, "a late join automatically moves into saved Group 4")
s.blocked = true; s.entries[3].group = 1; e:Wake(); advance(1)
check(#calls == 1 and e.run and not e.timer, "combat/restrictions pause all mutation and idle timers")
s.blocked = false; e:Wake(); advance(1)
check(s.entries[3].group == 4 and #calls == 2, "unblocking resumes against fresh raid data")
s.raid = false; e:Wake(); advance(1)
check(not e.run, "leaving the raid ends the controller")

e, c, s, calls, advance = fixture(true)
check(e:Start(1), "start a live plan watch")
advance(1)
M.Edit(c.db, c.me.guid, 101, "Member6", 8, 3, 1)
M.Edit(c.db, c.me.guid, 106, "Member1", 8, 3, 1)
e:PlanChanged(); advance(1)
check(s.entries[1].group == 2 and s.entries[6].group == 1, "saved roster edits automatically update live subgroup placement")

e, c, s, calls, advance = fixture(true)
s.entries[5].group, s.entries[6].group = 2, 8
s.entries[#s.entries + 1] = {guid = "Player-1-OUTSIDER", group = 1, index = 21}
check(e:Start(1), "handle an extra unplanned raid member")
advance(3)
check(s.entries[21].group == 1 and e.run and not e.timer and e.status:find("full", 1, true),
    "an unplanned player is left alone and a blocked destination waits without polling")
for _, call in ipairs(calls) do check(call.a ~= "Player-1-OUTSIDER" and call.b ~= "Player-1-OUTSIDER", "unplanned members never move") end

for _, reason in ipairs({"blocked", "instance", "permission", "editor", "noAPI"}) do
    e, c, s, calls, advance = fixture()
    if reason == "permission" then s.canManage = false elseif reason == "editor" then c.allowed = false else s[reason] = true end
    check(not e:Start(1) and not e.run and #calls == 0, "start gate: " .. reason)
end
for _, reason in ipairs({"permission", "editor", "guild", "character"}) do
    e, c, s, calls, advance = fixture()
    assert(e:Start(1))
    if reason == "permission" then s.canManage = false elseif reason == "editor" then c.allowed = false
    elseif reason == "guild" then c.guild = "other" else c.me = {guid = "Player-1-OTHER"} end
    advance(1)
    check(not e.run and #calls == 0, "active controller revalidates: " .. reason)
end
e, c, s, calls, advance = fixture()
s.reject = true; assert(e:Start(1)); advance(1)
check(#calls == 1 and not e.run and not e.timer, "a rejected API call stops immediately")
e, c, s, calls, advance = fixture()
s.noAck = true; assert(e:Start(1)); advance(3)
check(#calls == 1 and not e.run and not e.timer, "an unconfirmed swap times out without blindly repeating it")
e, c, s, calls, advance = fixture()
s.noAck = true; assert(e:Start(1)); advance(0.1)
local pendingSwap = e.run.pending
s.blocked = true; e:Wake(); advance(3)
check(#calls == 1 and e.run.pending == pendingSwap and not e.timer, "pausing preserves an unacknowledged swap instead of losing its identity")
s.blocked = false; e:Wake(); advance(1)
check(#calls == 1 and not e.run, "a pending swap is never blindly repeated after combat")
e, c, s, calls, advance = fixture()
s.unavailable = true; assert(e:Start(1)); advance(1)
check(#calls == 0 and e.run and not e.timer, "unreadable raid data has bounded retries and no movement")
s.unavailable = false; e:Wake(); advance(8)
check(#calls > 0 and not e.timer, "readable roster events recover the controller")
e, c, s, calls, advance = fixture()
M.Edit(c.db, c.me.guid, 102, "Member1", 8, 3, 1)
assert(e:Start(1)); advance(1)
check(#calls == 0 and not e.run, "duplicate planned players are rejected before live changes")
e, c, s, calls, advance = fixture()
s.raid = false; assert(e:Start(1)); advance(1)
check(#calls == 0 and not e.timer and e.run, "inviting from a party waits for raid conversion")
s.raid = true; e:Wake(); advance(8)
check(#calls > 0 and e.run and not e.timer, "raid conversion wakes automatic grouping")
e, c, s, calls, advance = fixture(true)
c.db.records = {}
M.Edit(c.db, c.me.guid, 116, "Guest Friend-OtherRealm", 1, 3, 0)
s.entries = {}
assert(e:Start(1)); advance(1)
check(e.run and not e.timer and #calls == 0, "a guest-only roster waits for its unknown player to arrive")
s.entries[1] = {guid = "Player-9-GUEST", name = "guest friend-otherrealm", index = 1, group = 1}
e:Wake(); advance(1)
check(s.entries[1].group == 4 and #calls == 1, "a guest joining later is matched case-insensitively by exact name and realm")
e, c, s, calls, advance = fixture(true)
c.db.records = {}
M.Edit(c.db, c.me.guid, 116, "Guest Friend-OtherRealm", 1, 3, 0)
s.entries = {{guid = "Player-9-WRONG", name = "Guest Friend-DifferentRealm", index = 1, group = 1}}
assert(e:Start(1)); advance(1)
check(#calls == 0 and s.entries[1].group == 1, "a same-name player on another realm is never mistaken for the planned guest")
print(("PASS automatic raid groups: %d checks"):format(checks))
