local addon, checks = {}, 0
local function check(value, why) checks = checks + 1; assert(value, why) end
local clock, timers, messages, reads, changes = 1000, {}, 0, 0, 0
function GetTime() return clock end
function GetServerTime() return math.floor(1800000000 + clock) end
time = GetServerTime
function CreateFrame()
    local frame = {events = {}}
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:SetScript(_, callback) self.callback = callback end
    return frame
end
C_Timer = {NewTimer = function(delay, callback)
    local t = {at = clock + delay, callback = callback}
    function t:Cancel() self.cancelled = true end
    timers[#timers + 1] = t; return t
end}
local function advance(seconds)
    local finish = clock + seconds
    for iteration = 1, 100 do
        local nextTimer
        for _, timer in ipairs(timers) do
            if not timer.cancelled and timer.at <= finish and (not nextTimer or timer.at < nextTimer.at) then nextTimer = timer end
        end
        if not nextTimer then clock = finish; return end
        nextTimer.cancelled = true; clock = nextTimer.at; nextTimer.callback()
    end
    error("unbounded cooldown polling")
end
local owner, other = "Player-1-00000001", "Player-1-00000002"
function UnitGUID() return owner end
local combat = false
function InCombatLockdown() return combat end
C_ChatInfo = {InChatMessagingLockdown = function() return false end}
local secret = setmetatable({}, {__tostring = function() error("formatted secret") end, __index = function() error("indexed secret") end})
function issecretvalue(value) return rawequal(value, secret) end
function canaccesstable(value) return not issecretvalue(value) end
local learned = {[17187] = true, [18560] = false}
function IsPlayerSpell(id) return learned[id] == true end
local spells = {[17187] = {startTime = 950, duration = 7200, isEnabled = true, modRate = 1}}
C_Spell = {GetSpellCooldown = function(id) reads = reads + 1; return spells[id] end}
local salt, saltCount = {start = 900, duration = 259200, enabled = true}, 1
C_Item = {GetItemCount = function(id, bank, uses, reagent, account)
    check(id == 15846 and not bank and not uses and not reagent and not account, "only the carried Salt Shaker establishes readable item availability")
    return saltCount
end, GetItemCooldown = function(id) reads = reads + 1; return salt.start, salt.duration, salt.enabled end}
C_SkillInfo = {GetSkillLineInfoByID = function(id)
    check(id == 165, "cooldown tracking does not run the full profession detector")
    return {skillID = 165, rank = 300}
end}
assert(loadfile("raid_teams/ForeverRaidTeams/Model.lua"))("ForeverRaidTeams", addon)
assert(loadfile("raid_teams/ForeverRaidTeams/Core.lua"))("ForeverRaidTeams", addon)
local C, M = addon.Core, addon.Model
C.db, C.guild, C.me = M.New(), "guild", {guid = owner, rank = 4}
C.sync = {ShareCooldowns = function(_, guid) check(guid == owner, "only the own GUID can be published"); messages = messages + 1 end}
addon.Professions = {QueueRefresh = function() changes = changes + 1 end}
C.Changed = function() error("cooldown updates must not refresh native roster/rank or raid-group state") end
assert(loadfile("raid_teams/ForeverRaidTeams/Cooldowns.lua"))("ForeverRaidTeams", addon)
local A = addon.Cooldowns
local function event(name, unit, spell) A.events.callback(A.events, name, unit, "cast", spell) end
local values = A.Read()
check(values[1] == GetServerTime() + 7150 and values[2] == -2 and values[3] == GetServerTime() + 259100,
    "spell and item cooldowns convert session times into portable server-time expiries")
spells[17187].duration = 0
check(A.Read()[1] == 0, "a learned readable spell with no cooldown is Ready")
learned[17187] = false
check(A.Read()[1] == -2, "an unlearned recipe is never mistaken for a ready cooldown")
learned[17187] = true; spells[17187].duration = 7200
saltCount = 0
check(A.Read()[3] == -1, "a missing Salt Shaker yields Unknown instead of an invented Ready")
saltCount = 1
spells[17187].startTime = secret
check(A.Read()[1] == -1, "secret cooldown values are neither compared nor serialized")
spells[17187].startTime = 950; spells[17187].isOnGCD = true
check(A.Read()[1] == -1, "a global cooldown is not reported as the crafting cooldown")
spells[17187].isOnGCD = false
spells[17187].modRate = secret
check(A.Read()[1] == -1, "secret modification rates are rejected before fallback expressions")
spells[17187].modRate = 1
C_SpellBook = {IsSpellKnown = function(id) return learned[id] == true end}
local oldKnown = IsPlayerSpell
IsPlayerSpell = function() error("the supported Forever API must take precedence over a deprecated alias") end
check(A.Read()[1] > GetServerTime(), "the supported Forever spell knowledge API takes precedence")
IsPlayerSpell, C_SpellBook = oldKnown, nil
event("PLAYER_ENTERING_WORLD"); advance(1.2)
check(messages == 0, "startup waits for a confirming read")
advance(0.6)
check(messages == 1 and changes == 1 and C.db.cooldowns[owner][3] == 1800008150, "startup saves and shares the real own cooldown record")
local before = reads
event("GUILD_ROSTER_UPDATE"); event("PLAYER_REGEN_ENABLED"); event("UNIT_SPELLCAST_SUCCEEDED", "player", 123)
advance(100)
check(reads == before and messages == 1, "ordinary guild/combat/spell events do not scan crafting cooldowns")
event("PLAYER_LEAVING_WORLD"); advance(10); event("PLAYER_ENTERING_WORLD"); advance(2)
check(reads == before and messages == 1, "zoning preserves the hourly deadline without an extra scan")
spells[17187].startTime, spells[17187].duration = clock, 172800
event("UNIT_SPELLCAST_SUCCEEDED", "party1", 17187); advance(3)
check(reads == before, "another unit cannot trigger a local crafting report")
event("UNIT_SPELLCAST_SUCCEEDED", "player", 17187); advance(3)
check(messages == 2 and C.db.cooldowns[owner][3] > GetServerTime() + 170000, "using a tracked craft updates its expiry promptly")
before = reads; event("UNIT_SPELLCAST_SUCCEEDED", "player", 17563); advance(3)
check(reads > before and messages == 2, "related elemental transmutes recheck the real Arcanite API without publishing unchanged data")
local callbackStatus, callbackOK
A:Request(function(status, ok) callbackStatus, callbackOK = status, ok end); advance(1)
check(callbackOK and messages == 3 and not A.callback, "an explicit refresh reports success and releases its callback")
A:Request(function(status, ok) callbackOK = ok end)
check(callbackOK == false and messages == 3, "repeated manual refreshes are throttled")
local ownBefore = C.db.cooldowns[owner]
check(not C:SetOwnCooldowns(nil, 0, 0) and C.db.cooldowns[owner] == ownBefore, "malformed own readings cannot replace saved cooldowns")
C.db.cooldowns[other] = {1, GetServerTime(), 0, 0, 0}
local otherPacket = M.CooldownMessage(C.guild, other, C.db.cooldowns[other])
before = messages
advance(A.nextHour - clock + 1)
check(messages == before + 1 and not A.timer, "one hourly refresh updates the report timestamp without continuous polling")
check(M.CooldownMessage(C.guild, other, C.db.cooldowns[other]) == otherPacket, "automatic and manual scans never edit another character")
before = reads; combat = true
advance(A.nextHour - clock + 1)
check(reads == before and A.pending, "the hourly read pauses safely in combat")
combat = false; event("PLAYER_REGEN_ENABLED"); advance(2)
check(reads > before and not A.pending, "a pending hourly read finishes after combat")
before = reads; event("PLAYER_REGEN_ENABLED"); advance(2)
check(reads == before, "combat ending cannot trigger an extra scan after completion")
local oldSpellAPI, oldSkillAPI = C_Spell.GetSpellCooldown, C_SkillInfo.GetSkillLineInfoByID
learned[18560] = true
C_Spell.GetSpellCooldown = function() error("unavailable") end
C_SkillInfo.GetSkillLineInfoByID = function() error("unavailable") end
ownBefore = C.db.cooldowns[owner]; advance(5)
A:Request(function(status, ok) callbackOK = ok end); advance(10)
check(callbackOK == false and C.db.cooldowns[owner] == ownBefore and not A.timer, "entirely unavailable reads exhaust bounded retries without erasing data")
C_Spell.GetSpellCooldown, C_SkillInfo.GetSkillLineInfoByID = oldSpellAPI, oldSkillAPI
local unstableReads = 0
C_Spell.GetSpellCooldown = function()
    unstableReads = unstableReads + 1
    return {startTime = GetTime() + unstableReads * 100, duration = 7200, isEnabled = true, modRate = 1}
end
advance(5); A:Request(function(_, ok) callbackOK = ok end); advance(10)
check(not callbackOK and not A.timer and not A.pending and unstableReads <= 10 and C.db.cooldowns[owner] == ownBefore,
    "fluctuating cooldown readings stop after bounded confirmation attempts without overwriting the saved record")
C_Spell.GetSpellCooldown = oldSpellAPI
local chat = {}
DEFAULT_CHAT_FRAME = {AddMessage = function(_, message) chat[#chat + 1] = message end}
advance(5); A:Request(); advance(1)
check(#chat == 2 and chat[2]:find("Arcanite Bar:", 1, true) and chat[2]:find("Mooncloth:", 1, true)
    and chat[2]:find("Cured Rugged Hide:", 1, true),
    "manual slash refresh prints the actual own cooldown states for in-game verification")
event("PLAYER_LOGOUT")
check(not A.timer and not A.hour and not A.callback and not A.candidate, "logout cancels both timers and releases transient scan state")
print(("PASS cooldown API/collector: %d checks"):format(checks))
