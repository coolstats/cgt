local addon = {}
assert(loadfile("raid_teams/ForeverRaidTeams/Model.lua"))("ForeverRaidTeams", addon)
assert(loadfile("raid_teams/ForeverRaidTeams/Sync.lua"))("ForeverRaidTeams", addon)
local M, Sync = addon.Model, addon.Sync
local checks = 0
local function check(value, why) checks = checks + 1; assert(value, why or ("check " .. checks)) end
local clock, tasks, packets, peers, delivered = 0, {}, {}, {}, {}
local roster = {
    {name = "Master-Realm", guid = "Player-1-00000001", rank = 0, classID = 1},
    {name = "Officer-Realm", guid = "Player-1-00000002", rank = 1, classID = 2},
    {name = "Raider-Realm", guid = "Player-1-00000003", rank = 4, classID = 8},
    {name = "Second-Realm", guid = "Player-1-00000004", rank = 1, classID = 5},
}
local function schedule(delay, callback)
    local timer = {at = clock + delay, callback = callback}
    function timer:Cancel() self.cancelled = true end
    tasks[#tasks + 1] = timer
    return timer
end
local function peer(index)
    local c = {guild = "12345", db = M.New(), me = roster[index], members = {}, status = "", online = true, changes = 0}
    for _, member in ipairs(roster) do c.members[member.name] = member end
    function c:Resolve(name) return self.members[name] end
    function c:ResolveGuid(guid)
        for _, member in pairs(self.members) do if member.guid == guid then return member end end
    end
    function c:CanEdit(member) member = member or self.me; return member and member.rank <= M.EDIT_RANK end
    function c:IsLeader() return self.me.rank == 0 end
    function c:Changed() self.changes = self.changes + 1 end
    function c:WallTime() return math.floor(1800000000 + clock) end
    function c:OwnProfile() return {self.me.classID, 2, 2} end
    function c:StoreProfile(name, p) self.db.profiles[name] = p end
    c.sync = Sync.New(c, function(prefix, text, channel)
        check(#text <= 255 and channel == "GUILD", "bounded hidden guild packets")
        if not c.online then return false end
        if c.failSends and c.failSends > 0 then c.failSends = c.failSends - 1; return false end
        if c.lastSend then check(clock - c.lastSend >= 0.149, "messages are paced, including snapshot loops") end
        c.lastSend = clock
        packets[#packets + 1] = {source = c, prefix = prefix, text = text, channel = channel}
        return true
    end, schedule, function() return clock end)
    peers[#peers + 1] = c
    return c
end
local function deliver()
    local pending = packets
    packets = {}
    for _, packet in ipairs(pending) do
        delivered[#delivered + 1] = packet
        if not packet.source.dropNext then
            for _, c in ipairs(peers) do
                if c.online then c.sync:Receive(packet.prefix, packet.text, packet.channel, packet.source.me.name) end
            end
        else packet.source.dropNext = nil end
    end
end
local function advance(seconds)
    local finish, steps = clock + seconds, 0
    deliver()
    while true do
        local earliest, index
        for i, timer in ipairs(tasks) do
            if not timer.cancelled and timer.at <= finish and (not earliest or timer.at < earliest.at) then earliest, index = timer, i end
        end
        if not earliest then break end
        table.remove(tasks, index)
        clock = earliest.at
        earliest.callback()
        deliver()
        steps = steps + 1
        assert(steps < 10000, "network scheduler loop")
    end
    clock = finish
    deliver()
end
local master, officer, viewer, second = peer(1), peer(2), peer(3), peer(4)
do
    local probe=Sync.New(master,function() return true end,schedule,function() return clock end)
    local twoBytes=string.char(195,169)
    check(probe:Enqueue(string.rep(twoBytes,127).."x"), "255 UTF-8 bytes fit")
    check(not probe:Enqueue(string.rep(twoBytes,128)), "256 UTF-8 bytes rejected")
    check(not probe:Enqueue("x"..string.char(0)), "embedded NUL rejected")
    probe:Stop()
end
local function edit(c, key, name, class, role, spec)
    local r = assert(M.Edit(c.db, c.me.guid, key, name, class, role, spec))
    c.sync:Record(key, r)
    return r
end
local function same(a, b) return M.Digest(a.db) == M.Digest(b.db) end
check(M.TeamName(master.db, 4) == "Team 4", "four default teams")
check(not M.ValidKey(121) and not M.ValidKey(99) and M.ValidKey(420), "20-player team/slot bounds")
check(not M.ValidRecord(101, {1, "Player-1-1", "Bad|name", 8, 4, 1}), "delimiter rejected")
check(not M.ValidRecord(101, {1, "Player-1-1", "A", 8, 99, 1}), "role bounds")
check(not M.ValidRecord(101, {1, "Player-1-1", "A", 8, 4, 4}), "spec bounds")
check(not M.ValidRecord(101, {1, "forged", "A", 8, 4, 1}), "stamp format")
local long = {2000000000, "Player-12345-123456789012345678901234567890", string.rep("n", 96), 11, 4, 3}
check(#M.RecordMessage("12345678901234567890", 420, long) <= 255, "worst bounded record fits one packet")

edit(master, 101, roster[3].name, 8, 4, 3)
advance(1)
check(same(master, viewer) and same(master, officer), "officer edits reach viewers")
local forged = {999, master.me.guid, "Forged-Realm", 8, 1, 1}
local before = M.Digest(master.db)
master.sync:Receive("ForeverTeams2", M.RecordMessage(master.guild, 102, forged), "GUILD", viewer.me.name)
master.sync:Receive("ForeverTeams2", M.RecordMessage(master.guild, 102, forged), "GUILD", "Outsider-Realm")
check(M.Digest(master.db) == before, "viewers and outsiders cannot forge officer records")
master.sync:Receive("ForeverTeams2", M.RecordMessage("wrong", 102, forged), "GUILD", officer.me.name)
master.sync:Receive("wrong", M.RecordMessage(master.guild, 102, forged), "GUILD", officer.me.name)
master.sync:Receive("ForeverTeams2", M.RecordMessage(master.guild, 102, forged), "WHISPER", officer.me.name)
check(M.Digest(master.db) == before, "prefix, guild and channel isolation")
master.sync:Receive("ForeverTeams2", string.rep("|", 256), "GUILD", officer.me.name)
master.sync:Receive("ForeverTeams2", "R|12345|nonsense", "GUILD", officer.me.name)
check(M.Digest(master.db) == before, "malformed input ignored")

-- Independent simultaneous edits survive and converge.
edit(master, 102, roster[2].name, 2, 2, 1)
edit(officer, 103, roster[1].name, 1, 1, 3)
advance(2)
check(same(master, officer) and same(master, viewer) and master.db.records[102] and master.db.records[103], "different-slot concurrent edits merge")
local a = edit(master, 104, roster[3].name, 8, 4, 1)
local b = edit(officer, 104, roster[4].name, 5, 2, 1)
advance(2)
check(same(master, officer) and master.db.records[104][2] == b[2], "same-slot tie resolves by author GUID")
check(not M.Merge(master.db, 104, a), "late stale update does not roll back winner")

-- A reconnecting viewer gets a compact snapshot, including deletion tombstones.
viewer.online = false
edit(master, 101, "", 0, 0, 0)
edit(officer, 201, roster[3].name, 8, 4, 2)
advance(2)
check(not same(master, viewer), "offline viewer retains an older saved copy")
viewer.online = true
viewer.sync:Hello(true)
advance(20)
check(same(master, viewer) and same(officer, viewer), "reconnect catches up")
check(viewer.db.records[101][3] == "", "snapshot carries deletion tombstones")
local stale = {1, roster[1].guid, roster[3].name, 8, 4, 3}
check(not M.Merge(viewer.db, 101, stale), "deleted player cannot be resurrected by old packets")

-- Access is fixed even if old clients keep sending policy changes.
local policy = "A|12345|500|" .. master.me.guid .. "|4"
viewer.sync:Receive("ForeverTeams2", policy, "GUILD", officer.me.name)
check(viewer.db.policy[3] == 1, "legacy officer policy ignored")
viewer.sync:Receive("ForeverTeams2", policy, "GUILD", master.me.name)
check(viewer.db.policy[3] == 1 and not viewer:CanEdit(), "legacy guild master grant cannot broaden editing")
viewer.sync:Receive("ForeverTeams2", "A|12345|501|" .. master.me.guid .. "|0", "GUILD", master.me.name)
check(not viewer:CanEdit() and viewer:CanEdit(roster[2]), "legacy policy cannot remove officer access")
local baseline = M.Digest(viewer.db)
viewer.sync:Receive("ForeverTeams2", M.RecordMessage("12345", 105, forged), "GUILD", viewer.me.name)
check(M.Digest(viewer.db) == baseline, "viewer cannot authorize itself")

-- Viewer profiles are self-only and do not modify planned roster assignments.
local oldSpec = master.db.records[201][6]
master.sync:Receive("ForeverTeams2", "P|12345|" .. viewer.me.name .. "|8|2|4", "GUILD", viewer.me.name)
check(master.db.profiles[viewer.me.name][2] == 2, "self-reported profile cached")
master.sync:Receive(M.PREFIX,"P|12345|"..viewer.me.name.."|8|3|4","GUILD",viewer.me.name)
check(master.db.profiles[viewer.me.name][2]==3, "rapid setup correction supersedes the login report")
check(master.db.records[201][6] == oldSpec, "profile does not overwrite officer planning")
master.sync:Receive("ForeverTeams2", "P|12345|" .. officer.me.name .. "|2|3|3", "GUILD", viewer.me.name)
check(master.db.profiles[officer.me.name] == nil, "cannot report another player's profile")
advance(3)
master.sync:Receive("ForeverTeams2", "P|12345|" .. viewer.me.name .. "|1|3|1", "GUILD", viewer.me.name)
check(master.db.profiles[viewer.me.name][1] == 8, "self-report class must match guild roster")
master.sync:RequestProfile(officer.me.name)
advance(3)
check(master.db.profiles[officer.me.name] ~= nil, "profile request triggers online addon response")

-- Offline editor can contribute historical records; a fresh snapshot reconciles.
second.online = false
edit(second, 301, roster[4].name, 5, 2, 2)
advance(6)
check(not master.db.records[301], "offline editor change is truly disconnected")
second.online = true
second.sync:Hello(true)
advance(30)
check(same(second, master) and same(master, viewer), "offline editor data converges after anti-entropy")

-- A dropped update is repaired by the next digest/snapshot exchange.
master.dropNext = true
edit(master, 401, roster[1].name, 1, 1, 3)
advance(20)
check(not same(master, viewer), "simulated dropped packet")
viewer.sync:Hello(true)
advance(30)
check(same(master, viewer), "digest repairs lost packets")

-- Send throttles are retried; stopping cancels all remaining network work.
master.failSends = 2
edit(master, 402, roster[2].name, 2, 2, 1)
advance(5)
check(same(master, viewer), "transient send throttle retries")
master.sync:Snapshot()
check(#master.sync.queue > 0, "snapshot is queued instead of burst-sent")
local queued = #packets
master.sync:Stop()
advance(5)
check(not master.sync.active and #master.sync.queue == 0 and not master.sync:Enqueue("H|12345|0"), "Stop clears and disables transport")

local clean = M.Load({records = {[101] = stale, [999] = forged, [102] = {"x"}}, policy = {1, "bad", 9}})
check(clean.records[101] and not clean.records[999] and not clean.records[102] and clean.policy[3] == 1, "saved-data validation")
local legacyAccess = M.Load({clock = 1000, policy = {1000, roster[1].guid, 9}, records = {[101] = stale}})
check(legacyAccess.policy[3] == 1 and legacyAccess.records[101] and legacyAccess.clock == 1000,
    "saved overrides ignored while roster and revision history preserved")
local profiles = {}
for i = 1, 800 do profiles["Player" .. i .. "-Realm"] = {8, 2, 4, 1800000000} end
local db = M.Load({profiles = profiles})
local count = 0
for _ in pairs(db.profiles) do count = count + 1 end
check(count == 500, "profile cache bounded on load")

-- Exercise the full four-team capacity, beyond the previous short snapshots.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, viewer = peer(1), peer(3)
for team = 1, 4 do
    M.Edit(master.db, master.me.guid, team * 100, "Raid " .. team, team == 1 and 14 or nil)
    for slot = 1, 20 do M.Edit(master.db, master.me.guid, team * 100 + slot, "Player" .. slot .. "-Realm", 8, 4, 3) end
end
master.sync:Snapshot()
check(#master.sync.queue == 84, "full database queues 84 records after begin packet")
local changed = M.Edit(master.db, master.me.guid, 420, "Updated-Realm", 8, 4, 1)
master.sync:Record(420, changed)
check(master.sync.queue[1].key == "r420", "live edit jumps ahead of snapshot backlog")
advance(30)
check(same(master, viewer) and viewer.db.records[420][3] == "Updated-Realm", "full snapshot converges including urgent replacement")
check(M.Count(viewer.db, 4) == 20 and #master.sync.queue == 0, "all 80 positions synchronize")
do
    check(M.TeamColor(viewer.db, 1).id == 14 and M.TeamColor(viewer.db, 2).id == 2,
        "color metadata and legacy uncolored names coexist in the normal snapshot")
    edit(master, 100, "Raid 1", 6); advance(1)
    check(same(master, viewer) and M.TeamColor(viewer.db, 1).id == 6 and M.TeamName(viewer.db, 1) == "Raid 1",
        "a color-only edit reaches viewers through the roster packet")
    local saved = M.Load(viewer.db)
    check(M.TeamColor(saved, 1).id == 6 and M.Digest(saved) == M.Digest(viewer.db),
        "reloading preserves color and roster digest")
    local header = master.db.records[100]
    for _, value in ipairs({-1, 17, 1.25, "unknown"}) do
        master.sync:Receive(M.PREFIX, M.RecordMessage(master.guild, 100, {999, roster[2].guid, "Bad", value}),
            "GUILD", roster[2].name)
    end
    master.sync:Receive(M.PREFIX, M.RecordMessage(master.guild, 100, {999, roster[3].guid, "Raid 1", 12}),
        "GUILD", viewer.me.name)
    check(master.db.records[100] == header and same(master, viewer), "invalid palette data and forged viewer edits are ignored")
end
local legacy = {50, roster[1].guid, "Legacy-Realm", 8, 4, 1}
local migrated = M.Load({records = {[121] = legacy, [101] = stale}})
check(migrated.records[121] and M.Count(migrated, 1) == 1, "old overflow retained locally and excluded from team count")
check(not M.Merge(migrated, 121, legacy) and not M.Edit(migrated, roster[1].guid, 121, "New-Realm", 8, 4, 1), "legacy positions reject new edits")
local activeOnly = M.Load({records = {[101] = stale}})
check(M.Digest(activeOnly) == M.Digest(migrated), "overflow is excluded from active sync digest")
-- Shared roles authenticate the current sender, including self-only writes.
local officer = peer(2)
local target = viewer.me.guid
local planDigest, planClock = M.Digest(master.db), master.db.clock
local own = {1, viewer.me.guid, 2}
check(M.MergeRole(viewer.db, target, own), "owner can create a role record")
viewer.sync:Role(target, own); advance(2)
check(master.db.roles[target][3] == 2 and officer.db.roles[target][3] == 2, "self role reaches all addon users")
check(M.Digest(master.db) == planDigest and master.db.clock == planClock, "self role has no write access to team records or their clock")
local beforeRole = M.RoleDigest(master.db)
master.sync:Receive(M.PREFIX, M.RoleMessage(master.guild, officer.me.guid, {99, viewer.me.guid, 1}), "GUILD", viewer.me.name)
master.sync:Receive(M.PREFIX, M.RoleMessage(master.guild, target, {99, officer.me.guid, 1}), "GUILD", viewer.me.name)
master.sync:Receive(M.PREFIX, M.RoleMessage(master.guild, "Player-9-99999999", own), "GUILD", officer.me.name)
master.sync:Receive(M.PREFIX, M.RoleMessage(master.guild, target, {99, viewer.me.guid, 9}), "GUILD", viewer.me.name)
master.sync:Receive(M.PREFIX, M.RoleMessage(master.guild, target, own), "WHISPER", officer.me.name)
check(M.RoleDigest(master.db) == beforeRole, "reject other-player forgery, author impersonation, outsiders, invalid roles and wrong channels")
local assigned = {2, officer.me.guid, 1}
M.MergeRole(officer.db, target, assigned); officer.sync:Role(target, assigned); advance(2)
check(master.db.roles[target][3] == 1 and viewer.db.roles[target][3] == 1, "officer can set another player's role")
own = {3, viewer.me.guid, 3}
M.MergeRole(viewer.db, target, own); viewer.sync:Role(target, own); advance(2)
check(master.db.roles[target][3] == 3, "owner can change their role after an officer assignment")
master.sync:Receive(M.PREFIX, M.RoleMessage(master.guild, target, assigned), "GUILD", officer.me.name)
check(master.db.roles[target][3] == 3, "stale officer relay cannot overwrite a newer role")
viewer.online = false
local late = peer(3)
late.sync:Hello(true); advance(22)
check(late.db.roles[target] and late.db.roles[target][3] == 3, "officer relays cached self-authored role to a fresh client")
for _, c in ipairs(peers) do c.online = false end
viewer.online = true
local reader = peer(1)
reader.sync:Hello(true); advance(22)
check(reader.db.roles[target] and reader.db.roles[target][3] == 3, "online non-officer can supply their own role without an editor")
local loadedRoles = M.Load({roles = {[target] = own, bad = {9, "bad", 9}}})
check(loadedRoles.roles[target] and not loadedRoles.roles.bad, "saved role ledger is validated")
check(M.TeamTag(M.New(), 1) == "1", "default team uses its number")
for _, pair in ipairs({{"Team Jump", "J"}, {"Team Boys - Amon", "B"}, {"Team America", "A"},
    {"Team Zebedy", "Z"}, {"Zebedy", "Z"}, {"  tEam   jump ", "J"}, {"Teamwork", "T"}, {"Team Élan", "É"}}) do
    M.Edit(loadedRoles, roster[1].guid, 100, pair[1])
    check(M.TeamTag(loadedRoles, 1) == pair[2], "team initial for " .. pair[1])
end

-- Stream a maximum-size role ledger without filling the bounded send queue.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, viewer = peer(1), peer(3)
for i = 1, 1000 do
    local member = {guid = ("Player-1-%08d"):format(1000 + i), name = "Member" .. i .. "-Realm", rank = 4}
    master.members[member.name], viewer.members[member.name] = member, member
    assert(M.MergeRole(master.db, member.guid, {1, master.me.guid, i % 4}))
end
master.sync:RoleSnapshot()
check(#master.sync.queue < 16, "large ledger snapshot streams instead of enqueueing all records")
advance(170)
check(M.RoleDigest(master.db) == M.RoleDigest(viewer.db) and not master.sync.roleSnapshot,
    "all 1000 role records converge through bounded paced transport")
check(#master.sync.queue == 0, "ledger transfer drains its queue")
local roleCount = 0
for _ in pairs(viewer.db.roles) do roleCount = roleCount + 1 end
check(roleCount == 1000 and not M.MergeRole(viewer.db, "Player-1-99999999", own), "role ledger is bounded")
local prof = {1, viewer:WallTime(), 171, 300, 182, 250, 150, 225, 300}
check(M.MergeProfession(viewer.db, viewer.me.guid, prof), "ordinary members can store their own profession profile")
local encoded = M.ProfessionMessage(viewer.guild, viewer.me.guid, prof)
check(#encoded <= 255 and #M.Split(encoded) == 12, "complete profession profile fits one bounded packet")
viewer.sync:ShareProfessions(); advance(3)
check(master.db.professions[viewer.me.guid][3] == 171, "self-published professions reach guildmates")
local forged = {100, viewer:WallTime() + 1, 164, 300, 202, 300, 0, 0, 0}
master.sync:Receive(M.PREFIX, M.ProfessionMessage(master.guild, master.me.guid, forged), "GUILD", roster[2].name)
check(master.db.professions[master.me.guid][3] == 164, "officers can publish another player's profession profile")
local allowedDigest = M.ProfessionDigest(master.db)
master.sync:Receive(M.PREFIX, M.ProfessionMessage(master.guild, master.me.guid, forged), "GUILD", viewer.me.name)
master.sync:Receive(M.PREFIX, M.ProfessionMessage(master.guild, "Player-9-99999999", forged), "GUILD", roster[2].name)
master.sync:Receive(M.PREFIX, M.ProfessionMessage(master.guild, viewer.me.guid, forged), "GUILD", "Outsider-Realm")
check(M.ProfessionDigest(master.db) == allowedDigest, "members cannot edit others; outsiders and absent subjects are rejected")
master.sync:Receive(M.PREFIX, M.ProfessionMessage("wrong-guild", viewer.me.guid, forged), "GUILD", viewer.me.name)
check(master.db.professions[viewer.me.guid][3] == 171, "profession updates cannot cross guilds")
local bad = {2, viewer:WallTime() + 1, 171, 300, 171, 300, 0, 0, 0}
check(not M.ValidProfession(viewer.me.guid, bad), "duplicate primary professions are rejected")
bad[5], bad[6] = 185, 301
check(not M.ValidProfession(viewer.me.guid, bad), "secondary professions cannot occupy primary slots and skills are bounded")
local loaded = M.Load(viewer.db)
check(loaded.professions[viewer.me.guid][4] == 300 and loaded.professions[viewer.me.guid] ~= prof,
    "profession profiles survive validated saved-data reload")
local bounded = M.New()
for i = 1, 1000 do bounded.professions[("Player-1-%08d"):format(i)] = prof end
check(not M.MergeProfession(bounded, "Player-1-99999999", prof), "profession cache has a hard 1000-record bound")
bounded.professions[viewer.me.guid] = bad
check(M.Load(bounded).professions[viewer.me.guid] == nil, "malformed saved profession profiles are discarded")
advance(11)
local newcomer = peer(2)
viewer.sync:Receive(M.PREFIX, "E|" .. viewer.guild, "GUILD", newcomer.me.name)
advance(3)
check(newcomer.db.professions[viewer.me.guid][3] == 171, "new users discover profiles from their actual owners")
local updated = {2, viewer:WallTime(), 164, 275, 202, 280, 0, 0, 0}
check(M.MergeProfession(viewer.db, viewer.me.guid, updated), "owners can change their primary professions")
viewer.dropNext = true; viewer.sync:ShareProfessions(); advance(2)
check(master.db.professions[viewer.me.guid][3] == 171, "a lost announcement leaves the prior cached report intact")
viewer.sync:Hello(true); advance(5)
check(master.db.professions[viewer.me.guid][3] == 164, "periodic/manual hello repairs a missed profession update")
check(not M.MergeProfession(master.db, viewer.me.guid, prof), "stale profession packets cannot overwrite a newer report")
local cleared = {3, viewer:WallTime(), 0, 0, 0, 0, 0, 0, 0}
assert(M.MergeProfession(viewer.db, viewer.me.guid, cleared)); viewer.sync:ShareProfessions(); advance(3)
check(M.ProfessionText(master.db.professions[viewer.me.guid]) == "", "clearing a profile is synchronized instead of resurrecting stale professions")

-- Officer edits and relays work while the subject is offline. Both authority
-- and current guild membership are rechecked when a queued packet is sent.
viewer.online = false
local edited = {4, master:WallTime(), 333, 300, 197, 200, 0, 0, 0}
assert(M.MergeProfession(master.db, viewer.me.guid, edited))
master.sync:ShareProfessions(viewer.me.guid); advance(3)
check(newcomer.db.professions[viewer.me.guid][3] == 333, "GM profession edits reach other guild users without the subject online")
advance(11)
local reconnect = peer(3)
reconnect.sync:Hello(true); advance(5)
check(reconnect.db.professions[viewer.me.guid][3] == 333, "discovery repairs offline-subject profiles through an officer's cache")
local lost = {5, master:WallTime(), 202, 275, 186, 250, 0, 0, 0}
assert(M.MergeProfession(master.db, viewer.me.guid, lost))
master.dropNext = true; master.sync:ShareProfessions(viewer.me.guid); advance(3)
check(reconnect.db.professions[viewer.me.guid][3] == 333, "a dropped officer edit leaves the previous report intact")
advance(11); reconnect.sync:Hello(false); advance(5)
check(reconnect.db.professions[viewer.me.guid][3] == 202, "periodic digest discovery repairs a lost officer edit")
local denied = {6, master:WallTime(), 164, 300, 0, 0, 0, 0, 0}
master.sync:Enqueue("E|" .. master.guild, "testcooldown")
master.sync:Enqueue(M.ProfessionMessage(master.guild, viewer.me.guid, denied), "demotion")
local oldRank = master.me.rank; master.me.rank = 4
advance(3); master.me.rank = oldRank
check(reconnect.db.professions[viewer.me.guid][3] == 202, "demotion prevents sending an already queued edit to another player")
local left, right = M.New(), M.New()
local a = {1, master:WallTime(), 171, 300, 182, 250, 0, 0, 0}
local b = {1, a[2], 164, 300, 202, 250, 0, 0, 0}
M.MergeProfession(left, viewer.me.guid, a); M.MergeProfession(left, viewer.me.guid, b)
M.MergeProfession(right, viewer.me.guid, b); M.MergeProfession(right, viewer.me.guid, a)
check(M.ProfessionDigest(left) == M.ProfessionDigest(right), "equal-time concurrent profession edits converge in either arrival order")
viewer.online = true
check(not viewer.sync.RequestOnyxia, "retired guild readiness requests are unavailable")

-- Maximum-size profession snapshots stream through the same bounded queue.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, viewer = peer(1), peer(3)
for i = 1, 1000 do
    local member = {guid = ("Player-1-%08d"):format(1000 + i), name = "Member" .. i .. "-Realm", rank = 4}
    master.members[member.name], viewer.members[member.name] = member, member
    assert(M.MergeProfession(master.db, member.guid, {1, master:WallTime(), 171, i % 301, 182, 250, 0, 0, 0}))
end
master.sync:ProfessionSnapshot()
check(#master.sync.queue < 16, "profession snapshot does not enqueue a thousand packets at once")
advance(170)
check(M.ProfessionDigest(master.db) == M.ProfessionDigest(viewer.db) and not master.sync.profSnapshot,
    "all 1000 cached profession profiles converge through paced transport")
check(#master.sync.queue == 0, "profession snapshot queue drains completely")
local guest = assert(M.Edit(master.db, master.me.guid, 101, "Guest Friend-OtherRealm", 1, 3, 2))
master.sync:Record(101, guest); advance(1)
check(viewer.db.records[101][3] == "Guest Friend-OtherRealm" and viewer.db.records[101][6] == 2,
    "officer-added guests sync through authenticated existing roster messages")
local protectedGuest = viewer.db.records[101]
viewer.sync:Receive(M.PREFIX, M.RecordMessage(viewer.guild, 101, {99999, viewer.me.guid, "Intruder-Realm", 1, 3, 0}), "GUILD", viewer.me.name)
master.sync:Receive(M.PREFIX, M.RecordMessage(master.guild, 101, {99999, viewer.me.guid, "Intruder-Realm", 1, 3, 0}), "GUILD", viewer.me.name)
check(viewer.db.records[101] == protectedGuest and master.db.records[101][3] == guest[3], "guest support does not grant ordinary members roster-write permission")
master.sync:Stop()
check(not master.sync.profSnapshot and not master.sync.profReplyTimer, "stop releases profession snapshot work")
-- Cooldown reports are owner-authenticated; trusted officers may relay cached
-- reports so an offline crafter remains discoverable by a newly joining client.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, officer, viewer = peer(1), peer(2), peer(3)
master.me.rank, officer.me.rank, viewer.me.rank = 0, 1, 4
local cd = {1, viewer:WallTime(), viewer:WallTime() + 7200, 0, -2}
check(M.MergeCooldown(viewer.db, viewer.me.guid, cd), "a valid compact cooldown report is accepted")
viewer.sync:ShareCooldowns(); advance(3)
check(master.db.cooldowns[viewer.me.guid][3] == cd[3] and officer.db.cooldowns[viewer.me.guid][4] == 0,
    "an ordinary member's own cooldowns reach other clients")
local forgedCD = {1000, viewer:WallTime(), 0, 0, 0}
master.sync:Receive(M.PREFIX, M.CooldownMessage(master.guild, master.me.guid, forgedCD), "GUILD", viewer.me.name)
check(master.db.cooldowns[master.me.guid] == nil, "ordinary members cannot forge somebody else's cooldowns")
local originalCD = master.db.cooldowns[viewer.me.guid]
master.sync:Receive(M.PREFIX, M.CooldownMessage("other", viewer.me.guid, forgedCD), "GUILD", viewer.me.name)
master.sync:Receive(M.PREFIX, M.CooldownMessage(master.guild, viewer.me.guid, forgedCD), "WHISPER", viewer.me.name)
master.sync:Receive(M.PREFIX, M.CooldownMessage(master.guild, viewer.me.guid, forgedCD), "GUILD", "Unknown-Realm")
check(master.db.cooldowns[viewer.me.guid] == originalCD, "cooldown packets reject wrong guilds, channels and outsiders")
check(not M.MergeCooldown(master.db, viewer.me.guid, {999, viewer:WallTime() + 301, 0, 0, 0}, viewer:WallTime()),
    "a future timestamp cannot poison the ledger")
check(not M.ValidCooldown(viewer.me.guid, {1, viewer:WallTime(), -3, 0, 0})
    and not M.ValidCooldown(viewer.me.guid, {1, viewer:WallTime(), viewer:WallTime() + 2678401, 0, 0}),
    "cooldown states and maximum expiry horizons are bounded")
local loadedCooldowns = M.Load(master.db)
check(loadedCooldowns.cooldowns[viewer.me.guid][3] == cd[3]
    and loadedCooldowns.cooldowns[viewer.me.guid] ~= originalCD, "saved cooldowns reload as validated independent records")
viewer.online = false
advance(11)
local cdNewcomer = peer(4)
cdNewcomer.sync:Hello(true); advance(8)
check(cdNewcomer.db.cooldowns[viewer.me.guid][3] == cd[3], "an officer cache supplies offline cooldowns to a new client")
viewer.online = true
local newerCD = {2, viewer:WallTime(), 0, -1, -2}
assert(M.MergeCooldown(viewer.db, viewer.me.guid, newerCD))
viewer.dropNext = true; viewer.sync:ShareCooldowns(); advance(2)
check(master.db.cooldowns[viewer.me.guid][3] == cd[3], "a dropped cooldown announcement leaves the prior cached report")
advance(11); master.sync:Hello(true); advance(8)
check(master.db.cooldowns[viewer.me.guid][3] == 0 and master.db.cooldowns[viewer.me.guid][4] == -1,
    "digest discovery repairs a lost report and preserves Unknown separately from Ready")
local nowCD = viewer:WallTime()
check(M.CooldownState(newerCD, 1, nowCD, true) == "ready", "a fresh online report can be Ready")
check(M.CooldownState(newerCD, 1, nowCD, false) == "estimated"
    and M.CooldownState(newerCD, 1, nowCD + 7201, true) == "estimated",
    "offline or stale ready reports are only estimates")
check(M.CooldownState(newerCD, 2, nowCD, true) == "unknown"
    and M.CooldownState(newerCD, 3, nowCD, true) == "unavailable", "Unknown and unlearned services never appear Ready")
for i = 1, 999 do
    local member = {guid = ("Player-1-%08d"):format(10000 + i), name = "Crafter" .. i .. "-Realm", rank = 4}
    for _, c in ipairs(peers) do c.members[member.name] = member end
    assert(M.MergeCooldown(master.db, member.guid, {1, master:WallTime(), 0, -2, -1}))
end
check(not M.MergeCooldown(master.db, "Player-1-99999999", {1, master:WallTime(), 0, 0, 0}), "cooldown storage is bounded to 1000 players")
master.sync:CooldownSnapshot()
check(#master.sync.queue < 16, "cooldown catch-up streams through the bounded queue")
advance(170)
check(M.CooldownDigest(master.db) == M.CooldownDigest(viewer.db)
    and not master.sync.cooldownSnapshot and #master.sync.queue == 0, "1000 cooldown reports converge without burst sending")
master.sync:ScheduleCooldowns(); master.sync:Stop()
check(not master.sync.cooldownSnapshot and not master.sync.cooldownReplyTimer, "stopping sync releases cooldown snapshots and timers")
-- Independent schedule records retain the old roster digest/protocol while
-- converging officer edits and clear tombstones through automatic discovery.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, officer, viewer = peer(1), peer(2), peer(3)
master.me.rank, officer.me.rank, viewer.me.rank = 0, 1, 4
local beforeScheduleDigest = M.Digest(master.db)
local schedule1 = {1, master.me.guid, 5, 1230}
check(M.MergeSchedule(master.db, 1, schedule1), "a valid officer schedule is stored independently")
master.sync:ScheduleRecord(1, schedule1); advance(3)
check(viewer.db.schedules[1][3] == 5 and M.ScheduleText(viewer.db, 1) == "Mon/Wed 20:30 CET", "days and CET time reach viewing clients")
check(M.Digest(master.db) == beforeScheduleDigest, "schedule records do not change the legacy roster digest")
local initialSchedule = viewer.db.schedules[1]
viewer.sync:Receive(M.PREFIX, M.ScheduleMessage(viewer.guild, 1, {999, viewer.me.guid, 127, 0}), "GUILD", viewer.me.name)
master.sync:Receive(M.PREFIX, M.ScheduleMessage(master.guild, 1, {999, viewer.me.guid, 127, 0}), "GUILD", viewer.me.name)
check(viewer.db.schedules[1] == initialSchedule and master.db.schedules[1][3] == 5, "ordinary members cannot edit a schedule")
check(not M.ValidSchedule(5, schedule1) and not M.ValidSchedule(1, {2, master.me.guid, 128, 0})
    and not M.ValidSchedule(1, {2, master.me.guid, 0, 1200}) and not M.ValidSchedule(1, {2, master.me.guid, 1, 1440}),
    "schedule bounds reject unknown teams, invalid day masks and invalid times")
local reloadedSchedules = M.Load(master.db)
check(reloadedSchedules.schedules[1] ~= master.db.schedules[1] and reloadedSchedules.clock == 1, "schedule data survives validated saved-variable reloads")
viewer.online = false
local concurrent = {2, officer.me.guid, 2, 1140}
assert(M.MergeSchedule(officer.db, 1, concurrent)); officer.sync:ScheduleRecord(1, concurrent); advance(3)
check(master.db.schedules[1][4] == 1140, "an authorized second officer's newer schedule wins")
viewer.online = true; advance(11); viewer.sync:Hello(true); advance(8)
check(M.ScheduleDigest(viewer.db) == M.ScheduleDigest(master.db), "automatic discovery catches up an offline viewer without a Sync button")
local clear = {3, master.me.guid, 0, 0}
assert(M.MergeSchedule(master.db, 1, clear)); master.sync:ScheduleRecord(1, clear); advance(3)
check(viewer.db.schedules[1][3] == 0 and not M.MergeSchedule(viewer.db, 1, concurrent), "cleared raid times cannot reappear from stale caches")
check(M.ScheduleText(viewer.db, 1) == "Raid time not set", "cleared schedules have a readable empty state")
local equalA, equalB = {4, master.me.guid, 1, 0}, {4, officer.me.guid, 127, 1439}
assert(M.MergeSchedule(master.db, 2, equalA)); assert(M.MergeSchedule(officer.db, 2, equalB))
master.sync:ScheduleRecord(2, equalA); officer.sync:ScheduleRecord(2, equalB); advance(4)
check(M.ScheduleDigest(master.db) == M.ScheduleDigest(viewer.db) and M.ScheduleDigest(master.db) == M.ScheduleDigest(officer.db)
    and M.ScheduleText(master.db, 2) == "Daily 23:59 CET", "equal-revision concurrent edits converge deterministically")
local schedulesBefore = viewer.db.schedules[2]
viewer.sync:Receive(M.PREFIX, M.ScheduleMessage("wrong", 2, {999, master.me.guid, 1, 1}), "GUILD", master.me.name)
viewer.sync:Receive(M.PREFIX, M.ScheduleMessage(viewer.guild, 2, {999, master.me.guid, 1, 1}), "WHISPER", master.me.name)
check(viewer.db.schedules[2] == schedulesBefore, "schedule updates authenticate both guild and channel")
master.sync:ScheduleSchedules(); master.sync:Stop()
check(not master.sync.scheduleReplyTimer, "stopping sync cancels delayed schedule replies")
-- One versioned leader register per team makes concurrent officer decisions
-- converge to exactly one name without touching native group leadership.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, officer, viewer = peer(1), peer(2), peer(3)
master.me.rank, officer.me.rank, viewer.me.rank = 0, 1, 4
local oldRosterDigest = M.Digest(master.db)
local firstLeader = {1, master.me.guid, "Master-Realm"}
assert(M.MergeTeamLeader(master.db, 1, firstLeader)); master.sync:TeamLeaderRecord(1, firstLeader); advance(3)
check(viewer.db.teamLeaders[1][3] == "Master-Realm" and M.Digest(master.db) == oldRosterDigest,
    "an officer's leader assignment reaches viewers without changing the old roster digest")
local protectedLeader = master.db.teamLeaders[1]
master.sync:Receive(M.PREFIX, M.TeamLeaderMessage(master.guild, 1, {999, viewer.me.guid, "Raider-Realm"}), "GUILD", viewer.me.name)
check(master.db.teamLeaders[1] == protectedLeader, "ordinary guild members cannot forge team-leader assignments")
viewer.sync:Receive(M.PREFIX, M.TeamLeaderMessage("wrong", 1, {999, master.me.guid, "Raider-Realm"}), "GUILD", master.me.name)
viewer.sync:Receive(M.PREFIX, M.TeamLeaderMessage(viewer.guild, 1, {999, master.me.guid, "Raider-Realm"}), "WHISPER", master.me.name)
check(viewer.db.teamLeaders[1][3] == "Master-Realm", "team leader packets require the current guild and guild channel")
check(not M.ValidTeamLeader(5, firstLeader) and not M.ValidTeamLeader(1, {2, master.me.guid, "bad|name"})
    and not M.ValidTeamLeader(1, {2, "bad-guid", "Master-Realm"}), "leader records reject invalid teams, authors and names")
viewer.online = false
local update = {2, officer.me.guid, "Officer-Realm"}
assert(M.MergeTeamLeader(officer.db, 1, update)); officer.sync:TeamLeaderRecord(1, update); advance(3)
viewer.online = true; advance(11); viewer.sync:Hello(true); advance(8)
check(M.TeamLeaderDigest(viewer.db) == M.TeamLeaderDigest(master.db)
    and viewer.db.teamLeaders[1][3] == "Officer-Realm", "automatic discovery supplies offline leader updates from an officer cache")
local a, b = {3, master.me.guid, "Master-Realm"}, {3, officer.me.guid, "Officer-Realm"}
assert(M.MergeTeamLeader(master.db, 1, a)); assert(M.MergeTeamLeader(officer.db, 1, b))
master.sync:TeamLeaderRecord(1, a); officer.sync:TeamLeaderRecord(1, b); advance(4)
check(M.TeamLeaderDigest(master.db) == M.TeamLeaderDigest(officer.db)
    and M.TeamLeaderDigest(master.db) == M.TeamLeaderDigest(viewer.db), "simultaneous officer edits converge to one leader per team")
local clear = {4, master.me.guid, ""}
assert(M.MergeTeamLeader(master.db, 1, clear)); master.sync:TeamLeaderRecord(1, clear); advance(3)
check(viewer.db.teamLeaders[1][3] == "" and not M.MergeTeamLeader(viewer.db, 1, b), "old snapshots cannot resurrect a cleared crown")
assert(M.MergeTeamLeader(master.db, 2, {5, master.me.guid, "Guest Friend-Other"}))
local reloaded = M.Load(master.db)
check(reloaded.teamLeaders[2][3] == "Guest Friend-Other" and reloaded.teamLeaders[2] ~= master.db.teamLeaders[2]
    and reloaded.clock == 5, "compact per-team leaders including guests survive sanitized saved-data reloads")
master.sync:Enqueue("H|" .. master.guild .. "|" .. M.Digest(master.db), "blocker")
master.sync:TeamLeaderRecord(2, master.db.teamLeaders[2]); master.me.rank = 4; advance(3)
check(not viewer.db.teamLeaders[2], "queued team-leader writes recheck officer permission before sending")
master.me.rank = 0; master.sync:ScheduleTeamLeaders(); master.sync:Stop()
check(not master.sync.teamLeaderReplyTimer, "stopping sync cancels pending leader-cache replies")
-- Assistants use their own bounded, independently reconciled name registers.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, officer, viewer = peer(1), peer(2), peer(3)
master.me.rank, officer.me.rank, viewer.me.rank = 0, 1, 4
local legacyDigest = M.Digest(master.db)
local assistant = {1, master.me.guid, "Guest-Other"}
assert(M.MergeTeamAssistant(master.db, 101, assistant)); master.sync:TeamAssistantRecord(101, assistant); advance(3)
check(viewer.db.teamAssistants[101][3] == "Guest-Other" and M.Digest(master.db) == legacyDigest,
    "officer assistant designations sync to everyone without changing legacy roster digests")
local protected = master.db.teamAssistants[101]
master.sync:Receive(M.PREFIX, M.TeamAssistantMessage(master.guild, 101, {999, viewer.me.guid, "Raider-Realm"}), "GUILD", viewer.me.name)
viewer.sync:Receive(M.PREFIX, M.TeamAssistantMessage("wrong", 101, {999, master.me.guid, "Raider-Realm"}), "GUILD", master.me.name)
viewer.sync:Receive(M.PREFIX, M.TeamAssistantMessage(viewer.guild, 101, {999, master.me.guid, "Raider-Realm"}), "WHISPER", master.me.name)
check(master.db.teamAssistants[101] == protected and viewer.db.teamAssistants[101][3] == "Guest-Other",
    "assistant edits authenticate officer rank, guild and channel")
check(not M.ValidTeamAssistant(100, assistant) and not M.ValidTeamAssistant(421, assistant)
    and not M.ValidTeamAssistant(101, {1, "bad", "Name"}) and not M.ValidTeamAssistant(101, {1, master.me.guid, "bad|name"}),
    "assistant data rejects invalid buckets and malformed stamps/names")
viewer.online = false
local newer = {2, officer.me.guid, "Officer-Realm"}
assert(M.MergeTeamAssistant(officer.db, 102, newer)); officer.sync:TeamAssistantRecord(102, newer); advance(3)
viewer.online = true; advance(16); viewer.sync:Hello(true); advance(10)
check(M.TeamAssistantDigest(viewer.db) == M.TeamAssistantDigest(master.db)
    and viewer.db.teamAssistants[102][3] == "Officer-Realm", "automatic discovery catches up assistant assignments after being offline")
local first, second = {3, master.me.guid, "Master-Realm"}, {3, officer.me.guid, "Officer-Realm"}
assert(M.MergeTeamAssistant(master.db, 103, first)); assert(M.MergeTeamAssistant(officer.db, 103, second))
master.sync:TeamAssistantRecord(103, first); officer.sync:TeamAssistantRecord(103, second); advance(4)
check(M.TeamAssistantDigest(master.db) == M.TeamAssistantDigest(viewer.db)
    and M.TeamAssistantDigest(master.db) == M.TeamAssistantDigest(officer.db), "simultaneous assistant edits converge deterministically")
local removed = {4, master.me.guid, ""}
assert(M.MergeTeamAssistant(master.db, 103, removed)); master.sync:TeamAssistantRecord(103, removed); advance(3)
check(viewer.db.teamAssistants[103][3] == "" and not M.MergeTeamAssistant(viewer.db, 103, second), "stale assistant caches cannot undo a removal")
local loaded = M.Load(master.db)
check(M.TeamAssistantDigest(loaded) == M.TeamAssistantDigest(master.db) and loaded.teamAssistants[101] ~= master.db.teamAssistants[101], "assistant records survive a sanitized saved-variable reload")
-- A full four-team cache still fits the existing bounded paced transport.
for team = 1, M.TEAMS do
    for bucket = 1, M.SLOTS do
        local id = team * 100 + bucket
        assert(M.MergeTeamAssistant(master.db, id, {100 + id, master.me.guid, "Member" .. id .. "-Realm"}))
    end
end
advance(16); viewer.sync:Hello(true); advance(35)
check(M.TeamAssistantDigest(viewer.db) == M.TeamAssistantDigest(master.db) and #master.sync.queue == 0,
    "all eighty bounded assistant registers converge through paced catch-up")
master.sync:Enqueue("H|" .. master.guild .. "|" .. M.Digest(master.db), "blocker")
local queued = {1000, master.me.guid, "Changed-Realm"}
assert(M.MergeTeamAssistant(master.db, 101, queued)); master.sync:TeamAssistantRecord(101, queued)
master.me.rank = 4; advance(3)
check(viewer.db.teamAssistants[101][3] ~= "Changed-Realm", "queued assistant updates recheck officer permission before sending")
master.me.rank = 0; master.sync:ScheduleTeamAssistants(); master.sync:Stop()
check(not master.sync.assistantReplyTimer, "stopping sync cancels pending assistant replies")
-- Off-spec is a separate player ledger: main roster packets and old clients
-- remain unchanged, while independent clears and concurrent officer edits sync.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, officer, viewer = peer(1), peer(2), peer(3)
master.me.rank, officer.me.rank, viewer.me.rank = 0, 1, 4
local oldDigest = M.Digest(master.db)
local osName, osRecord = "guest-other", {1, master.me.guid, 8, 2}
assert(M.MergeOffSpec(master.db, osName, osRecord)); master.sync:OffSpecRecord(osName, osRecord); advance(3)
check(viewer.db.offSpecs[osName][4] == 2 and M.Digest(master.db) == oldDigest,
    "off-spec sync is independent of main specs and old roster packet digests")
local osProtected = master.db.offSpecs[osName]
master.sync:Receive(M.PREFIX, M.OffSpecMessage(master.guild, osName, {999, viewer.me.guid, 8, 3}), "GUILD", viewer.me.name)
viewer.sync:Receive(M.PREFIX, M.OffSpecMessage("wrong", osName, {999, master.me.guid, 8, 3}), "GUILD", master.me.name)
viewer.sync:Receive(M.PREFIX, M.OffSpecMessage(viewer.guild, osName, {999, master.me.guid, 8, 3}), "WHISPER", master.me.name)
check(master.db.offSpecs[osName] == osProtected and viewer.db.offSpecs[osName][4] == 2,
    "off-spec writes require officer rank and the correct guild channel")
check(not M.ValidOffSpec("Guest-Other", osRecord) and not M.ValidOffSpec("", osRecord)
    and not M.ValidOffSpec(osName, {1, master.me.guid, 6, 1}) and not M.ValidOffSpec(osName, {1, master.me.guid, 8, 4}),
    "off-spec validation rejects ambiguous casing, empty names, invalid classes and invalid specs")
viewer.online = false
local osUpdate = {2, officer.me.guid, 8, 1}
assert(M.MergeOffSpec(officer.db, osName, osUpdate)); officer.sync:OffSpecRecord(osName, osUpdate); advance(3)
viewer.online = true; advance(16); viewer.sync:Hello(true); advance(10)
check(M.OffSpecDigest(viewer.db) == M.OffSpecDigest(master.db) and viewer.db.offSpecs[osName][4] == 1,
    "offline off-spec catch-up finds the latest officer cache")
local osA, osB = {3, master.me.guid, 8, 2}, {3, officer.me.guid, 8, 3}
assert(M.MergeOffSpec(master.db, osName, osA)); assert(M.MergeOffSpec(officer.db, osName, osB))
master.sync:OffSpecRecord(osName, osA); officer.sync:OffSpecRecord(osName, osB); advance(4)
check(M.OffSpecDigest(master.db) == M.OffSpecDigest(officer.db) and M.OffSpecDigest(master.db) == M.OffSpecDigest(viewer.db),
    "simultaneous off-spec edits converge deterministically")
local osClear = {4, master.me.guid, 8, 0}
assert(M.MergeOffSpec(master.db, osName, osClear)); master.sync:OffSpecRecord(osName, osClear); advance(3)
check(viewer.db.offSpecs[osName][4] == 0 and not M.MergeOffSpec(viewer.db, osName, osB), "stale snapshots cannot restore a cleared off-spec")
local osLoaded = M.Load(master.db)
check(osLoaded.offSpecs[osName] ~= master.db.offSpecs[osName] and osLoaded.offSpecs[osName][4] == 0
    and osLoaded.offSpecs[osName][1] == 4 and osLoaded.clock == 0,
    "compact off-spec records and clear stamps survive a validated reload")
local mine = viewer.me.name:lower()
local own = {1,viewer.me.guid,8,2}
assert(M.MergeOffSpec(viewer.db,mine,own))
viewer.sync:OffSpecRecord(mine,own); advance(3)
check(master.db.offSpecs[mine][4]==2 and master.db.clock==0, "members can publish their own off-spec without changing the roster clock")
for _,bad in ipairs({{2,master.me.guid,8,1},{2,viewer.me.guid,4,1}}) do
    master.sync:Receive(M.PREFIX,M.OffSpecMessage(master.guild,mine,bad),"GUILD",viewer.me.name)
end
check(master.db.offSpecs[mine][4]==2,"members cannot forge off-spec author or class")
local cleared={2,viewer.me.guid,8,0}
assert(M.MergeOffSpec(viewer.db,mine,cleared))
viewer.sync:OffSpecRecord(mine,cleared); advance(3)
check(master.db.offSpecs[mine][4]==0,"self-reported off-spec clears propagate")
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, officer, viewer = peer(1), peer(2), peer(3)
for i = 1, 1000 do assert(M.MergeOffSpec(master.db, "member" .. i .. "-realm", {i, master.me.guid, 8, i % 4})) end
check(not M.MergeOffSpec(master.db, "overflow-realm", {1001, master.me.guid, 8, 1}), "off-spec storage is bounded to 1000 compact player records")
viewer.sync:Hello(true); advance(175)
check(M.OffSpecDigest(viewer.db) == M.OffSpecDigest(master.db) and not master.sync.offSpecSnapshot and #master.sync.queue == 0,
    "large off-spec catch-up streams through the bounded paced queue rather than enqueueing a thousand packets")
master.sync:Enqueue("H|" .. master.guild .. "|" .. M.Digest(master.db), "blocker")
local osQueued = {1001, master.me.guid, 8, 3}
assert(M.MergeOffSpec(master.db, "member1-realm", osQueued)); master.sync:OffSpecRecord("member1-realm", osQueued)
master.me.rank = 4; advance(3)
check(viewer.db.offSpecs["member1-realm"][4] == 1, "queued off-spec writes recheck officer permission before sending")
master.me.rank = 0; master.sync:ScheduleOffSpecs(); master.sync:Stop()
check(not master.sync.offSpecReplyTimer and not master.sync.offSpecSnapshot, "stopping sync releases off-spec snapshots and timers")
-- Attendance is scoped to the opened team; each row is independently versioned.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, officer, viewer = peer(1), peer(2), peer(3)
master.me.rank, officer.me.rank, viewer.me.rank = 0, 1, 4
local day, oldAttendanceRoster = 20261209, M.Digest(master.db)
for slot = 1, M.SLOTS do
    local r = {1, master.me.guid, slot == 1 and "Master-Realm" or "", slot == 1 and 1 or 0, 0}
    assert(M.MergeAttendance(master.db, 1, day, slot, r)); master.sync:AttendanceRecord(1, day, slot, r, true)
end
advance(5)
check(M.AttendanceDigest(viewer.db, 1) == M.AttendanceDigest(master.db, 1) and M.Digest(master.db) == oldAttendanceRoster,
    "new attendance snapshots reach viewers without changing the existing roster protocol")
local guarded = master.db.attendance[1][day][1]
master.sync:Receive(M.PREFIX, M.AttendanceMessage(master.guild, 1, day, 1, {999, viewer.me.guid, "Master-Realm", 1, 1}), "GUILD", viewer.me.name)
viewer.sync:Receive(M.PREFIX, M.AttendanceMessage("wrong", 1, day, 1, {999, master.me.guid, "Master-Realm", 1, 1}), "GUILD", master.me.name)
viewer.sync:Receive(M.PREFIX, M.AttendanceMessage(viewer.guild, 1, day, 1, {999, master.me.guid, "Master-Realm", 1, 1}), "WHISPER", master.me.name)
check(master.db.attendance[1][day][1] == guarded and viewer.db.attendance[1][day][1][5] == 0,
    "attendance edits authenticate current officer rank, guild and channel")
check(M.AttendanceDate(20240229) and not M.AttendanceDate(20260229) and not M.AttendanceDate(21000229)
    and not M.AttendanceDate(20261301), "attendance dates follow Gregorian calendar bounds")
check(not M.ValidAttendance(5, day, 1, guarded) and not M.ValidAttendance(1, day, 41, guarded)
    and not M.ValidAttendance(1, day, 1, {1, master.me.guid, "Bad|name", 1, 1})
    and not M.ValidAttendance(1, day, 1, {1, master.me.guid, "Master-Realm", 1, 2}), "invalid attendance payloads cannot enter the cache")
check(#M.AttendanceMessage(string.rep("1", 20), 4, day, 20, {2000000000, "Player-12345-123456789012345678901234567890", string.rep("n", 96), 11, 1}) <= 255,
    "largest attendance row fits one bounded addon packet")
viewer.online = false
local attended = {2, officer.me.guid, "Master-Realm", 1, 1}
assert(M.MergeAttendance(officer.db, 1, day, 1, attended)); officer.sync:AttendanceRecord(1, day, 1, attended, true); advance(3)
viewer.online = true; viewer.attendanceTeam = 1; advance(16); viewer.sync:Hello(true); advance(12)
check(M.AttendanceDigest(viewer.db, 1) == M.AttendanceDigest(master.db, 1) and viewer.db.attendance[1][day][1][5] == 1,
    "opening a team catches up missed attendance through an officer cache")
local x, y = {3, master.me.guid, "Master-Realm", 1, 1}, {3, officer.me.guid, "Master-Realm", 1, 0}
assert(M.MergeAttendance(master.db, 1, day, 1, x)); assert(M.MergeAttendance(officer.db, 1, day, 1, y))
master.sync:AttendanceRecord(1, day, 1, x, true); officer.sync:AttendanceRecord(1, day, 1, y, true); advance(4)
check(M.AttendanceDigest(master.db, 1) == M.AttendanceDigest(officer.db, 1)
    and viewer.db.attendance[1][day][1][5] == 0 and not M.MergeAttendance(viewer.db, 1, day, 1, attended),
    "concurrent edits converge and stale checked records cannot restore an unchecked row")
local bounded = M.New()
for n = 1, 14 do assert(M.MergeAttendance(bounded, 1, 20261200 + n, 1, {n, master.me.guid, "Master-Realm", 1, 0})) end
local days = M.AttendanceDays(bounded, 1)
check(#days == M.ATTENDANCE_LIMIT and days[1] == 20261214 and days[#days] == 20261203
    and not M.MergeAttendance(bounded, 1, 20261201, 1, {100, master.me.guid, "Master-Realm", 1, 1}),
    "only the newest twelve dates are retained and old caches cannot resurrect retired dates")
check(M.AttendanceDigest(M.Load(master.db), 1) == M.AttendanceDigest(master.db, 1), "attendance data survives sanitized reload")
-- A full team history streams with a tiny date cursor, not a bulk packet queue.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, officer, viewer = peer(1), peer(2), peer(3)
for n = 1, M.ATTENDANCE_LIMIT do
    for slot = 1, M.SLOTS do
        assert(M.MergeAttendance(master.db, 1, 20261200 + n, slot, {n * 100 + slot, master.me.guid, "Member" .. slot .. "-Realm", 8, slot % 2}))
    end
end
assert(M.MergeAttendance(master.db, 1, 20261212, 40, {1300, master.me.guid, "Replaced-Realm", 8, 0}))
assert(M.MergeAttendance(master.db, 1, 20261211, 0, {1301, master.me.guid, "", 0, 1}))
viewer.attendanceTeam = 1; viewer.sync:Hello(true); advance(50)
check(M.AttendanceLocked(viewer.db.attendance[1][20261211]), "catch-up transfers the lock")
local unlock = {1302, master.me.guid, "", 0, 0}
assert(M.MergeAttendance(master.db, 1, 20261211, 0, unlock))
master.sync:AttendanceRecord(1, 20261211, 0, unlock, true); advance(2)
check(not M.AttendanceLocked(viewer.db.attendance[1][20261211]), "unlock syncs live")
check(viewer.db.attendance[1][20261212][40][3]=="Replaced-Realm", "offline catch-up includes manual absences beyond the roster")
check(M.AttendanceDigest(viewer.db, 1) == M.AttendanceDigest(master.db, 1) and not master.sync.attendanceSnapshots[1]
    and #master.sync.queue == 0, "full attendance history converges through paced bounded catch-up")
master.sync:Enqueue("H|" .. master.guild .. "|" .. M.Digest(master.db), "blocker")
local changed = {2000, master.me.guid, "Member1-Realm", 8, 0}
assert(M.MergeAttendance(master.db, 1, 20261212, 1, changed)); master.sync:AttendanceRecord(1, 20261212, 1, changed, true)
master.me.rank = 4; advance(3)
check(viewer.db.attendance[1][20261212][1][5] == 1, "queued attendance writes recheck officer permission before sending")
master.me.rank = 0; master.sync:ScheduleAttendance(1); master.sync:Stop()
check(not master.sync.attendanceReplyTimers and not master.sync.attendanceSnapshots, "stopping sync releases attendance timers and cursors")
-- Managed raid generations make deletion/recreation atomic across stale caches.
for _, c in ipairs(peers) do c.sync:Stop() end
peers, tasks, packets = {}, {}, {}
master, officer, viewer = peer(1), peer(2), peer(3)
local managedDay, generation = 20261210, {100, master.me.guid, 1}
assert(M.MergeAttendanceState(master.db, 1, managedDay, generation))
master.sync:AttendanceState(1, managedDay, generation)
for slot = 1, M.SLOTS do
    local r = {100, master.me.guid, "Member" .. slot .. "-Realm", 8, slot % 2}
    assert(M.MergeAttendance(master.db, 1, managedDay, slot, r, generation)); master.sync:AttendanceRecord(1, managedDay, slot, r)
end
advance(6)
check(M.AttendanceDigest(master.db, 1) == M.AttendanceDigest(viewer.db, 1) and viewer.db.attendance[1][managedDay][20], "managed snapshots reach viewers in bounded packets")
local dateLock = {100, master.me.guid, "", 0, 1}
assert(M.MergeAttendance(master.db, 1, managedDay, 0, dateLock, generation))
master.sync:AttendanceRecord(1, managedDay, 0, dateLock, true); advance(2)
check(M.AttendanceLocked(officer.db.attendance[1][managedDay]), "officers receive the lock on managed dates")
local extra = {100, master.me.guid, "Replaced-Realm", 1, 0}
assert(M.MergeAttendance(master.db, 1, managedDay, 21, extra, generation))
master.sync:AttendanceRecord(1, managedDay, 21, extra, true); advance(2)
check(viewer.db.attendance[1][managedDay][21][3]=="Replaced-Realm","extra absence reaches guild members")
local fullGuid = "Player-" .. string.rep("A", 20) .. "-" .. string.rep("B", 20)
check(M.Guid(fullGuid) and #M.AttendanceMessage(string.rep("1", 20), 4, managedDay, 20,
    {2000000000, fullGuid, string.rep("n", 96), 11, 1}, {2000000000, fullGuid, 1}) <= 255,
    "generation-safe rows still fit maximum guild/GUID/name sizes in one packet")
viewer.online = false
local deletion = {101, master.me.guid, 0}
assert(M.MergeAttendanceState(master.db, 1, managedDay, deletion)); master.sync:AttendanceState(1, managedDay, deletion); advance(3)
check(M.AttendanceDeleted(officer.db.attendance[1][managedDay]) and not officer.db.attendance[1][managedDay][1], "deletion clears the old lineup on online peers")
local staleRow = {9000, officer.me.guid, "Member1-Realm", 8, 1}
master.sync:Receive(M.PREFIX, M.AttendanceMessage(master.guild, 1, managedDay, 1, staleRow), "GUILD", officer.me.name)
master.sync:Receive(M.PREFIX, M.AttendanceMessage(master.guild, 1, managedDay, 1, staleRow, generation), "GUILD", officer.me.name)
check(M.AttendanceDeleted(master.db.attendance[1][managedDay]) and master.db.clock == 101, "legacy writes and higher-clock rows from old generations cannot resurrect deleted raids")
viewer.online = true; advance(16); viewer.sync:AttendanceHello(1); advance(6)
check(M.AttendanceDeleted(viewer.db.attendance[1][managedDay]) and M.AttendanceDigest(viewer.db, 1) == M.AttendanceDigest(master.db, 1), "offline peers catch up deletion markers without any lineup rows")
local recreated = {102, master.me.guid, 1}
assert(M.MergeAttendanceState(master.db, 1, managedDay, recreated))
-- Deliberately omit the header: each row independently identifies its generation.
for slot = 1, M.SLOTS do
    local r = {102, master.me.guid, "New" .. slot .. "-Realm", 8, 0}
    assert(M.MergeAttendance(master.db, 1, managedDay, slot, r, recreated)); master.sync:AttendanceRecord(1, managedDay, slot, r)
end
advance(6)
check(viewer.db.attendance[1][managedDay][1][3] == "New1-Realm" and M.AttendanceDigest(viewer.db, 1) == M.AttendanceDigest(master.db, 1), "new-generation rows converge even when the header is lost or arrives later")
check(not M.MergeAttendance(viewer.db, 1, managedDay, 1, staleRow, generation)
    and not M.MergeAttendance(viewer.db, 1, managedDay, 1, staleRow), "recreated raids reject old-generation and legacy edits even with higher revisions")
local savedManaged = M.Load(master.db)
check(M.AttendanceDigest(savedManaged, 1) == M.AttendanceDigest(master.db, 1) and savedManaged.attendance[1][managedDay].state ~= master.db.attendance[1][managedDay].state,
    "generation metadata and lineups survive sanitized reloads without shared references")
local denyState = {9999, viewer.me.guid, 0}
master.sync:Receive(M.PREFIX, M.AttendanceStateMessage(master.guild, 1, managedDay, denyState), "GUILD", viewer.me.name)
master.sync:Receive(M.PREFIX, M.AttendanceStateMessage("wrong", 1, managedDay, denyState), "GUILD", officer.me.name)
master.sync:Receive(M.PREFIX, M.AttendanceStateMessage(master.guild, 1, managedDay, denyState), "WHISPER", officer.me.name)
check(not M.AttendanceDeleted(master.db.attendance[1][managedDay]), "raid-state changes authenticate officer rank, guild and channel")
check(not M.MergeAttendanceState(master.db, 1, managedDay, {103, master.me.guid, 2})
    and not M.MergeAttendanceState(master.db, 5, managedDay, deletion), "malformed raid states cannot enter storage")
local finalDeletion = {103, master.me.guid, 0}
assert(M.MergeAttendanceState(master.db, 1, managedDay, finalDeletion)); master.sync:AttendanceState(1, managedDay, finalDeletion); advance(3)
check(not M.MergeAttendanceState(master.db, 1, managedDay, {103, master.me.guid, 1})
    and not M.MergeAttendance(master.db, 1, managedDay, 1, staleRow, {103, master.me.guid, 1}), "deletion wins a same-stamp conflict deterministically")
check(M.AttendanceDeleted(M.Load(master.db).attendance[1][managedDay]), "deletion remains effective after reload")
master.sync:Enqueue("H|" .. master.guild .. "|" .. M.Digest(master.db), "blocker")
assert(M.MergeAttendanceState(master.db, 1, managedDay, {104, master.me.guid, 1}))
master.sync:AttendanceState(1, managedDay, master.db.attendance[1][managedDay].state)
local queuedRow = {104, master.me.guid, "Unauthorized-Realm", 8, 0}
assert(M.MergeAttendance(master.db, 1, managedDay, 1, queuedRow, {104, master.me.guid, 1})); master.sync:AttendanceRecord(1, managedDay, 1, queuedRow, true)
master.me.rank = 4; advance(5)
check(M.AttendanceDeleted(viewer.db.attendance[1][managedDay]), "queued headers and generation rows recheck officer permission before sending")
master.me.rank = 0
local stone = {501,master.me.guid,"Warlock-Realm","Healer-Realm"}
viewer.sync:Receive(M.PREFIX,M.StoneMessage(viewer.guild,101,stone),"GUILD",roster[3].name)
check(not viewer.db.stones[101],"non-officer cannot submit a plan")
assert(M.MergeStone(master.db,101,stone))
master.sync:StoneRecord(101,stone); advance(3)
check(M.Load(viewer.db).stones[101][4]=="Healer-Realm","remote Soulstone survives reload")
viewer.db.stones = {}
viewer.sync:Hello(true); advance(12)
check(viewer.db.stones[101] and viewer.db.stones[101][4]=="Healer-Realm","recover missed plan from online officer")
local clear = {502,master.me.guid,"",""}
master.sync:StoneRecord(101,clear); advance(3)
check(viewer.db.stones[101][4]=="" and not M.MergeStone(viewer.db,101,stone),"cleared plans reject stale updates")
advance(20)
local active = M.Digest(master.db)
local bench = edit(master, 445, "Bench-Realm", 8, 3, 2)
advance(5)
check(M.Digest(master.db) == active and M.Load(viewer.db).records[445][3] == "Bench-Realm", "bench sync survives reload without changing active digest")
viewer.db.records[445] = nil
viewer.sync:Hello(true); advance(20)
check(viewer.db.records[445][3] == "Bench-Realm", "bench recovers missed live changes")
edit(master, 445, "", 0, 0, 0); advance(5)
check(viewer.db.records[445][3] == "" and not M.Merge(viewer.db, 445, bench), "bench removal rejects stale edits")
viewer.db.profiles[master.me.name] = nil
viewer.sync:Enqueue("ph|"..viewer.guild, "profilehello")
advance(36)
check(viewer.db.profiles[master.me.name][2]==2, "a late login recovers the owner's spec without a roster assignment")
print(("PASS network/model: %d checks, %d delivered packets, simulated time %.1fs"):format(checks, #delivered, clock))
