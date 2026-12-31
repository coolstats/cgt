local _, addon = ...
local C, M = addon.Core, addon.Model
local A = {}
addon.Cooldowns = A
local trackedCasts = {[11479] = true, [11480] = true, [25146] = true}
for _, service in ipairs(M.cooldownServices) do trackedCasts[service.spell] = true end
-- Other elemental transmutes can affect the same alchemy cooldown. Re-read
-- Arcanite's actual API result; never assume a shared or fixed duration.
for spell = 17559, 17566 do trackedCasts[spell] = true end
local function safe(value) return not issecretvalue or not issecretvalue(value) end
local function number(value)
    return safe(value) and type(value) == "number" and value == value and value >= 0 and value < 4102444800
end
local function remaining(start, duration, enabled, rate, wall, uptime)
    if not number(start) or not number(duration) or not safe(enabled) or enabled ~= true
        or not number(rate) or rate <= 0 or duration > 2678400 then return -1 end
    if duration == 0 then return 0 end
    if start == 0 then return -1 end
    local left = (start + duration - uptime) / rate
    if left <= 0 then return 0 end
    if left > 2678400 then return -1 end
    -- Never publish a short global cooldown as the crafting cooldown.
    if duration <= 2 then return -1 end
    return math.ceil(wall + left)
end
local function known(spell)
    local get = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsPlayerSpell or IsSpellKnown
    if type(get) ~= "function" then return nil end
    local ok, value = pcall(get, spell)
    if not ok or not safe(value) or type(value) ~= "boolean" then return nil end
    return value
end
function A.ReadService(index, wall, uptime)
    local service = M.cooldownServices[index]
    if service.item then
        local skillAPI = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID
        if not skillAPI then return -1 end
        local ok, skill = pcall(skillAPI, service.profession)
        if not ok or not safe(skill) then return -1 end
        if skill == nil then return -2 end
        if type(skill) ~= "table" or (canaccesstable and not canaccesstable(skill))
            or not safe(skill.skillID) or skill.skillID ~= service.profession or not number(skill.rank) then return -1 end
        if skill.rank < service.skill then return -2 end
        local countAPI = C_Item and C_Item.GetItemCount or GetItemCount
        if not countAPI then return -1 end
        local owned, count = pcall(countAPI, service.item, false, false, false, false)
        if not owned or not number(count) or count < 1 then return -1 end
        local get = C_Item and C_Item.GetItemCooldown or (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
        if not get then return -1 end
        local success, start, duration, enabled = pcall(get, service.item)
        if not success then return -1 end
        if not safe(enabled) then return -1 end
        return remaining(start, duration, enabled == true or enabled == 1, 1, wall, uptime)
    end
    local learned = known(service.spell)
    if learned == nil then return -1 end
    if not learned then return -2 end
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, service.spell)
        if not ok or not safe(info) or type(info) ~= "table" or (canaccesstable and not canaccesstable(info)) then return -1 end
        if not safe(info.isOnGCD) or info.isOnGCD or not safe(info.modRate) then return -1 end
        return remaining(info.startTime, info.duration, info.isEnabled, info.modRate or 1, wall, uptime)
    elseif GetSpellCooldown then
        local ok, start, duration, enabled, rate = pcall(GetSpellCooldown, service.spell)
        if not ok or not safe(enabled) then return -1 end
        return remaining(start, duration, enabled == 1, rate or 1, wall, uptime)
    end
    return -1
end
function A.Read()
    local wall, uptime = C:CooldownTime(), GetTime()
    if not number(wall) or not number(uptime) then return nil end
    local values = {}
    for i = 1, 3 do values[i] = A.ReadService(i, wall, uptime) end
    if values[1] == -1 and values[2] == -1 and values[3] == -1 then return nil end
    return values
end
local function equal(a, b)
    if not a or not b then return false end
    for i = 1, 3 do
        if a[i] ~= b[i] and not (a[i] > 0 and b[i] > 0 and math.abs(a[i] - b[i]) <= 2) then return false end
    end
    return true
end
function A:Cancel()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    self.candidate, self.candidateKey, self.confirmations = nil, nil, nil
end
function A:Finish(ok, message)
    self.pending, self.awaitGuild, self.force = false, false, nil
    self.candidate, self.candidateKey, self.confirmations = nil, nil, nil
    self.status = message
    local callback, report = self.callback, self.report
    self.callback, self.report = nil, nil
    if callback then callback(message, ok)
    elseif report and DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("Cool Guild Tools cooldowns: " .. message)
        local r = ok and C.db and C.me and C.db.cooldowns[C.me.guid]
        if r then
            local labels, parts = {ready = "Ready", estimated = "Due / estimated", unknown = "Unknown", unavailable = "Not learned / unavailable"}, {}
            for i, service in ipairs(M.cooldownServices) do
                local state, left = M.CooldownState(r, i, C:CooldownTime(), true)
                parts[i] = service.name .. ": " .. (state == "waiting" and M.CooldownDuration(left) or labels[state])
            end
            DEFAULT_CHAT_FRAME:AddMessage(table.concat(parts, " / "))
        end
    end
end
function A:Queue(delay, force)
    if not self.worldReady then return end
    self.pending, self.force = true, self.force or force
    if self.timer then return end
    self.timer = C_Timer.NewTimer(delay, function() self.timer = nil; self:Scan() end)
end
function A:Request(callback)
    local reason
    if not self.worldReady then reason = "Wait until you are in the world."
    elseif self.lastManual and GetTime() - self.lastManual < 5 then reason = "Wait five seconds between crafting cooldown scans." end
    if reason then
        if callback then callback(reason, false) end
        return reason
    end
    self.lastManual, self.callback, self.report = GetTime(), callback, callback == nil
    self.retries = 0; self:Cancel(); self:Queue(0.1, true)
    if not C.db or not C.me or not C.guild then return "Crafting scan queued until your guild roster loads." end
    if (InCombatLockdown and InCombatLockdown()) or
        (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
        return "Crafting scan queued until restrictions end."
    end
end
function A:Scan()
    if not self.worldReady or not self.pending then return end
    if not C.db or not C.me or not C.guild then self.awaitGuild = true; return end
    local ok, guid = pcall(UnitGUID, "player")
    if not ok or not safe(guid) or guid ~= C.me.guid then self.awaitGuild = true; return end
    self.awaitGuild = false
    if (InCombatLockdown and InCombatLockdown()) or
        (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
        self:Cancel(); return -- resume only this pending scan after restrictions lift
    end
    local values = self.Read()
    if not values then
        self.retries = (self.retries or 0) + 1
        if self.retries < 4 then self:Queue(self.retries)
        else self:Finish(false, "Cooldowns unavailable; no saved report was erased") end
        return
    end
    local key = C.guild .. "/" .. guid
    if self.candidateKey ~= key or not equal(self.candidate, values) then
        self.confirmations = (self.confirmations or 0) + 1
        if self.confirmations > 4 then self:Finish(false, "Cooldown readings are unstable; try Refresh my CDs"); return end
        self.candidate, self.candidateKey = values, key; self:Queue(0.5); return
    end
    self.candidate, self.candidateKey, self.retries = nil, nil, 0
    local saved, why = C:SetOwnCooldowns(values[1], values[2], values[3], self.force)
    self:Finish(saved, why)
end
function A:ArmHour()
    if self.hour or not self.worldReady then return end
    self.nextHour = self.nextHour or GetTime() + 3600
    self.hour = C_Timer.NewTimer(math.max(1, self.nextHour - GetTime()), function()
        self.hour = nil; self.nextHour = GetTime() + 3600
        self.retries = 0; self:Queue(0.2, true); self:ArmHour()
    end)
end
local events = CreateFrame("Frame")
A.events = events
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT", "GUILD_ROSTER_UPDATE",
    "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED"}) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event, unit, _, spell)
    if event == "PLAYER_LOGOUT" or event == "PLAYER_LEAVING_WORLD" then
        A.worldReady = false; A:Cancel()
        if A.hour then A.hour:Cancel(); A.hour = nil end
        A.callback, A.report = nil, nil
    elseif event == "PLAYER_ENTERING_WORLD" then
        A.worldReady = true
        if not A.started then A.started = true; A.retries = 0; A:Queue(1, true)
        elseif A.pending then A:Queue(0.5) end
        A:ArmHour()
    elseif event == "GUILD_ROSTER_UPDATE" then
        if A.pending and A.awaitGuild then A:Queue(0.25) end
    elseif event == "PLAYER_REGEN_ENABLED" or event == "ADDON_RESTRICTION_STATE_CHANGED" then
        if A.pending then A:Queue(0.5) end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and safe(unit) and unit == "player" and safe(spell) then
        if trackedCasts[spell] then A.retries = 0; A:Cancel(); A:Queue(2) end
    end
end)
