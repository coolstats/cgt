local _, addon = ...
local R, M, categories = addon.RaidLeader, addon.Model, addon.Consumables.usageCategory
local U = {rows = {}, pulls = {}, events = CreateFrame("Frame")}
addon.RaidUsage = U

-- A leader owns the visible log. A responding client needs only its own
-- counters, which expire if the leader leaves or stops renewing the request.
local session
local function safe(v) return not issecretvalue or not issecretvalue(v) end
local function read(fn, ...)
    local ok, value = pcall(fn, ...)
    if ok and safe(value) then return value end
end
local function cancel(key)
    if U[key] then U[key]:Cancel(); U[key] = nil end
end
local function later(key, delay, fn)
    if U[key] then return end
    U[key] = C_Timer.NewTimer(delay, function() U[key] = nil; fn() end)
end
local function paint()
    if R.view == "usage" then R:RefreshRows() end
end
local function participant(guid, display)
    return {guid = guid, display = display, counts = {}, localCounts = {}, totals = {}, last = {}}
end
local authorized = R.IsLeader
local function available()
    return not R.MessagesBlocked() and read(InCombatLockdown) == false
end

-- Each player tags their own observations at the encounter boundary. A
-- delayed raid total alone can never establish when an item was used.
local function closePull(s, result)
    local p = s.pull
    if not p then return end
    p.ended, p.result, s.pull = GetTime(), result, nil
    if s ~= U then p.pending = true end
    if s == U then paint() end
end
local function startPull(s, id, name)
    if not safe(id) or not M.Integer(id, 1, 10000000) then return end
    if s.pull and s.pull.id == id then return end
    closePull(s, "Interrupted")
    local clock = addon.Core:CooldownTime()
    local p = {id = id, stamp = clock, started = GetTime(), items = {}, rows = {}, total = 0}
    if s == U then
        p.name = safe(name) and type(name) == "string" and name ~= "" and name or ("Boss " .. id)
        U.tries[id] = (U.tries[id] or 0) + 1
        p.attempt = U.tries[id]
        for _, row in ipairs(U.rows) do
            if row.member then p.rows[row.guid] = {counts = {}, own = {}, last = {}} end
        end
    else p.rows[s.me] = {counts = {}, own = {}, last = {}} end
    s.pull = p
    if #s.pulls == (s == U and 100 or 3) then
        local expired = table.remove(s.pulls, 1)
        if U.selected == expired then U.selected = nil end
    end
    s.pulls[#s.pulls + 1] = p
    if s == U then paint() end
end
local function findPull(s, id, stamp)
    local match
    for i = #s.pulls, 1, -1 do
        local p = s.pulls[i]
        if p.id == id and math.abs(p.stamp - stamp) <= 3 then
            if match then return end -- Ambiguous start times.
            match = p
        end
    end
    return match
end
local function sendCounts(s, counts, suffix)
    local prefix = "u|" .. s.id .. "|" .. s.me .. "|"
    local data = ""
    for id, count in pairs(counts) do
        local entry = id .. ":" .. count
        if #prefix + #data + #entry + #suffix + 1 > 250 then
            R.SendAddon(prefix .. data .. suffix, "WHISPER", s.source.name)
            data = ""
        end
        data = data == "" and entry or (data .. "," .. entry)
    end
    return R.SendAddon(prefix .. data .. suffix, "WHISPER", s.source.name)
end
local function sendTotals()
    local s = session
    if not s or s == U or R.MessagesBlocked() or s.category ~= R.InstanceCategory() or GetTime() >= s.expires
        or read(UnitGUID, s.source.unit) ~= s.source.guid or not authorized(s.source.unit) then return end
    sendCounts(s, s.own.counts, "")
    for _, p in ipairs(s.pulls) do
        if p.pending and sendCounts(s, p.rows[s.me].counts, "|" .. p.id .. ":" .. p.stamp) then
            p.pending = nil
        end
    end
end
local function update(row, id, remote, pull)
    local category = categories[id]
    local changed = false
    if pull then
        local detail = pull.rows[row.guid]
        if not detail then return end
        local before = detail.counts[id] or 0
        if not remote then detail.own[id] = (detail.own[id] or 0) + 1 end
        local n = remote or detail.own[id]
        if n > before then
            local delta = n - before
            detail.counts[id], detail.last[id] = n, math.min(pull.ended or GetTime(), GetTime())
            detail.totals = detail.totals or {}
            detail.totals[category] = (detail.totals[category] or 0) + delta
            pull.items[id], pull.total = (pull.items[id] or 0) + delta, pull.total + delta
            row.pullTotals = row.pullTotals or {}
            row.pullTotals[id] = (row.pullTotals[id] or 0) + delta
            if session ~= U then pull.pending = true end
            changed = true
        end
    end
    if not remote then row.localCounts[id] = math.min(9999, (row.localCounts[id] or 0) + 1) end
    -- Reports overlap local observations. Only distinct pulls can be summed.
    local previous = row.counts[id] or 0
    local count = math.max(remote or row.localCounts[id], row.pullTotals and row.pullTotals[id] or 0)
    if count > previous then
        row.counts[id], row.last[id] = count, GetTime()
        row.totals[category] = (row.totals[category] or 0) + count - previous
        if session == U then
            U.total = U.total + count - previous
            U.items[id] = (U.items[id] or 0) + count - previous
        end
        changed = true
    end
    if changed then
        if session == U then later("paint", 0.08, paint)
        else later("send", 0.35, sendTotals) end
    end
end

-- A fresh scan after combat may see an effect that existed before the
-- pull. Only use readable application times for retrospective attribution.
local function auraPull(aura, left)
    if not left or not safe(aura.duration) or type(aura.duration) ~= "number" or aura.duration <= 0 then return end
    local applied = aura.expirationTime - aura.duration
    for i = #session.pulls, 1, -1 do
        local p = session.pulls[i]
        if p.started <= applied then
            if applied <= (p.ended or GetTime()) then return p end
            return
        end
    end
end

-- Seed on the first readable sample. Never infer a use from a login, a
-- partial scan, a weapon swap, or a repeated readiness check.
local function sample(row)
    local member = row.member
    if not member or not member.online or read(UnitGUID, member.unit) ~= row.guid then return end
    local current, applied = {}, {}
    local complete = R:ScanAuras(member, function(aura, left)
        local id = aura.spellId
        if categories[id] and categories[id] <= addon.Consumables.lastAuraColumn then
            current[id] = left and aura.expirationTime or 0
            if #session.pulls > 0 then applied[id] = auraPull(aura, left) end
        end
    end)
    if not complete and not row.active then return end
    if row.active then
        for id, expiry in pairs(current) do
            local old = row.active[id]
            if not old or (old > 0 and expiry > old + 1) then update(row, id, nil, applied[id]) end
        end
    end
    if complete then row.active = current
    else
        -- Preserve the previous state for any aura the API couldn't expose.
        for id, expiry in pairs(current) do row.active[id] = expiry end
    end
end
local function flush()
    if not session or not available() then return end
    for row in pairs(session.dirty) do session.dirty[row] = nil; sample(row) end
end
local function roster()
    if not session or not available() then return end
    local s, members = session, R:Members()
    if members.expected == 0 or s.category ~= members.category then U:Stop(); return end
    if #members < members.expected then return end
    if s ~= U then
        for _, m in ipairs(members) do
            if m.guid == s.source.guid and authorized(m.unit) then s.source = m; return end
        end
        U:Stop(); return
    end
    if not authorized("player") then U:Stop(); return end
    local changed = not U.members or members.key ~= U.members.key
    U.members, U.kind = members, members.kind
    for _, row in ipairs(U.rows) do row.member = nil end
    for _, m in ipairs(members) do
        local row = U.byGuid[m.guid]
        if not row and #U.rows < 80 then
            row = participant(m.guid, m.display)
            U.byGuid[m.guid], U.rows[#U.rows + 1] = row, row
        end
        if row then
            row.member, row.display = m, m.display
            local ok, _, class = pcall(UnitClass, m.unit)
            if ok and safe(class) and type(class) == "string" then row.class = class end
            if not m.online then row.active = nil
            elseif not row.active then sample(row) end
        end
    end
    for _, row in ipairs(U.rows) do if not row.member then row.active, row.peer = nil, nil end end
    table.sort(U.rows, function(a, b)
        if (a.member == nil) ~= (b.member == nil) then return a.member ~= nil end
        return a.display < b.display
    end)
    if changed then R.SendAddon("U|" .. U.id, members.channel) end
    paint()
end
local function tick()
    if not session then return end
    -- Long encounters can block every heartbeat. Retain the counters until
    -- communication resumes, then allow one heartbeat to renew the request.
    if session ~= U and GetTime() >= session.expires then
        if available() then U:Stop(); return end
        session.expires = GetTime() + 90
    end
    if session == U then
        if not R.MessagesBlocked() and authorized("player") and U.members and U.category == R.InstanceCategory() then
            R.SendAddon("U|" .. U.id, U.members.channel)
        end
        paint()
    end
    later("tick", 60, tick)
end
local function listen(s)
    session, s.dirty, s.pulls = s, {}, {}
    for _, event in ipairs({"UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED", "GROUP_ROSTER_UPDATE",
        "PARTY_LEADER_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
        "ENCOUNTER_START", "ENCOUNTER_END", "ADDON_RESTRICTION_STATE_CHANGED", "GROUP_LEFT", "PLAYER_LOGOUT"}) do
        U.events:RegisterEvent(event)
    end
    later("tick", 60, tick)
end
function U:Start()
    local me, members = read(UnitGUID, "player"), R:Members()
    local allowed, why = R:CanAct()
    if not allowed or not M.Guid(me) or not members.key or #members ~= members.expected then
        self.error = why or "Waiting for a readable group roster. Try again."
        paint(); return
    end
    self.error = nil
    if session then self:Stop() end
    self.active, self.me, self.id = true, me, R:RequestID(me)
    self.rows, self.byGuid, self.items, self.total = {}, {}, {}, 0
    self.started, self.ended, R.offset = GetTime(), nil, 0
    self.selected, self.tries, self.usedOnly = nil, {}, nil
    self.category, self.kind = members.category, members.kind
    listen(self); roster()
end
function U:Stop()
    if not session then return end
    closePull(session, "Stopped")
    self.events:UnregisterAllEvents()
    for _, key in ipairs({"send", "paint", "tick", "sample", "roster"}) do cancel(key) end
    if session == self then
        if self.members and self.category == R.InstanceCategory() then R.SendAddon("X|" .. self.id, self.members.channel) end
        self.active, self.ended = nil, GetTime()
        self.byGuid, self.members, self.dirty = nil, nil, nil
        for _, row in ipairs(self.rows) do row.localCounts, row.active, row.cast = nil, nil, nil end
    end
    session = nil
    paint()
end

function U:Receive(f, channel, source, members, isLeader)
    if f[1] == "u" then
        if (#f ~= 4 and #f ~= 5) or channel ~= "WHISPER" or not self.active or self.id ~= f[2] or source.guid ~= f[3]
            or source.guid == self.me or R.MessagesBlocked() or not authorized("player") then return end
        local row = self.byGuid[source.guid]
        if not row or not row.member then return end
        local pull
        if f[5] then
            local boss, stamp = f[5]:match("^(%d+):(%d+)$")
            if not boss then return end
            pull = findPull(self, tonumber(boss), tonumber(stamp))
            if not pull or not pull.rows[row.guid] then return end
        end
        local data = {}
        if f[4] ~= "" then
            for pair in (f[4] .. ","):gmatch("(.-),") do
                local id, count = pair:match("^(%d+):(%d+)$")
                id, count = tonumber(id), tonumber(count)
                if not (categories[id] or addon.Consumables.retiredUsage[id])
                    or not M.Integer(count, 1, 9999) or data[id] then return end
                data[id] = count
            end
        end
        for id, count in pairs(data) do
            if categories[id] then update(row, id, count, pull) end
        end
        if not row.peer or (pull and not pull.rows[row.guid].peer) then
            row.peer = true
            if pull then pull.rows[row.guid].peer = true end
            later("paint", 0.08, paint)
        end
        return
    end
    local me = read(UnitGUID, "player")
    if self.active or #f ~= 2 or channel ~= members.channel or not M.Guid(me) or source.guid == me
        or #f[2] > 80 or f[2]:match("^(.-):%d+:%d+$") ~= source.guid then return end
    if session and session.category ~= members.category then self:Stop() end
    if session and session.source.guid ~= source.guid then return end
    if f[1] == "X" then
        if session and session.id == f[2] then self:Stop() end
        return
    end
    if not isLeader then return end
    if session and session.id ~= f[2] then self:Stop() end
    if not session then
        local own = participant(me)
        own.member = {unit = "player", online = true, guid = me}
        listen({id = f[2], me = me, own = own, source = source, category = members.category})
        if available() then sample(own) else session.dirty[own] = true end
    end
    session.expires, session.source = GetTime() + 150, source
    -- A leader may still be locked down when the first reply goes out.
    -- Repeat the latest completed pull once on the next heartbeat.
    local latest = session.pulls[#session.pulls]
    if latest and latest.ended and not latest.repeated then latest.pending, latest.repeated = true, true end
    later("send", 0.35, sendTotals)
end
U.events:SetScript("OnEvent", function(_, event, unit, cast, id, groupSize, success)
    if not session then return end
    if event == "GROUP_LEFT" then
        -- Leaving a different home party must not interrupt an instance log.
        local category = session.category or LE_PARTY_CATEGORY_HOME
        if category and safe(unit) and type(unit) == "number" and unit ~= category then return end
        U:Stop(); return
    end
    if event == "PLAYER_LOGOUT" then U:Stop(); return end
    if event == "ENCOUNTER_START" then startPull(session, unit, cast); return end
    if event == "ENCOUNTER_END" then
        if session.pull and safe(unit) and session.pull.id == unit then
            closePull(session, safe(success) and (success == 1 and "Kill" or success == 0 and "Wipe") or "Ended")
            if session ~= U then later("send", 0.5, sendTotals) end
        end
        return
    end
    if event ~= "UNIT_AURA" and event ~= "UNIT_SPELLCAST_SUCCEEDED" then
        later("roster", 0.25, roster)
        if event ~= "GROUP_ROSTER_UPDATE" and event ~= "PARTY_LEADER_CHANGED" then
            if event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then
                if session == U then
                    for _, row in ipairs(U.rows) do if row.member then session.dirty[row] = true end end
                else
                    session.dirty[session.own] = true
                    if session.expires <= GetTime() then session.expires = GetTime() + 90 end
                end
            end
            later("sample", 0.4, flush)
            if session ~= U then later("send", 0.5, sendTotals) end
        end
        return
    end
    if not safe(unit) or type(unit) ~= "string" then return end
    if unit ~= "player" and (session ~= U or not (unit:match("^raid%d+$") or unit:match("^party%d+$"))) then return end
    local guid = read(UnitGUID, unit)
    local row = session == U and U.byGuid[guid] or (guid == session.me and session.own)
    if not row or not row.member then return end
    if event == "UNIT_AURA" then
        session.dirty[row] = true
        if not U.sample and available() then later("sample", 0.18, flush) end
    elseif safe(id) and categories[id] and categories[id] > addon.Consumables.lastAuraColumn
        and safe(cast) and type(cast) == "string" and cast ~= "" and cast ~= row.cast then
        row.cast = cast
        update(row, id, nil, session.pull)
    end
end)
