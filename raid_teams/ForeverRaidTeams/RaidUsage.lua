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
    -- Older clients reject an entire packet containing an unknown spell.
    local batches = {"", "", ""}
    for id, count in pairs(counts) do
        local entry = id .. ":" .. count
        local column = addon.Consumables.usageColumns[categories[id]]
        local batch = (column and column.reportBatch) or 1
        if id == 16666 or id == 11405 or categories[id] == categories[23063] then batch = 2 end
        local data = batches[batch]
        if #prefix + #data + #entry + #suffix + 1 > 250 then
            if not R.SendAddon(prefix .. data .. suffix, "WHISPER", s.source.name) then return false end
            data = ""
        end
        batches[batch] = data == "" and entry or (data .. "," .. entry)
    end
    for i, data in ipairs(batches) do
        if data ~= "" or (i == 1 and not next(counts)) then
            if not R.SendAddon(prefix .. data .. suffix, "WHISPER", s.source.name) then return false end
        end
    end
    return true
end
local upgrades = addon.Consumables.upgrades
local function sendTotals()
    local s = session
    if not s or s == U or GetTime() >= s.expires then return end
    cancel("retry")
    local sent = not R.MessagesBlocked() and s.category == R.InstanceCategory()
        and read(UnitGUID, s.source.unit) == s.source.guid and authorized(s.source.unit)
        and sendCounts(s, s.own.counts, "")
    if sent then
        -- Only report our own observations. The leader chooses the text
        -- from the same allowlist and authenticates the session and sender.
        if s.own.tipUses and read(IsInRaid, s.category) == true then
            for _, use in ipairs(s.own.tipUses) do
                if not use.done then
                    local report = "u|" .. s.id .. "|" .. s.me .. "|w" .. use.id .. ":" .. use.at
                    if not R.SendAddon(report, "WHISPER", s.source.name) then sent = false; break end
                    use.done = true
                end
            end
        end
        if s.nextSpec then
            if R.SendAddon("u|" .. s.id .. "|" .. s.me .. "|" .. s.nextSpec, "WHISPER", s.source.name) then
                s.specTag, s.specSent, s.nextSpec = s.nextSpec, GetTime(), nil
            end
        end
        for _, p in ipairs(s.pulls) do
            if p.pending then
                sent = sendCounts(s, p.rows[s.me].counts, "|" .. p.id .. ":" .. p.stamp)
                if not sent then break end
                p.pending = nil
            end
        end
    end
    if sent then s.backoff = nil
    else
        s.backoff = math.min(10, (s.backoff or 1) * 2)
        later("retry", s.backoff, sendTotals)
    end
end
local function whisperTips()
    if session ~= U or not available() then return end
    local nextDelay
    for _, row in ipairs(U.rows) do
        if row.tipUses then
            for _, use in ipairs(row.tipUses) do
                if not use.done then
                    local choice = upgrades[use.id]
                    local ok, wait
                    if choice then
                        local text = "CGT: You used " .. choice[1] .. ". For a stronger effect, try " .. choice[2] .. " next time."
                        ok, wait = R:WhisperUpgrade(row.member, U.category, text)
                    end
                    if wait then nextDelay = math.min(nextDelay or wait, wait); break end
                    use.done = true
                    if ok then nextDelay = 0.8; break end
                end
            end
        end
    end
    if nextDelay then later("tipTimer", math.max(0.1, nextDelay), whisperTips) end
end
local function noteUpgrade(row, id, source, stamp, key)
    local choice = upgrades[id]
    if not choice or read(IsInRaid, session.category) ~= true then return end
    if session == U and (row.guid == U.me or read(UnitIsGroupLeader, "player", U.category) ~= true) then return end
    local now = addon.Core:CooldownTime()
    stamp = stamp or now
    if stamp > now + 3 or (session == U and stamp < now - (GetTime() - U.started) - 3) then return end
    -- Match one cast, one aura and one private report to each use. Compare
    -- use times, not delivery times: reports can arrive together after combat.
    row.tipUses = row.tipUses or {}
    local match, distance
    for i = #row.tipUses, 1, -1 do
        local use = row.tipUses[i]
        if use.done and now - use.at > 900 and (session ~= U or use.report) then
            table.remove(row.tipUses, i)
        elseif use.id == id then
            if key and use[source] == key then return end
            local gap = math.abs(stamp - use.at)
            -- Player and raid aliases sometimes deliver the same success,
            -- with the cast GUID readable on only one of the two tokens.
            if source == "cast" and use.cast and gap == 0 and (not key or use.cast == true) then
                use.cast = key or use.cast
                return
            end
            if not use[source] and gap <= 2 and (not distance or gap < distance) then
                match, distance = use, gap
            end
        end
    end
    if match then match[source] = key or true; return end
    table.insert(row.tipUses, {id=id, at=stamp, [source]=key or true})
    if session == U then
        later("tipTimer", 0.8, whisperTips)
    else later("send", 0.35, sendTotals) end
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
            if session ~= U then pull.pending, pull.repeated = true, nil end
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

-- Own casts and enchant changes can arrive in either order. Pair only
-- opposite signals, so two hands coated with the same stone count twice.
local B = addon.Consumables
local function coating(row, spell, signal)
    local now = GetTime()
    local recent = session.coatingSignals[spell]
    if not recent or now - recent.time > 1.5 then
        recent = {balance = 0}
        session.coatingSignals[spell] = recent
    end
    if recent.balance * signal >= 0 then update(row, spell, nil, session.pull) end
    recent.balance, recent.time = recent.balance + signal, now
end

local function remaining(spell)
    local count = read(C_Item.GetItemCount, B.coatingItems[spell], false, true)
    if type(count) == "number" and count >= 0 then return count end
end

local function weapon(slot)
    local item = read(GetInventoryItemID, "player", slot)
    if type(item) ~= "number" then return end
    if ItemLocation and C_Item.GetItemGUID then
        local loc = read(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slot)
        local guid = loc and read(C_Item.GetItemGUID, loc)
        if type(guid) == "string" then return guid end
    end
    return item
end

local function scanWeapons(baseline, retry)
    local s = session
    cancel("bagTimer")
    local row = s == U and U.byGuid[s.me] or s.own
    local counts, used, uncertain = {}, {}, {}
    for slot = 16, 17 do
        local previous = s.hands[slot]
        local enchant, left = B.WeaponHand(slot == 17)
        if enchant == -1 then
            if not baseline and not retry then
                later("weaponTimer", 0.5, function() scanWeapons(false, true) end)
            end
        else
            local item, spell = weapon(slot), B.coatingSpells[enchant]
            if spell then counts[spell] = remaining(spell) end
            if not baseline and row and item and previous and previous.item == item and spell then
                if previous.enchant ~= enchant or (previous.left and left and left > previous.left) then
                    used[spell] = (used[spell] or 0) + 1
                elseif not left or not previous.left or left == previous.left then
                    uncertain[spell] = true
                end
            end
            s.hands[slot] = {item = item, enchant = enchant, left = left}
        end
    end
    -- A charge/stack decrease can confirm a refresh when timeLeft is hidden
    -- or both applications were sampled at the same full duration.
    -- Compare once per item, not once per weapon sharing that enchant.
    for spell in pairs(uncertain) do
        if not used[spell] and counts[spell] and s.bags[spell] and counts[spell] < s.bags[spell] then
            used[spell] = 1
        end
    end
    s.bags = counts
    for spell, n in pairs(used) do
        for i = 1, n do coating(row, spell, 1) end
    end
end
local function flushWeapons()
    if U.weaponTimer then cancel("weaponTimer"); scanWeapons(false, true) end
end

-- A fresh scan after combat may see an effect that existed before the
-- pull. Only use readable application times for retrospective attribution.
local function auraPull(applied)
    if not applied then return end
    for i = #session.pulls, 1, -1 do
        local p = session.pulls[i]
        if p.started <= applied then
            if applied <= (p.ended or GetTime()) then return p end
            return
        end
    end
end

-- A potion can produce both a successful cast and a temporary buff. Use
-- either readable signal from the owner, pairing them across delayed scans.
-- Food needs the actual buff. Targeted Jujus stay cast-only.
local potionAuras = {
    [11371]=true, [1252559]=true, [11406]=true, [1252558]=true, [1251986]=true, [11350]=true,
    [1251940]=true, [1251932]=true, [1251948]=true, [1251931]=true, [1251947]=true,
    [17528]=true, [17540]=true, [4941]=true, [17543]=true, [17544]=true,
    [17545]=true, [17546]=true, [17548]=true, [17549]=true,
}
local function ownEffect(row, id, cast, applied, pull)
    local signals, now = session.signals, GetTime()
    local last = signals[id]
    if last and last.cast ~= cast and (now - last.at < 1.5
        or (not cast and applied and math.abs(applied - last.at) < 1.5)) then
        signals[id] = nil
        return
    end
    signals[id] = {cast=cast, at=now}
    update(row, id, nil, pull)
end

-- Seed on the first readable sample. Never infer a use from a login, a
-- partial scan, a weapon swap, or a repeated readiness check.
local ownUnit = {unit = "player", online = true}
local function sample(row)
    local own = row.guid == session.me
    local member = own and ownUnit or row.member
    if not member or not member.online or (not own and read(UnitGUID, member.unit) ~= row.guid) then return end
    local current, applied = {}, {}
    local complete = R:ScanAuras(member, function(aura, left)
        local id = aura.spellId
        if upgrades[id] or (categories[id] and categories[id] <= B.lastAuraColumn) or (own and potionAuras[id]) then
            current[id] = left and aura.expirationTime or 0
            if left and safe(aura.duration) and type(aura.duration) == "number" and aura.duration > 0 then
                applied[id] = aura.expirationTime - aura.duration
            end
        end
    end, own)
    if not complete and not row.active then return end
    if row.active then
        for id, expiry in pairs(current) do
            local old = row.active[id]
            if not old or (old > 0 and expiry > old + 1) then
                if upgrades[id] then
                    local stamp = applied[id] and addon.Core:CooldownTime() - math.floor(GetTime() - applied[id] + 0.5)
                    noteUpgrade(row, id, "aura", stamp)
                end
                if (categories[id] and categories[id] <= B.lastAuraColumn) or (own and potionAuras[id]) then
                    local pull = auraPull(applied[id])
                    if own then ownEffect(row, id, false, applied[id], pull)
                    else update(row, id, nil, pull) end
                end
            end
        end
    end
    if complete then
        row.active = current
        if own then
            for id, signal in pairs(session.signals) do
                if GetTime() - signal.at > 2 then session.signals[id] = nil end
            end
        end
    else
        -- Preserve the previous state for any aura the API couldn't expose.
        for id, expiry in pairs(current) do row.active[id] = expiry end
    end
end
local function flush()
    if not session then return end
    local all = available()
    for row in pairs(session.dirty) do
        if all or row.guid == session.me then session.dirty[row] = nil; sample(row) end
    end
end
-- Reuse the session ID so a lost invitation or reply can be repaired
-- without resetting a member's counters. Keep all totals in whispers.
local function requestReports()
    if session ~= U or not U.members or R.MessagesBlocked() or not authorized("player")
        or U.category ~= R.InstanceCategory() then return end
    if R.SendAddon("U|" .. U.id, U.members.channel) then U.requestedAt = GetTime() end
end
local function checkEnrollment()
    if session ~= U or not U.members then return end
    for _, m in ipairs(U.members) do
        local row = U.byGuid[m.guid]
        if m.online and m.guid ~= U.me and row and not row.reportAt then
            requestReports()
            return
        end
    end
end
local function ownSpec()
    if read(InCombatLockdown) ~= false then return end
    local p = read(addon.Core.OwnProfile, addon.Core, true)
    if p and M.SpecIcon(p[1], p[2]) then return p[1], p[2] end
end
local function updateSpec(row, m)
    local ok, _, class, id = pcall(UnitClass, m.unit)
    if ok and safe(class) and type(class) == "string" then row.class = class end
    if ok and safe(id) and M.specs[id] then row.classID = id end
    if row.reportedSpec then return end
    local C = addon.Core
    local known = C:ResolveGuid(m.guid)
    local name = known and known.name or m.name
    local planned, spec = C:SpecFor(name)
    local report = C.db and C.db.profiles[name]
    if report and M.SpecIcon(report[1], report[2]) then planned, spec = report[1], report[2] end
    if m.guid == U.me then
        local own, index = ownSpec()
        if own then planned, spec = own, index end
    end
    if planned and (not row.classID or row.classID == planned) and M.SpecIcon(planned, spec) then
        row.classID, row.spec = planned, spec
    end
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
    if not changed then
        for i, member in ipairs(members) do
            if member.online and not U.members[i].online then changed = true; break end
        end
    end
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
            updateSpec(row, m)
            if not m.online then row.active, row.reportAt = nil, nil
            elseif not row.active then sample(row) end
        end
    end
    for _, row in ipairs(U.rows) do if not row.member then row.active, row.reportAt = nil, nil end end
    table.sort(U.rows, function(a, b)
        if (a.member == nil) ~= (b.member == nil) then return a.member ~= nil end
        return a.display < b.display
    end)
    if changed or U.renew then
        U.renew = nil
        requestReports()
        later("enroll", 3, checkEnrollment)
    end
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
        if not U.members then roster() else requestReports() end
        if not session then return end
        if U.byGuid[U.me] then sample(U.byGuid[U.me]) end
        paint()
    else sample(session.own) end
    later("tick", 30, tick)
end
local function listen(s)
    if U.entryPrompt then U.entryPrompt:Hide() end
    session, s.dirty, s.pulls = s, {}, {}
    s.hands, s.bags, s.coatingSignals, s.signals = {}, {}, {}, {}
    scanWeapons(true)
    for _, event in ipairs({"WEAPON_ENCHANT_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED"}) do
        pcall(U.events.RegisterEvent, U.events, event)
    end
    for _, event in ipairs({"UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED", "GROUP_ROSTER_UPDATE",
        "PARTY_LEADER_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
        "ENCOUNTER_START", "ENCOUNTER_END", "ADDON_RESTRICTION_STATE_CHANGED", "GROUP_LEFT"}) do
        U.events:RegisterEvent(event)
    end
    later("tick", 30, tick)
end
-- Store the previous ten logs as sparse per-player observations. Only
-- the session currently being reviewed needs expanded row/column totals.
function U:History()
    local db = CoolGuildToolsCharacterDB
    return type(db) == "table" and type(db.usageHistory) == "table" and db.usageHistory or {}
end
local function packRow(row)
    if not next(row.counts) then return row.peer and 1 or 0 end
    return {row.counts, row.last, row.peer}
end
local function archive()
    if not U.ended or (U.total == 0 and #U.pulls == 0) then return end
    local h = U:History()
    local entry = {kind = U.kind, started = U.started, ended = U.ended, label = U.label,
        total = U.total, rows = {}, pulls = {}}
    for i, row in ipairs(U.rows) do
        entry.rows[i] = {row.display, row.class, packRow(row), row.classID, row.spec}
    end
    for i, pull in ipairs(U.pulls) do
        local p = {name = pull.name, attempt = pull.attempt, result = pull.result,
            started = pull.started, ended = pull.ended, rows = {}}
        for j, row in ipairs(U.rows) do
            local detail = pull.rows[row.guid]
            if detail then p.rows[j] = packRow(detail) end
        end
        entry.pulls[i] = p
    end
    table.insert(h, 1, entry)
    if #h > 10 then table.remove(h) end
    if type(CoolGuildToolsCharacterDB) ~= "table" then CoolGuildToolsCharacterDB = {setupComplete = 0} end
    CoolGuildToolsCharacterDB.usageHistory = h
end
local function unpackRow(log, packed)
    local row = {counts = {}, totals = {}, last = {}, peer = packed == 1}
    if type(packed) == "table" then
        row.peer = packed[3]
        for id, count in pairs(packed[1]) do
            local col = categories[id]
            if col then
                row.counts[id], row.last[id] = count, packed[2][id]
                row.totals[col] = (row.totals[col] or 0) + count
                log.items[id] = (log.items[id] or 0) + count
                log.total = log.total + count
            end
        end
    end
    return row
end
function U:Review(entry)
    R.offset, self.review = 0, nil
    if entry then
        local log = {label = entry.label, kind = entry.kind, started = entry.started, ended = entry.ended,
            rows = {}, pulls = {}, items = {}, total = 0}
        for i, packed in ipairs(entry.rows) do
            local row = unpackRow(log, packed[3])
            row.guid, row.display, row.class = i, packed[1], packed[2]
            row.classID, row.spec = packed[4], packed[5]
            log.rows[i] = row
        end
        for i, saved in ipairs(entry.pulls) do
            local pull = {name = saved.name, attempt = saved.attempt, result = saved.result,
                started = saved.started, ended = saved.ended, rows = {}, items = {}, total = 0}
            for j, packed in pairs(saved.rows) do pull.rows[j] = unpackRow(pull, packed) end
            log.pulls[i] = pull
        end
        self.review = log
    end
    paint()
end

-- Save only plain counters and pull records. Unit tokens, timers, active
-- auras and weapon snapshots must be rebuilt from the current group.
local function savedRow(row)
    return {guid = row.guid, display = row.display, class = row.class, peer = row.peer,
        classID = row.classID, spec = row.spec, reportedSpec = row.reportedSpec, tipUses = row.tipUses,
        counts = row.counts, localCounts = row.localCounts, totals = row.totals,
        last = row.last, pullTotals = row.pullTotals, present = row.member ~= nil}
end
local function checkpoint()
    if not session and not U.started then return end
    if session then flushWeapons(); flush() end
    local s = session or U
    local data = {version = 1, me = s.me, id = s.id, category = s.category, saved = GetTime(),
        pulls = s.pulls, live = session ~= nil, inPull = s.pull ~= nil}
    if s == U then
        data.label = U.label
        data.rows, data.kind, data.started, data.ended = {}, U.kind, U.started, U.ended
        data.items, data.total, data.tries, data.usedOnly = U.items, U.total, U.tries, U.usedOnly
        for i, row in ipairs(U.rows) do data.rows[i] = savedRow(row) end
        for i, p in ipairs(U.pulls) do if p == U.selected then data.selected = i end end
    else
        archive()
        data.source, data.own = s.source.guid, savedRow(s.own)
    end
    if type(CoolGuildToolsCharacterDB) ~= "table" then CoolGuildToolsCharacterDB = {setupComplete = 0} end
    CoolGuildToolsCharacterDB.usage = data
end

local pending, deadline
local function discard()
    pending, deadline = nil, nil
    cancel("recover")
    if type(CoolGuildToolsCharacterDB) == "table" then CoolGuildToolsCharacterDB.usage = nil end
end
local function freeze(data)
    if not data.rows then return end
    U.byGuid, U.error = nil, nil
    local last = data.pulls[#data.pulls]
    if data.inPull and last then last.ended, last.result = data.saved, "Interrupted" end
    paint()
end
local function restorePull(s, data)
    s.pulls = data.pulls
    if data.inPull then
        s.pull = s.pulls[#s.pulls]
        if read(IsEncounterInProgress) == false then closePull(s, "Interrupted") end
    end
end
local function recover()
    local data = pending
    if not data or session or R.worldReady == false then return end
    local members = R:Members()
    local player, source, overlap
    if members.category == data.category and #members == members.expected then
        for _, m in ipairs(members) do
            if m.guid == data.me then player = m
            elseif data.rows and U.byGuid[m.guid] and U.byGuid[m.guid].present then overlap = true
            elseif m.guid == data.source then source = m end
        end
    end
    if not player or (data.rows and (not overlap or not authorized("player")))
        or (data.own and (not source or not authorized(source.unit))) then
        -- Group tokens and permissions can arrive after the loading screen.
        if GetTime() < deadline then later("recover", 0.5, recover); return end
        freeze(data)
        discard()
        return
    end
    discard()
    if data.rows then
        U.active, U.ended, U.error = true, nil, nil
        for _, m in ipairs(members) do
            local row = U.byGuid[m.guid]
            if row then row.member = m end
        end
        listen(U)
        restorePull(U, data)
        roster() -- Announce the same session ID and merge cumulative replies.
        later("tipTimer", 0.8, whisperTips)
        paint()
    else
        local own = data.own
        own.member = {unit = "player", online = true, guid = data.me}
        local s = {me = data.me, id = data.id, source = source, category = data.category,
            own = own, expires = GetTime() + 150}
        listen(s)
        restorePull(s, data)
        sample(own)
        later("send", 0.35, sendTotals)
    end
end

-- Column positions change between releases. Spell counts are authoritative.
local function rebuildTotals(log)
    log.items, log.total = {}, 0
    for _, row in pairs(log.rows) do
        row.totals = {}
        for id, count in pairs(row.counts) do
            local col = categories[id]
            if col then
                row.totals[col] = (row.totals[col] or 0) + count
                log.items[id] = (log.items[id] or 0) + count
                log.total = log.total + count
            else
                row.counts[id] = nil
            end
        end
    end
end
local lifecycle = CreateFrame("Frame")
U.lifecycle = lifecycle
lifecycle:RegisterEvent("PLAYER_LOGOUT")
lifecycle:RegisterEvent("PLAYER_ENTERING_WORLD")
lifecycle:SetScript("OnEvent", function(_, event, initial, reload)
    if event == "PLAYER_LOGOUT" then
        if not pending then checkpoint() end
        return
    end
    if pending then recover(); return end
    local data = type(CoolGuildToolsCharacterDB) == "table" and CoolGuildToolsCharacterDB.usage
    if not data or session then return end
    local guid = read(UnitGUID, "player")
    if type(data) ~= "table" or data.version ~= 1 or not M.Guid(data.me) or (guid and data.me ~= guid)
        or type(data.pulls) ~= "table" or type(data.saved) ~= "number"
        or (type(data.rows) ~= "table" and type(data.own) ~= "table") then discard(); return end
    local resume = reload == true and data.live and GetTime() >= data.saved
    for _, pull in ipairs(data.pulls) do rebuildTotals(pull) end
    if data.own then rebuildTotals({rows={data.own}}) end
    if data.rows then
        rebuildTotals(data)
        U.label = data.label
        U.id, U.me, U.category, U.kind = data.id, data.me, data.category, data.kind
        U.started, U.ended, U.rows, U.pulls = data.started, data.ended or data.saved, data.rows, data.pulls
        U.tries, U.items, U.total, U.usedOnly = data.tries, data.items, data.total, data.usedOnly
        U.selected = U.pulls[data.selected]
        if resume then
            U.byGuid = {}
            for _, row in ipairs(U.rows) do U.byGuid[row.guid] = row end
            U.error = "Reconnecting to your group..."
        end
        paint()
    end
    if resume then
        pending, deadline = data, GetTime() + 30
        recover()
    else freeze(data); discard() end
end)

-- Offer the existing manual log only after zoning and session recovery.
-- Keep the decision across reloads and corpse runs, but clear it on a real exit.
local entry = CreateFrame("Frame")
U.entryEvents = entry
local function raidZone()
    local ok, inside, kind = pcall(IsInInstance)
    if ok and safe(inside) and safe(kind) and inside and kind == "raid" then
        local name = read(GetInstanceInfo)
        return M.CleanText(name, 96) and name ~= "" and name or "Raid"
    end
end
local function eligible()
    local category = R.InstanceCategory()
    return not session and not pending and entry.zone and read(IsInRaid, category) == true
        and read(UnitIsGroupLeader, "player", category) == true and R:CanAct()
end
local function hideEntry()
    if U.entryPrompt then U.entryPrompt:Hide() end
end
local function offerLog()
    if not eligible() then hideEntry(); return end
    local db = CoolGuildToolsCharacterDB
    if db and db.usageDecision == entry.zone then return end
    if U.entryPrompt and U.entryPrompt:IsShown() then return end
    local members = R:Members()
    if members.key and #members == members.expected then
        U:ShowEntryPrompt(entry.zone)
    elseif entry.retries > 0 then
        entry.retries = entry.retries - 1
        later("entryTimer", 0.5, offerLog)
    end
end
function U:AnswerEntry(start)
    if not self.entryPrompt:IsShown() then return end
    if not eligible() or raidZone() ~= entry.zone then hideEntry(); return end
    if start then
        self:Start()
        if not self.active then
            self.entryPrompt.detail:SetText("Waiting for the raid roster. Try again.")
            return
        end
    end
    CoolGuildToolsCharacterDB = CoolGuildToolsCharacterDB or {setupComplete=0}
    CoolGuildToolsCharacterDB.usageDecision = entry.zone
    hideEntry()
end
entry:RegisterEvent("PLAYER_ENTERING_WORLD")
entry:RegisterEvent("PLAYER_LEAVING_WORLD")
local changes = {"GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_REGEN_ENABLED",
    "PLAYER_REGEN_DISABLED", "ADDON_RESTRICTION_STATE_CHANGED"}
entry:SetScript("OnEvent", function(_, event, initial)
    if event == "PLAYER_LEAVING_WORLD" then
        cancel("entryTimer"); hideEntry(); entry.zone = nil
        for _, name in ipairs(changes) do entry:UnregisterEvent(name) end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        entry.zone, entry.retries = raidZone(), 10
        local db = CoolGuildToolsCharacterDB
        if db and (initial == true or (db.usageDecision ~= entry.zone and not read(UnitIsDeadOrGhost, "player"))) then
            db.usageDecision = nil
        end
        if not entry.zone then hideEntry(); return end
        for _, name in ipairs(changes) do entry:RegisterEvent(name) end
    elseif event == "PLAYER_REGEN_DISABLED" then
        hideEntry(); return
    end
    if entry.zone and not session and not pending and
        (not CoolGuildToolsCharacterDB or CoolGuildToolsCharacterDB.usageDecision ~= entry.zone) then
        later("entryTimer", 0.25, offerLog)
    end
end)

function U:Start()
    local me, members = read(UnitGUID, "player"), R:Members()
    local allowed, why = R:CanAct()
    if not allowed or not M.Guid(me) or not members.key or #members ~= members.expected then
        self.error = why or "Waiting for a readable group roster. Try again."
        paint(); return
    end
    discard()
    self.error = nil
    if session then self:Stop() end
    archive()
    self.review = nil
    local zone = read(GetInstanceInfo)
    local when = read(date, "%d %b %Y %H:%M", addon.Core:CooldownTime()) or "Previous session"
    self.label = when .. " / " .. (M.CleanText(zone, 96) and zone ~= "" and zone or members.kind)
    self.active, self.me, self.id = true, me, R:RequestID(me)
    self.requestedAt, self.renew = nil, nil
    self.rows, self.byGuid, self.items, self.total = {}, {}, {}, 0
    self.started, self.ended, R.offset = GetTime(), nil, 0
    self.selected, self.tries, self.usedOnly = nil, {}, nil
    self.category, self.kind = members.category, members.kind
    listen(self); roster()
end
function U:Stop()
    if not session then return end
    flush()
    flushWeapons()
    cancel("bagTimer")
    cancel("tipTimer")
    session.hands, session.bags, session.coatingSignals, session.signals = nil, nil, nil, nil
    closePull(session, "Stopped")
    self.events:UnregisterAllEvents()
    for _, key in ipairs({"send", "retry", "enroll", "paint", "tick", "sample", "roster"}) do cancel(key) end
    if session == self then
        if self.members and self.category == R.InstanceCategory() then R.SendAddon("X|" .. self.id, self.members.channel) end
        self.active, self.ended = nil, GetTime()
        self.byGuid, self.members, self.dirty = nil, nil, nil
        for _, row in ipairs(self.rows) do row.localCounts, row.active, row.cast, row.tipUses = nil, nil, nil, nil end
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
        if #f == 4 and f[4]:sub(1,1) == "w" then
            local raw, stamp = f[4]:match("^w(%d+):(%d+)$")
            local id = tonumber(raw or f[4]:match("^w(%d+)$") or "")
            if session == U and upgrades[id] then
                noteUpgrade(row, id, "report", tonumber(stamp), tonumber(stamp))
            end
            return
        end
        if #f == 4 and f[4]:sub(1, 1) == "s" then
            local class, spec = f[4]:match("^s(%d+):([123])$")
            class, spec = tonumber(class), tonumber(spec)
            if M.SpecIcon(class, spec) and (not row.classID or class == row.classID) then
                row.classID, row.spec, row.reportedSpec = class, spec, true
                later("paint", 0.08, paint)
            end
            return
        end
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
        local stale = not row.reportAt or GetTime() - row.reportAt > 75
        row.reportAt = GetTime()
        if stale or not row.peer or (pull and not pull.rows[row.guid].peer) then
            row.peer = true
            if pull then pull.rows[row.guid].peer = true end
            later("paint", 0.08, paint)
        end
        return
    end
    local me = read(UnitGUID, "player")
    if self.active or #f ~= 2 or channel ~= members.channel or not M.Guid(me) or source.guid == me
        or #f[2] > 80 or f[2]:match("^(.-):%d+:%d+$") ~= source.guid then return end
    if pending then
        if pending.rows or pending.source ~= source.guid then return end
        if f[1] == "X" and f[2] == pending.id then discard(); return end
        if f[1] == "U" and isLeader then
            if pending.id == f[2] then recover() else discard() end
        end
        if pending then return end
    end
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
    end
    session.expires, session.source = GetTime() + 150, source
    -- Separate from counts so older leaders can still read every item.
    local class, spec = ownSpec()
    if class and not R.MessagesBlocked() then
        local tag = "s" .. class .. ":" .. spec
        if session.specTag ~= tag or GetTime() - session.specSent >= 120 then
            session.nextSpec = tag
        end
    end
    sample(session.own)
    if session.pull and next(session.pull.rows[me].counts) then session.pull.pending = true end
    -- A successful local send does not prove delivery. Replay each completed
    -- attempt once, even if several bosses ended during the same lockdown.
    for _, p in ipairs(session.pulls) do
        if p.ended and not p.repeated and not p.pending then p.pending, p.repeated = true, true end
    end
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
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        if safe(unit) and (unit == 16 or unit == 17) then
            session.hands[unit] = nil
            later("weaponTimer", 0.15, function() scanWeapons(false) end)
        end
        return
    elseif event == "WEAPON_ENCHANT_CHANGED" then
        later("weaponTimer", 0.15, function() scanWeapons(false) end)
        return
    elseif event == "BAG_UPDATE_DELAYED" then
        if not U.weaponTimer and next(session.bags) then
            -- The bag event can precede the enchant event. Keep the prior
            -- charge count briefly, but never count a bag change on its own.
            later("bagTimer", 0.45, function()
                if U.weaponTimer then return end
                for spell in pairs(session.bags) do session.bags[spell] = remaining(spell) end
            end)
        end
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        cancel("weaponTimer"); scanWeapons(true)
    elseif event == "ENCOUNTER_START" or event == "ENCOUNTER_END" then
        flushWeapons()
    end
    if event == "ENCOUNTER_START" then
        startPull(session, unit, cast)
        if session == U and GetTime() - (U.requestedAt or 0) > 5 then checkEnrollment() end
        return
    end
    if event == "ENCOUNTER_END" then
        if session.pull and safe(unit) and session.pull.id == unit then
            closePull(session, safe(success) and (success == 1 and "Kill" or success == 0 and "Wipe") or "Ended")
            if session ~= U then later("send", 0.5, sendTotals) end
        end
        return
    end
    if event ~= "UNIT_AURA" and event ~= "UNIT_SPELLCAST_SUCCEEDED" then
        if session == U and (event == "PLAYER_REGEN_ENABLED" or event == "ADDON_RESTRICTION_STATE_CHANGED") then
            later("tipTimer", 0.8, whisperTips)
        end
        if session == U and (event == "PLAYER_ENTERING_WORLD" or
            (event == "ADDON_RESTRICTION_STATE_CHANGED" and not R.MessagesBlocked())) then
            U.renew = true
        end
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
    local guid = unit == "player" and session.me or read(UnitGUID, unit)
    local row = session == U and U.byGuid[guid] or (guid == session.me and session.own)
    if not row or not row.member then return end
    if event == "UNIT_SPELLCAST_SUCCEEDED" and safe(id) and upgrades[id] then
        local key = safe(cast) and type(cast) == "string" and cast ~= "" and cast or nil
        noteUpgrade(row, id, "cast", nil, key)
    end
    if event == "UNIT_AURA" then
        session.dirty[row] = true
        if not U.sample and (guid == session.me or available()) then later("sample", 0.18, flush) end
    elseif safe(id) and categories[id] and (categories[id] > B.lastAuraColumn
        or (guid == session.me and categories[id] ~= B.foodColumn)) then
        local identified = safe(cast) and type(cast) == "string" and cast ~= ""
        if identified and cast == row.cast then return end
        -- Only accept an unkeyed success on the owner's player token.
        -- The matching raid/party alias may deliver the same event with a key.
        if not identified and unit ~= "player" then return end
        if guid == session.me then
            local now = GetTime()
            if row.recentID == id and now - row.recentAt < 0.25 and (not identified or row.unkeyed) then
                if identified then row.cast, row.unkeyed = cast, false end
                return
            end
            row.recentID, row.recentAt, row.unkeyed = id, now, not identified
        end
        if identified then row.cast = cast end
        if guid == session.me and B.coatingItems[id] then coating(row, id, -1)
        elseif guid == session.me and (categories[id] <= B.lastAuraColumn or potionAuras[id]) then
            ownEffect(row, id, true, nil, session.pull)
        else update(row, id, nil, session.pull) end
    end
end)
