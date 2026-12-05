local addon = {}
assert(loadfile("raid_teams/ForeverRaidTeams/Model.lua"))("ForeverRaidTeams", addon)
local M, checks = addon.Model, 0
local function check(value, why) checks = checks + 1; assert(value, why) end
local clock, timers, writes = 0, {}, 0
function CreateFrame()
    local f = {events = {}}
    function f:RegisterEvent(event) self.events[event] = true end
    function f:SetScript(_, callback) self.callback = callback end
    return f
end
C_Timer = {NewTimer = function(delay, callback)
    local timer = {at = clock + delay, callback = callback}
    function timer:Cancel() self.cancelled = true end
    timers[#timers + 1] = timer; return timer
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
    error("unbounded profession retry loop")
end
local owner, other = "Player-1-00000001", "Player-1-00000002"
local C = {db = M.New(), guild = "guild", me = {guid = owner}}
addon.Core = C
function UnitGUID() return owner end
local blocked = false
function InCombatLockdown() return blocked end
C_ChatInfo = {InChatMessagingLockdown = function() return false end}
local secret = setmetatable({}, {__tostring = function() error("secret formatted") end, __index = function() error("secret indexed") end})
function issecretvalue(value) return rawequal(value, secret) end
function canaccesstable(value) return not issecretvalue(value) end
function C:SetProfessions(...)
    check(select("#", ...) == 7, "auto detection cannot pass another character as a target")
    local values = {...}; writes = writes + 1
    local previous = self.db.professions[self.me.guid]
    local r = {(previous and previous[1] or 0) + 1, math.floor(clock), unpack(values)}
    check(M.ValidProfession(self.me.guid, r), "auto detection stores a valid bounded nine-number profile")
    self.db.professions[self.me.guid] = r
    return true
end
local slots, records, lines = {}, {}, {}
GetProfessions = function() return unpack(slots, 1, 6) end
GetProfessionInfo = function(index)
    local p = records[index]
    if not p then return nil end
    return "localized name", "icon", p.rank, 300, 1, 0, p.id
end
C_SkillInfo = {GetNumSkillLines = function() return 20 end,
    GetSkillLineInfoByID = function(id) return lines[id] end}
assert(loadfile("raid_teams/ForeverRaidTeams/AutoProfessions.lua"))("ForeverRaidTeams", addon)
local A = addon.AutoProfessions
local function event(name, unit) A.events.callback(A.events, name, unit) end
local function reset() A:Cancel(); A.retries = 0 end
check(writes == 0 and not A.timer, "loading the module does not scan or write before entering the world")
slots = {[1] = 10, [2] = 11, [4] = 14, [5] = 15}
records = {[10] = {id = 182, rank = 280}, [11] = {id = 171, rank = 275},
    [14] = {id = 356, rank = 125}, [15] = {id = 185, rank = 200}}
lines[129] = {skillID = 129, rank = 175}
local report = A.Read()
check(report[3] == 171 and report[4] == 275 and report[5] == 182 and report[6] == 280,
    "native profession slots use canonical IDs, sorted with skills attached")
check(report[7] == 200 and report[8] == 175 and report[9] == 125, "nil slot gaps and legacy First Aid are handled")
event("PLAYER_ENTERING_WORLD"); advance(0.6)
check(writes == 0 and A.candidate ~= nil, "first startup read waits for confirmation")
advance(0.6)
check(writes == 1 and C.db.professions[owner][3] == 171, "stable own professions are populated automatically")
local initialWrites = writes
local read, reads = A.Read, 0
A.Read = function(...) reads = reads + 1; return read(...) end
local function restart() event("PLAYER_LOGOUT"); event("PLAYER_ENTERING_WORLD") end
local beforeReads = reads
for i = 1, 20 do
    event("SKILL_LINES_CHANGED"); event("GUILD_ROSTER_UPDATE"); event("UNIT_GUILD", "player")
    event("PLAYER_REGEN_ENABLED"); event("ADDON_RESTRICTION_STATE_CHANGED")
end
event("PLAYER_LEAVING_WORLD"); event("PLAYER_ENTERING_WORLD"); advance(20)
check(reads == beforeReads and writes == initialWrites and not A.timer,
    "skill changes, roster events, guild changes, combat, restrictions and zoning cannot start another scan")
check(not A.events.events.SKILL_LINES_CHANGED and not A.events.events.UNIT_GUILD,
    "completed startup detection has no skill-change or guild-change subscriptions")
restart(); advance(2)
check(reads == beforeReads + 1 and writes == initialWrites and not A.timer,
    "a new login or reload reads once and unchanged data is not revised or reshared")
local originalSlots = GetProfessions
GetProfessions = function() return 11, 10, nil, 14, 15 end
A:Request(); advance(2)
check(writes == initialWrites, "API slot order changes do not create false edits")
GetProfessions = originalSlots
records[11].rank = 276
beforeReads = reads
for i = 1, 20 do event("SKILL_LINES_CHANGED") end
advance(2)
check(writes == initialWrites and reads == beforeReads, "gaining a skill point causes no automatic read during the session")
restart(); advance(1.2)
check(writes == initialWrites + 1 and C.db.professions[owner][4] == 276, "the next login or reload picks up skill changes")
C.db.professions[other] = {1, 0, 164, 300, 186, 300, 0, 0, 0}
local otherPacket = M.ProfessionMessage("guild", other, C.db.professions[other])
local before = writes
slots, records, lines = {}, {}, {}
restart(); advance(20)
check(writes == before and not A.timer and C.db.professions[owner][3] == 171, "empty startup/API reads exhaust bounded retries without erasing saved data")
check(M.ProfessionMessage("guild", other, C.db.professions[other]) == otherPacket, "another guild member's profile is never touched")
GetProfessions, GetProfessionInfo = nil, nil
lines = {[202] = {skillID = 202, rank = 225}, [186] = {skillID = 186, rank = 300}, [129] = {skillID = 129, rank = 150}}
report = A.Read()
check(report[3] == 202 and report[4] == 225 and report[5] == 186 and report[8] == 150,
    "structured Forever skill-line APIs work without opening or expanding a profession window")
lines[202].rank = secret
report = A.Read({1, 0, 202, 224, 186, 299, 0, 0, 0})
check(report[3] == 202 and report[4] == 224 and report[5] == 186 and report[6] == 300,
    "secret values cannot replace cached skills or block another readable profession")
lines[202].rank = 225
C_SkillInfo.GetSkillLineInfoByID = function() error("temporarily unavailable") end
check(A.Read() == nil, "failed skill APIs cannot clear cached data")
C_SkillInfo.GetSkillLineInfoByID = function(id) return lines[id] end
reset(); C.me = nil; restart(); advance(1)
check(A.awaitGuild and not A.timer and writes == before, "scanning waits for the own guild identity without polling")
C.me = {guid = owner}; event("GUILD_ROSTER_UPDATE"); advance(2)
check(writes == before + 1 and not A.awaitGuild, "guild identity readiness completes automatic initialization")
before = writes
blocked = true; lines[202].rank = 226
restart(); advance(2)
check(writes == before and not A.timer, "combat defers background updates without a polling loop")
blocked = false; event("PLAYER_REGEN_ENABLED"); advance(2)
check(writes == before + 1, "deferred detection resumes after combat")
beforeReads = reads
event("PLAYER_REGEN_ENABLED"); event("ADDON_RESTRICTION_STATE_CHANGED"); advance(2)
check(reads == beforeReads and not A.pending, "finishing combat again cannot rerun completed detection")
before = writes
lines[202].rank = 227; A:Request(); advance(0.3)
event("PLAYER_LEAVING_WORLD"); advance(10)
check(writes == before and not A.timer and not A.candidate, "leaving the world cancels a pending confirmation")
event("PLAYER_ENTERING_WORLD"); advance(2)
check(writes == before + 1, "world entry can finish an already requested manual scan")
event("SKILL_LINES_CHANGED"); event("PLAYER_LOGOUT"); advance(10)
check(not A.timer and not A.candidate and not A.worldReady, "logout releases transient state")

-- Regression: the live client can read Engineering by ID even when indexed
-- profession APIs or unrelated secondary skills are unavailable.
local engineering = {isAbandonable = true, stepCost = 0, isCollapsed = false,
    minLevel = 0, parentSkillLineID = 0, maxRank = 300, rank = 270,
    skillLineCategoryID = 11, isHeader = false, name = "Engineering", modifier = 0,
    rankCost = 0, tempPoints = 0, costType = 0, skillID = 202}
GetProfessions = function() error("indexed API unavailable") end
GetProfessionInfo = function() error("indexed API unavailable") end
C_SkillInfo.GetNumSkillLines = function() error("must not need list counts or expanded headers") end
C_SkillInfo.GetSkillLineInfoByID = function(id)
    if id == 202 then return engineering end
    if id == 186 then return {skillID = 186, rank = 300, isHeader = false} end
    error("unavailable unrelated skill")
end
report = A.Read({1, 0, 0, 0, 0, 0, 200, 150, 100})
check(report[3] == 202 and report[4] == 270 and report[5] == 186 and report[6] == 300,
    "the real Engineering response is readable without indexed professions or skill counts")
check(report[7] == 200 and report[8] == 150 and report[9] == 100,
    "an unavailable secondary lookup retains that cached skill instead of rejecting all primary skills")
C.db.professions[owner] = {10, 0, 0, 0, 0, 0, 0, 0, 0}
local completion, success, chat = nil, nil, {}
DEFAULT_CHAT_FRAME = {AddMessage = function(_, text) chat[#chat + 1] = text end}
event("PLAYER_ENTERING_WORLD")
A:Request(function(status, ok) completion, success = status, ok end)
before = writes
advance(0.1)
check(writes == before and not completion, "manual detection still confirms changed data")
advance(1)
check(writes == before + 1 and success and C.db.professions[owner][3] == 202
    and C.db.professions[owner][4] == 270 and C.db.professions[owner][5] == 186,
    "manual detection repopulates a profile explicitly cleared to None")
check(#chat == 1 and chat[1]:find("Engineering 270", 1, true) and not A.report and not A.onComplete,
    "manual detection reports the actual read once and releases its callback")
A:Request(function(status, ok) completion, success = status, ok end); advance(1)
check(writes == before + 1 and success and #chat == 2, "retrying unchanged detection reports success without a redundant sync")
check(M.ProfessionMessage("guild", other, C.db.professions[other]) == otherPacket,
    "manual detection after a cleared profile still cannot edit another guild member")

before = writes; completion = nil
C_SkillInfo.GetSkillLineInfoByID = function() error("cold API") end
A:Request(function(status, ok) completion, success = status, ok end); advance(20)
check(writes == before and completion and not success and not A.timer and not A.onComplete,
    "a failed manual scan completes after bounded retries and preserves the existing ledger")
print(("PASS automatic own professions: %d checks"):format(checks))
