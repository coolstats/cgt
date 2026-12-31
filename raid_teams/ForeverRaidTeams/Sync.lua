local _, addon = ...
local M = addon.Model
local Sync = {}
addon.Sync = Sync
local PREFIX = M.PREFIX

-- Every slot/name is one small independently versioned packet. There are no
-- executable payloads, unbounded fragment buffers or all-or-nothing snapshots.
function Sync.New(core, transport, schedule, now)
    local self = {core = core, transport = transport, schedule = schedule, now = now,
        queue = {}, keys = {}, lastHello = -100, lastSnapshot = -100, lastProfile = {}, active = true}
    return setmetatable(self, {__index = Sync})
end
function Sync:Stop()
    self.active = false
    if self.armoryTick then self.armoryTick:Cancel() end
    if self.armoryRecovery then self.armoryRecovery:Cancel() end
    if self.sendTimer then self.sendTimer:Cancel() end
    if self.replyTimer then self.replyTimer:Cancel() end
    if self.benchTimer then self.benchTimer:Cancel() end
    if self.profileTimer then self.profileTimer:Cancel() end
    if self.roleReplyTimer then self.roleReplyTimer:Cancel() end
    if self.profReplyTimer then self.profReplyTimer:Cancel(); self.profReplyTimer = nil end
    if self.cooldownReplyTimer then self.cooldownReplyTimer:Cancel(); self.cooldownReplyTimer = nil end
    if self.scheduleReplyTimer then self.scheduleReplyTimer:Cancel(); self.scheduleReplyTimer = nil end
    if self.teamLeaderReplyTimer then self.teamLeaderReplyTimer:Cancel(); self.teamLeaderReplyTimer = nil end
    if self.assistantReplyTimer then self.assistantReplyTimer:Cancel(); self.assistantReplyTimer = nil end
    if self.offSpecReplyTimer then self.offSpecReplyTimer:Cancel(); self.offSpecReplyTimer = nil end
    self.offSpecSnapshot, self.offSpecIndex = nil, nil
    for _, timer in pairs(self.attendanceReplyTimers or {}) do timer:Cancel() end
    self.attendanceReplyTimers, self.attendanceSnapshots = nil, nil
    self.cooldownSnapshot, self.cooldownIndex = nil, nil
    self.roleSnapshot, self.profSnapshot, self.profIndex = nil, nil, nil
    self.queue, self.keys, self.lastProfile = {}, {}, {}
end
function Sync:Enqueue(message, key, urgent)
    if not self.active or #message > 255 or message:find("\000", 1, true) then return false end
    if key and self.keys[key] then
        local item = self.keys[key]
        item.text, item.tries = message, 0
        if urgent then
            for index, queued in ipairs(self.queue) do
                if queued == item then table.remove(self.queue, index); break end
            end
            table.insert(self.queue, 1, item)
        end
        return true
    end
    if #self.queue >= 512 then
        self.core.status = "Sync queue busy; use Sync again shortly"
        return false
    end
    local item = {text = message, key = key, tries = 0}
    if urgent then table.insert(self.queue, 1, item) else self.queue[#self.queue + 1] = item end
    if key then self.keys[key] = item end
    if not self.sendTimer and not self.fillingRoles and not self.fillingProfessions and not self.fillingCooldowns and not self.fillingOffSpecs and not self.fillingAttendance then self:Pump() end
    return true
end
function Sync:Pump()
    self.sendTimer = nil
    if not self.active then return end
    self:FillRoles()
    self:FillProfessions()
    self:FillCooldowns()
    self:FillOffSpecs()
    self:FillAttendance()
    if not self.active or #self.queue == 0 then return end
    local item = self.queue[1]
    -- Permissions can change while a snapshot is waiting in the queue.
    local kind = item.text:sub(1, 1)
    local permitted = ((kind ~= "R" and kind ~= "S" and kind ~= "G" and kind ~= "a" and kind ~= "d" and kind ~= "g" and kind ~= "j" and kind ~= "k") or self.core:CanEdit()) and kind ~= "A"
    if kind == "d" and not permitted then
        local f = M.Split(item.text)
        permitted = f and #f == 7 and M.OwnOffSpec(self.core.me, f[3], f[5], tonumber(f[6]))
    end
    if kind == "L" then
        local f = M.Split(item.text)
        local r = f and {tonumber(f[4]), f[5], tonumber(f[6])}
        permitted = f and #f == 6 and M.ValidRole(f[3], r) and self.core:ResolveGuid(f[3]) ~= nil
            and M.CanRelayRole(self.core.me, f[3], r)
    end
    if kind == "F" then
        local f = M.Split(item.text)
        permitted = f and #f == 12 and self.core:ResolveGuid(f[3]) ~= nil
            and M.CanSetRole(self.core.me, f[3])
    end
    if kind == "C" then
        local f = M.Split(item.text)
        permitted = f and #f == 8 and self.core:ResolveGuid(f[3]) ~= nil and M.CanRelayCooldown(self.core.me, f[3])
    end
    local sent = permitted and self.transport(PREFIX, item.text, "GUILD")
    item.tries = item.tries + 1
    if not permitted or sent or item.tries >= 4 then
        table.remove(self.queue, 1)
        if item.key then self.keys[item.key] = nil end
        if permitted and not sent then self.core.status = "Send delayed; next sync will retry" end
        if item.key=="armory:hello" and addon.Armory then
            addon.Armory.HelloResult(self,sent)
        end
        if sent and kind == "R" and #self.queue == 0 then
            self.core.status = "Guild update sent / periodic sync active"
            self.core:Changed()
        end
    end
    -- Keep the cooldown even when the queue just became empty. Otherwise a
    -- loop enqueuing a snapshot could send every packet in the same frame.
    self.sendTimer = self.schedule(sent and 0.15 or 1, function() self:Pump() end)
end
function Sync:Hello(force)
    if not self.core.db or self.now() - self.lastHello < (force and 2 or 10) then return end
    self.lastHello = self.now()
    self:Enqueue("H|" .. self.core.guild .. "|" .. M.Digest(self.core.db), "hello")
    self:Enqueue("bh|" .. self.core.guild .. "|" .. M.BenchDigest(self.core.db), "benchhello")
    self:Enqueue("V|" .. self.core.guild .. "|" .. M.RoleDigest(self.core.db), "rolehello")
    self:Enqueue("I|" .. self.core.guild .. "|" .. M.ScheduleDigest(self.core.db), "schedulehello")
    self:Enqueue("M|" .. self.core.guild .. "|" .. M.TeamLeaderDigest(self.core.db), "teamleaderhello")
    self:Enqueue("b|" .. self.core.guild .. "|" .. M.TeamAssistantDigest(self.core.db), "assistanthello")
    self:Enqueue("ss|" .. self.core.guild .. "|" .. M.StoneDigest(self.core.db), "stonehello")
    self:Enqueue("e|" .. self.core.guild .. "|" .. M.OffSpecDigest(self.core.db), "offSpechello")
    if self.core.attendanceTeam then self:AttendanceHello(self.core.attendanceTeam) end
    self:ShareProfessions()
    if addon.Recipes and not self.recipeIntroduced and self.core.me then
        self.recipeIntroduced = true
        addon.Recipes.Share(self)
    end
    if force or not self.profIntroduced then
        self.profIntroduced = true
        self:Enqueue("E|" .. self.core.guild, "profhello")
    else
        self:Enqueue("E|" .. self.core.guild .. "|" .. M.ProfessionDigest(self.core.db), "profhello")
    end
    if force or not self.lastCooldownHello or self.now() - self.lastCooldownHello >= 3600 then
        self.lastCooldownHello = self.now()
        self:ShareCooldowns()
        self:Enqueue("T|" .. self.core.guild .. "|" .. M.CooldownDigest(self.core.db), "cooldownhello")
    end
    return true
end
function Sync:ScheduleRecord(team, r)
    if self.core:CanEdit() then self:Enqueue(M.ScheduleMessage(self.core.guild, team, r), "s" .. team, true) end
end
function Sync:AttendanceHello(team)
    if M.Integer(team, 1, M.TEAMS) then self:Enqueue("h|" .. self.core.guild .. "|" .. team .. "|" .. M.AttendanceDigest(self.core.db, team) .. "|2", "attendhello" .. team) end
end
function Sync:AttendanceRecord(team, day, slot, r, urgent)
    local rows = self.core.db.attendance[team] and self.core.db.attendance[team][day]
    if self.core:CanEdit() and not M.AttendanceDeleted(rows) then
        self:Enqueue(M.AttendanceMessage(self.core.guild, team, day, slot, r, rows and rows.state), "att" .. team .. ":" .. day .. ":" .. slot, urgent)
    end
end
function Sync:AttendanceState(team, day, state)
    if self.core:CanEdit() then self:Enqueue(M.AttendanceStateMessage(self.core.guild, team, day, state), "attstate" .. team .. ":" .. day, true) end
end
function Sync:FillAttendance()
    if not self.attendanceSnapshots or #self.queue >= 16 then return end
    self.fillingAttendance = true
    for _ = 1, M.TEAMS do
        local team = (self.attendanceNextTeam or 0) % M.TEAMS + 1
        self.attendanceNextTeam = team
        local snapshot = self.attendanceSnapshots[team]
        if snapshot then
            while snapshot and self.core:CanEdit() do
                local day = snapshot.days[snapshot.index]
                if not day then self.attendanceSnapshots[team] = nil; break end
                local slot = snapshot.slot
                snapshot.slot = slot == M.ATTENDANCE_SLOTS and 0 or slot + 1
                if slot == M.ATTENDANCE_SLOTS then snapshot.index = snapshot.index + 1 end
                local dates = self.core.db.attendance[team]
                if slot == 0 and dates and dates[day] and dates[day].state and not dates[day][0] then
                    self:AttendanceState(team, day, dates[day].state); self.fillingAttendance = nil; return
                end
                local r = dates and dates[day] and dates[day][slot]
                if r then self:AttendanceRecord(team, day, slot, r); self.fillingAttendance = nil; return end
            end
            if not self.core:CanEdit() then self.attendanceSnapshots[team] = nil end
        end
    end
    self.fillingAttendance = nil
end
function Sync:ScheduleAttendance(team)
    if not M.Integer(team, 1, M.TEAMS) or not self.core:CanEdit() then return end
    self.attendanceReplyTimers = self.attendanceReplyTimers or {}
    self.attendanceSnapshots, self.lastAttendance = self.attendanceSnapshots or {}, self.lastAttendance or {}
    if self.attendanceReplyTimers[team] or self.attendanceSnapshots[team] or self.now() - (self.lastAttendance[team] or -100) < 15 then return end
    local jitter = 0
    for i = 1, #self.core.me.guid do jitter = (jitter * 33 + self.core.me.guid:byte(i)) % 1500 end
    self.attendanceReplyTimers[team] = self.schedule(0.3 + jitter / 1000, function()
        self.attendanceReplyTimers[team] = nil
        if not self.active or not self.core:CanEdit() then return end
        self.lastAttendance[team] = self.now()
        self.attendanceSnapshots[team] = {days = M.AttendanceDays(self.core.db, team), index = 1, slot = 0}
        self:Enqueue("i|" .. self.core.guild .. "|" .. team .. "|" .. M.AttendanceDigest(self.core.db, team) .. "|2", "attendbegin" .. team)
    end)
end
function Sync:OffSpecRecord(name, r)
    if self.core:CanEdit() or M.OwnOffSpec(self.core.me, name, r[2], r[3]) then
        self:Enqueue(M.OffSpecMessage(self.core.guild, name, r), "offSpec" .. name, true)
    end
end
function Sync:FillOffSpecs()
    if not self.offSpecSnapshot or #self.queue >= 16 then return end
    self.fillingOffSpecs = true
    while self.offSpecSnapshot do
        local name = self.offSpecSnapshot[self.offSpecIndex]
        if not name or not self.core:CanEdit() then self.offSpecSnapshot = nil; break end
        self.offSpecIndex = self.offSpecIndex + 1
        local r = self.core.db.offSpecs[name]
        if r then self:Enqueue(M.OffSpecMessage(self.core.guild, name, r), "offSpec" .. name); break end
    end
    self.fillingOffSpecs = nil
end
function Sync:ScheduleOffSpecs()
    if not self.core:CanEdit() or self.offSpecReplyTimer or self.offSpecSnapshot or self.now() - (self.lastOffSpecs or -100) < 15 then return end
    local jitter = 0
    for i = 1, #self.core.me.guid do jitter = (jitter * 33 + self.core.me.guid:byte(i)) % 1500 end
    self.offSpecReplyTimer = self.schedule(0.3 + jitter / 1000, function()
        self.offSpecReplyTimer = nil
        if not self.active or not self.core:CanEdit() then return end
        self.lastOffSpecs = self.now()
        local names = {}
        for name in pairs(self.core.db.offSpecs) do names[#names + 1] = name end
        table.sort(names)
        self.offSpecSnapshot, self.offSpecIndex = names, 1
        self:Enqueue("f|" .. self.core.guild .. "|" .. M.OffSpecDigest(self.core.db), "offSpecbegin")
    end)
end
function Sync:TeamLeaderRecord(team, r)
    if self.core:CanEdit() then self:Enqueue(M.TeamLeaderMessage(self.core.guild, team, r), "g" .. team, true) end
end
function Sync:StoneRecord(key, r)
    if self.core:CanEdit() then self:Enqueue(M.StoneMessage(self.core.guild,key,r), "stone"..key, true) end
end
function Sync:TeamAssistantRecord(key, r)
    if self.core:CanEdit() then self:Enqueue(M.TeamAssistantMessage(self.core.guild, key, r), "assist" .. key, true) end
end
function Sync:ScheduleTeamAssistants()
    if not self.core:CanEdit() or self.assistantReplyTimer or self.now() - (self.lastAssistants or -100) < 15 then return end
    local jitter = 0
    for i = 1, #self.core.me.guid do jitter = (jitter * 33 + self.core.me.guid:byte(i)) % 1500 end
    self.assistantReplyTimer = self.schedule(0.3 + jitter / 1000, function()
        self.assistantReplyTimer = nil
        if not self.active or not self.core:CanEdit() then return end
        self.lastAssistants = self.now()
        self:Enqueue("c|" .. self.core.guild .. "|" .. M.TeamAssistantDigest(self.core.db), "assistantbegin")
        for team = 1, M.TEAMS do
            for bucket = 1, M.SLOTS do
                local key = team * 100 + bucket
                local r = self.core.db.teamAssistants[key]
                if r then self:TeamAssistantRecord(key, r) end
            end
        end
    end)
end
function Sync:ScheduleTeamLeaders()
    if not self.core:CanEdit() or self.teamLeaderReplyTimer or self.now() - (self.lastTeamLeaders or -100) < 10 then return end
    local jitter = 0
    for i = 1, #self.core.me.guid do jitter = (jitter * 33 + self.core.me.guid:byte(i)) % 1500 end
    self.teamLeaderReplyTimer = self.schedule(0.3 + jitter / 1000, function()
        self.teamLeaderReplyTimer = nil
        if not self.active or not self.core:CanEdit() then return end
        self.lastTeamLeaders = self.now()
        self:Enqueue("N|" .. self.core.guild .. "|" .. M.TeamLeaderDigest(self.core.db), "teamleaderbegin")
        for team = 1, M.TEAMS do
            local r = self.core.db.teamLeaders[team]
            if r then self:TeamLeaderRecord(team, r) end
        end
    end)
end
function Sync:ScheduleSchedules()
    if not self.core:CanEdit() or self.scheduleReplyTimer or self.now() - (self.lastSchedules or -100) < 10 then return end
    local jitter = 0
    for i = 1, #self.core.me.guid do jitter = (jitter * 33 + self.core.me.guid:byte(i)) % 1500 end
    self.scheduleReplyTimer = self.schedule(0.3 + jitter / 1000, function()
        self.scheduleReplyTimer = nil
        if not self.active or not self.core:CanEdit() then return end
        self.lastSchedules = self.now()
        self:Enqueue("J|" .. self.core.guild .. "|" .. M.ScheduleDigest(self.core.db), "schedulebegin")
        for team = 1, M.TEAMS do
            local r = self.core.db.schedules[team]
            if r then self:ScheduleRecord(team, r) end
        end
    end)
end
function Sync:ShareCooldowns(guid)
    local c = self.core
    guid = guid or (c.me and c.me.guid)
    local r = guid and c.db and c.db.cooldowns[guid]
    if not r or not c:ResolveGuid(guid) or not M.CanRelayCooldown(c.me, guid) then return end
    self.lastCooldownShare = self.now()
    self:Enqueue(M.CooldownMessage(c.guild, guid, r), "c" .. guid, true)
end
function Sync:FillCooldowns()
    if not self.cooldownSnapshot or #self.queue >= 16 then return end
    self.fillingCooldowns = true
    while self.cooldownSnapshot do
        local guid = self.cooldownSnapshot[self.cooldownIndex]
        if not guid then self.cooldownSnapshot = nil; break end
        self.cooldownIndex = self.cooldownIndex + 1
        local r = self.core.db.cooldowns[guid]
        if r and self.core:ResolveGuid(guid) and M.CanRelayCooldown(self.core.me, guid) then
            self:Enqueue(M.CooldownMessage(self.core.guild, guid, r), "c" .. guid); break
        end
    end
    self.fillingCooldowns = nil
end
function Sync:CooldownSnapshot()
    self.cooldownReplyTimer = nil
    self.lastCooldownShare = self.now()
    if not self.core:CanEdit() then self:ShareCooldowns(); return end
    local keys = {}
    for guid in pairs(self.core.db.cooldowns) do
        if self.core:ResolveGuid(guid) then keys[#keys + 1] = guid end
    end
    if #keys == 0 then return end
    table.sort(keys)
    self.cooldownSnapshot, self.cooldownIndex = keys, 1
    self:Enqueue("U|" .. self.core.guild .. "|" .. M.CooldownDigest(self.core.db), "cooldownbegin", true)
end
function Sync:ScheduleCooldowns()
    local c = self.core
    if not c.me or (not c:CanEdit() and not c.db.cooldowns[c.me.guid]) or self.cooldownReplyTimer or self.cooldownSnapshot
        or self.now() - (self.lastCooldownShare or -100) < 10 then return end
    local jitter = 0
    for i = 1, #c.me.guid do jitter = (jitter * 33 + c.me.guid:byte(i)) % 2000 end
    self.cooldownReplyTimer = self.schedule(0.3 + jitter / 1000, function()
        if self.active then self:CooldownSnapshot() end
    end)
end
function Sync:ShareProfessions(guid)
    local c = self.core
    guid = guid or (c.me and c.me.guid)
    local r = guid and c.db and c.db.professions[guid]
    if not r or not c:ResolveGuid(guid) or not M.CanSetRole(c.me, guid) then return end
    self.lastProfShare = self.now()
    self:Enqueue(M.ProfessionMessage(c.guild, guid, r), "f" .. guid, true)
end
function Sync:FillProfessions()
    if not self.profSnapshot or #self.queue >= 16 then return end
    self.fillingProfessions = true
    while self.profSnapshot do
        local guid = self.profSnapshot[self.profIndex]
        if not guid then self.profSnapshot = nil; break end
        self.profIndex = self.profIndex + 1
        local r = self.core.db.professions[guid]
        if r and self.core:ResolveGuid(guid) and M.CanSetRole(self.core.me, guid) then
            self:Enqueue(M.ProfessionMessage(self.core.guild, guid, r), "f" .. guid)
            break
        end
    end
    self.fillingProfessions = nil
end
function Sync:ProfessionSnapshot()
    self.profReplyTimer = nil
    self.lastProfShare = self.now()
    if not self.core:CanEdit() then self:ShareProfessions(); return end
    local keys = {}
    for guid in pairs(self.core.db.professions) do
        if self.core:ResolveGuid(guid) then keys[#keys + 1] = guid end
    end
    if #keys == 0 then return end
    table.sort(keys)
    self.profSnapshot, self.profIndex = keys, 1
    self:Enqueue("D|" .. self.core.guild .. "|" .. M.ProfessionDigest(self.core.db), "profbegin", true)
end
function Sync:ScheduleProfessions()
    local c = self.core
    if not c.me or (not c:CanEdit() and not c.db.professions[c.me.guid]) or self.profReplyTimer or self.profSnapshot
        or self.now() - (self.lastProfShare or -100) < 10 then return end
    local jitter = 0
    for i = 1, #c.me.guid do jitter = (jitter * 33 + c.me.guid:byte(i)) % 2000 end
    self.profReplyTimer = self.schedule(0.2 + jitter / 1000, function()
        if self.active then self:ProfessionSnapshot() end
    end)
end
function Sync:Role(guid, r)
    if M.CanRelayRole(self.core.me, guid, r) then
        self:Enqueue(M.RoleMessage(self.core.guild, guid, r), "l" .. guid, true)
    end
end
function Sync:FillRoles()
    if not self.roleSnapshot or #self.queue >= 16 then return end
    self.fillingRoles = true
    while self.roleSnapshot do
        local guid = self.roleSnapshot[self.roleIndex]
        if not guid then self.roleSnapshot = nil; break end
        self.roleIndex = self.roleIndex + 1
        local r = self.core.db.roles[guid]
        if r and self.core:ResolveGuid(guid) and M.CanRelayRole(self.core.me, guid, r) then
            self:Enqueue(M.RoleMessage(self.core.guild, guid, r), "l" .. guid)
            break
        end
    end
    self.fillingRoles = nil
end
function Sync:RoleSnapshot()
    self.roleReplyTimer = nil
    self.lastRoleSnapshot = self.now()
    local keys = {}
    for guid, r in pairs(self.core.db.roles) do
        if self.core:ResolveGuid(guid) and M.CanRelayRole(self.core.me, guid, r) then keys[#keys + 1] = guid end
    end
    if #keys == 0 then return end
    table.sort(keys)
    self.roleSnapshot, self.roleIndex = keys, 1
    if self.core:CanEdit() then
        self:Enqueue("W|" .. self.core.guild .. "|" .. M.RoleDigest(self.core.db), "rolebegin", true)
    elseif not self.sendTimer then self:Pump() end
end
function Sync:ScheduleRoles()
    if self.roleReplyTimer or self.roleSnapshot or self.now() - (self.lastRoleSnapshot or -100) < 15 then return end
    local delay = 0.6
    for i = 1, #self.core.me.guid do delay = delay + self.core.me.guid:byte(i) / 1000 end
    self.roleReplyTimer = self.schedule(delay, function() self:RoleSnapshot() end)
end
function Sync:Record(key, record)
    if self.core:CanEdit() then
        self:Enqueue(M.RecordMessage(self.core.guild, key, record), "r" .. key, true)
    end
end
function Sync:Snapshot()
    self.replyTimer = nil
    if not self.core:CanEdit() then return end
    self.lastSnapshot = self.now()
    local digest = M.Digest(self.core.db)
    self:Enqueue("B|" .. self.core.guild .. "|" .. digest, "begin", true)
    self:SendSlots(0, M.SLOTS)
end
function Sync:SendSlots(first, last)
    for team = 1, M.TEAMS do
        for slot = first, last do
            local key = M.SlotKey(team,slot)
            local r = self.core.db.records[key]
            if r then self:Enqueue(M.RecordMessage(self.core.guild, key, r), "r" .. key) end
        end
    end
end
function Sync:RequestProfile(name)
    local member = self.core:Resolve(name)
    if not member then return end
    if self.core.me and member.guid == self.core.me.guid then
        self:ShareProfile()
        self.core:Changed()
        return
    end
    self:Enqueue("Q|" .. self.core.guild .. "|" .. member.name, "q" .. member.name, true)
end
function Sync:ShareProfile()
    local c = self.core
    if not self.active or not c.me then return end
    local p = c:OwnProfile()
    if not p or not c.me then return end
    self.profileSent = self.now()
    self:Enqueue(table.concat({"P", c.guild, c.me.name, p[1], p[2], p[3]}, "|"), "profile", true)
    local name = c.me.name:lower()
    local os = c.db.offSpecs[name]
    if os and M.OwnOffSpec(c.me,name,os[2],os[3]) then self:OffSpecRecord(name,os) end
end
function Sync:ScheduleSnapshot(bench)
    local timer = bench and "benchTimer" or "replyTimer"
    local last = bench and (self.lastBench or -100) or self.lastSnapshot
    if not self.core:CanEdit() or self[timer] or self.now() - last < 15 then return end
    local delay = 0.4
    for i = 1, #self.core.me.guid do delay = delay + self.core.me.guid:byte(i) / 1000 end
    self[timer] = self.schedule(delay, function()
        if not bench then self:Snapshot(); return end
        self.benchTimer = nil
        if not self.core:CanEdit() then return end
        self.lastBench = self.now()
        self:Enqueue("bb|" .. self.core.guild .. "|" .. M.BenchDigest(self.core.db), "benchbegin", true)
        self:SendSlots(M.SLOTS + 1, M.ROSTER_SLOTS)
    end)
end
function Sync:Receive(prefix, text, channel, sender)
    local c = self.core
    if not self.active or prefix ~= PREFIX or channel ~= "GUILD" or type(text) ~= "string" or #text > 255 then return end
    local member = c:Resolve(sender)
    if not member or (c.me and member.guid == c.me.guid) then return end
    local f = M.Split(text)
    if not f or f[2] ~= c.guild then return end
    local kind = f[1]
    if (kind == "Z" or kind == "z" or kind == "Y" or kind == "y"
        or kind=="Zh" or kind=="Zi" or kind=="Zq" or kind=="Zp") and addon.Armory then
        addon.Armory.Receive(self, member, f)
    elseif (kind == "q" or kind == "r") and addon.Recipes then
        addon.Recipes.Receive(self, member, f)
    elseif kind == "k" and #f == 7 then
        if not c:CanEdit(member) then return end
        local team, day = tonumber(f[3]), tonumber(f[4])
        if M.MergeAttendanceState(c.db, team, day, {tonumber(f[5]), f[6], tonumber(f[7])}) then
            if c.AttendanceChanged then c:AttendanceChanged(team, day) end
        end
    elseif (kind == "g" and #f == 10) or (kind == "j" and #f == 12) then
        if not c:CanEdit(member) then return end
        local team, day, slot = tonumber(f[3]), tonumber(f[4]), tonumber(f[5])
        local r = {tonumber(f[6]), f[7], f[8], tonumber(f[9]), tonumber(f[10])}
        local state = kind == "j" and {tonumber(f[11]), "Player-" .. f[12], 1} or nil
        if M.MergeAttendance(c.db, team, day, slot, r, state) then
            if c.AttendanceChanged then c:AttendanceChanged(team, day) end
        end
    elseif (kind == "h" or kind == "i") and (#f == 4 or #f == 5) then
        local team = tonumber(f[3]); if not M.Integer(team, 1, M.TEAMS) then return end
        if #f == 5 and f[5] ~= "2" then return end
        -- Old clients cannot consume managed generations. Avoid repeatedly
        -- sending histories they cannot reconcile, while preserving legacy data.
        if #f == 4 then
            for _, rows in pairs(c.db.attendance[team] or {}) do if rows.state then return end end
        end
        local same = f[4] == M.AttendanceDigest(c.db, team)
        if kind == "h" and not same then self:ScheduleAttendance(team)
        elseif kind == "i" and same and c:CanEdit(member) and self.attendanceReplyTimers and self.attendanceReplyTimers[team] then
            self.attendanceReplyTimers[team]:Cancel(); self.attendanceReplyTimers[team] = nil
        end
    elseif kind == "d" and #f == 7 then
        if not c:CanEdit(member) and not M.OwnOffSpec(member, f[3], f[5], tonumber(f[6])) then return end
        local r = {tonumber(f[4]), f[5], tonumber(f[6]), tonumber(f[7])}
        if M.MergeOffSpec(c.db, f[3], r) then
            if c.OffSpecChanged then c:OffSpecChanged() else c:Changed() end
        end
    elseif kind == "e" and #f == 3 then
        if f[3] ~= M.OffSpecDigest(c.db) then self:ScheduleOffSpecs() end
    elseif kind == "f" and #f == 3 and c:CanEdit(member) then
        if f[3] == M.OffSpecDigest(c.db) and self.offSpecReplyTimer then
            self.offSpecReplyTimer:Cancel(); self.offSpecReplyTimer = nil
        end
    elseif kind == "SS" and #f == 7 and c:CanEdit(member) then
        if M.MergeStone(c.db,tonumber(f[3]),{tonumber(f[4]),f[5],f[6],f[7]}) then c:Changed() end
    elseif kind == "ss" and #f == 3 and c:CanEdit() and self.now() - (self.lastStone or -100) >= 15
        and next(c.db.stones) and f[3] ~= M.StoneDigest(c.db) then
        self.lastStone = self.now()
        for id, record in pairs(c.db.stones) do self:StoneRecord(id,record) end
    elseif kind == "a" and #f == 6 then
        if not c:CanEdit(member) then return end
        local key, r = tonumber(f[3]), {tonumber(f[4]), f[5], f[6]}
        if M.MergeTeamAssistant(c.db, key, r) then
            if c.TeamAssistantChanged then c:TeamAssistantChanged(key, r) else c:Changed() end
        end
    elseif kind == "b" and #f == 3 then
        if f[3] ~= M.TeamAssistantDigest(c.db) then self:ScheduleTeamAssistants() end
    elseif kind == "c" and #f == 3 and c:CanEdit(member) then
        if f[3] == M.TeamAssistantDigest(c.db) and self.assistantReplyTimer then
            self.assistantReplyTimer:Cancel(); self.assistantReplyTimer = nil
        end
    elseif kind == "G" and #f == 6 then
        if not c:CanEdit(member) then return end
        local team, r = tonumber(f[3]), {tonumber(f[4]), f[5], f[6]}
        if M.MergeTeamLeader(c.db, team, r) then
            if c.TeamLeaderChanged then c:TeamLeaderChanged() else c:Changed() end
        end
    elseif kind == "M" and #f == 3 then
        if f[3] ~= M.TeamLeaderDigest(c.db) then self:ScheduleTeamLeaders() end
    elseif kind == "N" and #f == 3 and c:CanEdit(member) then
        if f[3] == M.TeamLeaderDigest(c.db) and self.teamLeaderReplyTimer then
            self.teamLeaderReplyTimer:Cancel(); self.teamLeaderReplyTimer = nil
        end
    elseif kind == "S" and #f == 7 then
        if not c:CanEdit(member) then return end
        local team, r = tonumber(f[3]), {tonumber(f[4]), f[5], tonumber(f[6]), tonumber(f[7])}
        if M.MergeSchedule(c.db, team, r) then
            if c.ScheduleChanged then c:ScheduleChanged() else c:Changed() end
        end
    elseif kind == "I" and #f == 3 then
        if f[3] ~= M.ScheduleDigest(c.db) then self:ScheduleSchedules() end
    elseif kind == "J" and #f == 3 and c:CanEdit(member) then
        if f[3] == M.ScheduleDigest(c.db) and self.scheduleReplyTimer then
            self.scheduleReplyTimer:Cancel(); self.scheduleReplyTimer = nil
        end
    elseif kind == "C" and #f == 8 then
        if not c:ResolveGuid(f[3]) or not M.CanRelayCooldown(member, f[3]) then return end
        local r = {}; for i = 4, 8 do r[i - 3] = tonumber(f[i]) end
        local now = c.CooldownTime and c:CooldownTime() or c:WallTime()
        if M.MergeCooldown(c.db, f[3], r, now) then
            if c.CooldownChanged then c:CooldownChanged() else c:Changed() end
        end
    elseif kind == "T" and #f == 3 then
        if f[3] ~= M.CooldownDigest(c.db) then self:ScheduleCooldowns() end
    elseif kind == "U" and #f == 3 and c:CanEdit(member) then
        if f[3] == M.CooldownDigest(c.db) and self.cooldownReplyTimer then
            self.cooldownReplyTimer:Cancel(); self.cooldownReplyTimer = nil
        end
    elseif kind == "F" and #f == 12 then
        if not c:ResolveGuid(f[3]) or not M.CanSetRole(member, f[3]) then return end
        local r = {}
        for i = 4, 12 do r[i - 3] = tonumber(f[i]) end
        if M.MergeProfession(c.db, f[3], r) then c:Changed() end
    elseif kind == "E" and (#f == 2 or #f == 3) then
        if #f == 2 or f[3] ~= M.ProfessionDigest(c.db) then self:ScheduleProfessions() end
    elseif kind == "D" and #f == 3 and c:CanEdit(member) then
        if f[3] == M.ProfessionDigest(c.db) and self.profReplyTimer then
            self.profReplyTimer:Cancel(); self.profReplyTimer = nil
        end
    elseif kind == "L" and #f == 6 then
        local guid = f[3]
        local r = {tonumber(f[4]), f[5], tonumber(f[6])}
        if not c:ResolveGuid(guid) or not M.ValidRole(guid, r) or not M.CanRelayRole(member, guid, r) then return end
        if M.MergeRole(c.db, guid, r) then c.status = "Role updated by " .. member.name; c:Changed() end
    elseif kind == "V" and #f == 3 then
        if f[3] ~= M.RoleDigest(c.db) then self:ScheduleRoles() end
    elseif kind == "W" and #f == 3 and c:CanEdit(member) then
        if f[3] == M.RoleDigest(c.db) and self.roleReplyTimer then
            self.roleReplyTimer:Cancel(); self.roleReplyTimer = nil
        end
    elseif kind == "R" and #f == 9 then
        if not c:CanEdit(member) then return end
        local key = tonumber(f[3])
        local r = {tonumber(f[4]), f[5], f[6], tonumber(f[7]), tonumber(f[8]), tonumber(f[9])}
        -- Only legacy team headers may omit the palette ID.
        if key and key % 100 == 0 and f[7] ~= "" and r[4] == nil then return end
        if M.Merge(c.db, key, r) then
            c.status = "Updated by " .. member.name
            c:Changed()
        end
    elseif kind == "A" then
        return -- Ignore access settings sent by older addon versions.
    elseif (kind == "bh" or (kind == "bb" and c:CanEdit(member))) and #f == 3 and c:CanEdit() then
        if f[3] ~= M.BenchDigest(c.db) then self:ScheduleSnapshot(true)
        elseif kind == "bb" and self.benchTimer then
            self.benchTimer:Cancel()
            self.benchTimer = nil
        end
    elseif kind == "H" and #f == 3 then
        if not c:CanEdit() then return end
        if f[3] == M.Digest(c.db) then
            if self.now() - (self.lastAck or -100) >= 10 then
                self.lastAck = self.now()
                self:Enqueue("K|" .. c.guild .. "|" .. f[3], "ack")
            end
        else self:ScheduleSnapshot() end
    elseif kind == "B" and #f == 3 and c:CanEdit(member) then
        -- Equal copies nominate the first responder; different copies still
        -- contribute their records, merging edits made while disconnected.
        if f[3] == M.Digest(c.db) and self.replyTimer then
            self.replyTimer:Cancel()
            self.replyTimer = nil
        elseif f[3] ~= M.Digest(c.db) then self:ScheduleSnapshot() end
    elseif kind == "K" and #f == 3 and c:CanEdit(member) and f[3] == M.Digest(c.db) then
        c.status = "Roster matches " .. member.name
        c:Changed()
    elseif kind == "ph" and #f == 2 and c.me and not self.profileTimer then
        -- A newly connected peer missed our original report. Coalesce arrivals
        -- and spread replies so a raid logging in together avoids a burst.
        local delay = math.max(0, 30 - (self.now() - (self.profileSent or -30)))
        self.profileTimer = self.schedule(delay + math.random() * 4, function()
            self.profileTimer = nil
            self:ShareProfile()
        end)
    elseif kind == "Q" and #f == 3 and c.me and f[3] == c.me.name then
        if self.now() - (self.lastOwnProfile or -100) >= 5 then
            self.lastOwnProfile = self.now()
            self:ShareProfile()
        end
    elseif kind == "P" and #f == 6 and (f[3] == member.name or c:Resolve(f[3]) == member) then
        local class, spec, role = tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
        if class ~= member.classID or not M.specs[class] or not M.Integer(spec, 0, 3)
            or not M.Integer(role, 0, 4) then return end
        local previous = c.db.profiles[member.name]
        if previous and previous[1] == class and previous[2] == spec and previous[3] == role
            and self.now() - (self.lastProfile[member.name] or -100) < 2 then return end
        self.lastProfile[member.name] = self.now()
        if addon.Armory and addon.Armory.PeerOnline then addon.Armory.PeerOnline(self,member) end
        c:StoreProfile(member.name, {class, spec, role, c:WallTime()})
        c:Changed()
    end
end
