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
    if self.sendTimer then self.sendTimer:Cancel() end
    if self.replyTimer then self.replyTimer:Cancel() end
    if self.roleReplyTimer then self.roleReplyTimer:Cancel() end
    if self.profReplyTimer then self.profReplyTimer:Cancel(); self.profReplyTimer = nil end
    self.roleSnapshot, self.profSnapshot, self.profIndex = nil, nil, nil
    if self.onyxiaRequest then self.onyxiaRequest.timer:Cancel(); self.onyxiaRequest = nil end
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
    if not self.sendTimer and not self.fillingRoles and not self.fillingProfessions then self:Pump() end
    return true
end
function Sync:Pump()
    self.sendTimer = nil
    if not self.active then return end
    self:FillRoles()
    self:FillProfessions()
    if not self.active or #self.queue == 0 then return end
    local item = self.queue[1]
    -- Permissions can change while a snapshot is waiting in the queue.
    local kind = item.text:sub(1, 1)
    local permitted = (kind ~= "R" or self.core:CanEdit()) and kind ~= "A"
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
    local sent = permitted and self.transport(PREFIX, item.text, "GUILD")
    item.tries = item.tries + 1
    if not permitted or sent or item.tries >= 4 then
        table.remove(self.queue, 1)
        if item.key then self.keys[item.key] = nil end
        if permitted and not sent then self.core.status = "Send delayed; next sync will retry" end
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
    self:Enqueue("V|" .. self.core.guild .. "|" .. M.RoleDigest(self.core.db), "rolehello")
    self:ShareProfessions()
    if force or not self.profIntroduced then
        self.profIntroduced = true
        self:Enqueue("E|" .. self.core.guild, "profhello")
    else
        self:Enqueue("E|" .. self.core.guild .. "|" .. M.ProfessionDigest(self.core.db), "profhello")
    end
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
    for team = 1, 4 do
        for slot = 0, M.SLOTS do
            local key = team * 100 + slot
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
function Sync:RequestOnyxia(name, callback)
    local c = self.core
    local member = c:Resolve(name)
    if not member or not c.me then callback(2); return end
    if self.onyxiaRequest then self.onyxiaRequest.timer:Cancel(); self.onyxiaRequest = nil end
    if member.guid == c.me.guid then callback(c:OwnOnyxiaStatus()); return end
    if member.online == false then callback(2); return end
    self.requestSerial = (self.requestSerial or 0) + 1
    local request = {name = member.name, nonce = c.me.guid .. ":" .. c:WallTime() .. ":" .. self.requestSerial, callback = callback}
    request.timer = self.schedule(8, function()
        if self.onyxiaRequest == request then self.onyxiaRequest = nil; callback(2) end
    end)
    self.onyxiaRequest = request
    self:Enqueue(table.concat({"O", c.guild, member.name, request.nonce}, "|"), "onyxia", true)
end
function Sync:ShareProfile()
    local c = self.core
    local p = c:OwnProfile()
    if not p or not c.me then return end
    self:Enqueue(table.concat({"P", c.guild, c.me.name, p[1], p[2], p[3]}, "|"), "profile", true)
end
function Sync:ScheduleSnapshot()
    if not self.core:CanEdit() or self.replyTimer or self.now() - self.lastSnapshot < 15 then return end
    local delay = 0.4
    for i = 1, #self.core.me.guid do delay = delay + self.core.me.guid:byte(i) / 1000 end
    self.replyTimer = self.schedule(delay, function() self:Snapshot() end)
end
function Sync:Receive(prefix, text, channel, sender)
    local c = self.core
    if not self.active or prefix ~= PREFIX or channel ~= "GUILD" or type(text) ~= "string" or #text > 255 then return end
    local member = c:Resolve(sender)
    if not member or (c.me and member.guid == c.me.guid) then return end
    local f = M.Split(text)
    if not f or f[2] ~= c.guild then return end
    local kind = f[1]
    if kind == "F" and #f == 12 then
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
    elseif kind == "O" and #f == 4 and c.me and f[3] == c.me.name and M.CleanText(f[4], 80) then
        if self.now() - (self.lastOnyxiaReply or -100) < 2 then return end
        self.lastOnyxiaReply = self.now()
        self:Enqueue(table.concat({"Y", c.guild, c.me.name, f[4], c:OwnOnyxiaStatus()}, "|"), "onyxiareply", true)
    elseif kind == "Y" and #f == 5 and self.onyxiaRequest then
        local request, status = self.onyxiaRequest, tonumber(f[5])
        if f[3] == member.name and f[3] == request.name and f[4] == request.nonce and M.Integer(status, 0, 2) then
            request.timer:Cancel(); self.onyxiaRequest = nil; request.callback(status)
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
        if M.Merge(c.db, key, r) then
            c.status = "Updated by " .. member.name
            c:Changed()
        end
    elseif kind == "A" then
        return -- Ignore access settings sent by older addon versions.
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
    elseif kind == "Q" and #f == 3 and c.me and f[3] == c.me.name then
        if self.now() - (self.lastOwnProfile or -100) >= 5 then
            self.lastOwnProfile = self.now()
            self:ShareProfile()
        end
    elseif kind == "P" and #f == 6 and f[3] == member.name then
        local class, spec, role = tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
        if class ~= member.classID or not M.specs[class] or not M.Integer(spec, 0, 3)
            or not M.Integer(role, 0, 4) then return end
        if self.now() - (self.lastProfile[member.name] or -100) < 2 then return end
        self.lastProfile[member.name] = self.now()
        c:StoreProfile(member.name, {class, spec, role, c:WallTime()})
        c:Changed()
    end
end
