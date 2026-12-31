local _, addon = ...
local R, C, M = addon.RaidLeader, addon.Core, addon.Model
local D = {events = CreateFrame("Frame"), members = {}, byGuid = {}}
addon.RaidCooldowns = D

-- First rank is the wire key. Only the owner looks up known ranks and timers.
local spells, casts, keys = {}, {}, {}
local function ability(class, label, ...)
    local ids = {...}
    local a = {class = class, label = label, ids = ids, key = ids[1], order = #spells + 1}
    spells[a.order], keys[a.key] = a, a
    for _, id in ipairs(ids) do casts[id] = a end
    return a
end
local rebirth = ability("DRUID", "Rebirth", 20484, 20739, 20742, 20747, 20748)
local stone = ability("WARLOCK", "Soulstone", 20707, 20762, 20763, 20764, 20765)
stone.items = {5232, 16892, 16893, 16895, 16896}
stone.learn = {693, 20752, 20755, 20756, 20757}
local tide = ability("SHAMAN", "Mana Tide Totem", 16190, 17354, 17359)
local innervate = ability("DRUID", "Innervate", 29166)
ability("DRUID", "Tranquility", 740, 8918, 9862, 9863)
ability("PALADIN", "Divine Shield", 642, 1020)
local protection = ability("PALADIN", "Blessing of Protection", 1022, 5599, 10278)
ability("PALADIN", "Lay on Hands", 633, 2800, 10310)
local intervention = ability("PALADIN", "Divine Intervention", 19752)
local infusion = ability("PRIEST", "Power Infusion", 10060)
local ward = ability("PRIEST", "Fear Ward", 6346)
ability("WARRIOR", "Shield Wall", 871)
local lastStand = ability("WARRIOR", "Last Stand", 12975)
ability("MAGE", "Ice Block", 11958)
ability("ROGUE", "Vanish", 1856, 1857)
ability("HUNTER", "Feign Death", 5384)
-- Older receivers reject an entire D1 snapshot if they see a new key.
-- Send these separately, keeping all original timers interoperable.
ability("SHAMAN", "Reincarnation", 20608).extra = true
ability("WARRIOR", "Challenging Shout", 1161).extra = true
ability("DRUID", "Challenging Roar", 5209).extra = true
ability("MAGE", "Evocation", 12051).extra = true
D.abilities = spells

local function safe(v) return not issecretvalue or not issecretvalue(v) end
local function accessible(v)
    return safe(v) and type(v) == "table" and (not canaccesstable or canaccesstable(v))
end
local function read(fn, ...)
    if not fn then return end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok and safe(a) and safe(b) and safe(c) and safe(d) then return a, b, c, d end
end
-- A cast proves use even if the group member has never sent a timer.
-- These are estimates only. Prefer measured, then client base durations.
local defaults = {
    [20484]=1800, [20707]=1800, [16190]=300, [29166]=360, [740]=300,
    [642]=300, [1022]=300, [633]=3600, [19752]=3600, [10060]=180,
    [6346]=30, [871]=900, [12975]=180, [11958]=300, [1856]=300, [5384]=30,
    [20608]=3600, [1161]=600, [5209]=600, [12051]=480,
}
local function rank(a)
    local ids, unknown = a.learn or a.ids, false
    for i = #ids, 1, -1 do
        local id = ids[i]
        local learned = read(C_SpellBook and C_SpellBook.IsSpellKnown, id)
        if learned == true then return id end
        local player = read(IsPlayerSpell, id)
        local legacy = read(IsSpellKnown, id)
        local book = read(C_SpellBook and C_SpellBook.IsSpellKnownOrInSpellBook, id, nil, true)
        if player == true or legacy == true or book == true then return id end
        if learned ~= false and player ~= false and legacy ~= false and book ~= false then unknown = true end
    end
    if not unknown then return false end
end
-- Forever uses a trait tree. Read purchased ranks, not merely whether
-- the first-rank passive is present. Cache the result between talent changes.
local function guardianRank()
    local api = C_Traits
    local id = read(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    if not api or not id then return end
    local config = read(api.GetConfigInfo, id)
    if not accessible(config) or not accessible(config.treeIDs) then return end
    for _, tree in ipairs(config.treeIDs) do
        local nodes = safe(tree) and read(api.GetTreeNodes, tree)
        if accessible(nodes) then
            for _, nodeID in ipairs(nodes) do
                local node = safe(nodeID) and read(api.GetNodeInfo, id, nodeID)
                if accessible(node) and safe(node.ranksPurchased) and M.Integer(node.ranksPurchased, 0, 2)
                    and accessible(node.entryIDs) then
                    for _, entryID in ipairs(node.entryIDs) do
                        local entry = safe(entryID) and read(api.GetEntryInfo, id, entryID)
                        if accessible(entry) and safe(entry.definitionID) and entry.definitionID then
                            local def = read(api.GetDefinitionInfo, entry.definitionID)
                            if accessible(def) and safe(def.spellID) and (def.spellID == 20174 or def.spellID == 20175) then
                                return node.ranksPurchased
                            end
                        end
                    end
                end
            end
        end
    end
end
local function protectionDuration()
    if D.bopDuration then return D.bopDuration end
    if read(InCombatLockdown) ~= false then return end
    local purchased = guardianRank()
    if purchased then
        D.bopDuration, D.bopSource = 300 - 60 * purchased, "trait tree"
        return D.bopDuration
    end
    local points
    for i = 2, 1, -1 do
        local id = 20173 + i
        if read(IsPlayerSpell, id) == true or read(IsSpellKnown, id) == true
            or read(C_SpellBook and C_SpellBook.IsSpellKnown, id) == true then
            points = i
            break
        end
    end
    local talent = C_SpecializationInfo and C_SpecializationInfo.GetTalentInfo
    if talent and points ~= 2 then
        local name = read(C_Spell and C_Spell.GetSpellName, 20174)
        for tab = 1, 3 do
            for i = 1, 40 do
                local info = read(talent, {specializationIndex=tab, talentIndex=i})
                if type(info) ~= "table" or (canaccesstable and not canaccesstable(info)) then break end
                if (safe(info.spellID) and (info.spellID == 20174 or info.spellID == 20175))
                    or (name and safe(info.name) and info.name == name) then
                    if safe(info.rank) and M.Integer(info.rank, 0, 2) then points = info.rank end
                    break
                end
            end
            if points == 2 then break end
        end
    end
    D.bopDuration = defaults[protection.key] - 60 * (points or 0)
    D.bopSource = points and "passive/talent" or "base fallback"
    return D.bopDuration
end
local function timer(start, duration, enabled, rate)
    if not safe(start) or not safe(duration) or not safe(enabled) or not safe(rate) then return end
    if type(start) ~= "number" or type(duration) ~= "number" or start < 0 or duration < 0
        or (enabled ~= nil and enabled ~= 1 and enabled ~= true) then return end
    if duration <= 2 then return 0 end -- Ignore the global cooldown.
    rate = rate or 1
    if type(rate) ~= "number" or rate <= 0 or start <= 0 then return end
    local full = math.ceil(duration / rate)
    local left = math.ceil(start + duration / rate - GetTime())
    if M.Integer(full, 1, 7200) and M.Integer(left, 1, full) then return left, full end
end
local function scan(a, id)
    if a == stone then
        -- Creation is not a use. A consumed stone can still have an item
        -- cooldown. A zero timer only confirms readiness with a stone in bags.
        local held, empty
        for _, item in ipairs(a.items) do
            local left, full = timer(read(C_Container and C_Container.GetItemCooldown or GetItemCooldown, item))
            if left and left > 0 then return left, full end
            if left == 0 then
                local count = read(C_Item and C_Item.GetItemCount or GetItemCount, item)
                if count and count > 0 then held = true elseif count == 0 then empty = true end
            end
        end
        if held then return 0 end
        if empty then return nil,nil,"no stone" end
        return
    end
    local restricted = read(C_Secrets and C_Secrets.ShouldSpellCooldownBeSecret, id) == true
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = read(C_Spell.GetSpellCooldown, id)
        if not accessible(info) then return nil, nil, "no readable cooldown" end
        if restricted or not safe(info.startTime) or not safe(info.duration)
            or not safe(info.modRate) then
            return nil, nil, "hidden timer"
        end
        return timer(info.startTime, info.duration, info.isEnabled, info.modRate)
    end
    if restricted then return nil, nil, "secret" end
    return timer(read(GetSpellCooldown, id))
end

local function cancel(key)
    if D[key] then D[key]:Cancel(); D[key] = nil end
end
local function later(key, delay, fn)
    if D[key] then return end
    D[key] = C_Timer.NewTimer(delay, function() D[key] = nil; fn() end)
end
local function stamp() return C:CooldownTime() end
-- Local, opt-in diagnostics only. Keep counters, never store packet bodies.
local function send(message, channel, target)
    local ok, reason = R.SendAddon(message, channel, target)
    local d = D.debug
    if d then
        if ok then
            if target then d.whispers = d.whispers + 1 else d.broadcasts = d.broadcasts + 1 end
        else
            d.failed = d.failed + 1
            d.failure = channel .. " " .. message:sub(1,2) .. " " .. (reason or "unavailable")
        end
    end
    return ok, reason
end
local function drop(reason)
    D.drop = reason
    local d = D.debug
    if d then d.rejected, d.lastDrop = d.rejected + 1, reason end
end
local function current()
    return D.me and R.worldReady ~= false and D.members.category == R.InstanceCategory()
        and read(UnitGUID, "player") == D.me.guid and read(GetNumGroupMembers, D.members.category) == D.members.expected
        and read(IsInRaid, D.members.category) == (D.members.kind == "raid")
end
local function invalidate()
    for _, m in ipairs(D.members) do
        for _, t in pairs(m.spells) do t.stale = true end
    end
end
-- Unknown readings never erase a still-running observation. An expired
-- countdown cannot prove the ability wasn't used again during a blackout.
local function apply(t, mode, left, full, age)
    if mode == "u" then
        if full > 0 and not t.full then t.full = full end
        t.stale = true
        return
    end
    if full > 0 then t.full = full end
    t.observed, t.stale = GetTime() - age, nil
    t.ready = mode == "r"
    t.estimated = mode == "e"
    t.finish = not t.ready and t.observed + left or nil
end
local report
local function resumeReports()
    if not D.me or R.worldReady == false then return end
    if not R.MessagesBlocked() then
        if not D.pending then report() end
        return
    end
    -- Check only the lock while a local countdown is pending. Rebuild the
    -- report on unlock so the receiver gets remaining time, never an old cast.
    for _, t in pairs(D.me.spells) do
        if t.finish and t.finish > GetTime() then
            later("resume", 1, resumeReports)
            return
        end
    end
end
report = function(checkBag, target)
    if not current() then
        if D.me and R.worldReady ~= false then later("heartbeat", 5, report) end
        return
    end
    local me, main, extra, soonest, changed = D.me, {}, {}, 30, false
    local combat = read(InCombatLockdown) == true
    local debug = combat and D.debug
    if debug then
        debug.scans = debug.scans + 1
        if R.MessagesBlocked() then debug.locked = debug.locked + 1 end
    end
    me.unreadable = nil
    for _, a in ipairs(spells) do
        if a.class == me.class then
            local payload = a.extra and extra or main
            local id = rank(a)
            local seen = me.spells[a.key]
            if not id and seen and combat then id = seen.rankID end
            if not id and seen and seen.castID and seen.finish and seen.finish > GetTime() then id = seen.castID end
            if id == nil then me.unreadable = true end
            if id then
                local t = me.spells[a.key] or {}
                me.spells[a.key] = t
                t.rankID = id
                -- Learn a first-pull estimate from the client when available.
                -- A measured duration always replaces this baseline.
                if not t.full and a ~= stone and read(InCombatLockdown) == false and not R.MessagesBlocked() then
                    local ms = read(GetSpellBaseCooldown, id)
                    if M.Integer(ms, 2001, 7200000) then t.full = math.ceil(ms / 1000) end
                end
                local oldFinish, oldReady, oldStale, oldFull = t.finish, t.ready, t.stale, t.full
                local ok, left, full, why = pcall(scan, a, id)
                if not ok then left, full, why = nil, nil, "API error" end
                -- Some clients return a stale zero immediately after a cast.
                if t.cast and GetTime() - t.cast < 1 and left == 0 then left, why = nil, "settling" end
                t.scan = why or (not left and "unreadable" or full and "measured" or "ready")
                if a == stone then
                    if left and left > 0 then me.stoneDue = GetTime()+left
                    elseif me.stoneDue and (left == 0 or (why == "no stone" and GetTime() >= me.stoneDue)) then
                        me.stoneDue = nil
                        D:RemindStone(left == 0 and "ready" or "bags")
                    end
                end
                if full then
                    t.measured, t.newTalents = true, nil
                elseif a == protection and (left == 0 or not t.finish or t.finish <= GetTime())
                    and (t.newTalents or not t.measured) then
                    local duration = protectionDuration()
                    if duration then
                        if t.newTalents then t.measured = nil end
                        t.full = (t.newTalents or D.bopSource == "trait tree") and duration or math.min(t.full or duration, duration)
                        t.newTalents = nil
                    end
                end
                if left == nil and t.finish and t.finish > GetTime() then
                    t.stale = true
                    left = math.ceil(t.finish - GetTime())
                    payload[#payload + 1] = a.key .. ":" .. left .. ":" .. t.full .. ":e"
                else
                    local mode = not left and "u" or left == 0 and "r" or "c"
                    apply(t, mode, left, full or 0, 0)
                    payload[#payload + 1] = a.key .. ":" .. (left or 0) .. ":" .. (t.full or 0) .. ":" .. mode
                end
                if oldReady ~= t.ready or oldStale ~= t.stale or oldFull ~= t.full
                    or math.abs((oldFinish or 0) - (t.finish or 0)) > 1 then
                    changed = true
                end
                if left and left > 0 then soonest = math.min(soonest, left + 0.25) end
            elseif id == false and read(InCombatLockdown) == false and not R.MessagesBlocked()
                and not (me.spells[a.key] and me.spells[a.key].finish and me.spells[a.key].finish > GetTime()) then
                if me.spells[a.key] then changed = true end
                me.spells[a.key] = nil
            elseif me.spells[a.key] then
                local t = me.spells[a.key]
                t.stale = true
                local left = t.finish and math.ceil(t.finish - GetTime()) or 0
                payload[#payload + 1] = a.key .. ":" .. math.max(0, left) .. ":" .. (t.full or 0) .. (left > 0 and ":e" or ":u")
            end
        end
    end
    me.reported = GetTime()
    -- Bag events can fire for unrelated items. Keep the regular heartbeat
    -- deadline when the Soulstone's state and expiry have not changed.
    local stoneTimer = me.spells[stone.key]
    local itemState = stoneTimer and (stoneTimer.stale and "unknown" or stoneTimer.finish or stoneTimer.ready)
    if checkBag == "cooldowns" and D.heartbeat and not changed then return end
    if checkBag == true and D.heartbeat then
        if itemState == me.itemState then return end
        if type(itemState) == "number" and type(me.itemState) == "number" and math.abs(itemState - me.itemState) < 1 then return end
    end
    me.itemState = itemState
    if not R.MessagesBlocked() then
        local header = "|" .. me.guid .. "|" .. stamp() .. "|"
        if target then
            local data = table.concat(main, ",")
            if #extra > 0 then data = data .. (data ~= "" and "," or "") .. table.concat(extra, ",") end
            local message = "P2" .. header .. data
            if #message <= 255 then send(message, "WHISPER", target) end
            -- A private snapshot must not postpone or suppress group updates.
            if D.heartbeat and not changed then return end
        end
        cancel("resume")
        local function broadcast(key, prefix, payload)
            local message = prefix .. header .. table.concat(payload, ",")
            if #message <= 255 and message ~= me[key] then
                local ok, reason = send(message, D.members.channel)
                if prefix == "D1" then D.sendError = reason end
                if ok then
                    if debug and prefix == "D1" then debug.sent = debug.sent + 1 end
                    me[key] = message
                    if prefix == "D1" then me.sentAt = GetTime() end
                else soonest = math.min(soonest, 5) end
            end
        end
        broadcast("lastMessage", "D1", main)
        if #extra > 0 or me.lastExtra then
            broadcast("lastExtra", "D2", extra)
            if #extra == 0 then me.lastExtra = nil end
        end
    else
        later("resume", 1, resumeReports)
    end
    cancel("heartbeat")
    later("heartbeat", soonest, report)
end
local function queue(delay)
    if not D.me then return end
    later("pending", delay or 0.2, report)
end
local function recordStart(a, source)
    if not D.debug or read(InCombatLockdown) ~= true then return end
    D.debug.lastStart = a.label .. " / " .. source .. (R.MessagesBlocked() and " / chat locked" or " / chat open")
end
-- isOnGCD is only trustworthy inside SPELL_UPDATE_COOLDOWN. Inspect just
-- the player's previously ready spell ranks now, batch the network work.
local function captureCooldownStarts()
    if not C_Spell or not C_Spell.GetSpellCooldown then return end
    for key, t in pairs(D.me.spells) do
        if t.ready and t.rankID and key ~= stone.key then
            local info = read(C_Spell.GetSpellCooldown, t.rankID)
            if accessible(info) and safe(info.isActive) and info.isActive == true
                and safe(info.isOnGCD) and info.isOnGCD == false
                and safe(info.isEnabled) and (info.isEnabled == true or info.isEnabled == 1)
                and (not safe(info.duration) or not safe(info.startTime) or not safe(info.modRate)
                    or type(info.duration) ~= "number" or type(info.startTime) ~= "number"
                    or read(C_Secrets and C_Secrets.ShouldSpellCooldownBeSecret, t.rankID) == true) then
                local duration = t.full or defaults[key]
                if duration then
                    apply(t, "e", duration, duration, 0)
                    t.cast, t.castID = GetTime(), t.rankID
                    if D.debug and read(InCombatLockdown) then D.debug.edges = D.debug.edges + 1 end
                    recordStart(keys[key], "cooldown flags")
                    queue()
                end
            end
        end
    end
end
-- A closely spaced event still warrants a scan, but only send changes.
local function checkpointReport()
    if not current() or D.pending then return end
    if D.me.sentAt and GetTime() - D.me.sentAt < 1 and not R.MessagesBlocked() then
        report("cooldowns")
    else
        report()
    end
end
-- Blizzard countdowns also cover DBM's /pull. Rescan near the deadline
-- so a reset during the countdown reaches the group before combat.
function D:Countdown(seconds)
    cancel("pullStart")
    cancel("prePull")
    cancel("pullStone")
    if not safe(seconds) or type(seconds) ~= "number"
        or not (seconds > 0 and seconds <= 3600) or not current() then
        self:ClosePullNotice()
        return
    end
    -- A local countdown can also be echoed by the server.
    if self.me.class == "WARLOCK" and not (self.stoneHide and self.stonePopup.pull) then
        later("pullStone", math.min(0.15, seconds/2), function() D:CheckPullStone() end)
    end
    later("pullStart", math.min(seconds / 2, 0.1 + math.random() * 0.4), checkpointReport)
    if seconds >= 5 then
        later("prePull", seconds - 2.25 + math.random() * 0.5, checkpointReport)
    end
end
local function revived()
    -- PLAYER_ALIVE also fires on spirit release. Wait for the unit state
    -- to settle and combine it with PLAYER_UNGHOST or a combat-end scan.
    if read(UnitIsDeadOrGhost, "player") == false then checkpointReport() end
end
-- The first broadcast can land while another player is still loading.
-- Ask once after the initial burst, independently of rank and display.
-- Only a main snapshot (D1 or P2) confirms a peer for this entry.
local function answerEntry()
    if not current() or R.MessagesBlocked() then return end
    -- Any ordinary broadcast since the request already answers it.
    if not D.hello or (D.me.sentAt and D.me.sentAt > D.hello) then return end
    D.answer = GetTime()
    report()
end
local function shareEntry()
    cancel("discovery")
    D.hello = GetTime()
    local delay = 0.15 + math.random() * 0.6
    if D.answer then delay = math.max(delay, D.answer + 4 - GetTime()) end
    if D.me.sentAt then delay = math.max(delay, D.me.sentAt + 1.05 - GetTime()) end
    later("answerEntry", delay, answerEntry)
end
local function discover(probe)
    if not current() or R.MessagesBlocked() then return end
    for _, m in ipairs(D.members) do
        if m ~= D.me and m.online and not m.connectionUnknown and (probe or not m.confirmed) then
            if D.hello and GetTime() - D.hello < 4 then return end
            -- The requester also shares its own snapshot. A later arrival
            -- hearing this hello will cancel its own duplicate request.
            if send("H1|" .. D.me.guid, D.members.channel) then shareEntry() end
            return
        end
    end
end
local function verifyEntry(retry)
    if not current() or R.MessagesBlocked() then
        if not retry then later("verifyEntry", 5, function() verifyEntry(true) end) end
        return
    end
    -- Spellbooks, talents and chat can become readable after the roster.
    -- Recheck once, then leave normal refreshes to events and the heartbeat.
    if D.bopDuration == 300 then D.bopDuration = nil end
    if not D.me.sentAt or D.sendError then report() else report("cooldowns") end
    if not D.hello then discover() end
end
-- Recover a missed broadcast over the same private addon transport used
-- by consumable checks. Only ask for visible spells, one peer at a time.
local function recover()
    if not current() or R.MessagesBlocked() then return end
    local now = GetTime()
    local config = CoolGuildToolsCharacterDB and CoolGuildToolsCharacterDB.cooldownBar
    local bar = addon.RaidCooldownBar and addon.RaidCooldownBar.frame
    if not (config and config.enabled and bar and bar:IsShown() and bar.cells[1] and bar.cells[1].member) then return end
    for _, m in ipairs(D.members) do
        if m ~= D.me and m.online and not m.connectionUnknown and now - (m.asked or -100) >= 5
            and read(UnitGUID, m.unit) == m.guid then
            local missing = not m.reported or now - m.reported > 45
            for _, a in ipairs(spells) do
                if m.class == a.class and config.selected[a.key] then
                    local t = m.spells[a.key]
                    local castNeedsReport = t and t.cast and t.estimated and (not m.asked or t.cast > m.asked)
                    local expired = m.confirmed and t and t.finish and t.finish <= now and (not m.asked or m.asked < t.finish)
                    local unavailable = t and t.stale and not t.finish
                    if castNeedsReport or expired or ((missing or unavailable) and (not m.asked or now - m.asked >= 60)) then
                        m.asked = now
                        if send("Q2|" .. D.me.guid .. "|" .. m.guid, "WHISPER", m.name) then
                            m.pending = now
                        end
                        later("recovery", 0.8, recover)
                        return
                    end
                end
            end
        end
    end
end
function D:Recover()
    if self.me then later("recovery", 2, recover) end
end
function D:Sync()
    if not current() then return "Join a group and wait for its roster before syncing cooldowns." end
    if R.MessagesBlocked() then return "Cooldown sync is paused while addon messages are restricted." end
    if not R.IsLeader("player") then return "Only group leaders and raid assistants can request a cooldown sync." end
    if self.request and GetTime() - self.request < 5 then return "Wait five seconds between cooldown syncs." end
    self.request = GetTime()
    local sent = send("Q1|" .. self.me.guid, self.members.channel)
    queue()
    self:Recover()
    return sent and "Requested group cooldown reports." or "The game declined the cooldown request."
end
local rezClasses = {DRUID=20484, WARLOCK=20707}
local stoneSeconds, stoneWidth = 5, 314
local function drainStoneNotice(f)
    local now = GetTime()
    local remaining = math.max(0, f.deadline - now)
    f.drain:SetWidth(math.max(0.01, stoneWidth * remaining / stoneSeconds))
end
local function stopStoneSound()
    local f = D.stonePopup
    if f and f.chimeHandle and StopSound then StopSound(f.chimeHandle) end
    if f then f.chimeHandle = nil end
end
local function playStoneSound()
    local f = D.stonePopup
    if not PlaySound or not f:IsVisible() or GetTime() >= f.deadline then return end
    stopStoneSound()
    local played, handle = PlaySound(SOUNDKIT and SOUNDKIT.UI_GROUP_FINDER_RECEIVE_APPLICATION or 47615, "SFX", false)
    if played then f.chimeHandle = handle end
    return played
end
local function repeatStoneSound()
    if playStoneSound() == false then later("stoneRepeat",0.3,playStoneSound) end
end
local function closeStoneNotice()
    cancel("stoneHide")
    cancel("stoneRepeat")
    stopStoneSound()
    if D.stonePopup then
        D.stonePopup:SetScript("OnUpdate",nil)
        D.stonePopup:Hide()
    end
end
function D:StoneNotice(name, detail, guid, team)
    if R.worldReady == false then return end
    local f = self.stonePopup
    local chime = not f or not f:IsShown() or f.target:GetText() ~= name
    if not f then
        f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        self.stonePopup = f
        f:SetSize(316,84); f:SetPoint("CENTER",UIParent,"CENTER",0,165)
        f:SetFrameStrata("HIGH"); f:EnableMouse(false)
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        f:SetBackdropColor(0.046,0.029,0.085,0.96); f:SetBackdropBorderColor(0.58,0.34,0.9,1)
        local track = f:CreateTexture(nil,"ARTWORK")
        track:SetPoint("TOPLEFT",1,-1); track:SetSize(stoneWidth,4)
        track:SetColorTexture(0.18,0.10,0.28,1)
        f.drain = f:CreateTexture(nil,"OVERLAY")
        f.drain:SetPoint("TOPLEFT",1,-1); f.drain:SetHeight(4)
        f.drain:SetColorTexture(0.79,0.52,1,1)
        if f.drain.SetSnapToPixelGrid then f.drain:SetSnapToPixelGrid(false) end
        if f.drain.SetTexelSnappingBias then f.drain:SetTexelSnappingBias(0) end
        local icon = f:CreateTexture(nil,"ARTWORK")
        icon:SetTexture("Interface\\AddOns\\ForeverRaidTeams\\VioletGemHD.tga", "CLAMP","CLAMP","TRILINEAR")
        icon:SetSize(48,48); icon:SetPoint("LEFT",13,0)
        local function line(y,font,r,g,b)
            local t = f:CreateFontString(nil,"OVERLAY",font)
            t:SetPoint("TOPLEFT",74,-y); t:SetWidth(232); t:SetJustifyH("LEFT")
            t:SetWordWrap(false); t:SetTextColor(r,g,b)
            return t
        end
        f.heading = line(12,"GameFontHighlightSmall",0.79,0.58,1)
        f.target = line(30,"GameFontNormalLarge",1,1,1)
        f.detail = line(57,"GameFontHighlightSmall",0.83,0.84,0.94)
    end
    cancel("stoneHide")
    f.guid, f.team, f.pull = guid, team, nil
    f.heading:SetText("SOULSTONE ASSIGNMENT")
    f.deadline = GetTime() + stoneSeconds
    f:SetScript("OnUpdate",drainStoneNotice)
    f.target:SetText(name); f.detail:SetText(detail); f:Show()
    later("stoneHide",stoneSeconds,closeStoneNotice)
    drainStoneNotice(f)
    if chime then
        cancel("stoneRepeat")
        playStoneSound()
        later("stoneRepeat",stoneSeconds / 2,repeatStoneSound)
    end
end
function D:ClosePullNotice()
    if self.stonePopup and self.stonePopup.pull then closeStoneNotice() end
end
-- Another warlock's Soulstone only suppresses this reminder if it covers
-- our assigned target. Our own stone on any player also counts.
function D:CheckPullStone()
    if not current() or self.me.class ~= "WARLOCK" or read(InCombatLockdown) ~= false
        or read(UnitIsDeadOrGhost, "player") == true then return end
    local ok, left = pcall(scan, stone)
    if not ok or left ~= 0 then return end
    local target = self.byGuid[self.me.rezTarget]
    local covered, incomplete
    for _, m in ipairs(self.members) do
        if m.online and read(UnitGUID, m.unit) == m.guid then
            local complete = R:ScanAuras(m, function(aura)
                if casts[aura.spellId] ~= stone then return end
                if m == target then covered = true; return end
                local unit = aura.sourceUnit
                if not safe(unit) or type(unit) ~= "string" then incomplete = true; return end
                local guid = read(UnitGUID, unit)
                if unit == "player" or guid == self.me.guid then covered = true
                elseif not guid then incomplete = true end
            end)
            if covered then closeStoneNotice(); return end
            if not complete then incomplete = true end
        elseif m.online then incomplete = true end
    end
    local available = target and target.online and read(UnitGUID, target.unit) == target.guid
    local detail = incomplete and "Ready. Check coverage before pull." or "Ready. Apply before pull."
    if target and not available then detail = "Target unavailable. Choose a backup." end
    self:StoneNotice(target and target.display or "No target assigned", detail, target and target.guid)
    self.stonePopup.pull = true
    self.stonePopup.heading:SetText("SOULSTONE  /  PULL CHECK")
end
function D:RemindStone(reason)
    local target = self.me and self.byGuid[self.me.rezTarget]
    if not target or self.me.class ~= "WARLOCK" or not target.online
        or read(UnitGUID,target.unit) ~= target.guid then return end
    local ok,left = pcall(scan,stone)
    local ready = ok and left == 0
    if reason == "check" and not ready then return end
    local covered
    R:ScanAuras(target,function(aura)
        if casts[aura.spellId] == stone then covered = true end
    end)
    if covered then
        closeStoneNotice()
        return
    end
    local detail = ready and "Soulstone is ready to use." or
        reason == "bags" and "Timer ended. Check your bags." or "Your assigned Soulstone target"
    self:StoneNotice(target.display,detail,target.guid)
end
-- Use a saved pair only when both players are present. Conflicting team
-- plans require the leader to choose a live target instead of guessing.
function D:UpdateStones()
    local db = C.db
    local plans = db and db.stones
    if not self.hasPlans and (not plans or not next(plans)) then return end
    self.hasPlans = plans and next(plans) ~= nil
    local active, notices = {}, {}
    if self.hasPlans then
        local function find(name)
            local member = C:Resolve(name)
            if member then return self.byGuid[member.guid] end
            for _,m in ipairs(self.members) do
                if R.SenderMatches(m,name) then return m end
            end
        end
        for id,r in pairs(plans) do
            local team = math.floor(id/100)
            if r[3] ~= "" and C:StoneTarget(team,r[3]) == r[4] then
                local owner = C:Resolve(r[3])
                if owner and C.me and owner.guid == C.me.guid then
                    notices[team] = r[4]
                    if not self.stoneNotices or self.stoneNotices[team] ~= r[4] then
                        print("CGT "..M.TeamName(db,team).." / Soulstone > "..r[4])
                        if not self.me or (not self.me.liveRez and not find(r[4])) then
                            self:StoneNotice(r[4]:match("^[^-]+") or r[4],M.TeamName(db,team),nil,team)
                        end
                    end
                end
                local caster,target = find(r[3]),find(r[4])
                if caster and caster.class == "WARLOCK" and target then
                    local prior = active[caster]
                    if prior ~= nil and prior ~= target.guid then active[caster] = false
                    else active[caster] = target.guid end
                end
            end
        end
    end
    self.stoneNotices = notices
    if self.stonePopup and self.stonePopup.team and not notices[self.stonePopup.team] then closeStoneNotice() end
    local changed
    for _,m in ipairs(self.members) do
        if m.class == "WARLOCK" and not m.liveRez then
            local guid = active[m] or nil
            if m.rezTarget ~= guid then
                changed,m.rezTarget = true,guid
                if self.me == m then
                    if guid then self:RemindStone("assignment") else closeStoneNotice() end
                end
            end
        end
    end
    if changed and addon.RaidCooldownBar then addon.RaidCooldownBar:Redraw() end
end
local function assignment(caster, target)
    caster.liveRez = true
    caster.rezTarget = target and target.guid
    if addon.RaidCooldownBar then addon.RaidCooldownBar:Redraw() end
    if caster == D.me then
        if caster.class == "WARLOCK" then
            if target then D:RemindStone("assignment") else closeStoneNotice() end
        end
        print("CGT " .. keys[rezClasses[caster.class]].label .. (target and (" assigned to " .. target.name) or " assignment cleared"))
    end
end
function D:AssignRez(caster, key)
    if not current() or not R.IsLeader("player") then return "Group leader or raid assistant required" end
    if self.byGuid[caster.guid] ~= caster or rezClasses[caster.class] ~= key
        or read(UnitGUID, caster.unit) ~= caster.guid then return "Caster unavailable" end
    local target = self.byGuid[read(UnitGUID, "target")]
    if not target or read(UnitGUID, target.unit) ~= target.guid then return "Target a group member first" end
    if caster.rezTarget == target.guid then target = nil end
    if target == caster and key == 20484 then return "Choose another player for Rebirth" end
    local id = target and target.guid or "-"
    if not send(table.concat({"A1",self.me.guid,caster.guid,id},"|"), self.members.channel) then
        return "Assignment could not be sent"
    end
    assignment(caster, target)
end
function D:Receive(f, channel, sender)
    local private = f[1] == "Q2" or f[1] == "P2"
    if not current() then return drop("roster loading") end
    if channel ~= (private and "WHISPER" or self.members.channel) then return drop("channel mismatch") end
    local m = self.byGuid[f[2]]
    if m == self.me then return end
    if not m then return drop("unknown player GUID") end
    if not R.SenderMatches(m, sender) then return drop("sender mismatch") end
    if not m.online or read(UnitGUID, m.unit) ~= m.guid then return drop("unit unavailable") end
    if self.debug then self.debug.received = self.debug.received + 1 end
    if f[1] == "A1" then
        if #f ~= 4 or not R.IsLeader(m.unit) then return end
        local caster, target = self.byGuid[f[3]], self.byGuid[f[4]]
        if not caster or not rezClasses[caster.class] or (not target and f[4] ~= "-")
            or (caster == target and caster.class == "DRUID") then return end
        if (caster.rezTarget or "-") ~= f[4] then assignment(caster, target) end
        return
    end
    if f[1] == "H1" then
        if #f ~= 2 or m.connectionUnknown then return end
        -- Everybody hears one request. Cancel redundant requests and
        -- combine a burst of arrivals into one staggered group response.
        shareEntry()
        return
    end
    if private then
        if m.connectionUnknown then return end
        if f[1] == "Q2" then
            if #f ~= 3 or f[3] ~= self.me.guid or (m.replied and GetTime()-m.replied < 4) then return end
            m.replied = GetTime()
            report(nil, m.name)
            return
        end
        if not m.pending or GetTime()-m.pending > 8 then return drop("unexpected private reply") end
    end
    if f[1] == "Q1" then
        if #f == 2 and R.IsLeader(m.unit) and (not self.reply or GetTime() - self.reply >= 4) then
            self.reply = GetTime()
            queue(0.1 + math.random() * 0.6)
        end
        return
    end
    if #f ~= 4 then return drop("invalid report fields") end
    local extra = f[1] == "D2"
    local fieldName = extra and "extraSent" or "sent"
    local sent = tonumber(f[3])
    if not M.Integer(sent, 1, 4102444800) or (m[fieldName] and sent < m[fieldName])
        or (private and m.extraSent and sent < m.extraSent) then return drop("old or invalid timestamp") end
    local age = stamp() - sent
    if age < -2 or age > 10 then return drop("report outside time window") end
    local parsed = {}
    if f[4] ~= "" then
        for field in (f[4] .. ","):gmatch("(.-),") do
            local key, left, full, mode = field:match("^(%d+):(%d+):(%d+):([rceu])$")
            key, left, full = tonumber(key), tonumber(left), tonumber(full)
            if not keys[key] or (not private and (keys[key].extra == true) ~= extra) or keys[key].class ~= m.class or parsed[key]
                or not M.Integer(full, 0, 7200) or not M.Integer(left, 0, full)
                or ((mode == "c" or mode == "e") ~= (left > 0)) then return drop("invalid spell, class or duration") end
            parsed[key] = {left, full, mode}
        end
    end
    local fresh = {}
    for key, entry in pairs(parsed) do
        local t = m.spells[key] or {}
        -- The owner's clock can be one tick behind a locally observed cast.
        -- Only a just-started measured timer can supersede that observation.
        local sameCast = t.castStamp and sent >= t.castStamp - 1 and entry[3] == "c"
            and entry[1] >= entry[2] - 2
        if not t.castStamp or sent > t.castStamp or (sent == t.castStamp and entry[3] ~= "r") or sameCast then
            apply(t, entry[3], entry[1], entry[2], math.max(0, age))
            t.source = private and "Private reply" or "Group report"
            if entry[3] == "u" then t.source = t.source .. " (timer unreadable)"
            elseif entry[3] == "e" then t.source = t.source .. " (owner estimate)" end
        end
        fresh[key] = t
    end
    -- A restricted spellbook can omit ready spells as well as running ones.
    local restricted = read(InCombatLockdown) ~= false or R.MessagesBlocked()
    for key, t in pairs(m.spells) do
        if not private and (keys[key].extra == true) ~= extra then fresh[key] = t
        elseif not fresh[key] and ((t.finish and t.finish > GetTime())
            or (restricted and t.ready and key ~= stone.key)) then
            t.stale = true
            fresh[key] = t
        end
    end
    m.spells, m[fieldName], m.reported = fresh, sent, GetTime() - math.max(0, age)
    if not extra then m.confirmed = true end
    if private then m.pending, m.extraSent = nil, sent end
    if self.debug then
        local d = self.debug
        if read(InCombatLockdown) == true then d.combatReports = d.combatReports + 1 end
        if private then d.replies = d.replies + 1 else d.reports = d.reports + 1 end
        if not next(parsed) then d.empty = d.empty + 1 end
    end
end

function D:MarkUsed(m, a)
    if not m or self.byGuid[m.guid] ~= m or m == self.me or not m.online or m.class ~= a.class then return end
    local t = m.spells[a.key] or {}
    if t.finish and t.finish > GetTime() then return end
    local duration = t.full or defaults[a.key]
    if not duration then return end
    apply(t, "e", duration, duration, 0)
    t.source = "Manual estimate"
    m.spells[a.key] = t
    if addon.RaidCooldownBar then addon.RaidCooldownBar:Refresh() end
end

-- Player-facing chat is separate from timer traffic. Never announce a
-- prediction, a remote observation or a timer restored after lockdown.
local lastAlert, pendingTargets = {}, {}
-- Announcement only. Keep Grounding out of cooldown snapshots and bar settings.
local grounding = {class="SHAMAN", label="Grounding Totem", chatLabel="GROUNDING TOTEM", ids={8177}}
local whisperText = {
    [rebirth] = "REBIRTH CAST on YOU",
    [stone] = "I put a Soulstone on you. You can resurrect if you die.",
    [innervate] = "I cast Innervate on you!",
    [infusion] = "POWER INFUSION CAST on YOU",
    [intervention] = "DIVINE INTERVENTION CAST on YOU",
}
local tideWhisper = "Mana Tide Totem is down! Stay near the totem for mana." -- older clients
-- Chat is plain text on the wire. Only decorate known CGT messages in
-- the local chat frame, leaving hidden messages and other arguments alone.
local chatSpells, targetedSpells = {[tideWhisper]=tide, ["Mana Tide Totem down!"]=tide}, {}
chatSpells["I cast Rebirth on you! Accept when it's safe."] = rebirth
chatSpells["I cast Divine Intervention on you!"] = intervention
for i=1,8 do chatSpells["Mana Tide Totem down in group "..i.."!"] = tide end
for a, text in pairs(whisperText) do
    chatSpells[text], chatSpells[a.label.." used."], targetedSpells[a.label] = a, a, a
end
local requestSpells = {}
for _, a in ipairs(spells) do
    a.chatLabel = a == protection and "BOP" or a.label:upper()
    requestSpells[a.chatLabel] = a
    requestSpells[a.label:upper()] = a
    if whisperText[a] or a == ward or a == protection then
        targetedSpells[a.chatLabel] = a
        chatSpells[a.chatLabel.." used."] = a
    end
    chatSpells["Could I get " .. a.label .. ", please?"] = a
end
local function requestText(name, a)
    return name:upper() .. " has requested " .. a.chatLabel
end
local function usedText(a, name)
    return a.chatLabel .. " used on " .. name:upper()
end
local function casterText(a, name)
    return name:upper() .. " used " .. a.chatLabel
end
-- Use the same texture for chat and the cooldown bar, even when the bar
-- has never opened. Only the chosen icon has to be readable.
local fallbackIcons = {
    [rebirth]="Spell_Nature_Reincarnation", [stone]="Spell_Shadow_SoulGem",
    [innervate]="Spell_Nature_Lightning", [tide]="Spell_Nature_ManaRegenTotem",
    [infusion]="Spell_Holy_PowerInfusion",
    [grounding]="Spell_Nature_GroundingTotem", [lastStand]="Spell_Holy_AshesToAshes",
    [intervention]="Spell_Holy_DivineIntervention", [ward]="Spell_Holy_Exorcism",
}
local function usableIcon(icon)
    return safe(icon) and ((type(icon) == "number" and icon > 0 and icon ~= 134400)
        or (type(icon) == "string" and icon ~= ""))
end
function D:SpellIcon(a)
    if a.icon then return a.icon end
    local get = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
    for _, id in ipairs(a.ids) do
        if get then
            local ok, icon, original = pcall(get, id)
            if ok then
                if usableIcon(icon) then a.icon = icon; return icon end
                if usableIcon(original) then a.icon = original; return original end
            end
        end
        local info = read(C_Spell and C_Spell.GetSpellInfo, id)
        if accessible(info) and usableIcon(info.iconID) then a.icon = info.iconID; return a.icon end
    end
    -- Never cache a fallback. The spell data may arrive after login.
    return "Interface\\Icons\\" .. (fallbackIcons[a] or "INV_Misc_QuestionMark")
end
local function decorateChat(text)
    local a = chatSpells[text]
    if not a then
        if text:find("|",1,true) or text:find("[\r\n]") then return end
        local clean = text
        if text:find("^%s") or text:find("%s$") then clean = text:match("^%s*(.-)%s*$") end
        a = chatSpells[clean] or requestSpells[clean:match("^.+ has requested (.+)$")]
            or targetedSpells[clean:match("^([%a ]+) used on .+$")]
            or targetedSpells[clean:match("^([%a ]+) cast on .+%.$")]
        if not a and clean:match("^.+ used Mana Tide Totem$") then a = tide end
        if not a and clean:match("^.+ used MANA TIDE TOTEM$") then a = tide end
        if not a and clean:match("^.+ used BOP$") then a = protection end
        if not a and clean:match("^.+ used GROUNDING TOTEM$") then a = grounding end
        if not a and clean:match("^.+ used LAST STAND$") then a = lastStand end
    end
    if not a then return end
    local pair = string.rep("|T"..D:SpellIcon(a)..":14:14|t", 2)
    return pair.." "..text.." "..pair
end
local function chatIcon(frame, event, text, ...)
    if not safe(text) or type(text) ~= "string" then return false end
    local line = decorateChat(text)
    if not line then return false end
    if D.debug then D.debug.chatIcon = event end
    return false, line, ...
end
local chatEvents = {"CHAT_MSG_SAY", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER"}
local registeredChat = {}
local function registerIcons()
    local register = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
    if not register then return 0 end
    local registry = read(ChatFrameUtil and ChatFrameUtil.GetMessageEventFilters) or register
    local count = 0
    for _, event in ipairs(chatEvents) do
        if registeredChat[event] ~= registry and pcall(register, event, chatIcon) then
            registeredChat[event] = registry
        end
        if registeredChat[event] == registry then count = count + 1 end
    end
    return count
end
registerIcons()
function D:PreviewChatIcons(output)
    local count = registerIcons()
    output("Local preview / "..count.." of "..#chatEvents.." chat filters registered / nothing sent")
    for _, sample in ipairs({
        {"Raid", casterText(tide,"Innara Xd")},
        {"Raid", casterText(grounding,"Fuzed")},
        {"Raid", casterText(lastStand,"Eldior")},
        {"Raid", casterText(protection,"White Pill")},
        {"Whisper", requestText("Jump Scared", innervate)},
        {"Whisper", requestText("Jump Scared", infusion)},
        {"Whisper", requestText("Daxts Rotten", stone)},
        {"Whisper", usedText(stone,"Jump Scared")},
        {"Raid", usedText(ward,"Daxts Rotten")},
        {"Say", usedText(rebirth,"White Pill")},
        {"Whisper", whisperText[intervention]},
    }) do
        local kind, message = sample[1], sample[2]
        local color = kind == "Say" and "|cffffffff" or "|cffff80ff"
        output(color.."["..kind.."] "..(decorateChat(message) or message).."|r")
    end
end
function D:AlertEnabled(key)
    local db = CoolGuildToolsCharacterDB
    local p = db and db.cooldownBar
    if key == "extraAlerts" then return p and p[key] == true or false end
    return not p or p[key] ~= false
end
local function canAlert()
    if R.MessagesBlocked() or not current() or D.members.expected < 2 then return false end
    local inside, zone = read(IsInInstance)
    if inside and (zone == "party" or zone == "raid" or zone == "scenario") then return "instance" end
    if zone == "none" then return "outdoors" end
end
local function alertChat(channel, text, target)
    local send = C_ChatInfo.SendChatMessage or SendChatMessage
    if not send then return end
    local ok, result = pcall(send, text, channel, nil, target)
    local accepted = ok and safe(result) and result ~= false
    if D.debug and not accepted then D.debug.alert = channel .. " send failed" end
    return accepted
end
-- Prefer a single nearby announcement. Outdoors, after the caster dies,
-- or on an explicit send failure, use the group's channel if enabled.
local function publicAlert(text, location, useSay, useGroup)
    if not location or R.MessagesBlocked() then return end
    if useSay and location == "instance" and read(UnitIsDeadOrGhost, "player") ~= true then
        if alertChat("SAY", text) then return "SAY" end
    end
    if useGroup and alertChat(D.members.channel, text) then return D.members.channel end
end
local function liveMember(m)
    return m and m ~= D.me and read(UnitGUID, m.unit) == m.guid and read(UnitIsConnected, m.unit) == true
end
function D:RequestSpell(member, ability)
    if not member or not ability or member == self.me then return end
    if R.MessagesBlocked() then return "Whispers are restricted right now." end
    if not current() or self.byGuid[member.guid] ~= member or member.class ~= ability.class
        or not liveMember(member) then return "Player unavailable." end
    local now = GetTime()
    if self.lastRequest and now - self.lastRequest < 2 then return "Wait a moment before requesting another cooldown." end
    self.lastRequest = now
    if not alertChat("WHISPER", requestText(self.me.name, ability), member.name) then
        return "Could not send the cooldown request."
    end
end
local function rememberTarget(unit, target, guid, id)
    if not safe(unit) or unit ~= "player" or not safe(id) then return end
    local a = casts[id]
    if (not whisperText[a] and a ~= ward) or a.class ~= D.me.class then return end
    pendingTargets[a] = nil
    if not safe(guid) or type(guid) ~= "string" or guid == "" or not safe(target)
        or type(target) ~= "string" or target == "" or R.MessagesBlocked() then return end
    local found
    for _, m in ipairs(D.members) do
        if R.SenderMatches(m, target) then
            if found then return end
            found = m
        end
    end
    if liveMember(found) or (a == ward and found == D.me) then
        pendingTargets[a] = {cast=guid, target=found.guid, at=GetTime()}
    end
end
local function announce(a, guid, recipient)
    if not a or a.class ~= D.me.class then return end
    local private = a == stone or a == innervate or a == infusion
    local raidOnly = a == grounding or a == lastStand
    if raidOnly and D.members.kind ~= "raid" then return end
    local groupOnly = raidOnly or a == tide or a == ward or a == protection
    if not groupOnly and not whisperText[a] then return end
    local now, previous = GetTime(), lastAlert[a]
    local late = previous and now - previous.at < 5
    if late then
        if not previous.awaitingBuff or now - previous.at >= 2 or not recipient then return end
        previous.awaitingBuff = nil
    else
        lastAlert[a] = {at=now}
        local pending = pendingTargets[a]
        pendingTargets[a] = nil
        if pending and safe(guid) and guid == pending.cast and now-pending.at < 12 then
            recipient = D.byGuid[pending.target]
        end
    end
    local location = canAlert()
    if not location then return end
    local target = (liveMember(recipient) or (a == ward and recipient == D.me)) and recipient.name
    local group = D:AlertEnabled("castAlerts")
    local whispers = D:AlertEnabled("castWhispers")
    local route
    if groupOnly then
        if not group or (a == protection and not D:AlertEnabled("extraAlerts")) then return end
        if a == ward and not target then
            lastAlert[a].awaitingBuff = true
            return
        end
        local text = target and usedText(a,target) or casterText(a,D.me.name)
        if alertChat(D.members.channel, text) then route = D.members.channel end
        -- In a regular raid PARTY reaches the shaman's subgroup. An instance
        -- group may have a separate home party, so leave that channel alone.
        if a == tide and D.members.channel == "RAID" and alertChat("PARTY", text) then
            route = route and "RAID + PARTY" or "PARTY"
        end
    else
        if not private and not late then
            local text = target and usedText(a,target) or a.chatLabel .. " used."
            route = publicAlert(text, location, D:AlertEnabled("castSay"), group)
        end
        if whispers and target then
            local text = private and usedText(a,target) or whisperText[a]
            if alertChat("WHISPER", text, target) then route = route or "WHISPER" end
        elseif whispers and (private or a == intervention) and recipient ~= D.me then
            lastAlert[a].awaitingBuff = true
        end
    end
    if D.debug and route then D.debug.alert = a.label .. " / " .. route .. " attempted" end
end

local function cast(unit, id, applied, source)
    local debug = D.debug and read(InCombatLockdown) == true and D.debug
    if not safe(unit) or not safe(id) then
        if debug then debug.hiddenCasts = debug.hiddenCasts + 1 end
        return
    end
    if not casts[id] or type(unit) ~= "string" then return end
    local alias = unit == "target" or unit == "focus" or unit == "mouseover"
    if not alias and unit ~= "player" and not unit:match("^raid%d+$") and not unit:match("^party%d+$") then return end
    local a, m = casts[id], unit == "player" and D.me or D.byGuid[read(UnitGUID, unit)]
    if not m or a.class ~= m.class or not m.online then return end
    if m == D.me and a == stone then closeStoneNotice() end
    if m ~= D.me and (D.members.category ~= R.InstanceCategory()
        or (unit ~= m.unit and (not alias or read(UnitGUID, m.unit) ~= m.guid))) then return end
    local t = m.spells[a.key]
    local now = GetTime()
    if t and t.cast and now - t.cast < 1 then return end
    -- An aura can be reported after a more precise snapshot or a reset.
    if applied and t and ((t.observed and t.observed >= applied and not source) or (t.cast and t.cast >= applied - 1)) then return end
    if t and t.finish and t.observed and not t.estimated and now - t.observed < 1
        and t.finish - now >= t.full - 2 then return end
    t = t or {}
    if not t.full then
        local ms = read(GetSpellBaseCooldown, id)
        t.full = M.Integer(ms, 2001, 7200000) and math.ceil(ms / 1000) or defaults[a.key]
    end
    local elapsed = applied and math.max(0, now - applied) or 0
    if not t.full or elapsed >= t.full then return end
    m.spells[a.key] = t
    t.cast, t.castStamp, t.castID = now - elapsed, stamp() - math.floor(elapsed), id
    t.source = source or (applied and "Visible buff" or "Visible cast")
    if debug then debug.uses = debug.uses + 1 end
    apply(t, "e", t.full, t.full, elapsed)
    if m == D.me then
        recordStart(a, t.source)
        queue()
        later("settle", 1.25, report)
    else
        local wait = m.asked and math.max(2, 5.1 - (now - m.asked)) or 2
        later("recovery", wait, recover)
    end
end

-- A shaman can sometimes read the new totem's identity even when its
-- lifetime and the original spellcast event are hidden.
local function totemChanged(slot)
    if D.me.class ~= "SHAMAN" or not GetTotemInfo or not safe(slot) or type(slot) ~= "number" then return end
    local ok, present, name, start, _, _, _, id = pcall(GetTotemInfo, slot)
    if not ok or not safe(present) or present ~= true then return end
    if safe(start) and type(start) == "number" and start > 0 then
        if start > GetTime() + 0.1 or GetTime() - start > 3 then return end
    else
        start = nil
    end
    local named = safe(name) and type(name) == "string" and name ~= ""
    if (safe(id) and id == grounding.ids[1]) or (named and
        (name == grounding.label or name == read(C_Spell and C_Spell.GetSpellName, grounding.ids[1]))) then
        if start then announce(grounding) end
        return
    end
    local t = D.me.spells[tide.key]
    if not safe(id) or casts[id] ~= tide then
        if not named then return end
        id = t and t.rankID or tide.key
        if name ~= tide.label and name ~= read(C_Spell and C_Spell.GetSpellName, id) then return end
    end
    -- A cooldown event may already have started the timer before this
    -- fresh totem confirms the cast. Keep the original deadline.
    if not (t and t.finish and t.finish > GetTime()) then cast("player", id, start, "Totem slot") end
    if start then announce(tide) end
end

-- Added helpful effects can identify a caster even if no cast event arrived.
-- Never attribute the cooldown to the recipient or use an unreadable timestamp.
local function effects(unit, info)
    if not safe(unit) or type(unit) ~= "string" or not accessible(info) then return end
    local added = info.addedAuras
    if not accessible(added) or not D.byGuid[read(UnitGUID, unit)] then return end
    for _, aura in ipairs(added) do
        if D.stoneHide and D.stonePopup.guid and accessible(aura) and safe(aura.spellId)
            and casts[aura.spellId] == stone and D.stonePopup.guid == read(UnitGUID,unit) then
            closeStoneNotice()
        end
        if accessible(aura) and safe(aura.spellId) and casts[aura.spellId]
            and safe(aura.isHelpful) and aura.isHelpful == true and safe(aura.sourceUnit)
            and safe(aura.duration) and type(aura.duration) == "number" and aura.duration > 0
            and safe(aura.expirationTime) and type(aura.expirationTime) == "number" then
            local start = aura.expirationTime - aura.duration
            if start <= GetTime() + 0.1 and start >= GetTime() - 3 then
                cast(aura.sourceUnit, aura.spellId, start)
                local a = casts[aura.spellId]
                if (a == stone or a == innervate or a == infusion or a == intervention or a == ward) and aura.sourceUnit == "player" and start >= GetTime() - 1 then
                    announce(a, nil, D.byGuid[read(UnitGUID, unit)])
                end
            end
        end
    end
end

-- Only running countdowns cross a reload. Saved readiness is never evidence.
local function saveTimers()
    if type(CoolGuildToolsCharacterDB) ~= "table" then CoolGuildToolsCharacterDB = {setupComplete = 0} end
    local saved, now, wall = {}, GetTime(), stamp()
    for _, m in ipairs(D.members) do
        for key, t in pairs(m.spells) do
            if t.finish and t.finish > now and t.full then
                saved[m.guid] = saved[m.guid] or {}
                saved[m.guid][key] = {wall + math.ceil(t.finish - now), t.full}
            end
        end
    end
    CoolGuildToolsCharacterDB.raidTimers = next(saved) and saved or nil
end
local function restoreTimers()
    local db = CoolGuildToolsCharacterDB
    if type(db) ~= "table" or type(db.raidTimers) ~= "table" then return end
    local wall = stamp()
    for guid, timers in pairs(db.raidTimers) do
        local m = D.byGuid[guid]
        if m and type(timers) == "table" then
            for key, pair in pairs(timers) do
                if keys[key] and keys[key].class == m.class and not m.spells[key] and type(pair) == "table"
                    and M.Integer(pair[2], 1, 7200) and M.Integer(pair[1], wall + 1, wall + pair[2]) then
                    local t = {}
                    apply(t, "e", pair[1] - wall, pair[2], 0)
                    if m == D.me and key == stone.key then m.stoneDue = t.finish end
                    m.spells[key] = t
                end
            end
        end
    end
    db.raidTimers = nil
end
local function cancelAlerts()
    pendingTargets = {}
    for _, alert in pairs(lastAlert) do alert.awaitingBuff = nil end
end
local function stopTimers()
    cancelAlerts()
    closeStoneNotice()
    D:Countdown(nil)
    for _, key in ipairs({"debugSummary", "heartbeat", "pending", "settle", "bag", "roster", "rescan", "recovery",
        "discovery", "verifyEntry", "answerEntry", "revive", "resume"}) do cancel(key) end
end
local function reset()
    stopTimers()
    D.hello, D.answer, D.sendError, D.drop, D.entering = nil, nil, nil, nil, nil
    D.members, D.me, D.byGuid, D.reply, D.request = {}, nil, {}, nil, nil
    D.bopDuration, D.bopSource, D.zone = nil, nil, nil
    D.events:UnregisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    D.events:UnregisterEvent("UNIT_SPELLCAST_SENT")
    D.events:UnregisterEvent("UNIT_SPELLCAST_CHANNEL_START")
    D.events:UnregisterEvent("SPELL_UPDATE_COOLDOWN")
    D.events:UnregisterEvent("PLAYER_TOTEM_UPDATE")
    D.events:UnregisterEvent("UNIT_AURA")
    if addon.RaidCooldownBar then addon.RaidCooldownBar:Refresh() end
end
local function roster()
    if R.worldReady == false then return end
    local _, zone = read(IsInInstance)
    if type(zone) == "string" then
        if zone ~= "none" and zone ~= D.zone then D.entering = true end
        D.zone = zone
    end
    local members = R:Members()
    if members.expected == 0 then
        if read(GetNumGroupMembers, members.category) == 0 then reset()
        else invalidate(); later("roster", 3, roster) end
        return
    end
    local me, index = read(UnitGUID, "player"), {}
    if not me or #members ~= members.expected then
        invalidate()
        later("roster", 3, roster)
        return
    end
    local newGroup = members.key ~= D.members.key
    local refreshPeers = D.entering or members.channel ~= D.members.channel or members.kind ~= D.members.kind
    local changed, incomplete = newGroup, false
    for _, m in ipairs(members) do
        local old = D.byGuid[m.guid]
        local _, class = read(UnitClass, m.unit)
        m.class = class or (old and old.class)
        if m.connectionUnknown or (m.online and not m.class) then incomplete = true end
        m.spells = {}
        if old and old.class == m.class then
            if members.channel == D.members.channel then m.rezTarget,m.liveRez = old.rezTarget,old.liveRez end
            m.stoneDue = old.stoneDue
            if not changed and not refreshPeers then m.asked, m.replied, m.pending = old.asked, old.replied, old.pending end
            -- A temporary loss of connection data is not a disconnect.
            -- Preserve this GUID's last visibility for the timer display only.
            if m.connectionUnknown then m.online = old.online end
            m.spells, m.reported, m.sent = old.spells, old.reported, old.sent
            if not refreshPeers then m.confirmed = old.confirmed end
            m.lastExtra, m.extraSent = old.lastExtra, old.extraSent
            if old.online ~= m.online then
                changed, m.reported, m.confirmed = true, nil, nil
                for _, t in pairs(m.spells) do
                    t.stale = true
                    t.ready = false
                end
            end
            m.lastMessage, m.sentAt, m.itemState, m.unreadable = old.lastMessage, old.sentAt, old.itemState, old.unreadable
        else
            changed = true
        end
        index[m.guid] = m
    end
    if not index[me] or not index[me].class then invalidate(); later("roster", 3, roster); return end
    for _, m in ipairs(members) do if m.rezTarget and not index[m.rezTarget] then m.rezTarget,m.liveRez = nil,nil end end
    local previous = D.me and D.byGuid[D.me.rezTarget]
    D.members, D.byGuid, D.me = members, index, index[me]
    if D.stonePopup and D.stonePopup.guid and D.stonePopup.guid ~= D.me.rezTarget then closeStoneNotice() end
    if previous and not previous.online and D.me.rezTarget == previous.guid and index[previous.guid].online then
        D:RemindStone("assignment")
    end
    D:UpdateStones()
    if incomplete and (newGroup or D.entering) then later("roster", 1, roster) end
    restoreTimers()
    D.events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    if D.me.class == "DRUID" or D.me.class == "WARLOCK" or D.me.class == "PALADIN" or D.me.class == "PRIEST" then
        D.events:RegisterEvent("UNIT_SPELLCAST_SENT")
    end
    D.events:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
    D.events:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    if D.me.class == "SHAMAN" and GetTotemInfo then D.events:RegisterEvent("PLAYER_TOTEM_UPDATE") end
    D.events:RegisterEvent("UNIT_AURA")
    if addon.RaidCooldownBar then addon.RaidCooldownBar:Refresh() end
    if changed or D.entering or not D.heartbeat then
        if newGroup or D.entering then
            D:Countdown(nil)
            cancel("answerEntry"); cancel("discovery"); cancel("verifyEntry")
            D.me.lastMessage, D.me.sentAt = nil, nil
            D.hello, D.sendError = nil, nil
            if not R.MessagesBlocked() and R.PrefixRegistered() == false then R.RegisterPrefix() end
            later("discovery", 1.15 + math.random() * 0.45, discover)
            later("verifyEntry", 4, verifyEntry)
            if D.debug then later("debugSummary", 5, function() D:PrintStatus() end) end
        end
        D.entering = nil
        queue(0.1 + math.random() * 0.5)
        D:Recover()
    end
end
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA",
    "GROUP_JOINED", "GROUP_LEFT", "UNIT_CONNECTION", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED",
    "PLAYER_ALIVE", "PLAYER_UNGHOST", "ENCOUNTER_START", "ENCOUNTER_END",
    "READY_CHECK", "START_PLAYER_COUNTDOWN", "CANCEL_PLAYER_COUNTDOWN", "PLAYER_TALENT_UPDATE", "ACTIVE_COMBAT_CONFIG_CHANGED",
    "TRAIT_CONFIG_UPDATED", "SPELLS_CHANGED", "BAG_UPDATE_COOLDOWN"}) do
    pcall(D.events.RegisterEvent, D.events, event)
end
D.events:SetScript("OnEvent", function(_, event, unit, info, id, sentID)
    if event == "PLAYER_LOGOUT" then saveTimers(); reset()
    elseif event == "PLAYER_LEAVING_WORLD" then
        invalidate()
        if addon.RaidCooldownBar then addon.RaidCooldownBar:Hide() end
        stopTimers()
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        if addon.RaidCooldownBar then addon.RaidCooldownBar:Refresh() end
        later("roster", 0.25, roster)
    elseif event == "PLAYER_ENTERING_WORLD" or event == "GROUP_ROSTER_UPDATE" or event == "UNIT_CONNECTION"
        or event == "GROUP_JOINED" or event == "GROUP_LEFT" then
        if event == "PLAYER_ENTERING_WORLD" or (event == "UNIT_CONNECTION" and safe(unit) and unit == "player"
            and safe(info) and info == true) then
            if event == "PLAYER_ENTERING_WORLD" then registerIcons() end
            D.entering, D.drop = true, nil
        end
        later("roster", 0.25, roster)
    elseif not D.me or R.worldReady == false then return
    elseif event == "START_PLAYER_COUNTDOWN" then D:Countdown(info)
    elseif event == "CANCEL_PLAYER_COUNTDOWN" then D:Countdown(nil)
    elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        later("revive", 0.25 + math.random() * 0.45, revived)
    elseif event == "UNIT_SPELLCAST_SENT" then rememberTarget(unit, info, id, sentID)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_CHANNEL_START" then
        cast(unit, id)
        if event == "UNIT_SPELLCAST_SUCCEEDED" and safe(unit) and unit == "player" and safe(id) then
            announce(id == grounding.ids[1] and grounding or casts[id], info)
        end
    elseif event == "UNIT_AURA" then effects(unit, info)
    elseif event == "PLAYER_TOTEM_UPDATE" then totemChanged(unit)
    elseif event == "SPELL_UPDATE_COOLDOWN" then
        captureCooldownStarts()
        -- Also fires on the global cooldown. Coalesce and send only changes.
        later("rescan", 0.35, function() report("cooldowns") end)
    elseif event == "BAG_UPDATE_COOLDOWN" then
        if D.me.class == "WARLOCK" then later("bag", 1.25, function() report(true) end) end
    else
        if event == "READY_CHECK" and D.me.class == "WARLOCK" and R:ReadyEnabled() then D:RemindStone("check") end
        if event == "ENCOUNTER_START" then D:Countdown(nil) end
        if event == "TRAIT_CONFIG_UPDATED" or event == "ACTIVE_COMBAT_CONFIG_CHANGED" then
            if D.me.class ~= "PALADIN" then return end
            if event == "TRAIT_CONFIG_UPDATED" and (not safe(unit) or unit ~= read(C_ClassTalents and C_ClassTalents.GetActiveConfigID)) then return end
        end
        if event == "PLAYER_TALENT_UPDATE" or event == "TRAIT_CONFIG_UPDATED" or event == "ACTIVE_COMBAT_CONFIG_CHANGED"
            or (event == "SPELLS_CHANGED" and D.bopSource == "base fallback") then
            D.bopDuration, D.bopSource = nil, nil
            local timer = D.me.spells[protection.key]
            if timer then timer.newTalents = true end
        end
        if event == "ADDON_RESTRICTION_STATE_CHANGED" then
            invalidate()
            later("roster", 0.25, roster)
            if R.MessagesBlocked() then cancelAlerts() end
            if not R.MessagesBlocked() and not D.hello then later("discovery", 1.5, discover) end
            D:Recover()
        end
        queue(0.1 + math.random() * 0.5)
    end
end)

function D:Open()
    if not current() then roster() end
    if not self.me then return end
    self:Recover()
    if not self.me.reported or GetTime() - self.me.reported > 5 then queue() end
    for _, m in ipairs(self.members) do
        if m ~= self.me and m.online and (not m.reported or GetTime() - m.reported > 45) then
            self:Sync()
            break
        end
    end
end
local function status(m, t, locked, now, ability)
    if not m.online then return "Offline" end
    if not t then return m.unreadable and "Unknown" or m.reported and "None tracked" or "No report" end
    local stale = locked or m.connectionUnknown or t.stale or not t.observed or now - t.observed > 45
    if t.ready then
        if not stale then return "Ready" end
        -- A previous bag check cannot establish that a stone still exists.
        if ability == stone then return "Unknown" end
        return "Last ready", nil, true
    end
    local left = t.finish and math.ceil(t.finish - now)
    if not left then return "Unknown" end
    -- Elapsed time is evidence for an estimate only. A Soulstone also
    -- requires an item in the bags, which a timer can't predict.
    if left <= 0 then
        if ability == stone then return "Unknown" end
        return "~Ready", nil, true
    end
    local estimate = stale or t.estimated
    return ("%s%d:%02d"):format(estimate and "~" or "", math.floor(left / 60), left % 60), left / t.full, estimate
end
D.Status = status
function D:Source(m, t)
    if m == self.me then return "This character" end
    if t and t.source then return t.source end
    if t and t.estimated then return "Restored estimate" end
    if R.MessagesBlocked() then return "Chat paused" end
    if not t and m.confirmed then return "Owner reported no tracked spells" end
    if m.pending then
        return GetTime() - m.pending <= 8 and "Waiting for private reply" or "Private request unanswered"
    end
    return "No spell report"
end
function D:Rows(query)
    local rows, count, online = {}, 0, 0
    local locked, now = R.MessagesBlocked(), GetTime()
    local function add(m, a, t)
        if query ~= "" and not m.name:lower():find(query, 1, true) and not (a and a.label:lower():find(query, 1, true)) then return end
        local label, fraction, estimate = status(m, t, locked, now, a)
        rows[#rows + 1] = {member = m, ability = a, timer = t, label = label, fraction = fraction, estimate = estimate}
    end
    for _, m in ipairs(self.members) do
        if m.online then
            online = online + 1
            if m.reported and now - m.reported <= 45 then count = count + 1 end
        end
        if next(m.spells) then
            for key, t in pairs(m.spells) do add(m, keys[key], t) end
        else add(m) end
    end
    table.sort(rows, function(a, b)
        if a.ability ~= b.ability then
            if not a.ability then return false end
            return not b.ability or a.ability.order < b.ability.order
        end
        return a.member.name < b.member.name
    end)
    return rows, count, online, locked
end
function D:PrintStatus()
    local me = D.me
    local rows, _, _, locked = D:Rows("")
    local own = {}
    for _, row in ipairs(rows) do
        if row.member == me then
            local scan = self.debug and row.timer and row.timer.scan
            own[#own + 1] = (row.ability and row.ability.label .. " " or "") .. row.label .. (scan and (" [" .. scan .. "]") or "")
        end
    end
    local recent, peers = 0, 0
    for _, m in ipairs(D.members) do
        if m ~= me and m.online then
            peers = peers + 1
            if m.confirmed and m.reported and GetTime()-m.reported <= 45 then recent = recent + 1 end
        end
    end
    local sent = me and me.sentAt and ("group send accepted " .. math.floor(GetTime() - me.sentAt) .. "s ago") or "no group send yet"
    if D.sendError then sent = "group send failed (" .. D.sendError .. ")" end
    if R.PrefixRegistered() == false then sent = sent .. " / prefix not registered" end
    print(("CGT cooldowns / %s / %d of %d peers reported / %s%s / %s"):format(D.members.channel or "no group",
        recent, peers, locked and "chat paused / " or "", sent, table.concat(own, ", ")))
    if D.drop and recent < peers then print("CGT last ignored message / " .. D.drop) end
    local d = self.debug
    if d then
        local registered = R.PrefixRegistered()
        print(("CGT debug / %s / %s / %s / prefix %s / chat %s / %ds"):format(self.zone or "loading",
            current() and "roster OK" or "waiting for roster", me and me.regional and "surname" or "realm",
            tostring(registered), locked and "locked" or "open", math.floor(GetTime() - d.start)))
        print(("CGT sent / %d group / %d whisper / %d failed%s"):format(d.broadcasts, d.whispers, d.failed,
            d.failure and (" (" .. d.failure .. ")") or ""))
        print(("CGT received / %d peer packets / %d group reports / %d private replies / %d empty / %d hidden / %d ignored%s"):format(
            d.received, d.reports, d.replies, d.empty, d.hidden, d.rejected, d.lastDrop and (" (" .. d.lastDrop .. ")") or ""))
        print(("CGT combat / %d scans / %d chat locked / %d group sends / %d reports received / %d flag starts / %d visible uses / %d hidden cast events"):format(
            d.scans, d.locked, d.sent, d.combatReports, d.edges, d.uses, d.hiddenCasts))
        if d.lastStart then print("CGT last local combat estimate / " .. d.lastStart) end
        if d.alert then print("CGT last cast alert / " .. d.alert) end
        if d.chatIcon then print("CGT last chat icon / " .. d.chatIcon) end
        if me and me.class == "PALADIN" then
            local t = me.spells[protection.key]
            print("CGT BoP / " .. (t and t.full and (t.full .. "s") or "unknown") .. " / "
                .. (t and t.measured and not t.newTalents and "measured" or D.bopSource or "awaiting talent data"))
        end
    end
    if D.members.kind == "party" then
        for _, member in ipairs(D.members) do
            if member ~= me then
                local state = {}
                for _, row in ipairs(rows) do
                    if row.member == member then
                        local full = d and row.timer and row.timer.full
                        state[#state+1] = (row.ability and row.ability.label .. " " or "") .. row.label
                            .. " (" .. D:Source(member, row.timer) .. (full and (", " .. full .. "s") or "") .. ")"
                    end
                end
                print("CGT " .. member.display .. " / " .. table.concat(state, ", "))
            end
        end
    end
end

function D:Debug(enabled)
    if not enabled then
        self.debug = nil
        cancel("debugSummary")
        print("CGT cooldown debug off")
        return
    end
    if self.debug then self:PrintStatus(); return end
    self.debug = {start=GetTime(), broadcasts=0, whispers=0, failed=0, received=0,
        reports=0, replies=0, rejected=0, hidden=0, empty=0,
        scans=0, locked=0, sent=0, combatReports=0, edges=0, uses=0, hiddenCasts=0}
    print("CGT cooldown debug on / local only / use /cgt cd status or /cgt cd debug off")
    -- Use the ordinary rate-limited entry exchange. No custom diagnostic
    -- messages, no extra privileges and no recurring debug polling.
    if current() and not R.MessagesBlocked() and (not self.probe or GetTime() - self.probe >= 5) then
        self.probe = GetTime()
        if R.PrefixRegistered() == false then R.RegisterPrefix() end
        checkpointReport()
        discover(true)
        self:Recover()
    end
    self:PrintStatus()
    later("debugSummary", 5, function() self:PrintStatus() end)
end
