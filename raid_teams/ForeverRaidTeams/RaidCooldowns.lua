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
ability("DRUID", "Rebirth", 20484, 20739, 20742, 20747, 20748)
local stone = ability("WARLOCK", "Soulstone", 20707, 20762, 20763, 20764, 20765)
stone.items = {5232, 16892, 16893, 16895, 16896}
stone.learn = {693, 20752, 20755, 20756, 20757}
ability("SHAMAN", "Mana Tide Totem", 16190, 17354, 17359)
ability("DRUID", "Innervate", 29166)
ability("DRUID", "Tranquility", 740, 8918, 9862, 9863)
ability("PALADIN", "Divine Shield", 642, 1020)
ability("PALADIN", "Blessing of Protection", 1022, 5599, 10278)
ability("PALADIN", "Lay on Hands", 633, 2800, 10310)
ability("PALADIN", "Divine Intervention", 19752)
ability("PRIEST", "Power Infusion", 10060)
ability("PRIEST", "Fear Ward", 6346)
ability("WARRIOR", "Shield Wall", 871)
ability("WARRIOR", "Last Stand", 12975)
ability("MAGE", "Ice Block", 11958)
ability("ROGUE", "Vanish", 1856, 1857)
ability("HUNTER", "Feign Death", 5384)

local function safe(v) return not issecretvalue or not issecretvalue(v) end
local function read(fn, ...)
    if not fn then return end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok and safe(a) and safe(b) and safe(c) and safe(d) then return a, b, c, d end
end
local function rank(a)
    local ids = a.learn or a.ids
    local knows = C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
    for i = #ids, 1, -1 do
        local learned = read(knows, ids[i])
        if learned == true then return ids[i] end
        if learned ~= false then return nil end
    end
    return false
end
local function timer(start, duration, enabled, rate)
    if not safe(start) or not safe(duration) or not safe(enabled) or not safe(rate) then return end
    if type(start) ~= "number" or type(duration) ~= "number" or start < 0 or duration < 0
        or (enabled ~= 1 and enabled ~= true) then return end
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
        local held
        for _, item in ipairs(a.items) do
            local left, full = timer(read(C_Container and C_Container.GetItemCooldown or GetItemCooldown, item))
            if left and left > 0 then return left, full end
            if left == 0 and (read(C_Item and C_Item.GetItemCount or GetItemCount, item) or 0) > 0 then held = true end
        end
        if held then return 0 end
        return
    end
    if C_Secrets and C_Secrets.ShouldSpellCooldownBeSecret and read(C_Secrets.ShouldSpellCooldownBeSecret, id) ~= false then return end
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = read(C_Spell.GetSpellCooldown, id)
        if type(info) ~= "table" or (canaccesstable and not canaccesstable(info)) then return end
        return timer(info.startTime, info.duration, info.isEnabled, info.modRate)
    end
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
    if full > 0 then t.full = full end
    if mode == "u" then t.stale = true; return end
    t.observed, t.stale = GetTime() - age, nil
    t.ready = mode == "r"
    t.estimated = mode == "e"
    t.finish = not t.ready and t.observed + left or nil
end
local function report(checkBag)
    if not current() then
        if D.me and R.worldReady ~= false then later("heartbeat", 5, report) end
        return
    end
    local me, payload, soonest = D.me, {}, 30
    for _, a in ipairs(spells) do
        if a.class == me.class then
            local id = rank(a)
            if id then
                local t = me.spells[a.key] or {}
                me.spells[a.key] = t
                -- Learn a first-pull estimate from the client when available.
                -- A measured duration always replaces this baseline.
                if not t.full and a ~= stone and read(InCombatLockdown) == false and not R.MessagesBlocked() then
                    local ms = read(GetSpellBaseCooldown, id)
                    if M.Integer(ms, 2001, 7200000) then t.full = math.ceil(ms / 1000) end
                end
                local ok, left, full = pcall(scan, a, id)
                if not ok then left, full = nil, nil end
                -- Some clients return a stale zero immediately after a cast.
                if t.cast and GetTime() - t.cast < 1 and left == 0 then left = nil end
                if left == nil and t.cast and t.finish and t.finish > GetTime() and t.estimated then
                    left = math.ceil(t.finish - GetTime())
                    payload[#payload + 1] = a.key .. ":" .. left .. ":" .. t.full .. ":e"
                else
                    local mode = not left and "u" or left == 0 and "r" or "c"
                    apply(t, mode, left, full or 0, 0)
                    payload[#payload + 1] = a.key .. ":" .. (left or 0) .. ":" .. (t.full or 0) .. ":" .. mode
                end
                if left and left > 0 then soonest = math.min(soonest, left + 0.25) end
            elseif id == false and read(InCombatLockdown) == false then
                me.spells[a.key] = nil
            elseif me.spells[a.key] then
                local t = me.spells[a.key]
                t.stale = true
                payload[#payload + 1] = a.key .. ":0:" .. (t.full or 0) .. ":u"
            end
        end
    end
    me.reported = GetTime()
    local message = table.concat({"D1", me.guid, stamp(), table.concat(payload, ",")}, "|")
    -- Bag events can fire for unrelated items. Keep the regular heartbeat
    -- deadline when the Soulstone's state and expiry have not changed.
    local stoneTimer = me.spells[stone.key]
    local itemState = stoneTimer and (stoneTimer.stale and "unknown" or stoneTimer.finish or stoneTimer.ready)
    if checkBag and D.heartbeat then
        if itemState == me.itemState then return end
        if type(itemState) == "number" and type(me.itemState) == "number" and math.abs(itemState - me.itemState) < 1 then return end
    end
    me.itemState = itemState
    if not R.MessagesBlocked() and #message <= 255 and message ~= me.lastMessage then
        if R.SendAddon(message, D.members.channel) then me.lastMessage = message
        else soonest = math.min(soonest, 5) end
    end
    cancel("heartbeat")
    later("heartbeat", soonest, report)
end
local function queue(delay)
    if not D.me then return end
    later("pending", delay or 0.2, report)
end
function D:Sync()
    if not current() or R.MessagesBlocked() or not R.IsLeader("player") then return end
    if self.request and GetTime() - self.request < 5 then return end
    self.request = GetTime()
    R.SendAddon("Q1|" .. self.me.guid, self.members.channel)
    queue()
end
function D:Receive(f, channel, sender)
    if not current() or channel ~= self.members.channel then return end
    local m = self.byGuid[f[2]]
    local name = C:Canonical(sender)
    if not m or m == self.me or not name or name:lower() ~= m.name:lower()
        or not m.online or read(UnitGUID, m.unit) ~= m.guid then return end
    if f[1] == "Q1" then
        if #f == 2 and R.IsLeader(m.unit) and (not self.reply or GetTime() - self.reply >= 4) then
            self.reply = GetTime()
            queue(0.1 + math.random() * 0.6)
        end
        return
    end
    if #f ~= 4 then return end
    local sent = tonumber(f[3])
    if not M.Integer(sent, 1, 4102444800) or (m.sent and sent < m.sent) then return end
    local age = stamp() - sent
    if age < -2 or age > 10 then return end
    local parsed = {}
    if f[4] ~= "" then
        for field in (f[4] .. ","):gmatch("(.-),") do
            local key, left, full, mode = field:match("^(%d+):(%d+):(%d+):([rceu])$")
            key, left, full = tonumber(key), tonumber(left), tonumber(full)
            if not keys[key] or keys[key].class ~= m.class or parsed[key]
                or not M.Integer(full, 0, 7200) or not M.Integer(left, 0, full)
                or ((mode == "c" or mode == "e") ~= (left > 0)) then return end
            parsed[key] = {left, full, mode}
        end
    end
    local fresh = {}
    for key, entry in pairs(parsed) do
        local t = m.spells[key] or {}
        if not t.castStamp or sent > t.castStamp or entry[3] ~= "r" then
            apply(t, entry[3], entry[1], entry[2], math.max(0, age))
        end
        fresh[key] = t
    end
    m.spells, m.sent, m.reported = fresh, sent, GetTime() - math.max(0, age)
end

local function cast(unit, id)
    if not safe(unit) or not safe(id) or not casts[id] or type(unit) ~= "string" then return end
    if unit ~= "player" and not unit:match("^raid%d+$") and not unit:match("^party%d+$") then return end
    local a, m = casts[id], D.byGuid[read(UnitGUID, unit)]
    if not m or a.class ~= m.class or not m.online then return end
    if m ~= D.me and (unit ~= m.unit or D.members.category ~= R.InstanceCategory()) then return end
    local t = m.spells[a.key]
    if t and t.cast and GetTime() - t.cast < 1 then return end
    if not t and m ~= D.me then return end
    t = t or {}
    m.spells[a.key] = t
    t.cast, t.castStamp = GetTime(), stamp()
    t.ready, t.finish = false, nil
    if t.full then
        apply(t, "e", t.full, t.full, 0)
    else
        t.stale = true
    end
    if m == D.me then
        queue()
        later("settle", 1.25, report)
    end
end

local function reset()
    for _, key in ipairs({"heartbeat", "pending", "settle", "bag", "roster"}) do cancel(key) end
    D.members, D.me, D.byGuid, D.reply, D.request = {}, nil, {}, nil, nil
    D.events:UnregisterEvent("UNIT_SPELLCAST_SUCCEEDED")
end
local function roster()
    if R.worldReady == false then return end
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
    local changed = members.key ~= D.members.key
    for _, m in ipairs(members) do
        local old = D.byGuid[m.guid]
        local _, class = read(UnitClass, m.unit)
        m.class = class or (old and old.class)
        m.spells = {}
        if old and old.class == m.class and old.online == m.online then
            m.spells, m.reported, m.sent = old.spells, old.reported, old.sent
        else
            changed = true
        end
        index[m.guid] = m
    end
    if not index[me] or not index[me].class then invalidate(); later("roster", 3, roster); return end
    D.members, D.byGuid, D.me = members, index, index[me]
    D.events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    if changed or not D.heartbeat then queue(0.1 + math.random() * 0.5) end
end
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT", "GROUP_ROSTER_UPDATE",
    "GROUP_LEFT", "UNIT_CONNECTION", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED", "ENCOUNTER_END",
    "READY_CHECK", "START_PLAYER_COUNTDOWN", "PLAYER_TALENT_UPDATE", "BAG_UPDATE_COOLDOWN"}) do
    pcall(D.events.RegisterEvent, D.events, event)
end
D.events:SetScript("OnEvent", function(_, event, unit, _, id)
    if event == "PLAYER_LOGOUT" then reset()
    elseif event == "PLAYER_LEAVING_WORLD" then
        invalidate()
        cancel("heartbeat"); cancel("pending"); cancel("settle"); cancel("bag"); cancel("roster")
    elseif event == "PLAYER_ENTERING_WORLD" or event == "GROUP_ROSTER_UPDATE" or event == "UNIT_CONNECTION" or event == "GROUP_LEFT" then
        later("roster", 0.25, roster)
    elseif not D.me or R.worldReady == false then return
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then cast(unit, id)
    elseif event == "BAG_UPDATE_COOLDOWN" then
        if D.me.class == "WARLOCK" then later("bag", 1.25, function() report(true) end) end
    else
        if event == "ADDON_RESTRICTION_STATE_CHANGED" then invalidate() end
        queue(0.1 + math.random() * 0.5)
    end
end)

local function status(m, t, locked, now)
    if not m.online then return "Offline" end
    if not t then return m.reported and "None tracked" or "No report" end
    local stale = locked or t.stale or not t.observed or now - t.observed > 45
    if t.ready then return stale and "Last ready" or "Ready" end
    local left = t.finish and math.ceil(t.finish - now)
    if not left or left <= 0 then return "Unknown" end
    local estimate = stale or t.estimated
    return ("%s%d:%02d"):format(estimate and "~" or "", math.floor(left / 60), left % 60), left / t.full, estimate
end
function D:Rows(query)
    local rows, count, online = {}, 0, 0
    local locked, now = R.MessagesBlocked(), GetTime()
    local function add(m, a, t)
        if query ~= "" and not m.name:lower():find(query, 1, true) and not (a and a.label:lower():find(query, 1, true)) then return end
        local label, fraction, estimate = status(m, t, locked, now)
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
SLASH_CGTCD1 = "/cgtcd"
SlashCmdList.CGTCD = function()
    if not R.frame or not R.frame:IsShown() then R:Open() end
    R:SetView("cooldowns")
end
