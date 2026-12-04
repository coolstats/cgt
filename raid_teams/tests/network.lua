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
    function c:OwnOnyxiaStatus() return self.onyxiaStatus or 2 end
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
    M.Edit(master.db, master.me.guid, team * 100, "Raid " .. team)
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
check(M.TeamTag(M.New(), 1) == "T1", "default team abbreviation")
for i, name in ipairs({"Team hoof", "Team Jump", "Team C", "Whitepill"}) do
    M.Edit(loadedRoles, roster[1].guid, i * 100, name)
    check(M.TeamTag(loadedRoles, i) == ({"TH", "TJ", "TC", "TW"})[i], "team abbreviations use first character after Team")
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
master.onyxiaStatus = 1
local status, calls
calls = 0
viewer.sync:RequestOnyxia(master.me.name, function(value) status = value; calls = calls + 1 end)
local nonce = viewer.sync.onyxiaRequest.nonce
viewer.sync:Receive(M.PREFIX, table.concat({"Y", viewer.guild, master.me.name, nonce, 0}, "|"), "GUILD", roster[2].name)
viewer.sync:Receive(M.PREFIX, table.concat({"Y", viewer.guild, master.me.name, "stale", 0}, "|"), "GUILD", master.me.name)
check(status == nil, "Onyxia response must come from the requested character with the matching nonce")
advance(3)
check(status == 1 and calls == 1 and not viewer.sync.onyxiaRequest, "online owner reports their carried amulet once and clears pending state")
master.onyxiaStatus = 0; status = nil
viewer.sync:RequestOnyxia(master.me.name, function(value) status = value end); advance(3)
check(status == 0, "negative report means not carried, not a guessed quest-completion result")
master.online = false; status = nil
viewer.sync:RequestOnyxia(master.me.name, function(value) status = value end); advance(9)
check(status == 2 and not viewer.sync.onyxiaRequest, "no addon response times out to unknown and releases its timer")
viewer.onyxiaStatus = 1; status = nil
viewer.sync:RequestOnyxia(viewer.me.name, function(value) status = value end)
check(status == 1 and not viewer.sync.onyxiaRequest, "self readiness requires no round trip")
viewer.sync:RequestOnyxia(master.me.name, function() error("late callback after Stop") end)
viewer.sync:Stop(); advance(10)
check(not viewer.sync.onyxiaRequest, "logout/guild changes cancel pending readiness checks")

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
print(("PASS network/model: %d checks, %d delivered packets, simulated time %.1fs"):format(checks, #delivered, clock))
